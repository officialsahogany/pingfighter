extends Node2D

const Layer := preload("res://scripts/hud/pillar_hud_retained_layer.gd")
const Policy := preload("res://scripts/hud/pillar_hud_retained_policy.gd")
const Metrics := preload("res://scripts/hud/pillar_hud_retained_metrics.gd")
const TopBarCost := preload("res://scripts/hud/top_bar_frame_cost.gd")
const HOST_NAME := "PillarHudRetainedHost"
const META_KEY := &"d1_pillar_retained_host"
const REVERSE_ENV := "PILLAR_HUD_RETAINED_REVERSE"
const ENABLE_ENV := "PILLAR_HUD_RETAINED_ENABLE"
# Read once at stage preparation; normal draws never query the environment.
static var _enabled: Variant = null
# Fixed ordered slots are prepared at stage entry, never allocated in draw.
const LAYER_COUNT := 256

var layers: Array[Node2D] = []
var submitted_layers: Array[Node2D] = []
var previous_layers: Array[Node2D] = []
var force_immediate := false
var frame_immediate := false
var uses_scene_policy := false
var _policy: Object = Policy.new()
var retained_usec := 0
var submit_usec := 0
var _submit_open := false
var static_redraws := 0
var inline_frames := 0
var _frame_had_hud := false
var _log_pending := false
var active_slot := 0
var boss_slot := 0
var _boss_next_slot := 170
var _boss_slots: Dictionary = {}
var _boss_slot_counts: Dictionary = {}
var _shell_usec := 0
var _shell_pending := false
var _perf_logger_ref: WeakRef
var fx_refs: Array[WeakRef] = []
var _hud_submitted := false
var _had_hud := false
var hide_count := 0
var metrics := Metrics.new()


static func prepare(canvas: CanvasItem) -> Node2D:
	if not is_enabled():
		return null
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
		layer.tracking_host = host
		layer.metrics = host.metrics
		layer.metric_label = Metrics.layer_label(index)
		# Revision-driven readouts are thin dynamic content, even between changes.
		layer.dynamic_content = index in [7, 64, 74]
		host.layers.append(layer)
		host.add_child(layer)
		layer.set_retained_order(index * 2)
	# The fixed jade ornament follows the rotating gauge frame and precedes flash.
	host.layers[9].set_retained_order(11)
	canvas.add_child(host)
	canvas.set_meta(META_KEY, weakref(host))
	# CanvasItem emits draw after the owner's _draw callback. A skipped HUD
	# submission therefore hides retained commands in that same render, including
	# loading, modal, stage switch and terminal frames. No per-frame scan/query.
	canvas.draw.connect(host.finish_owner_draw)
	RenderingServer.frame_post_draw.connect(host.flush_shell_sample)
	return host


static func is_enabled() -> bool:
	if _enabled == null:
		_enabled = OS.get_environment(ENABLE_ENV) == "1"
	return bool(_enabled)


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
		host.metrics.reset()
		host.submit_usec = 0
		host._submit_open = false
		host.static_redraws = 0
		host.inline_frames = 0
		host.uses_scene_policy = true
		host.set_frame_immediate(host._policy.needs_inline(getter))


static func preserve_tooltip_order(_canvas: CanvasItem, _game_offset: Vector2, _game_size: Vector2) -> void:
	# Pointer location alone is not an overlay. Actual modal owners choose the
	# inline route; boss tooltips use the final ordered layer (255).
	pass


static func reuse(canvas: CanvasItem, slot: int, key: Array, fields: Array = []) -> bool:
	var host := find_host(canvas)
	return host != null and not host.force_immediate and not host.frame_immediate and host.layers[slot].reuse(key, fields)


static func begin_boss(canvas: CanvasItem) -> void:
	var host := find_host(canvas)
	if host != null:
		host.boss_slot = 170


static func take_boss_slots(canvas: CanvasItem, count: int = 1, identity: String = "") -> int:
	var host := find_host(canvas)
	if host == null:
		return 170
	var order: int = host.boss_slot
	host.boss_slot += count
	assert(host.boss_slot <= 254, "Boss HUD exceeded its prewarmed ordered layer pool")
	var key := identity if not identity.is_empty() else "ordinal_%d" % order
	if not host._boss_slots.has(key):
		var allocated: int = host._boss_next_slot
		if allocated + count > 254:
			# A Tower run can visit more identities than the simultaneous rail.
			# Recycle only fully hidden cards; live/current submissions keep slots.
			allocated = -1
			for old_key: String in host._boss_slots:
				if int(host._boss_slot_counts[old_key]) != count:
					continue
				var old_slot: int = host._boss_slots[old_key]
				var cold := true
				for offset in range(count):
					cold = cold and not host.layers[old_slot + offset].visible and not host.layers[old_slot + offset].touched
				if cold:
					allocated = old_slot
					host._boss_slots.erase(old_key)
					host._boss_slot_counts.erase(old_key)
					for offset in range(count):
						host.layers[old_slot + offset].invalidate()
						host.layers[old_slot + offset].metric_label = Metrics.layer_label(old_slot + offset)
						host.layers[old_slot + offset].set_retained_transform(Transform2D.IDENTITY)
					break
			assert(allocated >= 0, "Boss HUD simultaneous identity pool exhausted")
		else:
			host._boss_next_slot += count
		host._boss_slots[key] = allocated
		host._boss_slot_counts[key] = count
	assert(int(host._boss_slot_counts[key]) == count, "Boss HUD identity changed layer arity")
	var slot: int = host._boss_slots[key]
	for index in range(count):
		host.layers[slot + index].set_retained_order((order + index) * 2)
	return slot


