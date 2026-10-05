extends RefCounted

# 혼란의 틈 라운드 다리: 틈 상태(weather_rift_state.gd)의 사건을 경기 흐름에 잇는다.
# battle_scene_weather_update_driver 가 하나를 소유하고 서브 콜백·update_ball 콜백·본 공 득점 콜백·
# 득점 경계에서 부른다.
#
# - 서브 가로채기: 틈이 열린 라운드의 서브 신호(플레이어 입력·자동·보스 서브)는 본 공 대신 틈의 발사를
#   시작한다. 본 공은 오딘의 눈과 같은 방식으로 주차한다(ball_active=false + 화면 밖). 서브 대기는
#   round_flow_state.begin_serve 로만 닫는다. 서브 스냅숏을 쓰면 본 공이 서버 앞에 다시 나타난다.
# - 물리 틱: update_ball 콜백 끝(패들 이동 뒤, 본 공과 같은 자리)에서 틈 물리 공을 한 번 전진시킨다.
#   스코어보드·모달·히트스톱 동안에는 프레임 흐름이 이 콜백을 부르지 않으므로 함께 멈추고, 본 공만 멈추는
#   시간 정지(천뢰격 발동 정지·회중시계·퍽 복귀 정지 등, is_ball_time_frozen) 동안에도 멈춘다.
# - 본 공 자리 넘김(사용자 2026-10-05 "혼란의틈의 공이 일반 공과 동일한 물리타격을 가지게해줘 ..
#   천뢰격, 벽력타 등이 발동이안됨"): 플레이어 쪽으로 내려가며 HANDOFF_ETA 안에 플레이어 줄에 닿는 틈의
#   공이 본 공 자리를 넘겨받는다. 넘겨받은 공은 본 공 그 자체라 본 공 파이프라인이 패들 반사·초식·
#   스킬 비행·스테이지 충돌·보스 반사·득점을 그대로 처리한다. 자리가 차 있으면 (1) 본 공도 플레이어에게
#   먼저 닿거나 (2) 본 공이 스킬·홀드에 소유돼 있으면 넘기지 않는다(그 비행이 끊기거나 다른 공으로
#   옮겨 붙는다). 그 밖에는 본 공을 틈 물리로 내려놓고 후보를 올린다. 넘기고 받을 때 기본 속도·순간 가속(부스트)·감쇠·
#   하한·랠리 상한 보너스를 그대로 옮긴다(사용자 2026-10-05 "때리면 급격히 빨라지는 문제": 타구 직후 부스트를 기본 속도로
#   굳히면 넘길 때마다 쌓여 공이 서브 속도의 세 배까지 빨라진다). (2)의 후보는 틈
#   물리 반사(초식 없음)로 막는다. 한미량 천뢰격·벽력타는 발동 뒤 120프레임 전역 쿨타임이라 그 창에서는
#   일반 공이라도 초식이 나가지 않는다.
# - 놓침: 남은 공이 있으면 즉시 차감한다(점수 상태 score_for + 불씨 accept_score(live) + 상단 미니판
#   반짝임 + 실점 파단 + 소멸음). 본 공 자리 공이 나가면(update_ball 의 득점 이벤트) try_route_ball_score
#   가 먼저 받아 같은 즉시 차감을 하고, 그 공에 묶인 스킬 상태를 정리한 뒤 본 공을 주차한다.
#   이 라운드의 마지막 공, 경기를 끝내는 놓침, 오딘의 눈 벌칙 중의 플레이어 놓침은 평소 득점 경로
#   (battle_scene_match_event_driver.handle_score_event)로 보낸다. 그 경로가 전광판·라운드 재시작·저장
#   관문·부활·호루라기·오딘을 그대로 맡고, 전광판에는 이 라운드에서 꺼진 불씨 전부(쪽별 from→to)를
#   넘겨 한꺼번에 태운다. 즉시 차감은 라운드 경계 반응(퍽 융합 실점 부산물·역경의 갑주·파울 호루라기·
#   스테이지 득점 반응)을 부르지 않는다. 그 반응들은 라운드당 한 번인 최종 득점 경로에서만 돈다.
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

