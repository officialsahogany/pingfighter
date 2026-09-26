extends SceneTree

const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentMapIconography := preload(
	"res://scripts/tower_ascent/tower_ascent_map_iconography.gd"
)
const TowerAscentBossRegistry := preload(
	"res://scripts/tower_ascent/tower_ascent_boss_registry.gd"
)
const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const NONCOMBAT_ICON_CASES := [
	{"kind": "shop", "filename": "node_shop_imagegen_v1.png"},
	{"kind": "training", "filename": "node_training_imagegen_v1.png"},
	{"kind": "fallen_monk", "filename": "node_fallen_monk_imagegen_v1.png"},
	{"kind": "guardian_spring", "filename": "node_guardian_spring_imagegen_v1.png"},
	{"kind": "rest", "filename": "node_rest_imagegen_v1.png"},
	{"kind": "question", "filename": "node_question_imagegen_v1.png"},
	{"kind": "map_hint", "filename": "map_hint_imagegen_v1.png"},
]
const QUESTION_ICON_IMPORT_PATH := (
	"res://assets/sprites/tower/map_icons/node_question_imagegen_v1.png.import"
)

var _failures: Array[String] = []


func _init() -> void:
	_verify_deterministic_path_contract()
	_verify_promoted_noncombat_icons_hide_names()
	_verify_question_icon_import_contract()
	_verify_every_ported_boss_has_one_unique_icon_and_hides_its_name()
	_verify_boss_lookup_cache_bypasses_noncombat_draws()
	_verify_missing_asset_negative_cache_and_label_fallback()
	_verify_renderer_uses_one_owner_without_preloaded_icons()
	_verify_map_input_consumer_audit_and_top_corner_counterproof()
	if _failures.is_empty():
		print("tower_map_iconography_contract_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_deterministic_path_contract() -> void:
	var iconography := TowerAscentMapIconography.new()
	_expect(
		iconography.resolve_icon_path("shop")
		== "res://assets/sprites/tower/map_icons/node_shop_imagegen_v1.png",
		"shop must resolve through the canonical node icon path"
	)
	_expect(
		iconography.resolve_icon_path("combat", "molewang")
		== "res://assets/sprites/tower/map_icons/boss_molewang_imagegen_v1.png",
		"combat plus boss_id must resolve one deterministic boss path"
	)
	_expect(
		iconography.resolve_icon_path("enraged", "molewang")
		== iconography.resolve_icon_path("combat", "molewang"),
		"enraged state must preserve the boss identity icon"
	)
	_expect(
		iconography.resolve_boss_id_for_node({
			"id": "teddy-bear-contract",
			"kind": "combat",
			"boss_slot_id": "floor_03_teddy_bear",
		})
		== "teddy_bear",
		"the registry slot adapter must preserve the unique visual boss identity"
	)
	_expect(
		iconography.resolve_boss_id_for_node({
			"id": "shell-contract",
			"kind": "combat",
			"boss_slot_id": "floor_04_shell_02",
			"standin": {"stage": 4, "boss_id": "ponk"},
		}) == "ponk",
		"shell slots must render the approved icon for their actual stand-in identity"
	)
	_expect(
		iconography.resolve_icon_path("combat", "../unsafe").is_empty(),
		"unsafe identifiers must fail closed instead of escaping the icon root"
	)


func _verify_promoted_noncombat_icons_hide_names() -> void:
	var iconography := TowerAscentMapIconography.new()
	for case_variant in NONCOMBAT_ICON_CASES:
		var case: Dictionary = case_variant
		var kind := str(case.get("kind", ""))
		var expected_path := "%s/%s" % [
			TowerAscentMapIconography.ICON_ROOT,
			str(case.get("filename", "")),
		]
		var presentation := iconography.resolve_presentation(kind, "", "stale name")
		_expect(
			str(presentation.get("icon_path", "")) == expected_path,
			"%s must resolve its approved runtime filename" % kind
		)
		_expect_promoted_texture(presentation, kind)
		_expect(
			str(presentation.get("fallback_label", "")).is_empty(),
			"%s must replace the name string when its approved icon exists" % kind
		)
		if kind == "question":
			var texture := presentation.get("icon_texture", null) as Texture2D
			_expect(
				texture != null and texture.get_size() == Vector2(256.0, 256.0),
				"question candidate B must retain the canonical 256x256 runtime geometry"
			)
			_verify_question_icon_alpha(expected_path)


func _verify_question_icon_alpha(path: String) -> void:
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	_expect(image != null and not image.is_empty(), "question candidate B source PNG must decode")
	if image == null or image.is_empty():
		return
	_expect(
		image.get_format() == Image.FORMAT_RGBA8,
		"question candidate B must retain its alpha-bearing RGBA8 source"
	)
	var edge_alpha_count := 0
	for x in range(image.get_width()):
		if image.get_pixel(x, 0).a > 0.01:
			edge_alpha_count += 1
		if image.get_pixel(x, image.get_height() - 1).a > 0.01:
			edge_alpha_count += 1
	for y in range(1, image.get_height() - 1):
		if image.get_pixel(0, y).a > 0.01:
			edge_alpha_count += 1
		if image.get_pixel(image.get_width() - 1, y).a > 0.01:
			edge_alpha_count += 1
	_expect(edge_alpha_count == 0, "question candidate B must keep every runtime edge transparent")
	_expect(
		image.get_pixel(0, 0).a <= 0.01
		and image.get_pixel(image.get_width() - 1, image.get_height() - 1).a <= 0.01,
		"question candidate B must not retain a baked checkerboard in its corners"
	)


func _verify_question_icon_import_contract() -> void:
	var config := ConfigFile.new()
	_expect(
		config.load(QUESTION_ICON_IMPORT_PATH) == OK,
		"question candidate B must commit its editor-generated .png.import sidecar"
	)
	var remap_path := str(config.get_value("remap", "path", ""))
	var metadata: Dictionary = config.get_value("remap", "metadata", {})
	var dest_files_value: Variant = config.get_value("deps", "dest_files", [])
	var dest_files: Array = dest_files_value if dest_files_value is Array else []
	_expect(
		remap_path.begins_with("res://.godot/imported/node_question_imagegen_v1.png-")
		and remap_path.ends_with(".ctex"),
		"question candidate B sidecar must declare its generated .ctex remap"
	)
	_expect(
		str(config.get_value("remap", "importer", "")) == "texture"
		and str(config.get_value("remap", "type", "")) == "CompressedTexture2D"
		and str(config.get_value("deps", "source_file", ""))
		== TowerAscentMapIconography.NODE_ICON_PATH_BY_KIND["question"]
		and dest_files.size() == 1
		and str(dest_files[0]) == remap_path,
		"question sidecar importer, source, dest_files, and remap must form one exact export chain"
	)
	var ctex := FileAccess.open(remap_path, FileAccess.READ)
	_expect(
		ctex != null and ctex.get_length() > 0,
		"question candidate B remap .ctex must exist and be nonempty"
	)
	_expect(
		int(config.get_value("params", "compress/mode", -1)) == 0
		and not bool(metadata.get("vram_texture", true))
		and not bool(config.get_value("params", "mipmaps/generate", true))
		and bool(config.get_value("params", "process/fix_alpha_border", false))
		and int(config.get_value("params", "process/size_limit", -1)) == 0,
		"256x256 alpha icon must use lossless 2D import, fixed alpha border, no mipmaps or size clamp"
	)


func _verify_every_ported_boss_has_one_unique_icon_and_hides_its_name() -> void:
	var renderer := TowerAscentFlowRenderer.new()
	var boss_registry := TowerAscentBossRegistry.new()
	var seen_icon_paths: Dictionary = {}
	var ported_count := 0
	for floor_number_variant in TowerAscentBossRegistry.FLOOR_BOSS_SLOTS:
		var floor_number := int(floor_number_variant)
		for slot in boss_registry.get_floor_slots(floor_number):
			if str(slot.get("status", "")) != TowerAscentBossRegistry.STATUS_PORTED:
				continue
			ported_count += 1
			var slot_id := str(slot.get("slot_id", ""))
			var display_name := str(slot.get("display_name", ""))
			var presentation := renderer.build_map_icon_presentation({
				"id": "ported-icon-%s" % slot_id,
				"kind": "combat",
				"label": display_name,
				"boss_slot_id": slot_id,
				"standin": boss_registry.get_standin(slot_id),
			})
			var icon_path := str(presentation.get("icon_path", ""))
			_expect(not seen_icon_paths.has(icon_path), "%s must not share another boss icon" % slot_id)
			seen_icon_paths[icon_path] = true
			_expect_promoted_texture(presentation, slot_id)
			_expect(
				str(presentation.get("fallback_label", "")).is_empty(),
				"%s must hide only its name text while keeping its unique icon" % slot_id
			)
	_expect(
		ported_count >= 14 and ported_count <= 8 * TowerAscentBossRegistry.MAX_BOSS_SLOTS_PER_FLOOR,
		"the playable roster must retain its shipped bosses and allow up to three per floor"
	)
	_expect(seen_icon_paths.size() == ported_count, "every real boss must own one unique icon path")


func _verify_boss_lookup_cache_bypasses_noncombat_draws() -> void:
	var renderer := TowerAscentFlowRenderer.new()
	for case_variant in NONCOMBAT_ICON_CASES:
		var case: Dictionary = case_variant
		renderer.build_map_icon_presentation({
			"id": "noncombat-cache-%s" % str(case.get("kind", "")),
			"kind": str(case.get("kind", "")),
			"label": "cache bypass",
		})
	var bypass_state := renderer.get_map_icon_cache_debug_state()
	_expect(
		int(bypass_state.get("boss_registry_resolve_count", -1)) == 0
		and int(bypass_state.get("boss_node_cache_count", -1)) == 0,
		"noncombat draw presentation must bypass boss registry resolution and node caching"
	)

	var iconography := TowerAscentMapIconography.new()
	var boss_registry := TowerAscentBossRegistry.new()
	var combat_node := {
		"id": "boss-cache-gaksital",
		"kind": "combat",
		"boss_slot_id": "floor_01_gaksital",
		"standin": boss_registry.get_standin("floor_01_gaksital"),
	}
	_expect(
		iconography.resolve_boss_id_for_node(combat_node) == "gaksital"
		and iconography.resolve_boss_id_for_node(combat_node) == "gaksital",
		"repeated combat-node lookup must preserve the resolved icon"
	)
	var cached_state := iconography.get_debug_state()
	_expect(
		int(cached_state.get("boss_registry_resolve_count", -1)) == 1
		and int(cached_state.get("boss_node_cache_count", -1)) == 1,
		"one combat node id must perform one registry resolution before cache hits"
	)
	combat_node["standin"] = boss_registry.get_standin("floor_01_podo")
	iconography.invalidate_boss_node_cache("boss-cache-gaksital")
	_expect(
		iconography.resolve_boss_id_for_node(combat_node) == "podo"
		and int(iconography.get_debug_state().get("boss_registry_resolve_count", -1)) == 2,
		"explicit node invalidation must permit one fresh identity resolution"
	)
	var owner_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_map_iconography.gd"
	)
	_expect(
		_function_body(owner_source, "func resolve_boss_id_for_node").find(
			"TowerAscentBossRegistry.new()"
		) < 0,
		"the draw-time boss resolver must reuse its member registry without allocation"
	)
	_expect(
		_function_body(owner_source, "func resolve_boss_id_for_node").find(
			"strip_edges()"
		) < 0,
		"the draw-time boss resolver must not allocate normalized node or slot strings"
	)


