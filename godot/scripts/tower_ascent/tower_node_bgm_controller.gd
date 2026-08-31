extends RefCounted

const TowerNodeBgmAudio := preload("res://scripts/audio/tower_node_bgm_audio.gd")

var _presentation_rng := RandomNumberGenerator.new()
var _presentation_rng_ready := false
var _selected_bgm_id := ""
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
	var candidates: Array[String] = TowerNodeBgmAudio.BGM_IDS
	var selected_index := _presentation_rng.randi_range(0, candidates.size() - 1)
	_selected_bgm_id = candidates[selected_index]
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


func reset(game_audio: Object = null) -> void:
	stop_for_run_exit(game_audio)
	_selection_count = 0
	_start_count = 0
	_stop_count = 0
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
	}


func _stop_playback(game_audio: Object) -> void:
	if not _playing:
		return
	if game_audio != null and game_audio.has_method("stop_bgm"):
		game_audio.call("stop_bgm")
	_stop_count += 1
	_playing = false
