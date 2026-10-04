extends RefCounted

# 혼란의 틈(날씨 이벤트) 가변 런타임 소유자.
#
# 규칙(사용자 2026-10-05): 맵 가운데에 차원의 틈이 열리고, 공을 랜덤한 방향으로 1개씩 총 3개를
# 원래 공속도의 70%로 발사한다. 플레이어와 보스는 세 공을 모두 막아야 하고, 한 개를 놓칠 때마다
# 놓친 쪽 불씨가 즉시 하나 꺼진다. 라운드는 세 공이 모두 결판나야 끝나고, 전광판은 그 라운드에서
# 꺼진 불씨를 한꺼번에 보여 준다.
#
# 이 상태가 소유하는 것: 틈의 단계, 발사 시계, 공 세 개의 물리(벽·와이드 HUD 범퍼·패들·골라인),
# 보스 AI 표적 선택, 표시용 꼬리·섬광 기록. 점수·불씨·전광판·서브 가로채기·본 공 주차는
# weather_rift_round_bridge.gd 가 소유한다. 물리 틱은 본 공과 같은 자리(update_ball 콜백 끝)에서
# 한 번만 돈다. 패들이 이미 움직인 뒤라 판정이 한 프레임 늦지 않다.
#
# 할당: 공 슬롯·꼬리·섬광 고리는 생성 때 한 번 만들고 재사용한다. 틱마다 새 컨테이너를 만들지
# 않는다. 사건(발사·벽·패들·놓침)은 드문 경계라 events 에 적고 다리가 같은 틱에 소비한다.
# 난수: 틈이 열릴 때 전역 RNG 에서 시드 하나만 받고, 발사 방향은 자체 RandomNumberGenerator 로
# 굴린다. 표시용 시계는 벽시계(msec)라 게임플레이 RNG·틱과 섞이지 않는다.

const PHASE_IDLE := 0
# 틈이 열려 있고 서브(발사 신호)를 기다린다. 본 공은 아직 서브 대기 자리에 있다.
const PHASE_OPEN := 1
# 공을 1개씩 내보내는 중이거나 아직 날고 있는 공이 있다. 본 공은 주차돼 있다.
const PHASE_BARRAGE := 2
# 이번 라운드의 공이 모두 결판났다. 틈이 닫히는 연출만 남는다.
const PHASE_CLOSING := 3

const SLOT_PENDING := 0
const SLOT_FLYING := 1
const SLOT_RESOLVED := 2
const SLOT_DISSOLVED := 3

const BALL_COUNT := 3
# 원래 공속도(서브 속도) 대비 -30%.
const SPEED_RATIO := 0.70
# 막을 때마다 조금씩 빨라지되 원래 공속도를 넘지 않는다(랠리가 끝없이 늘어지지 않게).
const PADDLE_HIT_SPEEDUP := 1.04
const MAX_SPEED_RATIO := 1.0
const FIRST_LAUNCH_DELAY_FRAMES := 24.0
const LAUNCH_INTERVAL_FRAMES := 48.0
# 발사 방향은 세로축에서 이 각도 안. 가로로 눕는 발사는 벽 사이만 오가므로 뺀다.
const LAUNCH_SPREAD_DEG := 55.0
# 패들 맞은 자리(중앙=0, 끝=±1)에 따라 세로축에서 최대 이 각도로 꺾여 나간다.
const PADDLE_DEFLECT_DEG := 55.0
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


func _init() -> void:
	trail_points.resize(BALL_COUNT * TRAIL_LENGTH)
	for index in BALL_COUNT:
		balls.append({
			"index": index, "state": SLOT_PENDING, "serial": 0, "pos": Vector2.ZERO, "vel": Vector2.ZERO,
			"speed": 0.0, "cooldown": 0.0, "age": 0.0, "hits": 0, "last_side": "",
			"launched_msec": 0, "resolved_msec": 0, "exit_side": "",
			"trail_head": 0, "trail_count": 0,
		})
	for _i in BURST_CAPACITY:
		bursts.append({"active": false, "kind": BURST_LAUNCH, "pos": Vector2.ZERO, "dir": Vector2.ZERO, "side": "", "msec": 0})


