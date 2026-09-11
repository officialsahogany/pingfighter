extends SceneTree

const CharacterLivePreview := preload("res://scripts/ui/character_live_preview.gd")
const CharacterSelectAudioController := preload("res://scripts/audio/character_select_audio_controller.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const CharacterSelectMotionConfigBuilder := preload("res://scripts/ui/character_select_motion_config_builder.gd")
const CharacterSelectPrewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const CLICK_PATH := "res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_max_flagship_native97_2s_x4plusanime_hq1024_cutlinelock_paged_page00.png"
const CLICK_PAGE_PATHS := [
	CLICK_PATH,
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_max_flagship_native97_2s_x4plusanime_hq1024_cutlinelock_paged_page01.png",
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_max_flagship_native97_2s_x4plusanime_hq1024_cutlinelock_paged_page02.png",
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_max_flagship_native97_2s_x4plusanime_hq1024_cutlinelock_paged_page03.png",
]
const CLICK_PAGE_SHA256 := [
	"e6d6932bcedb9a6b3a03b26c0738f013f926a908f62439a6308bc4943ddd8b38",
	"c920bf3a40ee7998e063fb690e04f1cecb2ad2001c5ba25b8dcfc46c60ce05c8",
	"eaa758583e1b1a0d25b3c022442da58b3d078ce49e4013230377ce77e2a8ee59",
	"48a29893cd9c46aeb4899ac5856b96421e9068c42a930dfdafc972a5c50181a3",
]
const CHEST_PATH_SUFFIX := "viper_serin_hwangyeok_bandit_upperbody_chest_guard_idleanchor97_autosprite_v12_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_seamlock_paged_page00.png"
const CLICK_TRIM := Rect2(138.0, 34.0, 744.0, 963.0)
const PEAK_FRAME_INDEX := 48
const FRAME_COUNT := 97
const PAGE_CAPACITY := 25
const FACE_MOUTH_RECT := Rect2i(270, 100, 460, 330)
const DAGGER_ARM_RECT := Rect2i(70, 80, 580, 440)

var _failure_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var serin := _find_character("viper")
	_expect(not serin.is_empty(), "Serin character-select data should exist")
	if serin.is_empty():
		_finish()
		return

	_expect(str(serin.get("click_motion_sheet_path", "")) == CLICK_PATH, "ordinary Serin clicks should use the dedicated coy dagger-lick round trip")
	_expect(str(serin.get("confirm_intro_sheet_path", "")) == CLICK_PATH, "Serin select confirm should reuse the accepted Hwangyeok click art")
	_expect(serin.get("confirm_intro_pages", []) == serin.get("click_motion_pages", []), "Serin confirm and click must share all four accepted pages")
	_expect(str(serin.get("chest_click_motion_sheet_path", "")).ends_with(CHEST_PATH_SUFFIX), "Serin chest clicks should retain their separate free-hand guarded reaction")
	_expect(bool(serin.get("click_motion_voice_disabled", false)), "silent Serin click art must not inherit the confirm voice")

	var config := CharacterSelectMotionConfigBuilder.build_preview_click_motion_config(serin)
	_expect(str(config.get("path", "")) == CLICK_PATH, "production click config should resolve the dedicated Serin sheet")
	_expect(int(config.get("cols", 0)) == 5 and int(config.get("rows", 0)) == 5, "Serin click config should use bounded 5x5 pages")
	_expect(int(config.get("count", 0)) == FRAME_COUNT, "Serin click config should expose all 97 native Max/flagship frames")
	_expect(is_equal_approx(float(config.get("interval", 0.0)), 0.021), "Serin click config should compress the complete Max source to about two seconds")
	_expect(is_equal_approx(float(config.get("min_duration", 0.0)), 2.10), "Serin click config should preserve a brief neutral tail")
	var config_pages_value: Variant = config.get("pages", [])
	_expect(config_pages_value is Array and (config_pages_value as Array).size() == 4, "Serin click config should expose four prewarmed pages")
	_expect(config.get("trim_rect", Rect2()) == CLICK_TRIM, "Serin click config should preserve the idle-centered cutline crop")
	_expect(bool(config.get("align_bottom_to_cutline", false)), "Serin click should stay attached to the shared bottom cutline")
	_expect(is_equal_approx(float(config.get("stage_scale", 0.0)), 1.0), "Serin click should retain the accepted idle apparent scale")
	_expect(is_zero_approx(float(config.get("stage_x_offset_ratio", 1.0))), "Serin click should not add a horizontal registration offset")
	_expect(is_zero_approx(float(config.get("stage_y_offset_ratio", 1.0))), "Serin click should not add a vertical registration offset")
	_expect(is_equal_approx(float(config.get("transition_duration", 0.0)), 0.10), "Serin click should keep the accepted entry blend")
	_expect(is_equal_approx(float(config.get("return_transition_duration", 0.0)), 0.12), "Serin click should keep the accepted return blend")
	_expect(str(config.get("restore_elapsed_mode", "")) == "restart", "Serin click should return to idle frame zero")

	var images: Array[Image] = []
	for page_index in range(CLICK_PAGE_PATHS.size()):
		var page_path: String = CLICK_PAGE_PATHS[page_index]
		_expect(FileAccess.file_exists(page_path), "promoted Serin click page %d should exist" % page_index)
		_expect(FileAccess.get_sha256(page_path) == CLICK_PAGE_SHA256[page_index], "promoted Serin click page %d should retain the reviewed bytes" % page_index)
		var page_image := Image.load_from_file(ProjectSettings.globalize_path(page_path))
		_expect(page_image != null and page_image.get_size() == Vector2i(5120, 5120), "Serin click page %d should keep twenty-five 1024 px cells" % page_index)
		if page_image != null:
			images.append(page_image)
	if images.size() == 4:
		var frame_zero := _frame(images, 0)
		var peak_frame := _frame(images, PEAK_FRAME_INDEX)
		var frame_final := _frame(images, FRAME_COUNT - 1)
		var face_mouth_changed := _count_changed_pixels(frame_zero, peak_frame, FACE_MOUTH_RECT, 18)
		var dagger_arm_changed := _count_changed_pixels(frame_zero, peak_frame, DAGGER_ARM_RECT, 18)
		var smoothness := _smoothness_metrics(images)
		var seam_iou := _alpha_iou(frame_zero, frame_final, 12)
		print("Serin click metrics: face_mouth_changed=%d dagger_arm_changed=%d mean_step=%.3f max_step=%.3f exact_repeats=%d seam_alpha_iou=%.6f" % [face_mouth_changed, dagger_arm_changed, float(smoothness.get("mean_step", 999.0)), float(smoothness.get("max_step", 999.0)), int(smoothness.get("exact_repeats", 99)), seam_iou])
		_expect(face_mouth_changed >= 70000, "Serin click peak should visibly show the coy tongue-and-mouth reaction")
		_expect(dagger_arm_changed >= 100000, "Serin click peak should visibly tilt the curved dagger to her mouth")
		_expect(float(smoothness.get("mean_step", 999.0)) <= 1.90, "Serin click should retain the measured native-97 smoothness improvement")
		_expect(float(smoothness.get("max_step", 999.0)) <= 7.0, "Serin click motion should avoid large consecutive-frame jumps")
		_expect(int(smoothness.get("exact_repeats", 99)) == 0, "Serin click motion should not hide choppiness with repeated adjacent holds")
		_expect(seam_iou >= 0.98, "Serin click should preserve the reviewed neutral-to-neutral alpha seam")

	var preview := CharacterLivePreview.new()
	preview.preview_vfx_enabled = false
	preview.size = Vector2(640.0, 800.0)
	preview.set_process(false)
	root.add_child(preview)
	preview.set_character(serin, null)
	await _wait_for_fullframe_sheet(preview)
	_expect(preview.play_fullframe_one_shot(config), "Serin click should start through the production LivePreview renderer")
	_expect(preview.is_one_shot_playing(), "production preview should enter Serin's dedicated click one-shot")
	var click_texture := preview.get("fullframe_sheet_texture") as Texture2D
	_expect(click_texture != null and click_texture.resource_path == CLICK_PATH, "production preview should bind the promoted Serin click texture")
	preview.queue_free()
	await process_frame

	var audio := CharacterSelectAudioController.new()
	audio.click_voice_player = AudioStreamPlayer.new()
	audio.click_voice_player.stream = load(str(serin.get("confirm_intro_voice_path", "")))
	audio.click_voice_pending = true
	audio.click_voice_delay_remaining = 0.22
	audio.prepare_click_voice(serin)
	_expect(audio.click_voice_player.stream == null, "silent Serin click should clear rather than inherit the confirm stream")
	_expect(not audio.click_voice_pending, "silent Serin click should not arm delayed confirm audio")
	audio.click_voice_player.free()
	audio.click_voice_player = null

	var prewarm := CharacterSelectPrewarm.new()
	prewarm.begin("res://scenes/character_select.tscn")
	for page_path in CLICK_PAGE_PATHS:
		_expect(_prewarm_has_job(prewarm, page_path, "Texture2D"), "character-select loading should prewarm every Serin click page")
	_cancel_prewarm(prewarm)

	for page_path in CLICK_PAGE_PATHS:
		var import_text := FileAccess.get_file_as_string(page_path + ".import")
		_expect(import_text.contains("compress/mode=2"), "Serin click pages should use the large-sheet VRAM policy")
		_expect(import_text.contains("\"vram_texture\": true"), "Serin click pages should materialize as VRAM textures")
		_expect(import_text.contains("compress/high_quality=true"), "Serin click pages should use high-quality VRAM compression")
		_expect(import_text.contains("mipmaps/generate=false"), "Serin click pages should keep mipmaps disabled")
	images.clear()
	audio = null
	prewarm = null
	ProjectResourceLoader.clear_caches()
	await process_frame
	await process_frame
	call_deferred("_finish")


func _frame(pages: Array[Image], index: int) -> Image:
	@warning_ignore("integer_division")
	var page_index := int(index / PAGE_CAPACITY)
	var local_index := index % PAGE_CAPACITY
	@warning_ignore("integer_division")
	var row := int(local_index / 5)
	return pages[page_index].get_region(Rect2i((local_index % 5) * 1024, row * 1024, 1024, 1024))


func _smoothness_metrics(pages: Array[Image]) -> Dictionary:
	var previous := _frame(pages, 0)
	previous.resize(128, 128, Image.INTERPOLATE_LANCZOS)
	var maximum := 0.0
	var total := 0.0
	var exact_repeats := 0
	for index in range(1, FRAME_COUNT):
		var current := _frame(pages, index)
		current.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		var step := _mean_abs_rgba_delta(previous, current)
		maximum = maxf(maximum, step)
		total += step
		if previous.get_data() == current.get_data():
			exact_repeats += 1
		previous = current
	return {
		"mean_step": total / float(FRAME_COUNT - 1),
		"max_step": maximum,
		"exact_repeats": exact_repeats,
	}


func _mean_abs_rgba_delta(before: Image, after: Image) -> float:
	var total := 0.0
	for y in range(before.get_height()):
		for x in range(before.get_width()):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			total += absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a)
	return total * 255.0 / float(before.get_width() * before.get_height() * 4)


