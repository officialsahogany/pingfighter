extends RefCounted

# Stage 1 Gaksital (각시탈, variant gaksi) high-frame battle sprites.
#
# Boss standard (2026-10-07, docs/sprites/stage1_gaksital.md): the painted chibi mask dancer
# (gate A "B 칠한 각시탈") with the red Hahoe-style mask as his living face and the pine-and-plum
# folding fan always in his right hand. Every pose comes from native AutoSprite frames that start
# from the same front-step anchor (or its X-eyed stun, laughing victory and cross-legged sulk key
# poses) under one 768px camera. prepare_stage1_gaksital_highframe_sprites.py keeps the distinct
# native frames of each motion's chosen span and scales the camera into 320px cells, so the feet
# sit on SOURCE_GROUND_ANCHOR in every cell of every sheet. MOTION_GRIDS declares each atlas grid
# (columns, rows, frames) and matches the packing manifest.
#
# Stage1BossActorRenderer hands the pose choice here for the gaksi variant. Loops pick a cell from
# loop time, one-shots from motion progress. The fan throw and the fan wind read their own skill
# progress (stage1_fan_throw_windup_progress, stage1_fan_wind_charge_progress); the follow-through
# after each release plays on this renderer's clock.
#
# Textures are made resident by the stage-entry owner (battle_resources Gaksital specs, imported
# BPTC) and only looked up here; draw never loads.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

const POSE_KEYS := [
	"idle", "walk", "hit", "fan_throw", "fan_wind", "dash_left", "dash_right", "turn", "stun",
	"victory", "victory_loop", "defeat", "defeat_slump", "defeat_loop",
]
const POSE_PATHS := {
	"idle": BattleBossSpritePaths.GAKSITAL_BOSS_IDLE_PATH,
	"walk": BattleBossSpritePaths.GAKSITAL_BOSS_WALK_PATH,
	"hit": BattleBossSpritePaths.GAKSITAL_BOSS_ATTACK_PATH,
	"fan_throw": BattleBossSpritePaths.GAKSITAL_BOSS_FAN_THROW_PATH,
	"fan_wind": BattleBossSpritePaths.GAKSITAL_BOSS_FAN_WIND_PATH,
	"dash_left": BattleBossSpritePaths.GAKSITAL_BOSS_DASH_LEFT_PATH,
	"dash_right": BattleBossSpritePaths.GAKSITAL_BOSS_DASH_PATH,
	"turn": BattleBossSpritePaths.GAKSITAL_BOSS_TURN_PATH,
	"stun": BattleBossSpritePaths.GAKSITAL_BOSS_STUN_PATH,
	"victory": BattleBossSpritePaths.GAKSITAL_BOSS_VICTORY_REACTION_PATH,
	"victory_loop": BattleBossSpritePaths.GAKSITAL_BOSS_VICTORY_LOOP_PATH,
	"defeat": BattleBossSpritePaths.GAKSITAL_BOSS_DEFEAT_PATH,
	"defeat_slump": BattleBossSpritePaths.GAKSITAL_BOSS_DEFEAT_SLUMP_PATH,
	"defeat_loop": BattleBossSpritePaths.GAKSITAL_BOSS_DEFEAT_LOOP_PATH,
}

