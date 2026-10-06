extends SceneTree

# 세린 무영발·연환무영각 벽 타기 로프 연출 실창 Vulkan QA (2026-10-06).
#
# 제품 부트(세린, 1층)에서 무영발 창을 열고 생산 입력(ui_down 눌림)으로 무영발을 일으킨 뒤, 제품 루프를 그대로 돌리며
# 벽으로 뛰기(로프)·벽 붙기·돌진을 찍는다(godot/.godot/viper_rope_qa/). 이어서 연환무영각 창을 열고 같은 방식으로 찍는다.
# 인자: --view=1920x1080 --tag=before

const MainScene := preload("res://scenes/main.tscn")
const OUTPUT := "res://.godot/viper_rope_qa/"
const JUMP_PROGRESS := [0.15, 0.30, 0.45, 0.80]

var _view := Vector2i(1920, 1080)
var _tag := ""
var _main: Node
var _registry: Object
var _failures: Array[String] = []
var _ball_x_ratio := 0.72


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("ROPE-QA requires a real window")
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
	selection.set_character({"id": "viper", "runtime_id": "viper", "name": "세린"})
	selection.set_stage(1)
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
	var round_state: Object = _module("round_flow_state")
	round_state.prepare_serve_after_intro()
	_module("battle_scene_ball_update_driver").reset_ball(_main, _registry)
	var width: float = float(_main.get("playfield_width"))
	round_state.begin_serve(Time.get_ticks_msec())
	var runtime: Object = _module("viper_skill_runtime")
	var skill_config: Object = _module("viper_skill_config")
	_expect(runtime != null and skill_config != null, "production viper runtime and skill config exist")
	if runtime == null or skill_config == null:
		await _finish()
		return
	for skill_name in ["marshal_kick", "phantom_kick"]:
		if not skill_config.is_skill_equipped(skill_name):
			skill_config.get("equipped_skills").append(skill_name)
	_main.set("player_pos", Vector2(width * 0.30, float(_main.get("player_pos").y)))
	_main.set_process(true)
	_main.set_physics_process(true)
	for _frame in range(16):
		_geometry()
		await process_frame
	await _capture("00_rally")
	await _kick(runtime, "marshal", width, 0.72)
	await _kick(runtime, "phantom", width, 0.72)
	# 오른쪽 벽(왼쪽 아래 스킬 바퀴 HUD 에 안 가리는 쪽).
	_main.set("player_pos", Vector2(width * 0.55, float(_main.get("player_pos").y)))
	await _kick(runtime, "right", width, 0.25)
	await _finish()


# 공을 반대편 높이 띄워 두고 창을 연 뒤 ui_down 을 눌러 생산 활성화 경로로 발동한다. 단계마다 찍는다.
func _kick(runtime: Object, label: String, width: float, ball_x_ratio: float) -> void:
	await _wait_until(func() -> bool: return not bool(runtime.get("marshal_active")), 600)
	_ball_x_ratio = ball_x_ratio
	_main.set("special_gauge", 999.0)
	# 앞 발동의 재사용 대기를 비운다(같은 판에서 무영발을 여러 번 찍는다).
	var skill_state: Object = _module("viper_skill_state")
	if skill_state != null:
		skill_state.refund_skill_cooldown("marshal_kick")
		skill_state.refund_skill_cooldown("phantom_kick")
	_hold_ball(width)
	if label != "phantom":
		runtime.set("marshal_ready", true)
		runtime.set("marshal_ready_frames", 600.0)
	else:
		runtime.set("double_marshal_ready", true)
		runtime.set("double_marshal_ready_frames", 600.0)
	await physics_frame
	Input.action_press("ui_down")
	await _wait_until(func() -> bool: return bool(runtime.get("marshal_active")), 30)
	Input.action_release("ui_down")
	_expect(bool(runtime.get("marshal_active")), "%s started through the production input path" % label)
	if not bool(runtime.get("marshal_active")):
		return
	print("ROPE-QA %s start=%s wall=%s double=%s" % [label, str(runtime.get("marshal_start_pos")), str(runtime.get("marshal_wall_pos")), str(runtime.get("marshal_is_double"))])
	var jump_frames := 24.72
	for progress in JUMP_PROGRESS:
		await _wait_until(func() -> bool: return int(runtime.get("marshal_phase")) != 0 or float(runtime.get("marshal_phase_frames")) >= jump_frames * progress)
		_hold_ball(width)
		print("ROPE-QA %s phase=%d frames=%.1f lines=%d" % [label, int(runtime.get("marshal_phase")), float(runtime.get("marshal_phase_frames")), (runtime.get("marshal_web_lines") as Array).size()])
		await _capture("%s_jump_%03d" % [label, int(round(progress * 100.0))])
	await _wait_until(func() -> bool: return int(runtime.get("marshal_phase")) in [1, 6] and float(runtime.get("marshal_phase_frames")) >= 6.0 or int(runtime.get("marshal_phase")) in [2, 3, 4])
	await _capture("%s_cling" % label)
	await _wait_until(func() -> bool: return int(runtime.get("marshal_phase")) == 2 and float(runtime.get("marshal_phase_frames")) >= 8.0 or not bool(runtime.get("marshal_active")) or int(runtime.get("marshal_phase")) == 4)
	await _capture("%s_charge" % label)


func _hold_ball(width: float) -> void:
	_main.set("ball_active", true)
	_main.set("ball_vel", Vector2(0.0, 0.0))
	_main.set("ball_pos", Vector2(width * _ball_x_ratio, 300.0))


func _wait_until(condition: Callable, limit: int = 1200) -> void:
	var waited := 0
	while not bool(condition.call()) and waited < limit:
		await process_frame
		waited += 1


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
		print("ROPE-QA captured ", path)
	return image


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
	push_error("ROPE-QA FAIL: " + message)


func _finish() -> void:
	Input.action_release("ui_down")
	for _frame in range(2):
		await process_frame
	if _failures.is_empty():
		print("viper_marshal_rope_vulkan_qa: ok")
		quit(0)
	else:
		print("viper_marshal_rope_vulkan_qa: FAILED %d" % _failures.size())
		quit(1)
