extends RefCounted

const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const ShortHitstopState := preload("res://scripts/core/short_hitstop_state.gd")

var _skill_orb_tooltip_pause_active := false
var _skill_orb_tooltip_pause_key := ""
var _victory_reward_pick_audio_stop_active := false
var _live_gate_playable_boundary_emitted := false


func update(delta: float, deps: Dictionary, callbacks: Dictionary) -> void:
	var perf_logger: Object = deps.get("perf_logger", null)
	if perf_logger != null and perf_logger.has_method("arm_frame_ring_for_battle"):
		perf_logger.arm_frame_ring_for_battle(int(deps.get("current_stage", 1)))
	_mark_live_gate_battle_playable(perf_logger)
	if _process_hitstop(delta, deps, callbacks):
		return
	var soul_state: Object = deps.get("boss_soul_ascension_state", null)
	if soul_state != null and soul_state.is_active():
		# The outer physics gate owns this modal's clock.
		return
	var victory_loot_state = deps.get("victory_loot_phase_state", null)
	var victory_reward_pick_active := _is_victory_reward_pick_active(victory_loot_state)
	if not victory_reward_pick_active:
		_victory_reward_pick_audio_stop_active = false
	var scoreboard_state = deps.get("scoreboard_state", null)
	if scoreboard_state != null and scoreboard_state.is_active():
		if _skill_orb_tooltip_pause_active:
			_call_profiled(callbacks, "resume_skill_cooldowns", perf_logger, "physics.frame_flow.callback.resume_skill_cooldowns")
		_call_profiled(callbacks, "hide_skill_orb_tooltip_overlay", perf_logger, "physics.frame_flow.callback.hide_skill_orb_tooltip_overlay")
		_clear_skill_orb_tooltip_pause()
		if (
			scoreboard_state.has_method("is_victory_margin_transform_active")
			and bool(scoreboard_state.is_victory_margin_transform_active())
		):
			if scoreboard_state.has_method("update_victory_margin_transform"):
				var margin_start := _perf_begin(perf_logger)
				if scoreboard_state.has_method("is_ember_victory_transform_active") and scoreboard_state.is_ember_victory_transform_active():
					scoreboard_state.finish_ember_victory_on_physics()
				else:
					scoreboard_state.update_victory_margin_transform(delta)
				_perf_end(perf_logger, "physics.frame_flow.scoreboard.margin_transform", margin_start)
			_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.callback.queue_redraw")
			return
		var rumble_start := _perf_begin(perf_logger)
		_sync_victory_power_loss_rumble(deps, scoreboard_state)
		_perf_end(perf_logger, "physics.frame_flow.scoreboard.rumble", rumble_start)
		_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.callback.update_effects")
		return

	var victory_highlight_state = deps.get("victory_highlight_playback_state", null)
	if (
		victory_highlight_state != null
		and victory_highlight_state.has_method("is_active")
		and bool(victory_highlight_state.is_active())
	):
		var highlight_start := _perf_begin(perf_logger)
		victory_highlight_state.update(delta)
		_perf_end(perf_logger, "physics.frame_flow.victory_highlight", highlight_start)
		_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.callback.queue_redraw")
		return

	if bool(deps.get("skill_orb_tooltip_active", false)):
		var tooltip_key := str(deps.get("skill_orb_tooltip_key", ""))
		if not _skill_orb_tooltip_pause_active:
			_call_profiled(callbacks, "pause_skill_cooldowns", perf_logger, "physics.frame_flow.callback.pause_skill_cooldowns")
		_call_profiled(callbacks, "queue_skill_orb_tooltip_overlay_redraw", perf_logger, "physics.frame_flow.callback.queue_skill_orb_tooltip_overlay_redraw")
		_skill_orb_tooltip_pause_active = true
		_skill_orb_tooltip_pause_key = tooltip_key
		return
	if _skill_orb_tooltip_pause_active:
		_call_profiled(callbacks, "resume_skill_cooldowns", perf_logger, "physics.frame_flow.callback.resume_skill_cooldowns")
		_call_profiled(callbacks, "hide_skill_orb_tooltip_overlay", perf_logger, "physics.frame_flow.callback.hide_skill_orb_tooltip_overlay")
	_clear_skill_orb_tooltip_pause()

	if (
		victory_loot_state != null
		and victory_loot_state.has_method("is_active")
		and bool(victory_loot_state.is_active())
	):
		if victory_reward_pick_active:
			# The Tower reward board is stricter than the ordinary loot-pickup rail.
			# Its own UI clock must advance, but no combat/effect owner may tick under
			# it. update_effects is also the usual loop-audio synchronizer, so stop
			# every registered gameplay loop once on the entry edge; the first normal
			# effects tick re-synchronizes any still-authoritative loop after closing.
			if not _victory_reward_pick_audio_stop_active:
				var game_audio: Object = deps.get("game_audio", null)
				var audio_start := _perf_begin(perf_logger)
				GameplayLoopAudioCleanup.stop_all(game_audio)
				_perf_end(perf_logger, "physics.frame_flow.reward_pick.audio_stop", audio_start)
				_victory_reward_pick_audio_stop_active = true
			if victory_loot_state.has_method("update"):
				var reward_start := _perf_begin(perf_logger)
				victory_loot_state.update(delta)
				_perf_end(perf_logger, "physics.frame_flow.reward_pick.update", reward_start)
			_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.callback.queue_redraw")
			return
		# 승리 전리품 페이즈: 공/보스 AI/서브 흐름은 동결하고 플레이어 조작·
		# 아이템·이펙트만 태운다. 신화 획득 시네마틱이나 퍽 선택 모달이 열리면
		# 그 프레임은 이펙트만 흐르고 전리품 갱신도 함께 멈춘다.
		_call_delta_profiled(callbacks, "update_weather", delta, perf_logger, "physics.frame_flow.callback.update_weather")
		_call_delta_profiled(callbacks, "update_mythic_items", delta, perf_logger, "physics.frame_flow.callback.update_mythic_items")
		# S3-a §C-3d: mythic pause(뿔딸기 이벤트 등)가 update_lingpet 앞에서 이
		# 프레임을 반환하므로, 탑다운 탑승 × 본체 대체 철회는 여기서 이행돼야
		# 한다(승리 전리품 경로 호출부).
		_call_profiled(callbacks, "reconcile_lingpet_mount_presentation", perf_logger, "physics.frame_flow.callback.reconcile_lingpet_mount_presentation")
		if _is_mythic_pause_active(deps) or _is_runtime_perk_pause_active(deps):
			_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.callback.update_effects")
			_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.callback.queue_redraw")
			return
		_call_delta_profiled(callbacks, "update_player_control", delta, perf_logger, "physics.frame_flow.callback.update_player_control")
		_call_delta_profiled(callbacks, "update_active_items", delta, perf_logger, "physics.frame_flow.callback.update_active_items")
		if victory_loot_state.has_method("update"):
			var loot_start := _perf_begin(perf_logger)
			victory_loot_state.update(delta)
			_perf_end(perf_logger, "physics.frame_flow.loot.update", loot_start)
		_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.callback.update_effects")
		_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.callback.queue_redraw")
		return

	_call_profiled(
		callbacks,
		"observe_viper_wall_leap_ball_availability",
		perf_logger,
		"physics.frame_flow.observe_viper_pre_gate"
	)

	var stage7_akamu_state = deps.get("stage7_akamu_state", null)
	if (
		int(deps.get("current_stage", 1)) == 7
		and stage7_akamu_state != null
		and stage7_akamu_state.has_method("is_gameplay_freeze_active")
		and bool(stage7_akamu_state.is_gameplay_freeze_active())
	):
		# 아카무 각성 freeze: 오너의 인트로 시계만 직접 전진한다. update_effects를
		# 태우면 스테이지 투사체/스킬 타이머까지 흐르므로(freeze 의미 파괴)
		# 다른 업데이트 콜백은 일절 부르지 않고 redraw만 요청한다.
		if stage7_akamu_state.has_method("advance_gameplay_freeze"):
			var freeze_start := _perf_begin(perf_logger)
			stage7_akamu_state.advance_gameplay_freeze(
				delta,
				_get_dictionary(deps, "stage7_akamu_freeze_context"),
				deps
			)
			_perf_end(perf_logger, "physics.frame_flow.stage7_freeze.advance", freeze_start)
		_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.stage7_freeze.redraw")
		return

	var stage3_boss_skill_state = deps.get("stage3_boss_skill_state", null)
	if _process_boss_full_skill_cutin(delta, deps, callbacks):
		return
	if (
		int(deps.get("current_stage", 1)) == 3
		and stage3_boss_skill_state != null
		and stage3_boss_skill_state.has_method("is_kuromi_awakening_active")
		and bool(stage3_boss_skill_state.is_kuromi_awakening_active())
	):
		_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.stage3_awaken.effects")
		_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.stage3_awaken.redraw")
		return

	if _is_stage3_psychoball_hitstop_active(deps):
		_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.stage3_hitstop.effects")
		_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.stage3_hitstop.redraw")
		return

	var power_state = deps.get("power_state", null)
	if power_state != null and power_state.is_freeze_active():
		_call_delta_profiled(callbacks, "update_ball", delta, perf_logger, "physics.frame_flow.power_freeze.ball")
		_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.power_freeze.effects")
		_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.power_freeze.redraw")
		return

	_call_delta_profiled(callbacks, "update_weather", delta, perf_logger, "physics.frame_flow.weather")
	_call_delta_profiled(callbacks, "update_mythic_items", delta, perf_logger, "physics.frame_flow.mythic_items")
	# S3-a §C-3d: mythic pause(뿔딸기 이벤트 등)는 아래 재검사에서 프레임을
	# 반환해 update_lingpet(:아래)이 돌지 않는다 — 탑다운 탑승 × 본체 대체
	# 철회는 pause 재검사 앞 이 지점에서 이행한다(일반 경로 호출부).
	_call_profiled(callbacks, "reconcile_lingpet_mount_presentation", perf_logger, "physics.frame_flow.lingpet_reconcile")
	# Mythic acquisition may close and synchronously open the deferred next
	# perk choice or Angel modal inside update_mythic_items(). Recheck the live
	# runtime state before allowing even one gameplay tick through that edge.
	if _is_mythic_pause_active(deps) or _is_runtime_perk_pause_active(deps):
		_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.modal_pause.effects")
		_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.modal_pause.redraw")
		return

	_call_delta_profiled(callbacks, "update_player_control", delta, perf_logger, "physics.frame_flow.player_control")
	# Homing kick can request a stop inside player input, before ball movement.
	if _process_hitstop(delta, deps, callbacks):
		return
	_call_delta_profiled(callbacks, "update_runtime_perk_resume", delta, perf_logger, "physics.frame_flow.runtime_perk_resume")
	_call_delta_profiled(callbacks, "update_active_items", delta, perf_logger, "physics.frame_flow.active_items")
	_call_delta_profiled(callbacks, "update_boss_ai", delta, perf_logger, "physics.frame_flow.boss_ai")
	_call_profiled(
		callbacks,
		"observe_viper_wall_leap_ball_availability",
		perf_logger,
		"physics.frame_flow.observe_viper_post_actor"
	)

	var round_state = deps.get("round_state", null)
	if round_state != null and round_state.is_waiting_for_serve():
		var serve_flow_controller = deps.get("serve_flow_controller", null)
		if serve_flow_controller != null:
			var serve_flow_start := _perf_begin(perf_logger)
			serve_flow_controller.update(
				delta,
				_get_dictionary(deps, "serve_context"),
				{"round_state": round_state},
				callbacks
			)
			_perf_end(perf_logger, "physics.frame_flow.serve_wait.controller", serve_flow_start)
		else:
			var waiting_start := _perf_begin(perf_logger)
			var waiting_finished := bool(round_state.update_waiting(delta))
			_perf_end(perf_logger, "physics.frame_flow.serve_wait.round_state", waiting_start)
			if waiting_finished:
				_call_profiled(callbacks, "serve_ball", perf_logger, "physics.frame_flow.serve_wait.serve_ball")
	else:
		if not _is_stage3_kuromi_ball_hidden(deps):
			_call_delta_profiled(callbacks, "update_ball", delta, perf_logger, "physics.frame_flow.ball")

	# Wave/paddle fallback may request the same pause during ball contacts.
	# A boss contact can start a cut-in after the early gate. Do not tick any
	# effects or consume its first presentation frame on this activation edge.
	if _process_boss_full_skill_cutin(0.0, deps, callbacks):
		return
	if _process_hitstop(delta, deps, callbacks):
		return
	_call_delta_profiled(callbacks, "update_lingpet", delta, perf_logger, "physics.frame_flow.lingpet")
	_call_delta_profiled(callbacks, "update_effects", delta, perf_logger, "physics.frame_flow.effects")
	_call_profiled(callbacks, "queue_redraw", perf_logger, "physics.frame_flow.redraw")


