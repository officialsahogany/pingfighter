extends RefCounted

# 수호의 샘터 의식 FX 절차 텍스처 조각 캐시.
#
# imagegen 에셋 없이 타워 진입 프리웜에서 한 번만 굽는(Image.set_pixel) 정적
# 조각들이다. 모든 움직임은 셰이더(tower_spring_jade_veil = 옥 결/물비늘,
# tower_spring_soul_current = 영혼 물살) + GPUParticles2D + Tween이 만든다.
#
# 규약
# - 정체성은 옥(祭玉)·물(샘)·영혼(수호령)이다. 차가운 비취에서 샘물 흰빛으로
#   올라가고, 영혼 층만 따뜻한 금빛을 쓴다.
# - 모든 조각은 투명 여백 + 방사(또는 축) 마스크를 갖는다. 회전/확대에서 사각
#   테두리가 드러나면 안 된다.
# - 전 조각 ADD 합성이므로 가운데가 찬 밝은 RGB로 굽는다(GRT-047: 어두운 아트
#   위에서 ADD는 더할 빛이 없다). 샘터 배경은 어두운 청록이라 예산이 특히 얇다.
# - 닫힌 둘레를 긋지 않는다. 띠는 전부 두께 있는 충전 커널이고, 테두리는
#   페더링된 알파 경사다.
# - 투명 픽셀도 실체색으로 굽는다(선형·밉맵 샘플이 검은 테두리를 섞지 않게).
# - GRT-003: get_texture()는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리(조각 하나당 한 스텝)만 한다.

const PIECE_ROLES: Array[String] = [
	"jade_veil",
	"lotus_seal",
	"water_band",
	"ripple_ring",
	"soul_mote",
	"spirit_wisp",
	"jade_shard",
]

const JADE_VEIL_SIZE := 128
const LOTUS_SEAL_SIZE := 128
const WATER_BAND_WIDTH := 128
const WATER_BAND_HEIGHT := 48
const RIPPLE_RING_SIZE := 160
const SOUL_MOTE_SIZE := 32
const SPIRIT_WISP_WIDTH := 32
const SPIRIT_WISP_HEIGHT := 48
const JADE_SHARD_SIZE := 48

# 옥·물·영혼 팔레트. ADD 조각이므로 전부 밝은 쪽으로 굽는다.
const JADE_DEEP := Color(0.10, 0.44, 0.38, 1.0)
const JADE_BODY := Color(0.31, 0.78, 0.64, 1.0)
const JADE_BRIGHT := Color(0.58, 0.95, 0.80, 1.0)
const SPRING_PALE := Color(0.86, 0.99, 0.96, 1.0)
const SOUL_GOLD := Color(1.0, 0.90, 0.60, 1.0)
const SOUL_WHITE := Color(0.98, 1.0, 0.94, 1.0)

static var _textures: Dictionary = {}
static var _prewarmed := false


# 상한이 있는 사다리다. 굽기가 실패하는 역할이 섞여도 호출자를 붙잡지 않는다.
static func prewarm() -> void:
	for _step in range(PIECE_ROLES.size() + 2):
		if prewarm_step():
			return
	push_warning(
		"[GuardianSpringFxTextureCache] prewarm ladder did not converge; "
		+ "the procedural ritual route stays closed"
	)


# 조각 하나를 굽고 아직 남았으면 false. 로딩/진입 스텝 사다리용.
static func prewarm_step() -> bool:
	if _prewarmed:
		return true
	for role in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			continue
		_bake(role)
		return false
	_prewarmed = true
	return true


static func is_prewarmed() -> bool:
	return _prewarmed


static func reset_for_test() -> void:
	_textures.clear()
	_prewarmed = false


# 캐시 조회 전용(GRT-003). 프리웜 전에는 null.
static func get_texture(role: String) -> Texture2D:
	var cached: Variant = _textures.get(role, null)
	if cached is Texture2D:
		return cached
	return null


# 봉인 전용. 생산 경로는 구운 Texture2D 만 쓰지만, 헤드리스 씰이 조각의 실제
# 픽셀(투명 여백 · 충전 코어 · ADD 밝기)을 읽으려면 더미 렌더러를 거치지 않는
# Image 가 필요하다. 프리웜 사다리와 같은 빌더를 그대로 호출한다.
static func build_image_for_test(role: String) -> Image:
	return _build_image(role)


static func get_piece_count() -> int:
	var count := 0
	for role in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			count += 1
	return count


