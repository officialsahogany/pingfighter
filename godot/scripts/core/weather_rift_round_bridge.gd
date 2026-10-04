extends RefCounted

# 혼란의 틈 라운드 다리: 틈 상태(weather_rift_state.gd)의 사건을 경기 흐름에 잇는다.
# battle_scene_weather_update_driver 가 하나를 소유하고 서브 콜백·update_ball 콜백·득점 경계에서 부른다.
#
# - 서브 가로채기: 틈이 열린 라운드의 서브 신호(플레이어 입력·자동·보스 서브)는 본 공 대신 틈의 발사를
#   시작한다. 본 공은 오딘의 눈과 같은 방식으로 주차한다(ball_active=false + 화면 밖). 서브 대기는
#   round_flow_state.begin_serve 로만 닫는다. 서브 스냅숏을 쓰면 본 공이 서버 앞에 다시 나타난다.
# - 물리 틱: update_ball 콜백 끝(패들 이동 뒤, 본 공과 같은 자리)에서 공 세 개를 한 번 전진시킨다.
#   스코어보드·모달·히트스톱 동안에는 프레임 흐름이 이 콜백을 부르지 않으므로 함께 멈춘다.
# - 놓침: 남은 공이 있으면 즉시 차감한다(점수 상태 score_for + 불씨 accept_score(live) + 상단 미니판
#   반짝임 + 실점 파단 + 소멸음). 이 라운드의 마지막 공, 경기를 끝내는 놓침, 오딘의 눈 벌칙 중의
#   플레이어 놓침은 평소 득점 경로(battle_scene_match_event_driver.handle_score_event)로 보낸다. 그
#   경로가 전광판·라운드 재시작·저장 관문·부활·호루라기·오딘을 그대로 맡고, 전광판에는 이 라운드에서
#   꺼진 불씨 전부(쪽별 from→to)를 넘겨 한꺼번에 태운다.
#   즉시 차감은 라운드 경계 반응(퍽 융합 실점 부산물·역경의 갑주·파울 호루라기·스테이지 득점 반응)을
#   부르지 않는다. 그 반응들은 라운드당 한 번인 최종 득점 경로에서만 돈다.
# - 다른 길로 라운드가 끝나면(다른 득점 경로·디버그 해제) 남은 공을 점수 없이 흩고 주차를 푼다.

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const OwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const BallSpeedPolicy := preload("res://scripts/ball/ball_speed_policy.gd")
const HudObstacleFrameCache := preload("res://scripts/hud/hud_obstacle_frame_cache.gd")
const WeatherRiftState := preload("res://scripts/stages/common/weather_rift_state.gd")

const HIDDEN_BALL_POS := Vector2(-100.0, -100.0)
const HITBOX_PADDING := WeatherRiftState.HITBOX_PADDING
const SIDE_PLAYER := "player"
const SIDE_BOSS := "boss"

var _speed_policy := BallSpeedPolicy.new()
var _speed_context := {"current_stage": 1, "ai_mode": "champion", "weather_active": false, "weather_type": ""}
var _no_obstacles: Array = []
# 발사 시작 때의 표시 불씨(전광판 요약의 from). 불씨 규칙이 아니면 점수.
var _round_start_counts := {SIDE_PLAYER: 0, SIDE_BOSS: 0}
# 이 다리가 본 공을 주차했는가(디버그 해제 같은 비정상 종료에서 풀 대상).
var parked := false
# 최근 처리 기록(씰·진단용): 즉시 차감 수, 최종 득점 경로로 보낸 수.
var live_deduction_count := 0
var final_route_count := 0


func try_begin_serve(weather: Object, owner: Object, registry: Object) -> bool:
	if weather == null or owner == null or not weather.has_method("is_rift_open") or not bool(weather.is_rift_open()):
		return false
	var rift: Object = weather.get_rift_state()
	if rift == null or not bool(rift.begin_barrage(_resolve_serve_speed(owner))):
		return false
	var round_state: Object = _get_instance(registry, "round_flow_state")
	if round_state != null and round_state.has_method("begin_serve"):
		round_state.begin_serve(Time.get_ticks_msec())
	_park_main_ball(owner)
	_round_start_counts = _read_display_counts(registry)
	live_deduction_count = 0
	final_route_count = 0
	return true


