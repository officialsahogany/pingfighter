extends RefCounted

var combat_checkpoint_gate: RefCounted

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const EmberScoreDisplay := preload("res://scripts/hud/ember_score_display.gd")
const EmberVictoryFxHost := preload("res://scripts/hud/ember_victory_fx_host.gd")
const EmberPanel := preload("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")
const VictoryAzaleaTimeline := preload("res://scripts/hud/victory_azalea_timeline.gd")

const UPDATE_NONE := 0
const UPDATE_START_SERVE := 1
const UPDATE_RESET_GAME := 2

const SCOREBOARD_FADE_IN_DURATION := 15.0 / 60.0
const SCOREBOARD_HOLD_DURATION := 90.0 / 60.0
const SCOREBOARD_TOTAL_DURATION := SCOREBOARD_FADE_IN_DURATION + SCOREBOARD_HOLD_DURATION
const SCOREBOARD_FINAL_VICTORY_HOLD_DURATION := 165.0 / 60.0
const SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION := (
	SCOREBOARD_FADE_IN_DURATION + SCOREBOARD_FINAL_VICTORY_HOLD_DURATION
)
const TOP_MINI_SCORE_SPARKLE_DURATION := 0.16
# Ember mode: the lost flame burns out on the scroll half a second later than the
# painted timeline (user request 2026-09-12), so the round scroll holds that much longer.
const EMBER_BURN_OUT_DELAY: float = EmberPanel.BURN_OUT_DELAY
const EMBER_BURN_OUT_CUE_TIME: float = EmberPanel.BURN_OUT_DELAY + EmberPanel.SHAKE_START
const EMBER_DEFEAT_EMBLEM_HOLD: float = EmberPanel.DEFEAT_EMBLEM_HOLD

const VICTORY_MARGIN_PHASE_MINUS_REVEAL := "minus_reveal"
const VICTORY_MARGIN_PHASE_SCORE_MIRAGE := "score_mirage"
const VICTORY_MARGIN_PHASE_DEDUCTION_REVEAL := "deduction_reveal"
const VICTORY_MARGIN_MINUS_REVEAL_DURATION := 1.5
const VICTORY_MARGIN_SCORE_MIRAGE_DURATION := 1.0
const VICTORY_MARGIN_DEDUCTION_REVEAL_DURATION := 1.25
const VICTORY_MARGIN_DEDUCTION_REVEAL_START := (
	VICTORY_MARGIN_MINUS_REVEAL_DURATION + VICTORY_MARGIN_SCORE_MIRAGE_DURATION
)
const VICTORY_MARGIN_TOTAL_DURATION := (
	VICTORY_MARGIN_DEDUCTION_REVEAL_START + VICTORY_MARGIN_DEDUCTION_REVEAL_DURATION
)

var active: bool = false
var timer: float = 0.0
var animation_frame: int = 0
var player_points: int = 0
var boss_points: int = 0
var win_goal: int = MatchScoreState.WIN_GOAL
var deuce_mode: bool = false
var deuce_goal: int = MatchScoreState.DEUCE_GOAL_BASE
var pending_game_reset: bool = false
var last_scoring_side: String = ""
var top_mini_score_sparkle_timer: float = 0.0
var _victory_margin_transform_active := false
var _victory_margin_elapsed := 0.0
var _victory_margin_reward_amount := 0
var _victory_margin_finish_callback := Callable()
var _victory_margin_game_audio: Object = null
var _victory_margin_reward_audio_played := false
var _victory_margin_finish_emitted := false
var _victory_petal_exit_elapsed := -1.0
var _victory_petal_motion_elapsed := 0.0
var _final_victory_handoff_pending := false
var _score_rules: Object = MatchScoreState.new()
var _ember_projection: Object = null
var _ember_round_event: Dictionary = {}
# 혼란의 틈(날씨) 라운드 요약: 쪽별 {from, to}. 한 라운드에 여러 불씨가 꺼진 경우만 다리
# (weather_rift_round_bridge)가 최종 득점 직후 넘긴다. 다음 start()/reset() 이 지운다.
var _ember_round_burns: Dictionary = {}
var _ember_burn_out_cued := false
var _ember_burn_out_cue_pending := false
# 첫 소멸음 뒤에 차례로 울린 추가 소멸음 수(꺼지는 불씨마다 한 번).
var _ember_burn_out_extra_cues := 0
const EMPTY_EMBER_EVENT: Dictionary = {}
var _ember_victory_mode := false
var _ember_victory_finish_pending := false
var _ember_victory_skipped := false
var _ember_victory_fx: Node2D
# 득점의 손맛 실험(B1 득점 박자): 두루마리가 덮기 전에 멈춘 필드를 보여 주는 시간. 이 동안 timer 는 0 에
# 머물러 오버레이 알파·결과 스프라이트·타임라인이 전부 첫 프레임에 선다. 실험이 꺼져 있으면 늘 0 이다.
var _impact_hold_remaining := 0.0
const IMPACT_HOLD_EPSILON := 0.0001
const IMPACT_HOLD_MAX_SEC := 1.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_ember_victory_fx):
		_ember_victory_fx.tear_down()
		if _ember_victory_fx.get_parent() != null:
			_ember_victory_fx.get_parent().remove_child(_ember_victory_fx)
		_ember_victory_fx.free()


