extends SceneTree

# 벼리 Thor Shield pose QA capture (windowed Vulkan).
# Draws the live deploy sheet through the production player sprite renderer
# and the Thor Shield through BlacksmithThorShieldState.draw(), across the raise,
# guard, swing, and fold phases, then marks the ball hitbox (red = shield guard,
# cyan = paddle) and the overlay hand anchor (green). Use it to check that a
# deploy sheet's DEPLOY_SHEET_POSE_PROFILES row keeps the Thor Shield on the
# painted shield frame by frame. Run through run_blacksmith_thor_shield_pose_capture.ps1.
const ShieldState := preload("res://scripts/characters/blacksmith_thor_shield_state.gd")
const PlayerRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const SpritePaths := preload("res://scripts/resources/battle_blacksmith_sprite_paths.gd")
const CELL := Vector2(400.0, 330.0)
const COLS := 4
const PADDLE := Vector2(155.0, 50.0)
const DRAW_SIZE := Vector2(128.0, 128.0)
const DEPLOY_FRAME_COUNT := 16


class PoseCanvas:
	extends Node2D
	var samples: Array = []
	var renderer: Object = null
	var deploy_sheet: Texture2D = null
	var stretch: Texture2D = null

	func _draw() -> void:
		var rows: int = int(ceil(float(samples.size()) / float(COLS)))
		draw_rect(Rect2(Vector2.ZERO, Vector2(CELL.x * COLS, CELL.y * rows)), Color(0.10, 0.11, 0.13))
		var font: Font = ThemeDB.fallback_font
		for index in range(samples.size()):
			var sample: Dictionary = samples[index]
			@warning_ignore("integer_division")
			var origin := Vector2(float(index % COLS) * CELL.x, float(index / COLS) * CELL.y)
			draw_rect(Rect2(origin + Vector2(2.0, 2.0), CELL - Vector2(4.0, 4.0)), Color(0.16, 0.17, 0.20))
			var state: Object = sample["state"]
			var player_pos: Vector2 = origin + Vector2(CELL.x * 0.5 - PADDLE.x * 0.5, CELL.y - 70.0)
			state.set("_last_player_pos", player_pos)
			state.set("_last_player_size", PADDLE)
			var floor_y: float = player_pos.y + PADDLE.y
			draw_line(Vector2(origin.x + 10.0, floor_y), Vector2(origin.x + CELL.x - 10.0, floor_y), Color(0.35, 0.36, 0.40), 1.0)
			var ratio: float = float(state.call("get_open_ratio"))
			var frame: int = clampi(int(round(ratio * float(DEPLOY_FRAME_COUNT - 1))), 0, DEPLOY_FRAME_COUNT - 1)
			var visual_rect := Rect2(
				player_pos.x + PADDLE.x * 0.5 - DRAW_SIZE.x * 0.5,
				player_pos.y + PADDLE.y - DRAW_SIZE.y + 12.0,
				DRAW_SIZE.x,
				DRAW_SIZE.y
			)
			renderer.draw(self, {
				"blacksmith_thor_shield_deploy_active": true,
				"blacksmith_thor_shield_deploy_sheet": deploy_sheet,
				"blacksmith_thor_shield_deploy_frame": frame,
				"blacksmith_thor_shield_deploy_frame_count": DEPLOY_FRAME_COUNT,
				"blacksmith_thor_shield_deploy_grid_cols": 4,
				"blacksmith_thor_shield_deploy_grid_rows": 4,
				"blacksmith_thor_shield_deploy_cell_width": 160.0,
				"blacksmith_thor_shield_deploy_cell_height": 160.0,
				"player_pos": player_pos,
				"player_paddle_size": PADDLE,
			}, visual_rect, false, player_pos, PADDLE, Vector2.ZERO)
			state.draw(self, Vector2.ZERO, {"blacksmith_thor_shield_stretch_texture": stretch})
			var collision: Dictionary = state.get_ball_collision_context({"player_pos": player_pos, "player_paddle_size": PADDLE})
			if bool(collision.get("blacksmith_thor_shield_active", false)):
				draw_rect(collision.get("blacksmith_thor_shield_rect", Rect2()), Color(1.0, 0.25, 0.25, 0.9), false, 2.0)
			else:
				draw_rect(Rect2(player_pos, PADDLE), Color(0.3, 0.8, 1.0, 0.9), false, 2.0)
			var metrics: Dictionary = state.call("_get_integrated_thor_shield_overlay_metrics", Vector2.ZERO)
			var hand: Variant = metrics.get("hand_anchor", null)
			if hand is Vector2 and ratio > 0.0:
				draw_circle(hand, 3.0, Color(0.2, 1.0, 0.4, 0.95))
			if font != null:
				draw_string(font, origin + Vector2(12.0, 24.0), str(sample["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.95, 0.92, 0.82))
				draw_string(font, origin + Vector2(12.0, 46.0), "ratio %.2f  frame %d" % [ratio, frame], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.70, 0.74, 0.82))


func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	call_deferred("_run")


func _snapshot(open: bool = false, swing_direction: int = 0) -> Dictionary:
	return {
		"up_just_pressed": open,
		"action_just_pressed": swing_direction != 0,
		"action_pressed": swing_direction != 0,
		"blacksmith_swing_direction": swing_direction,
	}


func _advance(state: Object, seconds: float) -> void:
	var config := {"paddle_width": PADDLE.x, "paddle_height": PADDLE.y, "player_skill_input_locked": false}
	var remaining := seconds
	while remaining > 0.0:
		var step: float = minf(1.0 / 60.0, remaining)
		state.update_input(step, _snapshot(), 1000, 75.0, Vector2(300.0, 700.0), config, {})
		remaining -= step


func _press(state: Object, input_snapshot: Dictionary) -> void:
	var config := {"paddle_width": PADDLE.x, "paddle_height": PADDLE.y, "player_skill_input_locked": false}
	state.update_input(0.0, input_snapshot, 1000, 75.0, Vector2(300.0, 700.0), config, {})


func _state_at(open_seconds: float, swing_direction: int = 0, swing_seconds: float = -1.0, close_seconds: float = -1.0) -> Object:
	var state: Object = ShieldState.new()
	_press(state, _snapshot(true))
	_advance(state, open_seconds)
	if swing_direction != 0 and swing_seconds >= 0.0:
		_press(state, _snapshot(false, swing_direction))
		_advance(state, swing_seconds)
	if close_seconds >= 0.0:
		_press(state, _snapshot(true))
		_advance(state, close_seconds)
	return state


func _run() -> void:
	var out_dir := ProjectSettings.globalize_path("res://.godot/codex_artifacts/blacksmith_thor_shield_pose")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-out="):
			out_dir = argument.trim_prefix("--capture-out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var samples: Array = [
		{"label": "raise 0.05s", "state": _state_at(0.05)},
		{"label": "raise 0.18s", "state": _state_at(0.18)},
		{"label": "unfold 0.32s", "state": _state_at(0.32)},
		{"label": "unfold 0.50s", "state": _state_at(0.50)},
		{"label": "guard", "state": _state_at(0.80)},
		{"label": "swing right windup 0.45s", "state": _state_at(0.80, 1, 0.45)},
		{"label": "swing right sweep 0.75s", "state": _state_at(0.80, 1, 0.75)},
		{"label": "swing right end 0.98s", "state": _state_at(0.80, 1, 0.98)},
		{"label": "swing relax 1.10s", "state": _state_at(0.80, 1, 1.10)},
		{"label": "swing left windup 0.45s", "state": _state_at(0.80, -1, 0.45)},
		{"label": "fold 0.20s", "state": _state_at(0.80, 0, -1.0, 0.20)},
		{"label": "fold 0.55s", "state": _state_at(0.80, 0, -1.0, 0.55)},
	]
	var rows: int = int(ceil(float(samples.size()) / float(COLS)))
	root.size = Vector2i(int(CELL.x * COLS), int(CELL.y * rows))
	var canvas := PoseCanvas.new()
	canvas.samples = samples
	canvas.renderer = PlayerRenderer.new()
	canvas.deploy_sheet = load(SpritePaths.BLACKSMITH_PLAYER_THOR_SHIELD_DEPLOY_SHEET_PATH)
	canvas.stretch = load(SpritePaths.BLACKSMITH_THOR_SHIELD_STRETCH_TEXTURE_PATH)
	root.add_child(canvas)
	for _i in range(6):
		await process_frame
	canvas.queue_redraw()
	for _i in range(4):
		await process_frame
	var image := root.get_texture().get_image()
	var path := out_dir.path_join("blacksmith_thor_shield_pose_capture.png")
	var err := image.save_png(path)
	print("blacksmith_thor_shield_pose_capture: saved %s size=%s err=%d driver=%s" % [path, str(image.get_size()), err, RenderingServer.get_current_rendering_driver_name()])
	canvas.queue_free()
	await process_frame
	if err != OK:
		quit(1)
		return
	print("blacksmith_thor_shield_pose_capture: ok")
	quit(0)
