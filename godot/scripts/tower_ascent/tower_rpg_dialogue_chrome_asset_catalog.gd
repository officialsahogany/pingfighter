extends RefCounted

const ASSET_PANEL_LEFT := "panel_left"
const ASSET_PANEL_MID := "panel_mid"
const ASSET_PANEL_RIGHT := "panel_right"
const ASSET_NAMEPLATE := "nameplate"
const ASSET_ADVANCE_MARKER := "advance_marker"

const ASSET_SPECS := {
	ASSET_PANEL_LEFT: {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_panel_left_imagegen_v2.png",
		"expected_size": Vector2i(812, 635),
	},
	ASSET_PANEL_MID: {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_panel_mid_imagegen_v2.png",
		"expected_size": Vector2i(364, 635),
	},
	ASSET_PANEL_RIGHT: {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_panel_right_imagegen_v2.png",
		"expected_size": Vector2i(840, 635),
	},
	ASSET_NAMEPLATE: {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_nameplate_imagegen_v2.png",
		"expected_size": Vector2i(768, 131),
	},
	ASSET_ADVANCE_MARKER: {
		"path": "res://assets/ui/npc_dialogue_chrome/npc_dialogue_scroll_marker_imagegen_v2.png",
		"expected_size": Vector2i(256, 256),
	},
}
# Approved C01 measurements; art candidate manifest is the source authority.
const PANEL_SOURCE_SIZE := Vector2(2016.0, 635.0)
const PANEL_BODY_SOURCE_RECT := Rect2(125.0, 207.0, 1771.0, 393.0)
const PANEL_LEFT_SOURCE_WIDTH := 812.0
const PANEL_RIGHT_SOURCE_WIDTH := 840.0
const MARKER_SOCKET_SOURCE_RECT := Rect2(614.0, 459.0, 95.0, 115.0)
const NAMEPLATE_CONTENT_WINDOW_SOURCE_RECT := Rect2(162.0, 35.0, 358.0, 57.0)

var _resolution_by_key: Dictionary = {}
var _resource_exists_override: Callable
var _resource_load_override: Callable
var _cache_hit_count := 0
var _resource_probe_count := 0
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


static func get_nameplate_content_window(chrome_draw_rect: Rect2) -> Rect2:
	var source_size: Vector2i = ASSET_SPECS[ASSET_NAMEPLATE].get(
		"expected_size",
		Vector2i.ZERO
	)
	if source_size == Vector2i.ZERO or not chrome_draw_rect.has_area():
		return Rect2()
	var source_scale := Vector2(
		chrome_draw_rect.size.x / float(source_size.x),
		chrome_draw_rect.size.y / float(source_size.y)
	)
	return Rect2(
		chrome_draw_rect.position
			+ NAMEPLATE_CONTENT_WINDOW_SOURCE_RECT.position * source_scale,
		NAMEPLATE_CONTENT_WINDOW_SOURCE_RECT.size * source_scale
	)


func prewarm_all() -> Dictionary:
	if _resolution_by_key.size() == ASSET_SPECS.size():
		_cache_hit_count += 1
		var cached := get_cached_bundle()
		cached["cache_hit"] = true
		cached["cold_prewarm_usec"] = 0
		return cached
	var started_usec := Time.get_ticks_usec()
	for asset_key_value in ASSET_SPECS.keys():
		prewarm_asset(str(asset_key_value))
	_cold_prewarm_usec = maxi(0, Time.get_ticks_usec() - started_usec)
	var result := get_cached_bundle()
	result["cache_hit"] = false
	result["cold_prewarm_usec"] = _cold_prewarm_usec
	return result


func prewarm_asset(asset_key: String) -> Dictionary:
	if _resolution_by_key.has(asset_key):
		_cache_hit_count += 1
		var cached: Dictionary = (_resolution_by_key[asset_key] as Dictionary).duplicate(false)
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
		"reason": "unknown_asset_key" if spec.is_empty() else "missing_imported_asset",
	}
	if not spec.is_empty():
		var texture := _load_imported_texture_once(path)
		resolution["texture"] = texture
		if texture != null:
			var actual_size := Vector2i(texture.get_size())
			resolution["actual_size"] = actual_size
			resolution["ready"] = actual_size == expected_size
			resolution["reason"] = (
				"texture_ready" if actual_size == expected_size else "size_mismatch"
			)
	_resolution_by_key[asset_key] = resolution
	return resolution.duplicate(false)


func get_cached_bundle() -> Dictionary:
	var textures := {}
	var resolutions := {}
	var ready := _resolution_by_key.size() == ASSET_SPECS.size()
	for asset_key_value in ASSET_SPECS.keys():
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
	}


func get_debug_state() -> Dictionary:
	var bundle := get_cached_bundle()
	return {
		"ready": bool(bundle.get("ready", false)),
		"entry_count": int(bundle.get("entry_count", 0)),
		"expected_count": int(bundle.get("expected_count", 0)),
		"cache_hit_count": _cache_hit_count,
		"resource_probe_count": _resource_probe_count,
		"resource_load_count": _resource_load_count,
		"cold_prewarm_usec": _cold_prewarm_usec,
		"fallback_to_procedural": bool(
			bundle.get("fallback_to_procedural", true)
		),
	}


func clear_cache() -> void:
	_resolution_by_key.clear()
	_cache_hit_count = 0
	_resource_probe_count = 0
	_resource_load_count = 0
	_cold_prewarm_usec = 0


func _load_imported_texture_once(path: String) -> Texture2D:
	if path.is_empty():
		return null
	_resource_probe_count += 1
	var uses_test_override := _resource_exists_override.is_valid()
	var resource_exists := (
		bool(_resource_exists_override.call(path))
		if uses_test_override
		else ResourceLoader.exists(path, "Texture2D")
	)
	if not resource_exists:
		return null
	_resource_load_count += 1
	if uses_test_override:
		var test_resource: Variant = (
			_resource_load_override.call(path)
			if _resource_load_override.is_valid()
			else null
		)
		return test_resource as Texture2D if test_resource is Texture2D else null
	# Production is imported-only. A raw-PNG ImageTexture fallback would make a
	# missing .ctex look ready, decode on the main thread, and disappear in PCK
	# exports. Only the imported CompressedTexture2D closes this readiness gate.
	var loaded_resource: Resource = ResourceLoader.load(path, "Texture2D")
	return (
		loaded_resource as CompressedTexture2D
		if loaded_resource is CompressedTexture2D
		else null
	)
