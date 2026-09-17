extends RefCounted

# 스테이지2 정글 바닥(실플레이 15차, 2026-09-17 "체크무늬가 아니라 좀 더 정글 느낌으로"): 1층·3층과 같이 부팅 프리웜 때
# 실제 전장 폭으로 한 번 굽는 절차 텍스처 한 장. 격자 없이 흙바닥 위에 이끼·풀 얼룩(저주파 노이즈를 3차 보간으로 키운
# 부드러운 얼룩 두 겹), 이끼 낀 돌 몇 개, 낙엽, 뿌리 몇 가닥을 결정적 시드로 흩뿌린다. 경기장 표시선(초록 중앙선·악어 원)은
# 렌더러가 매 프레임 그리므로 여기엔 없다. 캐시는 렌더러 인스턴스 소유(정적 캐시는 종료 시 잔존 RED).
# 연출 난수 = 독립 RandomNumberGenerator(고정 시드). 전역 게임플레이 RNG 를 건드리지 않는다.
const MAX_FLOOR_TEXTURE_CACHE_ENTRIES := 4
const NOISE_SEED := 20260917
const MOSS_NOISE_CELLS := Vector2i(22, 12)
const GRAIN_NOISE_CELLS := Vector2i(64, 36)
# 얼룩 합성은 1/4 해상도에서 하고(블렌드 1M → 63k 픽셀) 한 번만 키운다: 1334×750 기준 150ms → 십수 ms.
const GROUND_DOWNSCALE := 4
const STONE_COUNT_PER_760 := 14
const LEAF_COUNT_PER_760 := 70
const ROOT_COUNT_PER_760 := 4

# 어두운 흙 + 이끼·풀 초록. 1층(따뜻한 회갈색)·3층(중성 목탄)과 구분되는 정글 톤.
const SOIL_BASE := Color(37.0 / 255.0, 42.0 / 255.0, 28.0 / 255.0, 1.0)
const MOSS_DARK := Color(30.0 / 255.0, 52.0 / 255.0, 34.0 / 255.0, 1.0)
const MOSS_LIGHT := Color(52.0 / 255.0, 78.0 / 255.0, 38.0 / 255.0, 1.0)
const GRASS := Color(64.0 / 255.0, 92.0 / 255.0, 42.0 / 255.0, 1.0)
const STONE := Color(66.0 / 255.0, 70.0 / 255.0, 62.0 / 255.0, 1.0)
const STONE_LIT := Color(88.0 / 255.0, 92.0 / 255.0, 82.0 / 255.0, 1.0)
const STONE_EDGE := Color(24.0 / 255.0, 30.0 / 255.0, 24.0 / 255.0, 1.0)
const LEAF_GREEN := Color(74.0 / 255.0, 104.0 / 255.0, 44.0 / 255.0, 1.0)
const LEAF_BROWN := Color(96.0 / 255.0, 74.0 / 255.0, 36.0 / 255.0, 1.0)
const ROOT := Color(46.0 / 255.0, 38.0 / 255.0, 24.0 / 255.0, 1.0)

var _floor_texture_cache: Dictionary = {}


func get_floor_texture(width: int, height: int) -> Texture2D:
	var safe_width := maxi(1, width)
	var safe_height := maxi(1, height)
	var cache_key := "%d:%d" % [safe_width, safe_height]
	var cached: Variant = _floor_texture_cache.get(cache_key, null)
	if cached is Texture2D:
		return cached
	var texture := ImageTexture.create_from_image(build_floor_image(safe_width, safe_height))
	if _floor_texture_cache.size() >= MAX_FLOOR_TEXTURE_CACHE_ENTRIES:
		_floor_texture_cache.clear()
	_floor_texture_cache[cache_key] = texture
	return texture


# 비생성 조회: 프리웜이 구웠는지 확인하는 씰·QA 용. 없으면 null (굽지 않는다).
func peek_floor_texture(width: int, height: int) -> Texture2D:
	var cached: Variant = _floor_texture_cache.get("%d:%d" % [maxi(1, width), maxi(1, height)], null)
	return cached if cached is Texture2D else null


func clear() -> void:
	_floor_texture_cache.clear()


func get_snapshot() -> Dictionary:
	return {"floor_textures": _floor_texture_cache.size(), "keys": _floor_texture_cache.keys()}


