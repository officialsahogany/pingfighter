extends RefCounted

# 탑 분노 전투 시작 변신 연출(사용자 2026-10-07 "공생성애니메이션 후 보스가 나타나고 처음부터 분노보스가 아니라
# 처음에는 일반보스였다가 몸을 부들부들거리다가 어둠의 기운이 팍 하고 터지면서 분노 보스가 되는거지").
# 시계와 서브 보류는 round_flow_state 가 갖는다: 공 생성 인트로가 분노 전투를 무장하고(보스는 평상 모습으로 나타난다),
# 인트로가 경기를 넘기는 순간 재시작 보류(발표자 ENRAGED_TRANSFORMATION_PRESENTER)로 서브를 막고 변신을 시작한다.
# 이 모듈은 그리기 컨텍스트의 무장 여부와 진행도(0~1, 변신 중이 아니면 -1)만 읽는다.
#   0 ~ TREMBLE_START         평상 모습으로 잠깐 선다(인트로 마무리 안개가 걷힌다).
#   TREMBLE_START ~ BURST_AT  몸을 부들부들 떨며(그리기 위치만, 판정 위치는 그대로) 검보라로 가라앉고, 둘레에 먹구름
#                             덩이가 조여 돌며 검은 기운이 사방에서 몸으로 빨려 든다. 끝에는 몸 한가운데 빛이 응축된다.
#   BURST_AT                  어둠이 터진다. 흰 섬광이 몸을 덮는 그 프레임부터 분노 모습(BossEnragedVisual)이다.
#   BURST_AT ~ 1              검붉은 테를 두른 먹구름 고리가 퍼지고, 끝만 붉은 검은 불꽃 줄기와 불티가 흩어지며 걷힌다.
# 입자는 진행도와 슬롯 번호의 해시로만 정해 상태·할당·난수 소비가 없다. 텍스처는 전투 부팅이 굽는 불씨 연출 조각만
# 읽고 아직 없으면 그리지 않는다(GRT-003, 그리기 경로 로드 금지). 4점 텍스처 쿼드만 쓰고(GRT-066) 닫힌 윤곽선은
# 긋지 않는다. 덩이는 꽉 찬 불티 조각(심)과 도넛형 빛무리 조각(자락)을 겹쳐 만든다(연기 조각은 가는 줄기라 선으로
# 읽혀 쓰지 않는다). 소리와 화면 흔들림은 효과 경로의 boss_enraged_transformation_cues.gd 가 같은 진행도로 낸다.

const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const RoundFlowState := preload("res://scripts/core/round_flow_state.gd")

# 진행도 구간(0~1). 전체 길이는 서브 보류를 거는 round_flow_state 가 정한다.
const DURATION: float = RoundFlowState.ENRAGED_TRANSFORMATION_DURATION
const TREMBLE_START := 0.17
const BURST_AT := 0.65

# 떨림(그리기 위치): 진폭이 처음 0.6px 에서 터지기 직전 5px 까지 가속하며 커진다. 가로 위주, 세로 0.4배.
const TREMBLE_MIN_PX := 0.6
const TREMBLE_MAX_PX := 5.0
# 떨림 동안 몸이 가라앉는 검보라(곱셈 틴트 최저점)와 몸통 덧칠 배율·최고 알파. 덧칠은 BossEnragedVisual 의 분노 덧칠
# 경로를 그대로 탄다: 파랑을 크게 키워 어두운 몸에도 보랏빛이 스며들고, 터지면 분노 덧칠(붉은빛)로 바뀐다.
const CHARGE_TINT := Color(0.50, 0.38, 0.60, 1.0)
const CHARGE_GLOW_GAIN := Color(2.2, 0.8, 6.0, 1.0)
const CHARGE_GLOW_ALPHA_PEAK := 0.30
# 몸 중심: 패들(머리선) 중심보다 아래.
const BODY_CENTER_BELOW_PADDLE := 32.0

const MASS_SLOTS := 10
const MOTE_SLOTS := 22
const MOTE_TRAIL := 2
const CRACKLE_SLOTS := 10
const RING_MASSES := 20
const FLAME_RAYS := 16
const EMBER_SLOTS := 24

