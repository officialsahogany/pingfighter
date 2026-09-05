extends RefCounted

# 스매셔 벽력유성(霹靂流星) 공 VFX — 순수 절차적(텍스처 없음).
#
# 정체성 = 벽력(뇌전) + 유성(불타는 머리 + 길게 끌리는 꼬리). 옛 "오버드라이브
# 폭주"(기계적 과부하 링 + 회전 틱)의 잔재를 걷어내고 이 두 축으로만 그린다:
#   · 유성 = 흰 코어 → 청록 중간 → 넓고 옅은 플룸의 3겹 테이퍼 꼬리 + 불티
#   · 벽력 = 각진 방전(직선 금지). 머리 주변 크래클 + 급전 폭발의 갈래
#
# 신호 계약 소비(구독자, Opus 비주얼 레인): 배선이 노출한 스냅샷
# (smasher_overdrive_active / _armed / _phase / kink_serial / last_kink_event)만
# 읽어 얹는다. base_heading·물리는 건드리지 않는다.
#
# 좌표: draw()가 받는 pos 는 이미 보간 + shake 가 반영된 스크린 draw 좌표라,
# 매 렌더 프레임 그 pos 를 히스토리에 샘플링하면 공의 실제 경로가 곧 트레일이
# 된다(별도 좌표 변환 불필요).
#
# ⚠️`kink_serial` 은 주기적 지그재그가 아니라 **단발 급전(break)** 카운터다
# (궤도 = 기만 활강 → 늦은 역방향 급전). 비행당 보통 1회만 증가하므로 폭발은
# "여러 번 중 하나"가 아니라 그 궤도의 시그니처 순간이다.
#
# ⚠️흔들림 정책: **폭발은 시드 고정(형태 불변), 뇌전 크래클은 점멸**이다.
# 폭발이 매 프레임 재추첨되면 "한 번 터짐"이 노이즈로 뭉개지고, 반대로 크래클이
# 고정되면 뇌전이 아니라 정지한 철사로 보인다. 두 규칙을 섞지 마라.

const CYAN := Color(80.0 / 255.0, 225.0 / 255.0, 1.0)
const HOT := Color(0.78, 0.98, 1.0)
const HISTORY_MAX := 26
const SPARK_LIFE := 20.0
const SPARK_MAX := 3
# 급전 폭발 레이어 튜닝. 수명이 짧아야 "잠시 터진다"로 읽힌다.
const BURST_CORE_RATIO := 0.22     # 코어 섬광이 사는 수명 비율
const BURST_RING_MAX_R := 58.0
const BURST_RAY_COUNT := 9
const BURST_RAY_SEGMENTS := 3      # 벽력 = 직선이 아니라 꺾인 방전
const BURST_EMBER_COUNT := 9
const BURST_V_LEN := 46.0          # 꺾임 각을 그리는 V자 갈래 길이
# 유성 꼬리: 코어는 앞쪽 일부에만 살아야 "머리가 탄다"로 읽힌다.
const TAIL_CORE_HEAD_RATIO := 0.55
const TAIL_EMBER_STRIDE := 4       # 몇 번째 히스토리 점마다 불티를 흘릴지
# 급전 이후는 확정타라 꼬리·발광을 키운다(기만 활강은 상대적으로 담백).
const BREAK_INTENSITY := 1.35
# 뇌전 크래클: 프레임마다 재추첨하면 노이즈라 N프레임 단위로 양자화해 점멸시킨다.
const CRACKLE_FLICKER_STEP := 3.0
const CRACKLE_COUNT := 4
const CRACKLE_SEGMENTS := 3

var _history: PackedVector2Array = PackedVector2Array()
var _last_serial := -1
var _sparks: Array = []          # 각 항목: {"pos", "age", "dir", "in_dir", "seed"}
var _fade := 0.0                 # 0..1 부드러운 인/아웃 엔벨로프
var _armed_fade := 0.0           # 무장 예고 연출 엔벨로프(활성과 별개)
var _pulse_clock := 0.0
var _break_intensity := 0.0      # 0=기만 활강, 1=급전 후. 페이즈 전환을 부드럽게


func clear() -> void:
	_history = PackedVector2Array()
	_sparks.clear()
	_last_serial = -1
	_fade = 0.0
	_armed_fade = 0.0
	_pulse_clock = 0.0
	_break_intensity = 0.0