# 틈을 연다(날씨 시작·같은 날씨의 새 라운드). 이전 라운드의 공은 모두 버린다.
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


# 서브 신호로 발사를 시작한다. 열린 틈에서만 한 번 시작된다.
func begin_barrage(serve_speed: float, now_msec: int = -1) -> bool:
	if phase != PHASE_OPEN or serve_speed <= 0.0:
		return false
	base_speed = serve_speed * SPEED_RATIO
	_launch_timer_frames = FIRST_LAUNCH_DELAY_FRAMES
	launched_count = 0
	phase = PHASE_BARRAGE
	barrage_msec = _now(now_msec)
	return true


func get_unresolved_count() -> int:
	if phase != PHASE_BARRAGE:
		return 0
	var count := BALL_COUNT - launched_count
	for slot in balls:
		if int(slot.state) == SLOT_FLYING:
			count += 1
	return count


func get_flying_count() -> int:
	var count := 0
	for slot in balls:
		if int(slot.state) == SLOT_FLYING:
			count += 1
	return count


# 한 물리 틱. player_rect/boss_rect 은 히트박스 여유까지 넣은 판정 rect 다(비면 그 쪽 판정 생략).
# hud_obstacles 는 와이드 전장 범퍼 목록(760 이면 빈 배열).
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


# 남은 공(대기·비행)을 점수 없이 흩어 없앤다. 라운드가 다른 길로 끝났거나 경기가 끝났을 때.
func dissolve_remaining(now_msec: int = -1) -> int:
	if phase != PHASE_BARRAGE:
		return 0
	var now := _now(now_msec)
	var dissolved := 0
	for slot in balls:
		var state := int(slot.state)
		if state == SLOT_FLYING:
			slot.state = SLOT_DISSOLVED
			slot.resolved_msec = now
			_push_burst(BURST_DISSOLVE, slot.pos, Vector2.ZERO, "", now)
			dissolved += 1
		elif state == SLOT_PENDING:
			slot.state = SLOT_DISSOLVED
			slot.resolved_msec = now
			dissolved += 1
	launched_count = BALL_COUNT
	_begin_closing(now)
	return dissolved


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
		if int(slot.state) != SLOT_FLYING:
			continue
		var eta := _estimate_boss_eta(slot.pos, slot.vel, boss_line_y, player_line_y)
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


# 보스 AI 컨텍스트의 공 키를 표적 공으로 바꾼다(허공환영 기만과 같은 치환 지점). 틈의 공은 부스트·감쇠
# 없이 직진하고 벽에서 반사되므로 정확 도착 예측(prediction_reflect_velocity)과 공 반지름 벽을 쓴다.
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
	context["ball_pos"] = slot.pos
	context["ball_vel"] = slot.vel
	context["ball_active"] = true
	context["waiting_for_serve"] = false
	context["void_phantom_deception_active"] = false
	context["ball_impact_boost"] = 1.0
	context["ball_boost_decay_rate"] = 1.0
	context["ball_min_boost"] = 1.0
	context["prediction_play_left"] = BALL_HALF
	context["prediction_play_right"] = field_width - BALL_HALF
	context["prediction_reflect_velocity"] = true
	context["prediction_target_serial"] = int(slot.serial)
	context["weather_rift_target_serial"] = int(slot.serial)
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
	_launch_timer_frames = 0.0
	_boss_target_serial = 0
	events.clear()
	for slot in balls:
		slot.state = SLOT_PENDING
		slot.serial = 0
		slot.pos = Vector2.ZERO
		slot.vel = Vector2.ZERO
		slot.speed = 0.0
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
	_push_burst(BURST_LAUNCH, center, direction, "", now)
	events.append({"type": EVENT_LAUNCH, "serial": int(slot.serial), "pos": center, "vel": slot.vel})


