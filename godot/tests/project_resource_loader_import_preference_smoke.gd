extends SceneTree

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const IMPORTED_TEXTURE_PATH := "res://assets/sprites/hud/stage2_game_frame_rock_leaf_imagegen_v3.png"
const IMPORTED_AUDIO_PATH := "res://assets/bgm/stage1_shamanic_bell_rite_bgm.wav"
const CROSS_PATH_WAITER_TEXTURE_PATH := "res://assets/sprites/items/banana.png"
const FOREIGN_IN_FLIGHT_TEXTURE_PATH := "res://assets/sprites/lingpet/onimaru_click_live2d_pingpong_98f.png"

var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# This intentionally pins source-first loading; stale imported cache files
	# have broken regenerated assets before.
	ProjectResourceLoader.clear_caches()

	var texture: Texture2D = ProjectResourceLoader.load_texture(IMPORTED_TEXTURE_PATH)
	_expect(texture != null, "imported texture should load")
	_expect(texture is ImageTexture, "source texture should prefer raw ImageTexture decode before imported fallback")
	_expect(texture.resource_path == IMPORTED_TEXTURE_PATH, "imported texture should preserve the source resource path")
	_expect(ProjectResourceLoader.texture_resource_exists(IMPORTED_TEXTURE_PATH), "texture resource existence helper should accept import-visible PNG assets")
	_expect(ProjectResourceLoader.can_thread_load_texture(IMPORTED_TEXTURE_PATH), "threaded texture gate should accept import-visible PNG assets")

	var audio: AudioStream = ProjectResourceLoader.load_audio_stream(IMPORTED_AUDIO_PATH)
	_expect(audio != null, "imported audio should load")
	_expect(ProjectResourceLoader.audio_resource_exists(IMPORTED_AUDIO_PATH), "audio resource existence helper should accept import-visible audio assets")
	_verify_asset_png_import_sidecars()

	var source := FileAccess.get_file_as_string("res://scripts/resources/project_resource_loader.gd")
	var texture_body := _function_body(source, "static func load_texture(")
	var threaded_prewarm_body := _function_body(source, "static func prewarm_texture_threaded_step(")
	var audio_body := _function_body(source, "static func load_audio_stream(")
	var threaded_audio_prewarm_body := _function_body(source, "static func prewarm_audio_stream_threaded_step(")
	_expect(
		texture_body.find("Image.load_from_file") < texture_body.find("_can_load_imported_resource"),
		"texture loader should prefer raw PNG decoding before imported fallback"
	)
	_expect(
		texture_body.find("ResourceLoader.exists(path, \"Texture2D\")") > texture_body.find("_can_load_imported_resource"),
		"texture loader should accept ResourceLoader-visible textures in exported builds even when raw .import files are not visible"
	)
	_expect(
		source.find("THREADED_TEXTURE_PREWARM_MAX_MSEC") >= 0
			and source.find("THREADED_TEXTURE_PREWARM_MAX_POLLS") >= 0,
		"threaded texture prewarm should have a bounded fallback guard"
	)
	_expect(
		threaded_prewarm_body.find("_is_threaded_texture_prewarm_stale") >= 0
			and threaded_prewarm_body.find("_load_threaded_texture_fallback(path, missing_warning, failed_warning, prefer_imported_fallback)") >= 0,
		"threaded texture prewarm should fall back to source loading instead of stalling indefinitely"
	)
	_verify_threaded_prewarm_short_guard(threaded_prewarm_body)
	_verify_cross_path_texture_prewarm_timeout_does_not_drain_foreign_slot()
	_expect(
		audio_body.find("load_from_file") < audio_body.find("_can_load_imported_resource"),
		"audio loader should prefer raw audio decoding before imported fallback"
	)
	_expect(
		audio_body.find("load_from_file") < audio_body.find("_get_resource_loader_audio_stream"),
		"audio loader should prefer raw audio decoding before cached ResourceLoader audio"
	)
	_expect(
		threaded_audio_prewarm_body.find("ResourceLoader.load_threaded_request(path, \"AudioStream\", true)") >= 0
			and threaded_audio_prewarm_body.find("store_audio_stream(path, stream)") >= 0,
		"threaded audio prewarm helper should load imported AudioStreams off the main thread and cache them for normal playback"
	)

	await _verify_owned_poll_validates_once()
	if _failed:
		# quit() is deferred, so a failing _expect() that only called quit(1) would be
		# overwritten by a later quit(0) and exit clean. Gate the success exit on the
		# failure flag so a real regression actually fails the run.
		quit(1)
		return
	print("project_resource_loader_import_preference_smoke: ok")
	quit(0)


