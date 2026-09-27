extends SceneTree

const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)

const PrivateProject := preload("res://tests/support/tower_ascent_resume_private_project.gd")

const FLOW_DIR := "res://scripts/tower_ascent/"
const OWNER_PATH := FLOW_DIR + "tower_ascent_flow_owner.gd"
const RUNTIME_PATH := FLOW_DIR + "tower_ascent_flow_runtime.gd"
const MAP_OVERLAY_RUNTIME_PATH := FLOW_DIR + "tower_ascent_flow_map_overlay_runtime.gd"
const STATE_PATH := FLOW_DIR + "tower_ascent_flow_state.gd"
# Retain the existing 550-line architecture budget after moving resume
# preparation to snapshot progress. Warn strictly above 95%, before the cap.
const MAX_RUNTIME_COORDINATOR_LINES := 550
const CHAIN := [
	["tower_ascent_flow_owner.gd", "tower_ascent_debug_node_progress.gd"],
	["tower_ascent_debug_node_progress.gd", "tower_ascent_flow_runtime.gd"],
	["tower_ascent_flow_runtime.gd", "tower_ascent_flow_map_overlay_runtime.gd"],
	["tower_ascent_flow_map_overlay_runtime.gd", "tower_ascent_flow_snapshot_progress.gd"],
	["tower_ascent_flow_snapshot_progress.gd", "tower_ascent_flow_ending_progress.gd"],
	["tower_ascent_flow_ending_progress.gd", "tower_ascent_event_combat_lifecycle.gd"],
	["tower_ascent_event_combat_lifecycle.gd", "tower_ascent_flow_node_progress.gd"],
	["tower_ascent_flow_node_progress.gd", "tower_ascent_flow_economy_progress.gd"],
	["tower_ascent_flow_economy_progress.gd", "tower_ascent_flow_map_progress.gd"],
	["tower_ascent_flow_map_progress.gd", "tower_ascent_flow_state.gd"],
]
# Seal fields as well as types: settlement owns a second BossRegistry, while
# run statistics retain their inline preloads. Neither is an uncounted exception.
const EAGER_DEPENDENCY_TYPES := {
	"RunSaveTrigger": ["_run_save_trigger"],
	"FloorEmberCharge": ["_floor_ember_charge"],
	"preload(\"res://scripts/tower_ascent/tower_ascent_run_stats.gd\")": ["_run_stats"],
	"preload(\"res://scripts/tower_ascent/tower_ascent_run_stats_bindings.gd\")": ["_run_stats_bindings"],
	"TowerAscentRunState": ["_run_state"],
	"TowerAscentNodeResolutionTransaction": ["_resolution_transaction"],
	"TowerAscentNodeActionTransaction": ["_node_action_transaction"],
	"TowerAscentDefeatResolver": ["_defeat_resolver"],
	"TowerAscentRoutePickupState": ["_route_pickup_state"],
	"TowerAscentRoutePickupFeedbackState": ["_route_pickup_feedback_state"],
	"TowerAscentRouteArrivalFlashState": ["_route_arrival_flash_state"],
	"TowerAscentFlowRenderer": ["_renderer"],
	"TowerAscentMapDragState": ["_map_drag_state"],
	"TowerAscentFloorRevealState": ["_floor_reveal_state"],
	"TowerAscentMapGenerator": ["_map_generator"],
	"TowerAscentBossRegistry": ["_boss_registry", "_settlement_boss_registry"],
	"TowerAscentRouteCandidatePolicy": ["_route_candidate_policy"],
	"TowerAscentRouteServeRuntime": ["_route_serve_runtime"],
	"TowerAscentShopInventory": ["_shop_inventory_builder"],
	"TowerAscentTrainingOfferBuilder": ["_training_offer_builder"],
	"TowerAscentFallenMonkNode": ["_fallen_monk_node"],
	"TowerAscentGuardianSpringNode": ["_guardian_spring_node"],
	"TowerAscentRestNode": ["_rest_node"],
	"TowerAscentQuestionNodePool": ["_question_node_pool"],
	"TowerAscentTaijiElderNode": ["_taiji_elder_node"],
	"TowerAscentRecordStore": ["_record_store"],
	"TowerAscentEndingState": ["_ending_state"],
	"TowerAscentSettlementState": ["_settlement_state"],
	"TowerAscentGauntletState": ["_gauntlet_state"],
	"TowerAscentNodeModalState": ["_node_modal_state"],
	"TowerAscentModalLifecycle": ["_modal_lifecycle"],
	"TowerAscentTransitionFadeState": ["_transition_fade_state"],
	"TowerNoncombatNodeBackgroundCatalog": ["_noncombat_node_background_catalog"],
	"TowerMapScrollAssetCatalog": ["_map_scroll_asset_catalog"],
	"TowerGuardianSpringPresentationAssetCatalog": ["_guardian_spring_presentation_asset_catalog"],
	"TowerCampfirePresentationAssetCatalog": ["_campfire_presentation_asset_catalog"],
	"TowerRpgDialogueChromeAssetCatalog": ["_rpg_dialogue_chrome_asset_catalog"],
	"TowerCardAbsorptionTargetResolver": ["_guardian_spring_absorption_target_resolver"],
	"TowerNodeBgmController": ["_tower_node_bgm_controller"],
	"TowerScriptedEventCatalog": ["_scripted_event_catalog"],
}
# These Nodes require a live owner and prepare at Tower entry. They are not
# RefCounted field initializers: keep their explicit prewarm boundary sealed.
const PREWARM_DEPENDENCY_TYPES := ["CanvasLayer", "TowerScriptedEventCurrencyFxHost"]
# f75be6f0e6 prepares the selected character's spring context at entry.
const PREWARM_CONTEXT_TYPES := {"SpringCharacterContext": "prewarm_guardian_spring_presentation_assets"}
# The event-node field calls this argumentful factory during initialization.
# Explicitly account for it too; no constructor spelling bypasses the count.
const FACTORY_DEPENDENCY_TYPES := ["TowerAscentScriptedEventNode"]

