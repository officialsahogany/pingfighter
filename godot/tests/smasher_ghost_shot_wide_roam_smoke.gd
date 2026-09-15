extends SceneTree

# 빙혼비격(ghost_shot) 영체 배회 × 와이드 전장(실플레이 2026-09-16): 영혼 상태의 공이 맵 전체를
# 돌지 않고 왼쪽에서만 돌던 결함. ball_frame_motion_controller.apply_power_motion 이 파워 모션
# 컨트롤러에 넘기는 축약 컨텍스트에 "width" 가 없어 smasher_ghost_shot_state 가 760 으로
# 떨어졌다(GRT-018 부류: 축약 컨텍스트가 키를 잃는다). 실제 BallUpdateController 경로로
# 1334 에서 배회 x 가 760 을 넘고, 760 에서는 넘지 않는 것을 판정한다.

const BallUpdateController := preload("res://scripts/ball/ball_update_controller.gd")
const SmasherPowerSmashMotionController := preload("res://scripts/characters/smasher_power_smash_motion_controller.gd")
const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")

var _failures: Array[String] = []


class FakeMotionStepper:
	extends RefCounted

	func step(ball_pos: Vector2, delta: Vector2, _ball_vel: Vector2, _context: Dictionary) -> Dictionary:
		return {
			"ball_pos": ball_pos + delta,
			"event": "none",
		}


func _init() -> void:
	var wide := _roam_extent(1334.0)
	var legacy := _roam_extent(760.0)
	_expect(wide.frames > 60, "wide run observed roaming frames (%d)" % wide.frames)
	_expect(wide.max_x > 760.0 + 60.0, "wide field: ghost roams past the old 760 boundary (max x %.1f)" % wide.max_x)
	_expect(wide.max_x <= 1334.0 - 5.0 and wide.min_x >= 5.0, "wide field: ghost stays inside the 1334 field (%.1f..%.1f)" % [wide.min_x, wide.max_x])
	_expect(legacy.frames > 60 and legacy.max_x <= 760.0, "760 field: ghost roams only inside 760 (max x %.1f)" % legacy.max_x)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("smasher_ghost_shot_wide_roam_smoke: ok wide_max_x=%.1f legacy_max_x=%.1f" % [wide.max_x, legacy.max_x])
	quit(0 if _failures.is_empty() else 1)


func _roam_extent(width: float) -> Dictionary:
	var power_state: Object = SmasherPowerSmashState.new()
	power_state.begin_activation(0, 0.0, 0, 30.0, true, 1000)
	power_state.update_freeze(0.0, 0.0)
	var context: Dictionary = _base_context(width)
	var deps: Dictionary = {
		"power_state": power_state,
		"power_motion_controller": SmasherPowerSmashMotionController.new(),
		"motion_stepper": FakeMotionStepper.new(),
	}
	var controller: Object = BallUpdateController.new()
	var max_x := -INF
	var min_x := INF
	var frames := 0
	for frame in range(600):
		context["current_msec"] = 1000 + int(float(frame) * 1000.0 / 60.0)
		var result: Dictionary = controller.update(1.0 / 60.0, context, deps)
		var snapshot: Variant = result.get("snapshot", {})
		if snapshot is Dictionary:
			context.merge(snapshot, true)
		if not power_state.is_ghost_shot_motion_active():
			break
		if bool(context.get("skip_ball_motion_step", false)):
			continue
		var pos: Vector2 = context.get("ball_pos", Vector2.ZERO)
		if pos.x < -500.0:
			continue  # hidden teleport position
		max_x = maxf(max_x, pos.x)
		min_x = minf(min_x, pos.x)
		frames += 1
	return {"max_x": max_x, "min_x": min_x, "frames": frames}


func _base_context(width: float) -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"ball_active": true,
		"ball_pos": Vector2(width * 0.5, 520.0),
		"ball_vel": Vector2(2.0, -11.0),
		"ball_size": 28.6,
		"skip_ball_motion_step": false,
		"ball_impact_boost": 1.0,
		"ball_boost_decay_rate": 0.975,
		"ball_min_boost": 0.70,
		"player_collision_cooldown": 0.0,
		"boss_collision_cooldown": 0.0,
		"vertical_bounce_count": 0,
		"ball_spin_strength": 0.0,
		"ball_spin_direction": 0,
		"drive_ball_active": false,
		"drive_hit_boss": false,
		"drive_speed_increase": 0.0,
		"drive_text_timer_frames": 0.0,
		"special_gauge": 0.0,
		"player_speed": 0.0,
		"boss_vel": 0.0,
		"player_pos": Vector2(width * 0.5 - 77.5, 700.0),
		"boss_pos": Vector2(width * 0.5 - 60.0, 60.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"boss_paddle_size": Vector2(120.0, 40.0),
		"current_stage": 1,
		"width": width,
		"height": 750.0,
		"max_ball_speed": 26.0,
		"power_smash_max_ball_speed": 35.0,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
