extends SceneTree

const BattleBootWarmupController := preload(
	"res://scripts/core/battle_boot_warmup_controller.gd"
)
const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)
const BattleEntryBackgroundPrewarm := preload(
	"res://scripts/ui/battle_entry_background_prewarm.gd"
)
const BattlePerfLiveGate := preload("res://scripts/core/battle_perf_live_gate.gd")
const BattleLoadingScreenRenderer := preload(
	"res://scripts/core/battle_loading_screen_renderer.gd"
)
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)
const StageBgmAudio := preload("res://scripts/audio/stage_bgm_audio.gd")

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var selected_character_type := "smasher"


class FakeRegistry:
	extends RefCounted

	func get_instance(_key: String) -> Object:
		return null

	func get_cached_instance(_key: String) -> Object:
		return null

	func request_threaded_script(_key: String, _use_sub_threads: bool = true) -> bool:
		return true

	func is_threaded_script_ready(_key: String) -> bool:
		return true

	func has_threaded_script_request_in_flight() -> bool:
		return false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_classification_boundaries()
	_verify_loading_only_adaptive_budget()
	_verify_confirmed_loading_request_window()
	_verify_non_first_frame_assets_are_deferred()
	_verify_stage1_ogg_streaming_pilot()
	_verify_post_warmup_frame_classification()
	_verify_budgeted_production_path_records_existing_step_label()
	_verify_disabled_path_has_no_observation_side_effect()
	if _failures.is_empty():
		print("stutter_e_loading_wallclock_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_loading_only_adaptive_budget() -> void:
	_expect(
		BattleBootWarmupController.BOOT_WARMUP_FRAME_BUDGET_USEC == 8000,
		"the gameplay/idle warmup default must remain sealed at 8ms"
	)
	_expect(
		BattleBootWarmupController.resolve_loading_frame_budget_usec(13_889)
		== BattleBootWarmupController.BOOT_LOADING_FRAME_BUDGET_USEC,
		"a healthy loading spinner frame should use the 24ms loading-only budget"
	)
	_expect(
		BattleBootWarmupController.resolve_loading_frame_budget_usec(33_333)
		== BattleBootWarmupController.BOOT_LOADING_SLOW_FRAME_BUDGET_USEC,
		"a loading frame at the 30 FPS floor should back off to 20ms"
	)
	var shell_source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_shell.gd")
	_expect(
		shell_source.find("_resolve_boot_loading_budget_usec(warmup)") >= 0,
		"only the boot loading shell should opt into the adaptive loading budget"
	)
	var fixture_key := BattleBootWarmupController.BOOT_LOADING_BUDGET_REVERSE_FIXTURE_ENV
	var fixture_existed := OS.has_environment(fixture_key)
	var fixture_previous := OS.get_environment(fixture_key)
	OS.set_environment(fixture_key, "1")
	_expect(
		BattleBootWarmupController.resolve_loading_frame_budget_usec(13_889)
		== BattleBootWarmupController.BOOT_WARMUP_FRAME_BUDGET_USEC,
		"the production reverse fixture must restore the old 8ms loading budget"
	)
	if fixture_existed:
		OS.set_environment(fixture_key, fixture_previous)
	else:
		OS.unset_environment(fixture_key)


func _verify_confirmed_loading_request_window() -> void:
	_expect(
		BattleEntryBackgroundPrewarm.CONFIRMED_LOADING_MAX_CONCURRENT_REQUESTS == 8,
		"confirmed loading should fill, but never exceed, the sealed eight-request window"
	)
	_expect(
		BattleEntryBackgroundPrewarm.resolve_confirmed_loading_request_limit() == 8,
		"the shipping confirmed-loading path must enable its eight-request window"
	)
	var prewarm_source := FileAccess.get_file_as_string(
		"res://scripts/ui/battle_entry_background_prewarm.gd"
	)
	_expect(
		prewarm_source.find("ProjectResourceLoader.request_texture_threaded_batch(path)") >= 0,
		"the production confirmed-loading path must fill the texture request window"
	)
	_expect(
		prewarm_source.find("STUTTER_E_DISABLE_TEXTURE_REQUEST_WINDOW_FIXTURE") >= 0,
		"the request-width fix must retain a production-path reverse fixture"
	)


func _verify_non_first_frame_assets_are_deferred() -> void:
	var boot_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
	)
	var result_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_result_prewarm_frame_coordinator.gd"
	)
	_expect(
		boot_source.find("func prewarm_deferred_runtime_resources_step") >= 0,
		"non-first-frame runtime art must have a deferred production owner"
	)
	_expect(
		result_source.find("process.frame.deferred_runtime_prewarm") >= 0,
		"deferred runtime art must run only in the safe post-playable scoreboard window"
	)
	_expect(
		boot_source.find("DEFERRED_RUNTIME_PREWARM_REVERSE_FIXTURE_ENV") >= 0,
		"the non-first-frame deferral must retain a production-path reverse fixture"
	)
	_expect(
		BattleBootResourcePrewarmController.is_deferred_runtime_prewarm_enabled(),
		"the shipping path must defer overflow-choice art beyond battle_playable"
	)


