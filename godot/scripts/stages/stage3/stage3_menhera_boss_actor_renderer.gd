extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const HitFlashVisual := preload("res://scripts/status/boss_hit_flash_visual.gd")
const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")
const ElectrocutionFieldHost := preload("res://scripts/effects/boss_electrocution_field_fx_host.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

# Hwanmyo Yeonmyo high-frame sheets (AutoSprite, 2026-09-27). Every take was
# rendered from the "Front Step Anchor" pose in the same 512px camera; the
# packing tool (godot/tools/prepare_stage3_yeonmyo_highframe_sprites.py) keeps
# every distinct native frame of the span the accepted 8-cell sheet played,
# moves the few takes framed off that camera onto its ground line, and scales
# each camera frame to a 320px cell. Drawing every cell with one scale and one
# feet anchor keeps the body the same size across every pose, and hops or dips
# in the take stay real instead of being pinned to a per-frame alpha box.
const WALK_RIGHT_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_walk_right_highframe_v1_4x6.png"
const WALK_LEFT_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_walk_left_highframe_v1_4x6.png"
const IDLE_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_idle_highframe_v1_3x5.png"
const TEARFALL_CAST_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_tearfall_cast_highframe_v1_6x7.png"
const CURSE_CHEST_THROW_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_curse_chest_throw_highframe_v1_5x7.png"
const ATTACK_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_attack_highframe_v1_4x7.png"
const DASH_RIGHT_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_dash_right_highframe_v1_5x5.png"
const DASH_LEFT_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_dash_left_highframe_v1_4x7.png"
const TURN_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_turn_highframe_v1_4x5.png"
const STUN_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_stun_highframe_v1_6x8.png"
const VICTORY_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_victory_highframe_v1_6x8.png"
const DEFEAT_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_defeat_highframe_v1_4x6.png"
const DEFEAT_SLUMP_TEXTURE_PATH := "res://assets/sprites/stage3/yeonmyo/stage3_yeonmyo_defeat_slump_highframe_v1_4x4.png"
const PREWARM_TEXTURE_KEYS := [
	"walk_right", "walk_left", "idle", "tearfall_cast", "curse_chest_throw", "attack",
	"dash_right", "dash_left", "turn", "stun", "victory", "defeat", "defeat_slump",
]

# Declared atlas grids (columns, rows, frames), from
# docs/art_candidates/yeonmyo_highframe_20260927/yeonmyo_highframe_runtime_manifest_v1.json.
# Cells run left to right, top to bottom; trailing cells may be empty.
const MOTION_GRIDS := {
	"walk_right": Vector3i(4, 6, 23),
	"walk_left": Vector3i(4, 6, 24),
	"idle": Vector3i(3, 5, 14),
	"tearfall_cast": Vector3i(6, 7, 41),
	"curse_chest_throw": Vector3i(5, 7, 33),
	"attack": Vector3i(4, 7, 27),
	"dash_right": Vector3i(5, 5, 25),
	"dash_left": Vector3i(4, 7, 27),
	"turn": Vector3i(4, 5, 20),
	"stun": Vector3i(6, 8, 47),
	"victory": Vector3i(6, 8, 48),
	"defeat": Vector3i(4, 6, 21),
	"defeat_slump": Vector3i(4, 4, 16),
}
# Progress segments pinned to gameplay moments, as [progress, first cell] pairs
# (manifest "segments"). Ball contact: the giant seal paw builds over the shared
# steps 0-3, its fully grown frame is the contact apex held for all of step 4,
# and the recovery plays over steps 5-7. Curse Chest: she holds the chest until
# half progress (0.3 s), swings and throws until the chest has left her paws,
# and the first empty-paw cell lands at 5/6 progress, the 0.5 s wind-up expiry
# where Stage3CurseChestState releases the projectile.
const ATTACK_APEX_CELL := 17
const ATTACK_RECOVER_CELL := 18
const CURSE_CHEST_THROW_SWING_CELL := 16
const CURSE_CHEST_THROW_RELEASE_CELL := 27
const CURSE_CHEST_THROW_RELEASE_PROGRESS := 5.0 / 6.0
const MOTION_SEGMENTS := {
	"attack": [[0.0, 0], [0.5, ATTACK_APEX_CELL], [0.625, ATTACK_RECOVER_CELL]],
	"curse_chest_throw": [[0.0, 0], [0.5, CURSE_CHEST_THROW_SWING_CELL], [CURSE_CHEST_THROW_RELEASE_PROGRESS, CURSE_CHEST_THROW_RELEASE_CELL]],
}
# Every cell is the 512px AutoSprite camera scaled to 320px, so the planted foot
# of the front-step anchor, (256, 420) in that camera, fits every sheet.
const SOURCE_CELL_SIZE := 320.0
const SOURCE_GROUND_ANCHOR := Vector2(160.0, 262.5)
# One camera cell -> 137 canvas px is the accepted body scale (the walk sheet's
# 329px alpha box drawn 88px tall), with the feet 44px below the visual centre.
const CELL_DRAW_SIZE := 137.0
# The body sits 10px lower than the accepted 8-cell placement (centre offset 31):
# the top scoreboard covers the centre lane down to boss_pos.y + 13, which hid
# the crown at every walk hop. Psycho-ball trails keep their recorded centres
# (OVERDRIVE_TRAIL_CENTER_Y_OFFSET) and are shifted by the same amount.
const VISUAL_CENTER_Y_OFFSET := 41.0
const OVERDRIVE_TRAIL_CENTER_Y_OFFSET := 31.0
const FOOT_BELOW_CENTER := 44.0
# The accepted walk ran the shared 8-step clock (0.10 s) across two stride
# cycles of the take, so one stride cycle lasts 0.40 s.
const WALK_CYCLE_SEC := 0.40
# One breath and one double sway at the speed AutoSprite rendered them (24 fps).
const IDLE_CYCLE_SEC := 26.0 / 24.0
const STUN_CYCLE_SEC := 49.0 / 24.0
# Ball contact follows the shared animation state's 8 steps of 0.075 s.
const HIT_STEP_COUNT := 8
const HIT_STEP_SEC := 0.075
# Used only when a dash publishes no progress.
const DASH_FALLBACK_CYCLE_SEC := 0.56
# The accepted turn played 7 cells of 0.055 s after a 0.08 s direction hold.
const TURN_DURATION_SEC := 0.385
const TURN_HOLD_SEC := 0.08
const TURN_HOP_PX := 1.6
const MOVING_THRESHOLD := 0.12
const MOVE_RELEASE_SEC := 0.12
# Result reactions keep the accepted 8-cell pace: six native frames per shared
# 0.18 s result step. Winning a point plays the whole ring burst once (it ends
# inside the 1.75 s scoreboard). Losing a point droops the talismans and she
# stays standing; only the match-end loot phase, which outlasts the scoreboard,
# reaches MATCH_DEFEAT_SLUMP_DELAY_SEC and sits her down.
const VICTORY_ONCE_SEC := 1.47
const DEFEAT_ONCE_SEC := 0.66
const DEFEAT_SLUMP_SEC := 0.54
const MATCH_DEFEAT_SLUMP_DELAY_SEC := ScoreboardState.SCOREBOARD_TOTAL_DURATION + 0.05
const DEFAULT_DRAW_SIZE := Vector2(176.0, 88.0)
const GROUND_SHADOW_SEGMENTS := 18
const GROUND_SHADOW_SEGMENTS_LOD := 12
const GROUND_SHADOW_SEGMENTS_SEVERE_LOD := 10
const READY_AURA_OUTER_SEGMENTS := 40
const READY_AURA_OUTER_SEGMENTS_LOD := 26
const READY_AURA_OUTER_SEGMENTS_SEVERE_LOD := 18
const READY_AURA_INNER_SEGMENTS := 36
const READY_AURA_INNER_SEGMENTS_LOD := 24
const READY_AURA_INNER_SEGMENTS_SEVERE_LOD := 16
const MAX_RENDERED_OVERDRIVE_TRAILS_LOD := 2
const MAX_RENDERED_OVERDRIVE_TRAILS_SEVERE_LOD := 1

var _textures := {}
var _loading_cursor := LoadingCursor.new()
var _assets_prewarmed := false
var _prewarm_step_index := 0
var _last_center_x := INF
var _facing := 1
var _pending_facing := 0
var _pending_facing_time := 0.0
var _turn_active := false
var _turn_time := 0.0
var _turn_target_facing := 1
var _move_release_time := 0.0
var _is_moving := false
var _walk_time := 0.0
var _idle_time := 0.0
var _hit_step_seen := -1
var _hit_step_time := 0.0
var _stun_time := 0.0
var _result_key := ""
var _result_time := 0.0
var _dash_time := 0.0
var _last_draw_msec := 0
var status_overlay_renderer: Object = StatusEffectOverlayRenderer.new()
var _active_quality_scale: float = 1.0


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if _assets_prewarmed:
		return true
	if _prewarm_step_index < PREWARM_TEXTURE_KEYS.size():
		var key := str(PREWARM_TEXTURE_KEYS[_prewarm_step_index])
		var path := _get_texture_path(key)
		if LoadingCursor.slicing_enabled():
			if not _loading_cursor.texture_step(path, true):
				return false
			_textures[key] = _loading_cursor.texture(path)
		else:
			_get_texture(key)
		_prewarm_step_index += 1
		if _prewarm_step_index < PREWARM_TEXTURE_KEYS.size():
			return false
	_assets_prewarmed = true
	_prewarm_step_index = 0
	return true


func get_prewarm_debug_label() -> String:
	return _loading_cursor.detail


func reset() -> void:
	_last_center_x = INF
	_facing = 1
	_pending_facing = 0
	_pending_facing_time = 0.0
	_turn_active = false
	_turn_time = 0.0
	_turn_target_facing = 1
	_move_release_time = 0.0
	_is_moving = false
	_walk_time = 0.0
	_idle_time = 0.0
	_hit_step_seen = -1
	_hit_step_time = 0.0
	_stun_time = 0.0
	_result_key = ""
	_result_time = 0.0
	_dash_time = 0.0
	_last_draw_msec = 0


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null:
		return
	_active_quality_scale = _get_actor_quality_scale(context)
	if not _assets_prewarmed:
		prewarm_assets_step()
		return
	var boss_pos: Vector2 = _as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
	var boss_paddle_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2(110.0, 40.0)), Vector2(110.0, 40.0))
	var boss_hitbox_height: float = float(context.get("boss_hitbox_height", boss_paddle_size.y))
	var center := Vector2(
		boss_pos.x + boss_paddle_size.x * 0.5 + shake_offset.x,
		boss_pos.y + boss_hitbox_height * 0.5 + VISUAL_CENTER_Y_OFFSET + shake_offset.y
	)
	var dt: float = _consume_draw_delta()
	_update_motion_state(dt, center.x, context)

	var pose: Dictionary = _select_pose(context)
	center += ElectricStunVisual.body_jitter(context)
	var feet := center + Vector2(0.0, FOOT_BELOW_CENTER + (_get_turn_hop_offset() if str(pose.get("key", "")) == "turn" else 0.0))
	ElectrocutionFieldHost.drive_from_context(canvas, center, context)
	var red_ratio: float = clamp(float(context.get("stage3_boss_red_ratio", 0.0)), 0.0, 1.0)
	var ready_glow: bool = bool(context.get("stage3_boss_special_ready", false))
	var overdrive_active: bool = bool(context.get("stage3_emotional_overdrive_active", false))

	_draw_overdrive_trails(canvas, context, pose)
	if not bool(context.get("boss_soul_snapshot", false)):
		_draw_ground_shadow(canvas, center + Vector2(0.0, 36.0), Vector2(72.0, 11.0))
	if ready_glow or overdrive_active:
		_draw_ready_aura(canvas, center, DEFAULT_DRAW_SIZE, overdrive_active)

	var flash_token: Variant = HitFlashVisual.begin_body_flash(canvas, context)
	var drawn: bool = _draw_pose(canvas, pose, feet, ElectricStunVisual.body_modulate(context), BossEnragedVisual.glow_modulate(context))
	if drawn and red_ratio > 0.0:
		_draw_pose(canvas, pose, feet, Color(1.0, 0.08, 0.16, 0.12 + red_ratio * 0.45))
	if not drawn:
		_draw_fallback(canvas, center, DEFAULT_DRAW_SIZE, red_ratio)
	HitFlashVisual.end_body_flash(canvas, flash_token)
	_draw_status_overlays(canvas, context, boss_pos, boss_paddle_size, boss_hitbox_height, shake_offset)


