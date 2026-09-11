extends Node2D

var revision := 0
var redraw_request_count := 0
var draw_invocation_count := 0
var animated := false
var touched := false
var _has_key := false
var _key: Array = []
var _callback: Callable
var _args: Array = []


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


func submit(callback: Callable, args: Array, key: Array, continuous: bool) -> void:
	touched = true
	animated = continuous
	visible = true
	# The producer reuses dictionaries. Own a value snapshot on invalidation;
	# never retain a borrowed mutable revision key or draw argument container.
	if continuous or not _has_key or key != _key or callback != _callback:
		_callback = callback
		_has_key = true
		_key = key.duplicate(true)
		_args = args.duplicate(true)
		revision += 1
		redraw_request_count += 1
		queue_redraw()


func finish_owner_draw() -> void:
	visible = touched
	touched = false


func _draw() -> void:
	if not visible or not _callback.is_valid():
		return
	var started := Time.get_ticks_usec()
	draw_invocation_count += 1
	var arguments: Array = [self]
	arguments.append_array(_args)
	_callback.callv(arguments)
	get_parent().retained_usec += Time.get_ticks_usec() - started


func invalidate() -> void:
	_has_key = false


func clear() -> void:
	visible = false
	touched = false
	_callback = Callable()
	_args.clear()
	_key.clear()
	_has_key = false
