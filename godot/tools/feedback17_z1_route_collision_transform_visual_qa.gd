extends SceneTree

const TowerAscentRouteCollisionFxRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_ORIGIN := Vector2(535.0, 154.0)
const PLAYFIELD_SCALE := Vector2(1.2, 1.2)
const IMPACT_POSITION := Vector2(520.0, 410.0)
const SHAKE_OFFSET := Vector2(9.0, -6.0)
const BACKGROUND := Color("071018")
const OUTPUT_DIR := "res://.godot/codex_artifacts/feedback17_z1_route_collision_transform"


class CaptureCanvas:
	extends Node2D

	var renderer: Object = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND, true)
		draw_set_transform(PLAYFIELD_ORIGIN, 0.0, PLAYFIELD_SCALE)
		renderer.draw_pickup_events(self, [_build_event_model()])
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _build_event_model() -> Dictionary:
		var center := IMPACT_POSITION + SHAKE_OFFSET
		return {
			"id": 17,
			"kind": "gold",
			"center": center,
			"progress": 0.18,
			"alpha": 1.0,
			"flare_radius": 11.0,
			"burst_scale": 1.0,
			"halo_scale": 1.0,
			"halo_alpha": 1.0,
			"fragments": [
				{"position": center + Vector2(-16.0, -7.0), "size": 4.0, "rotation": 0.2, "shape_variant": 0},
				{"position": center + Vector2(18.0, 9.0), "size": 3.5, "rotation": -0.4, "shape_variant": 1},
			],
			"sparkles": [
				{"position": center + Vector2(-8.0, 17.0), "size": 3.0, "twinkle_phase": 0.3},
				{"position": center + Vector2(11.0, -18.0), "size": 2.8, "twinkle_phase": 1.1},
			],
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback17 Z1 visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback17 Z1 visual QA requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create feedback17 Z1 capture directory")
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.renderer = TowerAscentRouteCollisionFxRenderer.new()
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("feedback17 Z1 capture did not materialize")
		return
	var expected_center := PLAYFIELD_ORIGIN + (IMPACT_POSITION + SHAKE_OFFSET) * PLAYFIELD_SCALE
	var raw_center := IMPACT_POSITION + SHAKE_OFFSET
	var impact_lit := _count_lit_pixels(image, Rect2(expected_center - Vector2(48.0, 48.0), Vector2(96.0, 96.0)))
	var raw_lit := _count_lit_pixels(image, Rect2(raw_center - Vector2(48.0, 48.0), Vector2(96.0, 96.0)))
	if impact_lit <= 0:
		_fail("transformed impact region must contain collision FX pixels")
		return
	if raw_lit != 0:
		_fail("untransformed top-left region must contain zero collision FX pixels, got %d" % raw_lit)
		return
	var output_path := output_dir.path_join(
		"feedback17_z1_route_collision_transform_2020x1246.png"
	)
	if image.save_png(output_path) != OK:
		_fail("could not save feedback17 Z1 capture")
		return
	var debug: Dictionary = canvas.renderer.get_debug_snapshot()
	if str(debug.get("path", "")) != "textured" or int(debug.get("textured_draw_count", 0)) < 8:
		_fail("feedback17 Z1 capture did not traverse the textured production owner")
		return
	print("feedback17_z1_route_collision_transform_visual_qa: impact_lit=%d raw_top_left_lit=%d" % [impact_lit, raw_lit])
	print("feedback17_z1_route_collision_transform_visual_qa: formula=offset+(position+shake)*scale")
	print("feedback17_z1_route_collision_transform_visual_qa: capture=%s" % output_path)
	print("feedback17_z1_route_collision_transform_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _count_lit_pixels(image: Image, rect: Rect2) -> int:
	var clipped := rect.intersection(Rect2(Vector2.ZERO, Vector2(image.get_size())))
	var count := 0
	for y in range(int(floor(clipped.position.y)), int(ceil(clipped.end.y))):
		for x in range(int(floor(clipped.position.x)), int(ceil(clipped.end.x))):
			var color := image.get_pixel(x, y)
			var color_delta := (
				absf(color.r - BACKGROUND.r)
				+ absf(color.g - BACKGROUND.g)
				+ absf(color.b - BACKGROUND.b)
			)
			if color_delta > 0.08:
				count += 1
	return count


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
