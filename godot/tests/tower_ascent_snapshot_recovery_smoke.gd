extends SceneTree

const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentRouteArrivalFlashState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_arrival_flash_state.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)
const TowerAscentBossRegistry := preload(
	"res://scripts/tower_ascent/tower_ascent_boss_registry.gd"
)

var _failures: Array[String] = []
var _continue_calls := 0
var _exit_calls := 0


class FakeOwner:
	extends RefCounted

	var chance_gems_count := 0
	var chance_gems_max := 0


class FakeScoreboard:
	extends RefCounted

	func get_player_points() -> int:
		return 2

	func get_boss_points() -> int:
		return 7

	func get_win_goal() -> int:
		return 7

	func get_last_scoring_side() -> String:
		return "boss"


class FakeRegistry:
	extends RefCounted

	var scoreboard := FakeScoreboard.new()
	var continue_screen := ContinueScreen.new()
	var runtime := ModalRuntime.new()

	func get_instance(key: String) -> Variant:
		if key == "runtime_perk_state":
			return runtime
		if key == "defeat_chance_gems_continue_screen":
			return continue_screen
		return scoreboard if key == "scoreboard_state" else null


class ContinueScreen:
	extends RefCounted
	var calls := 0
	func show_with_consume(_owner: Object, _registry: Object, next: Callable, spend: Callable) -> bool:
		calls += 1
		spend.call()
		next.call()
		return true


class ModalRuntime:
	extends RefCounted
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void: pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void: pass
	func _resume_skill_cooldowns_for_choice() -> void: pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void: pass


func _init() -> void:
	var previous_ember_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_full_graph_round_trip()
	_verify_v19_roster_migration_preserves_run()
	_verify_retry_does_not_regenerate_map()
	_verify_invalid_snapshot_contracts_fail_closed()
	print("EMBER_SAVE_RECOVERY off legacy_retry=1 gem_spent=1 callback_once=1")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	_verify_ember_stable_boundaries()
	_verify_ember_defeat()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous_ember_flag)
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_ascent_snapshot_recovery_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_full_graph_round_trip() -> void:
	var source := TowerAscentFlowOwner.new()
	_expect(source.begin_vertical_slice(null, Callable(), {
		"run_id": "snapshot-full-graph",
		"map_seed": 771122,
	}), "generated run must start before snapshot export")
	_advance_to_stable_map_transition(source)
	var snapshot: Dictionary = source.export_persistable_snapshot()
	_expect(not snapshot.is_empty(), "post-selection MAP_TRANSITION must be a persistable boundary")
	_expect(snapshot.map_graph_storage == TowerAscentFlowOwner.MAP_GRAPH_STORAGE_FULL, "snapshot must declare full-graph storage")
	_expect(int(snapshot.schema_version) == TowerAscentRunState.SNAPSHOT_SCHEMA_VERSION, "snapshot schema version must advance with the map contract")
	_expect(snapshot.map_graph.phases.size() == 2, "full-graph snapshot must retain both realm phases")
	_expect(snapshot.map_graph.phases[0].has("floors") and snapshot.map_graph.phases[1].has("floors"), "full-graph snapshot must retain generated floor and row metadata for both phases")
	_expect(int(snapshot.run_progress.active_phase_index) == 0, "ordinary snapshot must identify the human realm as active")
	var source_bytes := var_to_bytes(snapshot.map_graph)
	var restored := TowerAscentFlowOwner.new()
	_expect(restored.restore_snapshot(snapshot), "full generated graph must restore")
	var round_trip: Dictionary = restored.export_persistable_snapshot()
	_expect(var_to_bytes(round_trip.map_graph) == source_bytes, "serialize, restore, and re-export must be byte identical")
	_expect(int(round_trip.map_seed) == 771122, "map seed must survive the full-graph round trip")
	_expect(round_trip.map_generator_version == snapshot.map_generator_version, "generator version must survive recovery")
	source.call("_finish_vertical_slice")
	restored.call("_finish_vertical_slice")


