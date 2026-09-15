extends SceneTree

const Warp := preload("res://scripts/characters/smasher_warp_gate_state.gd")
const RopeContext := preload("res://scripts/hud/hud_rope_context.gd")
const Fixture := preload("res://tests/support/hud_rope_player_fixture.gd")
const Resolver := preload("res://scripts/characters/hud_rope_bounce_resolver.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

class Owner extends RefCounted:
	var playfield_width := 1334.0
	var current_stage := 1

class SkillConfig extends RefCounted:
	func is_skill_equipped(skill: String) -> bool:
		return skill == "warp_gate"

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		push_error(label)

func _init() -> void:
	for width in [1334.0, 1200.0, 760.0]:
		for height in [50.0, 75.0]:
			for direction in [-1, 1]:
				for dashing in [false, true]:
					run_motion(width, height, direction, dashing)
	print("warp_gate_hud_anchor_smoke: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

func run_motion(width: float, height: float, direction: int, dashing: bool) -> void:
	var owner := Owner.new()
	owner.playfield_width = width
	var fixture := Fixture.new()
	var lane_y := Policy.get_player_lane_y(width, height)
	fixture.config.erase("hud_ropes")
	fixture.config.merge({"width": width, "play_right": width, "paddle_height": height}, true)
	var context := RopeContext.new()
	context.apply(fixture.config, owner, null, false)
	var left := float(fixture.config.get("player_rope_left", 0.0))
	var right := float(fixture.config.get("player_rope_right", width))
	if width > 760.0:
		check(left > 0.0 and right < width, "wide lines must leave outer walls")
		# Independent contact probe proves the published limits are rope tangents.
		var probe_x := left - 1.0 if direction < 0 else right - 154.0
		var probe := Resolver.resolve(Rect2(probe_x, lane_y, 155, height), direction, dashing,
			fixture.config.hud_ropes, {"previous_x": probe_x - direction * 2.0})
		check(probe.contact and is_equal_approx(absf(float(probe.push_x)), 1.0), "shared rope tangent")
	else:
		check(not fixture.config.has("hud_ropes") and left == 0.0 and right == 760.0, "760 wall contract")
	var warp := Warp.new()
	fixture.deps["smasher_warp_gate_state"] = warp
	fixture.deps["skill_config"] = SkillConfig.new()
	fixture.input.direction = direction
	var inset := 10.0 if dashing else 1.0
	fixture.pos = Vector2(left + inset if direction < 0 else right - 155.0 - inset, lane_y)
	fixture.speed = direction * 6.0
	var now := Time.get_ticks_msec()
	warp.update_input({"down_pressed": true}, now, 200.0, fixture.pos, fixture.config, fixture.deps)
	var activation := warp.update_input({"down_pressed": true}, now + 501, 200.0, fixture.pos, fixture.config, fixture.deps)
	check(activation.activated, "production hold activation")
	check(warp.get_gate_lines().is_equal_approx(Vector2(left, right)), "activation reads HUD owner")
	check(warp.portals.size() == 2 and is_equal_approx(warp.portals[0].center.x, left)
		and is_equal_approx(warp.portals[1].center.x, right), "opening portal lines")
	var bounds := warp.get_movement_bounds(0.0, width, 155.0)
	check(is_equal_approx(bounds.play_left, left - 155.0) and is_equal_approx(bounds.play_right, right + 155.0), "open movement bounds")
	if dashing:
		check(fixture.dash.start(direction, false), "real dash starts")
	fixture.tick()
	check(fixture.pos.x >= left and fixture.pos.x + 155.0 <= right, "landing is inside gate lines")
	check(fixture.pos.x > (left + right) * 0.5 if direction < 0 else fixture.pos.x < (left + right) * 0.5,
		"controller wraps before rope, direction=%d dash=%s width=%s" % [direction, dashing, width])
	check(warp.last_entry_flash_side == direction and is_equal_approx(warp.portals.back().center.x, left if direction < 0 else right), "entry flash follows crossed line")
	check(not fixture.movement.is_rope_motion_active() and fixture.hits.paddle_hits.is_empty() and fixture.audio.bounces == 0, "no rope impulse pulse or sound")
	check(not dashing or fixture.dash.is_active(), "warp preserves active dash")
	check(fixture.config.has("hud_ropes") == (width > 760.0), "caller rope context survives")
	var samples: Array = warp.get_actor_draw_context(fixture.pos, Vector2(155, height)).warp_gate_afterimage_samples
	check(not samples.is_empty(), "wrap creates afterimage")
	for sample: Dictionary in samples:
		check(sample.player_pos.x >= left and sample.player_pos.x + 155.0 <= right, "afterimage stays within shared lines")
	if dashing:
		check(samples.size() >= 2, "dash retains entry and landing samples")
		var entry_found := false
		for sample: Dictionary in samples:
			entry_found = entry_found or is_equal_approx(sample.player_pos.x, left if direction < 0 else right - 155.0)
		check(entry_found, "dash entry afterimage uses crossed line")
	var mirror_pos := Vector2(left - 80.0 if direction < 0 else right - 75.0, 700)
	var mirror := (right - left) * -direction
	check(is_equal_approx(warp.get_mirror_offset_x(mirror_pos, 155), mirror), "mirror span uses gate lines")
	check(is_equal_approx(warp.get_ball_collision_context(mirror_pos, Vector2(155, height)).player_paddle_mirror_offset_x, mirror), "collision mirror agrees")
	warp.pause_between_rounds(now)
	warp.update_effects(1.0, {"width": width, "current_msec": now, "ball_active": true, "ball_vel": Vector2.ONE}, {})
	check(warp.active and not warp.portals.is_empty() and is_equal_approx(warp.portals[0].center.x, left), "resume retains gate lines")
	warp.end_msec = now
	warp.update_effects(1.0, {"width": width, "current_msec": now}, {})
	check(not warp.active and not warp.portals.is_empty() and is_equal_approx(warp.portals.back().center.x, right), "expiry fade uses same line")
	fixture.movement.reset()
	fixture.dash.reset_full()
	fixture.pos = Vector2(left + 1.0 if direction < 0 else right - 156.0, lane_y)
	fixture.speed = direction * 6.0
	if dashing:
		fixture.dash.start(direction, false)
	fixture.tick()
	if width > 760.0:
		check(fixture.movement.is_rope_motion_active() == dashing and not fixture.hits.paddle_hits.is_empty(), "inactive restores rope with PW7 walk unlocked")
		if not dashing:
			check(absf(fixture.movement.rope_motion.pending_walk_push) > 0.0, "inactive restores position-only walk rebound")
		for tick in range(6):
			fixture.tick()
		check(fixture.audio.bounces == (1 if dashing else 0), "inactive dash restores rope sound")
	else:
		check(not fixture.movement.is_rope_motion_active(), "760 never gains HUD rope")
	warp.reset()
	fixture.deps.clear()
	fixture.config.clear()
