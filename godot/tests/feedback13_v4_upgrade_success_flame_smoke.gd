extends SceneTree

const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const FLAME_ATLAS_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_success_flame_3piece_runtime_imagegen_v1.png"
)
const FLAME_MANIFEST_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_success_flame_3piece_runtime_imagegen_v1_manifest.json"
)
const EXPECTED_SOURCE_SHA256 := (
	"78F0614AA1314134BD81402570A80A691024455DE03B1404974BE0EBC96C245B"
)
const EXPECTED_RUNTIME_SHA256 := (
	"CDBAD02AFE8099DFC9937F36185521FB4A69C524150276539E774AA9A59D21F0"
)
# Roles per cut while the AutoSprite flipbook is promoted (the shipped route).
const EXPECTED_ROLES_BY_CUT := {
	"ignition": ["motion_flame"],
	"wreath": ["motion_flame"],
	"burst": ["motion_flame", "circular_impact"],
}
# What the 3-piece atlas still supplies on that route, and its full static map
# when the flipbook is unavailable.
const EXPECTED_ATLAS_SUPPLIED_ROLES := {
	"burst": ["circular_impact"],
}
const EXPECTED_ATLAS_FALLBACK_ROLES := {
	"ignition": ["lower_crescent"],
	"wreath": ["lower_crescent", "flame_crown"],
	"burst": ["flame_crown", "circular_impact"],
}
const UpgradeFlameHost := preload("res://scripts/hud/tower_reward_upgrade_success_fx_host.gd")
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const MOTION_SHEET_PATH := "res://assets/ui/runtime_perk/tower_reward_upgrade_success_flame_motion_24f_autosprite_v1.png"
const MOTION_MANIFEST_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_success_flame_motion_24f_autosprite_v1_manifest.json"
)
const EXPECTED_MOTION_SHA256 := (
	"98A15DDFC4DA345DA5B20D9C560AAE257EAFA24D058595DF3E40FA388E3D9D83"
)
const EXPECTED_MOTION_SHEET_SIZE := Vector2i(3864, 3184)
const EXPECTED_MOTION_GRID := Vector2i(6, 4)
const EXPECTED_MOTION_CELL_SIZE := Vector2i(644, 796)
const EXPECTED_MOTION_FRAME_COUNT := 24
const MOTION_PIECE_NODE_NAME := "MotionFlamePiece"
const IMPACT_PIECE_NODE_NAME := "CircularImpactPiece"
const FLAME_SHADER_PATH := (
	"res://shaders/tower_reward_upgrade_success_flame.gdshader"
)
const EXPECTED_FLAME_BLEND := "mix_over_card"
const BURST_PARTICLE_NODE_NAME := "UpgradeFlameBurstParticles"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var fixture := UpgradeFixture.new()
	_expect(
		fixture.build(viewport, Vector2(VIEW_SIZE)),
		"production reward-pick fixture must start"
	)
	if fixture.reward_state != null:
		_verify_approved_asset_contract(
			fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
		)
		await _test_three_cut_production_seal(fixture)
		_test_exact_duration_and_no_retrigger(fixture)
		await _test_skip_through_production_input(fixture)
		_test_card_safe_blend_contract(fixture)
		_verify_motion_host_nodes(fixture)
	fixture.dispose()
	await _test_static_fallback_without_motion(viewport)
	await _test_map_preview_hides_without_reset(viewport)
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print("feedback13_v4_bitmap_seal: frames=3 grid=3x1 source=approved_imagegen_v1 motion=6x4x24")
		print("feedback13_v4_upgrade_success_flame_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _test_three_cut_production_seal(fixture: Object) -> void:
	_expect(
		fixture.open_upgrade_via_production_input(),
		"production BattleSceneInputController must open the upgrade modal"
	)
	var before_modal: Dictionary = fixture.get_modal()
	var before_layout: Dictionary = before_modal.get("layout", {}) as Dictionary
	var expected_transition_rect: Rect2 = before_layout.get(
		"transition_card_rect",
		Rect2()
	)
	var comparison_rects: Array = before_layout.get("card_rects", []) as Array
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	var reverse := OS.get_environment("FEEDBACK13_V4_REVERSE") == "1"
	var release_target := Vector2(-40.0, -40.0) if reverse else confirm_center
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(release_target, false)
	var success := _success_model(fixture)
	_expect(
		fixture.flow.upgrade_calls == 1
		and bool(success.get("active", false))
		and is_equal_approx(float(success.get("duration", 0.0)), 2.0),
		"production release must start exactly one two-second success presentation"
	)
	_expect(
		str(success.get("cut", "")) == "ignition"
		and (success.get("target_rect", Rect2()) as Rect2).has_area()
		and (success.get("target_rect", Rect2()) as Rect2).is_equal_approx(
			expected_transition_rect
		)
		and bool(success.get("cards_hidden", false))
		and str(success.get("display_stage", "")) == "current",
		"cut one must hide the comparison row and ignite around the centered current card"
	)
	var ignition_card: Dictionary = success.get("display_card", {}) as Dictionary
	_expect(
		int(success.get("source_level", 0)) == 2
		and int(success.get("target_level", 0)) == 3
		and int(ignition_card.get("base_level", 0)) == 2
		and int(ignition_card.get("display_level", 0)) == 3
		and str(ignition_card.get("role", "")) == "current"
		and bool(ignition_card.get("is_current_level", false)),
		"ignition must snapshot the pre-commit rank and preserve its effective-level values"
	)
	if comparison_rects.size() == 2:
		_expect(
			not expected_transition_rect.is_equal_approx(comparison_rects[0] as Rect2)
			and not expected_transition_rect.is_equal_approx(comparison_rects[1] as Rect2)
			and is_equal_approx(
				expected_transition_rect.get_center().x,
				(before_layout.get("card_band_rect", Rect2()) as Rect2).get_center().x
			),
			"success presentation must use its centered transition rect instead of either comparison slot"
		)
	_expect(
		bool(success.get("approved_flame_texture_promoted", false))
		and str(success.get("texture_piece_source", ""))
		== "approved_imagegen_v1",
		"state builder must read the renderer-owned approved flame source"
	)
	var judgment_before := _judgment_snapshot(fixture)
	Engine.max_fps = 48
	await _draw_and_expect_lod(fixture, "ignition", "fps_cap")
	_expect(
		_judgment_snapshot(fixture) == judgment_before,
		"ignition rendering must not mutate the production upgrade judgment"
	)
	_expect_motion_state(fixture, 0, 0.0, "ignition start")
	fixture.reward_state.update(0.25)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	_expect(
		is_equal_approx(float(_motion_status(fixture).get("motion_rise_reveal", -1.0)), 0.5),
		"the rise reveal must be half way through the ignition cut at 0.25 s"
	)
	fixture.reward_state.update(0.26)
	var wreath_success := _success_model(fixture)
	_expect(
		str(wreath_success.get("cut", "")) == "wreath"
		and str(wreath_success.get("display_stage", "")) == "current"
		and int((wreath_success.get("display_card", {}) as Dictionary).get(
			"base_level",
			0
		)) == 2,
		"cut two must sustain the wreath around the same centered current-card snapshot"
	)
	Engine.max_fps = 144
	judgment_before = _judgment_snapshot(fixture)
	await _draw_and_expect_lod(fixture, "wreath", "high_refresh")
	_expect(
		_judgment_snapshot(fixture) == judgment_before,
		"wreath rendering must not mutate the production upgrade judgment"
	)
	_expect_motion_state(fixture, 12, 1.0, "wreath at 0.51 s")
	# Reduced LOD is the default path for most players: frames must keep stepping.
	Engine.max_fps = 48
	fixture.reward_state.update(0.47)
	await _draw_and_expect_lod(fixture, "wreath", "fps_cap")
	_expect_motion_state(fixture, 23, 1.0, "last frame at 0.98 s under static LOD")
	fixture.reward_state.update(0.04)
	await _draw_and_expect_lod(fixture, "wreath", "fps_cap")
	_expect_motion_state(fixture, 0, 1.0, "loop wrap at 1.02 s under static LOD")
	fixture.reward_state.update(0.43)
	var burst_success := _success_model(fixture)
	_expect(
		str(burst_success.get("cut", "")) == "burst"
		and str(burst_success.get("display_stage", "")) == "upgraded"
		and bool(burst_success.get("cards_hidden", false))
		and int((burst_success.get("display_card", {}) as Dictionary).get(
			"base_level",
			0
		)) == 3
		and int((burst_success.get("display_card", {}) as Dictionary).get(
			"display_level",
			0
		)) == 4,
		"cut three must replace the centered current snapshot with the upgraded card by the end"
	)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	_expect(
		str(status.get("cut", "")) == "burst",
		"production drawer must synchronize the burst cut to the modular host"
	)
	_expect(
		status.get("visible_piece_roles", []) == EXPECTED_ROLES_BY_CUT["burst"],
		"burst cut must keep the flipbook under the approved circular impact"
	)
	_expect_motion_state(fixture, 10, 1.0, "burst at 1.45 s")
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 3
		and int(route_status.get("battle_scene_input_event_count", 0)) >= 4
		and bool(route_status.get("approved_flame_texture_promoted", false))
		and str(route_status.get("success_fx_source", "")) == "approved_imagegen_v1"
		and str(route_status.get("success_fx_parent_name", "")) == str(fixture.owner.name),
		"UI-004 must traverse production input and BattleSceneDrawer into the approved host"
	)


