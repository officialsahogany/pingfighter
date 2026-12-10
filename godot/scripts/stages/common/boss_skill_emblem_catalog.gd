extends RefCounted

## Accepted boss emblem metadata and loading-only texture cache.
## Query/peek methods never open files, request resources, or fill caches.
const Manifest := preload("res://scripts/stages/common/boss_skill_emblem_manifest.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const PLATE_KEY := "__plate__"
const SYMBOL_ALIASES := {
	"biyeon_azure_vortex": "biyeon_leaf_blades",
	"biyeon_wind_veil": "biyeon_gale_strike",
	"ure_thunder_resonance": "ure_shock_wave",
	"ure_storm_drum_domain": "ure_drum_counter",
}

static var _plate: CanvasTexture
static var _symbols: Dictionary = {}
static var _scheduled: Dictionary = {}
static var _queue: Array[String] = []
static var _cursor := 0
static var _failed_ids: Array[String] = []
static var _load_polls := 0
static var _materializations := 0
static var _max_step_usec := 0


static func _resolve_symbol_id(skill_id: String) -> String:
	return str(SYMBOL_ALIASES.get(skill_id, skill_id))


static func has_emblem(skill_id: String) -> bool:
	return Manifest.SYMBOLS.has(_resolve_symbol_id(skill_id))


static func peek_emblem(skill_id: String) -> Texture2D:
	return _symbols.get(_resolve_symbol_id(skill_id)) as Texture2D


static func peek_plate() -> Texture2D:
	return _plate


static func get_plate_inner_rect() -> Rect2:
	return Manifest.PLATE_INNER_RECT


static func get_plate_ring_anchor() -> Vector2:
	return Manifest.PLATE_RING_ANCHOR


static func get_symbol_alpha_rect(skill_id: String) -> Rect2:
	var resolved := _resolve_symbol_id(skill_id)
	if not Manifest.SYMBOLS.has(resolved):
		return Rect2()
	return Manifest.SYMBOLS[resolved]["rect"]


static func get_symbol_ids() -> Array:
	return Manifest.SYMBOLS.keys()


static func get_stage_skill_ids(stage: int) -> Array:
	var ids: Array = Manifest.STAGE_IDS.get(stage, [])
	return ids.duplicate()


static func prewarm_ids(skill_ids: Array) -> void:
	# Admission is metadata-only. Unknown IDs never even schedule the plate.
	for value in skill_ids:
		var skill_id := _resolve_symbol_id(str(value))
		if not Manifest.SYMBOLS.has(skill_id):
			continue
		_schedule(PLATE_KEY)
		_schedule(skill_id)


static func _schedule(key: String) -> void:
	if _scheduled.has(key):
		return
	_scheduled[key] = true
	_queue.append(key)


static func prewarm_step() -> bool:
	if _cursor >= _queue.size():
		return true
	var started := Time.get_ticks_usec()
	var key := _queue[_cursor]
	var path: String = Manifest.PLATE_PATH if key == PLATE_KEY else str(Manifest.SYMBOLS[key]["path"])
	_load_polls += 1
	# Use the established import-aware loading worker, with raw/synchronous
	# fallback disabled. At most one 192x256/256x256 texture is materialized
	# by a call; this method is only pumped behind the loading barrier.
	var result := Loader.prewarm_texture_threaded_step(
		path, "", "", Loader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
		Loader.THREADED_TEXTURE_PREWARM_MAX_POLLS, false, true, false
	)
	if not bool(result.get("done", false)):
		_max_step_usec = maxi(_max_step_usec, Time.get_ticks_usec() - started)
		return false
	var diffuse := result.get("texture") as Texture2D
	if diffuse == null:
		# Cache the failure so an absent known asset cannot be retried each
		# loading frame or queried from drawing. The consumer can use null fallback.
		_failed_ids.append(key)
		push_error("Boss skill emblem import unavailable: %s" % path)
	else:
		var texture := CanvasTexture.new()
		texture.diffuse_texture = diffuse
		texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if key == PLATE_KEY:
			_plate = texture
		else:
			_symbols[key] = texture
		_materializations += 1
	_cursor += 1
	_max_step_usec = maxi(_max_step_usec, Time.get_ticks_usec() - started)
	return _cursor >= _queue.size()


static func get_prewarm_debug_snapshot() -> Dictionary:
	return {
		"scheduled": _queue.size(), "completed": _cursor,
		"pending": _queue.size() - _cursor, "load_polls": _load_polls,
		"materializations": _materializations, "max_step_usec": _max_step_usec,
		"failed_ids": _failed_ids.duplicate(),
	}