static func begin_submit(canvas: CanvasItem) -> int:
	var host := find_host(canvas)
	if host == null or host.force_immediate or host.frame_immediate or host._submit_open:
		return 0
	# A scene producer may call another instrumented producer (top-mini facade).
	# Count the inclusive outer interval once; its child still records its labels.
	host._submit_open = true
	return Time.get_ticks_usec()


static func end_submit(canvas: CanvasItem, started: int) -> void:
	if started > 0:
		var host := find_host(canvas)
		if host != null:
			host.submit_usec += Time.get_ticks_usec() - started
			host._submit_open = false


static func defer_log(canvas: CanvasItem) -> bool:
	var host := find_host(canvas)
	if host == null:
		var top_bar: Object = TopBarCost.find(canvas)
		return top_bar != null and top_bar.defer_log()
	if host == null or not host._shell_pending:
		return false
	host._log_pending = true
	return true


static func mark_hud_draw(canvas: CanvasItem, logger: Object = null) -> void:
	var host := find_host(canvas)
	if host != null:
		host._hud_submitted = true
		if logger != null:
			host.metrics.enabled = logger.has_method("begin_sample") and int(logger.begin_sample()) > 0
	elif is_enabled() and logger != null and logger.has_method("record_retained_frame"):
		logger.record_retained_frame(0, 0, 1, 0)


static func defer_shell_sample(canvas: CanvasItem, logger: Object, started: int) -> bool:
	var host := find_host(canvas)
	if host == null:
		var top_bar: Object = TopBarCost.find(canvas)
		return top_bar != null and top_bar.defer_shell_sample(logger, started)
	if host == null or logger == null or started <= 0:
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
	# Walk only last/current visible layers. The reserved pool is not a per-frame
	# workload (especially on inline frames, where no child commands are touched).
	for layer in previous_layers:
		if not layer.touched and layer.visible:
			layer.suspend()
	for layer in submitted_layers:
		layer.touched = false
	previous_layers = submitted_layers
	submitted_layers = []
	if _had_hud and not _hud_submitted:
		hide_count += 1
		for reference in fx_refs:
			var fx: Object = reference.get_ref()
			if fx != null:
				fx.begin_frame()
				fx.end_frame()
	_frame_had_hud = _hud_submitted
	inline_frames = int(_hud_submitted and (force_immediate or frame_immediate))
	_had_hud = _hud_submitted
	_hud_submitted = false
	# This signal is also outside shell._draw. Include visibility/revision-host
	# bookkeeping, then let the following child draws add their callback time.
	retained_usec = Time.get_ticks_usec() - started


func flush_shell_sample() -> void:
	# Publish the top-mini partition before this frame's maybe_log boundary.
	var top_bar: Object = TopBarCost.find(get_parent() as CanvasItem)
	if top_bar != null:
		top_bar.flush()
	if not _shell_pending:
		return
	_shell_pending = false
	var logger: Object = _perf_logger_ref.get_ref()
	if logger != null:
		# Moving a callback out of shell._draw must not manufacture a speedup.
		# Keep one shell sample per frame, including all D1 child submission CPU.
		logger.record_value_sample("draw.shell.total", _shell_usec + retained_usec)
		if _frame_had_hud and logger.has_method("record_retained_frame"):
			logger.record_retained_frame(retained_usec, submit_usec, inline_frames, static_redraws)
			if logger.has_method("record_retained_value"):
				metrics.publish(logger, submit_usec)
		elif not logger.has_method("record_retained_frame"):
			logger.record_value_sample("draw.pillar.retained.total", retained_usec)
		if _log_pending:
			logger.maybe_log()
	_log_pending = false
	submit_usec = 0
	static_redraws = 0
	metrics.reset()


func set_immediate(value: bool) -> void:
	if value == force_immediate:
		return
	force_immediate = value
	if value:
		_suspend_layers()


func set_frame_immediate(value: bool) -> void:
	if value == frame_immediate:
		return
	frame_immediate = value
	if value:
		_suspend_layers()


func _suspend_layers() -> void:
	# Foreground ordering only needs a same-render hide. Keep immutable keys and
	# command arguments so returning from a tooltip/modal does not rebuild chrome.
	for layer in previous_layers:
		layer.suspend()
	for layer in submitted_layers:
		layer.suspend()


func get_counts() -> Dictionary:
	var result := {"static_requests": 0, "static_draws": 0, "static_builds": 0, "dynamic_requests": 0, "dynamic_draws": 0, "dynamic_builds": 0}
	for layer in layers:
		var prefix := "dynamic" if layer.animated else "static"
		result[prefix + "_requests"] += layer.redraw_request_count
		result[prefix + "_draws"] += layer.draw_invocation_count
		result[prefix + "_builds"] += layer.command_build_count
	return result
