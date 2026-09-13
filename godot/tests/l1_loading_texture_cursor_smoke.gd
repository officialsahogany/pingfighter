extends SceneTree

const Cursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const PATH := "res://assets/sprites/items/banana.png"
const FOREIGN := "res://assets/sprites/lingpet/onimaru_click_live2d_pingpong_98f.png"
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cursor := Cursor.new()
	_check(cursor.texture_step("res://assets/bgm/stage1_shamanic_bell_rite_bgm.wav"), "mixed audio path must finish without queueing")
	_check(cursor._metadata.is_empty(), "audio must not occupy texture metadata or shared slot")
	Loader.clear_caches()
	_check(not cursor.texture_step(PATH), "first texture poll must only queue metadata")
	var job: Object = cursor._metadata[PATH]
	var deadline := Time.get_ticks_msec() + 5000
	while not bool(job.ready) and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(bool(job.ready), "metadata worker must be collected without a blocking wait")
	_check(not job.collect.is_valid(), "completed worker must release its retained callback")
	Loader.force_threaded_texture_prewarm_in_progress_for_tests(FOREIGN, 9000, 9000)
	_check(not cursor.texture_step(PATH), "waiter must yield behind an old foreign owner")
	_check(Loader.get_threaded_texture_prewarm_path_for_tests() == FOREIGN, "waiter must not drain foreign owner")
	cursor._started_by_path[PATH] = Time.get_ticks_msec() - Cursor.TEXTURE_DEADLINE_MSEC - 1
	var start := Time.get_ticks_usec()
	_check(cursor.texture_step(PATH), "expired waiter must resolve finite fallback")
	_check(Time.get_ticks_usec() - start < Cursor.FRAME_BUDGET_USEC, "fallback must not synchronously decode or drain")
	_check(cursor.texture(PATH) == null, "expired waiter must publish the procedural/null fallback")
	_check(Loader.get_threaded_texture_prewarm_path_for_tests() == FOREIGN, "expiry must preserve foreign ownership")
	_check(cursor.texture_step(PATH) and cursor.texture(PATH) == null, "completed fallback must not retry on a visible frame")
	Loader.clear_caches()
	# Cancellation retains only the worker's completion callback, then releases it.
	var cancelled := Cursor.new()
	cancelled.texture_step(PATH)
	var weak: WeakRef = weakref(cancelled)
	cancelled = null
	_check(weak.get_ref() != null, "cancelled worker must retain its collector until completion")
	deadline = Time.get_ticks_msec() + 5000
	while weak.get_ref() != null and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(weak.get_ref() == null, "cancelled metadata owner must release after completion")
	job = null
	cursor = null
	await process_frame
	await process_frame
	if not failed: print("l1_loading_texture_cursor_smoke: ok")
	call_deferred("quit", 1 if failed else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)
