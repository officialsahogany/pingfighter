extends SceneTree

# 거미각시 거미줄 발사 연출 실창 Vulkan QA (2026-10-06).
#
# 제품 부트(한미량, 2층 거미각시, 풀블리드)에서 생산 상태 모듈(stage2_boss_skill_state.arachne_state)로 거미줄 발사를
# 일으키고, 제품 루프(process + physics)를 그대로 돌리며 비행·착지·펼침·자리 잡은 덫·끊김을 찍는다(godot/.godot/arachne_web_qa/).
# 일반·금빛·분노(붉은) 세 발을 차례로 쏜다. 목표 자리는 플레이어와 겹치지 않게 고정한다(밟힘 휨은 다른 씰이 본다).
# 인자: --view=1920x1080 --tag=before

const MainScene := preload("res://scenes/main.tscn")
const OUTPUT := "res://.godot/arachne_web_qa/"
const FLIGHT_AGES := [0.10, 0.25, 0.45]
const LANDED_AGES := [0.06, 0.16, 0.45, 1.20]
const BREAK_AGES := [0.06, 0.18, 0.34]
const SHOTS := [
	{"label": "normal", "golden": false, "rage": false, "x_ratio": 0.36},
	{"label": "golden", "golden": true, "rage": false, "x_ratio": 0.50},
	{"label": "rage", "golden": false, "rage": true, "x_ratio": 0.64},
]

var _view := Vector2i(1920, 1080)
var _tag := ""
# 거미줄 촬영 중 공을 붙잡아 둘 자리(득점 화면이 끼지 않게). x < 0 이면 놓아 둔다.
var _pin_ball := Vector2(-1.0, -1.0)
var _main: Node
var _registry: Object
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("WEB-QA requires a real window")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(2, "dalji", false, "arachne")
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	current_scene = _main
	var ready := false
	for _frame in range(7200):
		_geometry()
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
	if not ready:
		_fail("production prewarm did not finish")
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
	_registry = _main.get("gameplay_modules")
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var intro: Object = _module(key)
		if intro != null:
			if intro.has_method("reset"):
				intro.reset()
			intro.set("active", false)
	var flow: Object = _module("battle_scene_flow_controller")
	flow.set("_battle_initialized", true)
	flow.set("_stage_landing_intro_started", true)
	flow.set("_ball_spawn_intro_started", true)
	var tower: Object = _module("tower_ascent_flow_owner")
	if tower != null:
		tower.set("_map_overlay_active", false)
		tower.set("_map_overlay_closing", false)
		tower.set("_active", false)
		tower.set("_phase", 0)
	_expect(str(_main.get("stage_boss_variant")) == "arachne", "production stage 2 variant is 거미각시")
	var round_state: Object = _module("round_flow_state")
	round_state.prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _registry)
	var width: float = float(_main.get("playfield_width"))
	round_state.begin_serve(Time.get_ticks_msec())
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(width * 0.86, 420.0))
	_main.set("ball_vel", Vector2(0.4, 1.2))
	_main.set("player_pos", Vector2(width * 0.80, float(_main.get("player_pos").y)))
	var skill_state: Object = _module("stage2_boss_skill_state")
	var arachne: Object = skill_state.get("arachne_state") if skill_state != null else null
	_expect(arachne != null, "production arachne state exists")
	if arachne == null:
		await _finish()
		return
	for _frame in range(16):
		_geometry()
		_main.queue_redraw()
		await process_frame
	await _capture("00_rally")
	_pin_ball = Vector2(width * 0.86, 420.0)
	for shot in SHOTS:
		await _shoot(arachne, shot, width)
	_pin_ball = Vector2(-1.0, -1.0)
	await _rescue(arachne, width)
	await _finish()