func _test_exact_duration_and_no_retrigger(fixture: Object) -> void:
	var serial := int(_success_model(fixture).get("serial", -1))
	fixture.reward_state.call("_try_purchase_upgrade")
	_expect(
		fixture.flow.upgrade_calls == 1
		and int(_success_model(fixture).get("serial", -2)) == serial,
		"active success presentation must reject overlapping upgrade transactions"
	)
	fixture.reward_state.update(0.54)
	_expect(
		bool(_success_model(fixture).get("active", false)),
		"presentation must remain active at 1.99 seconds"
	)
	fixture.reward_state.update(0.02)
	_expect(
		_success_model(fixture).is_empty(),
		"presentation must finish immediately after the two-second boundary"
	)


func _test_skip_through_production_input(fixture: Object) -> void:
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	_expect(
		fixture.flow.upgrade_calls == 2
		and bool(_success_model(fixture).get("active", false)),
		"a later non-overlapping production upgrade must start a fresh presentation"
	)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	_expect_motion_state(fixture, 0, 0.0, "a fresh presentation after the previous one reached frame 10")
	fixture.route_key(KEY_SPACE)
	_expect(
		_success_model(fixture).is_empty()
		and fixture.flow.upgrade_calls == 2,
		"BattleSceneInputController key input must skip without retriggering"
	)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	_expect(
		not bool(status.get("active", true))
		and not bool(status.get("visible", true)),
		"production drawer must hide the modular host after skip"
	)