func _verify_v19_roster_migration_preserves_run() -> void:
	var source := TowerAscentFlowOwner.new()
	_expect(source.begin_vertical_slice(null, Callable(), {
		"run_id": "v19-roster-migration", "map_seed": 771122,
	}), "v19 roster fixture must start")
	_advance_to_stable_map_transition(source)
	var snapshot := source.export_persistable_snapshot()
	snapshot["map_generator_version"] = "tower_map_v19_question_event_pool"
	var source_graph: Dictionary = snapshot.get("map_graph", {})
	var expected_gates: Dictionary = {}
	var registry := TowerAscentBossRegistry.new()
	for phase in source_graph.get("phases", []):
		for node in phase.get("nodes", []):
			var floor_number := int(node.get("segment_floor", node.get("floor", 0)))
			if floor_number < 1 or floor_number > 8 or not bool(node.get("gatekeeper", false)):
				continue
			expected_gates[floor_number] = str(node.get("boss_slot_id", ""))
			if floor_number in [2, 3]:
				# v19 stored a shared stage boss id even for a distinct variant.
				node["standin"]["boss_id"] = "cheongringwi" if floor_number == 2 else "yeonmyo"
			elif floor_number >= 4:
				node["boss_slot_id"] = "floor_%02d_shell_01" % floor_number
				node["standin"]["variant"] = ""
				node["label"] = "임시 보스"
	_expect(expected_gates.size() == 8, "v19 fixture must cover all eight playable gates")
	var restored := TowerAscentFlowOwner.new()
	_expect(restored.restore_snapshot(snapshot), "v19 roster migration must preserve the saved run")
	var migrated := restored.export_persistable_snapshot()
	_expect(restored.get_run_id() == "v19-roster-migration", "roster migration must preserve run id")
	_expect(int(migrated.get("map_seed", -1)) == 771122, "roster migration must preserve authoritative seed")
	_expect(migrated.get("current_node_id") == snapshot.get("current_node_id"), "migration must preserve current progress")
	var migrated_graph: Dictionary = migrated.get("map_graph", {})
	for phase in migrated_graph.get("phases", []):
		for node in phase.get("nodes", []):
			var floor_number := int(node.get("segment_floor", node.get("floor", 0)))
			if not expected_gates.has(floor_number) or not bool(node.get("gatekeeper", false)):
				continue
			_expect(str(node.get("boss_slot_id", "")) == expected_gates[floor_number], "migration must retain or repair the same-floor gate")
			var slot := registry.get_slot(str(node.get("boss_slot_id", "")))
			var encounter := registry.resolve_battle_encounter_for_node(node)
			_expect(str(encounter.get("boss_id", "")) == str(slot.get("boss_id", "")), "migrated gate must use its own boss id")
			_expect(str(node.get("label", "")) == str(slot.get("display_name", "")), "migrated gate label must match the battle boss")
	var repeated := TowerAscentFlowOwner.new()
	_expect(repeated.restore_snapshot(migrated), "migrated roster must support repeated restore")
	_expect(
		var_to_bytes(repeated.export_persistable_snapshot().get("map_graph", {})) == var_to_bytes(migrated_graph),
		"repeated restore must not reroll any saved boss"
	)
	print("[TowerFloorBossRoster] v19_restore gates=%d repeated_restore=stable" % expected_gates.size())
	source.call("_finish_vertical_slice")
	restored.call("_finish_vertical_slice")
	repeated.call("_finish_vertical_slice")


func _verify_retry_does_not_regenerate_map() -> void:
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "retry-map-invariant",
		"map_seed": 120045,
	}), "retry fixture must begin")
	var before: Dictionary = flow.export_snapshot()
	_expect(flow.resolve_defeat(
		FakeRegistry.new(),
		owner,
		Callable(self, "_on_continue"),
		Callable()
	), "tower defeat must consume one run-local retry")
	var after: Dictionary = flow.export_snapshot()
	_expect(_continue_calls == 1, "retry continuation must execute exactly once")
	_expect(int(after.run_state.chance_gems) == 2, "retry must consume exactly one run-local gem")
	_expect(var_to_bytes(after.map_graph) == var_to_bytes(before.map_graph), "gem retry must not reroll the generated map")
	_expect(int(after.map_seed) == int(before.map_seed), "gem retry must preserve the map seed")


