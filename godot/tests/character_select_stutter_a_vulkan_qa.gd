extends SceneTree

const CharacterSelectPrewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleEntryBackgroundPrewarm := preload("res://scripts/ui/battle_entry_background_prewarm.gd")

const CHARACTER_SELECT_SCENE_PATH := "res://scenes/character_select.tscn"
const FRAME_SAMPLE_COUNT := 300
const FIRST_SECOND_FRAME_COUNT := 72
const MAX_PREWARM_FRAMES := 7200
const MAX_STREAM_FRAMES := 1440
const A1_P95_LIMIT_MSEC := 16.0
const A1_MAX_LIMIT_MSEC := 33.0
const A2_READY_LIMIT_MSEC := 1000.0
const A2_CLICK_LIMIT_MSEC := 50.0
const A1_EXPECTED_JOB_COUNT := 89
const A1_MAX_LOADING_HANDOFF_FRAMES := 1440

var _failures: Array[String] = []
var _one_shot_started := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.max_fps = 72
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mode := _get_user_arg_value("--stutter-a-mode=")
	match mode:
		"a1":
			await _run_a1_idle_frame_probe()
		"a2":
			await _run_a2_cold_probe()
		_:
			_failures.append("unknown probe mode: %s" % mode)
	_finish()


func _run_a1_idle_frame_probe() -> void:
	var prewarm := CharacterSelectPrewarm.new()
	prewarm.begin(CHARACTER_SELECT_SCENE_PATH)
	var prewarm_frames := 0
	while not prewarm.update() and prewarm_frames < MAX_PREWARM_FRAMES:
		prewarm_frames += 1
		await process_frame
	_expect(prewarm.finished, "character-select boot prewarm must finish before the A1 probe")
	var packed_scene: PackedScene = prewarm.get_loaded_scene()
	if packed_scene == null:
		packed_scene = load(CHARACTER_SELECT_SCENE_PATH) as PackedScene
	_expect(packed_scene != null, "character-select scene should load for the A1 probe")
	if packed_scene == null:
		return
	var screen := packed_scene.instantiate() as Control
	# Exclude the first second without consuming the work under test. Starting a
	# fresh production owner after that exclusion keeps the 300-frame window a
	# real "prewarm is running" measurement even on a hot OS page cache.
	screen.set("entry_background_prewarm", null)
	root.add_child(screen)
	for _frame in range(FIRST_SECOND_FRAME_COUNT):
		await process_frame
	var prewarmer: Object = BattleEntryBackgroundPrewarm.new()
	var unsafe_idle_requests := _has_user_arg("--stutter-a-unsafe-idle-requests")
	prewarmer.call("set_allow_idle_thread_requests_for_tests", unsafe_idle_requests)
	screen.set("entry_background_prewarm", prewarmer)
	_expect(prewarmer != null, "A1 ON leg must use the production entry prewarmer")
	var on_metrics := await _measure_frames(FRAME_SAMPLE_COUNT)
	var job_count := int(prewarmer.call("get_job_count")) if prewarmer != null else 0
	var handed_to_loading := (
		prewarmer != null
		and not bool(prewarmer.call("is_finished"))
		and bool(prewarmer.call("has_pending_loading_handoff"))
	)
	var idle_diagnostics: Dictionary = prewarmer.call("get_diagnostic_snapshot")
	_print_frame_metrics("A1_ON", on_metrics, {
		"job_count": job_count,
		"handed_to_loading": handed_to_loading,
		"prewarm_frames": prewarm_frames,
		"diagnostics": idle_diagnostics,
	})
	_expect(float(on_metrics.get("p95_ms", INF)) <= A1_P95_LIMIT_MSEC, "A1 ON p95 must be <=16ms")
	_expect(float(on_metrics.get("max_ms", INF)) <= A1_MAX_LIMIT_MSEC, "A1 ON max must be <=33ms")
	_expect(job_count == A1_EXPECTED_JOB_COUNT, "A1 production job coverage must remain fixed at 89")
	_expect(handed_to_loading, "A1 unfinished jobs must be explicitly handed to battle loading")
	_expect(
		not str(idle_diagnostics.get("first_uncached_path", "")).is_empty(),
		"A1 probe must identify the first uncached production asset"
	)
	_expect(
		int(idle_diagnostics.get("first_uncached_imported_bytes", -1)) > 0,
		"A1 probe must record the first uncached imported artifact size"
	)
	if not unsafe_idle_requests:
		_expect(
			bool(idle_diagnostics.get("idle_deferred_first_uncached", false))
				and int(idle_diagnostics.get("first_uncached_request_frame", -1)) < 0,
			"A1 live idle must defer the first uncached request to confirmed loading"
		)

	var loading_started_usec := Time.get_ticks_usec()
	var loading_handoff_frames := 0
	var loading_start_job_index := int(prewarmer.call("get_job_index"))
	while (
		int(prewarmer.call("get_job_index")) <= loading_start_job_index
		and loading_handoff_frames < A1_MAX_LOADING_HANDOFF_FRAMES
	):
		prewarmer.call(
			"update_for_confirmed_loading",
			screen.call("_selected_character_runtime_type"),
			screen.call("_selected_entry_stage_id")
		)
		loading_handoff_frames += 1
		await process_frame
	var loading_handoff_ms := float(Time.get_ticks_usec() - loading_started_usec) / 1000.0
	var loading_diagnostics: Dictionary = prewarmer.call("get_diagnostic_snapshot")
	print(
		"character_select_stutter_a_vulkan_qa: A1_LOADING_HANDOFF first_job_ms=%.3f frames=%d path=%s source_bytes=%d imported_bytes=%d request_frame=%d loaded_frame=%d idle_request_gate=%s" % [
			loading_handoff_ms,
			loading_handoff_frames,
			str(loading_diagnostics.get("first_uncached_path", "")),
			int(loading_diagnostics.get("first_uncached_source_bytes", -1)),
			int(loading_diagnostics.get("first_uncached_imported_bytes", -1)),
			int(loading_diagnostics.get("first_uncached_request_frame", -1)),
			int(loading_diagnostics.get("first_uncached_loaded_frame", -1)),
			not unsafe_idle_requests,
		]
	)
	_expect(
		int(prewarmer.call("get_job_index")) > loading_start_job_index,
		"A1 confirmed-loading handoff must resolve the first deferred job"
	)
	if unsafe_idle_requests:
		_expect(false, "A1 deliberate reverse: live-idle texture request gate was disabled")

	screen.set("entry_background_prewarm", null)
	var off_metrics := await _measure_frames(FRAME_SAMPLE_COUNT)
	_print_frame_metrics("A1_OFF", off_metrics)
	screen.queue_free()
	await process_frame
	await process_frame


