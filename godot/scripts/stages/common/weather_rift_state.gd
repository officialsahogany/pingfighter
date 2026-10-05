extends RefCounted

# 혼란의 틈(날씨 이벤트) 가변 런타임 소유자.
#
# 규칙(사용자 2026-10-05): 맵 가운데에 차원의 틈이 열리고, 공을 랜덤한 방향으로 1개씩 총 3개를
# 원래 공속도의 70%로 발사한다. 플레이어와 보스는 세 공을 모두 막아야 하고, 한 개를 놓칠 때마다
# 놓친 쪽 불씨가 즉시 하나 꺼진다. 라운드는 세 공이 모두 결판나야 끝나고, 전광판은 그 라운드에서
# 꺼진 불씨를 한꺼번에 보여 준다.
# 후속(사용자 2026-10-05): 틈은 공만 뱉고 사라진다(마지막 발사 직후 입이 닫힌다). 혼란의 틈은 한 번만
# 발동한다(has_fired). 틈의 공은 일반 공과 같은 물리 타격과 초식을 받는다: 플레이어 쪽으로 내려가는
# 공이 본 공 자리(SLOT_MAIN)를 넘겨받으면 본 공 파이프라인(ball_update_controller)이 그 공을 친다.
#
# 이 상태가 소유하는 것: 틈의 단계, 발사 시계, 본 공 자리 밖 공(SLOT_FLYING)의 물리(벽·와이드 HUD
# 범퍼·패들·골라인), 본 공 자리 넘김 후보, 보스 AI 표적 선택, 표시용 꼬리·섬광 기록. 점수·불씨·전광판·
# 서브 가로채기·본 공 주차와 넘김 실행은 weather_rift_round_bridge.gd 가 소유한다. 틈 물리 틱은 본 공과
# 같은 자리(update_ball 콜백 끝)에서 한 번만 돈다. 패들이 이미 움직인 뒤라 판정이 한 프레임 늦지 않다.
#
# 속도 모델은 본 공과 같다(사용자 2026-10-05 "때리면 급격히 빨라지는 문제"): 슬롯의 vel 은 기본 속도이고 실제 이동은
# vel × boost 다. 타구는 본 공과 같은 정책(ball_impact_boost_policy)으로 순간 가속(boost)을 주고 그 가속은 본 공처럼
# 잦아들어 1 로 돌아온다. 본 공 자리를 넘기고 받을 때 기본 속도·부스트·감쇠·하한·랠리 상한 보너스를 그대로 옮긴다
# (가속을 기본 속도로 굳히면 넘길 때마다 쌓여 공이 서브 속도의 세 배까지 빨라진다).
#
# 할당: 공 슬롯·꼬리·섬광 고리는 생성 때 한 번 만들고 재사용한다. 틱마다 새 컨테이너를 만들지
# 않는다. 사건(발사·벽·패들·놓침)은 드문 경계라 events 에 적고 다리가 같은 틱에 소비한다.
# 난수: 틈이 열릴 때 전역 RNG 에서 시드 하나만 받고, 발사 방향은 자체 RandomNumberGenerator 로
# 굴린다. 표시용 시계는 벽시계(msec)라 게임플레이 RNG·틱과 섞이지 않는다.

const PHASE_IDLE := 0
# 틈이 열려 있고 서브(발사 신호)를 기다린다. 본 공은 아직 서브 대기 자리에 있다.
const PHASE_OPEN := 1
# 공을 1개씩 내보내는 중이거나 아직 날고 있는 공이 있다.
const PHASE_BARRAGE := 2
# 이번 라운드의 공이 모두 결판났다.
const PHASE_CLOSING := 3

const SLOT_PENDING := 0
# 틈 물리가 움직이는 공(본 공 자리 밖).
const SLOT_FLYING := 1
const SLOT_RESOLVED := 2
const SLOT_DISSOLVED := 3
# 본 공 자리를 넘겨받은 공. 위치·속도는 본 공(owner)이 소유하고 여기는 매 틱 거울로만 받는다.
const SLOT_MAIN := 4

