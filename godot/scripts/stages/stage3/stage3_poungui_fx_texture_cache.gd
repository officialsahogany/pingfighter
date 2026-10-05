extends RefCounted

# 포웅귀(teddy_bear) 스킬 FX 절차 텍스처 조각 캐시.
#
# imagegen 에셋 없이 부팅/스테이지 진입 프리웜에서 한 번만 굽는(Image.set_pixel)
# 정적 텍스처 조각들이다. 모든 움직임은 셰이더(stage3_teddy_skill_fx = MIX 플러시,
# stage3_poungui_spirit_glow = ADD 정령광) + GPUParticles2D + Tween이 만든다.
#
# 규약
# - 모든 조각은 투명 여백 + 방사 마스크를 갖는다(회전/확대에서 사각 테두리 금지,
#   셀 가장자리 알파 0 — 프리뷰 도구가 검사).
# - ADD 조각(정령 불꽃·매듭 고리·심장 코어·소프트 글로우·솜 섬유·바닥 인장)은
#   가운데가 찬 밝은 RGB로 굽는다(GRT-047: 어두운 아트에 ADD는 더할 빛이 없다).
# - MIX 조각(솜뭉치·솜폭뢰·봉제 발·꽃잎)은 실체 색을 직접 굽고, 그늘/림은 셰이더가
#   알파 기울기로 더한다.
# - 조각은 20~40px로 축소되어 그려지는 일이 많으므로 밉맵을 생성한다.
# - GRT-003: get_texture()는 캐시 조회 전용이다(미스 시 굽지 않는다). 베이크는
#   prewarm()/prewarm_step() 사다리(로딩 스텝, 조각 하나당 한 스텝)만 한다.

const PIECE_ROLES: Array[String] = [
	"cotton_puff",
	"cotton_wisp",
	"bomb_core",
	"knot_ring",
	"ghost_flame",
	"plush_paw",
	"heart_core",
	"petal",
	"soft_glow",
	"floor_sigil",
]

const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")

const COTTON_PUFF_SIZE := 96
const COTTON_WISP_SIZE := 32
const BOMB_CORE_SIZE := 96
const KNOT_RING_SIZE := 128
const GHOST_FLAME_WIDTH := 96
const GHOST_FLAME_HEIGHT := 128
const PLUSH_PAW_SIZE := 96
const HEART_CORE_SIZE := 64
const PETAL_SIZE := 32
const SOFT_GLOW_SIZE := 96
const FLOOR_SIGIL_SIZE := 128

const CREAM := Color(1.0, 0.965, 0.93, 1.0)
const CREAM_SHADE := Color(0.95, 0.76, 0.82, 1.0)
const ROSE_COTTON := Color(1.0, 0.74, 0.82, 1.0)
const ROSE_COTTON_SHADE := Color(0.90, 0.40, 0.56, 1.0)
const CRIMSON := Color(0.72, 0.10, 0.22, 1.0)
const BURGUNDY := Color(0.42, 0.05, 0.12, 1.0)
const PLUSH_CRIMSON := Color(0.70, 0.14, 0.24, 1.0)
const PLUSH_PAD := Color(0.86, 0.34, 0.42, 1.0)
const GOLD := Color(0.98, 0.80, 0.36, 1.0)
const GOLD_DARK := Color(0.62, 0.42, 0.12, 1.0)
const PETAL_PINK := Color(1.0, 0.70, 0.83, 1.0)
const PETAL_HIGHLIGHT := Color(1.0, 0.92, 0.95, 1.0)

static var _textures: Dictionary = {}
static var _prewarmed := false
static var _prewarm_detail := "begin"
# 한 조각을 통째로 구우면 70~80ms라(10/05 Vulkan 계측: ghost_flame 81, plush_paw 61) 이 두 조각은
# 로딩 프레임마다 줄 단위로 나눠 굽는다. 결과 이미지는 통째 굽기와 바이트가 같다.
static var _raster_role := ""
static var _raster_row := 0
static var _raster_image: Image = null


static func prewarm() -> void:
	while not prewarm_step():
		pass


# 조각 하나를 굽고 아직 남았으면 false. 로딩 스텝 사다리용.
static func prewarm_step() -> bool:
	if _prewarmed:
		return true
	for role in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			continue
		_prewarm_detail = str(role)
		if _is_row_sliced(role) and LoadingCursor.slicing_enabled():
			_bake_rows_step(role)
			return false
		_bake(role)
		return false
	_prewarmed = true
	return true


