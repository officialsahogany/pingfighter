extends RefCounted

const DASH_BOOST_PARTICLE_COLORS := [
	Color(0.38, 0.96, 1.0, 1.0),
	Color(0.78, 0.98, 1.0, 1.0),
	Color(1.0, 0.82, 0.22, 1.0),
	Color(1.0, 0.96, 0.68, 1.0),
]


static func build_idle_particle(player_center: Vector2) -> Dictionary:
	var side: float = -1.0 if randi() % 2 == 0 else 1.0
	return {
		"kind": "chukjibu_afterimage",
		"position": Vector2(player_center.x + side * randf_range(24.0, 78.0), player_center.y + randf_range(-13.0, 12.0)),
		"velocity": Vector2(side * randf_range(42.0, 92.0), randf_range(-38.0, -8.0)),
		"rotation": randf_range(-0.2, 0.2),
		"length": randf_range(10.0, 22.0),
		"radius": randf_range(1.0, 2.2),
		"alpha": 220.0 / 255.0,
		"shrink_per_frame": 0.025,
		"color": DASH_BOOST_PARTICLE_COLORS[randi() % DASH_BOOST_PARTICLE_COLORS.size()],
	}
