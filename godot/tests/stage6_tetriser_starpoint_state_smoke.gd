extends SceneTree

const Stage6TetriserStarpointState := preload("res://scripts/stages/stage6/stage6_tetriser_starpoint_state.gd")
const StarpointPayloadFactory := preload("res://scripts/stages/common/starpoint_payload_factory.gd")
const StarpointDropMotionState := preload("res://scripts/stages/common/starpoint_drop_motion_state.gd")
const BlacksmithThorShieldState := preload("res://scripts/characters/blacksmith_thor_shield_state.gd")
const BattleUpdateEffectsCharacterDepsBuilder := preload("res://scripts/core/battle_update_effects_character_deps_builder.gd")

const HOST_PATH := "res://scripts/stages/stage6/stage6_tetriser_state.gd"
const CONTEXT_BUILDER_PATH := "res://scripts/stages/stage6/stage6_tetriser_context_builder.gd"
const EVENT_COORDINATOR_PATH := "res://scripts/stages/stage6/stage6_tetriser_event_coordinator.gd"

var _failures: Array[String] = []


class FakeRuntimePerkState:
	extends RefCounted
	var calls: Array[Dictionary] = []

	func collect_star_points(amount: int, character_type: String, catalog: Object, owner: Object, registry: Object) -> bool:
		calls.append({
			"amount": amount,
			"character_type": character_type,
			"catalog": catalog,
			"owner": owner,
			"registry": registry,
		})
		return true


class FakeOwner:
	extends RefCounted
	var redraws := 0

	func queue_redraw() -> void:
		redraws += 1


class FakeRegistry:
	extends RefCounted
	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


