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
	var required := Cursor.new()
	_check(not required.texture_step(PATH, true), "required art also starts with metadata only")
	var required_job: Object = required._metadata[PATH]
	deadline = Time.get_ticks_msec() + 5000
	while not bool(required_job.ready) and Time.get_ticks_msec() < deadline:
		await process_frame
	_check(bool(required_job.ready), "required metadata completes")
	required._started_by_path[PATH] = Time.get_ticks_msec() - Cursor.TEXTURE_DEADLINE_MSEC - 1
	start = Time.get_ticks_usec()
	_check(not required.texture_step(PATH, true), "required stage art waits past optional deadline")
	_check(not required.has_result(PATH), "slow valid stage art must not publish null fallback")
	_check(Time.get_ticks_usec() - start < Cursor.FRAME_BUDGET_USEC, "required waiter remains nonblocking")
	_check(Loader.get_threaded_texture_prewarm_path_for_tests() == FOREIGN, "required waiter preserves foreign ownership")
	# A wedged worker must not hold the loading bar forever (81/86/92% plateaus).
	_check(Cursor.REQUIRED_TEXTURE_DEADLINE_MSEC > Cursor.TEXTURE_DEADLINE_MSEC, "required tier must outlast the optional deadline")
	required._started_by_path[PATH] = Time.get_ticks_msec() - Cursor.REQUIRED_TEXTURE_DEADLINE_MSEC - 1
	start = Time.get_ticks_usec()
	_check(required.texture_step(PATH, true), "a stuck required load must end at the long deadline")
	_check(Time.get_ticks_usec() - start < Cursor.FRAME_BUDGET_USEC, "required expiry must not decode or drain")
	_check(required.has_result(PATH) and required.texture(PATH) == null, "required expiry must publish the null fallback")
	_check(Loader.get_threaded_texture_prewarm_path_for_tests() == FOREIGN, "required expiry preserves foreign ownership")
	required_job = null
	required = null
	Loader.clear_caches()
	Loader.force_threaded_texture_prewarm_in_progress_for_tests(FOREIGN, 0, 9000)
	_check(not Loader._is_threaded_texture_prewarm_stale(), "fast facade polls must not imply 15 seconds of loading")
	Loader.force_threaded_texture_prewarm_in_progress_for_tests(FOREIGN, 15001, 0)
	_check(Loader._is_threaded_texture_prewarm_stale(), "a real 15 second stall must retain its diagnostic")
	Loader.clear_caches()
	# Cursor deletion joins its task even if no more deferred frames can run.
	var cancelled := Cursor.new()
	cancelled.texture_step(PATH)
	var weak: WeakRef = weakref(cancelled)
	cancelled = null
	_check(weak.get_ref() == null, "cancelled metadata cursor must not retain itself")
	_check(Cursor.active_task_count() == 0, "PREDELETE must collect metadata without a future frame")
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
