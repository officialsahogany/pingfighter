extends RefCounted

# 스테이지2 정글 바닥(실플레이 15차, 2026-09-17 "너무 난잡하고 깔끔하지 못함, 단색으로 깔끔하게"): 무늬·얼룩·돌·낙엽 없이
# 어두운 정글 초록 단색 한 장. 1층·3층과 같은 프리웜 텍스처 파이프라인(운영 폭으로 한 번 굽고 1:1 로 그림, 풀블리드
# 세로 띠는 가장자리 rows 뒤집기)은 유지하되 내용은 단색이라 베이크가 사실상 fill 한 번이다. 경기장 표시선(초록 중앙선·
# 악어 원)은 렌더러가 매 프레임 그린다. 캐시는 렌더러 인스턴스 소유(정적 캐시는 종료 시 잔존 RED).
const MAX_FLOOR_TEXTURE_CACHE_ENTRIES := 4

# 어두운 정글 초록 단색. 악어 얼굴(38,96,40)·중앙선(18,220,117)보다 충분히 어둡고, 1층(따뜻한 회갈색)·3층(중성 목탄)과
# 구분된다.
const FLOOR_COLOR := Color(30.0 / 255.0, 52.0 / 255.0, 36.0 / 255.0, 1.0)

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
	var image := Image.create(width, height, false, Image.FORMAT_RGBA8)
	image.fill(FLOOR_COLOR)
	return image
