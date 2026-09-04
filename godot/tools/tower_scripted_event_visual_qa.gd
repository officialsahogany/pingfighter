extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerAscentScriptedEventNode := preload(
	"res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const EVENT_ID := "first_host_priest"
const NODE_ID := "scripted-event-visual"
const OUTPUT_DIR := "res://.godot/codex_captures/tower_scripted_event"
const INTRO_CAPTURE := "first_host_priest_intro.png"
const FINAL_CAPTURE := "first_host_priest_final_offer.png"
const EXPECTED_PORTRAIT_RECT := Rect2(42.0, 118.0, 220.0, 354.0)
const EXPECTED_NAMEPLATE_RECT := Rect2(52.0, 430.0, 200.0, 42.0)
const EXPECTED_QUESTION_RECT := Rect2(286.0, 432.0, 420.0, 72.0)
const EXPECTED_FINAL_CARD_RECT := Rect2(334.0, 126.0, 324.0, 286.0)
const EXPECTED_FINAL_ACTION_RECTS: Array[Rect2] = [
	Rect2(286.0, 526.0, 196.0, 62.0),
	Rect2(510.0, 526.0, 196.0, 62.0),
]


class QaFlow:
	extends RefCounted

	var modal_state: Object

	func _init(modal_state_value: Object) -> void:
		modal_state = modal_state_value

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func get_node_modal_view_model(view_size: Vector2) -> Dictionary:
		return modal_state.build_view_model(view_size)

	func get_node_modal_kind() -> String:
		return "scripted_event"

	func is_node_modal_render_context_ready() -> bool:
		return true

	func get_node_modal_render_context() -> Dictionary:
		return {"node_modal_static_hud_lod": true}

	func get_retained_noncombat_node_background_resolution() -> Dictionary:
		return {
			"kind": EVENT_ID,
			"source": "procedural",
			"background_path": "procedural://tower/noncombat/first_host_priest",
			"ready": true,
			"fallback_to_stage_background": false,
		}


class CaptureCanvas:
	extends Node2D

	var renderer: Object
	var flow: Object
	var draw_completed := false

	func _init(renderer_value: Object, flow_value: Object) -> void:
		renderer = renderer_value
		flow = flow_value

	func _draw() -> void:
		renderer.draw_fullscreen_surface(
			self,
			flow,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE))
		)
		draw_completed = true


