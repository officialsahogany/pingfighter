extends SceneTree

const BattleSceneIntroFrameController := preload("res://scripts/core/battle_scene_intro_frame_controller.gd")
const BattleSceneStartupController := preload("res://scripts/core/battle_scene_startup_controller.gd")

var _failures: Array[String] = []


class FakePerfLogger:
	extends RefCounted

	func begin_sample() -> int:
		return 1

	func finish_sample(_label: String, _start_usec: int) -> void:
		pass


class FakeLogoIntro:
	extends RefCounted

	func is_active() -> bool:
		return false


class FakeLoadingRenderer:
	extends RefCounted

	var asset_prewarm_calls := 0
	var runtime_prewarm_calls := 0
	var draw_calls := 0

	func prewarm_assets() -> void:
		asset_prewarm_calls += 1

	func prewarm_runtime_nodes(_owner: Object) -> void:
		runtime_prewarm_calls += 1

	func draw(_canvas: CanvasItem, _owner: Object, _module_getter: Callable, _view_size: Vector2, _context: Dictionary) -> void:
		draw_calls += 1


class LazyRegistry:
	extends RefCounted

	var factories: Dictionary = {}
	var cached: Dictionary = {}
	var instance_calls: Dictionary = {}
	var cached_calls: Dictionary = {}

	func get_instance(key: String) -> Object:
		instance_calls[key] = int(instance_calls.get(key, 0)) + 1
		if not cached.has(key):
			cached[key] = factories.get(key, null)
		return cached.get(key, null)

	func get_cached_instance(key: String) -> Object:
		cached_calls[key] = int(cached_calls.get(key, 0)) + 1
		return cached.get(key, null)


func _init() -> void:
	_verify_startup_prewarm_seals_first_draw()
	_verify_removed_loading_cache_key_is_red()

	if _failures.is_empty():
		print("battle_intro_first_draw_cache_seal_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_startup_prewarm_seals_first_draw() -> void:
	var owner := Node2D.new()
	var intro := BattleSceneIntroFrameController.new()
	var loading := FakeLoadingRenderer.new()
	var registry := _build_registry(intro, loading)
	var module_getter := Callable(registry, "get_instance")
	BattleSceneStartupController.new()._prewarm_first_draw_loading(owner, module_getter)
	registry.instance_calls.clear()

	var handled := bool(intro.draw_intro_or_boot(
		null,
		owner,
		registry,
		module_getter,
		_build_loading_callbacks(),
		Vector2(1280.0, 720.0)
	))

	_expect(handled, "first boot draw should be handled by the loading renderer")
	_expect(loading.asset_prewarm_calls == 0, "startup should leave asset IO to the staged loading warmup")
	_expect(loading.runtime_prewarm_calls == 1, "startup should materialize loading runtime nodes once")
	_expect(loading.draw_calls == 1, "prewarmed loading renderer should draw once")
	_expect(registry.instance_calls.is_empty(), "first draw after prewarm must not call the creating registry path")
	owner.free()


func _verify_removed_loading_cache_key_is_red() -> void:
	var owner := Node2D.new()
	var intro := BattleSceneIntroFrameController.new()
	var loading := FakeLoadingRenderer.new()
	var registry := _build_registry(intro, loading)
	var module_getter := Callable(registry, "get_instance")
	BattleSceneStartupController.new()._prewarm_first_draw_loading(owner, module_getter)
	registry.cached.erase("battle_loading_screen_renderer")
	registry.instance_calls.clear()

	intro.draw_intro_or_boot(
		null,
		owner,
		registry,
		module_getter,
		_build_loading_callbacks(),
		Vector2(1280.0, 720.0)
	)

	_expect(loading.draw_calls == 0, "removed loading prewarm key must make the first-draw seal RED")
	_expect(registry.instance_calls.is_empty(), "RED counterproof must still refuse a hot-path cold creation")
	owner.free()


func _build_registry(intro: Object, loading: Object) -> LazyRegistry:
	var registry := LazyRegistry.new()
	registry.factories = {
		"battle_perf_logger": FakePerfLogger.new(),
		"battle_scene_intro_frame_controller": intro,
		"penguin_logo_intro": FakeLogoIntro.new(),
		"battle_loading_screen_renderer": loading,
	}
	return registry


func _build_loading_callbacks() -> Dictionary:
	return {
		"is_battle_initialized": func() -> bool: return false,
		"is_stage_landing_intro_started": func() -> bool: return false,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
