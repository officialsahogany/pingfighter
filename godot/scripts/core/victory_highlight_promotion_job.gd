extends RefCounted

# A goal owns cursors into the recorder's preallocated rings. Before reusing a
# slot the recorder lets every pending cursor consume that slot. Neither ring
# nor its dictionaries need to be duplicated at the score boundary.
var visual_slots: Array[Dictionary]
var event_slots: Array[Dictionary]
var visual_index: int
var event_index: int
var visual_remaining: int
var event_remaining: int
var clip: Dictionary
var clip_start: float
var goal_sec: float
var hold_sec: float
var hold_written := false
var copied_slots := 0
var queued_process_frame: int = Engine.get_process_frames()


func _init(
	visual_ring: Array[Dictionary], event_ring: Array[Dictionary],
	visual_head: int, visual_count: int, event_head: int, event_count: int,
	promoted_clip: Dictionary, start_sec: float, goal_hold_sec: float
) -> void:
	visual_slots = visual_ring
	event_slots = event_ring
	visual_index = visual_head
	event_index = event_head
	visual_remaining = visual_count
	event_remaining = event_count
	clip = promoted_clip
	clip_start = start_sec
	goal_sec = float(clip["capture_time_sec"])
	hold_sec = goal_hold_sec


func is_complete() -> bool:
	return visual_remaining == 0 and event_remaining == 0 and hold_written


func step(deadline_usec: int) -> void:
	while not is_complete() and Time.get_ticks_usec() < deadline_usec:
		if visual_remaining > 0:
			_copy_visual()
		elif not hold_written:
			var samples: Array[Dictionary] = clip["samples"]
			var hold: Dictionary = samples[-1].duplicate()
			hold["capture_time_sec"] = goal_sec + hold_sec
			hold["t_sec"] = float(clip["goal_t_sec"]) + hold_sec
			samples.append(hold)
			hold_written = true
			copied_slots += 1
		else:
			_copy_event()


func preserve_visual(index: int) -> void:
	if visual_remaining > 0 and visual_index == index:
		_copy_visual()


func preserve_event(index: int) -> void:
	if event_remaining > 0 and event_index == index:
		_copy_event()


func _copy_visual() -> void:
	var slot: Dictionary = visual_slots[visual_index]
	var sample_sec: float = float(slot.get("capture_time_sec", -INF))
	if sample_sec >= clip_start and sample_sec <= goal_sec + 0.0001:
		var copy: Dictionary = slot.duplicate()
		copy["t_sec"] = maxf(0.0, sample_sec - clip_start)
		clip["samples"].append(copy)
		copied_slots += 1
	visual_index = (visual_index + 1) % visual_slots.size()
	visual_remaining -= 1


func _copy_event() -> void:
	var slot: Dictionary = event_slots[event_index]
	var event_sec: float = float(slot.get("capture_time_sec", -INF))
	if event_sec >= clip_start and event_sec <= goal_sec + 0.0001:
		var copy: Dictionary = slot.duplicate()
		copy["t_sec"] = maxf(0.0, event_sec - clip_start)
		clip["events"].append(copy)
		copied_slots += 1
	event_index = (event_index + 1) % event_slots.size()
	event_remaining -= 1
