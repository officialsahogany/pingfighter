extends SceneTree

# 월담야습 FUSE 큐(2026-12-09): RMB 로 FUSE 를 걸 때 한 번 울리고, 폭발로 끝나면 멈추지 않으며,
# 폭발 없이 귀환(강제 귀환)하면 멈춘다. 참격 경로와 라운드 리셋에는 울리거나 남지 않는다.

const Support := preload("res://tests/wall_leap_test_support.gd")
const ViperSkillAudio := preload("res://scripts/audio/viper_skill_audio.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")

const FUSE_SOUND_PATH := "res://assets/sounds/viper_wall_leap_fuse_v1.wav"
const RMB := {"secondary_action_pressed": true, "secondary_action_just_pressed": true}
const LMB := {"mouse_left_pressed": true, "mouse_left_just_pressed": true}

var _support := Support.new()
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_blast_leg()
	_verify_forced_return_leg()
	_verify_direct_force_return_leg()
	_verify_slash_leg()
	_verify_reset_leg()
	_verify_cue_registration()
	await _verify_real_player_play_and_stop()
	_finish()


func _armed_fixture() -> Dictionary:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	_support.advance_frames(fixture, 16)
	return fixture


func _state(fixture: Dictionary) -> String:
	return str(fixture["runtime"].get_snapshot().get("wall_leap_raid_state", ""))


func _verify_blast_leg() -> void:
	var fixture := _armed_fixture()
	var audio: Object = fixture["audio"]
	_expect(_state(fixture) == "infiltrating", "blast leg must start from infiltrating, got %s" % _state(fixture))
	_expect(audio.fuse_count == 0, "infiltration alone must not play the FUSE cue")
	_support.route_once(fixture, RMB)
	_expect(_state(fixture) == "fuse", "RMB must arm FUSE, got %s" % _state(fixture))
	_expect(audio.fuse_count == 1, "arming FUSE must play the cue exactly once, got %d" % audio.fuse_count)
	var frames := 0
	while _state(fixture) == "fuse" and frames < 60:
		_support.advance_frames(fixture, 1)
		frames += 1
	var wall: Object = fixture["runtime"].wall_leap_state
	_expect(str(wall.last_action) == "blast", "FUSE must resolve into the blast, got %s" % str(wall.last_action))
	_expect(frames >= 41 and frames <= 43, "FUSE must last 0.70 s (41-43 ticks at 60 Hz), got %d" % frames)
	_expect(audio.blast_count == 1, "blast must play the explosion once, got %d" % audio.blast_count)
	_expect(audio.fuse_count == 1, "the FUSE cue must not replay during FUSE, got %d" % audio.fuse_count)
	_expect(audio.fuse_stop_count == 0, "a cue that ends into the blast must not be cut, got %d stops" % audio.fuse_stop_count)
	_support.advance_frames(fixture, 40)
	_expect(audio.fuse_stop_count == 0, "return/landing after a blast must not stop the finished cue")


func _verify_forced_return_leg() -> void:
	var fixture := _armed_fixture()
	var audio: Object = fixture["audio"]
	_support.route_once(fixture, RMB)
	_support.advance_frames(fixture, 10)
	_expect(_state(fixture) == "fuse" and audio.fuse_count == 1, "forced-return leg must be mid-FUSE with the cue playing")
	fixture["context"]["ball_active"] = false
	_support.advance_frames(fixture, 1)
	var wall: Object = fixture["runtime"].wall_leap_state
	_expect(_state(fixture) == "return", "ball loss mid-FUSE must force the return, got %s" % _state(fixture))
	_expect(str(wall.last_action) != "blast" and audio.blast_count == 0, "a cancelled FUSE must not blast")
	_expect(audio.fuse_stop_count == 1, "a cancelled FUSE must stop its cue exactly once, got %d" % audio.fuse_stop_count)
	_support.advance_frames(fixture, 40)
	_expect(audio.fuse_stop_count == 1, "the cancelled cue must not be stopped again after the return, got %d" % audio.fuse_stop_count)


