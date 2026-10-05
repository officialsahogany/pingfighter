extends RefCounted
## 3층 중앙 봉인 석상 비트맵 파츠 리그 (사용자 결정 2026-09-20, 3차).
## 사용자 레퍼런스 2장(스티커풍 고양이 수호물)을 부위별로 갈라 쓴다:
##  - 봉인 판: 원본 그대로 정적 1장(돌 꼬리 포함). 각성 3초 동안 렌더러가 균열·링을 위에 얹는다.
##  - 각성 몸통 판: 불꽃·꼬리 제거, 눈은 빈 호박면. 동공은 여기서 절차로 그려 공을 추적한다.
##  - 각성 오라 판: 보라 영기 불꽃만. 몸 뒤에서 숨쉬듯 알파·배율·기울기가 맥동한다.
##  - 꼬리 방울 조각: 렌더러의 쿠로미식 절차 꼬리(공 반대편에서 나와 공을 따라 흔들림) 끝에 붙인다.
## 원판이 하나라도 없으면 `is_ready()` 가 false 이고 렌더러의 절차 석상이 대체 경로다(지연 로드 없음, GRT-003 프리웜).
## canvas 인자는 스모크 Recorder 도 받도록 Object 로 둔다(저장소 즉시 렌더러 관례).
## 좌표는 소스 1254px 캔버스 기준 비율 상수(docs/art_candidates/stage3_center_seal_statue_20260920/user_reference/README.md).
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")

const SEALED_PLATE_PATH := "res://assets/sprites/stage3/center_seal/stage3_center_seal_sealed_plate_v1.png"
const AWAKENED_BODY_PATH := "res://assets/sprites/stage3/center_seal/stage3_center_seal_awakened_body_v1.png"
const AWAKENED_AURA_PATH := "res://assets/sprites/stage3/center_seal/stage3_center_seal_awakened_aura_v1.png"
const TAIL_BELL_PATH := "res://assets/sprites/stage3/center_seal/stage3_center_seal_tail_bell_v1.png"

const HEAD_RADIUS_PER_SIZE := 0.667  # size 60 → 머리 반지름 40 게임단위(링 반지름 120 안).
# 봉인 판 (user_ref_1): 머리 행(y=669) 가로 범위 320~918 → 중심 (619, 669), 가로 반지름 299.
const SEALED_HEAD_CENTER_FRAC := Vector2(0.4936, 0.5335)
const SEALED_HEAD_RADIUS_FRAC := 0.2384
# 각성 판 (user_ref_2): 머리 중심 (627, 655), 가로 반지름 313. 몸통·오라는 같은 캔버스라 같은 앵커.
const AWAKENED_HEAD_CENTER_FRAC := Vector2(0.5, 0.5223)
const AWAKENED_HEAD_RADIUS_FRAC := 0.2496
const EYE_CENTER_FRAC: Array[Vector2] = [Vector2(0.3919, 0.5267), Vector2(0.6065, 0.5279)]
const EYE_SIZE_FRAC := Vector2(0.0837, 0.0518)
const MOUTH_FRAC := Vector2(0.5, 0.617)
const COIN_FRAC := Vector2(0.4952, 0.2113)
const COIN_RADIUS_FRAC := 0.0845
const GEM_FRAC := Vector2(0.4952, 0.3796)
const GEM_RADIUS_FRAC := 0.056
const AURA_SCALE := 1.0

const PUPIL_DARK := Color(30.0 / 255.0, 20.0 / 255.0, 34.0 / 255.0, 1.0)
const PUPIL_OUTLINE := Color(92.0 / 255.0, 58.0 / 255.0, 20.0 / 255.0, 1.0)
const TEAR := Color(150.0 / 255.0, 210.0 / 255.0, 255.0 / 255.0, 0.9)
const GLOW_WARM := Color(1.0, 0.84, 0.5, 1.0)
const GLOW_JADE := Color(0.5, 0.95, 0.85, 1.0)
const ORB_CORE := Color(0.86, 0.66, 1.0, 1.0)
const ORB_HALO := Color(0.58, 0.32, 0.95, 1.0)

var sealed_plate: Texture2D
var awakened_body: Texture2D
var awakened_aura: Texture2D
var tail_bell: Texture2D
var _load_attempted := false
var _loading_cursor := LoadingCursor.new()
var _prewarm_index := 0
var _prewarm_detail := "begin"

var _quad_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _quad_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
var _quad_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])