func _test_card_safe_blend_contract(fixture: Object) -> void:
	# The flame draws on top of the hanji card surface, whose mean luminance is
	# 216/255. Additive light saturates there, so the approved art only stays
	# readable while the shader and its embers composite OVER the card.
	var shader_source := FileAccess.get_file_as_string(FLAME_SHADER_PATH)
	_expect(
		shader_source.contains("render_mode blend_mix;"),
		"upgrade flame shader must composite over the card"
	)
	_expect(
		not shader_source.contains("blend_add"),
		"upgrade flame shader must not regress to additive blending on the card"
	)
	_expect(
		not shader_source.contains("vec3 gold ="),
		"upgrade flame shader must keep the approved art hue instead of re-tinting it"
	)
	var status: Dictionary = (
		fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	)
	_expect(
		str(status.get("flame_blend", "")) == EXPECTED_FLAME_BLEND,
		"host must publish the card-safe blend contract (got '%s')" % str(
			status.get("flame_blend", "")
		)
	)
	var manifest_blend := _flame_manifest_blend()
	_expect(
		manifest_blend.contains(EXPECTED_FLAME_BLEND),
		"manifest runtime contract must declare the card-safe blend (got '%s')" % manifest_blend
	)
	var host_value: Variant = (
		fixture.renderer_proxy.renderer._tower_reward_upgrade_success_fx_host
	)
	if not (host_value is Node2D):
		_expect(false, "production host must exist after the three-cut seal")
		return
	var particles := (host_value as Node2D).get_node_or_null(
		BURST_PARTICLE_NODE_NAME
	) as GPUParticles2D
	if particles == null:
		_expect(false, "burst particle child must exist on the production host")
		return
	var particle_material := particles.material as CanvasItemMaterial
	if particle_material == null:
		_expect(false, "burst embers must carry an explicit CanvasItemMaterial")
		return
	_expect(
		particle_material.blend_mode == CanvasItemMaterial.BLEND_MODE_MIX,
		"burst embers must composite over the card like the flame does"
	)
	# Refutation leg: an additive regression is observable here, so the
	# assertion above is not vacuous.
	var shipped_blend_mode := particle_material.blend_mode
	particle_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_expect(
		particle_material.blend_mode != CanvasItemMaterial.BLEND_MODE_MIX,
		"blend assertion must be able to observe an additive regression"
	)
	particle_material.blend_mode = shipped_blend_mode
	_expect(
		particle_material.blend_mode == CanvasItemMaterial.BLEND_MODE_MIX,
		"refutation toggle must restore the shipped blend"
	)


func _flame_manifest_blend() -> String:
	if not FileAccess.file_exists(FLAME_MANIFEST_PATH):
		return ""
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(FLAME_MANIFEST_PATH)
	)
	if not (parsed is Dictionary):
		return ""
	var runtime_value: Variant = (parsed as Dictionary).get("runtime_contract", {})
	if not (runtime_value is Dictionary):
		return ""
	return str((runtime_value as Dictionary).get("blend", ""))


func _draw_and_expect_lod(
	fixture: Object,
	expected_cut: String,
	expected_reason: String
) -> void:
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	_expect(
		bool(status.get("assets_prewarmed", false))
		and bool(status.get("shader_ready", false))
		and bool(status.get("texture_piece_ready", false))
		and bool(status.get("children_built", false)),
		"production host must use its prewarmed texture/shader/particle pipeline"
	)
	_expect(
		bool(status.get("inside_tree", false))
		and str(status.get("parent_name", "")) == str(fixture.owner.name),
		"modular host must be attached to the production drawer canvas"
	)
	var bitmap_reverse := OS.get_environment("FEEDBACK13_V4_BITMAP_ROUTE_REVERSE") == "1"
	if bitmap_reverse:
		_expect(
			not bool(status.get("approved_flame_texture_promoted", true))
			and str(status.get("texture_piece_source", ""))
			== "procedural_resource_load_fallback"
			and status.get("visible_piece_roles", []) == ["procedural_wreath_fallback"],
			"bitmap-route removal must retain the procedural resource-load fallback"
		)
	else:
		_expect(
			bool(status.get("approved_flame_texture_promoted", false))
			and str(status.get("texture_piece_source", "")) == "approved_imagegen_v1"
			and status.get("visible_piece_roles", []) == EXPECTED_ROLES_BY_CUT[expected_cut],
			"%s cut must use its approved atlas role set" % expected_cut
		)
	_expect(
		str(status.get("lod_reason", "")) == expected_reason
		and int(status.get("particle_amount", 0)) == 14,
		"forced static/high-refresh LOD must keep a reduced visible flame host"
	)


