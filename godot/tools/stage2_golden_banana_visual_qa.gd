extends SceneTree

# Windowed Vulkan capture of the Stage 2 golden banana through the production
# playfield entry (`Stage2MonkeyBananaEvent.draw_playfield`, the same call
# `battle_playfield_scene_drawer._draw_stage2_monkey_banana_event` makes).
# Plain landed / golden landed / golden flying / golden bursting side by side;
# the halo is asserted as lit pixels in an annulus OUTSIDE the fruit box that
# stays dark for the plain banana.

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const GameplayStageModuleCatalog := preload("res://scripts/resources/gameplay_stage_module_catalog.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const PLAIN_LANDED_POS := Vector2(190.0, 400.0)
const GOLDEN_LANDED_POS := Vector2(570.0, 400.0)
const GOLDEN_FLYING_POS := Vector2(380.0, 190.0)
const GOLDEN_BURST_POS := Vector2(380.0, 610.0)
const HALO_ANNULUS_INNER := 27.0
const HALO_ANNULUS_OUTER := 54.0
const BACKDROP := Color("101418")
const LIT_LUMINANCE_DELTA := 0.03
const MIN_GOLDEN_HALO_PIXELS := 200
const OUTPUT_DIR := "res://.godot/codex_artifacts/stage2_golden_banana"

var _failed := false


class CaptureCanvas:
	extends Node2D

	var layout: Dictionary = {}
	var context: Dictionary = {}
	var event: Object = null

	func _draw() -> void:
		var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
		var game_size: Vector2 = layout.get("game_size", PLAYFIELD_SIZE)
		var render_scale: float = float(layout.get("render_scale", 1.0))
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("07090c"), true)
		draw_rect(Rect2(game_offset, game_size), BACKDROP, true)
		_draw_labels(game_offset, game_size)
		draw_set_transform(game_offset, 0.0, Vector2.ONE * render_scale)
		event.draw_playfield(self, context, Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_labels(game_offset: Vector2, game_size: Vector2) -> void:
		var font := ThemeDB.fallback_font
		if font == null:
			return
		var right_x := game_offset.x + game_size.x
		draw_string(font, Vector2(52.0, 135.0), "STAGE 2 GOLDEN BANANA", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 27, Color("f3cf68"))
		draw_string(font, Vector2(52.0, 180.0), "PRODUCTION ENTRY", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("d8e5f4"))
		draw_string(font, Vector2(52.0, 211.0), "Stage2MonkeyBananaEvent.draw_playfield", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15, Color("8fb2d4"))
		draw_string(font, Vector2(right_x + 52.0, 135.0), "원숭이 황금바나나", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 25, Color("f3cf68"))
		draw_string(font, Vector2(right_x + 52.0, 180.0), "PLAIN / GOLDEN / FLYING / BURST", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color("a9d9ff"))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("stage2 golden banana visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("stage2 golden banana visual QA requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create capture directory: %s" % output_dir)
		return

	var event: Object = _instantiate_event()
	if event == null:
		return
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(Vector2(VIEW_SIZE), PLAYFIELD_SIZE.x, PLAYFIELD_SIZE.y)
	var context := {
		"current_stage": 2,
		"width": PLAYFIELD_SIZE.x,
		"height": PLAYFIELD_SIZE.y,
		"view_size": Vector2(VIEW_SIZE),
		"game_offset": layout.get("game_offset", Vector2.ZERO),
		"game_size": layout.get("game_size", PLAYFIELD_SIZE),
	}
	event.sync_layout(context)
	event.prewarm_assets()
	_seed_bananas(event)

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.layout = layout
	canvas.context = context
	canvas.event = event
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var capture_path := output_dir.path_join("stage2_golden_banana_2020x1246.png")
	if image == null or image.save_png(capture_path) != OK:
		_fail("failed to save the golden banana capture")
		viewport.queue_free()
		return

	var golden_halo: int = _count_halo_pixels(image, layout, GOLDEN_LANDED_POS)
	var plain_halo: int = _count_halo_pixels(image, layout, PLAIN_LANDED_POS)
	var flying_halo: int = _count_halo_pixels(image, layout, GOLDEN_FLYING_POS)
	var burst_lit: int = _count_halo_pixels(image, layout, GOLDEN_BURST_POS)
	print("stage2_golden_banana_visual_qa: production_entry=Stage2MonkeyBananaEvent.draw_playfield")
	print("stage2_golden_banana_visual_qa: halo_pixels golden_landed=%d plain_landed=%d golden_flying=%d golden_burst=%d" % [golden_halo, plain_halo, flying_halo, burst_lit])
	if golden_halo < MIN_GOLDEN_HALO_PIXELS:
		_fail("golden landed banana halo should light the annulus outside the fruit box (got %d)" % golden_halo)
	if plain_halo != 0:
		_fail("plain banana must not light the halo annulus (got %d)" % plain_halo)
	if flying_halo < MIN_GOLDEN_HALO_PIXELS:
		_fail("golden flying banana halo should light the annulus outside the fruit box (got %d)" % flying_halo)
	if burst_lit <= 0:
		_fail("golden burst flash should light pixels around the burst origin")
	print("stage2_golden_banana_visual_qa: capture=%s" % capture_path)
	viewport.queue_free()
	if _failed:
		quit(1)
		return
	print("stage2_golden_banana_visual_qa: ok")
	quit(0)


func _instantiate_event() -> Object:
	var module_spec: Dictionary = GameplayStageModuleCatalog.MODULES.get("stage2_monkey_banana_event", {})
	var event_script: Script = load(str(module_spec.get("path", ""))) as Script
	if event_script == null:
		_fail("registered Stage 2 monkey-banana production script should load")
		return null
	return event_script.new()


func _seed_bananas(event: Object) -> void:
	event.debug_spawn_landed_banana(PLAIN_LANDED_POS, true, false)
	event.debug_spawn_landed_banana(GOLDEN_LANDED_POS, true, true)
	event.debug_spawn_landed_banana(GOLDEN_FLYING_POS, true, true)
	event.debug_spawn_landed_banana(GOLDEN_BURST_POS, true, true)
	var flying: Dictionary = event.bananas[2]
	flying["state"] = "flying"
	flying["flight_progress"] = 0.5
	flying["rotation_degrees"] = 35.0
	var bursting: Dictionary = event.bananas[3]
	event._trigger_banana_burst(bursting)
	bursting["burst_timer"] = 0.08
	for banana_value in event.bananas:
		(banana_value as Dictionary)["age"] = 0.7


func _count_halo_pixels(image: Image, layout: Dictionary, game_pos: Vector2) -> int:
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	var center: Vector2 = game_offset + game_pos * render_scale
	var inner: float = HALO_ANNULUS_INNER * render_scale
	var outer: float = HALO_ANNULUS_OUTER * render_scale
	var backdrop_luma: float = BACKDROP.get_luminance()
	var count := 0
	for y in range(int(floor(center.y - outer)), int(ceil(center.y + outer)) + 1):
		if y < 0 or y >= image.get_height():
			continue
		for x in range(int(floor(center.x - outer)), int(ceil(center.x + outer)) + 1):
			if x < 0 or x >= image.get_width():
				continue
			var dist: float = Vector2(float(x), float(y)).distance_to(center)
			if dist < inner or dist > outer:
				continue
			var pixel: Color = image.get_pixel(x, y)
			if pixel.get_luminance() > backdrop_luma + LIT_LUMINANCE_DELTA and pixel.r > pixel.b:
				count += 1
	return count


func _fail(message: String) -> void:
	_failed = true
	push_error(message)
	quit(1)
