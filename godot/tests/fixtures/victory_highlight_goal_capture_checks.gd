extends RefCounted

const Capture := preload("res://scripts/core/victory_highlight_frame_capture_state.gd")
const Recorder := preload("res://scripts/core/victory_highlight_recorder.gd")
const Controller := preload("res://scripts/core/match_score_event_controller.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const SCORE_LABEL := "physics.score_event.victory_highlight_record"
const PROCESS_LABEL := "process.frame.victory_highlight_goal_capture"

class PerfProbe:
	extends RefCounted
	var labels: Dictionary = {}
	func begin_sample() -> int: return Time.get_ticks_usec()
	func finish_sample(label: String, _started: int) -> void:
		labels[label] = int(labels.get(label, 0)) + 1


func run(tree: SceneTree) -> Array[String]:
	var failures: Array[String] = []
	var viewport := SubViewport.new()
	viewport.size = Capture.CAPTURE_SIZE
	tree.root.add_child(viewport)
	var owner := Node2D.new()
	viewport.add_child(owner)
	var capture := Capture.new()
	capture.install_ready_capture_pipeline_for_tests(owner)
	var recorder := Recorder.new()
	var perf := PerfProbe.new()
	recorder.set_perf_logger(perf)
	# Seed the logical recorder before attaching GPU capture, so there is no
	# ordinary pending frame masking the accepted-score arming edge.
	var now := float(Time.get_ticks_usec()) / 1000000.0
	for tick in range(60):
		recorder.capture_visual({"current_stage": 1, "boss_pos": Vector2.ZERO},
			{"ball_active": true, "ball_pos": Vector2(tick, tick), "ball_vel": Vector2(100, -100)},
			now - 0.5 + float(tick) / 120.0)
	recorder.set_frame_capture_state(capture)
	if capture._perf_logger != perf:
		failures.append("capture must receive the recorder's shared registry logger")
	var retained_bytes := PackedByteArray([1, 2, 3, 4])
	var retained_frames: Array[PackedByteArray] = [retained_bytes]
	capture.install_frame_clip_for_tests(999, retained_frames)
	var attached_before_retirement: Array[Dictionary] = [{"id": 999}]
	capture.attach_frame_payloads(attached_before_retirement)
	await tree.physics_frame
	var score_frame := Engine.get_process_frames()
	Controller.new().handle_score_event("player", {
		"score_state": Score.new(), "victory_highlight_recorder": recorder, "perf_logger": perf,
	}, {})
	var goal_sec: float = capture._queued_goal.get("goal_sec", -1.0)
	if not capture._pending_capture.is_empty() or not capture._goal_dispatch_pending:
		failures.append("score must queue metadata without arming a viewport")
	if not capture._frame_clips_by_id.has(999):
		failures.append("score must not retire large pixel buffers")
	for suffix: String in ["", ".select_clip_ids", ".request_goal_capture", ".request_goal_capture.retain_ids", ".request_goal_capture.queue_goal"]:
		if perf.labels.get(SCORE_LABEL + suffix, 0) != 1:
			failures.append("missing score sublabel: " + suffix)
	for label: String in perf.labels:
		if label.contains("prune_frame_clips") or label.contains("arm_capture"):
			failures.append("heavy work must not be measured inside score: " + label)
	# Even a readback callback/extra physics tick before process_frame cannot
	# bypass the new dispatch boundary.
	capture._arm_queued_goal_if_possible()
	if not capture._pending_capture.is_empty():
		failures.append("queued readback retry must respect the initial process boundary")
	await tree.process_frame
	if capture._pending_capture.is_empty() or capture._goal_dispatch_pending:
		failures.append("next process signal must arm the goal")
	if Engine.get_process_frames() != score_frame:
		failures.append("goal capture must retain the same render iteration as physics acceptance")
	if capture._pending_capture.get("logical_time_sec", -2.0) != goal_sec:
		failures.append("deferred capture must preserve the score timestamp")
	if capture._frame_clips_by_id.has(999):
		failures.append("process dispatch must retire the obsolete clip")
	if capture._retired_frame_batches.is_empty():
		failures.append("pruning must retain pixel references for budgeted retirement")
	capture._advance_frame_retirement(0)
	if capture._retired_frame_batches.is_empty():
		failures.append("zero retirement budget must preserve the release cursor")
	for suffix: String in ["", ".prune_frame_clips", ".arm_capture", ".arm_capture.sync_blit_crop",
		".arm_capture.sync_blit_crop.viewport_texture", ".arm_capture.sync_blit_crop.viewport_geometry",
		".arm_capture.sync_blit_crop.apply_texture", ".arm_capture.sync_blit_crop.apply_crop",
		".arm_capture.pending_capture", ".arm_capture.viewport_update"]:
		if perf.labels.get(PROCESS_LABEL + suffix, 0) != 1:
			failures.append("missing process sublabel: " + suffix)
	var frame := PackedByteArray()
	frame.resize(Capture.CAPTURE_BYTE_COUNT)
	if not capture.force_pending_capture_success_for_tests(frame):
		failures.append("deferred goal must retain the normal async completion path")
	var clips := recorder.get_promoted_clips_for_tests()
	if not capture.attach_frame_payloads(clips) or clips.is_empty() or not clips[0].has("frame_frames"):
		failures.append("goal frame payload must remain attachable")
	var sample_count := int(perf.labels.get(PROCESS_LABEL, 0))
	await tree.process_frame
	if perf.labels.get(PROCESS_LABEL, 0) != sample_count:
		failures.append("completed goal must disconnect its process callback")
	await tree.process_frame
	if not capture._retired_frame_batches.is_empty() or capture._retirement_tree != null:
		failures.append("retirement must drain and disconnect on later process frames")
	if attached_before_retirement[0]["frame_frames"] != [retained_bytes]:
		failures.append("retirement must not mutate a previously attached frame array")
	# Queue and cancel before process. Reset/release must not resurrect a stale
	# viewport, descriptor, or callback into the next match.
	for release in [false, true]:
		capture.request_goal_capture({"id": 2, "capture_time_sec": goal_sec, "is_final": true}, [2])
		capture._retired_frame_batches.append([retained_bytes])
		capture._schedule_frame_retirement()
		if release:
			capture.release_match_clips()
		else:
			capture.reset()
		await tree.process_frame
		if capture._goal_dispatch_pending or capture._goal_dispatch_tree != null or not capture._pending_capture.is_empty():
			failures.append("reset/release must cancel deferred arming")
		if perf.labels.get(PROCESS_LABEL, 0) != sample_count:
			failures.append("cancelled goal must not execute a process sample")
		if not capture._retired_frame_batches.is_empty() or capture._retirement_tree != null:
			failures.append("reset/release must cancel frame retirement")
		if not release:
			capture.install_ready_capture_pipeline_for_tests(owner)
	recorder.reset()
	viewport.queue_free()
	return failures
