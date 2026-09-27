extends SceneTree

const UiAudio := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const Manifest := preload("res://scripts/audio/game_audio_setup_manifest.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Cleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const Modal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const Feedback := preload("res://scripts/ui/ui_button_audio_feedback.gd")
const RoundState := preload("res://scripts/core/round_flow_state.gd")
const MatchScore := preload("res://scripts/core/match_score_state.gd")
const MatchFlow := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")
const Factory := preload("res://scripts/audio/game_audio_player_factory.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const RewardPick := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const EffectsUpdate := preload("res://scripts/effects/battle_effects_update_controller.gd")
const RoundRestart := preload("res://scripts/core/match_round_restart_controller.gd")

var _failures: Array[String] = []


class FakeAudio:
	extends RefCounted
	var counts: Dictionary = {}
	func hit(cue: String) -> void:
		counts[cue] = int(counts.get(cue, 0)) + 1
	func count(cue: String) -> int:
		return int(counts.get(cue, 0))
	func play_ui_overtime_notice() -> void: hit("overtime")
	func stop_ui_overtime_notice() -> void: hit("stop_overtime")
	func play_tower_spring_palm_touch() -> void: hit("palm")
	func stop_tower_spring_palm_touch() -> void: hit("stop_palm")
	func play_tower_spring_chosik_learn() -> void: hit("learn")
	func play_ui_card_select() -> void: hit("card")
	func play_ui_button_click() -> void: hit("click")
	func play_ui_button_hover() -> void: hit("hover")
	func play_ui_back() -> void: hit("back")
	func play_runtime_perk_select() -> void: hit("perk")
	func play_tower_shop_trade() -> void: hit("trade")
	func update(_delta: float) -> void: pass
	func stop_dash_delay() -> void: hit("stop_combat_loop")


class Registry:
	extends RefCounted
	var entries: Dictionary = {}
	func get_instance(key: String) -> Object: return entries.get(key, null)
	func get_cached_instance(key: String) -> Object: return get_instance(key)


class ScoreboardFixture:
	extends RefCounted
	var pending := true
	var score := MatchScore.new()
	func _init() -> void:
		score.force_score(6, 5)
		score.boss_scored()
	func update_scoreboard(_delta: float) -> int:
		if not pending: return Scoreboard.UPDATE_NONE
		pending = false
		return Scoreboard.UPDATE_START_SERVE
	func is_deuce_entry_result() -> bool: return score.deuce_mode
	func get_deuce_goal() -> int: return score.deuce_goal


class NodeFlowFixture:
	extends "res://scripts/tower_ascent/tower_ascent_flow_node_progress.gd"
	var committed := 0
	var exits := 0
	func execute_node_action(_action_id: String, _requested_resolution_id: String = "") -> Dictionary:
		committed += 1
		return {"accepted": true, "applied": true}
	func _try_enter_route_aim_from_node_modal() -> bool:
		exits += 1
		return true


class RewardFlowFixture:
	extends RefCounted
	var muhon := 100
	var bag_grants := 0
	func get_run_state_snapshot() -> Dictionary: return {"muhon": muhon}
	func apply_reward_pick_purchase(
		_index: int,
		_choice: Dictionary,
		_cost: int,
		grant: Callable,
		_rollback: Callable,
		_reroll: int
	) -> Dictionary:
		var granted := bool(grant.call()) if grant.is_valid() else false
		return {"accepted": granted, "applied": granted}


class ChoiceFixture:
	extends RefCounted
	var current_choice_context: Dictionary = {}
	var accepted := true
	func apply_choice(_choice: Dictionary, _owner: Object, _registry: Object) -> bool: return accepted
	func apply_choice_at_target_level(_choice: Dictionary, _level: int, _owner: Object, _registry: Object) -> bool: return accepted
	func grant_tower_bag_expansion() -> bool: return accepted


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_registration_and_players()
	await _verify_overtime_delay_and_cancel()
	_verify_overtime()
	_verify_wait_cleanup()
	_verify_spring()
	_verify_node_actions()
	_verify_reward_commit()
	_verify_hover_edges()
	if _failures.is_empty():
		print("sound_work1_ui_cues_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)


func _verify_registration_and_players() -> void:
	var catalog := UiAudio.new()
	var step_zero := Manifest.get_stream_paths(Manifest.new(), 0)
	var host := Node.new()
	root.add_child(host)
	catalog.setup(host, Factory.new())
	for cue: String in UiAudio.SOUND_WORK1_IDS:
		var spec: Dictionary = catalog.get_spec(cue)
		var path := str(spec.get("path", ""))
		_expect(step_zero.has(path), "step0 missing " + cue)
		_expect(Loader.get_wav_intake_issue(path) == "", "intake issue " + cue)
		var player := catalog.get_player(cue)
		_expect(player != null and player.stream != null, "player missing " + cue)
		_expect(catalog.get_sfx_bus_players().has(player), "SFX projection missing " + cue)
	var palm := catalog.get_player("tower_spring_palm_touch")
	if palm != null and palm.stream is AudioStreamWAV:
		_expect(palm.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED, "palm must play once through confirmation")
		var cached := Loader.get_cached_audio_stream(str(catalog.get_spec("tower_spring_palm_touch").path)) as AudioStreamWAV
		_expect(cached.loop_mode == AudioStreamWAV.LOOP_DISABLED, "one-shot palm must preserve shared cached source")
	var audio := GameAudio.new()
	audio.game_ui_feedback_audio = catalog
	audio._ensure_audio_bus(GameAudio.SFX_BUS_NAME)
	audio._apply_sfx_bus_to_players()
	for cue: String in UiAudio.SOUND_WORK1_IDS:
		_expect(catalog.get_player(cue).bus == "SFX", "real SFX bus routing " + cue)
	seed(902106)
	var expected_random := randf()
	seed(902106)
	for cue: String in UiAudio.SOUND_WORK1_IDS:
		catalog.play_cue(cue)
		var pitch := catalog.get_player(cue).pitch_scale
		_expect(pitch >= 0.97 and pitch <= 1.03, "pitch bound " + cue)
		if cue not in ["ui_card_select", "ui_button_hover", "ui_button_click"]:
			_expect(is_equal_approx(pitch, 1.0), "fixed-pitch cue " + cue)
	_expect(randf() == expected_random, "UI cue pitch must preserve gameplay RNG")
	audio.play_tower_spring_palm_touch()
	_expect(palm != null and palm.playing, "real palm player must start")
	Cleanup.stop_all(audio)
	_expect(palm != null and not palm.playing, "round cleanup must stop real palm player")
	_expect(Cleanup.STOP_METHODS.has("stop_tower_spring_palm_touch"), "STOP_METHODS palm registration")
	_expect(Cleanup.STOP_METHODS.has("stop_ui_overtime_notice"), "STOP_METHODS overtime registration")
	host.free()
	print("sound_work1: registration=6 step0=6 SFX=6 loop_copy=ok reset_player_stop=ok")


func _verify_overtime() -> void:
	var audio := FakeAudio.new()
	var registry := Registry.new()
	var round_state := RoundState.new()
	registry.entries = {"scoreboard_state": ScoreboardFixture.new(), "round_flow_state": round_state, "game_audio": audio}
	var driver := MatchFlow.new()
	driver.update_scoreboard(registry, 1.0, Callable(), Callable())
	_expect(round_state.is_deuce_entry_announcement_active() and audio.count("overtime") == 1, "6:6 inactive->active must play overtime once")
	driver.update_scoreboard(registry, 1.0, Callable(), Callable())
	round_state.update_deuce_entry_announcement(2.0)
	round_state.dismiss_deuce_entry_announcement()
	_expect(audio.count("overtime") == 1 and audio.count("stop_overtime") == 0, "dismiss must neither replay nor stop overtime")
	print("sound_work1: overtime active=1 dismiss_replay=0 dismiss_stop=0")


func _verify_overtime_delay_and_cancel() -> void:
	var host := Node.new()
	root.add_child(host)
	var audio := GameAudio.new()
	audio.owner_node = host
	audio.game_ui_feedback_audio.setup(host, Factory.new())
	var notice: AudioStreamPlayer = audio.game_ui_feedback_audio.get_player("ui_overtime_notice")
	audio.round_set_sfx = Factory.new().create(host, "RoundSetDelayFixture", "res://assets/sounds/ui_button_click.wav", -80.0)
	audio.round_set_sfx.play()
	audio.play_ui_overtime_notice()
	_expect(not notice.playing, "overlapping round result must defer overtime")
	await create_timer(0.20).timeout
	_expect(notice.playing, "deferred overtime must start after 150ms")
	audio.stop_ui_overtime_notice()
	audio.round_set_sfx.play()
	audio.play_ui_overtime_notice()
	audio.stop_ui_overtime_notice()
	await create_timer(0.20).timeout
	_expect(not notice.playing, "reset must invalidate a pending overtime timer")
	audio.round_set_sfx.stop()
	audio.play_ui_overtime_notice()
	_expect(notice.playing, "without overlap overtime must start immediately")
	audio.stop_ui_overtime_notice()
	host.free()
	print("sound_work1: overtime delay=150ms pending_reset_cancel=ok nonoverlap_immediate=ok")


func _verify_wait_cleanup() -> void:
	var audio := FakeAudio.new()
	EffectsUpdate.new().update(0.016, {"waiting_for_serve": true}, {"audio": audio})
	_expect(audio.count("stop_combat_loop") == 1, "serve wait must still stop combat loops")
	_expect(audio.count("stop_overtime") == 0 and audio.count("stop_palm") == 0, "serve-wait effects tick must preserve UI presentation")
	RoundRestart.new().handle_round_restart("rematch", {"audio": audio}, {})
	_expect(audio.count("stop_overtime") == 1 and audio.count("stop_palm") == 1, "real round restart must stop both UI cues")
	print("sound_work1: wait_combat_stop=1 wait_ui_stop=0 round_restart_ui_stop=2")


func _spring_modal(audio: FakeAudio) -> Object:
	var modal := Modal.new()
	modal.open("sound-spring", "guardian_spring", {}, [])
	modal.configure_button_audio(audio)
	modal.configure_guardian_spring_presentation(true, Vector2(380, 690), audio)
	modal.reveal_guardian_spring_menu()
	return modal


func _palm() -> Dictionary:
	return {"id": "guardian_spring:palm", "enabled": true, "payload": {"operation": "palm"}}


func _verify_spring() -> void:
	for route: String in ["no", "escape", "modal_close", "round_reset", "yes"]:
		var audio := FakeAudio.new()
		var modal := _spring_modal(audio)
		_expect(modal.begin_guardian_spring_ritual(_palm()), route + " must begin palm")
		_expect(audio.count("palm") == 1, route + " palm must play once")
		modal.advance_guardian_spring_presentation(3.81)
		if route in ["no", "yes", "escape"]:
			var event := InputEventKey.new()
			event.pressed = true
			event.keycode = KEY_ESCAPE if route == "escape" else KEY_ENTER
			if route == "yes":
				var right := InputEventKey.new()
				right.pressed = true
				right.keycode = KEY_RIGHT
				modal.handle_guardian_spring_confirmation_input(right)
			modal.handle_guardian_spring_confirmation_input(event)
		elif route == "modal_close":
			modal.close()
		else:
			RoundRestart.new().handle_round_restart("rematch", {"audio": audio}, {})
		_expect(audio.count("stop_palm") == 1, route + " must stop palm once")
		_expect(audio.count("learn") == (1 if route == "yes" else 0), route + " learn cue")
		if route == "yes": _expect(audio.count("click") == 0, "yes must suppress click")
		if route == "escape": _expect(audio.count("click") == 0 and audio.count("back") == 1, "ESC must use back only")
		if route == "no": _expect(audio.count("click") == 1 and audio.count("back") == 0, "No must use click only")
		print("sound_work1: spring route=%s palm=%d stop=%d learn=%d click=%d" % [route, audio.count("palm"), audio.count("stop_palm"), audio.count("learn"), audio.count("click")])
	var audio := FakeAudio.new()
	var modal := _spring_modal(audio)
	modal.begin_guardian_spring_ritual({"payload": {"operation": "prayer"}})
	_expect(audio.count("palm") == 0, "prayer must not play palm")
	modal.close()


func _verify_node_actions() -> void:
	var audio := FakeAudio.new()
	var flow := NodeFlowFixture.new()
	flow._node_modal_kind = "fallen_monk"
	flow._node_modal_state.open("sound-monk", "fallen_monk", {}, [{"id": "monk_card", "enabled": true}])
	flow._node_modal_state.configure_button_audio(audio)
	var motion := InputEventMouseMotion.new()
	var rects: Array = flow._node_modal_state.get_action_rects(Vector2(760, 750))
	motion.position = (rects[0] as Rect2).get_center()
	flow._handle_node_modal_input(motion)
	_expect(audio.count("hover") == 0, "production card pointer enter must remain silent")
	var end_index: int = flow._node_modal_state.get_action_index_by_id("end_work")
	if end_index >= 0:
		motion.position = (rects[end_index] as Rect2).get_center()
		flow._handle_node_modal_input(motion)
		flow._handle_node_modal_input(motion)
		_expect(audio.count("hover") == 1, "production button enter must play once")
	else:
		_expect(false, "fixture requires production end_work button")
	flow._confirm_node_modal_action({"id": "monk_card", "enabled": false})
	_expect(audio.count("card") == 0 and flow.committed == 0, "disabled card silent")
	flow._confirm_node_modal_action({"id": "monk_card", "enabled": true})
	_expect(audio.count("card") == 1 and flow.committed == 1, "monk confirm must emit card once")
	flow._confirm_node_modal_action({"id": "end_work", "enabled": true})
	_expect(audio.count("click") == 1 and audio.count("card") == 1 and flow.exits == 1, "end_work must emit click only")
	print("sound_work1: node card=1 end_work_click=1 disabled=0")


func _verify_reward_commit() -> void:
	var audio := FakeAudio.new()
	var registry := Registry.new()
	registry.entries = {"game_audio": audio}
	var reward := RewardPick.new()
	var runtime := ChoiceFixture.new()
	reward._registry = registry
	reward._runtime_state = runtime
	# An upgrade's purchase sound is the press cue its presentation starts with
	# (tower_reward_upgrade_forge_audio_smoke), so the grant itself stays silent.
	_expect(reward._grant_upgrade_choice({"id": "common_bulk_up"}, 2), "reward upgrade grant")
	_expect(audio.count("card") == 0, "reward upgrade grant leaves the purchase sound to the press cue")
	runtime.accepted = false
	reward._grant_upgrade_choice({"id": "common_bulk_up"}, 2)
	_expect(audio.count("card") == 0, "rejected reward must be silent")

	# The reward card click path is _purchase, not _grant_choice. Each reward
	# kind returns from a different branch, so the cue has to sit on the shared
	# pick gate or whole kinds go silent.
	var kind_cues: Array[String] = []
	for kind: String in ["", "bag_expansion"]:
		var pick_audio := FakeAudio.new()
		var pick_registry := Registry.new()
		pick_registry.entries = {"game_audio": pick_audio}
		var pick := RewardPick.new()
		pick._registry = pick_registry
		pick._runtime_state = ChoiceFixture.new()
		pick._flow_owner = RewardFlowFixture.new()
		pick.choices = [{"id": "pick_" + kind, "reward_pick_kind": kind, "reward_pick_cost": 10}]
		pick.spent_flags = [false]
		pick._purchase(0)
		_expect(pick_audio.count("card") == 1, "affordable %s pick must play one card cue" % ("perk" if kind == "" else kind))
		_expect(pick_audio.count("click") == 0, "reward pick must not use the button click cue")
		kind_cues.append("%s=%d" % [("perk" if kind == "" else kind), pick_audio.count("card")])

	var poor_audio := FakeAudio.new()
	var poor_registry := Registry.new()
	poor_registry.entries = {"game_audio": poor_audio}
	var poor := RewardPick.new()
	poor._registry = poor_registry
	poor._runtime_state = ChoiceFixture.new()
	var poor_flow := RewardFlowFixture.new()
	poor_flow.muhon = 0
	poor._flow_owner = poor_flow
	poor.choices = [{"id": "too_dear", "reward_pick_kind": "", "reward_pick_cost": 10}]
	poor.spent_flags = [false]
	poor._purchase(0)
	_expect(poor_audio.count("card") == 0, "unaffordable pick must stay silent")

	var spent_audio := FakeAudio.new()
	var spent_registry := Registry.new()
	spent_registry.entries = {"game_audio": spent_audio}
	var spent := RewardPick.new()
	spent._registry = spent_registry
	spent._runtime_state = ChoiceFixture.new()
	spent._flow_owner = RewardFlowFixture.new()
	spent.choices = [{"id": "already", "reward_pick_kind": "", "reward_pick_cost": 10}]
	spent.spent_flags = [true]
	spent._purchase(0)
	_expect(spent_audio.count("card") == 0, "already-spent card must stay silent")
	print("sound_work1: reward pick cue %s unaffordable=%d spent=%d" % [
		" ".join(kind_cues), poor_audio.count("card"), spent_audio.count("card")])


func _verify_hover_edges() -> void:
	var audio := FakeAudio.new()
	var feedback := Feedback.new()
	var motion := InputEventMouseMotion.new()
	feedback.motion(motion, "buttons", 0, audio, 100)
	feedback.motion(motion, "buttons", 0, audio, 180)
	feedback.motion(InputEventKey.new(), "buttons", 1, audio, 200)
	feedback.motion(InputEventScreenDrag.new(), "buttons", 1, audio, 210)
	feedback.motion(motion, "buttons", -1, audio, 220)
	_expect(audio.count("hover") == 1, "enter only; stay/key/touch/card silent")
	feedback.motion(motion, "buttons", 1, audio, 250)
	feedback.motion(motion, "buttons", 2, audio, 270)
	_expect(audio.count("hover") == 2, "60ms throttle")
	print("sound_work1: hover enter=1 stay=0 keyboard=0 touch=0 card=0 throttle=ok")


func _expect(condition: bool, message: String) -> void:
	if not condition: _failures.append(message)
