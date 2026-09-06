extends RefCounted

# 세린 선풍각(shadow_step) 활주 반경 락온 표식의 절차 텍스처 조각 캐시.
#
# imagegen 에셋 없이 부팅/로드아웃 프리웜에서 한 번만 굽는 정적 조각이다. 움직임은
# 전부 드로어 쪽 쿼드 스케일·회전·틴트가 만든다(재베이크 0).
#
# 규약
# - 모든 조각은 RGB 흰색 + 알파 마스크다. 색(자주/금박/옥빛)은 드로어가 정점 컬러로
#   곱한다 — 같은 조각 하나로 자주→금박 전이를 만든다.
# - 닫힌 둘레를 "선"으로 긋지 않는다(feedback_godot_vfx_no_cheap_stroke_outlines).
#   원환은 붓 압력·건필 결·먹 번짐·이중 랩이 겹친 채움이고 가장자리는 전부 페더다.
# - 조각은 회전 쿼드로 그려지므로 사각 테두리가 남지 않게 r > 1.0 을 완전히 비운다.
# - 조각은 40~700px 로 축소/확대되어 그려지므로 밉맵을 생성한다.
# - GRT-003: get_texture() 는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리만 한다.
# - 로딩 페이싱: 한 스텝이 통짜로 6만 픽셀을 굽지 않는다. 행 밴드로 쪼개
#   스텝당 MAX_PIXELS_PER_STEP 픽셀 이하만 처리한다.
# - GRT-063: 이 캐시의 부트 소유자는 viper_skill_runtime.prewarm_assets_step() 이다.
#   소유자가 없으면 드로어는 영영 null 을 받아 조용히 아무것도 그리지 않는다.

const PIECE_RING := "ring"
const PIECE_RING_GLOW := "ring_glow"
const PIECE_MARK := "mark"

const PIECE_ROLES: Array[String] = [
	PIECE_RING,
	PIECE_RING_GLOW,
	PIECE_MARK,
]

const MAX_PIXELS_PER_STEP := 6144

const RING_SIZE := 256
const RING_GLOW_SIZE := 128
const MARK_SIZE := 64

# 조각 안에서 원환 획의 중심이 앉는 반지름 비율. 드로어는 이 값으로 쿼드 변을
# 역산한다(원하는 표시 반지름 → 쿼드 한 변 = 반지름 * 2 / RING_RADIUS_RATIO).
const RING_RADIUS_RATIO := 0.74
const RING_GLOW_RADIUS_RATIO := 0.74

const RING_CORE_THICKNESS := 0.052
const RING_SECOND_LAP_OFFSET := 0.062
const RING_SECOND_LAP_THICKNESS := 0.030
const RING_INNER_FILL_ALPHA := 0.08
const RING_GLOW_SIGMA := 0.20

# 먹 번짐 반점: (각도, 반지름 비율, 크기 비율, 진하기). 난수가 아니라 붓끝이
# 튄 자리를 고정으로 박는다 — 게임플레이 RNG 와 무관하고 프레임마다 흔들리지도
# 않는다.
const RING_SPECKLES: Array = [
	[0.42, 0.86, 0.028, 0.55],
	[1.19, 0.62, 0.019, 0.40],
	[2.35, 0.81, 0.024, 0.48],
	[3.02, 0.90, 0.015, 0.34],
	[3.91, 0.66, 0.022, 0.44],
	[4.77, 0.84, 0.017, 0.38],
	[5.51, 0.71, 0.026, 0.50],
	[6.02, 0.88, 0.013, 0.30],
]

static var _textures: Dictionary = {}
static var _prewarmed := false
static var _pending_role := ""
static var _pending_image: Image = null
static var _pending_row := 0
static var _bake_count := 0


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
		var piece_size: int = _piece_size(_pending_role)
		_pending_image = Image.create(piece_size, piece_size, false, Image.FORMAT_RGBA8)
		_pending_row = 0
	var size: int = _pending_image.get_width()
	var rows_per_step: int = maxi(1, MAX_PIXELS_PER_STEP / maxi(1, size))
	var end_row: int = mini(_pending_image.get_height(), _pending_row + rows_per_step)
	while _pending_row < end_row:
		_bake_row(_pending_role, _pending_image, _pending_row, size)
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
		var size: int = _piece_size(role)
		var rows_per_step: int = maxi(1, MAX_PIXELS_PER_STEP / maxi(1, size))
		steps += int(ceil(float(size) / float(rows_per_step)))
	return steps


# 재베이크 감시용 영수증. 반지름이 변해도 이 값이 늘면 드로어가 매 프레임 굽고 있다.
static func get_bake_count() -> int:
	return _bake_count


static func reset_cache_for_test() -> void:
	_textures.clear()
	_prewarmed = false
	_pending_role = ""
	_pending_image = null
	_pending_row = 0
	_bake_count = 0