func _verify_stage1_ogg_streaming_pilot() -> void:
	var path := StageBgmAudio.STAGE1_BGM_PATH
	var shipping_catalog := StageBgmAudio.new()
	_expect(path.ends_with(".ogg"), "the one-song Stage 1 pilot must route to Ogg Vorbis")
	_expect(
		shipping_catalog.get_stream_path("stage1") == path,
		"the shipping Stage 1 catalog route must select the Ogg pilot"
	)
	_expect(FileAccess.file_exists(path), "the Stage 1 Ogg pilot source must exist")
	_expect(
		FileAccess.get_size(path) < 5 * 1024 * 1024,
		"the 43.7MB WAV pilot should remain below 5MB after Vorbis conversion"
	)
	_expect(
		ProjectResourceLoader.get_audio_stream_intake_issue(path) == "",
		"the Ogg pilot must pass its OggS intake replacement for GRT-036"
	)
	var live_gate: Node = BattlePerfLiveGate.new()
	_expect(
		bool(live_gate.call("_header_matches", "ogg", PackedByteArray([79, 103, 103, 83]))),
		"the live-gate representative-asset check must recognize an OggS header"
	)
	_expect(
		not bool(live_gate.call("_header_matches", "ogg", PackedByteArray([82, 73, 70, 70]))),
		"the live-gate Ogg header check must reject non-Ogg input"
	)
	live_gate.free()
	var ogg_load_started_usec := Time.get_ticks_usec()
	var stream := AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
	var ogg_load_usec := Time.get_ticks_usec() - ogg_load_started_usec
	_expect(stream != null, "the Ogg pilot must decode as AudioStreamOggVorbis")
	if stream != null:
		_expect(
			absf(stream.get_length() - 227.52) < 0.05,
			"the Ogg pilot must preserve the 227.52s WAV duration"
		)
	var wav_path := StageBgmAudio.STAGE1_BGM_REVERSE_WAV_PATH
	var wav_load_started_usec := Time.get_ticks_usec()
	var wav_stream := AudioStreamWAV.load_from_file(ProjectSettings.globalize_path(wav_path))
	var wav_load_usec := Time.get_ticks_usec() - wav_load_started_usec
	_expect(wav_stream != null, "the pilot's source WAV must remain decodable for reverse proof")
	print("__STUTTER_E_AUDIO_PILOT_JSON=", JSON.stringify({
		"ogg_bytes": FileAccess.get_size(path),
		"wav_bytes": FileAccess.get_size(wav_path),
		"size_reduction_pct": (
			100.0 * (1.0 - float(FileAccess.get_size(path)) / float(FileAccess.get_size(wav_path)))
		),
		"ogg_load_ms": float(ogg_load_usec) / 1000.0,
		"wav_load_ms": float(wav_load_usec) / 1000.0,
		"duration_sec": stream.get_length() if stream != null else 0.0,
	}))
	var fixture_key := StageBgmAudio.STAGE1_BGM_STREAMING_REVERSE_FIXTURE_ENV
	var fixture_existed := OS.has_environment(fixture_key)
	var fixture_previous := OS.get_environment(fixture_key)
	OS.set_environment(fixture_key, "1")
	var catalog := StageBgmAudio.new()
	_expect(
		catalog.get_stream_path("stage1") == StageBgmAudio.STAGE1_BGM_REVERSE_WAV_PATH,
		"the production reverse fixture must restore the Stage 1 WAV route"
	)
	if fixture_existed:
		OS.set_environment(fixture_key, fixture_previous)
	else:
		OS.unset_environment(fixture_key)


