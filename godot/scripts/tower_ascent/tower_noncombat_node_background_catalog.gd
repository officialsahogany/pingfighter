extends RefCounted

const TowerTrainingUiArtCatalog := preload(
	"res://scripts/tower_ascent/tower_training_ui_art_catalog.gd"
)

const SOURCE_BITMAP := "bitmap"
const SOURCE_PROCEDURAL := "procedural"
const FALLBACK_STAGE_BACKGROUND := "stage_background"
const REST_CAMP_PROCEDURAL_PATH := "procedural://tower/noncombat/rest_camp"
const TAIJI_ELDER_PROCEDURAL_PATH := "procedural://tower/noncombat/taiji_elder"
const TAIJI_ELDER_BITMAP_PATH := (
	"res://assets/sprites/tower/noncombat/hyeon_nohak_v1/hyeon_nohak_background_imagegen_v1.png"
)
const LEGACY_TRAINING_BACKGROUND_PATH := (
	"res://assets/sprites/tower/noncombat/training_arena_background_imagegen_v1.png"
)
# Fullscreen still backgrounds up to 1.6 megapixels retain the established
# lossless 2D texture policy used by the 1254x1254 noncombat arenas. Larger
# sheets must move to the repository's prewarmed VRAM-compressed policy.
const LOSSLESS_BACKGROUND_PIXEL_LIMIT := 1_600_000
const NODE_BACKGROUND_SPECS := {
	"monkey_forest": {
		"source": SOURCE_BITMAP,
		"path": "res://assets/sprites/tower/noncombat/monkey_forest_background_imagegen_v1.png",
		"fallback_source": SOURCE_PROCEDURAL,
		"fallback_path": "procedural://tower/noncombat/monkey_forest",
	},
	"sanjeok": {
		"source": SOURCE_BITMAP,
		"path": "res://assets/sprites/tower/noncombat/sanjeok_forest_night_background_imagegen_v1.png",
		"fallback_source": SOURCE_PROCEDURAL,
		"fallback_path": "procedural://tower/noncombat/sanjeok",
	},
	"shop": {
		"source": SOURCE_BITMAP,
		"path": "res://assets/sprites/tower/noncombat/shop_arena_background_imagegen_v1.png",
	},
	"training": {
		"source": SOURCE_BITMAP,
		"path": TowerTrainingUiArtCatalog.ASSET_PATHS[
			TowerTrainingUiArtCatalog.ROLE_BACKGROUND
		],
		"fallback_path": LEGACY_TRAINING_BACKGROUND_PATH,
	},
	"fallen_monk": {
		"source": SOURCE_BITMAP,
		"path": "res://assets/sprites/tower/noncombat/fallen_monk_arena_background_imagegen_v1.png",
	},
	"guardian_spring": {
		"source": SOURCE_BITMAP,
		"path": "res://assets/sprites/tower/noncombat/guardian_spring_arena_background_imagegen_v1.png",
	},
	# Feedback 17 W's atomic campfire bundle supersedes this entry when all six
	# approved textures are warm. This retained procedural spec is the complete
	# missing-member fallback; it must never sit behind the painted bitmap.
	"rest": {
		"source": SOURCE_PROCEDURAL,
		"path": REST_CAMP_PROCEDURAL_PATH,
	},
	"taiji_elder": {
		"source": SOURCE_BITMAP,
		"path": TAIJI_ELDER_BITMAP_PATH,
		"fallback_source": SOURCE_PROCEDURAL,
		"fallback_path": TAIJI_ELDER_PROCEDURAL_PATH,
	},
}

var _resolution_by_kind: Dictionary = {}
var _load_attempt_by_path: Dictionary = {}
var _cold_prewarm_usec_by_kind: Dictionary = {}
var _resource_exists_override: Callable
var _resource_load_override: Callable
var _cache_hit_count := 0
var _filesystem_probe_count := 0
var _resource_load_count := 0
var _training_ui_art_catalog: Object = TowerTrainingUiArtCatalog.new()


