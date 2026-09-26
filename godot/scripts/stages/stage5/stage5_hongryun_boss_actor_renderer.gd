extends RefCounted

const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const HitFlashVisual := preload("res://scripts/status/boss_hit_flash_visual.gd")
const ElectrocutionFieldHost := preload("res://scripts/effects/boss_electrocution_field_fx_host.gd")

# Lively frontal Hongryun (AutoSprite, 2026-09-26). Every take starts from the
# same front-step anchor in the same 512px camera, so her feet sit on
# SOURCE_GROUND_ANCHOR in every cell of every sheet. Drawing each cell with one
# scale and that one anchor keeps the body the same size across walk, idle,
# ball contact, fireball cast, dash and turn (no per-pose size jump).
const WALK_TEXTURE_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_walk_lively_v2_4x2.png"
const IDLE_TEXTURE_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_idle_lively_v2_4x2.png"
const HIT_TEXTURE_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_hit_lively_v2_4x2.png"
const ATTACK_TEXTURE_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_attack_lively_v2_4x2.png"
const DASH_RIGHT_TEXTURE_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_dash_right_lively_v2_4x2.png"
const DASH_LEFT_TEXTURE_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_dash_left_lively_v2_4x2.png"
const TURN_TEXTURE_PATH := "res://assets/sprites/stage5/stage5_hongryun_boss_turn_lively_v2_4x2.png"
const DRAGON_HEAD_TEXTURE_PATH := "res://assets/sprites/hud/stage5_hongryun_dragon_head_sheet_imagegen_v3_16f.png"
const POSE_KEYS := ["walk", "idle", "hit", "attack", "dash_right", "dash_left", "turn"]

const SHEET_COLS := 4
const SHEET_ROWS := 2
const FRAME_COUNT := SHEET_COLS * SHEET_ROWS
const SOURCE_CELL_SIZE := 512.0
const SOURCE_GROUND_ANCHOR := Vector2(256.0, 433.0)
# 512px cell -> 140 canvas px keeps the walking body about 97px tall, the same
# read as the previous 110px frontal sheet. The feet sit 5px lower than that
# sheet so the highest walk-bob frames keep the buns below the top scoreboard.
const CELL_DRAW_SIZE := 140.0
const VISUAL_CENTER_Y_OFFSET := 37.0
const FOOT_BELOW_CENTER := 54.0
const WALK_FRAME_INTERVAL_SEC := 0.10
const IDLE_FRAME_INTERVAL_SEC := 0.14
const HIT_FRAME_INTERVAL_SEC := 0.075
const ATTACK_FRAME_INTERVAL_SEC := 0.052
const DASH_FRAME_INTERVAL_SEC := 0.060
const TURN_FRAME_INTERVAL_SEC := 0.055
const TURN_DURATION_SEC := TURN_FRAME_INTERVAL_SEC * FRAME_COUNT
const TURN_HOLD_SEC := 0.08
const TURN_HOP_PX := 4.0
const DRAGON_HEAD_FRAME_COUNT := 16
const DRAGON_HEAD_FRAME_INTERVAL_SEC := 1.0 / 12.0
const FALLBACK_DRAW_SIZE := Vector2(110.0, 110.0)
const DRAGON_HEAD_DRAW_SIZE := Vector2(72.0, 32.0)
const GROUND_SHADOW_SIZE := Vector2(64.0, 8.0)
const GROUND_SHADOW_ABOVE_FEET := 5.0
const MOVING_THRESHOLD := 0.16
const MOVE_RELEASE_SEC := 0.12

