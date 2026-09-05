extends SceneTree

const DriveCutinFxHost := preload("res://scripts/hud/drive_cutin_fx_host.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")

const VIEW_SIZE := Vector2i(920, 620)
const LAUNCH_CAPTURE_PATH := "res://.tmp/smasher_byeokryeok_yuseong_half_cutin_launch_qa.png"
const HOLD_CAPTURE_PATH := "res://.tmp/smasher_byeokryeok_yuseong_half_cutin_hold_qa.png"
const EXIT_CAPTURE_PATH := "res://.tmp/smasher_byeokryeok_yuseong_half_cutin_exit_qa.png"


class FakeCutinState:
	extends RefCounted

	var progress := 0.18

	func is_active() -> bool:
		return true

	func get_progress() -> float:
		return progress

class CutinProbe:
	extends Node2D

	var overlay: Object = null
	var state: Object = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.006, 0.018, 0.055), true)
		for line_index in range(9):
			var y: float = 72.0 + float(line_index) * 58.0
			draw_line(Vector2(0.0, y), Vector2(VIEW_SIZE.x, y), Color(0.22, 0.50, 0.92, 0.15), 1.0)
		draw_circle(Vector2(760.0, 300.0), 72.0, Color(0.20, 0.05, 0.36, 0.28))
		if overlay != null and state != null:
			overlay.draw_smasher_overdrive_cutin(self, state, Vector2(VIEW_SIZE))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var output_dir: String = ProjectSettings.globalize_path("res://.tmp")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var overlay := SkillCutinOverlayHost.new()
	overlay.call("_get_drive_texture", SkillCutinOverlayHost.SMASHER_OVERDRIVE_CUTIN_PORTRAIT_PATH)
	var state := FakeCutinState.new()
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	get_root().add_child(viewport)
	var probe := CutinProbe.new()
	probe.overlay = overlay
	probe.state = state
	viewport.add_child(probe)
	var fx_host := DriveCutinFxHost.new()
	viewport.add_child(fx_host)
	await process_frame
	for capture in [
		{"progress": 0.18, "path": LAUNCH_CAPTURE_PATH},
		{"progress": 0.58, "path": HOLD_CAPTURE_PATH},
		{"progress": 0.88, "path": EXIT_CAPTURE_PATH},
	]:
		state.progress = float(capture.get("progress", 0.18))
		fx_host.sync_state({
			"view_size": Vector2(VIEW_SIZE),
			"progress": state.progress,
			"slide_px": overlay.compute_smasher_overdrive_slide_px(state.progress, float(VIEW_SIZE.x)),
			"enraged": false,
			"quality_scale": 1.0,
		}, true)
		probe.queue_redraw()
		for _frame_index in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		_save_viewport(viewport, str(capture.get("path", LAUNCH_CAPTURE_PATH)))
	fx_host.tear_down(true)
	probe.queue_free()
	viewport.queue_free()
	await process_frame
	print("smasher_byeokryeok_yuseong_cutin_visual_qa: ok")
	print(ProjectSettings.globalize_path(LAUNCH_CAPTURE_PATH))
	print(ProjectSettings.globalize_path(HOLD_CAPTURE_PATH))
	print(ProjectSettings.globalize_path(EXIT_CAPTURE_PATH))
	quit(0)


func _save_viewport(viewport: SubViewport, path: String) -> void:
	var image: Image = viewport.get_texture().get_image()
	var error: Error = image.save_png(path)
	if error != OK:
		push_error("Failed to save Byeokryeok Yuseong half cut-in visual QA capture: %s" % path)
		quit(1)
