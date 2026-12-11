extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const ROOT := "res://assets/sprites/stage5/danhong/"
const VFX_ROOT := "res://assets/vfx/stage5/danhong/"
const KEYS := ["idle", "walk_left", "walk_right", "attack", "dash", "victory", "defeat", "stun", "cast", "talisman", "seal", "flame"]
const VFX_KEYS := {
	"vfx_backplate": VFX_ROOT + "danhong_vfx_backplate_v1.png",
	"vfx_particle": VFX_ROOT + "danhong_vfx_particle_v1.png",
	"vfx_arc_trail": VFX_ROOT + "danhong_vfx_arc_trail_v1.png",
}
const BODY_CELL := Vector2(384.0, 512.0)
const BODY_DRAW_SIZE := Vector2(132.0, 176.0)
static var _textures: Dictionary = {}
static var _next := 0


static func path_for(key: String) -> String:
	if VFX_KEYS.has(key):
		return str(VFX_KEYS[key])
	return ROOT + "danhong_%s_autosprite_v1.png" % key


static func prewarm_assets_step() -> bool:
	var all_keys: Array[String] = []
	for k: String in KEYS:
		all_keys.append(k)
	for vk: String in VFX_KEYS.keys():
		all_keys.append(vk)
	if _next >= all_keys.size():
		return true
	var key: String = all_keys[_next]
	_textures[key] = Loader.load_imported_texture(path_for(key), "Missing Danhong asset: %s", "Failed Danhong asset: %s")
	_next += 1
	return false


static func get_texture(key: String) -> Texture2D:
	if not _textures.has(key) and VFX_KEYS.has(key):
		_textures[key] = Loader.load_imported_texture(path_for(key), "Missing Danhong asset: %s", "Failed Danhong asset: %s")
	return _textures.get(key, null) as Texture2D


static func body_region(frame: int, pose: String = "idle") -> Rect2:
	var cell := Vector2(448.0, 512.0) if pose == "dash" else BODY_CELL
	return Rect2(Vector2(float(frame % 4) * cell.x, floorf(float(frame) / 4.0) * cell.y), cell)


static func body_draw_size(pose: String) -> Vector2:
	return Vector2(154.0, 176.0) if pose == "dash" else BODY_DRAW_SIZE


static func get_asset_status() -> Dictionary:
	var result := {}
	for key: String in KEYS:
		result["danhong_" + key] = get_texture(key) != null
	return result