func update(weather: Object, owner: Object, registry: Object, delta: float) -> void:
	if weather == null or owner == null or not weather.has_method("is_rift_barrage_active"):
		return
	if not bool(weather.is_rift_barrage_active()):
		return
	var rift: Object = weather.get_rift_state()
	if rift == null:
		return
	if bool(OwnerReader.get_value(owner, "ball_active", false)):
		# 본 공이 이 다리 밖의 길로 다시 들어왔다. 틈의 공은 그 라운드에서 물러난다.
		rift.dissolve_remaining()
		parked = false
		return
	var width := PlayfieldWidthPolicy.get_width(owner)
	rift.step(
		maxf(0.0, delta * 60.0),
		_build_player_rect(owner),
		_build_boss_rect(owner),
		_resolve_hud_obstacles(owner, registry, width)
	)
	_consume_events(rift, owner, registry)


# 어떤 득점 경로든 라운드 경계다. 아직 날던 틈의 공은 점수 없이 흩어진다(틈의 최종 득점은 이미 흩었다).
func on_score_boundary(weather: Object) -> void:
	if weather == null or not weather.has_method("is_rift_barrage_active") or not bool(weather.is_rift_barrage_active()):
		return
	var rift: Object = weather.get_rift_state()
	if rift != null:
		rift.dissolve_remaining()
	parked = false


# 라운드 도중 틈이 사라졌다(디버그 해제·다른 날씨 강제). 주차한 본 공을 서브 대기로 되돌린다.
# 오딘의 눈 부활 뒤 복귀(battle_scene_item_update_driver._reset_ball_after_odins_eye_revival)와 같은 길이다.
func release_parked_ball(owner: Object, registry: Object) -> void:
	if not parked:
		return
	parked = false
	var ball_driver: Object = _get_instance(registry, "battle_scene_ball_update_driver")
	if ball_driver != null and ball_driver.has_method("reset_ball"):
		ball_driver.reset_ball(owner, registry)
	var round_state: Object = _get_instance(registry, "round_flow_state")
	if round_state != null:
		if round_state.has_method("set_player_serves"):
			round_state.set_player_serves(true)
		if round_state.has_method("reset_round_wait"):
			round_state.reset_round_wait()


func get_round_start_counts() -> Dictionary:
	return _round_start_counts


func _consume_events(rift: Object, owner: Object, registry: Object) -> void:
	var events: Array[Dictionary] = rift.events
	if events.is_empty():
		return
	var last_miss := -1
	for index in events.size():
		if str(events[index].get("type", "")) == WeatherRiftState.EVENT_MISS:
			last_miss = index
	var audio: Object = _get_instance(registry, "game_audio")
	for index in events.size():
		var event: Dictionary = events[index]
		var event_type := str(event.get("type", ""))
		if event_type == WeatherRiftState.EVENT_MISS:
			var scoring_side := str(event.get("scoring_side", ""))
			var last_ball: bool = index == last_miss and int(rift.get_unresolved_count()) == 0
			if last_ball or _must_route_through_score_path(scoring_side, registry):
				_finish_round_with_score(rift, scoring_side, event, owner, registry)
				return
			_apply_live_deduction(scoring_side, event, owner, registry, audio)
		elif audio == null:
			continue
		elif event_type == WeatherRiftState.EVENT_LAUNCH:
			if audio.has_method("play_warp_gate_portal_exit"):
				audio.play_warp_gate_portal_exit()
		elif event_type == WeatherRiftState.EVENT_PADDLE:
			if audio.has_method("play_paddle_hit"):
				var paddle_pos: Vector2 = event.get("pos", Vector2.ZERO)
				audio.play_paddle_hit(paddle_pos.x)
		elif event_type == WeatherRiftState.EVENT_WALL:
			if audio.has_method("play_wall_hit"):
				var wall_pos: Vector2 = event.get("pos", Vector2.ZERO)
				audio.play_wall_hit(float(event.get("speed", 0.0)), wall_pos.x)
	_request_redraw(owner)


# 이 놓침을 평소 득점 경로로 보내야 하는가: 경기를 끝내는 점수(부활·오딘·승패 흐름), 오딘의 눈 벌칙
# 중 플레이어가 놓친 공(벌칙 형태에서는 보스 득점 하나가 곧 사망 연출이다).
func _must_route_through_score_path(scoring_side: String, registry: Object) -> bool:
	var score_state: Object = _get_instance(registry, "match_score_state")
	if score_state != null and score_state.has_method("would_score_finish") and bool(score_state.would_score_finish(scoring_side)):
		return true
	if scoring_side == SIDE_BOSS:
		var mythic: Object = _get_cached_instance(registry, "mythic_item_runtime")
		if mythic != null and mythic.has_method("is_odins_eye_penalty_active") and bool(mythic.is_odins_eye_penalty_active()):
			return true
	return false


