extends "res://tools/feedback22_ca_live_battle_pillar_visual_qa.gd"

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ScriptedNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const DialogueModal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const FlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const ScriptedQa := preload("res://tools/tower_scripted_event_visual_qa.gd")
const PillarLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const GuardianRail := preload("res://scripts/stages/common/lingpet_rail_card.gd")
var _fb23_output := "D:/tmp/fb23_a_qa"
var _fb23_tag := "after"
var _fb23_captures := 0
var _fb23_failed := false


class DialogueCanvas:
	extends Node2D
	var renderer: Object
	var flow: Object

	func _draw() -> void:
		renderer.draw_fullscreen_surface(self, flow, Rect2(0, 0, 760, 750))


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--fb23-output="):
			_fb23_output = argument.trim_prefix("--fb23-output=")
		if argument.begins_with("--fb23-tag="):
			_fb23_tag = argument.trim_prefix("--fb23-tag=")
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "mobile":
		push_error("FB23-A requires windowed Vulkan/mobile")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(_fb23_output)
	await _capture_selection()
	await _capture_battle()
	if _fb23_tag == "after":
		await _capture_dialogue()
	LanguageSettings.set_test_locale_override("")
	var expected_captures := 3 if _fb23_tag == "before" else 8
	if _fb23_failed or _fb23_captures != expected_captures:
		push_error("FB23-A incomplete capture set: expected=%d actual=%d" % [expected_captures, _fb23_captures])
		root.get_node("ApplicationQuitCoordinator").call("request_quit", 1)
		return
	print("feedback23_a_visual_qa: captures=%d output=%s tag=%s" % [_fb23_captures, _fb23_output, _fb23_tag])
	print("feedback23_a_visual_qa: ok")
	root.get_node("ApplicationQuitCoordinator").call("request_quit", 0)


func _capture_selection() -> void:
	var scene: PackedScene = load("res://scenes/character_select.tscn")
	for locale in ["ko", "ru"]:
		LanguageSettings.set_test_locale_override(locale)
		var viewport := SubViewport.new()
		viewport.size = Vector2i(2020, 1246)
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		var screen: Control = scene.instantiate()
		viewport.add_child(screen)
		screen.call("_select_index", 0)
		for _frame in range(160):
			screen.queue_redraw()
			await process_frame
		await _save_fb23(viewport, "a1_%s_2020x1246" % locale)
		if _fb23_tag == "after" and locale == "ko":
			# Hold the routed hover while an offscreen SubViewport has no live
			# mouse position for the screen's polling process to sample.
			screen.set_process(false)
			var icon_rects: Dictionary = screen.get("skill_icon_rects")
			if icon_rects.has(0):
				var event := InputEventMouseMotion.new()
				event.position = (icon_rects[0] as Rect2).get_center()
				screen.call("_gui_input", event)
				for _frame in range(8):
					screen.queue_redraw()
					await process_frame
				await _save_fb23(viewport, "a1_ko_tooltip_hover")
				var tooltip_rect: Rect2 = screen.get("_skill_tooltip_draw_rect")
				if not tooltip_rect.has_area():
					push_error("FB23-A hover capture must contain a drawn tooltip")
					_fb23_failed = true
			screen.set_process(true)
			viewport.size = Vector2i(900, 1200)
			screen.set("hovered_skill_index", -1)
			for _frame in range(24):
				screen.queue_redraw()
				await process_frame
			var live_preview: Control = screen.get("preview")
			if live_preview == null or not Rect2(Vector2.ZERO, Vector2(viewport.size)).encloses(live_preview.get_rect()):
				push_error("FB23-A mobile preview must complete its production resize")
				_fb23_failed = true
			await _save_fb23(viewport, "a1_ko_mobile_900x1200")
		viewport.queue_free()
		for _frame in range(8):
			await process_frame


func _capture_battle() -> void:
	LanguageSettings.set_test_locale_override("ko")
	_prepare_selection_state(1)
	var main: Node = MainScene.instantiate()
	root.add_child(main)
	# The capture owns battle preparation; do not start the unrelated full
	# boot-prewarm lane before the inherited production battle fixture is ready.
	main.set_process(false)
	main.set_physics_process(false)
	print("FB23_A_BATTLE preparing production scene")
	_set_view_geometry(Vector2i(2020, 1246))
	_prepare_battle_scene(main, 1)
	print("FB23_A_BATTLE initialized")
	var pillar: Object = _get_module(main, "stage1_pillar_scene_drawer")
	if pillar == null:
		push_error("FB23-A requires the production pillar drawer")
		_fb23_failed = true
		main.queue_free()
		return
	while not bool(pillar.call("prewarm_assets_step", Callable(main, "_get_module"), "smasher", "dalji")):
		await process_frame
	print("FB23_A_BATTLE pillar prewarm complete")
	var companion: Object = _get_module(main, "lingpet_egg_runtime")
	if companion == null:
		push_error("FB23-A rail capture requires the production guardian runtime")
		_fb23_failed = true
		main.queue_free()
		return
	companion.call("_adopt_owned_pet", main, "maribo")
	for _frame in range(24):
		await process_frame
	main.set_process(false)
	main.set_physics_process(false)
	for resolution in [Vector2i(2020, 1246), Vector2i(1456, 1086)]:
		if _fb23_tag == "before" and resolution.x != 2020:
			continue
		var geometry_ready: bool = await _enforce_view_geometry(resolution)
		if not geometry_ready:
			push_error("FB23-A window did not reach requested resolution: %s" % resolution)
			_fb23_failed = true
			main.queue_free()
			return
		for _frame in range(8):
			_request_redraw(main)
			await process_frame
		await _save_fb23(root, "a3_battle_%dx%d" % [resolution.x, resolution.y])
		if _fb23_tag == "after" and resolution.x == 2020:
			_save_rail_detail(main)
	main.queue_free()
	for _frame in range(45):
		await process_frame