# Priority: defeat > victory > stun > dash > Curse Chest > Tear Shower > ball
# contact > turn > walk > idle.
func _select_pose(context: Dictionary) -> Dictionary:
	if bool(context.get("boss_defeat_active", false)):
		return _defeat_pose(_result_elapsed(context))
	if bool(context.get("boss_victory_active", false)):
		return {"key": "victory", "frame": _once_cell("victory", _result_elapsed(context) / VICTORY_ONCE_SEC)}
	if _is_stunned(context):
		return {"key": "stun", "frame": _loop_cell("stun", _stun_time, STUN_CYCLE_SEC)}
	if bool(context.get("boss_dash_active", false)):
		var dash_direction: int = int(context.get("boss_dash_direction", 0))
		if dash_direction == 0:
			dash_direction = _facing
		var dash_key := "dash_left" if dash_direction < 0 else "dash_right"
		return {"key": dash_key, "frame": _dash_frame(dash_key, context)}
	if bool(context.get("stage3_curse_chest_throw_anim_active", false)):
		var throw_progress: float = clamp(float(context.get("stage3_curse_chest_throw_anim_progress", 0.0)), 0.0, 1.0)
		return {"key": "curse_chest_throw", "frame": _segmented_cell("curse_chest_throw", throw_progress)}
	if bool(context.get("stage3_tear_shower_cast_active", false)):
		var cast_progress: float = clamp(float(context.get("stage3_tear_shower_cast_progress", 0.0)), 0.0, 1.0)
		return {"key": "tearfall_cast", "frame": _once_cell("tearfall_cast", cast_progress)}
	if bool(context.get("boss_hit_active", false)):
		return {"key": "attack", "frame": _segmented_cell("attack", _hit_progress(context))}
	if _turn_active:
		return {"key": "turn", "frame": _once_cell("turn", _turn_time / TURN_DURATION_SEC)}
	if _is_moving:
		var walk_key := "walk_left" if _facing < 0 else "walk_right"
		return {"key": walk_key, "frame": _loop_cell(walk_key, _walk_time, WALK_CYCLE_SEC)}
	return {"key": "idle", "frame": _loop_cell("idle", _idle_time, IDLE_CYCLE_SEC)}