func draw(
	canvas: CanvasItem,
	pos: Vector2,
	fx: Dictionary,
	ball_vel: Vector2,
	lod_scale: float,
	render_alpha: float = 1.0
) -> void:
	if canvas == null:
		return
	var active: bool = bool(fx.get("smasher_overdrive_active", false))
	var armed: bool = bool(fx.get("smasher_overdrive_armed", false))
	var broken: bool = str(fx.get("smasher_overdrive_phase", "glide")) == "break"
	advance(
		pos,
		active,
		int(fx.get("kink_serial", 0)),
		ball_vel,
		_get_dict(fx, "last_kink_event"),
		armed,
		broken
	)

	if _fade <= 0.001 and _armed_fade <= 0.001 and _history.size() < 2 and _sparks.is_empty():
		return

	var detail: float = clampf(lod_scale, 0.35, 1.0)
	var alpha_scale: float = clampf(render_alpha, 0.0, 1.0)
	var heading: Vector2 = ball_vel.normalized() if ball_vel.length_squared() > 0.01 else Vector2(0.0, -1.0)
	# 무장 예고는 아직 발동 전이라 꼬리/셸 없이 단독으로만 뜬다.
	if not active and _armed_fade > 0.01:
		_draw_armed_tell(canvas, pos, detail, alpha_scale)
	_draw_trail(canvas, detail, alpha_scale)
	_draw_sparks(canvas, detail, alpha_scale)
	if active or _fade > 0.02:
		_draw_ball_shell(canvas, pos, heading, detail, alpha_scale)


# 상태 전진(렌더와 분리 — 스모크가 draw_* 없이 트레일 로직을 봉인할 수 있게).
func advance(
	pos: Vector2,
	active: bool,
	kink_serial: int,
	ball_vel: Vector2,
	break_event: Dictionary = {},
	armed: bool = false,
	broken: bool = false
) -> void:
	_fade = move_toward(_fade, 1.0 if active else 0.0, 0.12)
	# 무장 예고는 발동하면 즉시 꺼진다(발동 연출과 겹치면 지저분해진다).
	_armed_fade = move_toward(_armed_fade, 1.0 if (armed and not active) else 0.0, 0.16)
	# 페이즈 전환도 램프로 — 급전 프레임에 꼬리가 계단식으로 튀지 않게.
	_break_intensity = move_toward(_break_intensity, 1.0 if (active and broken) else 0.0, 0.10)
	_pulse_clock += 0.10
	if active:
		_history.push_back(pos)
		while _history.size() > HISTORY_MAX:
			_history.remove_at(0)
		if _last_serial < 0:
			_last_serial = kink_serial
		elif kink_serial > _last_serial:
			_spawn_break_spark(pos, ball_vel, break_event)
			_last_serial = kink_serial
	elif _history.size() > 0:
		# 비활성: 꼬리부터 한 점씩 흘려보내 트레일을 소멸시킨다.
		_history.remove_at(0)
	_advance_sparks()


# 유성 꼬리: 3겹 테이퍼(넓고 옅은 플룸 → 청록 중간 → 흰 코어) + 흘리는 불티.
# 꼬리 끝이 뾰족하게 사라져야 "유성"이고, 균일 두께면 그냥 리본이 된다. 그래서
# 플룸은 pow(head, 0.65)로 앞쪽에서 넓게 버티다 꼬리에서 급히 좁히고, 코어는
# 앞쪽 TAIL_CORE_HEAD_RATIO 구간에만 존재한다(= 머리만 탄다).
func _draw_trail(canvas: CanvasItem, detail: float, alpha_scale: float) -> void:
	var n: int = _history.size()
	if n < 2:
		return
	var intensity: float = 1.0 + (BREAK_INTENSITY - 1.0) * _break_intensity
	for i in range(n - 1):
		var head: float = float(i) / float(n - 1)   # 0=꼬리(오래됨) .. 1=머리(공)
		var alpha: float = _fade * lerpf(0.0, 0.62, head) * intensity * alpha_scale
		if alpha <= 0.01:
			continue
		var a_from: Vector2 = _history[i]
		var a_to: Vector2 = _history[i + 1]
		var plume_t: float = pow(head, 0.65)
		var plume_w: float = lerpf(1.5, 17.0, plume_t) * detail * intensity
		var mid_w: float = lerpf(1.0, 8.5, head) * detail
		canvas.draw_line(a_from, a_to, Color(CYAN.r, CYAN.g, CYAN.b, alpha * 0.20), plume_w, true)
		canvas.draw_line(a_from, a_to, Color(CYAN.r, CYAN.g, CYAN.b, alpha * 0.55), mid_w, true)
		# 흰 코어는 머리 쪽 일부에만.
		if head >= 1.0 - TAIL_CORE_HEAD_RATIO:
			var core_t: float = (head - (1.0 - TAIL_CORE_HEAD_RATIO)) / TAIL_CORE_HEAD_RATIO
			var core_w: float = lerpf(0.8, 4.2, core_t) * detail
			canvas.draw_line(a_from, a_to, Color(1.0, 1.0, 1.0, alpha * core_t * 0.95), core_w, true)
	_draw_trail_embers(canvas, n, detail, intensity, alpha_scale)