var walk_texture: Texture2D = null
var idle_texture: Texture2D = null
var hit_texture: Texture2D = null
var attack_texture: Texture2D = null
var dash_texture: Texture2D = null
var dash_left_texture: Texture2D = null
var turn_texture: Texture2D = null
var dragon_head_texture: Texture2D = null
var textures_loaded := false
var _last_center_x := INF
var _facing := 1
var _pending_facing := 0
var _pending_facing_time := 0.0
var _turn_active := false
var _turn_time := 0.0
var _move_release_time := 0.0
var _is_moving := false
var _idle_time := 0.0
var _last_draw_msec := 0
var time_sec := 0.0
var status_overlay_renderer: Object = StatusEffectOverlayRenderer.new()
var _active_quality_scale := 1.0
var _prewarm_step_index := 0


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if textures_loaded:
		return true
	if _prewarm_step_index < POSE_KEYS.size():
		var key := str(POSE_KEYS[_prewarm_step_index])
		_set_pose_texture(key, ProjectResourceLoader.load_texture(_get_pose_texture_path(key)))
	elif _prewarm_step_index == POSE_KEYS.size():
		dragon_head_texture = ProjectResourceLoader.load_texture(DRAGON_HEAD_TEXTURE_PATH)
	else:
		textures_loaded = true
		_prewarm_step_index = 0
		return true
	_prewarm_step_index += 1
	return false


func reset() -> void:
	_last_center_x = INF
	_facing = 1
	_pending_facing = 0
	_pending_facing_time = 0.0
	_turn_active = false
	_turn_time = 0.0
	_move_release_time = 0.0
	_is_moving = false
	_idle_time = 0.0
	_last_draw_msec = 0


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null:
		return
	_ensure_textures()
	_active_quality_scale = BattleRenderQuality.effect_scale(context)
	var width := float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
	var fallback := Vector2(width * 0.5 - 50.0, WidthPolicy.get_boss_lane_y(width))
	var boss_pos: Vector2 = _as_vector2(context.get("boss_pos", fallback), fallback)
	var boss_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	var boss_hitbox_height: float = float(context.get("boss_hitbox_height", boss_size.y))
	var center := Vector2(
		boss_pos.x + boss_size.x * 0.5,
		boss_pos.y + boss_hitbox_height * 0.5 + VISUAL_CENTER_Y_OFFSET
	) + shake_offset
	var dt := _consume_draw_delta()
	_update_motion_state(dt, center.x, context)
	var pose := _select_pose(context)
	center += ElectricStunVisual.body_jitter(context)
	var ground := center + Vector2(0.0, FOOT_BELOW_CENTER)
	var feet := ground + Vector2(0.0, _get_turn_hop_offset() if str(pose.get("key", "")) == "turn" else 0.0)
	ElectrocutionFieldHost.drive_from_context(canvas, center, context)
	var inferno_active := bool(context.get("stage5_hongryun_inferno_active", false))
	var inferno_phase := int(context.get("stage5_hongryun_inferno_phase", 0))
	var hit_active := bool(context.get("boss_hit_active", false))

	if not bool(context.get("boss_soul_snapshot", false)):
		_draw_ground_shadow(canvas, ground - Vector2(0.0, GROUND_SHADOW_ABOVE_FEET), GROUND_SHADOW_SIZE)
	# 2026-05-18 사용자 보고: phase 2(trail)에서는 보스 옆 inferno overlay가
	# trail VFX(ball 따라감)와 분리되어 stuck처럼 보임. Phase 2 시각 강조는
	# trail_fx_host에 전적으로 위임하고, boss_actor는 charge phase(보스가
	# 공을 잡고 응축하는 시점)에만 inferno aura/dragon_head 오버레이를 그림.
	if inferno_active and inferno_phase == 1 and not bool(context.get("boss_soul_snapshot", false)):
		_draw_inferno_aura(canvas, center, inferno_phase)
	var flash_token: Variant = HitFlashVisual.begin_body_flash(canvas, context)
	var drawn := _draw_pose(canvas, pose, feet, ElectricStunVisual.body_modulate(context))
	if drawn and (hit_active or bool(context.get("stage5_hongryun_boss_throwing", false))):
		_draw_pose(canvas, pose, feet, Color(1.0, 0.24, 0.12, 0.28))
	if not drawn:
		_draw_fallback(canvas, center, FALLBACK_DRAW_SIZE, hit_active, inferno_active)
	HitFlashVisual.end_body_flash(canvas, flash_token)
	if inferno_active and inferno_phase == 1 and not bool(context.get("boss_soul_snapshot", false)):
		_draw_dragon_head(canvas, context, center)
	_draw_status_overlays(canvas, context, boss_pos, boss_size, boss_hitbox_height, shake_offset)


