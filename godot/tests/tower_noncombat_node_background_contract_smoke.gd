extends SceneTree

const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerNoncombatNodeBackgroundCatalog := preload(
	"res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd"
)

const BITMAP_NODE_KINDS := [
	"sanjeok",
	"shop",
	"training",
	"fallen_monk",
	"guardian_spring",
	"taiji_elder",
]
const BITMAP_GEOMETRY_BY_KIND := {
	"sanjeok": Vector2i(1254, 1254),
	"shop": Vector2i(1254, 1254),
	"training": Vector2i(1254, 1254),
	"fallen_monk": Vector2i(1254, 1254),
	"guardian_spring": Vector2i(1254, 1254),
	"taiji_elder": Vector2i(1672, 941),
}
const TAIJI_ELDER_APPROVED_SHA256 := (
	"b5475979a336eea94a302141767cffebeed210fb4d14de70ea184e98f83d4fbd"
)
const TAIJI_ELDER_IMPORT_PATH := (
	"res://assets/sprites/tower/noncombat/hyeon_nohak_v1/hyeon_nohak_background_imagegen_v1.png.import"
)

var _failures: Array[String] = []
var _cold_prewarm_max_usec := 0


func _init() -> void:
	_verify_unique_owner_contract_and_promoted_art()
	_verify_taiji_elder_import_contract()
	_verify_missing_asset_fallback()
	_verify_flow_owner_prewarm_bridge_and_order()
	_verify_snapshot_restore_rewarms_before_surface_use()
	if _failures.is_empty():
		print(
			"tower_noncombat_node_background_contract_smoke: cold_prewarm_max_usec=%d"
			% _cold_prewarm_max_usec
		)
		print("tower_noncombat_node_background_contract_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_unique_owner_contract_and_promoted_art() -> void:
	var catalog := TowerNoncombatNodeBackgroundCatalog.new()
	var declared_paths: Dictionary = {}
	for kind in BITMAP_NODE_KINDS:
		var path := catalog.resolve_declared_path(kind)
		_expect(
			path.begins_with("res://assets/sprites/tower/noncombat/")
			or (
				kind == "training"
				and path.begins_with("res://assets/ui/tower_training_screen/c01/")
			),
			"%s must resolve inside its canonical background root" % kind
		)
		_expect(not declared_paths.has(path), "%s must not share another node background path" % kind)
		declared_paths[path] = true
		_expect(ResourceLoader.exists(path, "Texture2D"), "%s approved background must be imported" % kind)

		var cold_peek: Dictionary = catalog.get_cached_resolution(kind)
		_expect(not bool(cold_peek.get("cached", true)), "%s draw-side peek must not probe the filesystem" % kind)
		_expect(bool(cold_peek.get("fallback_to_stage_background", false)), "%s cold peek must preserve the current stage background" % kind)

		var first: Dictionary = catalog.prewarm_node_kind(kind)
		var second: Dictionary = catalog.prewarm_node_kind(kind)
		_cold_prewarm_max_usec = maxi(_cold_prewarm_max_usec, int(first.get("cold_prewarm_usec", 0)))
		var texture := first.get("texture", null) as Texture2D
		_expect(bool(first.get("ready", false)), "%s approved background must be ready" % kind)
		_expect(not bool(first.get("fallback_to_stage_background", true)), "%s approved background must not use the stage fallback" % kind)
		_expect(
			str(first.get("reason", ""))
			== ("training_ui_bundle_ready" if kind == "training" else "texture_ready"),
			"%s must classify the promoted asset" % kind
		)
		_expect(texture != null, "%s must load a Texture2D" % kind)
		if texture != null:
			var expected_geometry: Vector2i = BITMAP_GEOMETRY_BY_KIND[kind]
			# 49e0df68c: the promoted C02 dojo covers the retained C01 bundle.
			if kind == "training" and bool(first.get("training_ui_c02_background", false)):
				expected_geometry = Vector2i(1920, 1080)
				_expect(str(first.get("background_path", "")) == "res://assets/ui/tower_training_screen/c02/tower_training_background_imagegen_c02.png", "C02 geometry belongs to the approved dojo source")
			_expect(
				Vector2i(texture.get_size()) == expected_geometry,
				"%s must retain its approved source geometry" % kind
			)
		_expect(bool(second.get("cache_hit", false)), "%s repeated prewarm must reuse the cached texture" % kind)
		_expect(int(second.get("cold_prewarm_usec", -1)) == 0, "%s cached prewarm must perform no cold work" % kind)

	var rest_path := catalog.resolve_declared_path("rest")
	_expect(rest_path == TowerNoncombatNodeBackgroundCatalog.REST_CAMP_PROCEDURAL_PATH, "rest must retain R4's procedural camp as its distinct route")
	_expect(not declared_paths.has(rest_path), "rest must retain a distinct resolved background identity")
	var rest: Dictionary = catalog.prewarm_node_kind("rest")
	_expect(bool(rest.get("ready", false)), "the existing procedural rest camp must be immediately ready")
	_expect(not bool(rest.get("fallback_to_stage_background", true)), "the procedural rest camp must not collapse into the stage fallback")

	var unknown_first: Dictionary = catalog.prewarm_node_kind("../unsafe")
	var unknown_second: Dictionary = catalog.prewarm_node_kind("another-unsafe-kind")
	_expect(bool(unknown_first.get("fallback_to_stage_background", false)), "unknown kinds must fail closed to the stage background")
	_expect(bool(unknown_second.get("cache_hit", false)), "unknown-kind misses must share one bounded negative-cache entry")

	var debug_state: Dictionary = catalog.get_debug_state()
	var attempts: Dictionary = debug_state.get("load_attempt_by_path", {})
	_expect(int(debug_state.get("filesystem_probe_count", -1)) == BITMAP_NODE_KINDS.size() - 1, "GRT-004: ordinary bitmap paths must hit the filesystem exactly once")
	_expect(int(debug_state.get("resource_load_count", -1)) == BITMAP_NODE_KINDS.size() - 1, "ordinary bitmap paths must load exactly once")
	for path_variant in declared_paths:
		if str(path_variant) == catalog.resolve_declared_path("training"):
			continue
		_expect(int(attempts.get(str(path_variant), 0)) == 1, "GRT-004: cached texture must own one load attempt for %s" % str(path_variant))
	var training_bundle: Dictionary = debug_state.get("training_ui_bundle", {})
	_expect(
		bool(training_bundle.get("bundle_ready", false))
		and int(training_bundle.get("load_attempt_count", -1)) == 4,
		"GRT-042: training background promotion must prewarm the atomic four-art bundle"
	)

	var owner_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd"
	)
	var renderer_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
	)
	renderer_source += FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_node_backdrop_renderer.gd"
	)
	_expect(owner_source.find("preload(\"res://assets") < 0, "the background owner must never const-preload approval-gated art")
	_expect(owner_source.find("ResourceLoader.exists") >= 0 and owner_source.find("ResourceLoader.load") >= 0, "the background owner must use guarded runtime loading")
	_expect(renderer_source.find("shop_arena_background_imagegen_v1.png") < 0, "renderers must not know background path literals")


