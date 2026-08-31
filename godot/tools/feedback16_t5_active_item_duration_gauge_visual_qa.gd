extends SceneTree

const ActiveItemEffectRenderer := preload(
	"res://scripts/items/active_item_effect_renderer.gd"
)
const ActiveItemTimerGaugeRenderer := preload(
	"res://scripts/items/active_item_timer_gauge_renderer.gd"
)
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const HorizontalTimerGaugeStack := preload(
	"res://scripts/hud/horizontal_timer_gauge_stack.gd"
)

const VIEW_SIZE := Vector2i(2020, 1246)
const PLAYFIELD_OFFSET := Vector2(630.0, 248.0)
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)
const SCREEN_BACKGROUND := Color(0.012, 0.016, 0.024, 1.0)
const PLAYFIELD_BACKGROUND := Color(0.035, 0.025, 0.018, 1.0)
const TIMER_INITIAL_FRAMES := 2400.0
const PIXEL_DELTA_MIN := 0.045
const CHROME_DIFF_MIN := 180
const CHROME_STABILITY_MAX := 16
const ICON_PIXEL_MIN := 12
const STACK_PIXEL_MIN := 120

var _failures: PackedStringArray = []


class ProductionDurationGaugeDrawHarness:
	extends RefCounted

	var effect_renderer: Object = ActiveItemEffectRenderer.new()
	var timer_stack: Object = HorizontalTimerGaugeStack.new()
	var accepted_texture: Texture2D = null
	var use_accepted_chrome := true
	var ratio := 0.75
	var draw_two_stack := false
	var production_draw_count := 0
	var last_stack_rows: Dictionary = {}

	func prewarm() -> bool:
		# The isolated candidate can intentionally lack unrelated LFS item icons.
		# Prewarm the production-owned T5 chrome, then seed only the two icon cache
		# slots used by this visual fixture so draw_field_effects never falls back
		# to unrelated disk IO during the pixel capture.
		effect_renderer._timer_gauge_renderer.prewarm_duration_gauge_frame()
		var texture_value: Variant = (
			effect_renderer._timer_gauge_renderer.get_duration_gauge_frame_texture()
		)
		accepted_texture = texture_value as Texture2D
		effect_renderer._timer_gauge_renderer.long_boost_icon_texture = (
			_build_icon_texture(Color(1.0, 0.72, 0.12, 1.0), Color(0.36, 0.12, 0.02, 1.0))
		)
		effect_renderer._timer_gauge_renderer.doping_potion_icon_texture = (
			_build_icon_texture(Color(1.0, 0.30, 0.16, 1.0), Color(0.42, 0.03, 0.02, 1.0))
		)
		return accepted_texture != null

	func draw(canvas: CanvasItem) -> void:
		effect_renderer._timer_gauge_renderer.duration_gauge_frame_texture = (
			accepted_texture if use_accepted_chrome else null
		)
		timer_stack.reset()
		timer_stack.begin_frame()
		var long_boost_context := _timer_context(ratio)
		var doping_context := _timer_context(0.55) if draw_two_stack else {}
		effect_renderer.draw_field_effects(
			canvas,
			[],
			[],
			[],
			{},
			{},
			[],
			{},
			[],
			{},
			long_boost_context,
			{},
			{},
			{},
			[],
			Vector2.ZERO,
			timer_stack,
			null,
			doping_context
		)
		timer_stack.end_frame()
		last_stack_rows = {
			"doping_potion": timer_stack.get_index("doping_potion"),
			"long_boost": timer_stack.get_index("long_boost"),
		}
		production_draw_count += 1

	func _timer_context(remaining_ratio: float) -> Dictionary:
		return {
			"active": true,
			"timer_frames": TIMER_INITIAL_FRAMES * remaining_ratio,
			"initial_timer_frames": TIMER_INITIAL_FRAMES,
		}

	func _build_icon_texture(primary: Color, secondary: Color) -> Texture2D:
		var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
		image.fill(Color.TRANSPARENT)
		var center := Vector2(8.5, 8.5)
		for y in range(18):
			for x in range(18):
				var distance := Vector2(float(x), float(y)).distance_to(center)
				if distance <= 7.5:
					image.set_pixel(x, y, primary if distance <= 5.0 else secondary)
		for index in range(5, 13):
			image.set_pixel(index, index, Color(1.0, 0.94, 0.62, 1.0))
		return ImageTexture.create_from_image(image)