func _verify_owned_poll_validates_once() -> void:
	var previous_diagnostic := ProjectResourceLoader._f_texture_step_diagnostic
	var previous_reverse := ProjectResourceLoader._f_owned_texture_validation_reverse
	var source := FileAccess.get_file_as_string("res://tests/fixtures/stutter_e_rev1_batch_texture_a.tres")
	var receipts: Array[Dictionary] = []
	ProjectResourceLoader._f_texture_step_diagnostic = true
	for reverse in [false, true]:
		ProjectResourceLoader.clear_caches()
		# An externally forced old route must fail the positive invariant, while
		# the second receipt still documents the original result for equivalence.
		ProjectResourceLoader._f_owned_texture_validation_reverse = reverse or previous_reverse
		var path := "user://f_owned_poll_%d_%s.tres" % [OS.get_process_id(), str(reverse)]
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(source)
		file.close()
		var admitted: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(path, "", "", 3000, 600, false, true, false, false)
		_expect(not bool(admitted.get("done", true)), "fresh texture must enter the real threaded request owner")
		_expect(ProjectResourceLoader.get_threaded_texture_prewarm_path_for_tests() == path, "request must retain its path ownership")
		var deadline := Time.get_ticks_msec() + 5000
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and Time.get_ticks_msec() < deadline:
			await process_frame
		var ready: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(path, "", "", 3000, 600, false, true, false, false)
		_expect(not bool(ready.get("done", true)) and ready.get("phase", "") == "ready_barrier", "request-only waiter must not consume the terminal result")
		_expect(ProjectResourceLoader.get_threaded_texture_prewarm_path_for_tests() == path, "ready barrier must retain the owner until collection")
		var collected: Dictionary = {}
		while Time.get_ticks_msec() < deadline:
			collected = ProjectResourceLoader.prewarm_texture_threaded_step(path, "", "", 3000, 600, false, true, false, true)
			if bool(collected.get("done", false)):
				break
			await process_frame
		var texture := collected.get("texture") as Texture2D
		_expect(texture != null, "actual terminal harvest must retain a texture")
		_expect(texture == ProjectResourceLoader.get_cached_texture(path), "terminal owner must store the exact harvested resource")
		_expect(ProjectResourceLoader.get_threaded_texture_prewarm_path_for_tests().is_empty(), "terminal collection must close its owner")
		var checks := int(ProjectResourceLoader._f_texture_step_diagnostic_counts.get(path + ":availability", 0))
		_expect(checks >= 2 if reverse else checks == 1, "owned polls must validate once; reverse must execute the repeated availability path")
		var gradient_texture := texture as GradientTexture1D
		_expect(gradient_texture != null, "threaded fixture must retain the concrete gradient texture")
		receipts.append({"width": gradient_texture.width if gradient_texture != null else 0,
			"colors": gradient_texture.gradient.colors if gradient_texture != null else PackedColorArray(),
			"offsets": gradient_texture.gradient.offsets if gradient_texture != null else PackedFloat32Array()})
		print("F_OWNED_POLL reverse=%s availability_checks=%d collected=%s" % [reverse, checks, texture != null])
		DirAccess.remove_absolute(path)
	_expect(receipts[0] == receipts[1], "single admission validation must preserve exact terminal texture content")
	ProjectResourceLoader.clear_caches()
	ProjectResourceLoader._f_texture_step_diagnostic = previous_diagnostic
	ProjectResourceLoader._f_owned_texture_validation_reverse = previous_reverse


