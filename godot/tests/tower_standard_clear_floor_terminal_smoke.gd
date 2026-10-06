extends SceneTree

# Production-path seal: the standard 9-floor build must open the ending at the
# floor-9 gatekeeper victory return, the same begin_vertical_slice call the battle
# flow driver makes after a tower boss victory. The ending smokes call
# begin_floor_nine_resolution directly and cannot see a missing production trigger.
# Route arrival at a gate is simulated with the flow's own combat-start finish.
# User 2026-10-07: with the immortal realm closed (default) a re-clear ends like the first clear and the
# "더 오른다" choice stays hidden; the flag-on leg keeps the dormant continue route sealed.

const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAuditionBuildConfig := preload("res://scripts/tower_ascent/tower_audition_build_config.gd")

const MAP_SEED := 9409

var _failures: Array[String] = []


func _init() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var save_path := "user://tower_standard_clear_floor_terminal_%d.cfg" % Time.get_ticks_usec()
	_cleanup(save_path)
	_verify_immortal_realm_flag_defaults_closed()
	_verify_standard_first_clear(save_path)
	_verify_standard_reclear_hides_continue(save_path)
	_verify_standard_reclear_opens_immortal_route_when_enabled(save_path)
	_verify_standard_non_terminal_floor_routes_on(save_path)
	_verify_audition_terminal_floor_unchanged()
	_cleanup(save_path)
	TowerAuditionBuildConfig.debug_clear_enabled_override()
	TowerAscentFeatureFlags.debug_clear_immortal_realm_override()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_standard_clear_floor_terminal_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_standard_first_clear(save_path: String) -> void:
	TowerAuditionBuildConfig.debug_set_enabled(false)
	_expect(TowerAuditionBuildConfig.get_clear_floor() == 9, "standard build clears on floor 9")
	_expect(TowerAuditionBuildConfig.is_terminal_floor(9), "standard floor 9 must be the terminal floor")
	_expect(not TowerAuditionBuildConfig.is_terminal_floor(7), "standard floor 7 must not end the run")
	var owner := RefCounted.new()
	var flow := _win_gate(save_path, "standard-first", 9, owner)
	if flow == null:
		return
	_expect(flow.get_phase_name() == "FAKE_ENDING_TEASER", "standard floor-9 victory must open the first-clear teaser (got %s)" % flow.get_phase_name())
	var ending: Dictionary = flow.get_ending_state_snapshot()
	_expect(str(ending.get("judgment", "")) == "standard_clear", "standard floor-9 victory must resolve STANDARD_CLEAR")
	_expect(int(ending.get("clear_floor", 0)) == 9, "standard judgment must record clear floor 9")
	var records: Dictionary = flow.get_record_snapshot()
	_expect(int(records.get("clear_count", -1)) == 1, "standard first clear must record one clear")
	_expect(bool(records.get("fake_ending_cleared", false)), "standard first clear must persist the fake-ending clear")
	var confirm := InputEventKey.new()
	confirm.pressed = true
	confirm.keycode = KEY_SPACE
	_expect(flow.handle_input(confirm), "teaser should consume confirm input")
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "teaser confirm should open the standard-clear settlement (got %s)" % flow.get_phase_name())
	_expect(flow.handle_input(confirm), "settlement confirm should consume input")
	_expect(not flow.is_active(), "settlement confirm should close the tower overlay")
	print("STANDARD_CLEAR_TERMINAL first_clear phase_after=%s clear_count=%d" % [
		flow.get_phase_name(), int(flow.get_record_snapshot().get("clear_count", -1)),
	])


func _verify_immortal_realm_flag_defaults_closed() -> void:
	# User 2026-10-07: floor 10+ (the floor-11 four-kings gauntlet, the floor-12 true ending) has no
	# production caller yet, so the immortal realm defaults closed; the environment can open it for dev QA.
	TowerAscentFeatureFlags.debug_clear_immortal_realm_override()
	_expect(not TowerAscentFeatureFlags.resolve_immortal_realm_enabled(""), "the immortal realm must default to closed")
	_expect(TowerAscentFeatureFlags.resolve_immortal_realm_enabled("on"), "TOWER_ASCENT_IMMORTAL_REALM=on should open the immortal realm for QA")
	_expect(not TowerAscentFeatureFlags.resolve_immortal_realm_enabled("off"), "TOWER_ASCENT_IMMORTAL_REALM=off keeps it closed")


