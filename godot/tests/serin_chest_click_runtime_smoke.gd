extends SceneTree

const CharacterLivePreview := preload("res://scripts/ui/character_live_preview.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const CharacterSelectMotionConfigBuilder := preload("res://scripts/ui/character_select_motion_config_builder.gd")
const CharacterSelectPrewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const CharacterSelectScreen := preload("res://scripts/ui/character_select_screen.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const CHEST_CLICK_PATH := "res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_idleanchor97_autosprite_v12_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_seamlock_paged_page00.png"
const CHEST_PAGE_PATHS := [
	CHEST_CLICK_PATH,
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_idleanchor97_autosprite_v12_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_seamlock_paged_page01.png",
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_idleanchor97_autosprite_v12_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_seamlock_paged_page02.png",
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_idleanchor97_autosprite_v12_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_seamlock_paged_page03.png",
]
const CHEST_PAGE_SHA256 := [
	"0afce4e30d10ad277423021ff267494ad7ca47db6f39755b01432f2d5eab264e",
	"dd988cbdea13a698502c8e197ff6ac5686ba9472290a4400fa23bde51c61c34f",
	"24241ad894b86dc8973678c48ccc6fb916da303f894895bbd15315fe6496e5b4",
	"a05ecc1edadce886699130afbd604daae84ba46c3516ca74e36fe56a06d3dd6d",
]
const PREVIOUS_CHEST_CLICK_PATH := "res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_connectedarm97_autosprite_v11_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged_page00.png"
const PREVIOUS_CHEST_PAGE_PATHS := [
	PREVIOUS_CHEST_CLICK_PATH,
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_connectedarm97_autosprite_v11_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged_page01.png",
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_connectedarm97_autosprite_v11_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged_page02.png",
	"res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_chest_guard_connectedarm97_autosprite_v11_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged_page03.png",
]
# Deliberate RED switches only this quality fixture to PREVIOUS_CHEST_PAGE_PATHS.
const QUALITY_PAGE_PATHS := CHEST_PAGE_PATHS
const IDLE_STILL_PATH := "res://assets/ui/character_live2d/viper_serin_hwangyeok_bandit_upperbody_idle_loop97_autosprite_v5_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged_still.png"
const CHEST_HIT_RECT := Rect2(0.24, 0.34, 0.35, 0.20)
const CHEST_TRIM := Rect2(95.0, 31.0, 847.0, 966.0)
const CHEST_STAGE_SCALE := 1.0
const CHEST_STAGE_X_OFFSET_RATIO := 0.0
const PEAK_FRAME_INDEX := 48
const FRAME_COUNT := 97
const PAGE_CAPACITY := 25
const FACE_REACTION_RECT := Rect2i(300, 120, 400, 290)
const FREE_HAND_CHEST_RECT := Rect2i(250, 260, 510, 460)
const DAGGER_BLADE_RECT := Rect2i(20, 40, 230, 350)
const BODY_CORE_RECT := Rect2i(340, 300, 420, 680)
const HIP_HAND_RECT := Rect2i(540, 500, 250, 320)
const SLEEVE_STRIPE_RECT := Rect2i(540, 250, 220, 470)
const OUTER_HAIR_DEFECT_RECT := Rect2i(700, 100, 160, 260)
const SLEEVE_STRIPE_MIN_PIXELS := 1400

var _failure_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var serin := _find_character("viper")
	_expect(not serin.is_empty(), "Serin character-select data should exist")
	if serin.is_empty():
		_finish()
		return

	_expect(serin.get("chest_click_hit_rect", Rect2()) == CHEST_HIT_RECT, "Serin chest click should use the reviewed upper-bodice region")
	_expect(str(serin.get("chest_click_motion_sheet_path", "")) == CHEST_CLICK_PATH, "Serin chest hit should route to the connected-arm Max reaction")
	_expect(str(serin.get("click_motion_sheet_path", "")) != CHEST_CLICK_PATH, "ordinary Serin clicks should keep the existing selection motion")
	_expect(FileAccess.file_exists(PREVIOUS_CHEST_CLICK_PATH), "the previous v11 chest reaction should remain available as an immediate rollback asset")
	_expect(not bool(serin.get("chest_click_motion_disabled", true)), "Serin chest click should be enabled")
	_expect(str(serin.get("chest_click_motion_voice_path", "")) == "", "Serin chest click should wait for its dedicated voice")

	var config := CharacterSelectMotionConfigBuilder.build_preview_chest_click_motion_config(serin)
	_expect(str(config.get("path", "")) == CHEST_CLICK_PATH, "Serin chest config should use the approved AutoSprite sheet")
	_expect(int(config.get("cols", 0)) == 5 and int(config.get("rows", 0)) == 5, "Serin chest config should use bounded 5x5 pages")
	_expect(int(config.get("count", 0)) == FRAME_COUNT, "Serin chest config should expose all 97 native Max RGB frames")
	_expect(is_equal_approx(float(config.get("interval", 0.0)), 0.021), "Serin chest config should use the standard 47.6 fps cadence")
	_expect(is_equal_approx(float(config.get("min_duration", 0.0)), 2.04), "Serin chest config should keep the standard two-second reaction duration")
	var config_pages_value: Variant = config.get("pages", [])
	_expect(config_pages_value is Array and (config_pages_value as Array).size() == 4, "Serin chest config should expose four prewarmed pages")
	_expect(config.get("trim_rect", Rect2()) == CHEST_TRIM, "Serin chest config should use the cutline-locked trim")
	_expect(bool(config.get("align_bottom_to_cutline", false)), "Serin chest reaction should remain attached to the lower cutline")
	_expect(is_equal_approx(float(config.get("stage_scale", 0.0)), CHEST_STAGE_SCALE), "Serin chest reaction should preserve the accepted idle apparent scale")
	_expect(is_equal_approx(float(config.get("stage_x_offset_ratio", 0.0)), CHEST_STAGE_X_OFFSET_RATIO), "Serin chest reaction should keep the accepted horizontal registration")
	_expect(is_equal_approx(float(config.get("transition_duration", 0.0)), 0.10), "Serin chest config should keep the accepted entry blend")
	_expect(is_equal_approx(float(config.get("return_transition_duration", 0.0)), 0.12), "Serin chest config should keep the accepted return blend")
	_expect(str(config.get("restore_elapsed_mode", "")) == "restart", "Serin chest reaction should return to idle frame zero")

	var images: Array[Image] = []
	for page_index in range(CHEST_PAGE_PATHS.size()):
		var page_path: String = CHEST_PAGE_PATHS[page_index]
		_expect(FileAccess.file_exists(page_path), "promoted Serin chest page %d should exist" % page_index)
		_expect(FileAccess.get_sha256(page_path) == CHEST_PAGE_SHA256[page_index], "promoted Serin chest page %d should retain the reviewed bytes" % page_index)
		var quality_page_path: String = QUALITY_PAGE_PATHS[page_index]
		var page_image := Image.load_from_file(ProjectSettings.globalize_path(quality_page_path))
		_expect(page_image != null and page_image.get_size() == Vector2i(5120, 5120), "Serin chest page %d should keep twenty-five 1024 px cells" % page_index)
		if page_image != null:
			images.append(page_image)
	if images.size() == 4:
		var frame_zero := _frame(images, 0)
		var peak_frame := _frame(images, PEAK_FRAME_INDEX)
		var final_frame := _frame(images, FRAME_COUNT - 1)
		var idle_still := Image.load_from_file(ProjectSettings.globalize_path(IDLE_STILL_PATH))
		var frame_zero_bounds := frame_zero.get_used_rect()
		var peak_bounds := peak_frame.get_used_rect()
		var face_changed := _count_changed_pixels(frame_zero, peak_frame, FACE_REACTION_RECT, 18)
		var chest_changed := _count_changed_pixels(frame_zero, peak_frame, FREE_HAND_CHEST_RECT, 18)
		var dagger_alpha_iou := _alpha_iou_region(frame_zero, peak_frame, DAGGER_BLADE_RECT, 12)
		var dagger_start_pixels := _count_alpha_pixels(frame_zero, DAGGER_BLADE_RECT, 12)
		var dagger_peak_pixels := _count_alpha_pixels(peak_frame, DAGGER_BLADE_RECT, 12)
		var dagger_peak_coverage_ratio := float(dagger_peak_pixels) / float(maxi(dagger_start_pixels, 1))
		var hip_hand_skin_start := _count_skin_pixels(frame_zero, HIP_HAND_RECT)
		var hip_hand_skin_peak := _count_skin_pixels(peak_frame, HIP_HAND_RECT)
		var hip_hand_skin_peak_ratio := float(hip_hand_skin_peak) / float(maxi(hip_hand_skin_start, 1))
		var body_core_shift := absf(_alpha_centroid_x(frame_zero, BODY_CORE_RECT) - _alpha_centroid_x(peak_frame, BODY_CORE_RECT))
		var smoothness := _smoothness_metrics(images)
		var final_alpha_iou := _alpha_iou(frame_zero, final_frame, 12)
		var sleeve_stripe_min := 2147483647
		var outer_hair_white_max := 0
		for frame_index in range(FRAME_COUNT):
			var frame := _frame(images, frame_index)
			sleeve_stripe_min = mini(sleeve_stripe_min, _count_silver_pixels(frame, SLEEVE_STRIPE_RECT))
			outer_hair_white_max = maxi(outer_hair_white_max, _count_bright_neutral_pixels(frame, OUTER_HAIR_DEFECT_RECT))
		print("Serin v12 idle-anchor Max97 metrics: width_delta=%d bbox_center_shift=%.2f body_core_shift=%.2f face_changed=%d free_hand_chest_changed=%d dagger_alpha_iou=%.6f dagger_peak_coverage=%.3f hip_hand_skin_peak_ratio=%.3f mean_step=%.3f max_step=%.3f final_alpha_iou=%.6f sleeve_stripe_min=%d outer_hair_white_max=%d" % [
			abs(frame_zero_bounds.size.x - peak_bounds.size.x),
			absf(frame_zero_bounds.get_center().x - peak_bounds.get_center().x),
			body_core_shift,
			face_changed,
			chest_changed,
			dagger_alpha_iou,
			dagger_peak_coverage_ratio,
			hip_hand_skin_peak_ratio,
			float(smoothness.get("mean_step", 999.0)),
			float(smoothness.get("max_step", 999.0)),
			final_alpha_iou,
			sleeve_stripe_min,
			outer_hair_white_max,
		])
		_expect(idle_still != null, "the accepted Serin idle seam frame should load")
		if idle_still != null:
			_expect(frame_zero.get_data() == idle_still.get_data(), "Serin chest frame zero should exactly match the accepted upper-body idle frame")
			_expect(final_frame.get_data() == idle_still.get_data(), "Serin chest final frame should exactly match the accepted upper-body idle frame")
		_expect(abs(frame_zero_bounds.size.x - peak_bounds.size.x) <= 70, "Serin chest peak should preserve the fixed camera and restrained silhouette scale")
		_expect(body_core_shift <= 10.0, "Serin chest peak should avoid an exaggerated whole-body recoil")
		_expect(face_changed >= 35000, "Serin chest peak should visibly change the blush and mildly pouty face")
		_expect(chest_changed >= 75000, "Serin chest peak should visibly move the empty screen-right hand over the actual bust")
		_expect(dagger_alpha_iou >= 0.05, "Serin chest peak should keep overlap with the upright screen-left dagger region")
		_expect(dagger_peak_coverage_ratio >= 0.78, "Serin chest peak should retain the screen-left dagger despite its restrained pose shift")
		_expect(hip_hand_skin_peak_ratio <= 0.65, "Serin chest peak should move the original hip hand away instead of leaving it behind as a third arm")
		_expect(float(smoothness.get("mean_step", 999.0)) <= 1.90, "Serin chest motion should retain the measured native-97 smoothness")
		_expect(float(smoothness.get("max_step", 999.0)) <= 7.0, "Serin chest motion should avoid large consecutive-frame jumps")
		_expect(int(smoothness.get("exact_repeats", 99)) == 0, "Serin chest motion should not hide choppiness with repeated adjacent holds")
		_expect(final_alpha_iou >= 0.98, "Serin chest final pose should recover the reviewed neutral-to-neutral alpha seam")
		_expect(sleeve_stripe_min >= SLEEVE_STRIPE_MIN_PIXELS, "Serin's moving chest-cover arm should keep its silver-white sleeve stripe in every frame")
		_expect(outer_hair_white_max == 0, "Serin's screen-right outer hair should not retain the reviewed white-line artifact")

	var preview := CharacterLivePreview.new()
	preview.preview_vfx_enabled = false
	preview.size = Vector2(640.0, 800.0)
	preview.set_process(false)
	root.add_child(preview)
	preview.set_character(serin, null)
	await _wait_for_fullframe_sheet(preview)
	var region_rect: Rect2 = preview.get_live2d_region_rect(CHEST_HIT_RECT)
	_expect(region_rect.has_area(), "the production preview should resolve Serin's chest hit region")
	if region_rect.has_area():
		var screen := CharacterSelectScreen.new()
		screen.set("preview", preview)
		_expect(bool(screen.call("_is_preview_chest_click", serin, preview.position + region_rect.get_center())), "the production click router should classify Serin's bodice as a chest hit")
		var ordinary_serin := serin.duplicate()
		ordinary_serin.erase("chest_click_motion_sheet_path")
		_expect(not bool(screen.call("_is_preview_chest_click", ordinary_serin, preview.position + region_rect.get_center())), "a character without a dedicated reaction must keep the ordinary click route")
		screen.free()
	var idle_texture := preview.get("fullframe_sheet_texture") as Texture2D
	_expect(idle_texture != null, "idle should be ready before requesting the chest reaction")
	var started_chest_motion := preview.play_fullframe_one_shot(config)
	_expect(started_chest_motion, "the approved Serin chest sheet should start through the production renderer")
	await _wait_for_one_shot(preview, idle_texture)
	_expect(preview.is_one_shot_playing(), "the production preview should enter Serin's chest-click one-shot state")
	preview.queue_free()
	await process_frame

	var prewarm := CharacterSelectPrewarm.new()
	prewarm.begin("res://scenes/character_select.tscn")
	for page_path in CHEST_PAGE_PATHS:
		_expect(_prewarm_has_job(prewarm, page_path, "Texture2D"), "character-select loading should prewarm every Serin chest page")
	_cancel_prewarm(prewarm)

	for page_path in CHEST_PAGE_PATHS:
		var import_text := FileAccess.get_file_as_string(page_path + ".import")
		_expect(not import_text.is_empty(), "every Serin chest page should have a Godot import record")
		_expect(import_text.contains("compress/mode=2"), "Serin chest pages should use the large-sheet VRAM policy")
		_expect(import_text.contains("\"vram_texture\": true"), "Serin chest pages should materialize as VRAM textures")
		_expect(import_text.contains("compress/high_quality=true"), "Serin chest pages should use high-quality VRAM compression")
		_expect(import_text.contains("mipmaps/generate=false"), "Serin chest pages should keep mipmaps disabled")
	images.clear()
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


func _alpha_iou_region(before: Image, after: Image, region: Rect2i, threshold: int) -> float:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, before.get_size()))
	return _alpha_iou(before.get_region(clipped), after.get_region(clipped), threshold)


