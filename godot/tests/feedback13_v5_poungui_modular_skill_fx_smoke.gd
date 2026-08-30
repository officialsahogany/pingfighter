extends SceneTree

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const TeddyState := preload(
	"res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd"
)
const PounguiFixture := preload(
	"res://tests/support/feedback13_poungui_fx_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)

var _failures: Array[String] = []


class DrawHarness:
	extends Node2D

	var fixture: Object = null
	var context: Dictionary = {}
	var surface: Dictionary = {}
	var ball_active := true

	func _draw() -> void:
		fixture.draw_production(self, context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var fixture := PounguiFixture.new()
	fixture.build()
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.fixture = fixture
	canvas.surface = layout.duplicate(true)
	viewport.add_child(canvas)
	var skills := ["cotton_throw", "cotton_bomb", "deadly_hug", "heart_beam"]
	for fps in [48, 144]:
		Engine.max_fps = fps
		for skill_id in skills:
			var context: Dictionary = fixture.build_skill_context(skill_id, layout)
			_expect(
				not context.is_empty(),
				"public boss-hit trigger must activate %s" % skill_id
			)
			if OS.get_environment("FEEDBACK13_V5_REVERSE") == "1":
				context["stage_boss_variant"] = "alice"
			var judgment_before: Dictionary = fixture.get_judgment_snapshot()
			canvas.context = context
			canvas.queue_redraw()
			await process_frame
			await process_frame
			var status: Dictionary = fixture.get_fx_status()
			_expect(
				str(status.get("render_route", "")) == "approved_modular_host"
				and int(status.get("legacy_skill_layer_invocation_total", -1)) == 0,
				"healthy production draw must invoke zero legacy Poungui skill layers"
			)
			_expect(
				bool(status.get("assets_prewarmed", false))
				and bool(status.get("shader_ready", false))
				and int(status.get("texture_piece_count", 0)) == 5
				and bool(status.get("children_built", false)),
				"production Stage 3 prewarm must build all modular texture/shader channels"
			)
			_expect(
				(status.get("active_skills", []) as Array) == [skill_id],
				"public %s trigger must project only its production visual channel" % skill_id
			)
			var piece_counts: Dictionary = status.get("visible_piece_counts", {})
			_expect(
				int(piece_counts.get(skill_id, 0)) > 0,
				"%s must retain at least one filled texture piece" % skill_id
			)
			_expect(
				bool(status.get("visible", false))
				and bool(status.get("inside_tree", false))
				and str(status.get("parent_name", "")) == str(canvas.name),
				"BattleSceneDrawer route must attach a visible host to its production canvas"
			)
			var expected_lod := "fps_cap" if fps == 48 else "high_refresh"
			_expect(
				str(status.get("lod_reason", "")) == expected_lod
				and int(status.get("particle_amount_total", 0)) == 32,
				"%d FPS production LOD must retain the declared reduced particle budget" % fps
			)
			_expect(
				status.get("screen_origin", Vector2.ZERO) == layout.get("game_offset", Vector2.ZERO)
				and is_equal_approx(
					float(status.get("render_scale", 0.0)),
					float(layout.get("render_scale", 0.0))
				),
				"screen-space host must consume the production game offset and render scale"
			)
			_expect(
				bool(status.get("approved_identity_textures_promoted", false))
				and str(status.get("texture_piece_source", "")) == "approved_imagegen_v1"
				and status.get("identity_grid", Vector2i.ZERO) == Vector2i(4, 1)
				and status.get("identity_cell_size", Vector2i.ZERO) == Vector2i(512, 512)
				and int(status.get("identity_frame_count", 0)) == 4
				and status.get("identity_frame_roles", []) == [
					"cotton_throw",
					"cotton_bomb",
					"deadly_hug",
					"heart_beam",
				],
				"approved Poungui runtime atlas must own four isolated padded cells"
			)
			_expect(
				fixture.get_judgment_snapshot() == judgment_before,
				"renderer synchronization must not mutate production judgments, cooldowns, or timers"
			)
	var status: Dictionary = fixture.get_fx_status()
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 8
		and int(route_status.get("scene_context_build_count", 0)) >= 8
		and int(route_status.get("actor_context_build_count", 0)) >= 8
		and int(route_status.get("stage_router_actor_lookup_count", 0)) >= 8,
		"UI-004 must traverse BattleSceneDrawer -> playfield drawer -> stage router"
	)
	var atlas_path := str(status.get("identity_atlas_path", ""))
	var source_image := Image.new()
	_expect(
		atlas_path == (
			"res://assets/sprites/stage3/effects/"
			+ "stage3_poungui_skill_fx_4cell_runtime_imagegen_v1.png"
		)
		and source_image.load(atlas_path) == OK
		and source_image.get_size() == Vector2i(2048, 512),
		"approved Poungui runtime atlas must remain a 2048x512 four-cell sheet"
	)
	_expect(
		_verify_imported_texture_contract(atlas_path),
		"approved Poungui atlas must have a VRAM-compressed alpha-safe imported texture"
	)
	_expect(
		_verify_identity_manifest(status),
		"Poungui manifest must pin isolated cells, prewarm, blend, import, and fallback ownership"
	)
	_verify_cooldown_contract()
	canvas.context = fixture.build_inactive_context(layout)
	canvas.queue_redraw()
	await process_frame
	status = fixture.get_fx_status()
	_expect(
		not bool(status.get("active", true))
		and not bool(status.get("visible", true)),
		"inactive production snapshot must tear down every modular channel"
	)
	fixture.reset_renderer()
	status = fixture.get_fx_status()
	_expect(
		not bool(status.get("active", true)),
		"Stage 3 actor reset must preserve detached-host cleanup"
	)
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print("feedback13_v5_poungui_bitmap_seal: frames=4 grid=4x1 source=approved_imagegen_v1")
		print("feedback13_v5_poungui_modular_skill_fx_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_cooldown_contract() -> void:
	_expect(
		is_equal_approx(TeddyState.COTTON_THROW_COOLDOWN_SEC, 10.0)
		and is_equal_approx(TeddyState.COTTON_BOMB_COOLDOWN_SEC, 12.0)
		and is_equal_approx(TeddyState.DEADLY_HUG_COOLDOWN_SEC, 15.0)
		and is_equal_approx(TeddyState.HEART_BEAM_COOLDOWN_SEC, 8.0),
		"B6-owned Poungui cooldown constants must remain 10/12/15/8 seconds"
	)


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
	var atlas_value: Variant = manifest.get("runtime_atlas", {})
	var isolation_value: Variant = manifest.get("offline_isolation", {})
	var runtime_value: Variant = manifest.get("runtime_contract", {})
	var import_value: Variant = manifest.get("import_policy", {})
	if not (
		atlas_value is Dictionary
		and isolation_value is Dictionary
		and runtime_value is Dictionary
		and import_value is Dictionary
	):
		return false
	var atlas := atlas_value as Dictionary
	var isolation := isolation_value as Dictionary
	var runtime := runtime_value as Dictionary
	var import_policy := import_value as Dictionary
	var edge_alpha_value: Variant = isolation.get("edge_alpha_pixels_per_cell", [])
	var atlas_size_value: Variant = atlas.get("size", [])
	var cell_size_value: Variant = atlas.get("cell_size", [])
	var frame_roles_value: Variant = atlas.get("frame_roles", [])
	return (
		int(atlas.get("cols", 0)) == 4
		and int(atlas.get("rows", 0)) == 1
		and int(atlas.get("frames", 0)) == 4
		and atlas_size_value is Array
		and (atlas_size_value as Array) == [2048.0, 512.0]
		and cell_size_value is Array
		and (cell_size_value as Array) == [512.0, 512.0]
		and frame_roles_value is Array
		and (frame_roles_value as Array) == [
			"cotton_throw",
			"cotton_bomb",
			"deadly_hug",
			"heart_beam",
		]
		and status.get("identity_frame_roles", []) == frame_roles_value
		and int(isolation.get("source_segments_overlap_pixels", -1)) == 0
		and edge_alpha_value is Array
		and (edge_alpha_value as Array) == [0.0, 0.0, 0.0, 0.0]
		and str(runtime.get("prewarm_owner", ""))
		== "res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd::prewarm_assets"
		and str(runtime.get("draw_owner", ""))
		== "res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd::sync_effect"
		and str(runtime.get("fallback_owner", ""))
		== "res://scripts/stages/stage3/stage3_variant_boss_renderer.gd::draw"
		and str(runtime.get("fallback_trigger", ""))
		== "approved_identity_atlas_unavailable_or_invalid"
		and not str(runtime.get("blend", "")).is_empty()
		and str(runtime.get("fallback_source", ""))
		== "legacy_procedural_cotton_throw_cotton_bomb_deadly_hug_and_heart_beam_canvas_layers"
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
