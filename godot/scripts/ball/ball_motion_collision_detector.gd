extends RefCounted

const BallContextReader := preload("res://scripts/ball/ball_context_reader.gd")
const HudBumperDwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")

const EVENT_WALL := "wall"
const EVENT_HUD_OBSTACLE := "hud_obstacle"
const EVENT_PLAYER_PADDLE := "player_paddle"
const EVENT_BOSS_PADDLE := "boss_paddle"
const EVENT_HOLY_BARRIER := "holy_barrier"
const EVENT_HORN_STRAWBERRY_FIELD := "horn_strawberry_field"
const EVENT_LINGPET_BONE_BARRIER := "lingpet_bone_barrier"
const EVENT_BLACKSMITH_TURRET := "blacksmith_turret"
const EVENT_BRICK_WALL := "brick_wall"
const EVENT_TRAMPOLINE := "trampoline"
const EVENT_CAMPFIRE := "campfire"
const EVENT_SAND_TERRAIN := "sand_terrain"
const DASH_CONTACT_SEPARATION_EPSILON := 0.01


func check_sand_terrain(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	var weather: Object = context.get("weather_event_state", null)
	if weather == null or not weather.has_method("resolve_sand_ball_collision"):
		return {}
	var result: Variant = weather.resolve_sand_ball_collision(ball_pos, ball_vel, ball_size, context)
	if result is Dictionary:
		return result
	return {}


func check_wall(ball_pos: Vector2, ball_size: float, width: float) -> Dictionary:
	if ball_pos.x - ball_size * 0.5 <= 0.0:
		ball_pos.x = ball_size * 0.5
		return {
			"event": EVENT_WALL,
			"side": "left",
			"impact_pos": Vector2(ball_pos.x - ball_size * 0.5, ball_pos.y),
			"ball_pos": ball_pos,
		}
	if ball_pos.x + ball_size * 0.5 >= width:
		ball_pos.x = width - ball_size * 0.5
		return {
			"event": EVENT_WALL,
			"side": "right",
			"impact_pos": Vector2(ball_pos.x + ball_size * 0.5, ball_pos.y),
			"ball_pos": ball_pos,
		}
	return {}


func check_hud_obstacles(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	# Defense in depth: a stale wide array can never activate the 760 path.
	if float(context.get("width", 760.0)) <= 760.0:
		return {}
	var obstacles: Array = context.get("hud_obstacles", [])
	var half := ball_size * 0.5
	# 월영참/혈영참 관통(사용자 결정 2026-09-20): 검기에 맞아 날아간 공(viper 런타임 blade_hud_pierce 무장 →
	# ball_motion_event_processor 가 스텝 컨텍스트로 옮김)은 보스 쪽 장애물(활주구슬·스킬카드·카드 캡)에 닿아도
	# 이벤트를 내지 않고 지나간다. 겹침이 확인된 뒤에만 id 를 보므로 비무장 프레임 비용은 0.
	var pierce_boss_side: bool = bool(context.get("hud_obstacle_pierce_boss_side", false))
	for obstacle: Dictionary in obstacles:
		var normal := Vector2.ZERO
		var separated := ball_pos
		var impact := ball_pos
		if str(obstacle.get("shape", "")) == "circle":
			var center: Vector2 = obstacle.center
			var radius := float(obstacle.radius)
			var d := ball_pos - center
			if d.length_squared() >= (radius + half) * (radius + half) or ball_vel.dot(d) >= 0.0:
				continue
			normal = d.normalized()
			separated = center + normal * (radius + half)
			impact = center + normal * radius
		else:
			var rect: Rect2 = obstacle.get("rect", Rect2())
			if not Rect2(ball_pos - Vector2.ONE * half, Vector2.ONE * ball_size).intersects(rect):
				continue
			var expanded := rect.grow(half)
			var depth := ball_pos.x - expanded.position.x
			normal = Vector2.LEFT
			var candidate := expanded.end.x - ball_pos.x
			if candidate < depth:
				depth = candidate
				normal = Vector2.RIGHT
			candidate = ball_pos.y - expanded.position.y
			if candidate < depth:
				depth = candidate
				normal = Vector2.UP
			candidate = expanded.end.y - ball_pos.y
			if candidate < depth:
				depth = candidate
				normal = Vector2.DOWN
			if ball_vel.dot(normal) >= 0.0:
				continue
			separated += normal * depth
			impact = separated - normal * half
		if pierce_boss_side and HudBumperDwell.is_boss_side(str(obstacle.get("id", ""))):
			continue
		var shape_center: Vector2 = obstacle.center if obstacle.get("shape", "circle") == "circle" else Rect2(obstacle.get("rect", Rect2())).get_center()
		var shape_radius: float = float(obstacle.radius) if obstacle.get("shape", "circle") == "circle" else 0.0
		return {"event": EVENT_HUD_OBSTACLE, "obstacle_id": str(obstacle.id),
			"normal": normal, "ball_pos": separated, "impact_pos": impact,
			"obstacle_center": shape_center, "obstacle_radius": shape_radius}
	return {}


func check_paddles(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	var hitbox_padding: float = float(context.get("hitbox_padding", 5.0))
	var ball_rect: Rect2 = Rect2(ball_pos.x - ball_size * 0.5, ball_pos.y - ball_size * 0.5, ball_size, ball_size)

	var dark_blade_rising_player_hit: bool = _allows_viper_dark_blade_rising_player_hit(context)
	if ball_vel.y > 0.0 or _allows_stopwatch_recovery_upward_player_hit(ball_vel, context) or dark_blade_rising_player_hit:
		if not bool(context.get("viper_core_flip_attack_active", false)):
			if float(context.get("player_collision_cooldown", 0.0)) > 0.0:
				if not (dark_blade_rising_player_hit and ball_vel.y < 0.0):
					return {}
			else:
				var player_pos: Vector2 = _as_vector2(context.get("player_pos", Vector2.ZERO), Vector2.ZERO)
				var player_paddle_size: Vector2 = _as_vector2(context.get("player_paddle_size", Vector2.ZERO), Vector2.ZERO)
				var player_rect: Rect2 = Rect2(
					player_pos.x - hitbox_padding,
					player_pos.y - hitbox_padding,
					player_paddle_size.x + hitbox_padding * 2.0,
					player_paddle_size.y + hitbox_padding * 2.0
				)
				player_rect = _apply_dash_acceleration_size_bonus(player_rect, context)
				var collision_result: Dictionary = _resolve_player_collision_result(player_rect, ball_rect, context)
				if bool(collision_result.get("hit", false)):
					var collision_rect: Rect2 = _as_rect2(collision_result.get("rect", player_rect), player_rect)
					var collision_paddle_x: float = collision_rect.position.x + hitbox_padding
					var result := {
						"event": EVENT_PLAYER_PADDLE,
						"paddle_x": collision_paddle_x,
						"paddle_w": float(collision_result.get("paddle_w", player_paddle_size.x)),
						"is_player": true,
					}
					if bool(collision_result.get("viper_dual_glitch_clone_hit", false)):
						result["viper_dual_glitch_clone_hit"] = true
						result["viper_dual_glitch_clone_index"] = int(collision_result.get("viper_dual_glitch_clone_index", -1))
						result["viper_dual_glitch_clone_side"] = int(collision_result.get("viper_dual_glitch_clone_side", 0))
					if bool(collision_result.get("warp_gate_afterimage_hit", false)):
						result["warp_gate_afterimage_hit"] = true
						result["warp_gate_afterimage_id"] = int(collision_result.get("warp_gate_afterimage_id", -1))
						result["warp_gate_afterimage_source"] = str(collision_result.get("warp_gate_afterimage_source", "warp_gate"))
					if bool(collision_result.get("blacksmith_thor_shield_hit", false)):
						result["blacksmith_thor_shield_hit"] = true
						result["blacksmith_thor_shield_rect"] = collision_result.get("rect", collision_rect)
						result["blacksmith_thor_shield_gauge_gain"] = float(collision_result.get(
							"blacksmith_thor_shield_gauge_gain",
							context.get("blacksmith_umbrella_gauge_gain", 60.0)
						))
					var dash_contact: Dictionary = resolve_dash_acceleration_contact(
						ball_pos,
						ball_vel,
						ball_size,
						collision_rect,
						context
					)
					if not dash_contact.is_empty():
						result.merge(dash_contact, true)
					return result

	if ball_vel.y < 0.0:
		if float(context.get("boss_collision_cooldown", 0.0)) > 0.0:
			return {}
		if bool(context.get("boss_collision_blocked", false)):
			return {}
		var boss_pos: Vector2 = _as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
		var boss_paddle_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2.ZERO), Vector2.ZERO)
		# Lingpet 난쟁이마술: centered collision shrink. The effective hit width is
		# scaled around the (unchanged) boss center so the shrunk rect lines up with
		# the centered render shrink. scale 1.0 = no shrink (the common case).
		var boss_shrink: float = clamp(float(context.get("boss_collision_shrink_scale", 1.0)), 0.05, 1.0)
		var boss_center_x: float = boss_pos.x + boss_paddle_size.x * 0.5
		var boss_eff_width: float = boss_paddle_size.x * boss_shrink
		var boss_left: float = boss_center_x - boss_eff_width * 0.5
		var boss_rect: Rect2 = Rect2(
			boss_left - hitbox_padding,
			boss_pos.y - hitbox_padding,
			boss_eff_width + hitbox_padding * 2.0,
			boss_paddle_size.y + hitbox_padding * 2.0
		)
		if boss_rect.intersects(ball_rect):
			return {
				"event": EVENT_BOSS_PADDLE,
				"paddle_x": boss_left,
				"paddle_w": boss_eff_width,
				"is_player": false,
			}

	return {}


func _resolve_player_collision_result(base_rect: Rect2, ball_rect: Rect2, context: Dictionary) -> Dictionary:
	var hitbox_padding: float = float(context.get("hitbox_padding", 5.0))
	# The landing wave covers the paddle too; its first contact must consume the
	# wave and suppress rewards even when the player and wave overlap.
	var wave_hit := _resolve_afterimage_collision(ball_rect, context, hitbox_padding, true)
	if not wave_hit.is_empty():
		return wave_hit
	# Original parity (pingfighter.py umbrella_guard_active): while 벼리's Thor
	# Shield guard is up — deploying, open, or folding — the player's collision
	# rect IS the shield. Once the plate is fully spread the paddle body is not a
	# second hitbox, so a ball that slips past the shield reaches the floor instead
	# of bouncing off the body.
	if bool(context.get("blacksmith_thor_shield_active", false)):
		var shield_rect: Rect2 = _as_rect2(context.get("blacksmith_thor_shield_rect", Rect2()), Rect2())
		if shield_rect.size.x > 0.0 and shield_rect.size.y > 0.0 and shield_rect.intersects(ball_rect):
			# The rect only bounds the drawn plate (broad phase). A tilted or swinging plate
			# leaves the bound's corners empty, so only a ball touching the plate's oriented
			# box hits; the contact rect's top is the plate's upper face over the ball, where
			# the post-hit seat puts it (user 2026-10-04: the swing hit range ballooned).
			var shield_contact: Rect2 = _resolve_thor_shield_contact(shield_rect, ball_rect, context)
			if shield_contact.size.x > 0.0:
				return {
					"hit": true,
					"rect": shield_contact,
					"paddle_w": max(1.0, float(context.get("blacksmith_thor_shield_paddle_w", shield_rect.size.x))),
					"blacksmith_thor_shield_hit": true,
					"blacksmith_thor_shield_gauge_gain": float(context.get("blacksmith_umbrella_gauge_gain", 60.0)),
				}
		# While the plate is still spreading (or folding) it is the small shield at her side,
		# so her body guards as part of the shield: the original guard rect covered her from
		# the activation frame (user 2026-10-05 "방패를 펼칠때도 방패가 공과 타격이 되게").
		# Without this, raising the shield just before a ball arrived dropped the body
		# hitbox and let the ball through.
		if bool(context.get("blacksmith_thor_shield_body_guard", false)):
			var body_hit_rect: Rect2 = _resolve_player_collision_rect(base_rect, ball_rect, context)
			if bool(context.get("player_guard_available", true)) and body_hit_rect.intersects(ball_rect):
				return {
					"hit": true,
					"rect": body_hit_rect,
					"paddle_w": max(1.0, body_hit_rect.size.x - hitbox_padding * 2.0),
					"blacksmith_thor_shield_hit": true,
					"blacksmith_thor_shield_gauge_gain": float(context.get("blacksmith_umbrella_gauge_gain", 60.0)),
				}
	else:
		var base_hit_rect: Rect2 = _resolve_player_collision_rect(base_rect, ball_rect, context)
		if bool(context.get("player_guard_available", true)) and base_hit_rect.intersects(ball_rect):
			return {
				"hit": true,
				"rect": base_hit_rect,
				"paddle_w": max(1.0, base_hit_rect.size.x - hitbox_padding * 2.0),
			}
	# 건곤환문 잔상은 실제 패들보다 뒤에서 검사한다. 둘이 겹치면 본체가 항상
	# 접촉을 소유하며, 잔상은 별도 초식을 발동하지 않는 1회용 일반 반사다.
	var afterimage_hit := _resolve_afterimage_collision(ball_rect, context, hitbox_padding)
	if not afterimage_hit.is_empty():
		return afterimage_hit
	var clone_rects: Array = context.get("viper_dual_glitch_clone_rects", [])
	for entry_value in clone_rects:
		var clone_entry: Dictionary = _resolve_dual_glitch_clone_entry(entry_value, hitbox_padding)
		var clone_rect: Rect2 = _as_rect2(clone_entry.get("rect", Rect2()), Rect2())
		if clone_rect.size.x <= 0.0 or clone_rect.size.y <= 0.0:
			continue
		if not clone_rect.intersects(ball_rect):
			continue
		return {
			"hit": true,
			"rect": clone_rect,
			"paddle_w": max(1.0, clone_rect.size.x - hitbox_padding * 2.0),
			"viper_dual_glitch_clone_hit": true,
			"viper_dual_glitch_clone_index": int(clone_entry.get("index", -1)),
			"viper_dual_glitch_clone_side": int(clone_entry.get("side", 0)),
		}
	return {"hit": false}


func _allows_stopwatch_recovery_upward_player_hit(ball_vel: Vector2, context: Dictionary) -> bool:
	if ball_vel.y >= 0.0:
		return false
	# Why: when recovery completes on the same frame the ball is still
	# overlapping the paddle moving up, `stopwatch_recovery_active` flips to
	# false but the ball still needs the upward-catch path to bounce it
	# instead of leaking up through the paddle. The post-recovery grace flag
	# keeps that catch alive for a short window.
	return (
		bool(context.get("stopwatch_recovery_active", false))
		or bool(context.get("stopwatch_post_recovery_grace_active", false))
	)


func _allows_viper_dark_blade_rising_player_hit(context: Dictionary) -> bool:
	return bool(context.get("viper_dark_blade_rising_contact_active", false))


func _resolve_player_collision_rect(base_rect: Rect2, ball_rect: Rect2, context: Dictionary) -> Rect2:
	var mirror_offset_x: float = float(context.get("player_paddle_mirror_offset_x", 0.0))
	if abs(mirror_offset_x) <= 0.01:
		return base_rect
	var mirror_rect := Rect2(base_rect.position + Vector2(mirror_offset_x, 0.0), base_rect.size)
	var base_hit: bool = base_rect.intersects(ball_rect)
	var mirror_hit: bool = mirror_rect.intersects(ball_rect)
	if mirror_hit and not base_hit:
		return mirror_rect
	if base_hit and not mirror_hit:
		return base_rect
	if mirror_hit and base_hit:
		var ball_center: Vector2 = ball_rect.get_center()
		if abs(ball_center.x - mirror_rect.get_center().x) < abs(ball_center.x - base_rect.get_center().x):
			return mirror_rect
	return base_rect


func _apply_dash_acceleration_size_bonus(base_rect: Rect2, context: Dictionary) -> Rect2:
	if not bool(context.get("dash_acceleration_active", false)):
		return base_rect
	var width_bonus: float = max(0.0, float(context.get("dash_acceleration_width_bonus", 0.0)))
	var height_bonus: float = max(0.0, float(context.get("dash_acceleration_height_bonus", 0.0)))
	if width_bonus <= 0.0 and height_bonus <= 0.0:
		return base_rect
	var expanded := base_rect
	expanded.position.x -= width_bonus * 0.5
	expanded.size.x += width_bonus
	expanded.position.y -= height_bonus * 0.5
	expanded.size.y += height_bonus
	return expanded


static func resolve_dash_acceleration_contact(
	ball_pos: Vector2,
	ball_vel: Vector2,
	ball_size: float,
	collision_rect: Rect2,
	context: Dictionary
) -> Dictionary:
	if not bool(context.get("dash_acceleration_active", false)):
		return {}
	var radius: float = ball_size * 0.5
	var ball_rect := Rect2(ball_pos - Vector2(radius, radius), Vector2(ball_size, ball_size))
	if not collision_rect.intersects(ball_rect):
		return {}

	# 대붕전익은 순간적으로 큰 판정을 만들기 때문에 겹친 샘플 위치를 그대로
	# 반사에 넘기면 공이 날개 안으로 빨려 들어갔다가 나오는 것처럼 보인다.
	# 진행 방향의 세로 면과 양쪽 가로 면 중 최소 이동 면으로 즉시 분리한다.
	# 위에서 떨어진 공은 위 경계로, 대쉬가 옆에서 낚아챈 공은 가까운 날개 끝으로
	# 빠져나가므로 큰 세로 보너스 때문에 공이 먼 위쪽으로 순간이동하지 않는다.
	var vertical_surface := "top"
	var separation_depth: float = ball_rect.end.y - collision_rect.position.y
	if ball_vel.y < 0.0:
		vertical_surface = "bottom"
		separation_depth = collision_rect.end.y - ball_rect.position.y
	var left_depth: float = ball_rect.end.x - collision_rect.position.x
	var right_depth: float = collision_rect.end.x - ball_rect.position.x
	var surface: String = vertical_surface
	if left_depth < separation_depth:
		separation_depth = left_depth
		surface = "left"
	if right_depth < separation_depth:
		surface = "right"

	var resolved_pos := ball_pos
	var impact_pos := ball_pos
	match surface:
		"bottom":
			resolved_pos.y = collision_rect.end.y + radius + DASH_CONTACT_SEPARATION_EPSILON
			impact_pos = Vector2(clampf(ball_pos.x, collision_rect.position.x, collision_rect.end.x), collision_rect.end.y)
		"left":
			resolved_pos.x = collision_rect.position.x - radius - DASH_CONTACT_SEPARATION_EPSILON
			impact_pos = Vector2(collision_rect.position.x, clampf(ball_pos.y, collision_rect.position.y, collision_rect.end.y))
		"right":
			resolved_pos.x = collision_rect.end.x + radius + DASH_CONTACT_SEPARATION_EPSILON
			impact_pos = Vector2(collision_rect.end.x, clampf(ball_pos.y, collision_rect.position.y, collision_rect.end.y))
		_:
			resolved_pos.y = collision_rect.position.y - radius - DASH_CONTACT_SEPARATION_EPSILON
			impact_pos = Vector2(clampf(ball_pos.x, collision_rect.position.x, collision_rect.end.x), collision_rect.position.y)
	return {
		"ball_pos": resolved_pos,
		"impact_pos": impact_pos,
		"dash_acceleration_contact": true,
		"dash_acceleration_contact_surface": surface,
	}


func _resolve_dual_glitch_clone_entry(entry_value: Variant, hitbox_padding: float) -> Dictionary:
	var raw_rect := Rect2()
	var clone_index := -1
	var clone_side := 0
	if entry_value is Dictionary:
		var entry: Dictionary = entry_value
		raw_rect = _as_rect2(entry.get("rect", Rect2()), Rect2())
		clone_index = int(entry.get("index", -1))
		clone_side = int(entry.get("side", 0))
	elif entry_value is Rect2:
		raw_rect = entry_value
	if raw_rect.size.x <= 0.0 or raw_rect.size.y <= 0.0:
		return {}
	return {
		"rect": raw_rect.grow(hitbox_padding),
		"index": clone_index,
		"side": clone_side,
	}


func _resolve_afterimage_collision(ball_rect: Rect2, context: Dictionary, hitbox_padding: float, wave_only: bool = false) -> Dictionary:
	for entry_value in context.get("warp_gate_afterimage_rects", []):
		if wave_only and (not entry_value is Dictionary or str(entry_value.get("source", "")) != "nimbus_wave"):
			continue
		var entry := _resolve_warp_gate_afterimage_entry(entry_value, hitbox_padding)
		var rect: Rect2 = _as_rect2(entry.get("rect", Rect2()), Rect2())
		if rect.size.x <= 0.0 or rect.size.y <= 0.0 or not rect.intersects(ball_rect):
			continue
		# 운폭낙하 구름처럼 판정이 조각(rect) 여러 개인 잔영은 반사 가상 패들(bounce_rect)을 따로 싣는다:
		# 접촉은 조각으로 재고 반사 각도는 보이는 구름 전체 폭 기준(조각 하나를 작은 패들로 치면 각이 튄다).
		var bounce_rect: Rect2 = _as_rect2(entry.get("bounce_rect", rect), rect)
		if bounce_rect.size.x <= 0.0 or bounce_rect.size.y <= 0.0:
			bounce_rect = rect
		return {"hit": true, "rect": bounce_rect, "paddle_w": maxf(1.0, bounce_rect.size.x - hitbox_padding * 2.0),
			"warp_gate_afterimage_hit": true, "warp_gate_afterimage_id": int(entry.get("id", -1)),
			"warp_gate_afterimage_source": str(entry.get("source", "warp_gate"))}
	return {}


func _resolve_warp_gate_afterimage_entry(entry_value: Variant, hitbox_padding: float) -> Dictionary:
	var raw_rect := Rect2()
	var sample_id := -1
	if entry_value is Dictionary:
		var entry: Dictionary = entry_value
		raw_rect = _as_rect2(entry.get("rect", Rect2()), Rect2())
		sample_id = int(entry.get("id", -1))
	elif entry_value is Rect2:
		raw_rect = entry_value
	if raw_rect.size.x <= 0.0 or raw_rect.size.y <= 0.0:
		return {}
	# 항목이 자기 접촉 여유를 선언하면(운폭낙하 조각: 0 — 이미 그려진 실루엣 안으로 물려 있다) 기본 hitbox_padding 대신 쓴다.
	var contact_padding := hitbox_padding
	if entry_value is Dictionary and (entry_value as Dictionary).has("hitbox_padding"):
		contact_padding = maxf(0.0, float((entry_value as Dictionary).get("hitbox_padding", hitbox_padding)))
	var resolved := {
		"rect": raw_rect.grow(contact_padding),
		"id": sample_id,
		"source": str(entry_value.get("source", "warp_gate")) if entry_value is Dictionary else "warp_gate",
	}
	if entry_value is Dictionary and (entry_value as Dictionary).has("bounce_rect"):
		var raw_bounce_rect := _as_rect2((entry_value as Dictionary).get("bounce_rect", Rect2()), Rect2())
		if raw_bounce_rect.size.x > 0.0 and raw_bounce_rect.size.y > 0.0:
			resolved["bounce_rect"] = raw_bounce_rect.grow(hitbox_padding)
	return resolved


func check_brick_wall(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	if ball_vel.y <= 0.0:
		return {}

	var walls: Array = context.get("brick_walls", [])
	if walls.is_empty():
		return {}

	var ball_rect := Rect2(
		ball_pos.x - ball_size * 0.5,
		ball_pos.y - ball_size * 0.5,
		ball_size,
		ball_size
	)
	for i in range(walls.size()):
		var wall_value: Variant = walls[i]
		if not (wall_value is Dictionary):
			continue
		var wall: Dictionary = wall_value
		var wall_rect: Rect2 = _as_rect2(wall.get("rect", Rect2()), Rect2())
		if wall_rect.size.x <= 0.0 or wall_rect.size.y <= 0.0:
			continue
		if not wall_rect.intersects(ball_rect):
			continue
		ball_pos.y = wall_rect.position.y - ball_size * 0.5
		return {
			"event": EVENT_BRICK_WALL,
			"ball_pos": ball_pos,
			"wall_index": i,
			"impact_pos": Vector2(ball_pos.x, wall_rect.position.y),
		}

	return {}


func check_trampoline(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	if ball_vel.y <= 0.0:
		return {}

	var trampolines: Array = context.get("trampolines", [])
	if trampolines.is_empty():
		return {}

	var ball_rect := Rect2(
		ball_pos.x - ball_size * 0.5,
		ball_pos.y - ball_size * 0.5,
		ball_size,
		ball_size
	)
	for i in range(trampolines.size()):
		var trampoline_value: Variant = trampolines[i]
		if not (trampoline_value is Dictionary):
			continue
		var trampoline: Dictionary = trampoline_value
		var trampoline_rect: Rect2 = _as_rect2(trampoline.get("rect", Rect2()), Rect2())
		if trampoline_rect.size.x <= 0.0 or trampoline_rect.size.y <= 0.0:
			continue
		# The capture band extends one ball below the mat so contact events
		# keep firing while the slingshot draw sinks the ball into the mat.
		var capture_band: Rect2 = trampoline_rect.grow_individual(0.0, 0.0, 0.0, ball_size)
		if not capture_band.intersects(ball_rect):
			continue
		# No snap-to-mat-top: the slingshot capture lets the ball keep
		# sinking into the mat, so the stepped position is the real one.
		return {
			"event": EVENT_TRAMPOLINE,
			"ball_pos": ball_pos,
			"trampoline_index": i,
			"impact_pos": Vector2(ball_pos.x, trampoline_rect.position.y),
		}

	return {}


func check_campfire(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	if ball_vel.y <= 0.0:
		return {}

	var campfires: Array = context.get("campfires", [])
	if campfires.is_empty():
		return {}

	var ball_rect := Rect2(
		ball_pos.x - ball_size * 0.5,
		ball_pos.y - ball_size * 0.5,
		ball_size,
		ball_size
	)
	for i in range(campfires.size()):
		var campfire_value: Variant = campfires[i]
		if not (campfire_value is Dictionary):
			continue
		var campfire: Dictionary = campfire_value
		var campfire_rect: Rect2 = _as_rect2(campfire.get("rect", Rect2()), Rect2())
		if campfire_rect.size.x <= 0.0 or campfire_rect.size.y <= 0.0:
			continue
		if not campfire_rect.intersects(ball_rect):
			continue
		ball_pos.y = campfire_rect.position.y - ball_size * 0.5
		return {
			"event": EVENT_CAMPFIRE,
			"ball_pos": ball_pos,
			"campfire_index": i,
			"impact_pos": Vector2(ball_pos.x, campfire_rect.position.y),
		}

	return {}


func check_holy_barrier(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	if not bool(context.get("holy_barrier_active", false)) or ball_vel.y <= 0.0:
		return {}

	var width: float = float(context.get("width", 760.0))
	var barrier_y: float = float(context.get("holy_barrier_y", 725.0))
	var barrier_height: float = float(context.get("holy_barrier_height", 20.0))
	var ball_rect := Rect2(
		ball_pos.x - ball_size * 0.5,
		ball_pos.y - ball_size * 0.5,
		ball_size,
		ball_size
	)
	var barrier_rect := Rect2(0.0, barrier_y, width, barrier_height)
	if not barrier_rect.intersects(ball_rect):
		return {}

	ball_pos.y = barrier_y - ball_size * 0.5
	return {
		"event": EVENT_HOLY_BARRIER,
		"ball_pos": ball_pos,
		"impact_pos": Vector2(ball_pos.x, barrier_y),
	}


func check_horn_strawberry_field(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	if not bool(context.get("horn_strawberry_field_active", false)):
		return {}
	var barriers: Array = context.get("horn_strawberry_field_barriers", [])
	if barriers.is_empty():
		return {}
	var ball_rect := Rect2(
		ball_pos.x - ball_size * 0.5,
		ball_pos.y - ball_size * 0.5,
		ball_size,
		ball_size
	)
	for barrier_value in barriers:
		if not (barrier_value is Dictionary):
			continue
		var barrier: Dictionary = barrier_value
		var barrier_rect: Rect2 = _as_rect2(barrier.get("rect", Rect2()), Rect2())
		if barrier_rect.size.x <= 0.0 or barrier_rect.size.y <= 0.0:
			continue
		var built := bool(barrier.get("built", true))
		# Built barriers reflect only balls moving toward the goal they protect
		# (player-side shield rule: ball_vel.y > 0). A BUILDING barrier is destroyed
		# by any contact without reflecting (Python parity).
		if built and ball_vel.y <= 0.0:
			continue
		if not barrier_rect.intersects(ball_rect):
			continue
		var next_vel := ball_vel
		if built:
			var reflect_speed_mult := maxf(1.0, float(barrier.get("reflect_speed_mult", 1.05)))
			var hit_offset_vel_scale := float(barrier.get("hit_offset_vel_scale", 0.03))
			var hit_offset := ball_pos.x - barrier_rect.get_center().x
			next_vel = Vector2(
				ball_vel.x + hit_offset * hit_offset_vel_scale,
				-absf(ball_vel.y) * reflect_speed_mult
			)
			ball_pos.y = barrier_rect.position.y - ball_size * 0.5
		return {
			"event": EVENT_HORN_STRAWBERRY_FIELD,
			"ball_pos": ball_pos,
			"ball_vel": next_vel,
			"impact_pos": Vector2(ball_pos.x, barrier_rect.position.y),
			"barrier_id": int(barrier.get("id", 0)),
			"built": built,
			"reflect_speed_mult": max(1.0, float(barrier.get("reflect_speed_mult", 1.05))),
		}
	return {}


func check_lingpet_bone_barrier(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	if not bool(context.get("lingpet_bone_barrier_active", false)):
		return {}
	var barriers: Array = context.get("lingpet_bone_barrier_barriers", [])
	if barriers.is_empty():
		return {}
	var ball_rect := Rect2(
		ball_pos.x - ball_size * 0.5,
		ball_pos.y - ball_size * 0.5,
		ball_size,
		ball_size
	)
	for barrier_value in barriers:
		if not (barrier_value is Dictionary):
			continue
		var barrier: Dictionary = barrier_value
		var barrier_rect: Rect2 = _as_rect2(barrier.get("rect", Rect2()), Rect2())
		if barrier_rect.size.x <= 0.0 or barrier_rect.size.y <= 0.0:
			continue
		if not barrier_rect.intersects(ball_rect):
			continue
		var built := bool(barrier.get("built", false))
		var reflect_speed_mult := maxf(1.0, float(barrier.get("reflect_speed_mult", 1.05)))
		var hit_offset_vel_scale := float(barrier.get("hit_offset_vel_scale", 0.03))
		var next_vel := ball_vel
		var impact_y := clampf(ball_pos.y, barrier_rect.position.y, barrier_rect.end.y)
		if built:
			var reflect_down := ball_pos.y >= barrier_rect.get_center().y
			var reflected_y := absf(ball_vel.y) * reflect_speed_mult
			if not reflect_down:
				reflected_y = -reflected_y
				ball_pos.y = barrier_rect.position.y - ball_size * 0.5
				impact_y = barrier_rect.position.y
			else:
				ball_pos.y = barrier_rect.end.y + ball_size * 0.5
				impact_y = barrier_rect.end.y
			var hit_offset := ball_pos.x - barrier_rect.get_center().x
			next_vel = Vector2(ball_vel.x + hit_offset * hit_offset_vel_scale, reflected_y)
		return {
			"event": EVENT_LINGPET_BONE_BARRIER,
			"ball_pos": ball_pos,
			"ball_vel": next_vel,
			"impact_pos": Vector2(ball_pos.x, impact_y),
			"barrier_id": int(barrier.get("id", 0)),
			"built": built,
			"reflect_speed_mult": reflect_speed_mult,
		}
	return {}


# 벼리 화차(2026-10-06, 원본 update_blacksmith_turret): 보스가 친 공이 화차(머리까지 위로 넓힌 상자)에 닿으면
# 공 아래끝을 상자 위 4px 로 올리고, 속도 크기(최소 7)로 곧장 위로, 가로 속도는 0.6배로 돌려보낸다.
func check_blacksmith_turret(ball_pos: Vector2, ball_vel: Vector2, ball_size: float, context: Dictionary) -> Dictionary:
	if not bool(context.get("blacksmith_turret_active", false)) or bool(context.get("blacksmith_turret_ball_owned_by_player", true)):
		return {}
	var hit_rect: Rect2 = _as_rect2(context.get("blacksmith_turret_hit_rect", Rect2()), Rect2())
	if hit_rect.size.x <= 0.0 or hit_rect.size.y <= 0.0:
		return {}
	var ball_rect := Rect2(ball_pos.x - ball_size * 0.5, ball_pos.y - ball_size * 0.5, ball_size, ball_size)
	if not hit_rect.intersects(ball_rect):
		return {}
	var speed := maxf(float(context.get("blacksmith_turret_bounce_min_speed", 7.0)), ball_vel.length())
	ball_pos.y = minf(ball_pos.y, hit_rect.position.y - float(context.get("blacksmith_turret_bounce_gap", 4.0)) - ball_size * 0.5)
	return {
		"event": EVENT_BLACKSMITH_TURRET,
		"ball_pos": ball_pos,
		"ball_vel": Vector2(ball_vel.x * float(context.get("blacksmith_turret_bounce_x_damp", 0.6)), -speed),
		"impact_pos": Vector2(ball_pos.x, hit_rect.position.y),
	}


# 벼리 토르 실드 plate contact (user 2026-10-04). The shield state publishes the drawn
# plate as an oriented box (center, unit long axis, half length / half visible thickness).
# Returns the contact rect (the bound's x-span, top on the plate's upper face over the
# ball), or an empty rect when the ball only overlaps the bound's empty corners. A state
# without the box keys keeps the bound itself as the contact.
func _resolve_thor_shield_contact(shield_rect: Rect2, ball_rect: Rect2, context: Dictionary) -> Rect2:
	var half_value: Variant = context.get("blacksmith_thor_shield_box_half", null)
	if not (half_value is Vector2):
		return shield_rect
	var half: Vector2 = half_value
	var center: Vector2 = _as_vector2(context.get("blacksmith_thor_shield_box_center", null), shield_rect.get_center())
	var axis: Vector2 = _as_vector2(context.get("blacksmith_thor_shield_box_axis", null), Vector2.RIGHT)
	if axis.length_squared() < 0.000001:
		return shield_rect
	axis = axis.normalized()
	var down := Vector2(-axis.y, axis.x)
	if not _rect_overlaps_oriented_box(ball_rect, center, axis, down, half):
		return Rect2()
	var seat_x: float = clampf(ball_rect.get_center().x, shield_rect.position.x, shield_rect.end.x)
	var top_y: float = _oriented_box_top_y_at(center, axis * half.x, down * half.y, seat_x)
	return Rect2(shield_rect.position.x, top_y, shield_rect.size.x, maxf(1.0, shield_rect.size.y - (top_y - shield_rect.position.y)))


# Separating-axis test of an axis-aligned rect against an oriented box. With an untilted
# box it is exactly Rect2.intersects, so the level guard judges as before.
func _rect_overlaps_oriented_box(rect: Rect2, center: Vector2, axis: Vector2, down: Vector2, half: Vector2) -> bool:
	var rect_half: Vector2 = rect.size * 0.5
	var offset: Vector2 = rect.get_center() - center
	if absf(offset.x) > rect_half.x + absf(axis.x) * half.x + absf(down.x) * half.y:
		return false
	if absf(offset.y) > rect_half.y + absf(axis.y) * half.x + absf(down.y) * half.y:
		return false
	if absf(offset.dot(axis)) > half.x + absf(axis.x) * rect_half.x + absf(axis.y) * rect_half.y:
		return false
	return absf(offset.dot(down)) <= half.y + absf(down.x) * rect_half.x + absf(down.y) * rect_half.y


# Highest point (smallest y) of the oriented box on the vertical line at x, or its highest
# corner when x is outside its span. Walks the four edges without allocating.
func _oriented_box_top_y_at(center: Vector2, half_axis: Vector2, half_down: Vector2, x: float) -> float:
	var top: float = INF
	var highest_corner: float = INF
	for corner_index in range(4):
		var p: Vector2 = center + _box_corner_offset(corner_index, half_axis, half_down)
		var q: Vector2 = center + _box_corner_offset((corner_index + 1) % 4, half_axis, half_down)
		highest_corner = minf(highest_corner, p.y)
		var span: float = q.x - p.x
		if absf(span) < 0.0001:
			continue
		var t: float = (x - p.x) / span
		if t >= 0.0 and t <= 1.0:
			top = minf(top, lerpf(p.y, q.y, t))
	return top if top < INF else highest_corner


func _box_corner_offset(index: int, half_axis: Vector2, half_down: Vector2) -> Vector2:
	match index:
		0:
			return -half_axis - half_down
		1:
			return half_axis - half_down
		2:
			return half_axis + half_down
	return -half_axis + half_down


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return BallContextReader.as_vector2(value, fallback)


func _as_rect2(value: Variant, fallback: Rect2) -> Rect2:
	if value is Rect2:
		return value
	return fallback