const BALL_COUNT := 3
# 원래 공속도(서브 속도) 대비 -30%.
const SPEED_RATIO := 0.70
const BallImpactBoostPolicy := preload("res://scripts/ball/ball_impact_boost_policy.gd")
# 본 공과 같은 실효 속도 상한(ball_speed_policy.DEFAULT_MAX_BALL_SPEED)과 타구당 랠리 상한 보너스.
const MAX_EFFECTIVE_SPEED := 26.0
const RALLY_BONUS_PER_HIT := 0.5
const RALLY_BONUS_MAX := 10.0
# 틈 물리 패들 반사: 막을 때마다 조금씩 빨라지되 원래 공속도를 넘기지 않는다. 이미 빠른 공(본 공
# 자리에서 내려온 공)을 느리게 만들지는 않는다.
const PADDLE_HIT_SPEEDUP := 1.04
const MAX_SPEED_RATIO := 1.0
const FIRST_LAUNCH_DELAY_FRAMES := 24.0
const LAUNCH_INTERVAL_FRAMES := 48.0
# 마지막 공이 틈을 빠져나가 보이게 된 뒤 입이 닫히기 시작한다.
const MOUTH_CLOSE_DELAY_MSEC := 280
# 발사 방향은 세로축에서 이 각도 안. 가로로 눕는 발사는 벽 사이만 오가므로 뺀다.
const LAUNCH_SPREAD_DEG := 55.0
# 패들 맞은 자리(중앙=0, 끝=±1)에 따라 세로축에서 최대 이 각도로 꺾여 나간다(본 공 max_bounce_angle 과 같다).
const PADDLE_DEFLECT_DEG := 60.0
# 본 공과 같은 충돌 지름·히트박스 여유(ball_motion_collision_detector.check_paddles 와 같은 rect 식).
const BALL_SIZE := 28.6
const BALL_HALF := BALL_SIZE * 0.5
const HITBOX_PADDING := 5.0
const PADDLE_HIT_COOLDOWN_FRAMES := 10.0
const SUBSTEP_PX := 10.0
const FIELD_HEIGHT := 750.0
const CENTER_Y := 375.0
# 보스 표적 전환 여유: 새 공이 이만큼(프레임) 더 급해야 표적을 바꾼다(프레임마다 흔들리지 않게).
const TARGET_SWITCH_MARGIN_FRAMES := 10.0
# 내려가는 공은 플레이어를 거쳐 돌아와야 보스에게 오므로 같은 거리라도 덜 급하다.
const DESCENDING_TARGET_PENALTY_FRAMES := 30.0
# 본 공 자리 넘김 후보: 플레이어 접촉 줄까지 이 프레임 안에 닿는 내려가는 공. 본 공 파이프라인이
# 접촉 전에 공을 넘겨받아 접근·접촉·초식을 처음부터 처리할 만큼의 여유다.
const HANDOFF_ETA_FRAMES := 45.0
# 본 공도 내려오는 중이면 후보가 이만큼 더 급할 때만 바꾼다(같이 내려오는 두 공 사이 깜빡임 방지).
const HANDOFF_SWAP_MARGIN_FRAMES := 6.0

const TRAIL_LENGTH := 16
const BURST_CAPACITY := 12
const BURST_LAUNCH := 0
const BURST_PADDLE := 1
const BURST_WALL := 2
const BURST_MISS := 3
const BURST_DISSOLVE := 4

const EVENT_LAUNCH := "launch"
const EVENT_WALL := "wall"
const EVENT_PADDLE := "paddle"
const EVENT_MISS := "miss"

var phase := PHASE_IDLE
var field_width := 760.0
var center := Vector2(380.0, CENTER_Y)
var base_speed := 0.0
var launched_count := 0
var opened_msec := 0
var barrage_msec := 0
var closing_msec := 0
# 틈 입이 닫히기 시작한 벽시계 msec(0 = 열려 있음). 마지막 발사 직후·흩어짐·결판에서 정해진다.
var mouth_closing_msec := 0
# 이번 틈이 이미 발사했는가(한 번만 발동, weather_event_state.advance_round_start 가 읽는다).
var fired := false
# 본 공 자리를 넘겨받은 슬롯 번호(-1 = 없음).
var main_index := -1
# 본 공 자리 공의 그리기 위치(보간된 본 공 위치). 그리기 직전에 날씨 드라이버가 적는다(표시 전용).
var main_render_pos := Vector2.ZERO
var main_render_valid := false
# 진단·씰용: 이번 틈에서 본 공 자리로 올린 횟수.
var handoff_count := 0
var balls: Array[Dictionary] = []
# 공별 꼬리 고리(슬롯 i 는 [i * TRAIL_LENGTH, (i + 1) * TRAIL_LENGTH)). 멤버 패킹 배열이라 제자리 쓰기다.
var trail_points := PackedVector2Array()
var bursts: Array[Dictionary] = []
var events: Array[Dictionary] = []
var _launch_timer_frames := 0.0
var _next_serial := 1
var _boss_target_serial := 0
var _burst_cursor := 0
var _rng := RandomNumberGenerator.new()
var _impact_policy := BallImpactBoostPolicy.new()
# 타구 가속 정책 문맥(본 공 ball_physics 와 같은 키: 리그·층·날씨). 다리가 발사 시작 때 리그·층을 적는다. 틈 물리 공은
# 틈 날씨 동안에만 있으므로 날씨는 늘 틈이다(정책이 틈의 타구 가속을 본 공과 같이 줄인다).
var _impact_context := {"ai_mode": "champion", "current_stage": 1, "weather_active": true, "weather_type": "rift"}