func _verify_taiji_elder_import_contract() -> void:
	var source_path := ProjectSettings.globalize_path(
		TowerNoncombatNodeBackgroundCatalog.TAIJI_ELDER_BITMAP_PATH
	)
	var source_image := Image.load_from_file(source_path)
	_expect(
		source_image != null
		and not source_image.is_empty()
		and source_image.get_format() == Image.FORMAT_RGB8,
		"approved Taiji C01 must retain its opaque RGB8 source"
	)
	_expect(
		FileAccess.get_sha256(source_path).to_lower() == TAIJI_ELDER_APPROVED_SHA256,
		"approved Taiji C01 runtime bytes must match the control-tower seal"
	)
	if source_image != null and not source_image.is_empty():
		_expect(
			source_image.get_size() == BITMAP_GEOMETRY_BY_KIND["taiji_elder"],
			"Hyeon Nohak background must retain its approved separate-layer geometry"
		)
	var config := ConfigFile.new()
	_expect(
		config.load(TAIJI_ELDER_IMPORT_PATH) == OK,
		"Taiji candidate C must commit its editor-generated .png.import sidecar"
	)
	var remap_paths := PackedStringArray([
		str(config.get_value("remap", "path.bptc", "")),
		str(config.get_value("remap", "path.astc", "")),
	])
	var metadata: Dictionary = config.get_value("remap", "metadata", {})
	var dest_files_value: Variant = config.get_value("deps", "dest_files", [])
	var dest_files: Array = dest_files_value if dest_files_value is Array else []
	for remap_path in remap_paths:
		_expect(
			remap_path.begins_with(
				"res://.godot/imported/hyeon_nohak_background_imagegen_v1.png-"
			)
			and remap_path.ends_with(".ctex"),
			"approved Taiji C01 sidecar must declare both generated VRAM remaps"
		)
	_expect(
		str(config.get_value("remap", "importer", "")) == "texture"
		and str(config.get_value("remap", "type", "")) == "CompressedTexture2D"
		and str(config.get_value("deps", "source_file", ""))
		== TowerNoncombatNodeBackgroundCatalog.TAIJI_ELDER_BITMAP_PATH
		and dest_files.size() == remap_paths.size()
		and dest_files.has(remap_paths[0])
		and dest_files.has(remap_paths[1]),
		"Taiji sidecar importer, source, dest_files, and remap must form one exact export chain"
	)
	# project.godot enables textures/vram_compression/import_etc2_astc, so the
	# editor materializes BOTH remaps. Only BPTC is load-bearing for the shipping
	# Windows Desktop preset (texture_format/etc2_astc=false), and .godot/imported
	# is gitignored machine-local cache, so this seal opens the desktop remap only
	# rather than coupling a repo-content contract to a regenerable cache file.
	var desktop_ctex := FileAccess.open(remap_paths[0], FileAccess.READ)
	_expect(
		desktop_ctex != null and desktop_ctex.get_length() > 0,
		"approved Taiji C01 desktop VRAM remap must exist and be nonempty"
	)
	_expect(
		int(config.get_value("params", "compress/mode", -1)) == 2
		and bool(config.get_value("params", "compress/high_quality", false))
		and bool(metadata.get("vram_texture", false))
		and not bool(config.get_value("params", "mipmaps/generate", true))
		and int(config.get_value("params", "process/size_limit", -1)) == 0,
		"Hyeon Nohak background must use the documented high-quality VRAM import policy"
	)