func prewarm_ember_victory_fx(capacity: int = 16, canvas: Node = null) -> bool:
	if not is_instance_valid(_ember_victory_fx):
		_ember_victory_fx = EmberVictoryFxHost.new()
	if not _ember_victory_fx.prewarm(maxi(capacity, win_goal)):
		return false
	if canvas != null and _ember_victory_fx.get_parent() == null:
		_ember_victory_fx.attach_to_canvas(canvas)
	return true


func sync_ember_victory_fx(canvas: CanvasItem, offset: Vector2, size: Vector2) -> void:
	if is_instance_valid(_ember_victory_fx):
		_ember_victory_fx.sync_layout(canvas, offset, size)


func get_ember_victory_fx_host() -> Node2D:
	return _ember_victory_fx if is_instance_valid(_ember_victory_fx) else null


func is_ember_victory_transform_active() -> bool:
	return _ember_victory_mode and _victory_margin_transform_active


func get_ember_victory_display_amount(settled_amount: int) -> int:
	if is_ember_victory_transform_active():
		return maxi(0, settled_amount - (_victory_margin_reward_amount - EmberVictoryFxHost.arrivals_at(_victory_margin_reward_amount, _victory_margin_elapsed)))
	return settled_amount


# One read of the animation boundary supplies both top-bar currency values.
var _top_bar_muhon_values: Dictionary = {}
var _top_bar_muhon_amount := -1
var _top_bar_muhon_pulse := -1.0
var _top_bar_muhon_target := false


func peek_top_bar_muhon(settled_amount: int) -> Dictionary:
	var amount := settled_amount
	var pulse := 0.0
	if _ember_victory_mode and _victory_margin_transform_active:
		amount = maxi(0, settled_amount - (_victory_margin_reward_amount - EmberVictoryFxHost.arrivals_at(_victory_margin_reward_amount, _victory_margin_elapsed)))
		if is_instance_valid(_ember_victory_fx) and _ember_victory_fx.hud_available:
			pulse = EmberVictoryFxHost.pulse_at(_victory_margin_reward_amount, _victory_margin_elapsed)
	var target_active := _final_victory_handoff_pending or (_ember_victory_mode and _victory_margin_transform_active)
	if amount != _top_bar_muhon_amount or pulse != _top_bar_muhon_pulse or target_active != _top_bar_muhon_target:
		_top_bar_muhon_amount = amount
		_top_bar_muhon_pulse = pulse
		_top_bar_muhon_target = target_active
		_top_bar_muhon_values = {"tower_muhon_hud_visible": true, "tower_muhon_hud_amount": amount, "tower_muhon_hud_pulse": pulse,
			"tower_muhon_hud_target_active": target_active}
		_top_bar_muhon_values.make_read_only()
	return _top_bar_muhon_values


func get_ember_victory_hud_pulse() -> float:
	if not is_ember_victory_transform_active() or not is_instance_valid(_ember_victory_fx) or not _ember_victory_fx.hud_available:
		return 0.0
	return EmberVictoryFxHost.pulse_at(_victory_margin_reward_amount, _victory_margin_elapsed)


func sync_ember_victory_hud_target(renderer: Object, offset: Vector2, size: Vector2, context: Dictionary, lod: bool) -> void:
	# The pillar drawer calls this every frame; rebuilding the currency layout
	# (two text measurements) is only worth it from the final-victory handoff
	# until the transform ends.
	if not (_final_victory_handoff_pending or is_ember_victory_transform_active()):
		return
	if is_instance_valid(_ember_victory_fx) and renderer != null:
		_ember_victory_fx.sync_hud_target(renderer.build_muhon_hud_icon_center(offset, size, context), renderer.build_muhon_hud_icon_radius(offset, size, context), lod)