# 꼬리에서 떨어져 나가는 불티. 히스토리 점을 stride 로 솎아 수직 방향으로
# 밀어내면 "타면서 부스러기가 뜯긴다"로 읽힌다. 상태 없이 결정적 해시로만
# 배치해 추가 메모리/수명 관리가 필요 없다.
func _draw_trail_embers(
	canvas: CanvasItem, n: int, detail: float, intensity: float, alpha_scale: float
) -> void:
	if detail < 0.5 or n < 4:
		return
	var i: int = 1
	while i < n - 1:
		var head: float = float(i) / float(n - 1)
		# 꼬리 쪽(오래된 점)일수록 멀리 밀리고 더 흐려진다.
		var age_t: float = 1.0 - head
		var alpha: float = _fade * (1.0 - age_t) * 0.55 * intensity * alpha_scale
		if alpha > 0.02:
			var seg: Vector2 = _history[i + 1] - _history[i]
			if seg.length_squared() > 0.01:
				var normal: Vector2 = Vector2(-seg.y, seg.x).normalized()
				var side: float = 1.0 if _hash01(float(i) * 3.77) > 0.5 else -1.0
				var push: float = age_t * lerpf(4.0, 15.0, _hash01(float(i) * 9.13)) * detail
				var p: Vector2 = _history[i] + normal * side * push
				canvas.draw_circle(p, maxf(0.6, (1.0 - age_t) * 2.4 * detail), Color(HOT.r, HOT.g, HOT.b, alpha))
		i += TAIL_EMBER_STRIDE


func _spawn_break_spark(pos: Vector2, ball_vel: Vector2, break_event: Dictionary = {}) -> void:
	var dir: Vector2 = ball_vel.normalized() if ball_vel.length_squared() > 0.01 else Vector2(0.0, -1.0)
	# 나가는 방향은 상태가 실어 준 급전 heading 을 우선한다(드로우 시점의
	# ball_vel 과 같지만, 보간/속도제한이 끼어든 프레임에서도 기하가 흔들리지
	# 않는다). 들어온 방향이 없으면 V자 대신 방사형으로만 그린다.
	var out_dir: Vector2 = _dict_vec(break_event, "heading")
	if out_dir.length_squared() > 0.01:
		dir = out_dir.normalized()
	var in_dir: Vector2 = _dict_vec(break_event, "incoming_heading")
	if in_dir.length_squared() > 0.01:
		in_dir = in_dir.normalized()
	else:
		in_dir = Vector2.ZERO
	_sparks.push_back({
		"pos": pos,
		"age": 0.0,
		"dir": dir,
		"in_dir": in_dir,
		# 방전 갈래를 매번 다르게(그러나 한 폭발 안에서는 고정) 만드는 시드.
		"seed": float(_pulse_clock) * 7.13 + float(_sparks.size()) * 2.71,
	})
	while _sparks.size() > SPARK_MAX:
		_sparks.remove_at(0)


func _advance_sparks() -> void:
	var i: int = _sparks.size() - 1
	while i >= 0:
		var spark: Dictionary = _sparks[i]
		var age: float = float(spark.get("age", 0.0)) + 1.0
		spark["age"] = age
		if age >= SPARK_LIFE:
			_sparks.remove_at(i)
		i -= 1


