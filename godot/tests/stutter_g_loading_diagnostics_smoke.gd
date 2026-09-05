extends SceneTree

const PerfLogger := preload("res://scripts/core/battle_perf_logger.gd")
const ProbePacing := preload("res://tools/battle_perf_probe_pacing.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
var _failed := false


# Keep G4's old-owner compatibility guard testable after production removal.
class LegacyPacing:
	extends RefCounted
	var active := true
	func is_active() -> bool:
		return active


class PacingScene:
	extends Node
	var _loading_frame_pacing: Object = LegacyPacing.new()
	func _finish_loading_frame_pacing() -> void:
		_loading_frame_pacing.active = false


func _init() -> void:
	call_deferred("_run")


func _expect(value: bool, message: String) -> void:
	if not value:
		_failed = true
		push_error("FAIL: " + message)


func _run() -> void:
	var original_fps := Engine.max_fps
	var original_ticks := Engine.physics_ticks_per_second
	var scene := PacingScene.new()
	Engine.max_fps = 72
	Engine.physics_ticks_per_second = 72
	Engine.max_fps = 240 # Legacy fixture only; production no longer overrides the cap.
	_expect(ProbePacing.apply_pin(scene, 72, 72), "probe observes active production loading owner")
	_expect(Engine.max_fps == 240, "G4 probe must not overwrite active loading cap")
	scene._finish_loading_frame_pacing()
	Engine.max_fps = 144
	_expect(not ProbePacing.apply_pin(scene, 72, 72), "post-loading pin resumes")
	_expect(Engine.max_fps == 72, "post-loading baseline remains pinned")
	scene.free()
	var no_pacing_scene := Node.new()
	_expect(not ProbePacing.apply_pin(no_pacing_scene, 72, 72), "removed owner leaves G4 inactive")
	_expect(Engine.max_fps == 72, "production without pacing naturally retains the 72 cap")
	no_pacing_scene.free()
	Engine.max_fps = original_fps
	Engine.physics_ticks_per_second = original_ticks

	var logger := PerfLogger.new()
	logger.log_checked = true
	logger.log_enabled = true
	logger.debug_enable_frame_ring()
	logger.frame_ring.set_active(false)
	var diagnostic_env_present := OS.has_environment("STUTTER_G_LOADING_DIAGNOSTICS")
	var diagnostic_env_previous := OS.get_environment("STUTTER_G_LOADING_DIAGNOSTICS")
	OS.set_environment("STUTTER_G_LOADING_DIAGNOSTICS", "1")
	var ring_owner := Node.new()
	root.add_child(ring_owner)
	logger.set_scene_owner(ring_owner)
	if diagnostic_env_present:
		OS.set_environment("STUTTER_G_LOADING_DIAGNOSTICS", diagnostic_env_previous)
	else:
		OS.unset_environment("STUTTER_G_LOADING_DIAGNOSTICS")
	logger.record_value_sample("process.shell.delta", 14000)
	for index in range(240):
		logger.record_value_sample("physics.shell.total", 70)
		logger.record_value_sample("draw.shell.total", 100)
		logger.record_value_sample("process.shell.total", 200)
		logger.record_value_sample("process.shell.delta", 14000)
	_expect(logger.frame_ring.get_frame_count() == 240, "loading ring collects 240 frames through logger funnel")
	logger.arm_frame_ring_for_battle(1)
	_expect(logger.frame_ring.get_frame_count() == 240, "battle entry must not erase loading evidence")
	var dump_path := "user://stutter_g_ring_%d.tsv" % OS.get_process_id()
	_expect(logger.dump_frame_ring(dump_path) == dump_path, "production dump writes loading ring")
	var dump := FileAccess.get_file_as_string(dump_path)
	_expect(dump.contains("[ticks]") and dump.contains("[frames]"), "dump includes linked physics and process frames")
	_expect(dump.contains("\t14000\t200\t100\t70\t1\t"), "same row retains process, draw, physics and tick count")
	logger.set_scene_owner(null)
	ring_owner.free()

	Diagnostic.arm()
	Loader.force_threaded_texture_prewarm_in_progress_for_tests("res://tests/stutter_g_pending.png")
	Loader.try_resolve_finished_threaded_prewarm()
	_expect(Loader.get_threaded_texture_prewarm_path_for_tests() == "res://tests/stutter_g_pending.png", "IN_PROGRESS orphan poll retains owner")
	var diagnostic_path := "user://stutter_g_events_%d.tsv" % OS.get_process_id()
	var diagnostics := Diagnostic.dump(diagnostic_path)
	_expect(int(diagnostics.events) == 0, "IN_PROGRESS orphan poll does not invoke threaded get or join")
	Loader.force_threaded_texture_prewarm_in_progress_for_tests("")
	var texture := GradientTexture2D.new()
	texture.width = 4
	texture.height = 8
	Loader.store_texture("res://tests/stutter_g_commit_fixture.tres", texture)
	_expect(Diagnostic.texture_commit_count == 1, "production texture cache commit is counted")
	_expect(Diagnostic.texture_commit_rgba8_base_bytes == 128, "commit byte proxy uses metadata only")
	Diagnostic.enabled = false
	_expect(Diagnostic.begin() == 0, "disabled diagnostic does not read clock")
	Loader.store_texture("res://tests/stutter_g_commit_fixture.tres", texture)
	_expect(Diagnostic.texture_commit_count == 1, "disabled production commit does not observe metadata")
	Loader.clear_caches()
	print("stutter_g_loading_diagnostics_smoke: %s" % ("FAILED" if _failed else "ok"))
	quit(1 if _failed else 0)
