extends RefCounted

# Wrap only the approved pixel sheets, during loading/prewarm. CanvasTexture
# supplies nearest sampling per texture without changing other battle art.
const IDLE_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_idle_v2_4x2_160.png"
const LEFT_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_left_v2_4x2_160.png"
const RIGHT_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_right_v2_4x2_160.png"
const ATTACK_LEFT_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_attack_left_v3_4x4_160.png"
const ATTACK_RIGHT_PATH := "res://assets/sprites/smasher/hanmiryang_pixel_attack_right_v4_4x4_160.png"
const IDLE_FRAME_SECONDS := 0.20
const WALK_FRAME_SECONDS := 0.10

static var _nearest_textures: Dictionary = {}


static func is_pixel_path(path: String) -> bool:
	return path == IDLE_PATH or path == LEFT_PATH or path == RIGHT_PATH or path == ATTACK_LEFT_PATH or path == ATTACK_RIGHT_PATH


static func source_path(texture: Texture2D) -> String:
	if texture is CanvasTexture:
		return source_path(texture.diffuse_texture)
	return texture.resource_path if texture != null else ""


static func prepare(path: String, texture: Texture2D) -> Texture2D:
	if texture == null or not is_pixel_path(path) or texture is CanvasTexture:
		return texture
	var cached: CanvasTexture = _nearest_textures.get(path, null)
	if cached != null and cached.diffuse_texture == texture:
		return cached
	var nearest := CanvasTexture.new()
	nearest.diffuse_texture = texture
	nearest.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	nearest.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_nearest_textures[path] = nearest
	return nearest