func _init() -> void:
	trail_points.resize(BALL_COUNT * TRAIL_LENGTH)
	for index in BALL_COUNT:
		balls.append({
			"index": index, "state": SLOT_PENDING, "serial": 0, "pos": Vector2.ZERO, "vel": Vector2.ZERO,
			"speed": 0.0, "boost": 1.0, "boost_decay": 1.0, "boost_min": 1.0, "rally_bonus": 0.0,
			"cooldown": 0.0, "age": 0.0, "hits": 0, "last_side": "",
			"launched_msec": 0, "resolved_msec": 0, "exit_side": "",
			"trail_head": 0, "trail_count": 0,
		})
	for _i in BURST_CAPACITY:
		bursts.append({"active": false, "kind": BURST_LAUNCH, "pos": Vector2.ZERO, "dir": Vector2.ZERO, "side": "", "msec": 0})


# 틈을 연다(날씨 시작). 이전 틈의 공은 모두 버린다.
func arm(width: float, rng_seed: int, now_msec: int = -1) -> void:
	_reset_runtime()
	field_width = maxf(1.0, width)
	center = Vector2(field_width * 0.5, CENTER_Y)
	_rng.seed = rng_seed
	phase = PHASE_OPEN
	opened_msec = _now(now_msec)


func clear() -> void:
	_reset_runtime()
	phase = PHASE_IDLE
	opened_msec = 0


func is_active() -> bool:
	return phase != PHASE_IDLE


func is_open() -> bool:
	return phase == PHASE_OPEN


func is_barrage_active() -> bool:
	return phase == PHASE_BARRAGE


func has_fired() -> bool:
	return fired


# 타구 가속 정책 문맥(리그·층)을 본 공 물리와 맞춘다.
func configure_impact(ai_mode: String, current_stage: int) -> void:
	_impact_context["ai_mode"] = ai_mode
	_impact_context["current_stage"] = current_stage


# 서브 신호로 발사를 시작한다. 열린 틈에서만 한 번 시작된다.
func begin_barrage(serve_speed: float, now_msec: int = -1) -> bool:
	if phase != PHASE_OPEN or serve_speed <= 0.0:
		return false
	base_speed = serve_speed * SPEED_RATIO
	_launch_timer_frames = FIRST_LAUNCH_DELAY_FRAMES
	launched_count = 0
	phase = PHASE_BARRAGE
	fired = true
	barrage_msec = _now(now_msec)
	return true


# 틈 입이 닫히기 시작한 벽시계 msec. 0 이면 아직 열려 있다(렌더러의 닫힘 포락이 읽는다).
func get_mouth_close_msec() -> int:
	return mouth_closing_msec


# 아직 결판나지 않은 공 수(대기 + 틈 물리 + 본 공 자리).
func get_unresolved_count() -> int:
	if phase != PHASE_BARRAGE:
		return 0
	var count := BALL_COUNT - launched_count
	for slot in balls:
		var state := int(slot.state)
		if state == SLOT_FLYING or state == SLOT_MAIN:
			count += 1
	return count


# 지금 날고 있는 공 수(틈 물리 + 본 공 자리).
func get_flying_count() -> int:
	var count := 0
	for slot in balls:
		var state := int(slot.state)
		if state == SLOT_FLYING or state == SLOT_MAIN:
			count += 1
	return count


# 한 물리 틱. player_rect/boss_rect 은 히트박스 여유까지 넣은 판정 rect 다(비면 그 쪽 판정 생략).
# hud_obstacles 는 와이드 전장 범퍼 목록(760 이면 빈 배열). 본 공 자리 공은 본 공 파이프라인이 움직인다.
func step(fps_scale: float, player_rect: Rect2, boss_rect: Rect2, hud_obstacles: Array, now_msec: int = -1) -> void:
	events.clear()
	if phase != PHASE_BARRAGE:
		return
	var step_scale := maxf(0.0, fps_scale)
	if step_scale <= 0.0:
		return
	var now := _now(now_msec)
	_advance_launch_schedule(step_scale, now)
	for slot in balls:
		if int(slot.state) == SLOT_FLYING:
			_step_ball(slot, step_scale, player_rect, boss_rect, hud_obstacles, now)
	if launched_count >= BALL_COUNT and get_flying_count() == 0:
		_begin_closing(now)


