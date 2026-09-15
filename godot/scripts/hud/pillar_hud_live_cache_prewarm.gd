extends RefCounted

# Stage loading owns this pass. Use the same two layout owners as the visible
# pillar overlay; nominal window heights omit the desktop render margins.
const REVERSE_FIXTURE_ENV := "STUTTER_F_REV4_LIVE_PILLAR_REVERSE"

var _completed_key := ""
var _active_key := ""
var _active_radius := 0.0
var _active_renderer: Object = null


func prewarm_step(owner: Object, module_getter: Callable) -> bool:
	if OS.get_environment(REVERSE_FIXTURE_ENV) == "1":
		return true
	if not (owner is CanvasItem) or not owner.is_inside_tree() or not module_getter.is_valid():
		return true
	var view_layout: Object = module_getter.call("battle_view_layout")
	var ui: Object = module_getter.call("stage1_pillar_ui_renderer")
	var renderer: Object = module_getter.call("pillar_status_orb_renderer")
	var scene_config: Object = module_getter.call("battle_scene_config")
	if view_layout == null or ui == null or renderer == null or scene_config == null:
		return true
	var config: Dictionary = scene_config.build_draw_context(owner)
	var game_layout: Dictionary = view_layout.build_game_layout(
		owner.get_viewport_rect().size, float(config["width"]), float(config["height"])
	)
	var ui_layout: Dictionary = ui.layout_helper.build_layout(
		game_layout["game_offset"], game_layout["game_size"], config
	)
	var radius: float = maxf(16.0, float(ui_layout["orb_radius"]))
	var key := "%d|%.6f" % [renderer.get_instance_id(), radius]
	if _active_key == "" and _completed_key == key:
		return true
	if _active_key == "":
		_active_key = key
		_active_radius = radius
		_active_renderer = renderer
	# Finish an in-flight radius before switching after a window resize. The orb
	# owner shares its three-pass cursor with the preceding nominal-radius pass.
	if not bool(_active_renderer.prewarm_caches_step([_active_radius])):
		return false
	_completed_key = _active_key
	_active_key = ""
	_active_renderer = null
	return _completed_key == key