var _failures: Array[String] = []
var _renderer: Object
var _scripted_node: Object
var _modal_state: Object
var _flow: Object


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("tower_scripted_event_visual_qa requires a real window")
		_finish()
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("tower_scripted_event_visual_qa requires Vulkan")
		_finish()
		return
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_absolute) != OK:
		_fail("could not create the scripted-event capture directory")
		_finish()
		return

	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_renderer = TowerAscentFlowRenderer.new(false)
	_scripted_node = TowerAscentScriptedEventNode.new()
	_modal_state = TowerAscentNodeModalState.new()
	_flow = QaFlow.new(_modal_state)

	var intro_snapshot: Dictionary = _scripted_node.begin_visit(
		EVENT_ID,
		NODE_ID,
		90210,
		null,
		null,
		{},
		{"kind": "none", "id": "", "name": "", "rng_seed": 90210}
	)
	_modal_state.open(NODE_ID, "scripted_event", {}, _scripted_node.build_actions(NODE_ID))
	_modal_state.configure_scripted_event_presentation(intro_snapshot)
	_modal_state.advance_scripted_event_typing(0.32)
	var intro_model: Dictionary = _modal_state.build_view_model(Vector2(VIEW_SIZE))
	var intro_presentation := _presentation(intro_model)
	var dialogue_rect: Rect2 = _dictionary(
		intro_presentation.get("rpg_dialogue", {})
	).get("dialogue_box_rect", Rect2())
	_assert_rect_inside(dialogue_rect, "dialogue_box")
	_assert_rect_equal(
		intro_presentation.get("portrait_rect", Rect2()),
		EXPECTED_PORTRAIT_RECT,
		"portrait"
	)
	_assert_rect_equal(
		intro_presentation.get("nameplate_rect", Rect2()),
		EXPECTED_NAMEPLATE_RECT,
		"nameplate"
	)
	var intro_image := await _capture(INTRO_CAPTURE)
	if intro_image != null:
		_verify_intro_pixels(intro_image, intro_presentation, dialogue_rect)

	_advance_narrative("remain", "visual-remain")
	_advance_narrative("afraid", "visual-afraid")
	_advance_narrative("deep", "visual-deep")
	var final_snapshot: Dictionary = _scripted_node.get_modal_snapshot(NODE_ID)
	var final_actions: Array[Dictionary] = _scripted_node.build_actions(NODE_ID)
	_modal_state.open(NODE_ID, "scripted_event", {}, final_actions)
	_modal_state.configure_scripted_event_presentation(final_snapshot)
	if not _modal_state.restore_scripted_event_presentation_state({
		"phase": "decision",
		"dialogue_scope": "",
		"route_ready": false,
	}):
		_fail("could not restore the production presentation to its final decision")
	var final_model: Dictionary = _modal_state.build_view_model(Vector2(VIEW_SIZE))
	var final_presentation := _presentation(final_model)
	if not bool(final_presentation.get("final_offer", false)):
		_fail("the final decision did not expose the scripted-event card")
	if str(final_presentation.get("portrait_pose", "")) != "sleeve_raised":
		_fail("question three did not raise the priest sleeve")
	_assert_rect_equal(
		final_presentation.get("question_rect", Rect2()),
		EXPECTED_QUESTION_RECT,
		"question"
	)
	_assert_rect_equal(
		final_presentation.get("final_card_rect", Rect2()),
		EXPECTED_FINAL_CARD_RECT,
		"final_card"
	)
	var action_rects: Array = final_presentation.get("action_rects", [])
	if action_rects.size() != 2:
		_fail(
			"the final offer did not expose two production action rectangles: actions=%d rects=%d"
			% [final_actions.size(), action_rects.size()]
		)
	else:
		for action_index in range(action_rects.size()):
			_assert_rect_equal(
				action_rects[action_index],
				EXPECTED_FINAL_ACTION_RECTS[action_index],
				"final_action_%d" % action_index
			)
	var final_image := await _capture(FINAL_CAPTURE)
	if final_image != null:
		_verify_final_pixels(final_image, final_presentation)

	LanguageSettings.set_test_locale_override("")
	_finish()


func _advance_narrative(suffix: String, resolution_id: String) -> void:
	var result: Dictionary = _scripted_node.execute_action(
		"scripted_event:%s:%s" % [EVENT_ID, suffix],
		resolution_id,
		NODE_ID,
		null,
		{}
	)
	if not bool(result.get("accepted", false)):
		_fail("the production scripted-event node rejected narrative action %s" % suffix)


func _capture(file_name: String) -> Image:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := CaptureCanvas.new(_renderer, _flow)
	get_root().add_child(viewport)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	if not canvas.draw_completed:
		_fail("the production fullscreen renderer did not complete %s" % file_name)
		viewport.queue_free()
		await process_frame
		return null
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("the Vulkan capture was empty: %s" % file_name)
		viewport.queue_free()
		await process_frame
		return null
	var output_path := "%s/%s" % [ProjectSettings.globalize_path(OUTPUT_DIR), file_name]
	if image.save_png(output_path) != OK:
		_fail("could not save the Vulkan capture: %s" % output_path)
	viewport.queue_free()
	await process_frame
	return image


func _verify_intro_pixels(
	image: Image,
	presentation: Dictionary,
	dialogue_rect: Rect2
) -> void:
	var portrait_rect: Rect2 = presentation.get("portrait_rect", Rect2())
	var nameplate_rect: Rect2 = presentation.get("nameplate_rect", Rect2())
	var portrait_non_dark := _count_non_dark(image, portrait_rect, 0.18)
	var nameplate_gold := _count_gold(image, nameplate_rect)
	var dialogue_non_dark := _count_non_dark(image, dialogue_rect, 0.12)
	if portrait_non_dark < 8000:
		_fail("portrait ROI was not visibly drawn: %d" % portrait_non_dark)
	if nameplate_gold < 150:
		_fail("nameplate ROI missed its gold chrome: %d" % nameplate_gold)
	if dialogue_non_dark < 12000:
		_fail("dialogue-box ROI was not visibly drawn: %d" % dialogue_non_dark)
	print(
		"tower_scripted_event_visual_qa: intro portrait_non_dark=%d nameplate_gold=%d dialogue_non_dark=%d"
		% [portrait_non_dark, nameplate_gold, dialogue_non_dark]
	)