func finish_ember_victory_on_physics() -> void:
	if _ember_victory_finish_pending:
		_ember_victory_finish_pending = false
		_finish_victory_margin_transform_once()


func reset() -> void:
	combat_checkpoint_gate = null
	_ember_projection = null
	_ember_round_event.clear()
	_ember_round_burns.clear()
	_ember_burn_out_cued = false
	_ember_burn_out_cue_pending = false
	_ember_burn_out_extra_cues = 0
	_score_rules.reset()
	_reset_victory_margin_transform()
	active = false
	timer = 0.0
	animation_frame = 0
	player_points = 0
	boss_points = 0
	win_goal = MatchScoreState.WIN_GOAL
	deuce_mode = false
	deuce_goal = MatchScoreState.DEUCE_GOAL_BASE
	pending_game_reset = false
	last_scoring_side = ""
	top_mini_score_sparkle_timer = 0.0
	_impact_hold_remaining = 0.0


func start(
	new_player_points: int,
	new_boss_points: int,
	new_pending_game_reset: bool,
	new_last_scoring_side: String = "",
	new_win_goal: int = MatchScoreState.WIN_GOAL,
	new_deuce_mode: bool = false,
	new_deuce_goal: int = MatchScoreState.DEUCE_GOAL_BASE
) -> void:
	_reset_victory_margin_transform()
	_ember_round_event.clear()
	_ember_round_burns.clear()
	_ember_burn_out_cued = false
	_ember_burn_out_cue_pending = false
	_ember_burn_out_extra_cues = 0
	player_points = new_player_points
	boss_points = new_boss_points
	win_goal = max(1, new_win_goal)
	deuce_mode = new_deuce_mode
	deuce_goal = clampi(
		new_deuce_goal,
		MatchScoreState.DEUCE_GOAL_BASE,
		MatchScoreState.DEUCE_GOAL_MAX
	)
	pending_game_reset = new_pending_game_reset
	last_scoring_side = new_last_scoring_side
	timer = 0.0
	animation_frame = 0
	_impact_hold_remaining = 0.0
	active = true
	_score_rules.reset()
	_score_rules.force_score(player_points, boss_points)
	_score_rules.deuce_mode = deuce_mode
	_score_rules.deuce_goal = deuce_goal


func sync_score_rules(score: Object, ember: Object = null) -> void:
	_ember_round_event.clear()
	if ember != null:
		_ember_projection = ember
		# Snapshot once at the score boundary; draw calls only borrow this record.
		_ember_round_event = ember.last_event.duplicate()
	if score == null or not score.has_method("is_ember_mode") or not score.is_ember_mode():
		return
	_score_rules.configure_ember_goal(score.get_loss_goal(), score.get_win_goal())
	_score_rules.force_score(player_points, boss_points)
	win_goal = int(score.get_win_goal())
	deuce_mode = false
	if is_instance_valid(_ember_victory_fx):
		_ember_victory_fx.prewarm(maxi(16, win_goal))


func is_ember_mode() -> bool:
	return bool(_score_rules.is_ember_mode())


func is_match_won() -> bool:
	return bool(_score_rules.is_match_won())


func is_player_defeated() -> bool:
	return bool(_score_rules.is_player_defeated())


func get_loss_goal() -> int:
	return int(_score_rules.get_loss_goal())


func is_last_ember_both() -> bool:
	return bool(_score_rules.is_last_ember_both())