# Declared atlas grids (columns, rows, frames), copied from
# docs/art_candidates/gaksital_chibi_highframe_20261007/gaksital_chibi_highframe_runtime_manifest_v1.json.
# Cells run left to right, top to bottom; trailing cells may be empty. Never inferred from texture size.
const MOTION_GRIDS := {
	"idle": Vector3i(4, 5, 19),
	"walk": Vector3i(4, 6, 21),
	"hit": Vector3i(4, 7, 28),
	"fan_throw": Vector3i(5, 8, 37),
	"fan_wind": Vector3i(6, 8, 46),
	"dash_left": Vector3i(4, 5, 20),
	"dash_right": Vector3i(3, 5, 15),
	"turn": Vector3i(4, 6, 24),
	"stun": Vector3i(5, 9, 45),
	"victory": Vector3i(4, 8, 31),
	"victory_loop": Vector3i(6, 7, 42),
	"defeat": Vector3i(5, 8, 40),
	"defeat_slump": Vector3i(4, 7, 27),
	"defeat_loop": Vector3i(6, 6, 36),
}
# Fan throw: the cells before FAN_THROW_RELEASE_CELL wind the shut fan back behind his head over the
# 0.8 s windup (Stage1GaksitalFanThrowSkillState.WINDUP_FRAMES); the fans launch as the windup ends,
# on the release cell's forward flick, and the follow-through settles over FAN_THROW_FOLLOW_SEC.
const FAN_THROW_RELEASE_CELL := 23
const FAN_THROW_FOLLOW_SEC := 0.5
# The fan he whips over his shoulder on the release cell, in 320 px cell coords (alpha-weighted
# centre of the blurred fan). The thrown fans start here:
# Stage1GaksitalFanThrowSkillState.RELEASE_FAN_OFFSET is the same point from the paddle centre.
const FAN_RELEASE_POINT := Vector2(88.6, 146.9)
# Fan wind: the cells before FAN_WIND_RELEASE_CELL stir the open fan in circles over the 1.2 s charge
# (Stage1GaksitalFanWindSkillState.CHARGE_FRAMES); the vortex spawns as the charge ends, on the big
# forward sweep, and the settle back plays over FAN_WIND_FOLLOW_SEC.
const FAN_WIND_RELEASE_CELL := 35
const FAN_WIND_FOLLOW_SEC := 0.45
# Dashes: lean in, the held slide, then standing back up. Vector2i(first slide cell, first stand-up cell).
const DASH_SEGMENT_CELLS := {
	"dash_left": Vector2i(3, 17),
	"dash_right": Vector2i(3, 12),
}
const DASH_IN_PROGRESS := 0.18
const DASH_OUT_PROGRESS := 0.82
const SOURCE_CELL_SIZE := 320.0
# Every source's feet point lands here in the 320 px cell (the front-step anchor's shoes, camera
# 405, 629; the open fan and the free hand push the alpha box to the sides).
const SOURCE_GROUND_ANCHOR := Vector2(168.75, 262.083)
# One cell -> 152 game px draws the anchor body (topknot to soles, 196 cell px) about 93 game px
# tall at shrink 1, inside the boss standard's 86-96 band (the old 256 px sheets drew him 96-98).
const CELL_DRAW_SIZE := 152.0
# The Gaksital context keeps the legacy 96 x 112 boss_sprite_draw_size; the boss shrink scales it.
const DRAW_SIZE := Vector2(96.0, 112.0)
# The feet sit this far below the 96 x 112 visual centre, the line Dalji's high-frame feet use on
# the same floor (the head clears the top mini scoreboard when he is centred).
const FOOT_BELOW_CENTER := 70.0
# The body rect that the shadow and the status overlays follow, placed on the feet.
const BODY_RECT_SIZE := Vector2(96.0, 112.0)
const BODY_RECT_TOP_ABOVE_FEET := 100.0
# Stun stars orbit just above the drawn head.
const STUN_STAR_ABOVE_FEET := 104.0

# Loop lengths in seconds: the native 24 fps span each loop covers.
const WALK_CYCLE_SEC := 21.0 / 24.0
const IDLE_CYCLE_SEC := 24.0 / 24.0
const STUN_CYCLE_SEC := 45.0 / 24.0
const VICTORY_LOOP_CYCLE_SEC := 46.0 / 24.0
const DEFEAT_LOOP_CYCLE_SEC := 41.0 / 24.0
# Ball contact follows the shared animation state's 8 steps of 0.075 s.
const HIT_STEP_COUNT := 8
const HIT_STEP_SEC := 0.075
const DASH_FALLBACK_CYCLE_SEC := 0.48
const TURN_DURATION_SEC := 0.44
const TURN_HOLD_SEC := 0.08
# The shared result context runs 8 steps of 0.18 s and then holds; each one-shot reaction spans it.
const RESULT_ONCE_SEC := 1.44
const SLUMP_ONCE_SEC := 0.8
# A lost point's result ends with the scoreboard, so only the match-end loot phase lasts long
# enough to reach the sit-down slump.
const MATCH_DEFEAT_SLUMP_DELAY_SEC := ScoreboardState.SCOREBOARD_TOTAL_DURATION + 0.05
const MOVING_THRESHOLD := 0.16
const MOVE_RELEASE_SEC := 0.12

