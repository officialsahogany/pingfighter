extends RefCounted

# 불씨(ember) 표현의 절차 텍스처 조각 캐시.
#
# imagegen 에셋 없이 부팅/지도 진입 프리웜에서 한 번만 굽는 정적 조각이다. 흔들림·
# 꺼짐·불티 흩어짐은 전부 드로어 쪽 쿼드 스케일·회전·틴트가 만든다(재베이크 0).
#
# 규약
# - 조각은 RGB 흰색 계열 + 알파 마스크다. 편색(백청/청록, 주홍/적갈)은 드로어가
#   **정점 컬러 세로 그라디언트**로 곱한다 — 위 두 점 = 심지색, 아래 두 점 = 헤일로색.
#   그래서 조각 한 장으로 좌 플레이어(푸른 도깨비불)와 우 보스(붉은 불)를 다 낸다.
#   편색 기준은 스코어보드 LED(`scoreboard_top_mini_normal_renderer.gd`)의
#   PLAYER/BOSS BODY·GLOW 색이다.
# - 닫힌 둘레를 "선"으로 긋지 않는다(feedback_godot_vfx_no_cheap_stroke_outlines).
#   불꽃은 심지·본체·바깥 결·헤일로가 겹친 채움이고 가장자리는 전부 페더다.
# - 조각은 회전 쿼드로 그려지므로 사각 테두리가 남지 않게 셀 가장자리를 완전히 비운다.
# - 조각은 14~120px 로 축소/확대되어 그려지므로 밉맵을 생성한다.
# - GRT-003: get_texture() 는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리만 한다.
# - 로딩 페이싱: 한 스텝이 통짜로 4만 픽셀을 굽지 않는다. 행 밴드로 쪼개
#   스텝당 MAX_PIXELS_PER_STEP 픽셀 이하만 처리한다.
# - GRT-063: 이 캐시의 부트 소유자는 두 곳이다 —
#   (1) 전투: `battle_boot_resource_prewarm_controller.prewarm_runtime_perk_overlay_assets_step()`
#       선두 사다리, (2) 지도: `tower_ascent_flow_renderer._init()`.
#   소유자가 없으면 드로어는 영영 null 을 받아 조용히 아무것도 그리지 않는다.
# - GRT-066: 이 조각들은 전부 4점 텍스처 쿼드로 소비된다(draw_colored_polygon 금지).

# 불꽃 본체 3프레임 아틀라스 1장. 프레임은 가로로 이어 붙인다.
const PIECE_FLAME := "flame"
const PIECE_FLAME_PANEL := "flame_panel"
const PIECE_FLAME_PANEL_CORE := "flame_panel_core"
const PIECE_HALO := "halo"
const PIECE_SMOKE := "smoke"
const PIECE_SPARK := "spark"
# 상단 미니판 줄 전용 컬러 불꽃 2장(편색이 텍스처에 구워져 있다). 기존 `flame` 은
# 픽업 아이콘·승리 연출 등 다른 소비자가 쓰므로 건드리지 않고 별도 조각으로 둔다.
const PIECE_HUD_FLAME_BLUE := "hud_flame_blue"
const PIECE_HUD_FLAME_RED := "hud_flame_red"

const PIECE_ROLES: Array[String] = [
	PIECE_FLAME,
	PIECE_HALO,
	PIECE_SMOKE,
	PIECE_SPARK,
	PIECE_FLAME_PANEL,
	PIECE_FLAME_PANEL_CORE,
	PIECE_HUD_FLAME_BLUE,
	PIECE_HUD_FLAME_RED,
]

const MAX_PIXELS_PER_STEP := 6144

const FLAME_FRAMES := 3
const FLAME_CELL := 96
const FLAME_ATLAS_WIDTH := FLAME_CELL * FLAME_FRAMES
const PANEL_FLAME_CELL := 160
const PANEL_FLAME_BODY_HEIGHT_RATIO := 0.82
const PANEL_FLAME_BASE_V := 0.08
# Only the two outer tongues change; the central tongue and rounded foot stay fixed.
const PANEL_FLAME_SHAPES: Array = [[0.60, 0.63, 0.34, 0.39], [0.64, 0.57, 0.40, 0.31], [0.56, 0.65, 0.30, 0.42]]
const HALO_SIZE := 96
const SMOKE_WIDTH := 64
const SMOKE_HEIGHT := 96
const SPARK_SIZE := 32

