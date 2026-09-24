extends SceneTree

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")

const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const Modal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const FlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const ScriptedNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const SpringAssets := preload("res://scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd")
const CardRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Localization := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const OUTPUT_DIR := "res://.godot/codex_captures/ui007_rev1"
const SURFACES := ["shop", "fallen_monk", "spring_menu", "spring_back", "spring_confirm", "scripted_event", "ending"]


class ProbeFlow:
	extends FlowOwner
	var modal := Modal.new()
	var context: Dictionary = {}
	var ending := false

	func is_active() -> bool:
		return true

	func get_phase_name() -> String:
		return "ENDING_CHOICE" if ending else "NODE_MODAL"

	func get_node_modal_view_model(view_size: Vector2 = Vector2(760, 750)) -> Dictionary:
		return modal.build_view_model(view_size)

	func get_node_modal_kind() -> String:
		return str(modal.build_view_model().get("node_kind", ""))

	func is_node_modal_render_context_ready() -> bool:
		return true

	func get_node_modal_render_context() -> Dictionary:
		return context


class ProbeCanvas:
	extends Node2D
	var renderer: Object
	var flow: Object
	var view_size := Vector2(760, 750)
	var draw_count := 0
	var page_probe := false

	func _draw() -> void:
		draw_count += 1
		if page_probe:
			var drawer: Object = renderer.get("_campfire_unified_button_drawer")
			drawer.draw_chrome(self, Rect2(60, 60, 40, 34), true, false, false, false, true)
			draw_string(ThemeDB.fallback_font, Vector2(60, 85), "›", HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color.WHITE)
			return
		if flow.ending:
			var scale_value := minf(view_size.x / 760.0, view_size.y / 750.0)
			draw_set_transform((view_size - Vector2(760, 750) * scale_value) * 0.5, 0.0, Vector2.ONE * scale_value)
			renderer.draw(self, flow)
		else:
			renderer.draw_fullscreen_node_modal(self, flow, Rect2(Vector2.ZERO, view_size))


var _failures: Array[String] = []
var _flow: ProbeFlow
var _renderer: Object
var _canvas: ProbeCanvas
var _viewport: SubViewport
var _spring_assets: Dictionary
var _cards: Object
var _capture := false
var _capture_count := 0
var _receipt_report: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_capture = "--ui007-capture" in OS.get_cmdline_user_args()
	if _capture and (DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null):
		_expect(false, "capture requires a real Vulkan window")
		_finish()
		return
	_renderer = Renderer.new()
	_spring_assets = SpringAssets.new().prewarm_all()
	_expect(bool(_spring_assets.get("ready", false)), "approved spring assets prewarm")
	_cards = CardRenderer.new()
	_cards.prewarm_traditional_choice_assets()
	_flow = ProbeFlow.new()
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(760, 750)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_canvas = ProbeCanvas.new()
	_canvas.renderer = _renderer
	_canvas.flow = _flow
	_viewport.add_child(_canvas)
	if _capture:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var sizes := [Vector2i(760, 750), Vector2i(2020, 1246)]
	for view_size: Vector2i in sizes:
		_viewport.size = view_size
		_canvas.view_size = Vector2(view_size)
		if _capture:
			root.size = view_size
		for surface: String in SURFACES:
			LanguageSettings.set_test_locale_override("ko")
			await _verify_surface(surface, Vector2(view_size))
		await _verify_page_controls(Vector2(view_size))
	# Exercise actual catalog labels in every supported language, without replacing
	# them with an invented long string or changing user settings on disk.
	_viewport.size = Vector2i(760, 750)
	_canvas.view_size = Vector2(760, 750)
	for locale: String in LanguageSettings.SUPPORTED_LANGUAGES:
		LanguageSettings.set_test_locale_override(locale)
		for surface: String in SURFACES:
			_setup(surface)
			await _draw_and_check(surface, "locale_" + locale, _canvas.view_size, _capture and locale == "es")
		_setup("spring_menu")
		_flow.context.erase("card_renderer")
		var fallback_actions: Array = _flow.modal.build_view_model().get("actions", [])
		fallback_actions.pop_back()
		(fallback_actions[0] as Dictionary)["cost_text"] = Localization.text(Localization.KEY_COST_GOLD, {"amount": 800})
		_flow.modal.set_actions(fallback_actions)
		await _draw_and_check("spring_menu_fallback", "locale_" + locale, _canvas.view_size, _capture and locale == "es")
	LanguageSettings.set_test_locale_override("ko")
	_setup("scripted_event")
	var actions: Array = _flow.modal.build_view_model().get("actions", [])
	(actions[0] as Dictionary)["enabled"] = false
	_flow.modal.set_actions(actions)
	_flow.context["node_modal_static_hud_lod"] = true
	await _draw_and_check("scripted_event", "disabled_lod", _canvas.view_size, _capture)
	var receipts: Array[Dictionary] = _renderer.get_last_node_modal_button_draw_receipts()
	_expect(not receipts.is_empty() and not bool(receipts[0].get("enabled", true)), "disabled production action reaches drawer")
	_expect(not receipts.is_empty() and bool(receipts[0].get("reduced_lod", false)), "static HUD LOD reaches drawer")
	if _capture:
		_canvas.page_probe = true
		await _render()
		_save_capture("page_secondary_40px", _viewport.get_texture().get_image())
		var report := FileAccess.open(OUTPUT_DIR + "/receipts.json", FileAccess.WRITE)
		report.store_string(JSON.stringify(_receipt_report, "\t"))
		print("ui007_node_modal_unified_button_visual_qa: captures=%d renderer=vulkan" % _capture_count)
	LanguageSettings.set_test_locale_override("")
	_flow.modal.close()
	_viewport.queue_free()
	await process_frame
	_canvas = null
	_viewport = null
	_flow = null
	_renderer = null
	_cards = null
	_spring_assets.clear()
	_finish()


