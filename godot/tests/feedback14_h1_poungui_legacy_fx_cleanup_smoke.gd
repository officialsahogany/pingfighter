extends SceneTree

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const PounguiFixture := preload(
	"res://tests/support/feedback13_poungui_fx_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const SKILL_IDS: Array[String] = [
	"cotton_throw",
	"cotton_bomb",
	"deadly_hug",
	"heart_beam",
]

var _failures: Array[String] = []


class DrawHarness:
	extends Node2D

	var fixture: Object = null
	var context: Dictionary = {}
	var ball_active := true

	func _draw() -> void:
		fixture.draw_production(self, context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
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
	viewport.add_child(canvas)
	var reverse_normal_route := OS.get_environment("FEEDBACK14_H1_REVERSE") == "1"
	for skill_id: String in SKILL_IDS:
		var context: Dictionary = fixture.build_skill_context(skill_id, layout)
		_expect(not context.is_empty(), "public hit route must activate %s" % skill_id)
		var judgment_before: Dictionary = fixture.get_judgment_snapshot()
		fixture.set_force_resource_fallback_for_tests(false)
		fixture.set_force_legacy_overlap_for_tests(reverse_normal_route)
		canvas.context = context
		canvas.queue_redraw()
		await process_frame
		await process_frame
		var normal_status: Dictionary = fixture.get_fx_status()
		_expect(
			str(normal_status.get("render_route", "")) == "approved_modular_host",
			"healthy %s must select only the approved modular host" % skill_id
		)
		_expect(
			int(normal_status.get("legacy_skill_layer_invocation_total", -1)) == 0,
			"healthy %s must invoke zero legacy skill layers" % skill_id
		)
		_expect(
			bool(normal_status.get("active", false))
			and bool(normal_status.get("visible", false))
			and (normal_status.get("active_skills", []) as Array) == [skill_id],
			"healthy %s must remain visible through its one modular channel" % skill_id
		)
		fixture.set_force_legacy_overlap_for_tests(false)
		fixture.set_force_resource_fallback_for_tests(true)
		canvas.queue_redraw()
		await process_frame
		await process_frame
		var fallback_status: Dictionary = fixture.get_fx_status()
		var invocations: Dictionary = fallback_status.get(
			"legacy_skill_layer_invocations",
			{}
		)
		_expect(
			str(fallback_status.get("render_route", ""))
			== "legacy_resource_load_fallback",
			"forced %s resource failure must select the renderer fallback" % skill_id
		)
		_expect(
			int(fallback_status.get("legacy_skill_layer_invocation_total", 0)) == 1,
			"forced %s resource failure must invoke exactly one legacy layer" % skill_id
		)
		for candidate_id: String in SKILL_IDS:
			_expect(
				int(invocations.get(candidate_id, 0))
				== (1 if candidate_id == skill_id else 0),
				"forced %s fallback must not draw the %s legacy channel" % [
					skill_id,
					candidate_id,
				]
			)
		_expect(
			not bool(fallback_status.get("active", true))
			and not bool(fallback_status.get("visible", true))
			and not bool(fallback_status.get("modular_route_ready", true)),
			"forced fallback must suppress the modular host to prevent double draw"
		)
		_expect(
			fixture.get_judgment_snapshot() == judgment_before,
			"healthy and fallback drawing must not mutate %s judgment state" % skill_id
		)
		fixture.set_force_resource_fallback_for_tests(false)
	fixture.set_force_legacy_overlap_for_tests(false)
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 8
		and int(route_status.get("scene_context_build_count", 0)) >= 8
		and int(route_status.get("actor_context_build_count", 0)) >= 8
		and int(route_status.get("stage_router_actor_lookup_count", 0)) >= 8,
		"H1 must exercise eight full BattleSceneDrawer production draws"
	)
	_expect(
		_verify_manifest(fixture.get_fx_status()),
		"H1 manifest must name the modular draw owner and renderer-only fallback"
	)
	canvas.context = fixture.build_inactive_context(layout)
	canvas.queue_redraw()
	await process_frame
	fixture.reset_renderer()
	viewport.queue_free()
	await process_frame
	if _failures.is_empty():
		print("feedback14_h1_poungui_legacy_fx_cleanup: normal_legacy_calls=0 fallback_calls=4")
		print("feedback14_h1_poungui_legacy_fx_cleanup_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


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
		== "res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd::prewarm_assets"
		and str(runtime.get("draw_owner", ""))
		== "res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd::sync_effect"
		and str(runtime.get("fallback_owner", ""))
		== "res://scripts/stages/stage3/stage3_variant_boss_renderer.gd::draw"
		and str(runtime.get("fallback_trigger", ""))
		== "approved_identity_atlas_unavailable_or_invalid"
		and str(runtime.get("fallback_source", ""))
		== "legacy_procedural_cotton_throw_cotton_bomb_deadly_hug_and_heart_beam_canvas_layers"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
