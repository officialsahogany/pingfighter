extends SceneTree

const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentMapGenerator := preload(
	"res://scripts/tower_ascent/tower_ascent_map_generator.gd"
)
const TowerNodeBgmAudio := preload(
	"res://scripts/audio/tower_node_bgm_audio.gd"
)

# expect-zero-object-leaks

var _failures: Array[String] = []
var _real_host: Node = null
var _real_audio: Object = null
var _real_track_index := 0
var _real_track_started := false
var _cleanup_frames_remaining := -1


class FakeTrack:
	extends RefCounted

	var bgm_id := ""
	var playing := false

	func _init(value: String) -> void:
		bgm_id = value


class FakeGameAudio:
	extends RefCounted

	var players: Dictionary = {}
	var prewarm_ids: Array[String] = []
	var play_ids: Array[String] = []
	var stop_calls := 0
	var current_bgm_id := ""

	func prewarm_bgm(bgm_id: String) -> bool:
		prewarm_ids.append(bgm_id)
		if not players.has(bgm_id):
			players[bgm_id] = FakeTrack.new(bgm_id)
		return true

	func play_bgm(bgm_id: String) -> bool:
		if not players.has(bgm_id):
			return false
		if not current_bgm_id.is_empty() and current_bgm_id != bgm_id:
			(players[current_bgm_id] as FakeTrack).playing = false
		current_bgm_id = bgm_id
		(players[bgm_id] as FakeTrack).playing = true
		play_ids.append(bgm_id)
		return true

	func stop_bgm() -> void:
		if not current_bgm_id.is_empty() and players.has(current_bgm_id):
			(players[current_bgm_id] as FakeTrack).playing = false
		current_bgm_id = ""
		stop_calls += 1

	func get_player(bgm_id: String) -> FakeTrack:
		return players.get(bgm_id, null) as FakeTrack


class FakeRuntimePerkState:
	extends RefCounted

	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass

	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pass

	func _resume_skill_cooldowns_for_choice() -> void:
		pass

	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		pass


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var selected_character_type := "smasher"
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


func _init() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_catalog_and_asset_contract()
	_verify_production_lifecycle_and_rng_isolation()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if not _failures.is_empty():
		_finish(1)
		return
	_real_host = Node.new()
	_real_host.name = "TowerNodeBgmSmokeHost"
	get_root().add_child(_real_host)
	_real_audio = GameAudio.new()
	_real_audio.owner_node = _real_host


func _process(_delta: float) -> bool:
	if _cleanup_frames_remaining >= 0:
		_cleanup_frames_remaining -= 1
		if _cleanup_frames_remaining <= 0:
			if _failures.is_empty():
				print("tower_node_bgm_lifecycle_smoke: ok")
				quit(0)
			else:
				for failure in _failures:
					push_error(failure)
				quit(1)
			return true
		return false
	if _real_audio == null:
		_finish(1)
		return true
	if _real_track_index >= TowerNodeBgmAudio.BGM_IDS.size():
		_real_audio.stop_bgm()
		_real_host.queue_free()
		_real_audio = null
		_real_host = null
		_cleanup_frames_remaining = 8
		return false
	var bgm_id: String = TowerNodeBgmAudio.BGM_IDS[_real_track_index]
	if not _real_track_started:
		_verify_real_track_start(bgm_id)
		_real_track_started = true
		return false
	var player: AudioStreamPlayer = _real_audio.tower_node_bgm_audio.get_player(bgm_id)
	_expect(player != null and player.playing, "%s must remain live for a rendered frame" % bgm_id)
	_real_audio.stop_bgm()
	_expect(player != null and not player.playing, "%s must stop through the shared BGM owner" % bgm_id)
	_real_track_index += 1
	_real_track_started = false
	return false


