extends SceneTree

const Recorder := preload("res://scripts/core/victory_highlight_recorder.gd")
const Eager := preload("res://tests/fixtures/victory_highlight_eager_recorder.gd")
const Prewarm := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
var failures: Array[String] = []
var comparisons := 0


class PerfProbe:
	extends RefCounted
	var recorder_ref: WeakRef
	var begins := 0
	var labels: Array[String] = []
	var starts: Array[int] = []
	var before_counts: Array[int] = []
	var after_counts: Array[int] = []
	func begin_sample() -> int:
		begins += 1
		before_counts.append(_copied_count())
		return begins
	func finish_sample(label: String, started: int) -> void:
		labels.append(label)
		starts.append(started)
		after_counts.append(_copied_count())
	func _copied_count() -> int:
		var total := 0
		for clip: Dictionary in recorder_ref.get_ref()._promoted_clips:
			total += clip["samples"].size() + clip["events"].size()
		return total


class RegistryProbe:
	extends RefCounted
	var values: Dictionary = {}
	var requested: Array[String] = []
	func get_instance(key: String) -> Object:
		requested.append(key)
		return values.get(key)


class CorruptSampleRecorder:
	extends "res://scripts/core/victory_highlight_recorder.gd"
	func _preserve_visual_slot(index: int) -> void:
		# Corrupt one already-copied sample while the ring advances. Keep the
		# worker live so the counterproof fails equality, rather than timing out.
		super._preserve_visual_slot(index)
		if index == 180 and not _promoted_clips.is_empty() and not _promoted_clips[0]["samples"].is_empty():
			_promoted_clips[0]["samples"][0]["ball_pos"] = Vector2(-999, -999)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var candidate: RefCounted = CorruptSampleRecorder.new() if OS.get_environment("M6_CORRUPT_PROTECTION") == "1" else Recorder.new()
	var eager := Eager.new()
	var texture := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	var actor := {"current_stage": 1, "player_pos": Vector2(300, 690), "boss_pos": Vector2(330, 20)}
	# The first ring wraps, and >512 events arrive inside its two-second history.
	for tick in range(361):
		_capture(candidate, eager, actor, texture, tick)
	var result := {"player_score": 1, "boss_score": 2, "match_finished": false, "deuce_mode": true}
	_goal(candidate, eager, result, 3.0)
	_expect(candidate._promoted_clips[0]["samples"].is_empty(), "score must queue indices without copying samples")
	_expect(candidate._promoted_clips[0]["events"].is_empty(), "score must queue indices without copying events")
	candidate.advance_promotions(0)
	_expect(candidate._promoted_clips[0]["samples"].is_empty(), "zero budget must perform no work")
	candidate.advance_promotions(1)
	_expect(not candidate._pending_promotions.is_empty(), "tiny budget must leave a resumable cursor")
	# Do not yield a frame: force overwrite/expiry while two goals still own the
	# same history. This catches both aliasing and dropping overlap on a swap.
	for tick in range(361, 400):
		_capture(candidate, eager, actor, texture, tick)
	result["player_score"] = 2
	_goal(candidate, eager, result, 399.0 / 120.0)
	for tick in range(400, 750):
		_capture(candidate, eager, actor, texture, tick)
	_compare(candidate.get_promoted_clips_for_tests(), eager.get_promoted_clips_for_tests(), "overlap + visual/event wrap + expired textures")
	result["player_score"] = 3
	result["match_finished"] = true
	_goal(candidate, eager, result, 749.0 / 120.0)
	# Production process_frame scheduling must complete without a synchronous read.
	for frame in range(120):
		await process_frame
		if candidate._pending_promotions.is_empty():
			break
	_expect(candidate._pending_promotions.is_empty(), "frame cursor must finish during scoreboard time")
	_compare(candidate.get_selected_victory_clips(), eager.get_selected_victory_clips(), "selection + hold + metadata + texture identity")
	_expect(not candidate.capture_visual(actor, {"ball_active": true}, 7.0), "final score disables recording")
	# Delayed reads cannot observe a later ring mutation.
	var retained: Array[Dictionary] = candidate.get_selected_victory_clips()
	var frozen: Array = retained.duplicate(true)
	candidate.reset()
	eager.reset()
	_compare(retained, frozen, "selected clips survive reset without texture aliasing")
	for tick in range(10):
		_capture(candidate, eager, actor, texture, tick)
	_goal(candidate, eager, {"match_finished": false}, 9.0 / 120.0)
	candidate.release_match_clips()
	_expect(candidate._pending_promotions.is_empty() and candidate._promotion_tree == null, "release cancels worker and signal")
	_expect(not candidate.has_ring_texture_refs_for_tests(), "release clears ring texture references")
	candidate.reset()
	eager.reset()
	_expect(not candidate.record_score_event("player", {}, 0, "", "", 0.0), "empty ring does not promote")
	for tick in range(10):
		_capture(candidate, eager, actor, texture, tick)
	_expect(not candidate.record_score_event("player", {}, 0, "", "", 5.0), "stale samples do not promote")
	_expect(not candidate.record_score_event("boss", {}, 0, "", "", 5.1), "boss goal does not promote")
	candidate.reset()
	eager.reset()
	await _test_score_frame_deferral(actor, texture)
	if failures.is_empty():
		print("victory_highlight_promotion_budget_smoke: ok comparisons=%d" % comparisons)
		quit(0)
	else:
		for failure in failures:
			printerr("M6_PARITY_FAIL: " + failure)
		quit(1)


