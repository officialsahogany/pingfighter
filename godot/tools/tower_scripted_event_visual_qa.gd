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
const TowerScriptedEventCatalog := preload(
	"res://scripts/tower_ascent/tower_scripted_event_catalog.gd"
)
const CurrencyFxHost := preload("res://scripts/tower_ascent/tower_scripted_event_currency_fx_host.gd")

const VIEW_SIZE := Vector2i(760, 750)
const EVENT_ID := "first_host_priest"
const NODE_ID := "scripted-event-visual"
const OUTPUT_DIR := "res://.godot/codex_captures/tower_scripted_event"
const INTRO_CAPTURE := "first_host_priest_intro.png"
const FINAL_CAPTURE := "first_host_priest_final_offer.png"
const STRUCTURED_EVENT_ID := "dialogue_line_visual_fixture"
const SPEAKER_CAPTURE := "dialogue_line_speaker.png"
const MONOLOGUE_CAPTURE := "dialogue_line_monologue.png"
const POSE_CAPTURE := "dialogue_line_pose_switch.png"
const SPEND_CAPTURE := "currency_spend.png"
const GAIN_CAPTURE := "currency_gain.png"
const SHADOW_CAPTURE := "shadow_portrait_named.png"
const REVEAL_CAPTURE := "shadow_portrait_revealed.png"
const SHADOW_UNNAMED_CAPTURE := "shadow_portrait_unnamed.png"
const NORMAL_UNNAMED_CAPTURE := "normal_portrait_unnamed.png"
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
	var background_kind := EVENT_ID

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
			"kind": background_kind,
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
	await _capture_structured_dialogue_lines()
	await _capture_shadow_portraits()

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


func _capture_structured_dialogue_lines() -> void:
	var descriptor := TowerScriptedEventCatalog.new().get_descriptor(EVENT_ID)
	var production_intro: Array = descriptor.get("intro_line_keys", [])
	descriptor["id"] = STRUCTURED_EVENT_ID
	descriptor["background_kind"] = STRUCTURED_EVENT_ID
	descriptor["intro_line_keys"] = [
		{
			"text_key": production_intro[0],
			"speaker_key": descriptor.get("title_key", ""),
			"portrait_pose": "closed_sleeve",
		},
		{"text_key": production_intro[1], "style": "monologue"},
		{"text_key": production_intro[2], "portrait_pose": "sleeve_raised"},
	]
	var catalog := TowerScriptedEventCatalog.new({STRUCTURED_EVENT_ID: descriptor})
	if catalog.get_descriptor(STRUCTURED_EVENT_ID).is_empty():
		_fail("the visual structured-line fixture did not satisfy the production catalog schema")
		return
	_renderer.set("_scripted_event_catalog", catalog)
	_flow.set("background_kind", STRUCTURED_EVENT_ID)
	_scripted_node = TowerAscentScriptedEventNode.new(catalog)
	_modal_state = TowerAscentNodeModalState.new()
	_flow.set("modal_state", _modal_state)
	var snapshot: Dictionary = _scripted_node.begin_visit(
		STRUCTURED_EVENT_ID,
		"dialogue-line-visual",
		90211,
		null,
		null,
		{},
		{"kind": "none", "id": "", "name": "", "rng_seed": 90211}
	)
	_modal_state.open("dialogue-line-visual", "scripted_event", {}, [])
	_modal_state.configure_scripted_event_presentation(snapshot)
	_modal_state.advance_scripted_event_typing(10.0)
	var speaker_presentation := _presentation(
		_modal_state.build_view_model(Vector2(VIEW_SIZE))
	)
	var speaker_dialogue := _dictionary(speaker_presentation.get("rpg_dialogue", {}))
	if (
		str(speaker_presentation.get("speaker", "")).is_empty()
		or not (speaker_dialogue.get("nameplate_chrome_rect", Rect2()) as Rect2).has_area()
	):
		_fail("the structured speaker line did not expose its RPG nameplate")
	var speaker_image := await _capture(SPEAKER_CAPTURE)
	if speaker_image != null:
		_verify_dialogue_text_color(
			speaker_image,
			speaker_dialogue,
			Color("fff8e2"),
			"speaker"
		)

	_advance_visual_line("speaker_to_monologue")
	_modal_state.advance_scripted_event_typing(10.0)
	var monologue_presentation := _presentation(
		_modal_state.build_view_model(Vector2(VIEW_SIZE))
	)
	var monologue_dialogue := _dictionary(monologue_presentation.get("rpg_dialogue", {}))
	if (
		str(monologue_presentation.get("dialogue_style", "")) != "monologue"
		or not str(monologue_presentation.get("speaker", "missing")).is_empty()
		or (monologue_dialogue.get("nameplate_chrome_rect", Rect2()) as Rect2).has_area()
	):
		_fail("the monologue line did not remove the speaker and nameplate chrome")
	var monologue_image := await _capture(MONOLOGUE_CAPTURE)
	if monologue_image != null:
		_verify_dialogue_text_color(
			monologue_image,
			monologue_dialogue,
			Color("a9adb5"),
			"monologue"
		)

	_advance_visual_line("monologue_to_pose")
	_modal_state.advance_scripted_event_typing(10.0)
	var pose_presentation := _presentation(
		_modal_state.build_view_model(Vector2(VIEW_SIZE))
	)
	if str(pose_presentation.get("portrait_pose", "")) != "sleeve_raised":
		_fail("the third structured line did not switch the portrait pose")
	var pose_image := await _capture(POSE_CAPTURE)
	if speaker_image != null and pose_image != null:
		var changed_pixels := _count_changed_pixels(
			speaker_image,
			pose_image,
			pose_presentation.get("portrait_rect", Rect2()),
			0.04
		)
		if changed_pixels < 1200:
			_fail("the line pose switch was not visible in the portrait ROI: %d" % changed_pixels)
		print("tower_scripted_event_visual_qa: pose_changed_pixels=%d" % changed_pixels)
	for kind in ["spend", "gain"]:
		var currency_image := await _capture(SPEND_CAPTURE if kind == "spend" else GAIN_CAPTURE, kind)
		if pose_image != null and currency_image != null:
			var fx_pixels := _count_changed_pixels(pose_image, currency_image, Rect2(260.0, 340.0, 240.0, 170.0), 0.08)
			if fx_pixels < 80:
				_fail("%s shared currency FX did not draw: %d" % [kind, fx_pixels])
			print("tower_scripted_event_visual_qa: currency_%s_changed_pixels=%d" % [kind, fx_pixels])


