extends RefCounted

const UiFeedback := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const PlayerFactory := preload("res://scripts/audio/game_audio_player_factory.gd")
const StreamPolicy := preload("res://scripts/audio/main_menu_audio_stream_policy.gd")
var _feedback := UiFeedback.new()


func setup(host: Node) -> void:
	teardown()
	StreamPolicy.ensure_bus("SFX", 0.7)
	var factory := PlayerFactory.new()
	for cue_id: String in ["ui_button_hover", "ui_button_click", "ui_back", "ui_move"]:
		var spec: Dictionary = _feedback.get_spec(cue_id)
		var player := factory.create(host, str(spec.player_name), str(spec.path), float(spec.gain_db))
		player.bus = "SFX"
		_feedback.set_player(cue_id, player)


func teardown() -> void:
	for player in _feedback.get_sfx_bus_players():
		if is_instance_valid(player):
			player.stop()
			player.queue_free()
	for cue_id: String in ["ui_button_hover", "ui_button_click", "ui_back", "ui_move"]:
		_feedback.set_player(cue_id, null)


func play_ui_button_hover() -> void:
	_feedback.play_cue("ui_button_hover")


func play_ui_button_click() -> void:
	_feedback.play_cue("ui_button_click")


func play_ui_back() -> void:
	_feedback.play_cue("ui_back")


func play_ui_move() -> void:
	_feedback.play_cue("ui_move")