func _verify_direct_force_return_leg() -> void:
	var fixture := _armed_fixture()
	var audio: Object = fixture["audio"]
	var wall: Object = fixture["runtime"].wall_leap_state
	_expect(wall.force_return("smoke_infiltrating", fixture["deps"]), "force_return must accept an infiltrating raid")
	_expect(audio.fuse_stop_count == 0, "a return without an armed FUSE must not stop the FUSE cue")
	fixture = _armed_fixture()
	audio = fixture["audio"]
	wall = fixture["runtime"].wall_leap_state
	_support.route_once(fixture, RMB)
	_expect(wall.force_return("smoke_fuse", {"audio": audio}), "force_return must accept an armed FUSE")
	_expect(audio.fuse_stop_count == 1, "observer force_return mid-FUSE must stop the cue, got %d" % audio.fuse_stop_count)


func _verify_slash_leg() -> void:
	var fixture := _armed_fixture()
	var audio: Object = fixture["audio"]
	_support.route_once(fixture, LMB)
	_support.advance_frames(fixture, 60)
	_expect(audio.slash_count == 1, "the slash leg must take the slash path, got %d" % audio.slash_count)
	_expect(audio.fuse_count == 0 and audio.fuse_stop_count == 0, "the slash path must neither play nor stop the FUSE cue")


func _verify_reset_leg() -> void:
	var fixture := _armed_fixture()
	var audio: Object = fixture["audio"]
	var wall: Object = fixture["runtime"].wall_leap_state
	_support.route_once(fixture, RMB)
	wall.reset()
	_expect(_state(fixture) == "idle", "round reset must idle the raid")
	_expect(not bool(wall.get("_fuse_sound_active")), "round reset must clear the FUSE cue ownership")
	_expect(not wall.force_return("after_reset", fixture["deps"]), "an idle raid must not force-return")
	_expect(audio.fuse_stop_count == 0, "a stale FUSE flag must not stop a later cue after reset")
	_expect(GameplayLoopAudioCleanup.STOP_METHODS.has("stop_viper_wall_leap_fuse"), "round-boundary cleanup must stop the FUSE cue (reset has no deps)")


func _verify_cue_registration() -> void:
	var cues := ViperSkillAudio.new()
	var spec: Dictionary = cues.get_spec("wall_leap_fuse")
	_expect(str(spec.get("path", "")) == FUSE_SOUND_PATH, "wall_leap_fuse cue must point at the accepted v1 asset")
	_expect(cues.get_cue_ids().has("wall_leap_fuse"), "wall_leap_fuse must create a player at setup")
	_expect(cues.get_prewarm_cue_ids().has("wall_leap_fuse"), "wall_leap_fuse must be prewarmed with the other Viper cues")
	_expect(ResourceLoader.exists(FUSE_SOUND_PATH), "FUSE asset must be imported")
	var stream := load(FUSE_SOUND_PATH) as AudioStream
	_expect(stream != null, "FUSE asset must load as an AudioStream")
	if stream != null:
		_expect(absf(stream.get_length() - 0.70) <= 0.01, "FUSE asset must be 0.70 s to land on the blast, got %.3f" % stream.get_length())
	var game_audio := GameAudio.new()
	_expect(game_audio.has_method("play_viper_wall_leap_fuse"), "GameAudio must expose play_viper_wall_leap_fuse")
	_expect(game_audio.has_method("stop_viper_wall_leap_fuse"), "GameAudio must expose stop_viper_wall_leap_fuse")


func _verify_real_player_play_and_stop() -> void:
	var stream := load(FUSE_SOUND_PATH) as AudioStream
	if stream == null:
		return
	var game_audio := GameAudio.new()
	var player := AudioStreamPlayer.new()
	player.stream = stream
	get_root().add_child(player)
	game_audio.viper_wall_leap_fuse_sfx = player
	game_audio.stop_viper_wall_leap_fuse()
	_expect(not player.playing, "stopping an idle FUSE player must be a no-op")
	game_audio.play_viper_wall_leap_fuse()
	_expect(player.playing, "play_viper_wall_leap_fuse must start the real player")
	_expect(is_equal_approx(player.pitch_scale, 1.0), "FUSE cue must keep pitch 1.0 so its length stays 0.70 s")
	game_audio.stop_viper_wall_leap_fuse()
	_expect(not player.playing, "stop_viper_wall_leap_fuse must stop the real player")
	# AudioServer releases the stopped playback on its next mix; quit() would otherwise leak it.
	await create_timer(0.2).timeout
	game_audio.viper_wall_leap_fuse_sfx = null
	get_root().remove_child(player)
	player.free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("wall_leap_fuse_audio_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error("wall_leap_fuse_audio_smoke: " + failure)
	quit(1)
