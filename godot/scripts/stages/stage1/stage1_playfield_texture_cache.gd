extends RefCounted

# 스테이지1 관아 마당 바닥(실플레이 14차, 2026-09-17): 3층(stage3_playfield_texture_cache)과 같은 방식으로 부팅 프리웜 때
# 한 번 굽는 절차 텍스처. 매 프레임은 텍스처 한 장. 3층과 달리 실제 전장 폭(풀블리드 1334 / 레거시·모바일 760)으로 구워
# 거울 스트립 이음새(760 = 15칸 + 10px 조각이 거울에서 20px 가는 칸이 되는 것)가 없고, 격자는 좌우 대칭으로 가운데 맞춘다.
# 옛 비트맵(araul_flat_v2) + 무드·먹·사이버 그레이드 겹은 쓰지 않는다: 50px 판석 격자 + 줄눈 + 마모 하이라이트 + 놋쇠
# 경기장 표시선(중앙선은 원 밖에서만, 원 r=88, 중심점)을 이미지에 직접 새긴다. 캐시는 3층처럼 렌더러 인스턴스가 소유하고
# (정적 캐시는 종료 시 리소스 잔존 RED), 착지 인트로의 경기장 미리보기는 레지스트리 비생성 조회로 같은 텍스처를 받는다.
const TILE_SIZE := 50
const STADIUM_CIRCLE_RADIUS := 88.0
const STADIUM_LINE_HALF_WIDTH := 1.5
const STADIUM_CENTER_DOT_RADIUS := 4.0
const MAX_FLOOR_TEXTURE_CACHE_ENTRIES := 4
const WORN_HIGHLIGHT_BLEND := 0.72

# 따뜻한 화강암 회갈색. 3층(35,33,30 중성 목탄)보다 한 단 밝고 붉은 기가 돈다.
const STONE_BASE := Color(50.0 / 255.0, 46.0 / 255.0, 42.0 / 255.0, 1.0)
const STONE_ALTERNATE := Color(61.0 / 255.0, 56.0 / 255.0, 51.0 / 255.0, 1.0)
const STONE_SHADED := Color(45.0 / 255.0, 41.0 / 255.0, 38.0 / 255.0, 1.0)
const STONE_GROUT := Color(37.0 / 255.0, 34.0 / 255.0, 31.0 / 255.0, 1.0)
const LINE_BRASS := Color(176.0 / 255.0, 150.0 / 255.0, 98.0 / 255.0, 1.0)
const LINE_SHADOW := Color(22.0 / 255.0, 20.0 / 255.0, 17.0 / 255.0, 1.0)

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


# 비생성 조회: 프리웜이 구웠는지 확인하는 씰·인트로용. 없으면 null (굽지 않는다).
func peek_floor_texture(width: int, height: int) -> Texture2D:
	var cached: Variant = _floor_texture_cache.get("%d:%d" % [maxi(1, width), maxi(1, height)], null)
	return cached if cached is Texture2D else null


func clear() -> void:
	_floor_texture_cache.clear()


func get_snapshot() -> Dictionary:
	return {"floor_textures": _floor_texture_cache.size(), "keys": _floor_texture_cache.keys()}


# 격자 시작 x: 폭이 50 의 배수가 아니면 남는 조각을 좌우로 반씩 나눠 대칭으로 맞춘다(1334 → 17px, 760 → 5px).
static func grid_origin_x(width: int) -> int:
	@warning_ignore("integer_division")
	return int((width % TILE_SIZE) / 2)


func build_floor_image(width: int, height: int) -> Image:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(STONE_BASE)
	_bake_flagstones(image, width, height)
	_bake_stadium_marks(image, width, height)
	return image


static func _bake_flagstones(image: Image, width: int, height: int) -> void:
	var worn_highlight := STONE_BASE.lerp(STONE_ALTERNATE, WORN_HIGHLIGHT_BLEND)
	worn_highlight.a = 1.0
	var origin_x := grid_origin_x(width)
	var start_x := origin_x - TILE_SIZE if origin_x > 0 else 0
	for x in range(start_x, width, TILE_SIZE):
		for y in range(0, height, TILE_SIZE):
			var left := maxi(0, x)
			var tile_width := mini(x + TILE_SIZE, width) - left
			var tile_height := mini(TILE_SIZE, height - y)
			if tile_width <= 0 or tile_height <= 0:
				continue
			@warning_ignore("integer_division")
			var tile_column := int((x - start_x) / TILE_SIZE)
			@warning_ignore("integer_division")
			var tile_row := int(y / TILE_SIZE)
			# 결정적 마모 변주: 곱 항을 섞어 3층의 사선 리듬 없이 판석 6장 중 1장이 밝고 1장이 살짝 어둡다.
			var wear := posmod(tile_column * 37 + tile_row * 23 + (tile_column * tile_row) % 7, 6)
			if wear == 0:
				image.fill_rect(Rect2i(left, y, tile_width, tile_height), STONE_ALTERNATE)
			elif wear == 3:
				image.fill_rect(Rect2i(left, y, tile_width, tile_height), STONE_SHADED)
			image.fill_rect(Rect2i(left, y, tile_width, 1), STONE_GROUT)
			image.fill_rect(Rect2i(left, y + tile_height - 1, tile_width, 1), STONE_GROUT)
			if x >= 0:
				image.fill_rect(Rect2i(x, y, 1, tile_height), STONE_GROUT)
			if x + TILE_SIZE <= width:
				image.fill_rect(Rect2i(x + TILE_SIZE - 1, y, 1, tile_height), STONE_GROUT)
			if tile_width > 4 and tile_height > 4:
				image.fill_rect(Rect2i(left + 2, y + 2, tile_width - 4, 1), worn_highlight)


