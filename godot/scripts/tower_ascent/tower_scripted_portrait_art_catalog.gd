extends RefCounted

# Keep the landed Sanjeok cache and its neutral alias intact. Every bitmap probe
# and load belongs to this bounded boot cursor; rendering is cache-only.
const SanjeokArt := preload("res://scripts/tower_ascent/tower_sanjeok_portrait_art.gd")
const MONKEY_POSE_PATHS := {
	"shadow": "res://assets/sprites/tower/noncombat/monkey_npc/monkey_portrait_shadow_55head_upperbody_imagegen_v1.png",
	"neutral": "res://assets/sprites/tower/noncombat/monkey_npc/monkey_portrait_neutral_55head_upperbody_imagegen_v1.png",
	"angry": "res://assets/sprites/tower/noncombat/monkey_npc/monkey_portrait_angry_55head_upperbody_imagegen_v1.png",
	"laughing": "res://assets/sprites/tower/noncombat/monkey_npc/monkey_portrait_laughing_55head_upperbody_imagegen_v1.png",
	"bananas": "res://assets/sprites/tower/noncombat/monkey_npc/monkey_portrait_bananas_55head_upperbody_imagegen_v1.png",
}
const POSE_PATHS_BY_KIND := {"sanjeok": SanjeokArt.POSE_PATHS, "monkey": MONKEY_POSE_PATHS}
# 768x960 RGBA stills; 5 monkey portraits total 14.0625 MiB uncompressed.
const PORTRAIT_SIZE := Vector2i(768, 960)
var _sanjeok := SanjeokArt.new()
var _sanjeok_ready := false
var _monkey_textures: Dictionary = {}
var _next_monkey_pose := 0
var _monkey_probes := 0
var _monkey_loads := 0


func prewarm_step() -> bool:
	if not _sanjeok_ready:
		_sanjeok_ready = _sanjeok.prewarm_step()
		return false
	if _next_monkey_pose >= MONKEY_POSE_PATHS.size():
		return true
	var pose := str(MONKEY_POSE_PATHS.keys()[_next_monkey_pose])
	var path := str(MONKEY_POSE_PATHS[pose])
	_monkey_probes += 1
	if ResourceLoader.exists(path, "Texture2D"):
		_monkey_loads += 1
		var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
		if texture != null:
			_monkey_textures[pose] = texture
	_next_monkey_pose += 1
	return _next_monkey_pose >= MONKEY_POSE_PATHS.size()


func get_cached_texture(kind: String, pose: String) -> Texture2D:
	if pose == "absent":
		return null
	if kind == "sanjeok":
		return _sanjeok.get_cached_texture(kind, pose)
	return _monkey_textures.get(pose) as Texture2D if kind == "monkey" else null


func get_debug_state() -> Dictionary:
	return {"monkey_probes": _monkey_probes, "monkey_loads": _monkey_loads,
		"ready": _sanjeok_ready and _next_monkey_pose >= MONKEY_POSE_PATHS.size()}