static func get_prewarm_debug_label() -> String:
	return _prewarm_detail


static func is_prewarmed() -> bool:
	return _prewarmed


static func reset_for_test() -> void:
	_textures.clear()
	_prewarmed = false
	_raster_role = ""
	_raster_row = 0
	_raster_image = null


# 캐시 조회 전용(GRT-003). 프리웜 전에는 null.
static func get_texture(role: String) -> Texture2D:
	var cached: Variant = _textures.get(role, null)
	if cached is Texture2D:
		return cached
	return null


static func get_piece_count() -> int:
	var count := 0
	for role in PIECE_ROLES:
		if _textures.get(role, null) is Texture2D:
			count += 1
	return count


static func total_baked_pixels() -> int:
	return (
		COTTON_PUFF_SIZE * COTTON_PUFF_SIZE
		+ COTTON_WISP_SIZE * COTTON_WISP_SIZE
		+ BOMB_CORE_SIZE * BOMB_CORE_SIZE
		+ KNOT_RING_SIZE * KNOT_RING_SIZE
		+ GHOST_FLAME_WIDTH * GHOST_FLAME_HEIGHT
		+ PLUSH_PAW_SIZE * PLUSH_PAW_SIZE
		+ HEART_CORE_SIZE * HEART_CORE_SIZE
		+ PETAL_SIZE * PETAL_SIZE
		+ SOFT_GLOW_SIZE * SOFT_GLOW_SIZE
		+ FLOOR_SIGIL_SIZE * FLOOR_SIGIL_SIZE
	)


static func _bake(role: String) -> void:
	var image: Image = null
	match role:
		"cotton_puff":
			image = _build_cotton_puff_image(CREAM, CREAM_SHADE, 0.0)
		"cotton_wisp":
			image = _build_cotton_wisp_image()
		"bomb_core":
			image = _build_bomb_core_image()
		"knot_ring":
			image = _build_knot_ring_image()
		"ghost_flame":
			image = _build_ghost_flame_image()
		"plush_paw":
			image = _build_plush_paw_image()
		"heart_core":
			image = _build_heart_core_image()
		"petal":
			image = _build_petal_image()
		"soft_glow":
			image = _build_soft_glow_image()
		"floor_sigil":
			image = _build_floor_sigil_image()
		_:
			return
	_store(role, image)


static func _store(role: String, image: Image) -> void:
	image.generate_mipmaps()
	_textures[role] = ImageTexture.create_from_image(image)


static func _is_row_sliced(role: String) -> bool:
	return role == "ghost_flame" or role == "plush_paw"


# 줄을 프레임 예산만큼 채우고, 다 채운 다음 호출에서 밉맵·업로드한다(마지막 줄과 한 프레임에 겹치지 않게).
static func _bake_rows_step(role: String) -> void:
	var size := Vector2i(GHOST_FLAME_WIDTH, GHOST_FLAME_HEIGHT) if role == "ghost_flame" else Vector2i(PLUSH_PAW_SIZE, PLUSH_PAW_SIZE)
	if _raster_role != role or _raster_image == null:
		_raster_role = role
		_raster_row = 0
		_raster_image = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	if _raster_row >= size.y:
		_prewarm_detail = "%s.upload" % role
		_store(role, _raster_image)
		_raster_role = ""
		_raster_row = 0
		_raster_image = null
		return
	var row_from := _raster_row
	var deadline := Time.get_ticks_usec() + LoadingCursor.FRAME_BUDGET_USEC
	while _raster_row < size.y and Time.get_ticks_usec() < deadline:
		if role == "ghost_flame":
			_fill_ghost_flame_rows(_raster_image, _raster_row, _raster_row + 1)
		else:
			_fill_plush_paw_rows(_raster_image, _raster_row, _raster_row + 1)
		_raster_row += 1
	_prewarm_detail = "%s.rows_%d_%d" % [role, row_from, _raster_row]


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


# 한지 결: 아주 옅은 섬유 줄무늬(솜/종이 실체감).
static func _hanji_grain(p: Vector2) -> float:
	return 0.5 + 0.5 * sin(p.x * 9.0 + 2.0 * sin(p.y * 7.0)) * sin(p.y * 11.0 + p.x * 3.0)