class CaptureCanvas:
	extends Node2D

	var harness: ProductionDurationGaugeDrawHarness = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), SCREEN_BACKGROUND, true)
		draw_rect(Rect2(PLAYFIELD_OFFSET, PLAYFIELD_SIZE), PLAYFIELD_BACKGROUND, true)
		draw_rect(
			Rect2(PLAYFIELD_OFFSET, PLAYFIELD_SIZE),
			Color(0.48, 0.32, 0.14, 0.72),
			false,
			2.0
		)
		if harness == null:
			return
		draw_set_transform(PLAYFIELD_OFFSET, 0.0, Vector2.ONE)
		harness.draw(self)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("visual QA requires the mobile rendering method")
		quit(1)
		return

	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback16_t5_active_item_duration_gauge"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create capture directory: %s" % output_dir)
		quit(1)
		return

	var harness := ProductionDurationGaugeDrawHarness.new()
	if not harness.prewarm():
		_fail(
			"accepted duration-gauge texture was not materialized at %s"
			% ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_PATH
		)
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.harness = harness
	viewport.add_child(canvas)

	var previous_max_fps := Engine.max_fps
	BattleRenderQuality.reset_cache_for_test()
	harness.use_accepted_chrome = false
	harness.ratio = 0.75
	harness.draw_two_stack = false
	var fallback_before := await _capture(
		viewport,
		canvas,
		harness,
		90,
		output_dir.path_join(
			"feedback16_t5_procedural_fallback_before_2020x1246.png"
		)
	)

	harness.use_accepted_chrome = true
	harness.ratio = 0.25
	var accepted_25 := await _capture(
		viewport,
		canvas,
		harness,
		90,
		output_dir.path_join("feedback16_t5_accepted_25_2020x1246.png")
	)

	harness.ratio = 0.75
	var accepted_75 := await _capture(
		viewport,
		canvas,
		harness,
		90,
		output_dir.path_join("feedback16_t5_accepted_75_2020x1246.png")
	)

	harness.draw_two_stack = true
	var two_stack_static := await _capture(
		viewport,
		canvas,
		harness,
		48,
		output_dir.path_join(
			"feedback16_t5_accepted_two_stack_static_lod_2020x1246.png"
		)
	)
	Engine.max_fps = previous_max_fps
	BattleRenderQuality.reset_cache_for_test()

	var fallback_image: Image = fallback_before.get("image", null)
	var accepted_25_image: Image = accepted_25.get("image", null)
	var accepted_75_image: Image = accepted_75.get("image", null)
	var two_stack_image: Image = two_stack_static.get("image", null)
	if (
		fallback_image == null
		or accepted_25_image == null
		or accepted_75_image == null
		or two_stack_image == null
	):
		_fail("one or more visual captures failed")
		_finish(viewport, 1)
		return

	for capture: Dictionary in [fallback_before, accepted_25, accepted_75, two_stack_static]:
		_expect(
			int(capture.get("production_draws", 0)) > 0,
			"every capture must invoke ActiveItemEffectRenderer.draw_field_effects"
		)
	_expect(
		bool(two_stack_static.get("static_lod", false)),
		"two-stack capture must run under the 48 FPS static-LOD cap"
	)
	_expect(
		bool(accepted_25.get("accepted_chrome", false))
		and bool(accepted_75.get("accepted_chrome", false))
		and bool(two_stack_static.get("accepted_chrome", false))
		and not bool(fallback_before.get("accepted_chrome", true)),
		"capture modes must preserve one procedural-before and three accepted-chrome cases"
	)

	var row_zero_frame := _frame_rect_for_row(0)
	var row_two_frame := _frame_rect_for_row(2)
	var row_zero_layout: Dictionary = (
		ActiveItemTimerGaugeRenderer.get_duration_gauge_chrome_layout(row_zero_frame)
	)
	var row_two_layout: Dictionary = (
		ActiveItemTimerGaugeRenderer.get_duration_gauge_chrome_layout(row_two_frame)
	)
	var row_zero_bounds: Rect2 = row_zero_layout.get("bounds", Rect2())
	var row_two_bounds: Rect2 = row_two_layout.get("bounds", Rect2())
	var playfield_rect := Rect2(Vector2.ZERO, PLAYFIELD_SIZE)
	_expect(
		playfield_rect.encloses(row_zero_bounds) and playfield_rect.encloses(row_two_bounds),
		"accepted full chrome bounds must remain inside the 760x750 playfield"
	)
	_expect(
		not row_zero_bounds.intersects(row_two_bounds, true),
		"two duration gauges must reserve non-overlapping full chrome bounds"
	)

	var screen_bounds := _to_screen_rect(row_zero_bounds)
	var screen_channel := _to_screen_rect(row_zero_frame)
	var icon_center: Vector2 = (
		row_zero_layout.get("icon_center", Vector2.ZERO) + PLAYFIELD_OFFSET
	)
	var aperture_size := Vector2(
		ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_ICON_APERTURE_RECT.size.x
			* ActiveItemTimerGaugeRenderer.DURATION_GAUGE_ICON_APERTURE_HEIGHT
			/ ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_ICON_APERTURE_RECT.size.y,
		ActiveItemTimerGaugeRenderer.DURATION_GAUGE_ICON_APERTURE_HEIGHT
	)
	var aperture_rect := Rect2(icon_center - aperture_size * 0.5, aperture_size)
	var icon_draw_rect := Rect2(
		icon_center - Vector2.ONE * ActiveItemTimerGaugeRenderer.DURATION_GAUGE_ICON_DRAW_SIZE * 0.5,
		Vector2.ONE * ActiveItemTimerGaugeRenderer.DURATION_GAUGE_ICON_DRAW_SIZE
	)
	_expect(
		aperture_rect.encloses(icon_draw_rect),
		"the live item icon draw rect must remain inside the approved aperture"
	)

	var accepted_vs_fallback_diff := _count_masked_pixel_differences(
		fallback_image,
		accepted_75_image,
		screen_bounds,
		[screen_channel.grow(1.0), aperture_rect.grow(2.0)],
		PIXEL_DELTA_MIN
	)
	_expect(
		accepted_vs_fallback_diff >= CHROME_DIFF_MIN,
		"accepted chrome must visibly differ from the procedural fallback: diff=%d"
		% accepted_vs_fallback_diff
	)
	var chrome_outside_delta := _count_masked_pixel_differences(
		accepted_25_image,
		accepted_75_image,
		screen_bounds,
		[screen_channel.grow(1.0), aperture_rect.grow(2.0)],
		PIXEL_DELTA_MIN
	)
	_expect(
		chrome_outside_delta <= CHROME_STABILITY_MAX,
		"accepted chrome outside the live channel must remain invariant: diff=%d"
		% chrome_outside_delta
	)

	var fill_25 := _measure_gold_fill(accepted_25_image, screen_channel.grow(-1.0))
	var fill_75 := _measure_gold_fill(accepted_75_image, screen_channel.grow(-1.0))
	var fill_25_count := int(fill_25.get("count", 0))
	var fill_75_count := int(fill_75.get("count", 0))
	var fill_25_bounds: Rect2i = fill_25.get("rect", Rect2i())
	var fill_75_bounds: Rect2i = fill_75.get("rect", Rect2i())
	_expect(fill_25_count >= 120, "25 percent live fill must remain visible")
	_expect(
		fill_75_count >= fill_25_count + 400,
		"75 percent live fill must grow monotonically: fill25=%d fill75=%d"
		% [fill_25_count, fill_75_count]
	)
	_expect(
		fill_75_bounds.end.x >= fill_25_bounds.end.x + 40,
		"75 percent fill must extend materially farther right than 25 percent"
	)

	var icon_pixels := _measure_non_background_pixels(
		accepted_75_image,
		aperture_rect.grow(-3.0),
		PLAYFIELD_BACKGROUND,
		0.055
	)
	var icon_pixel_count := int(icon_pixels.get("count", 0))
	var icon_pixel_bounds: Rect2i = icon_pixels.get("rect", Rect2i())
	_expect(
		icon_pixel_count >= ICON_PIXEL_MIN,
		"the accepted aperture must contain the live active-item icon pixels"
	)
	if icon_pixel_count > 0:
		var measured_icon_center := Vector2(icon_pixel_bounds.get_center())
		_expect(
			measured_icon_center.distance_to(icon_center) <= 5.0,
			"live icon pixels must stay centered in the accepted aperture"
		)

	var stack_rows: Dictionary = two_stack_static.get("stack_rows", {})
	_expect(
		int(stack_rows.get("doping_potion", -1)) == 0
		and int(stack_rows.get("long_boost", -1)) == 2,
		"production shared stack must reserve two rows per accepted duration gauge"
	)
	var row_zero_pixels := _measure_non_background_pixels(
		two_stack_image,
		_to_screen_rect(row_zero_bounds),
		PLAYFIELD_BACKGROUND,
		0.045
	)
	var row_two_pixels := _measure_non_background_pixels(
		two_stack_image,
		_to_screen_rect(row_two_bounds),
		PLAYFIELD_BACKGROUND,
		0.045
	)
	var row_zero_count := int(row_zero_pixels.get("count", 0))
	var row_two_count := int(row_two_pixels.get("count", 0))
	var row_zero_pixel_rect: Rect2i = row_zero_pixels.get("rect", Rect2i())
	var row_two_pixel_rect: Rect2i = row_two_pixels.get("rect", Rect2i())
	_expect(
		row_zero_count >= STACK_PIXEL_MIN and row_two_count >= STACK_PIXEL_MIN,
		"both accepted stack rows must contain visible production pixels"
	)
	if row_zero_count > 0 and row_two_count > 0:
		var row_zero_pixel_bounds := Rect2(
			Vector2(row_zero_pixel_rect.position),
			Vector2(row_zero_pixel_rect.size)
		)
		var row_two_pixel_bounds := Rect2(
			Vector2(row_two_pixel_rect.position),
			Vector2(row_two_pixel_rect.size)
		)
		_expect(
			not row_zero_pixel_bounds.intersects(row_two_pixel_bounds, true),
			"two visible stack pixel bounds must not overlap"
		)

	if not _failures.is_empty():
		for failure: String in _failures:
			push_error("feedback16 T5 visual QA FAIL: %s" % failure)
		_finish(viewport, 1)
		return

	print(
		"feedback16_t5_active_item_duration_gauge_visual_qa: accepted_vs_fallback_diff=%d"
		% accepted_vs_fallback_diff
	)
	print(
		"feedback16_t5_active_item_duration_gauge_visual_qa: fill25_pixels=%d fill75_pixels=%d"
		% [fill_25_count, fill_75_count]
	)
	print(
		"feedback16_t5_active_item_duration_gauge_visual_qa: chrome_outside_delta=%d"
		% chrome_outside_delta
	)
	print(
		"feedback16_t5_active_item_duration_gauge_visual_qa: icon_aperture_pixels=%d"
		% icon_pixel_count
	)
	print(
		"feedback16_t5_active_item_duration_gauge_visual_qa: two_stack_bounds=%s|%s"
		% [str(row_two_pixel_rect), str(row_zero_pixel_rect)]
	)
	print(
		"feedback16_t5_active_item_duration_gauge_visual_qa: production_owner=active_item_effect_renderer->active_item_timer_gauge_renderer"
	)
	print("feedback16_t5_active_item_duration_gauge_visual_qa: static_lod=1")
	print("feedback16_t5_active_item_duration_gauge_visual_qa: captures=4")
	print("feedback16_t5_active_item_duration_gauge_visual_qa: output_dir=%s" % output_dir)
	print("feedback16_t5_active_item_duration_gauge_visual_qa: ok")
	_finish(viewport, 0)