# 급전 폭발. 꺾인 그 지점에서 에너지가 터지는 한 순간을 6겹으로 쌓는다:
# 코어 섬광 → 충격파 링(2겹) → 꺾임 각을 그리는 V자 → 벽력 방전 갈래 →
# 잔불. 개별 이벤트라 _fade 와 무관하게 자기 수명 알파로 그린다.
func _draw_sparks(canvas: CanvasItem, detail: float, alpha_scale: float) -> void:
	for spark_variant in _sparks:
		if not (spark_variant is Dictionary):
			continue
		var spark: Dictionary = spark_variant
		var life_t: float = clampf(float(spark.get("age", 0.0)) / SPARK_LIFE, 0.0, 1.0)
		var fade_out: float = 1.0 - life_t
		var eased: float = _ease_out(life_t)
		var p: Vector2 = _dict_vec(spark, "pos")
		var dir: Vector2 = _dict_vec(spark, "dir")
		var in_dir: Vector2 = _dict_vec(spark, "in_dir")
		var seed_value: float = float(spark.get("seed", 0.0))
		var scaled_fade: float = fade_out * alpha_scale

		_draw_burst_afterglow(canvas, p, scaled_fade, eased, detail)
		_draw_burst_rings(canvas, p, life_t, scaled_fade, eased, detail)
		_draw_burst_discharge(canvas, p, seed_value, scaled_fade, eased, detail)
		_draw_burst_break_vee(canvas, p, in_dir, dir, scaled_fade, eased, detail)
		_draw_burst_embers(canvas, p, seed_value, scaled_fade, eased, detail)
		_draw_burst_core(canvas, p, life_t, detail, alpha_scale)


# 잔불: 터진 자리에 남는 넓고 옅은 열. 가장 아래 깔린다.
func _draw_burst_afterglow(canvas: CanvasItem, p: Vector2, fade_out: float, eased: float, detail: float) -> void:
	var glow_r: float = lerpf(10.0, 40.0, eased) * detail
	if glow_r <= 0.5:
		return
	canvas.draw_circle(p, glow_r, Color(CYAN.r, CYAN.g, CYAN.b, fade_out * fade_out * 0.16))


# 충격파: 빠른 1차 링 + 살짝 늦게 출발하는 2차 링으로 두께감을 만든다.
func _draw_burst_rings(
	canvas: CanvasItem,
	p: Vector2,
	life_t: float,
	fade_out: float,
	eased: float,
	detail: float
) -> void:
	var r1: float = lerpf(5.0, BURST_RING_MAX_R, eased) * detail
	if r1 > 0.5:
		canvas.draw_arc(
			p, r1, 0.0, TAU, 26,
			Color(HOT.r, HOT.g, HOT.b, fade_out * 0.75),
			lerpf(3.4, 0.7, eased) * detail, true
		)
	# 2차 링은 수명의 12% 뒤에 출발 — 아직 안 터졌으면 건너뛴다.
	var delayed: float = (life_t - 0.12) / 0.88
	if delayed <= 0.0:
		return
	var eased2: float = _ease_out(clampf(delayed, 0.0, 1.0))
	var r2: float = lerpf(3.0, BURST_RING_MAX_R * 0.62, eased2) * detail
	if r2 > 0.5:
		canvas.draw_arc(
			p, r2, 0.0, TAU, 22,
			Color(CYAN.r, CYAN.g, CYAN.b, (1.0 - eased2) * 0.55),
			lerpf(2.4, 0.6, eased2) * detail, true
		)


# 벽력 방전: 직선이 아니라 꺾인 갈래. 시드로 각 갈래의 길이/꺾임을 고정해
# 프레임마다 재추첨되며 지글거리지 않게 한다(연출은 확장, 형태는 불변).
func _draw_burst_discharge(
	canvas: CanvasItem,
	p: Vector2,
	seed_value: float,
	fade_out: float,
	eased: float,
	detail: float
) -> void:
	for i in range(BURST_RAY_COUNT):
		var h: float = _hash01(seed_value + float(i) * 12.9898)
		var angle: float = (TAU / float(BURST_RAY_COUNT)) * float(i) + h * 0.55
		var reach: float = lerpf(6.0, lerpf(30.0, 62.0, h), eased) * detail
		var col := Color(HOT.r, HOT.g, HOT.b, fade_out * 0.85)
		var prev: Vector2 = p
		for s in range(1, BURST_RAY_SEGMENTS + 1):
			var t: float = float(s) / float(BURST_RAY_SEGMENTS)
			var jitter: float = (_hash01(seed_value + float(i) * 3.3 + float(s) * 7.7) - 0.5) * 0.55
			var seg_angle: float = angle + jitter * t
			var next_point: Vector2 = p + Vector2(cos(seg_angle), sin(seg_angle)) * (reach * t)
			canvas.draw_line(prev, next_point, col, lerpf(2.6, 0.8, t) * detail, true)
			prev = next_point