# 불꽃 셀 안에서 본체가 차지하는 세로 구간. 드로어는 이 값으로 쿼드 높이를
# 역산한다(표시 높이 → 쿼드 한 변 = 표시 높이 / FLAME_BODY_HEIGHT_RATIO).
const FLAME_BODY_HEIGHT_RATIO := 0.82
# 본체 밑동이 앉는 셀 안 세로 위치(0 = 셀 아래, 1 = 셀 위).
const FLAME_BASE_V := 0.07

# 프레임별 불꽃 흔들림(끝 기울기, 밑동 폭 배율, 심지 높이 배율). 난수가 아니라
# 세 자세를 고정으로 박는다 — 게임플레이 RNG 와 무관하다.
const FLAME_FRAME_SHAPE: Array = [
	[0.00, 1.00, 1.00],
	[0.13, 0.94, 1.08],
	[-0.11, 1.05, 0.93],
]

# HUD 불꽃 3자세(끝 기울기, 곁불 쪽(+1 오른쪽/-1 왼쪽), 곁불 높이 배율, 끝 높이 배율).
# 프레임 0 이 정지 자세다. 난수 없음 — 게임플레이 RNG 와 무관하다.
const HUD_FLAME_FRAME_SHAPE: Array = [
	[0.00, 1.0, 1.00, 1.00],
	[0.10, -1.0, 1.12, 1.06],
	[-0.09, 1.0, 0.90, 0.95],
]
# 편색 램프: 가장자리 → 중간 → 심지 하이라이트, 그리고 얇은 바깥 글로우.
const HUD_FLAME_BLUE_EDGE := Color(0.08, 0.24, 0.80)
const HUD_FLAME_BLUE_MID := Color(0.44, 0.74, 1.00)
const HUD_FLAME_BLUE_CORE := Color(0.90, 0.97, 1.00)
const HUD_FLAME_BLUE_GLOW := Color(0.30, 0.55, 1.00)
const HUD_FLAME_RED_EDGE := Color(0.74, 0.08, 0.10)
const HUD_FLAME_RED_MID := Color(1.00, 0.60, 0.20)
const HUD_FLAME_RED_CORE := Color(1.00, 0.94, 0.76)
const HUD_FLAME_RED_GLOW := Color(1.00, 0.36, 0.14)
# 글로우 두께(u 단위)와 최대 알파. 네온이 아니라 얇고 부드러운 테두리다.
const HUD_FLAME_GLOW_WIDTH := 0.13
const HUD_FLAME_GLOW_ALPHA := 0.30

static var _textures: Dictionary = {}
static var _prewarmed := false
static var _pending_role := ""
static var _pending_image: Image = null
static var _pending_row := 0
static var _bake_count := 0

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
static var _quad_uvs := PackedVector2Array([
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
])


static func prewarm() -> void:
	while not prewarm_step():
		pass


# 행 밴드 사다리. 한 스텝은 최대 MAX_PIXELS_PER_STEP 픽셀만 굽는다.
# true = 이 캐시는 전부 구워졌다.
static func prewarm_step() -> bool:
	if _prewarmed:
		return true
	if _pending_image == null:
		_pending_role = _next_pending_role()
		if _pending_role == "":
			_prewarmed = true
			return true
		var piece_size: Vector2i = _piece_size(_pending_role)
		_pending_image = Image.create(piece_size.x, piece_size.y, false, Image.FORMAT_RGBA8)
		_pending_row = 0
	var width: int = _pending_image.get_width()
	var rows_per_step: int = maxi(1, MAX_PIXELS_PER_STEP / maxi(1, width))
	var end_row: int = mini(_pending_image.get_height(), _pending_row + rows_per_step)
	while _pending_row < end_row:
		_bake_row(_pending_role, _pending_image, _pending_row)
		_pending_row += 1
	if _pending_row >= _pending_image.get_height():
		_pending_image.generate_mipmaps()
		_textures[_pending_role] = ImageTexture.create_from_image(_pending_image)
		_bake_count += 1
		_pending_role = ""
		_pending_image = null
		_pending_row = 0
	return false