func _verify_invalid_snapshot_contracts_fail_closed() -> void:
	var flow := TowerAscentFlowOwner.new()
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "invalid-storage", "map_seed": 4}), "invalid fixture must begin")
	_advance_to_stable_map_transition(flow)
	var snapshot: Dictionary = flow.export_snapshot()
	var wrong_storage := snapshot.duplicate(true)
	wrong_storage["map_graph_storage"] = "seed_only"
	_expect(not TowerAscentFlowOwner.new().restore_snapshot(wrong_storage), "unsupported graph storage must fail closed")
	var missing_seed := snapshot.duplicate(true)
	missing_seed.erase("map_seed")
	_expect(not TowerAscentFlowOwner.new().restore_snapshot(missing_seed), "snapshot without a map seed must fail closed")
	var stale_v6 := snapshot.duplicate(true)
	stale_v6["map_generator_version"] = "tower_map_v6_two_realms"
	_expect(not TowerAscentFlowOwner.new().restore_snapshot(stale_v6), "v6 full-graph snapshots must not be reinterpreted under v7 topology")
	var legacy_single_phase := snapshot.duplicate(true)
	legacy_single_phase["schema_version"] = TowerAscentRunState.LEGACY_SINGLE_PHASE_SCHEMA_VERSION
	legacy_single_phase["map_generator_version"] = "tower_map_v5_enraged_marking"
	legacy_single_phase["map_graph"] = {"phases": [snapshot.map_graph.phases[0]]}
	_expect(TowerAscentRunState.snapshot_restore_policy(legacy_single_phase) == TowerAscentRunState.SNAPSHOT_POLICY_RESET_LEGACY_SINGLE_PHASE, "schema-7 single-phase saves must declare the explicit new-run reset policy")
	_expect(not TowerAscentFlowOwner.new().restore_snapshot(legacy_single_phase), "legacy one-phase snapshots must never be silently reinterpreted as two-phase runs")


func _advance_to_stable_map_transition(flow: Object) -> void:
	flow.debug_launch_at_target(0)
	# GRT-054 형제(bc5890dd1 도달 픽스처 수리의 누락 소비자): 고정 1.5초는
	# 구 522px/s 발사 속도 기준이라 274px/s 재감속 후 표적에 못 미친다.
	flow.update_selective(
		TowerAscentNodeArrivalTestFixture.REFERENCE_FLIGHT_SECONDS
		* TowerAscentNodeArrivalTestFixture.REFERENCE_SERVE_SPEED_PER_SECOND
		/ maxf(1.0, TowerAscentTuning.TEMP_ROUTE_AIM_SERVE_SPEED_PER_SECOND)
	)
	_expect(
		flow.get_phase_name() == "ROUTE_AIM"
		and flow.is_route_arrival_flash_active(),
		"snapshot fixture must remain unstable while the arrival flash is active"
	)
	flow.update_selective(TowerAscentRouteArrivalFlashState.DURATION_SEC)
	_expect(flow.get_phase_name() == "MAP_TRANSITION", "snapshot fixture must reach the stable map-transition boundary")


