extends SceneTree

const Stage2ArachneBossState := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")
const Stage2VariantBossRenderer := preload("res://scripts/stages/stage2/stage2_variant_boss_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const PLAYFIELD_SCALE := 1246.0 / 750.0
const SCALED_GAME_SIZE := PLAYFIELD_SIZE * PLAYFIELD_SCALE
const GAME_OFFSET := Vector2((2020.0 - SCALED_GAME_SIZE.x) * 0.5, 0.0)
const WEB_CENTER := Vector2(380.0, 655.0)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback20_dd1_arachne_web_v2"
const BACKGROUND := Color(0.008, 0.012, 0.022, 1.0)
const PLAYFIELD_BACKGROUND := Color(0.018, 0.030, 0.052, 1.0)


class CaptureCanvas:
	extends Node2D

	var draw_callback: Callable

	func _init(callback: Callable) -> void:
		draw_callback = callback

	func _draw() -> void:
		draw_callback.call(self)


var _renderer: Object
var _viewport: SubViewport
var _canvas: CaptureCanvas
var _context: Dictionary
var _show_paddle_marker := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback20 DD-1 visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback20 DD-1 visual QA requires a Vulkan rendering device")
		return
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR)) != OK:
		_fail("could not create Arachne web evidence directory")
		return
	_renderer = Stage2VariantBossRenderer.new()
	_renderer.prewarm_assets()
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new(Callable(self, "_draw_capture"))
	_viewport.add_child(_canvas)

	_context = _build_context(false)
	var idle := await _capture_frame()
	var idle_status: Dictionary = _renderer.get_arachne_web_pipeline_status()
	var idle_repeat := await _capture_frame()
	var idle_delta := _count_roi_delta(idle, idle_repeat)
	if idle_delta != 0:
		_fail("static idle web must remain pixel-identical, delta=%d" % idle_delta)
		return
	if int(idle_status.get("warped_count", -1)) != 0:
		_fail("idle separated paddle unexpectedly activated web warp")
		return
	var strong_lit := _count_strong_lit_pixels(idle)
	if strong_lit < 45:
		_fail("approved ADD web is not legible on the dark stage, strong_lit=%d" % strong_lit)
		return
	if idle.save_png(OUTPUT_DIR.path_join("01_idle.png")) != OK:
		_fail("could not save idle evidence")
		return

	_context = _build_context(true)
	var passing := await _capture_frame()
	var passing_status: Dictionary = _renderer.get_arachne_web_pipeline_status()
	var passing_delta := _count_roi_delta(idle, passing)
	if passing_delta < 20:
		_fail("paddle passage did not deform local web pixels, delta=%d" % passing_delta)
		return
	if int(passing_status.get("warped_count", 0)) != 1:
		_fail("production renderer did not activate exactly one contact warp")
		return
	_show_paddle_marker = true
	var passing_evidence := await _capture_frame()
	if passing_evidence.save_png(OUTPUT_DIR.path_join("02_paddle_pass.png")) != OK:
		_fail("could not save paddle-passage evidence")
		return
	_show_paddle_marker = false
	_context = _build_context(false)
	var edge_traps: Array = _context.get("arachne_web_traps", [])
	var edge_trap: Dictionary = edge_traps[0]
	edge_trap["pos"] = Vector2(0.0, WEB_CENTER.y)
	edge_traps[0] = edge_trap
	_context["arachne_web_traps"] = edge_traps
	var clipped_edge := await _capture_frame()
	var clip_leak := _count_left_pillar_web_leak(clipped_edge)
	if clip_leak != 0:
		_fail("playfield-clipped web leaked into the left pillar, pixels=%d" % clip_leak)
		return
	print(
		"feedback20_dd1_arachne_web_visual_qa: strong_lit=%d idle_delta=%d passing_delta=%d clip_leak=%d" % [
			strong_lit,
			idle_delta,
			passing_delta,
			clip_leak,
		]
	)
	print("feedback20_dd1_arachne_web_visual_qa: evidence_dir=%s" % ProjectSettings.globalize_path(OUTPUT_DIR))
	print("feedback20_dd1_arachne_web_visual_qa: ok")
	quit(0)