func _capture_shadow_portraits() -> void:
	var descriptor := TowerScriptedEventCatalog.new().get_descriptor(EVENT_ID)
	var text_key: String = descriptor["intro_line_keys"][0]
	# Reuse production copy; the descriptor variant exists only in this harness.
	descriptor["intro_line_keys"] = [
		{"text_key": text_key, "portrait_pose": "shadow"},
		{"text_key": text_key, "portrait_pose": "closed_sleeve"},
		{"text_key": text_key, "speaker_key": ""},
		{"text_key": text_key, "portrait_pose": "shadow", "speaker_key": ""},
	]
	var catalog := TowerScriptedEventCatalog.new({EVENT_ID: descriptor})
	_renderer.set("_scripted_event_catalog", catalog)
	_flow.set("background_kind", EVENT_ID)
	_scripted_node = TowerAscentScriptedEventNode.new(catalog)
	var snapshot: Dictionary = _scripted_node.begin_visit(EVENT_ID, NODE_ID, 90212, null, null, {}, {
		"kind": "none", "id": "", "name": "", "rng_seed": 90212,
	})
	_modal_state = TowerAscentNodeModalState.new()
	_flow.set("modal_state", _modal_state)
	_modal_state.open(NODE_ID, "scripted_event", {}, [])
	_modal_state.configure_scripted_event_presentation(snapshot)
	_modal_state.advance_scripted_event_typing(10.0)
	var shadow := await _capture(SHADOW_CAPTURE)
	var rpg_nameplate: Rect2 = _dictionary(
		_presentation(_modal_state.build_view_model(Vector2(VIEW_SIZE))).get("rpg_dialogue", {})
	).get("nameplate_rect", Rect2())
	if shadow != null:
		_verify_shadow_pixels(shadow, "named")
	_advance_visual_line("shadow_to_reveal")
	_modal_state.advance_scripted_event_typing(10.0)
	var reveal := await _capture(REVEAL_CAPTURE)
	if shadow != null and reveal != null:
		var changed := _count_changed_pixels(shadow, reveal, Rect2(44, 120, 216, 308), 0.04)
		var skin := _count_color_near(reveal, Rect2(112, 170, 80, 90), Color("c2aa8a"), 0.02)
		if changed < 12000 or skin < 2000:
			_fail("shadow reveal must visibly restore the current portrait: changed=%d skin=%d" % [changed, skin])
		print("tower_shadow_visual: reveal_changed_pixels=%d revealed_skin_pixels=%d" % [changed, skin])
	_advance_visual_line("reveal_to_unnamed_normal")
	_modal_state.advance_scripted_event_typing(10.0)
	var unnamed_normal := await _capture(NORMAL_UNNAMED_CAPTURE)
	_advance_visual_line("normal_to_unnamed_shadow")
	_modal_state.advance_scripted_event_typing(10.0)
	var saved: Dictionary = _modal_state.export_scripted_event_presentation_state()
	var restored := TowerAscentNodeModalState.new()
	restored.open(NODE_ID, "scripted_event", {}, [])
	restored.configure_scripted_event_presentation(snapshot)
	if not restored.restore_scripted_event_presentation_state(saved):
		_fail("unnamed shadow snapshot did not restore for the production render")
	_modal_state = restored
	_flow.set("modal_state", restored)
	var unnamed_shadow := await _capture(SHADOW_UNNAMED_CAPTURE)
	if unnamed_shadow != null:
		_verify_shadow_pixels(unnamed_shadow, "unnamed_restored")
	if shadow != null and reveal != null and unnamed_normal != null and unnamed_shadow != null:
		# The shared RPG nameplate is drawn last, and is the visible dialogue label.
		# The legacy normal fallback elder overlaps the separate portrait plate.
		var plate_border := rpg_nameplate.grow(1.0)
		var named_pixels := _count_color_near(shadow, plate_border, Color("b99348"), 0.02)
		var unnamed_pixels := _count_color_near(unnamed_shadow, plate_border, Color("b99348"), 0.02)
		var normal_named := _count_color_near(reveal, plate_border, Color("b99348"), 0.02)
		var normal_unnamed := _count_color_near(unnamed_normal, plate_border, Color("b99348"), 0.02)
		var mode_plate_diff := _count_changed_pixels(shadow, reveal, rpg_nameplate, 0.02)
		var normal_plate_diff := _count_changed_pixels(reveal, unnamed_normal, rpg_nameplate, 0.02)
		if named_pixels < 100 or unnamed_pixels != 0 or normal_named != named_pixels or normal_unnamed != 0 or mode_plate_diff != 0 or normal_plate_diff < 1000:
			_fail("portrait/nameplate pixel independence failed")
		print("tower_shadow_visual: nameplate_combinations=4 named_border_pixels=%d unnamed_border_pixels=%d mode_plate_diff=%d normal_hide_diff=%d" % [named_pixels, unnamed_pixels, mode_plate_diff, normal_plate_diff])
	# Deliberately remove the directive and render the original base pose through
	# the same catalog -> node -> modal -> fullscreen renderer path.
	descriptor["intro_line_keys"] = [text_key]
	_scripted_node = TowerAscentScriptedEventNode.new(TowerScriptedEventCatalog.new({EVENT_ID: descriptor}))
	snapshot = _scripted_node.begin_visit(EVENT_ID, NODE_ID, 90212, null, null, {}, {
		"kind": "none", "id": "", "name": "", "rng_seed": 90212,
	})
	_modal_state = TowerAscentNodeModalState.new()
	_flow.set("modal_state", _modal_state)
	_modal_state.open(NODE_ID, "scripted_event", {}, [])
	_modal_state.configure_scripted_event_presentation(snapshot)
	_modal_state.advance_scripted_event_typing(10.0)
	var reverse := await _capture("shadow_directive_removed.png")
	if reverse != null and reveal != null:
		var reverse_diff := _count_changed_pixels(reverse, reveal, EXPECTED_PORTRAIT_RECT, 0.01)
		if reverse_diff != 0:
			_fail("removing the shadow directive changed the original portrait: %d" % reverse_diff)
		print("tower_shadow_visual: directive_removed=1 original_portrait_diff=%d" % reverse_diff)