# 본 공 자리 넘김 때 공 하나에 묶이는 본 공 필드를 갓 서브한 공 값으로 되돌린다(ball_round_state 공통
# 스냅숏의 공 몫). 위치·기본 속도·부스트·감쇠·하한·랠리 상한 보너스·활성은 넘김이 그 공의 값으로 따로 적는다.
const HANDOFF_BALL_FIELDS := {
	"skip_ball_motion_step": false,
	"perk_fusion_overload_speed_cap": 0.0,
	"perk_fusion_overload_speed_cap_frames": 0.0,
	"ball_serve_origin": "",
	"player_collision_cooldown": 0.0,
	"boss_collision_cooldown": 0.0,
	"vertical_bounce_count": 0,
	"ball_spin_strength": 0.0,
	"ball_spin_direction": 0,
	"drive_ball_active": false,
	"drive_hit_boss": false,
	"drive_speed_increase": 0.0,
	"smasher_wheel_speed_cap": 0.0,
	"trampoline_launch_speed_cap": 0.0,
	"trampoline_launch_speed_cap_frames": 0.0,
}

# 본 공이 스킬·홀드에 소유돼 있는가: [레지스트리 키, 인자 없는 술어]. 하나라도 true 면 본 공 자리를 넘기지
# 않는다. 공을 잡아 두는 홀드(허공환영 차지·범퍼 눌림·포털 포획·홍련 업화·세린 흑점 등)는 본 공의
# skip_ball_motion_step 으로, 벽력타는 drive_ball_active 로 따로 본다. 캐시 peek 만 쓴다(GRT-003).
const MAIN_BALL_OWNER_CHECKS := [
	["smasher_power_smash_state", "is_freeze_active"],
	["smasher_power_smash_state", "is_parabola_active"],
	["smasher_power_smash_state", "is_ghost_shot_motion_active"],
	["smasher_power_smash_state", "is_ghost_possession_active"],
	["smasher_overdrive_state", "is_active"],
	["smasher_void_phantom_state", "is_active"],
	["smasher_void_phantom_state", "is_charging"],
	["smasher_wheel_state", "is_rebound_active"],
	["smasher_wheel_state", "is_rebound_armed"],
	["smasher_magnum_grip_state", "is_active"],
	["smasher_warp_gate_state", "is_ball_captured"],
	["tower_sanjeok_combat_state", "is_holding_ball"],
	["viper_skill_runtime", "is_blade_wall_bank_shot_pending"],
	["viper_skill_runtime", "is_kick_skill_knockback_ball_active"],
]

var _speed_policy := BallSpeedPolicy.new()
var _speed_context := {"current_stage": 1, "ai_mode": "champion", "weather_active": false, "weather_type": ""}
var _no_obstacles: Array = []
# 발사 시작 때의 표시 불씨(전광판 요약의 from). 불씨 규칙이 아니면 점수.
var _round_start_counts := {SIDE_PLAYER: 0, SIDE_BOSS: 0}
# 이 다리가 본 공을 주차했는가(디버그 해제 같은 비정상 종료에서 풀 대상).
var parked := false
# 최근 처리 기록(씰·진단용): 즉시 차감 수(그중 본 공 자리 공), 최종 득점 경로로 보낸 수,
# 본 공 자리로 올린 수, 본 공이 소유돼 있어 넘기지 않은 틱 수.
var live_deduction_count := 0
var main_live_deduction_count := 0
var final_route_count := 0
var promotion_count := 0
var held_handoff_count := 0


func try_begin_serve(weather: Object, owner: Object, registry: Object) -> bool:
	if weather == null or owner == null or not weather.has_method("is_rift_open") or not bool(weather.is_rift_open()):
		return false
	var rift: Object = weather.get_rift_state()
	if rift == null or not bool(rift.begin_barrage(_resolve_serve_speed(owner))):
		return false
	# 틈 물리 타구의 순간 가속도 본 공 물리와 같은 리그·층 문맥으로 계산한다.
	rift.configure_impact(
		str(_speed_context.get("ai_mode", "champion")),
		int(_speed_context.get("current_stage", 1))
	)
	var round_state: Object = _get_instance(registry, "round_flow_state")
	if round_state != null and round_state.has_method("begin_serve"):
		round_state.begin_serve(Time.get_ticks_msec())
	_park_main_ball(owner, registry)
	_round_start_counts = _read_display_counts(registry)
	live_deduction_count = 0
	main_live_deduction_count = 0
	final_route_count = 0
	promotion_count = 0
	held_handoff_count = 0
	return true


