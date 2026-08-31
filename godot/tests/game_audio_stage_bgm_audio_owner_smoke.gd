extends SceneTree

# expect-zero-object-leaks

const OWNER_PATH := "res://scripts/audio/stage_bgm_audio.gd"
const FACADE_PATH := "res://scripts/audio/game_audio.gd"
const GameAudio := preload(FACADE_PATH)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const TRACK_ORDER := [
	"stage1",
]
const EXPECTED_SPECS := {
	"stage1": ["Stage1Bgm", "res://assets/bgm/stage1_shamanic_bell_rite_bgm.wav", 0.9],
}

var _failures: Array[String] = []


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


class RecordingCreator:
	extends RefCounted

	var parent: Node = null
	var calls: Array[Dictionary] = []

	func create(player_name: String, path: String, gain: float) -> AudioStreamPlayer:
		calls.append({"name": player_name, "path": path, "gain": gain})
		var player := AudioStreamPlayer.new()
		player.name = player_name
		player.volume_db = linear_to_db(gain)
		player.stream = AudioStreamGenerator.new()
		parent.add_child(player)
		return player


class StageHost:
	extends Node

	var current_stage := 4


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_owner_boundary()
	if FileAccess.file_exists(OWNER_PATH):
		await _verify_catalog_and_cache()
		await _verify_production_facade()
		await _verify_real_stream_contract()

	if _failures.is_empty():
		print("game_audio_stage_bgm_audio_owner_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_owner_boundary() -> void:
	_expect(FileAccess.file_exists(OWNER_PATH), "stage BGM tracks should have a focused audio owner")
	if not FileAccess.file_exists(OWNER_PATH):
		return
	var facade_source := FileAccess.get_file_as_string(FACADE_PATH)
	var owner_source := FileAccess.get_file_as_string(OWNER_PATH)
	_expect(facade_source.contains("StageBgmAudio"), "GameAudio should preload the stage BGM owner")
	_expect(facade_source.contains("stage_bgm_audio.get_required_stream_paths"), "stage BGM prewarm projection should delegate")
	_expect(facade_source.contains("stage_bgm_audio.create_and_cache_player"), "stage BGM creation/cache should delegate")
	_expect(facade_source.contains("stage_bgm_audio.get_players()"), "stage BGM bus projection should delegate")
	_expect(not facade_source.contains("res://assets/bgm/"), "GameAudio should not retain stage BGM path literals")
	_expect(not facade_source.contains('player_factory.create(owner_node, "Stage1Bgm"'), "GameAudio should not create named stage BGM players directly")
	_expect(owner_source.contains("const BGM_SPECS"), "focused owner should own the complete stage BGM catalog")
	_expect(not owner_source.contains("func play_"), "focused owner should not absorb BGM playback policy")
	_expect(not owner_source.contains("func prime_"), "focused owner should not absorb BGM prime policy")
	_expect(not owner_source.contains("RandomNumberGenerator"), "focused owner should not absorb stage selection RNG")
	_expect(not owner_source.contains("BgmMuteState"), "focused owner should not absorb shared mute state")
	_expect(not owner_source.contains("AudioServer"), "focused owner should not absorb BGM bus volume policy")
	_expect(not owner_source.contains("loop_mode"), "focused owner should not mutate cached stream loop state")


func _verify_catalog_and_cache() -> void:
	var owner: Object = _new_owner()
	_expect(owner.get_bgm_ids() == TRACK_ORDER, "stage BGM catalog order should remain stable")
	_expect(owner.get_stage_pool(1) == ["stage1"], "Stage 1 should retain its single-track pool")
	for legacy_id: String in owner.get_stage_pool(2):
		_expect(owner.get_spec(legacy_id).is_empty(), "removed Stage 2 pool ids must fail closed to silence")
	for silent_stage: int in [4, 5, 6, 7]:
		_expect(owner.get_stage_pool(silent_stage).is_empty(), "removed stages should expose no BGM pools")
	_expect(owner.get_stage_pool(3).is_empty(), "fixed-track stages should not invent random-selection pools")
	for bgm_id: String in TRACK_ORDER:
		var expected: Array = EXPECTED_SPECS[bgm_id]
		var spec: Dictionary = owner.get_spec(bgm_id)
		_expect(str(spec.get("player_name", "")) == expected[0], "%s should retain its player name" % bgm_id)
		_expect(str(spec.get("path", "")) == expected[1], "%s should retain its stream path" % bgm_id)
		_expect(is_equal_approx(float(spec.get("gain", -1.0)), float(expected[2])), "%s should retain authored linear gain" % bgm_id)
		_expect(ProjectResourceLoader.load_audio_stream(str(expected[1])) != null, "%s should load its authored stream" % bgm_id)
	_expect(owner.get_spec("missing").is_empty(), "unknown stage BGM ids should fail closed")

	var host := Node.new()
	get_root().add_child(host)
	var creator := RecordingCreator.new()
	creator.parent = host
	for bgm_id: String in TRACK_ORDER:
		owner.create_and_cache_player(bgm_id, Callable(creator, "create"))
	_expect(_call_names(creator.calls) == _names_for_ids(TRACK_ORDER), "stage BGM cache creation order should remain stable")
	_expect(owner.get_players() == _players_for_ids(owner, TRACK_ORDER), "stage BGM player projection should preserve catalog order")
	_expect(owner.create_and_cache_player("missing", Callable(creator, "create")) == null, "unknown stage BGM creation should fail closed")

	owner = null
	creator = null
	_clear_audio_children(host)
	host.free()
	ProjectResourceLoader.clear_caches()
	for _frame_index: int in range(4):
		await process_frame


func _verify_production_facade() -> void:
	var host := StageHost.new()
	get_root().add_child(host)
	var factory := RecordingFactory.new()
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.player_factory = factory
	audio._setup_bgm_players()
	var owner: Object = audio.get("stage_bgm_audio")
	_expect(_call_names(factory.calls) == _names_for_ids(TRACK_ORDER), "production BGM setup should preserve all-track order")
	_expect(owner.get_players() == _players_for_ids(owner, TRACK_ORDER), "production facade should use the focused BGM cache")
	_expect(audio._get_required_bgm_stream_paths() == _paths_for_ids([]), "Stage 4 boot should prewarm no removed-stage tracks")
	_expect(audio._are_all_bgm_players_ready(), "monolithic BGM setup should leave all focused players ready")

	var replacement := AudioStreamPlayer.new()
	replacement.name = "ReplacementStage4Bgm"
	replacement.stream = AudioStreamGenerator.new()
	host.add_child(replacement)
	audio.set("stage4_bgm", replacement)
	_expect(audio.get("stage4_bgm") == null and owner.get_player("stage4") == null, "removed-stage legacy seams should fail closed without absorbing players")

	audio = null
	owner = null
	factory = null
	_clear_audio_children(host)
	host.free()
	for _frame_index: int in range(4):
		await process_frame


func _verify_real_stream_contract() -> void:
	ProjectResourceLoader.clear_caches()
	var host := Node.new()
	get_root().add_child(host)
	var audio := GameAudio.new()
	audio.owner_node = host
	for bgm_id: String in TRACK_ORDER:
		var player: AudioStreamPlayer = audio._ensure_bgm_player(bgm_id)
		var expected: Array = EXPECTED_SPECS[bgm_id]
		var cached: AudioStream = ProjectResourceLoader.load_audio_stream(str(expected[1]))
		_expect(player != null and player.stream != null, "%s should retain a real stream" % bgm_id)
		_expect(player.stream != cached, "%s should duplicate its path-cached stream before loop mutation" % bgm_id)
		_expect(player.bus == "BGM", "%s should retain BGM bus routing" % bgm_id)
		_expect(is_equal_approx(player.volume_db, linear_to_db(float(expected[2]))), "%s should retain authored gain" % bgm_id)
		_expect(_is_loop_enabled(player.stream), "%s duplicate should remain loop-enabled" % bgm_id)

	_clear_audio_children(host)
	audio = null
	host.free()
	ProjectResourceLoader.clear_caches()
	for _frame_index: int in range(8):
		await process_frame


func _new_owner() -> Object:
	var script: Script = load(OWNER_PATH)
	return script.new()


func _paths_for_ids(bgm_ids: Array) -> Array[String]:
	var result: Array[String] = []
	for bgm_id: String in bgm_ids:
		result.append(str(EXPECTED_SPECS[bgm_id][1]))
	return result


func _names_for_ids(bgm_ids: Array) -> Array[String]:
	var result: Array[String] = []
	for bgm_id: String in bgm_ids:
		result.append(str(EXPECTED_SPECS[bgm_id][0]))
	return result


func _call_names(calls: Array[Dictionary]) -> Array[String]:
	var result: Array[String] = []
	for call: Dictionary in calls:
		result.append(str(call.get("name", "")))
	return result


func _players_for_ids(owner: Object, bgm_ids: Array) -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for bgm_id: String in bgm_ids:
		result.append(owner.get_player(bgm_id) as AudioStreamPlayer)
	return result


func _is_loop_enabled(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		return (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	if stream is AudioStreamMP3:
		return (stream as AudioStreamMP3).loop
	if stream is AudioStreamOggVorbis:
		return (stream as AudioStreamOggVorbis).loop
	return false


func _clear_audio_children(parent: Node) -> void:
	for child: Node in parent.get_children():
		if child is AudioStreamPlayer:
			var player := child as AudioStreamPlayer
			player.stop()
			player.stream = null


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