func update_scoreboard(delta: float) -> int:
	if not active:
		return UPDATE_NONE
	if _victory_margin_transform_active or _final_victory_handoff_pending:
		return UPDATE_NONE
	if _impact_hold_remaining > 0.0:
		# 득점 박자: 시계를 세우고 남은 박자만 깎는다. 넘친 몫은 버린다(한 프레임 이하).
		# 부동소수 찌꺼기(0.4 - 0.1×4 ≈ 3e-17)가 한 프레임을 더 잡지 않게 작은 값은 0 으로 붙인다(GRT-037).
		_impact_hold_remaining = maxf(0.0, _impact_hold_remaining - maxf(0.0, delta))
		if _impact_hold_remaining < IMPACT_HOLD_EPSILON:
			_impact_hold_remaining = 0.0
		return UPDATE_NONE

	timer += delta
	animation_frame = int(floor(timer * 60.0))
	if not _ember_burn_out_cued and timer >= EMBER_BURN_OUT_CUE_TIME and has_ember_burn_out():
		# One cue per burning flame, raised on the update that crosses its flare start.
		_ember_burn_out_cued = true
		_ember_burn_out_cue_pending = true
	elif (
		_ember_burn_out_cued
		and _ember_burn_out_extra_cues < get_ember_burn_count() - 1
		and timer >= EMBER_BURN_OUT_CUE_TIME + EmberPanel.BURN_STAGGER * float(_ember_burn_out_extra_cues + 1)
	):
		_ember_burn_out_extra_cues += 1
		_ember_burn_out_cue_pending = true
	if timer < get_total_duration():
		return UPDATE_NONE

	var result: int = UPDATE_RESET_GAME if pending_game_reset else UPDATE_START_SERVE
	if combat_checkpoint_gate != null:
		result = combat_checkpoint_gate.filter_result(result)
		if result == UPDATE_NONE:
			timer = get_total_duration()
			animation_frame = int(floor(timer * 60.0))
			return UPDATE_NONE
	if (
		result == UPDATE_RESET_GAME
		and last_scoring_side == "player"
		and is_match_won()
	):
		# The process-side scoreboard driver defers this result until the next
		# physics tick. Hold the fully settled scroll through that handoff so the
		# in-place deduction transform cannot expose a blank render frame.
		_final_victory_handoff_pending = true
		timer = get_total_duration()
		animation_frame = int(floor(timer * 60.0))
		return result
	active = false
	timer = 0.0
	animation_frame = 0
	pending_game_reset = false
	return result


func start_victory_margin_transform(
	registry: Object,
	reward_amount: int,
	finish_callback: Callable
) -> bool:
	if (
		not _final_victory_handoff_pending
		or _victory_margin_transform_active
		or last_scoring_side != "player"
		or not is_match_won()
		or is_ember_mode()
		or reward_amount != player_points - boss_points
	):
		return false
	_final_victory_handoff_pending = false
	_victory_margin_transform_active = true
	_victory_margin_elapsed = 0.0
	_victory_margin_reward_amount = reward_amount
	_victory_margin_finish_callback = finish_callback
	_victory_margin_game_audio = _get_instance(registry, "game_audio")
	_victory_margin_reward_audio_played = false
	_victory_margin_finish_emitted = false
	# Reactivate the same scoreboard at its fully settled final-victory frame.
	# The scroll, plaque, footer, actor result pose, and score snapshot therefore
	# remain continuous while only the score-panel contents transform.
	timer = SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION
	animation_frame = int(floor(timer * 60.0))
	pending_game_reset = true
	active = true
	return true


func start_ember_victory_transform(registry: Object, reward: Dictionary, finish_callback: Callable) -> bool:
	var record: Dictionary = reward.get("record", {})
	var count := int(record.get("boss_ember_total", 0))
	if (not _final_victory_handoff_pending or _victory_margin_transform_active
		or last_scoring_side != "player" or not is_match_won() or not is_ember_mode()
		or count <= 0 or count != int(reward.get("amount", 0)) or count != win_goal):
		return false
	if not is_instance_valid(_ember_victory_fx) or not _ember_victory_fx.begin(count):
		return false
	_final_victory_handoff_pending = false
	_ember_victory_mode = true
	_victory_margin_transform_active = true
	_victory_margin_elapsed = 0.0
	_victory_margin_reward_amount = count
	_victory_margin_finish_callback = finish_callback
	_victory_margin_game_audio = _get_instance(registry, "game_audio")
	_victory_margin_reward_audio_played = false
	_victory_margin_finish_emitted = false
	timer = SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION
	animation_frame = int(floor(timer * 60.0))
	pending_game_reset = true
	active = true
	return true


func release_final_victory_handoff() -> bool:
	if not _final_victory_handoff_pending:
		return false
	_final_victory_handoff_pending = false
	active = false
	timer = 0.0
	animation_frame = 0
	pending_game_reset = false
	return true


