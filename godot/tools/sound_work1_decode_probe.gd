extends SceneTree

const UiAudio := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const Manifest := preload("res://scripts/audio/game_audio_setup_manifest.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")


func _init() -> void:
	var paths := Manifest.get_stream_paths(Manifest.new(), 0)
	var total_usec := 0
	var count := 0
	for cue: String in UiAudio.SOUND_WORK1_IDS:
		var path := str(UiAudio.CUE_SPECS[cue].path)
		if not paths.has(path) or Loader.get_cached_audio_stream(path) != null:
			push_error("decode probe requires cold step0 path: " + path)
			quit(1)
			return
		var start := Time.get_ticks_usec()
		var stream: AudioStream = Loader.load_audio_stream(path)
		var elapsed := Time.get_ticks_usec() - start
		if stream == null or stream.get_length() <= 0:
			push_error("decode failed " + cue)
			quit(1)
			return
		total_usec += elapsed
		count += 1
		print("AUDIO_STEP0_DECODE cue=%s elapsed_ms=%.3f seconds=%.3f" % [cue, float(elapsed) / 1000.0, stream.get_length()])
	print("AUDIO_STEP0_DECODE_TOTAL count=%d total_ms=%.3f method=cold_production_load_audio_stream_serial includes_io=true" % [count, float(total_usec) / 1000.0])
	print("sound_work1_decode_probe: ok")
	quit(0)