# 남은 공(대기·틈 물리·본 공 자리)을 점수 없이 흩어 없앤다. 라운드가 다른 길로 끝났거나 경기가 끝났을 때.
# 본 공 자리 공의 본 공(owner) 처리는 부르는 쪽 몫이다.
func dissolve_remaining(now_msec: int = -1) -> int:
	if phase != PHASE_BARRAGE:
		return 0
	var now := _now(now_msec)
	var dissolved := 0
	for slot in balls:
		var state := int(slot.state)
		if state == SLOT_FLYING or state == SLOT_MAIN:
			slot.state = SLOT_DISSOLVED
			slot.resolved_msec = now
			_push_burst(BURST_DISSOLVE, slot.pos, Vector2.ZERO, "", now)
			dissolved += 1
		elif state == SLOT_PENDING:
			slot.state = SLOT_DISSOLVED
			slot.resolved_msec = now
			dissolved += 1
	main_index = -1
	main_render_valid = false
	launched_count = BALL_COUNT
	_begin_closing(now)
	return dissolved


# --- 본 공 자리 넘김 ------------------------------------------------------------------------------

# 플레이어 접촉 줄까지 남은 프레임(올라가는 공은 INF). 줄을 이미 지났으면 0.
func get_player_eta(index: int, player_line_y: float) -> float:
	if index < 0 or index >= balls.size():
		return INF
	var slot: Dictionary = balls[index]
	var vel: Vector2 = get_effective_velocity(index)
	if vel.y <= 0.001:
		return INF
	var pos: Vector2 = slot.pos
	return maxf(0.0, player_line_y - pos.y) / vel.y


# 한 물리 프레임 이동량(기본 속도 × 부스트).
func get_effective_velocity(index: int) -> Vector2:
	if index < 0 or index >= balls.size():
		return Vector2.ZERO
	var slot: Dictionary = balls[index]
	return Vector2(slot.vel) * float(slot.boost)


# 본 공 자리를 넘겨받을 후보: 틈 물리 공 중 HANDOFF_ETA_FRAMES 안에 플레이어 줄에 닿는 가장 급한 공(-1 = 없음).
func find_player_handoff_candidate(player_line_y: float) -> int:
	if phase != PHASE_BARRAGE:
		return -1
	var best := -1
	var best_eta := HANDOFF_ETA_FRAMES
	for index in balls.size():
		if int(balls[index].state) != SLOT_FLYING:
			continue
		var eta := get_player_eta(index, player_line_y)
		if eta <= best_eta:
			best_eta = eta
			best = index
	return best


# 틈 물리 공을 본 공 자리로 올린다(본 공 설정은 다리가 한다). 자리가 차 있으면 false.
func promote(index: int) -> bool:
	if phase != PHASE_BARRAGE or main_index >= 0 or index < 0 or index >= balls.size():
		return false
	var slot: Dictionary = balls[index]
	if int(slot.state) != SLOT_FLYING:
		return false
	slot.state = SLOT_MAIN
	slot.cooldown = 0.0
	main_index = index
	main_render_valid = false
	handoff_count += 1
	return true


# 본 공 자리 공을 틈 물리로 내려놓는다. 본 공의 위치·기본 속도(ball_vel)·부스트·감쇠·하한·랠리 상한 보너스를 그대로
# 받는다(가속을 기본 속도에 굳히지 않는다).
func demote_main(
	pos: Vector2, vel: Vector2, boost: float = 1.0, boost_decay: float = 1.0, boost_min: float = 1.0,
	rally_bonus: float = 0.0, last_side: String = ""
) -> int:
	if main_index < 0:
		return -1
	var index := main_index
	var slot: Dictionary = balls[index]
	slot.state = SLOT_FLYING
	_store_motion(slot, pos, vel, boost, boost_decay, boost_min, rally_bonus, last_side)
	slot.cooldown = 0.0
	main_index = -1
	main_render_valid = false
	return index


# 본 공 자리 공의 움직임을 본 공에서 받아 적는다(보스 표적·꼬리·내려놓기 대비, 물리 틱마다 한 번).
func sync_main(
	pos: Vector2, vel: Vector2, boost: float = 1.0, boost_decay: float = 1.0, boost_min: float = 1.0,
	rally_bonus: float = 0.0, last_side: String = ""
) -> void:
	if main_index < 0:
		return
	_store_motion(balls[main_index], pos, vel, boost, boost_decay, boost_min, rally_bonus, last_side)


func _store_motion(
	slot: Dictionary, pos: Vector2, vel: Vector2, boost: float, boost_decay: float, boost_min: float,
	rally_bonus: float, last_side: String
) -> void:
	slot.pos = pos
	slot.vel = vel
	slot.speed = vel.length()
	slot.boost = maxf(0.01, boost)
	slot.boost_decay = boost_decay
	slot.boost_min = boost_min
	slot.rally_bonus = rally_bonus
	if last_side != "":
		slot.last_side = last_side
	_record_trail(slot, pos)