static func _next_pending_role() -> String:
	for role: String in PIECE_ROLES:
		if not _textures.has(role):
			return role
	return ""


# 캐시 조회 전용(GRT-003). 미스여도 여기서 굽지 않는다 — 프리웜 소유자가 없으면
# 드로어가 아무것도 그리지 않아야 결함이 조용히 묻히지 않는다.
static func get_texture(role: String) -> Texture2D:
	var value: Variant = _textures.get(role, null)
	return value as Texture2D if value is Texture2D else null


static func is_prewarmed() -> bool:
	return _prewarmed


# 선언된 행 밴드 스텝 수. 씰이 사다리가 실제로 이 만큼 쪼개졌는지 확인한다
# (한 스텝이 조각 하나를 통째로 굽고 있으면 로딩 프레임이 통으로 날아간다).
static func expected_prewarm_steps() -> int:
	var steps := 0
	for role: String in PIECE_ROLES:
		var piece_size: Vector2i = _piece_size(role)
		var rows_per_step: int = maxi(1, MAX_PIXELS_PER_STEP / maxi(1, piece_size.x))
		steps += int(ceil(float(piece_size.y) / float(rows_per_step)))
	return steps


# 재베이크 감시용 영수증. 아이콘 크기가 변해도 이 값이 늘면 드로어가 매 프레임 굽고 있다.
static func get_bake_count() -> int:
	return _bake_count


static func reset_cache_for_test() -> void:
	_textures.clear()
	_prewarmed = false
	_pending_role = ""
	_pending_image = null
	_pending_row = 0
	_bake_count = 0


# 불꽃 아틀라스 프레임의 UV 사각. 3프레임이 가로로 붙어 있다.
static func flame_frame_uv(frame_index: int) -> Rect2:
	var frame: int = posmod(frame_index, FLAME_FRAMES)
	var span: float = 1.0 / float(FLAME_FRAMES)
	return Rect2(float(frame) * span, 0.0, span, 1.0)


# 4점 텍스처 쿼드(GRT-066). 정점/UV/컬러 배열을 재사용해 draw 경로 할당을 0 으로 둔다.
# top_color 는 위 두 점, bottom_color 는 아래 두 점에 실린다 — 심지색과 헤일로색을
# 한 번의 draw 로 낸다.
static func draw_quad(
	canvas: Object,
	texture: Texture2D,
	center: Vector2,
	quad_size: Vector2,
	rotation_rad: float,
	top_color: Color,
	bottom_color: Color,
	uv_rect: Rect2 = Rect2(0.0, 0.0, 1.0, 1.0)
) -> bool:
	if texture == null or quad_size.x <= 0.0 or quad_size.y <= 0.0:
		return false
	if top_color.a <= 0.002 and bottom_color.a <= 0.002:
		return false
	if not canvas.has_method("draw_primitive"):
		return false
	var half_x: float = quad_size.x * 0.5
	var half_y: float = quad_size.y * 0.5
	var cs: float = cos(rotation_rad)
	var sn: float = sin(rotation_rad)
	var axis_x := Vector2(cs, sn) * half_x
	var axis_y := Vector2(-sn, cs) * half_y
	_quad_points[0] = center - axis_x - axis_y
	_quad_points[1] = center + axis_x - axis_y
	_quad_points[2] = center + axis_x + axis_y
	_quad_points[3] = center - axis_x + axis_y
	_quad_colors[0] = top_color
	_quad_colors[1] = top_color
	_quad_colors[2] = bottom_color
	_quad_colors[3] = bottom_color
	_quad_uvs[0] = uv_rect.position
	_quad_uvs[1] = Vector2(uv_rect.end.x, uv_rect.position.y)
	_quad_uvs[2] = uv_rect.end
	_quad_uvs[3] = Vector2(uv_rect.position.x, uv_rect.end.y)
	canvas.draw_primitive(_quad_points, _quad_colors, _quad_uvs, texture)
	return true