# The result state's own clock wins when it is published; otherwise this
# renderer's clock, restarted whenever a result begins, stands in.
func _result_elapsed(context: Dictionary) -> float:
	return maxf(0.0, float(context.get("boss_result_elapsed", _result_time)))


func _defeat_pose(elapsed: float) -> Dictionary:
	if elapsed < MATCH_DEFEAT_SLUMP_DELAY_SEC:
		return {"key": "defeat", "frame": _once_cell("defeat", elapsed / DEFEAT_ONCE_SEC)}
	return {"key": "defeat_slump", "frame": _once_cell("defeat_slump", (elapsed - MATCH_DEFEAT_SLUMP_DELAY_SEC) / DEFEAT_SLUMP_SEC)}


# Ball contact runs on the shared state's steps, which can start mid-way for an
# anticipated strike; inside each step this renderer's clock fills the cells.
func _hit_progress(context: Dictionary) -> float:
	if context.has("boss_hit_progress"):
		return float(context.get("boss_hit_progress", 0.0))
	var steps := maxi(1, int(context.get("boss_hit_frame_count", HIT_STEP_COUNT)))
	var step_sec := maxf(0.001, float(context.get("boss_hit_frame_speed", HIT_STEP_SEC)))
	var within := clampf(_hit_step_time / step_sec, 0.0, 0.999)
	return (float(int(context.get("boss_hit_frame", 0))) + within) / float(steps)


