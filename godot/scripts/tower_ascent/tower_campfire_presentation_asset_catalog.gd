extends RefCounted

const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)

const REMOVED_ROUTE_FIXTURE_ENV := "FEEDBACK17_W_REMOVE_CAMPFIRE_ART_ROUTE"

const ASSET_BACKGROUND := "background"
const ASSET_BODY := "body"
const ASSET_WISP_CYAN := "wisp_cyan"
const ASSET_WISP_VIOLET := "wisp_violet"
const ASSET_WISP_JADE := "wisp_jade"
const ASSET_FLAME := "flame"

const FLAME_COLUMNS := 4
const FLAME_ROWS := 4
const FLAME_FRAME_COUNT := 16
const FLAME_CELL_SIZE := Vector2i(256, 256)
const FLAME_FRAME_INTERVAL_SEC := 0.08

const ASSET_SPECS := {
	ASSET_BACKGROUND: {
		"path": "res://assets/sprites/tower/noncombat/campfire_presentation/campfire_scene_background_imagegen_v1.png",
		"expected_size": Vector2i(760, 750),
	},
	ASSET_BODY: {
		"path": "res://assets/sprites/tower/noncombat/campfire_presentation/campfire_body_unlit_imagegen_v1.png",
		"expected_size": Vector2i(512, 512),
	},
	ASSET_WISP_CYAN: {
		"path": "res://assets/sprites/tower/noncombat/campfire_presentation/campfire_ignition_wisp_cyan_imagegen_v1.png",
		"expected_size": Vector2i(256, 256),
	},
	ASSET_WISP_VIOLET: {
		"path": "res://assets/sprites/tower/noncombat/campfire_presentation/campfire_ignition_wisp_violet_imagegen_v1.png",
		"expected_size": Vector2i(256, 256),
	},
	ASSET_WISP_JADE: {
		"path": "res://assets/sprites/tower/noncombat/campfire_presentation/campfire_ignition_wisp_jade_imagegen_v1.png",
		"expected_size": Vector2i(256, 256),
	},
	ASSET_FLAME: {
		"path": "res://assets/sprites/tower/noncombat/campfire_presentation/campfire_five_color_flame_loop_autosprite_v1_4x4_16f_256.png",
		"expected_size": Vector2i(1024, 1024),
	},
}

var _resolution_by_key: Dictionary = {}
var _resource_exists_override: Callable
var _resource_load_override: Callable
var _cache_hit_count := 0
var _filesystem_probe_count := 0
var _resource_load_count := 0
var _cold_prewarm_usec := 0


func _init(
	resource_exists_override: Callable = Callable(),
	resource_load_override: Callable = Callable()
) -> void:
	_resource_exists_override = resource_exists_override
	_resource_load_override = resource_load_override


func get_asset_keys() -> PackedStringArray:
	return PackedStringArray(ASSET_SPECS.keys())


func resolve_declared_path(asset_key: String) -> String:
	var spec: Dictionary = ASSET_SPECS.get(asset_key, {})
	return str(spec.get("path", ""))


func get_expected_size(asset_key: String) -> Vector2i:
	var spec: Dictionary = ASSET_SPECS.get(asset_key, {})
	return spec.get("expected_size", Vector2i.ZERO)


func get_runtime_contract() -> Dictionary:
	return {
		"flame_columns": FLAME_COLUMNS,
		"flame_rows": FLAME_ROWS,
		"flame_frame_count": FLAME_FRAME_COUNT,
		"flame_cell_size": FLAME_CELL_SIZE,
		"flame_frame_interval_sec": FLAME_FRAME_INTERVAL_SEC,
	}


func prewarm_all() -> Dictionary:
	if _resolution_by_key.size() == ASSET_SPECS.size():
		_cache_hit_count += 1
		var cached := get_cached_bundle()
		cached["cache_hit"] = true
		cached["cold_prewarm_usec"] = 0
		return cached
	var started_usec := Time.get_ticks_usec()
	for asset_key_value: Variant in ASSET_SPECS.keys():
		prewarm_asset(str(asset_key_value))
	_cold_prewarm_usec = maxi(0, Time.get_ticks_usec() - started_usec)
	var result := get_cached_bundle()
	result["cache_hit"] = false
	result["cold_prewarm_usec"] = _cold_prewarm_usec
	return result


