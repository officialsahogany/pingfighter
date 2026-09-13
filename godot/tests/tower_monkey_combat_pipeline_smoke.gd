extends SceneTree

const State := preload("res://scripts/tower_ascent/tower_monkey_combat_state.gd")
const SanjeokState := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const EventIdentity := preload("res://scripts/tower_ascent/tower_event_combat_identity.gd")
const StageDeps := preload("res://scripts/core/battle_update_stage_runtime_deps_builder.gd")
const AiBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Ambient := preload("res://scripts/stages/stage2/stage2_monkey_banana_event.gd")
const EffectsBuilder := preload("res://scripts/core/battle_update_effects_deps_builder.gd")
const OwnerContext := preload("res://scripts/core/battle_update_effects_owner_context_builder.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Applier := preload("res://scripts/core/battle_scene_effects_update_result_applier.gd")
const BallBuilder := preload("res://scripts/ball/ball_dependency_context.gd")
const DrawBuilder := preload("res://scripts/core/battle_draw_scene_context.gd")
const Physics := preload("res://scripts/ball/ball_physics.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const MotionEvents := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Bounce := preload("res://scripts/ball/paddle_bounce_controller.gd")
const BounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const Cleanup := preload("res://scripts/ball/ball_round_actor_cleanup.gd")
const MatchReset := preload("res://scripts/core/match_reset_controller.gd")

class Owner:
	extends RefCounted
	var values := {"current_stage": 2, "stage1_boss_variant": "dalji", "stage_boss_variant": "cheongringwi",
		"ball_active": true, "ball_pos": Vector2(380, 160), "ball_vel": Vector2(12, -16),
		"ball_impact_boost": 1.2, "ball_boost_decay_rate": 0.975, "ball_min_boost": 0.74,
		"boss_pos": Vector2(330, 25), "boss_paddle_width": 100.0, "boss_hitbox_height": 40.0,
		"player_pos": Vector2(280, 690), "player_paddle_width": 155.0, "player_paddle_height": 50.0,
		"drive_text_timer_frames": 0.0, "special_gauge": 0.0, "ball_size": 28.6,
		"selected_character_type": "smasher", "max_ball_speed": 26.0, "impact_boost_max_ball_speed": 26.0}
	func _get(key: StringName) -> Variant: return values.get(str(key))
	func _set(key: StringName, value: Variant) -> bool:
		values[str(key)] = value
		return true

class Flow:
	extends RefCounted
	var id := "monkey_forest"
	func get_event_combat_encounter() -> Dictionary: return {"encounter_id": id}

class Round:
	extends RefCounted
	var waiting := false
	func is_waiting_for_serve() -> bool: return waiting

class ActiveItems:
	extends RefCounted
	var context := {}
	func get_boss_ai_context() -> Dictionary: return context.duplicate()

class Status:
	extends RefCounted
	var stunned := false
	var updates := 0
	func update(_step: float, _context: Dictionary, _deps: Dictionary) -> void: updates += 1
	func get_boss_ai_context() -> Dictionary: return {"status_boss_stun_active": stunned}

class Score:
	extends RefCounted
	var finished := false
	func get_snapshot() -> Dictionary: return {"match_finished": finished}

class Legacy:
	extends RefCounted
	var updates := 0
	func update(_delta: float, _context: Dictionary, _deps: Dictionary) -> Dictionary:
		updates += 1
		return {}
	func reset_round() -> void: pass
	func get_ai_context() -> Dictionary: return {"legacy_ai": true}
	func get_boss_ai_context(_background: Object = null) -> Dictionary: return {"legacy_ai": true}

class Registry:
	extends RefCounted
	var flow := Flow.new()
	var monkey := State.new()
	var sanjeok := SanjeokState.new()
	var ambient := Ambient.new()
	var active := ActiveItems.new()
	var status := Status.new()
	var score := Score.new()
	var round_state := Round.new()
	var legacy := Legacy.new()
	var physics := Physics.new()
	var bounce_state := BounceState.new()
	var requested: Array[String] = []
	func get_instance(key: String) -> Object:
		requested.append(key)
		return get_cached_instance(key)
	func get_cached_instance(key: String) -> Object:
		return {"tower_ascent_flow_owner": flow, "tower_monkey_combat_state": monkey,
			"tower_sanjeok_combat_state": sanjeok,
			"stage1_pododaejang_patrol_guards_skill_state": legacy,
			"stage1_pododaejang_arrest_rope_skill_state": legacy,
			"stage1_pododaejang_boss_skill_cooldown_state": legacy,
			"stage2_monkey_banana_event": ambient, "stage2_boss_skill_state": legacy,
			"active_item_runtime": active, "status_effect_state": status, "match_score_state": score,
			"round_flow_state": round_state, "ball_physics": physics, "paddle_bounce_state": bounce_state}.get(key)

class Barrier:
	extends RefCounted
	var event := "none"
	func step(position: Vector2, _displacement: Vector2, _velocity: Vector2, _context: Dictionary) -> Dictionary:
		return {"event": event, "ball_pos": position}

var failures: Array[String] = []
var assertions := 0
var effects := Effects.new()
var builder := EffectsBuilder.new()
var applier := Applier.new()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_shared_routes()
	var registry := Registry.new()
	var owner := Owner.new()
	var selection := {"current_stage": 2, "selected_character_type": "smasher", "stage1_boss_variant": "dalji"}
	var ball_builder := BallBuilder.new()
	var ball_deps := ball_builder.build_update_deps(registry, selection)
	var round_deps := ball_builder.build_round_deps(registry, selection)
	for route: Dictionary in [ball_deps, round_deps, builder.build_deps(registry, 2, "smasher", "dalji"),
		DrawBuilder.new().build_scene_deps(registry, null, null, selection)]:
		_expect(route.get("tower_monkey_combat_state") == registry.monkey, "production dependency selects monkey state")
		_expect(not route.has("stage2_boss_skill_state"), "legacy skill coordinator disconnected")
	_step(18.0, owner, registry)
	_expect(registry.monkey.banana_preparing and registry.monkey.banana_field.bananas.is_empty(), "effects pipeline arms 0.45 second windup")
	_step(26.0 / 60.0, owner, registry)
	var before_release_frame := int(registry.monkey.get_draw_context().get("boss_hit_frame", -1))
	var before_release_count := registry.monkey.banana_field.bananas.size()
	_expect(registry.monkey.get_draw_context().get("boss_hit_frame") == 10 and registry.monkey.banana_field.bananas.is_empty(), "production frame 10 holds banana without spawning")
	_step(1.0 / 60.0, owner, registry)
	_expect(registry.monkey.banana_field.bananas.size() == 1, "effects pipeline releases one banana")
	_expect(registry.monkey.get_draw_context().get("boss_hit_frame") == 11, "production release coincides with first empty-hand frame 11")
	print("tower_monkey_release_pipeline: before_frame=%d before_projectiles=%d release_frame=%d release_projectiles=%d frame_index=zero_based windup=0.45 production_effects=1" % [before_release_frame, before_release_count, int(registry.monkey.get_draw_context().get("boss_hit_frame", -1)), registry.monkey.banana_field.bananas.size()])
	_step(1.0, owner, registry)
	var player_before: Vector2 = owner.get("player_pos")
	_step(0.01, owner, registry)
	_expect((owner.get("player_pos") as Vector2).x < player_before.x, "banana movement reaches live owner through effects applier")
	_expect(is_equal_approx(registry.monkey.banana_field.player_slip_duration, 0.45), "owner movement uses Lv.1 slip duration")
	_expect(registry.ambient.bananas.is_empty() and registry.ambient.active_monkeys.is_empty(), "ambient event stays suppressed through production effects")
	_expect(registry.legacy.updates == 0, "no disguised legacy skill update")

	_arm_roar(owner, registry)
	_step(0.0, owner, registry)
	_expect(is_equal_approx((owner.get("ball_vel") as Vector2).length(), 62.4), "effects applier commits effective incoming 24 times 2.6")
	for key in ["ball_impact_boost", "ball_boost_decay_rate", "ball_min_boost"]:
		_expect(is_equal_approx(float(owner.get(key)), 1.0), "roar normalizes live owner " + key)
	var flight := owner.values.duplicate()
	Motion.new().apply_impact_decay(flight, 60.0, ball_deps)
	Motion.new().apply_ball_speed_limits(flight, ball_deps)
	_expect(is_equal_approx((flight["ball_vel"] as Vector2).length() * float(flight["ball_impact_boost"]), 62.4), "production decay and cap retain reflected effective speed")
	flight["ball_pos"] = Vector2(357.5, 680.0)
	flight["player_y"] = 690.0
	var guard := Bounce.new().bounce(280.0, 155.0, true, flight, {"tower_monkey_combat_state": registry.monkey,
		"ball_physics": registry.physics, "paddle_bounce_state": registry.bounce_state})
	_expect(is_equal_approx((guard.get("ball_vel", Vector2.ZERO) as Vector2).length(), 24.0), "production player bounce restores original effective speed")
	_expect(registry.monkey.get_ball_speed_cap() == 0.0, "player bounce consumes one-use cap")

	_arm_roar(owner, registry)
	_step(0.0, owner, registry)
	var barrier := Barrier.new()
	var scene := {"ball_pos": Vector2(380, 620), "ball_vel": Vector2(0, 62.4), "ball_impact_boost": 1.0}
	var barrier_deps := {"motion_stepper": barrier, "tower_monkey_combat_state": registry.monkey}
	MotionEvents.new().step_motion(scene, 1.0, selection, barrier_deps, {})
	_expect(registry.monkey.get_ball_speed_cap() > 0.0, "noncollision flight retains cap")
	barrier.event = "holy_barrier"
	MotionEvents.new().step_motion(scene, 1.0, selection, barrier_deps, {})
	_expect(scene["ball_vel"] == Vector2(0, -24) and registry.monkey.get_ball_speed_cap() == 0.0, "production defensive return dispatch restores once")

	_arm_roar(owner, registry)
	registry.active.context = {"active_item_boss_stun_active": true}
	_step(0.0, owner, registry)
	_expect(registry.monkey.get_ball_speed_cap() == 0.0, "active-item stun reaches skill owner through production effects")
	registry.active.context = {"active_item_boss_skill_cooldown_paused": false}
	owner.set("lingpet_star_coil_freeze_boss_skill_cd", true)
	_step(0.0, owner, registry)
	_expect(registry.monkey.get_ball_speed_cap() == 0.0 and registry.monkey.cooldown_paused, "active-item false cannot erase the shared Star Coil pause")
	owner.set("lingpet_star_coil_freeze_boss_skill_cd", false)
	registry.active.context.clear()
	registry.status.stunned = true
	var updates_before := registry.status.updates
	_step(0.0, owner, registry)
	_expect(registry.monkey.get_ball_speed_cap() == 0.0, "shared status stun reaches skill owner")
	_expect(registry.status.updates == updates_before + 1, "status owner updates exactly once")
	registry.status.stunned = false
	_step(0.0, owner, registry)
	_expect(registry.monkey.get_ball_speed_cap() > 0.0, "clearing stun restores skill eligibility")
	registry.score.finished = true
	_step(0.0, owner, registry)
	_expect(not registry.monkey.has_visible_effects() and registry.monkey.get_ball_speed_cap() == 0.0, "score completion clears skill field through effects pipeline")
	registry.score.finished = false
	_arm_roar(owner, registry)
	registry.round_state.waiting = true
	_step(0.0, owner, registry)
	_expect(registry.monkey.get_ball_speed_cap() == 0.0, "serve wait prevents a stale active-ball cast")
	registry.round_state.waiting = false
	_step(0.0, owner, registry)
	registry.monkey.banana_field.spawn_enemy_banana(Vector2(380, 45), Vector2(350, 710))
	Cleanup.new().reset_actor_round_state({"tower_monkey_combat_state": round_deps.get("tower_monkey_combat_state")})
	_expect(not registry.monkey.has_visible_effects() and registry.monkey.get_ball_speed_cap() == 0.0, "production round cleanup clears bananas and roar")

	registry.flow.id = ""
	var ordinary := builder.build_deps(registry, 2, "smasher", "dalji")
	_expect(ordinary.get("stage2_boss_skill_state") == registry.legacy and not ordinary.has("tower_monkey_combat_state"), "same-stage effects cache reverses to ordinary Stage 2")
	_effects_step(0.0, owner, registry, ordinary)
	_expect(registry.legacy.updates == 1, "ordinary Stage 2 coordinator resumes on reverse leg")
	_expect(not ball_builder.build_update_deps(registry, selection).has("tower_monkey_combat_state"), "same-stage ball cache reverses")
	_verify_shared_match_reset(owner, registry)
	if failures.is_empty():
		print("tower_monkey_combat_pipeline_smoke: ok assertions=%d banana_owner=1 roar_owner=1 impact_decay=1 defense_restore=1 blocked=3 cleanup=3 reverse=2 shared_routes=6 match_reset_owners=2" % assertions)
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)


func _verify_shared_routes() -> void:
	var registry := Registry.new()
	var ball := BallBuilder.new()
	var draw := DrawBuilder.new()
	var sync_effects := EffectsBuilder.new()
	var incremental := EffectsBuilder.new()
	var ai := AiBuilder.new()
	for spec: Dictionary in [
		{"stage": 1, "id": "", "key": "stage1_pododaejang_boss_skill_cooldown_state"},
		{"stage": 1, "id": "sanjeok", "key": "tower_sanjeok_combat_state"},
		{"stage": 1, "id": "", "key": "stage1_pododaejang_boss_skill_cooldown_state"},
		{"stage": 2, "id": "", "key": "stage2_boss_skill_state"},
		{"stage": 2, "id": "monkey_forest", "key": "tower_monkey_combat_state"},
		{"stage": 2, "id": "", "key": "stage2_boss_skill_state"},
	]:
		registry.flow.id = spec.id
		var selection := {"current_stage": spec.stage, "selected_character_type": "smasher", "stage1_boss_variant": "podo"}
		var ready := false
		for step in range(6):
			if incremental.build_deps_step(registry, spec.stage, "smasher", "podo"):
				ready = true
				break
		_expect(ready, "incremental dependency prewarm completes for " + str(spec))
		for route: Dictionary in [ball.build_update_deps(registry, selection), ball.build_round_deps(registry, selection),
			draw.build_scene_deps(registry, null, null, selection), sync_effects.build_deps(registry, spec.stage, "smasher", "podo"),
			incremental.build_deps(registry, spec.stage, "smasher", "podo"), StageDeps.new().build_deps(registry, spec.stage, false, "podo")]:
			_expect(route.get(spec.key) == registry.get_cached_instance(spec.key), "selected shared owner " + str(spec))
			for event_key: String in ["tower_sanjeok_combat_state", "tower_monkey_combat_state"]:
				_expect(route.has(event_key) == (event_key == spec.key), "exclusive event dependency " + event_key + " " + str(spec))
		for route: Dictionary in [ball.build_update_deps(registry), ball.build_round_deps(registry), draw.build_scene_deps(registry, null, null)]:
			_expect(route.get(spec.key) == registry.get_cached_instance(spec.key), "context-less legacy entry point " + str(spec))
			if spec.id != "":
				var removed_key := "stage1_pododaejang_boss_skill_cooldown_state" if spec.stage == 1 else "stage2_boss_skill_state"
				_expect(not route.has(removed_key), "legacy owner disconnected at shared entry point " + str(spec))
		var ai_context := selection.duplicate()
		ai.call("_merge_stage_context", ai_context, registry, spec.stage)
		_expect(bool(ai_context.get("legacy_ai", false)) == (spec.id == ""), "AI legacy suppression reverses " + str(spec))
		_expect(selection.stage1_boss_variant == "podo" and selection.current_stage == spec.stage, "saved stage and variant unchanged")
	registry.requested.clear()
	var cleanup := StageDeps.new().build_deps(registry, 1, true, "podo")
	_expect(cleanup.get("tower_sanjeok_combat_state") == registry.sanjeok and cleanup.get("tower_monkey_combat_state") == registry.monkey, "all-stage cleanup retains both cached event owners")
	_expect(not registry.requested.has("tower_sanjeok_combat_state") and not registry.requested.has("tower_monkey_combat_state"), "all-stage cleanup never creates event states")
	registry.flow = null
	registry.requested.clear()
	_expect(EventIdentity.skill_variant(registry, 1, "podo") == "podo" and EventIdentity.skill_variant(registry, 2, "cheongringwi") == "cheongringwi", "absent Tower flow preserves ordinary identities")
	_expect(registry.requested.is_empty(), "identity lookup never creates Tower flow")
	print("tower_event_combat_routes: transitions=6 selective_builders=6 legacy_builders=3 ai_reverse=6 cleanup_cached=2 flow_created=0")


# 공용 매치 리셋(재시작·층 전환·부활 재시작)이 두 이벤트 전투 상태의 reset() 까지
# 전달되는지 검사한다. 라운드 정리(reset_round)와는 다른 함수라 별도 계약이다:
# 쿨다운 3개가 설정 최대치로 재장전되고 임시 상태가 비워져야 한다. 키 목록은
# match_reset_controller.reset_stage_state 가 덕타입으로 읽으므로 누락은 조용히 지나간다.
func _verify_shared_match_reset(owner: Owner, registry: Registry) -> void:
	var monkey := registry.monkey
	var sanjeok := registry.sanjeok
	registry.flow.id = "monkey_forest"
	_arm_roar(owner, registry)
	_step(0.0, owner, registry)
	monkey.roar_cooldown_remaining_frames = 12.0
	monkey.banana_cooldown_remaining_frames = 0.0
	monkey.banana_preparing = true
	monkey.banana_windup_remaining_frames = 5.0
	monkey.banana_field.spawn_enemy_banana(Vector2(380, 45), Vector2(350, 710))
	_expect(monkey.get_ball_speed_cap() > 0.0 and monkey.roar_vfx_remaining_frames > 0.0, "match reset arm: live roar cap and vfx")
	_expect(monkey.banana_field.bananas.size() == 1 and monkey.banana_preparing, "match reset arm: banana in flight and windup")
	_expect(monkey.roar_cooldown_remaining_frames < State.ROAR_COOLDOWN_FRAMES and monkey.banana_cooldown_remaining_frames < State.BANANA_COOLDOWN_FRAMES, "match reset arm: both monkey cooldowns below max")
	sanjeok.cooldown_remaining_frames = 0.0
	sanjeok.preparing = true
	sanjeok.prepare_frame = 3
	sanjeok.recovery_remaining_frames = 4.0
	sanjeok.restore_speed = 24.0
	sanjeok.boosted_speed = 36.0
	sanjeok.flash_frames = 6.0
	sanjeok.cooldown_paused = true
	_expect(sanjeok.preparing and sanjeok.get_ball_speed_cap() > 0.0 and sanjeok.cooldown_remaining_frames < SanjeokState.COOLDOWN_FRAMES, "match reset arm: sanjeok prepare, cap and cooldown below max")

	MatchReset.new().reset_stage_state({"tower_monkey_combat_state": monkey, "tower_sanjeok_combat_state": sanjeok})

	_expect(is_equal_approx(monkey.banana_cooldown_remaining_frames, State.BANANA_COOLDOWN_FRAMES), "shared match reset re-arms monkey banana cooldown to max")
	_expect(is_equal_approx(monkey.roar_cooldown_remaining_frames, State.ROAR_COOLDOWN_FRAMES), "shared match reset re-arms monkey roar cooldown to max")
	_expect(monkey.banana_field.bananas.is_empty() and not monkey.banana_preparing and monkey.banana_windup_remaining_frames == 0.0, "shared match reset clears banana flight and windup")
	_expect(monkey.get_ball_speed_cap() == 0.0 and not monkey.has_visible_effects(), "shared match reset clears roar cap and vfx")
	_expect(is_equal_approx(sanjeok.cooldown_remaining_frames, SanjeokState.COOLDOWN_FRAMES), "shared match reset re-arms sanjeok cooldown to max")
	_expect(not sanjeok.preparing and sanjeok.prepare_frame == 0 and sanjeok.recovery_remaining_frames == 0.0, "shared match reset clears sanjeok prepare and recovery")
	_expect(sanjeok.get_ball_speed_cap() == 0.0 and sanjeok.flash_frames == 0.0 and not sanjeok.cooldown_paused, "shared match reset clears sanjeok cap, flash and pause")
	print("tower_event_combat_match_reset: owners=2 cooldowns=3 reset_route=reset_stage_state")


func _arm_roar(owner: Owner, registry: Registry) -> void:
	registry.monkey.reset()
	registry.monkey.roar_cooldown_remaining_frames = 0.0
	owner.set("ball_pos", Vector2(380, 160))
	owner.set("ball_vel", Vector2(12, -16))
	owner.set("ball_impact_boost", 1.2)
	owner.set("ball_boost_decay_rate", 0.975)
	owner.set("ball_min_boost", 0.74)


func _step(delta: float, owner: Owner, registry: Registry) -> Dictionary:
	return _effects_step(delta, owner, registry, builder.build_deps(registry, 2, "smasher", "dalji"))


func _effects_step(delta: float, owner: Owner, registry: Registry, deps: Dictionary) -> Dictionary:
	var context := OwnerContext.new().build_context(owner, registry, "smasher", {"active": false})
	var result := effects.update(delta, context, deps)
	if OS.get_environment("MF_MONKEY_PIPELINE_REVERSE") == "applier":
		result.erase("ball_boost_decay_rate")
		result.erase("ball_min_boost")
	applier.apply_effects_result(owner, result)
	return result


func _expect(ok: bool, message: String) -> void:
	assertions += 1
	if not ok: failures.append(message)