func prewarm_step() -> bool:
	if _load_attempted:
		return true
	if not LoadingCursor.slicing_enabled():
		_prewarm_detail = "sync_reverse"
		sealed_plate = Loader.load_imported_texture(SEALED_PLATE_PATH)
		awakened_body = Loader.load_imported_texture(AWAKENED_BODY_PATH)
		awakened_aura = Loader.load_imported_texture(AWAKENED_AURA_PATH)
		tail_bell = Loader.load_imported_texture(TAIL_BELL_PATH)
		_load_attempted = true
		return true
	var paths := [SEALED_PLATE_PATH, AWAKENED_BODY_PATH, AWAKENED_AURA_PATH, TAIL_BELL_PATH]
	var path: String = paths[_prewarm_index]
	var done := _loading_cursor.texture_step(path, true)
	_prewarm_detail = _loading_cursor.detail
	if not done:
		return false
	match _prewarm_index:
		0: sealed_plate = _loading_cursor.texture(path)
		1: awakened_body = _loading_cursor.texture(path)
		2: awakened_aura = _loading_cursor.texture(path)
		3: tail_bell = _loading_cursor.texture(path)
	_prewarm_index += 1
	_load_attempted = _prewarm_index == paths.size()
	return _load_attempted


func get_prewarm_debug_label() -> String:
	return _prewarm_detail


func is_ready() -> bool:
	return sealed_plate != null and awakened_body != null and awakened_aura != null


func plate_units(size: float, head_radius_frac: float) -> float:
	return size * HEAD_RADIUS_PER_SIZE / head_radius_frac


func awakened_anchor(frac: Vector2, center: Vector2, size: float) -> Vector2:
	var plate: float = plate_units(size, AWAKENED_HEAD_RADIUS_FRAC)
	return center + (frac - AWAKENED_HEAD_CENTER_FRAC) * plate


func mouth_y(center: Vector2, size: float) -> float:
	return awakened_anchor(MOUTH_FRAC, center, size).y


func eye_size(size: float) -> Vector2:
	return EYE_SIZE_FRAC * plate_units(size, AWAKENED_HEAD_RADIUS_FRAC)


func _plate_rect(center: Vector2, size: float, head_center_frac: Vector2, head_radius_frac: float, texture: Texture2D) -> Rect2:
	var plate: float = plate_units(size, head_radius_frac)
	var tex_size: Vector2 = texture.get_size()
	var height: float = plate * tex_size.y / maxf(1.0, tex_size.x)
	var origin: Vector2 = center - Vector2(head_center_frac.x * plate, head_center_frac.y * height)
	return Rect2(origin, Vector2(plate, height))


func _draw_quad(canvas: Object, texture: Texture2D, quad_center: Vector2, half: Vector2, rotation: float, color: Color) -> void:
	var axis_x := Vector2(cos(rotation), sin(rotation)) * half.x
	var axis_y := Vector2(-sin(rotation), cos(rotation)) * half.y
	_quad_points[0] = quad_center - axis_x - axis_y
	_quad_points[1] = quad_center + axis_x - axis_y
	_quad_points[2] = quad_center + axis_x + axis_y
	_quad_points[3] = quad_center - axis_x + axis_y
	for idx in range(4):
		_quad_colors[idx] = color
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)


func draw_sealed(canvas: Object, center: Vector2, size: float) -> void:
	if sealed_plate == null:
		return
	canvas.draw_texture_rect(sealed_plate, _plate_rect(center, size, SEALED_HEAD_CENTER_FRAC, SEALED_HEAD_RADIUS_FRAC, sealed_plate), false)


# 몸 뒤: 영기 오라(숨쉬기) + 엽전·옥 후광.
func draw_awakened_back(canvas: Object, center: Vector2, size: float, time_sec: float) -> void:
	if awakened_aura != null:
		var rect: Rect2 = _plate_rect(center, size, AWAKENED_HEAD_CENTER_FRAC, AWAKENED_HEAD_RADIUS_FRAC, awakened_aura)
		var breath: float = 0.5 + 0.5 * sin(time_sec * 2.1)
		var scale: float = AURA_SCALE * (1.0 + 0.035 * sin(time_sec * 1.6))
		var tilt: float = 0.035 * sin(time_sec * 1.15)
		_draw_quad(canvas, awakened_aura, rect.get_center(), rect.size * 0.5 * scale, tilt, Color(1.0, 1.0, 1.0, 0.68 + 0.32 * breath))
	var pulse: float = 0.5 + 0.5 * sin(time_sec * 3.0)
	var coin: Vector2 = awakened_anchor(COIN_FRAC, center, size)
	var coin_radius: float = COIN_RADIUS_FRAC * plate_units(size, AWAKENED_HEAD_RADIUS_FRAC)
	for idx in range(3):
		canvas.draw_circle(coin, coin_radius * (1.2 + float(idx) * 0.35 + pulse * 0.15), Color(GLOW_WARM.r, GLOW_WARM.g, GLOW_WARM.b, (0.16 - float(idx) * 0.045) * (0.6 + 0.4 * pulse)))
	var gem: Vector2 = awakened_anchor(GEM_FRAC, center, size)
	var gem_radius: float = GEM_RADIUS_FRAC * plate_units(size, AWAKENED_HEAD_RADIUS_FRAC)
	for idx in range(2):
		canvas.draw_circle(gem, gem_radius * (1.3 + float(idx) * 0.5 + pulse * 0.2), Color(GLOW_JADE.r, GLOW_JADE.g, GLOW_JADE.b, (0.14 - float(idx) * 0.05) * (0.6 + 0.4 * pulse)))


