extends SceneTree
# expect-zero-object-leaks

const Fixture := preload("res://tests/support/tower_sanjeok_event_test_fixture.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const Background := preload("res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd")
const Pool := preload("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd")
const Text := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Driver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const EncounterFixture := preload("res://tests/tower_event_encounter_registry_smoke.gd")
const SanjeokIdentity := preload("res://scripts/tower_ascent/tower_sanjeok_combat_identity.gd")
const SceneContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
var _failures: Array[String] = []
var _requests: Array[Dictionary] = []
var _checks := 0


func _initialize() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	Language.set_test_locale_override("ko")
	_verify_catalog_copy_and_pool()
	_verify_pay(1000)
	_verify_pay(999)
	_verify_combat()
	Language.set_test_locale_override("")
	Flags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_sanjeok_event: original_copy=15 locales=7 intro=4 shadow_monologue_reveal=1 pay_once=1 insufficient_999=1 reply_order=3 currency_fx=1 state_last=1 full_restore=1 transition=stage1_podo victory_defeat=2 reward_once=1 floor_row_unchanged=1 fallback=rest,sanjeok reentry_fields=32 checks=%d" % _checks)
		print("tower_sanjeok_event_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _verify_catalog_copy_and_pool() -> void:
	var catalog := Catalog.new()
	_expect(catalog.validate_registry().accepted and catalog.get_descriptor_ids() == ["monkey_forest", "sanjeok"], "only authored event descriptors are registered")
	var descriptor := catalog.get_descriptor("sanjeok")
	_expect(descriptor.phases.is_empty() and descriptor.final_question_key == Text.KEY_STATUS_READY, "empty phases reuse existing system question")
	var empty_question := descriptor.duplicate(true)
	empty_question.final_question_key = ""
	_expect(not Catalog.validate_descriptor(empty_question).accepted, "empty final question remains rejected")
	var expected := {
		Text.KEY_SANJEOK_TITLE: "산적",
		Text.KEY_SANJEOK_DESCRIPTION: "숲길을 막아선 자가 있습니다.",
		Text.KEY_SANJEOK_UNKNOWN: "???",
		Text.KEY_SANJEOK_INTRO_1: "어이",
		Text.KEY_SANJEOK_INTRO_2: "숲속 멀리서 숲속 멀리서 호랑이가죽으로 된 거적대기를 입은 험상궂게 생긴 녀석이 다가온다",
		Text.KEY_SANJEOK_INTRO_3: "어이 형씨 좋게 협조하면 그냥 보내줄께",
		Text.KEY_SANJEOK_INTRO_4: "다 먹고살자고 하는건데 서로 상부상조하자고~",
		Text.KEY_SANJEOK_PAY: "1000금화를 건내준다",
		Text.KEY_SANJEOK_FIGHT: "산적과 맞서 싸운다",
		Text.KEY_SANJEOK_PAY_REPLY_1: "역시 대화가 통하는 녀석이잖아~!",
		Text.KEY_SANJEOK_PAY_REPLY_2: "무사히 살려는 줄께 ~ 지나가봐",
		Text.KEY_SANJEOK_PAY_REPLY_3: "산적이 흡족한 웃음을 지으며 가던길을 갔다",
		Text.KEY_SANJEOK_FIGHT_REPLY: "그 표정은 뭐야? 네놈이 실성했구나 !",
		Text.KEY_SANJEOK_VICTORY: "잠깐만 .. 살려줘!! 그만해",
		Text.KEY_SANJEOK_DEFEAT: "그러니까 왜 까불어?",
	}
	for key: String in expected:
		_expect(Text.text(key) == expected[key], "exact Korean transcription: %s" % key)
		for locale: String in Language.SUPPORTED_LANGUAGES:
			var table: Dictionary = Text.TEXT_BY_LOCALE[locale]
			_expect(table.has(key) and not str(table.get(key, "")).is_empty(), "explicit translation %s:%s" % [locale, key])
			if key == Text.KEY_SANJEOK_UNKNOWN: _expect(table[key] == "???", "anonymous nameplate in %s" % locale)
	_expect(Text.get_missing_translation_locales().is_empty(), "seven locale completeness")
	var background := Background.new()
	var resolution := background.prewarm_node_kind("sanjeok")
	_expect(resolution.ready and resolution.source == "bitmap" and resolution.texture != null, "sanjeok uses the approved prewarmed forest bitmap")
	var pool := Pool.new()
	pool.begin_run(719)
	_expect(pool.call("_get_exhausted_fallback_event_ids") == ["rest", "sanjeok"], "exhausted fallback set contains rest and sanjeok")
	var repeated: Dictionary = {}
	for index in range(100):
		var selected: Dictionary = pool.resolve_node("sanjeok-pool-%d" % index)
		if index >= Pool.EVENT_REGISTRY.size():
			_expect(selected.exhausted_fallback and selected.event_id in ["rest", "sanjeok"], "exhausted pool uses declared repeat policy")
			repeated[selected.event_id] = true
	_expect(repeated.size() == 2, "both repeatable events actually resolve")


func _verify_pay(gold: int) -> void:
	var flow := Fixture.Flow.new()
	if not Fixture.begin(flow, _capture, gold):
		_expect(false, "production pool and selector must arrive at sanjeok")
		flow.call("_reset_runtime_state")
		return
	var origin: String = flow.get_current_node_id()
	var modal: Object = flow.get("_node_modal_state")
	for index in range(4):
		var model: Dictionary = modal.get_scripted_event_presentation_debug_state()
		_expect(model.speaker == ("???" if index == 0 else ("" if index == 1 else "산적")), "intro nameplate %d" % index)
		_expect(model.portrait_pose == ("shadow" if index < 2 else "closed_sleeve"), "intro pose %d" % index)
		_expect(model.dialogue_style == ("monologue" if index == 1 else "normal"), "intro style %d" % index)
		modal.advance_scripted_event_typing(20.0)
		modal.advance_scripted_event_dialogue()
	var actions: Array = flow.get("_scripted_event_node").build_actions(origin)
	_expect(actions.size() == 2 and actions[1].cost_text == "", "fight is displayed without a free-cost label")
	var result: Dictionary = flow.execute_node_action(Fixture.PAY, "sanjeok-pay")
	if gold == 999:
		_expect(not result.accepted and not result.applied and result.reason == "insufficient_gold", "999 gold rejects through transaction")
		_expect(result.message == Text.text(Text.KEY_INSUFFICIENT_GOLD, {"required": 1000, "shortfall": 1}), "fail_key formats existing shortage copy")
		_expect(int(flow.get_run_state_snapshot().gold) == 999 and not result.has("currency_fx"), "rejection changes no currency and emits no FX")
		Fixture.drain(flow)
		_expect(not flow.get("_scripted_event_node").get_modal_snapshot(origin).completed, "rejection keeps event available")
	else:
		_expect(result.accepted and result.applied and int(flow.get_run_state_snapshot().gold) == 0, "pay debits exactly 1000")
		_expect(result.get("currency_fx") == {"kind": "spend"}, "committed pay emits spend cue")
		_expect(result.message == Text.text(Text.KEY_SANJEOK_PAY_REPLY_3), "status is final monologue")
		var lines: Array = result.presentation_lines
		_expect(lines.size() == 3 and lines[0].text == Text.text(Text.KEY_SANJEOK_PAY_REPLY_1) and lines[1].text == Text.text(Text.KEY_SANJEOK_PAY_REPLY_2) and lines[2].text == result.message, "three replies retain authored order")
		modal.advance_scripted_event_typing(0.1)
		var saved: Dictionary = flow.export_persistable_snapshot()
		var restored := Fixture.Flow.new()
		_expect(restored.restore_snapshot(saved, _capture), "full production flow restores during reply")
		_expect(restored.get("_node_modal_state").export_scripted_event_presentation_state() == modal.export_scripted_event_presentation_state(), "full restored reply and typing match")
		Fixture.drain(restored)
		restored.update_selective(0.01)
		_expect(restored.get("_scripted_event_node").get_modal_snapshot(origin).completed, "paid node stays exhausted after restored reply")
		_expect(flow.get("_scripted_event_node").execute_action(Fixture.PAY, "sanjeok-pay", origin, flow.get("_run_state"), flow.get("_resolution_ids")).reason == "already_committed", "pay replay debits zero")
		restored.call("_reset_runtime_state")
	_expect(Fixture.Flow.REENTRY_PROGRESS_FIELDS.size() == 32, "reentry key count unchanged")
	flow.call("_reset_runtime_state")


func _verify_combat() -> void:
	var flow := Fixture.Flow.new()
	if not Fixture.begin(flow, _capture):
		_expect(false, "combat starts at production sanjeok")
		flow.call("_reset_runtime_state")
		return
	Fixture.drain(flow)
	var before := Fixture.progress(flow)
	var result: Dictionary = flow.execute_node_action(Fixture.FIGHT, "sanjeok-fight")
	_expect(result.accepted and result.presentation_lines.size() == 1 and result.message == Text.text(Text.KEY_SANJEOK_FIGHT_REPLY), "fight reply exact")
	_expect(result.presentation_lines[0].portrait_pose == "sleeve_raised", "fight reply uses the upper-body threat pose")
	_expect(flow.get_event_combat_state().status == "entry_pending", "combat waits for reply")
	Fixture.drain(flow)
	flow.update_selective(0.01)
	_expect(flow.get_event_combat_encounter().encounter_id == "sanjeok", "production encounter resolves")
	var registry := EncounterFixture.Registry.new()
	var sink := EncounterFixture.TransitionSink.new()
	registry.entries = {"tower_ascent_flow_owner": flow, "battle_scene_match_event_driver": sink}
	Driver.new().call("_finish_tower_boss_route", _requests.back(), registry, EncounterFixture.Owner.new(), Callable())
	_expect(sink.encounter.get("stage") == 1 and sink.encounter.get("variant") == "podo", "real match route reaches stage1 podo transition")
	var mid: Dictionary = flow.export_persistable_snapshot()
	var loser := Fixture.Flow.new()
	_expect(loser.restore_snapshot(mid, _capture), "combat progress restores without injected resolver")
	var loser_node: Object = loser.get("_scripted_event_node")
	_expect(loser_node.record_combat_defeat(loser.get_current_node_id()).accepted, "defeat uses stored combat identity")
	var defeat: Array = loser_node.get_combat_result_lines(loser.get_current_node_id())
	_expect(defeat.size() == 1 and defeat[0].text == Text.text(Text.KEY_SANJEOK_DEFEAT), "authored defeat reply exact")
	_expect(defeat[0].portrait_pose == "closed_sleeve", "defeat clears the threat pose")
	# Pending outcomes keep the Sanjeok skin/skill identity for the battle scene
	# (soul ascension snapshot, pillar HUD) while the lifecycle read narrows.
	registry.entries["tower_ascent_flow_owner"] = loser
	_expect(loser.get_event_combat_encounter().is_empty() and loser.get_event_combat_presentation_encounter().get("encounter_id") == "sanjeok", "presentation read keeps sanjeok through defeat_pending")
	_expect(SanjeokIdentity.skill_variant(registry, 1, "podo") == "sanjeok", "skill identity keeps sanjeok through defeat_pending")
	registry.entries["tower_ascent_flow_owner"] = flow
	_expect(flow.prepare_vertical_slice_combat(null, {"node_reward_bundle": {"gold": 5}}), "production victory prepare accepted")
	_expect(flow.get_event_combat_encounter().is_empty() and flow.get_event_combat_presentation_encounter().get("encounter_id") == "sanjeok", "presentation read keeps sanjeok through victory_pending")
	_expect(SanjeokIdentity.skill_variant(registry, 1, "podo") == "sanjeok", "skill identity keeps sanjeok through victory_pending")
	_expect(SceneContext.new().build(EncounterFixture.Owner.new(), Vector2.ZERO, registry).get("event_encounter_id") == "sanjeok", "production scene context (soul snapshot source) keeps sanjeok through victory_pending")
	_expect(flow.begin_vertical_slice(null, _capture), "production victory returns to source event")
	_expect(flow.get_event_combat_presentation_encounter().is_empty() and SanjeokIdentity.skill_variant(registry, 1, "podo") == "podo", "resolved result releases the sanjeok identity")
	_expect(Fixture.progress(flow) == before, "victory preserves floor row and route")
	var node: Object = flow.get("_scripted_event_node")
	var victory: Array = node.get_combat_result_lines(flow.get_current_node_id())
	_expect(victory.size() == 1 and victory[0].text == Text.text(Text.KEY_SANJEOK_VICTORY), "authored victory reply exact")
	_expect(victory[0].portrait_pose == "closed_sleeve", "victory clears the threat pose")
	_expect(int(flow.get_run_state_snapshot().gold) == 1005, "battle reward applied once")
	_expect(node.complete_combat_victory(flow.get_current_node_id(), flow.get("_run_state"), {}).reason == "already_committed" and int(flow.get_run_state_snapshot().gold) == 1005, "persisted result prevents duplicate reward")
	Fixture.drain(flow)
	flow.update_selective(0.01)
	_expect(node.get_modal_snapshot(str(before.current_node_id)).completed, "victory dialogue exhausts event")
	registry.entries.clear()
	loser.call("_reset_runtime_state")
	flow.call("_reset_runtime_state")


func _capture(value: Dictionary) -> void:
	_requests.append(value.duplicate(true))


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition: _failures.append(label)