func get_asset_status() -> Dictionary:
	_ensure_textures()
	return {
		"stage5_hongryun_walk": walk_texture != null,
		"stage5_hongryun_idle": idle_texture != null,
		"stage5_hongryun_hit": hit_texture != null,
		"stage5_hongryun_attack": attack_texture != null,
		"stage5_hongryun_dash": dash_texture != null and dash_left_texture != null,
		"stage5_hongryun_dash_right": dash_texture != null,
		"stage5_hongryun_dash_left": dash_left_texture != null,
		"stage5_hongryun_turn": turn_texture != null,
		"stage5_hongryun_dragon_head": dragon_head_texture != null,
		"frame_count": FRAME_COUNT,
		"turn_frame_count": FRAME_COUNT,
		"turn_pose_visible": true,
		"dragon_head_frame_count": DRAGON_HEAD_FRAME_COUNT,
	}


func get_debug_selected_texture_paths(_context: Dictionary = {}) -> Dictionary:
	_ensure_textures()
	var paths := {}
	for key in POSE_KEYS:
		paths[str(key)] = _texture_path(_get_pose_texture(str(key)))
	# Legacy key kept for callers that only know one dash sheet.
	paths["dash"] = paths.get("dash_right", "")
	return paths


func get_debug_frame_geometry() -> Dictionary:
	_ensure_textures()
	var geometry := {
		"cell_draw_size": Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE),
		"source_ground_anchor": SOURCE_GROUND_ANCHOR,
		"foot_below_center": FOOT_BELOW_CENTER,
	}
	for key in POSE_KEYS:
		var pose_key := str(key)
		geometry["%s_source_rect" % pose_key] = _get_cell_rect(_get_pose_texture(pose_key), 0)
		geometry["%s_draw_size" % pose_key] = Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE)
	geometry["dash_source_rect"] = geometry.get("dash_right_source_rect", Rect2())
	geometry["dash_draw_size"] = geometry.get("dash_right_draw_size", Vector2.ZERO)
	return geometry


func _ensure_textures() -> void:
	if textures_loaded:
		return
	prewarm_assets()


func _select_pose(context: Dictionary) -> Dictionary:
	if bool(context.get("boss_dash_active", false)):
		var direction := int(context.get("boss_dash_direction", 0))
		if direction == 0:
			direction = _facing
		return {
			"key": "dash_left" if direction < 0 else "dash_right",
			"frame": _dash_frame(context),
		}
	if bool(context.get("stage5_hongryun_boss_throwing", false)):
		var progress := float(context.get("stage5_hongryun_boss_throw_progress", -1.0))
		var frame := int(floor(clampf(progress, 0.0, 0.999) * float(FRAME_COUNT))) if progress >= 0.0 else _time_frame(ATTACK_FRAME_INTERVAL_SEC)
		return {
			"key": "attack",
			"frame": clampi(frame, 0, FRAME_COUNT - 1),
		}
	if bool(context.get("boss_hit_active", false)):
		return {
			"key": "hit",
			"frame": int(context.get("boss_hit_frame", _time_frame(HIT_FRAME_INTERVAL_SEC))) % FRAME_COUNT,
		}
	if _turn_active:
		return {
			"key": "turn",
			"frame": clampi(int(floor(_turn_time / TURN_FRAME_INTERVAL_SEC)), 0, FRAME_COUNT - 1),
		}
	if _is_moving:
		return {
			"key": "walk",
			"frame": int(context.get("boss_sprite_frame", _time_frame(WALK_FRAME_INTERVAL_SEC))) % FRAME_COUNT,
		}
	return {
		"key": "idle",
		"frame": int(floor(_idle_time / IDLE_FRAME_INTERVAL_SEC)) % FRAME_COUNT,
	}


