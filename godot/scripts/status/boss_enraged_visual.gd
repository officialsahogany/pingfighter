extends RefCounted

# 탑 분노 전투(enraged_boss_active)의 보스 분노 표시. 기획서 결정 1 '분노 표시(보스 오라)'.
# 원본 핑파이터 광폭화 보스 연출을 옮긴다(사용자 2026-10-04 "원본 광폭화 보스 연출이나 이펙트 참고"):
# 1) 보스 패들 중심에서 플레이어 쪽으로 흩날려 떨어지는 어두운 화염 입자(다크 레드·인디고·미드나잇 블루·퍼플,
#    최대 20개, 글로우 + 심, 매 프레임 0.95배로 줄어듦) - draw_aura 가 상태 오버레이 단계에서 그린다.
# 2) 보스 몸 자체의 검붉은·보랏빛 맥동 틴트 - body_modulate 를 보스 렌더러가 몸통 modulate 에 곱한다
#    (공용 ElectricStunVisual.body_modulate 와, 몸통 색조 계약이 없던 렌더러).
# 입자 위치는 시간과 슬롯 번호의 해시로만 정해 상태·할당·난수 소비가 없고, 보스 렌더러가 오버레이를
# 그리지 않는 프레임(숨김·혼 승천 스냅샷)에는 같이 사라진다. 텍스처는 전투 부팅이 굽는 불씨 연출 조각만
# 읽고, 아직 없으면 그리지 않는다(그리기 경로 로드 금지).
# 3) 원본 가산 틴트처럼 어두운 몸도 붉게 달아오르게 하는 몸통 덧칠 - draw_body_region 이 몸통 프레임을
#    바탕 modulate 로 그린 뒤, 분노면 같은 자리에 glow_modulate 덧칠 색으로 한 번 더 그린다
#    (사용자 2026-10-04 "보강혀라").
# 4) 탑 분노 전투 시작 변신(사용자 2026-10-07): 공 생성 인트로 동안과 변신이 터지기 전에는 평상 모습으로 그리고
#    (is_active), 떨림 동안 몸통 틴트·덧칠은 변신 모듈의 검보라 물듦을 쓰며, draw_aura 가 같은 자리에서 변신 연출도 그린다.

const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Transformation := preload("res://scripts/status/boss_enraged_transformation_visual.gd")

# 원본 sin(timer * 0.08) 맥동(60fps 기준 약 0.76Hz).
const PULSE_HZ := 0.764
# 원본 MAX_ENRAGED_PARTICLES. 슬롯마다 출현 간격을 두어 원본의 프레임당 30% 생성 밀도를 흉내 낸다.
const PARTICLE_SLOTS := 20
const SOURCE_FPS := 60.0
# 원본 팔레트(다크 레드·인디고·미드나잇 블루·퍼플). 어두운 배경에서도 읽히게 한 단계 밝힌 값.
const FLAME_COLORS := [
	Color(0.74, 0.04, 0.06),
	Color(0.44, 0.06, 0.70),
	Color(0.20, 0.20, 0.62),
	Color(0.68, 0.06, 0.68),
]
# 원본 몸통 틴트(빨강 +60~90, 초록 +0~10, 파랑 +40~60 가산)를 곱셈 modulate 로 옮긴 맥동 최고점.
# 중간·밝은 톤에서 원본과 같은 검붉은·보랏빛이 되고, 순백은 하얗게 남는다(어두운 톤은 원본보다 약하다).
const BODY_TINT_PEAK := Color(1.40, 1.02, 1.20, 1.0)
# 입자 생성 높이: 패들 중심(머리선)보다 조금 아래, 몸에서 흘러내리게.
const SPAWN_BELOW_PADDLE_CENTER := 14.0
# 몸통 덧칠(원본 가산 틴트의 붉은빛). 곱셈 틴트만으로는 검은 몸(거미각시·묵현 등)이 그대로라 같은 프레임을
# 한 번 더 겹쳐 그린다. 덧칠 색 = 바탕 modulate x GLOW_GAIN: 빨강만 크게 키워 거의 모든 픽셀에서 1로
# 포화시키고(어두울수록 많이 밝아지는 스크린 합성), 초록·파랑은 바탕과 같아 명암과 색이 그대로 남는다.
# 원본처럼 파랑까지 올리면 밝은 몸이 분홍으로 바래서 빨강만 올린다(보랏빛은 BODY_TINT_PEAK 의 파랑이 맡는다).
# 알파(맥동 0.72~1배) 0.29~0.40 은 원본 빨강 가산량(+60~90 = 0.24~0.35)보다 조금 강하다.
const GLOW_GAIN := Color(12.0, 1.0, 1.0, 1.0)
const GLOW_ALPHA_PEAK := 0.40