var _textures: Dictionary = {}
var _prewarm_step_index := 0
var _last_center_x := INF
var _facing := 1
var _pending_facing := 0
var _pending_facing_time := 0.0
var _turn_active := false
var _turn_time := 0.0
var _move_release_time := 0.0
var _is_moving := false
var _idle_time := 0.0
var _walk_time := 0.0
var _hit_step_seen := -1
var _hit_step_time := 0.0
var _stun_time := 0.0
var _fan_throw_was_active := false
var _fan_throw_follow_time := -1.0
var _fan_wind_was_active := false
var _fan_wind_follow_time := -1.0
var _result_key := ""
var _result_time := 0.0
var _last_draw_msec := 0
var _last_placed: Dictionary = {}
var time_sec := 0.0


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


# Loads one sheet per call. The battle owner already makes these resident at stage entry; this
# path serves tests and owners that prewarm the renderer. Imported first: load_texture decodes the
# source PNG into an uncompressed ImageTexture in editor runs (about 4x the BPTC VRAM).
func prewarm_assets_step() -> bool:
	if _prewarm_step_index >= POSE_KEYS.size():
		_prewarm_step_index = 0
		return true
	var key := str(POSE_KEYS[_prewarm_step_index])
	var texture := ProjectResourceLoader.load_imported_texture(str(POSE_PATHS.get(key, "")))
	var grid: Vector3i = MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
	if texture != null and texture.get_size() != Vector2(grid.x, grid.y) * SOURCE_CELL_SIZE:
		push_error("Gaksital atlas is outside its declared grid: " + key)
	if texture != null:
		_textures[key] = texture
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
	_walk_time = 0.0
	_hit_step_seen = -1
	_hit_step_time = 0.0
	_stun_time = 0.0
	_fan_throw_was_active = false
	_fan_throw_follow_time = -1.0
	_fan_wind_was_active = false
	_fan_wind_follow_time = -1.0
	_result_key = ""
	_result_time = 0.0
	_last_draw_msec = 0


# One draw: advance the renderer clocks, pick the pose and resolve its cell. Returns {} when the
# pose texture is not resident, so the caller falls back without loading anything during draw.
# The selection's "anchor" tells Stage1BossActorRenderer to ask place() for the drawn cell, the
# body rect and the stun-star centre.
func select(context: Dictionary, center_x: float) -> Dictionary:
	var delta := _consume_draw_delta()
	_update_motion_state(delta, center_x, context)
	var pose := _select_pose(context)
	var key := str(pose.get("key", "idle"))
	var texture := _resident_texture(key)
	if texture == null:
		return {}
	var frame := int(pose.get("frame", 0))
	return {
		"texture": texture,
		"source_rect": _get_cell_rect(key, frame),
		"key": key,
		"frame": frame,
		"anchor": "gaksital",
	}


# Where the selected cell, the body rect and the stun stars go for a visual centre and the
# context's draw size (DRAW_SIZE x the boss shrink).
func place(visual_center: Vector2, draw_size: Vector2) -> Dictionary:
	var scale := visual_scale(draw_size)
	var feet := feet_from_visual_center(visual_center, scale)
	_last_placed = {
		"sprite_rect": cell_target_rect(feet, scale),
		"body_rect": body_rect(feet, scale),
		"stun_star_center": feet - Vector2(0.0, STUN_STAR_ABOVE_FEET * scale),
	}
	return _last_placed