func _count_alpha_pixels(image: Image, region: Rect2i, threshold: int) -> int:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var normalized_threshold := float(threshold) / 255.0
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			if image.get_pixel(x, y).a > normalized_threshold:
				count += 1
	return count


func _count_changed_pixels(before: Image, after: Image, region: Rect2i, threshold: int) -> int:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, before.get_size()))
	var changed := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			var delta := maxi(
				absi(int(round(a.r * 255.0)) - int(round(b.r * 255.0))),
				absi(int(round(a.g * 255.0)) - int(round(b.g * 255.0)))
			)
			delta = maxi(delta, absi(int(round(a.b * 255.0)) - int(round(b.b * 255.0))))
			delta = maxi(delta, absi(int(round(a.a * 255.0)) - int(round(b.a * 255.0))))
			if delta >= threshold:
				changed += 1
	return changed


func _count_skin_pixels(image: Image, region: Rect2i) -> int:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var color := image.get_pixel(x, y)
			var red := int(round(color.r * 255.0))
			var green := int(round(color.g * 255.0))
			var blue := int(round(color.b * 255.0))
			var alpha := int(round(color.a * 255.0))
			if alpha > 12 and red >= 105 and red - green >= 12 and green - blue >= 4 and red - blue >= 24:
				count += 1
	return count


