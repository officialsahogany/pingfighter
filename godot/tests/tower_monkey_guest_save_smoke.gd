extends SceneTree
# expect-zero-object-leaks

const RunState := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const Encounters := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Fixture := preload("res://tests/support/tower_scripted_event_test_fixture.gd")
const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
var _failures: Array[String] = []
var _checks := 0


class DetachedGuestReceipt:
	extends "res://scripts/tower_ascent/tower_ascent_run_state.gd"
	# Counterproof only: swallow the production victory callback at its owner.
	func queue_monkey_guest() -> void:
		pass


func _initialize() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	_expect(Catalog.new().get_descriptor("monkey_forest").is_empty(), "MF-A narrator remains test-only")
	_expect(Encounters.validate_registry().accepted, "real encounter catalog validates")
	for encounter_id in ["monkey_forest", "sanjeok"]:
		_verify_victory(encounter_id, false)
		_verify_victory(encounter_id, true)
	_verify_save()
	Flags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_monkey_guest_save: checks=%d stub_descriptor=1 real_encounter=1 victory_once=1 retry=1 legacy_empty=1" % _checks)
		print("tower_monkey_guest_save_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _verify_victory(encounter_id: String, retry: bool) -> void:
	var descriptor: Dictionary = Fixture.descriptor()
	descriptor.phases = []
	var option: Dictionary = descriptor.final_options[0].duplicate(true)
	option.cost = {}
	option.conditions = {}
	option.effect = {"combat": {"encounter_id": encounter_id,
		"victory_reply_key": descriptor.intro_line_keys[0], "defeat_reply_key": descriptor.intro_line_keys[1]}}
	descriptor.final_options = [option]
	var catalog := Catalog.new({"taiji_elder": descriptor})
	_expect(catalog.validate_registry().accepted, "stub descriptor validates")
	var event := EventNode.new(catalog)
	event.set_encounter_resolver(Encounters.resolve)
	var state := RunState.new()
	if OS.get_environment("MF_C_REVERSE") == "detached_victory_hook":
		state = DetachedGuestReceipt.new()
	state.begin("mf-c-victory")
	var receipts := {}
	event.begin_visit("taiji_elder", "mf-c-node", 17)
	_expect(event.execute_action("scripted_event:taiji_elder:accept", "choice", "mf-c-node", state, receipts).accepted, "production combat choice")
	var encounter := event.request_combat("mf-c-node")
	_expect(encounter.get("encounter_id") == encounter_id, "production combat entry uses real identity")
	_expect(encounter.get("stage") == (2 if encounter_id == "monkey_forest" else 1), "real encounter stage retained")
	var ember := int(encounter.get("boss_ember", 0))
	_expect(ember in [3, 4] if encounter_id == "monkey_forest" else ember == 3, "real encounter ember receipt")
	_expect(state.guest_guardian.status == "", "choice and entry do not grant guest")
	if retry:
		_expect(event.record_combat_defeat("mf-c-node").accepted, "defeat recorded")
		_expect(state.guest_guardian.status == "", "defeat does not grant guest")
		_expect(event.rearm_combat("mf-c-node", true), "gem retry rearmed")
		_expect(event.request_combat("mf-c-node").get("boss_ember") == ember, "retry retains arrival ember roll")
	_expect(event.prepare_combat_victory("mf-c-node", {}), "victory prepared")
	_expect(event.complete_combat_victory("mf-c-node", state, receipts).applied, "victory committed")
	var expected := "pending" if encounter_id == "monkey_forest" else ""
	_expect(state.guest_guardian.status == expected, "only monkey encounter victory grants pending")
	if encounter_id == "monkey_forest":
		_expect(state.guest_guardian.pet_id == "monkeyring", "guest compatibility identity")
		state.guest_guardian = {"pet_id": "", "status": ""}
	event.complete_combat_victory("mf-c-node", state, receipts)
	_expect(state.guest_guardian.status == "", "duplicate victory cannot regrant consumed guest")


func _verify_save() -> void:
	var fixture := SaveFixture.new()
	var root_path := OS.get_cache_dir().path_join("mf_c_save_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(root_path)
	var snapshots := fixture.build(root_path)
	for failure in fixture.failures: _expect(false, failure)
	if not snapshots.has("NODE_MODAL"):
		_expect(false, "real flow snapshot available")
		return
	var snapshot: Dictionary = snapshots.NODE_MODAL.duplicate(true)
	var codec := Codec.new()
	for status in ["pending", "active"]:
		snapshot.guest_guardian = {"pet_id": "monkeyring", "status": status}
		var encoded := codec.encode(fixture.session(snapshot), snapshot, 1)
		_expect(encoded.ok, "guest codec encode " + status)
		if not encoded.ok: continue
		var decoded := codec.decode(encoded.bytes)
		_expect(decoded.ok, "guest codec decode " + status)
		if not decoded.ok: continue
		var restored := RunState.new()
		_expect(restored.restore_snapshot(decoded.snapshot), "run restores " + status)
		_expect(restored.guest_guardian == snapshot.guest_guardian, "guest roundtrip " + status)
		var flow := SaveFixture.Flow.new()
		flow.set_record_store_path_for_tests(root_path.path_join("restore.cfg"))
		_expect(flow.restore_snapshot(decoded.snapshot), "flow restores " + status)
		_expect(flow.export_snapshot().guest_guardian == snapshot.guest_guardian, "flow exports guest " + status)
		flow.call("_reset_runtime_state")
	snapshot.erase("guest_guardian")
	snapshot.schema_version = 11
	var legacy := codec.encode(fixture.session(snapshot), snapshot, 2)
	_expect(legacy.ok, "pre-guest save accepted")
	var restored := RunState.new()
	_expect(restored.restore_snapshot(snapshot) and restored.guest_guardian == {"pet_id": "", "status": ""}, "old save defaults empty")
	snapshot.guest_guardian = {"pet_id": "monkeyring", "status": "invalid"}
	_expect(not codec.encode(fixture.session(snapshot), snapshot, 3).ok, "NEG invalid guest status rejected")
	_expect(not restored.restore_snapshot(snapshot), "NEG run restore rejects invalid guest")
	if OS.get_environment("MF_C_REVERSE") == "save_status":
		_expect(codec.encode(fixture.session(snapshot), snapshot, 4).ok, "RED invalid guest status must not encode")


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)