const DARK_POOL := Color(0.07, 0.01, 0.11)
const DARK_MASS := Color(0.09, 0.02, 0.14)
const MOTE_CORE := Color(0.12, 0.02, 0.18)
const VIOLET_GLOW := Color(0.62, 0.18, 0.95)
const CRACKLE_COLORS := [Color(1.0, 0.25, 0.30), Color(0.80, 0.40, 1.0)]
const SQUEEZE_CORE := Color(0.95, 0.82, 1.0)
const SQUEEZE_GLOW := Color(0.70, 0.22, 1.0)
const HAZE_COLOR := Color(0.10, 0.02, 0.16)
const RING_RIM := Color(0.85, 0.10, 0.22)
const FLAME_TIP := Color(0.95, 0.16, 0.22)
const FLAME_BASE := Color(0.16, 0.03, 0.24)
const FLAME_SHADOW := Color(0.08, 0.015, 0.12)
const EMBER_COLORS := [
	Color(1.0, 0.22, 0.20),
	Color(0.78, 0.38, 1.0),
	Color(1.0, 0.45, 0.20),
]
const FLASH_CORE := Color(1.0, 0.94, 1.0)
const FLASH_RING := Color(0.70, 0.25, 1.0)

# 씰 훅: 마지막 draw 가 그린 쿼드 수와 구간("" = 안 그림, "calm", "charge", "burst").
static var debug_last_quad_count := -1
static var debug_last_phase := ""


static func get_progress(context: Dictionary) -> float:
	return float(context.get("boss_enraged_transformation_progress", -1.0))


# 보스를 아직 평상 모습으로 그려야 하는가: 분노 전투의 공 생성 인트로 동안(무장)과 어둠이 터지기 전.
static func is_look_held(context: Dictionary) -> bool:
	if not bool(context.get("enraged_boss_active", false)):
		return false
	if bool(context.get("boss_enraged_transformation_armed", false)):
		return true
	var progress := get_progress(context)
	return progress >= 0.0 and progress < BURST_AT


# 떨림 구간 진행 0~1(구간 밖 0).
static func tremble_strength(progress: float) -> float:
	if progress < TREMBLE_START or progress >= BURST_AT:
		return 0.0
	return clampf((progress - TREMBLE_START) / (BURST_AT - TREMBLE_START), 0.0, 1.0)


# 떨림 구간의 보스 그리기 위치 오프셋. 진행도로만 정해 같은 진행도면 같은 오프셋이다.
static func tremble_offset(progress: float) -> Vector2:
	var strength := tremble_strength(progress)
	if strength <= 0.0:
		return Vector2.ZERO
	var t := progress * DURATION
	var amplitude := lerpf(TREMBLE_MIN_PX, TREMBLE_MAX_PX, strength * strength)
	return Vector2(
		(sin(TAU * 23.0 * t) + 0.45 * sin(TAU * 37.0 * t + 1.3)) / 1.45 * amplitude,
		cos(TAU * 29.0 * t + 0.7) * amplitude * 0.4
	)


# 떨림 동안 몸통 곱셈 틴트(점점 검보라로 가라앉는다). 그 밖은 흰색(항등).
static func charge_body_modulate(context: Dictionary) -> Color:
	var charge := _charge(context)
	if charge <= 0.0:
		return Color.WHITE
	return Color.WHITE.lerp(CHARGE_TINT, charge)


# 떨림 동안 몸통 덧칠(보랏빛 스며듦). 맥동이 2Hz 에서 터지기 직전 9Hz 까지 빨라진다. 그 밖은 알파 0.
static func charge_glow_modulate(context: Dictionary) -> Color:
	var charge := _charge(context)
	if charge <= 0.0:
		return Color(CHARGE_GLOW_GAIN.r, CHARGE_GLOW_GAIN.g, CHARGE_GLOW_GAIN.b, 0.0)
	var pulse := 0.72 + 0.28 * sin(_chirp_phase(get_progress(context), 2.0, 9.0))
	return Color(CHARGE_GLOW_GAIN.r, CHARGE_GLOW_GAIN.g, CHARGE_GLOW_GAIN.b, CHARGE_GLOW_ALPHA_PEAK * charge * pulse)