func update_victory_margin_transform(delta: float, defer_ember_finish: bool = false) -> void:
	if not _victory_margin_transform_active:
		return
	# Real presentation time keeps the original gentle sway moving while the
	# scoreboard is held. Skip changes reward progress, never this clock.
	_victory_petal_motion_elapsed += maxf(0.0, delta)
	if is_victory_petal_exit_active():
		_victory_petal_exit_elapsed = minf(VictoryAzaleaTimeline.EXIT_DURATION, _victory_petal_exit_elapsed + maxf(0.0, delta))
		if _victory_petal_exit_elapsed >= VictoryAzaleaTimeline.EXIT_DURATION:
			if _ember_victory_mode and defer_ember_finish:
				_ember_victory_finish_pending = true
			else:
				_finish_victory_margin_transform_once()
		return
	if _ember_victory_mode:
		var duration := EmberVictoryFxHost.total_duration(_victory_margin_reward_amount)
		_victory_margin_elapsed = minf(duration, _victory_margin_elapsed + maxf(0, delta))
		if is_instance_valid(_ember_victory_fx):
			_ember_victory_fx.sample(_victory_margin_elapsed, delta)
		if EmberVictoryFxHost.arrivals_at(_victory_margin_reward_amount, _victory_margin_elapsed) > 0:
			_play_victory_margin_reward_audio_once()
		if _victory_margin_elapsed >= duration:
			_begin_victory_petal_exit()
		return
	_victory_margin_elapsed = minf(
		VICTORY_MARGIN_TOTAL_DURATION,
		_victory_margin_elapsed + maxf(0.0, delta)
	)
	if _victory_margin_elapsed >= VICTORY_MARGIN_DEDUCTION_REVEAL_START:
		_play_victory_margin_reward_audio_once()
	if _victory_margin_elapsed >= VICTORY_MARGIN_TOTAL_DURATION:
		_begin_victory_petal_exit()


func _begin_victory_petal_exit() -> void:
	# Keep the settled scroll and the existing input/update gate alive. The
	# continuation (soul ascension / replay / loot) is released only after exit.
	_victory_petal_exit_elapsed = 0.0
	if _ember_victory_mode and is_instance_valid(_ember_victory_fx):
		_ember_victory_fx.tear_down()


func is_victory_petal_exit_active() -> bool:
	return _victory_margin_transform_active and _victory_petal_exit_elapsed >= 0.0


func get_victory_petal_timer() -> float:
	if not active:
		return VictoryAzaleaTimeline.END_TIME
	if is_victory_petal_exit_active():
		return minf(VictoryAzaleaTimeline.END_TIME, VictoryAzaleaTimeline.HOLD_TIME + _victory_petal_exit_elapsed)
	return minf(timer, VictoryAzaleaTimeline.HOLD_TIME)


func get_victory_petal_motion_time() -> float:
	return timer + _victory_petal_motion_elapsed if active else 0.0


func handle_victory_margin_input(event: InputEvent) -> bool:
	if not _victory_margin_transform_active or not _is_victory_margin_skip_press(event):
		return false
	if is_victory_petal_exit_active():
		return true
	if _ember_victory_mode:
		if _ember_victory_skipped:
			return true
		_ember_victory_skipped = true
		_victory_margin_elapsed = _ember_victory_fx.snap_to_hud()
		_play_victory_margin_reward_audio_once()
		return true
	# A-B remains skippable, but the final Muhon total is an authored reward
	# beat. Once deduction_reveal begins, presses are consumed by the owning
	# battle input gate without advancing or finishing this timeline.
	if _victory_margin_elapsed >= VICTORY_MARGIN_DEDUCTION_REVEAL_START:
		return false
	_victory_margin_elapsed = VICTORY_MARGIN_DEDUCTION_REVEAL_START
	_play_victory_margin_reward_audio_once()
	return true


func is_victory_margin_transform_active() -> bool:
	return _victory_margin_transform_active


func is_final_victory_handoff_pending() -> bool:
	return _final_victory_handoff_pending


func get_victory_margin_phase() -> String:
	if _victory_margin_elapsed < VICTORY_MARGIN_MINUS_REVEAL_DURATION:
		return VICTORY_MARGIN_PHASE_MINUS_REVEAL
	if _victory_margin_elapsed < VICTORY_MARGIN_DEDUCTION_REVEAL_START:
		return VICTORY_MARGIN_PHASE_SCORE_MIRAGE
	return VICTORY_MARGIN_PHASE_DEDUCTION_REVEAL


