extends RefCounted

# 세린 선풍각(shadow_step) 활주 반경 락온 표식 — 절차 FX 드로어.
#
# 표시 전용이다. 유도 판정·타격·연계는 전부 런타임(Codex) 소유이고 여기서는
# viper_skill_runtime 이 노출한 프레젠테이션 필드를 get() 으로 읽기만 한다.
# 필드가 아직 없는 트리에서는 아무것도 그리지 않는다(조용한 no-op 이 아니라
# 명시적 0 — 씰이 draw 0 을 단언한다).
#
# 읽는 필드
#   shadow_lockon_active   bool     활주 중 또는 활주 직후 유예 창
#   shadow_lockon_radius   float    현재 활주 실이동 거리(표시 반지름)
#   shadow_lockon_in_range bool     공이 반경 안 + 세로 도달 범위 안
#   shadow_lockon_ball_pos Vector2  공 중심(게임 좌표)
#   shadow_lockon_target_x float    클램프된 유도 목적지 **패들 좌상단** x
#                                   (실루엣 중심 = target_x + 패들 폭/2 —
#                                    docs/serin_whirlwind_kick_homing_contract.md)
#
# 예산: 활성 중 프레임당 draw ≤ 4(원환 쿼드·글로우 쿼드·공 마커·유도 예고 실루엣).
# 비활성 0. 반지름이 변해도 재베이크 0 — 쿼드 스케일만 바뀐다(영수증은
# LockonTextureCache.get_bake_count()).
#
# GRT-066: 4점 텍스처 쿼드는 draw_colored_polygon 이 아니라 draw_primitive 로 낸다.
# GRT-063: 베이크 소유자는 viper_skill_runtime.prewarm_assets_step() 이다.
# GRT-062: 득점·서브 대기·라운드 재시작·리셋·취소에서 clear() 로 즉시 0 이 된다.

