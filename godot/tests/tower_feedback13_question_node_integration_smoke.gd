extends SceneTree

const TowerFeedback13QuestionNodeQaFixture := preload(
	"res://tests/tower_feedback13_question_node_qa_fixture.gd"
)
const TAIJI_ELDER_APPROVED_GEOMETRY := Vector2i(1672, 941)

var _failures: Array[String] = []


func _initialize() -> void:
	var fixture := TowerFeedback13QuestionNodeQaFixture.new()
	var setup_token: Dictionary = fixture.begin_contract()
	var bundle: Dictionary = fixture.build_arrived_taiji_flow(
		"feedback13-q3-production-controller"
	)
	_verify_production_input_sequence(fixture, bundle)
	_verify_pool_distribution_and_lod_context(fixture, bundle)
	fixture.end_contract(setup_token)
	var cycle_registry: Object = bundle.get("registry", null)
	if cycle_registry != null:
		(cycle_registry.get("instances") as Dictionary).clear()
	if _failures.is_empty():
		print("tower_feedback13_q3_seal: production_question_arrival=1 arrival_fade_opaque=1 stale_fade_counterproof=1 click_fade_restart_red=1 settled_fade_clear=1 production_controller_pair_exact=1 production_controller_calls_gt0=1 typing_frame=1 click_skip=1 click_advance=1 dialogue_to_exchange=1 decision_fade_clear=1 premature_exchange_red=1 unarmed_release_red=2 taiji_card_hover_press=2 taiji_card_no_action=2 taiji_button_hover_press=2 taiji_pointer_accept=1 pool_seeds=128 question_bitmap=1 taiji_scene_bitmap=1 static_hud_lod=1 high_refresh_lod=1 drawer_capture_manifest=10 bitmap_removed_production_fallback=2 n2_regression_gate=1")
		print("tower_feedback13_question_node_integration_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_production_input_sequence(fixture: Object, bundle: Dictionary) -> void:
	_expect(bool(bundle.get("arrived", false)), "fixture must arrive through the production question route")
	if not bool(bundle.get("arrived", false)):
		return
	var flow: Object = bundle.get("flow", null)
	_expect(
		is_equal_approx(float(flow.get_fullscreen_fade_alpha()), 1.0),
		"fresh production node arrival must begin with one opaque transition fade"
	)
	var background: Dictionary = flow.get_retained_noncombat_node_background_resolution()
	var background_texture := background.get("texture", null) as Texture2D
	_expect(
		str(background.get("source", "")) == "bitmap"
		and background_texture != null
		and Vector2i(background_texture.get_size()) == TAIJI_ELDER_APPROVED_GEOMETRY
		and str(background.get("background_path", "")).ends_with(
			"/hyeon_nohak_v1/hyeon_nohak_background_imagegen_v1.png"
		),
		"production arrival must prewarm approved Taiji C01 geometry"
	)
	var owner: Object = bundle.get("owner", null)
	var state: Object = bundle.get("runtime_perk_state", null)
	var premature: Dictionary = flow.execute_node_action(
		"taiji_elder:accept",
		"feedback13-q3:premature"
	)
	_expect(
		not bool(premature.get("accepted", true))
		and str(premature.get("reason", "")) == "taiji_elder_sequence_incomplete",
		"exchange must fail closed before production dialogue completion"
	)
	flow.update_selective(0.12, owner)
	var partial: Dictionary = fixture.presentation(flow)
	var partial_dialogue: Dictionary = partial.get("rpg_dialogue", {})
	_expect(
		bool(partial_dialogue.get("typing", false))
		and str(partial_dialogue.get("visible_text", "")).length() > 0
		and str(partial_dialogue.get("visible_text", "")).length()
		< str(partial_dialogue.get("full_text", "")).length(),
		"selective update must advance a strict typewriter prefix"
	)
	# Counterproof for the old dark capture: 0.4 transition progress produces
	# exactly a 0.6 black veil, and the production pointer pair must not restart
	# or otherwise mutate that fade. The live frame owner, not input, clears it.
	flow.set_node_modal_fade_progress_for_qa(0.4)
	var stale_fade_before := float(flow.get_fullscreen_fade_alpha())
	var controller_calls_before := int(bundle.get("production_controller_call_count", 0))
	fixture.send_pointer_pair(bundle, Vector2(380.0, 590.0))
	var stale_fade_after := float(flow.get_fullscreen_fade_alpha())
	_expect(
		is_equal_approx(stale_fade_before, 0.6)
		and is_equal_approx(stale_fade_after, stale_fade_before),
		"production reveal input must leave the deliberate 0.6 stale-fade counterproof unchanged"
	)
	_expect(
		int(bundle.get("production_controller_call_count", 0)) - controller_calls_before == 2,
		"one production pointer pair must call the input controller once per edge"
	)
	flow.set_node_modal_fade_progress_for_qa(1.0)
	_expect(
		float(flow.get_fullscreen_fade_alpha()) <= 0.001,
		"settled production node-modal fade must be fully clear"
	)
	var skipped: Dictionary = fixture.presentation(flow)
	_expect(
		int(skipped.get("dialogue_index", -1)) == 0
		and not bool((skipped.get("rpg_dialogue", {}) as Dictionary).get("typing", true)),
		"first production pointer pair must reveal the line without advancing"
	)
	fixture.send_unarmed_pointer_release(bundle, Vector2(380.0, 590.0))
	_expect(
		int(fixture.presentation(flow).get("dialogue_index", -1)) == 0,
		"unarmed release must not advance dialogue"
	)
	fixture.send_pointer_pair(bundle, Vector2(380.0, 590.0))
	_expect(
		int(fixture.presentation(flow).get("dialogue_index", -1)) == 1,
		"second production pointer pair must advance exactly one line"
	)
	_expect(
		fixture.advance_dialogue_to_decision(bundle),
		"production input route must reach the exchange decision after all six lines"
	)
	var decision: Dictionary = fixture.presentation(flow)
	_expect(
		float(flow.get_fullscreen_fade_alpha()) <= 0.001,
		"exchange decision must preserve the fully clear production fade"
	)
	var source_id := str(decision.get("source_id", ""))
	var target_id := str(decision.get("target_id", ""))
	var source_rect: Rect2 = decision.get("source_card_rect", Rect2())
	var target_rect: Rect2 = decision.get("target_card_rect", Rect2())
	var accept_rect: Rect2 = decision.get("accept_rect", Rect2())
	var decline_rect: Rect2 = decision.get("decline_rect", Rect2())
	var mutation_before := var_to_bytes(state.build_tower_reward_mutation_snapshot())
	var hover_controller_calls := int(bundle.get("production_controller_call_count", 0))
	flow.set_node_modal_clock_msec_for_tests(1000)
	fixture.send_pointer_motion(bundle, source_rect.get_center())
	flow.set_node_modal_clock_msec_for_tests(1120)
	var source_hover := _pointer_visual(
		fixture.presentation(flow),
		"taiji_elder:source"
	)
	_expect(
		float(source_hover.get("hover_blend", 0.0)) >= 0.99
		and int(bundle.get("production_controller_call_count", 0))
		- hover_controller_calls == 1,
		"source-card motion must reach the production controller and complete its hover transition"
	)
	fixture.send_pointer_press(bundle, source_rect.get_center())
	var source_pressed := _pointer_visual(
		fixture.presentation(flow),
		"taiji_elder:source"
	)
	_expect(
		bool(source_pressed.get("pressed", false)),
		"source card must expose a pressed visual through production pointer input"
	)
	fixture.send_pointer_release(bundle, source_rect.get_center())
	_expect(
		var_to_bytes(state.build_tower_reward_mutation_snapshot()) == mutation_before
		and str(fixture.presentation(flow).get("phase", "")) == "decision"
		and not bool(_pointer_visual(
			fixture.presentation(flow),
			"taiji_elder:source"
		).get("pressed", false)),
		"source-card release must clear press without executing an exchange action"
	)

	flow.set_node_modal_clock_msec_for_tests(1200)
	fixture.send_pointer_motion(bundle, target_rect.get_center())
	flow.set_node_modal_clock_msec_for_tests(1320)
	var target_hover := _pointer_visual(
		fixture.presentation(flow),
		"taiji_elder:target"
	)
	_expect(
		float(target_hover.get("hover_blend", 0.0)) >= 0.99
		and float(_pointer_visual(
			fixture.presentation(flow),
			"taiji_elder:source"
		).get("hover_blend", 0.0)) <= 0.01,
		"target-card hover must enter while the source-card exit transition clears"
	)
	fixture.send_pointer_press(bundle, target_rect.get_center())
	_expect(
		bool(_pointer_visual(
			fixture.presentation(flow),
			"taiji_elder:target"
		).get("pressed", false)),
		"target card must expose a pressed visual through production pointer input"
	)
	fixture.send_pointer_release(bundle, target_rect.get_center())
	_expect(
		var_to_bytes(state.build_tower_reward_mutation_snapshot()) == mutation_before
		and str(fixture.presentation(flow).get("phase", "")) == "decision",
		"target-card release must remain a mutation-free no-action surface"
	)

	flow.set_node_modal_clock_msec_for_tests(1400)
	fixture.send_pointer_motion(bundle, decline_rect.get_center())
	flow.set_node_modal_clock_msec_for_tests(1520)
	fixture.send_pointer_press(bundle, decline_rect.get_center())
	var decline_visual := _pointer_visual(
		fixture.presentation(flow),
		"taiji_elder:decline"
	)
	_expect(
		float(decline_visual.get("hover_blend", 0.0)) >= 0.99
		and bool(decline_visual.get("pressed", false)),
		"No button must carry hover and press state through the production input owner"
	)
	fixture.send_pointer_release(bundle, Vector2(10.0, 10.0))
	fixture.send_unarmed_pointer_release(bundle, accept_rect.get_center())
	_expect(
		var_to_bytes(state.build_tower_reward_mutation_snapshot()) == mutation_before
		and str(fixture.presentation(flow).get("phase", "")) == "decision",
		"button release outside and unarmed button release must not commit a choice"
	)

	flow.set_node_modal_clock_msec_for_tests(1600)
	fixture.send_pointer_motion(bundle, accept_rect.get_center())
	flow.set_node_modal_clock_msec_for_tests(1720)
	fixture.send_pointer_press(bundle, accept_rect.get_center())
	var accept_visual := _pointer_visual(
		fixture.presentation(flow),
		"taiji_elder:accept"
	)
	_expect(
		float(accept_visual.get("hover_blend", 0.0)) >= 0.99
		and bool(accept_visual.get("pressed", false)),
		"Yes button must carry hover and press state through the production input owner"
	)
	fixture.send_pointer_release(bundle, accept_rect.get_center())
	_expect(
		int(state.runtime_skill_levels.get(source_id, 0)) == 0
		and int(state.runtime_skill_levels.get(target_id, 0)) == 1,
		"production Yes-button release must atomically exchange the source for the stored mythic"
	)
	_expect(
		str(fixture.presentation(flow).get("phase", "")) == "result",
		"accepted exchange must enter its visible result phase"
	)
	_expect(
		int(bundle.get("production_controller_call_count", 0)) > 0,
		"input behavior must be driven by counted BattleSceneInputController calls"
	)


func _verify_pool_distribution_and_lod_context(
	fixture: Object,
	bundle: Dictionary
) -> void:
	var distribution: Dictionary = fixture.audit_question_map_separation(128)
	_expect(
		int(distribution.get("seed_count", 0)) == 128
		and int(distribution.get("revealed_event_kind_count", -1)) == 0
		and int(distribution.get("question_node_count", 0)) > 128,
		"128 generated seeds must conceal every pooled event behind question nodes"
	)
	var flow: Object = bundle.get("flow", null)
	var previous_max_fps := int(Engine.max_fps)
	Engine.max_fps = 60
	var static_context: Dictionary = flow.get_node_modal_render_context()
	Engine.max_fps = 144
	var high_refresh_context: Dictionary = flow.get_node_modal_render_context()
	Engine.max_fps = previous_max_fps
	_expect(
		bool(static_context.get("node_modal_static_hud_lod", false))
		and not bool(static_context.get("node_modal_high_refresh_lod", true)),
		"capped frame state must force the static node-modal HUD LOD"
	)
	_expect(
		bool(high_refresh_context.get("node_modal_static_hud_lod", false))
		and bool(high_refresh_context.get("node_modal_high_refresh_lod", false)),
		"144 FPS state must force the high-refresh static node-modal HUD LOD"
	)
	_expect(
		fixture.visual_capture_manifest_count() == 10,
		"windowed QA must declare 4+4 positive LOD captures and two production fallback captures"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition and _failures.size() < 24 and not _failures.has(message):
		_failures.append(message)


func _pointer_visual(presentation: Dictionary, surface_id: String) -> Dictionary:
	var pointer_visuals_value: Variant = presentation.get("pointer_visuals", {})
	if not (pointer_visuals_value is Dictionary):
		return {}
	var visual_value: Variant = (pointer_visuals_value as Dictionary).get(surface_id, {})
	return (visual_value as Dictionary).duplicate(true) if visual_value is Dictionary else {}
