extends SceneTree

# PW-11-b(2026-09-16): 와이드 S1 세린 실로드아웃에서 물리 컨텍스트 빌드 세 라벨
# (physics.player_control.build_config / physics.ball.build_context /
# physics.boss_ai.build_context)의 프레임당 평균 비용을 전후 비교한다.
#
# 부트는 M7 실 S1 프로브(stutter_m7_viper_live_probe.gd)와 같은 경로를 따른다:
# 탑 시작 카드 진입·podo 변형·entry1 초식/무공·입력 주입 자동 플레이어. 계측은
# 전투(ball_active·서브 대기 아님·모달 차단 아님) 프레임의 배틀 퍼프 로거 샘플 증분.
#
# PW11B_OUTPUT: 결과 JSON 디렉터리. PW11B_SECONDS: 계측 초(기본 20).
# PW11B_MICRO=1: 부트 직후 같은 owner 로 빌더를 직접 반복 호출해 구성요소별 비용을
# 귀속한다(진단 전용, 계측 창 밖).
const Loadout := preload("res://scripts/core/battle_perf_loadout_snapshot.gd")
const LABELS := [
	"physics.player_control.build_config",
	"physics.ball.build_context",
	"physics.boss_ai.build_context",
	"physics.player_control.total",
	"physics.ball.total",
	"physics.boss_ai.total",
	"00.playfield_frame_total",
]
const MICRO_ROUNDS := 400

class Monitor extends Node:
	var callback: Callable
	func _process(delta: float) -> void:
		callback.call(delta)

var scene: Node
var registry: Object
var logger: Object
var round_state: Object
var modal: Object
var monitor: Monitor
var output := OS.get_environment("PW11B_OUTPUT")
var seconds := 20.0
var started := 0
var measured := false
var finished := false
var refs: Array[Dictionary] = []
var last_count := PackedInt64Array()
var last_total := PackedInt64Array()
var diff_count := PackedInt64Array()
var diff_total := PackedInt64Array()
var sum_count := PackedInt64Array()
var sum_total := PackedInt64Array()
var active_frames := 0
var held: Dictionary = {}
var previous_active := false
var result: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if output.is_empty():
		push_error("PW11B_OUTPUT required")
		quit(1)
		return
	var duration := OS.get_environment("PW11B_SECONDS")
	if duration.is_valid_float():
		seconds = clampf(duration.to_float(), 5.0, 300.0)
	for _label in LABELS:
		refs.append({})
	last_count.resize(LABELS.size())
	last_total.resize(LABELS.size())
	diff_count.resize(LABELS.size())
	diff_total.resize(LABELS.size())
	sum_count.resize(LABELS.size())
	sum_total.resize(LABELS.size())
	Engine.max_fps = 72
	Engine.physics_ticks_per_second = 72
	seed(549586487)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "viper", "runtime_id": "viper", "name": "세린"})
	selection.set_league_mode("champion")
	selection.request_tower_start_card_entry()
	selection.debug_set_tower_map_seed(549586487)
	selection.set_stage(1, "podo", true, "podo")
	selection.request_skip_battle_logo_once()
	var entry_script: Script = load("res://scripts/ui/battle_entry_background_prewarm.gd")
	var entry: Object = entry_script.new()
	entry.update("viper", 1)
	entry.update_for_confirmed_loading("viper", 1)
	var boot_started := Time.get_ticks_usec()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		await _finish("scene_load_failed")
		return
	while Time.get_ticks_usec() - boot_started < 600000000:
		await process_frame
		scene = current_scene
		if scene != null:
			var boot_registry: Object = scene.get("gameplay_modules")
			if boot_registry != null:
				var cards: Object = boot_registry.get_cached_instance("tower_start_card_state")
				if cards != null and cards.is_active():
					cards.select_slot(0, false)
		if scene != null and scene.has_method("_is_mobile_touch_scene_ready") and bool(scene.call("_is_mobile_touch_scene_ready")):
			break
	if scene == null or not bool(scene.call("_is_mobile_touch_scene_ready")):
		await _finish("boot_timeout")
		return
	registry = scene.get("gameplay_modules")
	logger = registry.get_instance("battle_perf_logger")
	round_state = registry.get_instance("round_flow_state")
	modal = registry.get_instance("battle_scene_modal_gate_controller")
	if not bool(logger.is_enabled()):
		await _finish("perf_logger_disabled")
		return
	var tower: Object = registry.get_instance("tower_ascent_flow_owner")
	result["checkpoint_owners_prepared"] = tower.combat_checkpoint_gate.prepare_owners(scene, registry)
	if not bool(result["checkpoint_owners_prepared"]):
		await _finish("checkpoint_owner_preparation_failed")
		return
	var config: Object = registry.get_instance("viper_skill_config")
	var perks: Object = registry.get_instance("runtime_perk_state")
	result["perk_restore"] = perks.apply_unlock_save_snapshot({"runtime_skill_levels": {"unlock_nerve_strike": 1}}, scene, registry)
	result["skill_restore"] = config.restore_save_snapshot({"equipped_skills": ["shadow_step", "marshal_kick", "blade_rush", "nerve_strike"]})
	result["loadout_start"] = Loadout.build(scene, registry, 1)
	result["playfield_width"] = float(scene.get("playfield_width"))
	result["boot_usec"] = Time.get_ticks_usec() - boot_started
	result["display"] = {"size": str(DisplayServer.window_get_size()), "max_fps": Engine.max_fps, "physics_hz": Engine.physics_ticks_per_second, "renderer": RenderingServer.get_current_rendering_method(), "headless": DisplayServer.get_name() == "headless"}
	result["fixture"] = "production S1 wide; tower seed 549586487, entry1 viper skills/perks, seeded RNG, input-only autoplayer (M7 boot path)"
	result["frame_cache_module"] = registry.get_cached_instance("hud_obstacle_frame_cache") != null
	if OS.get_environment("PW11B_MICRO") == "1":
		result["micro"] = _micro_attribution()
	monitor = Monitor.new()
	monitor.process_priority = 100
	monitor.callback = Callable(self, "_tick")
	root.add_child(monitor)
	started = Time.get_ticks_usec()
	var combat_deadline := started + 120000000
	while not (previous_active and diff_count[0] > 0 and diff_count[1] > 0) and Time.get_ticks_usec() < combat_deadline:
		await process_frame
	if Time.get_ticks_usec() >= combat_deadline:
		await _finish("first_combat_timeout")
		return
	# 첫 전투 진입 뒤 2초 워밍업.
	started = Time.get_ticks_usec()
	while Time.get_ticks_usec() - started < 2000000:
		await process_frame
	started = Time.get_ticks_usec()
	measured = true
	print("PW11B_MEASURE_BEGIN seconds=", seconds)
	while Time.get_ticks_usec() - started < int(seconds * 1000000.0) and current_scene == scene:
		await process_frame
	measured = false
	await _finish("complete" if current_scene == scene else "scene_changed")