static func total_baked_pixels() -> int:
	return (
		JADE_VEIL_SIZE * JADE_VEIL_SIZE
		+ LOTUS_SEAL_SIZE * LOTUS_SEAL_SIZE
		+ WATER_BAND_WIDTH * WATER_BAND_HEIGHT
		+ RIPPLE_RING_SIZE * RIPPLE_RING_SIZE
		+ SOUL_MOTE_SIZE * SOUL_MOTE_SIZE
		+ SPIRIT_WISP_WIDTH * SPIRIT_WISP_HEIGHT
		+ JADE_SHARD_SIZE * JADE_SHARD_SIZE
	)


static func _bake(role: String) -> void:
	var image := _build_image(role)
	if image == null:
		return
	image.generate_mipmaps()
	_textures[role] = ImageTexture.create_from_image(image)


static func _build_image(role: String) -> Image:
	var image: Image = null
	match role:
		"jade_veil":
			image = _build_jade_veil_image()
		"lotus_seal":
			image = _build_lotus_seal_image()
		"water_band":
			image = _build_water_band_image()
		"ripple_ring":
			image = _build_ripple_ring_image()
		"soul_mote":
			image = _build_soul_mote_image()
		"spirit_wisp":
			image = _build_spirit_wisp_image()
		"jade_shard":
			image = _build_jade_shard_image()
	return image


# ---------------------------------------------------------------------------
# 노이즈 헬퍼 (셰이더의 vnoise와 같은 해시 계열; 베이크 전용)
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


static func _fbm(p: Vector2, octaves: int = 3) -> float:
	var value := 0.0
	var amplitude := 0.5
	var q := p
	for _octave in range(octaves):
		value += amplitude * _vnoise(q)
		q *= 2.0
		amplitude *= 0.5
	return value


static func _soft_kernel(distance: float, radius: float, feather: float) -> float:
	return 1.0 - smoothstep(radius - feather, radius + feather, distance)


# 두께 있는 충전 띠. 선이 아니라 페더링된 밴드다.
static func _band_kernel(distance: float, radius: float, thickness: float, feather: float) -> float:
	return _soft_kernel(absf(distance - radius), thickness, feather)


static func _clear_pixel(image: Image, x: int, y: int, tint: Color) -> void:
	image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, 0.0))


# ---------------------------------------------------------------------------
# 옥 장막 (ADD 베이스 플레이트): 충전 코어 + 옥 몸체 + fbm 결(맥) + 물비늘
# 셰이더가 이 조각을 도메인 워프해서 숨쉬게 만든다.
# ---------------------------------------------------------------------------

static func _build_jade_veil_image() -> Image:
	var size := JADE_VEIL_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var distance := p.length()
			var mask := _soft_kernel(distance, 0.965, 0.05)
			if mask <= 0.0:
				_clear_pixel(image, x, y, JADE_BODY)
				continue
			# 겹1: 샘물 코어 — 가운데가 찬 밝은 빛.
			var core := exp(-distance * distance * 6.4)
			# 겹2: 옥 몸체 — 넓은 필드.
			var body := _soft_kernel(distance, 0.60, 0.36)
			# 겹3: 옥의 결 — fbm 능선(ridge)으로 대리석 맥을 만든다.
			var vein_noise := _fbm(p * 3.1 + Vector2(11.3, 4.7), 4)
			var vein := clampf(1.0 - absf(vein_noise) * 2.6, 0.0, 1.0)
			vein = pow(vein, 2.6)
			# 겹4: 물비늘 — 각도 × 반지름 캐스틱.
			var angle := atan2(p.y, p.x)
			var caustic := 0.5 + 0.5 * sin(angle * 9.0 + distance * 13.0)
			caustic = pow(caustic, 3.2)
			# 겹5: 바깥 헤일로 — 실루엣이 사각으로 끊기지 않게.
			var halo := _soft_kernel(distance, 0.90, 0.30) * 0.22
			var luminance := (
				core * 0.92
				+ body * 0.52
				+ vein * body * 0.44
				+ caustic * body * 0.24
				+ halo
			)
			luminance = clampf(luminance, 0.0, 1.0)
			var col := JADE_DEEP.lerp(JADE_BODY, clampf(luminance * 1.6, 0.0, 1.0))
			col = col.lerp(JADE_BRIGHT, vein * 0.55)
			col = col.lerp(SPRING_PALE, pow(core, 1.5) * 0.86)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, luminance * mask))
	return image


# ---------------------------------------------------------------------------
# 연화 인장 (ADD): 8장 충전 꽃잎 + 두꺼운 내부 띠 + 코어 + 16 테두리 빛점
# 부적/진법 모티프를 선이 아니라 충전 로브로 만든다.
# ---------------------------------------------------------------------------

