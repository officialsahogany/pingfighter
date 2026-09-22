extends SceneTree

const State := preload("res://scripts/stages/stage5/stage5_boss_state.gd")
const Mukhyeon := preload("res://scripts/stages/stage5/stage5_mukhyeon_state.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Stepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const PostHit := preload("res://scripts/ball/paddle_bounce_boss_post_hit_handler.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
var failures: Array[String] = []
var checks := 0

class KickGuard:
	extends RefCounted
	func consume_kick_guard_speed_reduction(velocity: Vector2, _context: Dictionary, _deps: Dictionary) -> Dictionary:
		return {"ball_vel": velocity * 0.5}

class ParryRuntime:
	extends RefCounted
	var ids: Array[String] = []
	func try_parry_perk_fusion_boss_skill(id: String, _label: String, _pos: Vector2) -> Dictionary:
		ids.append(id)
		return {"parried": true}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_portals()
	_test_shards()
	_test_contact_and_boundaries()
	if failures.is_empty():
		print("stage5_mukhyeon_combat_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		print("stage5_mukhyeon_combat_smoke: FAIL count=%d" % failures.size())
		quit(1)

func _context() -> Dictionary:
	return {"current_stage": 5, "stage_boss_variant": "mukhyeon", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 420.0), "ball_vel": Vector2(0.0, -10.0), "ball_size": 16.0, "width": 760.0, "height": 750.0, "player_pos": Vector2(302.5, 690.0), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}

func _advance(state: RefCounted, seconds: float, context: Dictionary, deps: Dictionary) -> void:
	for index in range(int(ceil(seconds / 0.05))):
		state.update(minf(0.05, seconds - float(index) * 0.05), context, deps)

func _test_portals() -> void:
	var state := State.new()
	var context := _context()
	var deps := {"stage5_hongryun_state": state, "motion_stepper": Stepper.new()}
	state.update(0.0, context, deps)
	var other_clock: float = state.danhong.mark_cooldown
	state.mukhyeon.portal_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.mukhyeon.portal_warning == 1.0, "full one-second portal warning")
	_check(state.query_mukhyeon_collision(Vector2(190, 500), Vector2(190, 100), Vector2(0, -600), 16).is_empty(), "warning cannot warp")
	_advance(state, 1.05, context, deps)
	_check(state.mukhyeon.portal_remaining > 4.8, "warning opens paired portals")
	_check(state.query_mukhyeon_collision(Vector2(190, 100), Vector2(190, 500), Vector2(0, 600), 16).is_empty(), "descending ball cannot warp")
	_check(state.query_mukhyeon_collision(Vector2(225, 500), Vector2(225, 100), Vector2(0, -600), 16).is_empty(), "ball outside visible mirror glass does not warp")
	var hit := state.query_mukhyeon_collision(Vector2(190, 500), Vector2(190, 100), Vector2(0, -600), 16)
	_check(not hit.is_empty() and state.mukhyeon.portal_uses == 0, "swept portal query is pure")
	# 사용자 2026-09-22: 반대 거울 위로 상승 방향 그대로 내보내면 묵현이 제 초식에
	# 실점한다. 출구는 반대 거울 아래, 속도는 크기 유지·아래(플레이어) 방향, 횡속도 보존.
	var mirror_bottom: float = Mukhyeon.PORTAL_Y + Mukhyeon.PORTAL_HALF.y
	var slanted := state.query_mukhyeon_collision(Vector2(190, 500), Vector2(250, 100), Vector2(90, -600), 16)
	_check(not slanted.is_empty() and (slanted.get("ball_vel", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(90, 600)) and (slanted.get("ball_pos", Vector2.ZERO) as Vector2).y - 8.0 > mirror_bottom, "slanted entry keeps lateral speed and flips only the climb into a descent (%s @ %s)" % [str(slanted.get("ball_vel", null)), str(slanted.get("ball_pos", null))])
	var processor := Processor.new()
	var scene := {"ball_pos": Vector2(190, 500), "ball_vel": Vector2(0, -600)}
	processor.step_motion(scene, 1.0, context, deps, {})
	_check(state.mukhyeon.portal_uses == 1 and state.mukhyeon.portal_remaining == 0.0, "production ball pipeline consumes pair once")
	_check(is_equal_approx((scene["ball_pos"] as Vector2).x, 570.0), "production warp reaches opposite mirror")
	_check((scene["ball_pos"] as Vector2).y - 8.0 > mirror_bottom, "production warp exits below the opposite mirror glass (y=%.1f)" % (scene["ball_pos"] as Vector2).y)
	_check((scene["ball_vel"] as Vector2).is_equal_approx(Vector2(0, 600)), "portal keeps speed and shoots the ball down toward the player (%s)" % str(scene["ball_vel"]))
	_check(not state.commit_mukhyeon_collision(hit), "pair cannot commit twice")
	# 자기 실점 반증: 워프 뒤 생산 스텝을 이어 돌리면 공은 보스 골라인(y<0)으로
	# 되돌아가지 않고 플레이어 쪽 바닥에 닿아 보스 득점(outcome == boss)으로 끝난다.
	var lowest_y: float = (scene["ball_pos"] as Vector2).y
	var outcome := ""
	for _frame in range(12):
		outcome = processor.step_motion(scene, 1.0, context, deps, {})
		lowest_y = minf(lowest_y, (scene["ball_pos"] as Vector2).y)
		if not outcome.is_empty():
			break
	_check(outcome == "boss" and lowest_y > mirror_bottom, "warped ball never climbs back toward Mukhyeon and ends at the player goal line (outcome=%s lowest_y=%.1f)" % [outcome, lowest_y])
	_check(state.danhong.mark_cooldown == other_clock and state.dragon_orb_count == 0, "other stage-5 owners stay idle")
	state.mukhyeon.portal_remaining = 0.1
	state.update(0.1, context, deps)
	_check(state.query_mukhyeon_collision(Vector2(190, 500), Vector2(190, 100), Vector2(0, -600), 16).is_empty(), "expired portal has no collision")

func _test_shards() -> void:
	var state := State.new()
	var context := _context()
	var status := Status.new()
	var deps := {"stage5_hongryun_state": state, "motion_stepper": Stepper.new(), "status_effect_state": status}
	state.update(0.0, context, deps)
	state.mukhyeon.shard_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.mukhyeon.shard_warning == 0.9 and state.mukhyeon.shards.is_empty(), "shards telegraph before collision")
	_advance(state, 0.95, context, deps)
	_check(state.mukhyeon.shards.size() == 3, "three fixed lanes spawn")
	var hit := state.query_mukhyeon_collision(Vector2(380, 400), Vector2(380, 100), Vector2(0, -500), 16)
	var scene := {"ball_pos": Vector2(380, 400), "ball_vel": Vector2(0, -500)}
	Processor.new().step_motion(scene, 1.0, context, deps, {})
	_check(state.mukhyeon.shards_blocked == 1 and state.mukhyeon.shards.size() == 2, "real ball pipeline cuts a shard")
	_check((scene["ball_vel"] as Vector2).is_equal_approx(Vector2(0, -500)), "cutting preserves velocity")
	_check(not state.commit_mukhyeon_collision(hit), "shard cannot commit twice")
	state.reset_round()
	state.mukhyeon.shards.append({"id": 9, "cycle": state.mukhyeon.cycle, "prev": Vector2(380, 660), "pos": Vector2(380, 660), "player_pending": false})
	state.update(0.1, context, deps)
	_check(bool(state.mukhyeon.shards[0]["player_pending"]) and not status.has_status("player", "stun"), "player contact waits for ball phase")
	scene = {"ball_pos": Vector2(380, 620), "ball_vel": Vector2(0, 50)}
	Processor.new().step_motion(scene, 1.0, context, deps, {})
	_check(state.mukhyeon.shards.is_empty() and not status.has_status("player", "stun"), "same-frame ball interception wins")
	state.mukhyeon.shards.append({"id": 10, "cycle": state.mukhyeon.cycle, "prev": Vector2(380, 660), "pos": Vector2(380, 660), "player_pending": false})
	state.update(0.1, context, deps)
	scene = {"ball_pos": Vector2(100, 400), "ball_vel": Vector2(0, -5)}
	Processor.new().step_motion(scene, 1.0, context, deps, {})
	_check(status.has_status("player", "stun"), "unblocked shard applies real player stun")
	state.reset_round()
	_check(not status.has_status("player", "stun"), "reset clears only owned shard stun")
	state.update(0.0, context, deps)
	context["active_item_boss_skill_immune"] = true
	state.mukhyeon.shards.append({"id": 11, "cycle": state.mukhyeon.cycle, "prev": Vector2(380, 690), "pos": Vector2(380, 690), "player_pending": true})
	Processor.new().step_motion(scene, 1.0, context, deps, {})
	_check(not status.has_status("player", "stun") and state.mukhyeon.shards.is_empty(), "immune player consumes shard without stun")

