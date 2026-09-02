extends SceneTree

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const AliceMirrorFixture := preload(
	"res://tests/support/feedback13_alice_mirror_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const RETAINED_LAYER_IDS: Array[String] = [
	"background_base",
	"boss_glow_background",
	"boss_glow_foreground",
	"overlay",
	"flip_mask",
	"banner",
	"speech",
]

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
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var fixture := AliceMirrorFixture.new()
	fixture.build()
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)
	var context: Dictionary = fixture.build_active_context(0.03, layout)
	_expect(
		not context.is_empty()
		and bool(fixture.last_trigger_result.get("stage3_alice_mirror_active", false))
		and not bool(fixture.last_trigger_result.get("alice_mirror_triggered", false)),
		"public update route must auto-activate Alice mirror world"
	)
	var judgment_before: Dictionary = fixture.get_judgment_snapshot()
	fixture.set_force_resource_fallback_for_tests(false)
	fixture.set_force_legacy_overlap_for_tests(
		OS.get_environment("FEEDBACK14_H2_REVERSE") == "1"
	)
	canvas.context = context
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var normal_status: Dictionary = fixture.get_fx_status()
	var normal_layers: Dictionary = normal_status.get("frame_layer_invocations", {})
	_expect(
		str(normal_status.get("background_render_route", ""))
		== "modular_shader_particles_primary",
		"healthy mirror world must use the shader and particles as its primary identity"
	)
	_expect(
		int(normal_layers.get("legacy_identity_bitmap", -1)) == 0
		and int(normal_layers.get("legacy_procedural", -1)) == 0,
		"healthy mirror world must invoke zero legacy background layers"
	)
	_expect(
		bool(normal_status.get("active", false))
		and bool(normal_status.get("visible", false))
		and bool(normal_status.get("modular_route_ready", false))
		and bool(normal_status.get("prewarm_complete", false))
		and str(normal_status.get("shader_load_route", "")) == "dynamic_resource",
		"healthy mirror world must keep the modular shader/particle host visible"
	)
	_expect_retained_layers(normal_layers, "healthy primary")
	fixture.set_force_legacy_overlap_for_tests(false)
	fixture.set_force_resource_fallback_for_tests(true)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var fallback_status: Dictionary = fixture.get_fx_status()
	var fallback_layers: Dictionary = fallback_status.get("frame_layer_invocations", {})
	_expect(
		str(fallback_status.get("background_render_route", ""))
		== "identity_bitmap_resource_fallback",
		"forced modular resource failure must select the cloud/crystal bitmap fallback"
	)
	_expect(
		int(fallback_layers.get("legacy_identity_bitmap", 0)) == 1
		and int(fallback_layers.get("legacy_procedural", -1)) == 0,
		"forced resource failure must draw only the first-tier bitmap fallback once"
	)
	_expect(
		not bool(fallback_status.get("active", true))
		and not bool(fallback_status.get("visible", true))
		and not bool(fallback_status.get("modular_route_ready", true)),
		"forced fallback must suppress the modular host instead of double drawing it"
	)
	_expect_retained_layers(fallback_layers, "bitmap fallback")
	_expect(
		str(fallback_status.get("identity_bitmap_runtime_role", ""))
		== "resource_load_failure_fallback",
		"public status must identify the bitmap atlas as fallback-only"
	)
	_expect(
		fixture.get_judgment_snapshot() == judgment_before,
		"healthy and fallback drawing must not mutate Alice judgment state"
	)
	_expect(
		_verify_manifest(fallback_status),
		"H2 manifest must separate the modular primary from both fallback tiers"
	)
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 2
		and int(route_status.get("scene_context_build_count", 0)) >= 2
		and int(route_status.get("actor_context_build_count", 0)) >= 2
		and int(route_status.get("stage_router_actor_lookup_count", 0)) >= 2,
		"H2 must exercise healthy and fallback BattleSceneDrawer production draws"
	)
	fixture.set_force_resource_fallback_for_tests(false)
	fixture.set_force_legacy_overlap_for_tests(false)
	canvas.context = fixture.build_inactive_context(layout)
	canvas.queue_redraw()
	await process_frame
	fixture.reset_renderer()
	viewport.queue_free()
	await process_frame
	if _failures.is_empty():
		print("feedback14_h2_alice_identity_cleanup: normal_legacy_calls=0 fallback_bitmap_calls=1")
		print("feedback14_h2_alice_mirror_identity_cleanup_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _expect_retained_layers(layers: Dictionary, route_label: String) -> void:
	for layer_id: String in RETAINED_LAYER_IDS:
		_expect(
			int(layers.get(layer_id, 0)) == 1,
			"%s must retain the %s layer exactly once" % [route_label, layer_id]
		)


func _verify_manifest(status: Dictionary) -> bool:
	var manifest_path := str(status.get("identity_manifest_path", ""))
	if manifest_path.is_empty() or not FileAccess.file_exists(manifest_path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not (parsed is Dictionary):
		return false
	var runtime_value: Variant = (parsed as Dictionary).get("runtime_contract", {})
	if not (runtime_value is Dictionary):
		return false
	var runtime := runtime_value as Dictionary
	return (
		str(runtime.get("prewarm_owner", ""))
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
		and str(runtime.get("fallback_source", ""))
		== "identity_bitmap_then_procedural_wave_bands_mirror_shards_and_concentric_waves"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
