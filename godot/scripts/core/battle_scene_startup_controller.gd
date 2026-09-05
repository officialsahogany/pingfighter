extends RefCounted

const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")

const BattleSceneReadyLifecycle := preload("res://scripts/core/battle_scene_ready_lifecycle.gd")
const BattleSceneSelectionStartupLifecycle := preload("res://scripts/core/battle_scene_selection_startup_lifecycle.gd")
const BattleSceneTeardownLifecycle := preload("res://scripts/core/battle_scene_teardown_lifecycle.gd")

var ready_lifecycle: Object = BattleSceneReadyLifecycle.new()
var selection_startup_lifecycle: Object = BattleSceneSelectionStartupLifecycle.new()
var teardown_lifecycle: Object = BattleSceneTeardownLifecycle.new()


func ready(owner: Node, registry: Object, module_getter: Callable, callbacks: Dictionary) -> void:
	ready_lifecycle.ready(self, owner, registry, module_getter, callbacks)


func exit_tree(owner: Node, registry: Object, cached_module_getter: Callable, callbacks: Dictionary) -> void:
	teardown_lifecycle.exit_tree(owner, registry, cached_module_getter, callbacks)


func _apply_selection_state(owner: Object) -> void:
	selection_startup_lifecycle.apply_selection_state(owner)


func _consume_skip_battle_logo_once(owner: Object) -> bool:
	if owner == null or not owner.has_method("get_node_or_null"):
		return false
	var selection_state: Node = owner.get_node_or_null("/root/GameSelectionState")
	if selection_state != null and selection_state.has_method("consume_skip_battle_logo_once"):
		return bool(selection_state.consume_skip_battle_logo_once())
	return false


func _normalize_league_mode(mode: String) -> String:
	return selection_startup_lifecycle.normalize_league_mode(mode)


func _normalize_runtime_character_id(value: Variant) -> String:
	return selection_startup_lifecycle.normalize_runtime_character_id(value)


func _configure_battle_window(owner: Object, module_getter: Callable) -> void:
	if owner == null or not owner.has_method("get_window"):
		return
	var view_layout: Object = _get_module(module_getter, "battle_view_layout")
	if view_layout != null and view_layout.has_method("configure_window"):
		view_layout.configure_window(owner.get_window())


func _prewarm_first_draw_loading(owner: Object, module_getter: Callable) -> void:
	var diagnostic_started := Diagnostic.begin()
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	Diagnostic.finish(Diagnostic.Phase.PERF_LOGGER_LOOKUP, diagnostic_started)
	var sample_start := _perf_begin(perf_logger)
	# These lookups used to sit inside or immediately above the first visible
	# draw. Materialize scripts/instances here; disk asset work remains staged.
	var detail_start := _perf_begin(perf_logger)
	_get_module(module_getter, "battle_scene_intro_frame_controller")
	_perf_end(perf_logger, "startup.prewarm_first_draw_loading.intro_frame", detail_start)
	detail_start = _perf_begin(perf_logger)
	_get_module(module_getter, "penguin_logo_intro")
	_perf_end(perf_logger, "startup.prewarm_first_draw_loading.penguin_logo", detail_start)
	detail_start = _perf_begin(perf_logger)
	var loading_renderer: Object = _get_module(module_getter, "battle_loading_screen_renderer")
	_perf_end(perf_logger, "startup.prewarm_first_draw_loading.loading_renderer", detail_start)
	if loading_renderer != null and loading_renderer.has_method("prewarm_runtime_nodes"):
		detail_start = _perf_begin(perf_logger)
		loading_renderer.prewarm_runtime_nodes(owner)
		_perf_end(perf_logger, "startup.prewarm_first_draw_loading.loading_runtime_nodes", detail_start)
	_perf_end(perf_logger, "startup.prewarm_first_draw_loading", sample_start)


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var value: Variant = module_getter.call(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _queue_redraw(owner: Object) -> void:
	if owner != null and owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
