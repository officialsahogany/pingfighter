extends Node2D

var revision := 0
var redraw_request_count := 0
var draw_invocation_count := 0
var command_build_count := 0
var animated := false
var dynamic_content := false
var touched := false
var _has_key := false
var _key: Array = []
var _callback: Callable
var _args: Array = []
var tracking_host: Node
var accounting_host: Node
var frame_cost: RefCounted
var metrics: RefCounted
var metric_label := ""
var key_fields: Array = []
var _retained_order := -1


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func set_retained_order(order: int) -> void:
	if _retained_order == order:
		return
	_retained_order = order
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	RenderingServer.canvas_item_set_draw_index(get_canvas_item(), order)
	if started > 0:
		metrics.canvas += Time.get_ticks_usec() - started
		metrics.count_event("order_calls")


func set_retained_origin(origin: Vector2) -> void:
	if position == origin:
		return
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	position = origin
	if started > 0:
		metrics.canvas += Time.get_ticks_usec() - started
		metrics.count_event("transform_calls")


func set_retained_transform(value: Transform2D) -> void:
	if transform == value:
		return
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	transform = value
	if started > 0:
		metrics.canvas += Time.get_ticks_usec() - started
		metrics.count_event("transform_calls")
		metrics.count_event("transform." + metric_label)


func submit(callback: Callable, args: Array, key: Array, continuous: bool) -> void:
	if not continuous and callback == _callback and reuse(key):
		return
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	var owned := args.duplicate(true)
	if started > 0:
		metrics.snapshot += Time.get_ticks_usec() - started
	submit_owned(callback, owned, key, continuous)


# Check before constructing callbacks/arguments. A hit reuses the engine's
# commands and the immutable argument snapshot, including after hide/return.
func reuse(key: Array, fields: Array = []) -> bool:
	var tracing: bool = metrics != null and metrics.enabled
	var started := Time.get_ticks_usec() if tracing else 0
	var canvas_before: int = metrics.canvas if tracing else 0
	if not fields.is_empty():
		key_fields = fields
	_touch()
	var hit := _has_key and key == _key
	if tracing:
		metrics.reuse_calls += 1
		metrics.key_compare += maxi(0, Time.get_ticks_usec() - started - (metrics.canvas - canvas_before))
	return hit


# Producers may share one owned context snapshot across a frame's thin layers.
func submit_owned(callback: Callable, args: Array, key: Array, continuous: bool) -> void:
	var tracing: bool = metrics != null and metrics.enabled
	var started := Time.get_ticks_usec() if tracing else 0
	var canvas_before: int = metrics.canvas if tracing else 0
	var snapshot_before: int = metrics.snapshot if tracing else 0
	var diagnostics_before: int = metrics.diagnostics if tracing else 0
	if tracing:
		metrics.submit_calls += 1
	_touch()
	animated = continuous or dynamic_content
	# The producer reuses dictionaries. Own a value snapshot on invalidation;
	# never retain a borrowed mutable revision key or draw argument container.
	if continuous or not _has_key or key != _key or callback != _callback:
		if metric_label.begins_with("boss.slot_") and not metric_label.ends_with(".chrome") and not metric_label.ends_with(".fill") and not metric_label.ends_with(".tray"):
			metric_label += (".chrome" if int(args.back()) == 1 else ".fill") if callback.get_method() == &"_draw_card_parts" else ".tray"
		if tracing and not continuous:
			metrics.key_change(metric_label, key_fields, _key, key, _has_key, callback != _callback)
		_callback = callback
		_has_key = true
		var snapshot_started := Time.get_ticks_usec() if tracing else 0
		_key = key.duplicate(true)
		if tracing:
			metrics.snapshot += Time.get_ticks_usec() - snapshot_started
		_args = [self]
		_args.append_array(args)
		command_build_count += 1
		revision += 1
		redraw_request_count += 1
		var canvas_started := Time.get_ticks_usec() if tracing else 0
		queue_redraw()
		if tracing:
			metrics.queue_redraw_calls += 1
			metrics.canvas += Time.get_ticks_usec() - canvas_started
	if tracing:
		metrics.layer_update += maxi(0, Time.get_ticks_usec() - started - (metrics.canvas - canvas_before) - (metrics.snapshot - snapshot_before) - (metrics.diagnostics - diagnostics_before))


func _touch() -> void:
	if not touched:
		touched = true
		if tracking_host != null:
			tracking_host.submitted_layers.append(self)
	if not visible:
		var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
		visible = true
		if started > 0:
			metrics.visibility_calls += 1
			metrics.canvas += Time.get_ticks_usec() - started


func finish_owner_draw() -> void:
	visible = touched
	touched = false


func _draw() -> void:
	if not visible or not _callback.is_valid():
		return
	var started := Time.get_ticks_usec()
	var redraw_before: int = frame_cost.redraw_sum() if frame_cost != null else 0
	draw_invocation_count += 1
	var owner_host: Node = accounting_host if accounting_host != null else get_parent()
	if not animated:
		owner_host.static_redraws += 1
		if metrics != null and metrics.enabled:
			metrics.static_redraw_frames = 1
			metrics.count_event("static_redraws." + metric_label)
	_callback.callv(_args)
	owner_host.retained_usec += Time.get_ticks_usec() - started
	if frame_cost != null:
		frame_cost.finish_dispatch(started, redraw_before)


func invalidate() -> void:
	_has_key = false


func clear() -> void:
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	visible = false
	touched = false
	_callback = Callable()
	_args.clear()
	_key.clear()
	_has_key = false
	if started > 0:
		metrics.clear_calls += 1
		metrics.clear_usec += Time.get_ticks_usec() - started


func suspend() -> void:
	var started := Time.get_ticks_usec() if metrics != null and metrics.enabled else 0
	if visible:
		visible = false
		if started > 0:
			metrics.visibility_calls += 1
	touched = false
	if started > 0:
		metrics.suspend_calls += 1
		metrics.suspend_usec += Time.get_ticks_usec() - started