static func _build_lotus_seal_image() -> Image:
	var size := LOTUS_SEAL_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var distance := p.length()
			var mask := _soft_kernel(distance, 0.97, 0.04)
			if mask <= 0.0:
				_clear_pixel(image, x, y, JADE_BODY)
				continue
			# 겹1: 방사 꽃잎 8장(충전 타원 로브).
			var petal := 0.0
			for petal_index in range(8):
				var petal_angle := TAU * float(petal_index) / 8.0
				var radial := Vector2(cos(petal_angle), sin(petal_angle))
				var tangent := Vector2(-radial.y, radial.x)
				var rel := p - radial * 0.50
				var along := rel.dot(radial) / 0.33
				var across := rel.dot(tangent) / 0.155
				petal = maxf(petal, exp(-(along * along + across * across) * 2.1))
			# 겹2: 안쪽 충전 띠(두께 0.15 — 선이 아니다).
			var inner_band := _band_kernel(distance, 0.30, 0.075, 0.048)
			# 겹3: 중심 코어.
			var core := exp(-distance * distance * 26.0)
			# 겹4: 테두리 빛점 16개.
			var sparks := 0.0
			for spark_index in range(16):
				var spark_angle := TAU * float(spark_index) / 16.0 + 0.196
				var spark_center := Vector2(cos(spark_angle), sin(spark_angle)) * 0.80
				sparks = maxf(sparks, exp(-p.distance_squared_to(spark_center) * 240.0))
			# 겹5: 바닥 광무리.
			var wash := _soft_kernel(distance, 0.72, 0.34) * 0.16
			var luminance := clampf(
				petal * 0.66 + inner_band * 0.58 + core * 0.90 + sparks * 0.82 + wash,
				0.0,
				1.0
			)
			var col := JADE_BODY.lerp(JADE_BRIGHT, petal * 0.72)
			col = col.lerp(SPRING_PALE, inner_band * 0.44)
			col = col.lerp(SOUL_GOLD, sparks * 0.78)
			col = col.lerp(SOUL_WHITE, pow(core, 1.4) * 0.80)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, luminance * mask))
	return image


# ---------------------------------------------------------------------------
# 물살 띠 (ADD, 소울 커런트 셰이더용): 가로 가우시안 프로파일 + 캐스틱 필라멘트
# ---------------------------------------------------------------------------

static func _build_water_band_image() -> Image:
	var width := WATER_BAND_WIDTH
	var height := WATER_BAND_HEIGHT
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var half_height := (float(height) - 1.0) * 0.5
	for y in range(height):
		for x in range(width):
			var u := float(x) / maxf(1.0, float(width) - 1.0)
			var v := (float(y) - half_height) / half_height
			# 겹1: 띠 몸통.
			var body := exp(-v * v * 2.6)
			# 겹2: 갈래 필라멘트 3줄 — 물살이 꼬이는 결.
			var filament := 0.0
			for strand_index in range(3):
				var strand_offset := sin(
					u * TAU * (1.4 + float(strand_index) * 0.62)
					+ float(strand_index) * 2.11
				) * 0.44
				var strand_v := (v - strand_offset) / 0.21
				filament = maxf(filament, exp(-strand_v * strand_v * 1.9))
			# 겹3: 미세 거품 노이즈.
			var foam := clampf(_fbm(Vector2(u * 9.0, v * 2.4), 3) * 1.7 + 0.5, 0.0, 1.0)
			# 양 끝을 페더링해서 잘린 사각 끝을 없앤다.
			var tip := smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.84, u)
			# 몸통이 얇으면 물살이 아니라 전기 아크로 읽힌다. 시트를 먼저 깔고
			# 그 위에 결(필라멘트)을 얹는다.
			var luminance := clampf(
				(body * 0.60 + filament * 0.56 + filament * foam * 0.24) * tip,
				0.0,
				1.0
			)
			var col := JADE_BODY.lerp(SPRING_PALE, filament * 0.80)
			col = col.lerp(SOUL_GOLD, clampf(filament * foam - 0.45, 0.0, 1.0) * 0.55)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, luminance))
	return image


# ---------------------------------------------------------------------------
# 파문 고리 (ADD): 두께 있는 동심 밴드 3겹 + 안쪽 물빛 채움
# ---------------------------------------------------------------------------

