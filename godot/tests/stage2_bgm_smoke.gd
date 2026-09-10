extends SceneTree

# expect-zero-object-leaks

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const BattleBootWarmupSampleLabels := preload("res://scripts/core/battle_boot_warmup_sample_labels.gd")
const Stage4MapState := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const StageBgmAudio := preload("res://scripts/audio/stage_bgm_audio.gd")
# The seal pins the boundary independently; reading DEEP_STAGE_MIN here would
# make the branch follow the very constant under test.
const EXPECTED_DEEP_STAGE_MIN := 8

const REMOVED_STAGE_SPECIFIC_IDS := [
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

	var current_stage := 2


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


class DestructionProbe:
	extends RefCounted

	var start_count := 0

	func start_destruction_animation(_reason: String) -> bool:
		start_count += 1
		return true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := StageHost.new()
	get_root().add_child(host)
	var factory := RecordingFactory.new()
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.player_factory = factory
	audio.battle_bgm_rng.seed = 220831
	audio.battle_bgm_rng_ready = true

	_verify_catalog_and_warmup_contract(audio, factory)
	_verify_every_stage_uses_shared_pool(audio, host, factory)
	_verify_stage4_phase2_keeps_track(audio, host)
	_verify_missing_key_and_mute_contract(audio, host)

	audio.stop_bgm()
	_clear_audio_children(host)
	audio = null
	factory = null
	host.free()
	for _frame_index: int in range(6):
		await process_frame

	if _failures.is_empty():
		print("stage2_bgm_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_catalog_and_warmup_contract(audio: Object, factory: RecordingFactory) -> void:
	var catalog: Object = audio.get("stage_bgm_audio")
	_expect(catalog.get_bgm_ids().size() == 27, "combat BGM catalog should register 23 shared tracks plus the 4 late-floor tracks")
	_expect(GameAudio.BGM_SETUP_STEP_COUNT == 1, "general BGM setup should only finalize mute state")
	_expect(BattleBootWarmupSampleLabels.get_bgm_setup_sample_label(0) == "bgm_00_finalize", "general BGM setup label should not imply an eager track load")
	_expect(audio._get_required_bgm_stream_paths().is_empty(), "general audio setup must not project any of the 27 combat paths")
	audio._setup_bgm_players()
	_expect(factory.calls.is_empty(), "general BGM setup must not create any combat player")
	for bgm_id: String in REMOVED_STAGE_SPECIFIC_IDS:
		_expect(catalog.get_spec(bgm_id).is_empty(), "%s should remain absent from the shared catalog" % bgm_id)
		_expect(audio._ensure_bgm_player(bgm_id) == null, "%s should fail closed without a placeholder player" % bgm_id)


func _verify_every_stage_uses_shared_pool(audio: Object, host: StageHost, factory: RecordingFactory) -> void:
	var catalog: Object = audio.get("stage_bgm_audio")
	var shared_pool: Array[String] = catalog.get_stage_pool(1)
	_expect(StageBgmAudio.DEEP_STAGE_MIN == EXPECTED_DEEP_STAGE_MIN, "production must keep the late-floor boundary at stage %d" % EXPECTED_DEEP_STAGE_MIN)
	for stage_id: int in range(1, 9):
		host.current_stage = stage_id
		audio.stop_bgm()
		var calls_before := factory.calls.size()
		_expect(audio.prime_stage_bgm(stage_id), "Stage %d should prepare a shared combat BGM" % stage_id)
		var prepared_name: String = audio.get_prepared_bgm_name()
		var stage_pool: Array[String] = catalog.get_stage_pool(stage_id)
		_expect(stage_pool.has(prepared_name), "Stage %d prepared choice should belong to that stage's own pool" % stage_id)
		if stage_id < EXPECTED_DEEP_STAGE_MIN:
			_expect(stage_pool == shared_pool, "Stage %d should still draw from the shared pool" % stage_id)
		else:
			_expect(stage_pool != shared_pool, "Stage %d should draw from the late-floor pool instead" % stage_id)
		_expect(factory.calls.size() <= calls_before + 1, "Stage %d should materialize at most one selected player" % stage_id)
		_expect(audio.get_current_bgm_name().is_empty(), "Stage %d prewarm should not start playback" % stage_id)
		_expect(audio.play_stage_bgm(stage_id), "Stage %d should play its prepared shared-pool choice" % stage_id)
		_expect(audio.get_current_bgm_name() == prepared_name, "Stage %d should consume the exact prepared choice" % stage_id)
		audio.stop_bgm()


func _verify_stage4_phase2_keeps_track(audio: Object, host: StageHost) -> void:
	host.current_stage = 4
	_expect(audio.prime_stage_bgm(4), "Stage 4 should prepare a shared-pool track")
	_expect(audio.play_stage_bgm(4), "Stage 4 should start its prepared shared-pool track")
	var original_name: String = audio.get_current_bgm_name()
	var rng_state_before: int = audio.battle_bgm_rng.state
	var map_state := Stage4MapState.new()
	var destruction := DestructionProbe.new()
	var started: bool = map_state.start_destruction_animation(
		"shared_pool_phase2",
		{
			"audio": audio,
			"stage4_temple_destruction_event": destruction,
		}
	)
	_expect(started and destruction.start_count == 1, "Stage 4 destruction should retain its production trigger seam")
	_expect(bool(map_state.get_draw_context().get("stage4_phase2_bgm_started", false)), "Stage 4 should latch its phase transition once")
	_expect(audio.get_current_bgm_name() == original_name, "Stage 4 phase 2 should keep the current combat track")
	_expect(audio.battle_bgm_rng.state == rng_state_before, "Stage 4 phase 2 should not consume another random choice")
	_expect(audio.play_stage4_phase2_bgm(), "Stage 4 compatibility seam should report the retained current track")
	_expect(audio.get_current_bgm_name() == original_name, "Stage 4 compatibility seam should not restart or replace the track")
	audio.stop_bgm()


func _verify_missing_key_and_mute_contract(audio: Object, host: StageHost) -> void:
	_expect(not audio.play_bgm("unregistered_stage_bgm"), "an unregistered BGM key should be a warning-free no-op")
	_expect(audio.get_current_bgm_name().is_empty(), "an unregistered BGM key should not claim playback state")
	_expect(audio.set_bgm_muted(true), "BGM mute should remain available before combat selection")
	host.current_stage = 7
	_expect(audio.prime_stage_bgm(7), "muted Stage 7 should still prepare one pool member")
	var selected_name: String = audio.get_prepared_bgm_name()
	_expect(audio.play_stage_bgm(7), "muted Stage 7 should remember its prepared combat track")
	var selected_player: AudioStreamPlayer = audio._get_bgm_player(selected_name)
	_expect(selected_player != null and not selected_player.playing, "muted combat entry should not start the selected player")
	_expect(not audio.toggle_bgm(), "unmuting should restore the remembered combat track")
	_expect(selected_player != null and selected_player.playing, "unmuting should resume the selected combat track")
	audio.stop_bgm()


func _clear_audio_children(parent: Node) -> void:
	for child: Node in parent.get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stop()
			player.stream = null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