func _verify_catalog_and_asset_contract() -> void:
	_expect(TowerNodeBgmAudio.BGM_IDS.size() == 3, "tower node BGM catalog must expose exactly three tracks")
	var lengths: Dictionary = {}
	for bgm_id: String in TowerNodeBgmAudio.BGM_IDS:
		var spec: Dictionary = TowerNodeBgmAudio.BGM_SPECS.get(bgm_id, {})
		var path := str(spec.get("path", ""))
		_expect(path.ends_with(".ogg"), "%s must route an OGG asset" % bgm_id)
		_expect(not path.ends_with(".wav"), "%s must not route the source WAV" % bgm_id)
		_expect(is_equal_approx(float(spec.get("gain", 0.0)), 0.9), "%s must match the Stage 1 reference gain" % bgm_id)
		var file := FileAccess.open(path, FileAccess.READ)
		_expect(file != null, "%s source asset must exist" % bgm_id)
		if file == null:
			continue
		var magic := file.get_buffer(4).get_string_from_ascii()
		var length := file.get_length()
		_expect(magic == "OggS", "%s must have an Ogg container header" % bgm_id)
		_expect(length > 1000000, "%s must contain materialized audio, not a pointer" % bgm_id)
		lengths[length] = true
	_expect(lengths.size() == 3, "the three tower node BGM assets must be distinct encodes")


func _verify_production_lifecycle_and_rng_isolation() -> void:
	var first := _start_seeded_flow(1123)
	var second := _start_seeded_flow(9917)
	var first_flow: Object = first.get("flow", null)
	var second_flow: Object = second.get("flow", null)
	var first_audio: FakeGameAudio = first.get("audio", null) as FakeGameAudio
	var second_audio: FakeGameAudio = second.get("audio", null) as FakeGameAudio
	if first_flow == null or second_flow == null or first_audio == null or second_audio == null:
		return
	_expect(
		first.get("gameplay_rng_state", {}) == second.get("gameplay_rng_state", {}),
		"different presentation RNG seeds must not advance or perturb gameplay RNG"
	)
	_expect(
		first.get("presentation_rng_state", 0) != second.get("presentation_rng_state", 0),
		"presentation RNG seeds must remain independent state streams"
	)

	var first_bgm_id := str(first.get("bgm_id", ""))
	var first_player: FakeTrack = first_audio.get_player(first_bgm_id)
	_expect(first_audio.prewarm_ids.size() == 1, "combat victory prepare must prewarm one selected track")
	_expect(first_audio.play_ids.size() == 1, "battle-to-map begin must start one selected track")
	_expect(first_audio.stop_calls == 0, "node-map begin must not stop the selected track")

	var noncombat_id := _find_noncombat_node_with_outgoing_route(first_flow)
	_expect(not noncombat_id.is_empty(), "fixture map must expose a routed noncombat node")
	if not noncombat_id.is_empty():
		first_flow.set("_selected_target_id", noncombat_id)
		first_flow.call("_complete_map_transition")
		_expect(first_flow.get_phase_name() == "NODE_MODAL", "production arrival must enter the NPC node modal")
		_expect(first_audio.play_ids.size() == 1, "map-to-NPC arrival must not restart BGM")
		_expect(first_audio.stop_calls == 0, "map-to-NPC arrival must not stop BGM")
		_expect(first_audio.get_player(first_bgm_id) == first_player, "NPC arrival must retain the identical stream player")
		var returned_to_map := bool(first_flow.call("_enter_route_aim"))
		_expect(returned_to_map, "NPC node fixture must return to the route map")
		_expect(first_audio.play_ids.size() == 1, "NPC-to-map return must not restart BGM")
		_expect(first_audio.get_player(first_bgm_id) == first_player, "NPC-to-map return must retain player identity")

	var combat_id := _find_outgoing_combat_node(first_flow)
	_expect(not combat_id.is_empty(), "NPC return fixture must expose a routed combat node")
	if not combat_id.is_empty():
		first_flow.set("_selected_target_id", combat_id)
		first_flow.call("_complete_map_transition")
	_expect(first_audio.stop_calls == 1, "production combat arrival must stop tower node BGM")
	_expect(
		str(first_flow.get_tower_node_bgm_debug_state().get("selected_bgm_id", "")) == first_bgm_id,
		"combat stop must retain the old id only for failed-arrival recovery"
	)
	var second_context := {
		"current_stage": 2,
		"map_seed": 771331,
		"registry": first.get("registry", null),
	}
	_expect(first_flow.prepare_vertical_slice_combat(first.get("owner", null), second_context), "post-combat map re-entry must prepare")
	_expect(first_audio.prewarm_ids.size() == 2, "post-combat map re-entry must reroll and prewarm again")
	_expect(first_flow.begin_vertical_slice(first.get("owner", null), Callable(), second_context), "post-combat map re-entry must begin")
	_expect(first_audio.play_ids.size() == 2, "post-combat map re-entry must start the newly selected cycle")
	first_flow.call("_finish_vertical_slice", {})

	second_flow.call("_finish_vertical_slice", {})
	_expect(second_audio.stop_calls == 1, "run exit must stop tower node BGM exactly once")
	_expect(str(second_flow.get_tower_node_bgm_debug_state().get("selected_bgm_id", "")).is_empty(), "run exit must clear the selected track")
	second_flow.call("_finish_vertical_slice", {})
	_expect(second_audio.stop_calls == 1, "repeated run-exit cleanup must be idempotent")


