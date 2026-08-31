extends RefCounted

## Owns shared combat BGM selection and playback state. Battle selection uses
## an independent presentation RNG, prepares one lazy player during loading,
## and consumes that prepared choice when the battle starts.

const BgmMuteState := preload("res://scripts/audio/bgm_mute_state.gd")

var _current_bgm_name := ""
var _prepared_bgm_name := ""
var _prepared_stage := 0
var _primed_bgm_volumes: Dictionary = {}
var _bgm_muted := false
var _muted_bgm_name := ""
var _battle_bgm_rng := RandomNumberGenerator.new()
var _battle_bgm_rng_ready := false


func play_stage4_phase2_bgm(_ensure_player: Callable, get_player: Callable) -> bool:
	# Phase 2 deliberately keeps the current combat-pool track without seeking,
	# stopping, or consuming another random choice.
	if _current_bgm_name.is_empty():
		return false
	var player := _call_player(get_player, _current_bgm_name)
	return _bgm_muted or (player != null and player.playing)


func play_stage_bgm(
	stage: int,
	catalog: Object,
	ensure_player: Callable,
	get_player: Callable
) -> bool:
	if _prepared_stage != stage or _prepared_bgm_name.is_empty():
		if not prime_stage_bgm(stage, catalog, ensure_player, get_player):
			stop_bgm(get_player)
			return false
	var bgm_id := _prepared_bgm_name
	_prepared_bgm_name = ""
	_prepared_stage = 0
	var played := play_bgm(bgm_id, ensure_player, get_player)
	if not played:
		stop_bgm(get_player)
	return played


func prime_stage_bgm(
	stage: int,
	catalog: Object,
	ensure_player: Callable,
	get_player: Callable
) -> bool:
	if _prepared_stage == stage and not _prepared_bgm_name.is_empty():
		var prepared_player := _call_player(ensure_player, _prepared_bgm_name)
		return prepared_player != null and prepared_player.stream != null
	_prepared_bgm_name = ""
	_prepared_stage = 0
	var bgm_id := select_stage_bgm_name(stage, catalog, ensure_player, get_player)
	if bgm_id.is_empty():
		return false
	# Only the selected member is materialized. Do not probe or load the other 23.
	var player := _call_player(ensure_player, bgm_id)
	if player == null or player.stream == null:
		return false
	_prepared_bgm_name = bgm_id
	_prepared_stage = stage
	return true


func prime_bgm(bgm_name: String, ensure_player: Callable) -> bool:
	var player := _call_player(ensure_player, bgm_name)
	if player == null or player.stream == null:
		return false
	if _bgm_muted:
		_current_bgm_name = bgm_name
		_muted_bgm_name = bgm_name
		return true
	if player.playing:
		return true
	if not _primed_bgm_volumes.has(bgm_name):
		_primed_bgm_volumes[bgm_name] = player.volume_db
	player.volume_db = -80.0
	player.pitch_scale = 1.0
	player.play()
	_current_bgm_name = bgm_name
	return true


func play_bgm(bgm_name: String, ensure_player: Callable, get_player: Callable) -> bool:
	var player := _call_player(ensure_player, bgm_name)
	if player == null or player.stream == null:
		return false
	var target_volume_db := player.volume_db
	if _primed_bgm_volumes.has(bgm_name):
		target_volume_db = float(_primed_bgm_volumes[bgm_name])
	if _bgm_muted:
		if player.playing:
			player.stop()
		player.volume_db = target_volume_db
		_current_bgm_name = bgm_name
		_muted_bgm_name = bgm_name
		_primed_bgm_volumes.erase(bgm_name)
		return true
	if _current_bgm_name == bgm_name and player.playing:
		player.seek(0.0)
		player.volume_db = target_volume_db
		_primed_bgm_volumes.erase(bgm_name)
		return true
	stop_bgm(get_player)
	player.volume_db = target_volume_db
	player.pitch_scale = 1.0
	player.play()
	_current_bgm_name = bgm_name
	_primed_bgm_volumes.erase(bgm_name)
	return true


func stop_bgm(get_player: Callable) -> void:
	var player := _call_player(get_player, _current_bgm_name)
	if player != null and player.playing:
		player.stop()
	if _primed_bgm_volumes.has(_current_bgm_name):
		if player != null:
			player.volume_db = float(_primed_bgm_volumes[_current_bgm_name])
		_primed_bgm_volumes.erase(_current_bgm_name)
	_current_bgm_name = ""
	_muted_bgm_name = ""
	_prepared_bgm_name = ""
	_prepared_stage = 0


