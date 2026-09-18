extends SceneTree
# expect-zero-object-leaks

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Fixture := preload("res://tests/tower_event_encounter_test_fixture.gd")
const Driver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")

var _failures: Array[String] = []
var _requests: Array[Dictionary] = []

class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key)
	func get_cached_instance(key: String) -> Object: return entries.get(key)

class TransitionSink:
	extends RefCounted
	var encounter: Dictionary = {}
	func begin_tower_boss_transition(_owner: Object, _registry: Object, value: Dictionary) -> bool:
		encounter = value.duplicate(true)
		return true

class Owner:
	extends RefCounted
	var current_stage := 1
	var stage1_boss_variant := "podo"


func _initialize() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	var seed_value := Fixture.Arrival.find_initial_question_route_seed("taiji_elder")
	var flow := Flow.new()
	Fixture.install_declaration(flow, "sanjeok")
	_expect(Fixture.begin(flow, _capture, seed_value), "boot: arrive at authored node")
	var original_node: Object = flow.get("_scripted_event_node")
	var choice: Dictionary = flow.execute_node_action(Fixture.ACTION, "boot-choice")
	print("tower_event_encounter_install: path=boot accepted=%d reason=%s resolver_injected=0 node_replaced=0" % [int(bool(choice.get("accepted", false))), str(choice.get("reason", ""))])
	_expect(bool(choice.get("accepted", false)), "boot: production resolver must accept sanjeok (reason=%s)" % str(choice.get("reason", "")))
	if not bool(choice.get("accepted", false)):
		flow.call("_reset_runtime_state")
		_finish()
		return
	var pending: Dictionary = flow.export_persistable_snapshot()
	Fixture.drain(flow)
	flow.update_selective(0.01)
	_expect(_requests.size() == 1, "request_combat must reach the production finish callback")
	_expect(_identity(flow.get_event_combat_encounter()), "boot request must preserve encounter runtime reference")
	var midcombat: Dictionary = flow.export_persistable_snapshot()
	var registry := Registry.new()
	var sink := TransitionSink.new()
	registry.entries = {"tower_ascent_flow_owner": flow, "battle_scene_match_event_driver": sink}
	Driver.new().call("_finish_tower_boss_route", _requests.back(), registry, Owner.new(), Callable())
	_expect(_identity(sink.encounter), "production match route must invoke existing battle transition")
	print("tower_event_encounter_transition: encounter_id=%s stage=%d variant=%s" % [str(sink.encounter.get("encounter_id")), int(sink.encounter.get("stage", 0)), str(sink.encounter.get("variant"))])
	for snapshot: Dictionary in [pending, midcombat]:
		var restored := Flow.new()
		Fixture.install_declaration(restored, "sanjeok")
		_expect(restored.restore_snapshot(snapshot, _capture), "snapshot must restore without resolver injection")
		if snapshot == pending:
			Fixture.drain(restored)
			restored.update_selective(0.01)
		_expect(_identity(restored.get_event_combat_encounter()), "restored request must resolve sanjeok")
		var restored_snapshot := restored.export_snapshot()
		_expect(restored_snapshot.size() == 58 and restored_snapshot.get("guest_guardian") == {"pet_id": "", "status": ""}, "restored snapshot retains SE1 fields, run_stats and empty guest receipt")
		restored.call("_reset_runtime_state")
	flow.call("_reset_runtime_state")
	_expect(flow.get("_scripted_event_node") == original_node, "reset must retain the installed production node")
	_expect(Fixture.begin(flow, _capture, seed_value), "reset: route must restart")
	_expect(bool(flow.execute_node_action(Fixture.ACTION, "reset-choice").get("accepted", false)), "reset: installed resolver retained")
	Fixture.drain(flow)
	flow.update_selective(0.01)
	_expect(_identity(flow.get_event_combat_encounter()), "reset: combat request resolves")
	flow.call("_reset_runtime_state")
	Fixture.install_declaration(flow, "unregistered_encounter")
	_expect(Fixture.begin(flow, _capture, seed_value), "unknown: route available")
	var unknown: Dictionary = flow.execute_node_action(Fixture.ACTION, "unknown-choice")
	_expect(not bool(unknown.get("accepted", true)) and unknown.get("reason") == "unknown_event_encounter", "unknown identity must fail closed")
	print("tower_event_encounter_unknown: accepted=%d reason=%s" % [int(bool(unknown.get("accepted", true))), str(unknown.get("reason", ""))])
	# SE-C 31 → 32: 개선점화(TK-1, 5974c695d) 가 triumph_kindle_history 재진입 필드를 추가했다(스냅샷 키 57→58).
	_expect(Flow.REENTRY_PROGRESS_FIELDS.size() == 32 and pending.size() == 58 and midcombat.size() == 58, "SE1 boundaries retain run_stats and guest receipt (%d/%d)" % [pending.size(), midcombat.size()])
	_verify_scope()
	print("tower_event_encounter_save: reentry_fields=%d snapshot_keys=%d pending_roundtrip=1 midcombat_identity=1" % [Flow.REENTRY_PROGRESS_FIELDS.size(), midcombat.size()])
	registry.entries.clear()
	flow.call("_reset_runtime_state")
	_finish()


func _verify_scope() -> void:
	var roster := BossRegistry.new()
	for floor_number in range(1, 9):
		for slot: Dictionary in roster.get_floor_slots(floor_number):
			_expect("sanjeok" not in str(slot), "event encounter must not become a roster slot")
	var state := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_state.gd")
	var render := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
	var map := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(state.count("\t\t\"scripted_event\",") == 1 and render.count("model.get(\n\t\t\"scripted_event_presentation\"") == 1 and map.count("\t\"scripted_event_state\",") == 1, "SE1 extension points unchanged")
	var catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd").new()
	_expect(catalog.get_descriptor_ids() == ["monkey_forest", "sanjeok"], "only approved authored descriptors may be registered")
	_expect(not catalog.get_descriptor_ids().has("taiji_elder"), "the injected Taiji fixture remains test-only")


func _identity(encounter: Dictionary) -> bool:
	return encounter.get("encounter_id") == "sanjeok" and encounter.get("stage") == 1 and encounter.get("variant") == "podo"


func _capture(encounter: Dictionary) -> void:
	_requests.append(encounter.duplicate(true))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	Flags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_event_encounter_registry_seal: production_install=1 resolver_injected=0 node_replaced=0 boot_reset_restore=3 unknown_closed=1 transition=1 modal_allowlist_entries=1 renderer_dispatch_entries=1 reentry_state_fields=1 dummy_source_mentions=0 roster_slots_unchanged=1")
		print("tower_event_encounter_registry_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
