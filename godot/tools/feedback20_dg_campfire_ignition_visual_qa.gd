extends SceneTree

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerCampfirePresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_asset_catalog.gd"
)
const TowerCampfirePresentationState := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_state.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const GATHER_LAST_SAMPLE_SEC := 0.7166666667
const BLOOM_FIRST_FRAME_DELTA_SEC := 1.0 / 60.0
const MAX_ANCHOR_DISTANCE_PX := 2.0
const MIN_STAGE_CHANGED_PIXELS := 64
const DEFAULT_OUTPUT_DIR := (
	"res://.godot/codex_captures/feedback20_dg_campfire_ignition"
)

var _viewport: SubViewport = null
var _canvas: CaptureCanvas = null


class CaptureCanvas:
	extends Node2D

	var renderer: Object = null
	var bundle: Dictionary = {}
	var presentation: Dictionary = {}
	var receipt: Dictionary = {}

	func _draw() -> void:
		var textures := bundle.get("textures", {}) as Dictionary
		var background := textures.get("background", null) as Texture2D
		draw_texture_rect(
			background,
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)),
			false,
			Color.WHITE
		)
		renderer.call(
			"_draw_campfire_presentation",
			self,
			{
				"content_scale": 1.0,
				"content_offset": Vector2.ZERO,
				"title": "모닥불",
				"actions": [],
			},
			presentation,
			{
				"node_modal_static_hud_lod": false,
				"campfire_presentation_assets": bundle,
			}
		)
		var value: Variant = renderer.call(
			"get_last_campfire_art_draw_receipt"
		)
		receipt = value as Dictionary if value is Dictionary else {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Feedback20 DG visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Feedback20 DG visual QA requires Vulkan")
		return

	var output_dir := _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("Feedback20 DG could not create capture directory: %s" % output_dir)
		return

	var catalog := TowerCampfirePresentationAssetCatalog.new()
	var bundle: Dictionary = catalog.prewarm_all()
	if not bool(bundle.get("ready", false)):
		_fail("Feedback20 DG production campfire bitmap bundle is not ready")
		return

	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_canvas.renderer = TowerAscentFlowRenderer.new()
	_canvas.bundle = bundle
	_viewport.add_child(_canvas)

	var state := TowerCampfirePresentationState.new()
	state.configure(true)
	if not state.ignite():
		_fail("Feedback20 DG production ignition did not start")
		return
	state.advance(0.5)
	state.advance(GATHER_LAST_SAMPLE_SEC - 0.5)
	var gather: Dictionary = state.build_visual_model([])
	if str(gather.get("ignition_stage", "")) != "gather":
		_fail("Feedback20 DG gather capture did not use the gather stage")
		return
	var gather_capture := await _capture(gather)
	if gather_capture.is_empty() or gather_capture.get_size() != VIEW_SIZE:
		_fail("Feedback20 DG gather capture is not 760x750")
		return
	var gather_receipt := _canvas.receipt.duplicate(true)

	state.advance(BLOOM_FIRST_FRAME_DELTA_SEC)
	var bloom: Dictionary = state.build_visual_model([])
	if str(bloom.get("ignition_stage", "")) != "bloom":
		_fail("Feedback20 DG bloom capture did not use the first 60 Hz bloom frame")
		return
	var bloom_capture := await _capture(bloom)
	if bloom_capture.is_empty() or bloom_capture.get_size() != VIEW_SIZE:
		_fail("Feedback20 DG bloom capture is not 760x750")
		return
	var bloom_receipt := _canvas.receipt.duplicate(true)

	var gather_target: Vector2 = gather_receipt.get(
		"wisp_gather_target",
		Vector2.INF
	)
	var bloom_anchor: Vector2 = bloom_receipt.get("flame_anchor", Vector2.INF)
	var gather_flame_rect: Rect2 = gather_receipt.get("flame_draw_rect", Rect2())
	var expected_target := bloom_anchor - Vector2(0.0, gather_flame_rect.size.y * 0.42)
	var wisp_positions_value: Variant = gather_receipt.get("wisp_positions", [])
	var wisp_positions: Array = (
		wisp_positions_value as Array
		if wisp_positions_value is Array
		else []
	)
	var max_wisp_distance := 0.0
	for position_value: Variant in wisp_positions:
		if position_value is Vector2:
			max_wisp_distance = maxf(
				max_wisp_distance,
				(position_value as Vector2).distance_to(expected_target)
			)
	if (
		wisp_positions.size() != 3
		or gather_target.distance_to(expected_target) > 0.01
		or max_wisp_distance > MAX_ANCHOR_DISTANCE_PX
	):
		_fail(
			"Feedback20 DG Vulkan receipt seal failed: wisps=%d target=%.3fpx max=%.3fpx"
			% [
				wisp_positions.size(),
				gather_target.distance_to(expected_target),
				max_wisp_distance,
			]
		)
		return
	var changed_pixels := _count_changed_pixels(gather_capture, bloom_capture)
	if changed_pixels < MIN_STAGE_CHANGED_PIXELS:
		_fail(
			"Feedback20 DG gather/bloom captures did not visibly change: %d pixels"
			% changed_pixels
		)
		return

	var gather_path := output_dir.path_join("01_gather_last_frame.png")
	var bloom_path := output_dir.path_join("02_bloom_first_frame.png")
	var overlay_path := output_dir.path_join("03_gather_bloom_half_overlay.png")
	if gather_capture.save_png(gather_path) != OK:
		_fail("Feedback20 DG could not save gather capture")
		return
	if bloom_capture.save_png(bloom_path) != OK:
		_fail("Feedback20 DG could not save bloom capture")
		return
	var overlay := _make_half_overlay(gather_capture, bloom_capture)
	if overlay.is_empty() or overlay.save_png(overlay_path) != OK:
		_fail("Feedback20 DG could not save the half-overlay comparison")
		return

	print(
		"feedback20_dg_campfire_ignition_visual_qa: "
		+ "renderer=TowerAscentFlowRenderer api=%s adapter=%s size=760x750"
		% [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(),
		]
	)
	print(
		(
			"feedback20_dg_campfire_ignition_visual_qa: "
			+ "gather_target=(%.3f,%.3f) bloom_anchor=(%.3f,%.3f) "
			+ "max_wisp_distance=%.3fpx changed_pixels=%d"
		)
		% [
			gather_target.x,
			gather_target.y,
			bloom_anchor.x,
			bloom_anchor.y,
			max_wisp_distance,
			changed_pixels,
		]
	)
	print(
		"feedback20_dg_campfire_ignition_visual_qa: "
		+ "captures=01_gather_last_frame.png,02_bloom_first_frame.png,"
		+ "03_gather_bloom_half_overlay.png"
	)
	print("feedback20_dg_campfire_ignition_visual_qa: ok")
	_cleanup()
	quit(0)


func _capture(presentation: Dictionary) -> Image:
	_canvas.presentation = presentation
	_canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	return image.duplicate() if image != null and not image.is_empty() else Image.new()


func _make_half_overlay(first: Image, second: Image) -> Image:
	var first_rgba := first.duplicate()
	var second_rgba := second.duplicate()
	first_rgba.convert(Image.FORMAT_RGBA8)
	second_rgba.convert(Image.FORMAT_RGBA8)
	var result := Image.create(
		VIEW_SIZE.x,
		VIEW_SIZE.y,
		false,
		Image.FORMAT_RGBA8
	)
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			result.set_pixel(
				x,
				y,
				first_rgba.get_pixel(x, y).lerp(
					second_rgba.get_pixel(x, y),
					0.5
				)
			)
	return result


func _count_changed_pixels(first: Image, second: Image) -> int:
	var changed := 0
	for y in range(VIEW_SIZE.y):
		for x in range(VIEW_SIZE.x):
			var first_color := first.get_pixel(x, y)
			var second_color := second.get_pixel(x, y)
			var delta := (
				absi(first_color.r8 - second_color.r8)
				+ absi(first_color.g8 - second_color.g8)
				+ absi(first_color.b8 - second_color.b8)
				+ absi(first_color.a8 - second_color.a8)
			)
			changed += 1 if delta > 8 else 0
	return changed


func _resolve_output_dir() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			return argument.trim_prefix("--output-dir=")
	return ProjectSettings.globalize_path(DEFAULT_OUTPUT_DIR)


func _cleanup() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
	_viewport = null
	_canvas = null


func _fail(message: String) -> void:
	push_error(message)
	_cleanup()
	quit(1)
