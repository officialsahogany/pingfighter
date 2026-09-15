extends SceneTree

const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Field := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
var _failures: Array[String] = []

class SixSlots extends RefCounted:
	func get_max_skill_slots() -> int:
		return 6

class Forms extends RefCounted:
	var form := ""
	func is_horn_strawberry_transformed() -> bool:
		return form == "horn_strawberry"
	func is_odins_eye_transformed() -> bool:
		return form == "odins_eye"
	func is_baekrin_mount_active() -> bool:
		return form == "baekrin_mount"

func _init() -> void:
	var layout := Layout.new()
	for character in ["smasher", "viper", "soldier"]:
		for slots in [0, 3, 5, 6]:
			var ctx := {"selected_character_type": character, "max_slots": slots,
				"item_capacity": 4, "boss_card_top_limit": 73.0, "boss_card_size": Vector2(138, 120)}
			var obstacles := layout.build_obstacles(1334, 750, ctx)
			var same := layout.build_obstacles(1334, 750, ctx)
			_expect(is_same(obstacles, same), "same cached array instance")
			_expect(obstacles.is_read_only(), "published array is immutable")
			_expect(obstacles.size() == slots + 10, "PW3 per-slot faces plus exposed caps and N sockets")
			var anchors := Field.get_field_anchors(1334, 750, character, slots, 4, 73, Vector2(138, 120))
			_expect(anchors.gauge_center == Vector2(147, 650), "accepted gauge anchor x=147")
			for obstacle in obstacles:
				var id := str(obstacle.id)
				if id.begins_with("skill_orb_"):
					_expect(obstacle.center == anchors.skill_orb_centers[int(id.trim_prefix("skill_orb_"))] and obstacle.radius == 24.0, "skill socket matches anchor")
				elif obstacle.shape == "circle":
					var key: String = {"player_gauge": "gauge_center", "player_dash": "player_dash_center", "boss_orb": "boss_orb_center"}[id]
					_expect(obstacle.center == anchors[key] and obstacle.radius == 55.0, "main circle matches anchor")
				else:
					_expect((anchors.item_tray_rect if id.begins_with("item_") else anchors.boss_card_rect).encloses(obstacle.rect), "slot/cap enclosed by shared tray")
				for spawn in [Vector2(667, 650), Vector2(667, 100), Vector2(667, 375)]:
					if obstacle.shape == "circle":
						_expect(spawn.distance_to(obstacle.center) > float(obstacle.radius) + 14.3, "central spawn clear of circle")
					else:
						_expect(not obstacle.rect.grow(14.3).has_point(spawn), "central spawn clear of tray")
	_expect(layout.build_obstacles(760, 750, {}).is_empty(), "760 has no bumper")
	var fixture := Fixture.new()
	var first: Array = fixture.context.hud_obstacles
	var second: Array = fixture.builder.build_update_context(fixture.owner).hud_obstacles
	_expect(is_same(first, second), "owner context preserves array reference")
	_expect(fixture.builder.hud_obstacle_layout.build_count == 1, "steady context does not rebuild obstacles")
	fixture.registry.modules["smasher_skill_config"] = SixSlots.new()
	var expanded: Dictionary = fixture.builder.build_update_context(fixture.owner)
	_expect(expanded.hud_obstacles.size() == 14, "live character max_slots=6 includes all empty sockets, no absent card tray")
	_expect(not is_same(first, expanded.hud_obstacles), "layout change replaces array")
	var ai := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd").new().build_context(fixture.owner, fixture.registry)
	_expect(not ai.has("hud_obstacles"), "A6 prediction context excludes bumpers")
	_test_active_forms(fixture)
	_finish()

func _test_active_forms(fixture: Object) -> void:
	var forms := Forms.new()
	fixture.registry.modules["mythic_item_runtime"] = forms
	fixture.registry.modules["lingpet_egg_runtime"] = forms
	var renderers := {
		"horn_strawberry": preload("res://scripts/hud/horn_strawberry_skill_pillar_renderer.gd").new(),
		"odins_eye": preload("res://scripts/hud/odins_eye_skill_pillar_renderer.gd").new(),
		"baekrin_mount": preload("res://scripts/hud/baekrin_mount_skill_pillar_renderer.gd").new(),
	}
	var base := {"gauge_gap": Field.PLAYER_SKILL_ORB_GAUGE_GAP}
	for form in renderers:
		fixture.registry.modules[form + "_skill_pillar_renderer"] = renderers[form]
		forms.form = form
		var renderer: Object = renderers[form]
		var legacy: Dictionary = renderer.build_skill_orb_context({"transformed": true, "mounted": true}, 0.0, null, base)
		var wide_base := base.duplicate()
		wide_base.field_anchors = Field.get_field_anchors(1334, 750, "smasher")
		var drawn: Dictionary = renderer.build_skill_orb_context({"transformed": true, "mounted": true}, 0.0, null, wide_base)
		var expected: Array = renderer.get_slot_positions(Vector2(147, 650), 55.0, 1.0, legacy)
		var actual: Array = renderer.get_slot_positions(Vector2(147, 650), 55.0, 1.0, drawn)
		_expect(var_to_bytes(expected) == var_to_bytes(actual), form + " wide orbit preserves rendered positions")
		var context: Dictionary = fixture.builder.build_update_context(fixture.owner)
		_expect(context.hud_obstacles.size() == actual.size() + 8, form + " replaces hidden ordinary sockets")
		for index in range(actual.size()):
			_expect(context.hud_obstacles[index + 1].center == actual[index], form + " rendered socket equals bumper")
		_expect(not legacy.has("field_anchors"), form + " legacy context key set unchanged")
	forms.form = ""
	_expect(fixture.builder.build_update_context(fixture.owner).hud_obstacles.size() == 14, "leaving form restores six configured sockets")

func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

func _finish() -> void:
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("battle_hud_obstacle_layout_smoke: ok")
	quit(0 if _failures.is_empty() else 1)
