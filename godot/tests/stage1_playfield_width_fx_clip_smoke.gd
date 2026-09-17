extends SceneTree

const MainScene := preload("res://scenes/main.tscn")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Pillar := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
var _output := "res://.godot/pw1/captures"
var _full_bleed := false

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
		elif arg == "--full-bleed":
			_full_bleed = true
			_output = "res://.godot/pw2/captures"
		elif arg.begins_with("--tag="):
			_tag = arg.trim_prefix("--tag=")
	AudioServer.set_bus_mute(0, true)
	Flags.debug_set_vertical_slice_enabled(true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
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
	if _full_bleed and _stage == 1:
		_expect(tower.prepare_vertical_slice_combat(_main, {"registry": _main.get("gameplay_modules"), "map_seed": _map_seed}), "prepare production Tower HUD")
		_expect(tower.configure_ember_battle(_main.get("gameplay_modules"), _main), "configure production ember HUD")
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
	# PW-9(2026-09-16) 이후 1~7층 데스크톱은 모두 정책 폭(1334). 2층 레그는 더 이상 760 대조군이 아니다.
	_expect(width == Policy.width_for_stage(_stage, false), "entry policy width")
	var round_state: Object = _module("round_flow_state")
	round_state.prepare_serve_after_intro()
	_main.set("player_pos", Vector2(width * 0.5 - float(_main.get("player_paddle_width")) * 0.5, 700.0))
	# Use the production round reset, including stage-width row changes.
	_module("battle_scene_ball_update_driver").reset_ball(_main, _main.get("gameplay_modules"))
	_expect(_main.get("boss_pos").y == Policy.get_boss_lane_y(width), "production boss row follows width")
	_main.set("ball_pos", Vector2(width * 0.5, 650.0))
	_main.set("ball_prev", Vector2(width * 0.5, 650.0))
	_main.set("ball_active", false)
	await _capture("serve")
	if _stage == 1:
		var blit: SubViewport = capture.get("_blit_viewport") as SubViewport
		_expect(blit != null and blit.size == Vector2i(int(Policy.STAGE1_PLAYFIELD_WIDTH), 750), "actual GPU capture viewport is policy-width x 750")
		var produced_before: int = int(capture.get_debug_snapshot().capture_produced_count)
		_expect(capture.capture_visual(10000.0), "production asynchronous readback armed")
		for frame in range(120):
			_main.queue_redraw()
			await process_frame
			if int(capture.get_debug_snapshot().capture_produced_count) > produced_before:
				break
		var bytes: PackedByteArray = capture.get_latest_frame_for_tests()
		_expect(int(capture.get_debug_snapshot().capture_produced_count) > produced_before and bytes.size() == int(Policy.STAGE1_PLAYFIELD_WIDTH) * 750 * 4, "real GPU readback contains the complete policy-width x 750 frame")
		print("PW1_GPU_CAPTURE size=", capture_size, " bytes=", bytes.size(), " produced=", capture.get_debug_snapshot().capture_produced_count)
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var ui: Dictionary = Pillar.new().build_layout(layout.game_offset, layout.game_size, {"height": 750.0})
	var scale: float = layout.render_scale
	print("PW1_VULKAN HEAD_art stage=%d view=%s field=%s left=%f right=%f" % [
		_stage, _view, Rect2(layout.game_offset, layout.game_size),
		ui.left_center.x - 141.0 * scale, ui.right_center.x + ui.orb_radius])
	if _full_bleed and _stage == 1:
		_log_full_bleed_geometry(layout, ui)
	if _stage == 2 or _variant == "sanjeok":
		await _finish()
		return
	round_state.begin_serve(0)
	_main.set("ball_active", true)
	_main.set("ball_pos", Vector2(width - 50.0, 375))
	_main.set("ball_prev", Vector2(width - 50.0, 375))
	var idle := await _capture("rally")
	var impact: Object = _module("impact_effects")
	impact.spawn_wall_impact(Vector2(width, 375), "right", 35.0)
	var lit := await _capture("wall_flash")
	var bright := 0
	if idle != null and lit != null:
		for y in range(int(layout.game_offset.y + 345.0 * scale), int(layout.game_offset.y + 405.0 * scale)):
			for x in range(int(layout.game_offset.x + (width - 35.0) * scale), int(layout.game_offset.x + (width - 1.0) * scale)):
				var a := idle.get_pixel(x, y)
				var b := lit.get_pixel(x, y)
				if b.get_luminance() - a.get_luminance() > 0.025:
					bright += 1
	_expect(bright > 25, "right extension wall FX lights actual framebuffer")
	print("PW1_FX new_right_region bright_pixels=", bright)
	impact.clear_all()
	if not _full_bleed:
		_expect(tower.prepare_vertical_slice_combat(_main, {"registry": _main.get("gameplay_modules"), "map_seed": _map_seed}), "prepare Tower victory")
	_module("match_score_state").force_score(7, 0)
	var loot: Object = _module("victory_loot_phase_state")
	var started := bool(loot.start(_main, _main.get("gameplay_modules"), 7, 0, Callable()))
	_expect(started, "production victory loot starts")
	_expect(str(tower.get_phase_name()) == "COMBAT", "loot remains COMBAT")
	_expect(Policy.get_width(_main) == Policy.STAGE1_PLAYFIELD_WIDTH, "loot retains width")
	await _capture("victory_loot")
	loot.reset()
	await _capture("route_before")
	tower.set("_phase", 2)
	tower.set("_active", true)
	await _capture("route_after")
	_expect(Policy.get_width(_main) == Policy.STAGE1_PLAYFIELD_WIDTH, "draw entry retains ROUTE_AIM width")
	await _finish()

func _log_full_bleed_geometry(layout: Dictionary, ui: Dictionary) -> void:
	var registry: Object = _main.get("gameplay_modules")
	var context: Dictionary = _module("battle_draw_context").build_pillar_scene_context(_main, Vector2(_view), layout, 0.35)
	var drawer: Object = _module("stage1_pillar_scene_drawer").hud_scene_drawer
	drawer.prepare_top_bar_currency(context, registry, layout.game_offset, layout.game_size)
	_expect(context.has("top_bar_currency_rect"), "production wide currency uses inside plaque")
	drawer._sync_boss_card_avoid_rect_for_boss_hud(context, registry, layout.game_offset, layout.game_size)
	var prefix := "stage1_pododaejang" if _variant == "sanjeok" else "stage1_dalji"
	var cooldown: Object = _module(prefix + "_boss_skill_cooldown_state")
	context.merge(cooldown.get_hud_context(), true)
	var cards: Dictionary = _module(prefix + "_boss_skill_hud_renderer").build_card_layout(context)
	var tray := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd").get_tray_rect(cards.get("stack_rect", Rect2()), context)
	var items: Dictionary = _module("active_item_hud_layout").build_layout(Vector2(_view), layout.game_offset, layout.game_size, Policy.get_width(_main), 3, 3)
	var anchors := Pillar.get_field_anchors(Policy.get_width(_main), 750.0, "smasher")
	var skills: Array = []
	for center: Vector2 in anchors.skill_orb_centers:
		var screen: Vector2 = layout.game_offset + center * float(layout.render_scale)
		skills.append(_rect_data(Rect2(screen - Vector2.ONE * 24.0 * float(layout.render_scale), Vector2.ONE * 48.0 * float(layout.render_scale))))
	var gauge := Rect2(ui.left_center - Vector2.ONE * float(ui.orb_radius), Vector2.ONE * float(ui.orb_radius) * 2.0)
	var dash := Rect2(ui.right_center - Vector2.ONE * float(ui.orb_radius), gauge.size)
	var boss := Rect2(ui.boss_right_top_center - Vector2.ONE * float(ui.orb_radius), gauge.size)
	var boss_frame := _boss_orb_visible_frame(ui.boss_dash_rect)
	var report := {
		"view": [_view.x, _view.y], "field": _rect_data(Rect2(layout.game_offset, layout.game_size)),
		"gauge": _rect_data(gauge), "player_dash": _rect_data(dash), "boss_orb": _rect_data(boss),
		"skill_orbs": skills, "item_tray": _rect_data(items.main_box_rect), "boss_card_tray": _rect_data(tray),
		"currency_rect": _rect_data(context.get("top_bar_currency_rect", Rect2())), "boss_card_top_limit": context.get("boss_skill_card_top_limit"),
		"boss_orb_frame": _rect_data(boss_frame), "boss_orb_texture_quad": _rect_data(ui.boss_dash_rect),
		"boss_pos": [_main.get("boss_pos").x, _main.get("boss_pos").y],
	}
	var chrome: Dictionary = _module("scoreboard_renderer").get_top_bar_layout()
	_expect(not chrome.is_empty(), "production top bar visible in full bleed")
	var row_draws: int = int(_module("scoreboard_renderer").top_mini_renderer.last_ember_row_draw_count)
	_expect(row_draws > 0, "production ember row visible at zero margin")
	report["ember_row_draws"] = row_draws
	if not chrome.is_empty():
		var boss_hitbox := Rect2(layout.game_offset + (_main.get("boss_pos") as Vector2) * float(layout.render_scale), Vector2(float(_main.get("boss_paddle_width")), float(_main.get("boss_hitbox_height"))) * float(layout.render_scale))
		report["top_bar_board"] = _rect_data(chrome.board_rect)
		report["boss_occluded_height_px"] = boss_hitbox.intersection(chrome.board_rect).size.y
		var currency: Rect2 = context.get("top_bar_currency_rect", Rect2())
		report["top_bar"] = {"board_rect": _rect_data(chrome.board_rect), "currency_rect": _rect_data(currency)}
		report["boss_card_top_bar_overlap_px2"] = _overlap_area(tray, chrome.board_rect) + _overlap_area(tray, currency)
		report["boss_orb_top_bar_overlap_px2"] = _overlap_area(boss_frame, chrome.board_rect) + _overlap_area(boss_frame, currency)
		var regions: Array = []
		for region: Dictionary in chrome.get("regions", []):
			var rect: Rect2 = region.rect
			regions.append(_rect_data(rect))
			report.boss_card_top_bar_overlap_px2 += _overlap_area(tray, rect)
			report.boss_orb_top_bar_overlap_px2 += _overlap_area(boss_frame, rect)
			report.boss_occluded_height_px = maxf(report.boss_occluded_height_px, boss_hitbox.intersection(rect).size.y if boss_hitbox.intersects(rect) else 0.0)
		report.top_bar["regions"] = regions
		_expect(report.boss_occluded_height_px == 0.0, "boss hitbox is not occluded by top bar")
		_expect(report.boss_card_top_bar_overlap_px2 == 0.0, "boss tray clears board and currency")
		_expect(report.boss_orb_top_bar_overlap_px2 == 0.0, "boss orb full frame clears board and currency")
	var path := _output.path_join("%s_%s_%dx%d_geometry.json" % [_tag, _variant, _view.x, _view.y])
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	print("PW2_GEOMETRY ", JSON.stringify(report))

func _overlap_area(a: Rect2, b: Rect2) -> float:
	return a.intersection(b).get_area() if a.intersects(b) else 0.0

func _boss_orb_visible_frame(quad: Rect2) -> Rect2:
	# QA-only scan of the authored grid. Ignore sub-16/255 compression dust,
	# while including the visible upper ornament in every boss state.
	var texture: Texture2D = load(preload("res://scripts/resources/battle_core_texture_paths.gd").DASH_ORB_STATE_ATLAS_TEXTURE_PATH)
	_expect(texture != null, "production boss orb atlas exists")
	if texture == null:
		return quad
	var atlas := texture.get_image()
	if atlas.is_compressed():
		_expect(atlas.decompress() == OK, "decode boss atlas for alpha-bound proof")
	var used := Rect2i()
	var body := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
	var cell_size: Vector2i = body.STATE_ATLAS_CELL_SIZE
	for column in range(body.STATE_ATLAS_COLUMNS):
		var cell := atlas.get_region(Rect2i(Vector2i(column, body.STATE_ATLAS_BOSS_ROW) * cell_size, cell_size))
		var bounds := Rect2i()
		for y in range(cell_size.y):
			for x in range(cell_size.x):
				if cell.get_pixel(x, y).a > 16.0 / 255.0:
					var pixel := Rect2i(x, y, 1, 1)
					bounds = bounds.merge(pixel) if bounds.has_area() else pixel
		used = used.merge(bounds) if used.has_area() else bounds
	_expect(used.has_area(), "boss frame alpha proof is nonempty")
	return Rect2(quad.position + Vector2(used.position) / Vector2(cell_size) * quad.size, Vector2(used.size) / Vector2(cell_size) * quad.size)

func _rect_data(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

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
		var path := _output.path_join("%s_stage%d_%dx%d_%s.png" % [_tag + "_" + _variant, _stage, _view.x, _view.y, label])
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
		if _full_bleed:
			root.get_node("ApplicationQuitCoordinator").request_quit(0)
		else:
			quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		if _full_bleed:
			root.get_node("ApplicationQuitCoordinator").request_quit(1)
		else:
			quit(1)
