extends RefCounted

var rng := RandomNumberGenerator.new()
var time := 0.0
var excitement := 0.0
var layout_size := Vector2.ZERO
var game_offset := Vector2.ZERO
var game_size := Vector2.ZERO
var falling_leaves: Array = []
var fireflies: Array = []
var leaf_particles: Array = []


func reset(seed_value: int = -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	time = 0.0
	excitement = 0.0
	layout_size = Vector2.ZERO
	game_offset = Vector2.ZERO
	game_size = Vector2.ZERO
	falling_leaves.clear()
	fireflies.clear()
	leaf_particles.clear()


func ensure_layout(
	view_size: Vector2,
	resolved_game_offset: Vector2,
	resolved_game_size: Vector2,
	layout_helper: Object,
	payload_factory: Object,
	initial_leaf_count: int,
	firefly_count: int
) -> bool:
	if layout_helper.is_current_layout(
		view_size,
		resolved_game_offset,
		resolved_game_size,
		layout_size,
		game_offset,
		game_size,
		fireflies
	):
		return false
	layout_size = view_size
	game_offset = resolved_game_offset
	game_size = resolved_game_size
	layout_helper.populate_initial_layout(
		falling_leaves,
		fireflies,
		view_size,
		resolved_game_offset,
		resolved_game_size,
		payload_factory,
		rng,
		initial_leaf_count,
		firefly_count
	)
	return true


func raise_excitement(speed_scale: float) -> void:
	excitement = min(2.0, max(excitement, 1.0 + speed_scale * 0.35))


func advance_ambient(
	delta: float,
	layout_helper: Object,
	payload_factory: Object,
	spawn_rate: float,
	max_leaf_count: int
) -> void:
	if delta <= 0.0:
		return
	time += delta
	if excitement > 0.0:
		excitement = max(0.0, excitement - delta * 0.5)
	update_falling_leaves(falling_leaves, delta, layout_size)
	update_fireflies(fireflies, delta, layout_size)
	if layout_helper.should_spawn_ambient_leaf(layout_size, rng, delta, excitement, spawn_rate):
		append_ambient_leaf(layout_helper, payload_factory, max_leaf_count)


func append_ambient_leaf(layout_helper: Object, payload_factory: Object, max_leaf_count: int) -> void:
	layout_helper.append_ambient_leaf(
		falling_leaves,
		layout_size,
		game_offset,
		game_size,
		payload_factory,
		rng,
		max_leaf_count
	)


func append_leaf_particle(particle: Dictionary, max_particle_count: int) -> void:
	leaf_particles.append(particle)
	trim_leaf_particles(max_particle_count)


func trim_leaf_particles(max_particle_count: int) -> void:
	var keep_count: int = max(0, max_particle_count)
	while leaf_particles.size() > keep_count:
		leaf_particles.pop_front()


func advance_leaf_particles(delta: float) -> void:
	update_leaf_particles(leaf_particles, delta)


static func update_falling_leaves(falling_leaves: Array, delta: float, layout_size: Vector2) -> void:
	var write_index := 0
	var leaf_count := falling_leaves.size()
	for index in range(leaf_count):
		var leaf: Dictionary = falling_leaves[index]
		leaf["y"] = float(leaf.get("y", 0.0)) + float(leaf.get("fall_speed", 0.45)) * delta * 60.0
		leaf["sway_offset"] = float(leaf.get("sway_offset", 0.0)) + 1.5 * delta
		leaf["rotation"] = float(leaf.get("rotation", 0.0)) + float(leaf.get("rot_speed", 0.0)) * delta * 60.0
		if float(leaf.get("y", 0.0)) > layout_size.y + 25.0:
			continue
		falling_leaves[write_index] = leaf
		write_index += 1
	if write_index < leaf_count:
		falling_leaves.resize(write_index)


static func update_fireflies(fireflies: Array, delta: float, layout_size: Vector2) -> void:
	for index in range(fireflies.size()):
		var fly: Dictionary = fireflies[index]
		var phase: float = float(fly.get("phase", 0.0)) + float(fly.get("speed", 0.4)) * delta
		fly["phase"] = phase
		fly["x"] = float(fly.get("x", 0.0)) + sin(phase) * 0.35 * delta * 60.0
		fly["y"] = float(fly.get("y", 0.0)) + cos(phase * 0.7) * 0.2 * delta * 60.0
		if float(fly.get("x", 0.0)) < -25.0:
			fly["x"] = layout_size.x + 25.0
		elif float(fly.get("x", 0.0)) > layout_size.x + 25.0:
			fly["x"] = -25.0
		if float(fly.get("y", 0.0)) < -25.0:
			fly["y"] = layout_size.y + 25.0
		elif float(fly.get("y", 0.0)) > layout_size.y + 25.0:
			fly["y"] = -25.0
		fireflies[index] = fly


static func update_leaf_particles(leaf_particles: Array, delta: float) -> void:
	var write_index := 0
	var particle_count := leaf_particles.size()
	for index in range(particle_count):
		var particle: Dictionary = leaf_particles[index]
		var life: float = float(particle.get("life", 0.0)) - delta
		if life <= 0.0:
			continue
		var pos: Vector2 = _get_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO)
		var vel: Vector2 = _get_vector2(particle.get("vel", Vector2.ZERO), Vector2.ZERO)
		vel.y += 86.0 * delta
		vel *= pow(0.985, delta * 60.0)
		pos += vel * delta
		particle["pos"] = pos
		particle["vel"] = vel
		particle["life"] = life
		particle["rot"] = float(particle.get("rot", 0.0)) + float(particle.get("spin", 0.0)) * delta
		leaf_particles[write_index] = particle
		write_index += 1
	if write_index < particle_count:
		leaf_particles.resize(write_index)


static func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