func _dash_frame(context: Dictionary) -> int:
	# The shared AI publishes a continuous progress; its 4-step boss_dash_frame
	# would only ever reach the first half of the 8-cell sheet.
	if context.has("boss_dash_progress"):
		var progress := clampf(float(context.get("boss_dash_progress", 0.0)), 0.0, 0.999)
		return clampi(int(floor(progress * float(FRAME_COUNT))), 0, FRAME_COUNT - 1)
	return int(context.get("boss_dash_frame", _time_frame(DASH_FRAME_INTERVAL_SEC))) % FRAME_COUNT


func _draw_pose(canvas: CanvasItem, pose: Dictionary, feet: Vector2, modulate: Color) -> bool:
	var texture := _get_pose_texture(str(pose.get("key", "walk")))
	if texture == null:
		return false
	var source_rect := _get_cell_rect(texture, clampi(int(pose.get("frame", 0)), 0, FRAME_COUNT - 1))
	if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0:
		return false
	var scale := CELL_DRAW_SIZE / SOURCE_CELL_SIZE
	var target_rect := Rect2(feet - SOURCE_GROUND_ANCHOR * scale, Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE))
	canvas.draw_texture_rect_region(texture, target_rect, source_rect, modulate, false, true)
	return true


func _get_pose_texture(key: String) -> Texture2D:
	match key:
		"idle":
			return idle_texture
		"hit":
			return hit_texture
		"attack":
			return attack_texture
		"dash", "dash_right":
			return dash_texture
		"dash_left":
			return dash_left_texture
		"turn":
			return turn_texture
	return walk_texture


func _get_pose_texture_path(key: String) -> String:
	match key:
		"idle":
			return IDLE_TEXTURE_PATH
		"hit":
			return HIT_TEXTURE_PATH
		"attack":
			return ATTACK_TEXTURE_PATH
		"dash_right":
			return DASH_RIGHT_TEXTURE_PATH
		"dash_left":
			return DASH_LEFT_TEXTURE_PATH
		"turn":
			return TURN_TEXTURE_PATH
	return WALK_TEXTURE_PATH


func _set_pose_texture(key: String, texture: Texture2D) -> void:
	match key:
		"idle":
			idle_texture = texture
		"hit":
			hit_texture = texture
		"attack":
			attack_texture = texture
		"dash_right":
			dash_texture = texture
		"dash_left":
			dash_left_texture = texture
		"turn":
			turn_texture = texture
		_:
			walk_texture = texture


func _get_cell_rect(texture: Texture2D, frame: int) -> Rect2:
	if texture == null:
		return Rect2()
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return Rect2()
	var cell_size := Vector2(texture_size.x / float(SHEET_COLS), texture_size.y / float(SHEET_ROWS))
	var frame_idx := clampi(frame, 0, FRAME_COUNT - 1)
	@warning_ignore("integer_division")
	var row := int(frame_idx / SHEET_COLS)
	return Rect2(Vector2(float(frame_idx % SHEET_COLS) * cell_size.x, float(row) * cell_size.y), cell_size)


func _texture_path(texture: Texture2D) -> String:
	if texture == null:
		return ""
	return str(texture.resource_path)


func _draw_dragon_head(canvas: CanvasItem, context: Dictionary, boss_center: Vector2) -> void:
	if dragon_head_texture == null:
		canvas.draw_arc(boss_center + Vector2(0.0, -78.0), 44.0, 0.0, TAU, 48, Color(1.0, 0.12, 0.03, 0.72), 3.0, true)
		return
	var texture_size := dragon_head_texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var elapsed := float(context.get("stage5_hongryun_inferno_trail_elapsed_sec", time_sec))
	var frame := int(floor(elapsed / DRAGON_HEAD_FRAME_INTERVAL_SEC)) % DRAGON_HEAD_FRAME_COUNT
	var cell_w := texture_size.x / float(DRAGON_HEAD_FRAME_COUNT)
	var source_rect := Rect2(float(frame) * cell_w, 0.0, cell_w, texture_size.y)
	var pulse := 1.0 + sin(time_sec * 9.0) * 0.05
	var draw_size := DRAGON_HEAD_DRAW_SIZE * pulse
	var center := boss_center + Vector2(0.0, -64.0)
	var target_rect := Rect2(center - draw_size * 0.5, draw_size)
	if _facing < 0:
		_draw_flipped_texture_region(canvas, dragon_head_texture, source_rect, target_rect, Color(1.0, 0.48, 0.24, 0.92))
	else:
		canvas.draw_texture_rect_region(dragon_head_texture, target_rect, source_rect, Color(1.0, 0.48, 0.24, 0.92), false, true)


