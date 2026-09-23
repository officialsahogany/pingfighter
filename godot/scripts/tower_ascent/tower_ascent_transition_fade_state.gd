extends RefCounted

const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const SEGMENT_BATTLE_FADE_OUT := "battle_fade_out"
const SEGMENT_MAP_FADE_IN := "map_fade_in"
const SEGMENT_CAMERA_ZOOM_IN := "camera_zoom_in"
const SEGMENT_TRAVEL := "travel"
const SEGMENT_ARRIVE_VANISH := "arrive_vanish"
const SEGMENT_EMBER_CHARGE := "ember_charge"
const SEGMENT_MAP_FADE_OUT := "map_fade_out"
const SEGMENT_BOUNDARY_EPSILON_SEC := 0.000001
# 노드 도착 구름 걷힘 표시 시계가 쉬고 있을 때의 값(= 이미 끝남).
const NODE_ARRIVAL_IDLE_SEC := 3600.0

var _transition_elapsed_sec := 0.0
var _transition_active := false
var _node_modal_fade_progress := 1.0
# 노드 도착 구름 걷힘 표시 시계(초, 화면 전환 연출 조사 2026-09-23 §5-1). 가림 진행도와 같은
# delta 로 함께 흐르지만 표시 전용이다. 가림(0.25초)이 끝난 뒤 갈라진 구름이 물러나는 꼬리까지 센다.
var _node_arrival_elapsed_sec := NODE_ARRIVAL_IDLE_SEC
# 도착 첫 프레임에 한 번 받아 두는 지도 구름 텍스처 참조(이미 프리웜된 것). 도착마다 새로 받는다.
var _node_arrival_textures: Dictionary = {}
var _node_arrival_textures_captured := false
var _map_overlay_fade_progress := 0.0
var _map_overlay_fade_direction := 0
var _charge_count := 0
var _charge_enabled := false
var _charge_max_bonus := 0
var _prepare_charge := Callable()
var _grant_charge := Callable()


func reset() -> void:
	_charge_count = 0
	_charge_enabled = false
	_charge_max_bonus = 0
	_prepare_charge = Callable()
	_grant_charge = Callable()
	_transition_elapsed_sec = 0.0
	_transition_active = false
	_node_modal_fade_progress = 1.0
	_end_node_arrival_reveal()
	_map_overlay_fade_progress = 0.0
	_map_overlay_fade_direction = 0


func begin_map_transition(charge_count: int = 0) -> void:
	_charge_count = maxi(0, charge_count)
	_charge_enabled = charge_count > 0
	_charge_max_bonus = 0
	_prepare_charge = Callable()
	_grant_charge = Callable()
	_transition_elapsed_sec = 0.0
	_transition_active = true
	_node_modal_fade_progress = 1.0
	_end_node_arrival_reveal()


func set_floor_charge_callbacks(prepare: Callable, grant: Callable) -> void:
	_prepare_charge = prepare
	_grant_charge = grant


func set_ember_charge_count(count: int, requested: int = -1, max_bonus: int = 0) -> void:
	_charge_count = maxi(0, count)
	_charge_enabled = requested > 0 if requested >= 0 else count > 0
	_charge_max_bonus = maxi(0, max_bonus)
	# 최대치 증가 연출만 있고 비행이 0 이어도(만충 상태로 입장) 구간은 열린다.
	if _charge_max_bonus > 0:
		_charge_enabled = true


func get_ember_charge_duration_sec() -> float:
	return TowerAscentTuning.floor_ember_charge_duration(_charge_count, _charge_max_bonus) if _charge_enabled else 0.0


func get_ember_charge_start_sec() -> float:
	return TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC \
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC \
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_CAMERA_ZOOM_IN_SEC \
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_TRAVEL_SEC \
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC


func get_ember_charge_elapsed_sec() -> float:
	return _transition_elapsed_sec - get_ember_charge_start_sec()