func _micro_attribution() -> Dictionary:
	# 같은 owner/registry 로 프로덕션 빌더를 직접 반복 호출한다. 프레임 캐시가 있으면
	# 캐시 히트 경로가, 없으면 매 호출 재빌드 경로가 측정된다(계측 창과 분리된 진단).
	var out: Dictionary = {}
	var context_builder: Object = registry.get_instance("battle_update_context")
	var config_builder: Object = registry.get_instance("battle_scene_player_control_config_builder")
	var ball_context: Object = registry.get_instance("ball_update_context")
	var ai_builder: Object = registry.get_instance("battle_update_boss_ai_context_builder")
	var width := float(scene.get("playfield_width"))
	var rope_context: Object = config_builder.get("rope_context")
	var obstacle_context: Object = ball_context.get("hud_obstacle_context")
	var obstacle_layout: Object = ball_context.get("hud_obstacle_layout")
	var cases: Array = [
		["player_control.build_config", func() -> void: config_builder.build_config(scene, registry, "viper", context_builder)],
		["ball.build_update_context", func() -> void: ball_context.build_update_context(scene)],
		["boss_ai.build_context", func() -> void: ai_builder.build_context(scene, registry)],
		["rope_context.apply(player)", func() -> void: rope_context.apply({"paddle_width": 155.0, "paddle_height": 50.0}, scene, registry, false)],
	]
	if obstacle_context != null and obstacle_layout != null:
		cases.append(["hud_obstacle_context.build", func() -> void: obstacle_context.build(scene, width, 750.0)])
		cases.append(["hud_obstacle_layout.build_obstacles", func() -> void: obstacle_layout.build_obstacles(width, 750.0, obstacle_context.build(scene, width, 750.0))])
	var frame_cache: Object = registry.get_cached_instance("hud_obstacle_frame_cache")
	if frame_cache != null:
		cases.append(["hud_obstacle_frame_cache.get_obstacles", func() -> void: frame_cache.get_obstacles(scene, width, 750.0)])
	for entry in cases:
		var label: String = entry[0]
		var callable: Callable = entry[1]
		for _warm in range(20):
			callable.call()
		var began := Time.get_ticks_usec()
		for _round in range(MICRO_ROUNDS):
			callable.call()
		out[label] = float(Time.get_ticks_usec() - began) / float(MICRO_ROUNDS)
	return out


