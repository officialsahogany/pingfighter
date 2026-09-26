extends "res://tests/tower_ascent_guardian_spring_node_smoke.gd"

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const PrayerPresentation := preload("res://scripts/tower_ascent/tower_guardian_spring_presentation_state.gd")
const PrayerHost := preload("res://scripts/tower_ascent/tower_guardian_spring_ritual_fx_host.gd")
const PrayerRenderer := preload("res://scripts/tower_ascent/tower_guardian_spring_prayer_result_renderer.gd")
const RpgDialogue := preload("res://scripts/tower_ascent/tower_rpg_dialogue_state.gd")
const BlessingPso := preload("res://scripts/core/battle_pso_prewarmer.gd")
const RESULT_LINE := "모든 능력치가 3% 증가하였습니다."
var _checks := 0
var _completed_legs := 0


class PrayerAudio:
	extends RefCounted
	var bursts := 0
	func play_tower_spring_chosik_learn() -> void:
		bursts += 1


func _initialize() -> void:
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	call_deferred("_run_prayer_checks")


func _run_prayer_checks() -> void:
	_verify_prayer_flow()
	_verify_auto_route_rng_matches_the_existing_exit()
	_verify_prayer_state_and_lifetime()
	_verify_prayer_locale_and_prewarm()
	_expect(_completed_legs == 3, "all SP1 legs reached their terminal checkpoints")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	await process_frame
	await process_frame
	print("SP1 checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.is_empty():
		print("tower_guardian_spring_prayer_result_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_prayer_flow() -> void:
	var fixture := _build_fixture()
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	fixture.registry.instances["tower_ascent_flow_owner"] = flow
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "spring-prayer-result", "map_seed": _initial_route_seed,
		"node_modal_kind": "guardian_spring", "run_state": {"muhon": 10}, "registry": fixture.registry,
	}), "production Tower entry opens")
	_expect(TowerAscentNodeArrivalTestFixture.advance_to_node_modal(flow, "guardian_spring", owner), "real node arrival")
	var modal: Object = flow.get("_node_modal_state")
	var presentation: Object = modal.get("_guardian_spring_presentation")
	_expect(bool(presentation.get_debug_state().get("prayer_portrait_cached", false)), "entry prewarm caches current player portrait")
	print("SP1 portrait_prewarm_usec=%d" % int(presentation.get_debug_state().get("prayer_portrait_prewarm_usec", -1)))
	flow.call("_reveal_guardian_spring_menu")
	var action := _find_action_with_operation(flow.get_node_modal_view_model().get("actions", []), "prayer")
	_expect(not action.is_empty(), "production menu offers prayer")
	flow.call("_confirm_node_modal_action", action)
	flow.update_selective(1.99, owner)
	_expect(str(presentation.get_debug_state().phase) == "prayer", "prayer stays unskippable for two seconds")
	flow.update_selective(0.01, owner)
	_expect(presentation.is_prayer_result_active(), "SP1_BEGIN ritual completion enters prayer_result")
	var run_state: Object = flow.get("_run_state")
	_expect(run_state.get_prayer_count() == 1, "ritual applies prayer exactly once")
	_expect(modal.has_active_guardian_spring_ritual(), "result belongs to RITUAL_PHASES")
	_expect(not flow.can_open_node_modal_side_overlay(), "result blocks side overlays")
	var saved_during_result: Dictionary = flow.export_persistable_snapshot()
	_expect(not str(saved_during_result).contains("prayer_result"), "result state never enters autosave payload")
	var restored := TowerAscentFlowOwner.new()
	var restore_owner := FakeOwner.new()
	fixture.registry.instances["tower_ascent_flow_owner"] = restored
	_expect(restored.restore_snapshot(saved_during_result, Callable(), restore_owner, fixture.registry), "result-time snapshot restores")
	var restored_debug: Dictionary = restored.get_guardian_spring_presentation_debug_state()
	_expect(str(restored_debug.get("phase", "")) == "menu" and int(restored_debug.get("action_dispatch_count", -1)) == 0, "restore goes to menu without redispatch")
	_expect(bool(restored_debug.get("prayer_portrait_cached", false)), "restore bypassing prepare still prewarms portrait")
	_finish_flow(restored, restore_owner)
	fixture.registry.instances["tower_ascent_flow_owner"] = flow
	var wind_before: int = flow.get_route_wind_roll_count()
	for step in range(10):
		flow.update_selective(0.10, owner)
		_expect(flow.get_phase_name() == "NODE_MODAL", "SP1_HOLD automatic route waits for result dismissal %d" % step)
	flow.call("_handle_node_modal_input", _key(KEY_ENTER))
	_expect(presentation.is_prayer_result_active() and int(presentation.get_debug_state().prayer_result_visible_character_count) == 0, "SP1_EARLY pre-burst Enter neither skips nor dismisses")
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 600), true))
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 600), false))
	_expect(presentation.is_prayer_result_active() and int(presentation.get_debug_state().prayer_result_visible_character_count) == 0, "SP1_EARLY pre-burst click neither skips nor dismisses")
	_expect(int(presentation.get_debug_state().action_dispatch_count) == 1, "result input never redispatches")
	# A press made before burst must not arm a post-burst release.
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 600), true))
	flow.update_selective(0.41, owner)
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 600), false))
	_expect(int(presentation.get_debug_state().prayer_result_visible_character_count) < RESULT_LINE.length(), "held pre-burst press cannot skip typing after burst")
	flow.call("_handle_node_modal_input", _key(KEY_ESCAPE))
	flow.call("_handle_node_modal_input", _key(KEY_ENTER, true))
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 600), true))
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 300), false))
	_expect(presentation.is_prayer_result_active() and int(presentation.get_debug_state().prayer_result_visible_character_count) < RESULT_LINE.length(), "escape, echo and region-crossing drag do not activate")
	flow.call("_handle_node_modal_input", _key(KEY_ENTER))
	_expect(int(presentation.get_debug_state().prayer_result_visible_character_count) == RESULT_LINE.length(), "first activation reveals all text")
	_expect(presentation.is_prayer_result_active(), "typing skip retains result")
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 600), true))
	flow.call("_handle_node_modal_input", _mouse(Vector2(380, 600), false))
	_expect(str(presentation.get_debug_state().phase) == "menu", "second activation dismisses to menu")
	flow.update_selective(0.10, owner)
	_expect(flow.get_phase_name() == "NODE_MODAL", "existing receipt hold begins after dismissal")
	flow.update_selective(0.36, owner)
	_expect(flow.get_phase_name() == "ROUTE_AIM", "dismissed result resumes existing automatic route")
	_expect(flow.get_route_wind_roll_count() == wind_before + 1, "result path rolls wind exactly once")
	_expect(run_state.get_prayer_count() == 1, "all inputs preserve one application")
	_expect(not presentation.get_ritual_fx_status().get("active", true), "stage transition retires host")
	_finish_flow(flow, owner)
	fixture.registry.instances.clear()
	fixture.codex.clear()
	_completed_legs += 1