# 본 공 자리 공이 골라인을 나갔다(본 공 파이프라인의 득점 이벤트). 결판으로 적고 자리를 비운다.
# 점수 처리는 다리가 한다(사건 목록에는 넣지 않는다). 공의 일련번호를 돌려준다(없으면 0).
func resolve_main(scoring_side: String, pos: Vector2, vel: Vector2, now_msec: int = -1) -> int:
	if main_index < 0:
		return 0
	var slot: Dictionary = balls[main_index]
	main_index = -1
	main_render_valid = false
	_mark_resolved(slot, pos, vel, scoring_side, _now(now_msec))
	return int(slot.serial)


# 본 공 자리 공이 다리를 거치지 않고 사라졌다(연습 모드 회수 등). 점수 없이 흩는다.
func drop_main(now_msec: int = -1) -> void:
	if main_index < 0:
		return
	var now := _now(now_msec)
	var slot: Dictionary = balls[main_index]
	slot.state = SLOT_DISSOLVED
	slot.resolved_msec = now
	_push_burst(BURST_DISSOLVE, slot.pos, Vector2.ZERO, "", now)
	main_index = -1
	main_render_valid = false


func set_main_render_pos(pos: Vector2) -> void:
	main_render_pos = pos
	main_render_valid = main_index >= 0


# --- 보스 AI 표적 ------------------------------------------------------------------------------

# 보스 AI 가 쫓을 공의 슬롯 번호(없으면 -1). 올라오는 공 중 보스 줄에 가장 먼저 닿는 공을 고르고,
# 올라오는 공이 없으면 플레이어를 거쳐 가장 먼저 돌아올 공을 고른다. 표적은 여유 프레임 이상
# 더 급한 공이 나타날 때만 바꾼다. 물리 프레임당 한 번(보스 AI 컨텍스트 빌드) 부른다.
func select_boss_target(boss_line_y: float, player_line_y: float) -> int:
	if phase != PHASE_BARRAGE:
		_boss_target_serial = 0
		return -1
	var best := -1
	var best_eta := INF
	var current := -1
	var current_eta := INF
	for index in balls.size():
		var slot: Dictionary = balls[index]
		var state := int(slot.state)
		if state != SLOT_FLYING and state != SLOT_MAIN:
			continue
		var eta := _estimate_boss_eta(slot.pos, get_effective_velocity(index), boss_line_y, player_line_y)
		if int(slot.serial) == _boss_target_serial:
			current = index
			current_eta = eta
		if eta < best_eta:
			best_eta = eta
			best = index
	if best < 0:
		_boss_target_serial = 0
		return -1
	if current >= 0 and current != best and current_eta - best_eta < TARGET_SWITCH_MARGIN_FRAMES:
		return current
	_boss_target_serial = int(balls[best].serial)
	return best


func get_boss_target_serial() -> int:
	return _boss_target_serial


# 보스 AI 컨텍스트의 공 키를 표적 공으로 바꾼다(허공환영 기만과 같은 치환 지점). 틈 물리 공은 부스트·감쇠
# 없이 직진하고 벽에서 반사되므로 정확 도착 예측(prediction_reflect_velocity)과 공 반지름 벽을 쓴다.
# 본 공 자리 공이 표적이면 컨텍스트가 이미 실제 본 공을 서술하므로 공 키는 덮지 않는다.
# 표적 일련번호는 예측 상태가 표적이 바뀔 때 실수 굴림을 새 기회로 다시 하게 한다(GRT-011).
func apply_boss_ai_context(context: Dictionary) -> bool:
	if phase != PHASE_BARRAGE:
		return false
	var ball_size := float(context.get("ball_size", BALL_SIZE))
	var boss_line_y := (
		float(context.get("boss_y", 25.0))
		+ float(context.get("boss_hitbox_height", 40.0))
		+ float(context.get("hitbox_padding", HITBOX_PADDING))
		+ ball_size * 0.5
	)
	var player_pos: Vector2 = context.get("player_pos", Vector2(0.0, 700.0))
	var index := select_boss_target(boss_line_y, player_pos.y - ball_size * 0.5)
	if index < 0:
		return false
	var slot: Dictionary = balls[index]
	context["prediction_target_serial"] = int(slot.serial)
	context["weather_rift_target_serial"] = int(slot.serial)
	if int(slot.state) == SLOT_MAIN:
		return true
	context["ball_pos"] = slot.pos
	context["ball_vel"] = slot.vel
	context["ball_active"] = true
	context["waiting_for_serve"] = false
	context["void_phantom_deception_active"] = false
	context["ball_impact_boost"] = float(slot.boost)
	context["ball_boost_decay_rate"] = float(slot.boost_decay)
	context["ball_min_boost"] = float(slot.boost_min)
	context["prediction_play_left"] = BALL_HALF
	context["prediction_play_right"] = field_width - BALL_HALF
	context["prediction_reflect_velocity"] = true
	return true