# 변신 연출 한 장. BossEnragedVisual.draw_aura 가 오라와 같은 자리·층(보스 몸 위, 상태 표식 아래)에서 부른다.
# 반환값 = 그린 쿼드 수.
static func draw(
	canvas: Object,
	context: Dictionary,
	boss_pos: Vector2,
	boss_paddle_size: Vector2,
	boss_hitbox_height: float,
	shake_offset: Vector2
) -> int:
	var drawn := 0
	var phase := ""
	var progress := get_progress(context)
	if canvas != null and progress >= 0.0 and _is_visible_battle(context):
		var halo: Texture2D = Pieces.get_texture(Pieces.PIECE_HALO)
		var spark: Texture2D = Pieces.get_texture(Pieces.PIECE_SPARK)
		var flame: Texture2D = Pieces.get_texture(Pieces.PIECE_FLAME)
		if halo != null and spark != null and flame != null:
			var center := Vector2(
				boss_pos.x + boss_paddle_size.x * 0.5,
				boss_pos.y + boss_hitbox_height * 0.5 + BODY_CENTER_BELOW_PADDLE
			) + shake_offset
			if progress < TREMBLE_START:
				phase = "calm"
			elif progress < BURST_AT:
				phase = "charge"
				drawn += _draw_charge(canvas, halo, spark, center, progress)
			else:
				phase = "burst"
				drawn += _draw_burst(canvas, halo, spark, flame, center, progress)
	debug_last_quad_count = drawn
	debug_last_phase = phase
	return drawn


static func _draw_charge(canvas: Object, halo: Texture2D, spark: Texture2D, center: Vector2, progress: float) -> int:
	var strength := tremble_strength(progress)
	var t := progress * DURATION
	var since := (progress - TREMBLE_START) * DURATION
	var fade_in := clampf(strength * 3.0, 0.0, 1.0)
	var drawn := 0
	# 1) 몸을 감싸는 어둠 웅덩이: 진해지며 점점 빨리 맥동한다.
	var pool_alpha := 0.32 * fade_in * (0.82 + 0.18 * sin(_chirp_phase(progress, 1.5, 5.0)))
	drawn += _quad(canvas, halo, center, Vector2.ONE * lerpf(230.0, 300.0, strength), 0.0, _alpha(DARK_POOL, pool_alpha), _alpha(DARK_POOL, pool_alpha))
	# 2) 둘레를 휘도는 먹구름 덩이: 보랏빛 테 + 자락(빛무리) + 심(불티) 세 겹이라 덩이끼리 이어지고 그을음이 아니라
	#    어둠 기운으로 읽힌다. 점점 조이며 빨리 돈다.
	var ring_radius := lerpf(112.0, 62.0, strength)
	var spin := since * 1.6 + since * since * 1.9
	var mass_alpha := 0.55 * fade_in
	var rim := _alpha(VIOLET_GLOW, 0.18 * fade_in)
	var skirt := _alpha(DARK_MASS, mass_alpha * 0.8)
	var core := _alpha(DARK_MASS, mass_alpha)
	for index in range(MASS_SLOTS):
		var i := float(index)
		var angle := TAU * i / float(MASS_SLOTS) + spin + sin(t * 2.3 + i) * 0.18
		var radius := ring_radius * (0.86 + 0.28 * _hash(i, 11.0))
		var pos := center + Vector2(cos(angle), sin(angle) * 0.80) * radius
		var swell := lerpf(0.85, 1.2, strength) * (0.9 + 0.2 * sin(t * 5.0 + i * 1.7))
		drawn += _quad(canvas, halo, pos, Vector2.ONE * 112.0 * swell, 0.0, rim, rim)
		drawn += _quad(canvas, halo, pos, Vector2.ONE * 92.0 * swell, 0.0, skirt, skirt)
		drawn += _quad(canvas, spark, pos, Vector2.ONE * 50.0 * swell, 0.0, core, core)
	# 3) 사방에서 빨려 드는 검은 기운(보랏빛 빛 + 검은 심 + 꼬리 두 점). 떨림이 셀수록 수가 는다.
	var live := int(ceil(float(MOTE_SLOTS) * lerpf(0.35, 1.0, strength)))
	for index in range(live):
		drawn += _draw_mote(canvas, halo, spark, center, t, float(index), strength)
	# 4) 떨림 후반: 몸 위로 튀는 검붉은·보랏빛 불똥.
	if strength > 0.55:
		var crackle := (strength - 0.55) / 0.45
		var count := int(ceil(float(CRACKLE_SLOTS) * crackle))
		for index in range(count):
			drawn += _draw_crackle(canvas, halo, spark, center, t, float(index), crackle)
	# 5) 터지기 직전: 몸 한가운데 빛이 응축된다(보랏빛 자락 + 흰 심).
	var squeeze := clampf((strength - 0.80) / 0.20, 0.0, 1.0)
	if squeeze > 0.0:
		var grow := squeeze * squeeze
		var squeeze_glow := _alpha(SQUEEZE_GLOW, 0.60 * squeeze)
		var squeeze_core := _alpha(SQUEEZE_CORE, 0.85 * squeeze)
		drawn += _quad(canvas, halo, center, Vector2.ONE * lerpf(60.0, 200.0, grow), 0.0, squeeze_glow, squeeze_glow)
		drawn += _quad(canvas, spark, center, Vector2.ONE * lerpf(20.0, 70.0, grow), 0.0, squeeze_core, squeeze_core)
	return drawn


