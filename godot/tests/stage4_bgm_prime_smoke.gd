extends SceneTree

# expect-zero-object-leaks

const GameAudio := preload("res://scripts/audio/game_audio.gd")

var _failures: Array[String] = []


class Stage4Host:
	extends Node

	var current_stage := 4


class RecordingFactory:
	extends RefCounted

	var calls: Array[Dictionary] = []

	func create(parent: Node, player_name: String, path: String, volume_db: float) -> AudioStreamPlayer:
		calls.append({"name": player_name, "path": path, "volume_db": volume_db})
		var player := AudioStreamPlayer.new()
		player.name = player_name
		player.volume_db = volume_db
		player.stream = AudioStreamGenerator.new()
		parent.add_child(player)
		return player


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Stage4Host.new()
	get_root().add_child(host)
	var factory := RecordingFactory.new()
	var audio: Object = GameAudio.new()
	audio.owner_node = host
	audio.player_factory = factory
	audio.battle_bgm_rng.seed = 404404
	audio.battle_bgm_rng_ready = true

	_expect(audio._get_required_bgm_stream_paths().is_empty(), "Stage 4 general setup should not prewarm the whole combat pool")
	_expect(audio.prime_stage_bgm(4), "Stage 4 loading should prepare one shared-pool track")
	var prepared_name: String = audio.get_prepared_bgm_name()
	_expect(not prepared_name.is_empty(), "Stage 4 prime should retain the selected choice for battle start")
	_expect(factory.calls.size() == 1, "Stage 4 prime should materialize exactly one player")
	_expect(audio.primed_bgm_volumes.is_empty(), "selection prewarm should not use silent playback volume state")
	_expect(audio.stage4_bgm == null and audio.stage4_phase2_bgm == null, "removed Stage 4-specific player seams should remain empty")
	_expect(audio.get_current_bgm_name().is_empty(), "Stage 4 prime should not claim current playback state")
	_expect(audio.play_stage_bgm(4), "Stage 4 should play the prepared shared-pool choice")
	_expect(audio.get_current_bgm_name() == prepared_name, "Stage 4 should consume its exact prepared choice")
	var rng_state_before: int = audio.battle_bgm_rng.state
	_expect(audio.play_stage4_phase2_bgm(), "Stage 4 phase-2 seam should keep the current shared-pool track")
	_expect(audio.get_current_bgm_name() == prepared_name, "Stage 4 phase-2 seam should not replace or restart the track")
	_expect(audio.battle_bgm_rng.state == rng_state_before, "Stage 4 phase-2 seam should not select another pool member")
	_expect(not audio.play_bgm("stage4_phase2"), "removed Stage 4-specific key should remain a warning-free no-op")
	_expect(audio.get_current_bgm_name() == prepared_name, "missing Stage 4-specific key should not disturb the current pool track")

	audio.stop_bgm()
	_expect(audio.set_bgm_muted(true), "Stage 4 BGM mute should remain available")
	_expect(audio.prime_stage_bgm(4), "muted Stage 4 should still prepare one pool choice")
	var muted_name: String = audio.get_prepared_bgm_name()
	_expect(audio.play_stage_bgm(4), "muted Stage 4 should remember the prepared choice")
	var muted_player: AudioStreamPlayer = audio._get_bgm_player(muted_name)
	_expect(muted_player != null and not muted_player.playing, "muted Stage 4 should not start audio")
	_expect(not audio.toggle_bgm(), "Stage 4 unmute should restore the remembered track")
	_expect(muted_player != null and muted_player.playing, "Stage 4 unmute should resume the remembered track")

	audio.stop_bgm()
	_clear_audio_children(host)
	audio = null
	factory = null
	host.free()
	for _frame_index: int in range(8):
		await process_frame

	if _failures.is_empty():
		print("stage4_bgm_prime_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _clear_audio_children(parent: Node) -> void:
	for child: Node in parent.get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stop()
			player.stream = null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
