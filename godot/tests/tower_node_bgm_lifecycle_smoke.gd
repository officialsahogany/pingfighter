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
const TowerNodeBgmController := preload(
	"res://scripts/tower_ascent/tower_node_bgm_controller.gd"
)
const PREFETCH_SEED := 51007
const PREFETCH_WAIT_MSEC := 10000
const EXPECTED_BGM_GAINS := {
	"tower_node_moonlit_mountains": 0.8,
	"tower_node_moonlit_silk_road": 0.8,
}

# expect-zero-object-leaks

var _failures: Array[String] = []
var _real_host: Node = null
var _real_audio: Object = null
var _real_track_index := 0
var _real_track_started := false
var _cleanup_frames_remaining := -1
var _prefetch_verified := false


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

	func seed_previous_bgm(bgm_id: String) -> FakeTrack:
		var track := FakeTrack.new(bgm_id)
		track.playing = true
		players[bgm_id] = track
		current_bgm_id = bgm_id
		return track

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


class LivePrefetchAudio:
	extends RefCounted

	var owner_node: Node = null
	var prewarm_ids: Array[String] = []

	func prewarm_bgm(bgm_id: String) -> bool:
		prewarm_ids.append(bgm_id)
		return true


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
	if not _prefetch_verified:
		# The live-host guard needs an in-tree node, so this leg runs on the first frame.
		_prefetch_verified = true
		_verify_next_track_prefetch()
		return false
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
	_expect(TowerNodeBgmAudio.BGM_IDS.size() == 6, "tower node BGM catalog must expose exactly six tracks")
	var lengths: Dictionary = {}
	for bgm_id: String in TowerNodeBgmAudio.BGM_IDS:
		var spec: Dictionary = TowerNodeBgmAudio.BGM_SPECS.get(bgm_id, {})
		var path := str(spec.get("path", ""))
		var expected_gain := float(EXPECTED_BGM_GAINS.get(bgm_id, 0.9))
		_expect(path.ends_with(".ogg"), "%s must route an OGG asset" % bgm_id)
		_expect(not path.ends_with(".wav"), "%s must not route the source WAV" % bgm_id)
		_expect(is_equal_approx(float(spec.get("gain", 0.0)), expected_gain), "%s must retain its authored playback gain" % bgm_id)
		var file := FileAccess.open(path, FileAccess.READ)
		_expect(file != null, "%s source asset must exist" % bgm_id)
		if file == null:
			continue
		var magic := file.get_buffer(4).get_string_from_ascii()
		var length := file.get_length()
		_expect(magic == "OggS", "%s must have an Ogg container header" % bgm_id)
		_expect(length > 1000000, "%s must contain materialized audio, not a pointer" % bgm_id)
		lengths[length] = true
	_expect(lengths.size() == 6, "the six tower node BGM assets must be distinct encodes")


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
	var first_previous_player: FakeTrack = first.get("previous_player", null) as FakeTrack
	_expect(first_audio.prewarm_ids.size() == 1, "combat victory prepare must prewarm one selected track")
	_expect(first_audio.play_ids.is_empty(), "battle-to-route begin must not start tower node BGM")
	_expect(first_flow.get_phase_name() == "ROUTE_AIM", "battle-to-route begin must enter the launch screen")
	_expect(
		first_previous_player != null
		and first_previous_player.playing
		and first_audio.current_bgm_id == str(first.get("previous_bgm_id", "")),
		"the previous battle BGM must remain live throughout route-launch entry"
	)
	_expect(
		int(first_flow.get_tower_node_bgm_debug_state().get("start_count", -1)) == 0,
		"route-launch entry must leave the prepared node BGM start count at zero"
	)

	var noncombat_id := _find_route_target(first_flow, true)
	_expect(not noncombat_id.is_empty(), "fixture map must expose a routed noncombat node")
	if not noncombat_id.is_empty():
		_drive_target_hit_to_map_transition(
			first_flow,
			first_audio,
			noncombat_id,
			first_previous_player
		)
		_expect(first_audio.play_ids.size() == 1, "route-to-map transition must start one selected track")
		_expect(first_audio.current_bgm_id == first_bgm_id, "node-map entry must replace the previous battle BGM")
		_expect(first_previous_player != null and not first_previous_player.playing, "node-map entry must stop the retained previous BGM")
		_expect(first_player != null and first_player.playing, "node-map entry must start the prewarmed node BGM player")
		_expect(
			int(first_flow.get_tower_node_bgm_debug_state().get("start_count", -1)) == 1,
			"the first route-to-map transition must increment the node BGM start count once"
		)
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
		_drive_target_hit_to_map_transition(first_flow, first_audio, combat_id, null, false)
		_expect(first_audio.play_ids.size() == 1, "NPC-to-map route transition must retain the playing node BGM")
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
	_expect(first_flow.begin_vertical_slice(first.get("owner", null), Callable(), second_context), "post-combat route re-entry must begin")
	_expect(first_audio.play_ids.size() == 1, "post-combat route re-entry must not start the newly selected cycle early")
	var second_cycle_target_id := _first_route_target_id(first_flow)
	_expect(not second_cycle_target_id.is_empty(), "post-combat route re-entry must expose a target")
	if not second_cycle_target_id.is_empty():
		_drive_target_hit_to_map_transition(first_flow, first_audio, second_cycle_target_id)
	_expect(first_audio.play_ids.size() == 2, "post-combat route-to-map transition must start the newly selected cycle")
	first_flow.call("_finish_vertical_slice", {})

	var second_target_id := _first_route_target_id(second_flow)
	_expect(not second_target_id.is_empty(), "run-exit fixture must expose a route target")
	if not second_target_id.is_empty():
		_drive_target_hit_to_map_transition(
			second_flow,
			second_audio,
			second_target_id,
			second.get("previous_player", null) as FakeTrack
		)
	second_flow.call("_finish_vertical_slice", {})
	_expect(second_audio.stop_calls == 1, "run exit must stop tower node BGM exactly once")
	_expect(str(second_flow.get_tower_node_bgm_debug_state().get("selected_bgm_id", "")).is_empty(), "run exit must clear the selected track")
	second_flow.call("_finish_vertical_slice", {})
	_expect(second_audio.stop_calls == 1, "repeated run-exit cleanup must be idempotent")