func _capture(
	viewport: SubViewport,
	canvas: CaptureCanvas,
	harness: ProductionDurationGaugeDrawHarness,
	max_fps: int,
	capture_path: String
) -> Dictionary:
	Engine.max_fps = max_fps
	BattleRenderQuality.reset_cache_for_test()
	var draw_count_before := harness.production_draw_count
	for _frame_index in range(3):
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(capture_path) != OK:
		_fail("failed to save capture: %s" % capture_path)
		return {}
	return {
		"accepted_chrome": harness.use_accepted_chrome,
		"image": image,
		"production_draws": harness.production_draw_count - draw_count_before,
		"stack_rows": harness.last_stack_rows.duplicate(true),
		"static_lod": BattleRenderQuality.is_fps_cap_lod_active(),
	}


func _frame_rect_for_row(row_index: int) -> Rect2:
	return Rect2(
		Vector2(
			ActiveItemTimerGaugeRenderer.FIELD_WIDTH
				- ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE.x
				- ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_MARGIN.x,
			ActiveItemTimerGaugeRenderer.FIELD_HEIGHT
				- ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_MARGIN.y
				- float(maxi(0, row_index))
					* ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_STACK_SPACING
		),
		ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE
	)


func _to_screen_rect(local_rect: Rect2) -> Rect2:
	return Rect2(local_rect.position + PLAYFIELD_OFFSET, local_rect.size)