# 경로 발사 화면의 불씨 픽업 아이콘(배치 1 이 has_method 게이트로 호출한다).
# 푸른 도깨비불이라 주황 무혼 불꽃과 한눈에 갈린다. 히트 반경은 배치 1 소유이고
# 여기서는 그리기만 한다. 반환값 = 실제로 그렸는가(조각이 없으면 false → 배치 1 폴백).
static func draw_ember_pickup(
	canvas: Object,
	center: Vector2,
	radius: float,
	alpha: float
) -> bool:
	if canvas == null or radius <= 0.0 or alpha <= 0.002:
		return false
	var flame: Texture2D = get_texture(PIECE_FLAME)
	if flame == null:
		return false
	var halo: Texture2D = get_texture(PIECE_HALO)
	var now_msec: float = float(Time.get_ticks_msec())
	# 프레젠테이션 시간 sin 만 쓴다(게임플레이 RNG 0).
	var breath: float = 0.06 * sin(now_msec * 0.0043)
	var frame: int = int(now_msec / 110.0)
	var drawn := false
	if halo != null:
		drawn = draw_quad(
			canvas,
			halo,
			center,
			Vector2.ONE * radius * 2.9 * (1.0 + breath),
			0.0,
			Color(PICKUP_HALO_COLOR.r, PICKUP_HALO_COLOR.g, PICKUP_HALO_COLOR.b, 0.42 * alpha),
			Color(PICKUP_HALO_COLOR.r, PICKUP_HALO_COLOR.g, PICKUP_HALO_COLOR.b, 0.30 * alpha)
		) or drawn
	var body_height: float = radius * 2.35 / FLAME_BODY_HEIGHT_RATIO
	drawn = draw_quad(
		canvas,
		flame,
		center - Vector2(0.0, radius * 0.16),
		Vector2(body_height * 0.72, body_height) * (1.0 + breath * 0.5),
		0.0,
		Color(PICKUP_CORE_COLOR.r, PICKUP_CORE_COLOR.g, PICKUP_CORE_COLOR.b, alpha),
		Color(PICKUP_HALO_COLOR.r, PICKUP_HALO_COLOR.g, PICKUP_HALO_COLOR.b, alpha),
		flame_frame_uv(frame)
	) or drawn
	return drawn


# 픽업 아이콘 색(도깨비불). 전투 HUD 의 플레이어 편색과 같은 계열이되 경로 화면의
# 한지 배경 위에서도 읽히도록 심지를 조금 더 밝게 잡는다.
const PICKUP_CORE_COLOR := Color(0.90, 0.99, 1.0)
const PICKUP_HALO_COLOR := Color(0.24, 0.72, 0.92)


static func _piece_size(role: String) -> Vector2i:
	match role:
		PIECE_FLAME:
			return Vector2i(FLAME_ATLAS_WIDTH, FLAME_CELL)
		PIECE_FLAME_PANEL, PIECE_FLAME_PANEL_CORE:
			return Vector2i(PANEL_FLAME_CELL * FLAME_FRAMES, PANEL_FLAME_CELL)
		PIECE_HALO:
			return Vector2i(HALO_SIZE, HALO_SIZE)
		PIECE_SMOKE:
			return Vector2i(SMOKE_WIDTH, SMOKE_HEIGHT)
		PIECE_SPARK:
			return Vector2i(SPARK_SIZE, SPARK_SIZE)
		PIECE_HUD_FLAME_BLUE, PIECE_HUD_FLAME_RED:
			return Vector2i(FLAME_ATLAS_WIDTH, FLAME_CELL)
	return Vector2i(SPARK_SIZE, SPARK_SIZE)


static func _bake_row(role: String, image: Image, y: int) -> void:
	match role:
		PIECE_FLAME:
			_bake_flame_row(image, y)
		PIECE_FLAME_PANEL:
			_bake_panel_flame_row(image, y)
		PIECE_FLAME_PANEL_CORE:
			_bake_panel_flame_row(image, y, true)
		PIECE_HALO:
			_bake_halo_row(image, y)
		PIECE_SMOKE:
			_bake_smoke_row(image, y)
		PIECE_SPARK:
			_bake_spark_row(image, y)
		PIECE_HUD_FLAME_BLUE:
			_bake_hud_flame_row(image, y, HUD_FLAME_BLUE_EDGE, HUD_FLAME_BLUE_MID, HUD_FLAME_BLUE_CORE, HUD_FLAME_BLUE_GLOW)
		PIECE_HUD_FLAME_RED:
			_bake_hud_flame_row(image, y, HUD_FLAME_RED_EDGE, HUD_FLAME_RED_MID, HUD_FLAME_RED_CORE, HUD_FLAME_RED_GLOW)


