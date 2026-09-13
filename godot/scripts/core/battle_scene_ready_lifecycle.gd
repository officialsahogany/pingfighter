extends RefCounted

const BootMarkers := preload("res://scripts/core/battle_perf_boot_markers.gd")

const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")


func ready(startup: Object, owner: Node, _registry: Object, module_getter: Callable, _callbacks: Dictionary) -> void:
	BootMarkers.begin(owner)
	if startup == null:
		return
	var started := Diagnostic.begin()
	startup._apply_selection_state(owner)
	Diagnostic.finish(Diagnostic.Phase.SELECTION, started)
	started = Diagnostic.begin()
	startup._configure_battle_window(owner, module_getter)
	Diagnostic.finish(Diagnostic.Phase.WINDOW, started)
	# _draw can run immediately after _ready. Materialize the intro controller
	# and retained loading host before that first visible callback; asset IO stays
	# in the staged boot warmup.
	started = Diagnostic.begin()
	startup._prewarm_first_draw_loading(owner, module_getter)
	Diagnostic.finish(Diagnostic.Phase.FIRST_DRAW_MODULES, started)
	if not startup._consume_skip_battle_logo_once(owner):
		var logo_intro: Object = startup._get_module(module_getter, "penguin_logo_intro")
		if logo_intro != null and logo_intro.has_method("begin") and bool(logo_intro.begin(owner)):
			startup._queue_redraw(owner)
			return
	startup._queue_redraw(owner)
