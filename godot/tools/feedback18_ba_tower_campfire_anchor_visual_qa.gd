extends SceneTree

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerCampfirePresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_asset_catalog.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback18_ba_tower_campfire_anchor"
const FIRE_CENTER := Vector2(380.0, 318.0)
const LOOP_FRAMES: Array[int] = [0, 4, 8, 12]
const LOOP_CROP := Rect2i(260, 150, 240, 220)
const LOOP_PIXEL_DELTA_THRESHOLD := 8
const LOOP_MIN_CHANGED_PIXELS := 1200


class CaptureCanvas:
	extends Node2D

	var renderer: Object
	var bundle: Dictionary
	var receipt: Dictionary = {}
	var flame_frame_index := 5

	func _init(renderer_value: Object, bundle_value: Dictionary) -> void:
		renderer = renderer_value
		bundle = bundle_value

	func _draw() -> void:
		var textures := bundle.get("textures", {}) as Dictionary
		var background := textures.get("background", null) as Texture2D
		draw_texture_rect(
			background,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)),
			false,
			Color.WHITE
		)
		var result: Variant = renderer.call(
			"_draw_campfire_bitmap_art",
			self,
			{
				"ignition_stage": "loop",
				"flame_frame_index": flame_frame_index,
				"ignition_bloom_progress": 1.0,
			},
			bundle,
			1.0,
			Vector2.ZERO,
			FIRE_CENTER
		)
		receipt = result as Dictionary if result is Dictionary else {}


var _viewport: SubViewport
var _canvas: CaptureCanvas


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback18_ba_tower_campfire_anchor_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback18_ba_tower_campfire_anchor_visual_qa requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("Feedback18 BA-1 capture directory creation failed")
		return

	var renderer := TowerAscentFlowRenderer.new()
	var catalog := TowerCampfirePresentationAssetCatalog.new()
	var bundle: Dictionary = catalog.prewarm_all()
	if not bool(bundle.get("ready", false)):
		_fail("Feedback18 BA-1 production campfire bitmap bundle is not ready")
		return
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new(renderer, bundle)
	_viewport.add_child(_canvas)

	var image: Image = await _capture_frame(5)
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("Feedback18 BA-1 invalid 760x750 Vulkan capture")
		return
	var output_path := "%s/tower_campfire_anchor.png" % OUTPUT_DIR
	if image.save_png(output_path) != OK:
		_fail("Feedback18 BA-1 failed to save the tower anchor capture")
		return
	var loop_images: Array[Image] = []
	for frame_index in LOOP_FRAMES:
		var loop_image: Image = await _capture_frame(frame_index)
		if loop_image == null or loop_image.is_empty():
			_fail("Feedback18 BA-2 invalid Vulkan loop frame: %d" % frame_index)
			return
		loop_images.append(loop_image)
	var minimum_changed_pixels := 2147483647
	for loop_index in range(loop_images.size()):
		minimum_changed_pixels = mini(
			minimum_changed_pixels,
			_count_changed_pixels(
				loop_images[loop_index],
				loop_images[(loop_index + 1) % loop_images.size()],
				LOOP_CROP
			)
		)
	if minimum_changed_pixels < LOOP_MIN_CHANGED_PIXELS:
		_fail(
			"Feedback18 BA-2 imported production loop is visually stationary: %d"
			% minimum_changed_pixels
		)
		return
	var loop_strip := Image.create(
		LOOP_CROP.size.x * loop_images.size(),
		LOOP_CROP.size.y,
		false,
		loop_images[0].get_format()
	)
	for loop_index in range(loop_images.size()):
		loop_strip.blit_rect(
			loop_images[loop_index],
			LOOP_CROP,
			Vector2i(LOOP_CROP.size.x * loop_index, 0)
		)
	var loop_output_path := "%s/tower_campfire_loop_00_04_08_12.png" % OUTPUT_DIR
	if loop_strip.save_png(loop_output_path) != OK:
		_fail("Feedback18 BA-2 failed to save the production loop strip")
		return

	var receipt := _canvas.receipt
	var flame_rect: Rect2 = receipt.get("flame_draw_rect", Rect2())
	var inner_window: Rect2 = receipt.get("brazier_inner_window_rect", Rect2())
	var rim_band: Rect2 = receipt.get("brazier_rim_band_rect", Rect2())
	var lower_log_top_y := float(receipt.get("lower_log_top_y", 0.0))
	if (
		str(receipt.get("render_mode", "")) != "bitmap"
		or int(receipt.get("flame_bitmap_draw_count", 0)) != 1
		or not flame_rect.has_area()
		or not inner_window.has_area()
		or not rim_band.has_area()
		or absf(flame_rect.get_center().x - inner_window.get_center().x) > 0.01
		or flame_rect.end.y < rim_band.position.y
		or flame_rect.end.y > rim_band.end.y
		or flame_rect.end.y >= lower_log_top_y
	):
		_fail("Feedback18 BA-1 production renderer receipt failed: %s" % str(receipt))
		return

	print(
		"feedback18_ba_tower_campfire_anchor_visual_qa: "
		+ "production_renderer=TowerAscentFlowRenderer size=760x750"
	)
	print(
		"feedback18_ba_tower_campfire_anchor_visual_qa: "
		+ "flame_bottom_y=%.3f rim_band_y=%.3f..%.3f lower_log_top_y=%.3f"
		% [
			flame_rect.end.y,
			rim_band.position.y,
			rim_band.end.y,
			lower_log_top_y,
		]
	)
	print(
		"feedback18_ba_tower_campfire_anchor_visual_qa: "
		+ "loop_frames=0,4,8,12 loop_changed_pixels_min=%d"
		% minimum_changed_pixels
	)
	print(
		"feedback18_ba_tower_campfire_anchor_visual_qa: "
		+ "captures=tower_campfire_anchor.png,tower_campfire_loop_00_04_08_12.png"
	)
	print("feedback18_ba_tower_campfire_anchor_visual_qa: ok")
	_cleanup()
	quit(0)


func _capture_frame(frame_index: int) -> Image:
	_canvas.flame_frame_index = frame_index
	_canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	return image.duplicate() if image != null and not image.is_empty() else null


func _count_changed_pixels(a: Image, b: Image, region: Rect2i) -> int:
	var changed := 0
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var color_a := a.get_pixel(x, y)
			var color_b := b.get_pixel(x, y)
			var delta := (
				absi(color_a.r8 - color_b.r8)
				+ absi(color_a.g8 - color_b.g8)
				+ absi(color_a.b8 - color_b.b8)
				+ absi(color_a.a8 - color_b.a8)
			)
			changed += 1 if delta > LOOP_PIXEL_DELTA_THRESHOLD else 0
	return changed


func _cleanup() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
	_viewport = null
	_canvas = null


func _fail(message: String) -> void:
	push_error(message)
	_cleanup()
	quit(1)
