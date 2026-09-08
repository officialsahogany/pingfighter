extends SceneTree

const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentRunState := preload(
	"res://scripts/tower_ascent/tower_ascent_run_state.gd"
)

const FLOW_DIR := "res://scripts/tower_ascent/"
const OWNER_PATH := FLOW_DIR + "tower_ascent_flow_owner.gd"
const RUNTIME_PATH := FLOW_DIR + "tower_ascent_flow_runtime.gd"
const MAP_OVERLAY_RUNTIME_PATH := FLOW_DIR + "tower_ascent_flow_map_overlay_runtime.gd"
const STATE_PATH := FLOW_DIR + "tower_ascent_flow_state.gd"
# FB23 R1's landed cooperative new-run preparation makes the coordinator 539
# lines at a4b89184b. Keep a narrow size guard without undoing that loading owner.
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
const EAGER_DEPENDENCY_TYPES := [
	"TowerAscentRunState",
	"TowerAscentNodeResolutionTransaction",
	"TowerAscentNodeActionTransaction",
	"TowerAscentDefeatResolver",
	"TowerAscentRoutePickupState",
	"TowerAscentRoutePickupFeedbackState",
	"TowerAscentRouteArrivalFlashState",
	"TowerAscentFlowRenderer",
	"TowerAscentMapDragState",
	"TowerAscentFloorRevealState",
	"TowerAscentMapGenerator",
	"TowerAscentBossRegistry",
	"TowerAscentRouteCandidatePolicy",
	"TowerAscentRouteServeRuntime",
	"TowerAscentShopInventory",
	"TowerAscentTrainingOfferBuilder",
	"TowerAscentFallenMonkNode",
	"TowerAscentGuardianSpringNode",
	"TowerAscentRestNode",
	"TowerAscentQuestionNodePool",
	"TowerAscentTaijiElderNode",
	"TowerAscentRecordStore",
	"TowerAscentEndingState",
	"TowerAscentSettlementState",
	"TowerAscentGauntletState",
	"TowerAscentNodeModalState",
	"TowerAscentModalLifecycle",
	"TowerAscentTransitionFadeState",
	"TowerNoncombatNodeBackgroundCatalog",
	"TowerMapScrollAssetCatalog",
	"TowerGuardianSpringPresentationAssetCatalog",
	"TowerCampfirePresentationAssetCatalog",
	"TowerRpgDialogueChromeAssetCatalog",
	"TowerCardAbsorptionTargetResolver",
	"TowerNodeBgmController",
	# 52222507a(scripted event framework, 본 트리 직접 커밋)가 추가한 eager 의존 — R4 착지 시 관제탑이 병합.
	"TowerScriptedEventCatalog",
]
# These Nodes require a live owner and prepare at Tower entry. They are not
# RefCounted field initializers: keep their explicit prewarm boundary sealed.
const PREWARM_DEPENDENCY_TYPES := ["CanvasLayer", "TowerScriptedEventCurrencyFxHost"]

var _failures: Array[String] = []


func _init() -> void:
	_verify_facade_contract()
	_verify_owner_chain()
	_verify_eager_runtime_contract()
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
	_expect(_line_count(FileAccess.get_file_as_string(RUNTIME_PATH)) <= MAX_RUNTIME_COORDINATOR_LINES, "flow runtime coordinator must stay facade-sized")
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
	var sealed_constructor_count := state_source.count(".new()")
	# The scripted-event factory has always accepted arguments and retains its
	# separate entry boundary. Count the changed eager renderer field explicitly.
	if not state_source.contains("TowerAscentFlowRenderer.new()"):
		sealed_constructor_count += state_source.count("TowerAscentFlowRenderer.new(")
	_expect(
		sealed_constructor_count == EAGER_DEPENDENCY_TYPES.size() + PREWARM_DEPENDENCY_TYPES.size(),
		"the sealed shared flow dependency list must remain exact across eager fields and entry prewarm"
	)
	for dependency_type in EAGER_DEPENDENCY_TYPES:
		# Object construction stays eager; the renderer now accepts the loading
		# context that controls when its asset jobs run. Seal argumentful calls too.
		var initializer := "%s.new(" % dependency_type
		var initializer_offset := state_source.find(initializer)
		_expect(
			initializer_offset >= 0 and initializer_offset < first_function_offset,
			"%s must remain an eager flow-state field" % dependency_type
		)
		_expect(
			state_source.count(initializer) == 1,
			"%s must have exactly one sealed constructor" % dependency_type
		)
	var prewarm_body := _function_body(state_source, "prewarm_scripted_event_currency_fx")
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


func _function_body(source: String, function_name: String) -> String:
	var start := source.find("func %s(" % function_name)
	if start < 0:
		return ""
	var finish := source.find("\nfunc ", start + 1)
	return source.substr(start) if finish < 0 else source.substr(start, finish - start)


func _line_count(source: String) -> int:
	return 0 if source.is_empty() else source.count("\n") + 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