func _verify_missing_asset_fallback() -> void:
	var missing_catalog := TowerNoncombatNodeBackgroundCatalog.new(
		func(_path: String) -> bool: return false,
		func(_path: String) -> Resource: return null
	)
	var first: Dictionary = missing_catalog.prewarm_node_kind("shop")
	var second: Dictionary = missing_catalog.prewarm_node_kind("shop")
	_expect(bool(first.get("fallback_to_stage_background", false)), "a missing approved bitmap must preserve the current stage background")
	_expect(str(first.get("reason", "")) == "missing_asset", "a failed existence probe must retain the missing_asset reason")
	_expect(first.get("texture", null) == null, "a missing bitmap must not fabricate a texture")
	_expect(bool(second.get("cache_hit", false)), "a missing bitmap must retain the GRT-004 negative cache")
	var debug_state: Dictionary = missing_catalog.get_debug_state()
	_expect(int(debug_state.get("filesystem_probe_count", -1)) == 1, "a cached missing bitmap must execute one existence probe")
	_expect(int(debug_state.get("resource_load_count", -1)) == 0, "a missing bitmap must not call the resource loader")

	var taiji_first: Dictionary = missing_catalog.prewarm_node_kind("taiji_elder")
	var taiji_second: Dictionary = missing_catalog.prewarm_node_kind("taiji_elder")
	_expect(
		bool(taiji_first.get("ready", false))
		and str(taiji_first.get("source", ""))
		== TowerNoncombatNodeBackgroundCatalog.SOURCE_PROCEDURAL
		and not bool(taiji_first.get("fallback_to_stage_background", true))
		and str(taiji_first.get("reason", "")) == "procedural_fallback",
		"reverse leg: a missing Taiji bitmap must restore the retained procedural scene"
	)
	_expect(
		bool(taiji_second.get("cache_hit", false)),
		"reverse leg: the missing Taiji bitmap must keep one bounded negative lookup"
	)


func _verify_flow_owner_prewarm_bridge_and_order() -> void:
	var flow := TowerAscentFlowOwner.new()
	var cold: Dictionary = flow.get_noncombat_node_background_resolution("shop")
	_expect(not bool(cold.get("cached", true)), "the production flow must begin without a draw-time filesystem probe")
	var warmed: Dictionary = flow.call("_prewarm_noncombat_node_background", "shop")
	_expect(bool(warmed.get("ready", false)), "the production flow bridge must expose promoted art")
	_expect(not bool(warmed.get("fallback_to_stage_background", true)), "the production flow bridge must not fall back when promoted art is ready")
	var cached: Dictionary = flow.get_noncombat_node_background_resolution("shop")
	_expect(bool(cached.get("cached", false)), "the production flow bridge must expose the warmed cache")

	var map_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"
	)
	var resolve_body := _function_body(map_source, "func _resolve_route_target(")
	var prewarm_index := resolve_body.find("_prewarm_noncombat_node_background(")
	var background_kind_index := resolve_body.find(
		"_resolve_background_kind_for_graph_node(target_node)"
	)
	var transition_index := resolve_body.find("_phase = PHASE_MAP_TRANSITION")
	_expect(prewarm_index >= 0, "the route-selection production owner must prewarm the chosen noncombat kind")
	_expect(
		background_kind_index >= 0 and prewarm_index > background_kind_index and transition_index > prewarm_index,
		"GRT-003: the resolved background kind must prewarm before MAP_TRANSITION begins"
	)


func _verify_snapshot_restore_rewarms_before_surface_use() -> void:
	var snapshot_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd"
	)
	var entry_body := _function_body(snapshot_source, "func restore_snapshot(")
	_expect(entry_body.contains("_restore_snapshot_without_save"),
		"public restore must delegate through the save-suppressed restore owner")
	var restore_body := _function_body(snapshot_source, "func _restore_snapshot_without_save(")
	_expect(
		restore_body.find("_resolve_background_kind_for_graph_node(selected_node)") >= 0,
		"a MAP_TRANSITION snapshot restore must rebuild the selected-node cache"
	)
	_expect(
		restore_body.find("_resolve_background_kind_for_graph_node(current_node)") >= 0
		and restore_body.find("_prewarm_noncombat_node_background(background_kind)") >= 0,
		"a NODE_MODAL snapshot restore must rebuild the current-node cache"
	)


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_func := source.find("\nfunc ", start + signature.length())
	return source.substr(start) if next_func < 0 else source.substr(start, next_func - start)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
