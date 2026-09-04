extends RefCounted

const MAGNET_FIELD_PARTICLE_COLORS := [
	Color(214.0 / 255.0, 158.0 / 255.0, 53.0 / 255.0, 1.0),
	Color(1.0, 218.0 / 255.0, 112.0 / 255.0, 1.0),
	Color(55.0 / 255.0, 190.0 / 255.0, 143.0 / 255.0, 1.0),
	Color(226.0 / 255.0, 205.0 / 255.0, 157.0 / 255.0, 1.0),
]
const FORMATION_OFFSET := Vector2(0.0, -54.0)


static func build_particle(player_center: Vector2, rng: RandomNumberGenerator = null) -> Dictionary:
	var presentation_rng: RandomNumberGenerator = rng
	if presentation_rng == null:
		presentation_rng = RandomNumberGenerator.new()
		presentation_rng.randomize()
	var formation_center: Vector2 = player_center + FORMATION_OFFSET
	var angle: float = presentation_rng.randf_range(0.0, TAU)
	var start_pos := formation_center + Vector2(
		cos(angle) * presentation_rng.randf_range(62.0, 150.0),
		sin(angle) * presentation_rng.randf_range(34.0, 82.0)
	)
	var inward: Vector2 = (formation_center - start_pos).normalized()
	var tangent := Vector2(-inward.y, inward.x)
	var velocity: Vector2 = (
		inward * presentation_rng.randf_range(1.6, 2.8)
		+ tangent * presentation_rng.randf_range(-0.28, 0.28)
	)
	return {
		"position": start_pos,
		"velocity": velocity,
		"radius": float(presentation_rng.randi_range(1, 3)),
		"alpha": 220.0 / 255.0,
		"color": MAGNET_FIELD_PARTICLE_COLORS[presentation_rng.randi_range(0, MAGNET_FIELD_PARTICLE_COLORS.size() - 1)],
		"motif": "seal_fleck",
	}