func _verify_prayer_state_and_lifetime() -> void:
	var state := PrayerPresentation.new()
	var audio := PrayerAudio.new()
	state.prewarm_ritual_fx()
	state.prewarm_prayer_portrait("smasher")
	var portrait := state.get_prewarmed_prayer_portrait()
	state.configure(true, Vector2(380, 690), audio)
	_expect(not state.begin_prayer_result(RESULT_LINE, portrait), "result rejects statue phase")
	state.reveal_menu()
	_expect(state.begin_prayer_result(RESULT_LINE, portrait), "menu accepts result")
	_expect(not state.begin_prayer_result(RESULT_LINE, portrait), "result cannot begin twice")
	state.advance(1.40)
	_expect(audio.bursts == 1, "burst audio fires once at 1.40")
	var model := state.build_visual_model([])
	var result: Dictionary = model.prayer_result
	_expect(result.stage == "burst" and float(result.flash) == 1.0, "burst timeline has peak white-gold fill")
	_expect((result.portrait_rect as Rect2) == Rect2(160, 72, 440, 440), "canonical full-texture portrait placement")
	_expect((result.rpg_dialogue.npc_portrait_rect as Rect2) == Rect2(), "dialogue has no second portrait")
	var host: Node2D = state.get_ritual_fx_host()
	var context := {"phase": "prayer_result", "operation": "prayer", "center": Vector2(380, 292), "content_scale": 1.0,
		"prayer_result": result, "dialogue_chrome_rect": result.rpg_dialogue.dialogue_chrome_rect}
	_expect(host.sync_ritual(context), "production result host sync succeeds")
	_expect(bool(host.get_pipeline_status().prayer_portrait_present), "host binds prewarmed portrait")
	var bursts: int = host.get_pipeline_status().burst_fire_count
	host.sync_ritual(context)
	_expect(host.get_pipeline_status().burst_fire_count == bursts, "repeated draw does not repeat burst")
	state.advance(30.0)
	_expect(state.is_prayer_result_active() and audio.bursts == 1, "dialogue holds indefinitely with one audio cue")
	state.dismiss_prayer_result()
	_verify_retired(state, "dismiss")
	state.begin_prayer_result(RESULT_LINE, portrait)
	host.sync_ritual(context)
	var forced: int = state.get_debug_state().forced_cleanup_count
	state.close_scene()
	_expect(state.get_debug_state().forced_cleanup_count == forced + 1, "close counts one forced cleanup")
	_verify_retired(state, "close")
	# All screen touch IDs must be paired; a different finger cannot dismiss.
	state.configure(true)
	state.reveal_menu()
	state.begin_prayer_result(RESULT_LINE, portrait)
	state.advance(1.40)
	state.handle_prayer_result_input(_touch(1, true), Vector2(760,750))
	state.handle_prayer_result_input(_touch(2, false), Vector2(760,750))
	_expect(state.get_debug_state().prayer_result_visible_character_count == 0, "touch release must match finger")
	state.handle_prayer_result_input(_touch(1, false), Vector2(760,750))
	_expect(state.get_debug_state().prayer_result_visible_character_count == RESULT_LINE.length(), "paired touch skips typing")
	state.close_scene()
	_completed_legs += 1