func _judgment_snapshot(fixture: Object) -> Dictionary:
	var success := _success_model(fixture)
	var display_card: Dictionary = success.get("display_card", {}) as Dictionary
	return {
		"upgrade_calls": fixture.flow.upgrade_calls,
		"balances": fixture.flow.balances.duplicate(true),
		"runtime_skill_levels": fixture.runtime_state.runtime_skill_levels.duplicate(true),
		"success_serial": int(success.get("serial", -1)),
		"success_elapsed": float(success.get("elapsed", -1.0)),
		"success_target_level": int(success.get("target_level", -1)),
		"success_target_rect": success.get("target_rect", Rect2()),
		"success_cards_hidden": bool(success.get("cards_hidden", false)),
		"success_display_stage": str(success.get("display_stage", "")),
		"success_display_base_level": int(display_card.get("base_level", -1)),
	}


func _verify_approved_asset_contract(status: Dictionary) -> void:
	_expect(
		str(status.get("flame_atlas_path", "")) == FLAME_ATLAS_PATH
		and str(status.get("flame_manifest_path", "")) == FLAME_MANIFEST_PATH
		and status.get("flame_atlas_size", Vector2i.ZERO) == Vector2i(2400, 800)
		and status.get("flame_grid", Vector2i.ZERO) == Vector2i(3, 1)
		and status.get("flame_cell_size", Vector2i.ZERO) == Vector2i(800, 800)
		and int(status.get("flame_piece_count", 0)) == 3
		and int(status.get("texture_piece_count", 0)) == 3
		and status.get("flame_piece_roles", []) == [
			"lower_crescent",
			"flame_crown",
			"circular_impact",
		]
		and status.get("flame_piece_regions", []) == [
			Rect2(0.0, 0.0, 800.0, 800.0),
			Rect2(800.0, 0.0, 800.0, 800.0),
			Rect2(1600.0, 0.0, 800.0, 800.0),
		],
		"renderer status must publish the exact approved three-cell atlas contract"
	)
	var atlas_image := Image.new()
	var atlas_load_error := atlas_image.load(FLAME_ATLAS_PATH)
	_expect(
		atlas_load_error == OK
		and atlas_image.get_size() == Vector2i(2400, 800)
		and FileAccess.get_sha256(FLAME_ATLAS_PATH).to_upper() == EXPECTED_RUNTIME_SHA256,
		"runtime atlas dimensions and bytes must match the approved offline repack"
	)
	if atlas_load_error == OK:
		_expect(
			_verify_runtime_atlas_alpha_contract(atlas_image),
			"each runtime cell must retain its exact alpha bbox with zero edge contamination"
		)
	_expect(
		_verify_imported_texture_contract(FLAME_ATLAS_PATH),
		"approved flame atlas must have a materialized alpha-safe VRAM import chain"
	)
	_expect(
		_verify_flame_manifest(status),
		"flame manifest must pin approval provenance, geometry, runtime ownership, and import policy"
	)
	_verify_motion_sheet_contract(status)


func _verify_runtime_atlas_alpha_contract(atlas_image: Image) -> bool:
	var expected_bboxes := [
		Rect2i(70, 94, 660, 611),
		Rect2i(134, 62, 531, 675),
		Rect2i(96, 83, 608, 633),
	]
	for cell_index in range(3):
		var cell := atlas_image.get_region(Rect2i(cell_index * 800, 0, 800, 800))
		if cell == null or cell.is_empty():
			return false
		if cell.get_used_rect() != expected_bboxes[cell_index]:
			return false
		for x in range(800):
			if cell.get_pixel(x, 0).a > 0.0 or cell.get_pixel(x, 799).a > 0.0:
				return false
		for y in range(1, 799):
			if cell.get_pixel(0, y).a > 0.0 or cell.get_pixel(799, y).a > 0.0:
				return false
	return true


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


