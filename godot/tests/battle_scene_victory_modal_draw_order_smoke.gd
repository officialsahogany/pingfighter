extends SceneTree

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const VIEW_SIZE := Vector2(1280.0, 720.0)

var _failures: Array[String] = []


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class FakeVictoryLootState:
	extends RefCounted

	var external_modal_active := false
	var reward_pick_active := true
	var external_modal_checks := 0
	var draw_calls := 0
	var order: Array[String] = []
	var last_canvas: CanvasItem = null
	var last_view_size := Vector2.ZERO

	func is_reward_pick_external_modal_active() -> bool:
		external_modal_checks += 1
		return external_modal_active

	func is_reward_pick_active() -> bool:
		return reward_pick_active

	func draw_reward_pick(canvas: CanvasItem, view_size: Vector2) -> void:
		draw_calls += 1
		order.append("reward_pick")
		last_canvas = canvas
		last_view_size = view_size


class FakeRuntimePerkOverlayRenderer:
	extends RefCounted

	var draw_calls := 0
	var order: Array[String] = []
	var last_canvas: CanvasItem = null
	var last_view_size := Vector2.ZERO
	# instance id 로만 기록한다(객체 보관은 registry 와의 RefCounted 순환 → 종료 누수 RED).
	var last_mythic_item_runtime_id := -1

	func has_visible_effects(_runtime_state: Object, _mythic_item_runtime: Object = null) -> bool:
		return true

	func draw(
		canvas: CanvasItem,
		_runtime_state: Object,
		_catalog: Object,
		view_size: Vector2,
		_icon_renderer: Object = null,
		mythic_item_runtime: Object = null,
		_perf_logger: Object = null
	) -> void:
		draw_calls += 1
		order.append("external_modal")
		last_canvas = canvas
		last_view_size = view_size
		last_mythic_item_runtime_id = (
			mythic_item_runtime.get_instance_id() if mythic_item_runtime != null else 0
		)


class FakeMythicItemRuntime:
	extends RefCounted

	var active := true
	var draw_calls := 0
	var order: Array[String] = []

	func is_activation_effect_active() -> bool:
		return active

	func draw_activation_effect(_canvas: CanvasItem, _view_size: Vector2) -> void:
		draw_calls += 1
		order.append("activation")


class FakeTowerFlowOwner:
	extends RefCounted

	var active := true
	var order: Array[String] = []

	func is_active() -> bool:
		return active

	# 생산 흐름은 비활성이면 COMBAT 을 돌려준다(화면 공간 탑 패스는 국면 이름으로 게이트된다).
	func get_phase_name() -> String:
		return "NODE_MODAL" if active else "COMBAT"

	func draw_fullscreen_surface(_canvas: CanvasItem, _rect: Rect2, _walker_model: Dictionary = {}) -> void:
		order.append("tower_map")