func skip_ember_charge() -> bool:
	var elapsed := get_ember_charge_elapsed_sec()
	if not _transition_active or not _charge_enabled or elapsed < TowerAscentTuning.EMBER_CHARGE_SKIP_SEC or elapsed >= get_ember_charge_duration_sec():
		return false
	_transition_elapsed_sec = get_ember_charge_start_sec() + get_ember_charge_duration_sec()
	return true


func update_map_transition(delta: float, hold_for_floor_reveal: bool = false) -> bool:
	if not _transition_active:
		return false
	if not hold_for_floor_reveal:
		var next_elapsed := _transition_elapsed_sec + maxf(0.0, delta)
		if _prepare_charge.is_valid() and (delta >= 1.0 or next_elapsed >= get_ember_charge_start_sec() - TowerAscentTuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC - SEGMENT_BOUNDARY_EPSILON_SEC):
			_prepare_charge.call()
			_prepare_charge = Callable()
		if _grant_charge.is_valid() and (delta >= 1.0 or next_elapsed >= get_ember_charge_start_sec() - SEGMENT_BOUNDARY_EPSILON_SEC):
			_grant_charge.call()
			_grant_charge = Callable()
	# A one-second-or-larger gap means the app was suspended or the window was
	# dragged. Do not strand a physics-blocking presentation after resume. Normal
	# 72 Hz ticks still advance the exact six-beat duration deterministically.
	var elapsed_step := (
		get_map_transition_duration_sec()
		if delta >= 1.0 and not hold_for_floor_reveal
		else maxf(0.0, delta)
	)
	# A new-floor title must own the fully uncovered map before travel, including
	# after a suspended frame. Stop exactly at the fade-in end, not its opaque start.
	var advance_limit := get_map_transition_duration_sec()
	if hold_for_floor_reveal:
		advance_limit = (
			TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC
			+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
		)
	_transition_elapsed_sec = minf(
		advance_limit,
		_transition_elapsed_sec + elapsed_step
	)
	if _transition_elapsed_sec >= get_map_transition_duration_sec():
		_transition_active = false
		return true
	return false


func get_map_transition_progress() -> float:
	return clampf(
		_transition_elapsed_sec / maxf(0.001, get_map_transition_duration_sec()),
		0.0,
		1.0
	)


func set_map_transition_progress_for_qa(progress: float) -> void:
	_transition_elapsed_sec = clampf(progress, 0.0, 1.0) * get_map_transition_duration_sec()
	_transition_active = _transition_elapsed_sec < get_map_transition_duration_sec()


func get_map_transition_duration_sec() -> float:
	return (
		TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_CAMERA_ZOOM_IN_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_TRAVEL_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC
		+ TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_OUT_SEC
		+ get_ember_charge_duration_sec()
	)