func _verify_flame_manifest(status: Dictionary) -> bool:
	if not FileAccess.file_exists(FLAME_MANIFEST_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FLAME_MANIFEST_PATH))
	if not (parsed is Dictionary):
		return false
	var manifest := parsed as Dictionary
	var source_value: Variant = manifest.get("approved_source", {})
	var atlas_value: Variant = manifest.get("runtime_atlas", {})
	var isolation_value: Variant = manifest.get("offline_isolation", {})
	var runtime_value: Variant = manifest.get("runtime_contract", {})
	var import_value: Variant = manifest.get("import_policy", {})
	if not (
		source_value is Dictionary
		and atlas_value is Dictionary
		and isolation_value is Dictionary
		and runtime_value is Dictionary
		and import_value is Dictionary
	):
		return false
	var source := source_value as Dictionary
	var atlas := atlas_value as Dictionary
	var isolation := isolation_value as Dictionary
	var runtime := runtime_value as Dictionary
	var import_policy := import_value as Dictionary
	var phase_roles_value: Variant = runtime.get("phase_roles", {})
	return (
		str(manifest.get("asset_id", ""))
		== "tower_reward_upgrade_success_flame_3piece_runtime_imagegen_v1"
		and str(source.get("approval_slot", "")) == "feedback13_v4_a"
		and not source.has("path")
		and str(source.get("filename", ""))
		== "v4_upgrade_success_flame_3piece_recandidate_a_alpha_clean.png"
		and source.get("size", []) == [1975.0, 933.0]
		and str(source.get("sha256", "")).to_upper() == EXPECTED_SOURCE_SHA256
		and atlas.get("size", []) == [2400.0, 800.0]
		and str(atlas.get("sha256", "")).to_upper() == EXPECTED_RUNTIME_SHA256
		and int(atlas.get("cols", 0)) == 3
		and int(atlas.get("rows", 0)) == 1
		and int(atlas.get("frames", 0)) == 3
		and atlas.get("cell_size", []) == [800.0, 800.0]
		and atlas.get("frame_roles", []) == [
			"lower_crescent",
			"flame_crown",
			"circular_impact",
		]
		and status.get("flame_piece_roles", []) == atlas.get("frame_roles", [])
		and isolation.get("source_segments_half_open", []) == [
			[0.0, 741.0],
			[741.0, 1291.0],
			[1291.0, 1975.0],
		]
		and isolation.get("source_crops", []) == [
			[70.0, 185.0, 660.0, 611.0],
			[751.0, 77.0, 531.0, 675.0],
			[1300.0, 145.0, 608.0, 633.0],
		]
		and isolation.get("destination_rects", []) == [
			[70.0, 94.0, 660.0, 611.0],
			[934.0, 62.0, 531.0, 675.0],
			[1696.0, 83.0, 608.0, 633.0],
		]
		and isolation.get("alpha_bboxes_in_cell", []) == [
			[70.0, 94.0, 660.0, 611.0],
			[134.0, 62.0, 531.0, 675.0],
			[96.0, 83.0, 608.0, 633.0],
		]
		and isolation.get("edge_alpha_pixels_per_cell", []) == [0.0, 0.0, 0.0]
		and int(isolation.get("source_segments_overlap_pixels", -1)) == 0
		and str(isolation.get("pixel_transfer", ""))
		== "lossless_rgba_crop_and_copy_without_resampling"
		and phase_roles_value is Dictionary
		and (phase_roles_value as Dictionary) == EXPECTED_ATLAS_SUPPLIED_ROLES
		and runtime.get("fallback_phase_roles", {}) == EXPECTED_ATLAS_FALLBACK_ROLES
		and str(runtime.get("prewarm_owner", ""))
		== "res://scripts/hud/tower_reward_upgrade_success_fx_host.gd::prewarm_assets"
		and str(runtime.get("draw_owner", ""))
		== "res://scripts/hud/tower_reward_upgrade_success_fx_host.gd::sync_effect"
		and not str(runtime.get("blend", "")).is_empty()
		and str(runtime.get("fallback_source", ""))
		== "procedural_wreath_and_ember_images"
		and int(import_policy.get("compress_mode", -1)) == 2
		and bool(import_policy.get("compress_high_quality", false))
		and bool(import_policy.get("fix_alpha_border", false))
		and not bool(import_policy.get("mipmaps_generate", true))
		and int(import_policy.get("size_limit", -1)) == 0
		and str(import_policy.get("load_route", ""))
		== "ProjectResourceLoader.load_imported_texture"
	)


class NoMotionHost:
	extends "res://scripts/hud/tower_reward_upgrade_success_fx_host.gd"

	func _is_motion_route_ready() -> bool:
		return false


func _motion_status(fixture: Object) -> Dictionary:
	return fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()


func _motion_host(fixture: Object) -> Node2D:
	var host_value: Variant = fixture.renderer_proxy.renderer.get(
		"_tower_reward_upgrade_success_fx_host"
	)
	return host_value as Node2D if host_value is Node2D else null


func _expect_motion_state(
	fixture: Object,
	expected_frame: int,
	expected_rise: float,
	label: String
) -> void:
	var status := _motion_status(fixture)
	var success := _success_model(fixture)
	var elapsed := float(success.get("elapsed", -1.0))
	_expect(
		UpgradeFlameHost.motion_frame_for_elapsed(elapsed) == expected_frame,
		"%s: the host frame formula must map %.4f s to frame %d" % [label, elapsed, expected_frame]
	)
	_expect(
		int(status.get("motion_frame_index", -1)) == expected_frame
		and is_equal_approx(float(status.get("motion_rise_reveal", -1.0)), expected_rise),
		"%s: host status must publish frame %d and rise %.2f (got %s / %s)" % [
			label,
			expected_frame,
			expected_rise,
			str(status.get("motion_frame_index", -1)),
			str(status.get("motion_rise_reveal", -1.0)),
		]
	)
	# The real node, not only the status mirror, must carry the frame.
	var host := _motion_host(fixture)
	var piece := host.get_node_or_null(MOTION_PIECE_NODE_NAME) as Sprite2D if host != null else null
	if piece == null:
		_expect(false, "%s: the production host must own %s" % [label, MOTION_PIECE_NODE_NAME])
		return
	var material := piece.material as ShaderMaterial
	var column := expected_frame % EXPECTED_MOTION_GRID.x
	var row := floori(float(expected_frame) / float(EXPECTED_MOTION_GRID.x))
	var expected_region := Vector2(
		float(column) / float(EXPECTED_MOTION_GRID.x),
		float(row) / float(EXPECTED_MOTION_GRID.y)
	)
	var region_value: Variant = (
		material.get_shader_parameter("region_uv_min") if material != null else null
	)
	_expect(
		piece.frame == expected_frame
		and piece.visible
		and region_value is Vector2
		and (region_value as Vector2).is_equal_approx(expected_region)
		and material != null
		and is_equal_approx(float(material.get_shader_parameter("rise_reveal")), expected_rise),
		"%s: %s must draw cell %d with its cell-local UV origin %s" % [
			label,
			MOTION_PIECE_NODE_NAME,
			expected_frame,
			str(expected_region),
		]
	)


