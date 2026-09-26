extends SceneTree

const CharacterLivePreview := preload("res://scripts/ui/character_live_preview.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const CharacterSelectPrewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const ROOT := "res://assets/ui/character_live2d/"
const STEM := "viper_serin_hwangyeok_bandit_upperbody_idle_loop97_autosprite_v5_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged"
const STILL_PATH := ROOT + STEM + "_still.png"
const PAGE_PATHS := [
	ROOT + STEM + "_page00.png",
	ROOT + STEM + "_page01.png",
	ROOT + STEM + "_page02.png",
	ROOT + STEM + "_page03.png",
]
const PAGE_SHA256 := [
	"38a4ee8183e4c11b4fdd1319434ef8dc44f1f96819eb56382cac8346d265c752",
	"41dbacf3d6c537138410255085223306484afa1388191d53523fd6d408fb52f8",
	"d76444ce55dc510bdf93e3f0dd64be9b9a2f37551caf6005b5f9041a0851a994",
	"58d7338eca1da608ec5cd57e94fcad41a4dd53d8c8b30e1e1e8fcf17d410e317",
]
const PAGE_COUNTS := [25, 25, 25, 22]
const STILL_SHA256 := "40011397a461a7f3abb14e8e4a6137c3a61ebadfe3a4d888445970e523e977e7"
const FRAME_COUNT := 97
const FRAME_INTERVAL := 0.042
const TRIM := Rect2(144.0, 31.0, 749.0, 966.0)
const CELL_SIZE := Vector2i(1024, 1024)

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var serin := _find_character("viper")
	_expect(not serin.is_empty(), "Serin character-select data should exist")
	if serin.is_empty():
		_finish()
		return

	_expect(str(serin.get("live2d_preview_still_path", "")) == STILL_PATH, "Serin should use the matching Max frame-zero still")
	var candidates: Array = serin.get("live2d_fullframe_sheet_candidates", [])
	_expect(candidates.size() >= 3, "Serin should keep Max, legacy1536, and v4edge candidates")
	if candidates.is_empty() or not (candidates[0] is Dictionary):
		_finish()
		return
	var primary: Dictionary = candidates[0]
	_expect(str(primary.get("path", "")) == PAGE_PATHS[0], "Max97 idle pages should be the production primary")
	_expect(int(primary.get("count", 0)) == FRAME_COUNT, "Max idle should expose all 97 native frames")
	_expect(is_equal_approx(float(primary.get("interval", 0.0)), FRAME_INTERVAL), "Max idle should use the shared 0.042 cadence")
	_expect(primary.get("trim_rect", Rect2()) == TRIM, "Max idle should use the reviewed fixed crop")
	var pages: Array = primary.get("pages", [])
	_expect(pages.size() == PAGE_PATHS.size(), "Max idle should declare four bounded pages")
	var declared_count := 0
	if pages.size() == PAGE_PATHS.size():
		for page_index in range(pages.size()):
			var page: Dictionary = pages[page_index]
			_expect(str(page.get("path", "")) == PAGE_PATHS[page_index], "Max idle page order should remain stable")
			_expect(int(page.get("cols", 0)) == 5 and int(page.get("rows", 0)) == 5, "Max idle pages should use 5x5 cells")
			_expect(int(page.get("count", 0)) == PAGE_COUNTS[page_index], "Max idle page count should remain stable")
			declared_count += int(page.get("count", 0))
	_expect(declared_count == FRAME_COUNT, "Max idle page manifest should total 97 frames")
	_expect(str((candidates[1] as Dictionary).get("path", "")).contains("legacy1536_v1"), "approved legacy1536 pages should remain the immediate rollback")
	_expect(str((candidates[2] as Dictionary).get("path", "")).ends_with("viper_serin_hwangyeok_bandit_upperbody_idle_loop49_autosprite_v4edge_mattehair_hq1024_safe.png"), "v4edge one-sheet should remain the secondary rollback")

	_expect(FileAccess.get_sha256(STILL_PATH) == STILL_SHA256, "Max idle still should retain reviewed bytes")
	_verify_vram_import(STILL_PATH, "Max idle still")
	var still_texture := load(STILL_PATH) as Texture2D
	_expect(still_texture != null and still_texture.get_size() == Vector2(1024.0, 1024.0), "Max idle still should load at 1024px")

	var first_frame: Image = null
	var last_frame: Image = null
	var previous_small: Image = null
	var step_total := 0.0
	var step_max := 0.0
	var exact_repeats := 0
	var global_index := 0
	for page_index in range(PAGE_PATHS.size()):
		var page_path: String = PAGE_PATHS[page_index]
		_expect(FileAccess.get_sha256(page_path) == PAGE_SHA256[page_index], "Max idle page %d should retain reviewed bytes" % page_index)
		_verify_vram_import(page_path, "Max idle page %d" % page_index)
		var texture := load(page_path) as Texture2D
		_expect(texture != null and texture.get_size() == Vector2(5120.0, 5120.0), "Max idle page %d should load as a 5x5 texture" % page_index)
		var page_image := Image.load_from_file(ProjectSettings.globalize_path(page_path))
		_expect(page_image != null and page_image.get_size() == Vector2i(5120, 5120), "Max idle page %d source should decode" % page_index)
		if page_image == null:
			continue
		for local_index in range(PAGE_COUNTS[page_index]):
			var frame := _page_frame(page_image, local_index)
			_expect(_edge_alpha_max(frame) == 0, "Max idle frame %d should keep every cell edge transparent" % global_index)
			if global_index == 0:
				first_frame = frame.duplicate()
			if global_index == FRAME_COUNT - 1:
				last_frame = frame.duplicate()
			var small := frame.duplicate()
			small.resize(128, 128, Image.INTERPOLATE_LANCZOS)
			if previous_small != null:
				var step := _mean_abs_rgba_delta(previous_small, small)
				step_total += step
				step_max = maxf(step_max, step)
				if previous_small.get_data() == small.get_data():
					exact_repeats += 1
			previous_small = small
			global_index += 1
	_expect(global_index == FRAME_COUNT, "Max idle source pages should decode all 97 frames")
	_expect(exact_repeats == 0, "Max idle should not hide choppiness with adjacent repeated holds")
	_expect(step_max <= 3.5, "Max idle should avoid large consecutive-frame jumps")
	_expect(step_total / float(FRAME_COUNT - 1) <= 1.5, "Max idle should keep a smooth native-frame mean step")
	if first_frame != null and last_frame != null:
		_expect(_alpha_iou(first_frame, last_frame, 12) >= 0.99, "Max idle final frame should return to the neutral loop silhouette")
		var first_small := first_frame.duplicate()
		var last_small := last_frame.duplicate()
		first_small.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		last_small.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		_expect(_mean_abs_rgba_delta(last_small, first_small) <= 2.0, "Max idle loop seam should stay near a normal adjacent step")

	var preview := CharacterLivePreview.new()
	preview.preview_vfx_enabled = false
	preview.size = Vector2(640.0, 800.0)
	root.add_child(preview)
	preview.set_character(serin, still_texture)
	await _wait_for_fullframe_sheet(preview)
	_expect((preview.get("fullframe_page_textures") as Array).size() == 4, "production preview should load every Max idle page")
	_expect(int(preview.get("fullframe_count")) == FRAME_COUNT, "production preview should expose all 97 Max idle frames")
	_expect(is_equal_approx(float(preview.get("fullframe_interval")), FRAME_INTERVAL), "production preview should preserve the Max idle cadence")
	_expect(preview.get("fullframe_trim_relative_rect") == TRIM, "production preview should apply the reviewed Max trim")
	var loaded_texture := preview.get("fullframe_sheet_texture") as Texture2D
	_expect(loaded_texture != null and loaded_texture.resource_path == PAGE_PATHS[0], "production preview should bind Max idle page zero")
	preview.queue_free()
	await process_frame

	var prewarm := CharacterSelectPrewarm.new()
	prewarm.begin("res://scenes/character_select.tscn")
	for page_path in PAGE_PATHS:
		_expect(_prewarm_has_job(prewarm, page_path, "Texture2D"), "character-select loading should prewarm every Max idle page")
	prewarm.cancel_and_drain_current_request()
	ProjectResourceLoader.clear_caches()
	await process_frame
	_finish()


func _page_frame(page: Image, local_index: int) -> Image:
	@warning_ignore("integer_division")
	var row := int(local_index / 5)
	return page.get_region(Rect2i((local_index % 5) * CELL_SIZE.x, row * CELL_SIZE.y, CELL_SIZE.x, CELL_SIZE.y))


func _edge_alpha_max(image: Image) -> int:
	var maximum := 0
	for x in range(image.get_width()):
		maximum = maxi(maximum, int(round(image.get_pixel(x, 0).a * 255.0)))
		maximum = maxi(maximum, int(round(image.get_pixel(x, image.get_height() - 1).a * 255.0)))
	for y in range(image.get_height()):
		maximum = maxi(maximum, int(round(image.get_pixel(0, y).a * 255.0)))
		maximum = maxi(maximum, int(round(image.get_pixel(image.get_width() - 1, y).a * 255.0)))
	return maximum


func _mean_abs_rgba_delta(before: Image, after: Image) -> float:
	var total := 0.0
	for y in range(before.get_height()):
		for x in range(before.get_width()):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			total += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a)
	return total * 255.0 / float(before.get_width() * before.get_height() * 4)