# 불꽃 본체 3프레임. 셀마다 밑동이 넓고 끝이 가는 물방울 실루엣에 심지·바깥 결·
# 헤일로가 겹친다. 세 프레임은 끝 기울기·밑동 폭·심지 높이만 다르다.
static func _bake_flame_row(image: Image, y: int) -> void:
	var v: float = 1.0 - (float(y) + 0.5) / float(FLAME_CELL)
	for frame in range(FLAME_FRAMES):
		var shape: Array = FLAME_FRAME_SHAPE[frame]
		var lean: float = float(shape[0])
		var base_width: float = float(shape[1])
		var core_height: float = float(shape[2])
		for cx in range(FLAME_CELL):
			var u: float = (float(cx) + 0.5) / float(FLAME_CELL) * 2.0 - 1.0
			var pixel: Color = _flame_pixel(u, v, lean, base_width, core_height)
			image.set_pixel(frame * FLAME_CELL + cx, y, pixel)


static func _flame_pixel(
	u: float,
	v: float,
	lean: float,
	base_width: float,
	core_height: float
) -> Color:
	# 본체 좌표: t = 0 밑동, t = 1 끝.
	var body_span: float = FLAME_BODY_HEIGHT_RATIO
	var t: float = (v - FLAME_BASE_V) / max(0.001, body_span)
	var luminance: float = 0.0
	var alpha: float = 0.0

	if t >= -0.14 and t <= 1.04:
		var clamped_t: float = clampf(t, 0.0, 1.0)
		# 끝으로 갈수록 옆으로 눕는다. 밑동은 거의 고정이다.
		var axis: float = lean * pow(clamped_t, 1.7) + 0.045 * sin(clamped_t * 4.1) * clamped_t
		# 물방울 폭: 밑동에서 부풀었다가 끝에서 0 으로 죈다.
		var width: float = base_width * 0.66 * pow(sin(PI * pow(clamped_t, 0.55)), 0.70)
		if t < 0.0:
			# 밑동 아래는 반원으로 닫는다(잘린 사각 밑면 금지).
			var below: float = -t / 0.14
			width *= sqrt(max(0.0, 1.0 - below * below))
		var offset: float = absf(u - axis)
		if width > 0.001:
			var across: float = clampf(1.0 - offset / width, 0.0, 1.0)
			# 가장자리는 페더, 안쪽은 꽉 찬 채움.
			var body: float = pow(across, 0.62)
			alpha = max(alpha, body * clampf((1.06 - clamped_t) / 0.22, 0.0, 1.0))
			luminance = max(luminance, 0.46 + 0.30 * body)
			# 바깥 결: 불꽃 옆면을 따라 흐르는 얕은 세로 결 두 겹.
			var grain: float = 0.93 + 0.07 * sin(17.0 * clamped_t + 5.0 * u)
			alpha *= grain

		# 심지(안쪽 밝은 속): 본체보다 좁고 낮다.
		var core_t: float = clampf(t / max(0.001, 0.62 * core_height), 0.0, 1.0)
		var core_width: float = base_width * 0.30 * pow(sin(PI * pow(core_t, 0.62)), 0.82)
		if core_width > 0.001 and t >= -0.05 and core_t < 1.0:
			var core_across: float = clampf(1.0 - absf(u - axis * 0.55) / core_width, 0.0, 1.0)
			var core: float = pow(core_across, 0.5)
			if core > 0.0:
				alpha = max(alpha, core)
				luminance = max(luminance, 0.78 + 0.22 * core)

	# 헤일로: 본체를 감싸는 소프트 워시. 배틀 캔버스는 단일 _draw 라 드로 단위 ADD 가
	# 없어서 밝은 색 × 낮은 알파 MIX 로 낸다(rgb 를 알파로 미리 곱하지 않으므로
	# GRT-065 의 alpha² 소멸은 없다).
	var halo_dx: float = u * 1.28
	var halo_dy: float = (v - 0.42) * 1.62
	var halo_r: float = sqrt(halo_dx * halo_dx + halo_dy * halo_dy)
	var halo: float = exp(-halo_r * halo_r * 2.30) * 0.36
	if halo > alpha:
		luminance = max(luminance, 0.30 + 0.18 * (halo / 0.36))
		alpha = halo

	# 셀 가장자리 페더: 회전 쿼드에서 사각 테두리가 보이지 않게 완전히 죽인다.
	var edge_fade: float = clampf(min(1.0 - absf(u), min(v, 1.0 - v)) / 0.06, 0.0, 1.0)
	alpha = clampf(alpha * edge_fade, 0.0, 1.0)
	if alpha <= 0.0:
		return Color(1.0, 1.0, 1.0, 0.0)
	var value: float = clampf(luminance, 0.0, 1.0)
	return Color(value, value, value, alpha)