func _setup(surface: String) -> void:
	_flow.modal.close()
	_flow.ending = surface == "ending"
	_flow.context = {"card_renderer": _cards, "guardian_spring_presentation_assets": _spring_assets}
	_flow.modal.set_clock_msec_for_tests(1000)
	if _flow.ending:
		_flow.get("_ending_state").reset()
		return
	if surface == "scripted_event":
		var node := EventFixture.node()
		node.begin_visit("taiji_elder", "ui007-event", 90210, null, null, {}, {"kind": "none", "id": "", "name": "", "rng_seed": 90210})
		for suffix: String in ["remain", "afraid", "deep"]:
			var result := node.execute_action("scripted_event:taiji_elder:" + suffix, "ui007-" + suffix, "ui007-event", null, {})
			_expect(bool(result.get("accepted", false)), "production narrative advances " + suffix)
		_flow.modal.open("ui007-event", "scripted_event", {}, node.build_actions("ui007-event"))
		_flow.modal.configure_scripted_event_presentation(node.get_modal_snapshot("ui007-event"))
		_expect(_flow.modal.restore_scripted_event_presentation_state({"phase": "decision", "dialogue_scope": "", "route_ready": false}), "final decision restore")
		return
	var actions: Array[Dictionary] = []
	var kind := surface
	if surface.begins_with("spring_"):
		kind = "guardian_spring"
		actions = [
			{"id": "guardian_spring:palm", "label": Localization.text(Localization.KEY_SPRING_PALM_OPTION), "enabled": true, "first_visit_spoiler_gate": true, "payload": {"operation": "palm", "cost": 0}},
			{"id": "guardian_spring:prayer", "label": Localization.text(Localization.KEY_SPRING_PRAYER_OPTION), "enabled": true, "first_visit_spoiler_gate": true, "payload": {"operation": "prayer", "cost": 0}},
		]
		if surface == "spring_back":
			actions.clear()
			for pet: Array in [["koyora", "코요라"], ["rajun", "라준"], ["maribo", "물보라"]]:
				actions.append({"id": "guardian_spring:browse_candidate:" + str(pet[0]), "label": str(pet[1]), "enabled": true, "cost_text": "800", "payload": {"operation": "browse_candidate", "pet_id": str(pet[0]), "choice": {"name": str(pet[1])}}})
	else:
		for index in range(6):
			actions.append({"id": "fixture:%d" % index, "label": "초식 %d" % (index + 1), "enabled": true, "payload": {"choice": {"name": "초식 %d" % (index + 1)}}})
	# ModalState appends and localizes its own end_work action (including browse back).
	_flow.modal.open("ui007-" + surface, kind, {"gold": 2400, "muhon": 20}, actions)
	if kind == "guardian_spring":
		_flow.modal.configure_guardian_spring_presentation(true)
		_flow.modal.reveal_guardian_spring_menu()
		if surface == "spring_confirm":
			_expect(_flow.modal.begin_guardian_spring_ritual(actions[0]), "palm starts through modal owner")
			_flow.modal.advance_guardian_spring_presentation(3.81)