func prewarm_asset(asset_key: String) -> Dictionary:
	if _resolution_by_key.has(asset_key):
		_cache_hit_count += 1
		var cached: Dictionary = (
			_resolution_by_key[asset_key] as Dictionary
		).duplicate(false)
		cached["cache_hit"] = true
		return cached
	var spec: Dictionary = ASSET_SPECS.get(asset_key, {})
	var path := str(spec.get("path", ""))
	var expected_size: Vector2i = spec.get("expected_size", Vector2i.ZERO)
	var resolution := {
		"asset_key": asset_key,
		"path": path,
		"expected_size": expected_size,
		"actual_size": Vector2i.ZERO,
		"texture": null,
		"cached": true,
		"cache_hit": false,
		"ready": false,
		"reason": "unknown_asset_key" if spec.is_empty() else "missing_asset",
	}
	if not spec.is_empty() and not _removed_route_fixture_active():
		var texture := _load_imported_bitmap_once(path)
		resolution["texture"] = texture
		if texture != null:
			var actual_size := Vector2i(texture.get_size())
			resolution["actual_size"] = actual_size
			resolution["ready"] = actual_size == expected_size
			resolution["reason"] = (
				"texture_ready" if actual_size == expected_size else "size_mismatch"
			)
	elif _removed_route_fixture_active():
		resolution["reason"] = "removed_route_fixture"
	_resolution_by_key[asset_key] = resolution
	return resolution.duplicate(false)


func get_cached_bundle() -> Dictionary:
	var textures := {}
	var resolutions := {}
	var ready := _resolution_by_key.size() == ASSET_SPECS.size()
	for asset_key_value: Variant in ASSET_SPECS.keys():
		var asset_key := str(asset_key_value)
		var resolution: Dictionary = _resolution_by_key.get(asset_key, {})
		resolutions[asset_key] = resolution.duplicate(false)
		var texture: Texture2D = resolution.get("texture", null) as Texture2D
		textures[asset_key] = texture
		ready = ready and bool(resolution.get("ready", false)) and texture != null
	return {
		"ready": ready,
		"textures": textures,
		"resolutions": resolutions,
		"entry_count": _resolution_by_key.size(),
		"expected_count": ASSET_SPECS.size(),
		"cold_prewarm_usec": _cold_prewarm_usec,
		"cache_hit": false,
		"fallback_to_procedural": not ready,
		"runtime_contract": get_runtime_contract(),
	}


func get_debug_state() -> Dictionary:
	var bundle := get_cached_bundle()
	return {
		"ready": bool(bundle.get("ready", false)),
		"entry_count": int(bundle.get("entry_count", 0)),
		"expected_count": int(bundle.get("expected_count", 0)),
		"cache_hit_count": _cache_hit_count,
		"filesystem_probe_count": _filesystem_probe_count,
		"resource_load_count": _resource_load_count,
		"cold_prewarm_usec": _cold_prewarm_usec,
		"fallback_to_procedural": bool(
			bundle.get("fallback_to_procedural", true)
		),
		"removed_route_fixture": _removed_route_fixture_active(),
	}


func clear_cache() -> void:
	_resolution_by_key.clear()
	_cache_hit_count = 0
	_filesystem_probe_count = 0
	_resource_load_count = 0
	_cold_prewarm_usec = 0


func _load_imported_bitmap_once(path: String) -> Texture2D:
	if path.is_empty():
		return null
	_filesystem_probe_count += 1
	var resource_exists := (
		bool(_resource_exists_override.call(path))
		if _resource_exists_override.is_valid()
		else FileAccess.file_exists(path)
	)
	if not resource_exists:
		return null
	_resource_load_count += 1
	var loaded_resource: Variant = (
		_resource_load_override.call(path)
		if _resource_load_override.is_valid()
		else ProjectResourceLoader.load_imported_texture(
			path,
			"Approved campfire bitmap is missing; retaining the procedural campfire",
			"Approved campfire bitmap failed to load; retaining the procedural campfire"
		)
	)
	return loaded_resource as Texture2D if loaded_resource is Texture2D else null


func _removed_route_fixture_active() -> bool:
	return OS.get_environment(REMOVED_ROUTE_FIXTURE_ENV).strip_edges() == "1"
