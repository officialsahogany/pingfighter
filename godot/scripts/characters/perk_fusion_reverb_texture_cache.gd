extends RefCounted

# 상승무공 「잔향」(reverb) 절차 텍스처 조각 캐시.
#
# imagegen 에셋 없이 부팅/스테이지 진입 프리웜에서 한 번만 굽는(Image.set_pixel)
# 정적 조각들이다. 움직임은 전부 셰이더(perk_fusion_reverb_wave) + GPUParticles2D +
# Tween + 스트레치 쿼드가 만든다.
#
# 규약
# - 모든 조각은 투명 여백 + 페더 마스크를 갖는다(회전/스트레치 쿼드에서 사각 테두리 금지).
# - 전 조각이 ADD 겹이므로 가운데가 찬 밝은 RGB 로 굽는다(GRT-047). 색상은 정점 색
#   (청록 → 금빛)으로 입히므로 조각 자체는 백색에 가깝게 굽되 r 채널을 죽이지 않는다
#   (금빛 틴트가 살아야 한다).
# - 닫힌 둘레를 "선"으로 긋지 않는다. 띠·판·꼬리는 전부 채움이고 가장자리는 안개다.
# - GRT-003: get_texture() 는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리만 한다.
# - 로딩 페이싱: 큰 조각은 행 밴드로 쪼개 스텝당 MAX_PIXELS_PER_STEP 픽셀 이하만 굽는다.

const PIECE_ROLES: Array[String] = [
	"echo_plate",
	"wave_disc",
	"ripple_ring",
	"mote",
	"spark",
]

const MAX_PIXELS_PER_STEP := 6144

const ECHO_PLATE_WIDTH := 128
const ECHO_PLATE_HEIGHT := 64
const WAVE_DISC_SIZE := 128
const RIPPLE_RING_SIZE := 128
const MOTE_SIZE := 32
const SPARK_SIZE := 16

# 잔향 팔레트: 청록(첫 잔상) -> 금빛(식은 여운) -> 백열(코어). 조각은 백색 기반.
const REVERB_CYAN := Color(0.36, 0.96, 1.0, 1.0)
const REVERB_GOLD := Color(1.0, 0.80, 0.24, 1.0)
const REVERB_CORE := Color(0.96, 1.0, 1.0, 1.0)
const REVERB_MIST := Color(0.80, 0.94, 1.0, 1.0)

static var _textures: Dictionary = {}
static var _prewarmed := false
static var _pending_role := ""
static var _pending_image: Image = null
static var _pending_row := 0


static func prewarm() -> void:
	while not prewarm_step():
		pass


# 한 스텝은 최대 MAX_PIXELS_PER_STEP 픽셀만 굽는다. 아직 남았으면 false.
static func prewarm_step() -> bool:
	if _prewarmed:
		return true
	if _pending_image == null:
		_pending_role = _next_pending_role()
		if _pending_role == "":
			_prewarmed = true
			return true
		_pending_image = _create_image(_pending_role)
		_pending_row = 0
	var width := _pending_image.get_width()
	var height := _pending_image.get_height()
	var rows_per_step := maxi(1, MAX_PIXELS_PER_STEP / maxi(1, width))
	var end_row := mini(height, _pending_row + rows_per_step)
	_fill_rows(_pending_role, _pending_image, _pending_row, end_row)
	_pending_row = end_row
	if _pending_row >= height:
		_pending_image.generate_mipmaps()
		_textures[_pending_role] = ImageTexture.create_from_image(_pending_image)
		_pending_role = ""
		_pending_image = null
		_pending_row = 0
	return false


static func is_prewarmed() -> bool:
	return _prewarmed


static func reset_for_test() -> void:
	_textures.clear()
	_prewarmed = false
	_pending_role = ""
	_pending_image = null
	_pending_row = 0


# 캐시 조회 전용(GRT-003). 프리웜 전에는 null.
static func get_texture(role: String) -> Texture2D:
	var cached: Variant = _textures.get(role, null)
	if cached is Texture2D:
		return cached
	return null


static func has_all_pieces() -> bool:
	for role: String in PIECE_ROLES:
		if not (_textures.get(role, null) is Texture2D):
			return false
	return true


static func get_piece_count() -> int:
	var count := 0
	for role: String in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			count += 1
	return count


static func total_baked_pixels() -> int:
	return (
		ECHO_PLATE_WIDTH * ECHO_PLATE_HEIGHT
		+ WAVE_DISC_SIZE * WAVE_DISC_SIZE
		+ RIPPLE_RING_SIZE * RIPPLE_RING_SIZE
		+ MOTE_SIZE * MOTE_SIZE
		+ SPARK_SIZE * SPARK_SIZE
	)


# 조각별 행 밴드 스텝 수의 합(씰이 사다리 길이를 검증한다).
static func expected_prewarm_steps() -> int:
	var steps := 0
	for role: String in PIECE_ROLES:
		var piece_size := _piece_size(role)
		var rows_per_step := maxi(1, MAX_PIXELS_PER_STEP / maxi(1, piece_size.x))
		steps += int(ceilf(float(piece_size.y) / float(rows_per_step)))
	return steps


