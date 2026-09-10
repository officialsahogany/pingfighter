extends SceneTree

# expect-zero-object-leaks

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const StageBgmAudio := preload("res://scripts/audio/stage_bgm_audio.gd")
const TOWER_NODE_BGM_ID := "tower_node_celestial_bell_sanctuary"

var _failures: Array[String] = []


class StageHost:
	extends Node

	var current_stage := 1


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
	var host := StageHost.new()
	get_root().add_child(host)
	var factory := RecordingFactory.new()
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.player_factory = factory
	audio._setup_bgm_players()

	var catalog: Object = audio.get("stage_bgm_audio")
	var pool: Array[String] = catalog.get_stage_pool(1)
	_expect(pool.size() == 23, "Stage 1 should use the shared 23-track combat pool")
	_expect(catalog.get_stage_pool(7) == pool, "classic and tower boss stages below stage 8 should share one ordered combat pool")
	_expect(catalog.get_stage_pool(8) != pool, "stage 8 should swap off the shared pool")
	_expect(catalog.get_stage_pool(8) == StageBgmAudio.DEEP_STAGE_BGM_NAMES, "stage 8 and above should expose the declared late-floor pool")
	_expect(catalog.get_stage_pool(0).is_empty(), "non-battle stage ids should expose no combat pool")
	_expect(StageBgmAudio.ALLOW_IMMEDIATE_REPEAT, "the adopted pool policy should explicitly allow immediate repeats")
	_expect(factory.calls.is_empty(), "general audio setup must not materialize all 23 combat tracks")

	var seed_value := 240831
	var expected_rng := RandomNumberGenerator.new()
	expected_rng.seed = seed_value
	var gameplay_rng := RandomNumberGenerator.new()
	gameplay_rng.seed = 99117
	var gameplay_state_before: int = gameplay_rng.state
	audio.battle_bgm_rng.seed = seed_value
	audio.battle_bgm_rng_ready = true

	for battle_index: int in range(6):
		var expected_name: String = pool[expected_rng.randi_range(0, pool.size() - 1)]
		_expect(audio.prime_stage_bgm(1 + (battle_index % 8)), "battle %d should prewarm one pool choice" % battle_index)
		var prepared_name: String = audio.get_prepared_bgm_name()
		_expect(prepared_name == expected_name, "battle %d should consume the independent seeded presentation RNG" % battle_index)
		_expect(audio.get_current_bgm_name().is_empty(), "prewarm must not start or claim first-frame playback")
		var call_count_after_prime := factory.calls.size()
		_expect(audio.prime_stage_bgm(1 + (battle_index % 8)), "repeated loading prime should remain ready")
		_expect(factory.calls.size() == call_count_after_prime, "repeated loading prime must reuse the same one prepared player")
		_expect(audio.play_stage_bgm(1 + (battle_index % 8)), "battle %d should consume its prepared choice" % battle_index)
		_expect(audio.get_current_bgm_name() == expected_name, "battle %d should play exactly the prepared choice" % battle_index)
		audio.stop_bgm()
		_expect(audio.get_current_bgm_name().is_empty(), "battle exit should release combat BGM ownership")
	_expect(gameplay_rng.state == gameplay_state_before, "combat BGM selection must not advance gameplay RNG")

	_verify_differential_seed(pool)
	_verify_immediate_repeat_policy(audio, pool)
	_verify_tower_node_handoff(audio)
	_expect(not audio.play_bgm("unregistered_stage_bgm"), "unregistered generic BGM keys should fail closed")
	_expect(audio.get_current_bgm_name().is_empty(), "an unregistered key must not claim BGM state")

	audio.stop_bgm()
	_clear_audio_children(host)
	audio = null
	factory = null
	host.free()
	for _frame_index: int in range(6):
		await process_frame

	if _failures.is_empty():
		print("stage1_bgm_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_differential_seed(pool: Array[String]) -> void:
	var first_rng := RandomNumberGenerator.new()
	first_rng.seed = 12001
	var same_rng := RandomNumberGenerator.new()
	same_rng.seed = 12001
	var different_rng := RandomNumberGenerator.new()
	different_rng.seed = 52003
	var first_sequence: Array[String] = []
	var same_sequence: Array[String] = []
	var different_sequence: Array[String] = []
	for _index: int in range(12):
		first_sequence.append(pool[first_rng.randi_range(0, pool.size() - 1)])
		same_sequence.append(pool[same_rng.randi_range(0, pool.size() - 1)])
		different_sequence.append(pool[different_rng.randi_range(0, pool.size() - 1)])
	_expect(first_sequence == same_sequence, "identical presentation seeds should produce the same combat BGM sequence")
	_expect(first_sequence != different_sequence, "differential presentation seeds should change the combat BGM sequence")


func _verify_immediate_repeat_policy(audio: Object, pool: Array[String]) -> void:
	var repeat_seed := -1
	for candidate_seed: int in range(1, 5000):
		var probe := RandomNumberGenerator.new()
		probe.seed = candidate_seed
		if probe.randi_range(0, pool.size() - 1) == probe.randi_range(0, pool.size() - 1):
			repeat_seed = candidate_seed
			break
	_expect(repeat_seed > 0, "test fixture should find a deterministic immediate-repeat seed")
	if repeat_seed <= 0:
		return
	audio.battle_bgm_rng.seed = repeat_seed
	audio.battle_bgm_rng_ready = true
	_expect(audio.prime_stage_bgm(2), "repeat-policy first battle should prepare")
	var first_name: String = audio.get_prepared_bgm_name()
	_expect(audio.play_stage_bgm(2), "repeat-policy first battle should play")
	audio.stop_bgm()
	_expect(audio.prime_stage_bgm(3), "repeat-policy second battle should prepare")
	var second_name: String = audio.get_prepared_bgm_name()
	_expect(first_name == second_name, "immediate repeats should remain unbiased and allowed")
	audio.stop_bgm()


func _verify_tower_node_handoff(audio: Object) -> void:
	_expect(audio.play_bgm(TOWER_NODE_BGM_ID), "tower node BGM should retain its existing generic playback route")
	var node_player: AudioStreamPlayer = audio._get_bgm_player(TOWER_NODE_BGM_ID)
	_expect(node_player != null and node_player.playing, "tower node BGM should be active before combat handoff")
	audio.stop_bgm()
	_expect(node_player != null and not node_player.playing, "combat entry should stop the tower node BGM")
	_expect(audio.prime_stage_bgm(4), "tower combat should prewarm one shared-pool choice")
	var combat_name: String = audio.get_prepared_bgm_name()
	_expect(audio.play_stage_bgm(4), "tower combat should consume its prepared pool choice")
	_expect(audio.get_current_bgm_name() == combat_name, "tower combat should own the prepared combat track")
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
