extends SceneTree

const ScoreboardOverlayRenderer := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const BRUSH_DIGIT_TEXTURE: Texture2D = preload("res://assets/ui/hud/scoreboard_overlay_hwangyeok_digits_v3.png")

const GAME_SIZE := Vector2(760.0, 750.0)
const OUTPUT_DIR := "res://../tmp/scoreboard_hwangyeokjeon"


class ScoreboardSnapshot:
	extends RefCounted

	var timer: float
	var player_points: int
	var boss_points: int
	var last_scoring_side: String
	var pending_game_reset: bool
	var deuce_mode: bool
	var deuce_goal: int

	func _init(
		new_timer: float,
		player_score: int,
		boss_score: int,
		scoring_side: String,
		match_finished: bool = false,
		overtime_active: bool = false,
		current_goal: int = 8
	) -> void:
		timer = new_timer
		player_points = player_score
		boss_points = boss_score
		last_scoring_side = scoring_side
		pending_game_reset = match_finished
		deuce_mode = overtime_active
		deuce_goal = current_goal

	func get_timer() -> float:
		return timer

	func get_overlay_alpha() -> float:
		return clamp(timer / 0.25, 0.0, 1.0)

	func get_animation_frame_time() -> float:
		return timer * 60.0

	func get_animation_frame() -> int:
		return int(floor(timer * 60.0))

	func get_player_points() -> int:
		return player_points

	func get_boss_points() -> int:
		return boss_points

	func get_last_scoring_side() -> String:
		return last_scoring_side

	func has_pending_game_reset() -> bool:
		return pending_game_reset

	func is_deuce_mode() -> bool:
		return deuce_mode

	func get_deuce_goal() -> int:
		return deuce_goal


class CaptureCanvas:
	extends Node2D

	var renderer: Object = ScoreboardOverlayRenderer.new()
	var snapshot: ScoreboardSnapshot

	func _init(new_snapshot: ScoreboardSnapshot) -> void:
		snapshot = new_snapshot
		# Match the production battle canvas so the capture exposes any atlas
		# stair-stepping that would otherwise be hidden by the test viewport's
		# default linear filtering.
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _draw() -> void:
		_draw_battle_backdrop()
		renderer.draw(
			self,
			snapshot,
			GAME_SIZE.x,
			GAME_SIZE.y,
			7,
			0.25,
			{
				"selected_character_name": "격령사",
				"selected_character_type": "smasher",
				"current_stage": 1,
				"stage1_boss_variant": "dalji",
				"boss_pos": Vector2(315.0, 48.0),
				"boss_paddle_size": Vector2(130.0, 48.0),
				"boss_hitbox_height": 48.0,
				"player_pos": Vector2(302.5, 652.0),
				"player_paddle_size": Vector2(155.0, 50.0),
				"player_paddle_scale": 1.0,
				"textures": {
					"scoreboard_overlay_hwangyeok_digits_texture": BRUSH_DIGIT_TEXTURE,
				},
			}
		)

	func _draw_battle_backdrop() -> void:
		draw_rect(Rect2(Vector2.ZERO, GAME_SIZE), Color(0.035, 0.045, 0.075))
		for stripe_index in range(8):
			var y: float = 40.0 + float(stripe_index) * 92.0
			draw_line(Vector2(0.0, y), Vector2(GAME_SIZE.x, y), Color(0.31, 0.25, 0.15, 0.10), 1.0)
		draw_rect(Rect2(315.0, 48.0, 130.0, 48.0), Color(0.50, 0.13, 0.12, 0.92))
		draw_rect(Rect2(302.5, 652.0, 155.0, 50.0), Color(0.20, 0.48, 0.62, 0.92))
		draw_circle(Vector2(380.0, 375.0), 9.0, Color(0.94, 0.84, 0.45, 0.90))


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("scoreboard_hwangyeokjeon_capture requires a windowed renderer")
		quit(1)
		return
	var output_dir: String = ProjectSettings.globalize_path(OUTPUT_DIR)
	DirAccess.make_dir_recursive_absolute(output_dir)
	await _capture("unfurl_mid", ScoreboardSnapshot.new(0.14, 3, 1, "player"), output_dir)
	await _capture("opening_1_0", ScoreboardSnapshot.new(0.70, 1, 0, "player"), output_dir)
	await _capture("player_lead", ScoreboardSnapshot.new(0.70, 3, 1, "player"), output_dir)
	await _capture("boss_lead", ScoreboardSnapshot.new(0.70, 2, 3, "boss"), output_dir)
	await _capture("player_scored_while_trailing", ScoreboardSnapshot.new(0.70, 4, 5, "player"), output_dir)
	await _capture("boss_scored_while_trailing", ScoreboardSnapshot.new(0.70, 5, 4, "boss"), output_dir)
	await _capture("match_point", ScoreboardSnapshot.new(0.70, 6, 4, "player"), output_dir)
	await _capture("regular_6_5", ScoreboardSnapshot.new(0.70, 6, 5, "player"), output_dir)
	await _capture("overtime_entry_mid", ScoreboardSnapshot.new(0.48, 6, 6, "boss", false, true, 8), output_dir)
	await _capture("overtime_entry_settled", ScoreboardSnapshot.new(0.70, 6, 6, "boss", false, true, 8), output_dir)
	await _capture("overtime_7_6", ScoreboardSnapshot.new(0.70, 7, 6, "player", false, true, 8), output_dir)
	await _capture("overtime_7_7", ScoreboardSnapshot.new(0.70, 7, 7, "boss", false, true, 9), output_dir)
	await _capture("overtime_8_8", ScoreboardSnapshot.new(0.70, 8, 8, "player", false, true, 10), output_dir)
	await _capture("overtime_9_9", ScoreboardSnapshot.new(0.70, 9, 9, "boss", false, true, 10), output_dir)
	await _capture("deuce_cap", ScoreboardSnapshot.new(0.70, 10, 9, "player", true, true, 10), output_dir)
	await _capture("stage_clear", ScoreboardSnapshot.new(0.70, 7, 4, "player", true), output_dir)
	await _capture("highres_2_36x_opening_1_0", ScoreboardSnapshot.new(0.70, 1, 0, "player"), output_dir, 2.36)
	await _capture("highres_2_36x_boss_lead", ScoreboardSnapshot.new(0.70, 2, 3, "boss"), output_dir, 2.36)
	print("scoreboard_hwangyeokjeon_capture: %s" % output_dir)
	print("scoreboard_hwangyeokjeon_capture: ok")
	quit(0)


func _capture(
	name_suffix: String,
	snapshot: ScoreboardSnapshot,
	output_dir: String,
	render_scale: float = 1.0
) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(
		roundi(GAME_SIZE.x * render_scale),
		roundi(GAME_SIZE.y * render_scale)
	)
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new(snapshot)
	canvas.scale = Vector2.ONE * render_scale
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(6):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	var output_path := "%s/%s.png" % [output_dir, name_suffix]
	var save_error: Error = image.save_png(output_path)
	if save_error != OK:
		push_error("scoreboard capture save failed (%d): %s" % [save_error, output_path])
		quit(1)
		return
	print("[ScoreboardCapture] %s" % output_path)
	get_root().remove_child(viewport)
	viewport.queue_free()
	await process_frame