static func visual_scale(draw_size: Vector2) -> float:
	return clampf(draw_size.y / DRAW_SIZE.y, 0.05, 4.0)


static func feet_from_visual_center(visual_center: Vector2, scale: float = 1.0) -> Vector2:
	return visual_center + Vector2(0.0, FOOT_BELOW_CENTER * scale)


# The drawn cell for feet at `feet` (canvas coords): one scale, one anchor.
static func cell_target_rect(feet: Vector2, scale: float = 1.0) -> Rect2:
	var cell_scale := CELL_DRAW_SIZE / SOURCE_CELL_SIZE * scale
	return Rect2(feet - SOURCE_GROUND_ANCHOR * cell_scale, Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE) * scale)


static func body_rect(feet: Vector2, scale: float = 1.0) -> Rect2:
	var size := BODY_RECT_SIZE * scale
	return Rect2(feet - Vector2(size.x * 0.5, BODY_RECT_TOP_ABOVE_FEET * scale), size)


# Where the drawn fan is on the release cell, from the same context inputs the Stage 1 boss renderer
# places the sprite with (the fan throw state launches the thrown fans from this point).
static func fan_release_point(context: Dictionary) -> Vector2:
	var boss_pos: Vector2 = context.get("boss_pos", Vector2.ZERO)
	var paddle: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	var hitbox := float(context.get("boss_hitbox_height", paddle.y))
	var visual_center := Vector2(
		boss_pos.x + paddle.x * 0.5,
		boss_pos.y + hitbox * 0.5 + float(context.get("boss_visual_center_y_offset", 25.0)) + float(context.get("boss_whip_bob_offset", 0.0))
	)
	var draw_size: Vector2 = context.get("boss_sprite_draw_size", DRAW_SIZE)
	var scale := visual_scale(draw_size)
	return feet_from_visual_center(visual_center, scale) + (FAN_RELEASE_POINT - SOURCE_GROUND_ANCHOR) * (CELL_DRAW_SIZE / SOURCE_CELL_SIZE) * scale


func get_asset_status() -> Dictionary:
	var status := {}
	for key in POSE_KEYS:
		status[str(key)] = _resident_texture(str(key)) != null
	status["motion_frame_counts"] = _motion_frame_counts()
	return status


func get_debug_selected_texture_paths() -> Dictionary:
	var paths := {}
	for key in POSE_KEYS:
		var texture := _resident_texture(str(key))
		paths[str(key)] = str(texture.resource_path) if texture != null else ""
	return paths


func get_debug_selected_pose(context: Dictionary) -> Dictionary:
	return _select_pose(context).duplicate()


# The last placement the Stage 1 boss renderer asked for (draw-path seal).
func get_debug_last_placed() -> Dictionary:
	return _last_placed


func _resident_texture(key: String) -> Texture2D:
	var texture: Variant = _textures.get(key, null)
	if texture is Texture2D:
		return texture
	var cached := ProjectResourceLoader.get_cached_texture(str(POSE_PATHS.get(key, "")))
	if cached != null:
		_textures[key] = cached
	return cached


func _select_pose(context: Dictionary) -> Dictionary:
	if bool(context.get("boss_defeat_active", false)):
		return _defeat_pose(_result_elapsed(context))
	if bool(context.get("boss_victory_active", false)):
		return _victory_pose(_result_elapsed(context))
	if _is_stunned(context) or bool(context.get("boss_whip_post_stun_active", false)):
		return {"key": "stun", "frame": _loop_cell("stun", _stun_time, STUN_CYCLE_SEC)}
	if bool(context.get("boss_dash_active", false)):
		var declared_facing: int = int(context.get("boss_dash_direction", 0))
		var dash_direction: int = declared_facing if declared_facing != 0 else _facing
		var dash_key := "dash_left" if dash_direction < 0 else "dash_right"
		return {"key": dash_key, "frame": _dash_cell(dash_key, context)}
	var fan_pose := _fan_pose(context)
	if not fan_pose.is_empty():
		return fan_pose
	if bool(context.get("boss_hit_active", false)):
		return {"key": "hit", "frame": _once_cell("hit", _hit_progress(context))}
	if _turn_active:
		return {"key": "turn", "frame": _once_cell("turn", _turn_time / TURN_DURATION_SEC)}
	if _is_moving or bool(context.get("boss_is_walking", false)):
		return {"key": "walk", "frame": _loop_cell("walk", _walk_time, WALK_CYCLE_SEC)}
	return {"key": "idle", "frame": _loop_cell("idle", _idle_time, IDLE_CYCLE_SEC)}