func get_victory_margin_phase_progress() -> float:
	match get_victory_margin_phase():
		VICTORY_MARGIN_PHASE_MINUS_REVEAL:
			return clampf(
				_victory_margin_elapsed / VICTORY_MARGIN_MINUS_REVEAL_DURATION,
				0.0,
				1.0
			)
		VICTORY_MARGIN_PHASE_SCORE_MIRAGE:
			return clampf(
				(
					_victory_margin_elapsed
					- VICTORY_MARGIN_MINUS_REVEAL_DURATION
				) / VICTORY_MARGIN_SCORE_MIRAGE_DURATION,
				0.0,
				1.0
			)
		_:
			return clampf(
				(
					_victory_margin_elapsed
					- VICTORY_MARGIN_DEDUCTION_REVEAL_START
				) / VICTORY_MARGIN_DEDUCTION_REVEAL_DURATION,
				0.0,
				1.0
			)


func get_victory_margin_reward_amount() -> int:
	return _victory_margin_reward_amount


func get_victory_margin_elapsed() -> float:
	return _victory_margin_elapsed


func was_victory_margin_reward_audio_played() -> bool:
	return _victory_margin_reward_audio_played


func trigger_top_mini_sparkle() -> void:
	top_mini_score_sparkle_timer = TOP_MINI_SCORE_SPARKLE_DURATION


func update_top_mini_sparkle(delta: float) -> void:
	top_mini_score_sparkle_timer = max(0.0, top_mini_score_sparkle_timer - delta)


func is_active() -> bool:
	return active


# 득점의 손맛 실험(B1): 이번 두루마리를 sec 만큼 세운 채 시작한다. start() 직후에만 의미가 있고
# 다음 start()/reset() 이 지운다. 음수·비유한 값은 무시한다.
func set_impact_hold(sec: float) -> void:
	if not active or not is_finite(sec):
		return
	_impact_hold_remaining = clampf(sec, 0.0, IMPACT_HOLD_MAX_SEC)


func get_impact_hold_remaining() -> float:
	return _impact_hold_remaining


func get_timer() -> float:
	return timer


func get_overlay_alpha() -> float:
	return clamp(timer / max(0.001, SCOREBOARD_FADE_IN_DURATION), 0.0, 1.0)


func get_total_duration() -> float:
	if pending_game_reset and is_match_won():
		return SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION
	if has_ember_burn_out():
		# The delayed burn-out must settle before the scroll closes (SETTLE_V2 + delay < total).
		# 피드백28 C7: 한쪽을 비우는 소멸이면 패배 엠블럼이 읽힐 만큼 더 머문다.
		var empties: bool = EmberPanel.empties_a_side(get_ember_round_event()) or EmberPanel.burns_empty_a_side(get_ember_round_burns())
		var emblem_hold: float = EMBER_DEFEAT_EMBLEM_HOLD if empties else 0.0
		# 여러 불씨를 차례로 태우면 마지막 불씨가 다 꺼질 때까지 그만큼 더 머문다.
		return SCOREBOARD_TOTAL_DURATION + EMBER_BURN_OUT_DELAY + emblem_hold + EmberPanel.burn_stagger_span(get_ember_burn_count())
	return SCOREBOARD_TOTAL_DURATION


func get_animation_frame() -> int:
	return animation_frame


func get_animation_frame_time() -> float:
	if _victory_margin_transform_active:
		return (timer + _victory_margin_elapsed) * 60.0
	return timer * 60.0


func get_player_points() -> int:
	return player_points


func get_boss_points() -> int:
	return boss_points


func get_player_display_points() -> int:
	var ember: Object = EmberScoreDisplay.resolve(_score_rules, _ember_projection)
	return int(ember.player_current) if ember != null else player_points


func has_ember_display_projection() -> bool:
	return EmberScoreDisplay.resolve(_score_rules, _ember_projection) != null


func get_ember_round_event() -> Dictionary:
	if not has_ember_display_projection() or str(_ember_round_event.get("kind", "")) != "round":
		return EMPTY_EMBER_EVENT
	var loser := "boss" if last_scoring_side == "player" else "player" if last_scoring_side == "boss" else ""
	if loser.is_empty() or str(_ember_round_event.get("side", "")) != loser:
		return EMPTY_EMBER_EVENT
	return _ember_round_event


