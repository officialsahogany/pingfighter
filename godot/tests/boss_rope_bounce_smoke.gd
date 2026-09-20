extends SceneTree

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Builder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Ai := preload("res://scripts/ai/boss_ai_state.gd")
const Harness := preload("res://tests/support/stage1_wide_boss_guard_fixture.gd")
const Geometry := preload("res://scripts/characters/hud_rope_bounce_resolver.gd")
const PlayerFixture := preload("res://tests/support/hud_rope_player_fixture.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)

func _init() -> void:
	var owner := Fixture.SelectionOwner.new()
	owner.set("playfield_width", 1334.0)
	owner.set("current_stage", 1)
	owner.set("ball_active", true)
	var lane: float = Policy.get_boss_lane_y(1334.0)
	owner.set("boss_pos", Vector2(617.0, lane))
	var builder := Builder.new()
	var context := builder.build_context(owner, null)
	context.waiting_for_serve = false
	# Boss bottom (lane + 40) intersects the orb (lane + 79): chord distance is 39 whatever the lane is.
	var chord_distance: float = Policy.get_boss_orb_y(1334.0) - (lane + 40.0)
	check(is_equal_approx(chord_distance, 39.0), "orb follows the boss lane so the chord distance stays 39")
	var tangent := 1334.0 - 91.0 - sqrt(55.0 * 55.0 - chord_distance * chord_distance)
	check(is_equal_approx(float(context.get("boss_rope_right", -1.0)), tangent - 50.0), "AI right bound uses chord minus half paddle")
	check((context.hud_ropes as Array).size() >= 1, "production builder carries ropes")
	var rebuilds: int = builder.rope_context.build_count
	builder.build_context(owner, null)
	check(builder.rope_context.build_count == rebuilds, "rope filter cached with layout key")
	var audio := PlayerFixture.AudioSpy.new()
	var hits := PlayerFixture.Hits.new()
	context.rope_audio = audio
	context.hud_obstacle_hit_state = hits
	var walk_ai := Ai.new()
	walk_ai.boss_dash_tokens = 0
	var walking := walk_ai.update(1.0 / 60.0, Vector2(tangent - 100.5, lane), 16.0, context)
	check(is_equal_approx(walk_ai.rope_motion.velocity, -4.0), "boss ordinary movement creates leftward small rebound")
	var walk_start: float = walking.boss_pos.x
	for tick in range(30):
		if not walk_ai.rope_motion.is_active():
			break
		walking = walk_ai.update(1.0 / 60.0, walking.boss_pos, float(walking.boss_vel), context)
	check(absf(walk_start - float(walking.boss_pos.x) - 20.0) < 3.0 and audio.bounces == 0, "boss small rebound 20 px and silent")
	var left_context := context.duplicate()
	left_context.hud_ropes = PlayerFixture.Layout.new().build_obstacles(1334, 750, {"boss_card_size": Vector2(140, 60), "boss_cards": [{"rect": Rect2(30, 58, 128, 42)}]})
	var left_checks := 0
	for obstacle: Dictionary in left_context.hud_ropes:
		if obstacle.id != "boss_card_0":
			continue
		left_checks += 1
		var span := Geometry.horizontal_span(obstacle, Rect2(0, lane, 1334, 40))
		var left_ai := Ai.new()
		left_ai.boss_dash_tokens = 0
		var left := left_ai.update(1.0 / 60.0, Vector2(span.y + 0.5, lane), -16.0, left_context)
		check(is_equal_approx(left_ai.rope_motion.velocity, 4.0) and is_equal_approx(left.boss_pos.x, span.y), "boss left card rectangle symmetry")
	check(left_checks == 1, "left symmetry exercises the current per-card obstacle")
	var ai := Ai.new()
	var pos := Vector2(tangent - 101.0, lane)
	ai._start_boss_dash(1, 1284.0, 300.0, context)
	var tokens: int = ai.boss_dash_tokens
	var moved := ai.update(1.0 / 60.0, pos, 0.0, context)
	pos = moved.boss_pos
	check(not ai.boss_dash_active and ai.boss_dash_stun_timer_frames == 0.0, "boss dash canceled without recovery")
	check(ai.rope_motion.stagger_frames == 5, "boss stagger 5f")
	check(hits.get_paddle_hit("boss_orb").get("kind", "") == "dash", "boss dash event")
	var start := pos.x
	for tick in range(5):
		moved = ai.update(1.0 / 60.0, pos, float(moved.boss_vel), context)
		pos = moved.boss_pos
		check(is_equal_approx(pos.x, start), "boss stationary stagger %d" % tick)
	for tick in range(50):
		if not ai.rope_motion.is_active():
			break
		moved = ai.update(1.0 / 60.0, pos, float(moved.boss_vel), context)
		pos = moved.boss_pos
	check(absf(start - pos.x - 100.0) < 3.0, "boss absolute 100 px without width scaling")
	check(audio.bounces == 1 and ai.boss_dash_tokens == tokens, "boss cue once token spent")
	ai.reset()
	check(not ai.rope_motion.is_active(), "boss reset clears rope")
	var harness := Harness.new()
	var off := harness.run(1334.0)
	var on := harness.run(1334.0, false, false, true, 1)
	var unclamped := harness.run(1334.0, false, false, true, 2)
	print("PW4_GUARD off=", JSON.stringify(off), " on=", JSON.stringify(on), " unclamped=", JSON.stringify(unclamped))
	check(on.rate >= off.rate - 0.05, "1334 rope guard rate within five percentage points")
	check(on.timeouts == 0, "all first approaches terminate")
	check(_corner_chase(context, true) < _corner_chase(context, false), "clamp reduces repeated corner reversals")
	print("boss_rope_bounce_smoke: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

func _corner_chase(source: Dictionary, clamped: bool) -> int:
	var context := source.duplicate()
	context.erase("rope_audio")
	context.erase("hud_obstacle_hit_state")
	context.boss_dash_enabled = false
	context.ball_pos = Vector2(1330, 300)
	context.ball_vel = Vector2(0, -1)
	context.boss_mistake_chance = 0.0
	if not clamped:
		context.erase("boss_rope_left")
		context.erase("boss_rope_right")
	var ai := Ai.new()
	ai.boss_dash_tokens = 0
	var pos := Vector2(1000, Policy.get_boss_lane_y(1334.0))
	var velocity := 0.0
	var previous := 0
	var reversals := 0
	var contacts := 0
	seed(20260915)
	for tick in range(600):
		var was_bouncing := ai.rope_motion.is_active()
		context.boss_center_x = pos.x + 50
		context.boss_vel_x = velocity
		var result := ai.update(1.0 / 60.0, pos, velocity, context)
		if not was_bouncing and ai.rope_motion.is_active():
			contacts += 1
		pos = result.boss_pos
		velocity = float(result.boss_vel)
		var direction := int(signf(velocity)) if absf(velocity) > 0.1 else 0
		if direction != 0:
			if previous != 0 and previous != direction:
				reversals += 1
			previous = direction
	print("PW4_CORNER clamped=%s reversals=%d contacts=%d" % [clamped, reversals, contacts])
	if clamped:
		check(contacts == 0 and reversals == 0, "clamped AI settles without any repeated rope contact or reversal")
	return reversals