func _count_changed_pixels(before: Image, after: Image, region: Rect2i, threshold: int) -> int:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, before.get_size()))
	var changed := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			var delta := maxi(absi(int(round(a.r * 255.0)) - int(round(b.r * 255.0))), absi(int(round(a.g * 255.0)) - int(round(b.g * 255.0))))
			delta = maxi(delta, absi(int(round(a.b * 255.0)) - int(round(b.b * 255.0))))
			delta = maxi(delta, absi(int(round(a.a * 255.0)) - int(round(b.a * 255.0))))
			if delta >= threshold:
				changed += 1
	return changed


func _alpha_iou(a: Image, b: Image, threshold: int) -> float:
	var intersection := 0
	var union := 0
	for y in range(a.get_height()):
		for x in range(a.get_width()):
			var a_used := int(round(a.get_pixel(x, y).a * 255.0)) > threshold
			var b_used := int(round(b.get_pixel(x, y).a * 255.0)) > threshold
			if a_used or b_used:
				union += 1
				if a_used and b_used:
					intersection += 1
	return float(intersection) / float(maxi(union, 1))


func _wait_for_fullframe_sheet(preview: Control, max_frames: int = 180) -> void:
	for _index in range(max_frames):
		if preview.get("fullframe_sheet_texture") != null:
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


func _cancel_prewarm(prewarm: Object) -> void:
	var current_path := str(prewarm.get("current_path"))
	if current_path != "":
		ResourceLoader.load_threaded_get(current_path)
	prewarm.set("jobs", [])
	prewarm.set("current_job", {})
	prewarm.set("current_path", "")
	prewarm.set("loaded_character_select_scene", null)
	prewarm.set("active", false)
	prewarm.set("finished", true)


func _finish() -> void:
	if _failure_count > 0:
		quit(1)
		return
	print("serin_click_runtime_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failure_count += 1
	push_error(message)