static func _draw_mote(canvas: Object, halo: Texture2D, spark: Texture2D, center: Vector2, t: float, i: float, strength: float) -> int:
	var period := lerpf(0.42, 0.66, _hash(i, 1.0))
	var phase := t / period + _hash(i, 2.0)
	var cycle := floorf(phase)
	var u := phase - cycle
	var start_radius := lerpf(150.0, 220.0, _hash(i, cycle + 3.0))
	var start_angle := TAU * _hash(i, cycle + 4.0)
	var intensity := lerpf(0.6, 1.0, strength) * clampf(u / 0.2, 0.0, 1.0)
	var drawn := 0
	for trail in range(MOTE_TRAIL, -1, -1):
		var trail_u := u - 0.06 * float(trail)
		if trail_u < 0.0:
			continue
		var pos := _mote_pos(center, start_radius, start_angle, trail_u)
		var size := lerpf(22.0, 9.0, trail_u) * (1.0 - 0.25 * float(trail))
		var trail_alpha := intensity * (1.0 - 0.3 * float(trail))
		if trail == 0:
			# 빛은 꽉 찬 불티 조각(가운데가 빈 빛무리만 쓰면 어두운 바닥에서 거품 고리로 보인다) 위에 옅은 빛무리 자락,
			# 검은 심은 그보다 작게.
			var skirt := _alpha(VIOLET_GLOW, 0.22 * trail_alpha)
			var glow := _alpha(VIOLET_GLOW, 0.50 * trail_alpha)
			drawn += _quad(canvas, halo, pos, Vector2.ONE * size * 4.2, 0.0, skirt, skirt)
			drawn += _quad(canvas, spark, pos, Vector2.ONE * size * 2.8, 0.0, glow, glow)
		var core := _alpha(MOTE_CORE, 0.92 * trail_alpha)
		drawn += _quad(canvas, spark, pos, Vector2.ONE * size * (0.7 if trail == 0 else 1.0), 0.0, core, core)
	return drawn


# 빨려 들수록 빨라지고(반경 1 - u²) 조금 휘감아 든다.
static func _mote_pos(center: Vector2, start_radius: float, start_angle: float, u: float) -> Vector2:
	var radius := maxf(6.0, start_radius * (1.0 - u * u))
	var angle := start_angle + 1.1 * u
	return center + Vector2(cos(angle), sin(angle) * 0.85) * radius


static func _draw_crackle(canvas: Object, halo: Texture2D, spark: Texture2D, center: Vector2, t: float, i: float, crackle: float) -> int:
	var period := lerpf(0.09, 0.15, _hash(i, 51.0))
	var phase := t / period + _hash(i, 52.0)
	var cycle := floorf(phase)
	var u := phase - cycle
	if u > 0.55:
		return 0
	var angle := TAU * _hash(i, cycle + 53.0)
	var reach := lerpf(14.0, 48.0, _hash(i, cycle + 54.0))
	var pos := center + Vector2(cos(angle) * reach, sin(angle) * reach * 1.15 - 8.0)
	var life := 1.0 - u / 0.55
	var color: Color = CRACKLE_COLORS[int(_hash(i, cycle + 55.0) * float(CRACKLE_COLORS.size())) % CRACKLE_COLORS.size()]
	var size := lerpf(7.0, 14.0, _hash(i, cycle + 56.0)) * (0.6 + 0.4 * life)
	var glow := _alpha(color, 0.42 * life * crackle)
	var core := _alpha(color.lightened(0.35), 0.95 * life)
	var drawn := _quad(canvas, halo, pos, Vector2.ONE * size * 3.0, 0.0, glow, glow)
	drawn += _quad(canvas, spark, pos, Vector2.ONE * size, 0.0, core, core)
	return drawn