# 놋쇠 경기장 표시선. 원 안은 비워 두고(3층처럼 중앙선이 원에서 끊긴다) 아래쪽 1px 그림자로 바닥에 박힌 듯 보이게 한다.
static func _bake_stadium_marks(image: Image, width: int, height: int) -> void:
	var center := Vector2(float(width) * 0.5, float(height) * 0.5)
	var line_top := int(floor(center.y - STADIUM_LINE_HALF_WIDTH))
	var line_rows := int(round(STADIUM_LINE_HALF_WIDTH * 2.0))
	var circle_left := int(floor(center.x - STADIUM_CIRCLE_RADIUS))
	var circle_right := int(ceil(center.x + STADIUM_CIRCLE_RADIUS))
	if line_top >= 0 and line_top + line_rows < height:
		_bake_shadow_row(image, 0, circle_left, line_top + line_rows)
		_bake_shadow_row(image, circle_right, width, line_top + line_rows)
		image.fill_rect(Rect2i(0, line_top, maxi(0, circle_left), line_rows), LINE_BRASS)
		image.fill_rect(Rect2i(circle_right, line_top, maxi(0, width - circle_right), line_rows), LINE_BRASS)
	_bake_ring(image, center + Vector2(0.0, 1.0), STADIUM_CIRCLE_RADIUS, STADIUM_LINE_HALF_WIDTH, LINE_SHADOW, 0.55)
	_bake_ring(image, center, STADIUM_CIRCLE_RADIUS, STADIUM_LINE_HALF_WIDTH, LINE_BRASS, 1.0)
	_bake_disc(image, center + Vector2(0.0, 1.0), STADIUM_CENTER_DOT_RADIUS, LINE_SHADOW, 0.55)
	_bake_disc(image, center, STADIUM_CENTER_DOT_RADIUS, LINE_BRASS, 1.0)


static func _bake_shadow_row(image: Image, x_start: int, x_end: int, y: int) -> void:
	if y < 0 or y >= image.get_height():
		return
	for x in range(maxi(0, x_start), mini(image.get_width(), x_end)):
		var shadow := image.get_pixel(x, y).lerp(LINE_SHADOW, 0.55)
		shadow.a = 1.0
		image.set_pixel(x, y, shadow)


# 안티에일리어스 원환: |dist − radius| 가 half_width 안이면 채우고 그 바깥 1px 는 덮임 비율로 섞는다.
static func _bake_ring(image: Image, center: Vector2, radius: float, half_width: float, color: Color, strength: float) -> void:
	var reach := radius + half_width + 1.5
	var x0 := maxi(0, int(floor(center.x - reach)))
	var x1 := mini(image.get_width() - 1, int(ceil(center.x + reach)))
	var y0 := maxi(0, int(floor(center.y - reach)))
	var y1 := mini(image.get_height() - 1, int(ceil(center.y + reach)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dist := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			var coverage := clampf(half_width + 0.5 - absf(dist - radius), 0.0, 1.0) * strength
			if coverage <= 0.0:
				continue
			var blended := image.get_pixel(x, y).lerp(color, coverage)
			blended.a = 1.0
			image.set_pixel(x, y, blended)


static func _bake_disc(image: Image, center: Vector2, radius: float, color: Color, strength: float) -> void:
	var reach := radius + 1.5
	var x0 := maxi(0, int(floor(center.x - reach)))
	var x1 := mini(image.get_width() - 1, int(ceil(center.x + reach)))
	var y0 := maxi(0, int(floor(center.y - reach)))
	var y1 := mini(image.get_height() - 1, int(ceil(center.y + reach)))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dist := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			var coverage := clampf(radius + 0.5 - dist, 0.0, 1.0) * strength
			if coverage <= 0.0:
				continue
			var blended := image.get_pixel(x, y).lerp(color, coverage)
			blended.a = 1.0
			image.set_pixel(x, y, blended)