func _capture_frame() -> Image:
	_canvas.queue_redraw()
	for _frame in range(5):
		await process_frame
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("Arachne web QA did not produce a 2020x1246 framebuffer")
		return Image.new()
	return image


func _draw_capture(canvas: CanvasItem) -> void:
	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND, true)
	canvas.draw_rect(Rect2(GAME_OFFSET, SCALED_GAME_SIZE), PLAYFIELD_BACKGROUND, true)
	canvas.draw_set_transform(GAME_OFFSET, 0.0, Vector2.ONE * PLAYFIELD_SCALE)
	_renderer.draw(canvas, _context)
	if _show_paddle_marker:
		var player_rect := Rect2(
			_context.get("player_pos", Vector2.ZERO),
			_context.get("player_paddle_size", Vector2(155.0, 50.0))
		)
		canvas.draw_rect(player_rect, Color(0.08, 0.34, 0.42, 0.62), true)
		canvas.draw_rect(player_rect, Color(0.48, 0.96, 1.0, 0.92), false, 2.0)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _build_context(paddle_passing: bool) -> Dictionary:
	var state: Object = Stage2ArachneBossState.new()
	state.web_traps = [{
		"pos": WEB_CENTER,
		"radius": 50.0,
		"remaining": 4.0,
		"expand": 0.0,
		"visual_rotation": 0.31,
		"rage": false,
		"golden": false,
	}]
	var context := {
		"current_stage": 2,
		"stage_boss_variant": "arachne",
		"boss_pos": Vector2(315.0, 25.0),
		"boss_draw_pos": Vector2(315.0, 25.0),
		"boss_paddle_size": Vector2(130.0, 52.0),
		"boss_hitbox_height": 52.0,
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 310.0),
		"player_pos": Vector2(302.5, 640.0) if paddle_passing else Vector2(55.0, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"game_offset": GAME_OFFSET,
		"game_size": SCALED_GAME_SIZE,
		"render_scale": PLAYFIELD_SCALE,
	}
	context.merge(state.get_actor_draw_context(), true)
	return context


func _count_strong_lit_pixels(image: Image) -> int:
	var roi := _web_roi()
	var count := 0
	for y in range(roi.position.y, roi.end.y):
		for x in range(roi.position.x, roi.end.x):
			var pixel := image.get_pixel(x, y)
			var luminance := pixel.r * 0.2126 + pixel.g * 0.7152 + pixel.b * 0.0722
			if luminance >= 0.42:
				count += 1
	return count


func _count_roi_delta(first: Image, second: Image) -> int:
	var roi := _web_roi()
	var count := 0
	for y in range(roi.position.y, roi.end.y):
		for x in range(roi.position.x, roi.end.x):
			var a := first.get_pixel(x, y)
			var b := second.get_pixel(x, y)
			var delta := absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
			if delta > 0.018:
				count += 1
	return count


func _count_left_pillar_web_leak(image: Image) -> int:
	var screen_y := roundi(WEB_CENTER.y * PLAYFIELD_SCALE)
	var start_x := maxi(0, floori(GAME_OFFSET.x) - 115)
	var end_x := maxi(start_x, floori(GAME_OFFSET.x) - 2)
	var start_y := maxi(0, screen_y - 115)
	var end_y := mini(image.get_height(), screen_y + 115)
	var count := 0
	for y in range(start_y, end_y):
		for x in range(start_x, end_x):
			var pixel := image.get_pixel(x, y)
			var luminance := pixel.r * 0.2126 + pixel.g * 0.7152 + pixel.b * 0.0722
			if luminance >= 0.12:
				count += 1
	return count


func _web_roi() -> Rect2i:
	var screen_center := GAME_OFFSET + WEB_CENTER * PLAYFIELD_SCALE
	return Rect2i(Vector2i(screen_center) - Vector2i(115, 115), Vector2i(230, 230))


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
