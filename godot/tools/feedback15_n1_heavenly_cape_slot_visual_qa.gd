extends SceneTree

const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_OFFSET := Vector2(630.0, 248.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const SLOT_FRAME_HALF_SIZE := 32.0


class CaptureCanvas:
	extends Node2D

	var renderer: Object = SmasherSkillOrbRenderer.new()
	var layout: Object = Stage1PillarUiLayout.new()
	var last_slot_rect := Rect2()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.025, 0.035, 0.05), true)
		draw_rect(Rect2(GAME_OFFSET, GAME_SIZE), Color(0.075, 0.095, 0.12), true)
		for y in range(int(GAME_OFFSET.y), int(GAME_OFFSET.y + GAME_SIZE.y), 40):
			draw_line(
				Vector2(GAME_OFFSET.x, float(y)),
				Vector2(GAME_OFFSET.x + GAME_SIZE.x, float(y)),
				Color(0.16, 0.21, 0.26, 0.28),
				1.0
			)
		var live_layout: Dictionary = layout.build_layout(GAME_OFFSET, GAME_SIZE, {"height": 750.0})
		var left_center: Vector2 = live_layout.get("left_center", Vector2.ZERO)
		var orb_radius: float = float(live_layout.get("orb_radius", 55.0))
		var scale_factor: float = float(live_layout.get("scale_factor", 1.0))
		draw_circle(left_center, orb_radius, Color(0.055, 0.10, 0.18, 1.0))
		draw_arc(left_center, orb_radius, 0.0, TAU, 64, Color(0.72, 0.58, 0.27), 5.0, true)
		var skill_ids := ["drive", "plasma", "recovery", "cleanse", "shield_kiting", "magnum_grip"]
		var colors := {
			"drive": Color(0.35, 0.75, 1.0),
			"plasma": Color(0.70, 0.35, 1.0),
			"recovery": Color(0.34, 0.90, 0.64),
			"cleanse": Color(0.88, 0.82, 0.42),
			"shield_kiting": Color(0.38, 0.72, 0.92),
			"magnum_grip": Color(0.94, 0.48, 0.42),
		}
		var orb_context: Dictionary = layout.build_skill_orb_context({
			"selected_character_type": "smasher",
			"special_gauge": 0.0,
			"skill_config_snapshot": {
				"max_slots": 6,
				"equipped_skills": skill_ids,
				"skill_costs": {},
				"skill_colors": colors,
				"cooldown_seconds": {},
			},
		}, null)
		renderer.draw(self, left_center, orb_radius, 0.0, scale_factor, orb_context)
		var positions: Array[Vector2] = renderer.get_slot_positions(
			left_center,
			orb_radius,
			scale_factor,
			orb_context
		)
		if positions.size() == 6:
			var half_size := Vector2.ONE * SLOT_FRAME_HALF_SIZE * scale_factor
			last_slot_rect = Rect2(positions[5] - half_size, half_size * 2.0)
			draw_rect(last_slot_rect, Color(1.0, 0.28, 0.18, 0.92), false, 2.0)
		draw_line(
			Vector2(GAME_OFFSET.x, GAME_OFFSET.y),
			Vector2(GAME_OFFSET.x, GAME_OFFSET.y + GAME_SIZE.y),
			Color(1.0, 0.82, 0.28),
			4.0
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("feedback15 N1 visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("feedback15 N1 visual QA requires the mobile rendering method")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback15_n1_heavenly_cape_slot"
	)
	var label := "after"
	var expect_overlap := false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
		elif argument.begins_with("--label="):
			label = argument.substr("--label=".length()).strip_edges()
		elif argument == "--expect-overlap":
			expect_overlap = true
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create feedback15 N1 capture directory: %s" % output_dir)
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var capture_path := output_dir.path_join(
		"feedback15_n1_%s_2020x1246.png" % label
	)
	if image == null or image.save_png(capture_path) != OK:
		push_error("failed to save feedback15 N1 capture")
		quit(1)
		return
	var map_rect := Rect2(GAME_OFFSET, GAME_SIZE)
	var overlaps := canvas.last_slot_rect.intersects(map_rect)
	if overlaps != expect_overlap:
		push_error(
			"feedback15 N1 overlap expectation failed: expected=%s actual=%s slot_right=%.3f map_left=%.3f"
			% [expect_overlap, overlaps, canvas.last_slot_rect.end.x, map_rect.position.x]
		)
		quit(1)
		return
	print(
		"feedback15_n1_heavenly_cape_slot_visual_qa: label=%s overlap=%s slot_right=%.3f map_left=%.3f"
		% [label, overlaps, canvas.last_slot_rect.end.x, map_rect.position.x]
	)
	print("feedback15_n1_heavenly_cape_slot_visual_qa: production_owner=smasher_skill_orb_renderer")
	print("feedback15_n1_heavenly_cape_slot_visual_qa: capture=%s" % capture_path)
	print("feedback15_n1_heavenly_cape_slot_visual_qa: ok")
	viewport.queue_free()
	quit(0)