# 꺾임 각 자체를 그리는 V자. "여기서 방향이 바뀌었다"를 한 프레임에 읽히게
# 하는 서사 레이어라 가장 밝게 남긴다.
func _draw_burst_break_vee(
	canvas: CanvasItem,
	p: Vector2,
	in_dir: Vector2,
	out_dir: Vector2,
	fade_out: float,
	eased: float,
	detail: float
) -> void:
	if in_dir.length_squared() <= 0.01 or out_dir.length_squared() <= 0.01:
		return
	var len_px: float = lerpf(8.0, BURST_V_LEN, eased) * detail
	var tail_col := Color(CYAN.r, CYAN.g, CYAN.b, fade_out * 0.65)
	var head_col := Color(HOT.r, HOT.g, HOT.b, fade_out * 0.95)
	# 들어온 쪽은 뒤로(진행 반대), 나가는 쪽은 앞으로.
	canvas.draw_line(p, p - in_dir * len_px, tail_col, 2.6 * detail, true)
	canvas.draw_line(p, p + out_dir * len_px * 1.15, head_col, 3.2 * detail, true)


# 불티: 바깥으로 튀며 감속하는 작은 점들.
func _draw_burst_embers(
	canvas: CanvasItem,
	p: Vector2,
	seed_value: float,
	fade_out: float,
	eased: float,
	detail: float
) -> void:
	for i in range(BURST_EMBER_COUNT):
		var h: float = _hash01(seed_value + 101.0 + float(i) * 5.71)
		var angle: float = h * TAU
		var dist: float = lerpf(4.0, lerpf(26.0, 70.0, h), eased) * detail
		var pos: Vector2 = p + Vector2(cos(angle), sin(angle)) * dist
		var radius: float = maxf(0.6, lerpf(2.6, 0.4, eased) * detail)
		canvas.draw_circle(pos, radius, Color(HOT.r, HOT.g, HOT.b, fade_out * 0.9))


# 코어 섬광: 수명 앞 22%만 사는 흰 폭심. 짧아야 "터졌다"로 읽힌다.
func _draw_burst_core(
	canvas: CanvasItem, p: Vector2, life_t: float, detail: float, alpha_scale: float
) -> void:
	if life_t >= BURST_CORE_RATIO:
		return
	var core_t: float = life_t / BURST_CORE_RATIO
	var core_fade: float = (1.0 - core_t) * alpha_scale
	canvas.draw_circle(p, lerpf(17.0, 3.0, core_t) * detail, Color(CYAN.r, CYAN.g, CYAN.b, core_fade * 0.55))
	canvas.draw_circle(p, lerpf(11.0, 1.5, core_t) * detail, Color(1.0, 1.0, 1.0, core_fade * 0.95))


# 결정적 해시(0..1). Math.random 류를 쓰면 프레임마다 형태가 바뀌어
# 폭발이 지글거린다 — 시드 고정이 필수다.
func _hash01(value: float) -> float:
	return fposmod(sin(value * 127.1) * 43758.5453, 1.0)


# 유성 머리 + 벽력 코로나. 옛 회전 틱 4개(기계적 과부하 모티프)는 이 스킬의
# 정체성이 아니라서 제거하고, 진행 방향으로 압축된 충격면과 각진 뇌전으로 바꾼다.
func _draw_ball_shell(
	canvas: CanvasItem,
	pos: Vector2,
	heading: Vector2,
	detail: float,
	alpha_scale: float
) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_pulse_clock * 2.3)
	var intensity: float = 1.0 + (BREAK_INTENSITY - 1.0) * _break_intensity
	var a: float = _fade * lerpf(0.32, 0.58, pulse) * intensity * alpha_scale
	if a <= 0.01:
		return
	var r: float = 20.0 * detail

	# 달아오른 머리: 안쪽 핵 + 바깥 발광.
	canvas.draw_circle(pos, r * 0.62, Color(CYAN.r, CYAN.g, CYAN.b, a * 0.30))
	canvas.draw_circle(pos, r * 0.34, Color(1.0, 1.0, 1.0, a * 0.55))

	# 진행 방향 앞쪽 압축면: 유성이 대기를 미는 충격파. 정면 호로만 그린다.
	var facing: float = heading.angle()
	canvas.draw_arc(
		pos, r * (1.05 + pulse * 0.10), facing - 0.85, facing + 0.85, 16,
		Color(HOT.r, HOT.g, HOT.b, a * 0.85), 2.6 * detail, true
	)
	canvas.draw_arc(
		pos, r * (1.34 + pulse * 0.12), facing - 0.62, facing + 0.62, 14,
		Color(CYAN.r, CYAN.g, CYAN.b, a * 0.45), 1.6 * detail, true
	)
	_draw_head_crackle(canvas, pos, r, a, detail)