func _verify_motion_sheet_contract(status: Dictionary) -> void:
	_expect(
		str(status.get("motion_sheet_path", "")) == MOTION_SHEET_PATH
		and str(status.get("motion_manifest_path", "")) == MOTION_MANIFEST_PATH
		and bool(status.get("motion_sheet_promoted", false))
		and str(status.get("motion_sheet_source", "")) == "autosprite_motion_v1"
		and status.get("motion_grid", Vector2i.ZERO) == EXPECTED_MOTION_GRID
		and int(status.get("motion_frame_count", 0)) == EXPECTED_MOTION_FRAME_COUNT,
		"renderer status must publish the promoted AutoSprite flipbook contract"
	)
	var frame_seconds := float(status.get("motion_frame_seconds", 0.0))
	_expect(
		frame_seconds > 0.0 and 1.0 / frame_seconds >= 22.0,
		"the flipbook must play at an effective 22+ fps (sheet smoothness contract)"
	)
	_expect(
		UpgradeFlameHost.MOTION_SHEET_SIZE == EXPECTED_MOTION_SHEET_SIZE
		and UpgradeFlameHost.MOTION_GRID == EXPECTED_MOTION_GRID
		and UpgradeFlameHost.MOTION_CELL_SIZE == EXPECTED_MOTION_CELL_SIZE
		and UpgradeFlameHost.MOTION_FRAME_COUNT == EXPECTED_MOTION_FRAME_COUNT
		and UpgradeFlameHost.MOTION_CELL_SIZE * UpgradeFlameHost.MOTION_GRID
		== UpgradeFlameHost.MOTION_SHEET_SIZE,
		"host flipbook constants must describe an exact 6x4 grid of 644x796 cells"
	)
	_expect(
		is_equal_approx(
			UpgradeFlameHost.IGNITION_PROGRESS_END,
			TowerRewardPickState.UPGRADE_SUCCESS_IGNITION_END_SEC
			/ TowerRewardPickState.UPGRADE_SUCCESS_DURATION_SEC
		),
		"the rise reveal must span exactly the pick state's ignition cut"
	)
	var sheet := Image.new()
	var load_error := sheet.load(MOTION_SHEET_PATH)
	_expect(
		load_error == OK
		and sheet.get_size() == EXPECTED_MOTION_SHEET_SIZE
		and FileAccess.get_sha256(MOTION_SHEET_PATH).to_upper() == EXPECTED_MOTION_SHA256,
		"motion sheet bytes and size must match the accepted prep output"
	)
	if load_error == OK and sheet.get_size() == EXPECTED_MOTION_SHEET_SIZE:
		_expect(
			_motion_cell_edges_clear(sheet),
			"every flipbook cell must keep a zero-alpha edge ring (no clipped wisps, no bleed)"
		)
	_expect(
		_verify_imported_texture_contract(MOTION_SHEET_PATH),
		"motion sheet must have a materialized alpha-safe VRAM import chain"
	)
	_expect(
		_verify_motion_manifest(),
		"motion manifest must pin provenance, grid, card-space transform, timing and runtime ownership"
	)


func _motion_cell_edges_clear(sheet: Image) -> bool:
	var cell_w := EXPECTED_MOTION_CELL_SIZE.x
	var cell_h := EXPECTED_MOTION_CELL_SIZE.y
	for index in range(EXPECTED_MOTION_FRAME_COUNT):
		var origin := Vector2i(
			(index % EXPECTED_MOTION_GRID.x) * cell_w,
			floori(float(index) / float(EXPECTED_MOTION_GRID.x)) * cell_h
		)
		for x in range(cell_w):
			if sheet.get_pixel(origin.x + x, origin.y).a > 0.0:
				return false
			if sheet.get_pixel(origin.x + x, origin.y + cell_h - 1).a > 0.0:
				return false
		for y in range(1, cell_h - 1):
			if sheet.get_pixel(origin.x, origin.y + y).a > 0.0:
				return false
			if sheet.get_pixel(origin.x + cell_w - 1, origin.y + y).a > 0.0:
				return false
	return true