func _verify_shadow_pixels(image: Image, label: String) -> void:
	var roi := Rect2(44, 120, 216, 308)
	var shadow_pixels := _count_color_near(image, roi, Color("272832"), 0.015)
	var skin_pixels := _count_color_near(image, roi, Color("c2aa8a"), 0.015)
	var hair_pixels := _count_color_near(image, roi, Color("d8d0c2"), 0.015)
	var face_pixels := _count_color_near(image, Rect2(132, 199, 40, 30), Color("272832"), 0.015)
	var fallback_face := _count_color_near(image, Rect2(24, 118, 376, 360), Color("c9a97c"), 0.015)
	if shadow_pixels < 10000 or skin_pixels != 0 or hair_pixels != 0 or fallback_face != 0 or face_pixels != 1200:
		_fail("%s must render a flat anonymous silhouette: shadow=%d skin=%d hair=%d flat_face=%d" % [label, shadow_pixels, skin_pixels, hair_pixels, face_pixels])
	print("tower_shadow_visual: %s shadow_pixels=%d skin_pixels=%d hair_pixels=%d flat_face_pixels=%d" % [label, shadow_pixels, skin_pixels, hair_pixels, face_pixels])
	print("tower_shadow_visual: %s shared_fallback_face_pixels=%d" % [label, fallback_face])


