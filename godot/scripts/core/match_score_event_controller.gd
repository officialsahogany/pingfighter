extends RefCounted

const PerfEventTrace := preload("res://scripts/core/battle_perf_event_trace.gd")

const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const AngelBlessingRollOverlayHost := preload("res://scripts/hud/angel_blessing_roll_overlay_host.gd")
const EmberRoundPresentation := preload("res://scripts/hud/ember_round_presentation.gd")

var _character_runtime: Object = PlayerCharacterRuntime.new()
var _live_gate_first_score_boundary_emitted := false


func handle_score_event(scoring_side: String, deps: Dictionary, callbacks: Dictionary) -> void:
	var perf_logger: Object = _get_perf_logger(deps)
	var score_state: Object = deps.get("score_state", null)
	if score_state == null:
		return
	var odins_eye_death_finalize_score := bool(deps.get("odins_eye_death_finalize_score", false))
	var sample_start: int = _perf_begin(perf_logger)
	if not odins_eye_death_finalize_score and _try_start_odins_eye_death_sequence(scoring_side, score_state, deps):
		_perf_end(perf_logger, "physics.score_event.odins_eye_death", sample_start)
		return
	_perf_end(perf_logger, "physics.score_event.odins_eye_death", sample_start)
	sample_start = _perf_begin(perf_logger)
	if not odins_eye_death_finalize_score and _try_negate_boss_score(scoring_side, score_state, deps, callbacks):
		_perf_end(perf_logger, "physics.score_event.negate_boss_score", sample_start)
		return
	_perf_end(perf_logger, "physics.score_event.negate_boss_score", sample_start)
	sample_start = _perf_begin(perf_logger)
	if not odins_eye_death_finalize_score and _try_trigger_revival(scoring_side, score_state, deps, callbacks):
		_perf_end(perf_logger, "physics.score_event.revival", sample_start)
		return
	_perf_end(perf_logger, "physics.score_event.revival", sample_start)
	sample_start = _perf_begin(perf_logger)
	if not odins_eye_death_finalize_score and _try_trigger_odins_eye_revival(scoring_side, score_state, deps):
		_perf_end(perf_logger, "physics.score_event.odins_eye_revival", sample_start)
		return
	_perf_end(perf_logger, "physics.score_event.odins_eye_revival", sample_start)

	sample_start = _perf_begin(perf_logger)
	_clear_odins_eye_penalty_after_player_victory(scoring_side, deps)
	_perf_end(perf_logger, "physics.score_event.odins_eye_victory_clear", sample_start)

	sample_start = _perf_begin(perf_logger)
	var score_result: Dictionary = score_state.score_for(scoring_side)
	var ember_registry: Object = deps.get("registry", null)
	if ember_registry != null and score_state.has_method("is_ember_mode") and score_state.is_ember_mode():
		var ember: Object = ember_registry.get_instance("ember_run_life_state")
		if ember != null:
			ember.accept_score(scoring_side)
	PerfEventTrace.emit(3, int(scoring_side == "player"))
	_perf_end(perf_logger, "physics.score_event.score_state.score_for", sample_start)
	sample_start = _perf_begin(perf_logger)
	_mark_live_gate_first_score(scoring_side, perf_logger)
	_perf_end(perf_logger, "physics.score_event.live_gate_first_score", sample_start)
	sample_start = _perf_begin(perf_logger)
	_clear_common_vision_round_boundary_fx(deps)
	_perf_end(perf_logger, "physics.score_event.round_boundary.common_vision", sample_start)
	# 불씨 연출 포락을 즉시 0 으로 내린다(GRT-062). 이번 득점의 새 last_event 는
	# msec 이 달라 다음 드로우에서 새 연출로 다시 시작한다.
	sample_start = _perf_begin(perf_logger)
	EmberRoundPresentation.clear()
	_perf_end(perf_logger, "physics.score_event.ember_presentation_clear", sample_start)
	sample_start = _perf_begin(perf_logger)
	_record_victory_highlight_score(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.victory_highlight_record", sample_start)
	sample_start = _perf_begin(perf_logger)
	_queue_perk_fusion_round_boundary(scoring_side, deps, score_result)
	_perf_end(perf_logger, "physics.score_event.perk_fusion_round_boundary", sample_start)
	sample_start = _perf_begin(perf_logger)
	_queue_pandora_legacy_selection(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.mythic.pandora_queue", sample_start)
	sample_start = _perf_begin(perf_logger)
	_queue_adversity_armor_after_loss(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.mythic.adversity_queue", sample_start)
	sample_start = _perf_begin(perf_logger)
	_apply_stage_score_reaction(scoring_side, deps)
	_perf_end(perf_logger, "physics.score_event.stage_reaction.background", sample_start)
	sample_start = _perf_begin(perf_logger)
	_apply_stage2_variant_score_reaction(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.stage_reaction.stage2_variant", sample_start)
	sample_start = _perf_begin(perf_logger)
	_apply_stage3_kuromi_score_reaction(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.stage_reaction.stage3", sample_start)
	sample_start = _perf_begin(perf_logger)
	_apply_stage4_score_reaction(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.stage_reaction.stage4", sample_start)
	sample_start = _perf_begin(perf_logger)
	_clear_stage2_round_boundary_fx(deps)
	_perf_end(perf_logger, "physics.score_event.round_boundary.stage2_fx", sample_start)
	sample_start = _perf_begin(perf_logger)
	_clear_stage4_round_boundary_fx(deps)
	_perf_end(perf_logger, "physics.score_event.round_boundary.stage4_fx", sample_start)
	sample_start = _perf_begin(perf_logger)
	_clear_stage5_round_boundary_fx(deps)
	_perf_end(perf_logger, "physics.score_event.round_boundary.stage5_fx", sample_start)
	sample_start = _perf_begin(perf_logger)
	_clear_stage6_round_boundary_fx(deps)
	_perf_end(perf_logger, "physics.score_event.round_boundary.stage6_fx", sample_start)
	sample_start = _perf_begin(perf_logger)
	_apply_stage7_score_boundary(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.round_boundary.stage7_akamu", sample_start)
	sample_start = _perf_begin(perf_logger)
	_start_score_result_texture_prewarm(scoring_side, deps)
	_perf_end(perf_logger, "physics.score_event.result_texture_queue", sample_start)
	sample_start = _perf_begin(perf_logger)
	_sync_next_server(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.round_state.next_server", sample_start)
	sample_start = _perf_begin(perf_logger)
	_start_scoreboard_or_reset_ball(scoring_side, score_result, deps, callbacks)
	_perf_end(perf_logger, "physics.score_event.scoreboard_start", sample_start)
	sample_start = _perf_begin(perf_logger)
	_start_scoreboard_wait(deps)
	_perf_end(perf_logger, "physics.score_event.round_state.scoreboard_wait", sample_start)
	sample_start = _perf_begin(perf_logger)
	_play_score_audio(scoring_side, score_result, deps)
	_perf_end(perf_logger, "physics.score_event.audio.total", sample_start)
	# This edge is below every cancellation/revival return and all accepted-score
	# consumers. The scoreboard owns the nonblocking durable-to-serve gate.
	sample_start = _perf_begin(perf_logger)
	var registry: Object = deps.get("registry")
	if registry != null and registry.has_method("get_cached_instance"):
		var tower: Object = registry.get_cached_instance("tower_ascent_flow_owner")
		if tower != null:
			var gate: RefCounted = tower.get("combat_checkpoint_gate")
			if gate != null and gate.accepted_score(tower, deps.get("owner") as Node, registry):
				var scoreboard: Object = deps.get("scoreboard_state")
				if scoreboard != null: scoreboard.set("combat_checkpoint_gate", gate)
	_perf_end(perf_logger, "physics.score_event.combat_checkpoint_gate", sample_start)


func _mark_live_gate_first_score(scoring_side: String, perf_logger: Object) -> void:
	if (
		_live_gate_first_score_boundary_emitted
		or scoring_side != "player"
		or perf_logger == null
		or not perf_logger.has_method("mark_live_gate_boundary")
	):
		return
	_live_gate_first_score_boundary_emitted = true
	perf_logger.mark_live_gate_boundary("first_score")


func _record_victory_highlight_score(
	scoring_side: String,
	score_result: Dictionary,
	deps: Dictionary
) -> void:
	var recorder: Object = deps.get("victory_highlight_recorder", null)
	if recorder == null or not recorder.has_method("record_score_event"):
		return
	var ball_intensity: Object = deps.get("ball_intensity", null)
	var rally_count := 0
	var last_hit_by := ""
	if ball_intensity != null:
		if ball_intensity.has_method("get_rally_count"):
			rally_count = int(ball_intensity.get_rally_count())
		if ball_intensity.has_method("get_last_hit_by"):
			last_hit_by = str(ball_intensity.get_last_hit_by())
	recorder.record_score_event(
		scoring_side,
		score_result,
		rally_count,
		last_hit_by
	)


func _start_score_result_texture_prewarm(scoring_side: String, deps: Dictionary) -> void:
	var resources: Object = _get_battle_resources(deps)
	if resources == null:
		return
	var result_context: Dictionary = _build_score_result_texture_context(scoring_side, deps)
	if result_context.is_empty():
		return
	if resources.has_method("queue_result_texture_prewarm"):
		resources.queue_result_texture_prewarm(
			_get_selected_character_type(deps),
			_get_current_stage(deps),
			result_context
		)
		return
	if not resources.has_method("begin_result_texture_prewarm"):
		return
	resources.begin_result_texture_prewarm(
		_get_selected_character_type(deps),
		_get_current_stage(deps),
		result_context
	)


func _queue_perk_fusion_round_boundary(scoring_side: String, deps: Dictionary, score_result: Dictionary = {}) -> void:
	# This is the accepted-score boundary, so it also covers stage/manual score
	# routes that never pass through BallMotionEventProcessor's geometry event.
	AngelBlessingRollOverlayHost.hide_all_existing_hosts()
	# 과부하 일시 캡은 라운드를 넘지 않는다 — 확정 득점(양쪽) 즉시 owner
	# 키를 마감한다(볼 리셋 이전의 결과 연출 프레임에서도 캡 잔존 금지).
	var owner: Object = deps.get("owner", null)
	if owner != null:
		owner.set("perk_fusion_overload_speed_cap", 0.0)
		owner.set("perk_fusion_overload_speed_cap_frames", 0.0)
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	if runtime_perk_state == null:
		return
	if runtime_perk_state.has_method("reset_mystic_dice_round_visuals"):
		runtime_perk_state.reset_mystic_dice_round_visuals()
	if runtime_perk_state.has_method("on_angel_blessing_round_boundary"):
		runtime_perk_state.on_angel_blessing_round_boundary()
	# The accepted boss score is the one and only probability opportunity. The
	# external slow/token effects stay queued until reset_ball has cleared the
	# old round, otherwise status_effect_state.reset_round() would erase them.
	# 종결 득점(match_finished)은 기회를 만들지 않는다 — pending이 스테이지
	# 전환 reset을 넘어 다음 스테이지 첫 라운드에 발동하는 이월 차단.
	var match_finished := bool(score_result.get("match_finished", false))
	if scoring_side == "boss" and runtime_perk_state.has_method("queue_perk_fusion_player_point_lost"):
		runtime_perk_state.queue_perk_fusion_player_point_lost(match_finished)
	elif match_finished and runtime_perk_state.has_method("consume_pending_perk_fusion_point_loss_effects"):
		runtime_perk_state.consume_pending_perk_fusion_point_loss_effects()
	if runtime_perk_state.has_method("reset_perk_fusion_round_byproducts"):
		runtime_perk_state.reset_perk_fusion_round_byproducts()


func _build_score_result_texture_context(scoring_side: String, deps: Dictionary = {}) -> Dictionary:
	# Match the loading barrier's scene-owned variant. Otherwise the result
	# resource facade defaults to Dalji and cold-loads two unrelated boss sheets.
	var stage1_boss_variant := str(_get_owner_value(deps, "stage1_boss_variant", "dalji"))
	if scoring_side == "player":
		return {
			"stage1_boss_variant": stage1_boss_variant,
			"player_victory_active": true,
			"boss_defeat_active": true,
		}
	if scoring_side == "boss":
		return {
			"stage1_boss_variant": stage1_boss_variant,
			"player_defeat_active": true,
			"boss_victory_active": true,
		}
	return {}


func _sync_next_server(scoring_side: String, score_result: Dictionary, deps: Dictionary) -> void:
	var round_state: Object = deps.get("round_state", null)
	if round_state != null and round_state.has_method("set_player_serves"):
		round_state.set_player_serves(bool(score_result.get("next_player_serves", scoring_side == "boss")))


func _start_scoreboard_or_reset_ball(
	scoring_side: String,
	score_result: Dictionary,
	deps: Dictionary,
	callbacks: Dictionary
) -> void:
	var scoreboard_state: Object = deps.get("scoreboard_state", null)
	if scoreboard_state == null:
		_call_callback(callbacks, "reset_ball", deps)
		return
	if scoreboard_state.has_method("trigger_top_mini_sparkle"):
		scoreboard_state.trigger_top_mini_sparkle()
	if scoreboard_state.has_method("start"):
		var player_score := int(score_result.get("player_score", 0))
		var boss_score := int(score_result.get("boss_score", 0))
		var match_finished := bool(score_result.get("match_finished", false))
		var win_goal := int(score_result.get("win_goal", MatchScoreState.WIN_GOAL))
		var deuce_mode := bool(score_result.get("deuce_mode", false))
		var deuce_goal := int(score_result.get("deuce_goal", MatchScoreState.DEUCE_GOAL_BASE))
		if _method_accepts_argument_count(scoreboard_state, "start", 7):
			scoreboard_state.start(
				player_score,
				boss_score,
				match_finished,
				scoring_side,
				win_goal,
				deuce_mode,
				deuce_goal
			)
		elif _method_accepts_argument_count(scoreboard_state, "start", 5):
			scoreboard_state.start(player_score, boss_score, match_finished, scoring_side, win_goal)
		else:
			scoreboard_state.start(player_score, boss_score, match_finished, scoring_side)
		if scoreboard_state.has_method("sync_score_rules"):
			var registry: Object = deps.get("registry", null)
			var ember: Object = registry.get_cached_instance("ember_run_life_state") if registry != null and registry.has_method("get_cached_instance") else null
			scoreboard_state.sync_score_rules(deps.get("score_state", null), ember)


func _start_scoreboard_wait(deps: Dictionary) -> void:
	var round_state: Object = deps.get("round_state", null)
	if round_state != null and round_state.has_method("start_scoreboard_wait"):
		round_state.start_scoreboard_wait()


func _play_score_audio(scoring_side: String, score_result: Dictionary, deps: Dictionary) -> void:
	var audio: Object = deps.get("audio", null)
	if audio == null:
		return
	var perf_logger: Object = _get_perf_logger(deps)
	_stop_score_audio_loops(audio, perf_logger, "physics.score_event.audio.cleanup")
	var sample_start: int = _perf_begin(perf_logger)
	var is_player_stage_clear := (
		scoring_side == "player"
		and bool(score_result.get("match_finished", false))
	)
	var is_boss_match_defeat := (
		scoring_side == "boss"
		and bool(score_result.get("match_finished", false))
	)
	var perf_label := "physics.score_event.audio.round_set"
	if is_player_stage_clear and audio.has_method("play_stage_clear_gong"):
		audio.play_stage_clear_gong()
		perf_label = "physics.score_event.audio.stage_clear_gong"
	elif is_boss_match_defeat and audio.has_method("play_match_defeat"):
		# 보스의 결승점 = 플레이어 패배. 점수판이 뜨는 이 득점 경계에서 패배 스팅어를 울린다.
		audio.play_match_defeat()
		perf_label = "physics.score_event.audio.match_defeat"
	elif scoring_side == "player" and audio.has_method("play_round_victory"):
		audio.play_round_victory()
		perf_label = "physics.score_event.audio.round_victory"
	elif scoring_side == "boss" and audio.has_method("play_round_defeat"):
		audio.play_round_defeat()
		perf_label = "physics.score_event.audio.round_defeat"
	elif audio.has_method("play_round_set"):
		audio.play_round_set()
	_perf_end(perf_logger, perf_label, sample_start)


func _method_accepts_argument_count(target: Object, method_name: String, argument_count: int) -> bool:
	if target == null:
		return false
	for method_value in target.get_method_list():
		var method_info: Dictionary = method_value if method_value is Dictionary else {}
		if str(method_info.get("name", "")) != method_name:
			continue
		var args: Array = method_info.get("args", [])
		return args.size() >= argument_count
	return false


func _stop_score_audio_loops(
	audio: Object,
	perf_logger: Object = null,
	label: String = "physics.score_event.audio.cleanup"
) -> void:
	var sample_start: int = _perf_begin(perf_logger)
	GameplayLoopAudioCleanup.stop_all(audio)
	_perf_end(perf_logger, label, sample_start)


func _queue_pandora_legacy_selection(
	scoring_side: String,
	score_result: Dictionary,
	deps: Dictionary
) -> void:
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null:
		return
	# Match-ending points have no next-round reward window: no serve follows, so a
	# selection queued here survives into the NEXT stage and opens after its first
	# round regardless of outcome. Normalize instead of queueing. This is the match
	# half of the boundary rule; match_reset_controller.reset_for_stage_transition
	# owns the other half. Both sides are normalized — a lost match ends the window
	# just as surely as a won one.
	if bool(score_result.get("match_finished", false)):
		if mythic_item_runtime.has_method("normalize_pandora_legacy_selection_for_boundary"):
			mythic_item_runtime.normalize_pandora_legacy_selection_for_boundary()
		return
	if scoring_side != "player":
		return
	if not mythic_item_runtime.has_method("try_queue_pandora_legacy_round_win"):
		return
	mythic_item_runtime.try_queue_pandora_legacy_round_win(deps)


func _queue_adversity_armor_after_loss(scoring_side: String, score_result: Dictionary, deps: Dictionary) -> void:
	if scoring_side != "boss":
		return
	if bool(score_result.get("match_finished", false)):
		return
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("try_queue_adversity_armor_after_loss"):
		return
	mythic_item_runtime.try_queue_adversity_armor_after_loss(deps)


func _try_negate_boss_score(scoring_side: String, score_state: Object, deps: Dictionary, callbacks: Dictionary) -> bool:
	if scoring_side != "boss":
		return false
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("try_trigger_foul_whistle"):
		return false
	var loss_type: String = "deuce" if _is_deuce_mode(score_state) else "round"
	if not bool(mythic_item_runtime.try_trigger_foul_whistle(loss_type, deps)):
		return false
	var audio: Object = deps.get("audio", null)
	if audio != null:
		_stop_score_audio_loops(audio)
	_start_boss_score_cancel_round_hold(deps, callbacks)
	return true


func _try_trigger_revival(scoring_side: String, score_state: Object, deps: Dictionary, callbacks: Dictionary) -> bool:
	if scoring_side != "boss" or not _would_score_finish(score_state, scoring_side):
		return false
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("try_trigger_revival"):
		return false
	var loss_type: String = "deuce" if _is_deuce_mode(score_state) else "round"
	if not bool(mythic_item_runtime.try_trigger_revival(loss_type, deps)):
		return false
	var audio: Object = deps.get("audio", null)
	if audio != null:
		_stop_score_audio_loops(audio)
	_start_boss_score_cancel_stage_hold(deps, callbacks)
	return true


func _try_start_odins_eye_death_sequence(scoring_side: String, score_state: Object, deps: Dictionary) -> bool:
	if scoring_side != "boss":
		return false
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null:
		return false
	if not (
		mythic_item_runtime.has_method("is_odins_eye_penalty_active")
		and mythic_item_runtime.has_method("begin_odins_eye_death_sequence")
	):
		return false
	if not bool(mythic_item_runtime.is_odins_eye_penalty_active()):
		return false
	var loss_type: String = "deuce" if _is_deuce_mode(score_state) else "round"
	if not bool(mythic_item_runtime.begin_odins_eye_death_sequence(loss_type)):
		return false
	var audio: Object = deps.get("audio", null)
	if audio != null:
		_stop_score_audio_loops(audio)
		# odindeath.wav는 t=0 원샷 — 사망 타임라인(4.5s, BANG=1.92s)이 이
		# 재생 시점 기준으로 정렬된다. 루프 정지 후에 재생해야 잘리지 않는다.
		if audio.has_method("play_odins_eye_death"):
			audio.play_odins_eye_death()
	_hide_ball_for_odins_eye_event(deps)
	_sync_mythic_owner(mythic_item_runtime, deps)
	return true


func _try_trigger_odins_eye_revival(scoring_side: String, score_state: Object, deps: Dictionary) -> bool:
	if scoring_side != "boss":
		return false
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("try_trigger_odins_eye_revival"):
		return false
	var loss_type: String = "deuce" if _is_deuce_mode(score_state) else "round"
	if not bool(mythic_item_runtime.try_trigger_odins_eye_revival(loss_type)):
		return false
	var audio: Object = deps.get("audio", null)
	if audio != null:
		_stop_score_audio_loops(audio)
		# odinchange.wav는 t=0 원샷 — 부활 타임라인(3.75s, BANG=3.20s)이 이
		# 재생 시점 기준으로 정렬된다.
		if audio.has_method("play_odins_eye_change"):
			audio.play_odins_eye_change()
	_hide_ball_for_odins_eye_event(deps)
	_sync_mythic_owner(mythic_item_runtime, deps)
	return true


func _clear_odins_eye_penalty_after_player_victory(scoring_side: String, deps: Dictionary) -> void:
	# §8 boundary policy (docs/odins_eye_port_plan.md): a player rally win during
	# the Odin penalty form clears the penalty AND re-arms revival
	# (clear_after_victory -> revival_used = false). Gated on penalty_active so a
	# normal player score never touches Odin state. Without this, the penalty
	# leaks past the rally win and the next boss score routes into the death
	# sequence even though the player had scored in between.
	if scoring_side != "player":
		return
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null:
		return
	if not (
		mythic_item_runtime.has_method("is_odins_eye_penalty_active")
		and mythic_item_runtime.has_method("clear_odins_eye_after_victory")
	):
		return
	if not bool(mythic_item_runtime.is_odins_eye_penalty_active()):
		return
	mythic_item_runtime.clear_odins_eye_after_victory()
	_sync_mythic_owner(mythic_item_runtime, deps)


func _hide_ball_for_odins_eye_event(deps: Dictionary) -> void:
	var owner_value: Variant = deps.get("owner", null)
	if not (typeof(owner_value) == TYPE_OBJECT and is_instance_valid(owner_value)):
		return
	var owner: Object = owner_value as Object
	var hidden_pos := Vector2(-100.0, -100.0)
	owner.set("ball_pos", hidden_pos)
	owner.set("ball_pos_prev", hidden_pos)
	owner.set("ball_vel", Vector2.ZERO)
	owner.set("ball_active", false)
	# Score events run on physics ticks; see battle_scene_shell.request_battle_redraw.
	if owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
	elif owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _sync_mythic_owner(mythic_item_runtime: Object, deps: Dictionary) -> void:
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("_sync_owner"):
		return
	var owner: Object = deps.get("owner", null)
	if owner == null:
		return
	mythic_item_runtime._sync_owner(owner, deps.get("registry", null))


func _would_score_finish(score_state: Object, scoring_side: String) -> bool:
	if score_state != null and score_state.has_method("would_score_finish"):
		return bool(score_state.would_score_finish(scoring_side))
	var snapshot: Dictionary = score_state.get_snapshot() if score_state != null and score_state.has_method("get_snapshot") else {}
	var player_score := int(snapshot.get("player_score", 0))
	var boss_score := int(snapshot.get("boss_score", 0))
	var win_goal := int(snapshot.get("win_goal", MatchScoreState.WIN_GOAL))
	var deuce_goal := int(snapshot.get("deuce_goal", MatchScoreState.DEUCE_GOAL_BASE))
	if scoring_side == "player":
		player_score += 1
	elif scoring_side == "boss":
		boss_score += 1
	if bool(snapshot.get("deuce_mode", false)):
		# 사다리 정본은 match_score_state.resolve_deuce_goal 하나뿐이다.
		# 여기에 리터럴로 재구현하면(과거 5/7 사본) 룰 변경 시 조용히 갈린다.
		if player_score == boss_score:
			deuce_goal = maxi(deuce_goal, MatchScoreState.resolve_deuce_goal(player_score))
		return player_score >= deuce_goal or boss_score >= deuce_goal
	return player_score >= win_goal or boss_score >= win_goal


func _is_deuce_mode(score_state: Object) -> bool:
	if score_state != null and score_state.has_method("get_snapshot"):
		var snapshot: Dictionary = score_state.get_snapshot()
		return bool(snapshot.get("deuce_mode", false))
	var value: Variant = score_state.get("deuce_mode") if score_state != null else false
	return bool(value) if value != null else false


func _start_boss_score_cancel_round_hold(deps: Dictionary, callbacks: Dictionary) -> void:
	var round_state: Object = deps.get("round_state", null)
	if round_state == null:
		_call_callback(callbacks, "reset_ball", deps)
		return
	if round_state.has_method("set_player_serves"):
		round_state.set_player_serves(true)
	if round_state.has_method("reset_round_wait"):
		round_state.reset_round_wait()
	if round_state.has_method("start_round_restart_notice"):
		round_state.start_round_restart_notice()
	# 반전결 연출이 "재시작!" 을 직접 그린다(2026-10-05): 일반 알림은 그리지 않고, 서브 보류를 리셋 박자까지 늘린다
	# (1초 알림이 리셋 박자 1.17초보다 먼저 끝나 그 사이 서브하면 리셋이 공을 되돌려 놓았다).
	if round_state.has_method("hold_round_restart_notice"):
		var foul_whistle_runtime := preload("res://scripts/items/mythic_item_foul_whistle_runtime.gd")
		round_state.hold_round_restart_notice(
			foul_whistle_runtime.RESTART_NOTICE_PRESENTER,
			foul_whistle_runtime.HOLD_UNTIL_RESET_SECONDS
		)


func _start_boss_score_cancel_stage_hold(deps: Dictionary, callbacks: Dictionary) -> void:
	# Pygame canonical 윤회의 부적: revert the lethal point, then call
	# main(restart_stage) which resets player_score / boss_score / round_wins /
	# round_losses to 0 and clears stage-level skill / weather state, while
	# leaving inventory, equipment, perks, and dash tokens intact.
	var score_state: Object = deps.get("score_state", null)
	if score_state != null and score_state.has_method("reset"):
		if score_state.has_method("is_ember_mode") and score_state.is_ember_mode():
			# The item cancels the unconfirmed lethal point. Restart the boss,
			# keeping confirmed losses and the run's remaining ember authoritative.
			score_state.force_score(0, score_state.boss_score)
		else:
			score_state.reset()
	var scoreboard_state: Object = deps.get("scoreboard_state", null)
	if scoreboard_state != null and scoreboard_state.has_method("reset"):
		scoreboard_state.reset()
	var match_reset_controller: Object = deps.get("match_reset_controller", null)
	if match_reset_controller != null and match_reset_controller.has_method("reset_stage_state"):
		match_reset_controller.reset_stage_state(deps)
	var round_state: Object = deps.get("round_state", null)
	if round_state != null:
		if round_state.has_method("set_player_serves"):
			round_state.set_player_serves(true)
		if round_state.has_method("reset_round_wait"):
			round_state.reset_round_wait()
		if round_state.has_method("start_round_restart_notice"):
			round_state.start_round_restart_notice()
	_call_callback(callbacks, "reset_ball", deps)


func _apply_stage_score_reaction(scoring_side: String, deps: Dictionary) -> void:
	var stage_background: Object = deps.get("stage_background", null)
	if stage_background == null or not stage_background.has_method("set_expression"):
		return
	if scoring_side == "player":
		stage_background.set_expression("sad")
	elif scoring_side == "boss":
		stage_background.set_expression("happy")


func _apply_stage3_kuromi_score_reaction(scoring_side: String, score_result: Dictionary, deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 3:
		return
	var stage3_boss_skill_state: Object = deps.get("stage3_boss_skill_state", null)
	if stage3_boss_skill_state != null and stage3_boss_skill_state.has_method("handle_score_event"):
		stage3_boss_skill_state.handle_score_event(scoring_side, score_result, deps)


func _apply_stage2_variant_score_reaction(scoring_side: String, score_result: Dictionary, deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 2:
		return
	var stage2_boss_skill_state: Object = deps.get("stage2_boss_skill_state", null)
	if stage2_boss_skill_state != null and stage2_boss_skill_state.has_method("handle_score_event"):
		stage2_boss_skill_state.handle_score_event(scoring_side, score_result, deps)


func _apply_stage4_score_reaction(scoring_side: String, score_result: Dictionary, deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 4:
		return
	var stage4_map_state: Object = deps.get("stage4_map_state", null)
	if stage4_map_state != null and stage4_map_state.has_method("handle_score_event"):
		stage4_map_state.handle_score_event(scoring_side, score_result, deps)


func _clear_stage4_round_boundary_fx(deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 4:
		return
	var stage4_ponk_skill_state: Object = deps.get("stage4_ponk_skill_state", null)
	if stage4_ponk_skill_state != null and stage4_ponk_skill_state.has_method("reset_round"):
		stage4_ponk_skill_state.reset_round(deps)


func _clear_common_vision_round_boundary_fx(deps: Dictionary) -> void:
	var gaksital_vision_state: Object = deps.get("gaksital_vision_chosik_state", null)
	if gaksital_vision_state != null and gaksital_vision_state.has_method("reset_round"):
		gaksital_vision_state.reset_round()
	var yeonmyo_vision_state: Object = deps.get("yeonmyo_vision_chosik_state", null)
	if yeonmyo_vision_state != null and yeonmyo_vision_state.has_method("reset_round"):
		yeonmyo_vision_state.reset_round(deps)
	# 땅굴파기 잠행·바위벽·흙더미는 득점 경계에서 내린다(라운드 리셋과 같은 정리).
	var molewang_vision_state: Object = deps.get("molewang_vision_chosik_state", null)
	if molewang_vision_state != null and molewang_vision_state.has_method("reset_round"):
		molewang_vision_state.reset_round(deps)


func _clear_stage2_round_boundary_fx(deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 2:
		return
	var stage2_background: Object = deps.get("stage_background", null)
	if stage2_background == null:
		stage2_background = deps.get("stage2_pillar_background", null)
	if stage2_background != null and stage2_background.has_method("reset_round"):
		stage2_background.reset_round(deps)


func _clear_stage5_round_boundary_fx(deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 5:
		return
	var stage5_hongryun_state: Object = deps.get("stage5_hongryun_state", null)
	if stage5_hongryun_state != null and stage5_hongryun_state.has_method("reset_round"):
		stage5_hongryun_state.reset_round()
	var stage5_hongryun_fire_machine_event: Object = deps.get("stage5_hongryun_fire_machine_event", null)
	if stage5_hongryun_fire_machine_event != null and stage5_hongryun_fire_machine_event.has_method("reset_round"):
		stage5_hongryun_fire_machine_event.reset_round()
	var stage5_hongryun_actor_renderer: Object = deps.get("stage5_hongryun_actor_renderer", null)
	if stage5_hongryun_actor_renderer == null:
		return
	if stage5_hongryun_actor_renderer.has_method("reset_round_fx"):
		stage5_hongryun_actor_renderer.reset_round_fx()
	elif stage5_hongryun_actor_renderer.has_method("reset"):
		stage5_hongryun_actor_renderer.reset()


func _clear_stage6_round_boundary_fx(deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 6:
		return
	var stage6_tetriser_state: Object = deps.get("stage6_tetriser_state", null)
	if stage6_tetriser_state != null and stage6_tetriser_state.has_method("reset_round"):
		stage6_tetriser_state.reset_round()


func _apply_stage7_score_boundary(scoring_side: String, score_result: Dictionary, deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 7:
		return
	var stage7_akamu_state: Object = deps.get("stage7_akamu_state", null)
	if stage7_akamu_state == null:
		return
	if stage7_akamu_state.has_method("handle_score_event"):
		stage7_akamu_state.handle_score_event(scoring_side, score_result)
	# 확정 점수 세대(총 득점 수)로 0.7 게이지 캐리를 정확히 1회 적용.
	# 이후의 일반 볼-리셋 정리는 reset_round(트랜지언트 전용)만 태운다.
	if stage7_akamu_state.has_method("apply_score_round_carry"):
		var round_generation: int = int(score_result.get("player_score", 0)) + int(score_result.get("boss_score", 0))
		stage7_akamu_state.apply_score_round_carry(round_generation)
	var stage_background: Object = deps.get("stage_background", null)
	if stage_background != null and stage_background.has_method("trigger_excitement"):
		stage_background.trigger_excitement()


func _get_battle_resources(deps: Dictionary) -> Object:
	var resources_value: Variant = deps.get("battle_resources", null)
	if typeof(resources_value) == TYPE_OBJECT and is_instance_valid(resources_value):
		return resources_value as Object
	var registry_value: Variant = deps.get("registry", null)
	if typeof(registry_value) == TYPE_OBJECT and is_instance_valid(registry_value):
		var registry: Object = registry_value as Object
		if registry.has_method("get_instance"):
			var registry_resources: Variant = registry.get_instance("battle_resources")
			if typeof(registry_resources) == TYPE_OBJECT and is_instance_valid(registry_resources):
				return registry_resources as Object
	return null


func _get_selected_character_type(deps: Dictionary) -> String:
	var explicit_value: String = str(deps.get("selected_character_type", "")).strip_edges()
	if explicit_value != "":
		return _character_runtime.normalize(explicit_value)
	return _character_runtime.normalize(_get_owner_value(deps, "selected_character_type", "smasher"))


func _get_current_stage(deps: Dictionary) -> int:
	if deps.has("current_stage"):
		return int(deps.get("current_stage", 1))
	return int(_get_owner_value(deps, "current_stage", 1))


func _get_owner_value(deps: Dictionary, key: String, fallback: Variant) -> Variant:
	var owner_value: Variant = deps.get("owner", null)
	if not (typeof(owner_value) == TYPE_OBJECT and is_instance_valid(owner_value)):
		return fallback
	var owner: Object = owner_value as Object
	var value: Variant = owner.get(key)
	return value if value != null else fallback


func _call_callback(callbacks: Dictionary, key: String, deps: Dictionary) -> void:
	var perf_logger := _get_perf_logger(deps)
	var started := _perf_begin(perf_logger)
	var callback: Callable = callbacks.get(key, Callable())
	if callback.is_valid():
		callback.call()
	_perf_end(perf_logger, "physics.score_event.callback." + key, started)


func _get_perf_logger(deps: Dictionary) -> Object:
	var perf_logger: Variant = deps.get("perf_logger", null)
	if typeof(perf_logger) == TYPE_OBJECT and is_instance_valid(perf_logger):
		return perf_logger as Object
	return null


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