static func _next_pending_role() -> String:
	for role: String in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			continue
		return role
	return ""


static func _piece_size(role: String) -> Vector2i:
	match role:
		"echo_plate":
			return Vector2i(ECHO_PLATE_WIDTH, ECHO_PLATE_HEIGHT)
		"wave_disc":
			return Vector2i(WAVE_DISC_SIZE, WAVE_DISC_SIZE)
		"ripple_ring":
			return Vector2i(RIPPLE_RING_SIZE, RIPPLE_RING_SIZE)
		"mote":
			return Vector2i(MOTE_SIZE, MOTE_SIZE)
		"spark":
			return Vector2i(SPARK_SIZE, SPARK_SIZE)
	return Vector2i.ZERO


static func _create_image(role: String) -> Image:
	var piece_size := _piece_size(role)
	var image := Image.create(piece_size.x, piece_size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	return image


static func _fill_rows(role: String, image: Image, y_start: int, y_end: int) -> void:
	match role:
		"echo_plate":
			_fill_echo_plate_rows(image, y_start, y_end)
		"wave_disc":
			_fill_wave_disc_rows(image, y_start, y_end)
		"ripple_ring":
			_fill_ripple_ring_rows(image, y_start, y_end)
		"mote":
			_fill_mote_rows(image, y_start, y_end)
		"spark":
			_fill_spark_rows(image, y_start, y_end)


# ---------------------------------------------------------------------------
# 공용 헬퍼
# ---------------------------------------------------------------------------

static func _hash22(p: Vector2) -> Vector2:
	var q := Vector2(
		p.dot(Vector2(127.1, 311.7)),
		p.dot(Vector2(269.5, 183.3))
	)
	var s := Vector2(sin(q.x) * 43758.5453, sin(q.y) * 43758.5453)
	return Vector2(-1.0 + 2.0 * (s.x - floorf(s.x)), -1.0 + 2.0 * (s.y - floorf(s.y)))


static func _vnoise(p: Vector2) -> float:
	var i := p.floor()
	var f := p - i
	var u := f * f * (Vector2(3.0, 3.0) - 2.0 * f)
	var a := _hash22(i).dot(f)
	var b := _hash22(i + Vector2(1.0, 0.0)).dot(f - Vector2(1.0, 0.0))
	var c := _hash22(i + Vector2(0.0, 1.0)).dot(f - Vector2(0.0, 1.0))
	var d := _hash22(i + Vector2(1.0, 1.0)).dot(f - Vector2(1.0, 1.0))
	return lerpf(lerpf(a, b, u.x), lerpf(c, d, u.x), u.y)


# 채움 띠: 반지름 밴드 안쪽은 1, 가장자리는 페더로 0. 선이 아니라 두께 있는 띠다.
static func _band(distance: float, inner: float, outer: float, feather: float) -> float:
	var rise := smoothstep(inner - feather, inner + feather, distance)
	var fall := 1.0 - smoothstep(outer - feather, outer + feather, distance)
	return clampf(minf(rise, fall), 0.0, 1.0)


static func _blend_light(base: Color, add_color: Color, weight: float) -> Color:
	if weight <= 0.0:
		return base
	var w := clampf(weight, 0.0, 1.0)
	return Color(
		minf(1.0, base.r + add_color.r * w),
		minf(1.0, base.g + add_color.g * w),
		minf(1.0, base.b + add_color.b * w),
		clampf(maxf(base.a, w), 0.0, 1.0)
	)


# ---------------------------------------------------------------------------
# 잔상 판(ADD): 패들 실루엣이 빛으로 찍힌 캡슐. 가운데가 차고 가장자리는 안개처럼
# 풀린다. 길이 방향으로 공기가 울리는 가는 결(横 스트리크)을 넣는다.
# ---------------------------------------------------------------------------

static func _fill_echo_plate_rows(image: Image, y_start: int, y_end: int) -> void:
	var half_w := float(ECHO_PLATE_WIDTH) * 0.5
	var half_h := float(ECHO_PLATE_HEIGHT) * 0.5
	for y in range(y_start, y_end):
		for x in range(ECHO_PLATE_WIDTH):
			# q 는 세로 반높이를 1 로 보는 좌표(가로는 -2..2).
			var q := Vector2((float(x) + 0.5 - half_w) / half_h, (float(y) + 0.5 - half_h) / half_h)
			var capsule_axis := Vector2(maxf(absf(q.x) - 1.02, 0.0), q.y)
			var distance := capsule_axis.length() - 0.66
			var mist := 1.0 - smoothstep(-0.50, 0.24, distance)
			if mist <= 0.003:
				continue
			var core := 1.0 - smoothstep(-0.70, -0.06, distance)
			# 길이 방향 결: 소리가 울리는 층. 세로 주기 + 미세 노이즈.
			var ripple_grain := 0.5 + 0.5 * sin(q.y * 17.0 + 1.6 * _vnoise(Vector2(q.x * 2.4, q.y * 3.0)))
			var grain := 0.82 + 0.18 * ripple_grain
			var pixel := Color(0.0, 0.0, 0.0, 0.0)
			pixel = _blend_light(pixel, REVERB_MIST, mist * 0.58 * grain)
			pixel = _blend_light(pixel, REVERB_CORE, core * 0.92)
			pixel.a = clampf(mist * 0.82 + core * 0.18, 0.0, 1.0)
			image.set_pixel(x, y, pixel)


# ---------------------------------------------------------------------------
# 음파 원반(ADD): 셰이더 파문 밴드가 올라타는 방사 봉투. 가운데가 찬 밝은 원반.
# ---------------------------------------------------------------------------

static func _fill_wave_disc_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(WAVE_DISC_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(WAVE_DISC_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var radius := p.length()
			if radius > 1.0:
				continue
			var falloff := pow(clampf(1.0 - radius, 0.0, 1.0), 1.55)
			var core := pow(clampf(1.0 - radius * 2.2, 0.0, 1.0), 1.4)
			var color := REVERB_MIST.lerp(REVERB_CORE, clampf(core * 0.9 + falloff * 0.25, 0.0, 1.0))
			color.a = clampf(falloff * 0.90 + core * 0.30, 0.0, 1.0)
			if color.a <= 0.002:
				continue
			image.set_pixel(x, y, color)


# ---------------------------------------------------------------------------
# 충격 파문(ADD): 발동 순간 바깥으로 터지는 두께 있는 띠. 링을 선으로 긋지 않고
# 안쪽 안개 + 밴드 채움 + 밝은 밴드 코어로 굽는다.
# ---------------------------------------------------------------------------

static func _fill_ripple_ring_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(RIPPLE_RING_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(RIPPLE_RING_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var radius := p.length()
			if radius > 1.0:
				continue
			var band := _band(radius, 0.58, 0.86, 0.09)
			var band_core := 1.0 - smoothstep(0.0, 0.10, absf(radius - 0.72))
			var inner_haze := (1.0 - smoothstep(0.18, 0.66, radius)) * 0.16
			var pixel := Color(0.0, 0.0, 0.0, 0.0)
			pixel = _blend_light(pixel, REVERB_MIST, band * 0.70 + inner_haze)
			pixel = _blend_light(pixel, REVERB_CORE, band_core * 0.85)
			if pixel.a <= 0.003:
				continue
			pixel.a = clampf((band * 0.78 + band_core * 0.22 + inner_haze) * (1.0 - smoothstep(0.92, 1.0, radius)), 0.0, 1.0)
			image.set_pixel(x, y, pixel)


# ---------------------------------------------------------------------------
# 빛점(ADD): 머리가 밝고 짧은 꼬리가 아래로 흐르는 물방울. 파티클은
# particle_flag_align_y 로 속도 방향에 꼬리를 맞춘다.
# ---------------------------------------------------------------------------

static func _fill_mote_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(MOTE_SIZE) * 0.5
	var head := Vector2(0.0, -0.42)
	for y in range(y_start, y_end):
		for x in range(MOTE_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var head_glow := 1.0 - smoothstep(0.0, 0.40, p.distance_to(head))
			var tail_t := clampf((p.y - head.y) / 1.30, 0.0, 1.0)
			var tail_width := 0.30 * pow(1.0 - tail_t, 0.85) + 0.02
			var tail := 0.0
			if p.y >= head.y and p.y <= 0.92:
				tail = (1.0 - smoothstep(tail_width * 0.55, tail_width, absf(p.x))) * pow(1.0 - tail_t, 1.2)
			var alpha := clampf(maxf(head_glow, tail * 0.78), 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var color := REVERB_MIST.lerp(REVERB_CORE, clampf(head_glow * 1.2, 0.0, 1.0))
			color.a = alpha
			image.set_pixel(x, y, color)


# ---------------------------------------------------------------------------
# 빛가루(ADD): 4각 별 모양 작은 스파클. 발동 순간 흩날린다.
# ---------------------------------------------------------------------------

static func _fill_spark_rows(image: Image, y_start: int, y_end: int) -> void:
	var half := float(SPARK_SIZE) * 0.5
	for y in range(y_start, y_end):
		for x in range(SPARK_SIZE):
			var p := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var arm_a := 1.0 - smoothstep(0.0, 1.0, absf(p.x) * 3.2 + absf(p.y) * 0.95)
			var arm_b := 1.0 - smoothstep(0.0, 1.0, absf(p.y) * 3.2 + absf(p.x) * 0.95)
			var glow := pow(clampf(1.0 - p.length() * 1.25, 0.0, 1.0), 2.0)
			var alpha := clampf(maxf(maxf(arm_a, arm_b), glow), 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var color := REVERB_MIST.lerp(REVERB_CORE, clampf(glow * 1.5, 0.0, 1.0))
			color.a = alpha
			image.set_pixel(x, y, color)
