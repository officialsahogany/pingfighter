extends SceneTree

# 산왕호령(잔나몽 수호령 monkeyring_wild_roar) 실창 Vulkan QA (2026-10-06).
#
# 제품 부트(한미량, 기본 1층, 풀블리드)에서 잔나몽을 동행시키고, 공을 수호령 반경 안으로 내려오게 둔 채 생산 스킬 호스트
# (lingpet_skill_runtime_host.launch)로 산왕호령을 발동한다. 그 뒤로는 제품 루프(process + physics)를 그대로 돌리며
# 연출 시각(발동 뒤 초)마다 캡처한다(godot/.godot/wild_roar_qa/). 이전 연출(즉시 그리기)과 새 연출 모두에서 돈다:
# 새 연출이면 같은 프레임에서 호스트를 켠/끈 쌍을 찍어
#   - 전장 밖(좌우 기둥·위아래 띠) 화소 변화 = 0 (클립, GRT-045/046),
#   - 전장 안 화소 변화 > 0 (연출이 실제로 그려진다),
#   - 충격파(화면 읽기) 하나만 켠 쌍에서 파면 띠 화소가 움직인다(왜곡이 실제로 걸린다)
# 를 판정하고, 이전 연출이면 캡처만 남긴다(비교판용).
# 인자: --view=1920x1080 --stage=1 --tag=after --level=1 --mirror=0

const MainScene := preload("res://scenes/main.tscn")
const OUTPUT := "res://.godot/wild_roar_qa/"
const SKILL_ID := "monkeyring_wild_roar"
const CAPTURE_TIMES := [0.03, 0.08, 0.14, 0.22, 0.30, 0.40, 0.55, 0.75, 1.00, 1.40]
const DIFF_TIME := 0.12
const GROUND_Y := 690.0
const CHANGE_DELTA := 0.06