class DrawHarness:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": VIEW_SIZE})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_external_modal_draws_after_reward_pick()
	await _verify_inactive_external_modal_preserves_normal_order()
	await _verify_mythic_activation_draws_above_reward_pick()
	await _verify_mythic_activation_draws_above_tower_node_modal()
	await _verify_mythic_activation_stays_in_perk_overlay_outside_tower_modals()

	if _failures.is_empty():
		print("battle_scene_victory_modal_draw_order_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_external_modal_draws_after_reward_pick() -> void:
	var result := await _draw_case(true)
	var loot: FakeVictoryLootState = result["loot"]
	var overlay: FakeRuntimePerkOverlayRenderer = result["overlay"]
	var canvas: CanvasItem = result["canvas"]
	_expect(
		result["order"] == ["reward_pick", "external_modal"],
		"active victory external modal must draw after the reward-pick board"
	)
	_expect(overlay.draw_calls == 1, "active victory external modal must draw exactly once per frame")
	_expect(loot.draw_calls == 1, "active reward-pick board must draw exactly once per frame")
	_expect(loot.external_modal_checks == 1, "draw-order gate must evaluate the victory external-modal facade once per frame")
	_expect(
		overlay.last_canvas == canvas and loot.last_canvas == canvas,
		"reward pick and its external modal must use the same canvas"
	)
	_expect(
		overlay.last_view_size.is_equal_approx(VIEW_SIZE)
		and loot.last_view_size.is_equal_approx(VIEW_SIZE),
		"reward pick and its external modal must use the same screen-space view size"
	)
	(result["viewport"] as SubViewport).queue_free()
	await process_frame


func _verify_inactive_external_modal_preserves_normal_order() -> void:
	var result := await _draw_case(false)
	var loot: FakeVictoryLootState = result["loot"]
	var overlay: FakeRuntimePerkOverlayRenderer = result["overlay"]
	_expect(
		result["order"] == ["external_modal", "reward_pick"],
		"inactive victory external-modal gate must preserve the normal HUD-before-reward order"
	)
	_expect(overlay.draw_calls == 1, "normal HUD overlay must still draw exactly once per frame")
	_expect(loot.draw_calls == 1, "normal reward-pick board must still draw exactly once per frame")
	_expect(loot.external_modal_checks == 1, "inactive draw-order gate must use the same single facade check")
	(result["viewport"] as SubViewport).queue_free()
	await process_frame


# 삼재개문 발동 연출(mythic 활성 효과) z-순서 씰(2026-09-22). 퍽 오버레이 패스는 보상 카드·탑
# 지도보다 먼저 그려지므로, 탑 모달이 열려 있는 동안은 드로어의 전용 패스가 모달 위에 한 번만
# 그려야 하고(오버레이에는 mythic 런타임을 넘기지 않음), 탑 모달 밖에서는 종전대로 오버레이가
# 맡아야 한다.
func _verify_mythic_activation_draws_above_reward_pick() -> void:
	var result := await _draw_activation_case(true, false)
	var mythic: FakeMythicItemRuntime = result["mythic"]
	var overlay: FakeRuntimePerkOverlayRenderer = result["overlay"]
	_expect(
		result["order"] == ["external_modal", "reward_pick", "activation"],
		"mythic activation must draw once, after the reward-pick board: %s" % [result["order"]]
	)
	_expect(mythic.draw_calls == 1, "reward-pick frame must draw the activation effect exactly once")
	_expect(
		overlay.last_mythic_item_runtime_id == 0,
		"perk overlay must not receive the mythic runtime while the reward pick owns the activation draw"
	)
	(result["viewport"] as SubViewport).queue_free()
	await process_frame


func _verify_mythic_activation_draws_above_tower_node_modal() -> void:
	var result := await _draw_activation_case(false, true)
	var mythic: FakeMythicItemRuntime = result["mythic"]
	var overlay: FakeRuntimePerkOverlayRenderer = result["overlay"]
	_expect(
		result["order"] == ["external_modal", "tower_map", "activation"],
		"mythic activation must draw once, after the tower node-modal surface: %s" % [result["order"]]
	)
	_expect(mythic.draw_calls == 1, "tower node-modal frame must draw the activation effect exactly once")
	_expect(
		overlay.last_mythic_item_runtime_id == 0,
		"perk overlay must not receive the mythic runtime while a tower node modal owns the activation draw"
	)
	(result["viewport"] as SubViewport).queue_free()
	await process_frame


func _verify_mythic_activation_stays_in_perk_overlay_outside_tower_modals() -> void:
	var result := await _draw_activation_case(false, false)
	var mythic: FakeMythicItemRuntime = result["mythic"]
	var overlay: FakeRuntimePerkOverlayRenderer = result["overlay"]
	_expect(
		result["order"] == ["external_modal"],
		"without a tower modal the drawer must not run the dedicated activation pass: %s" % [result["order"]]
	)
	_expect(mythic.draw_calls == 0, "battle frames must leave the activation draw to the perk overlay")
	_expect(
		overlay.last_mythic_item_runtime_id == mythic.get_instance_id(),
		"perk overlay must still receive the mythic runtime outside tower modals"
	)
	(result["viewport"] as SubViewport).queue_free()
	await process_frame


func _draw_activation_case(reward_pick_active: bool, tower_flow_active: bool) -> Dictionary:
	var order: Array[String] = []
	var loot := FakeVictoryLootState.new()
	loot.reward_pick_active = reward_pick_active
	loot.order = order
	var overlay := FakeRuntimePerkOverlayRenderer.new()
	overlay.order = order
	var mythic := FakeMythicItemRuntime.new()
	mythic.order = order
	var flow := FakeTowerFlowOwner.new()
	flow.active = tower_flow_active
	flow.order = order
	var registry := FakeRegistry.new()
	registry.modules = {
		"runtime_perk_overlay_renderer": overlay,
		"victory_loot_phase_state": loot,
		"mythic_item_runtime": mythic,
		"tower_ascent_flow_owner": flow,
	}
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.drawer = BattleSceneDrawer.new()
	canvas.registry = registry
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	return {
		"canvas": canvas,
		"loot": loot,
		"mythic": mythic,
		"order": order,
		"overlay": overlay,
		"viewport": viewport,
	}


func _draw_case(external_modal_active: bool) -> Dictionary:
	var order: Array[String] = []
	var loot := FakeVictoryLootState.new()
	loot.external_modal_active = external_modal_active
	loot.order = order
	var overlay := FakeRuntimePerkOverlayRenderer.new()
	overlay.order = order
	var registry := FakeRegistry.new()
	registry.modules = {
		"runtime_perk_overlay_renderer": overlay,
		"victory_loot_phase_state": loot,
	}
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.drawer = BattleSceneDrawer.new()
	canvas.registry = registry
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	return {
		"canvas": canvas,
		"loot": loot,
		"order": order,
		"overlay": overlay,
		"viewport": viewport,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
