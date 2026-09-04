extends SceneTree

# Windowed Vulkan AFTER capture for the approved Feedback22 EC5 hatch chrome.
# Run through run_feedback22_ec5_guardian_hatch_chrome_visual_qa.ps1.

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(760, 750)
const NORMAL_CAPTURE := "guardian_hatch_chrome_normal_760x750.png"
const LONG_CAPTURE := "guardian_hatch_chrome_long_760x750.png"
const FALLBACK_CAPTURE := "guardian_hatch_chrome_fallback_760x750.png"
const ROW_LUMINANCE_TABLE := "guardian_hatch_chrome_row_luminance.tsv"
const REPLACE_VALUE_SAFE_MARGIN := 2.0
const PROFILE_X_MIN := 200
const PROFILE_X_MAX := 235
const PROFILE_Y_MIN := 475
const PROFILE_Y_MAX := 501
const PROFILE_BRIGHT_THRESHOLD := 80.0


class FakeRuntime:
	extends RefCounted
	var snapshot: Dictionary = {}

	func is_overflow_choice_active() -> bool:
		return true

	func get_overflow_choice_snapshot() -> Dictionary:
		return snapshot.duplicate(true)


class CaptureCanvas:
	extends Node2D
	var host: Object
	var runtime: Object

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.045, 0.07, 0.105), true)
		draw_circle(Vector2(118.0, 245.0), 142.0, Color(0.08, 0.42, 0.43, 0.38))
		draw_circle(Vector2(655.0, 170.0), 118.0, Color(0.42, 0.17, 0.36, 0.32))
		draw_rect(Rect2(0.0, 620.0, 760.0, 130.0), Color(0.018, 0.035, 0.055), true)
		host.draw(self, runtime, Vector2(VIEW_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		_fail("EC5 hatch chrome visual QA requires a windowed renderer")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("Vulkan mobile renderer required, got %s" % RenderingServer.get_current_rendering_method())
		return
	var output_dir := OS.get_environment("FEEDBACK22_EC5_CAPTURE_DIR").strip_edges()
	if output_dir == "":
		output_dir = "D:/tmp/bosspong_feedback22_ec5_guardian_hatch_qa"
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create capture directory: %s" % output_dir)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var runtime := FakeRuntime.new()
	var host := LingpetOverflowChoiceOverlayHost.new()
	if not await _prewarm_host_threaded(host):
		return
	var canvas := CaptureCanvas.new()
	canvas.host = host
	canvas.runtime = runtime
	viewport.add_child(canvas)
	var normal_snapshot := _build_snapshot("rahoset", "라호세트", "황사진옥", "maribo", "마리보")
	var normal_path := await _capture_case(
		viewport,
		canvas,
		host,
		runtime,
		normal_snapshot,
		output_dir,
		NORMAL_CAPTURE,
		LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_TEXTURE
	)
	if normal_path == "":
		return
	var long_snapshot := _build_snapshot("nekuring", "네쿠링", "백골궁수진", "nekuring", "파루키라스")
	var long_path := await _capture_case(
		viewport,
		canvas,
		host,
		runtime,
		long_snapshot,
		output_dir,
		LONG_CAPTURE,
		LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_TEXTURE
	)
	if long_path == "":
		return
	var fallback_host := LingpetOverflowChoiceOverlayHost.new()
	fallback_host.configure_choice_frame_texture_path_for_tests(
		"res://tests/fixtures/feedback22_ec5_missing_guardian_hatch_chrome.png"
	)
	if not await _prewarm_host_threaded(fallback_host):
		return
	canvas.host = fallback_host
	var fallback_path := await _capture_case(
		viewport,
		canvas,
		fallback_host,
		runtime,
		normal_snapshot,
		output_dir,
		FALLBACK_CAPTURE,
		LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_PROCEDURAL_FALLBACK
	)
	if fallback_path == "":
		return
	var normal_text := host.get_choice_text_layout_for_tests(
		Vector2(VIEW_SIZE), normal_snapshot, "ko"
	)
	var long_text := host.get_choice_text_layout_for_tests(
		Vector2(VIEW_SIZE), long_snapshot, "ko"
	)
	var maribo_receipt: Dictionary = normal_text.get("replace_value", {}) as Dictionary
	var long_receipt: Dictionary = long_text.get("replace_value", {}) as Dictionary
	var button_receipts: Dictionary = host.get_last_button_receipts_for_tests()
	var replace_button: Dictionary = button_receipts.get("choice_replace", {}) as Dictionary
	var replace_label_rect: Rect2 = replace_button.get("label_rect", Rect2()) as Rect2
	var safe_rect := replace_label_rect.grow(-REPLACE_VALUE_SAFE_MARGIN)
	for receipt_value in [maribo_receipt, long_receipt]:
		var receipt := receipt_value as Dictionary
		var glyph_metric_rect: Rect2 = receipt.get("glyph_metric_rect", Rect2()) as Rect2
		if not _contains_rect(safe_rect, glyph_metric_rect):
			_fail(
				"Replace name font-metric rect violates the 2px UI-007 content margin: %s"
				% receipt
			)
			return
	var normal_image := Image.load_from_file(normal_path)
	var long_image := Image.load_from_file(long_path)
	var normal_profile := _measure_row_luminance(normal_image)
	var long_profile := _measure_row_luminance(long_image)
	if not _verify_clear_rows(normal_profile, "normal"):
		return
	if not _verify_clear_rows(long_profile, "long"):
		return
	var profile_path := output_dir.path_join(ROW_LUMINANCE_TABLE)
	if not _save_row_luminance_table(profile_path, normal_profile, long_profile):
		return
	print("[Feedback22EC5Capture] normal=%s route=%s" % [normal_path, LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_TEXTURE])
	print("[Feedback22EC5Capture] long=%s route=%s" % [long_path, LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_TEXTURE])
	print("[Feedback22EC5Capture] fallback=%s route=%s" % [fallback_path, LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_PROCEDURAL_FALLBACK])
	print(
		(
			"[Feedback22EC5Capture] maribo_glyph_metric=%s long_glyph_metric=%s "
			+ "ascent=%.1f descent=%.1f label=%s margin=%.1f"
		)
		% [
			maribo_receipt.get("glyph_metric_rect", Rect2()),
			long_receipt.get("glyph_metric_rect", Rect2()),
			float(maribo_receipt.get("font_ascent", 0.0)),
			float(maribo_receipt.get("font_descent", 0.0)),
			replace_label_rect,
			REPLACE_VALUE_SAFE_MARGIN,
		]
	)
	print(
		"[Feedback22EC5Luminance] profile=%s x=%d..%d y=%d..%d"
		% [profile_path, PROFILE_X_MIN, PROFILE_X_MAX, PROFILE_Y_MIN, PROFILE_Y_MAX]
	)
	_print_row_luminance_table(normal_profile, long_profile)
	print("[Feedback22EC5Capture] renderer=%s" % RenderingServer.get_current_rendering_method())
	print("feedback22_ec5_guardian_hatch_chrome_visual_qa: ok")
	ProjectResourceLoader.clear_caches()
	quit(0)


func _prewarm_host_threaded(host: Object) -> bool:
	for _poll_index in range(512):
		if bool(host.prewarm_choice_frame_step_for_tests()):
			return true
		await process_frame
	_fail("guardian hatch host threaded prewarm did not complete within 512 polls")
	return false


func _capture_case(
	viewport: SubViewport,
	canvas: Node2D,
	host: Object,
	runtime: Object,
	snapshot: Dictionary,
	output_dir: String,
	file_name: String,
	expected_route: String
) -> String:
	runtime.snapshot = snapshot
	canvas.queue_redraw()
	for _frame_index in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	var receipt: Dictionary = host.get_last_frame_receipt_for_tests()
	if str(receipt.get("route", "")) != expected_route:
		_fail("unexpected frame route for %s: %s" % [file_name, receipt])
		return ""
	var text_layout: Dictionary = host.get_choice_text_layout_for_tests(
		Vector2(VIEW_SIZE),
		snapshot,
		"ko"
	)
	for text_receipt_value in text_layout.values():
		var text_receipt := text_receipt_value as Dictionary
		if not bool(text_receipt.get("fits", false)):
			_fail("text escaped contract in %s: %s" % [file_name, text_receipt])
			return ""
	var image: Image = viewport.get_texture().get_image()
	var output_path := output_dir.path_join(file_name)
	if image == null or image.is_empty() or image.save_png(output_path) != OK:
		_fail("failed to save EC5 capture: %s" % output_path)
		return ""
	if not FileAccess.file_exists(output_path) or FileAccess.get_file_as_bytes(output_path).is_empty():
		_fail("EC5 capture missing or empty: %s" % output_path)
		return ""
	return output_path


func _build_snapshot(
	pet_id: String,
	display_name: String,
	skill_name: String,
	current_pet_id: String,
	current_display_name: String
) -> Dictionary:
	var art_path := LingpetCatalog.get_visual_path(pet_id, "cutin_art")
	ProjectResourceLoader.load_imported_texture(art_path)
	return {
		"active": true,
		"pending_pet_id": pet_id,
		"pending_display_name": display_name,
		"pending_art_path": art_path,
		"replacement_skill_name": skill_name,
		"replacement_skill_icon_path": "",
		"absorb_only": false,
		"slots": [{
			"slot_index": 0,
			"pet_id": current_pet_id,
			"display_name": current_display_name,
			"active": true,
		}],
		"replacement_guardian": {
			"pet_id": pet_id,
			"display_name": display_name,
			"art_path": art_path,
		},
	}


func _measure_row_luminance(image: Image) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if image == null or image.is_empty():
		return rows
	for y in range(PROFILE_Y_MIN, PROFILE_Y_MAX + 1):
		var maximum := 0.0
		var bright_pixels := 0
		for x in range(PROFILE_X_MIN, PROFILE_X_MAX + 1):
			var color := image.get_pixel(x, y)
			var luminance := 255.0 * (
				0.2126 * color.r + 0.7152 * color.g + 0.0722 * color.b
			)
			maximum = maxf(maximum, luminance)
			if luminance >= PROFILE_BRIGHT_THRESHOLD:
				bright_pixels += 1
		rows.append({"y": y, "max_luminance": maximum, "bright_pixels": bright_pixels})
	return rows


func _verify_clear_rows(profile: Array[Dictionary], label: String) -> bool:
	if profile.size() != PROFILE_Y_MAX - PROFILE_Y_MIN + 1:
		_fail("%s luminance profile did not cover the requested rows" % label)
		return false
	for y in range(490, 493):
		var row: Dictionary = profile[y - PROFILE_Y_MIN]
		if float(row.get("max_luminance", 255.0)) >= PROFILE_BRIGHT_THRESHOLD:
			_fail("%s Replace name did not clear row %d before the border: %s" % [label, y, row])
			return false
	for y in range(493, 497):
		var row: Dictionary = profile[y - PROFILE_Y_MIN]
		if float(row.get("max_luminance", 0.0)) < 100.0:
			_fail("%s UI-007 inner lower-border ramp missing from row %d: %s" % [label, y, row])
			return false
	for y in range(497, 501):
		var row: Dictionary = profile[y - PROFILE_Y_MIN]
		if float(row.get("max_luminance", 0.0)) < 200.0:
			_fail("%s UI-007 lower border missing from row %d: %s" % [label, y, row])
			return false
	return true


func _save_row_luminance_table(
	path: String,
	normal_profile: Array[Dictionary],
	long_profile: Array[Dictionary]
) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_fail("failed to create row luminance table: %s" % path)
		return false
	file.store_line("y\tnormal_max_luma\tnormal_ge80\tlong_max_luma\tlong_ge80")
	for index in range(normal_profile.size()):
		var normal_row: Dictionary = normal_profile[index]
		var long_row: Dictionary = long_profile[index]
		file.store_line(
			"%d\t%.1f\t%d\t%.1f\t%d"
			% [
				int(normal_row.get("y", -1)),
				float(normal_row.get("max_luminance", 0.0)),
				int(normal_row.get("bright_pixels", 0)),
				float(long_row.get("max_luminance", 0.0)),
				int(long_row.get("bright_pixels", 0)),
			]
		)
	file.close()
	return true


func _print_row_luminance_table(
	normal_profile: Array[Dictionary],
	long_profile: Array[Dictionary]
) -> void:
	print("[Feedback22EC5Luminance] y normal_max normal_ge80 long_max long_ge80")
	for index in range(normal_profile.size()):
		var normal_row: Dictionary = normal_profile[index]
		var long_row: Dictionary = long_profile[index]
		print(
			"[Feedback22EC5Luminance] %d %.1f %d %.1f %d"
			% [
				int(normal_row.get("y", -1)),
				float(normal_row.get("max_luminance", 0.0)),
				int(normal_row.get("bright_pixels", 0)),
				float(long_row.get("max_luminance", 0.0)),
				int(long_row.get("bright_pixels", 0)),
			]
		)


func _contains_rect(outer: Rect2, inner: Rect2) -> bool:
	return (
		outer.has_area()
		and inner.has_area()
		and inner.position.x >= outer.position.x - 0.01
		and inner.position.y >= outer.position.y - 0.01
		and inner.end.x <= outer.end.x + 0.01
		and inner.end.y <= outer.end.y + 0.01
	)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