# 씰 훅: 마지막 draw_aura 가 실제로 그린 쿼드 수.
static var debug_last_quad_count := -1
# 씰 훅: draw_body_region 이 그린 덧칠 횟수와 마지막 덧칠의 바탕 modulate.
static var debug_glow_pass_count := 0
static var debug_last_glow_base := Color.WHITE


static func is_active(context: Dictionary) -> bool:
	return (
		bool(context.get("enraged_boss_active", false))
		and not bool(context.get("boss_soul_snapshot", false))
		and not bool(context.get("boss_soul_ascension_hidden", false))
		and not Transformation.is_look_held(context)
	)


# 보스 렌더러가 몸통 modulate 에 곱하는 검붉은·보랏빛 맥동 틴트. 분노가 아니거나 숨김·혼 승천 스냅샷이면 흰색(항등),
# 시작 변신이 터지기 전이면 변신 모듈의 떨림 물듦(떨림 밖은 흰색).
static func body_modulate(context: Dictionary, time_sec: float = -1.0) -> Color:
	if not is_active(context):
		return Transformation.charge_body_modulate(context)
	return Color.WHITE.lerp(BODY_TINT_PEAK, _pulse_strength(time_sec))


# 몸통 덧칠 색: 배율(GLOW_GAIN)과 맥동 알파. 분노가 아니거나 숨김·혼 승천 스냅샷이면 알파 0(덧칠 안 함),
# 시작 변신이 터지기 전이면 변신 모듈의 보랏빛 스며듦(떨림 밖은 알파 0).
static func glow_modulate(context: Dictionary, time_sec: float = -1.0) -> Color:
	if not is_active(context):
		var charge_glow := Transformation.charge_glow_modulate(context)
		return charge_glow if charge_glow.a > 0.0 else Color(GLOW_GAIN.r, GLOW_GAIN.g, GLOW_GAIN.b, 0.0)
	return Color(GLOW_GAIN.r, GLOW_GAIN.g, GLOW_GAIN.b, GLOW_ALPHA_PEAK * _pulse_strength(time_sec))


# 바탕 modulate(분노 틴트·투명도·감전 색 포함)에 덧칠 배율을 곱한 덧칠 그리기 색.
static func glow_pass_color(modulate: Color, glow: Color) -> Color:
	return Color(modulate.r * glow.r, modulate.g * glow.g, modulate.b * glow.b, modulate.a * glow.a)


# 보스 몸통 한 프레임: 바탕을 그리고, 분노면(glow.a > 0) 같은 자리에 덧칠을 한 번 더 그린다.
# glow = glow_modulate(context). 평시에는 바탕만 한 번 그려 그리기 비용이 그대로다.
static func draw_body_region(canvas: Object, glow: Color, texture: Texture2D, rect: Rect2, region: Rect2, modulate: Color = Color.WHITE) -> void:
	canvas.draw_texture_rect_region(texture, rect, region, modulate, false, true)
	if glow.a <= 0.0:
		return
	canvas.draw_texture_rect_region(texture, rect, region, glow_pass_color(modulate, glow), false, true)
	debug_glow_pass_count += 1
	debug_last_glow_base = modulate


# 원본 sin(timer * 0.08) 맥동을 0.72~1.0 세기로 바꾼다(몸통 틴트·덧칠 공용).
static func _pulse_strength(time_sec: float) -> float:
	var t: float = time_sec if time_sec >= 0.0 else float(Time.get_ticks_msec()) / 1000.0
	return 0.72 + 0.28 * (0.5 + 0.5 * sin(TAU * PULSE_HZ * t))


