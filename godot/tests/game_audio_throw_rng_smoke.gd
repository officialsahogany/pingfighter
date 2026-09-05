extends SceneTree

# expect-zero-object-leaks
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ItemAudio := preload("res://scripts/audio/item_reward_feedback_audio.gd")
const GLOBAL_SEED := 0x510925
const CALLS := 32

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var audio := GameAudio.new()
	var player := AudioStreamPlayer.new()
	player.stream = load(ItemAudio.THROW_SOUND_PATH)
	root.add_child(player)
	audio.throw_sfx = player
	_expect(player.stream != null, "production throw sound must load before RNG measurement")
	var pitches: Array[float] = []
	for index in range(CALLS):
		# Include the first lazy randomize() as well as warm calls. Keep the
		# production invocation and exact global continuation probe synchronous.
		seed(GLOBAL_SEED + index)
		var reference: Array[float] = []
		for _sample in range(257):
			reference.append(randf())
		seed(GLOBAL_SEED + index)
		var presentation_before: int = audio._core_match_feedback_rng.state
		audio.play_throw()
		var actual: Array[float] = []
		for _sample in range(16):
			actual.append(randf())
		var draws := reference.find(actual[0])
		var unchanged := actual == reference.slice(0, 16)
		var presentation_advanced: bool = presentation_before != audio._core_match_feedback_rng.state
		print("play_throw call=%d cold=%s global_samples=%d continuation_unchanged=%s presentation_advanced=%s playing=%s pitch=%f" % [index + 1, index == 0, draws, unchanged, presentation_advanced, player.playing, player.pitch_scale])
		_expect(draws == 0 and unchanged, "play_throw must consume zero global RNG samples")
		_expect(presentation_advanced, "play_throw must reach its owned presentation RNG")
		_expect(player.playing, "play_throw must actually start the production audio player")
		_expect(player.pitch_scale >= 0.98 and player.pitch_scale <= 1.02, "throw pitch must preserve its existing range")
		pitches.append(player.pitch_scale)
		player.stop()
	_expect(pitches.min() < pitches.max(), "throw audio must retain pitch variation")
	audio.throw_sfx = null
	audio = null
	player.stream = null
	player.free()
	await process_frame
	if failures.is_empty():
		print("game_audio_throw_rng_smoke: ok")
	else:
		for failure in failures:
			push_error(failure)
	# Actual AudioServer playback needs the production shutdown drain even
	# after the player has stopped and released its stream.
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