func _init(
	resource_exists_override: Callable = Callable(),
	resource_load_override: Callable = Callable()
) -> void:
	_resource_exists_override = resource_exists_override
	_resource_load_override = resource_load_override


func get_supported_node_kinds() -> PackedStringArray:
	return PackedStringArray(NODE_BACKGROUND_SPECS.keys())


func resolve_declared_path(node_kind: String) -> String:
	var spec: Dictionary = NODE_BACKGROUND_SPECS.get(_normalize_kind(node_kind), {})
	return str(spec.get("path", ""))


func prewarm_node_kind(node_kind: String) -> Dictionary:
	var kind := _normalize_kind(node_kind)
	if _resolution_by_kind.has(kind):
		_cache_hit_count += 1
		var cached: Dictionary = (_resolution_by_kind[kind] as Dictionary).duplicate(false)
		cached["cache_hit"] = true
		cached["cold_prewarm_usec"] = 0
		return cached

	var started_usec := Time.get_ticks_usec()
	var spec: Dictionary = NODE_BACKGROUND_SPECS.get(kind, {})
	var source := str(spec.get("source", ""))
	var path := str(spec.get("path", ""))
	var resolution := {
		"kind": kind,
		"source": source,
		"background_path": path,
		"texture": null,
		"cached": true,
		"cache_hit": false,
		"ready": false,
		"fallback_to_stage_background": false,
		"fallback_kind": "",
		"reason": "",
	}
	if spec.is_empty():
		resolution["fallback_to_stage_background"] = true
		resolution["fallback_kind"] = FALLBACK_STAGE_BACKGROUND
		resolution["reason"] = "unknown_kind"
	elif source == SOURCE_PROCEDURAL:
		resolution["ready"] = true
		resolution["reason"] = "procedural_ready"
	else:
		var texture: Texture2D = null
		if kind == "training":
			var bundle_state: Dictionary = _training_ui_art_catalog.prewarm_all()
			resolution["training_ui_bundle"] = bundle_state
			resolution["training_ui_bundle_ready"] = bool(
				bundle_state.get("bundle_ready", false)
			)
			# 수련장 C02 풀블리드 도장 배경이 착지해 있으면 그것이 C01 한지 배경을 덮는다.
			# 선택 역할이라 부재 시 C01 경로·사유는 그대로다.
			var c02_texture: Texture2D = _training_ui_art_catalog.get_optional_texture(
				TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02
			)
			resolution["training_ui_c02_background"] = c02_texture != null
			if c02_texture != null:
				texture = c02_texture
				resolution["background_path"] = str(
					TowerTrainingUiArtCatalog.OPTIONAL_ASSET_PATHS.get(
						TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02,
						path
					)
				)
			else:
				texture = _training_ui_art_catalog.get_texture(
					TowerTrainingUiArtCatalog.ROLE_BACKGROUND
				)
		else:
			texture = _load_bitmap_once(path)
		resolution["texture"] = texture
		if texture != null:
			resolution["ready"] = true
			resolution["reason"] = (
				"training_ui_bundle_ready" if kind == "training" else "texture_ready"
			)
		else:
			if kind == "training":
				var legacy_path := str(spec.get("fallback_path", ""))
				var legacy_texture := _load_bitmap_once(legacy_path)
				if legacy_texture != null:
					resolution["texture"] = legacy_texture
					resolution["background_path"] = legacy_path
					resolution["fallback_path"] = legacy_path
					resolution["fallback_kind"] = "legacy_training_ui"
					resolution["ready"] = true
					resolution["reason"] = "legacy_training_ui_fallback"
					_finalize_resolution(kind, resolution, started_usec)
					return resolution.duplicate(false)
			var fallback_source := str(spec.get("fallback_source", ""))
			if fallback_source == SOURCE_PROCEDURAL:
				resolution["source"] = SOURCE_PROCEDURAL
				resolution["fallback_source"] = SOURCE_PROCEDURAL
				resolution["fallback_path"] = str(spec.get("fallback_path", ""))
				resolution["ready"] = true
				resolution["reason"] = "procedural_fallback"
			else:
				resolution["fallback_to_stage_background"] = true
				resolution["fallback_kind"] = FALLBACK_STAGE_BACKGROUND
				resolution["reason"] = "missing_asset"

	_finalize_resolution(kind, resolution, started_usec)
	return resolution.duplicate(false)