func build_floor_image(width: int, height: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var ground := Image.create(maxi(1, int(ceil(float(width) / GROUND_DOWNSCALE))), maxi(1, int(ceil(float(height) / GROUND_DOWNSCALE))), false, Image.FORMAT_RGBA8)
	ground.fill(SOIL_BASE)
	_blend_noise_layer(ground, rng, MOSS_NOISE_CELLS, [MOSS_DARK, MOSS_LIGHT, GRASS], 0.0, 0.85)
	_blend_noise_layer(ground, rng, GRAIN_NOISE_CELLS, [MOSS_DARK, SOIL_BASE, MOSS_LIGHT], 0.0, 0.28)
	# 얼룩은 1/4 판에서 이미 3차 보간으로 부드러우므로 마지막 4배 확대는 선형(1334×750 기준 3차 71ms → 선형 13ms).
	ground.resize(width, height, Image.INTERPOLATE_BILINEAR)
	var image := ground
	for root in root_specs(width, height):
		_bake_root(image, root)
	for stone in stone_specs(width, height):
		_bake_stone(image, stone)
	for leaf in leaf_specs(width, height):
		_bake_leaf(image, leaf)
	return image


# 저주파 노이즈 얼룩: 작은 무작위 셀 이미지를 3차 보간으로 전장 크기로 키워(엔진 네이티브, 빠름) 알파 블렌드한다.
# 셀마다 색은 팔레트에서 고르고 알파는 [alpha_min, alpha_max] → 부드러운 이끼·풀 얼룩.
static func _blend_noise_layer(image: Image, rng: RandomNumberGenerator, cells: Vector2i, palette: Array, alpha_min: float, alpha_max: float) -> void:
	var noise := Image.create(cells.x, cells.y, false, Image.FORMAT_RGBA8)
	for y in range(cells.y):
		for x in range(cells.x):
			var color: Color = palette[rng.randi_range(0, palette.size() - 1)]
			color.a = rng.randf_range(alpha_min, alpha_max)
			noise.set_pixel(x, y, color)
	noise.resize(image.get_width(), image.get_height(), Image.INTERPOLATE_CUBIC)
	image.blend_rect(noise, Rect2i(0, 0, image.get_width(), image.get_height()), Vector2i.ZERO)


# 배치는 폭에 비례해 개수를 늘리고(760 기준 상수), 결정적 시드라 같은 폭이면 항상 같은 자리.
static func _density_count(base_per_760: int, width: int) -> int:
	return maxi(1, int(round(float(base_per_760) * float(width) / 760.0)))


static func stone_specs(width: int, height: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 11
	var stones: Array = []
	var center := Vector2(float(width) * 0.5, float(height) * 0.5)
	for _index in range(_density_count(STONE_COUNT_PER_760, width)):
		var radius := Vector2(rng.randf_range(9.0, 20.0), rng.randf_range(6.0, 13.0))
		var pos := Vector2(rng.randf_range(radius.x + 4.0, float(width) - radius.x - 4.0), rng.randf_range(radius.y + 4.0, float(height) - radius.y - 4.0))
		# 가운데 악어 원(반경 ≈ 110)과 중앙선 근처는 비워 둔다.
		if pos.distance_to(center) < 130.0 or absf(pos.y - center.y) < 26.0:
			pos.y = center.y + (150.0 if pos.y >= center.y else -150.0)
		stones.append({"pos": pos, "radius": radius})
	return stones


static func leaf_specs(width: int, height: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 23
	var leaves: Array = []
	for index in range(_density_count(LEAF_COUNT_PER_760, width)):
		leaves.append({
			"pos": Vector2(rng.randf_range(4.0, float(width) - 4.0), rng.randf_range(4.0, float(height) - 4.0)),
			"length": rng.randf_range(5.0, 9.0),
			"angle": rng.randf_range(0.0, TAU),
			"color": LEAF_BROWN if index % 3 == 0 else LEAF_GREEN,
		})
	return leaves


static func root_specs(width: int, height: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 37
	var roots: Array = []
	for _index in range(_density_count(ROOT_COUNT_PER_760, width)):
		var points := PackedVector2Array()
		var edge := rng.randi_range(0, 3)
		var start := Vector2.ZERO
		match edge:
			0:
				start = Vector2(rng.randf_range(0.0, float(width)), 0.0)
			1:
				start = Vector2(rng.randf_range(0.0, float(width)), float(height))
			2:
				start = Vector2(0.0, rng.randf_range(0.0, float(height)))
			_:
				start = Vector2(float(width), rng.randf_range(0.0, float(height)))
		var current := start
		var angle := (Vector2(float(width) * 0.5, float(height) * 0.5) - start).angle() + rng.randf_range(-0.7, 0.7)
		points.append(current)
		for _segment in range(rng.randi_range(5, 9)):
			angle += rng.randf_range(-0.55, 0.55)
			current += Vector2(cos(angle), sin(angle)) * rng.randf_range(24.0, 44.0)
			points.append(current)
		roots.append({"points": points, "width": rng.randf_range(2.5, 4.5)})
	return roots


static func _bake_stone(image: Image, stone: Dictionary) -> void:
	var pos: Vector2 = stone["pos"]
	var radius: Vector2 = stone["radius"]
	_bake_ellipse(image, pos + Vector2(0.0, 1.5), radius + Vector2(1.5, 1.5), STONE_EDGE, 0.85)
	_bake_ellipse(image, pos, radius, STONE, 1.0)
	_bake_ellipse(image, pos - Vector2(radius.x * 0.18, radius.y * 0.35), radius * Vector2(0.55, 0.4), STONE_LIT, 0.7)
	# 돌 위 이끼 자락(아래쪽 절반에 얇게).
	_bake_ellipse(image, pos + Vector2(radius.x * 0.2, radius.y * 0.45), radius * Vector2(0.5, 0.35), MOSS_LIGHT, 0.55)


static func _bake_leaf(image: Image, leaf: Dictionary) -> void:
	var pos: Vector2 = leaf["pos"]
	var length: float = leaf["length"]
	var angle: float = leaf["angle"]
	var color: Color = leaf["color"]
	# 잎 = 방향을 따라 늘어난 타원 두 개(몸통 + 살짝 어두운 잎맥 쪽).
	var dir := Vector2(cos(angle), sin(angle))
	_bake_rotated_ellipse(image, pos, Vector2(length, length * 0.42), angle, color, 0.9)
	_bake_rotated_ellipse(image, pos + dir * length * 0.15, Vector2(length * 0.55, length * 0.14), angle, color.darkened(0.3), 0.6)


static func _bake_root(image: Image, root: Dictionary) -> void:
	var points: PackedVector2Array = root["points"]
	var width: float = root["width"]
	for index in range(points.size() - 1):
		_bake_segment(image, points[index], points[index + 1], width, ROOT, 0.8)


# 안티에일리어스 타원 채우기: 반경 정규화 거리로 덮임 비율을 구해 섞는다.
static func _bake_ellipse(image: Image, center: Vector2, radius: Vector2, color: Color, strength: float) -> void:
	if radius.x <= 0.0 or radius.y <= 0.0:
		return
	var x0 := maxi(0, int(floor(center.x - radius.x - 1.0)))
	var x1 := mini(image.get_width() - 1, int(ceil(center.x + radius.x + 1.0)))
	var y0 := maxi(0, int(floor(center.y - radius.y - 1.0)))
	var y1 := mini(image.get_height() - 1, int(ceil(center.y + radius.y + 1.0)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2((float(x) + 0.5 - center.x) / radius.x, (float(y) + 0.5 - center.y) / radius.y).length()
			var coverage := clampf((1.0 - d) * minf(radius.x, radius.y) + 0.5, 0.0, 1.0) * strength
			if coverage <= 0.0:
				continue
			var blended := image.get_pixel(x, y).lerp(color, coverage)
			blended.a = 1.0
			image.set_pixel(x, y, blended)


static func _bake_rotated_ellipse(image: Image, center: Vector2, radius: Vector2, angle: float, color: Color, strength: float) -> void:
	var reach := maxf(radius.x, radius.y) + 1.0
	var x0 := maxi(0, int(floor(center.x - reach)))
	var x1 := mini(image.get_width() - 1, int(ceil(center.x + reach)))
	var y0 := maxi(0, int(floor(center.y - reach)))
	var y1 := mini(image.get_height() - 1, int(ceil(center.y + reach)))
	var cos_a := cos(-angle)
	var sin_a := sin(-angle)
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var local := Vector2(float(x) + 0.5, float(y) + 0.5) - center
			var rotated := Vector2(local.x * cos_a - local.y * sin_a, local.x * sin_a + local.y * cos_a)
			var d := Vector2(rotated.x / radius.x, rotated.y / radius.y).length()
			var coverage := clampf((1.0 - d) * minf(radius.x, radius.y) + 0.5, 0.0, 1.0) * strength
			if coverage <= 0.0:
				continue
			var blended := image.get_pixel(x, y).lerp(color, coverage)
			blended.a = 1.0
			image.set_pixel(x, y, blended)


static func _bake_segment(image: Image, from: Vector2, to: Vector2, width: float, color: Color, strength: float) -> void:
	var half := width * 0.5
	var x0 := maxi(0, int(floor(minf(from.x, to.x) - half - 1.0)))
	var x1 := mini(image.get_width() - 1, int(ceil(maxf(from.x, to.x) + half + 1.0)))
	var y0 := maxi(0, int(floor(minf(from.y, to.y) - half - 1.0)))
	var y1 := mini(image.get_height() - 1, int(ceil(maxf(from.y, to.y) + half + 1.0)))
	if x1 < x0 or y1 < y0:
		return
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var point := Vector2(float(x) + 0.5, float(y) + 0.5)
			var dist := Geometry2D.get_closest_point_to_segment(point, from, to).distance_to(point)
			var coverage := clampf(half + 0.5 - dist, 0.0, 1.0) * strength
			if coverage <= 0.0:
				continue
			var blended := image.get_pixel(x, y).lerp(color, coverage)
			blended.a = 1.0
			image.set_pixel(x, y, blended)