# 혼란의 틈 최종 득점 직후 다리가 부른다. 쪽별 {from, to} 중 실제로 줄어든 쪽만 남긴다.
func apply_round_burn_summary(burns: Dictionary) -> void:
	_ember_round_burns.clear()
	for side: String in ["player", "boss"]:
		var entry: Dictionary = burns.get(side, EMPTY_EMBER_EVENT)
		var from_value := maxi(0, int(entry.get("from", 0)))
		var to_value := clampi(int(entry.get("to", from_value)), 0, from_value)
		if from_value > to_value:
			_ember_round_burns[side] = {"from": from_value, "to": to_value}


func get_ember_round_burns() -> Dictionary:
	if not has_ember_display_projection():
		return EMPTY_EMBER_EVENT
	return _ember_round_burns


# 이번 두루마리에서 한쪽이 잃는 불씨의 최대 개수(차례 소멸 시간·소멸음 수의 근거). 평소 득점은 1.
func get_ember_burn_count() -> int:
	var burns := get_ember_round_burns()
	if not burns.is_empty():
		var count := 0
		for side: String in ["player", "boss"]:
			var entry: Dictionary = burns.get(side, EMPTY_EMBER_EVENT)
			if not entry.is_empty():
				count = maxi(count, int(entry.get("from", 0)) - int(entry.get("to", 0)))
		return count
	return 0 if get_ember_round_event().is_empty() else 1


func has_ember_burn_out() -> bool:
	return is_ember_mode() and (not get_ember_round_event().is_empty() or not get_ember_round_burns().is_empty())


func get_ember_burn_out_delay() -> float:
	return EMBER_BURN_OUT_DELAY if has_ember_burn_out() else 0.0


# One-shot consumed by the process scoreboard driver (or legacy flow fallback).
func consume_ember_burn_out_cue() -> bool:
	if not _ember_burn_out_cue_pending:
		return false
	_ember_burn_out_cue_pending = false
	return true


func get_boss_display_points() -> int:
	var ember: Object = EmberScoreDisplay.resolve(_score_rules, _ember_projection)
	return int(ember.boss_current) if ember != null else boss_points


func get_win_goal() -> int:
	return win_goal


func is_deuce_mode() -> bool:
	return deuce_mode


func get_deuce_goal() -> int:
	return deuce_goal


func get_current_victory_goal() -> int:
	return deuce_goal if deuce_mode else win_goal


func is_deuce_entry_result() -> bool:
	return (
		deuce_mode
		and player_points == MatchScoreState.DEUCE_TRIGGER
		and boss_points == MatchScoreState.DEUCE_TRIGGER
	)


func has_pending_game_reset() -> bool:
	return pending_game_reset


func get_last_scoring_side() -> String:
	return last_scoring_side


func get_top_mini_score_sparkle_timer() -> float:
	return top_mini_score_sparkle_timer


func _play_victory_margin_reward_audio_once() -> void:
	if _victory_margin_reward_audio_played:
		return
	_victory_margin_reward_audio_played = true
	if (
		_victory_margin_game_audio != null
		and _victory_margin_game_audio.has_method("play_starpoint_collect")
	):
		_victory_margin_game_audio.play_starpoint_collect()


func _finish_victory_margin_transform_once() -> void:
	if _victory_margin_finish_emitted:
		return
	if _ember_victory_mode and is_instance_valid(_ember_victory_fx):
		_ember_victory_fx.tear_down()
	_victory_margin_finish_emitted = true
	_final_victory_handoff_pending = false
	_victory_margin_transform_active = false
	active = false
	timer = 0.0
	animation_frame = 0
	pending_game_reset = false
	var callback := _victory_margin_finish_callback
	_victory_margin_finish_callback = Callable()
	_victory_margin_game_audio = null
	if callback.is_valid():
		callback.call()


func _reset_victory_margin_transform() -> void:
	_victory_petal_exit_elapsed = -1.0
	_victory_petal_motion_elapsed = 0.0
	_ember_victory_mode = false
	_ember_victory_finish_pending = false
	_ember_victory_skipped = false
	if is_instance_valid(_ember_victory_fx):
		_ember_victory_fx.tear_down()
	_final_victory_handoff_pending = false
	_victory_margin_transform_active = false
	_victory_margin_elapsed = 0.0
	_victory_margin_reward_amount = 0
	_victory_margin_finish_callback = Callable()
	_victory_margin_game_audio = null
	_victory_margin_reward_audio_played = false
	_victory_margin_finish_emitted = false


func _is_victory_margin_skip_press(event: InputEvent) -> bool:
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