func _run_a2_cold_probe() -> void:
	ProjectResourceLoader.clear_caches()
	var packed_scene := load(CHARACTER_SELECT_SCENE_PATH) as PackedScene
	_expect(packed_scene != null, "character-select scene should load for the A2 probe")
	if packed_scene == null:
		return
	var ready_started_usec := Time.get_ticks_usec()
	var screen := packed_scene.instantiate() as Control
	root.add_child(screen)
	var ready_msec := float(Time.get_ticks_usec() - ready_started_usec) / 1000.0
	var preview := screen.get_node_or_null("LivePreview") as Control
	_expect(preview != null, "A2 probe should reach the production LivePreview")
	if preview == null:
		return
	var started_callback := Callable(self, "_on_one_shot_started")
	preview.connect("one_shot_started", started_callback)
	var selected_index := int(screen.get("selected_index"))
	var characters: Array = screen.get("characters")
	_expect(selected_index >= 0 and selected_index < characters.size(), "A2 probe should have a selected character")
	if selected_index < 0 or selected_index >= characters.size():
		return
	var character: Dictionary = characters[selected_index]
	var static_visible_before := (
		preview.get("fullframe_sheet_texture") != null
		or preview.get("portrait_texture") != null
		or not (preview.get("layer_textures") as Dictionary).is_empty()
	)
	_one_shot_started = false
	var click_started_usec := Time.get_ticks_usec()
	screen.call("_play_preview_click_motion", character)
	var click_call_msec := float(Time.get_ticks_usec() - click_started_usec) / 1000.0
	var streaming_after_call := bool(preview.call("is_one_shot_loading"))
	var static_visible_during_stream := (
		not bool(preview.get("one_shot_active"))
		and (
			preview.get("fullframe_sheet_texture") != null
			or preview.get("portrait_texture") != null
			or not (preview.get("layer_textures") as Dictionary).is_empty()
		)
	)
	var stream_started_usec := Time.get_ticks_usec()
	var stream_frames := 0
	while bool(preview.call("is_one_shot_loading")) and stream_frames < MAX_STREAM_FRAMES:
		stream_frames += 1
		await process_frame
	var stream_msec := float(Time.get_ticks_usec() - stream_started_usec) / 1000.0
	var viper_trim_explicit := _has_explicit_viper_candidate_trim()
	print(
		"character_select_stutter_a_vulkan_qa: A2_COLD ready_ms=%.3f click_call_ms=%.3f streaming=%s static_before=%s static_during=%s stream_complete_ms=%.3f started=%s viper_trim_explicit=%s" % [
			ready_msec,
			click_call_msec,
			streaming_after_call,
			static_visible_before,
			static_visible_during_stream,
			stream_msec,
			_one_shot_started,
			viper_trim_explicit,
		]
	)
	_expect(ready_msec <= A2_READY_LIMIT_MSEC, "A2 cold _ready must be <=1s")
	_expect(click_call_msec <= A2_CLICK_LIMIT_MSEC, "A2 cold click call must be <=50ms")
	_expect(streaming_after_call, "A2 cold click should return while the one-shot streams")
	_expect(static_visible_before and static_visible_during_stream, "A2 cold stream must preserve static art")
	_expect(_one_shot_started, "A2 cold one-shot should start after threaded completion")
	_expect(viper_trim_explicit, "Viper primary candidate should provide an explicit trim before first draw")
	if preview.is_connected("one_shot_started", started_callback):
		preview.disconnect("one_shot_started", started_callback)
	screen.queue_free()
	await process_frame
	await process_frame


