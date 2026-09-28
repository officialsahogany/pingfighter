extends SceneTree

# 벼리 (runtime id "blacksmith") character-select upper body accepted 2026-09-28:
# moe cel idle / click / chest built from the approved v2 still. Each state keeps
# all 97 native frames at 0.021 s in four 5x5 pages that share one fixed crop and
# one trim. Confirm, click and chest stay silent (user 2026-09-28) and the
# select-confirm intro replays the click pages. The idle (v3) keeps the approved
# still's own pixels and takes only the smoothed video motion; click and chest are
# still the AutoSprite video frames (v2).

const CharacterLivePreview := preload("res://scripts/ui/character_live_preview.gd")
const CharacterSelectAudioController := preload("res://scripts/audio/character_select_audio_controller.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const CharacterSelectMotionConfigBuilder := preload("res://scripts/ui/character_select_motion_config_builder.gd")
const CharacterSelectPrewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const CharacterSelectScreen := preload("res://scripts/ui/character_select_screen.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const LIVE2D_ROOT := "res://assets/ui/character_live2d/"
const STILL_PATH := LIVE2D_ROOT + "byeori_moe_upperbody_idle_stillmotion97_v3_still.png"
const STILL_SHA256 := "14722b0acf05e17af43036481442e091ac7cdde7117000a8e2785ba83e83b004"
const PAGE_PREFIX := {
	"idle": "byeori_moe_upperbody_idle_stillmotion97_v3",
	"click": "byeori_moe_upperbody_click_max97_v2",
	"chest": "byeori_moe_upperbody_chest_max97_v2",
}
const STATES := ["idle", "click", "chest"]
const PAGE_SHA256 := {
	"idle": [
		"703f68f0433e1c1f3d497b7f08d889079608e7aad61e920dd80d2163df6d8eca",
		"19040db7e4f38d3b6c547bd58fddeabd8bbdbda350999dcec974f9dd2ea81d24",
		"af144895774054d25b487326e7124172e3f48e17bad62e9f97579377397347cd",
		"a784666f59a37cbf090bc193cb1dcab776bd94d26750422a08feb530e1acb0bf",
	],
	"click": [
		"73b660e50b52c1f8c0ca921a889b171075e9ca18a2808ec93e7ba6df313b99eb",
		"9be7dfcaf0275b704de48b06d40cff9e0d2e181c61fb439d77b1b4c9efe949ef",
		"94db18d574c91285483111c4ba43952d20f127aad47e12da664f43838575b207",
		"84900fa6b411fc7d9413e9083490e777da29992d032eb2e9fc5a45aec7c95b31",
	],
	"chest": [
		"25a0ae6a01ca441829ec3f29925d277dabc5260cc65b922a7e5e7bbc247ac1a8",
		"f3d0c8a6e6d2cf7ebc2644d4538244e942bd206c7ac1d9c561af584d88991785",
		"9ce193298c7b0749044eaa731ee1c6d41ea9a1cfa9603daeb4d0c02f277d44f6",
		"07930ce86581a59c9eb5f8d985013d4d7e05f788d22eabfda5593b9d8f881f88",
	],
}
const ROLLBACK_IDLE_PATH := LIVE2D_ROOT + "baltor_kohaku_hwangyeok_compact4p5head_idle_loop49_autosprite_v2_realesrgan_animev3_hq1024_safe.png"
const RETIRED_CLICK_PATH := LIVE2D_ROOT + "baltor_kohaku_hwangyeok_compact4p5head_click_confused_hammer_wobble49_autosprite_v2_realesrgan_animev3_hq1024_safe.png"
# Reverse-leg fixture only: the old Kohaku line a click falls back to without the disable flag.
const RETIRED_VOICE_PATH := "res://assets/sounds/voice/kohaku_select_confirm_naneun_domangchilggeoya_v4.mp3"
const TRIM := Rect2(27.0, 36.0, 773.0, 987.0)
const CHEST_HIT_RECT := Rect2(0.3182, 0.4557, 0.2792, 0.1701)
const FACE_PROBE_RECT := Rect2(0.4622, 0.2995, 0.0621, 0.0486)
const FRAME_COUNT := 97
const PAGE_COUNTS := [25, 25, 25, 22]
const PAGE_CAPACITY := 25
const CELL_SIZE := Vector2i(832, 1024)
const PAGE_SIZE := Vector2i(4160, 5120)
const CUTLINE_ROW := 1022
const PEAK_FRAME := 48
const KEPT_FRAMES := [0, PEAK_FRAME, FRAME_COUNT - 1]
# Exposed cream kimono between collar and sash, and the band the raised hammer head enters.
const BUST_RECT := Rect2i(280, 450, 200, 190)
const HAMMER_TOP_BAND_RECT := Rect2i(27, 36, 330, 110)
const SEAM_SIZE := Vector2i(208, 256)
# Deliberate RED: point either at "idle" to prove the cover and raise checks bite.
const QUALITY_CLICK_STATE := "click"
const QUALITY_CHEST_STATE := "chest"

var _failure_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var byeori := _find_character("blacksmith")
	_expect(not byeori.is_empty(), "벼리 (blacksmith) character-select data should exist")
	if byeori.is_empty():
		_finish()
		return
	_check_catalog(byeori)
	_check_voices_silent(byeori)
	_check_page_bytes()
	_check_page_pixels()
	await _check_runtime(byeori)
	_check_prewarm_and_imports()
	ProjectResourceLoader.clear_caches()
	await process_frame
	await process_frame
	call_deferred("_finish")


func _check_catalog(byeori: Dictionary) -> void:
	_expect(str(byeori.get("live2d_preview_still_path", "")) == STILL_PATH, "벼리 still should be frame 0 of the accepted idle")
	_expect(str(byeori.get("live2d_fullframe_sheet_path", "")) == _page_path("idle", 0), "벼리 one-sheet fallback should be idle page00")
	_expect(int(byeori.get("live2d_fullframe_cols", 0)) == 5 and int(byeori.get("live2d_fullframe_rows", 0)) == 5, "벼리 idle pages should be 5x5")
	_expect(int(byeori.get("live2d_fullframe_count", 0)) == FRAME_COUNT, "벼리 idle should expose all 97 native frames")
	_expect(is_equal_approx(float(byeori.get("live2d_fullframe_interval", 0.0)), 0.021), "벼리 idle should use the 0.021 s cadence")
	_expect(byeori.get("live2d_trim_rect", Rect2()) == TRIM, "벼리 idle should use the shared set trim")
	var candidates: Array = byeori.get("live2d_fullframe_sheet_candidates", [])
	_expect(candidates.size() >= 2, "벼리 should list the accepted idle pages first and keep a rollback candidate")
	if candidates.size() >= 2:
		var first: Dictionary = candidates[0]
		_expect(str(first.get("path", "")) == _page_path("idle", 0), "벼리 idle candidate 0 should be the accepted pages")
		_expect_pages(first.get("pages", []), "idle", "idle candidate")
		_expect(int(first.get("count", 0)) == FRAME_COUNT and is_equal_approx(float(first.get("interval", 0.0)), 0.021), "벼리 idle candidate should keep 97 frames at 0.021 s")
		_expect(first.get("trim_rect", Rect2()) == TRIM, "벼리 idle candidate should use the shared trim")
		var rollback: Dictionary = candidates[1]
		_expect(str(rollback.get("path", "")) == ROLLBACK_IDLE_PATH and FileAccess.file_exists(ROLLBACK_IDLE_PATH), "벼리 should keep the compact 4.5-head idle as an immediate rollback")
	_expect(byeori.get("chest_click_hit_rect", Rect2()) == CHEST_HIT_RECT, "벼리 chest hit rect should cover the bust between collar and sash")
	_expect(not bool(byeori.get("click_motion_disabled", true)), "벼리 normal click should be enabled")
	_expect(not bool(byeori.get("chest_click_motion_disabled", true)), "벼리 chest click should be enabled")
	var click := CharacterSelectMotionConfigBuilder.build_preview_click_motion_config(byeori)
	_expect_one_shot(click, "click", 2.10, "click")
	_expect(str(click.get("return_sheet_path", "x")) == "", "벼리 click should return straight to the idle pages")
	_expect_one_shot(CharacterSelectMotionConfigBuilder.build_preview_chest_click_motion_config(byeori), "chest", 2.04, "chest")
	var confirm := CharacterSelectMotionConfigBuilder.build_confirm_intro_config(byeori)
	_expect(str(confirm.get("path", "")) == _page_path("click", 0), "벼리 select-confirm should replay the accepted click")
	_expect_pages(confirm.get("pages", []), "click", "confirm intro")
	_expect(int(confirm.get("count", 0)) == FRAME_COUNT and is_equal_approx(float(confirm.get("interval", 0.0)), 0.021), "벼리 confirm intro should keep 97 frames at 0.021 s")
	_expect(float(confirm.get("min_duration", 0.0)) >= 2.04, "벼리 confirm intro should hold the full click")
	_expect(confirm.get("trim_rect", Rect2()) == TRIM, "벼리 confirm intro should share the idle trim")


func _expect_one_shot(config: Dictionary, state: String, min_duration: float, label: String) -> void:
	_expect(not config.is_empty(), "벼리 %s config should build" % label)
	_expect(str(config.get("path", "")) == _page_path(state, 0), "벼리 %s should start from its accepted page00" % label)
	_expect_pages(config.get("pages", []), state, label)
	_expect(int(config.get("cols", 0)) == 5 and int(config.get("rows", 0)) == 5, "벼리 %s pages should be 5x5" % label)
	_expect(int(config.get("count", 0)) == FRAME_COUNT, "벼리 %s should expose all 97 native frames" % label)
	_expect(is_equal_approx(float(config.get("interval", 0.0)), 0.021), "벼리 %s should use the 0.021 s cadence" % label)
	_expect(is_equal_approx(float(config.get("min_duration", 0.0)), min_duration), "벼리 %s should hold its full round trip" % label)
	_expect(config.get("trim_rect", Rect2()) == TRIM, "벼리 %s should share the idle trim so scale never pops" % label)
	_expect(bool(config.get("trim_transparent_source", false)), "벼리 %s should trim its transparent source" % label)
	_expect(bool(config.get("align_bottom_to_cutline", false)), "벼리 %s should stay on the lower cutline" % label)
	_expect(not bool(config.get("float_motion_enabled", true)), "벼리 %s should not add float motion over the baked acting" % label)
	_expect(is_equal_approx(float(config.get("stage_scale", 0.0)), 1.0), "벼리 %s should keep the idle apparent scale" % label)
	_expect(
		is_zero_approx(float(config.get("stage_x_offset_ratio", 1.0))) and is_zero_approx(float(config.get("stage_y_offset_ratio", 1.0))),
		"벼리 %s should keep the idle registration" % label
	)
	_expect(is_equal_approx(float(config.get("transition_duration", 0.0)), 0.10), "벼리 %s should keep the 0.10 s entry blend" % label)
	_expect(is_equal_approx(float(config.get("return_transition_duration", 0.0)), 0.12), "벼리 %s should keep the 0.12 s return blend" % label)
	_expect(str(config.get("restore_elapsed_mode", "")) == "restart", "벼리 %s should return to idle frame 0" % label)
	_expect(bool(config.get("restore_after_finish", false)), "벼리 %s should hand back to idle" % label)


func _expect_pages(pages_value: Variant, state: String, label: String) -> void:
	var ok: bool = pages_value is Array and (pages_value as Array).size() == PAGE_COUNTS.size()
	if ok:
		var pages: Array = pages_value
		for index in range(pages.size()):
			if not (pages[index] is Dictionary):
				ok = false
				break
			var page: Dictionary = pages[index]
			ok = ok and str(page.get("path", "")) == _page_path(state, index)
			ok = ok and int(page.get("cols", 0)) == 5 and int(page.get("rows", 0)) == 5
			ok = ok and int(page.get("count", 0)) == int(PAGE_COUNTS[index])
	_expect(ok, "벼리 %s should list the four %s pages (25+25+25+22) in order" % [label, state])


func _check_voices_silent(byeori: Dictionary) -> void:
	_expect(str(byeori.get("confirm_intro_voice_path", "x")) == "", "벼리 confirm should stay silent (user 2026-09-28)")
	_expect(bool(byeori.get("click_motion_voice_disabled", false)), "벼리 click should stay silent (user 2026-09-28)")
	_expect(str(byeori.get("chest_click_motion_voice_path", "x")) == "", "벼리 chest click should stay silent (user 2026-09-28)")
	var click_player := AudioStreamPlayer.new()
	var confirm_player := AudioStreamPlayer.new()
	root.add_child(click_player)
	root.add_child(confirm_player)
	var audio := CharacterSelectAudioController.new()
	audio.click_voice_player = click_player
	audio.confirm_voice_player = confirm_player
	audio.prepare_click_voice(byeori)
	_expect(not audio.click_voice_pending and click_player.stream == null, "the production audio controller should keep 벼리's click silent")
	audio.prepare_confirm_voice(byeori)
	_expect(not audio.confirm_voice_pending and confirm_player.stream == null, "the production audio controller should keep 벼리's confirm silent")
	var screen := CharacterSelectScreen.new()
	var screen_audio := screen.get("_audio_controller") as CharacterSelectAudioController
	_expect(screen_audio != null, "the character-select screen should own an audio controller")
	if screen_audio != null:
		screen_audio.click_voice_player = click_player
		screen.call("_prepare_chest_click_motion_voice", byeori)
		_expect(not screen_audio.click_voice_pending and click_player.stream == null, "the production chest route should keep 벼리's chest click silent")

	# Reverse legs: the same routes do voice a character that carries these paths.
	var voiced := byeori.duplicate()
	voiced.erase("click_motion_voice_disabled")
	voiced["confirm_intro_voice_path"] = RETIRED_VOICE_PATH
	voiced["confirm_intro_voice_delay"] = 0.5
	voiced["chest_click_motion_voice_path"] = RETIRED_VOICE_PATH
	voiced["chest_click_motion_voice_delay"] = 0.5
	audio.prepare_click_voice(voiced)
	_expect(audio.click_voice_pending and click_player.stream != null, "reverse leg: without the disable flag the click would fall back to the confirm line")
	audio.stop_click_voice()
	audio.prepare_confirm_voice(voiced)
	_expect(audio.confirm_voice_pending and confirm_player.stream != null, "reverse leg: a confirm voice path would be voiced")
	audio.stop_confirm_voice()
	if screen_audio != null:
		screen.call("_prepare_chest_click_motion_voice", voiced)
		_expect(screen_audio.click_voice_pending and click_player.stream != null, "reverse leg: a chest voice path would be voiced")
		screen_audio.stop_click_voice()
		screen_audio.click_voice_player = null
	screen.free()
	audio.click_voice_player = null
	audio.confirm_voice_player = null
	click_player.stream = null
	confirm_player.stream = null
	click_player.queue_free()
	confirm_player.queue_free()


func _check_page_bytes() -> void:
	_expect(FileAccess.get_sha256(STILL_PATH) == STILL_SHA256, "벼리 still should keep the reviewed bytes")
	_expect(_png_size(STILL_PATH) == CELL_SIZE, "벼리 still should be one 832x1024 cell")
	for state in STATES:
		var hashes: Array = PAGE_SHA256[state]
		for index in range(PAGE_COUNTS.size()):
			var path := _page_path(state, index)
			_expect(FileAccess.get_sha256(path) == str(hashes[index]), "벼리 %s page %d should keep the reviewed bytes" % [state, index])
			_expect(_png_size(path) == PAGE_SIZE, "벼리 %s page %d should be 4160x5120 (5x5 cells of 832x1024)" % [state, index])


func _check_page_pixels() -> void:
	var cells := {}
	for state in STATES:
		cells[state] = _scan_state(state)
	var idle: Dictionary = cells["idle"]
	var click: Dictionary = cells[QUALITY_CLICK_STATE]
	var chest: Dictionary = cells[QUALITY_CHEST_STATE]
	if idle.size() != KEPT_FRAMES.size() or click.size() != KEPT_FRAMES.size() or chest.size() != KEPT_FRAMES.size():
		return
	var last := FRAME_COUNT - 1
	var still := Image.load_from_file(ProjectSettings.globalize_path(STILL_PATH))
	var idle_first: Image = idle[0]
	_expect(
		still != null and still.get_format() == idle_first.get_format() and still.get_data() == idle_first.get_data(),
		"벼리 still should be byte-identical to idle frame 0 so the first paint never pops"
	)
	var idle_bust := _count_cream(idle[0], BUST_RECT)
	var idle_peak_bust := _count_cream(idle[PEAK_FRAME], BUST_RECT)
	var chest_peak_bust := _count_cream(chest[PEAK_FRAME], BUST_RECT)
	var chest_last_bust := _count_cream(chest[last], BUST_RECT)
	var idle_band := _count_alpha(idle[0], HAMMER_TOP_BAND_RECT, 16)
	var idle_peak_band := _count_alpha(idle[PEAK_FRAME], HAMMER_TOP_BAND_RECT, 16)
	var click_peak_band := _count_alpha(click[PEAK_FRAME], HAMMER_TOP_BAND_RECT, 16)
	var click_last_band := _count_alpha(click[last], HAMMER_TOP_BAND_RECT, 16)
	var loop_seam := _seam(idle[last], idle[0])
	var click_entry := _seam(idle[0], click[0])
	var click_return := _seam(click[last], idle[0])
	var chest_entry := _seam(idle[0], chest[0])
	var chest_return := _seam(chest[last], idle[0])
	print("byeori moe upper body metrics: bust idle=%d idle_peak=%d chest_peak=%d chest_last=%d | hammer_band idle=%d idle_peak=%d click_peak=%d click_last=%d | seam mad/iou loop=%.3f/%.4f click_in=%.3f/%.4f click_out=%.3f/%.4f chest_in=%.3f/%.4f chest_out=%.3f/%.4f" % [
		idle_bust, idle_peak_bust, chest_peak_bust, chest_last_bust,
		idle_band, idle_peak_band, click_peak_band, click_last_band,
		loop_seam.x, loop_seam.y, click_entry.x, click_entry.y, click_return.x, click_return.y,
		chest_entry.x, chest_entry.y, chest_return.x, chest_return.y,
	])
	_expect(idle_bust >= 8000, "the bust probe should land on 벼리's exposed kimono in idle")
	_expect(idle_peak_bust >= int(idle_bust * 0.85), "control: the idle loop should never hide the bust")
	_expect(chest_peak_bust <= int(idle_bust * 0.15), "벼리 chest peak should raise the shield over the bust")
	_expect(chest_last_bust >= int(idle_bust * 0.85), "벼리 chest reaction should lower the shield again before handing back")
	_expect(idle_peak_band <= idle_band * 2, "control: the idle loop should keep the hammer head low")
	_expect(click_peak_band >= idle_band * 5, "벼리 click peak should raise the hammer overhead")
	_expect(click_last_band * 2 <= idle_band * 3, "벼리 click should lower the hammer again before handing back")
	# The still-based idle loop is much smoother than the video reactions, so the joins are
	# judged by silhouette overlap plus an absolute rendering-difference bound (measured
	# 2026-09-28) instead of a ratio to the idle loop seam.
	_expect(loop_seam.x <= 1.0 and loop_seam.y >= 0.99, "벼리 idle should loop without a visible seam")
	for seam in [click_entry, click_return, chest_entry, chest_return]:
		_expect(seam.x <= 4.0, "벼리 idle and reaction joins should stay within the measured rendering difference")
		_expect(seam.y >= 0.985, "벼리 idle and reaction seams should keep the silhouette")


func _scan_state(state: String) -> Dictionary:
	var trim := Rect2i(TRIM)
	var kept := {}
	var outside_trim := 0
	var off_cutline := 0
	var dirty_unused := 0
	for page_index in range(PAGE_COUNTS.size()):
		var page := Image.load_from_file(ProjectSettings.globalize_path(_page_path(state, page_index)))
		if page == null or page.get_size() != PAGE_SIZE:
			_expect(false, "벼리 %s page %d should decode at 4160x5120" % [state, page_index])
			continue
		for local_index in range(PAGE_CAPACITY):
			@warning_ignore("integer_division")
			var row := local_index / 5
			var cell := page.get_region(Rect2i((local_index % 5) * CELL_SIZE.x, row * CELL_SIZE.y, CELL_SIZE.x, CELL_SIZE.y))
			var used := cell.get_used_rect()
			if local_index >= int(PAGE_COUNTS[page_index]):
				if used.has_area():
					dirty_unused += 1
				continue
			if not trim.encloses(used):
				outside_trim += 1
			if used.end.y != CUTLINE_ROW + 1:
				off_cutline += 1
			var frame_index := page_index * PAGE_CAPACITY + local_index
			if KEPT_FRAMES.has(frame_index):
				kept[frame_index] = cell
	_expect(outside_trim == 0, "every 벼리 %s frame should stay inside the shared trim (%d frames outside)" % [state, outside_trim])
	_expect(off_cutline == 0, "every 벼리 %s frame should end on cutline row %d (%d frames off)" % [state, CUTLINE_ROW, off_cutline])
	_expect(dirty_unused == 0, "the unused cells after 벼리 %s frame 96 should stay empty" % state)
	_expect(kept.size() == KEPT_FRAMES.size(), "벼리 %s should decode its first, peak and last frames" % state)
	return kept


func _check_runtime(byeori: Dictionary) -> void:
	var preview := CharacterLivePreview.new()
	preview.preview_vfx_enabled = false
	preview.size = Vector2(640.0, 800.0)
	preview.set_process(false)
	root.add_child(preview)
	preview.set_character(byeori, null)
	await _wait_for_fullframe_sheet(preview)
	var idle_texture := preview.get("fullframe_sheet_texture") as Texture2D
	_expect(idle_texture != null, "벼리 idle should become ready in the production preview")
	_expect((preview.get("fullframe_page_textures") as Array).size() == PAGE_COUNTS.size(), "벼리 idle should keep all four pages resident")
	_expect(int(preview.get("fullframe_count")) == FRAME_COUNT and int(preview.get("fullframe_cols")) == 5, "벼리 idle should play 97 frames from 5x5 pages")
	var chest_region: Rect2 = preview.get_live2d_region_rect(CHEST_HIT_RECT)
	var face_region: Rect2 = preview.get_live2d_region_rect(FACE_PROBE_RECT)
	_expect(chest_region.has_area() and face_region.has_area(), "the production preview should resolve 벼리's chest and face regions")
	if chest_region.has_area() and face_region.has_area():
		_expect(not chest_region.intersects(face_region), "벼리 chest hit region should stay clear of the face")
		var screen := CharacterSelectScreen.new()
		screen.set("preview", preview)
		_expect(bool(screen.call("_is_preview_chest_click", byeori, preview.position + chest_region.get_center())), "a click on 벼리's bust should route to the chest reaction")
		_expect(not bool(screen.call("_is_preview_chest_click", byeori, preview.position + face_region.get_center())), "a click on 벼리's face should keep the normal click")
		var ordinary := byeori.duplicate()
		ordinary.erase("chest_click_motion_sheet_path")
		_expect(not bool(screen.call("_is_preview_chest_click", ordinary, preview.position + chest_region.get_center())), "reverse leg: without the chest sheet the bust keeps the normal click")
		screen.free()
	if idle_texture != null:
		var chest_config := CharacterSelectMotionConfigBuilder.build_preview_chest_click_motion_config(byeori)
		_expect(preview.play_fullframe_one_shot(chest_config), "벼리 chest reaction should start through the production renderer")
		await _wait_for_one_shot(preview, idle_texture)
		_expect(preview.is_one_shot_playing(), "the production preview should enter 벼리's chest one-shot")
		_expect((preview.get("fullframe_page_textures") as Array).size() == PAGE_COUNTS.size(), "벼리 chest one-shot should keep all four pages resident")
		_expect(int(preview.get("fullframe_count")) == FRAME_COUNT, "벼리 chest one-shot should play all 97 frames")
	preview.queue_free()
	await process_frame

	var click_preview := CharacterLivePreview.new()
	click_preview.preview_vfx_enabled = false
	click_preview.size = Vector2(640.0, 800.0)
	click_preview.set_process(false)
	root.add_child(click_preview)
	click_preview.set_character(byeori, null)
	await _wait_for_fullframe_sheet(click_preview)
	var click_idle_texture := click_preview.get("fullframe_sheet_texture") as Texture2D
	if click_idle_texture != null:
		var click_config := CharacterSelectMotionConfigBuilder.build_preview_click_motion_config(byeori)
		_expect(click_preview.play_fullframe_one_shot(click_config), "벼리 click reaction should start through the production renderer")
		await _wait_for_one_shot(click_preview, click_idle_texture)
		_expect(click_preview.is_one_shot_playing(), "the production preview should enter 벼리's click one-shot")
		_expect((click_preview.get("fullframe_page_textures") as Array).size() == PAGE_COUNTS.size(), "벼리 click one-shot should keep all four pages resident")
		_expect(int(click_preview.get("fullframe_count")) == FRAME_COUNT, "벼리 click one-shot should play all 97 frames")
	click_preview.queue_free()
	await process_frame


func _check_prewarm_and_imports() -> void:
	var paths: Array[String] = [STILL_PATH]
	for state in STATES:
		for index in range(PAGE_COUNTS.size()):
			paths.append(_page_path(state, index))
	var prewarm := CharacterSelectPrewarm.new()
	prewarm.begin("res://scenes/character_select.tscn")
	for path in paths:
		_expect(_prewarm_has_job(prewarm, path, "Texture2D"), "character-select loading should prewarm %s" % path.get_file())
	_expect(not _prewarm_has_job(prewarm, ROLLBACK_IDLE_PATH, "Texture2D"), "the rollback idle sheet should stay cold while the accepted pages resolve")
	_expect(not _prewarm_has_job(prewarm, RETIRED_CLICK_PATH, "Texture2D"), "the retired confused hammer-wobble sheet should no longer be prewarmed")
	_expect(not _prewarm_has_job(prewarm, RETIRED_VOICE_PATH, "AudioStream"), "the retired Kohaku confirm line should no longer be prewarmed")
	_cancel_prewarm(prewarm)
	var retained: Dictionary = CharacterSelectPrewarm.new().collect_retained_cache_paths()
	var retained_textures: Array = retained.get("textures", [])
	for path in paths:
		_expect(retained_textures.has(path), "character-select teardown should retain %s" % path.get_file())
	for path in paths:
		var import_text := FileAccess.get_file_as_string(path + ".import")
		_expect(not import_text.is_empty(), "%s should have a Godot import record" % path.get_file())
		_expect(import_text.contains("compress/mode=2"), "%s should use the large-sheet VRAM policy" % path.get_file())
		_expect(import_text.contains("compress/high_quality=true"), "%s should use high-quality VRAM compression" % path.get_file())
		_expect(import_text.contains("\"vram_texture\": true"), "%s should materialize as a VRAM texture" % path.get_file())
		_expect(import_text.contains("path.bptc=") and import_text.contains("path.astc="), "%s should import desktop BPTC and mobile ASTC" % path.get_file())
		_expect(import_text.contains("mipmaps/generate=false"), "%s should keep mipmaps disabled" % path.get_file())


func _page_path(state: String, index: int) -> String:
	return LIVE2D_ROOT + "%s_page%02d.png" % [str(PAGE_PREFIX[state]), index]


func _png_size(path: String) -> Vector2i:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return Vector2i.ZERO
	var header := file.get_buffer(24)
	file.close()
	if header.size() < 24 or header[12] != 73 or header[13] != 72 or header[14] != 68 or header[15] != 82:
		return Vector2i.ZERO
	return Vector2i(_read_u32_be(header, 16), _read_u32_be(header, 20))


func _read_u32_be(bytes: PackedByteArray, offset: int) -> int:
	return (int(bytes[offset]) << 24) | (int(bytes[offset + 1]) << 16) | (int(bytes[offset + 2]) << 8) | int(bytes[offset + 3])


func _count_cream(image: Image, region: Rect2i) -> int:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var color := image.get_pixel(x, y)
			var red := int(round(color.r * 255.0))
			var green := int(round(color.g * 255.0))
			var blue := int(round(color.b * 255.0))
			var channel_min := mini(red, mini(green, blue))
			var channel_max := maxi(red, maxi(green, blue))
			if int(round(color.a * 255.0)) >= 200 and channel_min >= 170 and channel_max - channel_min <= 45:
				count += 1
	return count


func _count_alpha(image: Image, region: Rect2i, threshold: int) -> int:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			if int(round(image.get_pixel(x, y).a * 255.0)) > threshold:
				count += 1
	return count


# Returns (mean absolute premultiplied RGBA delta in 0-255 units, alpha IoU at 16/255) on a
# quarter-size copy. Premultiplied, so colour hidden under transparent pixels never counts.
func _seam(before: Image, after: Image) -> Vector2:
	var a := before.duplicate() as Image
	var b := after.duplicate() as Image
	a.resize(SEAM_SIZE.x, SEAM_SIZE.y, Image.INTERPOLATE_LANCZOS)
	b.resize(SEAM_SIZE.x, SEAM_SIZE.y, Image.INTERPOLATE_LANCZOS)
	var total := 0.0
	var intersection := 0
	var union := 0
	var alpha_threshold := 16.0 / 255.0
	for y in range(SEAM_SIZE.y):
		for x in range(SEAM_SIZE.x):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += absf(ca.r * ca.a - cb.r * cb.a) + absf(ca.g * ca.a - cb.g * cb.a) + absf(ca.b * ca.a - cb.b * cb.a) + absf(ca.a - cb.a)
			var used_a := ca.a > alpha_threshold
			var used_b := cb.a > alpha_threshold
			if used_a and used_b:
				intersection += 1
			if used_a or used_b:
				union += 1
	return Vector2(total * 255.0 / float(SEAM_SIZE.x * SEAM_SIZE.y * 4), float(intersection) / float(maxi(union, 1)))


func _wait_for_one_shot(preview: Control, idle_texture: Texture2D) -> void:
	var deadline := Time.get_ticks_msec() + 10000
	var retained_idle := true
	while bool(preview.call("is_one_shot_loading")) and Time.get_ticks_msec() < deadline:
		retained_idle = retained_idle and preview.get("fullframe_sheet_texture") == idle_texture
		preview.call("_process", 0.0)
		await process_frame
	_expect(retained_idle, "pending one-shot pages should retain the visible idle texture")
	_expect(not bool(preview.call("is_one_shot_loading")), "one-shot page loading should reach a terminal state")


func _wait_for_fullframe_sheet(preview: Control, max_frames: int = 240) -> void:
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
	print("byeori_moe_upperbody_live2d_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failure_count += 1
	push_error(message)