func _verify_final_pixels(image: Image, presentation: Dictionary) -> void:
	var portrait_rect: Rect2 = presentation.get("portrait_rect", Rect2())
	var card_rect: Rect2 = presentation.get("final_card_rect", Rect2())
	var question_rect: Rect2 = presentation.get("question_rect", Rect2())
	var action_rects: Array = presentation.get("action_rects", [])
	var portrait_non_dark := _count_non_dark(image, portrait_rect, 0.18)
	var card_non_dark := _count_non_dark(image, card_rect, 0.14)
	var card_gold := _count_gold(image, card_rect)
	var question_non_dark := _count_non_dark(image, question_rect, 0.14)
	var actions_non_dark := 0
	for action_rect_value: Variant in action_rects:
		if action_rect_value is Rect2:
			actions_non_dark += _count_non_dark(image, action_rect_value as Rect2, 0.14)
	if portrait_non_dark < 8000:
		_fail("raised-sleeve portrait ROI was not visibly drawn: %d" % portrait_non_dark)
	if card_non_dark < 10000 or card_gold < 500:
		_fail("final-card ROI missed its body or gold seal: %d/%d" % [card_non_dark, card_gold])
	if question_non_dark < 2000:
		_fail("question ROI was not visibly drawn: %d" % question_non_dark)
	if actions_non_dark < 10000:
		_fail("final action ROIs were not visibly drawn: %d" % actions_non_dark)
	print(
		"tower_scripted_event_visual_qa: final portrait_non_dark=%d card_non_dark=%d card_gold=%d question_non_dark=%d actions_non_dark=%d"
		% [portrait_non_dark, card_non_dark, card_gold, question_non_dark, actions_non_dark]
	)


func _count_non_dark(image: Image, rect: Rect2, threshold: float) -> int:
	var bounds := _clamped_rect(rect, image.get_size())
	var count := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := image.get_pixel(x, y)
			if maxf(color.r, maxf(color.g, color.b)) >= threshold:
				count += 1
	return count


func _count_gold(image: Image, rect: Rect2) -> int:
	var bounds := _clamped_rect(rect, image.get_size())
	var count := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := image.get_pixel(x, y)
			if color.r >= 0.48 and color.g >= 0.36 and color.b <= 0.42:
				count += 1
	return count


func _clamped_rect(rect: Rect2, image_size: Vector2i) -> Rect2i:
	var start := Vector2i(
		clampi(int(floor(rect.position.x)), 0, image_size.x),
		clampi(int(floor(rect.position.y)), 0, image_size.y)
	)
	var finish := Vector2i(
		clampi(int(ceil(rect.end.x)), 0, image_size.x),
		clampi(int(ceil(rect.end.y)), 0, image_size.y)
	)
	return Rect2i(start, finish - start)


func _assert_rect_equal(value: Variant, expected: Rect2, label: String) -> void:
	if not (value is Rect2) or not (value as Rect2).is_equal_approx(expected):
		_fail("%s coordinates changed: actual=%s expected=%s" % [label, str(value), str(expected)])
		return
	_assert_rect_inside(value as Rect2, label)


func _assert_rect_inside(rect: Rect2, label: String) -> void:
	var viewport_rect := Rect2(Vector2.ZERO, Vector2(VIEW_SIZE))
	if not rect.has_area() or not viewport_rect.encloses(rect):
		_fail("%s is outside the 760x750 capture: %s" % [label, str(rect)])


func _presentation(model: Dictionary) -> Dictionary:
	return _dictionary(model.get("scripted_event_presentation", {}))


func _dictionary(value: Variant) -> Dictionary:
	return (value as Dictionary).duplicate(true) if value is Dictionary else {}


func _fail(message: String) -> void:
	_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("tower_scripted_event_visual_qa: windowed=1 vulkan=1 size=760x750 production_modal_state=1 production_renderer=1 procedural_fallback=1 captures=2")
		print("tower_scripted_event_visual_qa: rects=portrait(42,118,220,354) nameplate(52,430,200,42) question(286,432,420,72) card(334,126,324,286) actions_y=526")
		print("tower_scripted_event_visual_qa: captures=%s,%s" % [INTRO_CAPTURE, FINAL_CAPTURE])
		print("tower_scripted_event_visual_qa: ok")
		print(ProjectSettings.globalize_path(OUTPUT_DIR))
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