func _advance_visual_line(scope: String) -> void:
	if _modal_state.advance_scripted_event_dialogue() != "advanced_line":
		_fail("%s did not advance exactly one fully revealed line" % scope)


func _capture(file_name: String, currency_kind: String = "") -> Image:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := CaptureCanvas.new(_renderer, _flow)
	get_root().add_child(viewport)
	viewport.add_child(canvas)
	if not currency_kind.is_empty():
		var currency_host := CurrencyFxHost.new()
		canvas.add_child(currency_host)
		currency_host.prepare()
		if not currency_host.play_change(currency_kind):
			_fail("the production currency host rejected visual playback")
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


func _verify_dialogue_text_color(
	image: Image,
	dialogue: Dictionary,
	expected_color: Color,
	label: String
) -> void:
	var body_rect: Rect2 = dialogue.get("body_text_rect", Rect2())
	var matching_pixels := _count_color_near(image, body_rect, expected_color, 0.10)
	if matching_pixels < 24:
		_fail("%s dialogue text did not use its expected palette color: %d" % [label, matching_pixels])
	print("tower_scripted_event_visual_qa: %s_text_color_pixels=%d" % [label, matching_pixels])


func _count_color_near(image: Image, rect: Rect2, expected: Color, tolerance: float) -> int:
	var bounds := _clamped_rect(rect, image.get_size())
	var count := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := image.get_pixel(x, y)
			if (
				absf(color.r - expected.r) <= tolerance
				and absf(color.g - expected.g) <= tolerance
				and absf(color.b - expected.b) <= tolerance
			):
				count += 1
	return count


func _count_changed_pixels(
	before: Image,
	after: Image,
	rect: Rect2,
	threshold: float
) -> int:
	var bounds := _clamped_rect(rect, before.get_size())
	var count := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var before_color := before.get_pixel(x, y)
			var after_color := after.get_pixel(x, y)
			if (
				absf(before_color.r - after_color.r) > threshold
				or absf(before_color.g - after_color.g) > threshold
				or absf(before_color.b - after_color.b) > threshold
			):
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
		print("tower_scripted_event_visual_qa: windowed=1 vulkan=1 size=760x750 production_modal_state=1 production_renderer=1 procedural_fallback=1 captures=12")
		print("tower_scripted_event_visual_qa: rects=portrait(42,118,220,354) nameplate(52,430,200,42) question(286,432,420,72) card(334,126,324,286) actions_y=526")
		print("tower_scripted_event_visual_qa: captures=%s,%s,%s,%s,%s,%s,%s" % [INTRO_CAPTURE, FINAL_CAPTURE, SPEAKER_CAPTURE, MONOLOGUE_CAPTURE, POSE_CAPTURE, SPEND_CAPTURE, GAIN_CAPTURE])
		print("tower_shadow_visual: captures=%s,%s,%s,%s,shadow_directive_removed.png" % [SHADOW_CAPTURE, REVEAL_CAPTURE, SHADOW_UNNAMED_CAPTURE, NORMAL_UNNAMED_CAPTURE])
		print("tower_scripted_event_visual_qa: ok")
		print(ProjectSettings.globalize_path(OUTPUT_DIR))
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
