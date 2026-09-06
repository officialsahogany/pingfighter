extends SceneTree

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const FUSE_PATH := "res://assets/sounds/bombfuse.wav"

var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Node.new()
	root.add_child(host)
	var audio: Object = GameAudio.new()
	audio.owner_node = host
	_expect(ProjectResourceLoader.get_cached_audio_stream(FUSE_PATH) == null, "Fresh process must begin with cold fuse audio")
	audio.set("_audio_setup_step", 4)
	seed(19123)
	var expected_after_prewarm := randf()
	seed(19123)
	var deadline := Time.get_ticks_msec() + 30_000
	var ready: bool = audio._prewarm_audio_setup_streams_step()
	while not ready and Time.get_ticks_msec() < deadline:
		await process_frame
		ready = audio._prewarm_audio_setup_streams_step()
	_expect(ready, "Production projectile audio prewarm group must finish")
	_expect(randf() == expected_after_prewarm, "Stream prewarm must preserve authoritative RNG")
	_expect(host.get_child_count() == 0, "Prewarming fuse stream must not create or play a fuse instance")
	var cached: AudioStream = ProjectResourceLoader.get_cached_audio_stream(FUSE_PATH)
	_expect(cached != null, "Dynamite fuse stream must already be cached before first deployment")
	if cached != null:
		seed(27045)
		randf_range(0.98, 1.02)
		var expected_after_play := randf()
		seed(27045)
		var player: AudioStreamPlayer = audio.play_dynamite_fuse()
		_expect(player != null, "Production fuse playback must create its player")
		_expect(randf() == expected_after_play, "Fuse playback must preserve the original one pitch RNG draw")
		if player != null:
			_expect(is_same(player.stream, cached), "First fuse player must reuse the stream from production prewarm")
			_expect(player.get_parent() == host and player.playing, "Fuse must actually play under the production owner")
			_expect(player.finished.is_connected(Callable(player, "queue_free")), "Natural fuse completion must retain its cleanup connection")
			var weak_player: WeakRef = weakref(player)
			audio.stop_dynamite_fuse(player)
			player = null
			await process_frame
			await process_frame
			_expect(weak_player.get_ref() == null, "Round/cancel fuse stop must retire the player")
	audio.game_audio_setup_controller.reset()
	audio.owner_node = null
	audio = null
	host.queue_free()
	await process_frame
	if _failures.is_empty():
		print("stutter_f_dynamite_audio_prewarm_smoke: ok boot_cache=true playback_reuses_stream=true rng_and_cleanup_preserved=true")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