# ---------------------------------------------------------------------------
# 솜뭉치(면운): 6개 로브 합집합 + 섬유 노이즈 림 + 구운 그늘/하이라이트 (MIX)
# ---------------------------------------------------------------------------

const COTTON_LOBES := [
	Vector3(0.0, -0.20, 0.44),
	Vector3(-0.36, 0.02, 0.38),
	Vector3(0.36, 0.05, 0.38),
	Vector3(-0.16, 0.36, 0.34),
	Vector3(0.18, 0.34, 0.36),
	Vector3(0.0, 0.06, 0.50),
]


static func _cotton_field(p: Vector2, fiber_seed: float) -> Vector2:
	# x = 합집합 알파, y = "높이"(가장 가까운 로브 중심에서의 볼록도, 그늘 계산용)
	var alpha := 0.0
	var height := 0.0
	var fiber := _vnoise(p * 9.0 + Vector2(fiber_seed, fiber_seed * 0.7)) * 0.045
	fiber += _vnoise(p * 21.0 + Vector2(fiber_seed * 1.3, 2.0)) * 0.018
	var angle := atan2(p.y, p.x)
	# 로브마다 섬유질 반지름 굴곡(각도 기반) — 완벽한 원이 아닌 솜 가장자리.
	var fibrous := 1.0 + 0.035 * sin(9.0 * angle + fiber_seed) + 0.02 * sin(17.0 * angle - fiber_seed)
	for lobe_value in COTTON_LOBES:
		var lobe: Vector3 = lobe_value
		var center := Vector2(lobe.x, lobe.y)
		var radius := lobe.z * fibrous + fiber
		var distance := p.distance_to(center)
		var kernel := _soft_kernel(distance, radius, 0.07)
		alpha = maxf(alpha, kernel)
		var dome := clampf(1.0 - distance / maxf(0.001, radius), 0.0, 1.0)
		height = maxf(height, sqrt(dome))
	return Vector2(alpha, height)


static func _build_cotton_puff_image(base: Color, shade: Color, fiber_seed: float) -> Image:
	var size := COTTON_PUFF_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	var light_point := Vector2(-0.30, -0.42)
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			# 방사 마스크: 셀 모서리는 항상 투명.
			# 투명 픽셀도 실체색으로 굽는다(선형·밉맵 샘플이 검은 테두리를 섞지 않게).
			var mask := _soft_kernel(p.length(), 0.93, 0.04)
			if mask <= 0.0:
				image.set_pixel(x, y, Color(base.r, base.g, base.b, 0.0))
				continue
			var field := _cotton_field(p, fiber_seed)
			var alpha := field.x * mask
			if alpha <= 0.002:
				image.set_pixel(x, y, Color(base.r, base.g, base.b, 0.0))
				continue
			var height := field.y
			var light := clampf(1.0 - p.distance_to(light_point) / 1.25, 0.0, 1.0)
			var shading := clampf(height * 0.55 + light * 0.45, 0.0, 1.0)
			var col := shade.lerp(base, pow(shading, 0.75))
			var highlight := pow(light, 3.0) * 0.22 * height
			col = Color(
				minf(1.0, col.r + highlight),
				minf(1.0, col.g + highlight),
				minf(1.0, col.b + highlight),
				1.0
			)
			# 로브 사이 골짜기 미세 그늘 + 한지 결.
			var crevice := 1.0 - smoothstep(0.55, 0.80, height)
			col = col.lerp(shade, crevice * 0.28)
			var grain := 1.0 - 0.04 * _hanji_grain(p * 3.0 + Vector2(fiber_seed, 0.0))
			image.set_pixel(x, y, Color(col.r * grain, col.g * grain, col.b * grain, alpha))
	return image


# ---------------------------------------------------------------------------
# 솜 섬유 위습 (ADD 파티클): 길쭉한 가우시안 흰 빛
# ---------------------------------------------------------------------------

static func _build_cotton_wisp_image() -> Image:
	var size := COTTON_WISP_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var ex := (p.x / 0.92)
			var ey := (p.y / 0.36)
			var alpha := exp(-(ex * ex + ey * ey) * 2.6)
			var core := exp(-(ex * ex * 2.0 + ey * ey) * 4.0)
			alpha = clampf(alpha * 0.9 + core * 0.35, 0.0, 1.0)
			alpha *= _soft_kernel(p.length(), 0.94, 0.05)
			image.set_pixel(x, y, Color(1.0, 0.98, 0.96, alpha))
	return image