func update(weather: Object, owner: Object, registry: Object, delta: float) -> void:
	if weather == null or owner == null or not weather.has_method("is_rift_barrage_active"):
		return
	if not bool(weather.is_rift_barrage_active()):
		return
	var rift: Object = weather.get_rift_state()
	if rift == null:
		return
	var main_active := bool(OwnerReader.get_value(owner, "ball_active", false))
	if int(rift.main_index) < 0:
		if main_active:
			# 본 공이 이 다리 밖의 길로 다시 들어왔다(오딘 부활 복귀 등). 틈의 공은 그 라운드에서 물러난다.
			rift.dissolve_remaining()
			parked = false
			return
	elif not main_active:
		# 본 공 자리 공이 이 다리를 거치지 않고 사라졌다(연습 모드 회수 등). 점수 없이 흩고 자리를 비운다.
		rift.drop_main()
		_park_main_ball(owner, registry)
	else:
		rift.sync_main(
			OwnerReader.get_vector2(owner, "ball_pos", Vector2.ZERO),
			OwnerReader.get_vector2(owner, "ball_vel", Vector2.ZERO),
			float(OwnerReader.get_value(owner, "ball_impact_boost", 1.0)),
			float(OwnerReader.get_value(owner, "ball_boost_decay_rate", 1.0)),
			float(OwnerReader.get_value(owner, "ball_min_boost", 1.0)),
			float(OwnerReader.get_value(owner, "rally_speed_cap_bonus", 0.0)),
			_read_last_hit_side(registry)
		)
	if is_ball_time_frozen(owner, registry):
		# 본 공이 멈춘 시간 동안 틈 물리 공·발사 시계·자리 넘김도 멈춘다(지난 틱 사건은 다시 읽지 않는다).
		return
	var width := PlayfieldWidthPolicy.get_width(owner)
	rift.step(
		maxf(0.0, delta * 60.0),
		_build_player_rect(owner),
		_build_boss_rect(owner),
		_resolve_hud_obstacles(owner, registry, width)
	)
	_consume_events(rift, owner, registry)
	if bool(weather.is_rift_barrage_active()):
		_update_handoff(rift, owner, registry)


# 본 공 파이프라인의 득점 이벤트(battle_scene_update_callbacks 의 공 득점 콜백)가 평소 경로보다 먼저 묻는다.
# 본 공 자리 공이 나간 것이면 이 다리가 처리하고 true 를 돌려준다.
func try_route_ball_score(weather: Object, scoring_side: String, owner: Object, registry: Object) -> bool:
	if weather == null or owner == null or not weather.has_method("is_rift_barrage_active"):
		return false
	if not bool(weather.is_rift_barrage_active()):
		return false
	var rift: Object = weather.get_rift_state()
	if rift == null or int(rift.main_index) < 0:
		return false
	var exit_pos := OwnerReader.get_vector2(owner, "ball_pos", Vector2.ZERO)
	var event := {"pos": exit_pos, "vel": _read_main_effective_velocity(owner)}
	rift.resolve_main(scoring_side, exit_pos, event["vel"])
	if int(rift.get_unresolved_count()) == 0 or _must_route_through_score_path(scoring_side, registry):
		_finish_round_with_score(rift, scoring_side, event, owner, registry)
		return true
	_release_main_ball_skill_states(registry)
	_park_main_ball(owner, registry)
	_apply_live_deduction(scoring_side, event, owner, registry, _get_instance(registry, "game_audio"))
	main_live_deduction_count += 1
	_request_redraw(owner)
	return true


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
# 본 공 자리 공이 날던 중이면 본 공은 이미 활성이라 그 공이 라운드의 공으로 남는다.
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


# 본 공이 스킬·홀드에 소유돼 있는가(이때는 본 공 자리를 넘기지 않는다).
func is_main_ball_owned(owner: Object, registry: Object) -> bool:
	if bool(OwnerReader.get_value(owner, "skip_ball_motion_step", false)):
		return true
	if bool(OwnerReader.get_value(owner, "drive_ball_active", false)):
		return true
	for check: Array in MAIN_BALL_OWNER_CHECKS:
		var state: Object = _get_cached_instance(registry, str(check[0]))
		var method := str(check[1])
		if state != null and state.has_method(method) and bool(state.call(method)):
			return true
	return false


