extends SceneTree
# expect-zero-object-leaks

const Pool := preload("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Modal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Encounters := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Text := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Arrival := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const MonkeyFixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")
const ActiveItems := preload("res://scripts/items/active_item_runtime.gd")
const ItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const Background := preload("res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd")
const PREFIX := "tower_ascent.node_modal.monkey_forest."
const PET := "scripted_event:monkey_forest:pet"
const DANCE := "scripted_event:monkey_forest:dance"
const KO_COPY := {
	"title": "원숭이",
	"unknown": "???",
	"player": "나",
	"description": "숲 어딘가에서 짐승 울음이 들립니다.",
	"intro_1": "우끼 우끼끼",
	"intro_2": "어디선가 짐승의 울음소리가 들린다",
	"intro_3": "문득 겁이났지만 주저할 수가 없었다",
	"intro_4": "끼익 끼이이",
	"intro_5": "왠 원숭이 한마리가 나타났다 ..",
	"pet": "머리를 쓰다듬는다",
	"pet_reply_1": "우끼끼 끼익 !!!!",
	"pet_reply_2": "괜히 화만 더 돟군거같다..",
	"pet_reply_3": "원숭이가 온몸에 털을 곤두세우고 갑자기 달려온다",
	"victory_1": "우끼끽 끽 끼긱 끼기긱",
	"victory_2": "어어 .. 뭐야? 왜 따라와?",
	"victory_3": "[ 잔나비가 동행하였습니다. 그다음 전투 1회에 한하여 잔나비가 함께 싸웁니다 ]",
	"defeat_1": "크아아아아아아!!!!!!!!!!!!!!!!!",
	"defeat_2": "의식이 희미해져간다",
	"dance": "춤을 춘다",
	"dance_reply_1": "끼익 끼익히익",
	"dance_reply_2": "... 이런거 좋아하는구나 ??",
	"dance_reply_3": "원숭이가 갑자기 어디론가 사라졌다",
	"dance_reply_4": "잠시 후..",
	"dance_reply_5": "끼익 끼끼익 !",
	"dance_reply_6": "이걸 다 나 준다고..???",
}
var _failures: Array[String] = []
var _checks := 0


class Owner:
	extends RefCounted
	var lingpet_collection: Dictionary = {}
	var runtime_perk_levels: Dictionary = {"soul_summon": 5}
	var current_stage := 4
	var active_item_slots: Array = []
	var special_gauge := 0.0
	var special_gauge_max := 640.0
	var chance_gems_count := 0
	var chance_gems_max := 0
	func request_battle_redraw() -> void: pass


class Runtime:
	extends RefCounted
	var _state := "none"


class ModalRuntime:
	extends RefCounted
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void: pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void: pass
	func _resume_skill_cooldowns_for_choice() -> void: pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void: pass


class Registry:
	extends RefCounted
	var runtime: Object
	var reads := 0
	var items: Object
	var modal_runtime := ModalRuntime.new()
	func get_instance(key: String) -> Object:
		if key == "runtime_perk_state": return modal_runtime
		return items if key == "active_item_runtime" else (runtime if key == "lingpet_egg_runtime" else null)
	func get_cached_instance(key: String) -> Object:
		reads += 1
		return get_instance(key)


