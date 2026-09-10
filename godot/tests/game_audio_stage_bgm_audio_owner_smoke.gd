extends SceneTree

# expect-zero-object-leaks

const OWNER_PATH := "res://scripts/audio/stage_bgm_audio.gd"
const FACADE_PATH := "res://scripts/audio/game_audio.gd"
const GameAudio := preload(FACADE_PATH)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const TRACK_ORDER := [
	"stage1",
	"battle_cheonggye_drums_v1",
	"battle_cheonggye_drums_v2",
	"battle_gut_fire",
	"battle_gut_pulse",
	"battle_gwangju_drum_spiral",
	"battle_gyeonggi_drum_frenzy_v1",
	"battle_gyeonggi_drum_frenzy_v2",
	"battle_mudang_fire_ring",
	"battle_mudang_pulse",
	"battle_gutpan_drumbeat_v1",
	"battle_gutpan_drumbeat_v2",
	"battle_gutpan_drumbeat_v3",
	"battle_gutpan_drumbeat_v5",
	"battle_gutpan_drumbeat_v6",
	"battle_gutpan_drumbeat_v7",
	"battle_gutpan_wave",
	"battle_dalgut_whirlwind",
	"battle_moonlight_chaser",
	"battle_fleeing_shadow",
	"battle_mudang_drum_rotation",
	"battle_drumbeat_rampage",
	"battle_drum_charge",
]
const EXPECTED_GAIN_OVERRIDES := {
	"battle_deep_jongsori_gyeongro": 0.9,
	"battle_deep_muyong_rhythm": 0.9,
	"battle_gutpan_drumbeat_v2": 1.0,
	"battle_moonlight_chaser": 0.6,
	"battle_mudang_drum_rotation": 0.95,
}
const REAL_STREAM_REPRESENTATIVES := [
	"stage1",
	"battle_gut_fire",
	"battle_gutpan_drumbeat_v2",
	"battle_gutpan_drumbeat_v7",
	"battle_moonlight_chaser",
	"battle_deep_jongso_buk_dapdap",
	"battle_deep_muyong_rhythm",
]
const DEEP_TRACK_ORDER := [
	"battle_deep_joseon_dalbuk_mv2",
	"battle_deep_jongso_buk_dapdap",
	"battle_deep_jongsori_gyeongro",
	"battle_deep_muyong_rhythm",
]
const DEEP_STAGE_MIN := 8
const RETIRED_TRACK_IDS := [
	"battle_fleeing_footsteps",
	"battle_gutpan_drumbeat_v4",
]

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
		await _verify_production_lazy_facade()
		await _verify_real_stream_contract()

	if _failures.is_empty():
		print("game_audio_stage_bgm_audio_owner_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _verify_owner_boundary() -> void:
	_expect(FileAccess.file_exists(OWNER_PATH), "shared combat BGM tracks should have a focused audio owner")
	if not FileAccess.file_exists(OWNER_PATH):
		return
	var facade_source := FileAccess.get_file_as_string(FACADE_PATH)
	var owner_source := FileAccess.get_file_as_string(OWNER_PATH)
	_expect(facade_source.contains("StageBgmAudio"), "GameAudio should preload the combat BGM catalog owner")
	_expect(facade_source.contains("stage_bgm_audio.get_required_stream_paths"), "general prewarm projection should delegate to the catalog")
	_expect(facade_source.contains("stage_bgm_audio.create_and_cache_player"), "lazy player creation/cache should delegate")
	_expect(facade_source.contains("stage_bgm_audio.get_players()"), "combat BGM bus projection should delegate")
	_expect(not facade_source.contains("res://assets/bgm/"), "GameAudio should not retain combat BGM path literals")
	_expect(owner_source.contains("const BATTLE_BGM_NAMES"), "focused owner should expose the shared ordered pool")
	_expect(owner_source.contains("const BGM_SPECS"), "focused owner should own the complete combat BGM catalog")
	_expect(not owner_source.contains("STAGE2_BGM_NAMES"), "stale Stage 2-specific pool names should be removed")
	_expect(not owner_source.contains("RandomNumberGenerator"), "catalog owner should not absorb presentation RNG")
	_expect(not owner_source.contains("BgmMuteState"), "catalog owner should not absorb shared mute state")
	_expect(not owner_source.contains("AudioServer"), "catalog owner should not absorb bus volume policy")
	_expect(not owner_source.contains("loop_mode"), "catalog owner should not mutate cached stream loop state")


func _verify_catalog_and_cache() -> void:
	var owner: Object = _new_owner()
	var full_catalog: Array = TRACK_ORDER.duplicate()
	full_catalog.append_array(DEEP_TRACK_ORDER)
	_expect(owner.get_bgm_ids() == full_catalog, "combat BGM catalog should expose 23 shared tracks then the stage 8+ set")
	for stage_id: int in range(1, DEEP_STAGE_MIN):
		_expect(owner.get_stage_pool(stage_id) == TRACK_ORDER, "Stage %d should expose the same shared pool" % stage_id)
	for stage_id: int in range(DEEP_STAGE_MIN, DEEP_STAGE_MIN + 3):
		_expect(owner.get_stage_pool(stage_id) == DEEP_TRACK_ORDER, "Stage %d should expose the stage 8+ pool" % stage_id)
	_expect(owner.get_stage_pool(DEEP_STAGE_MIN - 1) != owner.get_stage_pool(DEEP_STAGE_MIN), "the stage 8 boundary must actually swap pools")
	_expect(owner.get_stage_pool(0).is_empty(), "non-battle stages should expose no pool")
	for bgm_id: String in RETIRED_TRACK_IDS:
		_expect(not owner.get_bgm_ids().has(bgm_id), "%s should remain retired from random battle selection" % bgm_id)
		_expect(owner.get_spec(bgm_id).is_empty(), "%s should remain absent from the lazy stream catalog" % bgm_id)
		_expect(not FileAccess.file_exists(_expected_path(bgm_id)), "%s source asset should remain deleted" % bgm_id)
	var player_names: Dictionary = {}
	for bgm_id: String in full_catalog:
		var spec: Dictionary = owner.get_spec(bgm_id)
		var expected_path := _expected_path(bgm_id)
		var expected_gain := float(EXPECTED_GAIN_OVERRIDES.get(bgm_id, 0.8))
		var player_name := str(spec.get("player_name", ""))
		_expect(not player_name.is_empty() and not player_names.has(player_name), "%s should have a unique player name" % bgm_id)
		player_names[player_name] = true
		_expect(str(spec.get("path", "")) == expected_path, "%s should retain its normalized stream path" % bgm_id)
		_expect(is_equal_approx(float(spec.get("gain", -1.0)), expected_gain), "%s should retain its authored linear gain" % bgm_id)
		_expect(FileAccess.file_exists(expected_path), "%s source asset should exist" % bgm_id)
		var raw_stream := _load_raw_audio(expected_path)
		_expect(raw_stream != null, "%s source asset should decode" % bgm_id)
		raw_stream = null
	_expect(owner.get_spec("missing").is_empty(), "unknown combat BGM ids should fail closed")

	var host := Node.new()
	get_root().add_child(host)
	var creator := RecordingCreator.new()
	creator.parent = host
	for bgm_id: String in REAL_STREAM_REPRESENTATIVES:
		owner.create_and_cache_player(bgm_id, Callable(creator, "create"))
	_expect(creator.calls.size() == REAL_STREAM_REPRESENTATIVES.size(), "focused cache should create only explicitly requested players")
	_expect(owner.get_players().size() == REAL_STREAM_REPRESENTATIVES.size(), "player projection should include only materialized pool members")
	_expect(owner.create_and_cache_player("missing", Callable(creator, "create")) == null, "unknown combat BGM creation should fail closed")

	owner = null
	creator = null
	_clear_audio_children(host)
	host.free()
	for _frame_index: int in range(4):
		await process_frame


func _verify_production_lazy_facade() -> void:
	var host := StageHost.new()
	get_root().add_child(host)
	var factory := RecordingFactory.new()
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.player_factory = factory
	audio._setup_bgm_players()
	_expect(factory.calls.is_empty(), "production general setup should not create any of the 23 players")
	_expect(audio._get_required_bgm_stream_paths().is_empty(), "production general setup should prewarm no combat pool paths")
	_expect(audio._is_setup_complete(), "lazy combat BGM setup should complete after mute-state finalize")
	audio.battle_bgm_rng.seed = 440831
	audio.battle_bgm_rng_ready = true
	_expect(audio.prime_stage_bgm(4), "production Stage 4 loading should prepare a combat pool choice")
	var prepared_name: String = audio.get_prepared_bgm_name()
	_expect(TRACK_ORDER.has(prepared_name), "prepared production choice should belong to the shared pool")
	_expect(factory.calls.size() == 1, "production loading should materialize exactly one selected pool member")
	_expect(audio.get_current_bgm_name().is_empty(), "production loading prime should not start playback")
	_expect(audio.play_stage_bgm(4), "production play should consume the prepared choice")
	_expect(audio.get_current_bgm_name() == prepared_name, "production play should preserve the prepared choice")
	_expect(factory.calls.size() == 1, "production play should not load another pool member")
	audio.stop_bgm()

	audio = null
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
	for bgm_id: String in REAL_STREAM_REPRESENTATIVES:
		var player: AudioStreamPlayer = audio._ensure_bgm_player(bgm_id)
		var expected_path := _expected_path(bgm_id)
		var expected_gain := float(EXPECTED_GAIN_OVERRIDES.get(bgm_id, 0.8))
		var cached: AudioStream = ProjectResourceLoader.load_audio_stream(expected_path)
		_expect(player != null and player.stream != null, "%s should create a real stream player" % bgm_id)
		_expect(player.stream != cached, "%s should duplicate its path-cached stream before loop mutation" % bgm_id)
		_expect(player.bus == "BGM", "%s should route through the BGM bus" % bgm_id)
		_expect(is_equal_approx(player.volume_db, linear_to_db(expected_gain)), "%s should retain authored gain" % bgm_id)
		_expect(_is_loop_enabled(player.stream), "%s duplicate should be loop-enabled" % bgm_id)

	_clear_audio_children(host)
	audio = null
	host.free()
	ProjectResourceLoader.clear_caches()
	for _frame_index: int in range(8):
		await process_frame


func _new_owner() -> Object:
	var script: Script = load(OWNER_PATH)
	return script.new()


func _expected_path(bgm_id: String) -> String:
	if bgm_id == "stage1":
		return "res://assets/bgm/stage1_shamanic_bell_rite_bgm.ogg"
	return "res://assets/bgm/%s.ogg" % bgm_id


func _load_raw_audio(path: String) -> AudioStream:
	var global_path := ProjectSettings.globalize_path(path)
	if path.get_extension().to_lower() == "wav":
		return AudioStreamWAV.load_from_file(global_path)
	return AudioStreamOggVorbis.load_from_file(global_path)


func _is_loop_enabled(stream: AudioStream) -> bool:
	if stream is AudioStreamWAV:
		return (stream as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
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