func _harvest(index: int) -> void:
	var old: Dictionary = refs[index]
	diff_count[index] = int(old.get("count", 0)) - last_count[index]
	diff_total[index] = int(old.get("total_usec", 0)) - last_total[index]
	var current: Dictionary = logger.samples.get(LABELS[index], {})
	if not is_same(old, current):
		diff_count[index] += int(current.get("count", 0))
		diff_total[index] += int(current.get("total_usec", 0))
		refs[index] = current
	last_count[index] = int(current.get("count", 0))
	last_total[index] = int(current.get("total_usec", 0))


func _tick(_delta: float) -> void:
	if finished or scene == null or current_scene != scene:
		return
	for index in range(LABELS.size()):
		_harvest(index)
	var active := bool(scene.get("ball_active")) and not bool(round_state.is_waiting_for_serve()) and not bool(modal.should_block_battle_physics(Callable(registry, "get_cached_instance")))
	if measured and active and previous_active:
		active_frames += 1
		for index in range(LABELS.size()):
			sum_count[index] += diff_count[index]
			sum_total[index] += diff_total[index]
	previous_active = active
	var elapsed := Time.get_ticks_usec() - started
	var player: Vector2 = scene.get("player_pos")
	var ball: Vector2 = scene.get("ball_pos")
	var velocity: Vector2 = scene.get("ball_vel")
	var width := float(scene.get("playfield_width"))
	var player_width := 155.0
	var width_value: Variant = scene.get("player_paddle_width")
	if width_value is float or width_value is int:
		player_width = float(width_value)
	var target_x := ball.x
	if velocity.y > 0.01:
		target_x += velocity.x * maxf(0.0, (player.y - ball.y) / velocity.y)
		target_x = fposmod(target_x, width * 2.0)
		if target_x > width:
			target_x = width * 2.0 - target_x
	var error := target_x - (player.x + player_width * 0.5)
	_key(KEY_A, active and error < -18.0)
	_key(KEY_D, active and error > 18.0)
	_key(KEY_SPACE, (not active and elapsed % 1000000 < 100000) or (active and velocity.y < 0.0 and elapsed % 5000000 < 350000))


func _key(key: Key, pressed: bool) -> void:
	if bool(held.get(key, false)) == pressed:
		return
	held[key] = pressed
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _finish(reason: String) -> void:
	finished = true
	measured = false
	for key: int in held.keys():
		_key(key, false)
	result["reason"] = reason
	result["active_frames"] = active_frames
	var labels: Dictionary = {}
	var build_sum := 0.0
	for index in range(LABELS.size()):
		var count: int = sum_count[index]
		var avg: float = float(sum_total[index]) / float(maxi(1, count))
		labels[LABELS[index]] = {"n": count, "avg_usec": avg}
		if index < 3:
			build_sum += avg
	result["labels"] = labels
	result["build_sum_avg_usec"] = build_sum
	if registry != null:
		var frame_cache: Object = registry.get_cached_instance("hud_obstacle_frame_cache")
		if frame_cache != null:
			result["frame_cache"] = {"resolve_count": int(frame_cache.get("resolve_count")), "context_builds": int(frame_cache.context_builder.build_count), "layout_builds": int(frame_cache.layout.build_count)}
		result["loadout_end"] = Loadout.build(scene, registry, 1)
	if not DirAccess.dir_exists_absolute(output):
		DirAccess.make_dir_recursive_absolute(output)
	var file := FileAccess.open(output.path_join("result.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t"))
	file.close()
	print("PW11B_PROBE_END reason=", reason, " active_frames=", active_frames, " build_sum_avg_usec=", build_sum)
	var service: Node = root.get_node_or_null("TowerRunSaveCoordinator")
	if service != null:
		service.begin_shutdown()
		while not service.advance_shutdown():
			await process_frame
	logger = null
	registry = null
	round_state = null
	modal = null
	scene = null
	if monitor != null:
		monitor.queue_free()
	if current_scene != null:
		current_scene.queue_free()
		current_scene = null
	await process_frame
	await process_frame
	quit(0 if reason == "complete" else 1)