func _alpha_iou(before: Image, after: Image, threshold: int) -> float:
	var intersection := 0
	var union := 0
	var normalized_threshold := float(threshold) / 255.0
	for y in range(before.get_height()):
		for x in range(before.get_width()):
			var before_used := before.get_pixel(x, y).a > normalized_threshold
			var after_used := after.get_pixel(x, y).a > normalized_threshold
			if before_used and after_used:
				intersection += 1
			if before_used or after_used:
				union += 1
	return float(intersection) / float(maxi(union, 1))


func _verify_vram_import(path: String, label: String) -> void:
	var text := FileAccess.get_file_as_string(path + ".import")
	_expect(text.contains("compress/mode=2"), "%s should use VRAM compression" % label)
	_expect(text.contains("compress/high_quality=true"), "%s should use high-quality BPTC" % label)
	_expect(text.contains("\"vram_texture\": true"), "%s should materialize as a VRAM texture" % label)
	_expect(text.contains("mipmaps/generate=false"), "%s should keep mipmaps disabled" % label)


func _wait_for_fullframe_sheet(preview: Control, max_frames: int = 900) -> void:
	for _index in range(max_frames):
		if preview.get("fullframe_sheet_texture") != null and not bool(preview.get("fullframe_loading")):
			return
		preview.call("_process", 1.0 / 60.0)
		await process_frame


func _find_character(character_id: String) -> Dictionary:
	for value in CharacterSelectData.get_characters():
		if value is Dictionary and str((value as Dictionary).get("id", "")) == character_id:
			return value
	return {}


func _prewarm_has_job(prewarm: Object, path: String, type_hint: String) -> bool:
	var current_job: Dictionary = prewarm.get("current_job")
	if str(current_job.get("path", "")) == path and str(current_job.get("type", "")) == type_hint:
		return true
	for value in prewarm.get("jobs"):
		if value is Dictionary:
			var job: Dictionary = value
			if str(job.get("path", "")) == path and str(job.get("type", "")) == type_hint:
				return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func _finish() -> void:
	if failures.is_empty():
		print("serin_max_idle_runtime_smoke: ok")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)
