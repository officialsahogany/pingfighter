extends SceneTree

const BallRenderer := preload("res://scripts/ball/ball_renderer.gd")
const BattleDrawContext := preload("res://scripts/core/battle_draw_context.gd")
const BattlePlayfieldBallDrawer := preload(
	"res://scripts/core/battle_playfield_ball_drawer.gd"
)
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const BASE_BALL_SIZE := 28.6
const BASE_RENDER_RADIUS := 16.9 * 1.575
const BALL_SPECS := [
	{"label": "0.5x", "scale": 0.5, "pos": Vector2(150.0, 370.0)},
	{"label": "RESTORE 1.0x", "scale": 1.0, "pos": Vector2(380.0, 370.0)},
	{"label": "2.0x", "scale": 2.0, "pos": Vector2(610.0, 370.0)},
]

var _failed := false


class CaptureRoundState:
	extends RefCounted

	func is_waiting_for_serve() -> bool:
		return false

	func does_player_serve() -> bool:
		return true


class RecordingBallRenderer:
	extends RefCounted

	var delegate: Object = BallRenderer.new()
	var consumed_contexts: Array[Dictionary] = []

	func prewarm_assets() -> void:
		delegate.prewarm_assets()

	func prewarm_runtime_nodes(owner: Object) -> void:
		delegate.prewarm_runtime_nodes(owner)

	func draw_current(
		canvas: CanvasItem,
		pos: Vector2,
		context: Dictionary,
		perf_logger: Object = null
	) -> void:
		consumed_contexts.append(context.duplicate(true))
		delegate.draw_current(canvas, pos, context, perf_logger)

	func clear() -> void:
		delegate.clear()


class CaptureRegistry:
	extends RefCounted

	var ball_renderer: Object
	var layout: Object = BattleViewLayout.new()

	func _init(new_ball_renderer: Object) -> void:
		ball_renderer = new_ball_renderer

	func get_instance(key: String) -> Object:
		match key:
			"ball_renderer":
				return ball_renderer
			"battle_view_layout":
				return layout
		return null

	func get_cached_instance(_key: String) -> Object:
		return null