# Every stun source (central status, Ragnarok, shrapnel armor, grenade) raises
# active_item_boss_stun_active; the other keys keep replay snapshots honest.
func _is_stunned(context: Dictionary) -> bool:
	return (
		bool(context.get("active_item_boss_stun_active", false))
		or bool(context.get("status_boss_stun_active", false))
		or bool(context.get("ragnarok_hammer_boss_stun_active", false))
		or ElectricStunVisual.is_active(context)
	)


func _dash_frame(key: String, context: Dictionary) -> int:
	# The shared AI publishes a continuous progress; its 4-step boss_dash_frame
	# would skip most of the sheet.
	if context.has("boss_dash_progress"):
		return _once_cell(key, float(context.get("boss_dash_progress", 0.0)))
	return _loop_cell(key, _dash_time, DASH_FALLBACK_CYCLE_SEC)


func _frame_count(key: String) -> int:
	var grid: Vector3i = MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
	return maxi(1, grid.z)


func _once_cell(key: String, progress: float) -> int:
	var count := _frame_count(key)
	return clampi(int(floor(clampf(progress, 0.0, 1.0) * float(count))), 0, count - 1)


func _loop_cell(key: String, elapsed: float, cycle_sec: float) -> int:
	var count := _frame_count(key)
	return int(floor(maxf(0.0, elapsed) / cycle_sec * float(count))) % count