func _verify_retired(state: Object, boundary: String) -> void:
	var status: Dictionary = state.get_ritual_fx_status()
	_expect(not status.active and not status.visible and not status.tween_active and not status.prayer_portrait_present and not status.prayer_portrait_visible,
		"%s retires host, tweens and portrait reference" % boundary)
	for key in ["ambient_emitting", "rise_emitting", "burst_emitting", "converge_emitting"]:
		_expect(not bool(status.get(key, true)), "%s stops %s" % [boundary, key])


func _verify_prayer_locale_and_prewarm() -> void:
	for locale in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		var translations: Dictionary = TowerAscentNodeModalLocalization.TEXT_BY_LOCALE[locale]
		_expect(translations.has(TowerAscentNodeModalLocalization.KEY_SPRING_PRAYER_RESULT_LINE), "result locale %s exists" % locale)
	_expect(TowerAscentNodeModalLocalization.format_bonus_pct(3.0) == "3", "integer bonus format")
	_expect(TowerAscentNodeModalLocalization.format_bonus_pct(3.5) == "3.5", "fractional bonus format")
	_expect(TowerAscentNodeModalLocalization.text(TowerAscentNodeModalLocalization.KEY_SPRING_PRAYER_COMPLETED, {"bonus": 3.0}) == "모든 능력치가 3.0%p 상승했다!", "receipt remains byte-compatible")
	_expect(BlessingPso.SHADER_PSO_COVERAGE.get(PrayerHost.PRAYER_BLESSING_SHADER_PATH, "") == "battle_pso.step30", "blessing shader has PSO owner")
	var pso := FileAccess.get_file_as_string("res://scripts/core/battle_pso_prewarmer.gd")
	_expect(_function_text(pso, "_prewarm_tower_guardian_spring_ritual_shader_states").contains("TowerSpringPrayerBlessingShader"), "PSO dispatch actually draws blessing shader")
	for source_path in ["res://scripts/tower_ascent/tower_guardian_spring_ritual_fx_host.gd", "res://scripts/tower_ascent/tower_guardian_spring_prayer_result_renderer.gd"]:
		var source := FileAccess.get_file_as_string(source_path)
		for method in (["sync_on_canvas", "sync_ritual", "_apply_prayer_result"] if source_path.contains("fx_host") else ["draw"]):
			var body := _function_text(source, method)
			_expect(not body.is_empty(), "hot-path source gate is not empty: %s" % method)
			for forbidden in ["ResourceLoader", "FileAccess", ".new()", "Image.create", "load_texture"]:
				_expect(not body.contains(forbidden), "%s has no resource allocation/probe: %s" % [method, forbidden])
	_completed_legs += 1


func _function_text(source: String, method: String) -> String:
	var start := source.find("func %s(" % method)
	if start < 0:
		return ""
	return SourceContractFunctionBody.extract(source, "func %s(" % method)


func _key(code: Key, echo: bool = false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	event.echo = echo
	return event


func _mouse(position: Vector2, pressed: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = pressed
	return event


func _touch(index: int, pressed: bool) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = Vector2(380, 600)
	event.pressed = pressed
	return event


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
