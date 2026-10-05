extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TowerNodeBgmAudio := preload("res://scripts/audio/tower_node_bgm_audio.gd")

var _presentation_rng := RandomNumberGenerator.new()
var _presentation_rng_ready := false
var _selected_bgm_id := ""
# The next track is drawn one victory early (same draw order) and streamed by the
# loader's audio worker, so a victory collects it instead of reading a raw 4-6 MB
# OGG inside that physics frame (10/05 live: tower.prepare.bgm 29-251 ms).
var _next_bgm_id := ""
var _prefetch_path := ""
var _prefetch_request_count := 0
var _prefetch_hit_count := 0
var _prepared := false
var _playing := false
var _selection_count := 0
var _start_count := 0
var _stop_count := 0
var _last_prepare_result: Dictionary = {}


func prepare_after_combat(game_audio: Object) -> Dictionary:
	if not _presentation_rng_ready:
		_presentation_rng.randomize()
		_presentation_rng_ready = true
	var prefetched := not _next_bgm_id.is_empty()
	_selected_bgm_id = _next_bgm_id if prefetched else _draw_bgm_id()
	_next_bgm_id = ""
	_finish_prefetch()
	if prefetched and ProjectResourceLoader.get_cached_audio_stream(_bgm_path(_selected_bgm_id)) != null:
		_prefetch_hit_count += 1
	_selection_count += 1
	_prepared = false
	_playing = false
	if game_audio == null:
		_last_prepare_result = {
			"accepted": false,
			"reason": "missing_game_audio",
			"bgm_id": _selected_bgm_id,
		}
		return _last_prepare_result.duplicate(true)
	if not game_audio.has_method("prewarm_bgm"):
		_last_prepare_result = {
			"accepted": false,
			"reason": "missing_prewarm_contract",
			"bgm_id": _selected_bgm_id,
		}
		return _last_prepare_result.duplicate(true)
	_prepared = bool(game_audio.call("prewarm_bgm", _selected_bgm_id))
	_last_prepare_result = {
		"accepted": _prepared,
		"reason": "prepared" if _prepared else "stream_unavailable",
		"bgm_id": _selected_bgm_id,
	}
	_prefetch_next_track(game_audio)
	return _last_prepare_result.duplicate(true)


func start_node_map(game_audio: Object) -> bool:
	# Map <-> NPC transitions may route this method more than once in future.
	# The live player is retained verbatim: no seek, restart, or reselection.
	if _playing:
		return true
	if not _prepared or _selected_bgm_id.is_empty():
		return false
	if game_audio == null or not game_audio.has_method("play_bgm"):
		return false
	if not bool(game_audio.call("play_bgm", _selected_bgm_id)):
		return false
	_playing = true
	_start_count += 1
	return true


func stop_for_combat(game_audio: Object) -> void:
	_stop_playback(game_audio)


func resume_after_failed_combat_arrival(game_audio: Object) -> bool:
	return start_node_map(game_audio)


func stop_for_run_exit(game_audio: Object) -> void:
	_stop_playback(game_audio)
	_selected_bgm_id = ""
	_prepared = false
	_cancel_prefetch()


func reset(game_audio: Object = null) -> void:
	stop_for_run_exit(game_audio)
	_selection_count = 0
	_start_count = 0
	_stop_count = 0
	_prefetch_request_count = 0
	_prefetch_hit_count = 0
	_last_prepare_result.clear()


func set_presentation_rng_seed_for_tests(seed_value: int) -> void:
	_presentation_rng.seed = seed_value
	_presentation_rng_ready = true


func get_debug_state() -> Dictionary:
	return {
		"selected_bgm_id": _selected_bgm_id,
		"prepared": _prepared,
		"playing": _playing,
		"selection_count": _selection_count,
		"start_count": _start_count,
		"stop_count": _stop_count,
		"presentation_rng_seed": _presentation_rng.seed,
		"presentation_rng_state": _presentation_rng.state,
		"last_prepare_result": _last_prepare_result.duplicate(true),
		"next_bgm_id": _next_bgm_id,
		"prefetch_path": _prefetch_path,
		"prefetch_request_count": _prefetch_request_count,
		"prefetch_hit_count": _prefetch_hit_count,
	}


func _draw_bgm_id() -> String:
	var candidates: Array[String] = TowerNodeBgmAudio.BGM_IDS
	return candidates[_presentation_rng.randi_range(0, candidates.size() - 1)]


func _bgm_path(bgm_id: String) -> String:
	var spec: Variant = TowerNodeBgmAudio.BGM_SPECS.get(bgm_id, {})
	return str((spec as Dictionary).get("path", "")) if spec is Dictionary else ""


func _prefetch_next_track(game_audio: Object) -> void:
	# Only the live GameAudio, whose host node owns the players, consumes the
	# loader cache. Detached fixtures keep the draw-at-victory order unchanged.
	var host: Variant = game_audio.get("owner_node") if game_audio != null else null
	if not (host is Node) or not is_instance_valid(host) or not (host as Node).is_inside_tree():
		return
	_next_bgm_id = _draw_bgm_id()
	var path := _bgm_path(_next_bgm_id)
	if path.is_empty():
		return
	_prefetch_request_count += 1
	if bool(ProjectResourceLoader.request_audio_stream_threaded_batch(path).get("done", false)):
		return
	_prefetch_path = path
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and not tree.process_frame.is_connected(_pump_prefetch):
		tree.process_frame.connect(_pump_prefetch)


func _pump_prefetch() -> void:
	if _prefetch_path.is_empty() or bool(ProjectResourceLoader.poll_audio_stream_threaded_batch(_prefetch_path).get("done", false)):
		_prefetch_path = ""
		_stop_prefetch_pump()


func _finish_prefetch() -> void:
	# One non-blocking collection at the victory; an unfinished worker read is
	# released and the existing synchronous prepare still loads the track.
	if _prefetch_path.is_empty():
		return
	var path := _prefetch_path
	_prefetch_path = ""
	_stop_prefetch_pump()
	if not bool(ProjectResourceLoader.poll_audio_stream_threaded_batch(path).get("done", false)):
		var release_paths: Array[String] = [path]
		ProjectResourceLoader.release_audio_stream_threaded_batch(release_paths)


func _cancel_prefetch() -> void:
	_next_bgm_id = ""
	if _prefetch_path.is_empty():
		return
	var release_paths: Array[String] = [_prefetch_path]
	_prefetch_path = ""
	_stop_prefetch_pump()
	ProjectResourceLoader.release_audio_stream_threaded_batch(release_paths)


func _stop_prefetch_pump() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.process_frame.is_connected(_pump_prefetch):
		tree.process_frame.disconnect(_pump_prefetch)


func _stop_playback(game_audio: Object) -> void:
	if not _playing:
		return
	if game_audio != null and game_audio.has_method("stop_bgm"):
		game_audio.call("stop_bgm")
	_stop_count += 1
	_playing = false