func _verify_post_warmup_frame_classification() -> void:
	var loading_renderer := BattleLoadingScreenRenderer.new()
	var loading_snapshot: Dictionary = loading_renderer.get_completion_timing_snapshot()
	_expect(
		not bool(loading_snapshot.get("visible", true))
		and int(loading_renderer.get("_visible_started_msec")) == -1,
		"E-4 phase observation must not restart the loading presentation clock"
	)
	var gate := BattlePerfLiveGate.new()
	gate.debug_begin_actual_frame_collection({}, {})
	gate.mark_boundary("charselect_idle_begin")
	gate.mark_boundary("selection_confirm")
	gate.mark_boundary("boot_warmup_finished")
	gate.observe_process_frame_usec(13_889)
	gate.observe_process_frame_usec(13_889)
	gate.observe_sample("process.shell.total", 900)
	gate.observe_process_frame_usec(13_889)
	var snapshot: Dictionary = gate.get_last_closed_frame_work_snapshot()
	_expect(
		str(snapshot.get("population", "")) == "warmup_to_playable",
		"E-4 must reuse the live-gate warmup-to-playable population boundary"
	)
	_expect(
		int(snapshot.get("primary_work_usec", -1)) == 900,
		"E-4 must classify readiness waits from measured production frame work"
	)
	var probe_source := FileAccess.get_file_as_string(
		"res://tools/battle_perf_live_gate_headless_probe.gd"
	)
	_expect(
		probe_source.find("post_warmup_classification") >= 0,
		"the production-path probe must report the E-4 classification"
	)
	gate.debug_reset()
	gate.free()


func _verify_classification_boundaries() -> void:
	var warmup := BattleBootWarmupController.new()
	_expect(
		warmup.call("_classify_boot_warmup_frame_exit", true, false, 0)
		== BattleBootWarmupController.BOOT_WARMUP_FRAME_CLASS_BUDGET_EXHAUSTED,
		"a deadline exit must be classified as budget-exhausted work"
	)
	_expect(
		warmup.call(
			"_classify_boot_warmup_frame_exit",
			false,
			true,
			BattleBootWarmupController.BOOT_WARMUP_READY_WAIT_MAX_USEC - 1
		) == BattleBootWarmupController.BOOT_WARMUP_FRAME_CLASS_READY_WAIT,
		"a readiness yield with less than 1ms work must be classified as a polling frame"
	)
	_expect(
		warmup.call(
			"_classify_boot_warmup_frame_exit",
			false,
			true,
			BattleBootWarmupController.BOOT_WARMUP_READY_WAIT_MAX_USEC
		) == BattleBootWarmupController.BOOT_WARMUP_FRAME_CLASS_OTHER,
		"the polling class must exclude readiness frames that perform 1ms or more work"
	)
	_expect(
		warmup.call("_classify_boot_warmup_frame_exit", false, false, 0)
		== BattleBootWarmupController.BOOT_WARMUP_FRAME_CLASS_OTHER,
		"a non-budget, non-wait exit must remain in the other class"
	)


func _verify_budgeted_production_path_records_existing_step_label() -> void:
	var registry := FakeRegistry.new()
	var warmup := BattleBootWarmupController.new()
	warmup.set_frame_classification_enabled(true)
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		0
	)
	var snapshot: Dictionary = warmup.get_last_frame_classification()
	_expect(
		str(snapshot.get("classification", ""))
		== BattleBootWarmupController.BOOT_WARMUP_FRAME_CLASS_BUDGET_EXHAUSTED,
		"the production budgeted runner must publish its deadline classification"
	)
	_expect(int(snapshot.get("serial", 0)) == 1, "the first observed loading frame must use serial 1")
	_expect(
		str(snapshot.get("primary_label", "")) == "00_idle",
		"classification must reuse the existing warmup detail-label system"
	)
	var step_calls: Dictionary = snapshot.get("step_calls", {})
	_expect(
		int(step_calls.get("00_idle", 0)) == 1,
		"the per-step split must count the production step invocation exactly once"
	)


func _verify_disabled_path_has_no_observation_side_effect() -> void:
	var registry := FakeRegistry.new()
	var warmup := BattleBootWarmupController.new()
	warmup.set_frame_classification_enabled(false)
	warmup.run_boot_warmup_steps_budgeted(
		FakeOwner.new(),
		Callable(registry, "get_instance"),
		Callable(),
		Callable(),
		0
	)
	_expect(
		warmup.get_last_frame_classification().is_empty(),
		"shipping/default warmup must not retain per-frame telemetry when the opt-in is disabled"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

