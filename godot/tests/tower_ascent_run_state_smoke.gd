extends SceneTree

const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)

var _failures: Array[String] = []


func _init() -> void:
	var previous_ember_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	_verify_new_run_and_sanitization(2)
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	_verify_new_run_and_sanitization(0)
	_verify_snapshot_round_trip()
	_verify_rejected_snapshots_do_not_restore()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_ember_flag)
	if _failures.is_empty():
		print("tower_ascent_run_state_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_new_run_and_sanitization(expected_gems: int) -> void:
	var state := TowerAscentRunState.new()
	_expect(not state.begin("   "), "blank run_id must be rejected")
	_expect(state.begin("run-state-smoke", {"gold": -5, "muhon": 7, "chance_gems": 2}), "valid run must start")
	_expect(state.get_run_id() == "run-state-smoke", "run state must own run_id")
	var economy := state.export_economy()
	var legacy_economy: Dictionary = {}
	var legacy_keys := ["gold", "muhon", "chance_gems", "prayer_count", "prayer_locked"]
	for key in legacy_keys:
		legacy_economy[key] = economy.get(key)
	_expect(
		legacy_economy == {
			"gold": 0,
			"muhon": 7,
			"chance_gems": expected_gems,
			"prayer_count": 0,
			"prayer_locked": false,
		},
		"run economy must preserve exact gold/muhon/gems/prayer values"
	)
	var ember_defaults := {
		"ember_current": 7, "ember_max": 7,
		"ember_floor_grant_history": [], "ember_card_purchases": 0,
		"ember_card_battles": [], "ember_shop_floors": [], "ember_history": [],
		"ember_gameplay_floor": 1, "ember_intro_seen": false,
	}
	for key in ember_defaults:
		_expect(economy.has(key) and economy[key] == ember_defaults[key], "ember economy default: " + key)
	var allowed_keys: Array = legacy_keys + ember_defaults.keys()
	_expect(economy.size() == allowed_keys.size(), "run economy must export exactly the allowed keys")
	for key in economy:
		_expect(allowed_keys.has(key), "run economy must not invent another currency: " + str(key))
	_expect(
		state.get_start_card_result() == {
			"consumed": true,
			"picked_perk_id": "",
			"picked_kind": "",
			"offer_ids": PackedStringArray(),
		},
		"missing start-card progress must default to consumed for legacy-save safety"
	)
	_expect(
		state.set_phases([
			{"id": "phase_01", "nodes": [], "edges": []},
			{"id": "phase_02", "nodes": [], "edges": []},
		]),
		"two-realm fixture must use the phases array contract"
	)


func _verify_snapshot_round_trip() -> void:
	var source := TowerAscentRunState.new()
	source.begin("round-trip", {"gold": 11, "muhon": 13, "chance_gems": 1})
	source.mark_boss_skipped("floor_02_molewang")
	var start_card_result := {
		"consumed": true,
		"picked_perk_id": "common_swiftness",
		"picked_kind": "mugong",
		"offer_ids": PackedStringArray(["common_swiftness", "megingjord", "dash_amplification"]),
	}
	_expect(source.record_start_card_result(start_card_result), "valid start-card result must be recorded once")
	_expect(source.record_start_card_result(start_card_result), "identical start-card replay must be idempotent")
	var conflicting_result := start_card_result.duplicate(true)
	conflicting_result["picked_perk_id"] = "megingjord"
	_expect(not source.record_start_card_result(conflicting_result), "a different second start-card result must be rejected")
	source.set_phases([
		{"id": "phase_01", "nodes": [{"id": "node_01"}], "edges": []},
		{"id": "phase_02", "nodes": [{"id": "node_02"}], "edges": []},
	])
	source.set_active_phase_index(1)
	var snapshot: Dictionary = source.export_snapshot_fields()
	_expect(int(snapshot.schema_version) == TowerAscentRunState.SNAPSHOT_SCHEMA_VERSION, "snapshot schema version must be explicit")
	_expect(snapshot.map_graph.phases.size() == 2, "snapshot map graph must serialize both realm phases")
	_expect(int(snapshot.run_progress.active_phase_index) == 1, "snapshot must serialize the active realm index")
	var restored := TowerAscentRunState.new()
	_expect(restored.restore_snapshot(snapshot), "valid run-state snapshot must restore")
	_expect(restored.get_run_id() == "round-trip", "restore must preserve run_id")
	_expect(restored.export_economy() == source.export_economy(), "restore must preserve run-local economy")
	_expect(restored.get_phases() == source.get_phases(), "restore must preserve phase graph data")
	_expect(restored.get_active_phase_index() == 1, "restore must preserve the active realm index")
	_expect(restored.get_skipped_boss_ids() == ["floor_02_molewang"], "restore must preserve run-owned avoided boss slots")
	_expect(restored.get_start_card_result() == start_card_result, "restore must preserve the complete start-card ledger")


func _verify_rejected_snapshots_do_not_restore() -> void:
	var valid := {
		"schema_version": TowerAscentRunState.SNAPSHOT_SCHEMA_VERSION,
		"run_id": "reject-fixture",
		"run_state": {"gold": 0, "muhon": 0, "chance_gems": 0},
		"run_progress": {"active_phase_index": 0, "skipped_boss_ids": []},
		"map_graph": {"phases": [
			{"id": "phase_01", "nodes": [], "edges": []},
			{"id": "phase_02", "nodes": [], "edges": []},
		]},
	}
	var wrong_schema := valid.duplicate(true)
	wrong_schema["schema_version"] = TowerAscentRunState.SNAPSHOT_SCHEMA_VERSION + 1
	_expect(not TowerAscentRunState.new().restore_snapshot(wrong_schema), "unknown schema version must fail closed")
	var flat_graph := valid.duplicate(true)
	flat_graph["map_graph"] = {"nodes": [], "edges": []}
	_expect(not TowerAscentRunState.new().restore_snapshot(flat_graph), "legacy flat graph must not erase the phases contract")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