func _process_boss_full_skill_cutin(delta: float, deps: Dictionary, callbacks: Dictionary) -> bool:
	var round_state: Object = deps.get("round_state", null)
	for stage in [2, 3, 4, 5]:
		var state_key := "stage5_hongryun_state" if stage == 5 else ("stage4_ponk_skill_state" if stage == 4 else "stage%d_boss_skill_state" % stage)
		var state: Object = deps.get(state_key, null)
		if state == null or not state.has_method("is_full_skill_cutin_active") or not state.is_full_skill_cutin_active():
			continue
		if int(deps.get("current_stage", 1)) != stage or (round_state != null and round_state.is_waiting_for_serve()):
			state.cancel_full_skill_cutin()
			continue
		_call_delta(callbacks, "shift_hitstop_skill_timers", delta)
		state.advance_full_skill_cutin(delta)
		_call(callbacks, "queue_redraw")
		return true
	return false


func _process_hitstop(delta: float, deps: Dictionary, callbacks: Dictionary) -> bool:
	var round_state: Object = deps.get("round_state", null)
	var hitstop: Object = ShortHitstopState.from_round(round_state)
	if hitstop == null or not hitstop.is_active():
		return false
	var scoreboard: Object = deps.get("scoreboard_state", null)
	if round_state.is_waiting_for_serve() or (scoreboard != null and scoreboard.is_active()):
		hitstop.reset()
		return false
	_call_delta(callbacks, "shift_hitstop_skill_timers", delta)
	_call_delta(callbacks, "update_hitstop_effects", delta)
	hitstop.advance(delta * ShortHitstopState.REFERENCE_HZ)
	_call(callbacks, "queue_redraw")
	return true