# ---------------------------------------------------------------------------
# 솜폭뢰 코어 (MIX): 장미빛 솜뭉치 + 진홍 매듭 십자 띠 + 금방울
# ---------------------------------------------------------------------------

static func _build_bomb_core_image() -> Image:
	var size := BOMB_CORE_SIZE
	var image := _build_cotton_puff_image(ROSE_COTTON, ROSE_COTTON_SHADE, 5.0)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var pixel := image.get_pixel(x, y)
			if pixel.a <= 0.002:
				continue
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			# 두 대각선 매듭 띠(살짝 굽은 리본 느낌으로 노이즈 굴곡).
			var bend := _vnoise(p * 4.0 + Vector2(3.0, 7.0)) * 0.05
			var band_a := absf((p.x - p.y) * 0.7071 + bend)
			var band_b := absf((p.x + p.y) * 0.7071 - bend)
			var band := maxf(
				1.0 - smoothstep(0.075, 0.115, band_a),
				1.0 - smoothstep(0.075, 0.115, band_b)
			)
			# 띠 가장자리 어둡게(꼬임 실 느낌), 중앙은 진홍.
			var band_edge := maxf(
				smoothstep(0.045, 0.075, band_a) * (1.0 - smoothstep(0.075, 0.115, band_a)),
				smoothstep(0.045, 0.075, band_b) * (1.0 - smoothstep(0.075, 0.115, band_b))
			)
			var col := Color(pixel.r, pixel.g, pixel.b, 1.0)
			col = col.lerp(CRIMSON, band * 0.92)
			col = col.lerp(BURGUNDY, band_edge * 0.55)
			# 중앙 금방울.
			var bell_distance := p.distance_to(Vector2(0.0, 0.02))
			var bell := 1.0 - smoothstep(0.11, 0.14, bell_distance)
			if bell > 0.0:
				var bell_light := clampf(1.0 - p.distance_to(Vector2(-0.04, -0.03)) / 0.14, 0.0, 1.0)
				var bell_col := GOLD_DARK.lerp(GOLD, pow(bell_light, 0.8))
				# 방울 아래 좁은 슬릿.
				var slit := 1.0 - smoothstep(0.012, 0.024, absf(p.x)) if p.y > 0.03 and p.y < 0.11 else 0.0
				bell_col = bell_col.lerp(BURGUNDY, slit)
				col = col.lerp(bell_col, bell)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, pixel.a))
	return image


# ---------------------------------------------------------------------------
# 매듭 고리 (ADD): 5개 매듭 융기가 있는 넓은 빛의 리본 고리 + 옅은 중심 광무
# 얇은 폐곡선이 아니라 가운데가 찬 밝은 띠로 굽는다(이펙트=선 금지).
# ---------------------------------------------------------------------------

static func _build_knot_ring_image() -> Image:
	var size := KNOT_RING_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var dist := p.length()
			if dist > 0.96:
				image.set_pixel(x, y, Color(1.0, 0.86, 0.78, 0.0))
				continue
			var angle := atan2(p.y, p.x)
			var knot := 0.5 + 0.5 * cos(angle * 5.0)
			var ring_center := 0.64 + 0.04 * knot
			var ring_width := 0.24 + 0.07 * pow(knot, 2.0)
			var band := 1.0 - smoothstep(ring_width * 0.30, ring_width, absf(dist - ring_center))
			var core := 1.0 - smoothstep(0.0, ring_width * 0.55, absf(dist - ring_center))
			# 매듭 융기마다 작은 방울 광점.
			var nearest_bell := roundf(angle * 5.0 / TAU) * TAU / 5.0
			var bell_pos := Vector2.from_angle(nearest_bell) * (ring_center + 0.03)
			var bell := 1.0 - smoothstep(0.035, 0.085, p.distance_to(bell_pos))
			# 중심 광무: 고리 안쪽이 완전히 비지 않게 옅은 빛을 채운다(GRT-047).
			var haze := pow(clampf(1.0 - dist / ring_center, 0.0, 1.0), 1.4) * 0.22
			var alpha := clampf(band * 0.82 + core * 0.18 + bell * 0.9 + haze, 0.0, 1.0)
			alpha *= _soft_kernel(dist, 0.92, 0.04)
			var brightness := clampf(0.62 + core * 0.38 + bell * 0.5, 0.0, 1.0)
			var col := Color(1.0, 0.86 + 0.14 * bell, 0.78 + 0.22 * bell, 1.0)
			image.set_pixel(x, y, Color(col.r * brightness, col.g * brightness, col.b * brightness, alpha))
	return image


