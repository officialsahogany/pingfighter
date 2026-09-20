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
# 상단 미니판 줄의 불씨 받침: 얕은 도자기 등잔 접시 1장. 편색(켜진 자리의 불빛 반사·꺼진
# 자리의 어둑함)은 드로어가 정점색 곱셈으로 낸다. 흰 계열로 구워 곱셈 여지를 남긴다.
const PIECE_DISH := "dish"

const PIECE_ROLES: Array[String] = [
	PIECE_FLAME,
	PIECE_HALO,
	PIECE_SMOKE,
	PIECE_SPARK,
	PIECE_FLAME_PANEL,
	PIECE_FLAME_PANEL_CORE,
	PIECE_HUD_FLAME_BLUE,
	PIECE_HUD_FLAME_RED,
	PIECE_DISH,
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
const DISH_WIDTH := 128
const DISH_HEIGHT := 46
# 접시 앞 입술 하이라이트 한가운데(거의 흰색, 불투명). 폴백 레일의 평면 판이 같은
# 배치 안에서 정점색만으로 칠해지도록 UV 를 여기에 고정한다.
const DISH_FLAT_UV := Vector2(0.5, 0.605)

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

# HUD 불꽃 3자세(끝 기울기, 최대폭 배율, 끝 높이 배율, 곁불 쪽 +1/-1).
# 프레임 0 이 정지 자세다. 난수 없음 — 게임플레이 RNG 와 무관하다.
const HUD_FLAME_FRAME_SHAPE: Array = [
	[0.05, 1.00, 1.00, 1.0],
	[0.14, 1.04, 1.05, -1.0],
	[-0.09, 0.96, 0.96, 1.0],
]
# HUD 불꽃은 셀 안에서 밑동을 높이 잡는다(0.16). 밑동 아래 구간은 접시에 비치는 발치 빛이
# 차지한다. 드로어의 쿼드 수학은 여전히 FLAME_BODY_HEIGHT_RATIO 로 셀 크기만 정하고,
# 본체가 셀의 어느 구간을 채우는지는 이 두 값이 정한다.
const HUD_FLAME_BASE_V := 0.16
const HUD_FLAME_BODY_HEIGHT_RATIO := 0.76
# 실루엣 = 물방울 몸통 + 그것을 감싼 얇은 화염 겹(사용자 결정 9/20: "물방울 기반에 약간의
# 화염이 감싼 느낌"). 몸통은 밑이 둥글고 t≈0.30 에서 가장 넓으며 t≈0.80 에서 둥글게 모인다.
# 화염 겹은 몸통보다 조금 넓고 끝(t=1)까지 가늘게 올라가며 한쪽에 작은 곁불이 붙는다.
const HUD_FLAME_PEAK_HALF_WIDTH := 0.56
const HUD_FLAME_BULGE_T := 0.30
const HUD_FLAME_DROP_TOP_T := 0.74
const HUD_FLAME_WRAP_SCALE := 1.14
const HUD_FLAME_WRAP_PAD := 0.07
const HUD_FLAME_WRAP_ALPHA := 0.90
# 발치 빛: 밑동을 중심으로 접시 위에 퍼지는 타원(u 반경, t 반경, 최대 세기).
const HUD_FLAME_FOOT_GLOW_RX := 0.62
const HUD_FLAME_FOOT_GLOW_RY := 0.15
const HUD_FLAME_FOOT_GLOW := 0.62
# 편색 램프: 가장자리 → 중간 → 심지 하이라이트, 그리고 부드러운 바깥 글로우.
# 가장자리도 어둡지 않게 잡아 검은 띠 위에서 불꽃 폭이 그대로 읽힌다(어두운 윤곽선 금지).
const HUD_FLAME_BLUE_EDGE := Color(0.10, 0.32, 0.96)
const HUD_FLAME_BLUE_MID := Color(0.38, 0.70, 1.00)
const HUD_FLAME_BLUE_CORE := Color(0.93, 0.98, 1.00)
const HUD_FLAME_BLUE_GLOW := Color(0.26, 0.50, 1.00)
const HUD_FLAME_RED_EDGE := Color(0.80, 0.22, 0.05)
const HUD_FLAME_RED_MID := Color(0.98, 0.56, 0.12)
const HUD_FLAME_RED_CORE := Color(1.00, 0.93, 0.66)
const HUD_FLAME_RED_GLOW := Color(0.95, 0.36, 0.08)
# 글로우 두께(u 단위)와 최대 알파. 네온이 아니라 좁고 옅은 번짐이다.
const HUD_FLAME_GLOW_WIDTH := 0.14
const HUD_FLAME_GLOW_ALPHA := 0.24
# 접시 도자기 색. 흰 계열이라 드로어 정점색(불빛 반사·꺼짐)이 곱셈으로 얹힌다.
# 참고 이미지의 올리브빛 회색 등잔 접시. 켜진 자리 정점색이 곱셈이라 이보다 밝아지지 않는다.
const DISH_RIM_LIGHT := Color(0.80, 0.80, 0.70)
const DISH_INNER_LIGHT := Color(0.60, 0.60, 0.52)
const DISH_INNER_DARK := Color(0.36, 0.36, 0.31)
const DISH_BODY_LIGHT := Color(0.66, 0.66, 0.57)
const DISH_BODY_DARK := Color(0.26, 0.26, 0.22)
const DISH_SHADOW_ALPHA := 0.55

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
# 푸른 도깨비불이라 보라 무혼 구슬과 한눈에 갈린다. 히트 반경은 배치 1 소유이고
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
		PIECE_DISH:
			return Vector2i(DISH_WIDTH, DISH_HEIGHT)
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
		PIECE_DISH:
			_bake_dish_row(image, y)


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


# 상단 미니판 줄 전용 컬러 불꽃(편색이 텍스처에 구워진다). 셀 크기는 `flame` 과
# 같아서 드로어의 쿼드 수학이 그대로 맞는다(크기·간격 불변). 실루엣은 밑동이 둥글고
# 낮은 곳에서 통통하게 부풀어 끝이 둥글게 죄는 나뭇잎꼴이다(등잔 불). 색은 가장자리
# (편색) → 중간 → 심지(옅은 백색, 아래 1/3 에 크게)로 바뀌고, 바깥에 넓고 옅은 글로우가
# 한 겹, 밑동 아래에는 접시에 비치는 발치 빛이 한 겹 있다. 배틀 캔버스에 ADD 가 없으므로
# 글로우도 MIX 알파로 낸다(GRT-065 비해당).
static func _bake_hud_flame_row(
	image: Image, y: int, edge: Color, mid: Color, core_color: Color, glow_color: Color
) -> void:
	var v: float = 1.0 - (float(y) + 0.5) / float(FLAME_CELL)
	var foot_color: Color = glow_color.lerp(core_color, 0.45)
	for frame in range(FLAME_FRAMES):
		var shape: Array = HUD_FLAME_FRAME_SHAPE[frame]
		for cx in range(FLAME_CELL):
			var u: float = (float(cx) + 0.5) / float(FLAME_CELL) * 2.0 - 1.0
			var f: Vector4 = _hud_flame_field(u, v, float(shape[0]), float(shape[1]), float(shape[2]), float(shape[3]))
			var body: float = f.x
			var core: float = f.z
			var glow: float = f.w
			var foot: float = HUD_FLAME_FOOT_GLOW * exp(-(pow(u / HUD_FLAME_FOOT_GLOW_RX, 2.0) + pow(((v - HUD_FLAME_BASE_V) / HUD_FLAME_BODY_HEIGHT_RATIO + 0.04) / HUD_FLAME_FOOT_GLOW_RY, 2.0)) * 2.0)
			# 겹은 아래부터 발치 빛 → 바깥 글로우 → 본체 순으로 straight-alpha "over" 합성한다.
			# 최대값 선택이 아니라 합성이라 본체 윤곽에 어두운 점선이 남지 않는다.
			var pixel := Color(foot_color.r, foot_color.g, foot_color.b, foot)
			pixel = _over(Color(glow_color.r, glow_color.g, glow_color.b, glow * HUD_FLAME_GLOW_ALPHA), pixel)
			if body > 0.0:
				# 화염 겹(drop=0)은 가장자리 편색, 물방울 몸통(drop>0)은 중간색→심지색.
				var drop: float = f.y
				var ramp: Color = edge.lerp(mid, clampf(0.15 + 0.85 * pow(drop, 0.6), 0.0, 1.0))
				ramp = ramp.lerp(core_color, core)
				pixel = _over(Color(ramp.r, ramp.g, ramp.b, body), pixel)
			# 셀 가장자리 페더(회전 쿼드에서 사각 테두리 금지).
			var edge_fade: float = clampf(min(1.0 - absf(u), min(v, 1.0 - v)) / 0.05, 0.0, 1.0)
			pixel.a = clampf(pixel.a * edge_fade, 0.0, 1.0)
			if pixel.a <= 0.0:
				pixel = Color(1.0, 1.0, 1.0, 0.0)
			image.set_pixel(frame * FLAME_CELL + cx, y, pixel)


# straight-alpha "over" 합성(top 이 bottom 위).
static func _over(top: Color, bottom: Color) -> Color:
	var a: float = top.a + bottom.a * (1.0 - top.a)
	if a <= 0.0:
		return Color(1.0, 1.0, 1.0, 0.0)
	var r: float = (top.r * top.a + bottom.r * bottom.a * (1.0 - top.a)) / a
	var g: float = (top.g * top.a + bottom.g * bottom.a * (1.0 - top.a)) / a
	var b: float = (top.b * top.a + bottom.b * bottom.a * (1.0 - top.a)) / a
	return Color(r, g, b, a)


# 불꽃 장(場): x = 채움 알파(몸통 1, 화염 겹은 바깥으로 옅어짐), y = 물방울 몸통 안쪽 정도
# (0 = 화염 겹, 1 = 몸통 깊숙이), z = 심지 세기(0~1), w = 바깥 글로우(0~1).
static func _hud_flame_field(
	u: float, v: float, lean: float, width_mult: float, tip_height: float, lick_side: float
) -> Vector4:
	var t: float = (v - HUD_FLAME_BASE_V) / max(0.001, HUD_FLAME_BODY_HEIGHT_RATIO)
	var fill := 0.0
	var drop := 0.0
	var core := 0.0
	var outer_dist := 9.0
	var bulge: float = HUD_FLAME_BULGE_T
	# 밑동 아래로 둥근 밑면이 이만큼(t 단위) 더 내려간다.
	var foot_depth := 0.14
	if t >= -foot_depth and t <= 1.02:
		var ct: float = clampf(t, 0.0, 1.0)
		var peak: float = HUD_FLAME_PEAK_HALF_WIDTH * width_mult
		# 물방울 몸통: 밑은 반타원, 볼록 위는 둥글게 모여 DROP_TOP 에서 끝난다. 거의 곧게 선다.
		var drop_axis: float = lean * 0.35 * pow(ct, 1.5)
		var drop_hw := 0.0
		if t < bulge:
			var down: float = (bulge - t) / (bulge + foot_depth)
			drop_hw = peak * sqrt(maxf(0.0, 1.0 - down * down))
		elif ct < HUD_FLAME_DROP_TOP_T:
			var up: float = (ct - bulge) / (HUD_FLAME_DROP_TOP_T - bulge)
			drop_hw = peak * pow(maxf(0.0, 1.0 - pow(up, 1.7)), 0.75)
		var drop_dist: float = absf(u - drop_axis) - drop_hw
		# 화염 겹: 몸통보다 조금 넓고, 끝(t=1)까지 가늘게 올라가며 기울고 살짝 휜다.
		var axis: float = lean * pow(ct, 1.5) + 0.05 * sin(ct * 2.6) * ct
		var wrap_hw := 0.0
		if t < bulge:
			var down: float = (bulge - t) / (bulge + foot_depth + 0.04)
			wrap_hw = (peak * HUD_FLAME_WRAP_SCALE + HUD_FLAME_WRAP_PAD) * sqrt(maxf(0.0, 1.0 - down * down))
		else:
			var fall: float = clampf((ct - bulge) / ((1.0 - bulge) * tip_height), 0.0, 1.0)
			wrap_hw = (peak * HUD_FLAME_WRAP_SCALE + HUD_FLAME_WRAP_PAD) * pow(maxf(0.0, 1.0 - pow(fall, 1.5)), 0.9)
		var wrap_dist: float = absf(u - axis) - wrap_hw
		# 곁불: 한쪽 옆구리에서 갈라져 올라가는 작은 불길(화염 겹의 일부).
		var lt: float = (ct - 0.42) / 0.36
		if lt >= 0.0 and lt <= 1.0:
			var lick_axis: float = axis + lick_side * (wrap_hw * 0.55 + 0.16 * lt)
			var lick_w: float = 0.13 * sin(PI * pow(lt, 0.7))
			wrap_dist = minf(wrap_dist, absf(u - lick_axis) - lick_w)
		outer_dist = wrap_dist
		if drop_dist < 0.0 and drop_hw > 0.0:
			fill = 1.0
			drop = clampf(-drop_dist / max(0.02, drop_hw * 0.45), 0.0, 1.0)
			# 심지: 몸통 아래 1/3 에 앉은 큰 달걀꼴 하이라이트.
			var core_w: float = drop_hw * 0.70
			var cu: float = (u - drop_axis * 0.8) / max(0.02, core_w)
			var cv: float = (ct - 0.30) / 0.40
			var c_in: float = clampf(1.0 - (cu * cu + cv * cv), 0.0, 1.0)
			core = pow(c_in, 0.7)
		elif wrap_dist < 0.0:
			# 화염 겹: 몸통 가장자리에서 진하고 바깥으로 갈수록 옅어진다.
			var band: float = maxf(0.02, wrap_hw - maxf(0.0, drop_hw))
			var toward: float = clampf(-wrap_dist / band, 0.0, 1.0)
			fill = HUD_FLAME_WRAP_ALPHA * pow(toward, 0.55)
	# 좁고 옅은 바깥 글로우: 화염 겹 윤곽에서 HUD_FLAME_GLOW_WIDTH 안쪽으로 감쇠. 안쪽은 1 로
	# 채워 페더 밑에 빈 고리가 생기지 않게 한다(본체가 위에 합성된다).
	var glow := 0.0
	if outer_dist < HUD_FLAME_GLOW_WIDTH * 2.4:
		var g: float = maxf(0.0, outer_dist) / HUD_FLAME_GLOW_WIDTH
		glow = exp(-g * g * 1.6)
	return Vector4(fill, drop, core, glow)


# 등잔 접시 1장. 위에서 조금 내려다본 얕은 도자기 그릇: 뒤쪽 안벽은 어둡고 앞 입술은
# 밝은 하이라이트, 바깥 몸통은 위→아래로 어두워지며 양옆이 둥글게 죈다. 접시 아래에
# 부드러운 접지 그림자가 한 겹 있다. 닫힌 선 윤곽 없음, 가장자리는 전부 페더.
static func _bake_dish_row(image: Image, y: int) -> void:
	var v: float = (float(y) + 0.5) / float(DISH_HEIGHT)
	var rim_cy := 0.33
	var rim_rx := 0.94
	var rim_ry := 0.22
	var body_ry := 0.54
	var feather: float = 1.4 / float(DISH_HEIGHT)
	for cx in range(DISH_WIDTH):
		var u: float = (float(cx) + 0.5) / float(DISH_WIDTH) * 2.0 - 1.0
		var ux: float = u / rim_rx
		var rim_e: float = ux * ux + pow((v - rim_cy) / rim_ry, 2.0)
		var body_e: float = ux * ux + pow((v - rim_cy) / body_ry, 2.0)
		var pixel := Color(1.0, 1.0, 1.0, 0.0)
		if rim_e <= 1.0:
			# 안벽: 뒤(위)는 어둡고 앞(아래)로 올수록 밝다.
			var depth: float = clampf((v - (rim_cy - rim_ry)) / (2.0 * rim_ry), 0.0, 1.0)
			var inner: Color = DISH_INNER_DARK.lerp(DISH_INNER_LIGHT, pow(depth, 0.85))
			# 입술: 타원 가장자리 띠. 앞 입술이 뒤 입술보다 밝다.
			var band: float = clampf((rim_e - 0.74) / 0.26, 0.0, 1.0)
			var front: float = 0.30 + 0.70 * clampf((v - rim_cy) / rim_ry + 0.5, 0.0, 1.0)
			inner = inner.lerp(DISH_RIM_LIGHT, pow(band, 1.8) * front)
			var alpha: float = clampf((1.0 - sqrt(rim_e)) * rim_ry / feather, 0.0, 1.0)
			if v > rim_cy:
				alpha = 1.0
			pixel = Color(inner.r, inner.g, inner.b, alpha)
		elif v > rim_cy and body_e <= 1.0:
			# 바깥 몸통: 위→아래 어두워지고 양옆은 둥글게 죈다.
			var drop: float = clampf((v - rim_cy) / body_ry, 0.0, 1.0)
			var body: Color = DISH_BODY_LIGHT.lerp(DISH_BODY_DARK, pow(drop, 1.1))
			var side: float = 0.72 + 0.28 * (1.0 - ux * ux)
			body = Color(body.r * side, body.g * side, body.b * side)
			var alpha: float = clampf((1.0 - sqrt(body_e)) * body_ry / feather, 0.0, 1.0)
			pixel = Color(body.r, body.g, body.b, alpha)
		else:
			# 접지 그림자: 접시 바닥 아래 납작한 타원.
			var sx: float = u / 0.90
			var sy: float = (v - 0.90) / 0.11
			var shade: float = clampf(1.0 - (sx * sx + sy * sy), 0.0, 1.0)
			if shade > 0.0:
				pixel = Color(0.0, 0.0, 0.0, DISH_SHADOW_ALPHA * pow(shade, 1.2))
		# 셀 가장자리 페더.
		var edge_fade: float = clampf(min(1.0 - absf(u), min(v, 1.0 - v)) / 0.03, 0.0, 1.0)
		pixel.a = clampf(pixel.a * edge_fade, 0.0, 1.0)
		if pixel.a <= 0.0:
			pixel = Color(1.0, 1.0, 1.0, 0.0)
		image.set_pixel(cx, y, pixel)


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
