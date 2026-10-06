extends SceneTree

# 3층 환묘 연묘 · 환구전이 배경(환몽) 실창 Vulkan QA (2026-10-07).
#
# 제품 부트(한미량, 3층 연묘)에서 생산 상태(stage3_boss_skill_state 의 환구전이 상태)로 환구전이를 켜고, 제품 루프를 그대로
# 돌리며 발동 섬광·배경이 바뀌는 순간·맥박(밝음/어둠)·순간이동·끝난 뒤 걷힘을 찍는다(godot/.godot/psychoball_realm_qa/).
# 인자: --view=1920x1080 --tag=before

const MainScene := preload("res://scenes/main.tscn")
const OUTPUT := "res://.godot/psychoball_realm_qa/"

var _view := Vector2i(1920, 1080)
var _tag := ""
var _main: Node
var _registry: Object
var _failures: Array[String] = []
var _pin := Vector2(-1.0, -1.0)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("REALM-QA requires a real window")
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
	selection.set_stage(3, "dalji", false, "yeonmyo")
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
	_expect(str(_main.get("stage_boss_variant")) == "yeonmyo", "production stage 3 variant is 환묘 연묘")
	var round_state: Object = _module("round_flow_state")
	round_state.prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _registry)
	var width: float = float(_main.get("playfield_width"))
	round_state.begin_serve(Time.get_ticks_msec())
	var skill_state: Object = _module("stage3_boss_skill_state")
	var psycho: Object = skill_state.get("_psychoball_state") if skill_state != null else null
	_expect(psycho != null, "production psychoball state exists")
	if psycho == null:
		await _finish()
		return
	_pin = Vector2(width * 0.62, 380.0)
	_main.set_process(true)
	_main.set_physics_process(true)
	for _frame in range(16):
		_hold_ball()
		await process_frame
	await _capture("00_rally")
	# 발동: 생산 상태 activate(컷인은 건너뜀) → 0.12 s 히트스톱 섬광 → 환몽.
	psycho.call("activate", {"enraged_boss_active": false})
	print("REALM-QA activated hitstop=%s" % str(psycho.call("is_hitstop_active")))
	# 캡처 프레임이 길어 0.12 s 히트스톱이 지나가 버리므로, 찍기 직전에 섬광 시간을 다시 채운다.
	await _wait_frames(1)
	psycho.set("psychoball_hitstop_timer", 0.11)
	await _capture("01_activation_flash")
	for target in [8.0, 22.0]:
		await _wait_until(func() -> bool: return _realm_clock(psycho) >= target)
		await _capture("02_realm_in_%02d" % int(target))
	# 맥박: 원본 박자(35 프레임 중 앞 15 = 밝음).
	await _wait_until(func() -> bool: return fposmod(_realm_clock(psycho), 35.0) >= 3.0 and fposmod(_realm_clock(psycho), 35.0) < 8.0)
	await _capture("03_beat_on")
	await _wait_until(func() -> bool: return fposmod(_realm_clock(psycho), 35.0) >= 24.0 and fposmod(_realm_clock(psycho), 35.0) < 30.0)
	await _capture("04_beat_off")
	# 순간이동 표시(연출 필드가 있으면 직접 세운다; 판정 순간이동은 생산 난수가 정한다).
	if "teleport_age_frames" in psycho:
		psycho.set("teleport_from", Vector2(width * 0.30, 300.0))
		psycho.set("teleport_to", _pin)
		psycho.set("teleport_age_frames", 0.0)
		await _wait_frames(1)
		await _capture("05_teleport_01")
		await _wait_until(func() -> bool: return float(psycho.get("teleport_age_frames")) >= 8.0 or float(psycho.get("teleport_age_frames")) < 0.0)
		await _capture("06_teleport_08")
	await _wait_frames(30)
	await _capture("07_realm_mid")
	# 끝: 남은 시간을 거의 0 으로 → 생산 갱신이 끝내고 걷힘을 연다.
	psycho.set("overdrive_timer", 0.02)
	await _wait_until(func() -> bool: return not bool(psycho.get("overdrive_active")))
	var end_msec := Time.get_ticks_msec()
	for age in [0.06, 0.20]:
		await _wait_until(func() -> bool: return float(Time.get_ticks_msec() - end_msec) / 1000.0 >= age)
		await _capture("08_end_%03d" % int(round(age * 100.0)))
	await _wait_frames(40)
	await _capture("09_after")
	await _finish()


func _realm_clock(psycho: Object) -> float:
	if "realm_clock_frames" in psycho:
		return float(psycho.get("realm_clock_frames"))
	return float(psycho.get("psycho_bg_timer"))


func _wait_frames(count: int) -> void:
	for _frame in range(count):
		_hold_ball()
		await process_frame


func _wait_until(condition: Callable, limit: int = 1200) -> void:
	var waited := 0
	while not bool(condition.call()) and waited < limit:
		_hold_ball()
		await process_frame
		waited += 1
	_hold_ball()


func _hold_ball() -> void:
	if _pin.x < 0.0:
		return
	_main.set("ball_active", true)
	_main.set("ball_pos", _pin)
	_main.set("ball_vel", Vector2(0.0, -2.0))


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
	_hold_ball()
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution for " + label)
	if image != null:
		var prefix := ("%s_" % _tag) if _tag != "" else ""
		var path := ProjectSettings.globalize_path(OUTPUT + "%s%dx%d_%s.png" % [prefix, _view.x, _view.y, label])
		_expect(image.save_png(path) == OK, "save capture " + label)
		print("REALM-QA captured ", path)
	return image


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
	push_error("REALM-QA FAIL: " + message)


func _finish() -> void:
	for _frame in range(2):
		await process_frame
	if _failures.is_empty():
		print("stage3_psychoball_realm_vulkan_qa: ok")
		quit(0)
	else:
		print("stage3_psychoball_realm_vulkan_qa: FAILED %d" % _failures.size())
		quit(1)
