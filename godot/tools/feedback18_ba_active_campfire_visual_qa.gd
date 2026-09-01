extends SceneTree

const ActiveItemEffectController := preload(
	"res://scripts/items/active_item_effect_controller.gd"
)
const ActiveItemRuntimeRenderFacade := preload(
	"res://scripts/items/active_item_runtime_render_facade.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback18_ba_active_campfire"
const CAMPFIRE_ROI := Rect2i(332, 674, 96, 76)
const MIN_VISIBLE_CHANGED_PIXELS := 700
const MAX_CLEARED_CHANGED_PIXELS := 0
const PIXEL_DELTA_THRESHOLD := 8


class QaOwner:
	extends RefCounted

	var player_pos := Vector2(302.5, 700.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var special_gauge := 100.0
	var special_gauge_max := 500.0


class CaptureCanvas:
	extends Node2D

	var facade: Object
	var controller: Object

	func _init(facade_value: Object, controller_value: Object) -> void:
		facade = facade_value
		controller = controller_value

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("10141d"))
		for x in range(0, VIEW_SIZE.x, 40):
			draw_line(
				Vector2(float(x), 0.0),
				Vector2(float(x), float(VIEW_SIZE.y)),
				Color(0.16, 0.20, 0.28, 0.24),
				1.0
			)
		for y in range(0, VIEW_SIZE.y, 40):
			draw_line(
				Vector2(0.0, float(y)),
				Vector2(float(VIEW_SIZE.x), float(y)),
				Color(0.16, 0.20, 0.28, 0.24),
				1.0
			)
		draw_rect(Rect2(302.5, 700.0, 155.0, 50.0), Color("293344"))
		draw_line(Vector2(0.0, 749.0), Vector2(760.0, 749.0), Color("73839b"), 2.0)
		facade.draw_field_items(self, null, null, null, controller)


var _controller: Object
var _facade: Object
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _frames: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback18_ba_active_campfire_visual_qa requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback18_ba_active_campfire_visual_qa requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("Feedback18 BA active campfire capture directory creation failed")
		return

	_controller = ActiveItemEffectController.new()
	_facade = ActiveItemRuntimeRenderFacade.new()
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new(_facade, _controller)
	_viewport.add_child(_canvas)

	if not await _capture("before_use"):
		return
	var owner := QaOwner.new()
	if not _controller.activate_campfire(owner, null):
		_fail("Feedback18 BA-3 production use did not activate the campfire")
		return
	_controller.update_campfires(owner, null, 0.35)
	if (
		not _controller.has_field_effects()
		or _controller.campfires.size() != 1
	):
		_fail("Feedback18 BA-3 use did not arm one production field effect")
		return
	if not await _capture("after_use_visible"):
		return

	_controller.reset()
	if (
		_controller.has_field_effects()
		or not _controller.get_campfire_context().is_empty()
	):
		_fail("Feedback18 BA-3 lifecycle reset did not clear the campfire context")
		return
	if not await _capture("after_lifecycle_clear"):
		return

	var before: Image = _frames.get("before_use", null)
	var visible: Image = _frames.get("after_use_visible", null)
	var cleared: Image = _frames.get("after_lifecycle_clear", null)
	var visible_changed := _count_changed_pixels(before, visible, CAMPFIRE_ROI)
	var cleared_changed := _count_changed_pixels(before, cleared, CAMPFIRE_ROI)
	if visible_changed < MIN_VISIBLE_CHANGED_PIXELS:
		_fail(
			"Feedback18 BA-3 use did not create enough visible campfire pixels: %d"
			% visible_changed
		)
		return
	if cleared_changed > MAX_CLEARED_CHANGED_PIXELS:
		_fail(
			"Feedback18 BA-3 lifecycle clear left %d changed campfire pixels"
			% cleared_changed
		)
		return

	print(
		"feedback18_ba_active_campfire_visual_qa: "
		+ "production_path=ActiveItemEffectController>ActiveItemRuntimeRenderFacade>"
		+ "ActiveItemEffectRenderer>ActiveItemCampfireRenderer"
	)
	print(
		"feedback18_ba_active_campfire_visual_qa: "
		+ "size=760x750 visible_changed_pixels=%d cleared_changed_pixels=%d"
		% [visible_changed, cleared_changed]
	)
	print(
		"feedback18_ba_active_campfire_visual_qa: "
		+ "captures=before_use.png,after_use_visible.png,after_lifecycle_clear.png"
	)
	print("feedback18_ba_active_campfire_visual_qa: ok")
	_cleanup()
	quit(0)


func _capture(frame_name: String) -> bool:
	_canvas.queue_redraw()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("Feedback18 BA-3 invalid capture: %s" % frame_name)
		return false
	var output_path := "%s/%s.png" % [OUTPUT_DIR, frame_name]
	if image.save_png(output_path) != OK:
		_fail("Feedback18 BA-3 failed to save capture: %s" % output_path)
		return false
	_frames[frame_name] = image
	return true


func _count_changed_pixels(a: Image, b: Image, roi: Rect2i) -> int:
	if a == null or b == null or a.is_empty() or b.is_empty():
		return 0
	var changed := 0
	for y in range(roi.position.y, roi.end.y):
		for x in range(roi.position.x, roi.end.x):
			var color_a := a.get_pixel(x, y)
			var color_b := b.get_pixel(x, y)
			if _color_delta(color_a, color_b) > PIXEL_DELTA_THRESHOLD:
				changed += 1
	return changed


func _color_delta(a: Color, b: Color) -> int:
	return (
		absi(a.r8 - b.r8)
		+ absi(a.g8 - b.g8)
		+ absi(a.b8 - b.b8)
		+ absi(a.a8 - b.a8)
	)


func _cleanup() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
	_viewport = null
	_canvas = null
	_controller = null
	_facade = null
	_frames.clear()


func _fail(message: String) -> void:
	push_error(message)
	_cleanup()
	quit(1)
