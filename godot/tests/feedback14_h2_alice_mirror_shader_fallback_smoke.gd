extends SceneTree

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const AliceMirrorFixture := preload(
	"res://tests/support/feedback13_alice_mirror_production_fixture.gd"
)

const FORCE_SHADER_LOAD_FAILURE_ENV := "FEEDBACK14_H2_FORCE_SHADER_LOAD_FAILURE"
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
	var had_previous_value := OS.has_environment(FORCE_SHADER_LOAD_FAILURE_ENV)
	var previous_value := OS.get_environment(FORCE_SHADER_LOAD_FAILURE_ENV)
	OS.set_environment(FORCE_SHADER_LOAD_FAILURE_ENV, "1")

	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var fixture := AliceMirrorFixture.new()
	fixture.build()
	var prewarm_status: Dictionary = fixture.get_fx_status()
	_expect(
		bool(prewarm_status.get("prewarm_complete", false))
		and bool(prewarm_status.get("assets_prewarmed", false))
		and not bool(prewarm_status.get("shader_ready", true))
		and str(prewarm_status.get("shader_load_route", ""))
		== "forced_failure_for_tests",
		"forced shader failure must finish prewarm without a shader resource"
	)
	_expect(
		not bool(prewarm_status.get("children_built", true))
		and not bool(prewarm_status.get("modular_route_ready", true)),
		"shader failure must prevent modular shader/particle child construction"
	)
	_expect(
		bool(prewarm_status.get("approved_identity_textures_promoted", false))
		and int(prewarm_status.get("identity_bitmap_piece_count", 0)) == 3
		and str(prewarm_status.get("identity_bitmap_runtime_role", ""))
		== "resource_load_failure_fallback",
		"the approved three-piece identity bitmap must remain prewarmed as fallback"
	)

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)
	canvas.context = fixture.build_active_context(0.03, layout)
	_expect(
		not canvas.context.is_empty()
		and bool(fixture.last_trigger_result.get("stage3_alice_mirror_active", false))
		and not bool(fixture.last_trigger_result.get("alice_mirror_triggered", false)),
		"public update route must auto-activate Alice mirror world"
	)
	var judgment_before: Dictionary = fixture.get_judgment_snapshot()
	canvas.queue_redraw()
	await process_frame
	await process_frame

	var fallback_status: Dictionary = fixture.get_fx_status()
	var fallback_layers: Dictionary = fallback_status.get(
		"frame_layer_invocations",
		{}
	)
	_expect(
		str(fallback_status.get("background_render_route", ""))
		== "identity_bitmap_resource_fallback",
		"production draw must automatically select the bitmap fallback"
	)
	_expect(
		int(fallback_layers.get("legacy_identity_bitmap", 0)) == 1
		and int(fallback_layers.get("legacy_procedural", -1)) == 0,
		"automatic fallback must draw the bitmap tier once and skip procedural identity"
	)
	_expect(
		not bool(fallback_status.get("active", true))
		and not bool(fallback_status.get("visible", true))
		and not bool(fallback_status.get("modular_route_ready", true)),
		"automatic fallback must keep the unavailable modular host suppressed"
	)
	for layer_id: String in RETAINED_LAYER_IDS:
		_expect(
			int(fallback_layers.get(layer_id, 0)) == 1,
			"shader fallback must retain the %s layer exactly once" % layer_id
		)
	_expect(
		fixture.get_judgment_snapshot() == judgment_before,
		"automatic presentation fallback must not mutate Alice judgment state"
	)
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 1
		and int(route_status.get("scene_context_build_count", 0)) >= 1
		and int(route_status.get("actor_context_build_count", 0)) >= 1
		and int(route_status.get("stage_router_actor_lookup_count", 0)) >= 1,
		"shader fallback must traverse the BattleSceneDrawer production route"
	)

	canvas.context = fixture.build_inactive_context(layout)
	canvas.queue_redraw()
	await process_frame
	fixture.reset_renderer()
	viewport.queue_free()
	await process_frame
	if had_previous_value:
		OS.set_environment(FORCE_SHADER_LOAD_FAILURE_ENV, previous_value)
	else:
		OS.unset_environment(FORCE_SHADER_LOAD_FAILURE_ENV)

	if _failures.is_empty():
		print(
			"feedback14_h2_alice_shader_fallback: "
			+ "shader_ready=false bitmap_calls=1 modular_visible=false"
		)
		print("feedback14_h2_alice_mirror_shader_fallback_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
