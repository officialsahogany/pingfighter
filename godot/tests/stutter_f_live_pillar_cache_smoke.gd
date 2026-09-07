extends SceneTree

const PrewarmController := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const SceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const PillarUi := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const StatusOrb := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage5Pillar := preload("res://scripts/stages/stage5/stage5_pillar_scene_drawer.gd")
const BackgroundCache := preload("res://scripts/hud/pillar_orb_background_cache.gd")

var _failures: Array[String] = []


class BattleOwner extends Node2D:

	var current_stage := 5
	var selected_character_type := "smasher"


class Registry extends RefCounted:

	var status: Object = StatusOrb.new()
	var layout: Object = ViewLayout.new()
	var ui: Object = PillarUi.new()
	var config: Object = SceneConfig.new()
	var pillar: Object = Stage5Pillar.new()

	func get_instance(key: String) -> Object:
		match key:
			"pillar_status_orb_renderer": return status
			"battle_view_layout": return layout
			"stage1_pillar_ui_renderer": return ui
			"battle_scene_config": return config
			"stage5_hongryun_pillar_scene_drawer": return pillar
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	root.add_child(viewport)
	var owner := BattleOwner.new()
	viewport.add_child(owner)
	var registry := Registry.new()
	var controller := PrewarmController.new()
	var game_layout: Dictionary = registry.layout.build_game_layout(Vector2(viewport.size), 760.0, 750.0)
	var ui_layout: Dictionary = registry.ui.layout_helper.build_layout(
		game_layout["game_offset"], game_layout["game_size"], {"height": 750.0}
	)
	var radius: float = float(ui_layout["orb_radius"])
	seed(936172)
	var expected_random := randf()
	seed(936172)
	var finished := false
	var calls := 0
	while not finished and calls < 10:
		# Actual stage-5 loading dispatch, using the real shared pillar and orb owners.
		finished = controller._run_stage5_runtime_prewarm_step(owner, Callable(registry, "get_instance"), 2)
		calls += 1
	_expect(finished, "production stage-5 pillar loading must finish")
	_expect(randf() == expected_random, "live-radius prewarm must preserve authoritative RNG exactly")
	_expect(owner.current_stage == 5 and owner.selected_character_type == "smasher", "prewarm must preserve owner stage and character")
	_expect(not bool(registry.status.gauge_renderer._display_ratio_initialized), "prewarm must not advance gauge presentation state")
	var cache: Object = registry.status.gauge_renderer.background_cache
	var outer := Color(0.02, 0.05, 0.12, 1.0)
	var inner := Color(0.08, 0.13, 0.26, 1.0)
	var reference := BackgroundCache.new()
	for draw_radius: float in [radius, radius * 1.15]:
		var count_before: int = cache._texture_cache.size()
		var actual: Texture2D = cache._get_radial_texture(draw_radius, outer, inner)
		_expect(cache._texture_cache.size() == count_before,
			"production loading must retain the exact live-radius texture before first draw")
		var expected: Texture2D = reference._get_radial_texture(draw_radius, outer, inner)
		_expect(actual.get_image().get_data() == expected.get_image().get_data(),
			"prewarmed and original radial texture pixels must match exactly")
	print("stutter_f_live_pillar_cache_smoke: radius=%.6f calls=%d textures=%d" % [radius, calls, cache._texture_cache.size()])
	viewport.free()
	if _failures.is_empty():
		print("stutter_f_live_pillar_cache_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
