extends RefCounted

const BattlePlayfieldSceneDrawer := preload(
	"res://scripts/core/battle_playfield_scene_drawer.gd"
)
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const Stage3ActorRenderer := preload(
	"res://scripts/stages/stage3/stage3_actor_renderer.gd"
)
const Stage3BossVariantSkillState := preload(
	"res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd"
)

const BASE_CONTEXT := {
	"current_stage": 3,
	"stage_boss_variant": "alice",
	"width": 760.0,
	"height": 750.0,
	"boss_pos": Vector2(330.0, 25.0),
	"boss_draw_pos": Vector2(330.0, 25.0),
	"boss_paddle_width": 100.0,
	"boss_hitbox_height": 40.0,
	"boss_paddle_size": Vector2(100.0, 40.0),
	"player_pos": Vector2(96.0, 580.0),
	"player_paddle_size": Vector2(155.0, 50.0),
	"ball_pos": Vector2(445.0, 430.0),
	"ball_vel": Vector2(3.0, -5.0),
	"ball_size": 28.6,
	"ball_active": true,
	"shake_offset": Vector2.ZERO,
}
const DEFAULT_VIEW_SIZE := Vector2(1400.0, 1050.0)


class NoopRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true

	func draw(
		_canvas: CanvasItem,
		_context: Dictionary,
		_shake_offset: Vector2 = Vector2.ZERO,
		_perf_logger: Object = null
	) -> void:
		pass

	func reset() -> void:
		pass

	func clear_transient_canvas_items() -> void:
		pass


class MirrorOwner:
	extends RefCounted

	var current_stage := 3
	var stage_boss_variant := "alice"
	var stage3_alice_mirror_active := false

	func sync_context(context: Dictionary) -> void:
		current_stage = int(context.get("current_stage", 3))
		stage_boss_variant = str(context.get("stage_boss_variant", "alice"))
		stage3_alice_mirror_active = bool(
			context.get("stage3_alice_mirror_active", false)
		)


class FixtureRouter:
	extends RefCounted

	var actor_renderer: Object = null
	var actor_lookup_count := 0

	func get_instance(_registry: Object, stage: int, role: String) -> Object:
		if stage == 3 and role == "actor_renderer":
			actor_lookup_count += 1
			return actor_renderer
		return null

	func get_module_key(_stage: int, _role: String) -> String:
		return ""


class FixtureRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key)
		return value if value is Object else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class FixtureDrawContext:
	extends RefCounted

	var context: Dictionary = {}
	var scene_context_build_count := 0
	var actor_context_build_count := 0

	func build_scene_context(
		_canvas: CanvasItem,
		_shake_offset: Vector2,
		_registry: Object
	) -> Dictionary:
		scene_context_build_count += 1
		return context.duplicate(true)

	func build_scene_deps(
		_registry: Object,
		_feedback: Object,
		_power_state: Object,
		_draw_context: Dictionary
	) -> Dictionary:
		return {}

	func build_actor_context(
		draw_context: Dictionary,
		_deps: Dictionary,
		_perf_logger: Object = null
	) -> Dictionary:
		actor_context_build_count += 1
		return draw_context.duplicate(true)

	func build_ball_effects_context(
		_draw_context: Dictionary,
		_deps: Dictionary
	) -> Dictionary:
		return {}

	func build_ball_draw(
		_draw_context: Dictionary,
		_deps: Dictionary
	) -> Dictionary:
		return {}


var controller: Object = Stage3BossVariantSkillState.new()
var actor_renderer: Object = Stage3ActorRenderer.new()
var scene_drawer: Object = BattleSceneDrawer.new()
var playfield_scene_drawer: Object = BattlePlayfieldSceneDrawer.new()
var view_layout: Object = BattleViewLayout.new()
var draw_context_builder := FixtureDrawContext.new()
var mirror_owner := MirrorOwner.new()
var router: FixtureRouter = null
var registry: FixtureRegistry = null
var scene_draw_count := 0
var last_trigger_result: Dictionary = {}