static func _draw_burst(canvas: Object, halo: Texture2D, spark: Texture2D, flame: Texture2D, center: Vector2, progress: float) -> int:
	var since := (progress - BURST_AT) * DURATION
	var drawn := 0
	# 1) 어둠 안개(가장 뒤): 크게 퍼지며 옅어진다.
	var haze_e := clampf(since / 0.95, 0.0, 1.0)
	var haze := _alpha(HAZE_COLOR, 0.50 * (1.0 - haze_e))
	drawn += _quad(canvas, halo, center, Vector2.ONE * lerpf(320.0, 640.0, _ease_out(haze_e)), 0.0, haze, haze)
	# 2) 먹구름 충격 고리: 덩이가 바깥으로 밀려나며 부풀고 옅어진다. 덩이 뒤에 검붉은 테 빛.
	var ring_e := clampf(since / 0.8, 0.0, 1.0)
	var ring_radius := 30.0 + 290.0 * (1.0 - pow(1.0 - ring_e, 3.0))
	var ring_alpha := 0.78 * pow(1.0 - ring_e, 1.6)
	var rim := _alpha(RING_RIM, 0.30 * pow(1.0 - ring_e, 2.2))
	var skirt := _alpha(DARK_MASS, ring_alpha * 0.8)
	var core := _alpha(DARK_MASS, ring_alpha)
	for index in range(RING_MASSES):
		var i := float(index)
		var angle := TAU * (i + (_hash(i, 21.0) - 0.5) * 0.5) / float(RING_MASSES)
		var pos := center + Vector2(cos(angle), sin(angle) * 0.82) * ring_radius * (0.9 + 0.2 * _hash(i, 22.0))
		var swell := lerpf(1.0, 1.9, ring_e) * (0.85 + 0.3 * _hash(i, 23.0))
		drawn += _quad(canvas, halo, pos, Vector2.ONE * 150.0 * swell, 0.0, rim, rim)
		drawn += _quad(canvas, halo, pos, Vector2.ONE * 130.0 * swell, 0.0, skirt, skirt)
		drawn += _quad(canvas, spark, pos, Vector2.ONE * 70.0 * swell, 0.0, core, core)
	# 3) 검은 불꽃 줄기: 그림자 겹 위에 끝만 검붉은 불꽃이 바깥으로 뻗어 나가며 짧아진다(밑동에 붉은 빛무리).
	for index in range(FLAME_RAYS):
		drawn += _draw_flame_ray(canvas, halo, flame, center, since, float(index))
	# 4) 불티: 빠르게 튀어 나가 느려지며 조금 떨어진다.
	for index in range(EMBER_SLOTS):
		drawn += _draw_ember(canvas, halo, spark, center, since, float(index))
	# 5) 섬광(맨 위, 짧게): 터지는 프레임에 흰 심이 몸을 덮고(이 프레임부터 분노 모습) 보랏빛 빛무리가 번져 걷힌다.
	var flash_e := clampf(since / 0.30, 0.0, 1.0)
	if flash_e < 1.0:
		var ring := _alpha(FLASH_RING, 0.85 * pow(1.0 - flash_e, 1.6))
		drawn += _quad(canvas, halo, center, Vector2.ONE * lerpf(300.0, 540.0, _ease_out(flash_e)), 0.0, ring, ring)
		var core_e := clampf(since / 0.14, 0.0, 1.0)
		if core_e < 1.0:
			var flash := _alpha(FLASH_CORE, pow(1.0 - core_e, 1.2))
			drawn += _quad(canvas, spark, center, Vector2.ONE * lerpf(230.0, 150.0, core_e), 0.0, flash, flash)
	return drawn


