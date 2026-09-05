extends SceneTree

const EnergyBallFxHost := preload("res://scripts/ball/energy_ball_fx_host.gd")
const DriveCutinFxHost := preload("res://scripts/hud/drive_cutin_fx_host.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")

const VIEW_SIZE := Vector2i(920, 620)
const FIELD_CAPTURE_PATH := "res://.tmp/smasher_byeokryeok_strike_field_qa.png"
const CUTIN_CAPTURE_PATH := "res://.tmp/smasher_byeokryeok_strike_cutin_qa.png"


class FieldProbe:
	extends Node2D

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.016, 0.024, 0.070), true)
		for line_index in range(9):
			var y: float = 78.0 + float(line_index) * 58.0
			draw_line(Vector2(70.0, y), Vector2(850.0, y), Color(0.15, 0.24, 0.50, 0.22), 1.0)
		draw_rect(Rect2(68.0, 62.0, 784.0, 500.0), Color(0.32, 0.56, 1.0, 0.28), false, 2.0)
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, Vector2(76.0, 45.0), "벽력타 · 공 뇌광", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 26, Color(0.90, 0.98, 1.0))
			draw_string(font, Vector2(650.0, 592.0), "청자색 번개 채찍 / 금빛 접점", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, Color(1.0, 0.78, 0.24))


class FakeDriveCutinState:
	extends RefCounted

	func is_active() -> bool:
		return true

	func get_progress() -> float:
		return 0.36

	func is_enraged() -> bool:
		return false


class CutinProbe:
	extends Node2D

	var overlay: Object = null
	var state: Object = null

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.014, 0.022, 0.060), true)
		for line_index in range(8):
			var y: float = 92.0 + float(line_index) * 64.0
			draw_line(Vector2(0.0, y), Vector2(VIEW_SIZE.x, y), Color(0.12, 0.20, 0.40, 0.16), 1.0)
		if overlay != null and state != null:
			overlay.draw_drive_cutin(self, state, Vector2(VIEW_SIZE))


func _init() -> void:
	get_root().size = VIEW_SIZE
	call_deferred("_run")


func _run() -> void:
	var output_dir: String = ProjectSettings.globalize_path("res://.tmp")
	DirAccess.make_dir_recursive_absolute(output_dir)
	await _capture_field()
	await _capture_cutin()
	print("smasher_byeokryeok_strike_visual_qa: ok")
	print(ProjectSettings.globalize_path(FIELD_CAPTURE_PATH))
	print(ProjectSettings.globalize_path(CUTIN_CAPTURE_PATH))
	quit(0)


func _capture_field() -> void:
	var probe := FieldProbe.new()
	get_root().add_child(probe)
	var energy_host := EnergyBallFxHost.new()
	get_root().add_child(energy_host)
	await process_frame
	energy_host.sync_state(
		Vector2(570.0, 286.0),
		1.45,
		Vector2(18.0, -24.0),
		false,
		true,
		{"id": 1, "intensity": 0.82, "kind": "player_paddle", "screen_pos": Vector2(570.0, 286.0)},
		"drive",
		1.0
	)
	for _frame_index in range(6):
		probe.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	_save_viewport(FIELD_CAPTURE_PATH)
	energy_host.tear_down(true)
	probe.queue_free()
	await process_frame


func _capture_cutin() -> void:
	var overlay := SkillCutinOverlayHost.new()
	overlay.prewarm_assets_for_character("smasher")
	var state := FakeDriveCutinState.new()
	var probe := CutinProbe.new()
	probe.overlay = overlay
	probe.state = state
	get_root().add_child(probe)
	var fx_host := DriveCutinFxHost.new()
	get_root().add_child(fx_host)
	await process_frame
	fx_host.sync_state({
		"view_size": Vector2(VIEW_SIZE),
		"progress": state.get_progress(),
		"slide_px": overlay.compute_drive_slide_px(state.get_progress(), float(VIEW_SIZE.x)),
		"enraged": false,
		"quality_scale": 1.0,
	}, true)
	for _frame_index in range(8):
		probe.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	_save_viewport(CUTIN_CAPTURE_PATH)
	fx_host.tear_down(true)
	probe.queue_free()
	await process_frame


func _save_viewport(path: String) -> void:
	var image: Image = get_root().get_texture().get_image()
	if image.get_width() > VIEW_SIZE.x or image.get_height() > VIEW_SIZE.y:
		image = image.get_region(Rect2i(Vector2i.ZERO, VIEW_SIZE))
	var error: Error = image.save_png(path)
	if error != OK:
		push_error("Failed to save 벽력타 visual QA capture: %s" % path)
		quit(1)