func toggle_bgm(
	owner_node: Node,
	ensure_player: Callable,
	get_player: Callable
) -> bool:
	return set_bgm_muted(not _bgm_muted, owner_node, ensure_player, get_player)


func set_bgm_muted(
	muted: bool,
	owner_node: Node,
	ensure_player: Callable,
	get_player: Callable
) -> bool:
	var tree := get_owner_tree(owner_node)
	if _bgm_muted == muted:
		BgmMuteState.set_muted(tree, _bgm_muted)
		return _bgm_muted
	_bgm_muted = BgmMuteState.set_muted(tree, muted)
	if _bgm_muted:
		_muted_bgm_name = _current_bgm_name
		var muted_player := _call_player(get_player, _current_bgm_name)
		if muted_player != null and muted_player.playing:
			muted_player.stop()
		if _primed_bgm_volumes.has(_current_bgm_name):
			if muted_player != null:
				muted_player.volume_db = float(_primed_bgm_volumes[_current_bgm_name])
			_primed_bgm_volumes.erase(_current_bgm_name)
		return true

	var target_bgm_name := _muted_bgm_name
	if target_bgm_name.is_empty():
		target_bgm_name = _current_bgm_name
	_muted_bgm_name = ""
	if not target_bgm_name.is_empty():
		_current_bgm_name = ""
		play_bgm(target_bgm_name, ensure_player, get_player)
	return false


func restore_bgm_muted(owner_node: Node) -> void:
	_bgm_muted = BgmMuteState.is_muted(get_owner_tree(owner_node))


func get_owner_tree(owner_node: Node) -> SceneTree:
	if owner_node != null and owner_node.is_inside_tree():
		return owner_node.get_tree()
	var main_loop := Engine.get_main_loop()
	if main_loop is SceneTree:
		return main_loop as SceneTree
	return null


func select_stage_bgm_name(
	stage: int,
	catalog: Object,
	_ensure_player: Callable,
	_get_player: Callable
) -> String:
	var candidates := get_stage_bgm_candidates(stage, catalog, Callable())
	if candidates.is_empty():
		return ""
	if not _battle_bgm_rng_ready:
		_battle_bgm_rng.randomize()
		_battle_bgm_rng_ready = true
	return candidates[_battle_bgm_rng.randi_range(0, candidates.size() - 1)]


func get_stage_bgm_candidates(stage: int, catalog: Object, _ensure_player: Callable) -> Array[String]:
	var candidates: Array[String] = []
	for bgm_name: String in _get_stage_pool(stage, catalog):
		if catalog.has_method("get_spec") and not Dictionary(catalog.get_spec(bgm_name)).is_empty():
			candidates.append(bgm_name)
	return candidates


func get_current_bgm_name() -> String:
	return _current_bgm_name


func set_current_bgm_name(value: String) -> void:
	_current_bgm_name = value


func get_prepared_bgm_name() -> String:
	return _prepared_bgm_name


func get_prepared_stage() -> int:
	return _prepared_stage


func get_primed_bgm_volumes() -> Dictionary:
	return _primed_bgm_volumes


func set_primed_bgm_volumes(value: Dictionary) -> void:
	_primed_bgm_volumes = value


func is_bgm_muted() -> bool:
	return _bgm_muted


func set_bgm_muted_state(value: bool) -> void:
	_bgm_muted = value


func get_muted_bgm_name() -> String:
	return _muted_bgm_name


func set_muted_bgm_name(value: String) -> void:
	_muted_bgm_name = value


func get_battle_bgm_rng() -> RandomNumberGenerator:
	return _battle_bgm_rng


func set_battle_bgm_rng(value: RandomNumberGenerator) -> void:
	_battle_bgm_rng = value


func is_battle_bgm_rng_ready() -> bool:
	return _battle_bgm_rng_ready


func set_battle_bgm_rng_ready(value: bool) -> void:
	_battle_bgm_rng_ready = value


func _get_stage_pool(stage: int, catalog: Object) -> Array[String]:
	if catalog == null or not catalog.has_method("get_stage_pool"):
		return []
	var values: Array = catalog.get_stage_pool(stage)
	var result: Array[String] = []
	for value: Variant in values:
		result.append(str(value))
	return result


func _call_player(callback: Callable, bgm_name: String) -> AudioStreamPlayer:
	if not callback.is_valid():
		return null
	var value: Variant = callback.call(bgm_name)
	return value as AudioStreamPlayer if value is AudioStreamPlayer else null
