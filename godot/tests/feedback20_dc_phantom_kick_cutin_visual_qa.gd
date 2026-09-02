extends SceneTree

const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const ViperPhantomKickCutinState := preload("res://scripts/characters/viper_phantom_kick_cutin_state.gd")

const VIEW_SIZE := Vector2i(1280, 720)
const PLAYBACK_FRAMES := 99
const LAST_ACTIVE_CAPTURE := "res://.tmp/feedback20_dc_phantom_kick_last_active.png"
const RELEASED_CAPTURE := "res://.tmp/feedback20_dc_phantom_kick_released.png"


class CutinProbe:
	extends Control

	var overlay_host: Object = null
	var cutin_state: Object = null
	var status_text := ""

	func _draw() -> void:
		var view_size := Vector2(VIEW_SIZE)
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.008, 0.014, 0.030), true)
		draw_rect(Rect2(260.0, 0.0, 760.0, 720.0), Color(0.025, 0.045, 0.075), true)
		draw_line(Vector2(260.0, 360.0), Vector2(1020.0, 360.0), Color(0.18, 0.35, 0.52), 2.0)
		draw_rect(Rect2(560.0, 650.0, 160.0, 28.0), Color(0.38, 0.84, 1.0), true)
		draw_rect(Rect2(590.0, 42.0, 100.0, 22.0), Color(1.0, 0.34, 0.56), true)
		draw_circle(Vector2(650.0, 340.0), 15.0, Color(1.0, 0.90, 0.45))
		draw_string(ThemeDB.fallback_font, Vector2(24.0, 42.0), status_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, Color(0.78, 0.90, 1.0))
		overlay_host.draw(self, cutin_state, view_size)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("Feedback20 DC cut-in visual QA requires a non-headless display server")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp"))
	var overlay_host := SkillCutinOverlayHost.new()
	overlay_host.prewarm_assets_for_character("viper")
	var cutin_state := ViperPhantomKickCutinState.new()
	cutin_state.begin(float(PLAYBACK_FRAMES) / 60.0)
	for _frame_index in range(PLAYBACK_FRAMES - 1):
		cutin_state.update(1.0 / 60.0)
	if not cutin_state.is_active():
		push_error("Phantom Kick cut-in closed before playback frame N")
		quit(1)
		return
	var probe := CutinProbe.new()
	probe.size = Vector2(VIEW_SIZE)
	probe.overlay_host = overlay_host
	probe.cutin_state = cutin_state
	probe.status_text = "DC4 playback frame N / freeze closed"
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	get_root().add_child(viewport)
	viewport.add_child(probe)
	if not await _capture(viewport, probe, LAST_ACTIVE_CAPTURE):
		quit(1)
		return
	cutin_state.update(1.0 / 60.0)
	if cutin_state.is_active():
		push_error("Phantom Kick cut-in remained visible after its authored duration")
		quit(1)
		return
	probe.status_text = "DC4 playback frame N+1 / freeze released"
	if not await _capture(viewport, probe, RELEASED_CAPTURE):
		quit(1)
		return
	probe.queue_free()
	viewport.queue_free()
	await process_frame
	print("feedback20_dc_phantom_kick_cutin_visual_qa: ok")
	print(ProjectSettings.globalize_path(LAST_ACTIVE_CAPTURE))
	print(ProjectSettings.globalize_path(RELEASED_CAPTURE))
	quit(0)


func _capture(viewport: SubViewport, probe: Control, capture_path: String) -> bool:
	probe.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(capture_path) != OK:
		push_error("Failed to save Feedback20 DC cut-in visual QA capture: %s" % capture_path)
		return false
	return true