# 원본 광폭화 어두운 화염 입자. 반환값 = 그린 쿼드 수(입자 하나에 글로우 + 심). options.time_sec = 씰 전용 고정 시각.
static func draw_aura(
	canvas: Object,
	context: Dictionary,
	boss_pos: Vector2,
	boss_paddle_size: Vector2,
	boss_hitbox_height: float,
	shake_offset: Vector2,
	options: Dictionary = {}
) -> int:
	var drawn := 0
	if canvas != null and is_active(context):
		var dot: Texture2D = Pieces.get_texture(Pieces.PIECE_SPARK)
		var glow: Texture2D = Pieces.get_texture(Pieces.PIECE_HALO)
		if dot != null and glow != null:
			var t: float = float(options.get("time_sec", float(Time.get_ticks_msec()) / 1000.0))
			var origin := Vector2(boss_pos.x + boss_paddle_size.x * 0.5, boss_pos.y + boss_hitbox_height * 0.5 + SPAWN_BELOW_PADDLE_CENTER) + shake_offset
			for index in range(PARTICLE_SLOTS):
				drawn += _draw_flame_particle(canvas, dot, glow, origin, boss_paddle_size.x, t, float(index))
	debug_last_quad_count = drawn
	# 탑 분노 전투 시작 변신 연출(떨림 기운·어둠 폭발): 오라와 같은 자리·층에서 그린다. 변신 중이 아니면 그리지 않는다.
	Transformation.draw(canvas, context, boss_pos, boss_paddle_size, boss_hitbox_height, shake_offset)
	return drawn


# 원본 수치: 패들 폭 안에서 생성, vx -1~1 · vy 1~3 px/프레임(아래로), 반경 3~8, 수명 20~40프레임,
# 매 프레임 0.95배로 줄고 반경 1 미만이면 사라짐, 글로우 = 반경 1.8배·알파 0.25×남은 수명.
static func _draw_flame_particle(canvas: Object, dot: Texture2D, glow: Texture2D, origin: Vector2, paddle_width: float, t: float, i: float) -> int:
	var period: float = lerpf(0.55, 1.15, _hash(i, 1.0))
	var phase: float = t / period + _hash(i, 2.0)
	var cycle := floorf(phase)
	var local_sec: float = (phase - cycle) * period
	var life_sec: float = lerpf(20.0, 40.0, _hash(i, cycle + 3.0)) / SOURCE_FPS
	if local_sec >= life_sec:
		return 0
	var frames: float = local_sec * SOURCE_FPS
	var radius: float = lerpf(3.0, 8.0, _hash(i, cycle + 4.0)) * pow(0.95, frames)
	if radius < 1.0:
		return 0
	var spawn := origin + Vector2((_hash(i, cycle + 5.0) - 0.5) * paddle_width, 0.0)
	var velocity := Vector2(lerpf(-1.0, 1.0, _hash(i, cycle + 6.0)), lerpf(1.0, 3.0, _hash(i, cycle + 7.0)))
	var pos := spawn + velocity * frames
	var life_ratio: float = 1.0 - local_sec / life_sec
	var color: Color = FLAME_COLORS[int(_hash(i, cycle + 8.0) * float(FLAME_COLORS.size())) % FLAME_COLORS.size()]
	var drawn := 0
	var glow_color := Color(color.r, color.g, color.b, 0.25 * life_ratio * 1.6)
	if Pieces.draw_quad(canvas, glow, pos, Vector2.ONE * (radius * 1.8 * 2.0 * 1.6), 0.0, glow_color, glow_color):
		drawn += 1
	var core_color := Color(color.r, color.g, color.b, clampf(0.35 + 0.65 * life_ratio, 0.0, 1.0))
	if Pieces.draw_quad(canvas, dot, pos, Vector2.ONE * (radius * 2.0 * 1.3), 0.0, core_color, core_color):
		drawn += 1
	return drawn


static func _hash(a: float, b: float) -> float:
	var value: float = sin(a * 12.9898 + b * 78.233) * 43758.5453
	return value - floorf(value)