func _estimate_boss_eta(pos: Vector2, vel: Vector2, boss_line_y: float, player_line_y: float) -> float:
	if vel.y < -0.001:
		return maxf(0.0, pos.y - boss_line_y) / -vel.y
	if vel.y > 0.001:
		var down := maxf(0.0, player_line_y - pos.y) / vel.y
		var back := maxf(0.0, player_line_y - boss_line_y) / vel.y
		return down + back + DESCENDING_TARGET_PENALTY_FRAMES
	return 9999.0


func _reset_runtime() -> void:
	base_speed = 0.0
	launched_count = 0
	barrage_msec = 0
	closing_msec = 0
	mouth_closing_msec = 0
	fired = false
	main_index = -1
	main_render_valid = false
	handoff_count = 0
	_launch_timer_frames = 0.0
	_boss_target_serial = 0
	events.clear()
	for slot in balls:
		slot.state = SLOT_PENDING
		slot.serial = 0
		slot.pos = Vector2.ZERO
		slot.vel = Vector2.ZERO
		slot.speed = 0.0
		slot.boost = 1.0
		slot.boost_decay = 1.0
		slot.boost_min = 1.0
		slot.rally_bonus = 0.0
		slot.cooldown = 0.0
		slot.age = 0.0
		slot.hits = 0
		slot.last_side = ""
		slot.launched_msec = 0
		slot.resolved_msec = 0
		slot.exit_side = ""
		slot.trail_head = 0
		slot.trail_count = 0
	for burst in bursts:
		burst.active = false
	_burst_cursor = 0


func _advance_launch_schedule(step_scale: float, now: int) -> void:
	if launched_count >= BALL_COUNT:
		return
	_launch_timer_frames -= step_scale
	while _launch_timer_frames <= 0.0 and launched_count < BALL_COUNT:
		_launch_next(now)
		_launch_timer_frames += LAUNCH_INTERVAL_FRAMES


func _launch_next(now: int) -> void:
	var slot: Dictionary = balls[launched_count]
	var upward := _rng.randf() < 0.5
	var spread := deg_to_rad(_rng.randf_range(-LAUNCH_SPREAD_DEG, LAUNCH_SPREAD_DEG))
	var direction := Vector2(sin(spread), cos(spread) * (-1.0 if upward else 1.0))
	slot.state = SLOT_FLYING
	slot.serial = _next_serial
	_next_serial += 1
	slot.pos = center
	slot.vel = direction * base_speed
	slot.speed = base_speed
	# 틈은 공을 고르게 뱉는다(서브의 출발 가속 없음).
	slot.boost = 1.0
	slot.boost_decay = 1.0
	slot.boost_min = 1.0
	slot.rally_bonus = 0.0
	slot.cooldown = 0.0
	slot.age = 0.0
	slot.hits = 0
	slot.last_side = ""
	slot.launched_msec = now
	slot.resolved_msec = 0
	slot.exit_side = ""
	slot.trail_head = 0
	slot.trail_count = 0
	_record_trail(slot, center)
	launched_count += 1
	if launched_count >= BALL_COUNT and mouth_closing_msec == 0:
		# 공을 다 뱉었다: 마지막 공이 빠져나간 뒤 틈은 닫힌다(공은 계속 날아간다).
		mouth_closing_msec = now + MOUTH_CLOSE_DELAY_MSEC
	_push_burst(BURST_LAUNCH, center, direction, "", now)
	events.append({"type": EVENT_LAUNCH, "serial": int(slot.serial), "pos": center, "vel": slot.vel})