class CaptureCanvas:
	extends Node2D

	var ball_active := true
	var ball_visual_type := "energy"
	var ball_interp_reset_requested := false
	var static_hud_lod := false
	var layout: Dictionary = {}
	var drawer: Object = BattlePlayfieldBallDrawer.new()
	var draw_context_builder: Object = BattleDrawContext.new()
	var recorder: Object = RecordingBallRenderer.new()
	var registry: Object = null
	var round_state: Object = CaptureRoundState.new()

	func _ready() -> void:
		registry = CaptureRegistry.new(recorder)
		# Match the battle boot contract: assets and node FX are ready before the
		# first visible playfield frame, never allocated from _draw().
		recorder.prewarm_assets()
		recorder.prewarm_runtime_nodes(self)

	func _draw() -> void:
		var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
		var game_size: Vector2 = layout.get("game_size", PLAYFIELD_SIZE)
		var render_scale: float = float(layout.get("render_scale", 1.0))
		_draw_full_frame_shell(game_offset, game_size)
		draw_set_transform(game_offset, 0.0, Vector2.ONE * render_scale)
		draw_rect(
			Rect2(Vector2.ZERO, PLAYFIELD_SIZE),
			Color(0.022, 0.042, 0.070, 1.0),
			true
		)
		for x in range(0, int(PLAYFIELD_SIZE.x) + 1, 95):
			draw_line(
				Vector2(float(x), 0.0),
				Vector2(float(x), PLAYFIELD_SIZE.y),
				Color(0.18, 0.32, 0.48, 0.13),
				1.0
			)
		for y in range(0, int(PLAYFIELD_SIZE.y) + 1, 75):
			draw_line(
				Vector2(0.0, float(y)),
				Vector2(PLAYFIELD_SIZE.x, float(y)),
				Color(0.18, 0.32, 0.48, 0.13),
				1.0
			)
		_draw_playfield_header()
		for spec_value in BALL_SPECS:
			var spec: Dictionary = spec_value
			_draw_size_case(spec)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _draw_full_frame_shell(game_offset: Vector2, game_size: Vector2) -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.008, 0.014, 0.027), true)
		draw_rect(
			Rect2(game_offset, game_size),
			Color(0.07, 0.12, 0.18, 1.0),
			true
		)
		var left_width: float = maxf(0.0, game_offset.x)
		var right_x: float = game_offset.x + game_size.x
		var right_width: float = maxf(0.0, float(VIEW_SIZE.x) - right_x)
		draw_rect(
			Rect2(Vector2(28.0, 50.0), Vector2(maxf(0.0, left_width - 56.0), VIEW_SIZE.y - 100.0)),
			Color(0.035, 0.075, 0.115, 0.95),
			true
		)
		draw_rect(
			Rect2(Vector2(right_x + 28.0, 50.0), Vector2(maxf(0.0, right_width - 56.0), VIEW_SIZE.y - 100.0)),
			Color(0.035, 0.075, 0.115, 0.95),
			true
		)
		var accent := Color(0.70, 0.52, 0.20, 0.92)
		draw_line(Vector2(48.0, 82.0), Vector2(left_width - 48.0, 82.0), accent, 3.0)
		draw_line(Vector2(right_x + 48.0, 82.0), Vector2(VIEW_SIZE.x - 48.0, 82.0), accent, 3.0)
		var mode_label := "STATIC HUD LOD / 60 FPS" if static_hud_lod else "HIGH REFRESH LOD / 144 FPS"
		_draw_screen_text(Vector2(56.0, 130.0), "FEEDBACK13 B3", 25, Color(0.92, 0.82, 0.52))
		_draw_screen_text(Vector2(56.0, 174.0), mode_label, 18, Color(0.64, 0.83, 1.0))
		_draw_screen_text(Vector2(56.0, 230.0), "PRODUCTION DRAW", 17, Color(0.74, 0.80, 0.90))
		_draw_screen_text(Vector2(56.0, 260.0), "BattlePlayfieldBallDrawer", 15, Color(0.56, 0.69, 0.84))
		_draw_screen_text(Vector2(right_x + 56.0, 130.0), "ALICE SIZE SHIFT", 24, Color(0.92, 0.82, 0.52))
		_draw_screen_text(Vector2(right_x + 56.0, 174.0), "0.5x / 2.0x / RESTORE", 18, Color(0.64, 0.83, 1.0))
		_draw_screen_text(Vector2(right_x + 56.0, 230.0), "COLLISION = ball_size", 17, Color(0.74, 0.80, 0.90))
		_draw_screen_text(Vector2(right_x + 56.0, 260.0), "RENDER = proportional radius", 15, Color(0.56, 0.69, 0.84))

	func _draw_playfield_header() -> void:
		var font := ThemeDB.fallback_font
		if font == null:
			return
		draw_string(
			font,
			Vector2(80.0, 105.0),
			"옥토선자 여의변화 · 4초 후 복원",
			HORIZONTAL_ALIGNMENT_CENTER,
			600.0,
			28,
			Color(0.92, 0.88, 0.72)
		)
		draw_string(
			font,
			Vector2(100.0, 142.0),
			"collision diameter and rendered energy body stay synchronized",
			HORIZONTAL_ALIGNMENT_CENTER,
			560.0,
			16,
			Color(0.55, 0.70, 0.84)
		)

	func _draw_size_case(spec: Dictionary) -> void:
		var scale: float = float(spec.get("scale", 1.0))
		var pos: Vector2 = spec.get("pos", Vector2.ZERO)
		var collision_radius: float = BASE_BALL_SIZE * scale * 0.5
		var render_radius: float = BASE_RENDER_RADIUS * scale
		# Gold is the physical collision diameter; cyan/white is the actual
		# production-rendered energy ball and its reduced-LOD decoration.
		draw_circle(pos, collision_radius, Color(0.95, 0.66, 0.18, 0.78), false, 2.0)
		var raw_context := {
			"ball_active": true,
			"ball_pos": pos,
			"ball_size": BASE_BALL_SIZE * scale,
			"ball_render_radius": render_radius,
			"ball_visual_type": "energy",
			"ball_vel": Vector2(20.0, -11.0),
			"ball_render_interpolation_enabled": false,
			"selected_character_type": "viper",
			"viper_jetpack_airborne": true,
			"viper_air_strike_flash_timer": 0.2,
			"current_msec": 2000,
			"pillar_hud_static_lod": static_hud_lod,
		}
		drawer.draw_ball(
			self,
			registry,
			draw_context_builder,
			raw_context,
			{"round_state": round_state},
			Vector2.ZERO,
			PLAYFIELD_SIZE.x,
			PLAYFIELD_SIZE.y
		)
		var font := ThemeDB.fallback_font
		if font == null:
			return
		draw_string(
			font,
			pos + Vector2(-90.0, 122.0),
			str(spec.get("label", "")),
			HORIZONTAL_ALIGNMENT_CENTER,
			180.0,
			22,
			Color(0.92, 0.88, 0.72)
		)
		draw_string(
			font,
			pos + Vector2(-90.0, 151.0),
			"diameter %.1f" % (BASE_BALL_SIZE * scale),
			HORIZONTAL_ALIGNMENT_CENTER,
			180.0,
			15,
			Color(0.56, 0.70, 0.84)
		)

	func _draw_screen_text(pos: Vector2, value: String, font_size: int, color: Color) -> void:
		var font := ThemeDB.fallback_font
		if font != null:
			draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback13 B3 visual QA requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("feedback13 B3 visual QA requires Vulkan")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("feedback13 B3 visual QA requires the mobile rendering method")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback13_b3_alice_size_shift"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create B3 capture directory: %s" % output_dir)
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE), PLAYFIELD_SIZE.x, PLAYFIELD_SIZE.y
	)
	var original_max_fps := Engine.max_fps
	var static_result := await _capture(viewport, layout, true, 60)
	var high_result := await _capture(viewport, layout, false, 144)
	Engine.max_fps = original_max_fps
	BattleRenderQuality.reset_cache_for_test()
	if static_result.is_empty() or high_result.is_empty():
		viewport.queue_free()
		quit(1)
		return
	_verify_result(static_result, layout, true, false)
	_verify_result(high_result, layout, false, true)
	var static_image: Image = static_result.get("image", null)
	var high_image: Image = high_result.get("image", null)
	var static_path := output_dir.path_join(
		"feedback13_b3_alice_size_shift_static_hud_lod_2020x1246.png"
	)
	var high_path := output_dir.path_join(
		"feedback13_b3_alice_size_shift_high_refresh_lod_2020x1246.png"
	)
	if (
		static_image == null
		or high_image == null
		or static_image.save_png(static_path) != OK
		or high_image.save_png(high_path) != OK
	):
		push_error("failed to save B3 Alice size-shift captures")
		viewport.queue_free()
		quit(1)
		return
	if _failed:
		viewport.queue_free()
		quit(1)
		return
	print("feedback13_b3_alice_size_shift_visual_qa: production_drawer=BattlePlayfieldBallDrawer scales=0.5/1.0/2.0")
	print("feedback13_b3_alice_size_shift_visual_qa: lod=static_hud/high_refresh")
	print("feedback13_b3_alice_size_shift_visual_qa: captures=2")
	print("feedback13_b3_alice_size_shift_visual_qa: output_dir=%s" % output_dir)
	print("feedback13_b3_alice_size_shift_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _capture(
	viewport: SubViewport,
	layout: Dictionary,
	static_hud_lod: bool,
	max_fps: int
) -> Dictionary:
	Engine.max_fps = max_fps
	BattleRenderQuality.reset_cache_for_test()
	var canvas := CaptureCanvas.new()
	canvas.layout = layout
	canvas.static_hud_lod = static_hud_lod
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var result := {
		"image": image,
		"contexts": canvas.recorder.consumed_contexts.duplicate(true),
		"static_hud_lod": static_hud_lod,
		"high_refresh_lod": BattleRenderQuality.is_high_refresh_lod_active(),
	}
	canvas.recorder.clear()
	viewport.remove_child(canvas)
	canvas.queue_free()
	await process_frame
	return result