func _mark_live_gate_battle_playable(perf_logger: Object) -> void:
	if (
		_live_gate_playable_boundary_emitted
		or perf_logger == null
		or not perf_logger.has_method("mark_live_gate_boundary")
	):
		return
	_live_gate_playable_boundary_emitted = true
	perf_logger.mark_live_gate_boundary("battle_playable")


func _call(callbacks: Dictionary, key: String) -> void:
	var callback: Callable = callbacks.get(key, Callable())
	if callback.is_valid():
		callback.call()


func _call_delta(callbacks: Dictionary, key: String, delta: float) -> void:
	var callback: Callable = callbacks.get(key, Callable())
	if callback.is_valid():
		callback.call(delta)


func _call_profiled(
	callbacks: Dictionary,
	key: String,
	perf_logger: Object,
	label: String
) -> void:
	var sample_start := _perf_begin(perf_logger)
	_call(callbacks, key)
	_perf_end(perf_logger, label, sample_start)


func _call_delta_profiled(
	callbacks: Dictionary,
	key: String,
	delta: float,
	perf_logger: Object,
	label: String
) -> void:
	var sample_start := _perf_begin(perf_logger)
	_call_delta(callbacks, key, delta)
	_perf_end(perf_logger, label, sample_start)


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _get_dictionary(source: Dictionary, key: String) -> Dictionary:
	var value: Variant = source.get(key, {})
	if value is Dictionary:
		return value
	return {}


