extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const WritheEmberMaterial := preload("res://scripts/effects/writhe_ember_material.gd")
const ROOT := "res://assets/sprites/stage4/biyeon/"
const VFX_ROOT := "res://assets/vfx/stage4/biyeon/"
const KEYS := ["idle", "walk_left", "walk_right", "attack", "dash", "victory", "defeat", "stun", "cast", "wind", "blade", "portrait"]
const VFX_KEYS := ["vfx_backplate", "vfx_particle", "vfx_arc_trail"]
const VFX_FILENAMES := {
	"vfx_backplate": "biyeon_vfx_backplate_v1.png",
	"vfx_particle": "biyeon_vfx_particle_v1.png",
	"vfx_arc_trail": "biyeon_vfx_arc_trail_v1.png",
}
const BODY_CELL := Vector2(384.0, 512.0)
const BODY_DRAW_SIZE := Vector2(132.0, 176.0)
static var _textures: Dictionary = {}
static var _next := 0


static func path_for(key: String) -> String:
	if VFX_FILENAMES.has(key):
		return VFX_ROOT + str(VFX_FILENAMES[key])
	return ROOT + "biyeon_%s_autosprite_v1.png" % key


static func prewarm_assets_step() -> bool:
	if _next == 0:
		WritheEmberMaterial.prewarm()
	var total := KEYS.size() + VFX_KEYS.size()
	if _next >= total:
		return true
	var key: String = KEYS[_next] if _next < KEYS.size() else VFX_KEYS[_next - KEYS.size()]
	_textures[key] = Loader.load_imported_texture(path_for(key), "Missing Biyeon asset: %s", "Failed Biyeon asset: %s")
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
		result["biyeon_" + key] = get_texture(key) != null
	for vkey: String in VFX_KEYS:
		result["biyeon_" + vkey] = get_texture(vkey) != null
	return result

static func fx_region(key: String, frame: int) -> Rect2:
	var cell := Vector2(512.0, 192.0) if key == "wind" else Vector2(112.0, 256.0)
	return Rect2(Vector2(float(frame % 4) * cell.x, floorf(float(frame) / 4.0) * cell.y), cell)
