extends "res://tests/support/hud_bumper_test.gd"

const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Cooldown := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const Renderer := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const Drawer := preload("res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd")
const View := preload("res://scripts/core/battle_view_layout.gd")

func _init() -> void:
	var f := Fixture.new()
	var cooldown := Cooldown.new()
	var renderer := Renderer.new()
	var drawer := Drawer.new()
	f.registry.modules.merge({"stage1_dalji_boss_skill_cooldown_state": cooldown,
		"stage1_dalji_boss_skill_hud_renderer": renderer, "stage1_pillar_scene_drawer": drawer}, true)
	# Deliberately reverse declaration order: displayed top card is whip.
	cooldown.skill_runtime.whip.timer = 1300.0
	f.refresh()
	var cards: Array = f.context.hud_obstacles.filter(func(o: Dictionary) -> bool: return str(o.id).begins_with("boss_card_"))
	expect(cards.size() == 2, "two production card faces")
	if cards.size() == 2:
		expect(cards[0].skill_id == "whip", "payload follows rendered sort order")
		var rect: Rect2 = cards[0].rect
		var position := Vector2(rect.end.x + 2, rect.get_center().y)
		var event := Detector.new().check_hud_obstacles(position, Vector2(-20, 0), 10, f.context)
		expect(event.get("obstacle_id") == "boss_card_0", "top card actual detector")
		f.context.last_hit_by = "player"
		f.context.current_msec = 1000
		var scene := {"ball_pos": position, "ball_vel": Vector2(-20, 0)}
		Processor.new()._process_hud_obstacle(event, scene, f.context, f.deps)
		expect(cooldown.is_ready("whip") and not cooldown.is_ready("spinning_top"), "only displayed top skill ready")
		expect(cooldown.get_progress("whip") == 1.0 and cooldown.get_progress("spinning_top") == 0.0, "elapsed timer means ready at duration")
		cooldown.reset()
		f.hits.reset()
		expect(f.resolve("boss_card_0", "boss").applied.is_empty(), "own boss ball cannot reset card")
		expect(not cooldown.is_ready("whip"), "reverse hitter leaves cooldown")
		# Published last-drawn rectangle wins during a card shuffle.
		var moved_field := Rect2(rect.position + Vector2(-8, 17), rect.size)
		var layout: Dictionary = View.new().build_game_layout(Vector2(1334, 750), 1334.0, 750.0)
		var scale: float = layout.render_scale
		renderer.hud_obstacle_rects["whip"] = Rect2(moved_field.position * scale + layout.game_offset, moved_field.size * scale)
		f.refresh()
		for obstacle in f.context.hud_obstacles:
			if obstacle.get("skill_id") == "whip":
				expect((obstacle.rect as Rect2).is_equal_approx(moved_field), "animated screen rectangle maps to its field collider")
		var cap: Dictionary = {}
		for obstacle in f.context.hud_obstacles:
			if str(obstacle.id).begins_with("boss_tray_cap_top"):
				cap = obstacle
		expect(not cap.is_empty(), "exposed tray cap exists")
		if not cap.is_empty():
			var cap_rect: Rect2 = cap.rect
			var contact := Vector2(cap_rect.get_center().x, cap_rect.position.y - 4)
			var cap_event := Detector.new().check_hud_obstacles(contact, Vector2(0, 20), 10, f.context)
			expect(cap_event.get("obstacle_id") == cap.id, "cap actual detector")
			var cap_scene := {"ball_pos": contact, "ball_vel": Vector2(0, 20)}
			Processor.new()._process_hud_obstacle(cap_event, cap_scene, f.context, f.deps)
			expect(cap_scene.ball_vel.y < 0.0 and f.hits.last_payload.applied.is_empty(), "cap reflects without payload")
		print("PW3_CARD sorted=", cards[0].skill_id, " other=spinning_top cap=reflect_only")
	# Every actual Stage 1 cooldown owner exposes the same operation.
	for script in [preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_cooldown_state.gd"),
		preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_cooldown_state.gd")]:
		var state: Object = script.new()
		var ids: Array = state.skill_runtime.keys()
		expect(state.reset_slot_cooldown(str(ids[0])), "variant resets valid skill")
		expect(state.is_ready(str(ids[0])) and not state.is_ready(str(ids[1])), "variant only one card")
		expect(not state.reset_slot_cooldown("missing"), "variant rejects foreign/pet skill")
	var sanjeok := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd").new()
	expect(sanjeok.reset_slot_cooldown("sanjeok_club_strike") and sanjeok.cooldown_remaining_frames == 0, "sanjeok remaining timer zero")
	expect(not sanjeok.reset_slot_cooldown("pet"), "sanjeok rejects appended pet")
	finish("boss_card_per_slot_bumper_smoke")