func _start_seeded_flow(presentation_seed: int) -> Dictionary:
	var audio := FakeGameAudio.new()
	var previous_bgm_id := "previous_battle_bgm_%d" % presentation_seed
	var previous_player := audio.seed_previous_bgm(previous_bgm_id)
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
		"previous_bgm_id": previous_bgm_id,
		"previous_player": previous_player,
		"presentation_rng_state": int(debug.get("presentation_rng_state", 0)),
		"gameplay_rng_state": flow.get_training_gameplay_rng_state_for_tests(),
	}


func _find_route_target(flow: Object, require_noncombat: bool) -> String:
	for target: Dictionary in flow.get_route_aim_targets():
		var target_id := str(target.get("id", ""))
		var node: Dictionary = flow.call("_get_node", target_id)
		var is_noncombat := (
			str(node.get("kind", "")) in TowerAscentMapGenerator.NONCOMBAT_NODE_KINDS
		)
		if not target_id.is_empty() and is_noncombat == require_noncombat:
			return target_id
	return ""


func _first_route_target_id(flow: Object) -> String:
	var targets: Array[Dictionary] = flow.get_route_aim_targets()
	return str(targets.front().get("id", "")) if not targets.is_empty() else ""


func _drive_target_hit_to_map_transition(
	flow: Object,
	audio: FakeGameAudio,
	target_id: String,
	previous_player: FakeTrack = null,
	physical_launch: bool = true
) -> void:
	var target_index := -1
	var targets: Array[Dictionary] = flow.get_route_aim_targets()
	for index in range(targets.size()):
		if str(targets[index].get("id", "")) == target_id:
			target_index = index
			break
	_expect(target_index >= 0, "production route target must be present before launch")
	if target_index < 0:
		return
	if physical_launch:
		flow.debug_launch_at_target(target_index)
	else:
		_expect(
			bool(flow.call("_begin_route_target_arrival_flash", target_id)),
			"production arrival boundary must accept the selected route target"
		)
	for _frame in range(360):
		flow.update_selective(1.0 / 60.0)
		if flow.is_route_arrival_flash_active():
			break
	_expect(flow.is_route_arrival_flash_active(), "production route launch must physically hit its target")
	_expect(flow.get_phase_name() == "ROUTE_AIM", "target flash must remain on the route-launch screen")
	if previous_player != null:
		_expect(
			previous_player.playing and audio.play_ids.is_empty(),
			"the previous BGM must survive flight and target-flash frames"
		)
	var flash_snapshot: Dictionary = flow.get_route_arrival_flash_debug_snapshot()
	var remaining := (
		float(flash_snapshot.get("duration_sec", 1.0))
		- float(flash_snapshot.get("elapsed_sec", 0.0))
	)
	flow.update_selective(maxf(0.0, remaining) + 0.001)
	_expect(flow.get_phase_name() == "MAP_TRANSITION", "target-flash completion must enter the node map transition")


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