func _verify_ember_stable_boundaries() -> void:
	var source := TowerAscentFlowOwner.new()
	_expect(source.begin_vertical_slice(null, Callable(), {"run_id": "ember-map-restore", "map_seed": 771122}), "ember snapshot run starts")
	var run: Object = source.get("_run_state")
	run.apply_ember_delta(-4, "round_lost")
	_expect(run.grant_ember_card("saved-battle") and run.try_grant_floor_transition_ember(2), "ember map fixture has non-default life and histories")
	var floor_two := ""
	var floor_three := ""
	for node in source.get_graph_nodes():
		if not bool(node.get("gatekeeper", false)):
			continue
		if TowerAscentTuning.ember_floor(node) == 2:
			floor_two = str(node.id)
		if TowerAscentTuning.ember_floor(node) == 3:
			floor_three = str(node.id)
	_expect(not floor_two.is_empty() and not floor_three.is_empty(), "ember map fixture uses generated gates")
	# Seed route selection only; restoration and confirmed arrival use the
	# production owner, including the next-floor reward hook.
	source.set("_current_node_id", floor_two)
	source.set("_route_source_node_id", floor_two)
	source.set("_selected_target_id", floor_three)
	source.set("_phase", TowerAscentFlowOwner.PHASE_MAP_TRANSITION)
	var saved := source.export_persistable_snapshot()
	_expect(not saved.is_empty(), "ember MAP_TRANSITION is persistable")
	var expected: Dictionary = run.export_economy()
	for repeat in range(2):
		var restored := TowerAscentFlowOwner.new()
		_expect(restored.restore_snapshot(saved), "ember MAP_TRANSITION full owner restores")
		var carried: Object = restored.get("_run_state")
		_expect(carried.export_economy() == expected, "ember MAP_TRANSITION all economy fields roundtrip")
		_expect(not carried.try_grant_floor_transition_ember(2), "ember restored prior floor cannot heal again")
		restored.call("_complete_map_transition")
		# 피드백26-8/9(2026-09-16): 3층 입장 = 최대치 +1(7→8) 뒤 전량 회복(6→8). 옛 계약(+2 → 7)은 2·4·5·7층에만 남는다.
		_expect(restored.get_current_node_id() == floor_three and carried.get_ember() == 8 and carried.get_ember_max() == 8 and carried.ember_gameplay_floor == 3 and carried.ember_floor_grant_history == [2, 3], "ember resumed MAP_TRANSITION raises the max and refills once on floor three")
		_expect(not carried.try_grant_floor_transition_ember(3) and carried.get_ember() == 8 and carried.get_ember_max() == 8, "ember confirmed arrival cannot replay the floor-three grant")
		restored.call("_reset_runtime_state")
	source.call("_reset_runtime_state")
	print("EMBER_RESTORE MAP_TRANSITION full_owner=1 resume=1 repeated_restore=2 floor_once=1 fields=all")


func _on_continue() -> void:
	_continue_calls += 1


func _on_exit() -> void:
	_exit_calls += 1


func _verify_ember_defeat() -> void:
	var flow := TowerAscentFlowOwner.new()
	var registry := FakeRegistry.new()
	var owner := FakeOwner.new()
	_expect(flow.begin_vertical_slice(null, Callable(), {"run_id": "ember-defeat", "map_seed": 771122}), "ember defeat run starts")
	var run: Object = flow.get("_run_state")
	run.apply_ember_delta(-99, "round_lost")
	run.set("_chance_gems", 3)
	var record_path := "user://ember-rev2-recovery-%d.cfg" % Time.get_ticks_usec()
	flow.set_record_store_path_for_tests(record_path)
	var continues_before := _continue_calls
	for repeat in range(2):
		_expect(flow.resolve_defeat(registry, owner, Callable(self, "_on_continue"), Callable(self, "_on_exit")), "ember defeat handled by full flow")
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT" and registry.continue_screen.calls == 0, "ember defeat with gems enters settlement without prompt")
	_expect(run.get_chance_gems() == 3 and _continue_calls == continues_before and _exit_calls == 0, "ember defeat preserves gems and defers exit until confirmation")
	flow.call("_confirm_run_settlement")
	flow.call("_confirm_run_settlement")
	_expect(_exit_calls == 1 and not flow.is_active(), "ember settlement exit callback executes exactly once")
	flow.call("_reset_runtime_state")
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(record_path))
	print("EMBER_SAVE_RECOVERY on settlement=1 prompt=0 gems_preserved=3 exit_once=1")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
