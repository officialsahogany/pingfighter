extends RefCounted

# Anime dialogue stills. Prewarm owns I/O; render only reads this cache.
const POSE_PATHS := {
	"closed_sleeve": "res://assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_closed_sleeve_55head_upperbody_imagegen_v3.png",
	"shadow": "res://assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_shadow_55head_upperbody_imagegen_v3.png",
	"sleeve_raised": "res://assets/sprites/tower/noncombat/sanjeok_npc/sanjeok_portrait_sleeve_raised_55head_upperbody_imagegen_v3.png",
}
# 5.5-head character proportions, cropped to the waist. Three RGBA stills:
# 8.4375 MiB total, no mipmaps or runtime image processing.
const PORTRAIT_SIZE := Vector2i(768, 960)
var _textures: Dictionary = {}
var _next_pose := 0


func prewarm_step() -> bool:
	if _next_pose >= POSE_PATHS.size():
		return true
	var pose: String = str(POSE_PATHS.keys()[_next_pose])
	var path: String = str(POSE_PATHS[pose])
	if ResourceLoader.exists(path, "Texture2D"):
		var texture := ResourceLoader.load(path, "Texture2D") as Texture2D
		if texture != null:
			_textures[pose] = texture
	_next_pose += 1
	return _next_pose >= POSE_PATHS.size()


func get_cached_texture(kind: String, pose: String) -> Texture2D:
	if kind != "sanjeok":
		return null
	var key := pose if POSE_PATHS.has(pose) else "closed_sleeve"
	return _textures.get(key, null) as Texture2D


static func contain_rect(frame: Rect2, size: Vector2) -> Rect2:
	if size.x <= 0.0 or size.y <= 0.0:
		return Rect2()
	var scale_factor := minf(frame.size.x / size.x, frame.size.y / size.y)
	var draw_size := size * scale_factor
	return Rect2(frame.get_center() - draw_size * 0.5, draw_size)