func _is_mythic_pause_active(deps: Dictionary) -> bool:
	var mythic_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_runtime == null:
		return false
	if mythic_runtime.has_method("should_pause_game") and bool(mythic_runtime.should_pause_game()):
		return true
	if mythic_runtime.has_method("is_baal_boots_cinematic_active") and bool(mythic_runtime.is_baal_boots_cinematic_active()):
		return true
	return false


func _is_runtime_perk_pause_active(deps: Dictionary) -> bool:
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	if runtime_perk_state == null:
		return false
	if runtime_perk_state.has_method("is_choice_active") and bool(runtime_perk_state.is_choice_active()):
		return true
	return (
		runtime_perk_state.has_method("is_angel_blessing_modal_active")
		and bool(runtime_perk_state.is_angel_blessing_modal_active())
	)


func _is_victory_reward_pick_active(victory_loot_state: Object) -> bool:
	return (
		victory_loot_state != null
		and victory_loot_state.has_method("is_active")
		and bool(victory_loot_state.is_active())
		and victory_loot_state.has_method("is_reward_pick_active")
		and bool(victory_loot_state.is_reward_pick_active())
	)


func _is_stage3_kuromi_ball_hidden(deps: Dictionary) -> bool:
	if int(deps.get("current_stage", 1)) != 3:
		return false
	var stage3_boss_skill_state = deps.get("stage3_boss_skill_state", null)
	return (
		stage3_boss_skill_state != null
		and stage3_boss_skill_state.has_method("is_kuromi_ball_hidden")
		and bool(stage3_boss_skill_state.is_kuromi_ball_hidden())
	)


