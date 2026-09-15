extends "res://tests/support/hud_bumper_test.gd"
const Field := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Orbit := preload("res://scripts/hud/smasher_skill_orb_layout.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const Character := preload("res://scripts/characters/player_character_runtime.gd")

func _init() -> void:
	for character in ["smasher", "viper"]:
		var base := 205.0 if character == "smasher" else 195.0
		var step := 33.0 if character == "smasher" else 32.0
		var table := Field.new().get_skill_orb_slot_layout(character, true)
		expect(table.base_angle == base and table.angle_step == step, "wide orbit table " + character)
		var anchors := Field.get_field_anchors(1334, 750, character)
		var context := {"max_slots": 5, "slot_base_angle": table.base_angle, "slot_angle_step": table.angle_step, "gauge_gap": 38.0}
		var points := Orbit.new().get_slot_positions(anchors.gauge_center, 55, 1, context)
		for i in range(5):
			var expected: Vector2 = anchors.gauge_center + Vector2.from_angle(deg_to_rad(base + step * i)) * 117.0
			expect(points[i].distance_to(expected) < 0.001, "angle %s" % (base + step * i))
			expect(points[i].distance_to(anchors.skill_orb_centers[i]) < 0.001, "orbit/anchor equality")
			expect(points[i].y < anchors.gauge_center.y or points[i].x > anchors.gauge_center.x, "playfield-facing hemisphere")
		var legacy := Field.new().get_skill_orb_slot_layout(character)
		expect(legacy.base_angle == base - 40, "760 angle unchanged")
		var resources := Resources.new()
		var path := Resources.SMASHER_WIDE_SKILL_CLUSTER_FRAME_TEXTURE_PATH if character == "smasher" else Resources.VIPER_WIDE_SKILL_CLUSTER_FRAME_TEXTURE_PATH
		expect(not FileAccess.file_exists(path), "A8 bitmap absent at baseline")
		expect(resources._load_optional_texture_resource(path) == null, "optional absent texture null")
		expect(Character.new().get_skill_cluster_frame_texture_key(character, 5, true).contains("_wide_"), "wide texture routing")
		print("PW3_ORBIT ", character, " ", base, "..", base + step * 4, " optional=null")
	finish("skill_orb_orbit_rotation_smoke")