# ---------------------------------------------------------------------------
# 귀화(정령 불꽃) (ADD): 아래 둥글고 위로 갈수록 가늘어지는 혀 모양, 흰 코어→민트 림
# ---------------------------------------------------------------------------

static func _build_ghost_flame_image() -> Image:
	var image := Image.create(GHOST_FLAME_WIDTH, GHOST_FLAME_HEIGHT, false, Image.FORMAT_RGBA8)
	_fill_ghost_flame_rows(image, 0, GHOST_FLAME_HEIGHT)
	return image


static func _fill_ghost_flame_rows(image: Image, y_from: int, y_to: int) -> void:
	var width := GHOST_FLAME_WIDTH
	var height := GHOST_FLAME_HEIGHT
	var half_w := (float(width) - 1.0) * 0.5
	var half_h := (float(height) - 1.0) * 0.5
	for y in range(y_from, y_to):
		for x in range(width):
			# p.y: -1(아래) .. +1(위)
			var p := Vector2((float(x) - half_w) / half_w, -((float(y) - half_h) / half_h))
			var tip := 0.92
			var base_y := -0.55
			var profile := clampf((tip - p.y) / (tip - base_y), 0.0, 1.0)
			var body_width := 0.78 * sqrt(profile) * (1.0 - 0.18 * profile)
			var round_bottom := 1.0 - smoothstep(0.0, 0.38, maxf(0.0, base_y - p.y))
			var edge_noise := _fbm(Vector2(p.x * 2.4, p.y * 1.6) + Vector2(1.7, 4.2)) * 0.13
			var lateral := absf(p.x) + edge_noise
			var alpha := (1.0 - smoothstep(body_width - 0.12, body_width + 0.03, lateral)) * round_bottom
			if p.y > tip:
				alpha = 0.0
			var interior := clampf(1.0 - lateral / maxf(0.05, body_width), 0.0, 1.0)
			var core := pow(interior, 1.6) * (1.0 - smoothstep(-0.55, 0.85, p.y) * 0.55)
			var col := Color(0.60, 1.0, 0.86, 1.0).lerp(Color(1.0, 1.0, 1.0, 1.0), core)
			var brightness := 0.42 + 0.58 * core
			alpha = clampf(alpha * (0.55 + 0.45 * interior), 0.0, 1.0)
			# 셀 가장자리 보호.
			alpha *= (1.0 - smoothstep(0.90, 0.99, absf(p.x))) * (1.0 - smoothstep(0.92, 0.99, absf(p.y)))
			image.set_pixel(x, y, Color(col.r * brightness, col.g * brightness, col.b * brightness, alpha))


# ---------------------------------------------------------------------------
# 봉제 발 (MIX): 큰 패드 + 발가락 4개 + 발톱, 진홍 플러시 + 밝은 살구빛 패드
# ---------------------------------------------------------------------------

static func _build_plush_paw_image() -> Image:
	var image := Image.create(PLUSH_PAW_SIZE, PLUSH_PAW_SIZE, false, Image.FORMAT_RGBA8)
	_fill_plush_paw_rows(image, 0, PLUSH_PAW_SIZE)
	return image