# 벽력 크래클: 머리 주변에서 점멸하는 각진 방전. 폭발(시드 고정)과 달리 여기는
# 점멸이 정답이라 클럭을 N프레임 단위로 양자화해 재추첨한다 — 매 프레임 추첨은
# 노이즈, 완전 고정은 정지한 철사로 보인다.
func _draw_head_crackle(canvas: CanvasItem, pos: Vector2, r: float, a: float, detail: float) -> void:
	if detail < 0.45:
		return
	var flicker_seed: float = floor(_pulse_clock * 10.0 / CRACKLE_FLICKER_STEP) * 13.37
	var count: int = CRACKLE_COUNT if detail > 0.7 else 2
	for i in range(count):
		var h: float = _hash01(flicker_seed + float(i) * 4.19)
		var angle: float = h * TAU
		var reach: float = r * lerpf(1.1, 2.0, _hash01(flicker_seed + float(i) * 8.31))
		var prev: Vector2 = pos + Vector2(cos(angle), sin(angle)) * (r * 0.55)
		for s in range(1, CRACKLE_SEGMENTS + 1):
			var t: float = float(s) / float(CRACKLE_SEGMENTS)
			var jitter: float = (_hash01(flicker_seed + float(i) * 2.7 + float(s) * 5.3) - 0.5) * 0.9
			var seg_angle: float = angle + jitter * t
			var next_point: Vector2 = pos + Vector2(cos(seg_angle), sin(seg_angle)) * lerpf(r * 0.55, reach, t)
			canvas.draw_line(prev, next_point, Color(HOT.r, HOT.g, HOT.b, a * (1.0 - t * 0.55)), lerpf(2.0, 0.7, t) * detail, true)
			prev = next_point


# 무장 예고: 아직 안 쳤지만 "이 타구가 벽력유성"임을 알리는 수렴 연출.
# 바깥에서 안으로 조여드는 호 3개 + 맥동 링. 발동 전이라 꼬리는 없다.
func _draw_armed_tell(
	canvas: CanvasItem, pos: Vector2, detail: float, alpha_scale: float
) -> void:
	var a: float = _armed_fade * alpha_scale
	if a <= 0.01:
		return
	# 0..1 을 반복하는 수렴 위상.
	var converge: float = fposmod(_pulse_clock * 0.55, 1.0)
	var eased: float = 1.0 - pow(1.0 - converge, 2.0)
	var r: float = lerpf(40.0, 17.0, eased) * detail
	var arc_alpha: float = a * (1.0 - converge) * 0.9
	for i in range(3):
		var base_ang: float = _pulse_clock * 0.9 + float(i) * (TAU / 3.0)
		canvas.draw_arc(
			pos, r, base_ang, base_ang + 0.95, 10,
			Color(CYAN.r, CYAN.g, CYAN.b, arc_alpha), 2.4 * detail, true
		)
	var breathe: float = 0.5 + 0.5 * sin(_pulse_clock * 3.1)
	canvas.draw_arc(
		pos, 23.0 * detail, 0.0, TAU, 22,
		Color(HOT.r, HOT.g, HOT.b, a * lerpf(0.18, 0.42, breathe)), 1.6 * detail, true
	)


func _get_dict(source: Dictionary, key: String) -> Dictionary:
	var value: Variant = source.get(key, {})
	return value if value is Dictionary else {}


func _dict_vec(source: Dictionary, key: String) -> Vector2:
	var value: Variant = source.get(key, Vector2.ZERO)
	if value is Vector2:
		return value
	return Vector2.ZERO


func _ease_out(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)