func _is_stage3_psychoball_hitstop_active(deps: Dictionary) -> bool:
	if int(deps.get("current_stage", 1)) != 3:
		return false
	var stage3_boss_skill_state = deps.get("stage3_boss_skill_state", null)
	return (
		stage3_boss_skill_state != null
		and stage3_boss_skill_state.has_method("is_psychoball_hitstop_active")
		and bool(stage3_boss_skill_state.is_psychoball_hitstop_active())
	)


func _sync_victory_power_loss_rumble(deps: Dictionary, scoreboard_state: Object) -> void:
	# 최종 승리 파워로스 진동 럼블: stage2 quake 루프를 재사용한다(이미
	# gameplay_loop_audio_cleanup STOP_METHODS 등재 = 모달 트랩 안전). 이 창에서
	# 매 물리 프레임 play(이미 재생 중이면 no-op)하고, 종료 엣지는 스코어보드
	# 완료 디스패치(battle_scene_match_flow_driver의 stop)가 소유한다.
	var game_audio: Object = deps.get("game_audio", null)
	if game_audio == null or not game_audio.has_method("play_stage2_quake_loop"):
		return
	if not (
		scoreboard_state.has_method("has_pending_game_reset")
		and bool(scoreboard_state.has_pending_game_reset())
		and scoreboard_state.has_method("get_last_scoring_side")
		and str(scoreboard_state.get_last_scoring_side()) == "player"
	):
		return
	game_audio.play_stage2_quake_loop()


func _clear_skill_orb_tooltip_pause() -> void:
	_skill_orb_tooltip_pause_active = false
	_skill_orb_tooltip_pause_key = ""
