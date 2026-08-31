extends SceneTree

# expect-zero-object-leaks

const GameAudio := preload("res://scripts/audio/game_audio.gd")

var _failures: Array[String] = []


class Stage4Host:
	extends Node

	var current_stage := 4


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Stage4Host.new()
	get_root().add_child(host)
	var audio: Object = GameAudio.new()
	audio.owner_node = host

	_expect(audio._get_required_bgm_stream_paths().is_empty(), "Stage 4 boot should not prewarm removed primary or phase-2 streams")
	_expect(not audio.prime_stage_bgm(4), "Stage 4 BGM prime should be a silent no-op")
	_expect(audio.primed_bgm_volumes.is_empty(), "Stage 4 silent prime should not retain fake volume state")
	_expect(audio.stage4_bgm == null, "Stage 4 silent prime should not create a primary player")
	_expect(audio.stage4_phase2_bgm == null, "Stage 4 silent prime should not create a phase-2 player")
	_expect(audio.get_current_bgm_name().is_empty(), "Stage 4 silent prime should not claim current BGM state")
	_expect(not audio.play_stage_bgm(4), "Stage 4 primary play should fail closed while unregistered")
	_expect(not audio.play_stage4_phase2_bgm(), "Stage 4 phase-2 compatibility seam should fail closed while unregistered")
	_expect(not audio.play_bgm("stage4_phase2"), "Stage 4 phase-2 key seam should remain a warning-free no-op")
	_expect(audio.get_current_bgm_name().is_empty(), "Stage 4 entry and phase transition should remain silent")

	_expect(audio.set_bgm_muted(true), "Stage 4 BGM mute should remain harmless during the silent period")
	_expect(not audio.prime_stage_bgm(4), "muted Stage 4 prime should remain a silent no-op")
	_expect(not audio.toggle_bgm(), "Stage 4 unmute should not resume a removed track")
	_expect(audio.get_current_bgm_name().is_empty(), "Stage 4 unmute should leave playback state empty")

	audio = null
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


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