func _count_masked_pixel_differences(
	first: Image,
	second: Image,
	region: Rect2,
	excluded_regions: Array,
	delta_min: float
) -> int:
	var clipped := _clip_rect(first, region)
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			var excluded := false
			for excluded_value: Variant in excluded_regions:
				if excluded_value is Rect2 and (excluded_value as Rect2).has_point(point):
					excluded = true
					break
			if excluded:
				continue
			if _color_delta(first.get_pixel(x, y), second.get_pixel(x, y)) >= delta_min:
				count += 1
	return count


func _measure_gold_fill(image: Image, region: Rect2) -> Dictionary:
	var clipped := _clip_rect(image, region)
	var count := 0
	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var color := image.get_pixel(x, y)
			if color.r < 0.72 or color.g < 0.38 or color.b > 0.38 or color.a < 0.80:
				continue
			count += 1
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	return {
		"count": count,
		"rect": (
			Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
			if count > 0
			else Rect2i()
		),
	}


func _measure_non_background_pixels(
	image: Image,
	region: Rect2,
	background: Color,
	delta_min: float
) -> Dictionary:
	var clipped := _clip_rect(image, region)
	var count := 0
	var min_x := image.get_width()
	var min_y := image.get_height()
	var max_x := -1
	var max_y := -1
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			if _color_delta(image.get_pixel(x, y), background) < delta_min:
				continue
			count += 1
			min_x = mini(min_x, x)
			min_y = mini(min_y, y)
			max_x = maxi(max_x, x)
			max_y = maxi(max_y, y)
	return {
		"count": count,
		"rect": (
			Rect2i(min_x, min_y, max_x - min_x + 1, max_y - min_y + 1)
			if count > 0
			else Rect2i()
		),
	}


func _clip_rect(image: Image, region: Rect2) -> Rect2i:
	var start_x := clampi(floori(region.position.x), 0, image.get_width())
	var start_y := clampi(floori(region.position.y), 0, image.get_height())
	var end_x := clampi(ceili(region.end.x), start_x, image.get_width())
	var end_y := clampi(ceili(region.end.y), start_y, image.get_height())
	return Rect2i(start_x, start_y, end_x - start_x, end_y - start_y)


func _color_delta(first: Color, second: Color) -> float:
	return (
		absf(first.r - second.r)
		+ absf(first.g - second.g)
		+ absf(first.b - second.b)
		+ absf(first.a - second.a)
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _fail(message: String) -> void:
	push_error("feedback16 T5 visual QA FAIL: %s" % message)


func _finish(viewport: SubViewport, exit_code: int) -> void:
	if viewport != null and is_instance_valid(viewport):
		viewport.queue_free()
	quit(exit_code)
