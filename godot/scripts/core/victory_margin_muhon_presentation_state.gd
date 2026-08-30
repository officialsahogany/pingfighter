extends RefCounted

const PHASE_MINUS_REVEAL := "minus_reveal"
const PHASE_SCORE_BURN := "score_burn"
const PHASE_BREATH := "breath"
const PHASE_REWARD_REVEAL := "reward_reveal"

const MINUS_REVEAL_DURATION := 1.5
const SCORE_BURN_DURATION := 1.0
const BREATH_DURATION := 1.0
const REWARD_REVEAL_DURATION := 1.25
const REWARD_REVEAL_START := MINUS_REVEAL_DURATION + SCORE_BURN_DURATION + BREATH_DURATION
const TOTAL_DURATION := REWARD_REVEAL_START + REWARD_REVEAL_DURATION

var _active := false
var _elapsed := 0.0
var _player_score := 0
var _boss_score := 0
var _reward_amount := 0
var _finish_callback := Callable()
var _game_audio: Object = null
var _reward_audio_played := false
var _finish_emitted := false


func start(
	registry: Object,
	player_score: int,
	boss_score: int,
	reward_amount: int,
	finish_callback: Callable
) -> bool:
	if _active or player_score <= boss_score or reward_amount != player_score - boss_score:
		return false
	_active = true
	_elapsed = 0.0
	_player_score = player_score
	_boss_score = boss_score
	_reward_amount = reward_amount
	_finish_callback = finish_callback
	_game_audio = _get_instance(registry, "game_audio")
	_reward_audio_played = false
	_finish_emitted = false
	return true


func reset() -> void:
	_active = false
	_elapsed = 0.0
	_player_score = 0
	_boss_score = 0
	_reward_amount = 0
	_finish_callback = Callable()
	_game_audio = null
	_reward_audio_played = false
	_finish_emitted = false


func update(delta: float) -> void:
	if not _active:
		return
	_elapsed = minf(TOTAL_DURATION, _elapsed + maxf(0.0, delta))
	if _elapsed >= REWARD_REVEAL_START:
		_play_reward_audio_once()
	if _elapsed >= TOTAL_DURATION:
		_finish_once()


func handle_input(event: InputEvent) -> bool:
	if not _active or not _is_skip_press(event):
		return false
	_elapsed = TOTAL_DURATION
	_play_reward_audio_once()
	_finish_once()
	return true


func is_active() -> bool:
	return _active


func get_phase() -> String:
	if _elapsed < MINUS_REVEAL_DURATION:
		return PHASE_MINUS_REVEAL
	if _elapsed < MINUS_REVEAL_DURATION + SCORE_BURN_DURATION:
		return PHASE_SCORE_BURN
	if _elapsed < REWARD_REVEAL_START:
		return PHASE_BREATH
	return PHASE_REWARD_REVEAL


func get_phase_progress() -> float:
	match get_phase():
		PHASE_MINUS_REVEAL:
			return clampf(_elapsed / MINUS_REVEAL_DURATION, 0.0, 1.0)
		PHASE_SCORE_BURN:
			return clampf(
				(_elapsed - MINUS_REVEAL_DURATION) / SCORE_BURN_DURATION,
				0.0,
				1.0
			)
		PHASE_BREATH:
			return clampf(
				(_elapsed - MINUS_REVEAL_DURATION - SCORE_BURN_DURATION) / BREATH_DURATION,
				0.0,
				1.0
			)
		_:
			return clampf(
				(_elapsed - REWARD_REVEAL_START) / REWARD_REVEAL_DURATION,
				0.0,
				1.0
			)


func get_player_points() -> int:
	return _player_score


func get_boss_points() -> int:
	return _boss_score


func get_reward_amount() -> int:
	return _reward_amount


func get_elapsed() -> float:
	return _elapsed


func get_overlay_alpha() -> float:
	return 1.0


func get_animation_frame_time() -> float:
	return _elapsed * 60.0


func get_last_scoring_side() -> String:
	return "player"


func was_reward_audio_played() -> bool:
	return _reward_audio_played


func _play_reward_audio_once() -> void:
	if _reward_audio_played:
		return
	_reward_audio_played = true
	if _game_audio != null and _game_audio.has_method("play_starpoint_collect"):
		_game_audio.play_starpoint_collect()


func _finish_once() -> void:
	if _finish_emitted:
		return
	_finish_emitted = true
	_active = false
	var callback := _finish_callback
	_finish_callback = Callable()
	_game_audio = null
	if callback.is_valid():
		callback.call()


func _is_skip_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	return false


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)