func _apply_live_deduction(scoring_side: String, event: Dictionary, owner: Object, registry: Object, audio: Object) -> void:
	var score_state: Object = _get_instance(registry, "match_score_state")
	if score_state == null or not score_state.has_method("score_for"):
		return
	score_state.score_for(scoring_side)
	if score_state.has_method("is_ember_mode") and bool(score_state.is_ember_mode()):
		var ember: Object = _get_cached_instance(registry, "ember_run_life_state")
		if ember != null and ember.has_method("accept_score"):
			# live=true: 상단 미니판이 서브 대기가 아니어도 그 자리에서 불씨를 흔들어 끈다.
			ember.accept_score(scoring_side, true)
	var scoreboard: Object = _get_instance(registry, "scoreboard_state")
	if scoreboard != null and scoreboard.has_method("trigger_top_mini_sparkle"):
		scoreboard.trigger_top_mini_sparkle()
	_trigger_concede_breach(scoring_side, event, owner, registry)
	if audio != null and audio.has_method("play_ember_burn_out"):
		audio.play_ember_burn_out()
	live_deduction_count += 1


func _finish_round_with_score(rift: Object, scoring_side: String, event: Dictionary, owner: Object, registry: Object) -> void:
	rift.dissolve_remaining()
	parked = false
	final_route_count += 1
	# 실점 파단은 owner 의 공 위치를 읽는다(battle_scene_match_event_driver._trigger_score_concede_breach).
	# 틈의 공이 나간 자리를 본 공 자리에 잠깐 적는다. 본 공은 비활성이라 그려지지 않는다.
	var exit_pos: Vector2 = event.get("pos", HIDDEN_BALL_POS)
	var exit_vel: Vector2 = event.get("vel", Vector2.ZERO)
	owner.set("ball_pos", exit_pos)
	owner.set("ball_pos_prev", exit_pos)
	owner.set("ball_vel", exit_vel)
	var match_event_driver: Object = _get_instance(registry, "battle_scene_match_event_driver")
	if match_event_driver != null and match_event_driver.has_method("handle_score_event"):
		match_event_driver.handle_score_event(scoring_side, owner, registry)
	if not bool(OwnerReader.get_value(owner, "ball_active", false)):
		owner.set("ball_pos", HIDDEN_BALL_POS)
		owner.set("ball_pos_prev", HIDDEN_BALL_POS)
		owner.set("ball_vel", Vector2.ZERO)
	var scoreboard: Object = _get_instance(registry, "scoreboard_state")
	if (
		scoreboard != null
		and scoreboard.has_method("apply_round_burn_summary")
		and bool(scoreboard.is_active())
		and str(scoreboard.get_last_scoring_side()) == scoring_side
	):
		var counts := _read_display_counts(registry)
		scoreboard.apply_round_burn_summary({
			SIDE_PLAYER: {"from": int(_round_start_counts[SIDE_PLAYER]), "to": int(counts[SIDE_PLAYER])},
			SIDE_BOSS: {"from": int(_round_start_counts[SIDE_BOSS]), "to": int(counts[SIDE_BOSS])},
		})
	_request_redraw(owner)


func _trigger_concede_breach(scoring_side: String, event: Dictionary, owner: Object, registry: Object) -> void:
	var breach: Object = _get_instance(registry, "score_concede_breach_state")
	if breach == null or not breach.has_method("trigger"):
		return
	var conceding_side := SIDE_BOSS if scoring_side == SIDE_PLAYER else SIDE_PLAYER
	breach.trigger(
		conceding_side,
		event.get("pos", Vector2.ZERO),
		event.get("vel", Vector2.ZERO),
		Vector2(PlayfieldWidthPolicy.get_width(owner), PlayfieldWidthPolicy.PLAYFIELD_HEIGHT)
	)


