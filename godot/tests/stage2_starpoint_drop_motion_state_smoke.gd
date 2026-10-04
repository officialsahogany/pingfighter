extends SceneTree

const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const StarpointDropMotionState := preload("res://scripts/stages/common/starpoint_drop_motion_state.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_drop_motion_updates_payload()
	_verify_drop_motion_expires_payload()
	_verify_drop_motion_bounces_at_bounds()
	_verify_drop_motion_culls_at_floor_edge()
	_verify_drop_bounces_on_raised_shield_plate()
	_verify_drop_rolls_off_lens_plate()
	_verify_owners_pass_shield_plate()
	_verify_background_delegates_drop_motion()
	_verify_background_hides_stale_starpoint_host()

	if _failures.is_empty():
		print("stage2_starpoint_drop_motion_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_drop_motion_updates_payload() -> void:
	var drop := {
		"life": 10.0,
		"pos": Vector2(100.0, 100.0),
		"vel": Vector2(2.0, 3.0),
		"size": 12.0,
		"float_timer": 0.0,
		"rotation": 0.0,
		"rotation_speed": 0.5,
		"glow_timer": 0.0,
	}
	var alive := StarpointDropMotionState.update_drop(drop, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7)
	_expect(alive, "starpoint drop motion should keep live drops")
	_expect(Vector2(drop.get("pos", Vector2.ZERO)).y > 100.0, "starpoint drop motion should advance y position")
	_expect(Vector2(drop.get("vel", Vector2.ZERO)).y > 3.0, "starpoint drop motion should accelerate fall speed")
	_expect(float(drop.get("glow_intensity", 0.0)) > 0.7, "starpoint drop motion should update glow")


func _verify_drop_motion_expires_payload() -> void:
	var drop := {
		"life": 0.5,
		"pos": Vector2(100.0, 100.0),
		"vel": Vector2.ZERO,
	}
	var alive := StarpointDropMotionState.update_drop(drop, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7)
	_expect(not alive, "starpoint drop motion should expire dead drops")


func _verify_drop_motion_bounces_at_bounds() -> void:
	var drop := {
		"life": 10.0,
		"pos": Vector2(4.0, 100.0),
		"vel": Vector2(-3.0, 0.0),
		"size": 12.0,
	}
	var alive := StarpointDropMotionState.update_drop(drop, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7)
	_expect(alive, "starpoint drop motion should keep bounced drops alive")
	_expect(is_equal_approx(Vector2(drop.get("pos", Vector2.ZERO)).x, 12.0), "starpoint drop motion should clamp left bound")
	_expect(Vector2(drop.get("vel", Vector2.ZERO)).x > 0.0, "starpoint drop motion should bounce x velocity inward")


func _verify_drop_motion_culls_at_floor_edge() -> void:
	var drop := {
		"life": 10.0,
		"pos": Vector2(100.0, 744.2),
		"vel": Vector2.ZERO,
		"size": 12.0,
	}
	var alive := StarpointDropMotionState.update_drop(drop, 0.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7)
	_expect(not alive, "starpoint drop motion should cull when the rendered bottom edge reaches the floor")


func _shield_test_drop(pos: Vector2, vel: Vector2) -> Dictionary:
	return {"life": 600.0, "pos": pos, "vel": vel, "size": 12.0, "float_timer": 0.0, "rotation": 0.0, "rotation_speed": 0.0, "glow_timer": 0.0}


func _verify_drop_bounces_on_raised_shield_plate() -> void:
	# User 2026-10-05 "벼락방패 활성화중에 무혼이 벼락방패 방패 위로 떨어지면 방패에 닿아서 물리적으로 튕겨나가게":
	# a 무혼 falling on 벼리's raised plate bounces on it instead of passing through to the paddle
	# under it. A plate without a profile is a flat slab.
	var plate := {"center": Vector2(380.0, 600.0), "axis_right": Vector2(1.0, 0.0), "half_size": Vector2(210.0, 34.4)}
	var resting_y: float = 600.0 - 34.4 - 12.0
	var drop := _shield_test_drop(Vector2(380.0, 420.0), Vector2(0.0, 2.0))
	var deepest := 0.0
	var rebound := 0.0
	var alive := true
	for _frame in range(180):
		alive = alive and StarpointDropMotionState.update_drop(drop, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7, [], plate)
		deepest = maxf(deepest, Vector2(drop.get("pos", Vector2.ZERO)).y)
		rebound = minf(rebound, Vector2(drop.get("vel", Vector2.ZERO)).y)
	_expect(alive, "A 무혼 on the raised plate should stay alive")
	_expect(deepest <= resting_y + 0.01, "A 무혼 must not sink into the raised plate, deepest %.2f vs %.2f" % [deepest, resting_y])
	_expect(rebound < -3.0, "A 무혼 hitting the raised plate should bounce up, strongest rebound %.2f" % rebound)
	_expect(absf(Vector2(drop.get("pos", Vector2.ZERO)).y - resting_y) <= 1.0, "A bounced 무혼 should come to rest on a flat plate")
	# Control: the same fall without a plate goes straight past that height.
	var free_drop := _shield_test_drop(Vector2(380.0, 420.0), Vector2(0.0, 2.0))
	var free_deepest := 0.0
	for _frame in range(60):
		if not StarpointDropMotionState.update_drop(free_drop, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7, [], {}):
			break
		free_deepest = maxf(free_deepest, Vector2(free_drop.get("pos", Vector2.ZERO)).y)
	_expect(free_deepest > 600.0, "Control: without a plate the 무혼 falls past the plate, deepest %.2f" % free_deepest)
	# A tilted plate (folding / swinging) sheds it toward its low end.
	var tilt := deg_to_rad(30.0)
	var tilted := {"center": Vector2(380.0, 600.0), "axis_right": Vector2(cos(tilt), sin(tilt)), "half_size": Vector2(210.0, 34.4)}
	var slide := _shield_test_drop(Vector2(380.0, 420.0), Vector2(0.0, 2.0))
	for _frame in range(60):
		StarpointDropMotionState.update_drop(slide, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7, [], tilted)
	_expect(Vector2(slide.get("pos", Vector2.ZERO)).x > 400.0, "A tilted plate should shed the 무혼 toward its low end, x %.1f" % Vector2(slide.get("pos", Vector2.ZERO)).x)
	# No plate is the old motion, byte for byte.
	var plain := _shield_test_drop(Vector2(200.0, 300.0), Vector2(1.5, -3.0))
	var with_empty: Dictionary = plain.duplicate(true)
	StarpointDropMotionState.update_drop(plain, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7, [])
	StarpointDropMotionState.update_drop(with_empty, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7, [], {})
	_expect(var_to_str(plain) == var_to_str(with_empty), "An empty shield plate must leave the drop motion unchanged")


func _verify_drop_rolls_off_lens_plate() -> void:
	# The drawn plate is a lens (thick crest, pointed tips). A 무혼 landing on it never sinks
	# under the drawn face, bounces, then rolls down the convex top and off the near tip.
	var profile := PackedFloat32Array()
	for i in range(21):
		profile.append(34.4 * (1.0 - absf(float(i) - 10.0) / 10.0))
	var plate := {"center": Vector2(380.0, 600.0), "axis_right": Vector2(1.0, 0.0), "half_size": Vector2(210.0, 34.4), "half_thickness_profile": profile}
	_expect(is_equal_approx(StarpointDropMotionState.plate_face_at(plate, 0.0).x, 34.4), "Fixture: the lens crest should be 34.4 thick")
	_expect(is_equal_approx(StarpointDropMotionState.plate_face_at(plate, 105.0).x, 17.2), "Fixture: halfway to a tip the lens should be half as thick")
	var drop := _shield_test_drop(Vector2(450.0, 420.0), Vector2(0.0, 2.0))
	var worst_sink := -999.0
	var rebound := 0.0
	var left_plate := false
	for _frame in range(240):
		if not StarpointDropMotionState.update_drop(drop, 1.0, 0.0, 760.0, 750.0, 12.0, 12.0, 0.25, 0.7, [], plate):
			break
		var pos: Vector2 = drop.get("pos", Vector2.ZERO)
		var along: float = pos.x - 380.0
		if absf(along) <= 210.0 and pos.y < 600.0:
			worst_sink = maxf(worst_sink, pos.y - (600.0 - StarpointDropMotionState.plate_face_at(plate, along).x - 12.0))
		elif absf(along) > 210.0:
			left_plate = true
		rebound = minf(rebound, Vector2(drop.get("vel", Vector2.ZERO)).y)
	_expect(worst_sink <= 0.6, "A 무혼 must not sink under the drawn lens face, worst %.2f px" % worst_sink)
	_expect(rebound < -2.0, "A 무혼 landing on the lens should bounce, strongest rebound %.2f" % rebound)
	_expect(left_plate, "A 무혼 on the convex lens should roll off its tip, last x %.1f" % Vector2(drop.get("pos", Vector2.ZERO)).x)


func _verify_owners_pass_shield_plate() -> void:
	# Every 무혼 owner resolves 벼리's plate once per update and hands it to update_drop, so the
	# shield blocks 무혼 on every stage (an owner that forgets lets it fall through the plate).
	for path in [
		"res://scripts/stages/stage1/stage1_balloon_starpoint_state.gd",
		"res://scripts/stages/stage2/stage2_starpoint_coordinator.gd",
		"res://scripts/stages/stage3/stage3_starpoint_state.gd",
		"res://scripts/stages/stage4/stage4_bird_starpoint_state.gd",
		"res://scripts/stages/stage5/stage5_hongryun_state.gd",
		"res://scripts/stages/stage6/stage6_tetriser_starpoint_state.gd",
		"res://scripts/stages/stage7/stage7_akamu_starpoint_state.gd",
	]:
		var source: String = FileAccess.get_file_as_string(str(path))
		var call_start: int = source.find("StarpointDropMotionState.update_drop(")
		var call_end: int = source.find("):", call_start)
		var call_text: String = source.substr(call_start, call_end - call_start) if call_start >= 0 and call_end > call_start else ""
		_expect(source.find("StarpointDropMotionState.resolve_shield_plate(context, deps)") >= 0, "%s should resolve 벼리's shield plate for its 무혼" % path)
		_expect(call_text.find("shield_plate") >= 0, "%s should hand the shield plate to update_drop" % path)


func _verify_background_delegates_drop_motion() -> void:
	var paths := [
		"res://scripts/stages/stage1/stage1_balloon_starpoint_state.gd",
		"res://scripts/stages/stage2/stage2_starpoint_coordinator.gd",
		"res://scripts/stages/stage3/stage3_starpoint_state.gd",
		"res://scripts/stages/stage4/stage4_bird_starpoint_state.gd",
	]
	for path in paths:
		var source: String = FileAccess.get_file_as_string(path)
		_expect(
			source.find("StarpointDropMotionState.update_drop") >= 0,
			"%s should delegate starpoint drop motion" % path
		)
	var background := Stage2PillarBackground.new()
	background.starpoint_drops = [{
		"life": 10.0,
		"pos": Vector2(100.0, 100.0),
		"vel": Vector2(2.0, 3.0),
		"size": 12.0,
	}]
	background._update_starpoint_drops(1.0, {
		"current_stage": 2,
		"player_pos": Vector2(700.0, 700.0),
		"player_paddle_size": Vector2(20.0, 20.0),
		"play_left": 0.0,
		"play_right": 760.0,
		"height": 750.0,
	}, {})
	_expect(background.starpoint_drops.size() == 1, "Stage 2 background should keep live moving starpoint drops")
	var updated: Dictionary = background.starpoint_drops[0]
	_expect(Vector2(updated.get("pos", Vector2.ZERO)).y > 100.0, "Stage 2 background should use delegated drop motion")


func _verify_background_hides_stale_starpoint_host() -> void:
	var background_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	var coordinator_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_starpoint_coordinator.gd")
	var renderer_source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_obstacle_visual_renderer.gd")
	_expect(
		background_source.find("obstacle_visual_renderer.hide_starpoint_drops(canvas)") >= 0,
		"Stage 2 overlay draw should hide stale starpoint host slots when no drops remain"
	)
	_expect(
		coordinator_source.find("obstacle_visual_renderer.hide_all_starpoint_drops()") >= 0,
		"Stage 2 starpoint coordinator should hide stale shared host slots on stage exit"
	)
	_expect(
		renderer_source.find("CommonStarpointVisualHost.hide_on_canvas(canvas)") >= 0,
		"Stage 2 starpoint renderer should expose host hiding for empty-drop frames"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
