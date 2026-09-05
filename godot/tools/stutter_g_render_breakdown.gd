extends RefCounted

# Explicit E2-2 diagnostic lane. Reads completed timestamp results on the
# render thread; never submits, synchronizes, reads pixels, or changes pacing.
const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const CAPACITY := 65536
const STRIDE := 11
var _viewport := RID()
var _rd: RenderingDevice = null
var _rows := PackedFloat64Array()
var _count := 0
var _overflow := false
var _start := 0
var _memory_before := 0
var _commits_before := 0
var _bytes_before := 0
var _last_rd_frame := -1
var _lock := Mutex.new()
var _rd_rows: Array[Dictionary] = []


func arm(viewport: RID) -> void:
	_viewport = viewport
	_rows.resize(CAPACITY * STRIDE)
	_rd = RenderingServer.get_rendering_device()
	RenderingServer.viewport_set_measure_render_time(_viewport, true)


func before_frame() -> void:
	_start = Time.get_ticks_usec()
	_memory_before = int(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	_commits_before = Diagnostic.texture_commit_count
	_bytes_before = Diagnostic.texture_commit_rgba8_base_bytes


func after_frame() -> void:
	var ended := Time.get_ticks_usec()
	if _count >= CAPACITY:
		_overflow = true
		return
	var offset := _count * STRIDE
	_rows[offset] = _start
	_rows[offset + 1] = ended
	_rows[offset + 2] = _memory_before
	_rows[offset + 3] = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	_rows[offset + 4] = _commits_before
	_rows[offset + 5] = Diagnostic.texture_commit_count
	_rows[offset + 6] = _bytes_before
	_rows[offset + 7] = Diagnostic.texture_commit_rgba8_base_bytes
	# These are delayed completed viewport samples, not synchronous GPU waits.
	_rows[offset + 8] = RenderingServer.viewport_get_measured_render_time_cpu(_viewport)
	_rows[offset + 9] = RenderingServer.viewport_get_measured_render_time_gpu(_viewport)
	_rows[offset + 10] = Engine.get_frames_drawn()
	_count += 1
	RenderingServer.call_on_render_thread(_capture_completed_device_timestamps)


func _capture_completed_device_timestamps() -> void:
	if _rd == null:
		return
	var timestamp_count := _rd.get_captured_timestamps_count()
	var frame := _rd.get_captured_timestamps_frame()
	if timestamp_count < 2 or frame == _last_rd_frame:
		return
	_last_rd_frame = frame
	var first_cpu := _rd.get_captured_timestamp_cpu_time(0)
	var first_gpu := _rd.get_captured_timestamp_gpu_time(0)
	var last_cpu := _rd.get_captured_timestamp_cpu_time(timestamp_count - 1)
	var last_gpu := _rd.get_captured_timestamp_gpu_time(timestamp_count - 1)
	# Godot 4.6.2 Vulkan returns GPU nanoseconds (engine source), CPU usec.
	# Store raw endpoint units too, so conversion can be independently audited.
	var sample := {
		"observed_usec": Time.get_ticks_usec(), "rd_frame": frame,
		"timestamp_count": timestamp_count,
		"first_label": _rd.get_captured_timestamp_name(0),
		"last_label": _rd.get_captured_timestamp_name(timestamp_count - 1),
		"first_cpu_usec": first_cpu, "last_cpu_usec": last_cpu,
		"first_gpu_nsec": first_gpu, "last_gpu_nsec": last_gpu,
		"cpu_marker_span_ms": float(last_cpu - first_cpu) / 1000.0,
		"gpu_marker_span_ms": float(last_gpu - first_gpu) / 1000000.0,
	}
	_lock.lock()
	if _rd_rows.size() < CAPACITY:
		_rd_rows.append(sample)
	else:
		_overflow = true
	_lock.unlock()


func dump(output: String) -> Dictionary:
	RenderingServer.viewport_set_measure_render_time(_viewport, false)
	var lines := PackedStringArray([
		"pre_usec\tpost_usec\ttexture_mem_before\ttexture_mem_after\tcache_commits_before\tcache_commits_after\trgba8_base_bytes_before\trgba8_base_bytes_after\tviewport_cpu_ms_delayed\tviewport_gpu_ms_delayed\tdrawn_frame"
	])
	for index in range(_count):
		var fields := PackedStringArray()
		for column in range(STRIDE):
			fields.append(str(_rows[index * STRIDE + column]))
		lines.append("\t".join(fields))
	var file := FileAccess.open(output.path_join("render_breakdown.tsv"), FileAccess.WRITE)
	if file == null:
		return {"error": FileAccess.get_open_error()}
	file.store_string("\n".join(lines) + "\n")
	file.close()
	_lock.lock()
	var timestamps := _rd_rows.duplicate()
	_lock.unlock()
	file = FileAccess.open(output.path_join("rd_timestamps.json"), FileAccess.WRITE)
	if file == null:
		return {"error": FileAccess.get_open_error()}
	file.store_string(JSON.stringify(timestamps, "\t"))
	file.close()
	return {
		"frames": _count, "rd_frames": timestamps.size(), "overflow": _overflow,
		"present_acquire_wait_ms": null,
		"present_acquire_status": "unavailable: no public per-swapchain timing API",
		"gpu_upload_count": null, "gpu_upload_bytes": null,
		"gpu_upload_status": "unavailable: CPU cache commits and RGBA8 base estimates are proxies",
		"texture_bytes_unit": "width * height * 4; excludes compression and mipmaps; not transfer bytes",
		"gpu_timestamp_unit": "nanoseconds; verified against Godot 4.6.2 Vulkan source",
		"alignment": "RD frame IDs identify delayed samples; viewport timing is delayed",
	}