static func _fill_plush_paw_rows(image: Image, y_from: int, y_to: int) -> void:
	var size := PLUSH_PAW_SIZE
	var half := (float(size) - 1.0) * 0.5
	var toe_centers := [
		Vector2(-0.50, -0.26),
		Vector2(-0.19, -0.48),
		Vector2(0.19, -0.48),
		Vector2(0.50, -0.26),
	]
	var claw_dirs := [
		Vector2(-0.62, -0.62),
		Vector2(-0.20, -0.86),
		Vector2(0.20, -0.86),
		Vector2(0.62, -0.62),
	]
	for y in range(y_from, y_to):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var fur := _vnoise(p * 12.0 + Vector2(9.0, 3.0)) * 0.03
			# 발바닥 큰 패드 + 위로 이어지는 팔뚝(셀 안에서 끝난다).
			var pad_d := Vector2(p.x / 0.48, (p.y - 0.16) / 0.40).length()
			var pad := _soft_kernel(pad_d, 1.0 + fur, 0.08)
			var wrist := _soft_kernel(Vector2(p.x / 0.40, (p.y - 0.56) / 0.30).length(), 1.0 + fur, 0.10)
			var body := maxf(pad, wrist)
			var toes := 0.0
			var toe_shade := 0.0
			for toe_value in toe_centers:
				var toe: Vector2 = toe_value
				var toe_kernel := _soft_kernel(p.distance_to(toe), 0.18 + fur, 0.06)
				toes = maxf(toes, toe_kernel)
				toe_shade = maxf(toe_shade, clampf(1.0 - p.distance_to(toe) / 0.18, 0.0, 1.0))
			var claws := 0.0
			for claw_index in range(claw_dirs.size()):
				var claw_dir: Vector2 = (claw_dirs[claw_index] as Vector2).normalized()
				var toe: Vector2 = toe_centers[claw_index]
				var claw_base := toe + claw_dir * 0.13
				var local := p - claw_base
				var along := local.dot(claw_dir)
				var across := absf(local.dot(Vector2(-claw_dir.y, claw_dir.x)))
				var length := 0.20
				var thickness := 0.055 * clampf(1.0 - along / length, 0.0, 1.0)
				if along > -0.02 and along < length:
					claws = maxf(claws, 1.0 - smoothstep(thickness * 0.6, thickness + 0.02, across))
			var alpha := clampf(maxf(body, maxf(toes, claws)), 0.0, 1.0)
			alpha *= _soft_kernel(p.length(), 0.92, 0.04)
			if alpha <= 0.002:
				image.set_pixel(x, y, Color(PLUSH_CRIMSON.r, PLUSH_CRIMSON.g, PLUSH_CRIMSON.b, 0.0))
				continue
			var col := PLUSH_CRIMSON
			# 패드 안쪽 살구빛 젤리 (둥근 하이라이트).
			var pad_inner := _soft_kernel(Vector2(p.x / 0.29, (p.y - 0.18) / 0.23).length(), 1.0, 0.18)
			col = col.lerp(PLUSH_PAD, pad_inner * 0.95)
			# 발가락 안쪽 밝은 젤리.
			col = col.lerp(PLUSH_PAD, pow(toe_shade, 2.2) * 0.85)
			# 실 스티치: 패드 둘레 점선.
			var stitch_ring := absf(Vector2(p.x / 0.48, (p.y - 0.16) / 0.40).length() - 0.86)
			var stitch_dash := 0.5 + 0.5 * sin(atan2(p.y - 0.16, p.x) * 14.0)
			var stitch := (1.0 - smoothstep(0.02, 0.05, stitch_ring)) * (1.0 if stitch_dash >= 0.55 else 0.0)
			col = col.lerp(BURGUNDY, stitch * 0.7)
			# 발톱은 검붉게.
			col = col.lerp(BURGUNDY.lerp(Color(0.18, 0.02, 0.05, 1.0), 0.5), claws * (1.0 - body) * 0.9)
			# 위로 갈수록(팔뚝) 살짝 어둡게 — 몸통에서 뻗어 나온 느낌.
			var arm_shade := smoothstep(0.30, 0.86, p.y) * 0.35
			col = col.lerp(BURGUNDY, arm_shade)
			var grain := 1.0 - 0.03 * _hanji_grain(p * 4.0)
			image.set_pixel(x, y, Color(col.r * grain, col.g * grain, col.b * grain, alpha))


# ---------------------------------------------------------------------------
# 심광 코어 (ADD): 하트 implicit + 가운데가 찬 밝은 램프
# ---------------------------------------------------------------------------

static func _build_heart_core_image() -> Image:
	var size := HEART_CORE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / (half * 0.66), -((float(y) - half) / (half * 0.66)))
			p.y += 0.16
			var base := p.x * p.x + p.y * p.y - 1.0
			var field := base * base * base - p.x * p.x * p.y * p.y * p.y
			var inside := 1.0 - smoothstep(-0.06, 0.10, field)
			var halo := 1.0 - smoothstep(0.02, 0.70, field)
			var q := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var mask := _soft_kernel(q.length(), 0.90, 0.05)
			var alpha := clampf(inside * 0.92 + halo * 0.30, 0.0, 1.0) * mask
			var core := clampf(1.0 - Vector2(q.x, q.y + 0.06).length() / 0.55, 0.0, 1.0)
			var brightness := 0.50 + 0.50 * pow(core, 1.3)
			var col := Color(1.0, 0.50, 0.70, 1.0).lerp(Color(1.0, 0.94, 0.96, 1.0), pow(core, 1.6))
			image.set_pixel(x, y, Color(col.r * brightness, col.g * brightness, col.b * brightness, alpha))
	return image