func _verify_threaded_prewarm_short_guard(threaded_prewarm_body: String) -> void:
	_expect(
		threaded_prewarm_body.find("max_msec: int = THREADED_TEXTURE_PREWARM_MAX_MSEC") >= 0
			and threaded_prewarm_body.find("max_polls: int = THREADED_TEXTURE_PREWARM_MAX_POLLS") >= 0,
		"threaded texture prewarm should let callers set a shorter hard fallback guard"
	)
	_expect(
		threaded_prewarm_body.find("prefer_imported_fallback: bool = false") >= 0,
		"threaded texture prewarm should let result sheets opt into imported-texture fallback"
	)
	_expect(
		threaded_prewarm_body.find("emit_timeout_warning: bool = false") >= 0
			and threaded_prewarm_body.find("if emit_timeout_warning:") >= 0,
		"threaded texture prewarm should default loading-screen callers to a silent short fallback and gate the stuck-load warning behind the opt-in flag"
	)
	_expect(
		threaded_prewarm_body.find("_is_threaded_texture_prewarm_expired(max_msec, max_polls)") >= 0,
		"threaded texture prewarm should use the caller-provided hard fallback guard"
	)
	# Seal the regression: every shipped caller blocks a visible loading / transition
	# progress bar on done == true, so a long default hard bound re-freezes the bar
	# at the 81% / 86% / 92% plateaus (raising this to 30s is exactly the regression
	# that surfaced those). The long "keep slow-but-progressing loads threaded"
	# behavior must stay OPT-IN per caller, never the default.
	_expect(
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC <= 3000
			and ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS <= 600,
		"threaded prewarm default hard bound must stay short (<=3000ms / <=600 polls); long keep-threaded is opt-in per caller"
	)


func _verify_cross_path_texture_prewarm_timeout_does_not_drain_foreign_slot() -> void:
	ProjectResourceLoader.clear_caches()
	ProjectResourceLoader.force_threaded_texture_prewarm_in_progress_for_tests(
		FOREIGN_IN_FLIGHT_TEXTURE_PATH,
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC + 1200,
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS + 120
	)
	var first_poll: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
		CROSS_PATH_WAITER_TEXTURE_PATH,
		"",
		"",
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS,
		false,
		true
	)
	_expect(
		not bool(first_poll.get("done", true)),
		"cross-path caller should start its own wait clock instead of expiring against the foreign owner's old start time"
	)
	_expect(
		ProjectResourceLoader.get_threaded_texture_prewarm_path_for_tests() == FOREIGN_IN_FLIGHT_TEXTURE_PATH,
		"cross-path caller should not drain a healthy foreign in-flight texture on its first poll"
	)
	_expect(
		ProjectResourceLoader.get_threaded_texture_wait_poll_count_for_tests(CROSS_PATH_WAITER_TEXTURE_PATH) == 1,
		"cross-path caller should track wait polls under its own requested texture path"
	)

	var fallback_poll: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
		CROSS_PATH_WAITER_TEXTURE_PATH,
		"",
		"",
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
		1,
		false,
		true
	)
	_expect(
		bool(fallback_poll.get("done", false)) and fallback_poll.get("texture", null) is Texture2D,
		"an expired cross-path caller should resolve its own texture via fallback"
	)
	_expect(
		ProjectResourceLoader.get_threaded_texture_prewarm_path_for_tests() == FOREIGN_IN_FLIGHT_TEXTURE_PATH,
		"an expired cross-path caller should not drain the foreign slot owner's in-flight texture"
	)
	ProjectResourceLoader.clear_caches()


func _verify_asset_png_import_sidecars() -> void:
	var missing_sidecars := _collect_pngs_missing_import("res://assets")
	for path in missing_sidecars:
		_expect(false, "PNG asset is missing its committed .import sidecar: %s" % path)


func _collect_pngs_missing_import(root_path: String) -> Array[String]:
	var results: Array[String] = []
	var dir := DirAccess.open(root_path)
	if dir == null:
		return results
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if entry.begins_with("."):
			entry = dir.get_next()
			continue
		var path := "%s/%s" % [root_path, entry]
		if dir.current_is_dir():
			# .gdignore 디렉터리는 Godot이 임포트하지 않는 아트소스 트리다 —
			# 사이드카가 정책상 존재하지 않으므로 스캔에서 제외한다.
			if not FileAccess.file_exists("%s/.gdignore" % path):
				results.append_array(_collect_pngs_missing_import(path))
		elif entry.ends_with(".png") and not FileAccess.file_exists("%s.import" % path):
			results.append(path)
		entry = dir.get_next()
	dir.list_dir_end()
	return results


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_func := source.find("\nstatic func ", start + signature.length())
	if next_func < 0:
		next_func = source.find("\nfunc ", start + signature.length())
	if next_func < 0:
		return source.substr(start)
	return source.substr(start, next_func - start)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	_failed = true
	quit(1)