func _verify_motion_manifest() -> bool:
	if not FileAccess.file_exists(MOTION_MANIFEST_PATH):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MOTION_MANIFEST_PATH))
	if not (parsed is Dictionary):
		return false
	var manifest := parsed as Dictionary
	var grid: Dictionary = manifest.get("grid", {}) as Dictionary
	var sheet_info: Dictionary = manifest.get("runtime_sheet", {}) as Dictionary
	var derived: Dictionary = manifest.get("derived_from", {}) as Dictionary
	var card_space: Dictionary = manifest.get("card_space", {}) as Dictionary
	var timing: Dictionary = manifest.get("timing", {}) as Dictionary
	var runtime: Dictionary = manifest.get("runtime_contract", {}) as Dictionary
	var import_policy: Dictionary = manifest.get("import_policy", {}) as Dictionary
	var center: Array = card_space.get("card_center_in_cell", []) as Array
	var units: Array = card_space.get("units_per_cell_px", []) as Array
	if center.size() != 2 or units.size() != 2:
		return false
	return (
		str(manifest.get("asset_id", "")) == "tower_reward_upgrade_success_flame_motion_24f_autosprite_v1"
		and int(grid.get("cols", 0)) == EXPECTED_MOTION_GRID.x
		and int(grid.get("rows", 0)) == EXPECTED_MOTION_GRID.y
		and int(grid.get("frame_count", 0)) == EXPECTED_MOTION_FRAME_COUNT
		and grid.get("cell_size", []) == [float(EXPECTED_MOTION_CELL_SIZE.x), float(EXPECTED_MOTION_CELL_SIZE.y)]
		and grid.get("sheet_size", []) == [float(EXPECTED_MOTION_SHEET_SIZE.x), float(EXPECTED_MOTION_SHEET_SIZE.y)]
		and str(sheet_info.get("path", "")) == MOTION_SHEET_PATH
		and str(sheet_info.get("sha256", "")).to_upper() == EXPECTED_MOTION_SHA256
		and str(derived.get("runtime_sha256", "")).to_upper() == EXPECTED_RUNTIME_SHA256
		and Vector2(float(center[0]), float(center[1])).is_equal_approx(UpgradeFlameHost.MOTION_CARD_CENTER_IN_CELL)
		and Vector2(float(units[0]), float(units[1])).is_equal_approx(UpgradeFlameHost.MOTION_UNITS_PER_CELL_PX)
		and is_equal_approx(float(timing.get("fps", 0.0)), UpgradeFlameHost.MOTION_FPS)
		and bool(timing.get("loop", false))
		and runtime.get("phase_roles", {}) == EXPECTED_ROLES_BY_CUT
		and str(runtime.get("prewarm_owner", ""))
		== "res://scripts/hud/tower_reward_upgrade_success_fx_host.gd::prewarm_assets"
		and str(runtime.get("draw_owner", ""))
		== "res://scripts/hud/tower_reward_upgrade_success_fx_host.gd::sync_effect"
		and str(runtime.get("blend", "")).contains(EXPECTED_FLAME_BLEND)
		and int(import_policy.get("compress_mode", -1)) == 2
		and bool(import_policy.get("compress_high_quality", false))
		and bool(import_policy.get("fix_alpha_border", false))
		and not bool(import_policy.get("mipmaps_generate", true))
		and int(import_policy.get("size_limit", -1)) == 0
	)


func _verify_motion_host_nodes(fixture: Object) -> void:
	var host := _motion_host(fixture)
	if host == null:
		_expect(false, "production host must exist after the presentation legs")
		return
	var piece := host.get_node_or_null(MOTION_PIECE_NODE_NAME) as Sprite2D
	var impact := host.get_node_or_null(IMPACT_PIECE_NODE_NAME) as Sprite2D
	var particles := host.get_node_or_null(BURST_PARTICLE_NODE_NAME) as GPUParticles2D
	if piece == null or impact == null or particles == null:
		_expect(false, "host must own the flipbook, the circular impact and the ember particles")
		return
	var motion_material := piece.material as ShaderMaterial
	var atlas_material := impact.material as ShaderMaterial
	_expect(
		piece.hframes == EXPECTED_MOTION_GRID.x
		and piece.vframes == EXPECTED_MOTION_GRID.y
		and motion_material != null
		and atlas_material != null
		and motion_material != atlas_material
		and motion_material.shader == atlas_material.shader,
		"the flipbook needs its own material of the same shader (cell UV must not leak onto atlas pieces)"
	)
	if motion_material != null and atlas_material != null:
		var region_size: Variant = motion_material.get_shader_parameter("region_uv_size")
		var atlas_region: Variant = atlas_material.get_shader_parameter("region_uv_size")
		_expect(
			is_equal_approx(float(motion_material.get_shader_parameter("flicker_floor")), 1.0)
			and region_size is Vector2
			and (region_size as Vector2).is_equal_approx(Vector2(1.0 / 6.0, 0.25))
			and (atlas_region == null or (atlas_region is Vector2 and (atlas_region as Vector2).is_equal_approx(Vector2.ONE))),
			"flipbook material must switch the band flicker off and span one cell; atlas material keeps the identity"
		)
	_expect(
		piece.get_index() < impact.get_index() and impact.get_index() < particles.get_index(),
		"draw order must stay flame, then circular impact, then embers"
	)
	_expect(
		host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"the discrete screen-space host must not interpolate between physics ticks (GRT-039)"
	)


