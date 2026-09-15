extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var registry := Fixture.Registry.new()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(2020, 1246)
	root.add_child(viewport)
	var owner := Fixture.BattleOwner.new()
	owner.gameplay_modules = registry
	viewport.add_child(owner)
	for width in [Policy.STAGE1_PLAYFIELD_WIDTH, 760.0]:
		owner.set("playfield_width", width)
		var config: Object = registry.get_instance("battle_scene_config")
		var view: Object = registry.get_instance("battle_view_layout")
		var layout: Dictionary = view.build_game_layout(Vector2(2020, 1246), width, 750.0)
		var ball := preload("res://scripts/ball/ball_update_context.gd").new()
		var update := preload("res://scripts/core/battle_update_context.gd").new()
		var playfield := preload("res://scripts/core/battle_draw_playfield_scene_context.gd").new()
		var scene: Dictionary = playfield.build(owner, Vector2.ZERO, registry)
		var contexts := {
			"startup": config.build_startup_context(owner),
			"draw_config": config.build_draw_context(owner),
			"ball_update": ball.build_update_context(owner),
			"ball_reset": ball.build_reset_config(owner),
			"ball_serve": ball.build_serve_config(owner),
			"boss_ai": update.build_boss_ai_context(owner, registry),
			"player_deps_config": update.actor_context.player_control_deps_builder.build_config("smasher", owner),
			"player_config": preload("res://scripts/core/battle_scene_player_control_config_builder.gd").new().build_config(owner, registry, "smasher", update),
			"effects": preload("res://scripts/core/battle_update_effects_owner_context_builder.gd").new().build_context(owner, registry, "smasher", {}),
			"playfield": scene,
			"actor": preload("res://scripts/core/battle_draw_actor_context.gd").new().build(scene, {}),
			"pillar": preload("res://scripts/core/battle_draw_pillar_context.gd").new().build_scene_context(owner, Vector2(2020, 1246), layout, 0.0),
		}
		for label in contexts:
			var context: Dictionary = contexts[label]
			_expect(float(context.get("width", -1.0)) == width, label + " width")
			if context.has("play_right"):
				_expect(float(context.play_right) == width, label + " play_right")
			if context.has("game_size"):
				_expect(is_equal_approx(context.game_size.x, width * float(layout.render_scale)), label + " screen width")
		var hud := preload("res://scripts/hud/active_item_hud_interaction_controller.gd").new()
		var hit: Dictionary = hud._build_layout_context(owner, Callable(registry, "get_instance"))
		_expect(hit.game_offset == layout.game_offset and hit.game_size == layout.game_size, "HUD hit geometry")
		var hover := preload("res://scripts/hud/skill_orb_tooltip_hover_state.gd").new()
		_expect(hover._build_scene_config(registry, owner).width == width, "tooltip draw config")
		var drawer := preload("res://scripts/core/battle_scene_drawer.gd").new()
		var surface: Dictionary = drawer._build_draw_surface(owner, registry)
		_expect(surface.width == width and surface.layout.game_size == layout.game_size, "production draw surface")
		var mobile := preload("res://scripts/core/battle_mobile_touch_controller.gd").new()
		_expect(mobile._build_layout_context(owner, Callable(registry, "get_instance")).game_size == layout.game_size, "mobile layout")
	viewport.free()
	_finish()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	if _failures.is_empty():
		print("stage1_playfield_width_context_parity_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