# 본 공을 멈추는 시간 정지 동안인가(ball_update_controller 의 조기 반환과 같은 조건): 천뢰격 발동 정지,
# 회중시계, 퍽 선택 복귀 정지, 세린 단마극·신경타 정지, 3층 사이코볼 히트스톱. 이때 틈 물리 공도 멈춰야
# 같은 공이다(멈춘 화면에서 다른 공만 날아와 실점하지 않게). 캐시 peek 만 쓴다.
func is_ball_time_frozen(owner: Object, registry: Object) -> bool:
	var power: Object = _get_cached_instance(registry, "smasher_power_smash_state")
	if power != null and _call_bool(power, "is_freeze_active"):
		return true
	var active_item: Object = _get_cached_instance(registry, "active_item_runtime")
	if active_item != null and _call_bool(active_item, "is_stopwatch_active"):
		return true
	var perk: Object = _get_cached_instance(registry, "runtime_perk_state")
	if perk != null and perk.has_method("get_ball_resume_context"):
		var resume: Dictionary = perk.get_ball_resume_context()
		if bool(resume.get("perk_resume_freeze_active", false)):
			return true
	var viper: Object = _get_cached_instance(registry, "viper_skill_runtime")
	if viper != null and (viper.get("dmk_freeze_active") == true or viper.get("nerve_strike_freeze_active") == true):
		return true
	if int(OwnerReader.get_value(owner, "current_stage", 1)) == 3:
		var stage3: Object = _get_cached_instance(registry, "stage3_boss_skill_state")
		if stage3 != null and _call_bool(stage3, "is_psychoball_hitstop_active"):
			return true
	return false


func _update_handoff(rift: Object, owner: Object, registry: Object) -> void:
	var player_line_y := _player_contact_line_y(owner)
	var candidate := int(rift.find_player_handoff_candidate(player_line_y))
	if candidate < 0:
		return
	var main_index := int(rift.main_index)
	if main_index >= 0:
		var candidate_eta := float(rift.get_player_eta(candidate, player_line_y))
		if float(rift.get_player_eta(main_index, player_line_y)) <= candidate_eta + WeatherRiftState.HANDOFF_SWAP_MARGIN_FRAMES:
			return
		if is_main_ball_owned(owner, registry):
			held_handoff_count += 1
			return
		_demote_main(rift, owner, registry)
	_promote(rift, candidate, owner, registry)


func _promote(rift: Object, index: int, owner: Object, registry: Object) -> void:
	if not bool(rift.promote(index)):
		return
	var slot: Dictionary = rift.balls[index]
	var pos: Vector2 = slot.pos
	var vel: Vector2 = slot.vel
	_clear_ball_presentation(registry)
	for key: String in HANDOFF_BALL_FIELDS:
		owner.set(key, HANDOFF_BALL_FIELDS[key])
	owner.set("ball_pos", pos)
	owner.set("ball_pos_prev", pos)
	# 그 공의 움직임 그대로: 기본 속도와 아직 잦아드는 중인 순간 가속, 그 공의 랠리 상한 보너스.
	owner.set("ball_vel", vel)
	owner.set("ball_impact_boost", float(slot.boost))
	owner.set("ball_boost_decay_rate", float(slot.boost_decay))
	owner.set("ball_min_boost", float(slot.boost_min))
	owner.set("rally_speed_cap_bonus", float(slot.rally_bonus))
	owner.set("ball_active", true)
	if owner.has_method("reset_ball_interpolation"):
		owner.reset_ball_interpolation()
	parked = false
	promotion_count += 1
	_request_redraw(owner)


func _demote_main(rift: Object, owner: Object, registry: Object) -> void:
	rift.demote_main(
		OwnerReader.get_vector2(owner, "ball_pos", Vector2.ZERO),
		OwnerReader.get_vector2(owner, "ball_vel", Vector2.ZERO),
		float(OwnerReader.get_value(owner, "ball_impact_boost", 1.0)),
		float(OwnerReader.get_value(owner, "ball_boost_decay_rate", 1.0)),
		float(OwnerReader.get_value(owner, "ball_min_boost", 1.0)),
		float(OwnerReader.get_value(owner, "rally_speed_cap_bonus", 0.0)),
		_read_last_hit_side(registry)
	)
	_park_main_ball(owner, registry)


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
	# 틈 물리 공의 놓침으로 끝나는데 다른 공이 본 공 자리에 있으면 그 공(본 공)은 흩어지며 사라진다.
	var main_was_flying := int(rift.main_index) >= 0
	rift.dissolve_remaining()
	if main_was_flying:
		_park_main_ball(owner, registry)
	parked = false
	final_route_count += 1
	# 실점 파단은 owner 의 공 위치를 읽는다(battle_scene_match_event_driver._trigger_score_concede_breach).
	# 나간 공의 자리를 본 공 자리에 적는다(본 공 자리 공이면 이미 그 자리다). 주차한 본 공은 그려지지 않는다.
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


