extends RefCounted

const BallMotionCollisionDetector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const InstantKillShotRules := preload("res://scripts/ball/instant_kill_shot_rules.gd")

const EVENT_NONE := "none"
const EVENT_PLAYER_SCORED := "player_scored"
const EVENT_BOSS_SCORED := "boss_scored"
const EVENT_ADVERSITY_ARMOR := "adversity_armor"
const EVENT_STAGE7_WIND_AURA := "stage7_wind_aura"

var collision_detector: Object = BallMotionCollisionDetector.new()


func step(ball_pos: Vector2, effective_move: Vector2, ball_vel: Vector2, context: Dictionary) -> Dictionary:
	var ball_size: float = float(context.get("ball_size", 28.6))
	var width: float = float(context.get("width", 760.0))
	var height: float = float(context.get("height", 750.0))
	var max_step_distance: float = float(context.get("max_step_distance", 12.0))
	var total_distance: float = effective_move.length()
	var num_steps: int = 1
	if total_distance > max_step_distance:
		num_steps = int(ceil(total_distance / max_step_distance))

	var step_move: Vector2 = effective_move / float(num_steps)
	for _step in range(num_steps):
		var prev_substep_pos: Vector2 = ball_pos
		ball_pos += step_move
		var sand_result: Dictionary = collision_detector.check_sand_terrain(ball_pos, ball_vel, ball_size, context)
		if not sand_result.is_empty():
			sand_result["ball_pos"] = sand_result.get("ball_pos", ball_pos)
			return sand_result

		var wall_result: Dictionary = collision_detector.check_wall(ball_pos, ball_size, width)
		if not wall_result.is_empty():
			wall_result["ball_pos"] = wall_result.get("ball_pos", ball_pos)
			return wall_result

		if context.has("hud_obstacles"):
			var hud_result: Dictionary = collision_detector.check_hud_obstacles(ball_pos, ball_vel, ball_size, context)
			if not hud_result.is_empty():
				return hud_result

		var brick_wall_result: Dictionary = collision_detector.check_brick_wall(ball_pos, ball_vel, ball_size, context)
		if not brick_wall_result.is_empty():
			brick_wall_result["ball_pos"] = brick_wall_result.get("ball_pos", ball_pos)
			return brick_wall_result

		var horn_strawberry_field_result: Dictionary = collision_detector.check_horn_strawberry_field(ball_pos, ball_vel, ball_size, context)
		if not horn_strawberry_field_result.is_empty():
			horn_strawberry_field_result["ball_pos"] = horn_strawberry_field_result.get("ball_pos", ball_pos)
			return horn_strawberry_field_result

		var lingpet_bone_barrier_result: Dictionary = collision_detector.check_lingpet_bone_barrier(ball_pos, ball_vel, ball_size, context)
		if not lingpet_bone_barrier_result.is_empty():
			lingpet_bone_barrier_result["ball_pos"] = lingpet_bone_barrier_result.get("ball_pos", ball_pos)
			return lingpet_bone_barrier_result

		if context.has("blacksmith_turret_hit_rect"):
			var blacksmith_turret_result: Dictionary = collision_detector.check_blacksmith_turret(ball_pos, ball_vel, ball_size, context)
			if not blacksmith_turret_result.is_empty():
				return blacksmith_turret_result

		var trampoline_result: Dictionary = collision_detector.check_trampoline(ball_pos, ball_vel, ball_size, context)
		if not trampoline_result.is_empty():
			trampoline_result["ball_pos"] = trampoline_result.get("ball_pos", ball_pos)
			return trampoline_result


		var stage4_state: Object = context.get("stage4_biyeon_state", null) as Object
		var ure_state: Object = context.get("stage4_ure_state", null) as Object
		if ure_state != null and ure_state.has_method("query_ure_wave_collision"):
			var ure_hit: Dictionary = ure_state.query_ure_wave_collision(prev_substep_pos, ball_pos, ball_vel, ball_size)
			if not ure_hit.is_empty():
				return ure_hit
		if stage4_state != null and stage4_state.has_method("query_biyeon_collision"):
			var biyeon_hit: Dictionary = stage4_state.query_biyeon_collision(prev_substep_pos, ball_pos, ball_vel, ball_size)
			if not biyeon_hit.is_empty():
				return biyeon_hit

		var stage5_state: Object = context.get("stage5_talisman_state", null) as Object
		var mirror_state: Object = context.get("stage5_mukhyeon_state", null) as Object
		if mirror_state != null and mirror_state.has_method("query_mukhyeon_collision"):
			var mirror_hit: Dictionary = mirror_state.query_mukhyeon_collision(prev_substep_pos, ball_pos, ball_vel, ball_size)
			if not mirror_hit.is_empty():
				return mirror_hit
		if stage5_state != null and stage5_state.has_method("query_talisman_collision"):
			var talisman_hit: Dictionary = stage5_state.query_talisman_collision(prev_substep_pos, ball_pos, ball_vel, ball_size)
			if not talisman_hit.is_empty():
				return talisman_hit

		if context.get("stage7_akamu_state", null) != null:
			var clone_result: Dictionary = _query_stage7_clone_collision(
				prev_substep_pos,
				ball_pos,
				ball_vel,
				context
			)
			if not clone_result.is_empty():
				return {
					"event": EVENT_NONE,
					"ball_pos": ball_pos,
					"stage7_akamu_clone_collision_reserved": true,
				}

			var wind_aura_result: Dictionary = _check_stage7_wind_aura(
				ball_pos,
				ball_vel,
				ball_size,
				context
			)
			if not wind_aura_result.is_empty():
				wind_aura_result["event"] = EVENT_STAGE7_WIND_AURA
				wind_aura_result["ball_pos"] = wind_aura_result.get("ball_pos", ball_pos)
				wind_aura_result["ball_vel"] = wind_aura_result.get("ball_vel", ball_vel)
				return wind_aura_result

		# 즉살(2026-10-05): 보스 재충돌 잠금 중 위로 가는 공이 보스와 겹치면(보스를 뚫고 지나가는 중) 처음 자리만 남긴다.
		# 판정은 아래 보스 충돌 판정과 같은 컨텍스트로 하고 공 움직임은 바꾸지 않는다. 처리기가 공 접촉 기록에 옮긴다.
		if not context.has("instant_kill_pierce_pos") and InstantKillShotRules.is_piercing_boss(ball_pos, ball_vel, ball_size, context):
			context["instant_kill_pierce_pos"] = ball_pos
		var paddle_result: Dictionary = collision_detector.check_paddles(ball_pos, ball_vel, ball_size, context)
		if not paddle_result.is_empty():
			paddle_result["ball_pos"] = paddle_result.get("ball_pos", ball_pos)
			return paddle_result

		var holy_barrier_result: Dictionary = collision_detector.check_holy_barrier(ball_pos, ball_vel, ball_size, context)
		if not holy_barrier_result.is_empty():
			holy_barrier_result["ball_pos"] = holy_barrier_result.get("ball_pos", ball_pos)
			return holy_barrier_result

		if bool(context.get("adversity_armor_invincible", false)) and ball_vel.y > 0.0:
			var barrier_y: float = clamp(float(context.get("adversity_armor_barrier_y", height - ball_size * 0.5)), 0.0, height)
			if ball_pos.y >= barrier_y:
				ball_pos.y = min(ball_pos.y, barrier_y)
				return {
					"event": EVENT_ADVERSITY_ARMOR,
					"ball_pos": ball_pos,
					"impact_pos": Vector2(ball_pos.x, barrier_y),
				}

		if ball_pos.y < 0.0:
			return {"event": EVENT_PLAYER_SCORED, "ball_pos": ball_pos}
		if ball_pos.y > height:
			if bool(context.get("stopwatch_score_blocking", false)) or bool(context.get("perk_resume_score_blocking", false)):
				ball_pos.y = min(ball_pos.y, height - ball_size * 0.5)
				return {"event": EVENT_NONE, "ball_pos": ball_pos}
			return {"event": EVENT_BOSS_SCORED, "ball_pos": ball_pos}

	return {"event": EVENT_NONE, "ball_pos": ball_pos}


func _query_stage7_clone_collision(
	from_pos: Vector2,
	to_pos: Vector2,
	ball_vel: Vector2,
	context: Dictionary
) -> Dictionary:
	var state: Object = context.get("stage7_akamu_state", null)
	if state == null or not state.has_method("query_clone_ball_collision"):
		return {}
	return state.query_clone_ball_collision(from_pos, to_pos, ball_vel, context)


func _check_stage7_wind_aura(
	ball_pos: Vector2,
	ball_vel: Vector2,
	_ball_size: float,
	context: Dictionary
) -> Dictionary:
	var state: Object = context.get("stage7_akamu_state", null)
	if state == null or not state.has_method("resolve_wind_aura_collision"):
		return {}
	return state.resolve_wind_aura_collision(ball_pos, ball_vel, context)
