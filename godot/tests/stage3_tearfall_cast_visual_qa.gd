extends SceneTree

const Stage3MenheraBossActorRenderer := preload("res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd")

const VIEW_SIZE := Vector2i(1200, 560)
const PANEL_SIZE := Vector2(290.0, 240.0)
const PANEL_MARGIN := Vector2(10.0, 52.0)
const CAPTURE_PATH := "res://.tmp/stage3_tearfall_cast_visual_qa.png"


class CastContactSheetProbe:
	extends Node2D

	var renderers: Array = []
	var draw_calls := 0

	func _init() -> void:
		for _frame in range(8):
			var renderer: Object = Stage3MenheraBossActorRenderer.new()
			renderer.prewarm_assets()
			renderers.append(renderer)

	func _draw() -> void:
		draw_calls += 1
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("17131f"), true)
		var font: Font = ThemeDB.fallback_font
		draw_string(font, Vector2(24.0, 32.0), "환루천우 · 연묘 제자리 술법 모션 · 0.8초 / 41칸 중 8장", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, Color("f4dfbd"))
		for frame in range(8):
			var column: int = frame % 4
			@warning_ignore("integer_division")
			var row: int = int(frame / 4)
			var panel_position := PANEL_MARGIN + Vector2(float(column) * 297.0, float(row) * 248.0)
			var panel_rect := Rect2(panel_position, PANEL_SIZE)
			draw_rect(panel_rect, Color("251d32"), true)
			draw_rect(panel_rect, Color(0.67, 0.45, 0.30, 0.72), false, 2.0)
			var baseline_y: float = panel_position.y + 188.0
			draw_line(Vector2(panel_position.x + 18.0, baseline_y), Vector2(panel_rect.end.x - 18.0, baseline_y), Color(0.84, 0.60, 0.34, 0.32), 1.0)
			var desired_center := Vector2(panel_rect.get_center().x, baseline_y - 55.0)
			var context := {
				"boss_pos": desired_center - Vector2(55.0, 51.0),
				"boss_paddle_size": Vector2(110.0, 40.0),
				"boss_hitbox_height": 40.0,
				"stage3_tear_shower_cast_active": true,
				"stage3_tear_shower_cast_progress": float(frame) / 8.0,
			}
			(renderers[frame] as Object).draw(self, context, Vector2.ZERO)
			draw_string(
				font,
				Vector2(panel_position.x + 12.0, panel_rect.end.y - 13.0),
				"%d번째 장 · %.1f초" % [frame + 1, float(frame) * 0.1],
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				16,
				Color("e9d9ef")
			)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp"))
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("stage3_tearfall_cast_visual_qa: capture skipped under headless display server")
		print("stage3_tearfall_cast_visual_qa: ok")
		quit(0)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	var probe := CastContactSheetProbe.new()
	viewport.add_child(probe)
	probe.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	if probe.draw_calls <= 0:
		push_error("환루천우 시각 QA가 실제 보스 렌더 경로를 실행하지 못했습니다")
		quit(1)
		return
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(CAPTURE_PATH) != OK:
		push_error("환루천우 시각 QA 캡처에 실패했습니다")
		quit(1)
		return
	print("stage3_tearfall_cast_visual_qa: ok")
	print(ProjectSettings.globalize_path(CAPTURE_PATH))
	quit(0)
