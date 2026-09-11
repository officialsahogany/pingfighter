extends SceneTree

## 사운드작업2: 패배 스팅어(보스 결승점 → 라운드 점수판) + 층 소개 앰비언트(노드 지도 새 층 공개).
## 등록/실물 로드, 득점 경계 라우팅, 실 GameAudio 배타 재생, 생산 층 공개 경로의 1회 발화를 봉인한다.

const SharedAudio := preload("res://scripts/audio/shared_stage_feedback_audio.gd")
const UiAudio := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const Manifest := preload("res://scripts/audio/game_audio_setup_manifest.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Factory := preload("res://scripts/audio/game_audio_player_factory.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const ScoreController := preload("res://scripts/core/match_score_event_controller.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

const MATCH_DEFEAT_PATH := "res://assets/sounds/match_defeat_stinger.wav"
const FLOOR_REVEAL_PATH := "res://assets/sounds/tower_floor_reveal.wav"
const TICK_SEC := 1.0 / 72.0

var _failures: Array[String] = []


class FakeAudio:
	extends RefCounted
	var counts: Dictionary = {}
	func hit(cue: String) -> void:
		counts[cue] = int(counts.get(cue, 0)) + 1
	func count(cue: String) -> int:
		return int(counts.get(cue, 0))
	func play_stage_clear_gong() -> void: hit("gong")
	func play_round_victory() -> void: hit("victory")
	func play_round_defeat() -> void: hit("defeat")
	func play_round_set() -> void: hit("set")
	func play_match_defeat() -> void: hit("match_defeat")
	func play_tower_floor_reveal() -> void: hit("floor_reveal")


## 새 메서드가 없는 오디오 오너(온라인/구형 페이크)는 기존 실점 큐로 폴백해야 한다.
class LegacyAudio:
	extends RefCounted
	var counts: Dictionary = {}
	func hit(cue: String) -> void:
		counts[cue] = int(counts.get(cue, 0)) + 1
	func count(cue: String) -> int:
		return int(counts.get(cue, 0))
	func play_round_defeat() -> void: hit("defeat")
	func play_round_set() -> void: hit("set")


class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key, null)
	func get_cached_instance(key: String) -> Object: return get_instance(key)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_registration_and_assets()
	_verify_score_boundary_routing()
	_verify_real_exclusive_playback()
	_verify_new_run_floor_reveal_fires_once()
	_verify_post_combat_floor_reveal_fires_once()
	if _failures.is_empty():
		print("match_defeat_floor_reveal_audio_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _verify_registration_and_assets() -> void:
	var shared := SharedAudio.new()
	_expect(shared.get_primary_cue_ids().has("match_defeat_stinger"), "match_defeat_stinger must be a shared primary (round-result) cue")
	_expect(str(shared.get_spec("match_defeat_stinger").get("path", "")) == MATCH_DEFEAT_PATH, "match_defeat_stinger path")
	_expect(shared.get_primary_prewarm_stream_paths().has(MATCH_DEFEAT_PATH), "match_defeat_stinger must prewarm with the stage primary group")
	var ui := UiAudio.new()
	_expect(ui.get_cue_ids().has("tower_floor_reveal"), "tower_floor_reveal must be a UI cue")
	_expect(str(ui.get_spec("tower_floor_reveal").get("path", "")) == FLOOR_REVEAL_PATH, "tower_floor_reveal path")
	_expect(Manifest.get_stream_paths(Manifest.new(), 0).has(FLOOR_REVEAL_PATH), "tower_floor_reveal must prewarm at step 0")
	_expect(Manifest.get_stream_paths(Manifest.new(), 5).has(MATCH_DEFEAT_PATH), "match_defeat_stinger must prewarm at step 5")
	for path: String in [MATCH_DEFEAT_PATH, FLOOR_REVEAL_PATH]:
		_expect(FileAccess.file_exists(path), "asset present " + path)
		_expect(Loader.get_wav_intake_issue(path) == "", "intake issue " + path + ": " + Loader.get_wav_intake_issue(path))
		var stream := Loader.load_audio_stream(path) as AudioStreamWAV
		_expect(stream != null, "real WAV must load " + path)
		if stream != null:
			_expect(stream.stereo and stream.mix_rate == 48000 and stream.format == AudioStreamWAV.FORMAT_16_BITS, "canonical 48k stereo PCM16 " + path)
			_expect(stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "one-shot " + path)
			_expect(stream.get_length() > 3.0 and stream.get_length() < 4.5, "expected 3.5~3.9s length " + path)


func _verify_score_boundary_routing() -> void:
	var controller := ScoreController.new()
	var final_defeat := FakeAudio.new()
	controller.call("_play_score_audio", "boss", {"match_finished": true}, {"audio": final_defeat})
	_expect(final_defeat.count("match_defeat") == 1 and final_defeat.count("defeat") == 0 and final_defeat.count("set") == 0 and final_defeat.count("gong") == 0, "boss match-winning point must play only the match-defeat stinger")
	var ordinary_defeat := FakeAudio.new()
	controller.call("_play_score_audio", "boss", {"match_finished": false}, {"audio": ordinary_defeat})
	_expect(ordinary_defeat.count("defeat") == 1 and ordinary_defeat.count("match_defeat") == 0, "ordinary boss points must keep the round-defeat cue")
	var player_final := FakeAudio.new()
	controller.call("_play_score_audio", "player", {"match_finished": true}, {"audio": player_final})
	_expect(player_final.count("gong") == 1 and player_final.count("match_defeat") == 0, "player stage clear must remain the gong only")
	var player_point := FakeAudio.new()
	controller.call("_play_score_audio", "player", {"match_finished": false}, {"audio": player_point})
	_expect(player_point.count("victory") == 1 and player_point.count("match_defeat") == 0, "ordinary player points must keep the round-victory cue")
	var legacy := LegacyAudio.new()
	controller.call("_play_score_audio", "boss", {"match_finished": true}, {"audio": legacy})
	_expect(legacy.count("defeat") == 1 and legacy.count("set") == 0, "audio owners without play_match_defeat must fall back to round-defeat")


func _verify_real_exclusive_playback() -> void:
	var host := Node.new()
	root.add_child(host)
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.player_factory = Factory.new()
	audio._setup_smasher_skill_sfx()
	audio._setup_stage_feedback_sfx()
	var stinger: AudioStreamPlayer = audio.match_defeat_stinger_sfx
	_expect(stinger != null and stinger.stream is AudioStreamWAV, "production setup must create the match-defeat player with its WAV")
	if stinger != null and stinger.stream != null and audio.round_defeat_sfx != null and audio.round_set_sfx != null:
		_expect(is_equal_approx(stinger.volume_db, SharedAudio.MATCH_DEFEAT_STINGER_GAIN_DB), "authored gain")
		_expect(audio._get_sfx_players().has(stinger), "match-defeat player must join the SFX bus projection")
		audio.play_round_defeat()
		_expect(audio.round_defeat_sfx.playing and not stinger.playing, "ordinary defeat must not start the stinger")
		audio.play_match_defeat()
		_expect(stinger.playing and not audio.round_defeat_sfx.playing, "match defeat must replace the ordinary defeat cue")
		audio.play_round_set()
		_expect(audio.round_set_sfx.playing and not stinger.playing, "a later round-result cue must stop the stinger (exclusive group)")
		audio.play_match_defeat()
		audio.play_stage_clear_gong()
		_expect(audio.stage_clear_gong_sfx.playing and not stinger.playing, "the gong must stop the stinger too")
	for child in host.get_children():
		child.queue_free()
	audio = null
	host.queue_free()


func _verify_new_run_floor_reveal_fires_once() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var audio := FakeAudio.new()
	var registry := Registry.new()
	registry.entries = {"game_audio": audio}
	var flow := TowerAscentFlowOwner.new()
	var context := {"registry": registry, "run_id": "snd2-new-run", "map_seed": 83521}
	_expect(flow.prepare_new_run_map(null, context), "new-run fixture must prepare")
	_expect(flow.begin_new_run_map(null, Callable(), context), "new-run fixture must enter the first map")
	_expect(audio.count("floor_reveal") == 0, "arming the floor-1 title must not play the cue yet")
	flow.set_map_overlay_fade_progress_for_qa(0.0)
	flow.call("_mark_new_run_map_visible")
	_expect(audio.count("floor_reveal") == 0, "blackout must reject both title visibility and the cue")
	flow.set_map_overlay_fade_progress_for_qa(1.0)
	flow.call("_mark_new_run_map_visible")
	_expect(bool(flow.get_floor_reveal_visual_model().get("active", false)), "uncovered map must start the title")
	_expect(audio.count("floor_reveal") == 1, "the cue must fire on the frame the floor intro becomes visible")
	flow.call("_mark_new_run_map_visible")
	flow.call("_mark_new_run_map_visible")
	for _tick in range(ceili(TowerAscentTuning.TEMP_MAP_FLOOR_REVEAL_SEC / TICK_SEC) + 4):
		flow.update_selective(TICK_SEC)
		flow.call("_mark_new_run_map_visible")
	_expect(not flow.is_floor_reveal_pending(), "the title must retire after its window")
	_expect(audio.count("floor_reveal") == 1, "re-marking visibility and ticking through the window must never replay the cue")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()


func _verify_post_combat_floor_reveal_fires_once() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var audio := FakeAudio.new()
	var registry := Registry.new()
	registry.entries = {"game_audio": audio}
	var flow := TowerAscentFlowOwner.new()
	_expect(flow.begin_vertical_slice(null, Callable(), {"registry": registry, "run_id": "snd2-post-combat", "map_seed": 83521}), "post-combat fixture must begin")
	var revealed := int(flow.export_snapshot().get("run_progress", {}).get("revealed_floor", 0))
	var target_id := _target_or_promote_above_floor(flow, revealed)
	_expect(not target_id.is_empty(), "fixture must expose a newly opened floor")
	if target_id.is_empty():
		TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
		return
	flow.call("_resolve_route_target", target_id)
	_expect(flow.is_floor_reveal_pending() and audio.count("floor_reveal") == 0, "queueing the reveal must not play the cue before the map is visible")
	var guard_ticks := 0
	while not bool(flow.get_floor_reveal_visual_model().get("active", false)) and guard_ticks < 120:
		flow.update_selective(TICK_SEC)
		guard_ticks += 1
	_expect(guard_ticks < 120, "reveal must begin after the map becomes visible")
	_expect(audio.count("floor_reveal") == 1, "the post-combat floor intro must fire the cue exactly once when it appears")
	for _tick in range(ceili(TowerAscentTuning.TEMP_MAP_FLOOR_REVEAL_SEC / TICK_SEC) + 4):
		flow.update_selective(TICK_SEC)
	_expect(not flow.is_floor_reveal_pending(), "the post-combat title must retire")
	_expect(audio.count("floor_reveal") == 1, "ticking through and past the window must not replay the cue")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()


func _target_or_promote_above_floor(flow: Object, revealed_floor: int) -> String:
	for target_id in flow.get_route_target_ids():
		if _node_floor(flow, target_id) > revealed_floor:
			return target_id
	var targets: Array[String] = flow.get_route_target_ids()
	if not targets.is_empty():
		var target_id := targets[0]
		var node_by_id: Dictionary = flow.get("_graph_node_by_id")
		var node_value: Variant = node_by_id.get(target_id, null)
		if node_value is Dictionary:
			(node_value as Dictionary)["segment_floor"] = revealed_floor + 1
			return target_id
	return ""


func _node_floor(flow: Object, node_id: String) -> int:
	for node_variant in flow.get_graph_nodes():
		if not (node_variant is Dictionary):
			continue
		var node := node_variant as Dictionary
		if str(node.get("id", "")) == node_id:
			return int(node.get("segment_floor", node.get("floor", 0)))
	return 0