func _start_seeded_flow(presentation_seed: int) -> Dictionary:
	var audio := FakeGameAudio.new()
	var registry := FakeRegistry.new()
	registry.instances = {
		"game_audio": audio,
		"runtime_perk_state": FakeRuntimePerkState.new(),
	}
	var owner := FakeOwner.new()
	var flow := TowerAscentFlowOwner.new()
	flow.set_tower_node_bgm_presentation_rng_seed_for_tests(presentation_seed)
	var context := {
		"current_stage": 1,
		"map_seed": 771331,
		"registry": registry,
	}
	_expect(flow.prepare_vertical_slice_combat(owner, context), "production tower flow must prepare after combat")
	_expect(audio.play_ids.is_empty(), "prewarm must not start audible node BGM")
	_expect(flow.begin_vertical_slice(owner, Callable(), context), "production tower flow must begin the node map")
	var debug: Dictionary = flow.get_tower_node_bgm_debug_state()
	return {
		"flow": flow,
		"audio": audio,
		"registry": registry,
		"owner": owner,
		"bgm_id": str(debug.get("selected_bgm_id", "")),
		"presentation_rng_state": int(debug.get("presentation_rng_state", 0)),
		"gameplay_rng_state": flow.get_training_gameplay_rng_state_for_tests(),
	}


func _find_noncombat_node_with_outgoing_route(flow: Object) -> String:
	for node: Dictionary in flow.get_graph_nodes():
		var node_id := str(node.get("id", ""))
		if (
			str(node.get("kind", "")) in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS
			and not node_id.is_empty()
			and not (flow.call("_outgoing_target_ids", node_id) as Array[String]).is_empty()
		):
			return node_id
	return ""


func _find_outgoing_combat_node(flow: Object) -> String:
	var current_id := str(flow.get("_current_node_id"))
	var outgoing_ids: Array[String] = flow.call("_outgoing_target_ids", current_id)
	for node: Dictionary in flow.get_graph_nodes():
		if (
			outgoing_ids.has(str(node.get("id", "")))
			and str(node.get("kind", "")) not in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS
		):
			return str(node.get("id", ""))
	return ""


func _verify_real_track_start(bgm_id: String) -> void:
	var spec: Dictionary = TowerNodeBgmAudio.BGM_SPECS.get(bgm_id, {})
	var source_stream: AudioStream = ProjectResourceLoader.load_audio_stream(str(spec.get("path", "")))
	_expect(source_stream != null, "%s must load through ProjectResourceLoader" % bgm_id)
	_expect(_real_audio.prewarm_bgm(bgm_id), "%s must prewarm through real GameAudio" % bgm_id)
	var player: AudioStreamPlayer = _real_audio.tower_node_bgm_audio.get_player(bgm_id)
	_expect(player != null and player.stream != null, "%s must materialize a real player" % bgm_id)
	if player == null or player.stream == null:
		return
	_expect(player.bus == "BGM", "%s must reuse the shared BGM bus" % bgm_id)
	_expect(player.stream is AudioStreamOggVorbis, "%s must decode as AudioStreamOggVorbis" % bgm_id)
	_expect(player.stream != source_stream, "%s loop mutation must use a duplicate stream" % bgm_id)
	if player.stream is AudioStreamOggVorbis:
		_expect((player.stream as AudioStreamOggVorbis).loop, "%s duplicate stream must loop" % bgm_id)
	_expect(_real_audio.play_bgm(bgm_id), "%s must invoke real GameAudio playback" % bgm_id)
	_expect(_real_audio.get_current_bgm_name() == bgm_id, "%s must own current BGM state" % bgm_id)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish(exit_code: int) -> void:
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	for failure in _failures:
		push_error(failure)
	quit(exit_code)
