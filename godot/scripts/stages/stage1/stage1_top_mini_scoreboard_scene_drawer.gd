extends RefCounted

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const EmberRoundPresentation := preload("res://scripts/hud/ember_round_presentation.gd")
const EmberScoreDisplay := preload("res://scripts/hud/ember_score_display.gd")
const EmberRunHudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")


func draw(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	states: Dictionary,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float,
	immediate: bool = false
) -> void:
	var started := RetainedHud.begin_submit(canvas)
	_draw_hud(canvas, context, registry, states, game_offset, game_size, time_seconds, immediate)
	RetainedHud.end_submit(canvas, started)


func _draw_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	states: Dictionary,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float,
	immediate: bool = false
) -> void:
	var scoreboard_renderer: Object = registry.get_instance("scoreboard_renderer")
	if scoreboard_renderer == null:
		return
	var score_state: Object = registry.get_instance("match_score_state")
	var scoreboard_state: Object = states.get("scoreboard_state", null)
	var score_snapshot: Dictionary = {}
	if score_state != null:
		if score_state.has_method("peek_top_mini_state"):
			score_snapshot = score_state.peek_top_mini_state()
		elif score_state.has_method("get_snapshot"):
			score_snapshot = score_state.get_snapshot()
	var ember: Object = EmberScoreDisplay.cached_projection(registry, score_state)
	var run_projection := false
	if ember == null:
		ember = EmberRunHudProjection.cached_projection(registry)
		run_projection = ember != null
	# 두 표시 드라이버는 draw_overlay deps와 같은 원시 상태 객체를 읽는다.
	# 투영/캐시 누락을 waiting=false로 소비하면 배너의 한 번뿐인 트리거를 잃는다.
	EmberRoundPresentation.update_presentation({
		"ember_run_life_state": ember if run_projection else registry.get_instance("ember_run_life_state"),
		"round_state": registry.get_instance("round_flow_state"),
	})
	var stakes: Dictionary = _build_stakes(score_state, ember)
	stakes["_top_mini_cost"] = context.get("_top_mini_cost", null)
	if not RetainedHud.is_enabled() and registry.has_method("get_cached_instance"):
		# The standalone top bar belongs above NPC NODE_MODAL currency, but below
		# foreground reward/map/info/result screens. Physics-only pauses/cutins in
		# the playfield do not require reconstructing this letterbox scoreboard.
		stakes["_top_mini_inline"] = ModalGate.has_frontmost_scene_overlay(Callable(registry, "get_cached_instance"), true)
	if run_projection:
		stakes["ember_mode"] = true
		stakes["ember_run_projection"] = true
		stakes["player_can_win"] = false
		stakes["boss_can_win"] = false
	if scoreboard_state != null and scoreboard_state.has_method("sync_ember_victory_fx"):
		scoreboard_state.sync_ember_victory_fx(canvas, game_offset, game_size)
	stakes["top_bar_hud_rects"] = context.get("top_bar_hud_rects", {})
	stakes["map_hint_route_enabled"] = EmberRunHudProjection.hint_enabled(registry, true)
	stakes["info_hint_route_enabled"] = EmberRunHudProjection.hint_enabled(registry, false)
	if context.has("top_bar_currency_context"):
		stakes["top_bar_currency_context"] = context.get("top_bar_currency_context", {})
		stakes["top_bar_currency_renderer"] = context.get("top_bar_currency_renderer", null)
	var draw_mini := Callable(scoreboard_renderer, "draw_top_mini_immediate" if immediate else "draw_top_mini")
	draw_mini.call(
		canvas,
		game_offset,
		game_size,
		float(context.get("width", 760.0)),
		int(ember.player_current) if ember != null else int(score_snapshot.get("player_score", 0)),
		-1 if run_projection else (int(ember.boss_current) if ember != null else int(score_snapshot.get("boss_score", 0))),
		bool(score_snapshot.get("last_ember_both", score_snapshot.get("deuce_mode", false))),
		scoreboard_state.get_top_mini_score_sparkle_timer() if scoreboard_state != null else 0.0,
		float(context.get("top_mini_score_sparkle_duration", 0.35)),
		time_seconds,
		_get_top_mini_quality_scale(context),
		stakes,
		_should_show_top_mini_scoreboard(registry)
	)


func _should_show_top_mini_scoreboard(registry: Object) -> bool:
	# Perk choices keep their existing hide, composed with external loading.
	if registry == null or not registry.has_method("get_cached_instance"):
		return true
	var perk_state: Object = registry.get_cached_instance("runtime_perk_state")
	if perk_state != null and perk_state.has_method("is_choice_active") and bool(perk_state.is_choice_active()):
		return false
	return true


func _get_top_mini_quality_scale(context: Dictionary) -> float:
	return BattleRenderQuality.effect_scale(context)


func _build_stakes(score_state: Object, ember: Object = null) -> Dictionary:
	if score_state == null and ember == null:
		return {}
	return {
		"player_can_win": int(ember.boss_current) == 1 if ember != null else _would_score_finish(score_state, "player"),
		"ember_mode": EmberScoreDisplay.is_ember_mode(score_state),
		"ember_row": EmberRoundPresentation.get_row_payload(ember),
		"boss_can_win": int(ember.player_current) == 1 if ember != null else _is_player_in_danger(score_state),
	}


func _would_score_finish(score_state: Object, scoring_side: String) -> bool:
	if score_state != null and score_state.has_method("would_score_finish"):
		return bool(score_state.would_score_finish(scoring_side))
	return false


func _is_player_in_danger(score_state: Object) -> bool:
	if score_state != null and score_state.has_method("is_player_in_danger"):
		return bool(score_state.is_player_in_danger())
	return _would_score_finish(score_state, "boss")
