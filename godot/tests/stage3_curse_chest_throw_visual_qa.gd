extends SceneTree

const Stage3MenheraBossActorRenderer := preload("res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd")
const Stage3MenheraSkillEffectRenderer := preload("res://scripts/stages/stage3/stage3_menhera_skill_effect_renderer.gd")

const VIEW_SIZE := Vector2i(1200, 560)
const PANEL_SIZE := Vector2(290.0, 240.0)
const PANEL_MARGIN := Vector2(10.0, 52.0)
const CAPTURE_PATH := "res://.tmp/stage3_curse_chest_throw_visual_qa.png"
const FRAME_PROGRESS := [0.0, 0.25, 0.45, 0.5, 0.65, 0.8, 5.0 / 6.0, 0.95]


class ThrowContactSheetProbe:
	extends Node2D

	var actor_renderers: Array = []
	var effect_renderers: Array = []
	var draw_calls := 0

	func _init() -> void:
		for _frame in range(8):
			var actor_renderer: Object = Stage3MenheraBossActorRenderer.new()
			actor_renderer.prewarm_assets()
			actor_renderers.append(actor_renderer)
			var effect_renderer: Object = Stage3MenheraSkillEffectRenderer.new()
			effect_renderer.prewarm_assets()
			effect_renderers.append(effect_renderer)

	func _draw() -> void:
		draw_calls += 1
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("17131f"), true)
		var font: Font = ThemeDB.fallback_font
		draw_string(
			font,
			Vector2(24.0, 32.0),
			"Bonghon Gwe · Yeonmyo chest throw · 0.6 sec / 33 cells, 8 samples",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			22,
			Color("f4dfbd")
		)
		for frame in range(8):
			_draw_frame_panel(frame, font)

	func _draw_frame_panel(frame: int, font: Font) -> void:
		var column: int = frame % 4
		@warning_ignore("integer_division")
		var row: int = int(frame / 4)
		var panel_position := PANEL_MARGIN + Vector2(float(column) * 297.0, float(row) * 248.0)
		var panel_rect := Rect2(panel_position, PANEL_SIZE)
		draw_rect(panel_rect, Color("251d32"), true)
		draw_rect(panel_rect, Color(0.67, 0.45, 0.30, 0.72), false, 2.0)
		var baseline_y: float = panel_position.y + 188.0
		draw_line(
			Vector2(panel_position.x + 18.0, baseline_y),
			Vector2(panel_rect.end.x - 18.0, baseline_y),
			Color(0.84, 0.60, 0.34, 0.32),
			1.0
		)
		var desired_center := Vector2(panel_rect.get_center().x, baseline_y - 55.0)
		var progress: float = float(FRAME_PROGRESS[frame])
		var elapsed_sec: float = progress * 0.6
		var phase := "windup" if elapsed_sec < 0.5 else "throwing"
		var throw_progress := clampf((elapsed_sec - 0.5) / (1.0 / 2.4), 0.0, 1.0)
		var throw_start := desired_center + Vector2(44.0, 12.0)
		var throw_target := desired_center + Vector2(30.0, 120.0)
		var throw_position := throw_start.lerp(throw_target, throw_progress)
		throw_position.y -= 180.0 * (4.0 * throw_progress * (1.0 - throw_progress))
		var context := {
			"current_stage": 3,
			"boss_pos": desired_center - Vector2(55.0, 51.0),
			"boss_paddle_size": Vector2(110.0, 40.0),
			"boss_hitbox_height": 40.0,
			"stage3_curse_chest_throw_anim_active": true,
			"stage3_curse_chest_throw_anim_progress": progress,
			"stage3_curse_chest_phase": phase,
			"stage3_curse_chest_windup_progress": minf(elapsed_sec / 0.5, 1.0),
			"stage3_curse_chest_throw_progress": throw_progress,
			"stage3_curse_chest_throw_start": throw_start,
			"stage3_curse_chest_throw_target": throw_target,
			"stage3_curse_chest_target": throw_target,
			"stage3_curse_chest_throw_pos": throw_position,
		}
		(actor_renderers[frame] as Object).draw(self, context, Vector2.ZERO)
		(effect_renderers[frame] as Object).draw(self, context, Vector2.ZERO)
		draw_string(
			font,
			Vector2(panel_position.x + 12.0, panel_rect.end.y - 13.0),
			"sample %d · %.3f sec" % [frame + 1, elapsed_sec],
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
		print("stage3_curse_chest_throw_visual_qa: capture skipped under headless display server")
		print("stage3_curse_chest_throw_visual_qa: ok")
		quit(0)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	var probe := ThrowContactSheetProbe.new()
	viewport.add_child(probe)
	probe.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	if probe.draw_calls <= 0:
		push_error("Curse Chest visual QA did not execute the actor render path")
		quit(1)
		return
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(CAPTURE_PATH) != OK:
		push_error("Curse Chest visual QA capture failed")
		quit(1)
		return
	print("stage3_curse_chest_throw_visual_qa: ok")
	print(ProjectSettings.globalize_path(CAPTURE_PATH))
	quit(0)