func _verify_missing_asset_negative_cache_and_label_fallback() -> void:
	var renderer := TowerAscentFlowRenderer.new()
	var missing_node := {
		"id": "missing-icon-contract-probe",
		"kind": "combat",
		"label": "계약 폴백 보스",
		"boss_slot_id": "floor_99_missing_contract_probe",
		"standin": {
			"stage": 99,
			"boss_id": "missing_contract_probe",
			"variant": "missing_contract_probe",
		},
	}
	var first: Dictionary = renderer.build_map_icon_presentation(missing_node)
	var second: Dictionary = renderer.build_map_icon_presentation(missing_node)
	var missing_path := str(first.get("icon_path", ""))
	_expect(not missing_path.is_empty(), "the negative leg must resolve a reserved path")
	_expect(not FileAccess.file_exists(missing_path), "the negative leg path must remain absent")
	_expect(first.get("icon_texture", null) == null, "an absent icon must not fabricate a texture")
	_expect(str(first.get("fallback_label", "")) == "계약 폴백 보스", "an absent boss icon must preserve the current label")
	_expect(second == first, "a repeated missing lookup must reuse the cached presentation result")
	var debug_state: Dictionary = renderer.get_map_icon_cache_debug_state()
	var attempts: Dictionary = debug_state.get("load_attempt_by_path", {})
	_expect(int(attempts.get(missing_path, 0)) == 1, "GRT-004: a missing icon path must hit the filesystem exactly once")
	_expect(int(debug_state.get("miss_count", 0)) == 1, "the missing path must occupy one negative-cache entry")
	renderer.invalidate_map_icon_node_cache()
	var after_node_invalidation: Dictionary = renderer.build_map_icon_presentation(missing_node)
	var retained_state: Dictionary = renderer.get_map_icon_cache_debug_state()
	var retained_attempts: Dictionary = retained_state.get("load_attempt_by_path", {})
	_expect(
		after_node_invalidation == first
		and int(retained_attempts.get(missing_path, 0)) == 1
		and int(retained_state.get("miss_count", 0)) == 1,
		"runtime reset node invalidation must retain the texture negative cache without filesystem IO"
	)

	var shop_model: Dictionary = renderer.build_map_icon_presentation({
		"kind": "shop",
		"label": "stale fixture label",
	})
	_expect(shop_model.get("icon_texture", null) is Texture2D, "the promoted shop icon must load")
	_expect(str(shop_model.get("fallback_label", "")).is_empty(), "a present shop icon must replace its name string")