# 실공묶기: 공이 보스 줄을 넘어 올라가는 순간을 만들고 생산 상태로 발동, 단계마다 찍는다.
func _rescue(arachne: Object, width: float) -> void:
	_main.set_process(false)
	_main.set_physics_process(false)
	var ball := Vector2(width * 0.58, 30.0)
	_main.set("ball_active", true)
	_main.set("ball_pos", ball)
	_main.set("ball_vel", Vector2(1.0, -9.0))
	arachne.set("web_rescue_cooldown", 0.0)
	arachne.call("_activate_web_rescue", {"ball_pos": ball, "boss_pos": _main.get("boss_pos")}, {})
	_expect(bool(arachne.get("web_rescue_active")), "실공묶기 started through the production state")
	_main.set_process(true)
	_main.set_physics_process(true)
	for phase in ["shoot", "hold_wait", "pull", "hold"]:
		await _wait_until(func() -> bool: return str(arachne.get("web_rescue_phase")) == phase and float(arachne.call("_web_rescue_progress")) >= 0.45 or not bool(arachne.get("web_rescue_active")))
		print("WEB-QA rescue phase=%s progress=%.2f status=%s" % [str(arachne.get("web_rescue_phase")), float(arachne.call("_web_rescue_progress")), JSON.stringify(_web_status())])
		await _capture("rescue_%s" % phase)
	await _wait_until(func() -> bool: return str(arachne.get("web_rescue_phase")) in ["strike", "release", "idle"])
	await _capture("rescue_strike")
	var strike_msec := Time.get_ticks_msec()
	for age in [0.15, 0.35]:
		await _wait_until(func() -> bool: return float(Time.get_ticks_msec() - strike_msec) / 1000.0 >= age)
		print("WEB-QA rescue after_strike=%.2f status=%s" % [age, JSON.stringify(_web_status())])
		await _capture("rescue_after_%03d" % int(round(age * 100.0)))


# 같은 프레임 켬/끔: 거미줄 호스트를 숨긴 화면과 비교해 전장 안 변화 > 0, 전장 밖 변화 = 0(끈 화면 두 장이 같은 화소만).
func _differential(label: String) -> void:
	var actor: Object = _registry.get_cached_instance("stage2_actor_renderer") if _registry != null and _registry.has_method("get_cached_instance") else null
	var renderer: Object = actor.get("variant_boss_renderer") if actor != null else null
	var host: Node = renderer.get("_arachne_web_fx_host") if renderer != null else null
	if host == null or not host.visible:
		print("WEB-QA differential %s NOT_RUN (host hidden)" % label)
		return
	_main.set_process(false)
	_main.set_physics_process(false)
	await process_frame
	var on: Image = await _capture("diff_%s_on" % label)
	host.visible = false
	var off: Image = await _capture("diff_%s_off" % label)
	var off_again: Image = await _capture("diff_%s_off_again" % label)
	host.visible = true
	var width: float = float(_main.get("playfield_width"))
	var layout: Dictionary = _module("battle_view_layout").build_game_layout(Vector2(_view), width, 750.0)
	var to_fb: Transform2D = root.get_final_transform()
	var field_fb := Rect2(to_fb * Vector2(layout.get("game_offset", Vector2.ZERO)), to_fb.basis_xform(Vector2(width, 750.0) * float(layout.get("render_scale", 1.0))))
	var inside := 0
	var leak := 0
	for y in range(0, _view.y, 2):
		for x in range(0, _view.x, 2):
			var p: Color = off.get_pixel(x, y)
			var q: Color = off_again.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > 0.06:
				continue
			var a: Color = on.get_pixel(x, y)
			if absf(a.r - p.r) + absf(a.g - p.g) + absf(a.b - p.b) <= 0.06:
				continue
			if field_fb.grow(-2.0).has_point(Vector2(x, y)):
				inside += 1
			elif not field_fb.grow(2.0).has_point(Vector2(x, y)):
				leak += 1
	print("WEB-QA differential %s inside=%d leak=%d (sampled every 2 px)" % [label, inside, leak])
	_expect(inside > 150, "%s: the web presentation draws inside the playfield (%d sampled px)" % [label, inside])
	_expect(leak == 0, "%s: nothing leaks outside the playfield (%d sampled px)" % [label, leak])
	_main.set_process(true)
	_main.set_physics_process(true)