func _init() -> void:
	_verify_shared_rng_payload_and_golden_gate()
	_verify_motion_collection_and_stage_leave()
	_verify_raised_shield_bounces_drop_away()
	_verify_copied_snapshots()
	_verify_host_delegates_starpoint_ownership()
	if _failures.is_empty():
		print("stage6_tetriser_starpoint_state_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_shared_rng_payload_and_golden_gate() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62061
	var expected_rng := RandomNumberGenerator.new()
	expected_rng.seed = 62061
	var state := Stage6TetriserStarpointState.new(rng)
	var spawn_pos := Vector2(240.0, 180.0)
	state.spawn(spawn_pos)
	var expected: Dictionary = StarpointPayloadFactory.build_drop(
		spawn_pos,
		expected_rng,
		false,
		Stage6TetriserStarpointState.DROP_SIZE,
		Stage6TetriserStarpointState.DROP_LIFETIME,
		0.05,
		0.1,
		"stage6_tetriser"
	)
	var snapshot: Array = state.get_snapshot()
	_expect(snapshot.size() == 1 and snapshot[0] == expected, "starpoint owner should consume the shared RNG exactly like the legacy payload path")

	var golden := {
		"golden": true,
		"origin": Vector2(100.0, 200.0),
		"cells": [Vector2(0.0, 0.0), Vector2(1.0, 0.0)],
		"cell_size": 20.0,
	}
	_expect(state.maybe_spawn_for_block(golden), "first golden-block event should spawn a starpoint")
	_expect(bool(golden.get("star_dropped", false)), "golden-block owner should mark the shared block dictionary synchronously")
	_expect(not state.maybe_spawn_for_block(golden), "the star_dropped gate should reject a duplicate spawn")
	_expect(state.get_count() == 2, "golden-block duplicate gate should keep exactly one additional drop")
	var golden_drop: Dictionary = state.get_snapshot()[1]
	_expect(golden_drop.get("pos", Vector2.ZERO) == Vector2(120.0, 210.0), "golden drop should use the exact average cell center")
	_expect(not state.maybe_spawn_for_block({"golden": false}), "ordinary blocks should not spawn starpoints")


func _verify_motion_collection_and_stage_leave() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62062
	var state := Stage6TetriserStarpointState.new(rng)
	state.spawn(Vector2(380.0, 375.0))
	var before: Dictionary = state.get_snapshot()[0]
	state.update(1.0, {
		"current_stage": 6,
		"player_pos": Vector2(0.0, 690.0),
		"player_paddle_size": Vector2(80.0, 40.0),
	}, {})
	var after: Dictionary = state.get_snapshot()[0]
	_expect(after.get("pos", Vector2.ZERO) != before.get("pos", Vector2.ZERO), "active Stage 6 update should advance drop motion")
	_expect(state.get_count() == 1, "non-overlapping drop should remain alive after motion")

	var runtime_state := FakeRuntimePerkState.new()
	var owner := FakeOwner.new()
	var catalog := RefCounted.new()
	var registry := RefCounted.new()
	var drop_pos: Vector2 = after.get("pos", Vector2(380.0, 375.0))
	var overlap_context := {
		"current_stage": 6,
		"selected_character_type": "smasher",
		"player_pos": drop_pos - Vector2(50.0, 50.0),
		"player_paddle_size": Vector2(100.0, 100.0),
		"owner": owner,
		"registry": registry,
	}
	state.update(0.0, overlap_context, {})
	_expect(state.get_count() == 1, "missing runtime reward deps should preserve an overlapping drop")
	state.update(0.0, overlap_context, {
		"runtime_perk_state": runtime_state,
		"runtime_perk_catalog": catalog,
	})
	_expect(state.get_count() == 0, "successful reward collection should remove the overlapping drop")
	_expect(runtime_state.calls.size() == 1, "collection should call the runtime perk state exactly once")
	if runtime_state.calls.size() == 1:
		var call: Dictionary = runtime_state.calls[0]
		_expect(int(call.get("amount", 0)) == 1, "collection should grant exactly one star point")
		_expect(call.get("catalog", null) == catalog, "collection should forward the runtime perk catalog")
		_expect(call.get("owner", null) == owner, "collection should forward the live owner")
		_expect(call.get("registry", null) == registry, "collection should forward the live registry")
	_expect(owner.redraws == 1, "successful collection should request one owner redraw")

	state.spawn(Vector2(380.0, 375.0))
	state.update(0.0, {"current_stage": 5}, {})
	_expect(state.get_count() == 0, "leaving Stage 6 should clear transient starpoint drops")


func _shield_drop_run(state: Object, frames: int, context: Dictionary, deps: Dictionary, shield: Object, plate: Dictionary, track: Dictionary) -> void:
	# One owner update per frame (fps 1.0); the shield ticks alongside when it is folding.
	for frame in range(frames):
		if shield != null:
			shield.update_input(1.0 / 60.0, {"up_just_pressed": false, "action_just_pressed": false, "blacksmith_swing_direction": 0}, 5000 + frame * 16, 75.0, context["player_pos"], {"paddle_width": 155.0, "paddle_height": 50.0}, {})
		state.update(1.0, context, deps)
		var snapshot: Array = state.get_snapshot()
		if snapshot.is_empty():
			continue
		var pos: Vector2 = Vector2(snapshot[0].get("pos", Vector2.ZERO))
		track["rebound"] = minf(float(track.get("rebound", 0.0)), Vector2(snapshot[0].get("vel", Vector2.ZERO)).y)
		if plate.is_empty():
			continue
		# How far under the drawn plate face the 무혼 ever got (positive = sunk into the plate).
		var along: float = pos.x - Vector2(plate["center"]).x
		if absf(along) <= Vector2(plate["half_size"]).x and pos.y < Vector2(plate["center"]).y:
			var face_y: float = Vector2(plate["center"]).y - StarpointDropMotionState.plate_face_at(plate, along).x - 12.0
			track["sink"] = maxf(float(track.get("sink", -999.0)), pos.y - face_y)
			track["touched"] = true


func _verify_raised_shield_bounces_drop_away() -> void:
	# User 2026-10-05 "벼락방패 활성화중에 무혼이 벼락방패 방패 위로 떨어지면 방패에 닿아서 물리적으로 튕겨나가게해줘
	# ( 벼리가 벼락방패를 비활성화하고 무혼을 획득할 수 있도록)". The real shield reaches the owner through
	# 벼리's effects character deps. Raised, a 무혼 falling on her bounces on the drawn plate face and
	# rolls off without being collected; lowered before it lands, it falls onto her and is collected.
	var pos := Vector2(302.5, 700.0)
	var config := {"paddle_width": 155.0, "paddle_height": 50.0, "player_skill_input_locked": false}
	var up := {"up_just_pressed": true, "action_just_pressed": false, "blacksmith_swing_direction": 0}
	var idle := {"up_just_pressed": false, "action_just_pressed": false, "blacksmith_swing_direction": 0}
	var shield := BlacksmithThorShieldState.new()
	shield.update_input(0.0, up, 1000, 75.0, pos, config, {})
	shield.update_input(0.80, idle, 1800, 75.0, pos, config, {})
	_expect(shield.is_guard_ready(), "Fixture: the shield should be raised")
	var registry := FakeRegistry.new()
	registry.instances["blacksmith_thor_shield_state"] = shield
	var deps: Dictionary = BattleUpdateEffectsCharacterDepsBuilder.new().build_deps(registry, "blacksmith")
	_expect(deps.get("blacksmith_thor_shield_state", null) == shield, "Fixture: 벼리's effects deps should carry her shield")
	var runtime_state := FakeRuntimePerkState.new()
	deps["runtime_perk_state"] = runtime_state
	deps["runtime_perk_catalog"] = RefCounted.new()
	var context := {
		"current_stage": 6,
		"selected_character_type": "blacksmith",
		"player_pos": pos,
		"player_paddle_size": Vector2(155.0, 50.0),
		"owner": FakeOwner.new(),
		"registry": registry,
	}
	var plate: Dictionary = shield.get_pickup_plate_box(context)
	var profile: PackedFloat32Array = plate.get("half_thickness_profile", PackedFloat32Array())
	_expect(profile.size() >= 2, "Fixture: the raised plate should carry its drawn lens profile")
	if profile.size() >= 2:
		_expect(profile[0] < 1.0 and profile[profile.size() - 1] < 1.0, "The plate tips should be pointed (lens), got %.1f / %.1f" % [profile[0], profile[profile.size() - 1]])
		_expect(absf(profile[profile.size() / 2] - Vector2(plate.get("half_size", Vector2.ZERO)).y) <= 1.0, "The lens crest should match the ball box's visible half thickness")
	var state := Stage6TetriserStarpointState.new(RandomNumberGenerator.new())
	state.spawn(Vector2(390.0, 420.0))
	(state.get("_drops")[0] as Dictionary)["vel"] = Vector2.ZERO
	_expect(Vector2(state.get_snapshot()[0].get("vel", Vector2.ONE)) == Vector2.ZERO, "Fixture: the 무혼 should start still over 벼리")
	var raised_track := {}
	_shield_drop_run(state, 360, context, deps, null, plate, raised_track)
	_expect(runtime_state.calls.is_empty(), "A 무혼 falling on the raised 벼락방패 must not be collected (calls %d)" % runtime_state.calls.size())
	_expect(bool(raised_track.get("touched", false)), "Fixture: the 무혼 should reach the raised plate")
	_expect(float(raised_track.get("sink", 999.0)) <= 0.6, "A 무혼 must not sink under the drawn plate face, worst %.2f px" % float(raised_track.get("sink", 999.0)))
	_expect(float(raised_track.get("rebound", 0.0)) < -3.0, "A 무혼 hitting the raised plate should bounce up, strongest rebound %.2f" % float(raised_track.get("rebound", 0.0)))
	_expect(state.get_count() == 0, "A 무혼 should roll off the convex plate and fall past 벼리 (count %d)" % state.get_count())
	# Lowered before it lands: the plate folds away and the 무혼 falls onto her.
	var lowered := BlacksmithThorShieldState.new()
	lowered.update_input(0.0, up, 1000, 75.0, pos, config, {})
	lowered.update_input(0.80, idle, 1800, 75.0, pos, config, {})
	lowered.update_input(0.0, up, 2000, 75.0, pos, config, {})
	_expect(bool(lowered.get_snapshot().get("blacksmith_umbrella_retracting", false)), "Fixture: the press should fold the shield")
	var lowered_registry := FakeRegistry.new()
	lowered_registry.instances["blacksmith_thor_shield_state"] = lowered
	var lowered_deps: Dictionary = BattleUpdateEffectsCharacterDepsBuilder.new().build_deps(lowered_registry, "blacksmith")
	var lowered_runtime := FakeRuntimePerkState.new()
	lowered_deps["runtime_perk_state"] = lowered_runtime
	lowered_deps["runtime_perk_catalog"] = RefCounted.new()
	var lowered_state := Stage6TetriserStarpointState.new(RandomNumberGenerator.new())
	lowered_state.spawn(Vector2(390.0, 200.0))
	(lowered_state.get("_drops")[0] as Dictionary)["vel"] = Vector2.ZERO
	_shield_drop_run(lowered_state, 150, context, lowered_deps, lowered, {}, {})
	_expect(not bool(lowered.is_guard_active()), "Fixture: the shield should be down")
	_expect(lowered.get_pickup_plate_box(context).is_empty(), "A lowered shield must not hand its plate to the 무혼")
	_expect(lowered_state.get_count() == 0 and lowered_runtime.calls.size() == 1, "Lowered before it lands, the 무혼 should fall onto 벼리 and be collected (count %d, calls %d)" % [lowered_state.get_count(), lowered_runtime.calls.size()])
	# Control: the same fall with the shield down from the start is collected without bouncing.
	var control_shield := BlacksmithThorShieldState.new()
	_expect(control_shield.get_pickup_plate_box(context).is_empty(), "A shield that was never raised must not hand a plate to the 무혼")
	var control_registry := FakeRegistry.new()
	control_registry.instances["blacksmith_thor_shield_state"] = control_shield
	var control_deps: Dictionary = BattleUpdateEffectsCharacterDepsBuilder.new().build_deps(control_registry, "blacksmith")
	var control_runtime := FakeRuntimePerkState.new()
	control_deps["runtime_perk_state"] = control_runtime
	control_deps["runtime_perk_catalog"] = RefCounted.new()
	var control_state := Stage6TetriserStarpointState.new(RandomNumberGenerator.new())
	control_state.spawn(Vector2(390.0, 420.0))
	(control_state.get("_drops")[0] as Dictionary)["vel"] = Vector2.ZERO
	var control_track := {}
	_shield_drop_run(control_state, 150, context, control_deps, null, {}, control_track)
	_expect(control_state.get_count() == 0 and control_runtime.calls.size() == 1, "Control: with the shield down the 무혼 should be collected")
	_expect(float(control_track.get("rebound", 0.0)) > -0.5, "Control: with the shield down nothing should bounce the 무혼")


func _verify_copied_snapshots() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 62063
	var state := Stage6TetriserStarpointState.new(rng)
	state.spawn(Vector2(300.0, 300.0))
	var draw_list: Array = state.get_draw_list()
	(draw_list[0] as Dictionary)["pos"] = Vector2.ZERO
	_expect((state.get_snapshot()[0] as Dictionary).get("pos", Vector2.ZERO) == Vector2(300.0, 300.0), "draw snapshots should not expose mutable owner state")
	state.clear()
	_expect(not state.has_drops() and state.get_count() == 0, "clear should empty the starpoint lifecycle owner")


func _verify_host_delegates_starpoint_ownership() -> void:
	var source := FileAccess.get_file_as_string(HOST_PATH)
	var context_source := FileAccess.get_file_as_string(CONTEXT_BUILDER_PATH)
	var event_source := FileAccess.get_file_as_string(EVENT_COORDINATOR_PATH)
	_expect(source.contains("const TetriserStarpointState := preload("), "Stage 6 host should preload the starpoint owner")
	_expect(source.contains("var _starpoint_state: Object = null"), "Stage 6 host should keep one starpoint-owner instance")
	_expect(source.contains("_starpoint_state.update(fps_scale, context, deps)"), "Stage 6 host should delegate starpoint motion and collection")
	_expect(source.contains("_event_coordinator = TetriserEventCoordinator.new("), "Stage 6 host should delegate cross-owner combat events")
	_expect(event_source.contains("_starpoint_state.maybe_spawn_for_block(block)"), "Stage 6 event coordinator should delegate the golden one-shot gate")
	_expect(source.contains("_context_builder.build_actor_draw_context("), "Stage 6 host should delegate actor-context assembly")
	_expect(context_source.contains("\"stage6_tetriser_starpoint_drops\": starpoint_state.get_draw_list()"), "Stage 6 context builder should consume the owner snapshot")
	_expect(not source.contains("var _starpoint_drops:"), "Stage 6 host should not restore a starpoint-array mirror")
	_expect(not source.contains("func _update_starpoint_drops("), "Stage 6 host should not restore starpoint lifecycle logic")
	_expect(not source.contains("const StarpointPayloadFactory := preload("), "Stage 6 host should not retain starpoint payload construction")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