func _verify_renderer_uses_one_owner_without_preloaded_icons() -> void:
	var owner_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_map_iconography.gd"
	)
	var renderer_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
	)
	var map_presentation_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_map_presentation_renderer.gd"
	)
	var flow_state_source := FileAccess.get_file_as_string(
		"res://scripts/tower_ascent/tower_ascent_flow_state.gd"
	)
	var visual_qa_source := FileAccess.get_file_as_string(
		"res://tools/tower_ascent_map_overlay_visual_qa.gd"
	)
	_expect(
		owner_source.find('preload("res://assets') < 0,
		"the icon owner must never const-preload reserved art"
	)
	_expect(owner_source.find("ResourceLoader.exists") >= 0 and owner_source.find("ResourceLoader.load") >= 0, "the icon owner must use guarded runtime loading")
	_expect(renderer_source.count("TowerAscentMapIconography.new()") == 1, "the renderer must own exactly one iconography resolver/cache")
	_expect(map_presentation_source.find("build_map_icon_presentation(node)") >= 0, "the map draw paths must consume the shared presentation contract")
	_expect(
		map_presentation_source.count('icon_presentation.get("fallback_label", "")') == 2,
		"fullscreen and playfield map paths must both retain the S1 label fallback"
	)
	var reset_body := _function_body(flow_state_source, "func _reset_runtime_state")
	_expect(
		reset_body.find("invalidate_map_icon_node_cache") >= 0
		and reset_body.find("clear_map_icon_cache") < 0,
		"flow reset must invalidate only boss-node identity memoization and preserve textures"
	)
	var missing_probe_body := _function_body(
		visual_qa_source,
		"func _inject_missing_icon_probe"
	)
	_expect(
		missing_probe_body.find('node["boss_slot_id"]') >= 0
		and missing_probe_body.find('node["standin"]') >= 0
		and missing_probe_body.find('node["map_icon_boss_id"]') < 0,
		"missing-icon visual QA must inject through the live stand-in identity resolver"
	)


