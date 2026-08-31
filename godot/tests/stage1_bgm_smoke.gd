extends SceneTree

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const STAGE1_TRACK_NAME := "stage1"
const STAGE1_TRACK_PATH := "res://assets/bgm/stage1_shamanic_bell_rite_bgm.wav"

var host: Node = null
var audio: Object = null
var frame_count := 0
var cleanup_pending := false
var cleanup_frames_remaining := 0


func _init() -> void:
	if not _expect(
		ProjectResourceLoader.load_audio_stream(STAGE1_TRACK_PATH) != null,
		"Stage 1 retained BGM should load"
	):
		return
	if not _verify_cold_stage1_bgm_selection():
		return

	host = Node.new()
	get_root().add_child(host)
	audio = GameAudio.new()
	audio.owner_node = host
	audio._setup_bgm_players()
	if not _expect(audio._is_setup_complete(), "Stage 1 BGM players should set up"):
		return


func _process(_delta: float) -> bool:
	if cleanup_pending:
		cleanup_frames_remaining -= 1
		if cleanup_frames_remaining > 0:
			return false
		print("stage1_bgm_smoke: ok")
		quit(0)
		return true

	frame_count += 1
	if frame_count < 2:
		return false
	if audio == null:
		quit(1)
		return true

	if not _expect(audio.set_bgm_muted(true), "Stage 1 BGM smoke should enter muted mode"):
		return true
	if not _expect(audio.prime_stage_bgm(1), "Stage 1 BGM should prime"):
		return true
	var primed_name: String = audio.get_current_bgm_name()
	if not _expect(
		primed_name == STAGE1_TRACK_NAME,
		"Stage 1 primed BGM should be the retained single track"
	):
		return true
	if not _expect(audio.play_stage_bgm(1), "Stage 1 BGM should play"):
		return true
	var played_name: String = audio.get_current_bgm_name()
	if not _expect(
		played_name == STAGE1_TRACK_NAME,
		"Stage 1 played BGM should remain the retained single track"
	):
		return true
	if not _expect(played_name == primed_name, "Stage 1 play should reuse the primed track"):
		return true

	audio.stop_bgm()
	_clear_player(audio.stage1_bgm)
	host.queue_free()
	audio = null
	host = null
	cleanup_pending = true
	cleanup_frames_remaining = 8
	return false


func _expect(condition: bool, message: String) -> bool:
	if condition:
		return true
	push_error(message)
	quit(1)
	return false


func _verify_cold_stage1_bgm_selection() -> bool:
	var cold_host := Node.new()
	get_root().add_child(cold_host)
	var cold_audio: Object = GameAudio.new()
	cold_audio.owner_node = cold_host
	cold_audio.set_bgm_muted(true)
	if not _expect(cold_audio.prime_stage_bgm(1), "Cold Stage 1 BGM should prime"):
		return false
	var selected_name: String = cold_audio.get_current_bgm_name()
	if not _expect(
		selected_name == STAGE1_TRACK_NAME,
		"Cold Stage 1 BGM should select the retained single track"
	):
		return false
	if not _expect(
		cold_audio.stage1_bgm != null and cold_audio.stage1_bgm.stream != null,
		"Cold Stage 1 BGM selection should prepare the primary track as a candidate"
	):
		return false
	if not _expect(
		not bool(cold_audio.stage1_bgm_rng_ready),
		"single-track Stage 1 selection should not consume or seed presentation RNG"
	):
		return false
	cold_audio.stop_bgm()
	_clear_player(cold_audio.stage1_bgm)
	cold_host.queue_free()
	return true


func _clear_player(player: AudioStreamPlayer) -> void:
	if player == null:
		return
	if player.playing:
		player.stop()
	player.stream = null
