extends SceneTree

# expect-zero-object-leaks

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const Stage4MapState := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const BattleBootWarmupSampleLabels := preload("res://scripts/core/battle_boot_warmup_sample_labels.gd")

const SILENT_STAGE_IDS := [2, 3, 4, 5, 6, 7]
const REMOVED_BGM_IDS := [
	"stage2",
	"stage2_alt",
	"stage3",
	"stage4",
	"stage4_phase2",
	"stage5",
	"stage6",
	"stage7",
]

var _failures: Array[String] = []


class StageHost:
	extends Node

	var current_stage := 1


class DestructionProbe:
	extends RefCounted

	var start_count := 0

	func start_destruction_animation(_reason: String = "") -> bool:
		start_count += 1
		return true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := StageHost.new()
	get_root().add_child(host)
	var audio: Object = GameAudio.new()
	audio.owner_node = host

	_verify_catalog_and_warmup_contract(audio)
	await _verify_stage1_control_and_stage2_transition(audio, host)
	_verify_silent_stage_routes(audio, host)
	_verify_stage4_phase2_trigger_seam(audio)
	_verify_missing_key_and_mute_no_ops(audio)

	audio.stop_bgm()
	var stage1_player: AudioStreamPlayer = audio.stage1_bgm
	if stage1_player != null:
		stage1_player.stream = null
	audio = null
	host.free()
	for _frame_index: int in range(8):
		await process_frame

	if _failures.is_empty():
		print("stage2_bgm_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_catalog_and_warmup_contract(audio: Object) -> void:
	var catalog: Object = audio.get("stage_bgm_audio")
	_expect(catalog.get_bgm_ids() == ["stage1"], "only the retained Stage 1 BGM should remain registered")
	_expect(GameAudio.BGM_SETUP_STEP_COUNT == 2, "BGM setup should contain Stage 1 plus the shared mute-state finalize step")
	_expect(BattleBootWarmupSampleLabels.get_bgm_setup_sample_label(0) == "bgm_00_stage1", "BGM warmup step 0 should retain Stage 1")
	_expect(BattleBootWarmupSampleLabels.get_bgm_setup_sample_label(1) == "bgm_01_finalize", "BGM warmup step 1 should finalize without priming removed streams")
	for bgm_id: String in REMOVED_BGM_IDS:
		_expect(catalog.get_spec(bgm_id).is_empty(), "%s should be absent from the stage BGM registry" % bgm_id)
		_expect(catalog.get_stream_path(bgm_id).is_empty(), "%s should not retain a reserved stream path" % bgm_id)
		_expect(audio._ensure_bgm_player(bgm_id) == null, "%s should not create a player for an unregistered key" % bgm_id)


func _verify_stage1_control_and_stage2_transition(audio: Object, host: StageHost) -> void:
	host.current_stage = 1
	var catalog: Object = audio.get("stage_bgm_audio")
	var stage1_path: String = str(catalog.get_stream_path("stage1"))
	_expect(not stage1_path.is_empty(), "Stage 1 should retain its registered stream path")
	_expect(audio._get_required_bgm_stream_paths() == [stage1_path], "Stage 1 boot should retain its required BGM stream")
	_expect(audio.play_stage_bgm(1), "Stage 1 control track should play through the production facade")
	await process_frame
	var stage1_player: AudioStreamPlayer = audio.stage1_bgm
	_expect(stage1_player != null and stage1_player.stream != null, "Stage 1 should retain a real BGM player")
	_expect(stage1_player != null and stage1_player.playing, "Stage 1 control track should be playing before the silent-stage transition")
	_expect(audio.get_current_bgm_name() == "stage1", "Stage 1 should own current BGM state before transition")

	host.current_stage = 2
	_expect(not audio.play_stage_bgm(2), "Stage 2 entry should be an intentional silent no-op")
	_expect(audio.get_current_bgm_name().is_empty(), "Stage 2 entry should clear the previous Stage 1 ownership")
	_expect(stage1_player != null and not stage1_player.playing, "Stage 2 entry should stop the previous Stage 1 track")


func _verify_silent_stage_routes(audio: Object, host: StageHost) -> void:
	for stage_id: int in SILENT_STAGE_IDS:
		host.current_stage = stage_id
		_expect(audio._get_required_bgm_stream_paths().is_empty(), "Stage %d boot should not prewarm a removed BGM stream" % stage_id)
		_expect(not audio.prime_stage_bgm(stage_id), "Stage %d prime should be a silent no-op" % stage_id)
		_expect(audio.get_current_bgm_name().is_empty(), "Stage %d prime should not claim BGM state" % stage_id)
		_expect(not audio.play_stage_bgm(stage_id), "Stage %d entry should be a silent no-op" % stage_id)
		_expect(not audio.play_stage_bgm(stage_id), "Stage %d restart should remain a silent no-op" % stage_id)
		_expect(audio.get_current_bgm_name().is_empty(), "Stage %d entry/restart should remain silent" % stage_id)


func _verify_stage4_phase2_trigger_seam(audio: Object) -> void:
	var map_state := Stage4MapState.new()
	var destruction := DestructionProbe.new()
	var started: bool = map_state.start_destruction_animation(
		"silent_bgm_contract",
		{
			"audio": audio,
			"stage4_temple_destruction_event": destruction,
		}
	)
	_expect(started and destruction.start_count == 1, "Stage 4 destruction should still traverse its production trigger seam")
	_expect(bool(map_state.get_draw_context().get("stage4_phase2_bgm_started", false)), "Stage 4 phase-2 trigger state should remain preserved")
	_expect(audio.get_current_bgm_name().is_empty(), "Stage 4 phase-2 trigger should remain silent while its key is unregistered")
	_expect(audio.stage4_phase2_bgm == null, "Stage 4 phase-2 trigger should not create a placeholder player")
	_expect(not audio.play_stage4_phase2_bgm(), "Stage 4 phase-2 compatibility seam should also fail closed")


func _verify_missing_key_and_mute_no_ops(audio: Object) -> void:
	_expect(not audio.play_bgm("unregistered_stage_bgm"), "an unregistered BGM key should be a warning-free no-op")
	_expect(audio.get_current_bgm_name().is_empty(), "an unregistered BGM key should not claim playback state")
	_expect(audio.set_bgm_muted(true), "BGM mute should remain harmless during the silent period")
	_expect(audio.is_bgm_muted(), "BGM mute state should still persist while stages are silent")
	_expect(not audio.play_stage_bgm(7), "muted Stage 7 should remain a silent no-op")
	_expect(not audio.toggle_bgm(), "unmuting should return the disabled state without trying to resume a removed track")
	_expect(not audio.is_bgm_muted(), "BGM mute toggle should restore the unmuted setting")
	_expect(audio.get_current_bgm_name().is_empty(), "unmuting should not resurrect a removed track")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