# Panel-only three-tongue fill. The legacy flame bake above is byte-preserved.
# Distances are in body-height units; the 2-3px feather never becomes a halo wash.
static func _panel_flame_distance(x: float, t: float, shape: Array) -> float:
	if t <= 0.0 or t >= 1.0:
		return -absf(t if t <= 0.0 else t - 1.0)
	var width := 0.20 * pow(sin(PI * pow(t, 0.70)), 0.65)
	var distance := width - absf(x)
	for side in 2:
		var height: float = shape[side]
		var phase := t / height
		if phase >= 1.0:
			continue
		var axis := (0.075 + float(shape[side + 2]) * t) * (-1.0 if side == 0 else 1.0)
		var side_width := 0.135 * pow(sin(PI * pow(phase, 0.70)), 0.72)
		distance = maxf(distance, minf(side_width - absf(x - axis), (1.0 - phase) * height))
	return minf(distance, minf(t, 1.0 - t))


static func _bake_panel_flame_row(image: Image, y: int, core_only: bool = false) -> void:
	var v := 1.0 - (float(y) + 0.5) / PANEL_FLAME_CELL
	var t := (v - PANEL_FLAME_BASE_V) / PANEL_FLAME_BODY_HEIGHT_RATIO
	var feather := 2.0 / (PANEL_FLAME_CELL * PANEL_FLAME_BODY_HEIGHT_RATIO)
	for frame in FLAME_FRAMES:
		var shape: Array = PANEL_FLAME_SHAPES[frame]
		for cx in PANEL_FLAME_CELL:
			if cx < 4 or cx >= PANEL_FLAME_CELL - 4 or y < 4 or y >= PANEL_FLAME_CELL - 4:
				image.set_pixel(frame * PANEL_FLAME_CELL + cx, y, Color(1, 1, 1, 0))
				continue
			var x := ((float(cx) + 0.5) / PANEL_FLAME_CELL - 0.5) * 0.82
			var distance := _panel_flame_distance(x, t, shape)
			var alpha := smoothstep(0.0, feather, distance)
			# Filled depth, rather than a uniform face or a drawn outline. Keep alpha
			# byte-identical to rev1; only the inward luminance ramp changes.
			var value := lerpf(0.50, 0.85, smoothstep(0.0, 0.055, distance))
			value = lerpf(value, 0.95, smoothstep(0.055, 0.16, distance))
			if core_only:
				var core_distance := _panel_flame_distance(x / 0.55, t / 0.55, shape) * 0.55
				var core_feather := 2.0 * 0.82 / PANEL_FLAME_CELL
				alpha = smoothstep(0.0, core_feather, core_distance)
				value = lerpf(0.85, 1.0, smoothstep(0.0, core_feather * 1.5, core_distance))
			image.set_pixel(frame * PANEL_FLAME_CELL + cx, y, Color(value, value, value, alpha))
