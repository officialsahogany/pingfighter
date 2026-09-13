extends SceneTree

# NPC 노드 진행(NODE_MODAL) 중 지도 M / 정보창 TAB 보조 오버레이 씰.
# 생산 진입점 BattleSceneInputController.handle_unhandled_input 을 실제 탑 흐름
# (모닥불 노드 도달) 위에서 구동한다. 반증 다리: 게이트가 닫힌 노드(프리웜 전 /
# 수호의 샘터 의식)에서는 M 도 TAB 도 열리지 않고 흐름이 이벤트를 삼킨다.
# 리뷰 d62eb8eb6 씰: (P1) 정보창 닫기가 탑 노드 모달의 쿨타임 정지 임대를 되돌리지
# 않는다. (P2) 수호의 샘터 기도 뒤 자동 경로 진행이 정보창 뒤에서 흐르지 않는다.

const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const BattlePhysicsGateCoordinator := preload(
	"res://scripts/core/battle_physics_gate_coordinator.gd"
)
const BattleSceneSkillTooltipDriver := preload(
	"res://scripts/core/battle_scene_skill_tooltip_driver.gd"
)
const CharacterInfoOverlay := preload("res://scripts/hud/character_info_overlay.gd")
const CharacterInfoOverlayLifecycle := preload(
	"res://scripts/hud/character_info_overlay_lifecycle.gd"
)
const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneModalGateController := preload(
	"res://scripts/core/battle_scene_modal_gate_controller.gd"
)
const BattleSceneOverlayInputController := preload(
	"res://scripts/core/battle_scene_overlay_input_controller.gd"
)
const EmberRunHudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentNodeArrivalTestFixture := preload(
	"res://tests/tower_ascent_node_arrival_test_fixture.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)

var _failures: Array[String] = []
var _checks := 0
var _initial_route_seed := TowerAscentNodeArrivalTestFixture.find_initial_question_route_seed(
	"rest"
)


class FakeOwner:
	extends RefCounted

	var current_stage := 4
	var active_item_slots: Array = []
	var runtime_perk_levels: Dictionary = {}
	var special_gauge := 0.0
	var special_gauge_max := 640.0
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraw_requests := 0
	var queue_redraw_calls := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1

	func queue_redraw() -> void:
		queue_redraw_calls += 1


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class FakeReadiness:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class FakeCharacterInfoOverlay:
	extends RefCounted

	var active := false
	var open_calls := 0
	var input_events: Array[InputEvent] = []

	func is_active() -> bool:
		return active

	func open(_owner: Object = null, _registry: Object = null) -> void:
		open_calls += 1
		active = true

	func close(_from_input: bool = false) -> void:
		active = false

	func handle_input(event: InputEvent, _owner: Object, _registry: Object, _view_size: Vector2) -> bool:
		input_events.append(event)
		if event is InputEventKey and (event as InputEventKey).pressed \
			and (event as InputEventKey).keycode == KEY_TAB:
			close(true)
		return true


class ObservedFlow:
	extends "res://scripts/tower_ascent/tower_ascent_flow_owner.gd"

	var handle_input_calls := 0

	func handle_input(event: InputEvent) -> bool:
		handle_input_calls += 1
		return super.handle_input(event)


class RitualNodeModalState:
	extends "res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"

	func has_active_guardian_spring_ritual() -> bool:
		return true


class ModuleHolder:
	extends RefCounted

	var modules: Dictionary = {}

	func get_module(key: String) -> Variant:
		return modules.get(key, null)


func _initialize() -> void:
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_node_modal_side_overlays()
	_verify_nested_cooldown_pause_lease()
	_verify_guardian_spring_auto_route_frozen_under_info()
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_node_modal_side_overlay_shortcut_smoke: ok checks=%d" % _checks)
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("tower_node_modal_side_overlay_shortcut_smoke: FAILED checks=%d failures=%d" % [
			_checks, _failures.size()
		])
		quit(1)


func _verify_node_modal_side_overlays() -> void:
	_expect(_initial_route_seed > 0, "generator must expose a first-floor concealed rest route")
	var owner := FakeOwner.new()
	var flow := ObservedFlow.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = RuntimePerkState.new()
	registry.instances["active_item_runtime"] = ActiveItemRuntime.new()
	registry.instances["tower_ascent_flow_owner"] = flow
	var info := FakeCharacterInfoOverlay.new()
	var holder := ModuleHolder.new()
	holder.modules = {
		"battle_scene_readiness_controller": FakeReadiness.new(),
		"battle_scene_overlay_input_controller": BattleSceneOverlayInputController.new(),
		"battle_scene_modal_gate_controller": BattleSceneModalGateController.new(),
		"character_info_overlay": info,
	}
	var controller := BattleSceneInputController.new()
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "node-modal-side-overlay",
		"map_seed": _initial_route_seed,
		"node_modal_kind": "rest",
		"registry": registry,
	}), "fixture must enter through the real tower flow")

	# ROUTE_AIM 기준선: TAB 힌트 비활성(기존 계약), 흐름이 TAB 을 삼킨다.
	_expect(str(flow.get_phase_name()) == "ROUTE_AIM", "fixture must start in ROUTE_AIM")
	_expect(not EmberRunHudProjection.hint_enabled(registry, false), "ROUTE_AIM keeps the TAB hint disabled")
	_expect(
		EmberRunHudProjection.hint_enabled(registry, true) == flow.can_open_map_overlay(),
		"ROUTE_AIM map hint still follows can_open_map_overlay"
	)
	_expect(not flow.can_open_node_modal_side_overlay(), "ROUTE_AIM must not report the node-modal side-overlay gate")
	_send(controller, _key(KEY_TAB), owner, registry, holder)
	_expect(info.open_calls == 0 and not info.active, "ROUTE_AIM TAB must not open character info")

	_expect(
		TowerAscentNodeArrivalTestFixture.advance_to_node_modal(flow, "question", owner, "rest"),
		"fixture must arrive at the rest node through production arrival"
	)
	_expect(str(flow.get_phase_name()) == "NODE_MODAL" and str(flow.get_node_modal_kind()) == "rest", "arrival must open the rest NODE_MODAL")
	_expect(flow.can_open_node_modal_side_overlay(), "open rest node must allow the side overlays")
	_expect(EmberRunHudProjection.hint_enabled(registry, true), "NODE_MODAL enables the map hint")
	_expect(EmberRunHudProjection.hint_enabled(registry, false), "NODE_MODAL enables the info hint")
	var snapshot_before: Dictionary = flow.export_persistable_snapshot()
	var model_before: Dictionary = flow.get_node_modal_view_model()

	# 지도 M: 읽기전용 미리보기로 열리고, 닫히면 노드 모달이 그대로 복귀한다.
	var flow_calls_before := flow.handle_input_calls
	_send(controller, _key(KEY_M), owner, registry, holder)
	_expect(flow.is_map_overlay_active() and flow.is_map_overlay_read_only(), "NODE_MODAL M must open the read-only map preview through the production input controller")
	_expect(flow.handle_input_calls == flow_calls_before, "M open must be consumed by the side-overlay branch, not the node modal input")
	_expect(str(flow.get_phase_name()) == "MAP_OVERLAY", "open preview publishes MAP_OVERLAY")
	_expect(not EmberRunHudProjection.hint_enabled(registry, true) and not EmberRunHudProjection.hint_enabled(registry, false), "hints go dark while the preview is open")
	_expect(not flow.can_open_node_modal_side_overlay(), "side-overlay gate closes while the preview is open")
	for _frame in range(30):
		flow.update_selective(0.1, owner)
	_expect(flow.is_map_overlay_active(), "preview stays open across selective updates")
	_send(controller, _key(KEY_M), owner, registry, holder)
	_expect(not flow.is_map_overlay_active() and flow.is_map_overlay_closing(), "second M begins closing the preview")
	for _frame in range(60):
		flow.update_selective(0.1, owner)
	_expect(not flow.is_map_overlay_active() and not flow.is_map_overlay_closing(), "closing fade must finish")
	_expect(str(flow.get_phase_name()) == "NODE_MODAL" and str(flow.get_node_modal_kind()) == "rest", "closing the preview restores the rest NODE_MODAL")
	_expect(flow.export_persistable_snapshot() == snapshot_before, "preview open/close must leave the persistable Tower snapshot byte-identical")
	_expect(flow.get_node_modal_view_model().get("actions", []) == model_before.get("actions", []), "preview must not touch node modal actions")
	_expect(flow.can_open_node_modal_side_overlay(), "gate reopens after the preview closes")

	# ESC 도 미리보기를 닫는다(기존 지도 닫기 키 공유).
	_send(controller, _key(KEY_M), owner, registry, holder)
	_expect(flow.is_map_overlay_active(), "M reopens the preview")
	_send(controller, _key(KEY_ESCAPE), owner, registry, holder)
	_expect(not flow.is_map_overlay_active(), "ESC closes the preview")
	for _frame in range(60):
		flow.update_selective(0.1, owner)
	_expect(str(flow.get_phase_name()) == "NODE_MODAL", "ESC close returns to NODE_MODAL")

	# 정보창 TAB: 전투와 같은 열기 경로. 열린 동안 노드 모달 입력은 도달하지 않는다.
	flow_calls_before = flow.handle_input_calls
	_send(controller, _key(KEY_TAB), owner, registry, holder)
	_expect(info.open_calls == 1 and info.active, "NODE_MODAL TAB must open character info through the production input controller")
	_expect(flow.handle_input_calls == flow_calls_before, "TAB open must not reach node modal input")
	_expect(str(flow.get_phase_name()) == "NODE_MODAL" and not flow.is_map_overlay_active(), "character info leaves the node modal phase untouched")
	_send(controller, _key(KEY_DOWN), owner, registry, holder)
	_send(controller, _key(KEY_M), owner, registry, holder)
	_expect(flow.handle_input_calls == flow_calls_before, "keys while character info is open must be owned by the overlay router")
	_expect(not flow.is_map_overlay_active(), "M under an open character info must not open the map")
	_expect(info.input_events.size() == 2, "overlay router must forward both keys to character info")
	_send(controller, _key(KEY_TAB), owner, registry, holder)
	_expect(not info.active, "second TAB closes character info")
	_expect(flow.handle_input_calls == flow_calls_before, "TAB close is owned by the overlay router")
	_expect(flow.export_persistable_snapshot() == snapshot_before, "character info open/close must leave the persistable Tower snapshot byte-identical")
	_expect(flow.get_node_modal_view_model().get("actions", []) == model_before.get("actions", []), "character info must not touch node modal actions")

	# 반증 1: 렌더 컨텍스트 프리웜 전에는 게이트가 닫힌다.
	flow.set("_active_registry", _ProductionCacheRegistry.new())
	flow.set("_node_modal_render_prewarm_complete", false)
	_expect(not flow.is_node_modal_render_context_ready(), "counterproof fixture must report an unready render context")
	_expect(not flow.can_open_node_modal_side_overlay(), "unready render context closes the gate")
	_expect(not EmberRunHudProjection.hint_enabled(registry, true) and not EmberRunHudProjection.hint_enabled(registry, false), "unready render context darkens both hints")
	flow_calls_before = flow.handle_input_calls
	_send(controller, _key(KEY_M), owner, registry, holder)
	_send(controller, _key(KEY_TAB), owner, registry, holder)
	_expect(not flow.is_map_overlay_active() and info.open_calls == 1, "closed gate must open neither the map nor character info")
	_expect(flow.handle_input_calls == flow_calls_before + 2, "closed gate lets the flow swallow both keys")
	_expect(not flow.open_read_only_map_preview(owner, registry), "direct read-only preview call must respect the closed gate")
	flow.set("_active_registry", registry)
	flow.set("_node_modal_render_prewarm_complete", true)
	_expect(flow.can_open_node_modal_side_overlay(), "restored render context reopens the gate")

	# 반증 2: 수호의 샘터 의식 진행 중에는 게이트가 닫힌다.
	var original_kind := str(flow.get("_node_modal_kind"))
	var original_state: Object = flow.get("_node_modal_state")
	flow.set("_node_modal_kind", "guardian_spring")
	flow.set("_node_modal_state", RitualNodeModalState.new())
	_expect(not flow.can_open_node_modal_side_overlay(), "active guardian-spring ritual closes the gate")
	flow_calls_before = flow.handle_input_calls
	_send(controller, _key(KEY_M), owner, registry, holder)
	_send(controller, _key(KEY_TAB), owner, registry, holder)
	_expect(not flow.is_map_overlay_active() and info.open_calls == 1, "ritual must open neither the map nor character info")
	_expect(flow.handle_input_calls == flow_calls_before + 2, "ritual lets the flow swallow both keys")
	flow.set("_node_modal_kind", original_kind)
	flow.set("_node_modal_state", original_state)
	_expect(flow.can_open_node_modal_side_overlay(), "restored rest node reopens the gate")

	# 반증 3: 흐름 직접 경로에서도 NODE_MODAL M 은 읽기전용 미리보기만 연다.
	_expect(flow.handle_input(_key(KEY_M)) and flow.is_map_overlay_active() and flow.is_map_overlay_read_only(), "direct flow M in NODE_MODAL opens the read-only preview")
	_expect(not flow.open_map_overlay(owner, registry), "interactive open stays refused while the preview is up")
	flow.close_map_overlay()
	for _frame in range(60):
		flow.update_selective(0.1, owner)
	_expect(not flow.open_map_overlay(owner, registry), "interactive open_map_overlay stays refused in NODE_MODAL")
	_expect(str(flow.get_phase_name()) == "NODE_MODAL", "NODE_MODAL survives the refused interactive open")
	flow.call("_reset_runtime_state")
	print("NODE_MODAL_SIDE_OVERLAY_SEALS map_preview=read_only tab=character_info route_aim_tab=disabled unready_gate=closed ritual_gate=closed")