# 불씨 규칙이면 화면에 보이는 불씨(투영), 아니면 점수.
func _read_display_counts(registry: Object) -> Dictionary:
	var score_state: Object = _get_instance(registry, "match_score_state")
	if score_state != null and score_state.has_method("is_ember_mode") and bool(score_state.is_ember_mode()):
		var ember: Object = _get_cached_instance(registry, "ember_run_life_state")
		if ember != null:
			return {SIDE_PLAYER: int(ember.get("player_current")), SIDE_BOSS: int(ember.get("boss_current"))}
	if score_state != null:
		return {SIDE_PLAYER: int(score_state.get("player_score")), SIDE_BOSS: int(score_state.get("boss_score"))}
	return {SIDE_PLAYER: 0, SIDE_BOSS: 0}


func _park_main_ball(owner: Object) -> void:
	owner.set("ball_active", false)
	owner.set("ball_pos", HIDDEN_BALL_POS)
	owner.set("ball_pos_prev", HIDDEN_BALL_POS)
	owner.set("ball_vel", Vector2.ZERO)
	if owner.has_method("reset_ball_interpolation"):
		owner.reset_ball_interpolation()
	parked = true
	_request_redraw(owner)


# 원래 공속도 = 이 스테이지의 서브 속도(ball_speed_policy.get_minimum_rally_speed). 틈의 공은 그 70%.
func _resolve_serve_speed(owner: Object) -> float:
	_speed_context["current_stage"] = int(OwnerReader.get_value(owner, "current_stage", 1))
	_speed_context["ai_mode"] = str(OwnerReader.get_value(owner, "ai_mode", "champion"))
	return _speed_policy.get_minimum_rally_speed(_speed_context)


# 본 공 판정과 같은 rect: 패들 좌상단 - 여유, 크기 + 여유×2(ball_motion_collision_detector.check_paddles).
func _build_player_rect(owner: Object) -> Rect2:
	var pos: Vector2 = OwnerReader.get_vector2(owner, "player_pos", Vector2.ZERO)
	var width: float = maxf(1.0, float(OwnerReader.get_value(owner, "player_paddle_width", 155.0)))
	var height: float = maxf(1.0, float(OwnerReader.get_value(owner, "player_paddle_height", 50.0)))
	return Rect2(pos.x - HITBOX_PADDING, pos.y - HITBOX_PADDING, width + HITBOX_PADDING * 2.0, height + HITBOX_PADDING * 2.0)


# 보스 판정 rect: 중심 기준 축소(난쟁이마술)까지 본 공과 같다. 두더지왕 굴 복귀처럼 보스 충돌이 막힌
# 동안은 빈 rect(판정 없음)를 돌려준다.
func _build_boss_rect(owner: Object) -> Rect2:
	if bool(OwnerReader.get_value(owner, "stage2_molewang_tunnel_boss_collision_blocked", false)):
		return Rect2()
	var pos: Vector2 = OwnerReader.get_vector2(owner, "boss_pos", Vector2.ZERO)
	var width: float = maxf(1.0, float(OwnerReader.get_value(owner, "boss_paddle_width", 100.0)))
	var height: float = maxf(1.0, float(OwnerReader.get_value(owner, "boss_hitbox_height", 40.0)))
	var shrink := 1.0
	if bool(OwnerReader.get_value(owner, "lingpet_dwarf_magic_shrink_active", false)):
		shrink = clampf(float(OwnerReader.get_value(owner, "lingpet_dwarf_magic_shrink_scale", 1.0)), 0.2, 1.0)
	var effective_width := width * shrink
	var left := pos.x + width * 0.5 - effective_width * 0.5
	return Rect2(left - HITBOX_PADDING, pos.y - HITBOX_PADDING, effective_width + HITBOX_PADDING * 2.0, height + HITBOX_PADDING * 2.0)


func _resolve_hud_obstacles(owner: Object, registry: Object, width: float) -> Array:
	if not PlayfieldWidthPolicy.is_full_bleed(width):
		return _no_obstacles
	var shared: Object = HudObstacleFrameCache.resolve_shared(registry)
	if shared == null:
		return _no_obstacles
	return shared.get_obstacles(owner, width, PlayfieldWidthPolicy.PLAYFIELD_HEIGHT)


func _request_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
	elif owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	var value: Variant = registry.get_instance(key)
	return value as Object if value is Object else null


func _get_cached_instance(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	if registry.has_method("get_cached_instance"):
		var value: Variant = registry.get_cached_instance(key)
		return value as Object if value is Object else null
	return _get_instance(registry, key)
