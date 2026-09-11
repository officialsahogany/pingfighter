extends RefCounted


static func is_valid_profile(phases_value: Variant, frame_count: int) -> bool:
	if not phases_value is Array:
		return false
	var phases: Array = phases_value
	if phases.is_empty():
		return false
	var safe_count := maxi(1, frame_count)
	var expected_first := 0
	for value in phases:
		if not value is Dictionary:
			return false
		var phase: Dictionary = value
		var first_frame := int(phase.get("first", -1))
		var last_frame := int(phase.get("last", -1))
		var interval := float(phase.get("interval", 0.0))
		if first_frame != expected_first or last_frame < first_frame or interval <= 0.0:
			return false
		if last_frame >= safe_count:
			return false
		expected_first = last_frame + 1
	return expected_first == safe_count


static func get_total_duration(
	frame_count: int,
	default_interval: float,
	phases_value: Variant
) -> float:
	var safe_count := maxi(1, frame_count)
	var safe_interval := maxf(0.001, default_interval)
	if not is_valid_profile(phases_value, safe_count):
		return float(safe_count) * safe_interval
	var total := 0.0
	for value in phases_value as Array:
		var phase: Dictionary = value
		var first_frame := int(phase.get("first", 0))
		var last_frame := int(phase.get("last", first_frame))
		var interval := maxf(0.001, float(phase.get("interval", safe_interval)))
		total += float(last_frame - first_frame + 1) * interval
	return total


static func get_frame_start_time(
	frame_index: int,
	frame_count: int,
	default_interval: float,
	phases_value: Variant
) -> float:
	var safe_count := maxi(1, frame_count)
	var safe_index := clampi(frame_index, 0, safe_count - 1)
	var safe_interval := maxf(0.001, default_interval)
	if not is_valid_profile(phases_value, safe_count):
		return float(safe_index) * safe_interval
	var start_time := 0.0
	for value in phases_value as Array:
		var phase: Dictionary = value
		var first_frame := int(phase.get("first", 0))
		var last_frame := int(phase.get("last", first_frame))
		var interval := maxf(0.001, float(phase.get("interval", safe_interval)))
		if safe_index <= last_frame:
			return start_time + float(safe_index - first_frame) * interval
		start_time += float(last_frame - first_frame + 1) * interval
	return start_time


static func get_frame_index(
	elapsed: float,
	frame_count: int,
	default_interval: float,
	phases_value: Variant
) -> int:
	var safe_count := maxi(1, frame_count)
	var safe_interval := maxf(0.001, default_interval)
	var safe_elapsed := maxf(0.0, elapsed)
	if not is_valid_profile(phases_value, safe_count):
		return int(floor(safe_elapsed / safe_interval)) % safe_count
	var total := get_total_duration(safe_count, safe_interval, phases_value)
	var local_elapsed := fposmod(safe_elapsed, total)
	var phase_start := 0.0
	for value in phases_value as Array:
		var phase: Dictionary = value
		var first_frame := int(phase.get("first", 0))
		var last_frame := int(phase.get("last", first_frame))
		var interval := maxf(0.001, float(phase.get("interval", safe_interval)))
		var phase_duration := float(last_frame - first_frame + 1) * interval
		if local_elapsed < phase_start + phase_duration:
			var phase_frame := int(floor((local_elapsed - phase_start) / interval))
			return clampi(first_frame + phase_frame, first_frame, last_frame)
		phase_start += phase_duration
	return safe_count - 1