# 부채 던지기 and 부채바람: the windup / charge walks the cells before the release cell by the
# skill's own progress; after the release the follow-through plays once on this renderer's clock.
func _fan_pose(context: Dictionary) -> Dictionary:
	if bool(context.get("boss_fan_throw_active", false)):
		var throw_progress := clampf(float(context.get("stage1_fan_throw_windup_progress", 0.0)), 0.0, 1.0)
		return {"key": "fan_throw", "frame": _segment_cell(0, FAN_THROW_RELEASE_CELL, throw_progress)}
	if _fan_throw_follow_time >= 0.0:
		return {"key": "fan_throw", "frame": _segment_cell(FAN_THROW_RELEASE_CELL, _frame_count("fan_throw"), _fan_throw_follow_time / FAN_THROW_FOLLOW_SEC)}
	if bool(context.get("boss_fan_wind_motion_active", false)):
		var charge := clampf(float(context.get("stage1_fan_wind_charge_progress", 0.0)), 0.0, 1.0)
		return {"key": "fan_wind", "frame": _segment_cell(0, FAN_WIND_RELEASE_CELL, charge)}
	if _fan_wind_follow_time >= 0.0:
		return {"key": "fan_wind", "frame": _segment_cell(FAN_WIND_RELEASE_CELL, _frame_count("fan_wind"), _fan_wind_follow_time / FAN_WIND_FOLLOW_SEC)}
	return {}


# The result state's own clock wins when it is published; otherwise this renderer's clock,
# restarted whenever a result begins, stands in.
func _result_elapsed(context: Dictionary) -> float:
	return maxf(0.0, float(context.get("boss_result_elapsed", _result_time)))


# Point won: the hop and the fan flung overhead play once, then he keeps laughing on the loop
# whose first cell is the fling's final pose.
func _victory_pose(elapsed: float) -> Dictionary:
	if elapsed < RESULT_ONCE_SEC:
		return {"key": "victory", "frame": _once_cell("victory", elapsed / RESULT_ONCE_SEC)}
	return {"key": "victory_loop", "frame": _loop_cell("victory_loop", elapsed - RESULT_ONCE_SEC, VICTORY_LOOP_CYCLE_SEC)}


# Point lost: he pouts and stamps but stays standing. Only the match-end loot phase runs past
# MATCH_DEFEAT_SLUMP_DELAY_SEC, where he sits down cross-legged and then sulks on a loop.
func _defeat_pose(elapsed: float) -> Dictionary:
	if elapsed < MATCH_DEFEAT_SLUMP_DELAY_SEC:
		return {"key": "defeat", "frame": _once_cell("defeat", elapsed / RESULT_ONCE_SEC)}
	var slump_elapsed := elapsed - MATCH_DEFEAT_SLUMP_DELAY_SEC
	if slump_elapsed < SLUMP_ONCE_SEC:
		return {"key": "defeat_slump", "frame": _once_cell("defeat_slump", slump_elapsed / SLUMP_ONCE_SEC)}
	return {"key": "defeat_loop", "frame": _loop_cell("defeat_loop", slump_elapsed - SLUMP_ONCE_SEC, DEFEAT_LOOP_CYCLE_SEC)}