# 본 공 자리 공이 즉시 차감으로 끝났다. 평소에는 득점 경로의 reset_ball 이 지우는, 그 공에 묶인 스킬 비행
# 상태(천뢰격 정지·포물선·빙의, 벽력유성, 허공환영, 회선, 잡기)를 지운다. 그대로 두면 다음에 본 공 자리를
# 넘겨받는 공에 옮겨 붙는다. 공과 무관한 몸 상태(근두운·방패·쿨타임·기력)는 건드리지 않는다.
func _release_main_ball_skill_states(registry: Object) -> void:
	var power: Object = _get_cached_instance(registry, "smasher_power_smash_state")
	if power != null and power.has_method("reset") and (
		_call_bool(power, "is_freeze_active")
		or _call_bool(power, "is_parabola_active")
		or _call_bool(power, "is_ghost_shot_motion_active")
		or _call_bool(power, "is_ghost_possession_active")
	):
		power.reset()
	for key: String in ["smasher_overdrive_state", "smasher_void_phantom_state", "smasher_magnum_grip_state"]:
		var state: Object = _get_cached_instance(registry, key)
		if state != null and state.has_method("reset_round") and (_call_bool(state, "is_active") or _call_bool(state, "is_charging")):
			state.reset_round()
	var wheel: Object = _get_cached_instance(registry, "smasher_wheel_state")
	if wheel != null and wheel.has_method("reset_round") and (_call_bool(wheel, "is_rebound_active") or _call_bool(wheel, "is_rebound_armed")):
		wheel.reset_round()


func _call_bool(target: Object, method: String) -> bool:
	return target.has_method(method) and bool(target.call(method))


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


func _park_main_ball(owner: Object, registry: Object = null) -> void:
	owner.set("ball_active", false)
	owner.set("ball_pos", HIDDEN_BALL_POS)
	owner.set("ball_pos_prev", HIDDEN_BALL_POS)
	owner.set("ball_vel", Vector2.ZERO)
	owner.set("skip_ball_motion_step", false)
	if owner.has_method("reset_ball_interpolation"):
		owner.reset_ball_interpolation()
	# 본 공의 꼬리·잔상·몸 변형이 다음에 본 공 자리를 넘겨받는 공까지 이어 그려지지 않게 지운다.
	_clear_ball_presentation(registry)
	parked = true
	_request_redraw(owner)


func _clear_ball_presentation(registry: Object) -> void:
	if registry == null:
		return
	var ball_effects: Object = _get_cached_instance(registry, "ball_effects")
	if ball_effects != null and ball_effects.has_method("clear_all"):
		ball_effects.clear_all()
	var ball_renderer: Object = _get_cached_instance(registry, "ball_renderer")
	if ball_renderer != null and ball_renderer.has_method("clear"):
		ball_renderer.clear()


# 본 공의 실효 속도(한 물리 프레임 이동량): ball_vel × 임팩트 부스트. 득점 사건(실점 파단 방향)에만 쓴다.
func _read_main_effective_velocity(owner: Object) -> Vector2:
	var vel := OwnerReader.get_vector2(owner, "ball_vel", Vector2.ZERO)
	return vel * maxf(0.0, float(OwnerReader.get_value(owner, "ball_impact_boost", 1.0)))


func _read_last_hit_side(registry: Object) -> String:
	var intensity: Object = _get_cached_instance(registry, "ball_intensity")
	if intensity != null and intensity.has_method("get_last_hit_by"):
		var side := str(intensity.get_last_hit_by()).strip_edges().to_lower()
		if side == SIDE_PLAYER or side == SIDE_BOSS:
			return side
	return ""


# 플레이어 접촉 줄: 공 중심이 히트박스 여유까지 넣은 플레이어 패들 윗면에 닿는 높이.
func _player_contact_line_y(owner: Object) -> float:
	var pos: Vector2 = OwnerReader.get_vector2(owner, "player_pos", Vector2(0.0, 700.0))
	return pos.y - HITBOX_PADDING - WeatherRiftState.BALL_HALF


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
