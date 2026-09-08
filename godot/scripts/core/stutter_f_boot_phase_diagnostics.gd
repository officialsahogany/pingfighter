extends RefCounted

# Armed only by the isolated F probe. All events are main-thread boot calls;
# aggregation and slow-call buffering are read after the playable boundary.
const MAX_SLOW_CALLS := 2048
const SLOW_CALL_USEC := 4000
static var enabled := false
static var samples: Dictionary = {}
static var slow_calls: Array[Dictionary] = []
static var overflow := false


static func arm() -> void:
	samples.clear()
	slow_calls.clear()
	overflow = false
	enabled = true


static func begin() -> int:
	return Time.get_ticks_usec() if enabled else 0


static func finish(label: String, started_usec: int) -> void:
	if not enabled or started_usec <= 0:
		return
	var ended_usec := Time.get_ticks_usec()
	var elapsed_usec := ended_usec - started_usec
	var sample: Dictionary = samples.get(label, {"count": 0, "total_usec": 0, "max_usec": 0})
	sample["count"] = int(sample["count"]) + 1
	sample["total_usec"] = int(sample["total_usec"]) + elapsed_usec
	sample["max_usec"] = maxi(int(sample["max_usec"]), elapsed_usec)
	samples[label] = sample
	if elapsed_usec < SLOW_CALL_USEC:
		return
	if slow_calls.size() >= MAX_SLOW_CALLS:
		overflow = true
		return
	slow_calls.append({"label": label, "start_usec": started_usec,
		"end_usec": ended_usec, "elapsed_usec": elapsed_usec,
		"process_frame": Engine.get_process_frames()})


static func snapshot() -> Dictionary:
	return {"enabled": enabled, "samples": samples.duplicate(true),
		"slow_calls": slow_calls.duplicate(true), "overflow": overflow,
		"slow_call_threshold_usec": SLOW_CALL_USEC}