# Ball contact runs on the shared state's steps, which can start mid-way for an anticipated
# strike; inside each step this renderer's clock fills the cells.
func _hit_progress(context: Dictionary) -> float:
	if context.has("boss_hit_progress"):
		return float(context.get("boss_hit_progress", 0.0))
	var steps := maxi(1, int(context.get("boss_hit_frame_count", HIT_STEP_COUNT)))
	var step_sec := maxf(0.001, float(context.get("boss_hit_frame_speed", HIT_STEP_SEC)))
	var within := clampf(_hit_step_time / step_sec, 0.0, 0.999)
	return (float(int(context.get("boss_hit_frame", 0))) + within) / float(steps)


# Dash progress walks the lean-in, the held slide and the stand-up; a dash that publishes no
# progress loops the held slide.
func _dash_cell(key: String, context: Dictionary) -> int:
	var segments: Vector2i = DASH_SEGMENT_CELLS.get(key, Vector2i(0, _frame_count(key)))
	if not context.has("boss_dash_progress"):
		var hold_count := maxi(1, segments.y - segments.x)
		return segments.x + int(floor(time_sec / DASH_FALLBACK_CYCLE_SEC * float(hold_count))) % hold_count
	var progress := clampf(float(context.get("boss_dash_progress", 0.0)), 0.0, 1.0)
	if progress < DASH_IN_PROGRESS:
		return _segment_cell(0, segments.x, progress / DASH_IN_PROGRESS)
	if progress < DASH_OUT_PROGRESS:
		return _segment_cell(segments.x, segments.y, (progress - DASH_IN_PROGRESS) / (DASH_OUT_PROGRESS - DASH_IN_PROGRESS))
	return _segment_cell(segments.y, _frame_count(key), (progress - DASH_OUT_PROGRESS) / (1.0 - DASH_OUT_PROGRESS))


# Every stun source (central status, Ragnarok, shrapnel armor, grenade, electric) keeps him dizzy.
func _is_stunned(context: Dictionary) -> bool:
	return (
		bool(context.get("active_item_boss_stun_active", false))
		or bool(context.get("status_boss_stun_active", false))
		or bool(context.get("ragnarok_hammer_boss_stun_active", false))
		or ElectricStunVisual.is_active(context)
	)


func _is_fan_active(context: Dictionary) -> bool:
	return (
		bool(context.get("boss_fan_throw_active", false))
		or bool(context.get("boss_fan_wind_motion_active", false))
		or _fan_throw_follow_time >= 0.0
		or _fan_wind_follow_time >= 0.0
	)


func _frame_count(key: String) -> int:
	var grid: Vector3i = MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
	return maxi(1, grid.z)


func _motion_frame_counts() -> Dictionary:
	var counts := {}
	for key in POSE_KEYS:
		counts[str(key)] = _frame_count(str(key))
	return counts


func _once_cell(key: String, progress: float) -> int:
	var count := _frame_count(key)
	return clampi(int(floor(clampf(progress, 0.0, 1.0) * float(count))), 0, count - 1)


func _loop_cell(key: String, elapsed: float, cycle_sec: float) -> int:
	var count := _frame_count(key)
	return int(floor(maxf(0.0, elapsed) / cycle_sec * float(count))) % count


# Cells first..end-1 of one sheet by progress through that segment.
func _segment_cell(first: int, end: int, progress: float) -> int:
	var count := maxi(1, end - first)
	return first + clampi(int(floor(clampf(progress, 0.0, 1.0) * float(count))), 0, count - 1)


# The declared cell of a motion (no texture-size inference).
func _get_cell_rect(key: String, frame: int) -> Rect2:
	var grid: Vector3i = MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
	var index := clampi(frame, 0, maxi(1, grid.z) - 1)
	@warning_ignore("integer_division")
	var row := index / maxi(1, grid.x)
	return Rect2(
		Vector2(float(index % maxi(1, grid.x)), float(row)) * SOURCE_CELL_SIZE,
		Vector2(SOURCE_CELL_SIZE, SOURCE_CELL_SIZE)
	)