func _capture_dialogue() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var event_node := EventFixture.node()
	var snapshot := event_node.begin_visit("taiji_elder", "fb23-capture", 90210, null, null, {}, {"kind": "none", "id": "", "name": "", "rng_seed": 90210})
	var modal := DialogueModal.new()
	modal.open("fb23-capture", "scripted_event", {}, event_node.build_actions("fb23-capture"))
	modal.configure_scripted_event_presentation(snapshot)
	var outside := Vector2(30, 300)
	for _click in range(2):
		modal.begin_scripted_event_dialogue_press(outside)
		if not modal.release_scripted_event_dialogue_press(outside):
			push_error("FB23-A outside click was not accepted")
			_fb23_failed = true
			viewport.queue_free()
			return
		modal.advance_scripted_event_dialogue()
	modal.advance_scripted_event_typing(5.0)
	var canvas := DialogueCanvas.new()
	canvas.renderer = FlowRenderer.new(false)
	canvas.renderer.set("_scripted_event_catalog", EventFixture.catalog())
	canvas.flow = ScriptedQa.QaFlow.new(modal)
	viewport.add_child(canvas)
	await _save_fb23(viewport, "a4_outside_click_next_line_760x750")
	viewport.queue_free()
	await process_frame


func _save_rail_detail(main: Node) -> void:
	var geometry: Dictionary = BattleViewLayout.new().build_game_layout(Vector2(root.size), 760.0, 750.0)
	var context: Dictionary = _get_module(main, "stage1_dalji_boss_skill_cooldown_state").call("get_hud_context")
	context.merge(geometry, true)
	context["view_size"] = Vector2(root.size)
	GuardianRail.append_entry(context, main.get("gameplay_modules"), "stage1_dalji_boss_skill_hud_skills", "stage1_dalji_boss_skill_hud_active")
	var layout: Dictionary = _get_module(main, "stage1_dalji_boss_skill_hud_renderer").call("build_card_layout", context)
	var stack: Rect2 = layout.get("stack_rect", Rect2())
	if not stack.has_area() or GuardianRail.build_entries(main.get("gameplay_modules")).is_empty():
		push_error("FB23-A requires the live guardian rail before detail capture")
		_fb23_failed = true
		return
	var side := ceili(maxf(stack.size.x, stack.size.y) + 16.0)
	var crop := Rect2i(Vector2i(stack.get_center()) - Vector2i(side, side) / 2, Vector2i(side, side))
	var detail := root.get_texture().get_image().get_region(crop)
	detail.convert(Image.FORMAT_RGBA8)
	detail.resize(750, 750, Image.INTERPOLATE_NEAREST)
	var output := Image.create(760, 750, false, Image.FORMAT_RGBA8)
	output.fill(Color.BLACK)
	output.blit_rect(detail, Rect2i(0, 0, 750, 750), Vector2i(5, 0))
	var path := "%s/after_a2_guardian_rail_760x750.png" % _fb23_output
	if output.save_png(path) != OK:
		push_error("FB23-A rail detail save failed")
		_fb23_failed = true
		return
	_fb23_captures += 1
	print("FB23_A_CAPTURE path=%s size=(760, 750) live_frame_crop=%s nearest_zoom=1" % [path, crop])


func _save_fb23(viewport: Viewport, label: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var capture := viewport.get_texture().get_image()
	if label.begins_with("a3_battle_"):
		var geometry: Dictionary = BattleViewLayout.new().build_game_layout(Vector2(viewport.get_visible_rect().size), 760.0, 750.0)
		var layout: Dictionary = PillarLayout.new().build_layout(geometry["game_offset"], geometry["game_size"], {"height": 750.0})
		for key in ["right_center", "boss_right_top_center"]:
			var center: Vector2 = layout[key]
			var lit := 0
			for y in range(int(center.y) - 20, int(center.y) + 20):
				for x in range(int(center.x) - 20, int(center.x) + 20):
					var pixel := capture.get_pixel(x, y)
					if pixel.s > 0.45 and pixel.v > 0.4:
						lit += 1
			if lit < 300:
				push_error("FB23-A capture missing rendered orb: %s pixels=%d" % [key, lit])
				_fb23_failed = true
			print("FB23_A_ORB_PIXELS label=%s orb=%s lit=%d" % [label, key, lit])
	var path := "%s/%s_%s.png" % [_fb23_output, _fb23_tag, label]
	if capture == null or capture.get_size() != Vector2i(viewport.get_visible_rect().size) or capture.save_png(path) != OK:
		push_error("FB23-A capture failed: %s" % path)
		_fb23_failed = true
		return
	_fb23_captures += 1
	print("FB23_A_CAPTURE path=%s size=%s" % [path, capture.get_size()])
