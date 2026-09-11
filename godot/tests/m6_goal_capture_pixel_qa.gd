extends SceneTree

const Capture := preload("res://scripts/core/victory_highlight_frame_capture_state.gd")
const Recorder := preload("res://scripts/core/victory_highlight_recorder.gd")
const Controller := preload("res://scripts/core/match_score_event_controller.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const PerfLogger := preload("res://scripts/core/battle_perf_logger.gd")
const SCORE_LABEL := "physics.score_event.victory_highlight_record"

var _failures: Array[String] = []
var _reports: Array[Dictionary] = []
var _evidence_dir := ""
var _score_frame := -1
var _goal_color := -1

class FramePainter:
	extends Node2D
	var color_code := 0
	var drawn_code := -1
	var fire := false
	var on_goal: Callable
	func _physics_process(_delta: float) -> void:
		if fire:
			fire = false
			on_goal.call(drawn_code)
	func _process(_delta: float) -> void:
		color_code = (color_code + 1) % 4
		queue_redraw()
	func _draw() -> void:
		var gray := float(color_code + 1) / 5.0
		draw_rect(Rect2(0, 0, 900, 750), Color.BLACK)
		draw_rect(Rect2(70, 0, 760, 750), Color(gray, gray, gray))
		drawn_code = color_code


class TracedCapture:
	extends "res://scripts/core/victory_highlight_frame_capture_state.gd"
	var goal_arm_frame := -1
	func _arm_capture(sec: float, descriptor: Dictionary, prefix: String = "") -> int:
		if not descriptor.is_empty():
			goal_arm_frame = Engine.get_process_frames()
		return super._arm_capture(sec, descriptor, prefix)


class LateCapture:
	extends TracedCapture
	var delayed_once := false
	func _process_goal_capture() -> void:
		if not delayed_once:
			delayed_once = true
			return
		super._process_goal_capture()


func _initialize() -> void:
	if DisplayServer.get_name().to_lower() == "headless" or RenderingServer.get_rendering_device() == null:
		printerr("M6 goal pixel QA requires a window and Vulkan RenderingDevice")
		quit(2)
		return
	Engine.max_fps = 60
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--m6-evidence-dir="):
			_evidence_dir = arg.trim_prefix("--m6-evidence-dir=")
	if _evidence_dir.is_empty():
		_evidence_dir = ProjectSettings.globalize_path("user://m6_goal_capture_qa")
	DirAccess.make_dir_recursive_absolute(_evidence_dir)
	call_deferred("_run")


func _run() -> void:
	var source := SubViewport.new()
	source.size = Vector2i(1800, 1500)
	source.size_2d_override = Vector2i(900, 750)
	source.size_2d_override_stretch = true
	source.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(source)
	var painter := FramePainter.new()
	source.add_child(painter)
	for reverse_order in [false, true]:
		await _run_pair(painter, reverse_order)
		if not _failures.is_empty():
			break
	source.queue_free()
	await process_frame
	var report := {"pairs": _reports, "failures": _failures,
		"acceptance": "pixel/production-path diagnostic only; real play window gate remains separate"}
	var output := FileAccess.open(_evidence_dir.path_join("result.json"), FileAccess.WRITE)
	if output != null:
		output.store_string(JSON.stringify(report, "\t"))
	print("M6_GOAL_CAPTURE_PIXEL_RESULT: " + JSON.stringify(report))
	if _failures.is_empty():
		print("m6_goal_capture_pixel_qa: ok pairs=2 full_frame_byte_equality=2")
		quit(0)
	else:
		for failure in _failures:
			printerr("M6_GOAL_CAPTURE_PIXEL_FAIL: " + failure)
		quit(1)


func _run_pair(painter: FramePainter, reverse_order: bool) -> void:
	var before := TracedCapture.new()
	before._defer_goal_capture = false
	var after: TracedCapture = LateCapture.new() if OS.get_environment("M6_GOAL_CAPTURE_LATE_FRAME") == "1" else TracedCapture.new()
	after._defer_goal_capture = true
	var captures: Array = [before, after]
	for tick in range(120):
		var ready := true
		for capture in captures:
			ready = bool(capture.prewarm_step(painter)) and ready
		if ready:
			break
		await process_frame
	if not before.is_available() or not after.is_available():
		_failures.append("real RD prewarm did not complete")
		for capture in captures:
			capture.release_all()
		return
	var recorders: Array = []
	var loggers: Array = []
	for capture in captures:
		_seed_retired_pixels(capture)
	for capture in captures:
		var recorder := Recorder.new()
		var now := float(Time.get_ticks_usec()) / 1000000.0
		for tick in range(60):
			recorder.capture_visual({"current_stage": 1, "boss_pos": Vector2.ZERO},
				{"ball_active": true, "ball_pos": Vector2(tick, tick), "ball_vel": Vector2(100, -100)},
				now - 0.5 + float(tick) / 120.0)
		var logger := PerfLogger.new()
		logger.log_checked = true
		logger.log_enabled = true
		recorder.set_perf_logger(logger)
		recorder.set_frame_capture_state(capture)
		recorders.append(recorder)
		loggers.append(logger)
	painter.on_goal = _score_pair.bind(recorders, loggers, reverse_order)
	_score_frame = -1
	painter.fire = true
	for tick in range(180):
		await process_frame
		if before._frame_clips_by_id.has(1) and after._frame_clips_by_id.has(1) and after._retired_frame_batches.is_empty():
			break
	if not after._retired_frame_batches.is_empty():
		_failures.append("obsolete pixel buffers did not finish budgeted retirement")
	if not before._frame_clips_by_id.has(1) or not after._frame_clips_by_id.has(1):
		_failures.append("goal readbacks did not produce both frame clips")
	else:
		var before_bytes: PackedByteArray = before._frame_clips_by_id[1]["frames"][-1]
		var after_bytes: PackedByteArray = after._frame_clips_by_id[1]["frames"][-1]
		var before_image := Image.create_from_data(760, 750, false, Image.FORMAT_RGBA8, before_bytes)
		var after_image := Image.create_from_data(760, 750, false, Image.FORMAT_RGBA8, after_bytes)
		var before_gray := before_image.get_pixel(380, 375).r
		var after_gray := after_image.get_pixel(380, 375).r
		var expected_gray := float(_goal_color + 1) / 5.0
		if before_bytes != after_bytes:
			_failures.append("deferred arming changed the captured goal image")
		if before.goal_arm_frame != _score_frame or after.goal_arm_frame != _score_frame:
			_failures.append("arming shifted to a different render iteration")
		if absf(before_gray - expected_gray) > 0.02:
			_failures.append("baseline did not capture the last completed root image at physics acceptance")
		var slug := "ba" if reverse_order else "ab"
		before_image.save_png(_evidence_dir.path_join(slug + "_before.png"))
		after_image.save_png(_evidence_dir.path_join(slug + "_after.png"))
		_reports.append({"order": slug, "score_frame": _score_frame,
			"before_arm_frame": before.goal_arm_frame, "after_arm_frame": after.goal_arm_frame,
			"goal_color_code": _goal_color, "expected_gray": expected_gray,
			"before_gray": before_gray, "after_gray": after_gray,
			"full_bytes_equal": before_bytes == after_bytes,
			"before_labels": _capture_labels(loggers[0]), "after_labels": _capture_labels(loggers[1])})
	painter.on_goal = Callable()
	for recorder in recorders:
		recorder.release_match_clips()
	await process_frame


func _score_pair(color_code: int, recorders: Array, loggers: Array, reverse_order: bool) -> void:
	_score_frame = Engine.get_process_frames()
	_goal_color = color_code
	for index in ([1, 0] if reverse_order else [0, 1]):
		var score := Score.new()
		score.player_score = Score.WIN_GOAL - 1
		Controller.new().handle_score_event("player", {
			"score_state": score, "victory_highlight_recorder": recorders[index], "perf_logger": loggers[index],
		}, {})


func _seed_retired_pixels(capture: Object) -> void:
	# Real unique buffers, no retained fixture reference: pruning owns the final
	# release of one full obsolete 108-frame clip, as in a long-running match.
	var frames: Array[PackedByteArray] = []
	for index in range(Capture.MAX_CLIP_FRAME_COUNT):
		var bytes := PackedByteArray()
		bytes.resize(Capture.CAPTURE_BYTE_COUNT)
		bytes.fill(index)
		frames.append(bytes)
	capture.install_frame_clip_for_tests(999, frames)


func _capture_labels(logger: Object) -> Dictionary:
	var result := {}
	for label: String in logger.samples:
		if label.begins_with(SCORE_LABEL) or label.begins_with("process.frame.victory_highlight"):
			result[label] = logger.samples[label]
	return result