func _initialize() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	Language.set_test_locale_override("ko")
	_verify_availability_and_restore()
	_verify_descriptor_and_dialogue()
	for initial_count in [0, 1, 3]:
		_verify_dance(initial_count)
	_verify_failed_payment()
	Language.set_test_locale_override("")
	Flags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_monkey_forest_event: availability=collection_and_runtime resolution_cached=1 conditional_exhaustion_restore=1 production_owner=1 authored_copy=25 locales=7 intro=5 dance_grants=3,2,0 duplicate_zero=1 failed_payment_zero=1 absent_reply=2 missing_encounter_disabled=1 checks=%d" % _checks)
		print("tower_monkey_forest_event_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _verify_availability_and_restore() -> void:
	var pool := Pool.new()
	var owner := Owner.new()
	var registry := Registry.new()
	var runtime := Runtime.new()
	registry.runtime = runtime
	pool.begin_run(7319)
	_expect(pool.get_registered_event_ids().has("monkey_forest"), "monkey registered")
	_expect(pool.is_event_available("monkey_forest", owner, registry), "no collection and NONE includes monkey regardless of summon perk")
	owner.lingpet_collection = {"monkeyring": true}
	_expect(not pool.is_event_available("monkey_forest", owner, registry), "collected guardian excludes monkey even when stowed")
	if OS.get_environment("MF_A_EXPECT_GUARDIAN_CANDIDATE") == "1":
		_expect(pool.is_event_available("monkey_forest", owner, registry), "COUNTERPROOF: collected guardian cannot enter monkey pool")
	for index in range(8):
		var selected := pool.resolve_node("blocked-%d" % index, owner, registry)
		_expect(selected.event_id != "monkey_forest", "guardian excludes monkey from actual selector")
		if index >= 3:
			_expect(selected.exhausted_fallback and selected.event_id in ["rest", "sanjeok"], "conditional exhaustion retains repeat policy")
	var saved := pool.export_state()
	var restored := Pool.new()
	_expect(restored.restore_state(saved, 7319), "conditional exhaustion restores without assuming every registered event consumed")
	owner.lingpet_collection.clear()
	var reads_before := registry.reads
	_expect(restored.resolve_node("blocked-0", owner, registry) == pool.get_resolved_node("blocked-0"), "saved node remains identical after guardian change")
	_expect(registry.reads == reads_before, "cached resolution never reevaluates availability")
	_expect(restored.resolve_node("newly-eligible", owner, registry).event_id == "monkey_forest", "unconsumed monkey becomes eligible at a new node")
	_expect(restored.resolve_node("after-monkey", owner, registry).event_id in ["rest", "sanjeok"], "monkey never repeats")
	_expect(Pool.new().restore_state(restored.export_state(), 7319), "later eligibility does not invalidate earlier exhaustion receipt")
	var legacy := saved.duplicate(true)
	legacy.version = 3
	legacy.registry_size = 3
	for resolution: Dictionary in legacy.resolved_nodes:
		resolution.erase("unavailable_event_ids")
		resolution.erase("eligibility_registry_size")
	var migrated := Pool.new()
	_expect(migrated.restore_state(legacy, 7319), "pre-monkey three-entry exhaustion migrates")
	_expect(Pool.new().restore_state(migrated.export_state(), 7319), "legacy migration can save and restore again under v4")
	var corrupt := saved.duplicate(true)
	corrupt.resolved_nodes[3].unavailable_event_ids = ["rest"]
	_expect(not Pool.new().restore_state(corrupt, 7319), "unconditional event cannot masquerade as unavailable")
	for state in ["egg", "hatching", "companion"]:
		runtime._state = state
		_expect(not pool.is_event_available("monkey_forest", owner, registry), "runtime %s excludes monkey" % state)
	registry.runtime = null
	_expect(pool.is_event_available("monkey_forest", owner, registry), "absent runtime is eligible without instantiation")
	# Exercise the flow's production owner/registry dispatch, not just the predicate.
	var flow := Flow.new()
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var flow_pool: Object = flow.get("_question_node_pool")
	flow_pool.begin_run(7319)
	owner.lingpet_collection = {"monkeyring": true}
	for index in range(8):
		var id := "flow-blocked-%d" % index
		flow.call("_resolve_modal_kind_for_graph_node", {"id": id, "kind": "question"})
		_expect(flow_pool.get_resolved_node(id).event_id != "monkey_forest", "flow passes actual guardian owner to selector")
	flow.call("_reset_runtime_state")


func _verify_descriptor_and_dialogue() -> void:
	var catalog := Catalog.new()
	var descriptor := catalog.get_descriptor("monkey_forest")
	_expect(catalog.validate_registry().accepted and not descriptor.is_empty(), "authored registry accepts monkey and Sanjeok")
	if descriptor.is_empty(): return
	for key: String in KO_COPY:
		_expect(Text.text(PREFIX + key) == KO_COPY[key], "verbatim Korean copy: %s" % key)
		for locale: String in Language.SUPPORTED_LANGUAGES:
			_expect(Text.TEXT_BY_LOCALE[locale].has(PREFIX + key) and not str(Text.TEXT_BY_LOCALE[locale][PREFIX + key]).is_empty(), "explicit locale %s:%s" % [locale, key])
	_expect(Text.get_missing_translation_locales().is_empty(), "all seven tables complete")
	var backgrounds := Background.new()
	var background := backgrounds.prewarm_node_kind("monkey_forest")
	_expect(background.ready and not background.fallback_to_stage_background, "optional forest background resolves to authored bitmap or procedural fallback")
	var node := EventNode.new()
	var snapshot := node.begin_visit("monkey_forest", "intro", 13)
	var modal := Modal.new()
	modal.open("intro", "scripted_event", {}, node.build_actions("intro"))
	modal.configure_scripted_event_presentation(snapshot)
	for index in range(5):
		var presentation := modal.get_scripted_event_presentation_debug_state()
		_expect(presentation.speaker == ["???", "", "", "원숭이", ""][index], "intro speaker %d" % index)
		_expect(presentation.portrait_pose == ("shadow" if index < 3 else "neutral"), "intro pose %d" % index)
		_expect(presentation.dialogue_style == ("normal" if index in [0, 3] else "monologue"), "intro style %d" % index)
		modal.advance_scripted_event_typing(20.0)
		modal.advance_scripted_event_dialogue()
	var actions := node.build_actions("intro")
	_expect(not actions[0].enabled and actions[1].enabled, "missing encounter disables pet independently of dance")
	node.set_encounter_resolver(Encounters.resolve)
	_expect(node.build_actions("intro")[0].enabled, "real MF-B encounter enables pet")
	var invalid := descriptor.duplicate(true)
	invalid.final_options[1].effect.items.fill_active_slots = "mf_a_nonexistent_item"
	_expect(not Catalog.validate_descriptor(invalid).accepted, "unknown item name rejected")
	if OS.get_environment("MF_A_EXPECT_INVALID_ITEM_ACCEPTED") == "1":
		_expect(Catalog.validate_descriptor(invalid).accepted, "COUNTERPROOF: nonexistent active item cannot validate")
	for bad: Variant in [{}, {"fill_active_slots": 1}, {"fill_active_slots": "banana", "extra": true}]:
		invalid.final_options[1].effect.items = bad
		_expect(not Catalog.validate_descriptor(invalid).accepted, "items requires one known string field")


func _verify_dance(initial_count: int) -> void:
	var owner := Owner.new()
	var registry := Registry.new()
	registry.items = ActiveItems.new()
	# Prepare the existing runtime before entering the node, as production boot does.
	registry.items.call("_ensure_helpers_ready")
	for index in range(initial_count):
		registry.items.grant_item_to_slot("gauge_charge", owner, registry, false)
	var before := owner.active_item_slots.duplicate(true)
	var flow := Flow.new()
	var seed_value := Arrival.find_initial_question_route_seed("scripted_event", "monkey_forest")
	var arrived := flow.begin_vertical_slice(owner, Callable(), {"map_seed": seed_value, "registry": registry, "run_state": {"gold": 10}}) and Arrival.advance_to_node_modal(flow, "question", owner, "scripted_event")
	_expect(arrived, "production flow arrives at monkey with item owner")
	if not arrived:
		flow.call("_reset_runtime_state")
		return
	MonkeyFixture.drain(flow)
	var id := flow.get_current_node_id()
	var result := flow.execute_node_action(DANCE, "dance-%d" % initial_count)
	_expect(result.get("applied", false), "dance commits through production flow")
	_expect(result.get("record", {}).get("items_granted", -1) == 3 - initial_count, "dance receipt records actual fill count")
	_expect(owner.active_item_slots.size() == 3, "same owner inventory filled to capacity")
	for index in range(3):
		_expect(owner.active_item_slots[index] == before[index] if index < initial_count else owner.active_item_slots[index].name == "banana", "existing item preserved or empty slot filled")
	_expect(registry.items == flow.get("_active_registry").items, "shop and scripted event use same runtime instance")
	var lines: Array = result.get("presentation_lines", [])
	_expect(lines.size() == 6, "dance has all six authored replies")
	for index in range(lines.size()):
		_expect(lines[index].text == Text.text(PREFIX + "dance_reply_%d" % (index + 1)), "dance line order %d" % index)
		_expect(lines[index].portrait_pose == ["laughing", "laughing", "absent", "absent", "bananas", "bananas"][index], "dance pose order %d" % index)
	var node: Object = flow.get("_scripted_event_node")
	_expect(node.get_modal_snapshot(id).completed, "full slots still complete node")
	var saved: Dictionary = node.export_state()
	var restored := EventNode.new()
	restored.set_encounter_resolver(Encounters.resolve)
	_expect(restored.restore_state(saved), "item receipt restores")
	var stable_slots := owner.active_item_slots.duplicate(true)
	var inventory: Dictionary = registry.items.build_tower_inventory_snapshot(owner, registry)
	owner.active_item_slots.clear()
	_expect(registry.items.restore_tower_inventory_snapshot(inventory, owner, registry).accepted and owner.active_item_slots == stable_slots, "existing Tower inventory save/restore retains awarded bananas")
	var duplicate: Dictionary = restored.execute_action(DANCE, "dance-%d" % initial_count, id, flow.get("_run_state"), flow.get("_resolution_ids"), {}, flow, owner, registry)
	_expect(not duplicate.applied and owner.active_item_slots == stable_slots, "restored duplicate grants no items")
	MonkeyFixture.drain(flow)
	flow.call("_reset_runtime_state")
	registry.items.reset()
	registry.items = null


func _verify_failed_payment() -> void:
	var descriptor: Dictionary = Catalog.DESCRIPTORS.monkey_forest.duplicate(true)
	descriptor.final_options[1].cost = {"gold": 11}
	var node := EventNode.new(Catalog.new({"monkey_forest": descriptor}))
	node.begin_visit("monkey_forest", "cost", 13)
	var run := Run.new()
	run.begin("failed-dance", {"gold": 10})
	var owner := Owner.new()
	var registry := Registry.new()
	registry.items = ActiveItems.new()
	registry.items.call("_ensure_helpers_ready")
	var receipts := {}
	var result := node.execute_action(DANCE, "cost", "cost", run, receipts, {}, null, owner, registry)
	_expect(not result.applied and owner.active_item_slots.is_empty() and run.export_economy().gold == 10, "failed economic transaction grants no banana")
	_expect(receipts.is_empty() and not node.get_modal_snapshot("cost").completed, "failed payment leaves choice and receipt uncommitted")
	registry.items.reset()


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition: _failures.append(label)