func _segmented_cell(key: String, progress: float) -> int:
	var segments: Array = MOTION_SEGMENTS.get(key, [])
	var count := _frame_count(key)
	if segments.is_empty():
		return _once_cell(key, progress)
	var p := clampf(progress, 0.0, 1.0)
	for index in range(segments.size() - 1, -1, -1):
		var segment: Array = segments[index]
		var start_progress := float(segment[0])
		if p < start_progress:
			continue
		var first_cell := int(segment[1])
		var end_progress := 1.0
		var end_cell := count
		if index + 1 < segments.size():
			var following: Array = segments[index + 1]
			end_progress = float(following[0])
			end_cell = int(following[1])
		var t := (p - start_progress) / maxf(0.0001, end_progress - start_progress)
		return clampi(first_cell + int(floor(t * float(end_cell - first_cell))), first_cell, maxi(first_cell, end_cell - 1))
	return 0


func _draw_pose(canvas: CanvasItem, pose: Dictionary, feet: Vector2, modulate: Color, enraged_glow: Color = Color(1.0, 1.0, 1.0, 0.0)) -> bool:
	var key: String = str(pose.get("key", "walk_right"))
	var texture: Texture2D = _get_texture(key)
	if texture == null:
		return false
	var source_rect: Rect2 = _get_cell_rect(texture, key, int(pose.get("frame", 0)))
	if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0:
		return false
	var scale := CELL_DRAW_SIZE / SOURCE_CELL_SIZE
	var target_rect := Rect2(feet - SOURCE_GROUND_ANCHOR * scale, Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE))
	BossEnragedVisual.draw_body_region(canvas, enraged_glow, texture, target_rect, source_rect, modulate)
	return true


func _get_cell_rect(texture: Texture2D, key: String, frame: int) -> Rect2:
	if texture == null:
		return Rect2()
	var texture_size := texture.get_size()
	var grid: Vector3i = MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
	if texture_size.x <= 0.0 or texture_size.y <= 0.0 or grid.x <= 0 or grid.y <= 0:
		return Rect2()
	var cell_size := Vector2(texture_size.x / float(grid.x), texture_size.y / float(grid.y))
	var frame_idx := clampi(frame, 0, maxi(1, grid.z) - 1)
	@warning_ignore("integer_division")
	var row := int(frame_idx / grid.x)
	return Rect2(Vector2(float(frame_idx % grid.x) * cell_size.x, float(row) * cell_size.y), cell_size)


