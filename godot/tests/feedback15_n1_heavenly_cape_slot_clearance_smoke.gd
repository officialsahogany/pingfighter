extends SceneTree

const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")

const GAME_OFFSET := Vector2(630.0, 248.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const HEAVENLY_CAPE_SLOT_START_ANGLE := 132.0
const SLOT_FRAME_HALF_SIZE := 32.0
const SLOT_VISUAL_HALF_SIZE := 38.0

var _failures: Array[String] = []


func _init() -> void:
	_verify_six_slot_playfield_clearance()
	_verify_one_through_five_slot_layouts_are_unchanged()
	if _failures.is_empty():
		print("feedback15_n1_heavenly_cape_slot_clearance_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_six_slot_playfield_clearance() -> void:
	var layout := Stage1PillarUiLayout.new()
	var renderer := SmasherSkillOrbRenderer.new()
	var live_layout: Dictionary = layout.build_layout(GAME_OFFSET, GAME_SIZE, {"height": 750.0})
	var center: Vector2 = live_layout.get("left_center", Vector2.ZERO)
	var orb_radius: float = float(live_layout.get("orb_radius", 55.0))
	var scale_factor: float = float(live_layout.get("scale_factor", 1.0))
	var map_rect := Rect2(GAME_OFFSET, GAME_SIZE)
	_expect(
		is_equal_approx(
			float(SmasherSkillOrbRenderer.HEAVENLY_CAPE_SLOT_START_ANGLE),
			HEAVENLY_CAPE_SLOT_START_ANGLE
		),
		"six-slot owner constant must rotate the Heavenly Cape arc 12 degrees counter-clockwise"
	)
	for character_type in ["smasher", "viper"]:
		var context: Dictionary = _build_orb_context(layout, character_type, 6)
		var positions: Array[Vector2] = renderer.get_slot_positions(
			center,
			orb_radius,
			scale_factor,
			context
		)
		_expect(positions.size() == 6, "%s Heavenly Cape layout must expose six slots" % character_type)
		if positions.size() != 6:
			continue
		var frame_half := Vector2.ONE * SLOT_FRAME_HALF_SIZE * scale_factor
		var visual_half := Vector2.ONE * SLOT_VISUAL_HALF_SIZE * scale_factor
		var frame_rect := Rect2(positions[5] - frame_half, frame_half * 2.0)
		var visual_rect := Rect2(positions[5] - visual_half, visual_half * 2.0)
		_expect(
			not frame_rect.intersects(map_rect),
			"%s sixth slot frame must not overlap the 760x750 central map (right=%.3f map_left=%.3f)"
			% [character_type, frame_rect.end.x, map_rect.position.x]
		)
		_expect(
			not visual_rect.intersects(map_rect),
			"%s sixth slot frame-safe visual bounds must not overlap the central map (right=%.3f map_left=%.3f)"
			% [character_type, visual_rect.end.x, map_rect.position.x]
		)


func _verify_one_through_five_slot_layouts_are_unchanged() -> void:
	var layout := Stage1PillarUiLayout.new()
	var renderer := SmasherSkillOrbRenderer.new()
	var live_layout: Dictionary = layout.build_layout(GAME_OFFSET, GAME_SIZE, {"height": 750.0})
	var center: Vector2 = live_layout.get("left_center", Vector2.ZERO)
	var orb_radius: float = float(live_layout.get("orb_radius", 55.0))
	var scale_factor: float = float(live_layout.get("scale_factor", 1.0))
	var orbit_radius: float = (
		orb_radius
		+ Stage1PillarUiLayout.PLAYER_SKILL_ORB_RADIUS * scale_factor
		+ Stage1PillarUiLayout.PLAYER_SKILL_ORB_GAUGE_GAP
			* (orb_radius / Stage1PillarUiLayout.PILLAR_ORB_RADIUS_BASE)
	)
	for character_type in ["smasher", "viper"]:
		var slot_layout: Dictionary = layout.get_skill_orb_slot_layout(character_type)
		var base_angle: float = float(slot_layout.get("base_angle", 0.0))
		var angle_step: float = float(slot_layout.get("angle_step", 0.0))
		for slot_count in range(1, 6):
			var context: Dictionary = _build_orb_context(layout, character_type, slot_count)
			var positions: Array[Vector2] = renderer.get_slot_positions(
				center,
				orb_radius,
				scale_factor,
				context
			)
			_expect(
				positions.size() == slot_count,
				"%s %d-slot control layout must preserve its slot count" % [character_type, slot_count]
			)
			for index in range(positions.size()):
				var expected_angle: float = base_angle + float(index) * angle_step
				if slot_count == 5 and index == 4:
					expected_angle += 5.0
				var expected_position := center + Vector2(
					cos(deg_to_rad(expected_angle)),
					sin(deg_to_rad(expected_angle))
				) * orbit_radius
				_expect(
					positions[index].distance_to(expected_position) <= 0.01,
					"%s %d-slot control position %d must remain at %.1f degrees"
					% [character_type, slot_count, index, expected_angle]
				)


func _build_orb_context(layout: Object, character_type: String, slot_count: int) -> Dictionary:
	return layout.build_skill_orb_context({
		"selected_character_type": character_type,
		"skill_config_snapshot": {
			"max_slots": slot_count,
			"equipped_skills": [],
			"skill_costs": {},
			"skill_colors": {},
			"cooldown_seconds": {},
		},
	}, null)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