func _step_ball(slot: Dictionary, step_scale: float, player_rect: Rect2, boss_rect: Rect2, hud_obstacles: Array, now: int) -> void:
	var pos: Vector2 = slot.pos
	var vel: Vector2 = slot.vel
	var cooldown: float = maxf(0.0, float(slot.cooldown) - step_scale)
	slot.age = float(slot.age) + step_scale
	var travel := vel.length() * step_scale
	var substeps := maxi(1, ceili(travel / SUBSTEP_PX))
	var sub_scale := step_scale / float(substeps)
	for _i in substeps:
		pos += vel * sub_scale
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
				vel = _deflect_off_paddle(slot, pos, player_rect, true)
				pos.y = player_rect.position.y - BALL_HALF
				cooldown = PADDLE_HIT_COOLDOWN_FRAMES
				_on_paddle(slot, "player", Vector2(pos.x, player_rect.position.y), vel, now)
			elif vel.y < 0.0 and boss_rect.size.x > 0.0 and ball_rect.intersects(boss_rect):
				vel = _deflect_off_paddle(slot, pos, boss_rect, false)
				pos.y = boss_rect.end.y + BALL_HALF
				cooldown = PADDLE_HIT_COOLDOWN_FRAMES
				_on_paddle(slot, "boss", Vector2(pos.x, boss_rect.end.y), vel, now)
		if pos.y < 0.0:
			_resolve_miss(slot, pos, vel, "player", "top", now)
			return
		if pos.y > FIELD_HEIGHT:
			_resolve_miss(slot, pos, vel, "boss", "bottom", now)
			return
	slot.pos = pos
	slot.vel = vel
	slot.cooldown = cooldown
	_record_trail(slot, pos)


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


func _deflect_off_paddle(slot: Dictionary, pos: Vector2, rect: Rect2, upward: bool) -> Vector2:
	var half_width := maxf(1.0, rect.size.x * 0.5)
	var offset := clampf((pos.x - rect.get_center().x) / half_width, -1.0, 1.0)
	var angle := deg_to_rad(PADDLE_DEFLECT_DEG) * offset
	var speed := minf(float(slot.speed) * PADDLE_HIT_SPEEDUP, base_speed / SPEED_RATIO * MAX_SPEED_RATIO)
	slot.speed = speed
	slot.hits = int(slot.hits) + 1
	return Vector2(sin(angle), cos(angle) * (-1.0 if upward else 1.0)) * speed


func _on_wall(slot: Dictionary, impact: Vector2, vel: Vector2, now: int) -> void:
	_push_burst(BURST_WALL, impact, vel.normalized(), "", now)
	events.append({"type": EVENT_WALL, "serial": int(slot.serial), "pos": impact, "speed": vel.length()})


func _on_paddle(slot: Dictionary, side: String, impact: Vector2, vel: Vector2, now: int) -> void:
	slot.last_side = side
	_push_burst(BURST_PADDLE, impact, vel.normalized(), side, now)
	events.append({"type": EVENT_PADDLE, "serial": int(slot.serial), "side": side, "pos": impact, "speed": vel.length()})


# scoring_side 는 점수를 얻는 쪽(공이 위로 나가면 보스가 놓친 것 = 플레이어 득점).
func _resolve_miss(slot: Dictionary, pos: Vector2, vel: Vector2, scoring_side: String, exit_side: String, now: int) -> void:
	slot.state = SLOT_RESOLVED
	slot.pos = pos
	slot.vel = vel
	slot.resolved_msec = now
	slot.exit_side = exit_side
	var goal := Vector2(pos.x, 0.0 if exit_side == "top" else FIELD_HEIGHT)
	_push_burst(BURST_MISS, goal, vel.normalized(), "boss" if scoring_side == "player" else "player", now)
	events.append({"type": EVENT_MISS, "serial": int(slot.serial), "scoring_side": scoring_side, "pos": pos, "vel": vel})


func _begin_closing(now: int) -> void:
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