func _step_ball(slot: Dictionary, step_scale: float, player_rect: Rect2, boss_rect: Rect2, hud_obstacles: Array, now: int) -> void:
	var pos: Vector2 = slot.pos
	var vel: Vector2 = _settle_boost(slot, step_scale)
	var cooldown: float = maxf(0.0, float(slot.cooldown) - step_scale)
	slot.age = float(slot.age) + step_scale
	var travel := vel.length() * float(slot.boost) * step_scale
	var substeps := maxi(1, ceili(travel / SUBSTEP_PX))
	var sub_scale := step_scale / float(substeps)
	for _i in substeps:
		pos += vel * float(slot.boost) * sub_scale
		if pos.x - BALL_HALF <= 0.0 and vel.x < 0.0:
			pos.x = BALL_HALF
			vel.x = -vel.x
			_on_wall(slot, Vector2(0.0, pos.y), vel, now)
		elif pos.x + BALL_HALF >= field_width and vel.x > 0.0:
			pos.x = field_width - BALL_HALF
			vel.x = -vel.x
			_on_wall(slot, Vector2(field_width, pos.y), vel, now)
		if not hud_obstacles.is_empty():
			vel = _bounce_off_hud_obstacles(slot, pos, vel, hud_obstacles, now)
			pos = slot.pos
		var ball_rect := Rect2(pos.x - BALL_HALF, pos.y - BALL_HALF, BALL_SIZE, BALL_SIZE)
		if cooldown <= 0.0:
			if vel.y > 0.0 and player_rect.size.x > 0.0 and ball_rect.intersects(player_rect):
				vel = _deflect_off_paddle(slot, pos, vel, player_rect, true)
				pos.y = player_rect.position.y - BALL_HALF
				cooldown = PADDLE_HIT_COOLDOWN_FRAMES
				_on_paddle(slot, "player", Vector2(pos.x, player_rect.position.y), vel, now)
			elif vel.y < 0.0 and boss_rect.size.x > 0.0 and ball_rect.intersects(boss_rect):
				vel = _deflect_off_paddle(slot, pos, vel, boss_rect, false)
				pos.y = boss_rect.end.y + BALL_HALF
				cooldown = PADDLE_HIT_COOLDOWN_FRAMES
				_on_paddle(slot, "boss", Vector2(pos.x, boss_rect.end.y), vel, now)
		if pos.y < 0.0:
			_resolve_miss(slot, pos, vel, "player", now)
			return
		if pos.y > FIELD_HEIGHT:
			_resolve_miss(slot, pos, vel, "boss", now)
			return
	slot.pos = pos
	slot.vel = vel
	slot.cooldown = cooldown
	_record_trail(slot, pos)


# 본 공 프레임의 부스트 처리와 같다: 감쇠(ball_impact_decay_policy: 하한 위에서만 감쇠율^프레임) → 1 아래로 내려가지
# 않음(apply_ball_speed_limits 의 max(1, boost)) → 틈 날씨 랠리 최저속 바닥(base_speed = 서브 속도 × 0.70) → 실효 상한
# (26 + 랠리 보너스)을 넘으면 기본 속도를 줄인다(_cap_effective_velocity). 기본 속도를 돌려준다.
func _settle_boost(slot: Dictionary, step_scale: float) -> Vector2:
	var vel: Vector2 = slot.vel
	var boost := float(slot.boost)
	var boost_min := float(slot.boost_min)
	if boost > boost_min:
		boost = maxf(boost * pow(clampf(float(slot.boost_decay), 0.01, 0.9999), step_scale), boost_min)
	boost = maxf(boost, 1.0)
	var speed := vel.length()
	if speed > 0.0001:
		boost = maxf(boost, base_speed / speed)
		var cap := MAX_EFFECTIVE_SPEED + float(slot.rally_bonus)
		if speed * boost > cap:
			vel = vel.normalized() * (cap / boost)
	slot.boost = boost
	slot.vel = vel
	return vel


# 와이드 전장 HUD 범퍼(원·사각)에서 튕긴다. 판정 식은 본 공의 check_hud_obstacles 와 같고,
# 범퍼 보상(게이지·쿨다운 회복)은 본 공 전용이라 여기서는 반사만 한다. slot.pos 에 분리 위치를 쓴다.
func _bounce_off_hud_obstacles(slot: Dictionary, pos: Vector2, vel: Vector2, hud_obstacles: Array, now: int) -> Vector2:
	slot.pos = pos
	for value in hud_obstacles:
		if not (value is Dictionary):
			continue
		var obstacle: Dictionary = value
		var normal := Vector2.ZERO
		var separated := pos
		if str(obstacle.get("shape", "")) == "circle":
			var obstacle_center: Vector2 = obstacle.get("center", Vector2.ZERO)
			var radius := float(obstacle.get("radius", 0.0))
			var offset := pos - obstacle_center
			if offset.length_squared() >= (radius + BALL_HALF) * (radius + BALL_HALF) or vel.dot(offset) >= 0.0:
				continue
			normal = offset.normalized()
			separated = obstacle_center + normal * (radius + BALL_HALF)
		else:
			var rect: Rect2 = obstacle.get("rect", Rect2())
			if not Rect2(pos - Vector2.ONE * BALL_HALF, Vector2.ONE * BALL_SIZE).intersects(rect):
				continue
			var expanded := rect.grow(BALL_HALF)
			var depth := pos.x - expanded.position.x
			normal = Vector2.LEFT
			var candidate := expanded.end.x - pos.x
			if candidate < depth:
				depth = candidate
				normal = Vector2.RIGHT
			candidate = pos.y - expanded.position.y
			if candidate < depth:
				depth = candidate
				normal = Vector2.UP
			candidate = expanded.end.y - pos.y
			if candidate < depth:
				depth = candidate
				normal = Vector2.DOWN
			if vel.dot(normal) >= 0.0:
				continue
			separated = pos + normal * depth
		var reflected := vel - 2.0 * vel.dot(normal) * normal
		slot.pos = separated
		_on_wall(slot, separated - normal * BALL_HALF, reflected, now)
		return reflected
	return vel