var _failures: Array[String] = []
var _checks := 0


class TriggerProbe:
	extends RefCounted
	var calls: Array = []
	func run(flow: Object, action: Callable, source: Node = null) -> Variant:
		calls.append([flow, action, source])
		return action.call()
	func request(flow: Object, changed: bool, result: Dictionary, source: Node = null) -> void:
		calls.append([flow, changed, result, source])


func _init() -> void:
	if "--s8-warning-probe" in OS.get_cmdline_user_args():
		_runtime_size_is_valid(int(floor(MAX_RUNTIME_COORDINATOR_LINES * 0.95)) + 1)
		print("S8_WARNING_PROBE done")
		quit(0)
		return
	_verify_facade_contract()
	_verify_owner_chain()
	_verify_eager_runtime_contract()
	_verify_warning_boundaries()
	if not _verify_warning_emission():
		quit(75)
		return
	_verify_save_trigger_forwarding()
	print("S8_FLOW_SEAL assertions=%d failures=%s runtime_lines=%d cap=%d" % [
		_checks, JSON.stringify(_failures), _line_count(FileAccess.get_file_as_string(RUNTIME_PATH)), MAX_RUNTIME_COORDINATOR_LINES])
	if _failures.is_empty():
		print("tower_ascent_flow_owner_refactor_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_facade_contract() -> void:
	var flow := TowerAscentFlowOwner.new()
	for method_name in [
		"begin_vertical_slice",
		"restore_snapshot",
		"export_snapshot",
		"collect_muhon",
		"resolve_defeat",
		"begin_floor_nine_resolution",
		"resolve_gauntlet_victory",
		"begin_floor_twelve_true_ending",
		"begin_run_settlement",
		"handle_input",
		"update_selective",
		"draw",
	]:
		_expect(flow.has_method(method_name), "public facade must retain %s" % method_name)
	_expect(
		TowerAscentFlowOwner.SNAPSHOT_SCHEMA_VERSION == TowerAscentRunState.SNAPSHOT_SCHEMA_VERSION,
		"refactor must not change the run snapshot schema"
	)
	_expect(_line_count(FileAccess.get_file_as_string(OWNER_PATH)) <= 500, "public flow owner must stay facade-sized")
	_expect(_runtime_size_is_valid(_line_count(FileAccess.get_file_as_string(RUNTIME_PATH))), "flow runtime coordinator must stay facade-sized")
	_expect(
		_line_count(FileAccess.get_file_as_string(MAP_OVERLAY_RUNTIME_PATH)) <= 500,
		"map overlay runtime owner must stay facade-sized"
	)


func _verify_owner_chain() -> void:
	for link in CHAIN:
		var source := FileAccess.get_file_as_string(FLOW_DIR + str(link[0]))
		var expected := "extends \"%s%s\"" % [FLOW_DIR, str(link[1])]
		_expect(source.begins_with(expected), "%s must extend %s" % [link[0], link[1]])


func _verify_eager_runtime_contract() -> void:
	var state_source := FileAccess.get_file_as_string(STATE_PATH)
	var runtime_source := FileAccess.get_file_as_string(RUNTIME_PATH)
	var first_function_offset := state_source.find("\nfunc ")
	var sealed_constructor_count := state_source.count(".new(")
	var eager_constructor_count := 0
	for dependency_type in EAGER_DEPENDENCY_TYPES:
		var fields: Array = EAGER_DEPENDENCY_TYPES[dependency_type]
		eager_constructor_count += fields.size()
		var initializer := "%s.new(" % dependency_type
		for field_name: String in fields:
			var declaration := "\nvar %s" % field_name
			var start := state_source.find(declaration + ":")
			if start < 0:
				start = state_source.find(declaration + " ")
			var finish := state_source.length()
			for marker in ["\nvar ", "\nconst ", "\nfunc "]:
				var next_member := state_source.find(marker, start + 1)
				if next_member >= 0:
					finish = mini(finish, next_member)
			_expect(start >= 0 and start < first_function_offset
				and state_source.substr(start, finish - start).count(initializer) == 1,
				"%s must remain an eager flow-state field of %s" % [field_name, dependency_type])
		_expect(
			state_source.count(initializer) == fields.size(),
			"%s must have exactly %d sealed constructors" % [dependency_type, fields.size()]
		)
	_expect(
		sealed_constructor_count == eager_constructor_count + PREWARM_DEPENDENCY_TYPES.size() + PREWARM_CONTEXT_TYPES.size() + FACTORY_DEPENDENCY_TYPES.size(),
		"the sealed shared flow dependency list must remain exact across eager fields, entry prewarm and the event factory"
	)
	print("S8_DEPENDENCIES types=%d eager=%d prewarm=%d factory=%d actual=%d" % [
		EAGER_DEPENDENCY_TYPES.size(), eager_constructor_count, PREWARM_DEPENDENCY_TYPES.size() + PREWARM_CONTEXT_TYPES.size(),
		FACTORY_DEPENDENCY_TYPES.size(), sealed_constructor_count])
	for dependency_type in FACTORY_DEPENDENCY_TYPES:
		var initializer := "%s.new(" % dependency_type
		var factory_body := _function_body(state_source, "_create_scripted_event_node")
		_expect(state_source.count(initializer) == 1 and factory_body.count(initializer) == 1,
			"%s must remain in its single eager-field factory" % dependency_type)
	_expect(state_source.contains("var _scripted_event_node: Object = _create_scripted_event_node()")
		and state_source.find("var _scripted_event_node:") < first_function_offset,
		"event-node factory must still initialize an eager field")
	var prewarm_body := _function_body(state_source, "prewarm_scripted_event_currency_fx")
	for dependency_type in PREWARM_CONTEXT_TYPES:
		var initializer := "%s.new()" % dependency_type
		var context_body := _function_body(state_source, PREWARM_CONTEXT_TYPES[dependency_type])
		_expect(state_source.count(initializer) == 1 and context_body.count(initializer) == 1,
			"%s must be constructed exactly once in its entry prewarm method" % dependency_type)
	for dependency_type in PREWARM_DEPENDENCY_TYPES:
		var initializer := "%s.new()" % dependency_type
		_expect(state_source.count(initializer) == 1 and prewarm_body.count(initializer) == 1, "%s must be constructed exactly once at entry prewarm" % dependency_type)
	_expect(prewarm_body.find("is_inside_tree()") < prewarm_body.find("CanvasLayer.new()"), "entry FX prewarm must check its live owner before constructing Nodes")
	for function_name in ["_play_scripted_event_currency_fx", "get_scripted_event_currency_fx_status"]:
		_expect(_function_body(state_source, function_name).find(".new()") < 0, "%s must only consume the prewarmed FX host" % function_name)
	for function_name in ["update_selective", "draw"]:
		var body := _function_body(runtime_source, function_name)
		_expect(not body.is_empty(), "%s must remain on the runtime coordinator" % function_name)
		_expect(body.find(".new()") < 0, "%s must not lazy-create dependencies" % function_name)


func _runtime_size_is_valid(lines: int, warning_sink: Callable = Callable()) -> bool:
	if lines * 100 > MAX_RUNTIME_COORDINATOR_LINES * 95:
		var message := "S8_RUNTIME_SIZE_WARNING lines=%d cap=%d usage=%.2f%% threshold=95%%" % [
			lines, MAX_RUNTIME_COORDINATOR_LINES, 100.0 * lines / MAX_RUNTIME_COORDINATOR_LINES]
		if warning_sink.is_valid():
			warning_sink.call(message)
		else:
			push_warning(message)
	return lines <= MAX_RUNTIME_COORDINATOR_LINES


func _verify_warning_boundaries() -> void:
	var warnings: Array[String] = []
	var capture := func(message: String) -> void: warnings.append(message)
	var quiet_boundary := int(floor(MAX_RUNTIME_COORDINATOR_LINES * 0.95))
	_expect(_runtime_size_is_valid(quiet_boundary, capture), "95% boundary is allowed")
	_expect(warnings.is_empty(), "at or below 95% has no size warning")
	_expect(_runtime_size_is_valid(quiet_boundary + 1, capture), "first line above 95% is allowed with warning")
	_expect(warnings.size() == 1, "above 95% must emit a warning, never silently pass")
	if not warnings.is_empty():
		_expect(warnings[0].contains("lines=%d cap=%d" % [quiet_boundary + 1, MAX_RUNTIME_COORDINATOR_LINES])
			and warnings[0].contains("threshold=95%"), "warning reports measured lines, cap and threshold")
	_expect(_runtime_size_is_valid(MAX_RUNTIME_COORDINATOR_LINES, capture), "exact cap remains allowed")
	_expect(warnings.size() == 2, "exact cap still emits warning")
	_expect(not _runtime_size_is_valid(MAX_RUNTIME_COORDINATOR_LINES + 1, capture), "one line above cap is RED")
	_expect(warnings.size() == 3, "over cap retains early warning")
	print("S8_WARNING_BOUNDARIES quiet=%d first_warning=%d emitted=%s" % [quiet_boundary, quiet_boundary + 1, JSON.stringify(warnings)])


func _verify_save_trigger_forwarding() -> void:
	var flow := TowerAscentFlowOwner.new()
	var trigger: Object = flow.get("_run_save_trigger")
	_expect(trigger != null and trigger.get_script() == load(FLOW_DIR + "tower_ascent_run_save_trigger.gd"),
		"real S3 trigger is eagerly available before any action")
	var probe := TriggerProbe.new()
	flow.set("_run_save_trigger", probe)
	var source := Node.new()
	var action_calls := [0]
	var action := func() -> Dictionary:
		action_calls[0] += 1
		return {"accepted": true, "sentinel": 83}
	for scene: Node in [source, null]:
		var result: Variant = flow.call("_run_save_action", action, scene)
		_expect(result == {"accepted": true, "sentinel": 83}, "action return value unchanged")
		_expect(probe.calls.back() == [flow, action, scene], "run forwards flow, callable and optional source unchanged")
		for changed: bool in [true, false]:
			for accepted: bool in [true, false]:
				var request := {"accepted": accepted, "sentinel": 97}
				flow.call("_request_run_autosave", changed, request, scene)
				_expect(probe.calls.back() == [flow, changed, request, scene],
					"request forwards changed, accepted result and optional source unchanged")
	_expect(action_calls[0] == 2 and probe.calls.size() == 10, "actions stay synchronous and forward exactly once")
	print("S8_TRIGGER_FORWARD actions=%d calls=%d" % [action_calls[0], probe.calls.size()])
	var charge: Object = flow.get("_floor_ember_charge")
	_expect(charge != null and charge.get_script() == load(FLOW_DIR + "tower_ascent_floor_ember_charge.gd"),
		"real floor Ember charge is eagerly available before any action")
	var forwarded := 0
	var suppressed := 0
	for phase: int in [flow.PHASE_COMBAT, flow.PHASE_ROUTE_AIM, flow.PHASE_MAP_TRANSITION]:
		flow.set("_phase", phase)
		for granted: bool in [false, true]:
			charge.set("granted", granted)
			for scene: Node in [source, null]:
				for changed: bool in [true, false]:
					for accepted: bool in [true, false]:
						var request := {"accepted": accepted, "sentinel": 101}
						var before := probe.calls.size()
						flow.call("_request_run_autosave", changed, request, scene)
						if granted and phase == flow.PHASE_MAP_TRANSITION:
							_expect(probe.calls.size() == before, "granted transition suppresses autosave until arrival")
							suppressed += 1
						else:
							_expect(probe.calls.size() == before + 1 and probe.calls.back() == [flow, changed, request, scene],
								"outside granted transition autosave forwards exactly once unchanged")
							forwarded += 1
	print("S8_EMBER_SAVE_GUARD forwarded=%d suppressed=%d calls=%d" % [forwarded, suppressed, probe.calls.size()])
	charge.set("granted", false)
	flow.set("_phase", flow.PHASE_COMBAT)
	probe.calls.clear()
	flow.set("_run_save_trigger", trigger)
	source.free()


func _verify_warning_emission() -> bool:
	# Exercise the actual push_warning branch in a fresh child. A test-only sink
	# cannot prove that deleting the production warning would be detected.
	if not PrivateProject.child_launch_allowed():
		print("S8_VALIDATION_BLOCKED warning child launch")
		return false
	var log_path := OS.get_cache_dir().path_join("tower_s8_warning_%d_%d.log" % [OS.get_process_id(), Time.get_ticks_usec()])
	var args := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--log-file", log_path, "--script", "res://tests/tower_ascent_flow_owner_refactor_smoke.gd",
		"--", "--s8-warning-probe"])
	var output: Array = []
	var code := OS.execute(OS.get_executable_path(), args, output, true, false)
	var text := "\n".join(output)
	_expect(code == 0 and text.contains("S8_WARNING_PROBE done"), "real warning child completes with exit 0")
	_expect(not text.contains("SCRIPT ERROR:") and not text.contains("\nERROR:"), "warning child has no engine errors")
	_expect(text.contains("WARNING: S8_RUNTIME_SIZE_WARNING lines=%d cap=%d" % [
		int(floor(MAX_RUNTIME_COORDINATOR_LINES * 0.95)) + 1, MAX_RUNTIME_COORDINATOR_LINES]),
		"above 95% must emit an actual engine warning")
	print("S8_WARNING_CHILD exit=%d output=%s" % [code, JSON.stringify(text)])
	return true


func _function_body(source: String, function_name: String) -> String:
	var start := source.find("func %s(" % function_name)
	if start < 0:
		return ""
	var finish := source.find("\nfunc ", start + 1)
	return source.substr(start) if finish < 0 else source.substr(start, finish - start)


func _line_count(source: String) -> int:
	return 0 if source.is_empty() else source.count("\n") + 1


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