# 상단 미니판 줄 전용 컬러 불꽃. 셀 좌표계·밑동 위치·본체 높이 비율은 `flame` 과
# 같아서 드로어의 쿼드 수학이 그대로 맞는다(크기·간격 불변). 실루엣은 물방울이
# 아니라 밑동이 좁고 낮은 곳에서 부풀어 끝이 가늘게 휘는 불꽃이며, 한쪽에 곁불이
# 하나 붙어 좌우가 다르다. 색은 가장자리(짙은 편색) → 중간 → 심지(옅은 백색)로
# 바뀌고, 바깥에 얇은 소프트 글로우가 한 겹 있다. 배틀 캔버스에 ADD 가 없으므로
# 글로우도 MIX 알파로 낸다(GRT-065 비해당).
static func _bake_hud_flame_row(
	image: Image, y: int, edge: Color, mid: Color, core_color: Color, glow_color: Color
) -> void:
	var v: float = 1.0 - (float(y) + 0.5) / float(FLAME_CELL)
	for frame in range(FLAME_FRAMES):
		var shape: Array = HUD_FLAME_FRAME_SHAPE[frame]
		for cx in range(FLAME_CELL):
			var u: float = (float(cx) + 0.5) / float(FLAME_CELL) * 2.0 - 1.0
			var f: Vector3 = _hud_flame_field(u, v, float(shape[0]), float(shape[1]), float(shape[2]), float(shape[3]))
			var body: float = f.x
			var core: float = f.y
			var glow: float = f.z
			var pixel := Color(1.0, 1.0, 1.0, 0.0)
			if body > 0.0:
				var ramp: Color = edge.lerp(mid, pow(body, 0.70))
				ramp = ramp.lerp(core_color, pow(core, 1.15))
				pixel = Color(ramp.r, ramp.g, ramp.b, clampf(pow(body, 0.46), 0.0, 1.0))
			if glow > 0.0 and glow * HUD_FLAME_GLOW_ALPHA > pixel.a:
				var ga: float = glow * HUD_FLAME_GLOW_ALPHA
				pixel = Color(glow_color.r, glow_color.g, glow_color.b, ga)
			# 셀 가장자리 페더(회전 쿼드에서 사각 테두리 금지).
			var edge_fade: float = clampf(min(1.0 - absf(u), min(v, 1.0 - v)) / 0.05, 0.0, 1.0)
			pixel.a = clampf(pixel.a * edge_fade, 0.0, 1.0)
			if pixel.a <= 0.0:
				pixel = Color(1.0, 1.0, 1.0, 0.0)
			image.set_pixel(frame * FLAME_CELL + cx, y, pixel)


# 불꽃 장(場): x = 본체 채움(0~1, 가장자리 페더), y = 심지 세기(0~1), z = 바깥 글로우(0~1).
static func _hud_flame_field(
	u: float, v: float, lean: float, lick_side: float, lick_height: float, tip_height: float
) -> Vector3:
	var t: float = (v - FLAME_BASE_V) / max(0.001, FLAME_BODY_HEIGHT_RATIO)
	var body := 0.0
	var core := 0.0
	var signed_dist := 9.0
	if t >= -0.10 and t <= 1.02:
		var ct: float = clampf(t, 0.0, 1.0)
		# 축: 위로 갈수록 기울고 살짝 S 로 휜다.
		var axis: float = lean * pow(ct, 1.6) + 0.05 * sin(ct * 3.3) * ct
		# 반폭: 밑동 좁게(0.30) → t≈0.28 에서 최대(0.50) → 끝으로 오목하게 죈다.
		var rise: float = clampf(ct / 0.30, 0.0, 1.0)
		var fall: float = clampf((ct - 0.30) / (0.70 * tip_height), 0.0, 1.0)
		var half_w: float = lerpf(0.38, 0.62, pow(rise, 0.75)) * pow(1.0 - fall, 1.25)
		if t < 0.0:
			var below: float = -t / 0.10
			half_w = 0.38 * sqrt(max(0.0, 1.0 - below * below))
		var d: float = absf(u - axis) - half_w
		# 곁불: 한쪽 옆구리에서 갈라져 올라가는 작은 불길.
		var lt: float = (ct - 0.36) / (0.38 * lick_height)
		if lt >= 0.0 and lt <= 1.0:
			var lick_axis: float = axis + lick_side * (0.24 + 0.22 * lt)
			var lick_w: float = 0.16 * sin(PI * pow(lt, 0.65))
			d = min(d, absf(u - lick_axis) - lick_w)
		signed_dist = d
		if d < 0.0:
			var inside: float = clampf(-d / max(0.02, half_w * 0.72), 0.0, 1.0)
			body = pow(inside, 0.6)
			# 심지: 본체보다 좁고, 밑동 위 0.15~0.6 구간이 가장 밝다.
			var core_w: float = half_w * 0.55 * clampf(1.0 - pow(ct, 2.0), 0.0, 1.0)
			var core_d: float = absf(u - axis * 0.7) - core_w
			if core_d < 0.0 and ct < 0.82:
				var c_in: float = clampf(-core_d / max(0.02, core_w), 0.0, 1.0)
				var c_h: float = 1.0 - clampf(absf(ct - 0.34) / 0.46, 0.0, 1.0)
				core = pow(c_in, 0.8) * pow(c_h, 0.7)
	# 얇은 바깥 글로우: 본체 윤곽에서 HUD_FLAME_GLOW_WIDTH 안쪽으로 감쇠.
	var glow := 0.0
	if signed_dist > 0.0 and signed_dist < HUD_FLAME_GLOW_WIDTH * 2.4:
		var g: float = signed_dist / HUD_FLAME_GLOW_WIDTH
		glow = exp(-g * g * 1.6)
	return Vector3(body, core, glow)