# 틈 물리 패들 반사. 기본 속도는 4% 오르되 원래 공속도를 넘기지 않고(빠른 공은 늦추지 않는다), 순간 가속은 본 공 타구와
# 같은 정책·입력(타구 전 속도 벡터·타구 전 기본 속도·발사 각)으로 주고 프레임마다 잦아든다. 랠리 상한 보너스도 본 공처럼 쌓인다.
func _deflect_off_paddle(slot: Dictionary, pos: Vector2, pre_vel: Vector2, rect: Rect2, upward: bool) -> Vector2:
	var half_width := maxf(1.0, rect.size.x * 0.5)
	var offset := clampf((pos.x - rect.get_center().x) / half_width, -1.0, 1.0)
	var angle := deg_to_rad(PADDLE_DEFLECT_DEG) * offset
	var current := pre_vel.length()
	var cap := base_speed / SPEED_RATIO * MAX_SPEED_RATIO
	var speed := maxf(current, minf(current * PADDLE_HIT_SPEEDUP, cap))
	var impact: Dictionary = _impact_policy.compute_dynamic_impact_boost(pre_vel, current, angle, _impact_context)
	slot.boost = maxf(1.0, float(impact.get("boost", 1.0)))
	slot.boost_decay = float(impact.get("decay_rate", 1.0))
	slot.boost_min = float(impact.get("min_boost", 1.0))
	slot.rally_bonus = minf(float(slot.rally_bonus) + RALLY_BONUS_PER_HIT, RALLY_BONUS_MAX)
	slot.speed = speed
	slot.hits = int(slot.hits) + 1
	return Vector2(sin(angle), cos(angle) * (-1.0 if upward else 1.0)) * speed


func _on_wall(slot: Dictionary, impact: Vector2, vel: Vector2, now: int) -> void:
	_push_burst(BURST_WALL, impact, vel.normalized(), "", now)
	events.append({"type": EVENT_WALL, "serial": int(slot.serial), "pos": impact, "speed": vel.length() * float(slot.boost)})


func _on_paddle(slot: Dictionary, side: String, impact: Vector2, vel: Vector2, now: int) -> void:
	slot.last_side = side
	_push_burst(BURST_PADDLE, impact, vel.normalized(), side, now)
	events.append({"type": EVENT_PADDLE, "serial": int(slot.serial), "side": side, "pos": impact, "speed": vel.length() * float(slot.boost)})


# scoring_side 는 점수를 얻는 쪽(공이 위로 나가면 보스가 놓친 것 = 플레이어 득점).
func _resolve_miss(slot: Dictionary, pos: Vector2, vel: Vector2, scoring_side: String, now: int) -> void:
	var effective := vel * float(slot.boost)
	_mark_resolved(slot, pos, vel, scoring_side, now)
	events.append({"type": EVENT_MISS, "serial": int(slot.serial), "scoring_side": scoring_side, "pos": pos, "vel": effective})


func _mark_resolved(slot: Dictionary, pos: Vector2, vel: Vector2, scoring_side: String, now: int) -> void:
	slot.state = SLOT_RESOLVED
	slot.pos = pos
	slot.vel = vel
	slot.resolved_msec = now
	var exit_side := "top" if scoring_side == "player" else "bottom"
	slot.exit_side = exit_side
	var goal := Vector2(pos.x, 0.0 if exit_side == "top" else FIELD_HEIGHT)
	_push_burst(BURST_MISS, goal, vel.normalized(), "boss" if scoring_side == "player" else "player", now)


func _begin_closing(now: int) -> void:
	if mouth_closing_msec == 0:
		mouth_closing_msec = now
	if phase == PHASE_CLOSING:
		return
	phase = PHASE_CLOSING
	closing_msec = now
	_boss_target_serial = 0


func _record_trail(slot: Dictionary, pos: Vector2) -> void:
	var head := int(slot.trail_head)
	trail_points[int(slot.index) * TRAIL_LENGTH + head] = pos
	slot.trail_head = (head + 1) % TRAIL_LENGTH
	slot.trail_count = mini(TRAIL_LENGTH, int(slot.trail_count) + 1)


func _push_burst(kind: int, pos: Vector2, direction: Vector2, side: String, now: int) -> void:
	var burst: Dictionary = bursts[_burst_cursor]
	burst.active = true
	burst.kind = kind
	burst.pos = pos
	burst.dir = direction
	burst.side = side
	burst.msec = now
	_burst_cursor = (_burst_cursor + 1) % BURST_CAPACITY


func _now(now_msec: int) -> int:
	return now_msec if now_msec >= 0 else Time.get_ticks_msec()