func _test_contact_and_boundaries() -> void:
	var state := State.new()
	var context := _context()
	var status := Status.new()
	var deps := {"stage5_hongryun_state": state, "status_effect_state": status}
	state.update(0.0, context, deps)
	_check(_post_hit(context, deps).is_equal_approx(Vector2(0, 10)), "charge starts unavailable")
	state.mukhyeon.charge_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(state.mukhyeon.charge_flash == 0.0, "readiness does not auto-consume contact skill")
	_check(_post_hit(context, deps).is_equal_approx(Vector2(0, 11.8)), "actual post-hit owner applies charged return")
	_check(_post_hit(context, deps).is_equal_approx(Vector2(0, 10)), "charge affects one contact only")
	state.mukhyeon.charge_cooldown = 0.0
	deps["viper_skill_runtime"] = KickGuard.new()
	_check(_post_hit(context, deps).is_equal_approx(Vector2(0, 5.9)), "charge composes with final kick-guard reduction")
	deps.erase("viper_skill_runtime")
	for key in state.mukhyeon.FREEZE_KEYS:
		state.mukhyeon.portal_remaining = 4.0
		state.mukhyeon.charge_cooldown = 0.0
		context[key] = true
		state.update(0.1, context, deps)
		_check(state.mukhyeon.portal_remaining == 4.0 and _post_hit(context, deps).is_equal_approx(Vector2(0, 10)), "freeze preserves phase and blocks contact: " + key)
		_check(state.query_mukhyeon_collision(Vector2(190, 500), Vector2(190, 100), Vector2(0, -600), 16).is_empty(), "freeze disables collision: " + key)
		context.erase(key)
	context["active_item_boss_skill_cooldown_paused"] = true
	state.mukhyeon.portal_cooldown = 2.0
	state.update(0.1, context, deps)
	_check(state.mukhyeon.portal_cooldown == 2.0 and _post_hit(context, deps).is_equal_approx(Vector2(0, 10)), "cooldown pause blocks ready contact and ticking")
	context.erase("active_item_boss_skill_cooldown_paused")
	status.apply_status("boss", "stun", 60.0, {}, "fixture")
	state.update(0.0, context, deps)
	_check(state.mukhyeon.portal_remaining == 0.0 and not state.mukhyeon.collision_enabled, "real boss stun cancels mirrors")
	status.clear_status("boss", "stun", "fixture")
	state.update(0.0, context, deps)
	var parry := ParryRuntime.new()
	deps["runtime_perk_state"] = parry
	state.mukhyeon.portal_cooldown = 0.0
	state.mukhyeon.shard_cooldown = 0.0
	state.mukhyeon.charge_cooldown = 0.0
	state.update(0.0, context, deps)
	_check(_post_hit(context, deps).is_equal_approx(Vector2(0, 10)) and parry.ids.size() == 3, "all three skills traverse parry gate")
	deps.erase("runtime_perk_state")
	var remaining: float = state.mukhyeon.portal_cooldown
	state.mukhyeon.portal_remaining = 4.0
	context["waiting_for_serve"] = true
	state.update(0.1, context, deps)
	_check(state.mukhyeon.portal_remaining == 0.0 and state.mukhyeon.portal_cooldown == remaining, "serve clears casts and preserves round cooldown")
	context["waiting_for_serve"] = false
	state.update(0.0, context, deps)
	state.mukhyeon.portal_remaining = 4.0
	state.reset_for_result()
	_check(state.mukhyeon.portal_remaining == 0.0 and state.mukhyeon.flashes.is_empty(), "result clears logical effects")
	state.set_variant("hongryun")
	_check(state.query_mukhyeon_collision(Vector2(190, 500), Vector2(190, 100), Vector2(0, -600), 16).is_empty(), "variant switch retires collision")

func _post_hit(context: Dictionary, deps: Dictionary) -> Vector2:
	var result := PostHit.new().apply(Vector2(380, 80), Vector2(0, 10), 0.0, 0.0, false, false, false, context, deps, null)
	_check(not result.has("stage5_mukhyeon_contact_multiplier"), "internal multiplier does not leak into scene state")
	return result["ball_vel"]

func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
