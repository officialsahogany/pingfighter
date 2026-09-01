extends SceneTree

const BattleSceneMatchFlowDriver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const StageBallSpawnIntro := preload("res://scripts/core/stage_ball_spawn_intro.gd")

var _failures: Array[String] = []


class FakeTowerFlowOwner:
	extends RefCounted

	var begin_calls := 0

	func begin_vertical_slice(
		_owner: Object,
		_finish_callback: Callable,
		_context: Dictionary = {}
	) -> bool:
		begin_calls += 1
		return true


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		return modules.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_active_intro_is_retired_by_production_tower_map_boundary()

	if _failures.is_empty():
		print("stage_ball_spawn_intro_map_boundary_lifecycle_smoke: active=1 residual=0 reused=2")
		print("stage_ball_spawn_intro_map_boundary_lifecycle_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_active_intro_is_retired_by_production_tower_map_boundary() -> void:
	var owner := Node2D.new()
	owner.name = "BattleSceneOwnerFixture"
	get_root().add_child(owner)
	var flow_owner := FakeTowerFlowOwner.new()
	var registry := FakeRegistry.new()
	registry.modules["tower_ascent_flow_owner"] = flow_owner

	var intro: Object = StageBallSpawnIntro.new()
	intro.active = true
	intro.overlay_active = true
	intro.serve_handoff_done = false
	intro.elapsed_sec = 0.35
	intro.start_pos = Vector2(380.0, 375.0)
	intro.target_pos = Vector2(380.0, 672.0)
	intro._begin_fx_host(owner)
	intro._begin_pillar_overlay_host(owner, registry)
	intro._sync_fx_host_layout({
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
	})
	intro._sync_fx_host_state({
		"phase": 1,
		"phase_progress": 0.35,
		"visible": true,
		"pos": intro.start_pos,
		"scale": 0.82,
		"alpha": 0.72,
	})
	await process_frame

	var fx_host: Node = intro.fx_host
	var pillar_host: Node = intro.pillar_overlay_host
	_expect(fx_host != null and is_instance_valid(fx_host), "fixture must create the production spawn-intro FX host")
	_expect(pillar_host != null and is_instance_valid(pillar_host), "fixture must create the sibling pillar overlay host")
	if fx_host == null or not is_instance_valid(fx_host):
		owner.free()
		return
	var fx_host_id := fx_host.get_instance_id()
	var pillar_host_id := pillar_host.get_instance_id()
	var warmed_child_ids := _collect_child_instance_ids(fx_host)
	var phase1_quad: CanvasItem = fx_host.get("_phase1_vortex_quad")
	_expect(intro.is_overlay_active(), "fixture must enter the production controller's active overlay state")
	_expect(bool(fx_host.get_debug_status().get("active", false)), "fixture must sync the production FX host visible")
	_expect(phase1_quad != null and phase1_quad.is_visible_in_tree(), "fixture must expose a visible intro quad before Tower map entry")
	_expect(_count_visible_canvas_items(fx_host) > 0, "fixture must start with visible detached FX descendants")
	_expect((pillar_host as CanvasItem).is_visible_in_tree(), "fixture must start with the sibling pillar overlay visible")

	var started := BattleSceneMatchFlowDriver.new()._try_start_tower_ascent_vertical_slice(
		registry,
		Callable(),
		owner
	)

	_expect(started, "the production clear-to-map path must accept the Tower fixture")
	_expect(flow_owner.begin_calls == 1, "the production path must enter the Tower flow exactly once")
	_expect(not intro.active and not intro.overlay_active, "map entry must reset spawn-intro controller state")
	_expect(not bool(fx_host.get_debug_status().get("active", true)), "map entry must retire the production FX host")
	_expect(not fx_host.visible, "map entry must hide the detached spawn-intro host")
	_expect(_count_visible_canvas_items(fx_host) == 0, "map entry must leave zero visible intro quads or child FX")
	_expect(not (pillar_host as CanvasItem).visible, "map entry must hide the sibling pillar overlay host")
	_expect(not bool(pillar_host.get("active")), "map entry must reset the sibling pillar overlay controller state")
	_expect(not fx_host.is_queued_for_deletion(), "tear_down(false) must retain the warmed spawn-intro host")
	_expect(not pillar_host.is_queued_for_deletion(), "tear_down(false) must retain the warmed pillar overlay host")

	intro.active = true
	intro.overlay_active = true
	intro._reset_state()
	intro._begin_fx_host(owner)
	intro._begin_pillar_overlay_host(owner, registry)
	_expect(intro.fx_host.get_instance_id() == fx_host_id, "next intro must reuse the retained FX host")
	_expect(intro.pillar_overlay_host.get_instance_id() == pillar_host_id, "next intro must reuse the retained pillar host")
	_expect(_collect_child_instance_ids(intro.fx_host) == warmed_child_ids, "next intro must preserve the warmed FX child-node set")

	intro.tear_down(true)
	owner.free()


func _collect_child_instance_ids(root: Node) -> Array[int]:
	var ids: Array[int] = []
	if root == null:
		return ids
	_collect_child_instance_ids_recursive(root, ids)
	return ids


func _collect_child_instance_ids_recursive(root: Node, ids: Array[int]) -> void:
	for child: Node in root.get_children():
		ids.append(child.get_instance_id())
		_collect_child_instance_ids_recursive(child, ids)


func _count_visible_canvas_items(root: Node) -> int:
	var count := 0
	for child: Node in root.get_children():
		if child is CanvasItem and (child as CanvasItem).is_visible_in_tree():
			count += 1
		count += _count_visible_canvas_items(child)
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