func _verify_next_track_prefetch() -> void:
	# 10/05 live: tower.prepare.bgm read a raw 4-6 MB OGG inside the victory
	# physics frame (29-251 ms). Live GameAudio prefetches the next draw instead.
	var reference := RandomNumberGenerator.new()
	reference.seed = PREFETCH_SEED
	var draws: Array[String] = []
	for _index in range(3):
		draws.append(TowerNodeBgmAudio.BGM_IDS[reference.randi_range(0, TowerNodeBgmAudio.BGM_IDS.size() - 1)])
	var host := Node.new()
	host.name = "TowerNodeBgmPrefetchHost"
	get_root().add_child(host)
	var live := LivePrefetchAudio.new()
	live.owner_node = host
	var controller := TowerNodeBgmController.new()
	controller.set_presentation_rng_seed_for_tests(PREFETCH_SEED)
	controller.prepare_after_combat(live)
	var state: Dictionary = controller.get_debug_state()
	_expect(live.prewarm_ids.size() == 1 and live.prewarm_ids[0] == draws[0], "first victory prepares the first draw")
	_expect(str(state.get("next_bgm_id", "")) == draws[1] and int(state.get("prefetch_request_count", 0)) == 1, "a victory draws and requests the next track")
	_expect(_wait_for_prefetched_stream(draws[1]), "the audio worker publishes the next track before its victory")
	controller.prepare_after_combat(live)
	state = controller.get_debug_state()
	_expect(live.prewarm_ids.size() == 2 and live.prewarm_ids[1] == draws[1], "the next victory prepares the prefetched draw")
	_expect(int(state.get("prefetch_hit_count", 0)) == 1, "the next victory collects the prefetched stream instead of reading it")
	_expect(str(state.get("next_bgm_id", "")) == draws[2], "the next victory prefetches the following draw")
	_expect(_wait_for_prefetched_stream(draws[2]), "the following draw also completes on the worker")
	controller.reset(live)
	state = controller.get_debug_state()
	_expect(str(state.get("next_bgm_id", "x")).is_empty() and str(state.get("prefetch_path", "x")).is_empty(), "run reset drops the pending next track")
	var detached := FakeGameAudio.new()
	var plain := TowerNodeBgmController.new()
	plain.set_presentation_rng_seed_for_tests(PREFETCH_SEED)
	plain.prepare_after_combat(detached)
	plain.prepare_after_combat(detached)
	_expect(
		detached.prewarm_ids.size() == 2 and detached.prewarm_ids[0] == draws[0] and detached.prewarm_ids[1] == draws[1]
			and int(plain.get_debug_state().get("prefetch_request_count", -1)) == 0,
		"reverse leg: detached audio keeps the same draw order without prefetch"
	)
	host.free()


func _wait_for_prefetched_stream(bgm_id: String) -> bool:
	var path := str((TowerNodeBgmAudio.BGM_SPECS.get(bgm_id, {}) as Dictionary).get("path", ""))
	var deadline := Time.get_ticks_msec() + PREFETCH_WAIT_MSEC
	while not bool(ProjectResourceLoader.poll_audio_stream_threaded_batch(path).get("done", false)):
		if Time.get_ticks_msec() > deadline:
			return false
		OS.delay_msec(5)
	return ProjectResourceLoader.get_cached_audio_stream(path) != null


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