func _test_static_fallback_without_motion(viewport: SubViewport) -> void:
	# The route that ships when the flipbook cannot load (for example a missing LFS
	# object): the approved static pieces with their original cut map, never an
	# empty host and never a flipbook next to the procedural wreath.
	var fixture := UpgradeFixture.new()
	if not fixture.build(viewport, Vector2(VIEW_SIZE)):
		_expect(false, "static-fallback fixture must start")
		return
	var renderer: Object = fixture.renderer_proxy.renderer
	var original: Variant = renderer.get("_tower_reward_upgrade_success_fx_host")
	var no_motion := NoMotionHost.new()
	renderer.set("_tower_reward_upgrade_success_fx_host", no_motion)
	if original is Node and is_instance_valid(original) and not (original as Node).is_inside_tree():
		(original as Node).free()
	_expect(
		renderer.get("_tower_reward_upgrade_success_fx_host") == no_motion,
		"static-fallback leg must drive the substituted host"
	)
	_expect(
		fixture.open_upgrade_via_production_input(),
		"static-fallback leg must open the upgrade modal through production input"
	)
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	Engine.max_fps = 48
	for step: Array in [["ignition", 0.0], ["wreath", 0.51], ["burst", 0.94]]:
		var cut := str(step[0])
		if float(step[1]) > 0.0:
			fixture.reward_state.update(float(step[1]))
		fixture.owner.queue_redraw()
		await process_frame
		await process_frame
		var status := _motion_status(fixture)
		_expect(
			str(status.get("cut", "")) == cut
			and status.get("visible_piece_roles", []) == EXPECTED_ATLAS_FALLBACK_ROLES[cut]
			and bool(status.get("approved_flame_texture_promoted", false))
			and not bool(status.get("motion_sheet_promoted", true))
			and str(status.get("motion_sheet_source", "")) == "unavailable",
			"without the flipbook the %s cut must fall back to the approved static roles" % cut
		)
	_expect(
		no_motion.get_node_or_null(MOTION_PIECE_NODE_NAME) == null,
		"the fallback route must not build a flipbook sprite"
	)
	fixture.dispose()
	await process_frame


func _test_map_preview_hides_without_reset(viewport: SubViewport) -> void:
	# M (or the map hint) during the presentation reaches the read-only map preview
	# before the reward pick sees the key, so it neither skips nor commits. The drawer
	# paints the fullscreen map over the board, but the FX host is a detached layer
	# above it: it hides while the preview is up and resumes the same frame after.
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var fixture := UpgradeFixture.new()
	if not fixture.build(viewport, Vector2(VIEW_SIZE)):
		_expect(false, "map-preview fixture must start")
		TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
		return
	_expect(
		fixture.open_upgrade_via_production_input(),
		"map-preview leg must open the upgrade modal through production input"
	)
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	fixture.reward_state.update(0.51)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var host := _motion_host(fixture)
	var before := _motion_status(fixture)
	var upgrade_calls := int(fixture.flow.upgrade_calls)
	var serial := int(_success_model(fixture).get("serial", -1))
	_expect(
		host != null
		and host.visible
		and bool(before.get("active", false))
		and str(before.get("cut", "")) == "wreath"
		and not bool(_success_model(fixture).get("fx_suppressed_by_map_preview", true)),
		"map-preview leg must start from a visible wreath with no preview reported"
	)
	fixture.route_key(KEY_M)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var covered := _motion_status(fixture)
	var covered_model := _success_model(fixture)
	_expect(
		int(fixture.flow.read_only_map_preview_open_calls) == 1
		and bool(covered_model.get("active", false))
		and int(covered_model.get("serial", -2)) == serial
		and int(fixture.flow.upgrade_calls) == upgrade_calls,
		"M during the presentation must open the read-only preview without skipping or committing it"
	)
	_expect(
		bool(covered_model.get("fx_suppressed_by_map_preview", false))
		and host != null
		and not host.visible
		and bool(covered.get("suppressed", false))
		and bool(covered.get("active", false)),
		"the FX host must hide under the map preview without resetting"
	)
	# The preview freezes the success clock (physics lane blocked), so no update here.
	fixture.flow.read_only_map_preview_visible = false
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var resumed := _motion_status(fixture)
	_expect(
		host != null
		and host.visible
		and not bool(resumed.get("suppressed", true))
		and int(resumed.get("motion_frame_index", -1)) == int(before.get("motion_frame_index", -2))
		and int(resumed.get("activation_tween_start_count", -1))
		== int(before.get("activation_tween_start_count", -2))
		and int(resumed.get("burst_restart_count", -1)) == int(before.get("burst_restart_count", -2)),
		"closing the preview must resume the same frame without replaying the activation pop"
	)
	fixture.reward_state.update(0.94)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var burst := _motion_status(fixture)
	_expect(
		str(burst.get("cut", "")) == "burst"
		and int(burst.get("burst_restart_count", -1))
		== int(before.get("burst_restart_count", -2)) + 1,
		"the burst must still fire exactly once after the preview closes"
	)
	fixture.dispose()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	await process_frame


func _success_model(fixture: Object) -> Dictionary:
	var modal: Dictionary = fixture.get_modal()
	var success_value: Variant = modal.get("upgrade_success", {})
	return (
		(success_value as Dictionary).duplicate(true)
		if success_value is Dictionary
		else {}
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