func _verify_surface(surface: String, view_size: Vector2) -> void:
	_setup(surface)
	await _draw_and_check(surface, "idle", view_size, _capture)
	if surface == "ending":
		# This owner has keyboard/click selection and no mouse-motion hover state.
		# Its selected choice is the existing hover-equivalent visual, as in confirmation.
		var event := InputEventKey.new()
		event.pressed = true
		event.keycode = KEY_RIGHT
		_flow.call("_handle_ending_choice_input", event)
	elif surface == "spring_confirm":
		var presentation: Dictionary = _flow.modal.build_view_model(view_size).get("guardian_spring_presentation", {})
		var yes_rect: Rect2 = presentation.get("confirmation_yes_rect", Rect2())
		var motion := InputEventMouseMotion.new()
		motion.position = yes_rect.position + Vector2.ONE
		_flow.modal.handle_guardian_spring_confirmation_input(motion, view_size)
	else:
		var rects := _flow.modal.get_action_rects(view_size)
		var index := 1 if surface == "scripted_event" else _flow.modal.get_action_index_by_id("end_work")
		var point: Vector2 = (rects[index] as Rect2).position + Vector2.ONE
		_expect(_flow.modal.select_at_position(point, view_size), surface + " top corner selects action")
		_expect(str(_flow.modal.get_selected_action().get("id", "")) == str((_flow.modal.build_view_model(view_size).get("actions", []) as Array)[index].get("id", "")), surface + " top corner resolves exact action")
		_flow.modal.update_hover_at_position(point, view_size)
		_flow.modal.set_clock_msec_for_tests(1120)
	await _draw_and_check(surface, "hover", view_size, _capture)
	var receipts: Array[Dictionary] = _renderer.get_last_node_modal_button_draw_receipts()
	_expect(receipts.any(func(receipt: Dictionary) -> bool: return str(receipt.get("state", "")) == "hover"), surface + " production hover/selection reaches receipt")
	if surface not in ["ending", "spring_confirm"]:
		var rects := _flow.modal.get_action_rects(view_size)
		var index := 1 if surface == "scripted_event" else _flow.modal.get_action_index_by_id("end_work")
		var point: Vector2 = (rects[index] as Rect2).position + Vector2.ONE
		_flow.modal.begin_pointer_press(point, view_size)
		await _draw_and_check(surface, "pressed", view_size, false)
		receipts = _renderer.get_last_node_modal_button_draw_receipts()
		_expect(receipts.any(func(receipt: Dictionary) -> bool: return str(receipt.get("state", "")) == "pressed"), surface + " production press reaches receipt")
		_flow.modal.cancel_pointer_press()


func _draw_and_check(surface: String, state: String, view_size: Vector2, save: bool) -> void:
	await _render()
	var receipts: Array[Dictionary] = _renderer.get_last_node_modal_button_draw_receipts()
	var expected_count := 2 if surface in ["spring_confirm", "scripted_event", "ending"] else 1
	if surface == "spring_menu_fallback":
		expected_count = 3
	_expect(receipts.size() == expected_count, "%s/%s receipt count %d expected %d" % [surface, state, receipts.size(), expected_count])
	var model: Dictionary = _flow.modal.build_view_model(view_size)
	if surface == "spring_back":
		_expect(bool(model.get("guardian_spring_presentation", {}).get("capsule_mode", false)), "browse-return uses actual capsule presentation")
	for receipt: Dictionary in receipts:
		var action_id := str(receipt.get("action_id", ""))
		_expect(str(receipt.get("route", "")) == "unified_nine_patch", "%s/%s/%s route=%s expected=unified_nine_patch" % [surface, state, action_id, str(receipt.get("route", ""))])
		var hit: Rect2 = receipt.get("hit_rect", Rect2())
		if surface == "ending":
			var index := 0 if action_id == "descend" else 1
			_expect(int(_flow.call("_ending_choice_index_at", hit.position + Vector2.ONE)) == index, "ending production corner hit")
		elif surface == "spring_confirm":
			var presentation: Dictionary = model.get("guardian_spring_presentation", {})
			_expect(hit == presentation.get("confirmation_no_rect" if action_id == "confirmation_no" else "confirmation_yes_rect", Rect2()), "confirmation rect authority")
		else:
			var index := _flow.modal.get_action_index_by_id(action_id)
			var rects: Array = model.get("action_rects", [])
			_expect(index >= 0 and hit == rects[index], surface + " hit rect stays owned by modal")
		if action_id in ["end_work", "confirmation_no"]:
			_expect(str(receipt.get("kind", "")) == "secondary", action_id + " remains secondary when selected")
		if surface == "shop" and str(receipt.get("route", "")) == "unified_nine_patch":
			_expect(int(receipt.get("draw_ops", 0)) == 10, "shop counts nine texture regions plus its live label")
		if action_id == "confirmation_yes":
			_expect(str(receipt.get("kind", "")) == "primary", "Yes is primary")
		_expect(float(receipt.get("label_measured_width", INF)) <= float(receipt.get("label_available_width", 0.0)) + 0.1, surface + " full localized label fits horizontally")
		var label_rect: Rect2 = receipt.get("label_rect", Rect2())
		_expect(float(receipt.get("label_top", -INF)) >= label_rect.position.y - 0.1 and float(receipt.get("label_bottom", INF)) <= label_rect.end.y + 0.1, surface + " label stays inside vertical safe inset")
		var report := receipt.duplicate(true)
		report.merge({"fixture_surface": surface, "fixture_state": state, "view_size": view_size})
		_receipt_report.append(report)
	if surface == "scripted_event":
		var layout: Dictionary = _renderer.get_last_scripted_event_question_layout()
		var inner: Rect2 = layout.get("inner_rect", Rect2())
		_expect(inner.has_area() and float(layout.get("question_top", -INF)) >= inner.position.y, "UI-009 question ascent stays inside inner rect")
	if save:
		_save_capture("%s_%s_%dx%d" % [surface, state, int(view_size.x), int(view_size.y)], _viewport.get_texture().get_image())
	if state == "idle":
		print("ui007_surface: %s size=%s receipts=%d route=%s" % [surface, str(view_size), receipts.size(), str(receipts[0].get("route", "missing")) if not receipts.is_empty() else "missing"])