func _verify_result(
	result: Dictionary,
	layout: Dictionary,
	expected_static_hud_lod: bool,
	expected_high_refresh_lod: bool
) -> void:
	var image: Image = result.get("image", null)
	_expect(image != null and not image.is_empty(), "capture must produce a non-empty image")
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == VIEW_SIZE, "capture must use the exact 2020x1246 acceptance resolution")
	_expect(
		bool(result.get("static_hud_lod", false)) == expected_static_hud_lod,
		"capture must retain the requested static HUD LOD state"
	)
	_expect(
		bool(result.get("high_refresh_lod", false)) == expected_high_refresh_lod,
		"capture must force the expected high-refresh render-quality LOD state"
	)
	var contexts: Array = result.get("contexts", [])
	_expect(contexts.size() >= BALL_SPECS.size(), "production drawer must reach BallRenderer for all three sizes")
	if contexts.size() < BALL_SPECS.size():
		return
	var context_offset := contexts.size() - BALL_SPECS.size()
	for index in range(BALL_SPECS.size()):
		var spec: Dictionary = BALL_SPECS[index]
		var context: Dictionary = contexts[context_offset + index]
		var scale: float = float(spec.get("scale", 1.0))
		_expect(
			is_equal_approx(float(context.get("ball_size", 0.0)), BASE_BALL_SIZE * scale),
			"production compact context must retain the %.1fx collision diameter" % scale
		)
		_expect(
			is_equal_approx(float(context.get("ball_render_radius", 0.0)), BASE_RENDER_RADIUS * scale),
			"production compact context must retain the %.1fx render radius" % scale
		)
		_expect(
			is_equal_approx(float(context.get("effect_lod_scale", 0.0)), 0.48),
			"size-shift decoration must draw through the reduced Viper LOD path"
		)
	var bright_counts: Array[int] = []
	for spec_value in BALL_SPECS:
		var spec: Dictionary = spec_value
		bright_counts.append(_count_ball_pixels(image, layout, spec.get("pos", Vector2.ZERO)))
	print(
		"feedback13_b3_alice_size_shift_visual_qa: bright_pixels=%s static=%s high_refresh=%s"
		% [str(bright_counts), str(expected_static_hud_lod), str(expected_high_refresh_lod)]
	)
	_expect(bright_counts[0] >= 35, "0.5x ball must retain a visible reduced-LOD body")
	_expect(
		bright_counts[1] > bright_counts[0] * 1.45,
		"restored 1.0x ball must visibly exceed the 0.5x body"
	)
	_expect(
		bright_counts[2] > bright_counts[1] * 1.55,
		"2.0x ball must visibly exceed the restored 1.0x body"
	)


func _count_ball_pixels(image: Image, layout: Dictionary, logical_center: Vector2) -> int:
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	var center := game_offset + logical_center * render_scale
	var half_extent := int(95.0 * render_scale)
	var rect := Rect2i(
		int(roundf(center.x)) - half_extent,
		int(roundf(center.y)) - half_extent,
		half_extent * 2 + 1,
		half_extent * 2 + 1
	).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var color := image.get_pixel(x, y)
			if color.r >= 0.52 and color.g >= 0.68 and color.b >= 0.74:
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
