extends "res://scripts/stages/stage2/stage2_crisis_rock_wall_payload_factory.gd"

# Molewang tunnel-burst rocks: the dig point throws each rock along a parabolic
# arc onto the boss-wall band, reusing the crisis-wall lane picker so the
# scattered rocks keep the same clearance contract as the rage wall.

# 바위를 좀더 미리 흩뿌리기(사용자 2026-09-22): 0.40 + px*0.0005 는 1334 폭 가장자리 바위가 발동 1초
# 뒤에나 앉아 보스가 이미 아래쪽에서 솟는 시점이었다. 발사 간격 0.02초와 합쳐 가장 먼 바위(≈520px)도
# 0.14 + 0.20 + 0.10 ≈ 0.45초, 즉 굴 파기 0.5초 안에 착지한다. 포물선 높이는 그대로고 속도만 빨라진다.
const FLIGHT_BASE_SEC := 0.20
const FLIGHT_PER_PX_SEC := 0.0002
const ARC_BASE_HEIGHT := 48.0
const ARC_PER_PX := 0.06
const ARC_JITTER := 16.0
# The boss band sits at the very top of the playfield, so the arc apex is capped
# to keep the rock center on-screen (the ease-out lerp is ~87.5% home at p=0.5).
const ARC_APEX_MIN_Y := 0.0
const ARC_MID_LERP_WEIGHT := 0.875
const LAUNCH_SHADOW_SCALE := 0.35


func build_tunnel_burst_rock(
	rock_id: int,
	spawn_index: int,
	origin: Vector2,
	rng: RandomNumberGenerator,
	rock_visual_factory: Object,
	y_min: float,
	y_max: float,
	size_scale: float,
	launch_stagger_sec: float,
	rock_life_sec: float,
	reserved_rocks: Array = []
) -> Dictionary:
	var collision_radius := rng.randf_range(25.0, 37.0) * size_scale
	var target_y := rng.randf_range(y_min, y_max)
	# Scatter by the drawn footprint (visual radius = 2x collision radius) so the
	# thrown rocks read as separate stones instead of one merged clump.
	var target := _pick_target(target_y, collision_radius * 2.0, reserved_rocks, rng)
	var distance := origin.distance_to(target)
	var flight_sec := FLIGHT_BASE_SEC + distance * FLIGHT_PER_PX_SEC
	var desired_arc := ARC_BASE_HEIGHT + distance * ARC_PER_PX + rng.randf_range(0.0, ARC_JITTER)
	var mid_y := origin.y + (target.y - origin.y) * ARC_MID_LERP_WEIGHT
	var launch_arc := clampf(desired_arc, 0.0, maxf(0.0, mid_y - ARC_APEX_MIN_Y))
	var seed_value := rng.randi()
	var rock_visual: Dictionary = {}
	if rock_visual_factory != null and rock_visual_factory.has_method("build_visual_data"):
		rock_visual = rock_visual_factory.build_visual_data(collision_radius * 2.0, false, seed_value, rng)
	var rock := {
		"id": rock_id,
		"pos": origin,
		"start_pos": origin,
		"target_pos": target,
		"quake_offset": Vector2.ZERO,
		"falling": true,
		"drop_delay": float(spawn_index) * launch_stagger_sec,
		"fall_timer": flight_sec,
		"fall_total": flight_sec,
		"fall_progress": 0.0,
		"launch_arc": launch_arc,
		"shadow_scale": LAUNCH_SHADOW_SCALE,
		"radius": collision_radius,
		"visual_radius": collision_radius * 2.0,
		"hp": 1,
		"life": rock_life_sec,
		"flash": 0.0,
		"water_target_flash": 0.0,
		"phase": rng.randf_range(0.0, TAU),
		"seed": seed_value,
		"tunnel_burst": true,
		"expire_destroy": true,
	}
	rock.merge(rock_visual, true)
	return rock


func _get_clearance(target: Vector2, radius: float, reserved_rocks: Array) -> float:
	var clearance := INF
	for rock_value in reserved_rocks:
		if not rock_value is Dictionary:
			continue
		var rock: Dictionary = rock_value
		var existing_target: Vector2 = _get_vector2(rock.get("target_pos", rock.get("pos", Vector2.ZERO)), Vector2.ZERO)
		var existing_radius: float = max(0.0, float(rock.get("visual_radius", float(rock.get("radius", 0.0)) * 2.0)))
		clearance = min(clearance, target.distance_to(existing_target) - radius - existing_radius)
	return clearance