func get_map_transition_visual_model() -> Dictionary:
	var elapsed := clampf(
		_transition_elapsed_sec,
		0.0,
		get_map_transition_duration_sec()
	)
	var battle_fade_end := TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC
	var map_fade_end := battle_fade_end + TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
	var camera_zoom_end := (
		map_fade_end + TowerAscentTuning.TEMP_MAP_TRANSITION_CAMERA_ZOOM_IN_SEC
	)
	var travel_end := camera_zoom_end + TowerAscentTuning.TEMP_MAP_TRANSITION_TRAVEL_SEC
	var vanish_end := travel_end + TowerAscentTuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC
	var charge_duration := get_ember_charge_duration_sec()
	var segment := SEGMENT_MAP_FADE_OUT
	var local_progress := _ratio(
		elapsed - vanish_end - charge_duration,
		TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_OUT_SEC
	)
	var blackout_alpha := local_progress
	var map_visible := true
	var travel_progress := 1.0
	var marker_scale := 0.0
	var marker_alpha := 0.0
	var camera_zoom_multiplier := TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_END_MULTIPLIER
	var camera_zoom_progress := 1.0
	if _is_before_segment_boundary(elapsed, battle_fade_end):
		segment = SEGMENT_BATTLE_FADE_OUT
		local_progress = _ratio(elapsed, TowerAscentTuning.TEMP_MAP_TRANSITION_BATTLE_FADE_OUT_SEC)
		blackout_alpha = local_progress
		map_visible = false
		travel_progress = 0.0
		marker_scale = 1.0
		marker_alpha = 1.0
		camera_zoom_multiplier = TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_START_MULTIPLIER
		camera_zoom_progress = 0.0
	elif _is_before_segment_boundary(elapsed, map_fade_end):
		segment = SEGMENT_MAP_FADE_IN
		local_progress = _ratio(
			elapsed - battle_fade_end,
			TowerAscentTuning.TEMP_MAP_TRANSITION_MAP_FADE_IN_SEC
		)
		blackout_alpha = 1.0 - local_progress
		travel_progress = 0.0
		marker_scale = 1.0
		marker_alpha = 1.0
		camera_zoom_multiplier = TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_START_MULTIPLIER
		camera_zoom_progress = 0.0
	elif _is_before_segment_boundary(elapsed, camera_zoom_end):
		segment = SEGMENT_CAMERA_ZOOM_IN
		local_progress = _ratio(
			elapsed - map_fade_end,
			TowerAscentTuning.TEMP_MAP_TRANSITION_CAMERA_ZOOM_IN_SEC
		)
		blackout_alpha = 0.0
		travel_progress = 0.0
		marker_scale = 1.0
		marker_alpha = 1.0
		camera_zoom_multiplier = lerpf(
			TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_START_MULTIPLIER,
			TowerAscentTuning.TEMP_MAP_CAMERA_INTRO_END_MULTIPLIER,
			smoothstep(0.0, 1.0, local_progress)
		)
		camera_zoom_progress = 0.0
	elif _is_before_segment_boundary(elapsed, travel_end):
		segment = SEGMENT_TRAVEL
		local_progress = _ratio(
			elapsed - camera_zoom_end,
			TowerAscentTuning.TEMP_MAP_TRANSITION_TRAVEL_SEC
		)
		blackout_alpha = 0.0
		travel_progress = smoothstep(0.0, 1.0, local_progress)
		marker_scale = 1.0
		marker_alpha = 1.0
		camera_zoom_progress = travel_progress
	elif _is_before_segment_boundary(elapsed, vanish_end):
		segment = SEGMENT_ARRIVE_VANISH
		local_progress = _ratio(
			elapsed - travel_end,
			TowerAscentTuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC
		)
		blackout_alpha = 0.0
		travel_progress = 1.0
		marker_scale = 1.0 - smoothstep(0.0, 1.0, local_progress)
		marker_alpha = 1.0 - local_progress
	elif _charge_enabled and _is_before_segment_boundary(elapsed, vanish_end + charge_duration):
		segment = SEGMENT_EMBER_CHARGE
		local_progress = _ratio(elapsed - vanish_end, charge_duration)
		blackout_alpha = 0.0
	return {
		"charge_progress": _ratio(elapsed - vanish_end, charge_duration) if _charge_enabled else 0.0,
		"segment": segment,
		"segment_progress": local_progress,
		"progress": get_map_transition_progress(),
		"blackout_alpha": clampf(blackout_alpha, 0.0, 1.0),
		"map_visible": map_visible,
		"travel_progress": clampf(travel_progress, 0.0, 1.0),
		"marker_scale": clampf(marker_scale, 0.0, 1.0),
		"marker_alpha": clampf(marker_alpha, 0.0, 1.0),
		"camera_zoom_multiplier": maxf(1.0, camera_zoom_multiplier),
		"camera_zoom_progress": clampf(camera_zoom_progress, 0.0, 1.0),
	}


