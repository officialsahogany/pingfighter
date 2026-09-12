extends SceneTree

const Frame := preload("res://scripts/hud/scoreboard_overlay_frame_renderer.gd")
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const Scoreboard := preload("res://scripts/hud/scoreboard_renderer.gd")
const ScorePanel := preload("res://scripts/hud/scoreboard_overlay_score_panel_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const WarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const Warmup := preload("res://scripts/core/battle_boot_warmup_controller.gd")

var checks := 0
var failures: Array[String] = []

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	_verify_bitmap()
	_expect(WarmupPlan.get_effective_module_group("draw_runtime").has("scoreboard_renderer"), "boot constructs scoreboard in draw_runtime group")
	Loader._texture_cache.erase(Frame.SCROLL_TEXTURE_PATH)
	Loader._texture_cache.erase(Frame.TRANSFORM_SCROLL_TEXTURE_PATH)
	var before := Loader._texture_cache.size()
	var scoreboard := Scoreboard.new()
	_expect(scoreboard != null, "production scoreboard construction")
	var added := Loader._texture_cache.size() - before
	_expect(added == Frame.SCROLL_PREWARM_TEXTURE_COUNT and added == 2, "constructor warms two chrome textures, one more than v1")
	var normal := Loader.get_cached_texture(Frame.SCROLL_TEXTURE_PATH)
	var transform := Loader.get_cached_texture(Frame.TRANSFORM_SCROLL_TEXTURE_PATH)
	_expect(normal != null and transform != null and normal != transform, "both textures cached before draw")
	var frame := Frame.new()
	var cached_count := Loader._texture_cache.size()
	for active in [false, true, false, true, false]:
		_expect(frame.get_scroll_texture(active) == (transform if active else normal), "mode switches immediately in both directions")
	_expect(Loader._texture_cache.size() == cached_count, "mode selection never loads a texture")
	var frame_source := FileAccess.get_file_as_string("res://scripts/hud/scoreboard_overlay_frame_renderer.gd")
	var draw_source := frame_source.substr(frame_source.find("func draw("))
	_expect(not draw_source.contains("load_texture(") and not draw_source.contains("ResourceLoader.load("), "draw and selection contain zero synchronous load calls")
	var overlay_source := FileAccess.get_file_as_string("res://scripts/hud/scoreboard_overlay_renderer.gd")
	_expect(overlay_source.contains("frame_renderer.draw(canvas, scroll_draw_rect, alpha, ember_transform)"), "production state forwarded into chrome")
	_expect(overlay_source.contains("content_alpha > 0.001 and not ember_transform"), "same state hides normal panel during transform")
	var panel := ScorePanel.new()
	var board := Rect2(30, 180, 700, 390)
	for boss in [false, true]:
		var expected := Rect2(board.position + board.size * Vector2(.532 if boss else .165, .305), board.size * Vector2(.303, .420))
		_expect(panel._get_score_field_rect(board, boss).is_equal_approx(expected), "ordinary v1 panel rect preserved")
	var window := Frame.get_score_window_rect(board)
	var inner := Frame.get_score_window_inner_rect(board)
	_expect(window.encloses(inner), "measured transform inner paper in one window")
	_expect(inner.encloses(Frame.get_score_half_rect(board, false)) and inner.encloses(Frame.get_score_half_rect(board, true)), "transform helpers remain available to 7-B")
	print("SINGLE_WINDOW_REV1_PREWARM chrome_before=1 chrome_after=%d added=%d outer_boot_steps=%d draw_sync_loads=0" % [Frame.SCROLL_PREWARM_TEXTURE_COUNT, added - 1, Warmup.BOOT_WARMUP_TOTAL_STEPS])
	for failure in failures:
		push_error("SINGLE_WINDOW_REV1_RED " + failure)
	print("scoreboard_scroll_single_window_smoke: %s checks=%d failures=%d" % ["ok" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _verify_bitmap() -> void:
	var old := Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/hud/round_result_hwangyeokjeon_scroll_imagegen_v1.png"))
	var current := Image.load_from_file(ProjectSettings.globalize_path(Frame.TRANSFORM_SCROLL_TEXTURE_PATH))
	_expect(current != null and old != null, "PNG sources load")
	if current == null or old == null:
		return
	_expect(current.get_size() == Vector2i(1601, 897), "v2 dimensions")
	var safe_paper := Rect2i(Frame.get_score_window_inner_rect(Rect2(0, 0, 1601, 897)))
	var ink_pixels := 0
	for y in range(safe_paper.position.y, safe_paper.end.y):
		for x in range(safe_paper.position.x, safe_paper.end.x):
			var pixel := current.get_pixel(x, y)
			if (pixel.r + pixel.g + pixel.b) / 3.0 < 140.0 / 255.0:
				ink_pixels += 1
	_expect(ink_pixels == 0, "measured inner paper excludes ink border and all six knots")
	old.convert(Image.FORMAT_RGBA8)
	current.convert(Image.FORMAT_RGBA8)
	var before := PackedByteArray()
	var after := PackedByteArray()
	# Same pixel-center mask as the offline compositor: x224..1376, y251..672.
	for region: Rect2i in [Rect2i(0, 0, 1601, 251), Rect2i(0, 673, 1601, 224), Rect2i(0, 251, 224, 422), Rect2i(1377, 251, 224, 422)]:
		before.append_array(old.get_region(region).get_data())
		after.append_array(current.get_region(region).get_data())
	_expect(before == after, "mask outside RGBA byte identical")
	print("SINGLE_WINDOW_MASK outside_bytes=%d equal=%s" % [before.size(), before == after])

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