func _shoot(arachne: Object, shot: Dictionary, width: float) -> void:
	var label: String = shot.label
	_main.set_process(false)
	_main.set_physics_process(false)
	arachne.set("web_trap_cooldown", 0.0)
	arachne.call("_activate_web_trap", {"boss_pos": _main.get("boss_pos"), "width": width}, {})
	var projectile: Dictionary = arachne.get("web_trap_projectile")
	_expect(not projectile.is_empty(), "%s: production web shot started" % label)
	if projectile.is_empty():
		return
	projectile["target"] = Vector2(width * float(shot.x_ratio), 708.0)
	projectile["golden"] = bool(shot.golden)
	projectile["rage"] = bool(shot.rage)
	print("WEB-QA %s start=%s target=%s duration=%.3f" % [label, str(projectile.start), str(projectile.target), float(projectile.duration)])
	_main.set_process(true)
	_main.set_physics_process(true)
	for age in FLIGHT_AGES:
		await _wait_until(func() -> bool: return arachne.get("web_trap_projectile").is_empty() or float(arachne.get("web_trap_projectile").get("age", 0.0)) >= age)
		await _capture("%s_fly_%03d" % [label, int(round(age * 100.0))])
	await _wait_until(func() -> bool: return arachne.get("web_trap_projectile").is_empty())
	var traps: Array = arachne.get("web_traps")
	_expect(not traps.is_empty(), "%s: the web landed as a trap" % label)
	if traps.is_empty():
		return
	var trap: Dictionary = traps[traps.size() - 1]
	var landed_msec := Time.get_ticks_msec()
	for age in LANDED_AGES:
		await _wait_until(func() -> bool: return float(Time.get_ticks_msec() - landed_msec) / 1000.0 >= age)
		print("WEB-QA %s landed t=%.2f expand=%.3f remaining=%.2f status=%s" % [label, age, float(trap.get("expand", 0.0)), float(trap.get("remaining", 0.0)), JSON.stringify(_web_status())])
		await _capture("%s_land_%03d" % [label, int(round(age * 100.0))])
		if label == "normal" and is_equal_approx(age, 0.45):
			await _differential("normal_trap")
	# 끊김: 수명이 다한 덫이 찢어지는 연출(생산 갱신이 burst 를 만든다).
	trap["remaining"] = 0.01
	await _wait_until(func() -> bool: return not arachne.get("break_bursts").is_empty())
	var break_msec := Time.get_ticks_msec()
	for age in BREAK_AGES:
		await _wait_until(func() -> bool: return float(Time.get_ticks_msec() - break_msec) / 1000.0 >= age)
		await _capture("%s_break_%03d" % [label, int(round(age * 100.0))])
	await _wait_until(func() -> bool: return arachne.get("break_bursts").is_empty())


func _web_status() -> Dictionary:
	var actor: Object = _registry.get_cached_instance("stage2_actor_renderer") if _registry != null and _registry.has_method("get_cached_instance") else null
	var renderer: Object = actor.get("variant_boss_renderer") if actor != null else null
	if renderer != null and renderer.has_method("get_arachne_web_pipeline_status"):
		return renderer.get_arachne_web_pipeline_status()
	return {}


func _wait_until(condition: Callable) -> void:
	var waited := 0
	while not bool(condition.call()) and waited < 1200:
		_hold_ball()
		await process_frame
		waited += 1
	_hold_ball()


func _hold_ball() -> void:
	if _pin_ball.x < 0.0:
		return
	_main.set("ball_active", true)
	_main.set("ball_pos", _pin_ball)
	_main.set("ball_vel", Vector2(0.4, 0.6))


func _module(key: String) -> Object:
	return _main.call("_get_module", key)


func _geometry() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	root.size = _view
	DisplayServer.window_set_size(_view)


func _capture(label: String) -> Image:
	_geometry()
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution for " + label)
	if image != null:
		var prefix := ("%s_" % _tag) if _tag != "" else ""
		var path := ProjectSettings.globalize_path(OUTPUT + "%s%dx%d_%s.png" % [prefix, _view.x, _view.y, label])
		_expect(image.save_png(path) == OK, "save capture " + label)
		print("WEB-QA captured ", path)
	return image


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
	push_error("WEB-QA FAIL: " + message)


func _finish() -> void:
	for _frame in range(2):
		await process_frame
	if _failures.is_empty():
		print("stage2_arachne_web_shot_vulkan_qa: ok")
		quit(0)
	else:
		print("stage2_arachne_web_shot_vulkan_qa: FAILED %d" % _failures.size())
		quit(1)
