extends "res://tests/support/hud_obstacle_fixture.gd"

static var instances: Array = []

const Resolver := preload("res://scripts/ball/hud_obstacle_payload_resolver.gd")
var resolver := Resolver.new()
var skill := preload("res://scripts/characters/smasher_skill_state.gd").new()
var config := preload("res://scripts/characters/smasher_skill_config.gd").new()
var dash := preload("res://scripts/characters/smasher_dash_state.gd").new()
var boss := preload("res://scripts/ai/boss_ai_state.gd").new()
var round_state := preload("res://scripts/core/round_flow_state.gd").new()
var intensity := preload("res://scripts/ball/ball_intensity.gd").new()
var items := preload("res://scripts/items/active_item_runtime.gd").new()
var driver := preload("res://scripts/core/battle_scene_ball_update_driver.gd").new()

func _init(width: float = 1334.0) -> void:
	super(width)
	instances.append(self)
	while not items.prewarm_initialization_step():
		pass
	round_state.begin_serve(Time.get_ticks_msec())
	config.equipped_skills = ["fireball", "plasma", "", "warp_gate", "cleanse"]
	dash.reset_full(2)
	boss.boss_dash_max_tokens = 2
	registry.modules.merge({"smasher_skill_state": skill, "smasher_skill_config": config,
		"smasher_dash_state": dash, "boss_ai_state": boss, "round_flow_state": round_state,
		"ball_intensity": intensity, "active_item_runtime": items,
		"ball_update_controller": controller}, true)
	builder = Context.new()
	registry.modules["ball_update_context"] = builder
	refresh()

static func dispose_all() -> void:
	for f in instances:
		f.owner.set("gameplay_modules", null)
		f.deps.clear()
		f.registry.modules.clear()
	instances.clear()

func refresh() -> void:
	context = builder.build_update_context(owner)
	deps = builder.build_update_deps(registry, context).duplicate()
	deps["owner"] = owner
	deps["registry"] = registry

func resolve(id: String, hitter: String, msec: int = 1000) -> Dictionary:
	context["current_msec"] = msec
	return resolver.resolve(id, hitter, context, deps)

func drain() -> void:
	skill.trigger_cooldown("fireball", 0, 30)
	skill.trigger_cooldown("plasma", 0, 30)
	dash.token_state.dash_tokens = 0
	boss.boss_dash_tokens = 0
	boss.boss_dash_charge_timer_frames = 123.0
	owner.set("special_gauge", 50.0)

func item(name: String) -> Dictionary:
	return items.item_catalog.build_item_by_name(name)
