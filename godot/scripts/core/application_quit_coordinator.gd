extends Node

signal current_scene_released

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")

const HEADLESS_LOAD_QUIT_ARG_PREFIX := "--ringpia-headless-load-quit-after="
const HEADLESS_LOAD_QUIT_MARKER := "[ApplicationQuitCoordinator] graceful headless shutdown complete"
const AUDIO_DRAIN_MSEC := 300
const SAVE_DRAIN_MSEC := 4000

var _quit_pending: bool = false
var _quit_exit_code: int = 0
var _headless_quit_after_frames: int = -1
var _headless_frame_count: int = 0
var _current_scene_released: bool = false
var _audio_drain_started_msec: int = 0
var _post_drain_frames_remaining: int = 0
var _scene_release_signal_emitted: bool = false
var _quit_started_usec := 0
var _audio_drain_traced := false
var _save_drain_started_usec := 0
var _save_drain_traced := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	if tree != null:
		# Window-close notifications must pass through request_quit() so the
		# current scene and audio playback are retired before ObjectDB cleanup.
		tree.auto_accept_quit = false
	_headless_quit_after_frames = _read_headless_quit_after_frames()
	set_process(_headless_quit_after_frames > 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		request_quit()


func _exit_tree() -> void:
	# Raw SceneTree.quit(), --quit and script-error exits can bypass request_quit.
	# Autoload retirement runs while WorkerThreadPool/RenderingServer still live.
	if LoadingCursor.cleanup_enabled():
		LoadingCursor.begin_shutdown()
		ProjectResourceLoader.finish_loading_harvest()


func _process(_delta: float) -> void:
	if _quit_pending:
		_advance_pending_quit()
		return
	if _headless_quit_after_frames <= 0:
		return
	_headless_frame_count += 1
	if _headless_frame_count >= _headless_quit_after_frames:
		request_quit()


func request_quit(exit_code: int = 0) -> void:
	if _quit_pending:
		return
	_quit_pending = true
	_quit_started_usec = Time.get_ticks_usec()
	_trace_quit("request_quit")
	_quit_exit_code = exit_code
	set_process(true)
	var tree := get_tree()
	if tree == null:
		return
	var started := Time.get_ticks_usec()
	_stop_audio_players(tree.root)
	_trace_quit("audio_stop_done", started)
	call_deferred("_begin_shutdown_drain")


func is_quit_pending() -> bool:
	return _quit_pending


func _begin_shutdown_drain() -> void:
	LoadingCursor.begin_shutdown()
	var tree := get_tree()
	if tree == null:
		return
	var save_coordinator := _get_save_coordinator()
	var started := Time.get_ticks_usec()
	_trace_quit("save_begin")
	if save_coordinator != null:
		save_coordinator.begin_shutdown(SAVE_DRAIN_MSEC)
	_trace_quit("save_begin_done", started)
	_release_current_scene_if_present(tree)
	_clear_quit_caches()
	_restart_drain_window()
	_emit_scene_released_once()


func _release_current_scene_if_present(tree: SceneTree) -> bool:
	var outgoing_scene := tree.current_scene
	if outgoing_scene == null:
		return false
	var started := Time.get_ticks_usec()
	_trace_quit("scene_teardown_begin")
	tree.current_scene = null
	if is_instance_valid(outgoing_scene):
		outgoing_scene.free()
	_trace_quit("scene_teardown_done", started)
	return true


func _clear_quit_caches() -> void:
	var started := Time.get_ticks_usec()
	_trace_quit("clear_caches_begin")
	ProjectResourceLoader.clear_caches()
	_trace_quit("clear_caches_done", started)


func _trace_quit(stage: String, started_usec: int = 0) -> void:
	var now := Time.get_ticks_usec()
	print("APPLICATION_QUIT_TIMING ", JSON.stringify({"stage": stage,
		"pid": OS.get_process_id(), "wall_unix_usec": int(Time.get_unix_time_from_system() * 1000000.0),
		"elapsed_usec": now - _quit_started_usec,
		"span_usec": now - started_usec if started_usec > 0 else 0}))


func _restart_drain_window() -> void:
	_current_scene_released = true
	_audio_drain_started_msec = Time.get_ticks_msec()
	_audio_drain_traced = false
	_trace_quit("audio_drain_begin")
	_post_drain_frames_remaining = 2


func _emit_scene_released_once() -> void:
	if _scene_release_signal_emitted:
		return
	_scene_release_signal_emitted = true
	current_scene_released.emit()


func _advance_pending_quit() -> void:
	if not _current_scene_released:
		return
	var tree := get_tree()
	if tree == null:
		return
	# change_scene_to_file() temporarily clears current_scene and installs the
	# incoming scene later. A quit request can land inside that gap. Drain any
	# late scene/audio that appears and restart the quiet window before exit.
	_stop_audio_players(tree.root)
	if _release_current_scene_if_present(tree):
		_clear_quit_caches()
		_restart_drain_window()
		return
	if Time.get_ticks_msec() - _audio_drain_started_msec < AUDIO_DRAIN_MSEC:
		return
	if not _audio_drain_traced:
		_audio_drain_traced = true
		_trace_quit("audio_drain_done", _audio_drain_started_msec * 1000)
	if not _advance_save_drain():
		return
	if _post_drain_frames_remaining > 0:
		_post_drain_frames_remaining -= 1
		return
	_finalize_quit()


func _get_save_coordinator() -> Node:
	return get_node_or_null("/root/TowerRunSaveCoordinator")


func _advance_save_drain() -> bool:
	if _save_drain_started_usec == 0:
		_save_drain_started_usec = Time.get_ticks_usec()
		_trace_quit("save_drain_begin")
	var save_coordinator := _get_save_coordinator()
	var done: bool = save_coordinator == null or save_coordinator.advance_shutdown()
	if done and not _save_drain_traced:
		_save_drain_traced = true
		_trace_quit("save_drain_done", _save_drain_started_usec)
	return done


func _finalize_quit() -> void:
	LoadingCursor.cancel_all_and_wait()
	var tree := get_tree()
	if tree == null:
		return
	_stop_audio_players(tree.root)
	if _release_current_scene_if_present(tree):
		_clear_quit_caches()
		_restart_drain_window()
		return
	set_process(false)
	if _headless_quit_after_frames > 0:
		print(HEADLESS_LOAD_QUIT_MARKER)
	_trace_quit("tree_quit")
	tree.quit(_quit_exit_code)


func _stop_audio_players(tree_root: Node) -> void:
	if tree_root == null or not is_instance_valid(tree_root):
		return
	var pending: Array[Node] = [tree_root]
	_stop_audio_players_from_pending(pending)


func _stop_audio_players_from_pending(pending: Array[Node]) -> void:
	while not pending.is_empty():
		var current_value: Variant = pending.pop_back()
		# Shutdown keeps draining for several frames while queued nodes disappear.
		# A node collected on the previous walk can therefore become null before
		# this pass reaches it; never dereference that retired queue entry.
		if current_value == null or not is_instance_valid(current_value):
			continue
		var current := current_value as Node
		for child in current.get_children():
			if child != null and is_instance_valid(child):
				pending.append(child)
		if current is AudioStreamPlayer:
			var player := current as AudioStreamPlayer
			player.stop()
			player.stream = null
		elif current is AudioStreamPlayer2D:
			var player_2d := current as AudioStreamPlayer2D
			player_2d.stop()
			player_2d.stream = null
		elif current is AudioStreamPlayer3D:
			var player_3d := current as AudioStreamPlayer3D
			player_3d.stop()
			player_3d.stream = null


func _read_headless_quit_after_frames() -> int:
	for argument_value in OS.get_cmdline_user_args():
		var argument := str(argument_value)
		if not argument.begins_with(HEADLESS_LOAD_QUIT_ARG_PREFIX):
			continue
		var frame_text := argument.trim_prefix(HEADLESS_LOAD_QUIT_ARG_PREFIX)
		if frame_text.is_valid_int():
			return maxi(frame_text.to_int(), 1)
	return -1