func _test_score_frame_deferral(actor: Dictionary, texture: Texture2D) -> void:
	var candidate := Recorder.new()
	var eager := Eager.new()
	var perf := PerfProbe.new()
	perf.recorder_ref = weakref(candidate)
	var registry := RegistryProbe.new()
	registry.values = {"victory_highlight_recorder": candidate, "battle_perf_logger": perf}
	# Exercise the production prewarm binding even when the GPU lane is absent.
	Prewarm.new().prewarm_victory_highlight_frame_lane_step(null, registry.get_instance)
	_expect(registry.requested.has("battle_perf_logger") and candidate._perf_logger == perf, "prewarm must bind the registry's shared logger")
	for tick in range(30):
		_capture(candidate, eager, actor, texture, tick)
	await physics_frame
	_goal(candidate, eager, {"match_finished":false}, 29.0 / 120.0)
	_expect(perf.begins == 0, "score must not start a process promotion sample")
	await process_frame
	_expect(candidate._promoted_clips[0]["samples"].is_empty(), "physics goal must not copy on the same rendered frame")
	_expect(perf.begins == 0, "same-frame fence must also defer the process label")
	for frame in range(10):
		await process_frame
		if candidate._pending_promotions.is_empty():
			break
	_expect(candidate._pending_promotions.is_empty(), "next-frame scheduling must progress")
	_expect(perf.begins > 0 and perf.begins == perf.labels.size(), "every frame drain must have a paired sample")
	for index in range(perf.labels.size()):
		_expect(perf.labels[index] == "process.frame.victory_highlight_promotion", "frame drain must use the promotion label")
		_expect(perf.starts[index] == index + 1, "frame drain must finish its own begin token")
	_expect(not perf.before_counts.is_empty() and perf.before_counts[0] == 0, "sample must begin before copying")
	_expect(not perf.after_counts.is_empty() and perf.after_counts[-1] > 0, "sample must finish after copying")
	_compare(candidate.get_promoted_clips_for_tests(), eager.get_promoted_clips_for_tests(), "physics goal frame deferral")
	var completed_samples := perf.begins
	await process_frame
	_expect(perf.begins == completed_samples, "completed jobs must stop process samples")
	_goal(candidate, eager, {"match_finished":false}, 29.0 / 120.0)
	candidate.reset()
	_expect(candidate._pending_promotions.is_empty() and candidate._promotion_tree == null, "reset cancels a queued goal before worker execution")
	await process_frame
	_expect(perf.begins == completed_samples, "cancelled jobs must not emit process samples")
	eager.reset()


func _capture(candidate: Object, eager: Object, actor: Dictionary, texture: Texture2D, tick: int) -> void:
	var now := float(tick) / 120.0
	var pos := Vector2(tick % 760, tick % 750)
	var draw := {"ball_active": true, "ball_pos": pos, "ball_vel": Vector2(180, -240)}
	for recorder in [candidate, eager]:
		recorder.capture_visual(actor, draw, now)
		# Synthetic render resources are shared across both sides, so equality
		# checks the exact texture references as well as all resolved scalar fields.
		var index: int = (int(recorder._visual_write_index) + Recorder.VISUAL_CAPACITY - 1) % Recorder.VISUAL_CAPACITY
		recorder._visual_slots[index]["player_texture"] = texture
		recorder._visual_slots[index]["boss_texture"] = texture
		for contact in range(4):
			recorder.record_contact(1 + contact % 3, pos, "skill_%d" % contact, now)


func _goal(candidate: Object, eager: Object, result: Dictionary, now: float) -> void:
	var after: bool = candidate.record_score_event("player", result, 9, "player", "dash", now)
	var before: bool = eager.record_score_event("player", result, 9, "player", "dash", now)
	_expect(after == before and after, "promotion admission is unchanged")


func _compare(after: Array, before: Array, label: String) -> void:
	comparisons += 1
	_expect(after == before, label)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
