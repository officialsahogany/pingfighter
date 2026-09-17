extends RefCounted

# 스테이지2 정글 신전 바닥(실플레이 15차, 2026-09-17 "스테이지2도 그려줘"): 1층·3층과 같이 부팅 프리웜 때 실제 전장 폭으로
# 한 번 굽는 절차 텍스처 한 장. 옛 비트맵(stage2_center_field_flat_imagegen_v1, 어두운 사이버 판 + 늘어난 얼굴)은 바닥으로
# 쓰지 않는다. 무늬는 1층(박석 엇갈림)·3층(50 정사각 목탄)과 다르게: 75px 큰 이끼 낀 신전 돌판을 곧게 깔고, 판마다 결정적
# 이끼 톤(6장 중 2장 이끼·1장 그늘) + 위/왼쪽 1px 빛·아래/오른쪽 1px 그늘의 얕은 모서리 + 줄눈 1px. 경기장 표시선(초록
# 중앙선·악어 원)은 렌더러가 매 프레임 그리므로 여기엔 없다. 캐시는 렌더러 인스턴스 소유(정적 캐시는 종료 시 잔존 RED).
const TILE_SIZE := 75
const MAX_FLOOR_TEXTURE_CACHE_ENTRIES := 4

# 어두운 청록 돌 + 이끼. 1층(따뜻한 회갈색)·3층(중성 목탄)과 구분되는 정글 톤.
const STONE_BASE := Color(31.0 / 255.0, 41.0 / 255.0, 35.0 / 255.0, 1.0)
const STONE_MOSS := Color(36.0 / 255.0, 54.0 / 255.0, 38.0 / 255.0, 1.0)
const STONE_SHADED := Color(26.0 / 255.0, 35.0 / 255.0, 31.0 / 255.0, 1.0)
const STONE_GROUT := Color(17.0 / 255.0, 24.0 / 255.0, 21.0 / 255.0, 1.0)
const BEVEL_LIGHT_BLEND := 0.18
const BEVEL_SHADOW_BLEND := 0.35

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


# 격자 시작 x: 폭이 75 의 배수가 아니면 남는 조각을 좌우로 반씩 나눠 대칭으로 맞춘다(1334 → 29px, 760 → 5px).
static func grid_origin_x(width: int) -> int:
	@warning_ignore("integer_division")
	return int((width % TILE_SIZE) / 2)


func build_floor_image(width: int, height: int) -> Image:
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(STONE_BASE)
	_bake_temple_slabs(image, width, height)
	return image


static func slab_tone(column: int, row: int) -> Color:
	var wear := posmod(column * 31 + row * 19 + (column * row) % 5, 6)
	if wear == 0 or wear == 4:
		return STONE_MOSS
	if wear == 2:
		return STONE_SHADED
	return STONE_BASE


static func _bake_temple_slabs(image: Image, width: int, height: int) -> void:
	var origin_x := grid_origin_x(width)
	var start_x := origin_x - TILE_SIZE if origin_x > 0 else 0
	# 세로도 대칭: 750 = 10 × 75 라 조각이 없지만 다른 높이는 같은 규칙으로 가운데 맞춘다.
	var origin_y := grid_origin_x(height)
	var start_y := origin_y - TILE_SIZE if origin_y > 0 else 0
	for x in range(start_x, width, TILE_SIZE):
		for y in range(start_y, height, TILE_SIZE):
			var left := maxi(0, x)
			var top := maxi(0, y)
			var slab_width := mini(x + TILE_SIZE, width) - left
			var slab_height := mini(y + TILE_SIZE, height) - top
			if slab_width <= 0 or slab_height <= 0:
				continue
			@warning_ignore("integer_division")
			var column := int((x - start_x) / TILE_SIZE)
			@warning_ignore("integer_division")
			var row := int((y - start_y) / TILE_SIZE)
			var tone := slab_tone(column, row)
			if tone != STONE_BASE:
				image.fill_rect(Rect2i(left, top, slab_width, slab_height), tone)
			# 얕은 모서리: 위·왼쪽은 빛, 아래·오른쪽은 그늘(줄눈 안쪽 1px).
			var light := tone.lerp(Color.WHITE, BEVEL_LIGHT_BLEND)
			light.a = 1.0
			var shadow := tone.lerp(Color.BLACK, BEVEL_SHADOW_BLEND)
			shadow.a = 1.0
			if slab_width > 4 and slab_height > 4:
				if y >= 0:
					image.fill_rect(Rect2i(left + 1, y + 1, slab_width - 2, 1), light)
				if x >= 0:
					image.fill_rect(Rect2i(x + 1, top + 1, 1, slab_height - 2), light)
				if y + TILE_SIZE <= height:
					image.fill_rect(Rect2i(left + 1, y + TILE_SIZE - 2, slab_width - 2, 1), shadow)
				if x + TILE_SIZE <= width:
					image.fill_rect(Rect2i(x + TILE_SIZE - 2, top + 1, 1, slab_height - 2), shadow)
			# 줄눈: 판 사각의 네 변(화면 밖 변은 생략).
			if y >= 0:
				image.fill_rect(Rect2i(left, y, slab_width, 1), STONE_GROUT)
			if y + TILE_SIZE <= height:
				image.fill_rect(Rect2i(left, y + TILE_SIZE - 1, slab_width, 1), STONE_GROUT)
			if x >= 0:
				image.fill_rect(Rect2i(x, top, 1, slab_height), STONE_GROUT)
			if x + TILE_SIZE <= width:
				image.fill_rect(Rect2i(x + TILE_SIZE - 1, top, 1, slab_height), STONE_GROUT)