func _draw_overdrive_trails(canvas: CanvasItem, context: Dictionary, pose: Dictionary) -> void:
	var trails: Array = _as_array(context.get("stage3_overdrive_trails", []))
	if trails.is_empty():
		return
	var render_limit: int = trails.size()
	if _is_severe_lod_active():
		render_limit = min(trails.size(), MAX_RENDERED_OVERDRIVE_TRAILS_SEVERE_LOD)
	elif _is_lod_active():
		render_limit = min(trails.size(), MAX_RENDERED_OVERDRIVE_TRAILS_LOD)
	var start_index: int = max(0, trails.size() - render_limit)
	for idx in range(trails.size() - 1, start_index - 1, -1):
		var trail: Dictionary = trails[idx] if trails[idx] is Dictionary else {}
		var alpha: float = clamp(float(trail.get("alpha", 0.0)), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var trail_center: Vector2 = _as_vector2(trail.get("center", Vector2.ZERO), Vector2.ZERO)
		_draw_pose(canvas, pose, _overdrive_trail_feet(trail_center), Color(1.0, 0.55, 0.86, alpha))


# Stage3PsychoballState records trail centres with the accepted 31px offset.
func _overdrive_trail_feet(trail_center: Vector2) -> Vector2:
	return trail_center + Vector2(0.0, VISUAL_CENTER_Y_OFFSET - OVERDRIVE_TRAIL_CENTER_Y_OFFSET + FOOT_BELOW_CENTER)


func _draw_ground_shadow(canvas: CanvasItem, center: Vector2, size: Vector2) -> void:
	var points := PackedVector2Array()
	var segment_count: int = _get_lod_count(GROUND_SHADOW_SEGMENTS, GROUND_SHADOW_SEGMENTS_LOD, GROUND_SHADOW_SEGMENTS_SEVERE_LOD)
	for idx in range(segment_count):
		var angle := TAU * float(idx) / float(segment_count)
		points.append(center + Vector2(cos(angle) * size.x * 0.5, sin(angle) * size.y * 0.5))
	canvas.draw_colored_polygon(points, Color(0.10, 0.03, 0.08, 0.26))


func _draw_ready_aura(canvas: CanvasItem, center: Vector2, draw_size: Vector2, overdrive_active: bool) -> void:
	var now: float = float(Time.get_ticks_msec())
	var pulse: float = 0.5 + 0.5 * sin(now * 0.014)
	var color := Color(1.0, 0.22, 0.58, 0.18 + pulse * 0.10)
	if overdrive_active:
		color = Color(0.78, 0.10, 1.0, 0.22 + pulse * 0.12)
	var radius: float = max(draw_size.x, draw_size.y) * (0.42 + pulse * 0.04)
	canvas.draw_arc(center, radius, 0.0, TAU, _get_lod_count(READY_AURA_OUTER_SEGMENTS, READY_AURA_OUTER_SEGMENTS_LOD, READY_AURA_OUTER_SEGMENTS_SEVERE_LOD), color, 3.0, true)
	if not _is_severe_lod_active():
		canvas.draw_arc(center, radius * 0.72, 0.3, TAU + 0.3, _get_lod_count(READY_AURA_INNER_SEGMENTS, READY_AURA_INNER_SEGMENTS_LOD, READY_AURA_INNER_SEGMENTS_SEVERE_LOD), Color(1.0, 0.82, 1.0, color.a * 0.72), 1.5, true)


func _draw_fallback(canvas: CanvasItem, center: Vector2, draw_size: Vector2, red_ratio: float) -> void:
	var rect := Rect2(center - draw_size * 0.5, draw_size)
	canvas.draw_rect(rect, Color(0.50 + red_ratio * 0.35, 0.10, 0.26, 0.95))
	canvas.draw_rect(rect, Color(1.0, 0.62, 0.84, 0.85), false, 2.0)
	canvas.draw_circle(center + Vector2(-18.0, -8.0), 7.0, Color(1.0, 0.70, 0.86, 1.0))
	canvas.draw_circle(center + Vector2(18.0, -8.0), 7.0, Color(1.0, 0.70, 0.86, 1.0))


func _draw_status_overlays(
	canvas: CanvasItem,
	context: Dictionary,
	boss_pos: Vector2,
	boss_paddle_size: Vector2,
	boss_hitbox_height: float,
	shake_offset: Vector2
) -> void:
	status_overlay_renderer.draw_boss_status_overlays(canvas, context, boss_pos, boss_paddle_size, boss_hitbox_height, shake_offset)


func _update_motion_state(dt: float, center_x: float, context: Dictionary) -> void:
	if _last_center_x == INF:
		_last_center_x = center_x
	var dx: float = center_x - _last_center_x
	_last_center_x = center_x
	var moving_now: bool = abs(dx) > MOVING_THRESHOLD or bool(context.get("boss_is_walking", false))
	var stunned := _is_stunned(context)
	_stun_time = _stun_time + dt if stunned else 0.0
	_dash_time = _dash_time + dt if bool(context.get("boss_dash_active", false)) else 0.0
	var result_key := ""
	if bool(context.get("boss_defeat_active", false)):
		result_key = "defeat"
	elif bool(context.get("boss_victory_active", false)):
		result_key = "victory"
	if result_key != _result_key:
		_result_key = result_key
		_result_time = 0.0
	if result_key != "":
		_result_time += dt
	# A direction change hidden by a stun, result, dash, skill cast or ball
	# contact re-faces silently instead of queueing a late turn; a turn cut
	# short by one of them finishes facing its new way.
	var busy := (
		stunned
		or result_key != ""
		or bool(context.get("boss_dash_active", false))
		or bool(context.get("stage3_curse_chest_throw_anim_active", false))
		or bool(context.get("stage3_tear_shower_cast_active", false))
		or bool(context.get("boss_hit_active", false))
	)
	if busy and _turn_active:
		_facing = _turn_target_facing
		_turn_active = false
		_turn_time = 0.0
	if moving_now:
		_move_release_time = MOVE_RELEASE_SEC
		var requested_facing: int = -1 if dx < -MOVING_THRESHOLD else (1 if dx > MOVING_THRESHOLD else int(context.get("boss_facing", _facing)))
		_update_requested_facing(dt, requested_facing, busy)
	else:
		_move_release_time = max(0.0, _move_release_time - dt)
	_is_moving = moving_now or _move_release_time > 0.0
	_walk_time = _walk_time + dt if _is_moving else 0.0
	_idle_time = 0.0 if _is_moving else _idle_time + dt
	var hit_step := int(context.get("boss_hit_frame", 0)) if bool(context.get("boss_hit_active", false)) else -1
	if hit_step != _hit_step_seen:
		_hit_step_seen = hit_step
		_hit_step_time = 0.0
	else:
		_hit_step_time += dt
	if _turn_active:
		_turn_time += dt
		if _turn_time >= TURN_DURATION_SEC:
			_facing = _turn_target_facing
			_turn_active = false
			_turn_time = 0.0


func _update_requested_facing(dt: float, requested_facing: int, busy: bool) -> void:
	if requested_facing == 0 or requested_facing == _facing or _turn_active:
		_pending_facing = 0
		_pending_facing_time = 0.0
		return
	if busy:
		_facing = requested_facing
		_pending_facing = 0
		_pending_facing_time = 0.0
		return
	if _pending_facing != requested_facing:
		_pending_facing = requested_facing
		_pending_facing_time = 0.0
	_pending_facing_time += dt
	if _pending_facing_time >= TURN_HOLD_SEC:
		_turn_active = _get_texture("turn") != null
		_turn_time = 0.0
		_turn_target_facing = requested_facing
		if not _turn_active:
			_facing = requested_facing
		_pending_facing = 0
		_pending_facing_time = 0.0


func _get_turn_hop_offset() -> float:
	if not _turn_active:
		return 0.0
	var progress: float = clamp(_turn_time / TURN_DURATION_SEC, 0.0, 1.0)
	return -TURN_HOP_PX * sin(PI * progress)


func _consume_draw_delta() -> float:
	var now: int = Time.get_ticks_msec()
	if _last_draw_msec <= 0:
		_last_draw_msec = now
		return 1.0 / 60.0
	var delta: float = clamp(float(now - _last_draw_msec) / 1000.0, 0.0, 0.05)
	_last_draw_msec = now
	return delta


func _get_texture(key: String) -> Texture2D:
	if _textures.has(key):
		return _textures[key]
	var path := _get_texture_path(key)
	if path == "":
		return null
	# load_texture decodes the source PNG into an uncompressed ImageTexture in
	# editor runs (about 4x the BPTC VRAM); read the imported resource first.
	_textures[key] = ProjectResourceLoader.load_imported_texture(
		path,
		"[Stage3MenheraBoss] missing texture: %s",
		"[Stage3MenheraBoss] failed to load texture: %s"
	)
	return _textures[key]


func _get_texture_path(key: String) -> String:
	match key:
		"walk_right":
			return WALK_RIGHT_TEXTURE_PATH
		"walk_left":
			return WALK_LEFT_TEXTURE_PATH
		"idle":
			return IDLE_TEXTURE_PATH
		"tearfall_cast":
			return TEARFALL_CAST_TEXTURE_PATH
		"curse_chest_throw":
			return CURSE_CHEST_THROW_TEXTURE_PATH
		"attack":
			return ATTACK_TEXTURE_PATH
		"dash_right":
			return DASH_RIGHT_TEXTURE_PATH
		"dash_left":
			return DASH_LEFT_TEXTURE_PATH
		"turn":
			return TURN_TEXTURE_PATH
		"stun":
			return STUN_TEXTURE_PATH
		"victory":
			return VICTORY_TEXTURE_PATH
		"defeat":
			return DEFEAT_TEXTURE_PATH
		"defeat_slump":
			return DEFEAT_SLUMP_TEXTURE_PATH
		_:
			return ""


func get_asset_status() -> Dictionary:
	prewarm_assets()
	var counts := {}
	for key in PREWARM_TEXTURE_KEYS:
		counts[str(key)] = _frame_count(str(key)) if _get_texture(str(key)) != null else 0
	return {
		"walk": _get_texture("walk_right") != null and _get_texture("walk_left") != null,
		"walk_right": _get_texture("walk_right") != null,
		"walk_left": _get_texture("walk_left") != null,
		"idle": _get_texture("idle") != null,
		"tearfall_cast": _get_texture("tearfall_cast") != null,
		"curse_chest_throw": _get_texture("curse_chest_throw") != null,
		"attack": _get_texture("attack") != null,
		"dash": _get_texture("dash_right") != null and _get_texture("dash_left") != null,
		"dash_right": _get_texture("dash_right") != null,
		"dash_left": _get_texture("dash_left") != null,
		"turn": _get_texture("turn") != null,
		"stun": _get_texture("stun") != null,
		"victory": _get_texture("victory") != null,
		"defeat": _get_texture("defeat") != null and _get_texture("defeat_slump") != null,
		"walk_frame_count": int(counts.get("walk_right", 0)),
		"tearfall_cast_frame_count": int(counts.get("tearfall_cast", 0)),
		"curse_chest_throw_frame_count": int(counts.get("curse_chest_throw", 0)),
		"motion_frame_counts": counts,
		"viper_airborne_lod_supported": true,
		"shared_render_quality_lod_supported": true,
	}


func get_debug_selected_texture_paths(_context: Dictionary = {}) -> Dictionary:
	prewarm_assets()
	var paths := {}
	for key in PREWARM_TEXTURE_KEYS:
		var texture: Texture2D = _get_texture(str(key))
		paths[str(key)] = str(texture.resource_path) if texture != null else ""
	return paths


func get_debug_frame_geometry() -> Dictionary:
	prewarm_assets()
	var geometry := {
		"cell_draw_size": Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE),
		"source_ground_anchor": SOURCE_GROUND_ANCHOR,
		"foot_below_center": FOOT_BELOW_CENTER,
	}
	for key in PREWARM_TEXTURE_KEYS:
		var pose_key := str(key)
		geometry["%s_source_rect" % pose_key] = _get_cell_rect(_get_texture(pose_key), pose_key, 0)
		geometry["%s_texture_size" % pose_key] = _get_texture(pose_key).get_size() if _get_texture(pose_key) != null else Vector2.ZERO
	return geometry


func _get_actor_quality_scale(context: Dictionary) -> float:
	return BattleRenderQuality.effect_scale(context)


func _is_lod_active() -> bool:
	return _active_quality_scale < 0.85


func _is_severe_lod_active() -> bool:
	return _active_quality_scale < 0.66


func _get_lod_count(base_count: int, lod_count: int, severe_lod_count: int) -> int:
	if base_count <= 0:
		return 0
	if _is_severe_lod_active():
		return clampi(severe_lod_count, 0, base_count)
	if _is_lod_active():
		return clampi(lod_count, 0, base_count)
	return base_count


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _as_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []
