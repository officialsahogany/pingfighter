extends SceneTree

const BattleLoadingScreenRenderer := preload("res://scripts/core/battle_loading_screen_renderer.gd")
const LoadingInkHazeHost := preload("res://scripts/core/loading_ink_haze_host.gd")
const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")

const REFERENCE_VIEW := Vector2i(1280, 720)
const BOOT_VIEW := Vector2i(3670, 2131)
const VIEW_SIZES := [
	Vector2i(1280, 720),
	Vector2i(2020, 1246),
	Vector2i(1024, 768),
	Vector2i(2560, 1080),
	Vector2i(3440, 1440),
]

var _failures: Array[String] = []
var _output_dir := ""


class BlackSurface:
	extends Node2D

	var view_size := Vector2(1280.0, 720.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color.BLACK)


class BattleCaptureSurface:
	extends Node2D

	var current_stage := 5
	var selected_character_name := "한미량"
	var selected_character_type := "smasher"
	var ai_mode := "champion"
	var renderer: Object = null
	var view_size := Vector2(1280.0, 720.0)

	func _draw() -> void:
		if renderer != null:
			renderer.draw(
				self,
				self,
				Callable(self, "_get_module"),
				view_size,
				{"loading_progress": 0.46}
			)

	func _get_module(_key: String) -> Object:
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_output_dir = OS.get_environment("LOADING_INK_HAZE_QA_DIR").strip_edges()
	if _output_dir == "":
		_output_dir = ProjectSettings.globalize_path("res://.tmp/ink_haze")
	DirAccess.make_dir_recursive_absolute(_output_dir)
	LoadingInkHazeHost.prewarm_assets()

	var first_frame := await _capture_haze_only(REFERENCE_VIEW, 0.0)
	var first_stats := _measure_haze(first_frame, REFERENCE_VIEW)
	_expect(float(first_stats.get("max_luminance", 1.0)) <= 0.001, "elapsed=0 should self-gate every haze layer")

	for view_size in VIEW_SIZES:
		var image := await _capture_haze_only(view_size, 3.0)
		var stats := _measure_haze(image, view_size)
		print("ink_haze_stats_%dx%d=%s" % [view_size.x, view_size.y, str(stats)])
		_expect(float(stats.get("max_luminance", 1.0)) <= 0.38, "%s haze luminance must stay at or below 0.38" % str(view_size))
		_expect(float(stats.get("max_luminance", 0.0)) >= 0.20, "%s polished haze should keep its thick ink body visible without lifting the black field" % str(view_size))
		_expect(int(stats.get("midrange_pixels", 0)) > maxi(60, int(view_size.x * view_size.y * 0.002)), "%s should retain a readable 0.06-0.14 ink body" % str(view_size))
		_expect(float(stats.get("bottom_band_max", 1.0)) <= 0.025, "%s copy-protection band should remain visually clear" % str(view_size))
		_expect(float(stats.get("cameo_zone_max", 1.0)) <= 0.16, "%s lower-right cameo zone should stay attenuated" % str(view_size))
		_expect(int(stats.get("warm_pixels", 0)) == 0, "%s haze should stay cool blue-gray without brown drift" % str(view_size))
		_expect(float(stats.get("max_row_jump", 1.0)) <= 0.035, "%s vertically repeated textures should not expose a horizontal seam" % str(view_size))
		_verify_vertical_composition_stats(stats, view_size, str(view_size))

	var cold_hold := await _capture_haze_only(REFERENCE_VIEW, 10.0)
	cold_hold.save_png(_output_dir.path_join("loading_ink_haze_10s_live_qa.png"))
	var cold_stats := _measure_haze(cold_hold, REFERENCE_VIEW)
	print("ink_haze_stats_10s=%s" % str(cold_stats))
	_verify_vertical_composition_stats(cold_stats, REFERENCE_VIEW, "10-second cold hold")
	var long_hold := await _capture_haze_only(REFERENCE_VIEW, 31.0)
	long_hold.save_png(_output_dir.path_join("loading_ink_haze_31s_live_qa.png"))
	var long_stats := _measure_haze(long_hold, REFERENCE_VIEW)
	print("ink_haze_stats_31s=%s" % str(long_stats))
	_expect(float(long_stats.get("max_row_jump", 1.0)) <= 0.035, "31-second hold should not expose a repeat seam or reset jump")
	_verify_vertical_composition_stats(long_stats, REFERENCE_VIEW, "31-second hold")

	var motion_a := await _capture_haze_only(REFERENCE_VIEW, 3.0)
	var motion_b := await _capture_haze_only(REFERENCE_VIEW, 4.0)
	_expect(motion_a.save_png(_output_dir.path_join("loading_ink_haze_motion_3s_live_qa.png")) == OK, "3-second motion reference should save")
	_expect(motion_b.save_png(_output_dir.path_join("loading_ink_haze_motion_4s_live_qa.png")) == OK, "4-second motion reference should save")

	var terminal_mask := await _capture_terminal_mask(REFERENCE_VIEW)
	_expect(terminal_mask.save_png(_output_dir.path_join("loading_ink_haze_terminal_mask_qa.png")) == OK, "terminal-mask capture should save")
	var terminal_stats := _measure_terminal_mask(terminal_mask, REFERENCE_VIEW)
	print("ink_haze_terminal_mask_stats=%s" % str(terminal_stats))
	_expect(float(terminal_stats.get("terminal_y_span", 0.0)) >= 31.0, "terminal fade should end on a visibly irregular line instead of one horizontal row")
	_expect(float(terminal_stats.get("deepest_terminal_y", 100000.0)) < float(terminal_stats.get("protection_y", 0.0)), "irregular terminal fade must remain above the copy-protection line")

	var boot_origin := await _capture_haze_only(BOOT_VIEW, 3.0, false, 1.0, true)
	var boot_origin_path := _output_dir.path_join("loading_ink_haze_boot_origin_3670x2131_live_qa.png")
	_expect(boot_origin.save_png(boot_origin_path) == OK, "exact-size boot-origin capture should save")
	var boot_origin_stats := _measure_haze(boot_origin, BOOT_VIEW, true)
	print("ink_haze_boot_origin_stats=%s" % str(boot_origin_stats))
	_expect(float(boot_origin_stats.get("center_of_luminance_screen_y", 0.0)) >= 0.52, "boot L1 mass should sit below screen center instead of staying above it")
	_expect(float(boot_origin_stats.get("center_of_luminance_screen_y", 1.0)) <= 0.62, "boot L1 mass should remain a rising plume instead of collapsing into the terminal band")
	_expect(float(boot_origin_stats.get("deepest_visible_y_ratio", 0.0)) >= 0.72, "boot L1 should keep a perceptible source in the lower field")
	_expect(float(boot_origin_stats.get("max_luminance", 1.0)) <= 0.38, "the denser boot source must preserve the ink luminance cap")
	_expect(float(boot_origin_stats.get("bottom_band_max", 1.0)) <= 0.025, "the boot source must remain above the copy-protection line")

	var full_alpha := await _capture_haze_only(REFERENCE_VIEW, 0.02, true, 1.0)
	var half_alpha := await _capture_haze_only(REFERENCE_VIEW, 0.02, true, 0.5)
	var full_max := float(_measure_haze(full_alpha, REFERENCE_VIEW).get("max_luminance", 0.0))
	var half_max := float(_measure_haze(half_alpha, REFERENCE_VIEW).get("max_luminance", 0.0))
	_expect(full_max > 0.06, "force_settled should snap an interrupted entry to the final visible state")
	_expect(half_max < full_max * 0.72, "completion fade should reduce the snapped final haze state")

	var battle_image := await _capture_production_loading(REFERENCE_VIEW)
	var battle_path := _output_dir.path_join("loading_ink_haze_production_live_qa.png")
	_expect(battle_image.save_png(battle_path) == OK, "production loading capture should save")
	_verify_production_copy_pixels(battle_image)

	if _failures.is_empty():
		print("loading_ink_haze_pixel_qa: ok")
		print("capture=%s" % battle_path)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _capture_haze_only(
	view_size: Vector2i,
	elapsed_seconds: float,
	force_settled: bool = false,
	fade_alpha: float = 1.0,
	boot_lightweight: bool = false
) -> Image:
	var viewport := _create_viewport(view_size)
	var surface := BlackSurface.new()
	surface.view_size = Vector2(view_size)
	viewport.add_child(surface)
	var host := LoadingInkHazeHost.new()
	surface.add_child(host)
	host.show_loading(Vector2(view_size), elapsed_seconds, force_settled, boot_lightweight, fade_alpha)
	surface.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	get_root().remove_child(viewport)
	viewport.free()
	return image


func _capture_production_loading(view_size: Vector2i) -> Image:
	var viewport := _create_viewport(view_size)
	var renderer := BattleLoadingScreenRenderer.new()
	renderer.prewarm_assets()
	# 1ms 고정 앵커는 프로세스 업타임과 무관하게 HOLD 상태를 재현한다.
	renderer._visible_started_msec = 1
	var surface := BattleCaptureSurface.new()
	surface.renderer = renderer
	surface.view_size = Vector2(view_size)
	viewport.add_child(surface)
	surface.queue_redraw()
	await process_frame
	surface.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	renderer.hide_loading()
	get_root().remove_child(viewport)
	viewport.free()
	return image


func _capture_terminal_mask(view_size: Vector2i) -> Image:
	var viewport := _create_viewport(view_size)
	var surface := BlackSurface.new()
	surface.view_size = Vector2(view_size)
	viewport.add_child(surface)
	var host := LoadingInkHazeHost.new()
	surface.add_child(host)
	host.show_loading(Vector2(view_size), 3.0)
	for node_name in ["InkL1Source", "InkL2a", "InkL2b", "InkL3"]:
		var layer := host.get_node_or_null(NodePath(node_name)) as Sprite2D
		if layer != null:
			layer.visible = false
	var l1 := host.get_node_or_null(NodePath("InkL1")) as Sprite2D
	var white_image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	white_image.fill(Color.WHITE)
	var white_texture := ImageTexture.create_from_image(white_image)
	if l1 != null:
		l1.texture = white_texture
		l1.self_modulate = Color.WHITE
	surface.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	host.tear_down()
	white_texture = null
	get_root().remove_child(viewport)
	viewport.free()
	return image


func _create_viewport(view_size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = view_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	get_root().add_child(viewport)
	return viewport


func _measure_haze(image: Image, view_size: Vector2i, boot_lightweight: bool = false) -> Dictionary:
	if image == null or image.is_empty():
		return {}
	var sample_step := 1 if view_size.x * view_size.y <= 1300000 else 2
	var max_luminance := 0.0
	var bottom_band_max := 0.0
	var cameo_zone_max := 0.0
	var midrange_pixels := 0
	var warm_pixels := 0
	var luminance_sum := 0.0
	var weighted_luminance_y := 0.0
	var lower_field_pixels := 0
	var deepest_visible_y := -1
	var view_scale := LoadingCameoCatalog.get_view_scale(Vector2(view_size))
	var protection_buffer_px := LoadingInkHazeHost.BOOT_COPY_PROTECTION_BUFFER_PX if boot_lightweight else LoadingInkHazeHost.COPY_PROTECTION_BUFFER_PX
	var protection_y := LoadingCameoCatalog.get_copy_band_y(Vector2(view_size)) - protection_buffer_px * view_scale
	var lower_field_start := protection_y * 0.58
	var cameo_center := LoadingCameoCatalog.get_cameo_center(Vector2(view_size))
	var cameo_radius := 170.0 * view_scale
	var cameo_radius_sq := cameo_radius * cameo_radius
	var row_means: Array[float] = []
	var content_row_means: Array[float] = []
	var row_positions: Array[int] = []
	for y in range(0, view_size.y, sample_step):
		var row_sum := 0.0
		var row_count := 0
		for x in range(0, view_size.x, sample_step):
			var color := image.get_pixel(x, y)
			var luminance := maxf(color.r, maxf(color.g, color.b))
			max_luminance = maxf(max_luminance, luminance)
			if luminance >= 0.06 and luminance <= 0.14:
				midrange_pixels += 1
			if float(y) < protection_y:
				luminance_sum += luminance
				weighted_luminance_y += float(y) * luminance
				if float(y) >= lower_field_start and luminance >= 0.02:
					lower_field_pixels += 1
				if luminance >= 0.02:
					deepest_visible_y = maxi(deepest_visible_y, y)
			if luminance > 0.015 and (color.r > color.b + 0.008 or color.r > color.g + 0.008):
				warm_pixels += 1
			if float(y) >= protection_y:
				bottom_band_max = maxf(bottom_band_max, luminance)
			var offset := Vector2(float(x), float(y)) - cameo_center
			if offset.length_squared() <= cameo_radius_sq:
				cameo_zone_max = maxf(cameo_zone_max, luminance)
			row_sum += luminance
			row_count += 1
		var row_mean := row_sum / maxf(1.0, float(row_count))
		row_means.append(row_mean)
		row_positions.append(y)
		if float(y) < protection_y:
			content_row_means.append(row_mean)
	var max_row_jump := 0.0
	for index in range(1, row_means.size()):
		max_row_jump = maxf(max_row_jump, absf(row_means[index] - row_means[index - 1]))
	var max_row_mean := 0.0
	for row_mean in content_row_means:
		max_row_mean = maxf(max_row_mean, row_mean)
	var low_row_threshold := maxf(0.0015, max_row_mean * 0.035)
	var max_low_row_run := 0
	var low_row_run := 0
	var first_active_row := -1
	var last_active_row := -1
	var lower_field_start_index := clampi(int(floor(lower_field_start / float(sample_step))), 0, content_row_means.size())
	for index in range(lower_field_start_index, content_row_means.size()):
		if content_row_means[index] > low_row_threshold:
			if first_active_row < 0:
				first_active_row = index
			last_active_row = index
	# 상층 잔먹 사이의 자연스러운 분리는 wrap gap이 아니다. 연속성이 필수인 하부
	# 발원장의 실제 활성 구간 안에서만 저휘도 행의 길이를 재 이동하는 빈 띠를 봉인한다.
	for index in range(maxi(0, first_active_row), last_active_row + 1):
		var row_mean := content_row_means[index]
		if row_mean <= low_row_threshold:
			low_row_run += 1
			max_low_row_run = maxi(max_low_row_run, low_row_run)
		else:
			low_row_run = 0
	var terminal_before_mean := 0.0
	var terminal_after_mean := 0.0
	var terminal_zone_peak := 0.0
	var terminal_zone_start := protection_y - float(view_size.y) * 0.05
	for index in range(row_means.size()):
		var row_y := float(row_positions[index])
		if row_y >= terminal_zone_start and row_y < protection_y:
			terminal_zone_peak = maxf(terminal_zone_peak, row_means[index])
		if row_y >= protection_y:
			terminal_after_mean = row_means[index]
			if index > 0:
				terminal_before_mean = row_means[index - 1]
			break
	var terminal_row_drop := maxf(0.0, terminal_before_mean - terminal_after_mean)
	var terminal_drop_ratio := terminal_row_drop / maxf(terminal_zone_peak, 0.000001)
	var center_of_luminance_y := weighted_luminance_y / maxf(luminance_sum, 0.000001) / maxf(protection_y, 1.0)
	var center_of_luminance_screen_y := weighted_luminance_y / maxf(luminance_sum, 0.000001) / maxf(float(view_size.y), 1.0)
	return {
		"max_luminance": max_luminance,
		"bottom_band_max": bottom_band_max,
		"cameo_zone_max": cameo_zone_max,
		"midrange_pixels": midrange_pixels,
		"warm_pixels": warm_pixels,
		"max_row_jump": max_row_jump,
		"center_of_luminance_y": center_of_luminance_y,
		"center_of_luminance_screen_y": center_of_luminance_screen_y,
		"max_low_row_run_ratio": float(max_low_row_run * sample_step) / maxf(protection_y, 1.0),
		"lower_field_pixels": lower_field_pixels,
		"deepest_visible_y_ratio": float(deepest_visible_y) / maxf(float(view_size.y), 1.0),
		"terminal_before_mean": terminal_before_mean,
		"terminal_after_mean": terminal_after_mean,
		"terminal_row_drop": terminal_row_drop,
		"terminal_drop_ratio": terminal_drop_ratio,
	}


func _measure_terminal_mask(image: Image, view_size: Vector2i) -> Dictionary:
	if image == null or image.is_empty():
		return {}
	var view_scale := LoadingCameoCatalog.get_view_scale(Vector2(view_size))
	var protection_y := LoadingCameoCatalog.get_copy_band_y(Vector2(view_size)) - LoadingInkHazeHost.COPY_PROTECTION_BUFFER_PX * view_scale
	var min_terminal_y := 100000.0
	var max_terminal_y := -1.0
	var sampled_columns := 0
	var x_start := maxi(24, int(float(view_size.x) * 0.06))
	var x_end := mini(view_size.x - 24, int(float(view_size.x) * 0.86))
	for x in range(x_start, x_end, 4):
		var terminal_y := -1
		for y in range(0, mini(view_size.y, int(ceil(protection_y)))):
			var color := image.get_pixel(x, y)
			if maxf(color.r, maxf(color.g, color.b)) > 0.01:
				terminal_y = y
		if terminal_y < 0:
			continue
		sampled_columns += 1
		min_terminal_y = minf(min_terminal_y, float(terminal_y))
		max_terminal_y = maxf(max_terminal_y, float(terminal_y))
	return {
		"protection_y": protection_y,
		"sampled_columns": sampled_columns,
		"shallowest_terminal_y": min_terminal_y,
		"deepest_terminal_y": max_terminal_y,
		"terminal_y_span": maxf(0.0, max_terminal_y - min_terminal_y),
	}


func _verify_production_copy_pixels(image: Image) -> void:
	_expect(image != null and image.get_size() == REFERENCE_VIEW, "production capture should keep the 1280x720 reference surface")
	if image == null or image.get_size() != REFERENCE_VIEW:
		return
	var cameo_rect := Rect2i(1020, 515, 220, 135)
	var loading_copy_rect := Rect2i(1010, 640, 230, 48)
	_expect(_count_readable(image, cameo_rect) > 180, "softened cameo should remain readable over the haze")
	_expect(_max_luminance(image, cameo_rect) <= 0.82, "cameo should no longer become the brightest white element")
	_expect(_count_readable(image, loading_copy_rect) > 90, "Korean loading copy should remain readable over the haze")
	_expect(_max_luminance(image, loading_copy_rect) <= 0.78, "loading copy should remain subordinate to the central ink atmosphere")
	_expect(_count_nonblack(image, Rect2i(36, 626, 900, 70)) > 120, "gold and ivory gameplay tip should remain readable over the haze")
	_expect(_count_bright(image, Rect2i(36, 626, 900, 70)) > 120, "gameplay-tip glyphs should retain strong contrast above the expanded haze")


func _verify_vertical_composition_stats(stats: Dictionary, view_size: Vector2i, label: String) -> void:
	var center_y := float(stats.get("center_of_luminance_y", 0.0))
	_expect(center_y >= 0.43 and center_y <= 0.72, "%s ink mass should stay in the authored rising-plume band instead of hanging from the top" % label)
	_expect(float(stats.get("max_low_row_run_ratio", 1.0)) <= 0.04, "%s should not contain a moving horizontal wrap gap" % label)
	_expect(int(stats.get("lower_field_pixels", 0)) >= int(float(view_size.x * view_size.y) * 0.01), "%s should keep visible ink activity in the lower field" % label)
	_expect(float(stats.get("terminal_row_drop", 1.0)) <= 0.015, "%s protection line should not expose a one-row hard cut" % label)
	_expect(float(stats.get("terminal_drop_ratio", 1.0)) <= 0.25, "%s protection-line drop should stay below 25%% of the nearby terminal haze" % label)


func _count_nonblack(image: Image, rect: Rect2i) -> int:
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.02 or color.g > 0.02 or color.b > 0.02:
				count += 1
	return count


func _count_bright(image: Image, rect: Rect2i) -> int:
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.72 and color.g > 0.72 and color.b > 0.72:
				count += 1
	return count


func _count_readable(image: Image, rect: Rect2i) -> int:
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.48 and color.g > 0.48 and color.b > 0.48:
				count += 1
	return count


func _max_luminance(image: Image, rect: Rect2i) -> float:
	var maximum := 0.0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var color := image.get_pixel(x, y)
			maximum = maxf(maximum, maxf(color.r, maxf(color.g, color.b)))
	return maximum


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