# 꺼짐 섬광·픽업 뒷광에 쓰는 소프트 원형 헤일로.
static func _bake_halo_row(image: Image, y: int) -> void:
	var center: float = (float(HALO_SIZE) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	var dy: float = (float(y) - center) / max_dist
	for x in range(HALO_SIZE):
		var dx: float = (float(x) - center) / max_dist
		var r: float = sqrt(dx * dx + dy * dy)
		if r > 1.0:
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			continue
		# 가운데가 꽉 차지 않은 도넛형 워시 + 안쪽 옅은 채움. 아이콘을 덮지 않는다.
		var band: float = exp(-pow((r - 0.34) / 0.30, 2.0))
		var inner: float = 0.34 * clampf(1.0 - r / 0.40, 0.0, 1.0)
		var edge_fade: float = clampf((1.0 - r) / 0.16, 0.0, 1.0)
		var alpha: float = clampf(max(band * 0.68, inner) * edge_fade, 0.0, 1.0)
		var value: float = 0.68 + 0.32 * clampf(1.0 - r * 1.4, 0.0, 1.0)
		image.set_pixel(x, y, Color(value, value, value, alpha))


# 꺼진 뒤 한 줄기 올라가는 연기. 아래가 두껍고 위로 갈수록 흩어진다.
static func _bake_smoke_row(image: Image, y: int) -> void:
	var v: float = 1.0 - (float(y) + 0.5) / float(SMOKE_HEIGHT)
	for x in range(SMOKE_WIDTH):
		var u: float = (float(x) + 0.5) / float(SMOKE_WIDTH) * 2.0 - 1.0
		# 줄기는 위로 가며 옆으로 굽이친다.
		var axis: float = 0.30 * sin(v * 3.4 + 0.6) * pow(v, 1.3)
		var width: float = 0.14 + 0.46 * pow(v, 0.85)
		var across: float = clampf(1.0 - absf(u - axis) / width, 0.0, 1.0)
		# 위로 갈수록 옅어지고, 아래 끝은 불꽃에 가려지도록 살짝 죽인다.
		var rise: float = clampf(v / 0.12, 0.0, 1.0) * pow(1.0 - v, 0.75)
		var wisp: float = 0.78 + 0.22 * sin(9.0 * v + 4.0 * u)
		var edge_fade: float = clampf(min(1.0 - absf(u), min(v, 1.0 - v)) / 0.08, 0.0, 1.0)
		var alpha: float = clampf(pow(across, 1.35) * rise * wisp * 0.72 * edge_fade, 0.0, 1.0)
		var value: float = 0.52 + 0.26 * across
		image.set_pixel(x, y, Color(value, value, value, alpha))


# 흩어지는 불티 한 점.
static func _bake_spark_row(image: Image, y: int) -> void:
	var center: float = (float(SPARK_SIZE) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	var dy: float = (float(y) - center) / max_dist
	for x in range(SPARK_SIZE):
		var dx: float = (float(x) - center) / max_dist
		var r: float = sqrt(dx * dx + dy * dy)
		if r > 1.0:
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			continue
		var core: float = pow(clampf(1.0 - r / 0.34, 0.0, 1.0), 0.75)
		var bloom: float = exp(-r * r * 5.2) * 0.55
		var edge_fade: float = clampf((1.0 - r) / 0.10, 0.0, 1.0)
		var alpha: float = clampf(max(core, bloom) * edge_fade, 0.0, 1.0)
		var value: float = 0.72 + 0.28 * core
		image.set_pixel(x, y, Color(value, value, value, alpha))