func _draw_inferno_aura(canvas: CanvasItem, center: Vector2, inferno_phase: int) -> void:
	var pulse := 0.5 + 0.5 * sin(time_sec * (8.0 if inferno_phase == 1 else 4.0))
	var radius := 74.0 + pulse * (18.0 if inferno_phase == 1 else 10.0)
	canvas.draw_circle(center + Vector2(0.0, 3.0), radius, Color(1.0, 0.08, 0.02, 0.12))
	canvas.draw_arc(center, radius * 0.82, time_sec * 2.0, time_sec * 2.0 + PI * 1.2, 48, Color(1.0, 0.46, 0.13, 0.42), 2.0, true)


func _draw_ground_shadow(canvas: CanvasItem, center: Vector2, size: Vector2) -> void:
	var points := PackedVector2Array()
	var segment_count := 18 if _active_quality_scale > 0.6 else 12
	for idx in range(segment_count):
		var angle := TAU * float(idx) / float(segment_count)
		points.append(center + Vector2(cos(angle) * size.x, sin(angle) * size.y))
	canvas.draw_colored_polygon(points, Color(0.0, 0.0, 0.0, 0.24))


func _draw_fallback(canvas: CanvasItem, center: Vector2, draw_size: Vector2, hit_active: bool, inferno_active: bool) -> void:
	var body_color := Color(0.62, 0.11, 0.07, 1.0) if inferno_active else Color(0.36, 0.11, 0.08, 1.0)
	if hit_active:
		body_color = Color(0.92, 0.22, 0.08, 1.0)
	var body := PackedVector2Array([
		center + Vector2(-draw_size.x * 0.28, -draw_size.y * 0.24),
		center + Vector2(draw_size.x * 0.26, -draw_size.y * 0.24),
		center + Vector2(draw_size.x * 0.36, draw_size.y * 0.22),
		center + Vector2(draw_size.x * 0.14, draw_size.y * 0.42),
		center + Vector2(-draw_size.x * 0.18, draw_size.y * 0.40),
		center + Vector2(-draw_size.x * 0.38, draw_size.y * 0.22),
	])
	canvas.draw_colored_polygon(body, body_color)
	canvas.draw_polyline(body, Color(1.0, 0.56, 0.18, 0.72), 2.0, true)
	canvas.draw_circle(center + Vector2(0.0, -draw_size.y * 0.36), 18.0, Color(0.85, 0.52, 0.36, 1.0))
	canvas.draw_line(center + Vector2(-10.0, -draw_size.y * 0.36), center + Vector2(-3.0, -draw_size.y * 0.37), Color(1.0, 0.92, 0.22, 0.9), 2.0, true)
	canvas.draw_line(center + Vector2(3.0, -draw_size.y * 0.37), center + Vector2(10.0, -draw_size.y * 0.36), Color(1.0, 0.92, 0.22, 0.9), 2.0, true)


func _draw_status_overlays(
	canvas: CanvasItem,
	context: Dictionary,
	boss_pos: Vector2,
	boss_size: Vector2,
	boss_hitbox_height: float,
	shake_offset: Vector2
) -> void:
	if status_overlay_renderer != null and status_overlay_renderer.has_method("draw_boss_status_overlays"):
		status_overlay_renderer.draw_boss_status_overlays(canvas, context, boss_pos, boss_size, boss_hitbox_height, shake_offset)
	elif status_overlay_renderer != null and status_overlay_renderer.has_method("draw_boss_cooldown_pause_marker"):
		status_overlay_renderer.draw_boss_cooldown_pause_marker(canvas, context, boss_pos, boss_size, boss_hitbox_height, shake_offset)


