extends Node2D

const Layer := preload("res://scripts/hud/pillar_hud_retained_layer.gd")
const Policy := preload("res://scripts/hud/pillar_hud_retained_policy.gd")
const HOST_NAME := "PillarHudRetainedHost"
const META_KEY := &"d1_pillar_retained_host"
const REVERSE_ENV := "PILLAR_HUD_RETAINED_REVERSE"
# Fixed ordered slots are prepared at stage entry, never allocated in draw.
const LAYER_COUNT := 96

var layers: Array[Node2D] = []
var force_immediate := false
var frame_immediate := false
var uses_scene_policy := false
var _policy: Object = Policy.new()
var retained_usec := 0
var _shell_usec := 0
var _shell_pending := false
var _perf_logger_ref: WeakRef
var fx_refs: Array[WeakRef] = []
var _hud_submitted := false
var _had_hud := false
var hide_count := 0


static func prepare(canvas: CanvasItem) -> Node2D:
	var existing := find_host(canvas)
	if existing != null:
		return existing
	var script: Script = load("res://scripts/hud/pillar_hud_retained_host.gd")
	var host: Node2D = script.new()
	host.name = HOST_NAME
	host.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	host.force_immediate = OS.get_environment(REVERSE_ENV) == "1"
	for index in range(LAYER_COUNT):
		var layer := Layer.new()
		layer.name = "Layer%02d" % index
		host.layers.append(layer)
		host.add_child(layer)
	canvas.add_child(host)
	canvas.set_meta(META_KEY, weakref(host))
	# CanvasItem emits draw after the owner's _draw callback. A skipped HUD
	# submission therefore hides retained commands in that same render, including
	# loading, modal, stage switch and terminal frames. No per-frame scan/query.
	canvas.draw.connect(host.finish_owner_draw)
	RenderingServer.frame_post_draw.connect(host.flush_shell_sample)
	return host


static func find_host(canvas: CanvasItem) -> Node2D:
	if canvas == null or not canvas.has_meta(META_KEY):
		return null
	var reference: WeakRef = canvas.get_meta(META_KEY)
	return reference.get_ref() as Node2D


static func is_active(canvas: CanvasItem) -> bool:
	var host := find_host(canvas)
	return host != null and not host.force_immediate and not host.frame_immediate


static func begin_scene_frame(canvas: CanvasItem, getter: Callable) -> void:
	var host := find_host(canvas)
	if host != null:
		host.uses_scene_policy = true
		host.set_frame_immediate(host._policy.needs_inline(getter))


static func preserve_tooltip_order(canvas: CanvasItem, game_offset: Vector2, game_size: Vector2) -> void:
	var host := find_host(canvas)
	if host == null or not host.uses_scene_policy or not canvas.is_inside_tree():
		return
	var pointer := canvas.get_viewport().get_mouse_position()
	if not Rect2(game_offset, game_size).has_point(pointer):
		host.set_frame_immediate(true)


static func mark_hud_draw(canvas: CanvasItem) -> void:
	var host := find_host(canvas)
	if host != null:
		host._hud_submitted = true


static func defer_shell_sample(canvas: CanvasItem, logger: Object, started: int) -> bool:
	var host := find_host(canvas)
	if not is_active(canvas) or logger == null or started <= 0:
		return false
	host._perf_logger_ref = weakref(logger)
	host._shell_usec = Time.get_ticks_usec() - started
	host._shell_pending = true
	return true


static func project_key(context: Dictionary, excluded: Array) -> Array:
	var key: Array = []
	for field: Variant in context:
		if not excluded.has(field):
			key.append(field)
			key.append(context[field])
	return key


static func dispatch(canvas: CanvasItem, slot: int, callback: Callable, args: Array, key: Array, continuous: bool = false) -> void:
	var host := find_host(canvas)
	if host != null and not host.force_immediate and not host.frame_immediate:
		host.layers[slot].submit(callback, args, key, continuous)
		return
	var arguments: Array = [canvas]
	arguments.append_array(args)
	callback.callv(arguments)


func finish_owner_draw() -> void:
	var started := Time.get_ticks_usec()
	for layer in layers:
		layer.finish_owner_draw()
	if _had_hud and not _hud_submitted:
		hide_count += 1
		for reference in fx_refs:
			var fx: Object = reference.get_ref()
			if fx != null:
				fx.begin_frame()
				fx.end_frame()
	_had_hud = _hud_submitted
	_hud_submitted = false
	# This signal is also outside shell._draw. Include visibility/revision-host
	# bookkeeping, then let the following child draws add their callback time.
	retained_usec = Time.get_ticks_usec() - started


func flush_shell_sample() -> void:
	if not _shell_pending:
		return
	_shell_pending = false
	var logger: Object = _perf_logger_ref.get_ref()
	if logger != null:
		# Moving a callback out of shell._draw must not manufacture a speedup.
		# Keep one shell sample per frame, including all D1 child submission CPU.
		logger.record_value_sample("draw.shell.total", _shell_usec + retained_usec)
		logger.record_value_sample("draw.pillar.retained.total", retained_usec)


func set_immediate(value: bool) -> void:
	force_immediate = value
	for layer in layers:
		layer.clear()


func set_frame_immediate(value: bool) -> void:
	if value == frame_immediate:
		return
	frame_immediate = value
	if value:
		for layer in layers:
			layer.clear()


func get_counts() -> Dictionary:
	var result := {"static_requests": 0, "static_draws": 0, "dynamic_requests": 0, "dynamic_draws": 0}
	for layer in layers:
		var prefix := "dynamic" if layer.animated else "static"
		result[prefix + "_requests"] += layer.redraw_request_count
		result[prefix + "_draws"] += layer.draw_invocation_count
	return result
