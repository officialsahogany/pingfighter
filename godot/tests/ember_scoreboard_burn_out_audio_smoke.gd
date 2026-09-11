extends SceneTree

const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const UpdateDriver := preload("res://scripts/core/battle_scene_update_driver.gd")
const ScoreboardDriver := preload("res://scripts/core/battle_scene_scoreboard_update_driver.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")

class ObservedAudio:
	extends GameAudio
	var burn_out_calls := 0
	func play_ember_burn_out() -> void:
		burn_out_calls += 1
		super.play_ember_burn_out()

var failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var host := Node2D.new()
	root.add_child(host)
	var audio := ObservedAudio.new()
	var ready := false
	for _frame in range(600):
		if audio.setup_step(host):
			ready = true
			break
		await process_frame
	_expect(ready, "real GameAudio setup completes")
	var player: AudioStreamPlayer = audio.game_ui_feedback_audio.get_player("ember_panel_burn_out")
	_expect(player != null and player.stream != null, "burn-out has a loaded player")
	if player != null and player.stream != null:
		_expect(player.stream.resource_path == "res://assets/sounds/ember_panel_burn_out.wav", "replacement WAV is wired")
		_expect(player.bus == "SFX" and is_equal_approx(player.volume_db, -5.0), "SFX routing and approved gain")
		_expect(player.stream.get_length() > 1.9, "replacement stream is not empty")
		for side: String in ["player", "boss"]:
			_verify_process_path(host, audio, player, side, 7, 3)
			_verify_process_path(host, audio, player, side, 1, 1)
		_verify_process_path(host, audio, player, "player", 7, 3, false)
	player = null
	audio = null
	host.free()
	for _frame in range(8):
		await process_frame
	for failure: String in failures:
		push_error("EMBER_BURN_OUT_AUDIO_RED " + failure)
	print("ember_scoreboard_burn_out_audio_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "FAILED", failures.size()])
	quit(0 if failures.is_empty() else 1)


func _verify_process_path(host: Node2D, audio: ObservedAudio, player: AudioStreamPlayer,
		side: String, player_embers: int, boss_embers: int, enabled: bool = true) -> void:
	var fixture := Fixture.new(player_embers, boss_embers, 9, enabled)
	var updater := UpdateDriver.new()
	var scoreboard_driver := ScoreboardDriver.new()
	fixture.registry.entries["battle_scene_scoreboard_update_driver"] = scoreboard_driver
	fixture.registry.entries["game_audio"] = audio
	fixture.score_for(side)
	fixture.board.timer = 0.0
	player.stop()
	var initial_calls := audio.burn_out_calls
	var label := "%s %d:%d ember=%s" % [side, player_embers, boss_embers, enabled]
	# MainScene's process callback uses this owner; match_flow_driver.update_scoreboard
	# is only the legacy fallback. Do not call that fallback to simulate the live path.
	updater.update_scoreboard_overlay(host, fixture.registry, Fixture.Board.EMBER_BURN_OUT_CUE_TIME - 0.02)
	_expect(audio.burn_out_calls == initial_calls and not player.playing, label + " silent before flare")
	updater.update_scoreboard_overlay(host, fixture.registry, 0.04)
	var expected := initial_calls + (1 if enabled else 0)
	print("EMBER_BURN_OUT_PROCESS case=%s timer=%.3f calls=%d playing=%s pending=%s" % [
		label, fixture.board.timer, audio.burn_out_calls - initial_calls, player.playing,
		fixture.board.get("_ember_burn_out_cue_pending")])
	_expect(audio.burn_out_calls == expected, label + " cue fires on process flare tick")
	_expect(player.playing == enabled, label + " real player starts with flare")
	_expect(not fixture.board.consume_ember_burn_out_cue(), label + " process owner consumes pending cue")
	updater.update_scoreboard_overlay(host, fixture.registry, 0.30)
	_expect(audio.burn_out_calls == expected, label + " cue is not repeated")
	updater.update_scoreboard_overlay(host, fixture.registry, 5.0)
	_expect(scoreboard_driver.has_pending_scoreboard_result(), label + " round result still deferred to physics")
	_expect(audio.burn_out_calls == expected, label + " completion does not repeat cue")
	fixture.board.reset()
	player.stop()
	updater.update_scoreboard_overlay(host, fixture.registry, 1.1)
	_expect(audio.burn_out_calls == expected and not player.playing, label + " reset stays silent")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
