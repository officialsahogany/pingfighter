extends RefCounted

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const AiBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Ai := preload("res://scripts/ai/boss_ai_state.gd")
const Ball := preload("res://scripts/ball/ball_update_controller.gd")
const BallContext := preload("res://scripts/ball/ball_update_context.gd")
const SAMPLE_SEED := 20260915
const RALLIES := 200
const LAUNCH_SPEED := 18.0
const ANGLE_LIMIT := 60.0
const PROFILE_KEYS := ["boss_max_speed", "boss_movement_max_speed", "boss_movement_accel", "boss_movement_decel"]
# 층/변형 주입: 인스턴스 값(2층 씰 방식) 또는 run() 의 꼬리 인자(3·6층 씰 방식). 변형이 비면
# owner 의 기본 변형(스테이지 1 달지 등)을 그대로 쓴다.
var stage_id := 1
var variant := ""

class ObservedStepper extends "res://scripts/ball/ball_motion_stepper.gd":
	var last_event := ""
	func step(pos: Vector2, step_vel: Vector2, vel: Vector2, context: Dictionary) -> Dictionary:
		var result := super.step(pos, step_vel, vel, context)
		last_event = str(result.get("event", "none"))
		return result

func run(width: float, unscaled: bool = false, keep_trace: bool = false, spread_positions: bool = true, rope_mode: int = 0, stage_override: int = 0, variant_override: String = "") -> Dictionary:
	if stage_override > 0:
		stage_id = stage_override
	if not variant_override.is_empty():
		variant = variant_override
	var samples := RandomNumberGenerator.new()
	samples.seed = SAMPLE_SEED
	var hits := 0
	var flips := 0
	var timeouts := 0
	var dashes := 0
	var trace: Array = []
	for rally in range(RALLIES):
		var angle := deg_to_rad(samples.randf_range(-ANGLE_LIMIT, ANGLE_LIMIT))
		# Matched normalized positions exercise the entire field, including a boss
		# returning from the previous corner. Keep the centered diagnostic available.
		var boss_fraction := samples.randf_range(0.1, 0.9) if spread_positions else 0.5
		var serve_fraction := samples.randf_range(0.1, 0.9) if spread_positions else 0.5
		seed(SAMPLE_SEED + rally)
		var owner := Fixture.SelectionOwner.new()
		owner.set("current_stage", stage_id)
		if not variant.is_empty():
			owner.set("stage_boss_variant", variant)
		var boss_width := 130.0 if variant == "arachne" else 100.0
		owner.set("boss_paddle_width", boss_width)
		owner.set("boss_hitbox_height", 52.0 if variant == "arachne" else 40.0)
		owner.set("ai_mode", "champion")
		owner.set("playfield_width", width)
		owner.set("ball_active", true)
		owner.set("boss_pos", Vector2(width * boss_fraction - boss_width * 0.5, Policy.get_boss_lane_y(width)))
		owner.set("boss_vel", 0.0)
		# 서브 원점은 정책 플레이어 열(풀블리드 688, 760 은 700)에서 20px 위.
		var player_y := Policy.get_player_lane_y(width)
		owner.set("player_pos", Vector2(clampf(width * serve_fraction - 77.5, 0.0, width - 155.0), player_y))
		owner.set("ball_pos", Vector2(width * serve_fraction, player_y - 20.0))
		owner.set("ball_vel", Vector2(sin(angle), -cos(angle)) * LAUNCH_SPEED)
		owner.set("ball_impact_boost", 1.0)
		var ai := Ai.new()
		var ai_context := AiBuilder.new().build_context(owner, null)
		# Preserve the rev1 wall-only control; PW-4 opts in to the live ropes.
		if rope_mode == 0:
			ai_context.erase("hud_ropes")
		if rope_mode != 1:
			ai_context.erase("boss_rope_left")
			ai_context.erase("boss_rope_right")
		ai_context["waiting_for_serve"] = false
		if unscaled:
			var scale := float(ai_context.boss_wide_movement_scale)
			for key in PROFILE_KEYS:
				ai_context[key] = float(ai_context[key]) / scale
			ai_context.boss_wide_movement_scale = 1.0
		var context := BallContext.new().build_update_context(owner)
		# Controlled PW-2 rev1 movement experiment: keep the original wall-only
		# court in all four samples. Batch B intentionally adds unpredicted HUD
		# rebounds (A6), including downward first approaches; its live path is
		# sealed separately by hud_obstacle_ball_bounce_smoke.
		context.erase("hud_obstacles")
		var ball := Ball.new()
		var stepper := ObservedStepper.new()
		var physics := preload("res://scripts/ball/ball_physics.gd").new()
		physics.configure_context(stage_id, "champion")
		var deps := {
			"motion_stepper": stepper, "ball_physics": physics,
			"wall_bounce_controller": preload("res://scripts/ball/wall_bounce_controller.gd").new(),
			"paddle_bounce_controller": preload("res://scripts/ball/paddle_bounce_controller.gd").new(),
			"paddle_bounce_state": preload("res://scripts/ball/paddle_bounce_state.gd").new(),
		}
		var boss_pos: Vector2 = owner.get("boss_pos")
		var boss_vel := 0.0
		var last_sign := 0
		var finished := false
		var did_dash := false
		var frames: Array = []
		for tick in range(240):
			ai_context.ball_pos = context.ball_pos
			ai_context.ball_vel = context.ball_vel
			ai_context.ball_impact_boost = context.ball_impact_boost
			ai_context.boss_center_x = boss_pos.x + boss_width * 0.5
			ai_context.boss_vel_x = boss_vel
			var moved := ai.update(1.0 / 60.0, boss_pos, boss_vel, ai_context)
			boss_pos = moved.boss_pos
			boss_vel = float(moved.boss_vel)
			var next_sign := int(signf(boss_vel)) if absf(boss_vel) > 0.0001 else 0
			if next_sign != 0:
				if last_sign != 0 and last_sign != next_sign:
					flips += 1
				last_sign = next_sign
			did_dash = did_dash or ai.boss_dash_active
			context.boss_pos = boss_pos
			var result := ball.update(1.0 / 60.0, context, deps)
			context.merge(result.get("snapshot", {}), true)
			if keep_trace:
				frames.append({"tick": tick, "boss_pos": boss_pos, "boss_vel": boss_vel, "ball_pos": context.ball_pos, "ball_vel": context.ball_vel, "ball_impact_boost": context.ball_impact_boost})
			if stepper.last_event == "boss_paddle":
				assert(context.ball_vel.y > 0.0, "production boss contact must commit a reflected return")
				hits += 1
				finished = true
				break
			if result.has("score_event"):
				assert(result.score_event == "player", "first approach must terminate at the boss")
				finished = true
				break
		if did_dash:
			dashes += 1
		if not finished:
			timeouts += 1
		if keep_trace and trace.is_empty() and absf(angle) > deg_to_rad(40.0) and finished:
			trace = frames
	var report := {"stage": stage_id, "variant": variant, "width": width, "unscaled": unscaled, "spread_positions": spread_positions, "rallies": RALLIES, "guarded": hits, "rate": float(hits) / RALLIES, "reversals": float(flips) / RALLIES, "timeouts": timeouts, "dash_rallies": dashes}
	if keep_trace:
		report["trace"] = trace
	return report