func _verify_standard_reclear_hides_continue(save_path: String) -> void:
	# A standard re-clear with the immortal realm closed ends like the first clear: record, teaser,
	# settlement. The descend / climb-higher choice (and its "더 오른다") never appears.
	TowerAuditionBuildConfig.debug_set_enabled(false)
	TowerAscentFeatureFlags.debug_clear_immortal_realm_override()
	var flow := _win_gate(save_path, "standard-reclear-closed", 9, RefCounted.new())
	if flow == null:
		return
	_expect(flow.get_phase_name() == "FAKE_ENDING_TEASER", "a standard re-clear with the immortal realm closed must open the teaser, not the ending choice (got %s)" % flow.get_phase_name())
	var ending: Dictionary = flow.get_ending_state_snapshot()
	_expect(str(ending.get("judgment", "")) == "standard_clear" and not bool(ending.get("choice_required", true)), "a closed-realm re-clear must resolve STANDARD_CLEAR without a route choice")
	_expect(int(flow.get_record_snapshot().get("clear_count", -1)) == 2, "a closed-realm re-clear must record the second clear (got %d)" % int(flow.get_record_snapshot().get("clear_count", -1)))
	var confirm := InputEventKey.new()
	confirm.pressed = true
	confirm.keycode = KEY_SPACE
	_expect(flow.handle_input(confirm), "re-clear teaser should consume confirm input")
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "re-clear teaser confirm should open the standard-clear settlement (got %s)" % flow.get_phase_name())
	_expect(flow.handle_input(confirm), "re-clear settlement confirm should consume input")
	_expect(not flow.is_active(), "re-clear settlement confirm should close the tower overlay")
	print("STANDARD_CLEAR_TERMINAL reclear_closed phase_after=%s clear_count=%d" % [
		flow.get_phase_name(), int(flow.get_record_snapshot().get("clear_count", -1)),
	])


func _verify_standard_reclear_opens_immortal_route_when_enabled(save_path: String) -> void:
	# The dormant route stays sealed for when the immortal realm is wired: with the flag on, a re-clear
	# opens the choice and "continue" leads into floor 10.
	TowerAuditionBuildConfig.debug_set_enabled(false)
	TowerAscentFeatureFlags.debug_set_immortal_realm_enabled(true)
	var owner := RefCounted.new()
	var flow := _win_gate(save_path, "standard-reclear", 9, owner)
	TowerAscentFeatureFlags.debug_clear_immortal_realm_override()
	if flow == null:
		return
	_expect(flow.get_phase_name() == "ENDING_CHOICE", "standard re-clear must open the ending choice (got %s)" % flow.get_phase_name())
	var result: Dictionary = flow.choose_ending_route("continue")
	_expect(bool(result.get("accepted", false)), "continue must be accepted on a standard re-clear")
	var selected := str(flow.get("_selected_target_id"))
	var selected_floor := int(_node_by_id(flow, selected).get("floor", 0))
	_expect(selected_floor == 10, "continue must route the standard run into floor 10 (got %s floor %d)" % [selected, selected_floor])
	var locked_upper := 0
	for node: Variant in flow.get("_graph_nodes"):
		if node is Dictionary and int((node as Dictionary).get("floor", 0)) >= 10 and bool((node as Dictionary).get("route_locked", false)):
			locked_upper += 1
	_expect(locked_upper == 0, "continue must unlock the immortal-realm floors (still locked: %d)" % locked_upper)
	print("STANDARD_CLEAR_TERMINAL reclear choice=continue target=%s floor=%d phase=%s" % [selected, selected_floor, flow.get_phase_name()])


