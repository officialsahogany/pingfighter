extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const ROOT := "res://assets/sprites/stage4/ure/"
const KEYS := ["idle", "walk_left", "walk_right", "attack", "dash", "victory", "defeat", "stun", "cast", "ring", "lightning", "portrait"]
const BODY_CELL := Vector2(384.0, 512.0)
const BODY_DRAW_SIZE := Vector2(132.0, 176.0)
static var _textures: Dictionary = {}
static var _next := 0


static func path_for(key: String) -> String:
	return ROOT + "ure_%s_autosprite_v1.png" % key


static func prewarm_assets_step() -> bool:
	if _next >= KEYS.size():
		return true
	var key: String = KEYS[_next]
	_textures[key] = Loader.load_imported_texture(path_for(key), "Missing Ure asset: %s", "Failed Ure asset: %s")
	_next += 1
	return false


static func get_texture(key: String) -> Texture2D:
	return _textures.get(key, null) as Texture2D


static func body_region(frame: int, _pose: String = "idle") -> Rect2:
	var cell := BODY_CELL
	return Rect2(Vector2(float(frame % 4) * cell.x, floorf(float(frame) / 4.0) * cell.y), cell)


static func body_draw_size(_pose: String) -> Vector2:
	return BODY_DRAW_SIZE


static func get_asset_status() -> Dictionary:
	var result := {}
	for key: String in KEYS:
		result["ure_" + key] = get_texture(key) != null
	return result

static func fx_region(key: String, frame: int) -> Rect2:
	var cell := Vector2(512.0, 192.0) if key == "ring" else Vector2(256.0, 512.0)
	return Rect2(Vector2(float(frame % 4) * cell.x, floorf(float(frame) / 4.0) * cell.y), cell)