# center_x is the paddle centre without shake, so a screen shake never reads as travel or a
# direction change.
func _update_motion_state(delta: float, center_x: float, context: Dictionary) -> void:
	if is_inf(_last_center_x):
		_last_center_x = center_x
	var dx := center_x - _last_center_x
	_last_center_x = center_x
	var moving_now := absf(dx) > MOVING_THRESHOLD or bool(context.get("boss_is_walking", false))
	var stunned := _is_stunned(context) or bool(context.get("boss_whip_post_stun_active", false))
	_stun_time = _stun_time + delta if stunned else 0.0
	var result_key := ""
	if bool(context.get("boss_defeat_active", false)):
		result_key = "defeat"
	elif bool(context.get("boss_victory_active", false)):
		result_key = "victory"
	if result_key != _result_key:
		_result_key = result_key
		_result_time = 0.0
	elif result_key != "":
		_result_time += delta
	_update_fan_follow(delta, context, stunned or result_key != "" or bool(context.get("boss_dash_active", false)))
	var hit_active := bool(context.get("boss_hit_active", false))
	var hit_step := int(context.get("boss_hit_frame", 0)) if hit_active else -1
	if hit_step != _hit_step_seen:
		_hit_step_seen = hit_step
		_hit_step_time = 0.0
	else:
		_hit_step_time += delta
	# A direction change hidden by a stun, result, dash, fan skill or ball contact re-faces silently
	# instead of queueing a late twirl.
	var busy := (
		stunned
		or result_key != ""
		or bool(context.get("boss_dash_active", false))
		or hit_active
		or _is_fan_active(context)
	)
	if busy:
		_turn_active = false
		_turn_time = 0.0
	if moving_now:
		_move_release_time = MOVE_RELEASE_SEC
		var requested := -1 if dx < -MOVING_THRESHOLD else (1 if dx > MOVING_THRESHOLD else 0)
		_update_requested_facing(delta, requested, busy)
	else:
		_move_release_time = maxf(0.0, _move_release_time - delta)
	_is_moving = moving_now or _move_release_time > 0.0
	_idle_time = 0.0 if _is_moving else _idle_time + delta
	_walk_time = _walk_time + delta if _is_moving else 0.0
	if _turn_active:
		_turn_time += delta
		if _turn_time >= TURN_DURATION_SEC:
			_turn_active = false
			_turn_time = 0.0


# The follow-through starts when a windup or charge ends (the release) and runs once; a stun,
# result or dash that takes over drops it.
func _update_fan_follow(delta: float, context: Dictionary, interrupted: bool) -> void:
	var throw_active := bool(context.get("boss_fan_throw_active", false))
	var wind_active := bool(context.get("boss_fan_wind_motion_active", false))
	if _fan_throw_follow_time >= 0.0:
		_fan_throw_follow_time += delta
		if _fan_throw_follow_time >= FAN_THROW_FOLLOW_SEC:
			_fan_throw_follow_time = -1.0
	if _fan_wind_follow_time >= 0.0:
		_fan_wind_follow_time += delta
		if _fan_wind_follow_time >= FAN_WIND_FOLLOW_SEC:
			_fan_wind_follow_time = -1.0
	if _fan_throw_was_active and not throw_active:
		_fan_throw_follow_time = 0.0
	if _fan_wind_was_active and not wind_active:
		_fan_wind_follow_time = 0.0
	if throw_active:
		_fan_throw_follow_time = -1.0
	if wind_active:
		_fan_wind_follow_time = -1.0
	if interrupted:
		_fan_throw_follow_time = -1.0
		_fan_wind_follow_time = -1.0
	_fan_throw_was_active = throw_active
	_fan_wind_was_active = wind_active


# A facing change that holds for TURN_HOLD_SEC plays the twirl; while another pose hides the
# body he re-faces at once.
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
		_turn_active = _resident_texture("turn") != null
		_turn_time = 0.0
		_pending_facing = 0
		_pending_facing_time = 0.0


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