func _update_motion_state(delta: float, center_x: float, context: Dictionary) -> void:
	if _last_center_x == INF:
		_last_center_x = center_x
	var dx := center_x - _last_center_x
	_last_center_x = center_x
	var moving_now := absf(dx) > MOVING_THRESHOLD or bool(context.get("boss_is_walking", false))
	# A direction change inside a dash, cast or ball contact is hidden by that
	# pose, so it re-faces silently instead of queueing a late twirl.
	var busy := (
		bool(context.get("boss_dash_active", false))
		or bool(context.get("stage5_hongryun_boss_throwing", false))
		or bool(context.get("boss_hit_active", false))
	)
	if busy:
		_turn_active = false
		_turn_time = 0.0
	if moving_now:
		_move_release_time = MOVE_RELEASE_SEC
		var requested := -1 if dx < -MOVING_THRESHOLD else (1 if dx > MOVING_THRESHOLD else int(context.get("boss_facing", _facing)))
		_update_requested_facing(delta, requested, busy)
	else:
		_move_release_time = maxf(0.0, _move_release_time - delta)
	_is_moving = moving_now or _move_release_time > 0.0
	_idle_time = 0.0 if _is_moving else _idle_time + delta
	if _turn_active:
		_turn_time += delta
		if _turn_time >= TURN_DURATION_SEC:
			_turn_active = false
			_turn_time = 0.0


func _update_requested_facing(delta: float, requested: int, busy: bool) -> void:
	if requested == 0 or requested == _facing or _turn_active:
		_pending_facing = 0
		_pending_facing_time = 0.0
		return
	if busy:
		_facing = requested
		_pending_facing = 0
		_pending_facing_time = 0.0
		return
	if _pending_facing != requested:
		_pending_facing = requested
		_pending_facing_time = 0.0
	_pending_facing_time += delta
	if _pending_facing_time >= TURN_HOLD_SEC:
		_facing = requested
		_turn_active = turn_texture != null
		_turn_time = 0.0
		_pending_facing = 0
		_pending_facing_time = 0.0


func _get_turn_hop_offset() -> float:
	if not _turn_active or TURN_DURATION_SEC <= 0.0:
		return 0.0
	var progress: float = clampf(_turn_time / TURN_DURATION_SEC, 0.0, 1.0)
	return -TURN_HOP_PX * sin(PI * progress)


func _consume_draw_delta() -> float:
	var now := Time.get_ticks_msec()
	if _last_draw_msec <= 0:
		_last_draw_msec = now
		time_sec += 1.0 / 60.0
		return 1.0 / 60.0
	var delta := clampf(float(now - _last_draw_msec) / 1000.0, 0.0, 0.1)
	_last_draw_msec = now
	time_sec += delta
	return delta


func _time_frame(interval_sec: float) -> int:
	return int(floor(time_sec / maxf(0.001, interval_sec)))


func _draw_flipped_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	source_rect: Rect2,
	target_rect: Rect2,
	modulate: Color
) -> void:
	var texture_size := texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var points := PackedVector2Array([
		target_rect.position,
		Vector2(target_rect.end.x, target_rect.position.y),
		target_rect.end,
		Vector2(target_rect.position.x, target_rect.end.y),
	])
	var uv_min := Vector2(source_rect.position.x / texture_size.x, source_rect.position.y / texture_size.y)
	var uv_max := Vector2(source_rect.end.x / texture_size.x, source_rect.end.y / texture_size.y)
	var uvs := PackedVector2Array([
		Vector2(uv_max.x, uv_min.y),
		Vector2(uv_min.x, uv_min.y),
		Vector2(uv_min.x, uv_max.y),
		Vector2(uv_max.x, uv_max.y),
	])
	var colors := PackedColorArray([modulate, modulate, modulate, modulate])
	canvas.draw_polygon(points, colors, uvs, texture)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