static func _piece_size(role: String) -> int:
	match role:
		PIECE_RING:
			return RING_SIZE
		PIECE_RING_GLOW:
			return RING_GLOW_SIZE
		PIECE_MARK:
			return MARK_SIZE
	return MARK_SIZE


static func _bake_row(role: String, image: Image, y: int, size: int) -> void:
	var center: float = (float(size) - 1.0) * 0.5
	var max_dist: float = max(1.0, center)
	var dy: float = (float(y) - center) / max_dist
	for x in range(size):
		var dx: float = (float(x) - center) / max_dist
		if role == PIECE_MARK:
			image.set_pixel(x, y, _mark_pixel(dx, dy))
			continue
		var alpha: float = 0.0
		match role:
			PIECE_RING:
				alpha = _ring_alpha(dx, dy)
			PIECE_RING_GLOW:
				alpha = _ring_glow_alpha(dx, dy)
		if alpha <= 0.0:
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.0))
			continue
		image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))


# 먹 붓 원환: 압력으로 굵기가 변하는 본획 + 살짝 안쪽으로 어긋난 두 번째 랩 +
# 건필 결 + 붓끝 반점 + 아주 옅은 안쪽 채움. 전부 채움이고 가장자리는 페더다.
static func _ring_alpha(dx: float, dy: float) -> float:
	var r: float = sqrt(dx * dx + dy * dy)
	if r > 1.0:
		return 0.0
	var theta: float = atan2(dy, dx)

	# 손으로 그은 원: 중심선 자체가 완전한 원이 아니다. 이 흔들림이 "컴퍼스로 그은
	# 테두리"와 "붓으로 돌린 원환"을 가르는 가장 큰 단서다.
	var wobble: float = 0.014 * sin(2.0 * theta + 0.9) + 0.008 * sin(5.0 * theta - 2.2)
	var ring_r: float = RING_RADIUS_RATIO + wobble

	# 붓 압력: 저주파 두 겹으로 굵기를 크게 흔든다(0.36 ~ 1.16).
	var pressure: float = 0.76 + 0.26 * sin(3.0 * theta + 0.7) + 0.14 * sin(7.0 * theta + 2.1)
	# 붓을 뗀 자리: 아래쪽 한 구간에서 획이 얇아지며 겹쳐 끝난다.
	var taper: float = 1.0 - 0.52 * exp(-pow((theta + PI * 0.5) / 0.5, 2.0))
	var thickness: float = RING_CORE_THICKNESS * maxf(0.12, pressure) * taper
	var core_delta: float = absf(r - ring_r)
	var core: float = pow(clampf(1.0 - core_delta / max(0.001, thickness), 0.0, 1.0), 1.35)

	# 두 번째 랩(안쪽): 한 번에 그은 붓이 되돌아오며 남긴 얇은 겹.
	var second_r: float = ring_r - RING_SECOND_LAP_OFFSET * (0.82 + 0.30 * sin(2.0 * theta + 2.6))
	var second_thickness: float = RING_SECOND_LAP_THICKNESS * (0.55 + 0.45 * sin(5.0 * theta - 1.3))
	var second_delta: float = absf(r - second_r)
	var second: float = pow(clampf(1.0 - second_delta / max(0.001, second_thickness), 0.0, 1.0), 1.6)

	# 건필 결: 획을 따라 난 빗살 두 겹. 얕은 결과 깊은 결이 겹쳐 마른 붓 자국을 낸다.
	var bristle: float = (
		0.72
		+ 0.16 * sin(29.0 * theta + 11.0 * r)
		+ 0.12 * sin(61.0 * theta - 4.0 * r + 1.7)
	)
	var stroke: float = clampf(core * bristle + second * 0.58 * bristle, 0.0, 1.0)

	# 먹 번짐 반점.
	var speckle: float = 0.0
	for entry: Array in RING_SPECKLES:
		var s_theta: float = float(entry[0])
		var s_r: float = float(entry[1])
		var s_size: float = float(entry[2])
		var s_alpha: float = float(entry[3])
		var sx: float = cos(s_theta) * s_r
		var sy: float = sin(s_theta) * s_r
		var d: float = sqrt(pow(dx - sx, 2.0) + pow(dy - sy, 2.0))
		speckle = max(speckle, s_alpha * pow(clampf(1.0 - d / max(0.001, s_size), 0.0, 1.0), 1.8))

	# 안쪽 채움 그라디언트(아주 옅게). 원환 안쪽에서만 살고 획에 닿기 전에 죽는다.
	var inner: float = 0.0
	if r < ring_r:
		var inner_t: float = clampf(1.0 - r / max(0.001, ring_r), 0.0, 1.0)
		inner = RING_INNER_FILL_ALPHA * pow(inner_t, 0.85)

	# 바깥 경계 페더: 텍스처 모서리에서 사각 테두리가 보이지 않게 완전히 죽인다.
	var edge_fade: float = clampf((1.0 - r) / 0.06, 0.0, 1.0)
	return clampf(max(stroke, max(speckle, inner)) * edge_fade, 0.0, 1.0)


