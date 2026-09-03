extends SceneTree

const Stage2AmbientVisualState := preload("res://scripts/stages/stage2/stage2_ambient_visual_state.gd")
const Stage2AmbientLayoutHelper := preload("res://scripts/stages/stage2/stage2_ambient_layout_helper.gd")
const Stage2AmbientPayloadFactory := preload("res://scripts/stages/stage2/stage2_ambient_payload_factory.gd")
const Stage2PillarBackground := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")

var _failures: Array[String] = []


func _init() -> void:
	_verify_falling_leaf_motion_and_compaction()
	_verify_firefly_wrap()
	_verify_leaf_particle_motion_and_compaction()
	_verify_retained_ambient_lifecycle()
	_verify_background_delegates_ambient_visuals()

	if _failures.is_empty():
		print("stage2_ambient_visual_state_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_falling_leaf_motion_and_compaction() -> void:
	var leaves := [
		{"y": 10.0, "fall_speed": 0.5, "sway_offset": 0.0, "rotation": 0.0, "rot_speed": 0.1},
		{"y": 160.0, "fall_speed": 0.5, "sway_offset": 0.0, "rotation": 0.0, "rot_speed": 0.1},
	]
	Stage2AmbientVisualState.update_falling_leaves(leaves, 1.0, Vector2(200.0, 150.0))
	_expect(leaves.size() == 1, "ambient visual state should compact fallen leaves outside layout")
	var leaf: Dictionary = leaves[0]
	_expect(is_equal_approx(float(leaf.get("y", 0.0)), 40.0), "ambient visual state should advance leaf y")
	_expect(is_equal_approx(float(leaf.get("sway_offset", 0.0)), 1.5), "ambient visual state should advance leaf sway")
	_expect(is_equal_approx(float(leaf.get("rotation", 0.0)), 6.0), "ambient visual state should advance leaf rotation")


func _verify_firefly_wrap() -> void:
	var fireflies := [{
		"x": 130.0,
		"y": -40.0,
		"phase": 0.0,
		"speed": 0.0,
	}]
	Stage2AmbientVisualState.update_fireflies(fireflies, 1.0, Vector2(100.0, 80.0))
	var fly: Dictionary = fireflies[0]
	_expect(is_equal_approx(float(fly.get("x", 0.0)), -25.0), "ambient visual state should wrap fireflies on x bounds")
	_expect(is_equal_approx(float(fly.get("y", 0.0)), 105.0), "ambient visual state should wrap fireflies on y bounds")


func _verify_leaf_particle_motion_and_compaction() -> void:
	var particles := [
		{"life": 1.0, "pos": Vector2(5.0, 6.0), "vel": Vector2(10.0, 20.0), "rot": 0.0, "spin": 2.0},
		{"life": 0.05, "pos": Vector2.ZERO, "vel": Vector2.ZERO},
	]
	Stage2AmbientVisualState.update_leaf_particles(particles, 0.1)
	_expect(particles.size() == 1, "ambient visual state should compact expired leaf particles")
	var particle: Dictionary = particles[0]
	_expect(is_equal_approx(float(particle.get("life", 0.0)), 0.9), "ambient visual state should decrement leaf particle life")
	_expect(Vector2(particle.get("pos", Vector2.ZERO)).y > 6.0, "ambient visual state should advance leaf particle y")
	_expect(Vector2(particle.get("vel", Vector2.ZERO)).y > 20.0, "ambient visual state should apply leaf particle gravity")
	_expect(is_equal_approx(float(particle.get("rot", 0.0)), 0.2), "ambient visual state should advance leaf particle rotation")


func _verify_retained_ambient_lifecycle() -> void:
	var state := Stage2AmbientVisualState.new()
	var layout_helper := Stage2AmbientLayoutHelper.new()
	var payload_factory := Stage2AmbientPayloadFactory.new()
	state.reset(2206)
	_expect(state.time == 0.0 and state.falling_leaves.is_empty(), "retained ambient state should reset its full baseline")
	_expect(state.ensure_layout(
		Vector2(1280.0, 800.0),
		Vector2(260.0, 0.0),
		Vector2(760.0, 750.0),
		layout_helper,
		payload_factory,
		3,
		6
	), "retained ambient state should build a new layout")
	_expect(state.falling_leaves.size() == 3 and state.fireflies.size() == 6, "retained ambient state should own layout collections")
	_expect(not state.ensure_layout(
		Vector2(1280.0, 800.0),
		Vector2(260.0, 0.0),
		Vector2(760.0, 750.0),
		layout_helper,
		payload_factory,
		3,
		6
	), "retained ambient state should reuse an unchanged layout")
	state.raise_excitement(1.0)
	var excited: float = state.excitement
	state.advance_ambient(0.1, layout_helper, payload_factory, 0.0, 5)
	_expect(is_equal_approx(state.time, 0.1), "retained ambient state should own elapsed presentation time")
	_expect(state.excitement < excited, "retained ambient state should decay excitement")
	state.append_leaf_particle({"life": 1.0, "pos": Vector2.ZERO, "vel": Vector2.ZERO}, 1)
	state.append_leaf_particle({"life": 1.0, "pos": Vector2.ONE, "vel": Vector2.ZERO}, 1)
	_expect(state.leaf_particles.size() == 1, "retained ambient state should enforce the leaf-particle cap")
	_expect(Vector2(state.leaf_particles[0].get("pos", Vector2.ZERO)) == Vector2.ONE, "leaf-particle cap should retain the newest entry")
	state.advance_leaf_particles(0.1)
	_expect(float(state.leaf_particles[0].get("life", 1.0)) < 1.0, "retained ambient state should advance leaf-particle lifetime")


func _verify_background_delegates_ambient_visuals() -> void:
	var source: String = FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_pillar_background.gd")
	_expect(
		source.find("var ambient_state: Object = Stage2AmbientVisualState.new()") >= 0,
		"Stage 2 background should retain the ambient visual state owner"
	)
	_expect(
		source.find("ambient_state.ensure_layout") >= 0,
		"Stage 2 background should delegate ambient layout lifecycle"
	)
	_expect(
		source.find("ambient_state.advance_ambient") >= 0,
		"Stage 2 background should delegate ambient frame progression"
	)
	_expect(source.find("var ambient_time := 0.0") < 0, "Stage 2 background should not duplicate ambient time storage")

	var background := Stage2PillarBackground.new()
	background.ambient_layout_size = Vector2(100.0, 80.0)
	background.falling_leaves = [{"y": 10.0, "fall_speed": 0.5, "sway_offset": 0.0, "rotation": 0.0, "rot_speed": 0.1}]
	background.fireflies = [{"x": 20.0, "y": 20.0, "phase": 0.0, "speed": 1.0}]
	background.leaf_particles = [{"life": 1.0, "pos": Vector2(5.0, 6.0), "vel": Vector2(10.0, 20.0)}]
	background.update(0.1, {}, {})
	_expect(background.falling_leaves.size() >= 1, "Stage 2 background should keep delegated live leaves")
	var leaf: Dictionary = background.falling_leaves[0]
	var fly: Dictionary = background.fireflies[0]
	var particle: Dictionary = background.leaf_particles[0]
	_expect(float(leaf.get("y", 0.0)) > 10.0, "Stage 2 background should use delegated leaf motion")
	_expect(float(fly.get("x", 0.0)) > 20.0, "Stage 2 background should use delegated firefly drift")
	_expect(float(particle.get("life", 0.0)) < 1.0, "Stage 2 background should use delegated leaf particle decay")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
