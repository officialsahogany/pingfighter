extends RefCounted

# Six independently authored dialogue stills, never an animation atlas.
# Boot prewarm owns I/O; the presentation model selects a pose without RNG.
const POSES: Array[String] = [
	"nostalgic", "wistful", "curious", "trusting", "crafty", "proposal",
]
const ASSET_ROOT := "res://assets/sprites/tower/noncombat/hyeon_nohak_v1/"
const PORTRAIT_SIZE := Vector2i(1024, 1536)

var _textures: Dictionary = {}
var _next_pose := 0
var _load_attempts := 0
var _loader_override: Callable


func _init(loader_override: Callable = Callable()) -> void:
	_loader_override = loader_override


static func pose_for_state(phase: String, line_index: int, accepted: bool) -> String:
	if phase == "result":
		return "trusting" if accepted else "wistful"
	if phase == "decision":
		return "proposal"
	return POSES[clampi(line_index, 0, POSES.size() - 1)]


static func path_for_pose(pose: String) -> String:
	var key := pose if pose in POSES else POSES[0]
	return ASSET_ROOT + "hyeon_nohak_%s_imagegen_v1.png" % key


static func portrait_rect(view_size: Vector2) -> Rect2:
	# One transform for every still. The lower robe extends behind the dialogue
	# chrome; a wide window keeps the NPC on the left, not in the card column.
	var scale_value := minf(view_size.x / 760.0, view_size.y / 750.0)
	var size := Vector2(560.0, 840.0) * scale_value
	return Rect2(Vector2(-8.0 * scale_value, 66.0 * scale_value), size)


func prewarm_step() -> bool:
	if _next_pose >= POSES.size():
		return true
	var pose := POSES[_next_pose]
	var path := path_for_pose(pose)
	_load_attempts += 1
	var texture: Texture2D = null
	if _loader_override.is_valid():
		texture = _loader_override.call(path) as Texture2D
	elif ResourceLoader.exists(path, "Texture2D"):
		texture = ResourceLoader.load(path, "Texture2D") as Texture2D
	if texture != null:
		_textures[pose] = texture
	_next_pose += 1
	return _next_pose >= POSES.size()


func get_cached_texture(pose: String) -> Texture2D:
	return _textures.get(pose, _textures.get(POSES[0], null)) as Texture2D


func get_debug_state() -> Dictionary:
	return {
		"ready_count": _textures.size(),
		"load_attempts": _load_attempts,
		"complete": _next_pose >= POSES.size(),
	}
