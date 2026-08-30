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
	"stage_boss_variant": "teddy_bear",
	"width": 760.0,
	"height": 750.0,
	"boss_pos": Vector2(330.0, 25.0),
	"boss_draw_pos": Vector2(330.0, 25.0),
	"boss_paddle_width": 100.0,
	"boss_hitbox_height": 40.0,
	"boss_paddle_size": Vector2(100.0, 40.0),
	"player_pos": Vector2(302.5, 680.0),
	"player_paddle_size": Vector2(155.0, 50.0),
	"ball_pos": Vector2(380.0, 390.0),
	"ball_vel": Vector2(3.0, 5.0),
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
var router: FixtureRouter = null
var registry: FixtureRegistry = null
var scene_draw_count := 0
var last_trigger_result: Dictionary = {}


func build() -> void:
	var noop := NoopRenderer.new()
	actor_renderer.playfield_renderer = noop
	actor_renderer.player_renderer = noop
	actor_renderer.boss_renderer = noop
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


func build_skill_context(
	skill_id: String,
	layout: Dictionary = {}
) -> Dictionary:
	controller.reset()
	var source_context := BASE_CONTEXT.duplicate(true)
	controller.update(0.0, source_context, {})
	var teddy: Object = controller.teddy_bear_state
	# Fixture setup only arms the public hit-trigger contract. Activation,
	# launch, and projection all traverse Stage3BossVariantSkillState's public
	# register_boss_hit/update methods; no private boss-state method is called.
	teddy.boss_special_gauge = 0.0
	teddy.cotton_throw_cooldown = 999.0
	teddy.cotton_bomb_cooldown = 999.0
	teddy.deadly_hug_cooldown = 999.0
	teddy.heart_beam_cooldown = 999.0
	var trigger_key := ""
	match skill_id:
		"cotton_throw":
			teddy.boss_special_gauge = 150.0
			teddy.cotton_throw_cooldown = 0.0
			teddy.cotton_throw_pity_failures = 6
			trigger_key = "teddy_cotton_throw_triggered"
		"cotton_bomb":
			teddy.boss_special_gauge = 100.0
			teddy.cotton_bomb_cooldown = 0.0
			teddy.cotton_bomb_pity_failures = 9
			trigger_key = "teddy_cotton_bomb_triggered"
		"deadly_hug":
			teddy.boss_special_gauge = 200.0
			teddy.deadly_hug_cooldown = 0.0
			teddy.deadly_hug_pity_failures = 4
			trigger_key = "teddy_deadly_hug_triggered"
		"heart_beam":
			teddy.boss_special_gauge = 100.0
			teddy.heart_beam_cooldown = 0.0
			teddy.heart_beam_pity_failures = 4
			trigger_key = "teddy_heart_beam_triggered"
	last_trigger_result = controller.register_boss_hit(
		source_context.get("ball_vel", Vector2.ZERO),
		source_context,
		{}
	)
	if trigger_key.is_empty() or not bool(last_trigger_result.get(trigger_key, false)):
		return {}
	var public_update_steps := 12 if skill_id in ["cotton_throw", "cotton_bomb"] else 3
	for _step_index in range(public_update_steps):
		controller.update(0.05, source_context, {})
	var context: Dictionary = controller.get_actor_draw_context(true)
	context.merge(BASE_CONTEXT.duplicate(true), false)
	if not layout.is_empty():
		context["game_offset"] = layout.get("game_offset", Vector2.ZERO)
		context["render_scale"] = layout.get("render_scale", 1.0)
	return context


func build_inactive_context(layout: Dictionary = {}) -> Dictionary:
	controller.reset()
	controller.update(0.0, BASE_CONTEXT.duplicate(true), {})
	var context: Dictionary = controller.get_actor_draw_context(true)
	context.merge(BASE_CONTEXT.duplicate(true), false)
	if not layout.is_empty():
		context["game_offset"] = layout.get("game_offset", Vector2.ZERO)
		context["render_scale"] = layout.get("render_scale", 1.0)
	return context


func draw_production(canvas: CanvasItem, context: Dictionary) -> void:
	draw_context_builder.context = context.duplicate(true)
	scene_draw_count += 1
	scene_drawer.draw(
		canvas,
		registry,
		{
			"width": 760.0,
			"height": 750.0,
			"pillar_width": 80.0,
			"view_size": DEFAULT_VIEW_SIZE,
			"context_owner": canvas,
		}
	)


func get_fx_status() -> Dictionary:
	return actor_renderer.variant_boss_renderer.get_teddy_skill_fx_status()


func set_force_resource_fallback_for_tests(enabled: bool) -> void:
	actor_renderer.variant_boss_renderer.set_teddy_skill_fx_force_resource_fallback_for_tests(
		enabled
	)


func set_force_legacy_overlap_for_tests(enabled: bool) -> void:
	actor_renderer.variant_boss_renderer.set_teddy_skill_fx_force_legacy_overlap_for_tests(
		enabled
	)


func get_judgment_snapshot() -> Dictionary:
	var teddy: Object = controller.teddy_bear_state
	return {
		"state": controller.get_snapshot(),
		"can_trigger": {
			"cotton_throw": teddy.can_trigger_cotton_throw(),
			"cotton_bomb": teddy.can_trigger_cotton_bomb(),
			"deadly_hug": teddy.can_trigger_deadly_hug(),
			"heart_beam": teddy.can_trigger_heart_beam(),
		},
	}


func reset_renderer() -> void:
	actor_renderer.reset()


func get_production_route_status() -> Dictionary:
	return {
		"battle_scene_draw_count": scene_draw_count,
		"scene_context_build_count": draw_context_builder.scene_context_build_count,
		"actor_context_build_count": draw_context_builder.actor_context_build_count,
		"stage_router_actor_lookup_count": router.actor_lookup_count if router != null else 0,
	}