static func _draw_flame_ray(canvas: Object, halo: Texture2D, flame: Texture2D, center: Vector2, since: float, i: float) -> int:
	var life := lerpf(0.45, 0.70, _hash(i, 32.0))
	var e := clampf(since / life, 0.0, 1.0)
	if e >= 1.0:
		return 0
	var angle := TAU * (i + 0.5 * _hash(i, 31.0)) / float(FLAME_RAYS)
	var direction := Vector2(cos(angle), sin(angle) * 0.86).normalized()
	var reach := lerpf(150.0, 240.0, _hash(i, 33.0))
	var distance := lerpf(18.0, reach, 1.0 - pow(1.0 - e, 2.4))
	var length := lerpf(88.0, 38.0, e)
	var width := lerpf(42.0, 16.0, e)
	var alpha := pow(1.0 - e, 1.4)
	var base := center + direction * distance
	var rotation := atan2(direction.x, -direction.y)
	var uv := Pieces.flame_frame_uv(int(_hash(i, 34.0) * 3.0 + since * 18.0))
	var glow := _alpha(FLAME_TIP, 0.25 * alpha)
	var drawn := _quad(canvas, halo, base, Vector2.ONE * width * 2.2, 0.0, glow, glow)
	# 불꽃 조각은 셀 높이의 FLAME_BODY_HEIGHT_RATIO 만 몸통이고 밑동이 FLAME_BASE_V 에 앉는다: 밑동이 base 에 오게 놓는다.
	var shadow_height := length * 1.25 / Pieces.FLAME_BODY_HEIGHT_RATIO
	var shadow_center := base + direction * shadow_height * (0.5 - Pieces.FLAME_BASE_V)
	if Pieces.draw_quad(canvas, flame, shadow_center, Vector2(width * 1.5, shadow_height), rotation, _alpha(FLAME_SHADOW, alpha * 0.85), _alpha(FLAME_SHADOW, alpha * 0.7), uv):
		drawn += 1
	var quad_height := length / Pieces.FLAME_BODY_HEIGHT_RATIO
	var quad_center := base + direction * quad_height * (0.5 - Pieces.FLAME_BASE_V)
	if Pieces.draw_quad(canvas, flame, quad_center, Vector2(width, quad_height), rotation, _alpha(FLAME_TIP, alpha), _alpha(FLAME_BASE, alpha * 0.9), uv):
		drawn += 1
	return drawn


static func _draw_ember(canvas: Object, halo: Texture2D, spark: Texture2D, center: Vector2, since: float, i: float) -> int:
	var life := lerpf(0.55, 0.95, _hash(i, 43.0))
	var e := clampf(since / life, 0.0, 1.0)
	if e >= 1.0:
		return 0
	var angle := TAU * _hash(i, 41.0)
	var speed := lerpf(380.0, 640.0, _hash(i, 42.0))
	var travel := speed * (1.0 - exp(-3.2 * since)) / 3.2
	var pos := center + Vector2(cos(angle), sin(angle) * 0.9) * travel + Vector2(0.0, 140.0 * since * since)
	var color: Color = EMBER_COLORS[int(_hash(i, 44.0) * float(EMBER_COLORS.size())) % EMBER_COLORS.size()]
	var size := lerpf(11.0, 3.0, e)
	var fade := 1.0 - e
	var glow := _alpha(color, 0.40 * fade)
	var core := _alpha(color.lightened(0.3), 0.95 * fade)
	var drawn := _quad(canvas, halo, pos, Vector2.ONE * size * 2.6, 0.0, glow, glow)
	drawn += _quad(canvas, spark, pos, Vector2.ONE * size, 0.0, core, core)
	return drawn


# 떨림 구간에서 주파수가 from_hz 에서 to_hz 까지 고르게 오르는 맥동의 위상(라디안).
static func _chirp_phase(progress: float, from_hz: float, to_hz: float) -> float:
	var since := maxf(0.0, (progress - TREMBLE_START) * DURATION)
	var span := (BURST_AT - TREMBLE_START) * DURATION
	return TAU * (from_hz * since + 0.5 * (to_hz - from_hz) * since * since / span)


static func _charge(context: Dictionary) -> float:
	if not _is_visible_battle(context):
		return 0.0
	var strength := tremble_strength(get_progress(context))
	return strength * strength * (3.0 - 2.0 * strength)


static func _is_visible_battle(context: Dictionary) -> bool:
	return (
		bool(context.get("enraged_boss_active", false))
		and not bool(context.get("boss_soul_snapshot", false))
		and not bool(context.get("boss_soul_ascension_hidden", false))
	)


static func _quad(canvas: Object, texture: Texture2D, center: Vector2, quad_size: Vector2, rotation: float, top: Color, bottom: Color) -> int:
	return 1 if Pieces.draw_quad(canvas, texture, center, quad_size, rotation, top, bottom) else 0


static func _alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))


static func _ease_out(x: float) -> float:
	return 1.0 - (1.0 - x) * (1.0 - x)


static func _hash(a: float, b: float) -> float:
	var value: float = sin(a * 12.9898 + b * 78.233) * 43758.5453
	return value - floorf(value)
