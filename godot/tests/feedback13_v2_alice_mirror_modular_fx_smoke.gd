extends SceneTree

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const AliceMirrorFixture := preload(
	"res://tests/support/feedback13_alice_mirror_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)

var _failures: Array[String] = []


class DrawHarness:
	extends Node2D

	var fixture: Object = null
	var context: Dictionary = {}
	var ball_active := true

	func _draw() -> void:
		fixture.draw_production(self, context, Vector2(VIEW_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var fixture := AliceMirrorFixture.new()
	fixture.build()
	var status: Dictionary = fixture.get_fx_status()
	_expect(bool(status.get("assets_prewarmed", false)), "production Stage 3 prewarm must build the modular texture pieces")
	_expect(bool(status.get("shader_ready", false)), "production Stage 3 prewarm must load the mirror shader")
	_expect(
		bool(status.get("prewarm_complete", false))
		and str(status.get("shader_load_route", "")) == "dynamic_resource"
		and str(status.get("shader_path", ""))
		== "res://shaders/stage3_alice_mirror_field.gdshader",
		"Alice mirror shader must load dynamically during the production prewarm"
	)
	_expect(bool(status.get("children_built", false)), "production Stage 3 prewarm must allocate shader/particle children off the visible frame")
	_expect(
		bool(status.get("approved_identity_textures_promoted", false))
		and str(status.get("texture_piece_source", "")) == "approved_imagegen_v1"
		and int(status.get("identity_bitmap_piece_count", 0)) == 3
		and status.get("identity_grid", Vector2i.ZERO) == Vector2i(3, 1)
		and status.get("identity_cell_size", Vector2i.ZERO) == Vector2i(724, 724)
		and int(status.get("identity_frame_count", 0)) == 3,
		"approved wave/shard/crack atlas must prewarm all three fallback pieces"
	)
	_expect(
		str(status.get("identity_bitmap_runtime_role", ""))
		== "resource_load_failure_fallback",
		"Alice identity atlas must be classified as fallback-only"
	)
	var atlas_path := str(status.get("identity_atlas_path", ""))
	var source_image := Image.new()
	_expect(
		atlas_path == (
			"res://assets/sprites/stage3/effects/"
			+ "stage3_alice_mirror_identity_3piece_imagegen_v1.png"
		)
		and source_image.load(atlas_path) == OK
		and source_image.get_size() == Vector2i(2172, 724),
		"approved Alice atlas source geometry must stay pinned at 3 x 724-square cells"
	)
	_expect(
		_verify_imported_texture_contract(atlas_path),
		"approved Alice atlas must have a VRAM-compressed alpha-safe imported texture"
	)
	_expect(
		_verify_identity_manifest(status),
		"Alice atlas manifest must pin grid, prewarm, blend, import, and fallback ownership"
	)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)
	for fps in [48, 144]:
		Engine.max_fps = fps
		canvas.context = fixture.build_active_context(1.5, layout)
		if OS.get_environment("FEEDBACK13_V2_REVERSE") == "1":
			canvas.context = fixture.build_inactive_context(layout)
		_expect(
			not canvas.context.is_empty()
			and bool(fixture.last_trigger_result.get("stage3_alice_mirror_active", false))
			and not bool(fixture.last_trigger_result.get("alice_mirror_triggered", false)),
			"public update route must auto-activate Alice mirror world"
		)
		var judgment_before: Dictionary = fixture.get_judgment_snapshot()
		canvas.queue_redraw()
		await process_frame
		canvas.queue_redraw()
		await process_frame
		status = fixture.get_fx_status()
		var frame_layers: Dictionary = status.get("frame_layer_invocations", {})
		_expect(
			str(status.get("background_render_route", ""))
			== "modular_shader_particles_primary"
			and int(frame_layers.get("legacy_identity_bitmap", -1)) == 0
			and int(frame_layers.get("legacy_procedural", -1)) == 0,
			"healthy production draw must invoke zero legacy Alice identity layers"
		)
		_expect(bool(status.get("active", false)), "production BattleSceneDrawer route must activate the modular host")
		_expect(bool(status.get("visible", false)), "active mirror host must remain visible under forced LOD")
		_expect(int(status.get("particle_amount", 0)) > 0, "forced LOD must retain nonzero mirror shimmer particles")
		var expected_lod := "fps_cap" if fps == 48 else "high_refresh"
		_expect(
			str(status.get("lod_reason", "")) == expected_lod,
			"%d FPS draw must traverse the %s LOD route" % [fps, expected_lod]
		)
		_expect(
			fixture.get_judgment_snapshot() == judgment_before,
			"production rendering must not mutate Alice judgment state"
		)
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 4
		and int(route_status.get("scene_context_build_count", 0)) >= 4
		and int(route_status.get("actor_context_build_count", 0)) >= 4
		and int(route_status.get("stage_router_actor_lookup_count", 0)) >= 4,
		"UI-004 must traverse BattleSceneDrawer -> playfield drawer -> stage router"
	)
	canvas.context = fixture.build_inactive_context(layout)
	canvas.queue_redraw()
	await process_frame
	status = fixture.get_fx_status()
	_expect(not bool(status.get("active", true)), "production inactive draw must tear down host activity")
	_expect(not bool(status.get("visible", true)), "expired mirror effect must not leak a detached host")
	fixture.reset_renderer()
	status = fixture.get_fx_status()
	_expect(not bool(status.get("active", true)), "Stage 3 reset must preserve teardown")
	Engine.max_fps = old_max_fps
	viewport.queue_free()
	await process_frame
	if _failures.is_empty():
		print("feedback13_v2_alice_mirror_bitmap_seal: pieces=3 grid=3x1 source=approved_imagegen_v1")
		print("feedback13_v2_alice_mirror_modular_fx_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_imported_texture_contract(source_path: String) -> bool:
	var import_config := ConfigFile.new()
	if import_config.load("%s.import" % source_path) != OK:
		return false
	if str(import_config.get_value("remap", "importer", "")) != "texture":
		return false
	if str(import_config.get_value("remap", "type", "")) != "CompressedTexture2D":
		return false
	if str(import_config.get_value("deps", "source_file", "")) != source_path:
		return false
	if int(import_config.get_value("params", "compress/mode", -1)) != 2:
		return false
	if not bool(import_config.get_value("params", "compress/high_quality", false)):
		return false
	if not bool(import_config.get_value("params", "process/fix_alpha_border", false)):
		return false
	if bool(import_config.get_value("params", "mipmaps/generate", true)):
		return false
	if int(import_config.get_value("params", "process/size_limit", -1)) != 0:
		return false
	var destinations_value: Variant = import_config.get_value("deps", "dest_files", [])
	if not (destinations_value is Array) or (destinations_value as Array).is_empty():
		return false
	var destinations := destinations_value as Array
	var destination_paths: Array[String] = []
	for destination_value: Variant in destinations:
		var destination := str(destination_value)
		if (
			destination.is_empty()
			or not destination.ends_with(".ctex")
			or not FileAccess.file_exists(destination)
		):
			return false
		destination_paths.append(destination)
	var remap_paths: Array[String] = []
	for key_value: Variant in import_config.get_section_keys("remap"):
		var key := str(key_value)
		if key == "path" or key.begins_with("path."):
			var remap_path := str(import_config.get_value("remap", key, ""))
			if not remap_path.is_empty():
				remap_paths.append(remap_path)
	if remap_paths.is_empty():
		return false
	for remap_path in remap_paths:
		if remap_path not in destination_paths or not FileAccess.file_exists(remap_path):
			return false
	return true


func _verify_identity_manifest(status: Dictionary) -> bool:
	var manifest_path := str(status.get("identity_manifest_path", ""))
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not (parsed is Dictionary):
		return false
	var manifest := parsed as Dictionary
	var atlas_value: Variant = manifest.get("atlas", {})
	var runtime_value: Variant = manifest.get("runtime_contract", {})
	var import_value: Variant = manifest.get("import_policy", {})
	if not (atlas_value is Dictionary and runtime_value is Dictionary and import_value is Dictionary):
		return false
	var atlas := atlas_value as Dictionary
	var runtime := runtime_value as Dictionary
	var import_policy := import_value as Dictionary
	var cell_size_value: Variant = atlas.get("cell_size", [])
	var frame_roles_value: Variant = atlas.get("frame_roles", [])
	return (
		int(atlas.get("cols", 0)) == 3
		and int(atlas.get("rows", 0)) == 1
		and int(atlas.get("frames", 0)) == 3
		and cell_size_value is Array
		and (cell_size_value as Array) == [724.0, 724.0]
		and frame_roles_value is Array
		and (frame_roles_value as Array) == ["wave", "shard", "crack"]
		and status.get("identity_frame_roles", []) == frame_roles_value
		and str(runtime.get("prewarm_owner", ""))
		== "res://scripts/stages/stage3/stage3_alice_mirror_fx_host.gd::prewarm_assets"
		and str(runtime.get("primary_owner", ""))
		== "res://scripts/stages/stage3/stage3_alice_mirror_fx_host.gd::sync_effect"
		and str(runtime.get("draw_owner", ""))
		== "res://scripts/stages/stage3/stage3_alice_mirror_presentation.gd::draw_background"
		and str(runtime.get("runtime_role", "")) == "resource_load_failure_fallback"
		and str(runtime.get("fallback_owner", ""))
		== "res://scripts/stages/stage3/stage3_alice_mirror_presentation.gd"
		and str(runtime.get("fallback_trigger", ""))
		== "modular_shader_or_particle_resource_unavailable"
		and not str(runtime.get("blend", "")).is_empty()
		and str(runtime.get("fallback_source", ""))
		== "identity_bitmap_then_procedural_wave_bands_mirror_shards_and_concentric_waves"
		and int(import_policy.get("compress_mode", -1)) == 2
		and bool(import_policy.get("compress_high_quality", false))
		and bool(import_policy.get("fix_alpha_border", false))
		and not bool(import_policy.get("mipmaps_generate", true))
		and int(import_policy.get("size_limit", -1)) == 0
		and str(import_policy.get("load_route", ""))
		== "ProjectResourceLoader.load_imported_texture"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