# P1: 탑 노드 모달은 공유 임대(0)로 쿨타임을 멈춘다. 그 위에 연 정보창은 자기 임대로
# 잡고 풀어야 하며, 정보창을 닫아도 탑 임대가 남아 쿨타임 정지가 유지된다.
func _verify_nested_cooldown_pause_lease() -> void:
	var owner := FakeOwner.new()
	var flow := ObservedFlow.new()
	var registry := FakeRegistry.new()
	var driver := BattleSceneSkillTooltipDriver.new()
	var runtime_state := RuntimePerkState.new()
	registry.instances["runtime_perk_state"] = runtime_state
	registry.instances["active_item_runtime"] = ActiveItemRuntime.new()
	registry.instances["battle_scene_skill_tooltip_driver"] = driver
	registry.instances["tower_ascent_flow_owner"] = flow
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "node-modal-cooldown-lease",
		"map_seed": _initial_route_seed,
		"node_modal_kind": "rest",
		"registry": registry,
	}), "lease fixture must enter through the real tower flow")
	_expect(
		TowerAscentNodeArrivalTestFixture.advance_to_node_modal(flow, "question", owner, "rest"),
		"lease fixture must arrive at the rest node"
	)
	var tower_lifecycle: Object = flow.get("_modal_lifecycle")
	_expect(tower_lifecycle.is_active() and driver.has_skill_cooldown_pause(), "tower NODE_MODAL must hold the shared cooldown pause")
	var info := CharacterInfoOverlay.new()
	var pause_state: Dictionary = CharacterInfoOverlayLifecycle.open(info, owner, registry)
	_expect(bool(pause_state.get("active", false)) and driver.has_skill_cooldown_pause(), "info open over the tower keeps cooldowns paused")
	CharacterInfoOverlayLifecycle.close(
		info,
		false,
		bool(pause_state.get("active", false)),
		pause_state.get("owner", null),
		pause_state.get("registry", null)
	)
	_expect(not bool(info.get("active")), "info must close")
	_expect(tower_lifecycle.is_active(), "closing info must leave the tower lifecycle active")
	_expect(driver.has_skill_cooldown_pause(), "closing info over NODE_MODAL must not release the tower cooldown pause (review d62eb8eb6 P1)")
	var runtime_pause: Object = runtime_state.get("_skill_cooldown_pause")
	_expect(runtime_pause != null and bool(runtime_pause.is_active()), "runtime perk pause owner must stay active under the tower")
	# 반대 다리: 정보창 임대는 자기 몫을 정확히 풀어야 한다. 탑이 떠나면 정지가 끝난다.
	tower_lifecycle.leave()
	_expect(not driver.has_skill_cooldown_pause(), "tower leave after info close must release the last lease")
	var standalone: Dictionary = CharacterInfoOverlayLifecycle.open(info, owner, registry)
	_expect(driver.has_skill_cooldown_pause(), "standalone info open must pause cooldowns")
	CharacterInfoOverlayLifecycle.close(
		info,
		false,
		bool(standalone.get("active", false)),
		standalone.get("owner", null),
		standalone.get("registry", null)
	)
	_expect(not driver.has_skill_cooldown_pause(), "standalone info close must release its own lease")
	flow.call("_reset_runtime_state")
	registry.instances.clear()
	print("NODE_MODAL_COOLDOWN_LEASE_SEAL nested_close_keeps_tower_pause=1 standalone_release=1")


