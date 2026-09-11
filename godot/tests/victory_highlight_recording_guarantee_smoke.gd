extends SceneTree

const VictoryHighlightFrameCaptureState := preload("res://scripts/core/victory_highlight_frame_capture_state.gd")
const VictoryHighlightPlaybackState := preload("res://scripts/core/victory_highlight_playback_state.gd")

var _failures: Array[String] = []


class TestOwner:
	extends Node
	var victory_highlight_active := false


class FakeRegistry:
	extends RefCounted
	var values: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = values.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null


class FakeStateRenderer:
	extends RefCounted

	func draw(_canvas: CanvasItem, _playback: Object) -> void:
		pass


class FakeCaptureDiagnostics:
	extends RefCounted
	var failure_reason := "forced_startup_failure"
	var consecutive_failure_count := 1

	func get_debug_snapshot() -> Dictionary:
		return {
			"last_capture_failure_reason": failure_reason,
			"fallback_reason": failure_reason,
			"consecutive_capture_failure_count": consecutive_failure_count,
		}


class FrameRenderer:
	extends RefCounted
	var prepare_calls := 0
	var fail_after_first_prepare := false

	func configure_base_renderer(_renderer: Object) -> void:
		pass

	func configure_for_clips(_clips: Array[Dictionary]) -> bool:
		return true

	func prepare_playback_frame(_playback: Object) -> bool:
		prepare_calls += 1
		return not fail_after_first_prepare or prepare_calls == 1

	func draw(_canvas: CanvasItem, _playback: Object) -> void:
		pass


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_recorded_payload_selects_frame_renderer()
	_test_mid_playback_frame_failure_keeps_renderer()
	await _test_two_failures_then_successful_final_goal_promotes_and_resets()
	await _test_third_failure_on_final_goal_salvages_ring_frames()
	_test_state_fallback_emits_actionable_startup_log()
	if _failures.is_empty():
		print("victory_highlight_recording_guarantee_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		printerr("victory_highlight_recording_guarantee_smoke: %s" % failure)
	quit(1)


func _test_recorded_payload_selects_frame_renderer() -> void:
	var owner := TestOwner.new()
	root.add_child(owner)
	var registry := _make_registry(FrameRenderer.new())
	var playback := VictoryHighlightPlaybackState.new()
	var clips: Array[Dictionary] = [_frame_clip()]
	_expect(playback.start(owner, registry, clips, Callable()), "recorded payload must start the victory highlight")
	_expect(
		str(playback.get_host_debug_snapshot().get("renderer_key", "")) == "victory_highlight_frame_renderer",
		"recorded payload must select the frame renderer"
	)
	playback.reset()
	owner.free()


func _test_mid_playback_frame_failure_keeps_renderer() -> void:
	var owner := TestOwner.new()
	root.add_child(owner)
	var frame_renderer := FrameRenderer.new()
	frame_renderer.fail_after_first_prepare = true
	var registry := _make_registry(frame_renderer)
	var playback := VictoryHighlightPlaybackState.new()
	var clips: Array[Dictionary] = [_frame_clip()]
	_expect(playback.start(owner, registry, clips, Callable()), "frame-backed playback must start before the injected runtime prepare failure")
	_expect(frame_renderer.prepare_calls == 1, "frame renderer must prepare the opening recorded frame")
	playback.update(1.0 / 72.0)
	_expect(frame_renderer.prepare_calls == 2, "runtime fixture must inject one prepare failure after playback has started")
	_expect(
		str(playback.get_host_debug_snapshot().get("renderer_key", "")) == "victory_highlight_frame_renderer",
		"a runtime frame prepare failure must never replace the installed recorded-frame renderer"
	)
	playback.reset()
	owner.free()


func _test_two_failures_then_successful_final_goal_promotes_and_resets() -> void:
	var owner := TestOwner.new()
	root.add_child(owner)
	var capture := VictoryHighlightFrameCaptureState.new()
	var frame := _make_capture_frame()
	_seed_ready_capture(capture, owner, frame)
	capture.force_async_capture_error_for_tests()
	capture.force_async_capture_error_for_tests()
	_expect(
		int(capture.get_debug_snapshot().get("consecutive_capture_failure_count", -1)) == 2,
		"final-goal success fixture must begin after exactly two consecutive capture errors"
	)
	var descriptor := _goal_descriptor(21)
	_expect(capture.request_goal_capture(descriptor, [21]), "healthy final-goal request must arm after two errors")
	await process_frame
	_expect(
		capture.force_pending_capture_success_for_tests(frame),
		"the final-goal async success seam must consume the armed production request"
	)
	var selected: Array[Dictionary] = [{"id": 21}]
	_expect(
		capture.attach_frame_payloads(selected)
		and not (selected[0].get("frame_frames", []) as Array).is_empty(),
		"a successful final-goal capture after two errors must promote recorded ring frames"
	)
	_expect(
		int(capture.get_debug_snapshot().get("consecutive_capture_failure_count", -1)) == 0,
		"a successful final-goal capture must reset the consecutive failure counter"
	)
	capture.reset()
	owner.free()


func _test_third_failure_on_final_goal_salvages_ring_frames() -> void:
	var owner := TestOwner.new()
	root.add_child(owner)
	var capture := VictoryHighlightFrameCaptureState.new()
	var frame := _make_capture_frame()
	_seed_ready_capture(capture, owner, frame)
	capture.force_async_capture_error_for_tests()
	capture.force_async_capture_error_for_tests()
	var descriptor := _goal_descriptor(22)
	_expect(capture.request_goal_capture(descriptor, [22]), "third-error fixture must arm the deciding goal")
	await process_frame
	_expect(
		capture.force_pending_capture_error_for_tests("forced deciding-goal readback error"),
		"the third-error seam must consume the armed deciding-goal request"
	)
	var failed_snapshot: Dictionary = capture.get_debug_snapshot()
	var selected: Array[Dictionary] = [{"id": 22}]
	_expect(
		bool(failed_snapshot.get("failed", false))
		and int(failed_snapshot.get("consecutive_capture_failure_count", -1)) == 3,
		"the deciding-goal error must still close the frame lane at the established threshold"
	)
	_expect(
		int(failed_snapshot.get("frame_clip_count", 0)) == 1
		and capture.attach_frame_payloads(selected)
		and not (selected[0].get("frame_frames", []) as Array).is_empty(),
		"the third consecutive error must salvage the deciding goal from already-captured ring frames before teardown"
	)
	capture.reset()
	_expect(
		int(capture.get_debug_snapshot().get("consecutive_capture_failure_count", -1)) == 0,
		"match reset must clear the terminal failure counter before the next match"
	)
	_seed_ready_capture(capture, owner, frame)
	var next_descriptor := _goal_descriptor(23)
	_expect(
		capture.request_goal_capture(next_descriptor, [23]),
		"the next match must accept a goal capture after terminal-failure reset"
	)
	await process_frame
	_expect(
		capture.force_pending_capture_success_for_tests(frame),
		"the next match must complete a healthy goal capture after reset"
	)
	var next_selected: Array[Dictionary] = [{"id": 23}]
	_expect(
		capture.attach_frame_payloads(next_selected)
		and not (next_selected[0].get("frame_frames", []) as Array).is_empty(),
		"the prior match's terminal counter must not suppress the next match's recorded goal"
	)
	capture.reset()
	owner.free()


func _test_state_fallback_emits_actionable_startup_log() -> void:
	var owner := TestOwner.new()
	root.add_child(owner)
	var registry := _make_registry(FrameRenderer.new(), FakeCaptureDiagnostics.new())
	var playback := VictoryHighlightPlaybackState.new()
	var state_clip := _frame_clip()
	state_clip.erase("frame_frames")
	var clips: Array[Dictionary] = [state_clip]
	_expect(playback.start(owner, registry, clips, Callable()), "state-only fixture must preserve the startup fallback")
	var snapshot: Dictionary = playback.get_host_debug_snapshot()
	var fallback_log := str(snapshot.get("startup_fallback_log", ""))
	_expect(
		str(snapshot.get("renderer_key", "")) == "victory_highlight_renderer",
		"zero frame-payload clips must keep the established state-renderer fallback"
	)
	_expect(
		fallback_log.contains("reason=no_frame_payload")
		and fallback_log.contains("clip_count=1")
		and fallback_log.contains("frame_payload_clip_count=0")
		and fallback_log.contains("configure_for_clips=not_applicable")
		and fallback_log.contains("frame_renderer_present=true")
		and fallback_log.contains("last_capture_failure_reason=forced_startup_failure")
		and fallback_log.contains("consecutive_failure_count=1"),
		"state fallback must emit one actionable startup diagnostic with renderer and capture context"
	)
	playback.reset()
	owner.free()


func _make_registry(frame_renderer: Object, capture_diagnostics: Object = null) -> FakeRegistry:
	var registry := FakeRegistry.new()
	registry.values = {
		"victory_highlight_frame_renderer": frame_renderer,
		"victory_highlight_renderer": FakeStateRenderer.new(),
	}
	if capture_diagnostics != null:
		registry.values["victory_highlight_frame_capture_state"] = capture_diagnostics
	return registry


func _seed_ready_capture(
	capture: VictoryHighlightFrameCaptureState,
	owner: Node,
	frame: PackedByteArray
) -> void:
	capture.install_ready_capture_pipeline_for_tests(owner)
	for index in range(60):
		capture.store_frame_for_tests(frame, 0.20 + float(index) / VictoryHighlightFrameCaptureState.CAPTURE_FPS)


func _make_capture_frame() -> PackedByteArray:
	var frame := PackedByteArray()
	frame.resize(VictoryHighlightFrameCaptureState.CAPTURE_BYTE_COUNT)
	return frame


func _goal_descriptor(clip_id: int) -> Dictionary:
	return {
		"id": clip_id,
		"capture_time_sec": 1.0,
		"goal_t_sec": 0.75,
		"duration_sec": 1.25,
		"is_final": true,
	}


func _frame_clip() -> Dictionary:
	return {
		"id": 1,
		"duration_sec": 0.80,
		"goal_t_sec": 0.55,
		"samples": [{"t_sec": 0.0, "ball_pos": Vector2(320.0, 500.0)}],
		"events": [],
		"frame_frames": [PackedByteArray([1, 2, 3, 4])],
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