func begin_node_modal_fade() -> void:
	_node_modal_fade_progress = 0.0
	_node_arrival_elapsed_sec = 0.0
	_node_arrival_textures = {}
	_node_arrival_textures_captured = false


func update_node_modal_fade(delta: float) -> void:
	if _node_arrival_elapsed_sec < NODE_ARRIVAL_IDLE_SEC:
		_node_arrival_elapsed_sec = minf(
			NODE_ARRIVAL_IDLE_SEC,
			_node_arrival_elapsed_sec + maxf(0.0, delta)
		)
	if _node_modal_fade_progress >= 1.0:
		return
	_node_modal_fade_progress = minf(
		1.0,
		_node_modal_fade_progress
			+ maxf(0.0, delta) / maxf(0.001, TowerAscentTuning.TEMP_NODE_MODAL_FADE_IN_SEC)
	)


func get_node_modal_fade_progress() -> float:
	return _node_modal_fade_progress


func set_node_modal_fade_progress_for_qa(progress: float) -> void:
	_node_modal_fade_progress = clampf(progress, 0.0, 1.0)
	# 표시 시계도 같은 시점에 맞춘다. 실시계에서 가림 진행도는 경과/0.25초와 같고,
	# 1.0 은 꼬리까지 끝난 정착 화면이다.
	if _node_modal_fade_progress >= 1.0:
		_end_node_arrival_reveal()
	else:
		_node_arrival_elapsed_sec = (
			_node_modal_fade_progress * TowerAscentTuning.TEMP_NODE_MODAL_FADE_IN_SEC
		)


func get_node_arrival_elapsed_sec() -> float:
	return _node_arrival_elapsed_sec


func has_captured_node_arrival_textures() -> bool:
	return _node_arrival_textures_captured


func capture_node_arrival_textures(textures: Dictionary) -> void:
	_node_arrival_textures = textures
	_node_arrival_textures_captured = true


func get_node_arrival_textures() -> Dictionary:
	return _node_arrival_textures


func _end_node_arrival_reveal() -> void:
	_node_arrival_elapsed_sec = NODE_ARRIVAL_IDLE_SEC
	_node_arrival_textures = {}
	_node_arrival_textures_captured = false


func begin_map_overlay_open() -> void:
	_map_overlay_fade_progress = 0.0
	_map_overlay_fade_direction = 1


func begin_map_overlay_close() -> void:
	_map_overlay_fade_progress = 1.0
	_map_overlay_fade_direction = -1


func update_map_overlay(delta: float) -> bool:
	if _map_overlay_fade_direction == 0:
		return false
	_map_overlay_fade_progress = clampf(
		_map_overlay_fade_progress
			+ float(_map_overlay_fade_direction)
				* maxf(0.0, delta)
				/ maxf(0.001, TowerAscentTuning.TEMP_MAP_OVERLAY_FADE_SEC),
		0.0,
		1.0
	)
	var finished := (
		(_map_overlay_fade_direction > 0 and _map_overlay_fade_progress >= 1.0)
		or (_map_overlay_fade_direction < 0 and _map_overlay_fade_progress <= 0.0)
	)
	if finished:
		_map_overlay_fade_direction = 0
	return finished


func get_map_overlay_fade_progress() -> float:
	return _map_overlay_fade_progress


func set_map_overlay_fade_progress_for_qa(progress: float) -> void:
	_map_overlay_fade_progress = clampf(progress, 0.0, 1.0)
	_map_overlay_fade_direction = 0


func is_map_overlay_fading_closed() -> bool:
	return _map_overlay_fade_direction < 0


func _ratio(value: float, duration: float) -> float:
	return clampf(value / maxf(0.001, duration), 0.0, 1.0)


func _is_before_segment_boundary(elapsed_sec: float, boundary_sec: float) -> bool:
	return elapsed_sec < boundary_sec - SEGMENT_BOUNDARY_EPSILON_SEC