func _measure_frames(frame_count: int) -> Dictionary:
	var samples: Array[float] = []
	var sample_frames: Array[int] = []
	for _frame in range(frame_count):
		var started_usec := Time.get_ticks_usec()
		await process_frame
		samples.append(float(Time.get_ticks_usec() - started_usec) / 1000.0)
		sample_frames.append(Engine.get_process_frames())
	var sorted_samples := samples.duplicate()
	sorted_samples.sort()
	var total := 0.0
	var over_20 := 0
	var over_50 := 0
	var max_sample := -1.0
	var max_engine_frame := -1
	for sample_index in range(samples.size()):
		var sample := samples[sample_index]
		total += sample
		if sample > max_sample:
			max_sample = sample
			max_engine_frame = sample_frames[sample_index]
		if sample > 20.0:
			over_20 += 1
		if sample > 50.0:
			over_50 += 1
	return {
		"frames": samples.size(),
		"avg_ms": total / float(maxi(1, samples.size())),
		"p50_ms": _percentile(sorted_samples, 0.50),
		"p95_ms": _percentile(sorted_samples, 0.95),
		"p99_ms": _percentile(sorted_samples, 0.99),
		"max_ms": sorted_samples[-1] if not sorted_samples.is_empty() else 0.0,
		"max_engine_frame": max_engine_frame,
		"over_20": over_20,
		"over_50": over_50,
	}


func _percentile(sorted_samples: Array, ratio: float) -> float:
	if sorted_samples.is_empty():
		return 0.0
	var index := clampi(int(ceil(ratio * float(sorted_samples.size()))) - 1, 0, sorted_samples.size() - 1)
	return float(sorted_samples[index])


func _print_frame_metrics(label: String, metrics: Dictionary, extra: Dictionary = {}) -> void:
	var diagnostics: Dictionary = extra.get("diagnostics", {})
	print(
		"character_select_stutter_a_vulkan_qa: %s frames=%d avg_ms=%.3f p50_ms=%.3f p95_ms=%.3f p99_ms=%.3f max_ms=%.3f max_frame=%d over20=%d over50=%d job_count=%d handed_to_loading=%s prewarm_frames=%d first_uncached=%s source_bytes=%d imported_bytes=%d request_frame=%d loaded_frame=%d idle_deferred=%s" % [
			label,
			int(metrics.get("frames", 0)),
			float(metrics.get("avg_ms", 0.0)),
			float(metrics.get("p50_ms", 0.0)),
			float(metrics.get("p95_ms", 0.0)),
			float(metrics.get("p99_ms", 0.0)),
			float(metrics.get("max_ms", 0.0)),
			int(metrics.get("max_engine_frame", -1)),
			int(metrics.get("over_20", 0)),
			int(metrics.get("over_50", 0)),
			int(extra.get("job_count", 0)),
			bool(extra.get("handed_to_loading", false)),
			int(extra.get("prewarm_frames", 0)),
			str(diagnostics.get("first_uncached_path", "")),
			int(diagnostics.get("first_uncached_source_bytes", -1)),
			int(diagnostics.get("first_uncached_imported_bytes", -1)),
			int(diagnostics.get("first_uncached_request_frame", -1)),
			int(diagnostics.get("first_uncached_loaded_frame", -1)),
			bool(diagnostics.get("idle_deferred_first_uncached", false)),
		]
	)


func _has_explicit_viper_candidate_trim() -> bool:
	for character_value in CharacterSelectData.get_characters():
		if not (character_value is Dictionary):
			continue
		var character: Dictionary = character_value
		if str(character.get("runtime_id", "")) != "viper":
			continue
		var candidates_value: Variant = character.get("live2d_fullframe_sheet_candidates", [])
		if not (candidates_value is Array):
			return false
		for candidate_value in candidates_value:
			if not (candidate_value is Dictionary):
				continue
			var candidate: Dictionary = candidate_value
			var trim_value: Variant = candidate.get("trim_rect", Rect2())
			if trim_value is Rect2 and (trim_value as Rect2).has_area():
				return true
		return false
	return false


func _on_one_shot_started(_context: String) -> void:
	_one_shot_started = true


func _get_user_arg_value(prefix: String) -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.substr(prefix.length())
	return ""


func _has_user_arg(argument: String) -> bool:
	return OS.get_cmdline_user_args().has(argument)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("character_select_stutter_a_vulkan_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
