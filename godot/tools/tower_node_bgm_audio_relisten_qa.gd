extends SceneTree

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const TowerNodeBgmAudio := preload("res://scripts/audio/tower_node_bgm_audio.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/tower_node_bgm_relisten"
const INTRO_SECONDS := 1.0
const LOOP_TAIL_SECONDS := 0.65
const LOOP_CAPTURE_SECONDS := 1.35


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("tower node BGM re-listen QA requires a real window/audio mix")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create tower node BGM capture directory")
		return

	var game_audio := GameAudio.new()
	game_audio.owner_node = get_root()
	if not game_audio.prewarm_bgm(TowerNodeBgmAudio.BGM_IDS[0]):
		_fail("could not initialize the production BGM bus")
		return
	var bgm_bus_index := AudioServer.get_bus_index("BGM")
	if bgm_bus_index < 0:
		_fail("production BGM bus is unavailable")
		return
	var record_effect := AudioEffectRecord.new()
	record_effect.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bgm_bus_index, record_effect)
	var record_effect_index := AudioServer.get_bus_effect_count(bgm_bus_index) - 1
	await process_frame

	var reports: Array[String] = []
	for bgm_id: String in TowerNodeBgmAudio.BGM_IDS:
		var report := await _record_track(
			game_audio,
			record_effect,
			bgm_id,
			output_dir
		)
		if report.is_empty():
			_cleanup_record_effect(bgm_bus_index, record_effect_index)
			return
		reports.append(report)

	game_audio.stop_bgm()
	_cleanup_record_effect(bgm_bus_index, record_effect_index)
	print(
		"tower_node_bgm_audio_relisten_qa: ok tracks=%d %s"
		% [reports.size(), " | ".join(reports)]
	)
	quit(0)


func _record_track(
	game_audio: Object,
	record_effect: AudioEffectRecord,
	bgm_id: String,
	output_dir: String
) -> String:
	if not game_audio.prewarm_bgm(bgm_id):
		_fail("%s did not prewarm through production GameAudio" % bgm_id)
		return ""
	var player: AudioStreamPlayer = game_audio.tower_node_bgm_audio.get_player(bgm_id)
	if player == null or player.stream == null:
		_fail("%s did not materialize a production player" % bgm_id)
		return ""
	if not game_audio.play_bgm(bgm_id):
		_fail("%s did not start through production GameAudio" % bgm_id)
		return ""

	record_effect.set_recording_active(true)
	await create_timer(INTRO_SECONDS).timeout
	record_effect.set_recording_active(false)
	var intro_recording := record_effect.get_recording()
	var intro_output := output_dir.path_join("%s_intro.wav" % bgm_id)
	if not _save_non_silent_recording(intro_recording, intro_output):
		_fail("%s intro playback did not produce a non-silent recording" % bgm_id)
		return ""

	var stream_length := player.stream.get_length()
	if stream_length <= LOOP_TAIL_SECONDS:
		_fail("%s stream is too short for a loop-boundary probe" % bgm_id)
		return ""
	player.seek(stream_length - LOOP_TAIL_SECONDS)
	await process_frame
	record_effect.set_recording_active(true)
	await create_timer(LOOP_CAPTURE_SECONDS).timeout
	record_effect.set_recording_active(false)
	var loop_recording := record_effect.get_recording()
	var loop_output := output_dir.path_join("%s_loop_boundary.wav" % bgm_id)
	if not _save_non_silent_recording(loop_recording, loop_output):
		_fail("%s loop boundary did not produce a non-silent recording" % bgm_id)
		return ""
	if not player.playing:
		_fail("%s stopped instead of crossing its loop boundary" % bgm_id)
		return ""
	var post_loop_position := player.get_playback_position()
	if post_loop_position >= LOOP_CAPTURE_SECONDS + 0.75:
		_fail("%s did not wrap to the beginning at its loop boundary" % bgm_id)
		return ""
	game_audio.stop_bgm()
	return "%s length=%.3fs intro_bytes=%d loop_bytes=%d post_loop=%.3fs" % [
		bgm_id,
		stream_length,
		intro_recording.data.size(),
		loop_recording.data.size(),
		post_loop_position,
	]


func _save_non_silent_recording(recording: AudioStreamWAV, output_path: String) -> bool:
	if recording == null or recording.data.is_empty():
		return false
	var peak := 0
	for index: int in range(0, recording.data.size() - 1, 2):
		var sample := int(recording.data[index]) | (int(recording.data[index + 1]) << 8)
		if sample >= 32768:
			sample -= 65536
		peak = maxi(peak, absi(sample))
	return peak > 32 and recording.save_to_wav(output_path) == OK


func _cleanup_record_effect(bus_index: int, effect_index: int) -> void:
	if (
		bus_index >= 0
		and effect_index >= 0
		and effect_index < AudioServer.get_bus_effect_count(bus_index)
	):
		AudioServer.remove_bus_effect(bus_index, effect_index)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
