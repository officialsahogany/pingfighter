extends RefCounted

# One CPU partition per rendered HUD frame, including detached CanvasItems.
# Values are microseconds. The paired .sum_usec counters preserve exact sums
# through the existing D2 counter grammar (timing avg rounding is insufficient).
const META_KEY := &"top_bar_frame_cost"
const PREFIX := "stage1.pillar.top_mini."
const TOTAL := "stage1.pillar.top_mini_scoreboard"
const PARTS := ["prepare", "presentation", "hint", "tooltip", "redraw.chrome", "redraw.currency", "redraw.row", "redraw.digits"]
var values := PackedInt64Array([0, 0, 0, 0, 0, 0, 0, 0])
var active := false
var producing := false
var redrawing := false
var total_usec := 0
var detached_usec := 0
var _producer_before := 0
var _logger: WeakRef
var _bound := false
var _headless := DisplayServer.get_name() == "headless"
var _shell_usec := 0
var _shell_pending := false
var _log_pending := false
var _frame := -1
var _canvas_id := 0


func begin_frame(canvas: CanvasItem, logger: Object) -> int:
	# Opaque surfaces have an early geometry publication and one late draw.
	# Both contribute to one rendered-frame sample, with no hidden preparation.
	if active and _bound and _frame == Engine.get_process_frames() and _canvas_id == canvas.get_instance_id():
		producing = true
		_producer_before = _sum()
		return Time.get_ticks_usec()
	flush()
	active = logger != null and logger.has_method("begin_sample") and int(logger.begin_sample()) > 0
	if not active:
		return 0
	_logger = weakref(logger)
	values.fill(0)
	total_usec = 0
	detached_usec = 0
	_producer_before = 0
	producing = true
	_frame = Engine.get_process_frames()
	_canvas_id = canvas.get_instance_id()
	if canvas.is_inside_tree() and not _bound:
		_bound = true
		canvas.set_meta(META_KEY, weakref(self))
		canvas.tree_exiting.connect(_detach, CONNECT_ONE_SHOT)
		if not _headless:
			RenderingServer.frame_post_draw.connect(flush)
	if _bound and _headless:
		# Dummy rendering has no frame_post_draw signal. Finish the synchronous
		# producers at the idle boundary; Vulkan still waits for detached draws.
		call_deferred("flush")
	return Time.get_ticks_usec()


func clock() -> int:
	return Time.get_ticks_usec() if active else 0


func finish_section(index: int, started: int) -> void:
	if started <= 0 or not active:
		return
	var elapsed := Time.get_ticks_usec() - started
	values[index] += elapsed
	if not producing and not redrawing:
		total_usec += elapsed


func finish_producer(started: int) -> void:
	if started <= 0:
		return
	var elapsed := Time.get_ticks_usec() - started
	# All control/dispatch/key work between named sections belongs to presentation.
	# Parent is the measured wall interval, not an independently rounded average.
	values[1] += elapsed - (_sum() - _producer_before)
	total_usec += elapsed
	producing = false
	if not _bound:
		flush()


func redraw_sum() -> int:
	return values[4] + values[5] + values[6] + values[7]


func finish_redraw(started: int, parts_before: int) -> void:
	redrawing = false
	if started <= 0 or not active:
		return
	var elapsed := Time.get_ticks_usec() - started
	values[4] += elapsed - (redraw_sum() - parts_before)
	if not producing:
		total_usec += elapsed
		detached_usec += elapsed


func finish_dispatch(started: int, redraw_before: int) -> void:
	if started <= 0 or not active:
		return
	var overhead := Time.get_ticks_usec() - started - (redraw_sum() - redraw_before)
	values[4] += overhead
	total_usec += overhead
	detached_usec += overhead


func defer_shell_sample(logger: Object, started: int) -> bool:
	if not active or not _bound or logger == null or started <= 0:
		return false
	_shell_usec = Time.get_ticks_usec() - started
	_shell_pending = true
	return true


func defer_log() -> bool:
	_log_pending = _shell_pending
	return _log_pending


func flush() -> void:
	if not active:
		return
	active = false
	var logger: Object = _logger.get_ref()
	if logger != null:
		for index in range(PARTS.size()):
			_publish(logger, PREFIX + PARTS[index], values[index])
		_publish(logger, PREFIX + "redraw", redraw_sum())
		_publish(logger, TOTAL, total_usec)
		if _shell_pending:
			logger.record_value_sample("draw.shell.total", _shell_usec + detached_usec)
		if _log_pending:
			logger.maybe_log()
	_shell_pending = false
	_log_pending = false


func _publish(logger: Object, label: String, usec: int) -> void:
	# Keep zero-redraw frames in the same denominator as preparation frames.
	logger.record_retained_value(label, usec)
	logger.record_counter_sample(label + ".sum_usec", usec)


func _sum() -> int:
	var result := 0
	for value in values:
		result += value
	return result


func _detach() -> void:
	flush()
	if _bound and not _headless:
		RenderingServer.frame_post_draw.disconnect(flush)
	_bound = false


static func find(canvas: CanvasItem) -> Object:
	if canvas == null or not canvas.has_meta(META_KEY):
		return null
	var reference: WeakRef = canvas.get_meta(META_KEY)
	return reference.get_ref()
