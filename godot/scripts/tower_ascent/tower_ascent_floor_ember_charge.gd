extends RefCounted

const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")

# Event-boundary setup owns the packed buffers. Sampling/getters retain this
# dictionary and never rebuild containers, query resources or advance game RNG.
var model: Dictionary = {"active": false, "count": 0, "elapsed_sec": 0.0,
	"requested": 0, "clamped": false,
	"origin": Vector2.ZERO, "targets": PackedVector2Array(),
	"arrival_times": PackedFloat32Array(), "arrived": PackedByteArray(),
	"skipped": false, "hud_available": false,
	# 피드백26-8/9: 최대치 +1 층은 새 받침 공개(reveal)가 먼저(EMBER_MAX_REVEAL_SEC), 비행은 그만큼 뒤로.
	# 피드백28 C9(2026-09-17): 공개는 구간 첫 샘플에서 바로 열고, 충전 연출(출발 들림·발광·소용돌이)은
	# charge_start_sec(= 공개 창) 뒤에 시작한다. 옛 코드는 공개를 창의 절반 뒤에 열고 발광은 0초부터 시작해
	# "충전이 먼저, 최대치 증가가 나중"으로 보였다.
	"max_bonus": 0, "max_revealed": false, "charge_start_sec": 0.0}
var floor_number := 0
var amount := 0
var from_value := 0
var to_value := 0
var granted := false
var _arrivals := 0
var _projection: Object = null
var _audio: Object = null
var _target_anchor := Vector2.INF
var _target_pitch := -1.0
var _fallback := Vector2(380, 20)
var _charge_skip_armed := false


func prepare(floor_value: int, requested: int, before: int, maximum: int, origin: Vector2, max_bonus: int = 0) -> void:
	clear()
	floor_number = floor_value
	model.max_bonus = maxi(0, max_bonus)
	amount = maxi(0, requested)
	model.requested = amount
	from_value = before
	to_value = mini(maximum, before + requested)
	model.origin = origin
	_set_count(maxi(0, to_value - from_value))


func _set_count(count: int) -> void:
	model.count = count
	model.clamped = count < int(model.requested)
	var targets := PackedVector2Array()
	var times := PackedFloat32Array()
	var arrived := PackedByteArray()
	targets.resize(count)
	times.resize(count)
	arrived.resize(count)
	var reveal := _reveal_sec()
	model.charge_start_sec = reveal
	for index in range(count):
		times[index] = reveal + Tuning.EMBER_CHARGE_LEAD + Tuning.EMBER_CHARGE_FLIGHT + index * Tuning.EMBER_CHARGE_STAGGER
	model.targets = targets
	model.arrival_times = times
	model.arrived = arrived
	_target_anchor = Vector2.INF
	_target_pitch = -1.0


func begin(after: int, projection: Object, audio: Object, fallback: Vector2, maximum_after: int = -1) -> void:
	to_value = after
	if int(model.count) != maxi(0, after - from_value):
		_set_count(maxi(0, after - from_value))
	granted = true
	_projection = projection
	_audio = audio
	_fallback = fallback
	model.active = amount > 0 or int(model.max_bonus) > 0
	model.max_revealed = false
	_charge_skip_armed = not _confirm_is_down()
	if _projection != null and model.active:
		# 최대치가 늘어난 층은 HUD 받침 수를 옛 최대치로 붙들었다가 reveal 시점에 새 받침을 연다.
		var max_before := -1
		if maximum_after >= 0 and int(model.max_bonus) > 0:
			max_before = maximum_after - int(model.max_bonus)
		_projection.begin_floor_display_hold(from_value, to_value, max_before, maximum_after if max_before >= 0 else -1)
	sync_targets()


func sample(elapsed: float) -> void:
	if not granted:
		return
	model.elapsed_sec = maxf(0.0, elapsed)
	if not bool(model.active):
		return
	refresh_skip_armed()
	sync_targets()
	var reveal := _reveal_sec()
	var duration := Tuning.floor_ember_charge_duration(int(model.count), int(model.max_bonus))
	if reveal > 0.0 and not bool(model.max_revealed):
		_reveal_max()
	if _projection != null:
		_projection.sample_floor_glow(elapsed, reveal + Tuning.EMBER_CHARGE_LEAD, duration)
	if elapsed >= duration:
		complete_arrivals(true)
		finish(false)
		return
	while _arrivals < int(model.count) and elapsed + 0.000001 >= float(model.arrival_times[_arrivals]):
		_arrive(true)


