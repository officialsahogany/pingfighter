extends SceneTree
# expect-zero-object-leaks

const Fixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")
const SaveFixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")

var _checks := 0
var _failures: Array[String] = []
var _requests: Array[Dictionary] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	_verify_arrival_receipts()
	_verify_fixed_encounter_compatibility()
	_verify_codec_flow_retry()
	Flags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_monkey_ember_persistence_seal: arrival_immutable=1 binary_codec_roundtrip=1 flow_restore_retry=1 legacy_visit_recovery=1 malformed_receipt_atomic_reject=1 fixed_encounter_unchanged=1 checks=%d" % _checks)
		print("tower_monkey_ember_persistence_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_arrival_receipts() -> void:
	var covered: Dictionary = {}
	for map_seed in [1, 2, 3, 4]:
		var node := Fixture.node()
		var node_id := "monkey-ember-arrival"
		node.begin_visit("monkey_forest", node_id, map_seed)
		var saved: Dictionary = node.export_state()
		var rolled: int = saved.visits[0].encounter_embers.monkey_forest
		covered[rolled] = true
		_expect(rolled in [3, 4], "arrived roll is a bounded integer")
		node.begin_visit("monkey_forest", node_id, map_seed + 1000)
		var projected := node.resolve_encounter("monkey_forest", node_id)
		projected["boss_ember"] = 99
		_expect(node.export_state() == saved, "rearrival and encounter consumers cannot mutate the saved receipt")
		var restored := Fixture.node()
		_expect(restored.restore_state(bytes_to_var(var_to_bytes(saved))), "typed binary state restores")
		_expect(restored.export_state() == saved, "integer receipt survives binary state roundtrip")
		var legacy := saved.duplicate(true)
		legacy.visits[0].erase("encounter_embers")
		_expect(restored.restore_state(legacy), "older visit without receipt reconstructs at restore")
		_expect(restored.export_state() == saved, "legacy reconstruction matches the original arrival roll")
		var invalid_receipts: Array = [
			null, [], {}, {"unknown_encounter": rolled},
			{"monkey_forest": rolled, "unknown_encounter": rolled},
			{"monkey_forest": 2}, {"monkey_forest": 5},
			{"monkey_forest": "3"}, {"monkey_forest": 3.0},
			{"monkey_forest": true},
		]
		for invalid: Variant in invalid_receipts:
			var malformed := saved.duplicate(true)
			malformed.visits[0]["encounter_embers"] = invalid
			_expect(not restored.restore_state(malformed), "malformed receipt rejects: %s" % str(invalid))
			_expect(restored.export_state() == saved, "rejected receipt cannot partially replace live state")
	_expect(covered.has(3) and covered.has(4), "fixed seed set covers both persisted ember values")


func _verify_fixed_encounter_compatibility() -> void:
	var node := Fixture.EventNode.new(Fixture.Catalog.new())
	node.set_encounter_resolver(Fixture.Encounters.resolve)
	node.begin_visit("sanjeok", "sanjeok-fixed-ember", 1)
	var saved: Dictionary = node.export_state()
	_expect(not saved.visits[0].has("encounter_embers"), "fixed Sanjeok visit adds no receipt field")
	var restored := Fixture.EventNode.new(Fixture.Catalog.new())
	restored.set_encounter_resolver(Fixture.Encounters.resolve)
	_expect(restored.restore_state(saved) and restored.export_state() == saved, "existing fixed encounter restore is byte-compatible")
	_expect(restored.resolve_encounter("sanjeok", "sanjeok-fixed-ember").boss_ember == 3, "fixed encounter retains three embers")


func _verify_codec_flow_retry() -> void:
	var flow := Fixture.Flow.new()
	if not Fixture.begin(flow, _capture):
		_expect(false, "production flow reaches the authored descriptor")
		flow.call("_reset_runtime_state")
		return
	var node_id: String = flow.get_current_node_id()
	var choice: Dictionary = flow.execute_node_action(Fixture.ACTION, "monkey-persistence-choice")
	_expect(choice.get("accepted", false), "production event combat choice commits")
	if not choice.get("accepted", false):
		flow.call("_reset_runtime_state")
		return
	Fixture.drain(flow)
	flow.update_selective(0.01)
	var before_encounter: Dictionary = flow.get_event_combat_encounter()
	_expect(before_encounter.get("boss_ember") in [3, 4], "production encounter exposes its arrival receipt")
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	_expect(not snapshot.is_empty(), "production combat exports a persistable snapshot")
	if snapshot.is_empty():
		flow.call("_reset_runtime_state")
		return
	var session := SaveFixture.new().session(snapshot)
	session["stage_id"] = 2
	session["stage_boss_variant"] = "cheongringwi"
	var codec := Codec.new()
	var encoded := codec.encode(session, snapshot, 1)
	_expect(encoded.get("ok", false), "production codec accepts the optional visit receipt: %s" % str(encoded.get("reason", "")))
	if not encoded.get("ok", false):
		flow.call("_reset_runtime_state")
		return
	var decoded := codec.decode(encoded.bytes)
	_expect(decoded.get("ok", false), "production codec decodes the full typed payload")
	if not decoded.get("ok", false):
		flow.call("_reset_runtime_state")
		return
	_expect(var_to_bytes(decoded.snapshot) == var_to_bytes(snapshot), "codec preserves all snapshot fields and integer receipt bytes")
	var loaded := Fixture.Flow.new()
	Fixture.install(loaded)
	var accepted := loaded.restore_snapshot(decoded.snapshot, _capture)
	_expect(accepted, "production flow restores codec-decoded combat")
	if not accepted:
		loaded.call("_reset_runtime_state")
		flow.call("_reset_runtime_state")
		return
	_expect(loaded.get_event_combat_encounter().get("boss_ember") == before_encounter.get("boss_ember"), "loaded flow keeps the original ember value")
	var loaded_node: Object = loaded.get("_scripted_event_node")
	_expect(loaded_node.record_combat_defeat(node_id).accepted, "loaded combat records defeat")
	_expect(loaded_node.rearm_combat(node_id, true), "loaded defeat reaches retry_ready")
	var retry: Dictionary = loaded_node.request_combat(node_id)
	_expect(retry.get("boss_ember") == before_encounter.get("boss_ember"), "loaded retry uses the same persisted ember")
	_expect(loaded.get_event_combat_encounter().get("boss_ember") == retry.get("boss_ember"), "flow projection and retry payload agree")
	loaded.call("_reset_runtime_state")
	flow.call("_reset_runtime_state")


func _capture(encounter: Dictionary) -> void:
	_requests.append(encounter.duplicate(true))


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