# 원환 바깥으로 번지는 소프트 글로우. 배틀 캔버스는 단일 _draw 라 드로 단위
# 블렌드 모드가 없어서(ADD 재질은 별도 호스트가 필요) 밝은 색 × 낮은 알파 MIX
# 워시로 낸다. rgb 를 알파로 미리 곱하지 않으므로 GRT-065 의 alpha² 소멸은 없다.
static func _ring_glow_alpha(dx: float, dy: float) -> float:
	var r: float = sqrt(dx * dx + dy * dy)
	if r > 1.0:
		return 0.0
	var delta: float = (r - RING_GLOW_RADIUS_RATIO) / RING_GLOW_SIGMA
	var band: float = exp(-delta * delta)
	# 안쪽으로는 조금 더 흘리고 바깥은 빨리 죽인다.
	if r > RING_GLOW_RADIUS_RATIO:
		band *= 0.72
	var edge_fade: float = clampf((1.0 - r) / 0.14, 0.0, 1.0)
	return clampf(band * 0.58 * edge_fade, 0.0, 1.0)


# 공 위에 찍히는 옥빛 인장. 공을 덮지 않고 공 둘레에 찍힌다 — 가운데를 비워
# 두어야 표식이 공을 가리지 않고 "이 공이 걸렸다"로 읽힌다.
#
# 이 조각만 RGB 를 흰색 하나로 굽지 않는다. 인장 테두리 한 겹은 어두운 먹값으로
# 구워서 정점 컬러(옥빛)를 곱해도 어둡게 남는다 — 표식이 붙는 공은 밝은 구체라
# 전부 밝게 구우면 공 위에서 그대로 씻겨 사라진다.
static func _mark_pixel(dx: float, dy: float) -> Color:
	var r: float = sqrt(dx * dx + dy * dy)
	if r > 1.0:
		return Color(1.0, 1.0, 1.0, 0.0)
	var theta: float = atan2(dy, dx)
	var bright: float = 0.0
	var ink: float = 0.0

	# 인장 본체 고리(옥빛). 공 바깥으로 살짝 벌어진 자리에 앉는다.
	var ring_delta: float = absf(r - 0.66)
	bright = max(bright, 0.96 * pow(clampf(1.0 - ring_delta / 0.075, 0.0, 1.0), 1.3))

	# 고리 안쪽으로 번지는 옅은 옥빛 훈(공 둘레만 물들인다).
	if r < 0.66:
		bright = max(bright, 0.26 * pow(clampf(1.0 - absf(r - 0.52) / 0.28, 0.0, 1.0), 2.0))

	# 사방 획: 고리 바깥으로 뻗는 네 개의 긴 획 + 대각 네 개의 짧은 획.
	for i in range(8):
		var tick_angle: float = float(i) * PI * 0.25
		var angular: float = absf(wrapf(theta - tick_angle, -PI, PI))
		var cardinal: bool = i % 2 == 0
		var half_width: float = 0.16 if cardinal else 0.10
		if angular > half_width:
			continue
		var span_start: float = 0.78 if cardinal else 0.84
		var span_end: float = 1.0 if cardinal else 0.94
		if r < span_start or r > span_end:
			continue
		var across: float = clampf(1.0 - angular / half_width, 0.0, 1.0)
		var along: float = clampf((r - span_start) / 0.06, 0.0, 1.0) * clampf((span_end - r) / 0.06, 0.0, 1.0)
		bright = max(bright, (0.94 if cardinal else 0.66) * pow(across, 1.4) * along)

	# 먹 윤곽 한 겹: 고리와 사방 획 사이를 갈라 밝은 공 위에서도 형태가 선다.
	# 밉맵으로 축소돼 그려지므로 서브픽셀 두께로 두면 그냥 사라진다.
	var contour_delta: float = absf(r - 0.760)
	ink = max(ink, 0.90 * pow(clampf(1.0 - contour_delta / 0.048, 0.0, 1.0), 1.2))

	var edge_fade: float = clampf((1.0 - r) / 0.04, 0.0, 1.0)
	var alpha: float = clampf(max(bright, ink) * edge_fade, 0.0, 1.0)
	if alpha <= 0.0:
		return Color(1.0, 1.0, 1.0, 0.0)
	# 먹이 밝은 획보다 강한 자리는 어두운 값으로 굽는다.
	var value: float = 1.0 if bright >= ink else 0.06
	return Color(value, value, value, alpha)
