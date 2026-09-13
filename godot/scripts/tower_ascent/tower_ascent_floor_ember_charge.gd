extends RefCounted

const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")

# Event-boundary setup owns the packed buffers. Sampling/getters retain this
# dictionary and never rebuild containers, query resources or advance game RNG.
var model: Dictionary = {"active": false, "count": 0, "elapsed_sec": 0.0,
	"origin": Vector2.ZERO, "targets": PackedVector2Array(),
	"arrival_times": PackedFloat32Array(), "arrived": PackedByteArray(),
	"skipped": false, "hud_available": false}
var floor_number := 0
var amount := 0
var from_value := 0
var to_value := 0
var granted := false
var _arrivals := 0
var _projection: Object = null
var _audio: Object = null
var _target_anchor := Vector2.INF
var _target_pitch := -1.0
var _fallback := Vector2(380, 20)


func prepare(floor_value: int, requested: int, before: int, maximum: int, origin: Vector2) -> void:
	clear()
	floor_number = floor_value
	amount = requested
	from_value = before
	to_value = mini(maximum, before + requested)
	model.origin = origin
	_set_count(maxi(0, to_value - from_value))


func _set_count(count: int) -> void:
	model.count = count
	var targets := PackedVector2Array()
	var times := PackedFloat32Array()
	var arrived := PackedByteArray()
	targets.resize(count)
	times.resize(count)
	arrived.resize(count)
	for index in range(count):
		times[index] = Tuning.EMBER_CHARGE_LEAD + Tuning.EMBER_CHARGE_FLIGHT + index * Tuning.EMBER_CHARGE_STAGGER
	model.targets = targets
	model.arrival_times = times
	model.arrived = arrived
	_target_anchor = Vector2.INF
	_target_pitch = -1.0


func begin(after: int, projection: Object, audio: Object, fallback: Vector2) -> void:
	to_value = after
	if int(model.count) != maxi(0, after - from_value):
		_set_count(maxi(0, after - from_value))
	granted = true
	_projection = projection
	_audio = audio
	_fallback = fallback
	model.active = int(model.count) > 0
	if _projection != null and model.active:
		_projection.begin_floor_display_hold(from_value, to_value)
	sync_targets()


func sample(elapsed: float) -> void:
	if not granted:
		return
	model.elapsed_sec = maxf(0.0, elapsed)
	if not bool(model.active):
		return
	sync_targets()
	var duration := Tuning.floor_ember_charge_duration(int(model.count))
	if elapsed >= duration:
		complete_arrivals(true)
		finish(false)
		return
	while _arrivals < int(model.count) and elapsed + 0.000001 >= float(model.arrival_times[_arrivals]):
		_arrive(true)


func _arrive(present: bool) -> void:
	model.arrived[_arrivals] = 1
	_arrivals += 1
	if _projection != null:
		_projection.advance_floor_display_hold(_arrivals, present)
	if present and _audio != null and _audio.has_method("play_starpoint_collect"):
		_audio.call("play_starpoint_collect")


func complete_arrivals(last_only: bool) -> void:
	while _arrivals < int(model.count):
		_arrive(not last_only or _arrivals == int(model.count) - 1)


func skip() -> void:
	model.skipped = true
	complete_arrivals(true)
	finish(false)


func finish(release_grant: bool = true) -> void:
	model.active = false
	if _projection != null:
		_projection.clear_display_hold()
	if release_grant:
		granted = false


func clear() -> void:
	finish()
	if _projection != null:
		_projection.clear_floor_presentation()
	floor_number = 0
	amount = 0
	_arrivals = 0
	model.count = 0
	model.origin = Vector2.ZERO
	model.targets = PackedVector2Array()
	model.arrival_times = PackedFloat32Array()
	model.arrived = PackedByteArray()
	model.elapsed_sec = 0.0
	model.skipped = false
	model.hud_available = false
	_projection = null
	_audio = null


func sync_targets() -> void:
	var available := Row.last_player_frame >= Engine.get_process_frames() - 1 and not Row.last_player_layout.is_empty()
	model.hud_available = available
	var anchor: Vector2 = Row.last_player_layout.anchor if available else _fallback
	var pitch: float = float(Row.last_player_layout.pitch) if available else 12.0
	if anchor == _target_anchor and is_equal_approx(pitch, _target_pitch):
		return
	_target_anchor = anchor
	_target_pitch = pitch
	for index in range(int(model.count)):
		# Continue from the existing lit row, then grow away from center.
		# Player slots therefore arrive screen right-to-left without gaps.
		var slot := from_value + index
		model.targets[index] = anchor + Vector2(-(slot + 0.5) * pitch, 0.0) if available \
			else anchor + Vector2(((int(model.count) - 1) * 0.5 - index) * pitch, 0.0)


func get_visual_model() -> Dictionary:
	if bool(model.active):
		sync_targets()
	return model