func _count_silver_pixels(image: Image, region: Rect2i) -> int:
	return _count_neutral_pixels(image, region, 180, 145, 70)


func _count_bright_neutral_pixels(image: Image, region: Rect2i) -> int:
	return _count_neutral_pixels(image, region, 64, 185, 45)


func _count_neutral_pixels(
	image: Image,
	region: Rect2i,
	minimum_alpha: int,
	minimum_channel: int,
	maximum_spread: int
) -> int:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var color := image.get_pixel(x, y)
			var red := int(round(color.r * 255.0))
			var green := int(round(color.g * 255.0))
			var blue := int(round(color.b * 255.0))
			var alpha := int(round(color.a * 255.0))
			var channel_min := mini(red, mini(green, blue))
			var channel_max := maxi(red, maxi(green, blue))
			if alpha >= minimum_alpha and channel_min >= minimum_channel and channel_max - channel_min <= maximum_spread:
				count += 1
	return count


func _alpha_centroid_x(image: Image, region: Rect2i) -> float:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var weighted_x := 0.0
	var weight := 0.0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var alpha := image.get_pixel(x, y).a
			if alpha <= 0.05:
				continue
			weighted_x += float(x) * alpha
			weight += alpha
	return weighted_x / maxf(weight, 0.001)


func _wait_for_one_shot(preview: Control, idle_texture: Texture2D) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	var retained_idle := true
	while bool(preview.call("is_one_shot_loading")) and Time.get_ticks_msec() < deadline:
		retained_idle = retained_idle and preview.get("fullframe_sheet_texture") == idle_texture
		preview.call("_process", 0.0)
		await process_frame
	_expect(retained_idle, "pending one-shot pages should retain the visible idle texture")
	_expect(not bool(preview.call("is_one_shot_loading")), "one-shot page loading should reach a terminal state")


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
	print("serin_chest_click_runtime_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failure_count += 1
	push_error(message)
