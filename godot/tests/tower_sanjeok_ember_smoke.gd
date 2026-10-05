extends SceneTree
# expect-zero-object-leaks

const Fixture := preload("res://tests/support/tower_sanjeok_event_test_fixture.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const Ember := preload("res://scripts/core/ember_run_life_state.gd")
const Board := preload("res://scripts/hud/scoreboard_state.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Map := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
var _failures: Array[String] = []
var _checks := 0
var _requests := 0


class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key)
	func get_cached_instance(key: String) -> Object: return entries.get(key)


func _initialize() -> void:
	var previous := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	Flags.debug_set_vertical_slice_enabled(true)
	_verify_event_and_restore()
	_verify_ordinary_nodes()
	Flags.debug_clear_vertical_slice_override()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", previous)
	if _failures.is_empty():
		print("tower_sanjeok_ember: event_floors=12 boss_ember=3 pending_restore=1 combat_restore=1 player_unchanged=1 ordinary_seeded_nodes=1 normal_floor_fallback=12 single_encounter_source=1 checks=%d" % _checks)
		print("tower_sanjeok_ember_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _registry() -> Registry:
	var registry := Registry.new()
	registry.entries = {"match_score_state": Score.new(), "ember_run_life_state": Ember.new(), "scoreboard_state": Board.new()}
	return registry


func _verify_event_and_restore() -> void:
	var flow := Fixture.Flow.new()
	if not Fixture.begin(flow, _capture):
		_expect(false, "production sanjeok arrival")
		flow.call("_reset_runtime_state")
		return
	Fixture.drain(flow)
	flow.get_ember_run_state().apply_ember_delta(-2, "test_carried_loss")
	var carried: int = flow.get_ember_run_state().get_ember()
	_expect(carried > 0 and carried != 7, "use non-default player ember to detect overwrite")
	_expect(flow.execute_node_action(Fixture.FIGHT, "sanjeok-ember-choice").accepted, "production fight accepted")
	var pending: Dictionary = flow.export_persistable_snapshot()
	Fixture.drain(flow)
	flow.update_selective(0.01)
	var registry := _registry()
	var node: Dictionary = flow.call("_get_node", flow.get_current_node_id())
	var original_floor: Variant = node.get("segment_floor")
	for floor_number in range(1, 13):
		node["segment_floor"] = floor_number
		_verify_configure(flow, registry, 3, carried, "event floor=%d" % floor_number)
		print("tower_sanjeok_ember_event: floor=%d actual=%d expected=3 node_fallback=%d player=%d" % [floor_number, registry.entries.match_score_state.get_win_goal(), Tuning.ember_for_node(node), carried])
	if original_floor == null: node.erase("segment_floor")
	else: node["segment_floor"] = original_floor
	var mid: Dictionary = flow.export_persistable_snapshot()
	for snapshot: Dictionary in [pending, mid]:
		var restored := Fixture.Flow.new()
		_expect(restored.restore_snapshot(snapshot, _capture), "full owner restores pending or midcombat")
		Fixture.drain(restored)
		restored.update_selective(0.01)
		_verify_configure(restored, registry, 3, carried, "restored encounter")
		_expect(restored.get_event_combat_encounter().get("boss_ember") == 3, "restored encounter carries catalog ember")
		restored.call("_reset_runtime_state")
	registry.entries.ember_run_life_state.reset()
	registry.entries.clear()
	flow.call("_reset_runtime_state")


func _verify_ordinary_nodes() -> void:
	var flow := Fixture.Flow.new()
	var run: Object = flow.get_ember_run_state()
	run.begin("ordinary-ember", {})
	var carried: int = run.get_ember()
	var registry := _registry()
	var graph: Dictionary = Map.new().generate_tower(719)
	Tuning.seed_node_embers(graph, 719)
	var normal_count := 0
	var values: Dictionary = {}
	for phase: Dictionary in graph.get("phases", []):
		for node: Dictionary in phase.get("nodes", []):
			if str(node.get("kind", "")) not in ["boss", "combat"]: continue
			flow.set("_graph_node_by_id", {str(node.id): node})
			flow.set("_current_node_id", str(node.id))
			_expect(flow.get_event_combat_encounter().is_empty(), "ordinary node has no event encounter")
			var expected := Tuning.ember_for_node(node)
			_verify_configure(flow, registry, expected, carried, "ordinary seeded %s" % str(node.id))
			values[expected] = true
			normal_count += 1
	_expect(normal_count > 12 and values.size() > 1, "ordinary production graph keeps varied seeded goals")
	for floor_number in range(1, 13):
		# 층 대표·중간 보스 구분 없음(사용자 2026-10-05): 층별 범위의 아래 끝. 9층 이상은 7.
		var node := {"id": "normal-fallback", "kind": "boss", "segment_floor": floor_number, "gatekeeper": floor_number % 2 == 0}
		flow.set("_graph_node_by_id", {"normal-fallback": node})
		flow.set("_current_node_id", "normal-fallback")
		var expected := 3 if floor_number <= 3 else (4 if floor_number <= 5 else (5 if floor_number <= 7 else (6 if floor_number == 8 else 7)))
		_verify_configure(flow, registry, expected, carried, "ordinary fallback floor=%d" % floor_number)
		print("tower_sanjeok_ember_normal: floor=%d actual=%d expected=%d" % [floor_number, registry.entries.match_score_state.get_win_goal(), expected])
	print("tower_sanjeok_ember_normal_seeded: nodes=%d distinct_goals=%d" % [normal_count, values.size()])
	registry.entries.ember_run_life_state.reset()
	registry.entries.clear()
	flow.call("_reset_runtime_state")


func _verify_configure(flow: Object, registry: Registry, boss_goal: int, carried: int, label: String) -> void:
	_expect(flow.configure_ember_battle(registry), "%s configures" % label)
	var score: Object = registry.entries.match_score_state
	var ember: Object = registry.entries.ember_run_life_state
	_expect(score.get_win_goal() == boss_goal and ember.boss_current == boss_goal, "%s boss ember expected=%d actual=%d" % [label, boss_goal, int(score.get_win_goal())])
	_expect(score.get_loss_goal() == carried and ember.player_current == carried and flow.get_ember_run_state().get_ember() == carried, "%s preserves carried player ember" % label)


func _capture(_value: Dictionary) -> void:
	_requests += 1


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition: _failures.append(label)