# P2: 기도 확정 뒤 자동 경로 대기 구간에 TAB 을 열면, 생산 물리 게이트가 탑 선택 갱신을
# 돌려도 정보창 뒤에서 ROUTE_AIM 으로 넘어가거나 저장 스냅샷이 바뀌지 않는다. 닫으면 재개.
func _verify_guardian_spring_auto_route_frozen_under_info() -> void:
	var route_seed := TowerAscentNodeArrivalTestFixture.find_initial_route_seed("guardian_spring")
	_expect(route_seed > 0, "generator must expose a first-floor guardian spring route")
	var owner := FakeOwner.new()
	var flow := ObservedFlow.new()
	var registry := FakeRegistry.new()
	var info := FakeCharacterInfoOverlay.new()
	registry.instances = {
		"runtime_perk_state": RuntimePerkState.new(),
		"tower_ascent_flow_owner": flow,
		"character_info_overlay": info,
	}
	var holder := ModuleHolder.new()
	holder.modules = {
		"battle_scene_readiness_controller": FakeReadiness.new(),
		"battle_scene_overlay_input_controller": BattleSceneOverlayInputController.new(),
		"battle_scene_modal_gate_controller": BattleSceneModalGateController.new(),
		"character_info_overlay": info,
		"tower_ascent_flow_owner": flow,
	}
	var controller := BattleSceneInputController.new()
	var physics := BattlePhysicsGateCoordinator.new()
	var module_getter := Callable(holder, "get_module")
	_expect(flow.begin_vertical_slice(owner, Callable(), {
		"run_id": "node-modal-spring-freeze",
		"map_seed": route_seed,
		"node_modal_kind": "guardian_spring",
		"run_state": {"muhon": 10},
		"registry": registry,
	}), "spring fixture must enter through the real tower flow")
	_expect(
		TowerAscentNodeArrivalTestFixture.advance_to_node_modal(flow, "guardian_spring", owner),
		"spring fixture must arrive at the guardian spring"
	)
	var prayer_id := ""
	for action_value in flow.get_node_modal_view_model().get("actions", []):
		if action_value is Dictionary and str((action_value as Dictionary).get("id", "")).begins_with("guardian_spring:prayer:"):
			prayer_id = str((action_value as Dictionary).get("id", ""))
			break
	_expect(prayer_id != "", "spring modal must offer a prayer action")
	var result: Dictionary = flow.execute_node_action(prayer_id)
	_expect(bool(result.get("applied", false)), "prayer must commit")
	_expect(bool(flow.get("_guardian_spring_auto_route_pending")), "prayer must arm the auto-route wait")
	_expect(flow.can_open_node_modal_side_overlay(), "post-prayer wait allows the side overlays")
	var snapshot_before: Dictionary = flow.export_persistable_snapshot()
	_send(controller, _key(KEY_TAB), owner, registry, holder)
	_expect(info.active, "TAB opens info during the auto-route wait")
	for _frame in range(12):
		_expect(bool(physics.call("_update_tower_ascent_flow", 0.10, owner, registry, module_getter)), "physics gate must keep routing the tower flow")
	_expect(info.active and str(flow.get_phase_name()) == "NODE_MODAL", "auto-route must not advance behind an open info overlay (review d62eb8eb6 P2)")
	_expect(bool(flow.get("_guardian_spring_auto_route_pending")), "auto-route wait must stay armed under info")
	_expect(flow.export_persistable_snapshot() == snapshot_before, "frozen wait must leave the persistable snapshot byte-identical")
	_send(controller, _key(KEY_TAB), owner, registry, holder)
	_expect(not info.active, "second TAB closes info")
	for _frame in range(12):
		physics.call("_update_tower_ascent_flow", 0.10, owner, registry, module_getter)
	_expect(str(flow.get_phase_name()) == "ROUTE_AIM", "auto-route must resume and reach ROUTE_AIM after info closes")
	flow.call("_reset_runtime_state")
	registry.instances.clear()
	holder.modules.clear()
	print("NODE_MODAL_SPRING_FREEZE_SEAL frozen_updates=12 phase_after_close=ROUTE_AIM")


class _ProductionCacheRegistry:
	extends RefCounted

	func get_cached_instance(_key: String) -> Variant:
		return null

	func get_instance(_key: String) -> Variant:
		return null

	func create_ref_counted(_key: String) -> Variant:
		return null

	func clear_instances() -> void:
		pass


func _send(
	controller: Object,
	event: InputEvent,
	owner: Object,
	registry: Object,
	holder: ModuleHolder
) -> void:
	controller.handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(holder, "get_module"),
		{"battle_initialized": true, "stage_landing_intro_started": true}
	)


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	event.physical_keycode = keycode
	return event


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