const LockonTextureCache := preload("res://scripts/characters/viper_shadow_step_lockon_texture_cache.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

# 선풍각 색. 자주(대기) → 금박(락온).
const VIOLET := Color(100.0 / 255.0, 0.0, 180.0 / 255.0)
const GOLD := Color(1.0, 0.84, 0.52)
# 글로우는 밝은 쪽으로 끌어올린다 — 어두운 플레이필드 위에서 더할 빛이 없으면
# 발광이 읽히지 않는다(GRT-047).
const VIOLET_GLOW := Color(0.70, 0.34, 1.0)
const GOLD_GLOW := Color(1.0, 0.93, 0.72)
const JADE := Color(0.52, 1.0, 0.80)

const APPEAR_MSEC := 80.0
const FADE_MSEC := 120.0
const MARK_PULSE_MSEC := 340.0

const RING_ALPHA := 0.88
const RING_GLOW_ALPHA := 0.34
const INNER_MARK_ALPHA := 0.92
const PREDICT_SILHOUETTE_ALPHA := 0.25

const MIN_RADIUS_PX := 16.0
const RING_SPIN_RAD_PER_MSEC := 0.00016
const RING_BREATH_AMPLITUDE := 0.022
const RING_BREATH_RAD_PER_MSEC := 0.0034
const MARK_BASE_PX := 72.0
const MARK_PULSE_SCALE := 0.95

static var _last_active := false
static var _last_in_range := false
static var _active_since_msec := -1
static var _fade_from_msec := -1
static var _in_range_since_msec := -1
static var _fade_was_in_range := false
static var _fade_radius := 0.0
static var _last_draw_count := 0

static var _quad_points := PackedVector2Array([
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
])
static var _quad_colors := PackedColorArray([
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
])
static var QUAD_UVS := PackedVector2Array([
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
])


# 득점·서브 대기·라운드 재시작·리셋·취소에서 표식을 즉시 0 으로 만든다.
# 페이드가 남아 다음 랠리로 새는 것을 막는다(GRT-062).
static func clear() -> void:
	_last_active = false
	_last_in_range = false
	_active_since_msec = -1
	_fade_from_msec = -1
	_in_range_since_msec = -1
	_fade_was_in_range = false
	_fade_radius = 0.0
	_last_draw_count = 0


static func get_last_draw_count() -> int:
	return _last_draw_count


# 반환값 = 이 프레임에 실제로 낸 draw 수(예산 씰의 영수증).
static func draw(
	runtime: Object,
	canvas: Object,
	shake_offset: Vector2,
	node_fx_layout: Dictionary,
	constants: Dictionary,
	effect_lod_scale: float,
	now_msec: int = -1
) -> int:
	_last_draw_count = 0
	if canvas == null or runtime == null:
		clear()
		return 0
	# 런타임 필드가 아직 없는 트리(Codex 착지 전)에서는 아무것도 그리지 않는다.
	var active_value: Variant = runtime.get(&"shadow_lockon_active")
	if active_value == null:
		clear()
		return 0
	var radius: float = _get_float(runtime, &"shadow_lockon_radius", 0.0)
	if not (node_fx_layout.get("player_center", null) is Vector2):
		clear()
		return 0
	var player_center: Vector2 = _get_layout_vector2(node_fx_layout, "player_center", Vector2.ZERO)

	var now: int = now_msec if now_msec >= 0 else Time.get_ticks_msec()
	# 발동 프레임에 런타임이 5필드를 통째로 0 으로 내린다(clear_lockon). 그래서
	# "활성 + 반지름 > 0" 을 하나의 표시 조건으로 묶고, 그게 꺼지는 순간이 페이드
	# 시작이다. 라운드 경계의 즉시 0 은 페이드가 아니라 clear() 훅이 담당한다 —
	# 여기서 반지름 0 을 하드 클리어로 처리하면 발동 페이드가 통째로 사라진다.
	var active: bool = bool(active_value) and radius > 0.0
	if active:
		_fade_radius = radius
	var envelope: float = _advance_envelope(active, now)
	if envelope <= 0.0:
		return 0
	# 페이드 중에는 마지막으로 보여 준 반지름을 그대로 유지한다.
	radius = radius if active else _fade_radius
	if radius <= 0.0:
		clear()
		return 0

	var in_range: bool = active and _get_bool(runtime, &"shadow_lockon_in_range", false)
	_advance_in_range(in_range, now)

	# 정적 HUD LOD / 고주사 LOD: 글로우·펄스를 생략하고 원환·마커 본체는 유지한다
	# (UI-004 축소 변형). effect_lod_scale 은 공중/fps 캡 LOD, 고주사는 별도 질의다.
	var reduced_lod: bool = effect_lod_scale < 1.0 or BattleRenderQuality.is_high_refresh_lod_active()

	# 페이드 중에는 발동 직전의 색을 유지한다 — 금박이 자주로 되돌아갔다 사라지면
	# 락온이 풀린 것처럼 읽힌다.
	var show_gold: bool = in_range if active else _fade_was_in_range
	var hue: Color = GOLD if show_gold else VIOLET
	var glow_hue: Color = GOLD_GLOW if show_gold else VIOLET_GLOW
	var center: Vector2 = player_center + shake_offset
	var draw_radius: float = max(MIN_RADIUS_PX, radius)
	# 등장 스케일 인. 페이드 중에는 크기를 유지한 채 알파만 죽인다.
	var scale_in: float = 0.82 + 0.18 * (envelope if active else 1.0)
	var breath: float = 0.0
	if not reduced_lod:
		breath = RING_BREATH_AMPLITUDE * sin(float(now) * RING_BREATH_RAD_PER_MSEC)
	var ring_span: float = draw_radius * 2.0 / LockonTextureCache.RING_RADIUS_RATIO
	var ring_size: Vector2 = Vector2.ONE * ring_span * (scale_in + breath)
	var spin: float = float(now) * RING_SPIN_RAD_PER_MSEC

	var count := 0
	# 1) 바깥 소프트 글로우(축소 LOD 에서 생략).
	if not reduced_lod:
		var glow_span: float = draw_radius * 2.0 / LockonTextureCache.RING_GLOW_RADIUS_RATIO
		if _draw_piece(
			canvas,
			LockonTextureCache.get_texture(LockonTextureCache.PIECE_RING_GLOW),
			center,
			Vector2.ONE * glow_span * (scale_in + breath),
			-spin * 0.45,
			Color(glow_hue.r, glow_hue.g, glow_hue.b, RING_GLOW_ALPHA * envelope)
		):
			count += 1
	# 2) 먹 붓 원환 본체(안쪽 옅은 채움 포함).
	if _draw_piece(
		canvas,
		LockonTextureCache.get_texture(LockonTextureCache.PIECE_RING),
		center,
		ring_size,
		spin,
		Color(hue.r, hue.g, hue.b, RING_ALPHA * envelope)
	):
		count += 1

	if in_range:
		# 3) 공 위 옥빛 인장. 진입 프레임에 한 번 펄스한다(축소 LOD 는 본체만).
		var ball_pos: Vector2 = _get_vector2(runtime, &"shadow_lockon_ball_pos", center)
		var pulse: float = _get_mark_pulse(now, reduced_lod)
		var mark_span: float = MARK_BASE_PX * (1.0 + MARK_PULSE_SCALE * pulse)
		if _draw_piece(
			canvas,
			LockonTextureCache.get_texture(LockonTextureCache.PIECE_MARK),
			ball_pos + shake_offset,
			Vector2.ONE * mark_span,
			spin * 2.2,
			Color(JADE.r, JADE.g, JADE.b, INNER_MARK_ALPHA * envelope)
		):
			count += 1
		# 4) 유도 예고 실루엣: 순간이동 목적지 레인에 현행 홀로그램을 옅게 미리 세운다.
		if _draw_predicted_silhouette(
			runtime,
			canvas,
			shake_offset,
			player_center,
			_get_layout_vector2(node_fx_layout, "player_paddle_size", Vector2(155.0, 50.0)),
			ball_pos,
			constants,
			envelope
		):
			count += 1

	_last_draw_count = count
	return count


static func _advance_envelope(active: bool, now: int) -> float:
	if active:
		if not _last_active:
			_active_since_msec = now
			_fade_from_msec = -1
		_last_active = true
		if _active_since_msec < 0:
			_active_since_msec = now
		return _ease(clampf(float(now - _active_since_msec) / APPEAR_MSEC, 0.0, 1.0))
	if _last_active:
		_fade_from_msec = now
		_fade_was_in_range = _last_in_range
		_last_active = false
	if _fade_from_msec < 0:
		return 0.0
	var fade: float = clampf(float(now - _fade_from_msec) / FADE_MSEC, 0.0, 1.0)
	if fade >= 1.0:
		clear()
		return 0.0
	return 1.0 - fade


static func _advance_in_range(in_range: bool, now: int) -> void:
	if in_range and not _last_in_range:
		_in_range_since_msec = now
	elif not in_range:
		_in_range_since_msec = -1
	_last_in_range = in_range


static func _get_mark_pulse(now: int, reduced_lod: bool) -> float:
	if reduced_lod or _in_range_since_msec < 0:
		return 0.0
	var t: float = clampf(float(now - _in_range_since_msec) / MARK_PULSE_MSEC, 0.0, 1.0)
	# 한 번만 부풀었다 가라앉는다(반복 펄스 아님).
	return sin(t * PI) * (1.0 - t * 0.35)


static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


# 유도 예고: 발동하면 어디에 설지 미리 읽히게 한다. 발동 후에는 런타임의 실제
# 홀로그램이 같은 자리를 덮는다. 시트를 못 얻으면 그리지 않는다(조각 대체 금지).
static func _draw_predicted_silhouette(
	runtime: Object,
	canvas: Object,
	shake_offset: Vector2,
	player_center: Vector2,
	paddle_size: Vector2,
	ball_pos: Vector2,
	constants: Dictionary,
	envelope: float
) -> bool:
	if not canvas.has_method("draw_texture_rect_region"):
		return false
	if not runtime.has_method("_get_viper_hologram_attack_sheet"):
		return false
	if not runtime.has_method("_get_viper_hologram_attack_source_region"):
		return false
	# 연계 방향과 같은 규칙: 공이 플레이어 기준 오른쪽이면 +1, 왼쪽이면 -1.
	var kick_dir: int = 1 if ball_pos.x >= player_center.x else -1
	var sheet: Texture2D = runtime._get_viper_hologram_attack_sheet(kick_dir)
	if sheet == null:
		return false
	var base_paddle_width: float = max(1.0, float(constants.get("base_paddle_width", 155.0)))
	var paddle_scale: float = max(1.0, paddle_size.x / base_paddle_width)
	var visual_size: Vector2 = _get_layout_vector2(constants, "base_visual_size", Vector2(160.0, 160.0)) * paddle_scale
	# 계약: target_x 는 클램프된 패들 **좌상단** x 다. 중심으로 쓰려면 폭/2 를 더한다.
	var target_center_x: float = (
		_get_float(runtime, &"shadow_lockon_target_x", player_center.x - paddle_size.x * 0.5)
		+ paddle_size.x * 0.5
	)
	var paddle_bottom_y: float = player_center.y + paddle_size.y * 0.5
	var visual_top_y: float = paddle_bottom_y + float(constants.get("feet_offset", 12.0)) - visual_size.y
	# 예고는 발차기 직전 자세로 고정한다 — 진행 중인 모션이 아니라 "여기 설 것"이다.
	var source_region: Rect2 = runtime._get_viper_hologram_attack_source_region(0.34)
	canvas.draw_texture_rect_region(
		sheet,
		Rect2(
			target_center_x - visual_size.x * 0.5 + shake_offset.x,
			visual_top_y + shake_offset.y,
			visual_size.x,
			visual_size.y
		),
		source_region,
		Color(1.0, 1.0, 1.0, PREDICT_SILHOUETTE_ALPHA * envelope),
		false,
		true
	)
	return true


# 4점 텍스처 쿼드. 정점/UV/컬러 배열을 재사용해 draw 경로 할당을 0 으로 둔다.
static func _draw_piece(
	canvas: Object,
	texture: Texture2D,
	center: Vector2,
	piece_size: Vector2,
	rotation_rad: float,
	color: Color
) -> bool:
	if texture == null or color.a <= 0.002 or piece_size.x <= 0.0 or piece_size.y <= 0.0:
		return false
	if not canvas.has_method("draw_primitive"):
		return false
	var half_x: float = piece_size.x * 0.5
	var half_y: float = piece_size.y * 0.5
	var cs: float = cos(rotation_rad)
	var sn: float = sin(rotation_rad)
	var axis_x := Vector2(cs, sn) * half_x
	var axis_y := Vector2(-sn, cs) * half_y
	_quad_points[0] = center - axis_x - axis_y
	_quad_points[1] = center + axis_x - axis_y
	_quad_points[2] = center + axis_x + axis_y
	_quad_points[3] = center - axis_x + axis_y
	_quad_colors[0] = color
	_quad_colors[1] = color
	_quad_colors[2] = color
	_quad_colors[3] = color
	canvas.draw_primitive(_quad_points, _quad_colors, QUAD_UVS, texture)
	return true


static func _get_bool(runtime: Object, key: StringName, fallback: bool) -> bool:
	var value: Variant = runtime.get(key)
	return bool(value) if value != null else fallback


static func _get_float(runtime: Object, key: StringName, fallback: float) -> float:
	var value: Variant = runtime.get(key)
	if value is float or value is int:
		return float(value)
	return fallback


static func _get_vector2(runtime: Object, key: StringName, fallback: Vector2) -> Vector2:
	var value: Variant = runtime.get(key)
	if value is Vector2:
		return value
	return fallback


static func _get_layout_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback
