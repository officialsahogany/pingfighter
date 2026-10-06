extends SceneTree

const EventFixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")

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
const EVENT_ID := "taiji_elder"
const NODE_ID := "scripted-event-visual"
const OUTPUT_DIR := "res://.godot/codex_captures/tower_scripted_event"
const INTRO_CAPTURE := "taiji_elder_intro.png"
const FINAL_CAPTURE := "taiji_elder_final_offer.png"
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
	var background_kind := "scripted_fixture_background"
	var bitmap_resolution: Dictionary = {}
	var chrome_bundle: Dictionary = {}
	var omit_portrait_kind := false

	func _init(modal_state_value: Object) -> void:
		modal_state = modal_state_value

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func get_node_modal_view_model(view_size: Vector2) -> Dictionary:
		var model: Dictionary = modal_state.build_view_model(view_size)
		if omit_portrait_kind:
			var presentation: Dictionary = model.get("scripted_event_presentation", {})
			presentation.erase("portrait_kind")
		return model

	func get_node_modal_kind() -> String:
		return "scripted_event"

	func is_node_modal_render_context_ready() -> bool:
		return true

	func get_node_modal_render_context() -> Dictionary:
		return {"node_modal_static_hud_lod": true, "rpg_dialogue_chrome_assets": chrome_bundle}

	func get_retained_noncombat_node_background_resolution() -> Dictionary:
		if not bitmap_resolution.is_empty():
			return bitmap_resolution
		return {
			"kind": background_kind,
			"source": "procedural",
			"background_path": "procedural://tower/noncombat/%s" % background_kind,
			"ready": true,
			"fallback_to_stage_background": false,
		}