# ---------------------------------------------------------------------------
# 꽃잎 (MIX/ADD 겸용): 눈물방울 + 흰 하이라이트, 분홍
# ---------------------------------------------------------------------------

static func _build_petal_image() -> Image:
	var size := PETAL_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, -((float(y) - half) / half))
			var profile := clampf((0.88 - p.y) / 1.6, 0.0, 1.0)
			var width := 0.50 * sqrt(profile) * (1.0 - 0.25 * profile)
			var round_bottom := 1.0 - smoothstep(0.0, 0.30, maxf(0.0, -0.60 - p.y))
			var alpha := (1.0 - smoothstep(width - 0.10, width + 0.02, absf(p.x))) * round_bottom
			if p.y > 0.88:
				alpha = 0.0
			alpha *= _soft_kernel(p.length(), 0.92, 0.05)
			var highlight := clampf(1.0 - p.distance_to(Vector2(-0.16, 0.10)) / 0.42, 0.0, 1.0)
			var col := PETAL_PINK.lerp(PETAL_HIGHLIGHT, pow(highlight, 2.0) * 0.8)
			var vein := 1.0 - smoothstep(0.02, 0.05, absf(p.x)) if p.y < 0.5 else 0.0
			col = col.lerp(Color(1.0, 0.55, 0.72, 1.0), vein * 0.5)
			image.set_pixel(x, y, Color(col.r, col.g, col.b, alpha))
	return image


# ---------------------------------------------------------------------------
# 소프트 글로우 (ADD): cos² 폴오프 + 밝은 코어
# ---------------------------------------------------------------------------

static func _build_soft_glow_image() -> Image:
	var size := SOFT_GLOW_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var d := p.length()
			var alpha := 0.0
			if d < 0.96:
				var c := cos((d / 0.96) * PI * 0.5)
				alpha = c * c
			var core := pow(clampf(1.0 - d * 1.6, 0.0, 1.0), 2.0)
			var brightness := 0.62 + 0.38 * core
			alpha = clampf(alpha * 0.85 + core * 0.25, 0.0, 1.0)
			image.set_pixel(x, y, Color(brightness, brightness, brightness, alpha))
	return image


# ---------------------------------------------------------------------------
# 바닥 인장 (ADD): 사혼포옹 영역 바닥의 밝은 타원 광판 + 겹 고리 + 8방 매듭 실.
# 판(plate)이 주인공이고 고리는 장식이다(얇은 원환만으로 읽히지 않게).
# ---------------------------------------------------------------------------

static func _build_floor_sigil_image() -> Image:
	var size := FLOOR_SIGIL_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var p := Vector2((float(x) - half) / half, (float(y) - half) / half)
			var d := p.length()
			if d > 0.94:
				image.set_pixel(x, y, Color(1.0, 0.88, 0.82, 0.0))
				continue
			var angle := atan2(p.y, p.x)
			var plate := pow(clampf(1.0 - d / 0.94, 0.0, 1.0), 1.05) * 0.72
			var outer_ring := 1.0 - smoothstep(0.045, 0.10, absf(d - 0.80))
			var mid_ring := 1.0 - smoothstep(0.030, 0.065, absf(d - 0.56))
			# 8방 매듭 문양: 고리 사이를 잇는 방사 실.
			var spoke := pow(0.5 + 0.5 * cos(angle * 8.0), 18.0) * smoothstep(0.52, 0.60, d) * (1.0 - smoothstep(0.76, 0.84, d))
			var core := pow(clampf(1.0 - d * 2.2, 0.0, 1.0), 2.0) * 0.9
			var alpha := clampf(plate + outer_ring * 0.55 + mid_ring * 0.42 + spoke * 0.45 + core, 0.0, 1.0)
			alpha *= _soft_kernel(d, 0.90, 0.04)
			var brightness := clampf(0.56 + core * 0.44 + outer_ring * 0.30 + mid_ring * 0.22, 0.0, 1.0)
			var col := Color(1.0, 0.88, 0.82, 1.0)
			image.set_pixel(x, y, Color(col.r * brightness, col.g * brightness, col.b * brightness, alpha))
	return image