func draw_awakened_body(canvas: Object, center: Vector2, size: float) -> void:
	if awakened_body == null:
		return
	canvas.draw_texture_rect(awakened_body, _plate_rect(center, size, AWAKENED_HEAD_CENTER_FRAC, AWAKENED_HEAD_RADIUS_FRAC, awakened_body), false)


# 고양이 세로 동공 + 하이라이트. 원판의 빈 호박면 위에서 공을 추적한다.
func draw_awakened_eyes(canvas: Object, center: Vector2, size: float, emotional: int, ball_pos: Vector2) -> void:
	var eye: Vector2 = eye_size(size)
	for idx in range(EYE_CENTER_FRAC.size()):
		var eye_center: Vector2 = awakened_anchor(EYE_CENTER_FRAC[idx], center, size)
		var pupil_offset := Vector2.ZERO
		var delta: Vector2 = ball_pos - eye_center
		if delta.length() > 0.01:
			var direction: Vector2 = delta.normalized()
			pupil_offset = Vector2(direction.x * eye.x * 0.22, direction.y * eye.y * 0.12)
		if emotional == 2:
			pupil_offset.y += eye.y * 0.08
		var pupil: Vector2 = eye_center + pupil_offset
		var slit_half_height: float = eye.y * 0.42
		var slit_width: float = eye.y * (0.36 if emotional != 1 else 0.6)
		canvas.draw_line(pupil + Vector2(0.0, -slit_half_height), pupil + Vector2(0.0, slit_half_height), PUPIL_OUTLINE, slit_width + 2.0, true)
		canvas.draw_circle(pupil + Vector2(0.0, -slit_half_height), slit_width * 0.5 + 1.0, PUPIL_OUTLINE)
		canvas.draw_circle(pupil + Vector2(0.0, slit_half_height), slit_width * 0.5 + 1.0, PUPIL_OUTLINE)
		canvas.draw_line(pupil + Vector2(0.0, -slit_half_height), pupil + Vector2(0.0, slit_half_height), PUPIL_DARK, slit_width, true)
		canvas.draw_circle(pupil + Vector2(0.0, -slit_half_height), slit_width * 0.5, PUPIL_DARK)
		canvas.draw_circle(pupil + Vector2(0.0, slit_half_height), slit_width * 0.5, PUPIL_DARK)
		canvas.draw_circle(pupil + Vector2(-slit_width * 0.9, -slit_half_height * 0.55), maxf(1.0, eye.y * 0.13), Color(1.0, 1.0, 1.0, 0.9))
		if emotional == 2:
			canvas.draw_circle(eye_center + Vector2(0.0, eye.y * 0.5 + 3.0), 3.0, TEAR)


# 도깨비불: 몸 주위를 천천히 도는 작은 영기 구슬.
func draw_spirit_orbs(canvas: Object, center: Vector2, size: float, time_sec: float, count: int) -> void:
	if count <= 0:
		return
	var head_radius: float = size * HEAD_RADIUS_PER_SIZE
	for idx in range(count):
		var phase: float = time_sec * 0.7 + float(idx) * TAU / float(count)
		var orbit := Vector2(cos(phase) * head_radius * 1.55, sin(phase) * head_radius * 0.55 + head_radius * 0.5 + sin(time_sec * 1.9 + float(idx)) * 4.0)
		var pos: Vector2 = center + orbit
		var flicker: float = 0.7 + 0.3 * sin(time_sec * 5.0 + float(idx) * 1.7)
		canvas.draw_circle(pos, 7.0 * flicker, Color(ORB_HALO.r, ORB_HALO.g, ORB_HALO.b, 0.22 * flicker))
		canvas.draw_circle(pos, 3.6 * flicker, Color(ORB_HALO.r, ORB_HALO.g, ORB_HALO.b, 0.7))
		canvas.draw_circle(pos, 1.8, ORB_CORE)


# 꼬리 끝 방울. 원판 조각이 없으면 false 를 돌려 호출자가 절차 방울을 그린다.
func draw_tail_bell(canvas: Object, pos: Vector2, radius: float, rotation: float) -> bool:
	if tail_bell == null:
		return false
	_draw_quad(canvas, tail_bell, pos, Vector2(radius, radius) * 1.15, rotation, Color.WHITE)
	return true