func build(
	playfield_renderer_value: Object = null,
	player_renderer_value: Object = null,
	variant_renderer_value: Object = null
) -> void:
	var noop := NoopRenderer.new()
	actor_renderer.playfield_renderer = (
		playfield_renderer_value if playfield_renderer_value != null else noop
	)
	actor_renderer.player_renderer = (
		player_renderer_value if player_renderer_value != null else noop
	)
	actor_renderer.boss_renderer = noop
	actor_renderer.variant_boss_renderer = (
		variant_renderer_value if variant_renderer_value != null else noop
	)
	actor_renderer.skill_effect_renderer = noop
	actor_renderer.commando_firearm_renderer = noop
	actor_renderer.prewarm_assets()
	router = FixtureRouter.new()
	router.actor_renderer = actor_renderer
	registry = FixtureRegistry.new()
	registry.instances = {
		"battle_draw_context": draw_context_builder,
		"battle_playfield_scene_drawer": playfield_scene_drawer,
		"battle_view_layout": view_layout,
		"stage_runtime_router": router,
	}
	controller.update(0.0, BASE_CONTEXT.duplicate(true), {})


func build_active_context(
	elapsed_seconds: float,
	layout: Dictionary = {}
) -> Dictionary:
	controller.reset()
	var source_context := BASE_CONTEXT.duplicate(true)
	controller.update(0.0, source_context, {})
	var alice: Object = controller.alice_state
	# Only arm the cooldown boundary. Activation and every phase advance traverse
	# Stage3BossVariantSkillState's public update route.
	alice.mirror_cooldown = 0.0
	last_trigger_result = controller.update(0.0, source_context, {})
	if not bool(last_trigger_result.get("stage3_alice_mirror_active", false)):
		return {}
	var remaining := maxf(0.0, elapsed_seconds)
	while remaining > 0.0001:
		var step := minf(0.05, remaining)
		controller.update(step, source_context, {})
		remaining -= step
	return _project_context(layout)


func build_inactive_context(layout: Dictionary = {}) -> Dictionary:
	controller.reset()
	controller.update(0.0, BASE_CONTEXT.duplicate(true), {})
	return _project_context(layout)


func draw_production(
	canvas: CanvasItem,
	context: Dictionary,
	view_size: Vector2 = DEFAULT_VIEW_SIZE
) -> void:
	draw_context_builder.context = context.duplicate(true)
	mirror_owner.sync_context(context)
	scene_draw_count += 1
	scene_drawer.draw(
		canvas,
		registry,
		{
			"width": 760.0,
			"height": 750.0,
			"pillar_width": 80.0,
			"view_size": view_size,
			"context_owner": mirror_owner,
		}
	)


func get_fx_status() -> Dictionary:
	return actor_renderer.alice_mirror_presentation.get_modular_fx_status()


func set_force_resource_fallback_for_tests(enabled: bool) -> void:
	actor_renderer.alice_mirror_presentation.set_modular_fx_force_resource_fallback_for_tests(
		enabled
	)


func set_force_legacy_overlap_for_tests(enabled: bool) -> void:
	actor_renderer.alice_mirror_presentation.set_force_legacy_identity_overlap_for_tests(
		enabled
	)


func set_force_legacy_center_transform_for_tests(enabled: bool) -> void:
	actor_renderer.alice_mirror_presentation.set_modular_fx_force_legacy_center_transform_for_tests(
		enabled
	)


func get_judgment_snapshot() -> Dictionary:
	var alice: Object = controller.alice_state
	return {
		"state": controller.get_snapshot(),
		"can_trigger_mirror": alice.can_trigger_mirror_world(),
		"can_trigger_size_shift": alice.can_trigger_size_shift(),
		"can_trigger_rabbit": alice.can_trigger_rabbit_projectile(),
	}


func reset_renderer() -> void:
	actor_renderer.reset()


func get_production_route_status() -> Dictionary:
	return {
		"battle_scene_draw_count": scene_draw_count,
		"scene_context_build_count": draw_context_builder.scene_context_build_count,
		"actor_context_build_count": draw_context_builder.actor_context_build_count,
		"stage_router_actor_lookup_count": (
			router.actor_lookup_count if router != null else 0
		),
	}


func _project_context(layout: Dictionary) -> Dictionary:
	var context: Dictionary = controller.get_actor_draw_context(true)
	context.merge(BASE_CONTEXT.duplicate(true), false)
	if not layout.is_empty():
		context["game_offset"] = layout.get("game_offset", Vector2.ZERO)
		context["render_scale"] = layout.get("render_scale", 1.0)
		context["game_size"] = layout.get("game_size", Vector2(760.0, 750.0))
	return context
