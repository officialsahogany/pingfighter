extends SceneTree

const MainScene := preload("res://scenes/main.tscn")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Pillar := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const OUTPUT := "res://.godot/pw1/captures"

var _main: Node
var _view := Vector2i(2020, 1246)
var _stage := 1
var _tag := "candidate"
var _variant := "dalji"
var _map_seed := 1234
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("stage1_playfield_width_fx_clip_smoke: ok pixel=NOT_RUN headless; use Vulkan wrapper")
		quit(0)
		return
	_expect(RenderingServer.get_rendering_device() != null, "Vulkan device required")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--view="):
			var parts := arg.trim_prefix("--view=").split("x")
			_view = Vector2i(int(parts[0]), int(parts[1]))
		elif arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--variant="):
			_variant = arg.trim_prefix("--variant=")
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	AudioServer.set_bus_mute(0, true)
	Flags.debug_set_vertical_slice_enabled(true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_stage(_stage)
	selection.set_stage1_boss_variant("dalji")
	var boss_registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd").new()
	for candidate_seed in range(1, 513):
		var slots: Array = boss_registry.get_seeded_floor_slots(1, candidate_seed)
		if not slots.is_empty() and str(slots[0].get("variant", "")) == ("podo" if _variant == "sanjeok" else "dalji"):
			_map_seed = candidate_seed
			break
	selection.debug_set_tower_map_seed(_map_seed)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	_geometry()
	_main = MainScene.instantiate()
	root.add_child(_main)
	create_timer(240.0).timeout.connect(func(): quit(2))
	var ready := false
	for frame in range(7200):
		_geometry()
		await process_frame
		var warm: Object = _module("battle_boot_warmup_controller")
		if warm != null and warm.is_finished():
			ready = true
			break
		if frame % 600 == 0:
			print("PW1_VULKAN prewarm frame=", frame)
	_expect(ready, "production boot prewarm completed")
	if not ready:
		await _finish()
		return
	_main.set_process(false)
	_main.set_physics_process(false)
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
	tower.set("_map_overlay_active", false)
	tower.set("_map_overlay_closing", false)
	tower.set("_active", false)
	tower.set("_phase", 0)
	if _variant == "sanjeok" and _stage == 1:
		var catalog := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
		tower.set_event_combat_encounter_resolver(Callable(catalog, "resolve"))
		tower.set("_current_node_id", "pw1_sanjeok")
		tower.get("_scripted_event_node").set("_visits_by_node_id", {"pw1_sanjeok": {"combat": {"status": "in_combat", "encounter_id": "sanjeok"}}})
		_module("battle_scene_match_event_driver").apply_tower_encounter_identity(_main, catalog.resolve("sanjeok"))
		_expect(tower.get_event_combat_presentation_encounter().get("encounter_id") == "sanjeok", "Sanjeok production presentation identity")
	var width := Policy.get_width(_main)
	if _stage == 1:
		_expect(str(_main.get("stage1_boss_variant")) == ("podo" if _variant == "sanjeok" else "dalji"), "requested boss identity")
	var capture: Object = _module("victory_highlight_frame_capture_state")
	var capture_size: Vector2i = capture.get_capture_size() if capture.has_method("get_capture_size") else capture.CAPTURE_SIZE
	_expect(capture_size == Vector2i(int(width), 750), "Vulkan capture target follows width")
	_expect(width == (1000.0 if _stage == 1 else 760.0), "entry policy width")
	var round_state: Object = _module("round_flow_state")
	round_state.prepare_serve_after_intro()
	_main.set("player_pos", Vector2(width * 0.5 - float(_main.get("player_paddle_width")) * 0.5, 700.0))
	_main.set("boss_pos", Vector2(width * 0.5 - float(_main.get("boss_paddle_width")) * 0.5, 25.0))
	_main.set("ball_pos", Vector2(width * 0.5, 650.0))
	_main.set("ball_prev", Vector2(width * 0.5, 650.0))
	_main.set("ball_active", false)
	await _capture("serve")
	if _stage == 1:
		var blit: SubViewport = capture.get("_blit_viewport") as SubViewport
		_expect(blit != null and blit.size == Vector2i(1000, 750), "actual GPU capture viewport is 1000x750")
		var produced_before: int = int(capture.get_debug_snapshot().capture_produced_count)
		_expect(capture.capture_visual(10000.0), "production asynchronous readback armed")
		for frame in range(120):
			_main.queue_redraw()
			await process_frame
			if int(capture.get_debug_snapshot().capture_produced_count) > produced_before:
				break
		var bytes: PackedByteArray = capture.get_latest_frame_for_tests()
		_expect(int(capture.get_debug_snapshot().capture_produced_count) > produced_before and bytes.size() == 1000 * 750 * 4, "real GPU readback contains the complete 1000x750 frame")
		print("PW1_GPU_CAPTURE size=", capture_size, " bytes=", bytes.size(), " produced=", capture.get_debug_snapshot().capture_produced_count)
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var ui: Dictionary = Pillar.new().build_layout(layout.game_offset, layout.game_size, {"height": 750.0})
	var scale: float = layout.render_scale
	print("PW1_VULKAN HEAD_art stage=%d view=%s field=%s left=%f right=%f" % [
		_stage, _view, Rect2(layout.game_offset, layout.game_size),
		ui.left_center.x - 141.0 * scale, ui.right_center.x + ui.orb_radius])
	if _stage == 2 or _variant == "sanjeok":
		await _finish()
		return
	round_state.begin_serve(0)
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(950, 375))
	_main.set("ball_prev", Vector2(950, 375))
	var idle := await _capture("rally")
	var impact: Object = _module("impact_effects")
	impact.spawn_wall_impact(Vector2(width, 375), "right", 35.0)
	var lit := await _capture("wall_flash")
	var bright := 0
	if idle != null and lit != null:
		for y in range(int(layout.game_offset.y + 345.0 * scale), int(layout.game_offset.y + 405.0 * scale)):
			for x in range(int(layout.game_offset.x + 965.0 * scale), int(layout.game_offset.x + 999.0 * scale)):
				var a := idle.get_pixel(x, y)
				var b := lit.get_pixel(x, y)
				if b.get_luminance() - a.get_luminance() > 0.025:
					bright += 1
	_expect(bright > 25, "right extension wall FX lights actual framebuffer")
	print("PW1_FX new_right_region bright_pixels=", bright)
	impact.clear_all()
	_expect(tower.prepare_vertical_slice_combat(_main, {"registry": _main.get("gameplay_modules"), "map_seed": _map_seed}), "prepare Tower victory")
	_module("match_score_state").force_score(7, 0)
	var loot: Object = _module("victory_loot_phase_state")
	var started := bool(loot.start(_main, _main.get("gameplay_modules"), 7, 0, Callable()))
	_expect(started, "production victory loot starts")
	_expect(str(tower.get_phase_name()) == "COMBAT", "loot remains COMBAT")
	_expect(Policy.get_width(_main) == 1000.0, "loot retains width")
	await _capture("victory_loot")
	loot.reset()
	await _capture("route_before")
	tower.set("_phase", 2)
	tower.set("_active", true)
	await _capture("route_after")
	_expect(Policy.get_width(_main) == 760.0, "draw entry demotes ROUTE_AIM")
	await _finish()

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
	for frame in range(4):
		_main.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	_expect(DisplayServer.window_get_size() == _view, "actual window resolution")
	var image: Image = root.get_texture().get_image()
	_expect(image != null and image.get_size() == _view, "framebuffer resolution")
	if image != null:
		var path := OUTPUT.path_join("%s_stage%d_%dx%d_%s.png" % [_tag + "_" + _variant, _stage, _view.x, _view.y, label])
		_expect(image.save_png(ProjectSettings.globalize_path(path)) == OK, "save capture")
		print("PW1_CAPTURE ", path)
	return image

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	if _main != null:
		# Retire modules while their detached hosts can still leave the tree.
		_main.call("_exit_tree")
		_main.set("gameplay_modules", null)
		_main.queue_free()
	for frame in range(45):
		await process_frame
	if _failures.is_empty():
		print("stage1_playfield_width_fx_clip_smoke: ok Vulkan HEAD_art")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