func _arrive(present: bool) -> void:
	model.arrived[_arrivals] = 1
	_arrivals += 1
	if _projection != null:
		_projection.advance_floor_display_hold(_arrivals, present)
	if present and _audio != null and _audio.has_method("play_starpoint_collect"):
		_audio.call("play_starpoint_collect")


func complete_arrivals(last_only: bool) -> void:
	if not bool(model.max_revealed) and int(model.max_bonus) > 0:
		_reveal_max()
	while _arrivals < int(model.count):
		_arrive(not last_only or _arrivals == int(model.count) - 1)


func _reveal_sec() -> float:
	return Tuning.EMBER_MAX_REVEAL_SEC if int(model.max_bonus) > 0 else 0.0


# 새 받침 공개: HUD 최대치 붙듦을 풀고(새 빈 받침이 펄스와 함께 나타남) 그 뒤 비행이 시작된다.
func _reveal_max() -> void:
	model.max_revealed = true
	if _projection != null and _projection.has_method("reveal_floor_max"):
		_projection.reveal_floor_max()
	if _audio != null and _audio.has_method("play_gauge_full"):
		_audio.call("play_gauge_full")


func skip() -> void:
	model.skipped = true
	complete_arrivals(true)
	finish(false)


func finish(release_grant: bool = true) -> void:
	model.active = false
	_charge_skip_armed = false
	if _projection != null:
		_projection.clear_display_hold()
		_projection.clear_floor_glow()
	if release_grant:
		granted = false


func clear() -> void:
	finish()
	if _projection != null:
		_projection.clear_floor_presentation()
	floor_number = 0
	amount = 0
	_arrivals = 0
	model.count = 0
	model.requested = 0
	model.clamped = false
	model.origin = Vector2.ZERO
	model.targets = PackedVector2Array()
	model.arrival_times = PackedFloat32Array()
	model.arrived = PackedByteArray()
	model.elapsed_sec = 0.0
	model.skipped = false
	model.hud_available = false
	model.max_bonus = 0
	model.max_revealed = false
	model.charge_start_sec = 0.0
	_projection = null
	_audio = null


func refresh_skip_armed() -> void:
	if bool(model.active) and not _confirm_is_down():
		_charge_skip_armed = true


# The segment samples held inputs at begin. A release rearms the next press;
# key repeat and presses before the minimum skip time cannot queue a skip.
func consume_skip_press(event: InputEvent) -> bool:
	if not bool(model.active):
		return false
	if not event.is_pressed():
		refresh_skip_armed()
		return false
	if event.is_echo():
		return false
	var armed := _charge_skip_armed
	_charge_skip_armed = false
	return armed


static func _confirm_is_down() -> bool:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("ui_accept") \
		or Input.is_key_pressed(KEY_ENTER) or Input.is_key_pressed(KEY_KP_ENTER) or Input.is_key_pressed(KEY_SPACE):
		return true
	for device in range(16):
		if Input.is_joy_button_pressed(device, JOY_BUTTON_A):
			return true
	return false


func sync_targets() -> void:
	var available := Row.last_player_frame >= Engine.get_process_frames() - 1 and not Row.last_player_layout.is_empty()
	model.hud_available = available
	var anchor: Vector2 = Row.last_player_layout.anchor if available else _fallback
	var pitch: float = float(Row.last_player_layout.pitch) if available else 12.0
	if anchor == _target_anchor and is_equal_approx(pitch, _target_pitch):
		return
	_target_anchor = anchor
	_target_pitch = pitch
	for index in range(int(model.count)):
		# Continue from the existing lit row, then grow away from center.
		# Player slots therefore arrive screen right-to-left without gaps.
		var slot := from_value + index
		model.targets[index] = anchor + Vector2(-(slot + 0.5) * pitch, 0.0) if available \
			else anchor + Vector2(((int(model.count) - 1) * 0.5 - index) * pitch, 0.0)


func get_visual_model() -> Dictionary:
	if bool(model.active):
		sync_targets()
	return model
