extends SceneTree

# Yeonmyo Vision 봉혼궤 opening audio (user 2026-09-28): the chest layers the old
# result-box open cue with smokebomb.wav started at 1.1s (its first 1.1s is a
# lid pop). The vent owns its own Stage 3 player, so the tear-gas item's shared
# smokebomb player is never cut, and round-boundary cleanup stops the ~7s tail.

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const Stage3BattleAudio := preload("res://scripts/audio/stage3_battle_audio.gd")
const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const SMOKEBOMB_PATH := "res://assets/sounds/smokebomb.wav"
const VENT_START_SEC := 1.1

var _failures: Array[String] = []


# Real WAV streams: seeking a generator stream would prove nothing.
class RealStreamFactory:
	extends RefCounted

	func create(parent: Node, player_name: String, path: String, volume_db: float) -> AudioStreamPlayer:
		var player := AudioStreamPlayer.new()
		player.name = player_name
		player.volume_db = volume_db
		player.stream = load(path) as AudioStream
		if parent != null:
			parent.add_child(player)
		return player


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_catalog()
	await _verify_facade_plays_from_offset_and_cleanup_stops()
	if _failures.is_empty():
		print("game_audio_stage3_bonghongwe_vent_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_catalog() -> void:
	var owner := Stage3BattleAudio.new()
	_expect(owner.get_cue_ids().has("bonghongwe_vent"), "Stage 3 owner registers the chest vent cue")
	var spec: Dictionary = owner.get_spec("bonghongwe_vent")
	_expect(str(spec.get("path", "")) == SMOKEBOMB_PATH, "the vent reuses the shared smokebomb asset")
	_expect(is_equal_approx(float(spec.get("start_sec", 0.0)), VENT_START_SEC), "the vent skips smokebomb's 1.1s lid pop")
	_expect(owner.get_prewarm_stream_paths().has(SMOKEBOMB_PATH), "the vent stream is part of the eager Stage 3 prewarm")
	var smokebomb_seconds := (load(SMOKEBOMB_PATH) as AudioStream).get_length()
	_expect(smokebomb_seconds - VENT_START_SEC >= 7.0, "the remaining vent (%.2fs) covers the 7-second smoke" % (smokebomb_seconds - VENT_START_SEC))
	_expect(
		GameplayLoopAudioCleanup.STOP_METHODS.has("stop_stage3_bonghongwe_vent"),
		"round-boundary cleanup owns the long vent tail"
	)


func _verify_facade_plays_from_offset_and_cleanup_stops() -> void:
	var host := Node.new()
	root.add_child(host)
	var factory := RealStreamFactory.new()
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.player_factory = factory
	var stage3_owner: Object = audio.get("stage3_battle_audio")
	stage3_owner.setup(host, factory)
	var vent: AudioStreamPlayer = stage3_owner.get_player("bonghongwe_vent")
	_expect(vent != null and vent.stream != null, "eager setup creates the vent player")
	_expect(audio.get("stage3_bonghongwe_vent_sfx") == vent, "GameAudio exposes the vent player")
	var tear_gas_player := AudioStreamPlayer.new()
	tear_gas_player.stream = load(SMOKEBOMB_PATH) as AudioStream
	host.add_child(tear_gas_player)
	audio.set("smokebomb_sfx", tear_gas_player)
	tear_gas_player.play()

	audio.play_stage3_bonghongwe_vent()
	await process_frame
	_expect(vent.playing, "the chest vent is playing")
	var position := vent.get_playback_position()
	_expect(position >= VENT_START_SEC - 0.01 and position < VENT_START_SEC + 1.0, "the vent starts at 1.1s, got %.3f" % position)
	_expect(is_equal_approx(vent.pitch_scale, 1.0), "the vent keeps its natural pitch")
	_expect(tear_gas_player.playing, "the chest vent never cuts the tear-gas smokebomb player")
	_expect(vent != tear_gas_player, "the vent owns a separate player")

	# Production round-boundary cleanup path.
	GameplayLoopAudioCleanup.stop_all(audio)
	_expect(not vent.playing, "round-boundary cleanup stops the vent tail")

	audio.play_stage3_bonghongwe_vent()
	await process_frame
	audio.stop_stage3_bonghongwe_vent()
	_expect(not vent.playing, "the explicit stop ends the vent")

	# Stop every player and let the audio thread drop its playbacks before the
	# nodes go away; freeing a playing player can leave the WAV referenced at exit.
	tear_gas_player.stop()
	for _frame in range(3):
		await process_frame
	audio = null
	stage3_owner = null
	host.free()
	for _frame in range(3):
		await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