func _finalize_resolution(kind: String, resolution: Dictionary, started_usec: int) -> void:
	var elapsed_usec := maxi(0, Time.get_ticks_usec() - started_usec)
	resolution["cold_prewarm_usec"] = elapsed_usec
	_resolution_by_kind[kind] = resolution
	_cold_prewarm_usec_by_kind[kind] = elapsed_usec


func get_cached_resolution(node_kind: String) -> Dictionary:
	var kind := _normalize_kind(node_kind)
	if _resolution_by_kind.has(kind):
		return (_resolution_by_kind[kind] as Dictionary).duplicate(false)
	return {
		"kind": kind,
		"source": str((NODE_BACKGROUND_SPECS.get(kind, {}) as Dictionary).get("source", "")),
		"background_path": resolve_declared_path(kind),
		"texture": null,
		"cached": false,
		"cache_hit": false,
		"ready": false,
		"fallback_to_stage_background": true,
		"fallback_kind": FALLBACK_STAGE_BACKGROUND,
		"reason": "not_prewarmed",
		"cold_prewarm_usec": 0,
	}


func debug_set_training_optional_texture(role: String, texture: Variant) -> void:
	# 씰 전용: 아직 착지하지 않은 C02 배경을 주입한 뒤 캐시를 비워 재해석시킨다.
	_training_ui_art_catalog.debug_set_optional_texture(role, texture)
	_resolution_by_kind.erase("training")
	_cold_prewarm_usec_by_kind.erase("training")


func get_debug_state() -> Dictionary:
	var hit_count := 0
	var miss_count := 0
	for resolution_value in _resolution_by_kind.values():
		if not (resolution_value is Dictionary):
			continue
		var resolution := resolution_value as Dictionary
		if bool(resolution.get("fallback_to_stage_background", false)):
			miss_count += 1
		else:
			hit_count += 1
	return {
		"entry_count": _resolution_by_kind.size(),
		"hit_count": hit_count,
		"miss_count": miss_count,
		"cache_hit_count": _cache_hit_count,
		"filesystem_probe_count": _filesystem_probe_count,
		"resource_load_count": _resource_load_count,
		"load_attempt_by_path": _load_attempt_by_path.duplicate(true),
		"cold_prewarm_usec_by_kind": _cold_prewarm_usec_by_kind.duplicate(true),
		"training_ui_bundle": _training_ui_art_catalog.get_debug_state(),
	}


func clear_cache() -> void:
	_resolution_by_kind.clear()
	_load_attempt_by_path.clear()
	_cold_prewarm_usec_by_kind.clear()
	_cache_hit_count = 0
	_filesystem_probe_count = 0
	_resource_load_count = 0
	_training_ui_art_catalog = TowerTrainingUiArtCatalog.new()


func _load_bitmap_once(path: String) -> Texture2D:
	if path.is_empty():
		return null
	_load_attempt_by_path[path] = int(_load_attempt_by_path.get(path, 0)) + 1
	_filesystem_probe_count += 1
	var resource_exists := (
		bool(_resource_exists_override.call(path))
		if _resource_exists_override.is_valid()
		else ResourceLoader.exists(path, "Texture2D")
	)
	if not resource_exists:
		return null
	_resource_load_count += 1
	var loaded_resource: Resource = (
		_resource_load_override.call(path)
		if _resource_load_override.is_valid()
		else ResourceLoader.load(path, "Texture2D")
	)
	return loaded_resource as Texture2D if loaded_resource is Texture2D else null


func _normalize_kind(node_kind: String) -> String:
	var kind := node_kind.strip_edges().to_lower()
	return kind if NODE_BACKGROUND_SPECS.has(kind) else "unknown"