var _view := Vector2i(1920, 1080)
var _stage := 1
var _tag := ""
var _level := 1
var _main: Node
var _registry: Object
var _failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("ROAR-QA requires a real window")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
		elif arg.begins_with("--level="):
			_level = clampi(int(arg.trim_prefix("--level=")), 1, 3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	AudioServer.set_bus_mute(0, true)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage)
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
	print("ROAR-QA production boot ready stage=%d level=%d" % [_stage, _level])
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
	var runtime: Object = _module("lingpet_egg_runtime")
	_expect(runtime != null, "production lingpet runtime exists")
	if runtime == null:
		await _finish()
		return
	_expect(bool(runtime.debug_grant_and_activate_pet("monkeyring", _main, false, SKILL_ID, "", _registry, _level)), "fixture: 잔나몽 joins with 산왕호령")
	runtime.set("_state", "companion")
	runtime.set("_guardian_stowed", false)
	runtime.get("_guardian_run_state").set_duration_pool_for_tests(30.0, 60.0)
	var width: float = float(_main.get("playfield_width"))
	var body := Vector2(width * 0.40, GROUND_Y)
	runtime.get("_companion_motion_coordinator").set_position(body)
	# 자동 시전이 끼어들지 않게 슬롯 재사용 대기를 길게 둔다(QA 가 직접 발동한다).
	for state in runtime.get("_companion_skill_states"):
		state.cooldown = 999.0
	round_state.begin_serve(Time.get_ticks_msec())
	_main.set("ball_active", true)
	_main.set("ball_pos", body + Vector2(46.0, -128.0))
	_main.set("ball_vel", Vector2(1.6, 9.0))
	_main.set("player_pos", Vector2(width * 0.72, float(_main.get("player_pos").y)))
	for _frame in range(16):
		_geometry()
		_main.queue_redraw()
		await process_frame
	var layout: Dictionary = _module("battle_view_layout").build_game_layout(Vector2(_view), width, 750.0)
	var offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var scale: float = float(layout.get("render_scale", 1.0))
	var to_fb: Transform2D = root.get_final_transform()
	var field_fb := Rect2(to_fb * offset, to_fb.basis_xform(Vector2(width, 750.0) * scale))
	await _capture("00_rally")
	var host_runtime: Object = runtime.get("_skill_runtime_host")
	_expect(bool(host_runtime.launch(SKILL_ID, body, _main, {"registry": _registry, "active_skill_level": _level})), "production skill host launched 산왕호령")
	var skill: Object = host_runtime.call("_get_wild_roar_skill")
	var snap: Dictionary = skill.get_snapshot()
	print("ROAR-QA launch result=%s radius=%.1f boost=%.2f speed=%.1f->%.1f" % [
		str(snap.get("wild_roar_last_result", "")),
		float(snap.get("wild_roar_radius", 0.0)),
		float(snap.get("wild_roar_last_boost_multiplier", 0.0)),
		float(snap.get("wild_roar_last_ball_speed_pre", 0.0)),
		float(snap.get("wild_roar_last_ball_speed_after", 0.0)),
	])
	_expect(str(snap.get("wild_roar_last_result", "")) == "reflected", "the roar reflects the ball inside its radius")
	var renderer: Object = skill.get("_renderer")
	var host: Node = renderer.call("get_host") if renderer != null and renderer.has_method("get_host") else null
	var duration: float = float(snap.get("wild_roar_vfx_seconds", 1.8))
	var diff_done := false
	_main.set_process(true)
	_main.set_physics_process(true)
	for index in CAPTURE_TIMES.size():
		var target: float = CAPTURE_TIMES[index]
		if not diff_done and target > DIFF_TIME:
			await _wait_elapsed(skill, duration, DIFF_TIME)
			if host != null:
				await _differential(host, field_fb)
			else:
				print("ROAR-QA differential NOT_RUN (immediate-draw renderer, no FX host)")
			diff_done = true
		await _wait_elapsed(skill, duration, target)
		var status: Dictionary = host.call("get_debug_status") if host != null and host.has_method("get_debug_status") else {}
		print("ROAR-QA t=%.2f vfx_timer=%.3f path=%s draws=%s syncs=%s skill_visible=%s pf=%d phys=%d host=%s" % [
			_elapsed(skill, duration), float(skill.get("_vfx_timer")),
			str(renderer.get("last_path")) if renderer != null else "",
			str(renderer.get("draw_call_count")) if renderer != null else "",
			str(renderer.get("host_sync_count")) if renderer != null else "",
			str(skill.has_visible_effects()), Engine.get_process_frames(), Engine.get_physics_frames(),
			JSON.stringify(status)])
		if host != null and index <= 2:
			_print_host_chain(host)
		await _capture("%02d_t%03d" % [index + 1, int(round(target * 100.0))])
	_main.set_process(false)
	_main.set_physics_process(false)
	await _finish()


func _differential(host: Node, field_fb: Rect2) -> void:
	_main.set_process(false)
	_main.set_physics_process(false)
	if host.has_method("set_frozen_for_tests"):
		host.call("set_frozen_for_tests", true)
	for _frame in range(2):
		await process_frame
	var status: Dictionary = host.call("get_debug_status")
	_expect(bool(status.get("visible", false)) and not bool(status.get("stalled", true)), "the host is visible on the frozen QA frame (%s)" % JSON.stringify(status))
	var on: Image = await _capture("diff_on")
	host.call("set_layers_visible_for_tests", false, false)
	var off: Image = await _capture("diff_off")
	host.call("set_layers_visible_for_tests", true, false)
	var wave_only: Image = await _capture("diff_wave_only")
	host.call("set_layers_visible_for_tests", false, false)
	var off_again: Image = await _capture("diff_off_again")
	host.call("set_layers_visible_for_tests", true, true)
	if host.has_method("set_frozen_for_tests"):
		host.call("set_frozen_for_tests", false)
	# 끈 화면 두 장이 같은 화소만 센다(HUD 셰이더 등 다른 애니메이션은 판정에서 뺀다).
	var stable := _stable_mask(off, off_again)
	var view_rect := Rect2(Vector2.ZERO, Vector2(_view))
	var inside := _count_changed(on, off, field_fb.grow(-2.0), true, Rect2(), stable)
	var leak := _count_changed(on, off, field_fb.grow(2.0), false, view_rect, stable)
	var wave := _count_changed(wave_only, off, field_fb.grow(-2.0), true, Rect2(), stable)
	var wave_leak := _count_changed(wave_only, off, field_fb.grow(2.0), false, view_rect, stable)
	var unstable := _count_changed(off, off_again, view_rect, true)
	print("ROAR-QA differential inside=%d leak=%d wave=%d wave_leak=%d unstable=%d field_fb=%s status=%s" % [inside, leak, wave, wave_leak, unstable, str(field_fb), JSON.stringify(status)])
	_expect(inside > 2000, "the roar draws inside the playfield (%d px)" % inside)
	_expect(leak == 0, "nothing leaks outside the playfield (%d px)" % leak)
	_expect(wave > 300, "the shockwave alone displaces the scene along its front (%d px)" % wave)
	_expect(wave_leak == 0, "the shockwave never reads or writes outside the playfield (%d px)" % wave_leak)
	_main.set_process(true)
	_main.set_physics_process(true)