func _verify_standard_non_terminal_floor_routes_on(save_path: String) -> void:
	TowerAuditionBuildConfig.debug_set_enabled(false)
	var flow := _win_gate(save_path, "standard-floor8", 8, RefCounted.new())
	if flow == null:
		return
	_expect(flow.get_phase_name() == "ROUTE_AIM", "standard floor-8 victory must keep routing (got %s)" % flow.get_phase_name())
	var targets: Variant = flow.get("_available_route_target_ids")
	var floors := {}
	if targets is Array:
		for target_id: Variant in targets:
			floors[int(_node_by_id(flow, str(target_id)).get("floor", 0))] = true
	_expect(floors.keys() == [9], "standard floor-8 victory must offer only floor-9 targets (got %s)" % str(floors.keys()))
	_expect(str(flow.get_ending_state_snapshot().get("judgment", "")) == "", "a non-terminal floor must not start the ending")


func _verify_audition_terminal_floor_unchanged() -> void:
	TowerAuditionBuildConfig.debug_set_enabled(true)
	var save_path := "user://tower_audition_terminal_%d.cfg" % Time.get_ticks_usec()
	_cleanup(save_path)
	_expect(TowerAuditionBuildConfig.is_terminal_floor(7), "audition floor 7 must stay terminal")
	_expect(not TowerAuditionBuildConfig.is_terminal_floor(9), "audition floor 9 must not be terminal")
	var flow := _win_gate(save_path, "audition-floor7", 7, RefCounted.new())
	if flow != null:
		_expect(flow.get_phase_name() == "FAKE_ENDING_TEASER", "audition floor-7 victory must still open the teaser (got %s)" % flow.get_phase_name())
		_expect(int(flow.get_ending_state_snapshot().get("clear_floor", 0)) == 7, "audition judgment must record clear floor 7")
	_cleanup(save_path)
	TowerAuditionBuildConfig.debug_clear_enabled_override()


# Starts a run, moves to the gatekeeper of gate_floor, starts its combat with the
# flow's own finish, then performs the production victory return.
func _win_gate(save_path: String, run_id: String, gate_floor: int, owner: Object) -> Object:
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(save_path)
	var started := bool(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": run_id,
		"current_stage": 1,
		"map_seed": MAP_SEED,
	}))
	_expect(started, "%s: run should start" % run_id)
	if not started:
		return null
	var gate_id := ""
	for node: Variant in flow.get("_graph_nodes"):
		if node is Dictionary and int((node as Dictionary).get("floor", 0)) == gate_floor and bool((node as Dictionary).get("gatekeeper", false)):
			gate_id = str((node as Dictionary).get("id", ""))
	_expect(not gate_id.is_empty(), "%s: floor %d gatekeeper should exist" % [run_id, gate_floor])
	if gate_id.is_empty():
		return null
	flow.set("_route_source_node_id", gate_id)
	flow.set("_current_node_id", gate_id)
	# A misspelled property would be a silent no-op (GRT-040); prove the seam moved.
	_expect(
		str(flow.get("_route_source_node_id")) == gate_id and str(flow.get("_current_node_id")) == gate_id,
		"%s: route seam must point at the floor %d gate" % [run_id, gate_floor]
	)
	flow.call("_finish_vertical_slice", {"slot_id": "seal-%s" % run_id})
	_expect(not flow.is_active(), "%s: combat start should close the flow" % run_id)
	var resumed := bool(flow.begin_vertical_slice(owner, Callable(), {
		"current_stage": gate_floor,
		"map_seed": MAP_SEED,
	}))
	_expect(resumed, "%s: floor %d victory return must be accepted" % [run_id, gate_floor])
	if not resumed:
		return null
	return flow


func _node_by_id(flow: Object, node_id: String) -> Dictionary:
	for node: Variant in flow.get("_graph_nodes"):
		if node is Dictionary and str((node as Dictionary).get("id", "")) == node_id:
			return node
	return {}


func _cleanup(save_path: String) -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