class CaptureCanvas:
	extends Node2D

	var renderer: Object
	var flow: Object
	var draw_completed := false
	var capture_size := VIEW_SIZE

	func _init(renderer_value: Object, flow_value: Object) -> void:
		renderer = renderer_value
		flow = flow_value

	func _draw() -> void:
		renderer.draw_fullscreen_surface(
			self,
			flow,
			Rect2(Vector2.ZERO, Vector2(capture_size))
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
	if "--sanjeok" in OS.get_cmdline_user_args():
		await _capture_sanjeok()
		return
	if "--encounter-combat" in OS.get_cmdline_user_args():
		await _capture_encounter_combat()
		return
	_renderer = TowerAscentFlowRenderer.new(false)
	_renderer.set("_scripted_event_catalog", EventFixture.catalog())
	_scripted_node = EventFixture.node()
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
		_fail("question three did not raise the fixture sleeve")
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


func _capture_sanjeok() -> void:
	_renderer = TowerAscentFlowRenderer.new(false)
	while not _renderer.prewarm_sanjeok_portrait_assets_step():
		pass
	_scripted_node = TowerAscentScriptedEventNode.new()
	_scripted_node.set_encounter_resolver(preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd").resolve)
	_modal_state = TowerAscentNodeModalState.new()
	_flow = QaFlow.new(_modal_state)
	_flow.background_kind = "sanjeok"
	var backgrounds := preload("res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd").new()
	_flow.bitmap_resolution = backgrounds.prewarm_node_kind("sanjeok")
	var chrome := preload("res://scripts/tower_ascent/tower_rpg_dialogue_chrome_asset_catalog.gd").new()
	_flow.chrome_bundle = chrome.prewarm_all()
	if not bool(_flow.chrome_bundle.get("ready", false)):
		_fail("sanjeok production dialogue chrome must be prewarmed")
	if _flow.bitmap_resolution.get("texture", null) == null:
		_fail("sanjeok production bitmap must be prewarmed")
	var run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd").new()
	run.begin("sanjeok-visual", {"gold": 1000})
	var snapshot: Dictionary = _scripted_node.begin_visit("sanjeok", NODE_ID, 90213)
	_modal_state.open(NODE_ID, "scripted_event", run.export_economy(), _scripted_node.build_actions(NODE_ID))
	_modal_state.configure_scripted_event_presentation(snapshot)
	var names := ["sanjeok_shadow.png", "sanjeok_monologue.png", "sanjeok_revealed.png"]
	var images: Array[Image] = []
	for index in range(3):
		if index == 2:
			# Capture the same production dialogue before typing begins, so glyph
			# strokes cannot contaminate the seam-column continuity measurement.
			for size: Vector2i in [VIEW_SIZE, Vector2i(1440, 900), Vector2i(2020, 1246), Vector2i(2856, 2151)]:
				await _capture("sanjeok_chrome_blank_%dx%d.png" % [size.x, size.y], "", size)
			_modal_state.advance_scripted_event_typing(0.1)
			await _capture("sanjeok_typing.png")
		_modal_state.advance_scripted_event_typing(20.0)
		var presentation := _presentation(_modal_state.build_view_model(Vector2(VIEW_SIZE)))
		var expected_speaker := "???" if index == 0 else ("" if index == 1 else "산적")
		if str(presentation.get("speaker")) != expected_speaker:
			_fail("sanjeok intro nameplate mismatch at line %d" % (index + 1))
		var captured := await _capture(names[index])
		images.append(captured)
		if captured != null and index < 2:
			var pixels := _count_color_near(captured, Rect2(44, 120, 216, 308), Color(20.0 / 255.0, 20.0 / 255.0, 20.0 / 255.0), 0.015)
			if pixels < 10000:
				_fail("approved shadow bitmap is not visible: %d" % pixels)
			print("tower_sanjeok_visual: approved_shadow_pixels=%d" % pixels)
		if captured != null and index == 1:
			var dialogue := _dictionary(presentation.get("rpg_dialogue", {}))
			if (dialogue.get("nameplate_rect", Rect2()) as Rect2).has_area():
				_fail("sanjeok monologue must hide the nameplate")
			_verify_dialogue_text_color(captured, dialogue, TowerAscentFlowRenderer.SCRIPTED_EVENT_MONOLOGUE_TEXT_COLOR, "sanjeok_monologue")
		if index == 2:
			var portrait: Rect2 = presentation.get("portrait_rect", Rect2())
			var panel: Rect2 = presentation.rpg_dialogue.dialogue_box_rect
			if not portrait.intersects(panel) or (presentation.nameplate_rect as Rect2).has_area():
				_fail("Sanjeok must join the shared dialogue with no separate nameplate")
			await _capture("sanjeok_revealed_1440x900.png", "", Vector2i(1440, 900))
			await _capture("sanjeok_revealed_2020x1246.png", "", Vector2i(2020, 1246))
			await _capture("sanjeok_revealed_2856x2151.png", "", Vector2i(2856, 2151))
		_advance_visual_line("sanjeok_intro_%d" % index)
	if images[0] != null and images[2] != null:
		var changed := _count_changed_pixels(images[0], images[2], Rect2(44, 120, 216, 308), 0.04)
		if changed < 12000: _fail("sanjeok reveal did not visibly expose the shared portrait")
		print("tower_sanjeok_visual: reveal_changed_pixels=%d" % changed)
	_flow.omit_portrait_kind = true
	var generic_image := await _capture("sanjeok_kind_removed_reverse.png")
	_flow.omit_portrait_kind = false
	if generic_image != null and images[2] != null:
		var changed := _count_changed_pixels(images[2], generic_image, Rect2(44, 120, 216, 308), 0.04)
		if changed < 5000:
			_fail("removing portrait_kind did not restore procedural portrait")
		print("tower_sanjeok_visual: kind_removed_procedural_reverse_pixels=%d" % changed)
	_modal_state.advance_scripted_event_typing(20.0)
	_modal_state.advance_scripted_event_dialogue()
	var result: Dictionary = _scripted_node.execute_action("scripted_event:sanjeok:pay", "sanjeok-visual-pay", NODE_ID, run, {})
	if not bool(result.get("applied")) or result.get("currency_fx") != {"kind": "spend"}:
		_fail("sanjeok capture requires the production spend transaction")
		_finish_sanjeok()
		return
	_modal_state.set_actions(_scripted_node.build_actions(NODE_ID))
	_modal_state.set_balances(run.export_economy())
	_modal_state.begin_scripted_event_action_result(result, _scripted_node.get_modal_snapshot(NODE_ID))
	_modal_state.set_status_text(str(result.get("message", "")))
	_modal_state.advance_scripted_event_typing(20.0)
	var before := await _capture("sanjeok_pay_without_fx.png")
	var spend := await _capture("sanjeok_pay_currency.png", str(result.currency_fx.kind))
	if before != null and spend != null:
		var changed := _count_changed_pixels(before, spend, Rect2(260, 340, 240, 170), 0.08)
		if changed < 80: _fail("sanjeok committed currency cue did not draw")
		print("tower_sanjeok_visual: currency_spend_changed_pixels=%d gold=%d" % [changed, int(run.export_economy().gold)])
	_scripted_node.reset()
	snapshot = _scripted_node.begin_visit("sanjeok", NODE_ID, 90213)
	_modal_state.open(NODE_ID, "scripted_event", run.export_economy(), _scripted_node.build_actions(NODE_ID))
	_modal_state.configure_scripted_event_presentation(snapshot)
	for _index in range(4):
		_modal_state.advance_scripted_event_typing(20.0)
		_modal_state.advance_scripted_event_dialogue()
	await _capture("sanjeok_decision.png")
	var fight: Dictionary = _scripted_node.execute_action("scripted_event:sanjeok:fight", "sanjeok-visual-fight", NODE_ID, run, {})
	_modal_state.set_actions(_scripted_node.build_actions(NODE_ID))
	_modal_state.begin_scripted_event_action_result(fight, _scripted_node.get_modal_snapshot(NODE_ID))
	_modal_state.advance_scripted_event_typing(20.0)
	var threat := _presentation(_modal_state.build_view_model(Vector2(VIEW_SIZE)))
	if str(threat.get("portrait_pose", "")) != "sleeve_raised":
		_fail("production fight reply must select the matching raised-sleeve artwork")
	await _capture("sanjeok_threat.png")
	_finish_sanjeok()


func _finish_sanjeok() -> void:
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("tower_sanjeok_visual: windowed=1 vulkan=1 size=760x750 production_descriptor=1 production_modal=1 production_renderer=1 transaction_currency_fx=1 captures=14")
		print("tower_sanjeok_visual: captures=sanjeok_shadow.png,sanjeok_monologue.png,sanjeok_revealed.png,sanjeok_pay_currency.png,sanjeok_decision.png,sanjeok_threat.png,sanjeok_revealed_2020x1246.png,sanjeok_revealed_2856x2151.png")
		print("tower_sanjeok_visual: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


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
	var descriptor := EventFixture.descriptor()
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
	var descriptor := EventFixture.descriptor()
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


func _capture(file_name: String, currency_kind: String = "", capture_size: Vector2i = VIEW_SIZE) -> Image:
	var viewport := SubViewport.new()
	viewport.size = capture_size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := CaptureCanvas.new(_renderer, _flow)
	canvas.capture_size = capture_size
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
	var presentation := _presentation(_modal_state.build_view_model(Vector2(capture_size)))
	var dialogue := _dictionary(presentation.get("rpg_dialogue", {}))
	if dialogue.has("panel_mid_rect"):
		var geometry := {"capture": file_name, "view_size": [capture_size.x, capture_size.y], "receipt": _renderer.get_last_rpg_dialogue_draw_receipt()}
		for key in ["dialogue_box_rect", "dialogue_chrome_rect", "panel_left_rect", "panel_mid_rect", "panel_right_rect", "body_text_rect", "nameplate_content_rect", "marker_socket_rect", "advance_marker_chrome_rect"]:
			var rect: Rect2 = dialogue.get(key, Rect2())
			geometry[key] = [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
		var geometry_file := FileAccess.open(output_path + ".json", FileAccess.WRITE)
		geometry_file.store_string(JSON.stringify(geometry, "\t"))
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


class EncounterActorProbe:
	extends "res://scripts/stages/stage1/stage1_boss_actor_renderer.gd"
	var calls := 0
	var texture_path := ""
	var draw_state: Dictionary = {}
	var suppress := false
	var forced_state := ""
	var forced_frame := 0
	var _forced_seen := ""
	var _forced_pos := Vector2.ZERO
	func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
		if suppress:
			return
		if not forced_state.is_empty():
			if forced_state != _forced_seen:
				# The bandit's high-frame renderer keeps its own movement and turn clocks, so a forced pose
				# starts from rest at a pinned spot: a walk or twirl left over from the live rally, or the
				# interpolated drift of the frozen boss, cannot stand in for it.
				sanjeok_highframe_renderer.reset()
				_forced_seen = forced_state
				_forced_pos = context.get("boss_pos", Vector2.ZERO)
			context = context.duplicate()
			context["boss_pos"] = _forced_pos
			for flag in ["boss_defeat_active", "boss_victory_active", "boss_whip_post_stun_active", "active_item_boss_stun_active", "boss_dash_active", "boss_hit_active", "boss_is_walking", "boss_patrol_guards_summon_active", "boss_arrest_rope_active", "stage1_pododaejang_arrest_rope_active"]:
				context[flag] = false
			var states := {"walk": "boss_is_walking", "attack": "boss_hit_active", "dash": "boss_dash_active", "stun": "active_item_boss_stun_active", "victory": "boss_victory_active", "defeat": "boss_defeat_active"}
			if states.has(forced_state): context[states[forced_state]] = true
			context["boss_dash_direction"] = 1
			for frame_key in ["boss_sprite_frame", "boss_idle_frame", "boss_hit_frame", "boss_dash_frame", "active_item_boss_stun_frame", "boss_result_frame"]:
				context[frame_key] = forced_frame
		var selection: Dictionary = _select_sheet(context)
		var texture: Variant = selection.get("texture")
		draw_state = {"visible": context.get("paddle_hologram_should_draw"), "hologram": context.get("paddle_hologram_active"), "progress": context.get("paddle_hologram_progress"), "pos": context.get("boss_pos"), "size": context.get("boss_sprite_draw_size")}
		draw_state["hit_frame"] = context.get("boss_hit_frame", -1)
		if _is_pododaejang_variant(context) and texture is Texture2D:
			calls += 1
			texture_path = texture.resource_path
		super.draw(canvas, context, shake_offset)


class EncounterHeaderProbe:
	extends "res://scripts/hud/scoreboard_overlay_header_renderer.gd"
	var calls := 0
	var name := ""
	var name_rect := Rect2()
	func draw(canvas: CanvasItem, board: Rect2, alpha: float, side: String, round_index: int, context: Dictionary, player_alpha: float = 1.0, boss_alpha: float = 1.0) -> void:
		calls += 1
		name = resolve_boss_name(context)
		name_rect = Rect2(board.position + Vector2(board.size.x * 0.55, board.size.y * 0.17), Vector2(board.size.x * 0.27, board.size.y * 0.11))
		super.draw(canvas, board, alpha, side, round_index, context, player_alpha, boss_alpha)


func _capture_encounter_combat() -> void:
	var fixture: GDScript = load("res://tests/tower_event_encounter_test_fixture.gd")
	var flags: GDScript = load("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
	var seed_value: int = fixture.Arrival.find_initial_question_route_seed("taiji_elder")
	flags.debug_set_vertical_slice_enabled(true)
	var selection := root.get_node_or_null("GameSelectionState")
	selection.set_character({"id": "viper", "runtime_id": "viper", "name": "세린"})
	selection.set_stage(1, "dalji", false, "dalji")
	selection.debug_set_tower_map_seed(seed_value)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node2D = packed.instantiate()
	root.add_child(main)
	current_scene = main
	var registry: Object = main.get("gameplay_modules")
	var warmup: Object = registry.get_instance("battle_boot_warmup_controller")
	var boot_frames := 0
	while not bool(warmup.get("boot_warmup_finished")) and boot_frames < 14400:
		main.queue_redraw()
		await process_frame
		boot_frames += 1
		if boot_frames % 1200 == 0:
			print("tower_event_encounter_visual: boot_frames=%d step=%s" % [boot_frames, str(warmup.get("boot_warmup_step"))])
	if not bool(warmup.get("boot_warmup_finished")):
		_fail("normal battle boot warmup timed out")
	main.call("_initialize_battle", false)
	_encounter_skip_intros(main)
	root.mode = Window.MODE_WINDOWED
	root.size = VIEW_SIZE
	DisplayServer.window_set_size(VIEW_SIZE)
	DisplayServer.window_set_title("이벤트 조우 전투 검증 · 산적")
	var flow: Object = registry.get_instance("tower_ascent_flow_owner")
	var driver: Object = registry.get_instance("battle_scene_match_flow_driver")
	var event_driver: Object = registry.get_instance("battle_scene_match_event_driver")
	var callback := func(encounter: Dictionary) -> void:
		driver.call("_finish_tower_boss_route", encounter, registry, main, Callable())
	fixture.install_declaration(flow, "sanjeok")
	if not fixture.begin(flow, callback, seed_value):
		_fail("encounter QA could not reach the existing scripted event node")
	else:
		var choice: Dictionary = flow.execute_node_action(fixture.ACTION, "encounter-visual-choice")
		if not bool(choice.get("accepted", false)):
			_fail("encounter QA request rejected: %s" % str(choice.get("reason")))
		fixture.drain(flow)
		flow.update_selective(0.01)
	if not event_driver.is_stage_transition_loading_active():
		_fail("encounter request did not invoke production battle transition")
	await _encounter_wait_transition(main, event_driver)
	if int(main.get("current_stage")) != 1 or str(main.get("stage1_boss_variant")) != "podo":
		_fail("production transition did not consume stage=1 variant=podo")
	var actor: Object = registry.get_instance("stage1_actor_renderer")
	var actor_probe := EncounterActorProbe.new()
	actor.set("boss_renderer", actor_probe)
	var scoreboard_renderer: Object = registry.get_instance("scoreboard_renderer")
	var header_probe := EncounterHeaderProbe.new()
	scoreboard_renderer.get("overlay_renderer").set("header_renderer", header_probe)
	_encounter_freeze(main)
	var battle_image := await _encounter_capture(main, "sanjeok_battle.png")
	actor_probe.suppress = true
	var absent_image := await _encounter_capture(main, "sanjeok_without_actor.png")
	actor_probe.suppress = false
	var changed := 0
	if battle_image != null and absent_image != null:
		# 전폭(1334) 필드: 보스 자리를 현재 playfield_width 로 사상한다(760 고정 rect 는 보스를 비껴간다).
		var width_policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
		var field_width: float = width_policy.get_width(main)
		var layout: Dictionary = preload("res://scripts/core/battle_view_layout.gd").new().build_game_layout(Vector2(VIEW_SIZE), field_width, 750.0)
		var field_scale: Vector2 = Vector2(layout["game_size"]) / Vector2(field_width, 750.0)
		# 코덱스 리뷰(2026-09-18): 프리즈 픽스처의 main.boss_pos 와 실제 그려진 보간 위치가 다르다 → 액터 프로브가 받은 draw context 의 boss_pos 로 검사한다.
		var boss_pos: Vector2 = actor_probe.draw_state.get("pos", main.get("boss_pos"))
		var sprite_rect := Rect2(Vector2(layout["game_offset"]) + (boss_pos + Vector2(-70.0, -90.0)) * field_scale, Vector2(240.0, 160.0) * field_scale)
		changed = _count_changed_pixels(battle_image, absent_image, sprite_rect, 0.04)
	if actor_probe.calls == 0 or changed < 150 or not actor_probe.texture_path.contains("_chibi_hf_"):
		_fail("actual sanjeok sprite draw failed: calls=%d pixels=%d texture=%s state=%s" % [actor_probe.calls, changed, actor_probe.texture_path, str(actor_probe.draw_state)])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR.path_join("sanjeok_cells")))
	var cells_captured := 0
	# Forced shared flags -> the high-frame pose they select (the renderer walks each pose on its
	# own clocks, so the forced frame only seeds the shared counters).
	var hf_pose := {"idle": "idle", "walk": "walk", "attack": "hit", "dash": "dash_right", "stun": "stun", "victory": "victory", "defeat": "defeat"}
	for state in ["idle", "walk", "attack", "dash", "stun", "victory", "defeat"]:
		actor_probe.forced_state = state
		actor_probe.forced_frame = 3 if state == "attack" else 5
		await _encounter_capture(main, "sanjeok_combat_%s.png" % state)
		if not actor_probe.texture_path.contains("sanjeok_%s_chibi_hf_" % hf_pose[state]):
			_fail("production Sanjeok state capture selected wrong texture: %s %s" % [state, actor_probe.texture_path])
		for frame_index in range(16 if state == "walk" else 8):
			actor_probe.forced_frame = frame_index
			var cell_image := await _encounter_capture(main, "sanjeok_cells/%s_%02d.png" % [state, frame_index])
			if cell_image != null:
				cells_captured += 1
	actor_probe.forced_state = ""
	if cells_captured != 64:
		_fail("Sanjeok runtime cell capture count: %d" % cells_captured)
	var scoreboard: Object = registry.get_instance("scoreboard_state")
	scoreboard.start(2, 1, false, "player", 7)
	scoreboard.set("timer", 0.7)
	await _encounter_capture(main, "sanjeok_scoreboard.png")
	if header_probe.calls == 0 or header_probe.name != "산적":
		_fail("production scoreboard header did not draw the encounter name")
	print("tower_event_encounter_visual: sanjeok_draw_calls=%d actor_removed_changed_pixels=%d texture=%s header_draw_calls=%d header_name=%s name_rect=%s" % [actor_probe.calls, changed, actor_probe.texture_path, header_probe.calls, header_probe.name, str(header_probe.name_rect)])
	if "--sanjeok-skill" in OS.get_cmdline_user_args():
		registry.get_cached_instance("tower_sanjeok_combat_state").set("cooldown_remaining_frames", 1234.0)
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	scoreboard.reset()
	main.set_process(true)
	main.set_physics_process(true)
	if not flow.restore_snapshot(snapshot, callback, main, registry):
		_fail("live encounter combat snapshot did not restore")
	await _encounter_wait_transition(main, event_driver)
	_encounter_freeze(main)
	scoreboard.start(2, 1, false, "player", 7)
	scoreboard.set("timer", 0.7)
	header_probe.name = ""
	await _encounter_capture(main, "sanjeok_restored_scoreboard.png")
	if header_probe.name != "산적":
		_fail("restored live scoreboard lost encounter name")
	if not actor_probe.texture_path.contains("_chibi_hf_"):
		_fail("restored live encounter lost Sanjeok art")
	if "--sanjeok-skill" in OS.get_cmdline_user_args():
		scoreboard.reset()
		if not is_equal_approx(float(registry.get_cached_instance("tower_sanjeok_combat_state").get("cooldown_remaining_frames")), 1800.0):
			_fail("event reentry must start its fresh combat cooldown")
		await _capture_sanjeok_skill(main, registry)
	if "--sanjeok-bomb" in OS.get_cmdline_user_args():
		scoreboard.reset()
		await preload("res://tools/tower_sanjeok_bomb_visual_probe.gd").run(self, main, registry)
	if "--sanjeok-cards" in OS.get_cmdline_user_args():
		scoreboard.reset()
		await preload("res://tools/tower_sanjeok_skillcard_visual_probe.gd").run(self, main, registry)
	if "--sanjeok-map" in OS.get_cmdline_user_args():
		scoreboard.reset()
		await _capture_sanjeok_map(main, registry)
	flags.debug_clear_vertical_slice_override()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("tower_event_encounter_visual: windowed=1 vulkan=1 size=760x750 production_transition=1 sanjeok_states=7 scoreboard_name=1 restored_name=1 runtime_cells=64 restored_art=1")
		print("tower_event_encounter_visual: captures=sanjeok_battle.png,sanjeok_scoreboard.png,sanjeok_restored_scoreboard.png")
		print("tower_event_encounter_visual: ok")
	else:
		for failure in _failures:
			push_error(failure)
	# A real battle scene must retire threaded work through its normal owner.
	main.set_process(true)
	# Baseline prewarm can leave this unused host outside the tree. Invoke its
	# existing cleanup explicitly in this standalone QA before clearing owners.
	var mythic: Object = registry.get_cached_instance("mythic_item_runtime")
	if mythic != null:
		var field_renderer: Object = mythic.get("field_effect_renderer")
		if field_renderer != null and field_renderer.has_method("tear_down_venom_mist_fx"):
			field_renderer.tear_down_venom_mist_fx(true)
	await process_frame
	await process_frame
	# Release the existing ritual host while its parent is stable. The baseline
	# PREDELETE destructor otherwise detaches it inside the parent's exit_tree.
	var presentation: Object = flow.get("_node_modal_state").get("_guardian_spring_presentation")
	var ritual: Node = presentation.get("_ritual_fx_host")
	if ritual != null and is_instance_valid(ritual):
		ritual.call("detach_from_parent")
		ritual.free()
		presentation.set("_ritual_fx_host", null)
	flow.call("_reset_runtime_state")
	callback = Callable()
	# Match the existing boss-entry QA's stable-parent retirement, invoking the
	# production teardown before the actual tree removal begins.
	main.call("_exit_tree")
	main.set_script(null)
	var coordinator := root.get_node_or_null("ApplicationQuitCoordinator")
	coordinator.request_quit(0 if _failures.is_empty() else 1)


func _encounter_skip_intros(main: Node) -> void:
	var registry: Object = main.get("gameplay_modules")
	var warmup: Object = registry.get_instance("battle_boot_warmup_controller")
	warmup.set("boot_warmup_finished", true)
	warmup.set("boot_warmup_step", 999)
	for key in ["penguin_logo_intro", "stage_landing_intro", "stage_ball_spawn_intro"]:
		var module: Object = registry.get_instance(key)
		if module.has_method("reset"):
			module.reset()
		module.set("active", false)
	registry.get_instance("stage_ball_spawn_intro").set("overlay_active", false)
	var controller: Object = registry.get_instance("battle_scene_flow_controller")
	controller.set("_battle_initialized", true)
	controller.set("_stage_landing_intro_started", true)
	controller.set("_ball_spawn_intro_started", true)


func _encounter_wait_transition(main: Node2D, event_driver: Object) -> void:
	var frames := 0
	while event_driver.is_stage_transition_loading_active() and frames < 7200:
		main.queue_redraw()
		await process_frame
		frames += 1
		if frames % 600 == 0:
			print("tower_event_encounter_visual: loading_frames=%d step=%s" % [frames, str(event_driver.get("_stage_transition_loading_work_step"))])
	if event_driver.is_stage_transition_loading_active():
		_fail("production encounter loading timed out")


func _encounter_freeze(main: Node2D) -> void:
	_encounter_skip_intros(main)
	main.set("boss_pos", Vector2(325, 25))
	main.set("player_pos", Vector2(310, 650))
	main.set("ball_active", false)
	main.set("waiting_for_serve", false)
	main.set_process(false)
	main.set_physics_process(false)


func _encounter_capture(main: Node2D, file_name: String, expected_size: Vector2i = VIEW_SIZE) -> Image:
	for frame in range(4):
		main.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var capture := root.get_texture().get_image()
	if capture == null or capture.get_size() != expected_size:
		_fail("encounter capture size mismatch: %s" % str(expected_size))
		return null
	if capture.save_png(ProjectSettings.globalize_path(OUTPUT_DIR.path_join(file_name))) != OK:
		_fail("could not save encounter capture")
	return capture


func _capture_sanjeok_map(main: Node2D, registry: Object) -> void:
	var art := preload("res://scripts/tower_ascent/tower_sanjeok_map_art.gd")
	_encounter_freeze(main)
	main.set("ball_pos", Vector2(380, 410))
	main.set("ball_active", true)
	var textures: Dictionary = main.get("battle_textures")
	if not art.ready(textures):
		_fail("real encounter transition did not prewarm every map layer")
		return
	if textures.has("sanjeok_map_floor_texture"):
		_fail("the retired generated floor is still loaded")
	var large: Image
	var no_border: Image
	var saved_border: Variant = textures["sanjeok_map_border_texture"]
	var clear_image := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	clear_image.fill(Color.TRANSPARENT)
	var clear_texture := ImageTexture.create_from_image(clear_image)
	for size in [Vector2i(1440, 900), Vector2i(2020, 1246)]:
		root.size = size
		DisplayServer.window_set_size(size)
		# Let retained HUD placements settle after the window resize.
		for settle in range(36):
			main.queue_redraw()
			await process_frame
		large = await _encounter_capture(main, "sanjeok_map_%dx%d.png" % [size.x, size.y], size)
		if _map_flat_floor_samples(large) < 7500:
			_fail("direct-drawn quiet floor is missing at %s" % str(size))
		var light_planks := _map_flat_floor_samples(large, art.PLANK_LIGHT)
		var dark_planks := _map_flat_floor_samples(large, art.PLANK_DARK)
		if light_planks < 5000 or dark_planks < 5000:
			_fail("staggered wood pattern is missing at %s" % str(size))
		print("sanjeok_stockade_map_visual: plank_samples size=%s light=%d dark=%d" % [str(size), light_planks, dark_planks])
		textures["sanjeok_map_border_texture"] = clear_texture
		var reverse_name := "sanjeok_map_border_removed_reverse.png" if size.x == 2020 else "sanjeok_map_border_removed_reverse_1440x900.png"
		no_border = await _encounter_capture(main, reverse_name, size)
		textures["sanjeok_map_border_texture"] = saved_border
		if not _map_frame_contacts(large, no_border, size):
			_fail("timber frame is detached from an edge or covers playable pixels at " + str(size))
	var border_changed := _map_changed_samples(large, no_border)
	if border_changed < 400: _fail("dedicated timber border is not visible in the production retained pass")
	var saved: Variant = textures["sanjeok_map_outer_texture"]
	textures.erase("sanjeok_map_outer_texture")
	var fallback := await _encounter_capture(main, "sanjeok_map_missing_layer_reverse.png", Vector2i(2020, 1246))
	textures["sanjeok_map_outer_texture"] = saved
	await _encounter_capture(main, "sanjeok_map_restored.png", Vector2i(2020, 1246))
	var changed := _map_changed_samples(large, fallback)
	if changed < 5000: _fail("missing map layer did not change production center and pillars")
	var flat_samples := _map_flat_floor_samples(large)
	var fallback_flat_samples := _map_flat_floor_samples(fallback)
	if fallback_flat_samples >= flat_samples / 5:
		_fail("ordinary map fallback retained the Sanjeok direct floor")
	print("sanjeok_stockade_map_visual: reverse_changed_samples=%d border_changed_samples=%d" % [changed, border_changed])
	print("sanjeok_stockade_map_visual: flat_floor_samples=%d fallback_flat_samples=%d" % [flat_samples, fallback_flat_samples])
	if _failures.is_empty():
		print("sanjeok_stockade_map_visual: ok sizes=1440x900,2020x1246 layers=3 missing_layer_reverse=1 restored=1")
		print("sanjeok_stockade_map_visual: border_pixels=1")
		print("sanjeok_stockade_map_visual: floor_direct_pixels=1 bitmap_layers=2 retired_floor_unloaded=1")
		print("sanjeok_stockade_map_visual: plank_palette_pixels=3")
		print("sanjeok_stockade_map_visual: frame_contact_edges=4 interior_clear=1 sizes=2")
	main.set("ball_active", false)
	registry.get_cached_instance("tower_sanjeok_combat_state").reset_round()


func _map_frame_contacts(before: Image, without: Image, size: Vector2i) -> bool:
	if before == null or without == null: return false
	var view_layout := preload("res://scripts/core/battle_view_layout.gd").new()
	var layout := view_layout.build_game_layout(Vector2(size), 760, 750)
	var game := Rect2(layout["game_offset"], layout["game_size"])
	var hits := [0, 0, 0, 0]
	var inside_changed := 0
	for index in range(100):
		var t := lerpf(0.15, 0.85, float(index) / 99.0)
		var x := lerpf(game.position.x, game.end.x, t)
		var y := lerpf(game.position.y, game.end.y, t)
		var outside := [Vector2(floorf(game.position.x) - 2, y), Vector2(ceilf(game.end.x) + 1, y), Vector2(x, floorf(game.position.y) - 2), Vector2(x, ceilf(game.end.y) + 1)]
		var inside := [Vector2(ceilf(game.position.x) + 2, y), Vector2(floorf(game.end.x) - 3, y), Vector2(x, ceilf(game.position.y) + 2), Vector2(x, floorf(game.end.y) - 3)]
		for edge in range(4):
			if _map_pixel_changed(before, without, outside[edge]): hits[edge] += 1
			if _map_pixel_changed(before, without, inside[edge]): inside_changed += 1
	print("sanjeok_stockade_map_visual: frame_contact size=%s left_right_top_bottom=%s inside_changed=%d" % [str(size), str(hits), inside_changed])
	return int(hits.min()) >= 90 and inside_changed == 0


func _map_pixel_changed(before: Image, after: Image, point: Vector2) -> bool:
	var a := before.get_pixel(int(point.x), int(point.y))
	var b := after.get_pixel(int(point.x), int(point.y))
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.08


func _map_flat_floor_samples(capture: Image, expected: Color = preload("res://scripts/tower_ascent/tower_sanjeok_map_art.gd").FLOOR_COLOR) -> int:
	if capture == null: return 0
	var count := 0
	for y in range(0, capture.get_height(), 4):
		for x in range(0, capture.get_width(), 4):
			var pixel := capture.get_pixel(x, y)
			if absf(pixel.r - expected.r) < 0.015 and absf(pixel.g - expected.g) < 0.015 and absf(pixel.b - expected.b) < 0.015:
				count += 1
	return count


func _map_changed_samples(before: Image, after: Image) -> int:
	var changed := 0
	if before == null or after == null or before.get_size() != after.get_size(): return 0
	for y in range(0, before.get_height(), 8):
		for x in range(0, before.get_width(), 8):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.1: changed += 1
	return changed


func _capture_sanjeok_skill(main: Node2D, registry: Object) -> void:
	var skill_size := Vector2i(1440, 900)
	root.size = skill_size
	DisplayServer.window_set_size(skill_size)
	var sanjeok: Object = registry.get_cached_instance("tower_sanjeok_combat_state")
	if sanjeok == null:
		_fail("Sanjeok skill owner was not prewarmed")
		return
	var update_driver: Object = registry.get_instance("battle_scene_update_driver")
	var callbacks: Dictionary = update_driver.get("_callbacks").build_frame_callbacks(main, registry)
	main.set("ball_active", true)
	main.set("ball_pos", Vector2(385, 450))
	main.set("ball_vel", Vector2(0, -20))
	main.set("ball_impact_boost", 1.0)
	main.set("ball_boost_decay_rate", 1.0)
	main.set("ball_min_boost", 1.0)
	main.set("boss_collision_cooldown", 0.0)
	main.set("player_collision_cooldown", 0.0)
	sanjeok.set("cooldown_remaining_frames", 0.0)
	callbacks["update_effects"].call(1.0 / 60.0)
	if not bool(sanjeok.get("preparing")):
		_fail("live approaching ball did not arm windup")
	await _encounter_capture(main, "sanjeok_skill_windup.png", skill_size)
	var trace: Array[Dictionary] = []
	var strike_seen := false
	var guard_seen := false
	var original_speed := 0.0
	var normal_return_speed := 0.0
	var strike_speed := 0.0
	var hold_start_tick := -1
	var hold_ball := Vector2.ZERO
	var hold_boss := Vector2.ZERO
	var energy_pixels := 0
	var actor_probe: Object = registry.get_instance("stage1_actor_renderer").get("boss_renderer")
	for tick in range(150):
		callbacks["update_boss_ai"].call(1.0 / 60.0)
		callbacks["update_ball"].call(1.0 / 60.0)
		callbacks["update_effects"].call(1.0 / 60.0)
		var velocity: Vector2 = main.get("ball_vel")
		var position: Vector2 = main.get("ball_pos")
		var effective_speed := velocity.length() * float(main.get("ball_impact_boost"))
		var boss_position: Vector2 = main.get("boss_pos")
		var holding: bool = sanjeok.is_holding_ball()
		trace.append({"tick": tick, "x": position.x, "y": position.y, "vx": velocity.x, "vy": velocity.y, "speed": effective_speed,
			"boss_x": boss_position.x, "boss_y": boss_position.y, "holding": holding, "charge_remaining": sanjeok.charge_remaining_frames,
			"attack_frame": sanjeok.get_draw_context().get("boss_hit_frame", -1)})
		if holding:
			if hold_start_tick < 0:
				hold_start_tick = tick
				hold_ball = position
				hold_boss = boss_position
				normal_return_speed = float(sanjeok.get("normal_return_speed"))
				await _encounter_capture(main, "sanjeok_skill_charge_start.png", skill_size)
			if velocity != Vector2.ZERO or position != hold_ball or boss_position != hold_boss:
				_fail("charge must pin both ball and boss: %s" % str(trace.back()))
			if tick == hold_start_tick + 30:
				var with_energy := await _encounter_capture(main, "sanjeok_skill_charge_mid.png", skill_size)
				var textures: Dictionary = main.get("battle_textures")
				var saved_glow: Variant = textures.get("sanjeok_charge_glow")
				var saved_mote: Variant = textures.get("sanjeok_charge_mote")
				textures["sanjeok_charge_glow"] = null
				textures["sanjeok_charge_mote"] = null
				var without_energy := await _encounter_capture(main, "sanjeok_skill_charge_without_energy.png", skill_size)
				var without_energy_next := await _encounter_capture(main, "sanjeok_skill_charge_without_energy_next.png", skill_size)
				textures["sanjeok_charge_glow"] = saved_glow
				textures["sanjeok_charge_mote"] = saved_mote
				if with_energy != null and without_energy != null:
					var layout := preload("res://scripts/core/battle_view_layout.gd").new().build_game_layout(Vector2(skill_size), 760, 750)
					var scale: Vector2 = Vector2(layout["game_size"]) / Vector2(760, 750)
					var region := Rect2(Vector2(layout["game_offset"]) + (hold_ball - Vector2(80, 80)) * scale, Vector2(160, 160) * scale)
					region = region.intersection(Rect2(Vector2.ZERO, Vector2(skill_size)))
					energy_pixels = _count_changed_pixels(with_energy, without_energy, region, 0.04)
					var ambient_pixels := _count_changed_pixels(without_energy, without_energy_next, region, 0.04)
					if energy_pixels < ambient_pixels * 2 + 150:
						_fail("charge pixels must exceed ordinary ball animation: charge=%d ambient=%d" % [energy_pixels, ambient_pixels])
				if energy_pixels < 150:
					_fail("charge bitmap pixel counterproof missing: %d" % energy_pixels)
			if tick == hold_start_tick + 59:
				await _encounter_capture(main, "sanjeok_skill_charge_end.png", skill_size)
				if int(actor_probe.draw_state.get("hit_frame", -1)) != 1:
					_fail("production actor must hold raised frame 1")
		if not strike_seen and float(sanjeok.get("restore_speed")) > 0.0:
			strike_seen = true
			original_speed = float(sanjeok.get("restore_speed"))
			strike_speed = effective_speed
			if not is_zero_approx(velocity.x) or not is_equal_approx(effective_speed, normal_return_speed * 1.5) or normal_return_speed <= original_speed:
				_fail("live strike must be vertical and exactly 1.5x ordinary return: %s" % str(trace.back()))
			await _encounter_capture(main, "sanjeok_skill_impact.png", skill_size)
			if tick - hold_start_tick != 60 or int(actor_probe.draw_state.get("hit_frame", -1)) != 3:
				_fail("release must coincide with attack frame 3 after 60 ticks")
		elif strike_seen and velocity.y < 0.0 and float(sanjeok.get("restore_speed")) == 0.0:
			guard_seen = true
			if not is_equal_approx(effective_speed, original_speed):
				_fail("live guard restore mismatch: %f != %f" % [effective_speed, original_speed])
			await _encounter_capture(main, "sanjeok_skill_guard.png", skill_size)
			break
		if strike_seen and velocity.y > 0.0 and not is_equal_approx(effective_speed, strike_speed):
			_fail("strike speed changed before player defense")
		main.queue_redraw()
		await process_frame
	if not strike_seen or not guard_seen:
		_fail("live strike/guard route missing: strike=%s guard=%s" % [strike_seen, guard_seen])
	var hud: Dictionary = sanjeok.get_hud_context()
	var entries: Array = hud.get("sanjeok_boss_skill_hud_skills", [])
	if entries.size() != 2 or str(entries[0].get("id", "")) != "sanjeok_club_strike" or str(entries[1].get("id", "")) != "sanjeok_powder_bomb":
		_fail("Sanjeok HUD must contain its two dedicated skills")
	var trace_file := FileAccess.open(OUTPUT_DIR.path_join("sanjeok_skill_trace.json"), FileAccess.WRITE)
	if trace_file != null:
		trace_file.store_string(JSON.stringify({"original_speed": original_speed, "normal_return_speed": normal_return_speed, "strike_speed": strike_speed, "guard_seen": guard_seen, "energy_pixels": energy_pixels, "hold_start_tick": hold_start_tick, "frames": trace}, "  "))
		trace_file.close()
	print("sanjeok_club_strike_visual: original=%f strike=%f guard=%s frames=%d" % [original_speed, strike_speed, guard_seen, trace.size()])
	print("sanjeok_club_strike_visual: ordinary_return=%f strike=%f" % [normal_return_speed, strike_speed])
	if _failures.is_empty():
		print("sanjeok_club_strike_visual: ok size=1440x900 production_ball=1 windup=1 vertical=1 boost=1.5 guard_restore=1 hud_only_sanjeok=1")
		print("sanjeok_club_strike_visual: reentry_cooldown=1")
		print("sanjeok_club_strike_visual: baseline=ordinary_return incoming_restore=1")
		print("sanjeok_club_strike_visual: charge_seconds=1 pinned_ball=1 pinned_boss=1 release_frame=3 energy_pixels=%d" % energy_pixels)
	main.set("ball_active", false)
	sanjeok.reset_round()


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