func _print_host_chain(host: Node) -> void:
	var node: Node = host
	var chain: Array[String] = []
	while node != null:
		var item := node as CanvasItem
		if item != null:
			chain.append("%s<%s> vis=%s in_tree_vis=%s z=%d rel=%s pos=%s" % [node.name, node.get_class(), str(item.visible), str(item.is_visible_in_tree()), item.z_index, str(item.z_as_relative), str(item.get_global_transform())])
		else:
			chain.append("%s<%s>" % [node.name, node.get_class()])
		node = node.get_parent()
	print("ROAR-QA chain ", " | ".join(chain))


func _wait_elapsed(skill: Object, duration: float, target: float) -> void:
	var waited := 0
	while _elapsed(skill, duration) < target and float(skill.get("_vfx_timer")) > 0.0 and waited < 2400:
		await process_frame
		waited += 1


func _elapsed(skill: Object, duration: float) -> float:
	return duration - float(skill.get("_vfx_timer"))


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
		var path := ProjectSettings.globalize_path(OUTPUT + "%s%dx%d_s%d_l%d_%s.png" % [prefix, _view.x, _view.y, _stage, _level, label])
		_expect(image.save_png(path) == OK, "save capture " + label)
		print("ROAR-QA captured ", path)
	return image


func _stable_mask(a: Image, b: Image) -> PackedByteArray:
	var mask := PackedByteArray()
	if a == null or b == null:
		return mask
	var width: int = mini(a.get_width(), b.get_width())
	var height: int = mini(a.get_height(), b.get_height())
	mask.resize(width * height)
	for y in height:
		for x in width:
			var p: Color = a.get_pixel(x, y)
			var q: Color = b.get_pixel(x, y)
			mask[y * width + x] = 1 if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) <= CHANGE_DELTA else 0
	return mask


# inside=true: rect 안 변화 화소 수. inside=false: bounds 안에서 rect 밖 변화 화소 수. stable 이 있으면 그 화소만 센다.
func _count_changed(a: Image, b: Image, rect: Rect2, inside: bool, bounds: Rect2 = Rect2(), stable: PackedByteArray = PackedByteArray()) -> int:
	if a == null or b == null:
		return -1
	var width: int = mini(a.get_width(), b.get_width())
	var height: int = mini(a.get_height(), b.get_height())
	var use_mask := stable.size() == width * height
	var area := rect if inside else bounds
	var count := 0
	for y in range(clampi(int(area.position.y), 0, height), clampi(int(ceil(area.end.y)), 0, height)):
		for x in range(clampi(int(area.position.x), 0, width), clampi(int(ceil(area.end.x)), 0, width)):
			if not inside and rect.has_point(Vector2(x, y)):
				continue
			if use_mask and stable[y * width + x] == 0:
				continue
			var p: Color = a.get_pixel(x, y)
			var q: Color = b.get_pixel(x, y)
			if absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) > CHANGE_DELTA:
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures.append(message)
	push_error("ROAR-QA FAIL: " + message)


func _finish() -> void:
	for _frame in range(2):
		await process_frame
	if _failures.is_empty():
		print("lingpet_wild_roar_vulkan_qa: ok")
		quit(0)
	else:
		print("lingpet_wild_roar_vulkan_qa: FAILED %d" % _failures.size())
		quit(1)
