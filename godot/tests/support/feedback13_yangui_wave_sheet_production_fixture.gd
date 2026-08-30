extends RefCounted

const BattlePlayfieldSceneDrawer := preload(
	"res://scripts/core/battle_playfield_scene_drawer.gd"
)
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const PerkConversionFlags := preload(
	"res://scripts/characters/perk_conversion_flags.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")


class FakeOwner:
	extends RefCounted

	var special_gauge := 100.0
	var player_pos := Vector2(302.5, 690.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var ball_active := false
	var ball_pos := Vector2(380.0, 420.0)
	var ball_vel := Vector2(5.0, 12.0)
	var ball_radius := 14.3
	var ball_size := 28.6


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

	var owner: Object = null
	var scene_context_build_count := 0
	var actor_context_build_count := 0

	func build_scene_context(
		_canvas: CanvasItem,
		_shake_offset: Vector2,
		_registry: Object
	) -> Dictionary:
		scene_context_build_count += 1
		return {
			"current_stage": 1,
			"width": 760.0,
			"height": 750.0,
			"player_pos": owner.player_pos,
			"player_paddle_size": Vector2(
				owner.player_paddle_width,
				owner.player_paddle_height
			),
			"ball_active": owner.ball_active,
			"ball_pos": owner.ball_pos,
			"ball_vel": owner.ball_vel,
			"ball_size": owner.ball_size,
		}

	func build_scene_deps(
		_registry: Object,
		_feedback: Object,
		_power_state: Object,
		_draw_context: Dictionary
	) -> Dictionary:
		return {}

	func build_actor_context(
		_draw_context: Dictionary,
		_deps: Dictionary,
		_perf_logger: Object = null
	) -> Dictionary:
		actor_context_build_count += 1
		return {}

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


var owner := FakeOwner.new()
var registry := FixtureRegistry.new()
var runtime: Object = MythicItemRuntime.new()
var perk_state: Object = RuntimePerkState.new()
var playfield_drawer: Object = BattlePlayfieldSceneDrawer.new()
var scene_drawer: Object = BattleSceneDrawer.new()
var view_layout: Object = BattleViewLayout.new()
var draw_context := FixtureDrawContext.new()
var production_controller_calls := 0
var production_drawer_calls := 0


func build(activate_wave: bool = true) -> void:
	PerkConversionFlags.debug_set_enabled(true)
	while not runtime.prewarm_initialization_step(false):
		pass
	runtime.runtime_perk_state_ref = perk_state
	perk_state.runtime_skill_levels["yangui_hoechun"] = 1
	draw_context.owner = owner
	registry.instances = {
		"battle_draw_context": draw_context,
		"battle_playfield_scene_drawer": playfield_drawer,
		"battle_view_layout": view_layout,
		"mythic_item_runtime": runtime,
	}
	if activate_wave:
		runtime.yangui_hoechun_runtime.set_test_proc_rolls([0.10])
		perk_state.notify_perk_fusion_skill_used()
	advance_production_controller(0.0)
	if activate_wave:
		advance_production_controller(0.50)


func advance_production_controller(delta: float) -> void:
	production_controller_calls += 1
	runtime.update(owner, registry, delta)


func draw_production(canvas: CanvasItem) -> void:
	production_drawer_calls += 1
	scene_drawer.draw(
		canvas,
		registry,
		{
			"width": 760.0,
			"height": 750.0,
			"pillar_width": 0.0,
			"view_size": Vector2(760.0, 750.0),
			"context_owner": canvas,
		}
	)


func get_pipeline_status() -> Dictionary:
	var status_value: Variant = runtime.field_effect_renderer.call(
		"get_yangui_hoechun_pipeline_status"
	)
	if status_value is Dictionary:
		return status_value as Dictionary
	return {}


func get_direction_snapshot() -> Dictionary:
	return runtime.yangui_hoechun_runtime.get_draw_context().duplicate(true)


func get_controller_status() -> Dictionary:
	return {
		"controller_calls": production_controller_calls,
		"drawer_calls": production_drawer_calls,
		"gauge": owner.special_gauge,
		"pending_activations": perk_state.peek_pending_chosik_activations(),
		"wave_count": runtime.yangui_hoechun_runtime.get_debug_wave_contexts().size(),
		"visible": runtime.yangui_hoechun_runtime.has_visible_effects(),
	}


func get_production_route_status() -> Dictionary:
	return {
		"battle_scene_draw_count": production_drawer_calls,
		"scene_context_build_count": draw_context.scene_context_build_count,
		"actor_context_build_count": draw_context.actor_context_build_count,
		"mythic_field_draw_routes": get_pipeline_status().get(
			"draw_routes",
			[]
		),
	}


func cleanup() -> void:
	PerkConversionFlags.debug_set_enabled(false)