static func _build_ripple_ring_image() -> Image:
	var size := RIPPLE_RING_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var distance := p.length()
			var mask := _soft_kernel(distance, 0.97, 0.04)
			if mask <= 0.0:
				_clear_pixel(image, x, y, SPRING_PALE)
				continue
			var angle := atan2(p.y, p.x)
			# 완벽한 원이 아니게 각도별 반지름 굴곡을 준다.
			var wobble := 0.018 * sin(angle * 7.0) + 0.011 * sin(angle * 13.0 + 1.7)
			# 띠는 넓은 물 너울이어야 한다. 얇게 잡으면 확대됐을 때 절차로 그은
			# 둘레선처럼 읽힌다(싸구려 선 금지).
			var outer := _band_kernel(distance, 0.84 + wobble, 0.115, 0.085)
			var middle := _band_kernel(distance, 0.60 + wobble * 0.8, 0.098, 0.076)
			var inner := _band_kernel(distance, 0.36 + wobble * 0.6, 0.082, 0.064)
			# 안쪽 얕은 물빛 채움 — 고리 사이가 비어 보이지 않게.
			var pool := _soft_kernel(distance, 0.56, 0.44) * 0.30
			var luminance := clampf(
				outer * 0.70 + middle * 0.58 + inner * 0.46 + pool,
				0.0,
				1.0
			)
			var col := JADE_BRIGHT.lerp(SPRING_PALE, outer * 0.86 + middle * 0.40)
			col = col.lerp(JADE_BODY, inner * 0.30)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, luminance * mask))
	return image


# ---------------------------------------------------------------------------
# 영혼 티끌 (ADD 파티클): 가우시안 코어 + 4방향 빛살
# ---------------------------------------------------------------------------

static func _build_soul_mote_image() -> Image:
	var size := SOUL_MOTE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var core := exp(-p.length_squared() * 11.0)
			var horizontal := exp(-p.y * p.y * 130.0) * exp(-p.x * p.x * 2.6)
			var vertical := exp(-p.x * p.x * 130.0) * exp(-p.y * p.y * 2.6)
			var luminance := clampf(core + (horizontal + vertical) * 0.42, 0.0, 1.0)
			luminance *= _soft_kernel(p.length(), 0.95, 0.05)
			var col := SOUL_WHITE.lerp(JADE_BRIGHT, 1.0 - core)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, luminance))
	return image


# ---------------------------------------------------------------------------
# 영혼 위습 (ADD 파티클): 아래가 넓고 위로 가늘어지는 물방울 상승 조각
# ---------------------------------------------------------------------------

static func _build_spirit_wisp_image() -> Image:
	var width := SPIRIT_WISP_WIDTH
	var height := SPIRIT_WISP_HEIGHT
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var half_width := (float(width) - 1.0) * 0.5
	var half_height := (float(height) - 1.0) * 0.5
	for y in range(height):
		for x in range(width):
			var px := (float(x) - half_width) / half_width
			var py := (float(y) - half_height) / half_height
			# t: 0 = 꼭대기(가늘다), 1 = 바닥(넓다)
			var t := clampf((py + 1.0) * 0.5, 0.0, 1.0)
			var span := 0.14 + 0.66 * pow(t, 1.35)
			var across := px / maxf(0.001, span)
			var body := exp(-across * across * 2.2)
			var tail := smoothstep(0.0, 0.30, t) * smoothstep(1.0, 0.80, t)
			var core := exp(-across * across * 9.0) * smoothstep(0.02, 0.42, t)
			var luminance := clampf(body * tail * 0.72 + core * tail * 0.52, 0.0, 1.0)
			var col := JADE_BRIGHT.lerp(SPRING_PALE, core)
			col = col.lerp(SOUL_WHITE, pow(1.0 - t, 2.0) * 0.55)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, luminance))
	return image


# ---------------------------------------------------------------------------
# 옥 파편 (ADD 파티클): 길쭉한 마름모 + 밝은 심
# ---------------------------------------------------------------------------

static func _build_jade_shard_image() -> Image:
	var size := JADE_SHARD_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var diamond := 1.0 - (absf(p.x) / 0.30 + absf(p.y) / 0.92)
			var body := clampf(diamond * 2.4, 0.0, 1.0)
			var spine := exp(-p.x * p.x * 90.0) * clampf(1.0 - absf(p.y) / 0.94, 0.0, 1.0)
			var luminance := clampf(body * 0.68 + spine * 0.66, 0.0, 1.0)
			luminance *= _soft_kernel(p.length(), 0.98, 0.04)
			var col := JADE_BODY.lerp(JADE_BRIGHT, body)
			col = col.lerp(SPRING_PALE, spine * 0.72)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, luminance))
	return image