func _verify_map_input_consumer_audit_and_top_corner_counterproof() -> void:
	var hit_consumer_sources: Array[String] = []
	_collect_sources_containing(
		"res://scripts",
		"get_node_index_at",
		hit_consumer_sources
	)
	_expect(
		hit_consumer_sources.is_empty(),
		"the read-only map must not acquire a label-dependent node hit consumer: %s"
		% str(hit_consumer_sources)
	)

	var radius := TowerAscentTuning.TEMP_MAP_OVERLAY_NODE_RADIUS
	var canonical_center := Vector2(240.0, 180.0)
	var top_corner_probe := canonical_center + Vector2(-1.0, -1.0).normalized() * (radius - 0.25)
	var drifted_center := canonical_center + Vector2(radius * 0.5, radius * 0.5)
	_expect(
		top_corner_probe.distance_to(canonical_center) <= radius,
		"GRT-022 top-corner probe must hit the canonical node circle"
	)
	_expect(
		top_corner_probe.distance_to(drifted_center) > radius,
		"GRT-022 top-corner probe must reject a label-coupled shifted node circle"
	)
	_expect(
		canonical_center.distance_to(drifted_center) <= radius,
		"GRT-022 counterproof must show why a center-only probe would miss the drift"
	)


func _collect_sources_containing(
	directory_path: String,
	needle: String,
	result: Array[String]
) -> void:
	for filename in DirAccess.get_files_at(directory_path):
		if not filename.ends_with(".gd"):
			continue
		var source_path := directory_path.path_join(filename)
		if FileAccess.get_file_as_string(source_path).find(needle) >= 0:
			result.append(source_path)
	for child_directory in DirAccess.get_directories_at(directory_path):
		_collect_sources_containing(
			directory_path.path_join(child_directory),
			needle,
			result
		)


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	return SourceContractFunctionBody.extract(source, signature)


func _expect_promoted_texture(presentation: Dictionary, identity: String) -> void:
	var texture_value: Variant = presentation.get("icon_texture", null)
	_expect(texture_value is Texture2D, "%s must load a Texture2D from its approved asset" % identity)
	if texture_value is Texture2D:
		var texture := texture_value as Texture2D
		_expect(
			texture.get_width() == 256 and texture.get_height() == 256,
			"%s must retain the 256x256 runtime contract" % identity
		)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