func _render() -> void:
	var before := _canvas.draw_count
	_canvas.queue_redraw()
	await process_frame
	await process_frame
	if _capture:
		await RenderingServer.frame_post_draw
	_expect(_canvas.draw_count > before, "production CanvasItem draw executed")


func _verify_page_controls(view_size: Vector2) -> void:
	_setup("fallen_monk")
	var actions: Array[Dictionary] = []
	for index in range(13):
		actions.append({"id": "page-fixture:%d" % index, "label": "초식 %d" % (index + 1), "enabled": true})
	_flow.modal.open("ui007-pages", "guardian_spring", {"gold": 2400, "muhon": 20}, actions)
	_flow.context["node_modal_static_hud_lod"] = true
	var model: Dictionary = _flow.modal.build_view_model(view_size)
	_expect(int(model.get("page_count", 1)) > 1, "page fixture reaches production paged layout")
	var next_rect: Rect2 = model.get("page_next_rect", Rect2())
	for state: String in ["idle", "hover", "pressed"]:
		if state == "hover":
			_flow.modal.update_hover_at_position(next_rect.position + Vector2.ONE, view_size)
		elif state == "pressed":
			_flow.modal.begin_pointer_press(next_rect.position + Vector2.ONE, view_size)
		await _render()
		var receipts: Array[Dictionary] = _renderer.get_last_node_modal_button_draw_receipts()
		var count := 0
		for receipt: Dictionary in receipts:
			if str(receipt.get("surface", "")) != "page_control":
				continue
			count += 1
			var next := str(receipt.get("action_id", "")) == "page_next"
			_expect(str(receipt.get("route", "")) == "unified_nine_patch", "page route=%s expected=unified_nine_patch" % str(receipt.get("route", "")))
			_expect(receipt.get("hit_rect", Rect2()) == model.get("page_next_rect" if next else "page_previous_rect", Rect2()), "page hit rect stays with modal")
			_expect(str(receipt.get("kind", "")) == "secondary" and bool(receipt.get("reduced_lod", false)), "page secondary and LOD")
			_expect(bool(receipt.get("enabled", true)) == next, "page boundary disables previous")
			if next:
				_expect(str(receipt.get("state", "")) == state, "page pointer " + state)
			var report := receipt.duplicate(true)
			report.merge({"fixture_surface": "page_control", "fixture_state": state, "view_size": view_size})
			_receipt_report.append(report)
		_expect(count == 2, "production draws both page arrows")
		if _capture and state != "pressed":
			_save_capture("pages_%s_%dx%d" % [state, int(view_size.x), int(view_size.y)], _viewport.get_texture().get_image())
	_flow.modal.release_pointer_at_position(next_rect.position + Vector2.ONE, view_size)
	_expect(_flow.modal.get_visible_page() == 1, "page release advances exactly once")
	print("ui007_page_seal: width=40 hit_rect=owner idle_hover_pressed=1 disabled=1 advance=1")


func _save_capture(name_value: String, picture: Image) -> void:
	_expect(picture != null and not picture.is_empty(), name_value + " pixels exist")
	if picture != null:
		_expect(picture.save_png(OUTPUT_DIR + "/" + name_value + ".png") == OK, name_value + " PNG saved")
		_capture_count += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	for failure: String in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("ui007_node_modal_unified_button_seal: surfaces=7 sizes=2 locales=7 hit_rect=stable pointer=hover_pressed disabled=1 reduced_lod=1 question_inner=1")
		print("ui007_node_modal_unified_button_smoke: ok")
		quit(0)
	else:
		print("ui007_node_modal_unified_button_smoke: FAIL=%d" % _failures.size())
		quit(1)
