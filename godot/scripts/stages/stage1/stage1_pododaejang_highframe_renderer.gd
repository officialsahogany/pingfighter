extends RefCounted

# Stage 1 Pododaejang (포도대장, variant podo) high-frame battle sprites.
#
# Boss standard (2026-10-08, docs/sprites/stage1_pododaejang.md): the painted chibi chief constable
# (gate A "B 칠한 포도대장") with the black wide-brim gat, the navy robe with the gold crane badge and
# the binding rope coiled at his hip. Every pose comes from native AutoSprite frames that start from
# the same front-step anchor (or its X-eyed stun, laughing victory, cross-legged sulk and rope-haul
# key poses) under one 768px camera. prepare_stage1_pododaejang_highframe_sprites.py keeps the
# distinct native frames of each motion's chosen span and scales the camera into 320px cells, so the
# feet sit on SOURCE_GROUND_ANCHOR in every cell of every sheet. MOTION_GRIDS declares each atlas
# grid (columns, rows, frames) and matches the packing manifest.
#
# Stage1BossActorRenderer hands the pose choice here for the podo variant (the tower bandit, which
# rides the podo variant, keeps his own renderer). Loops pick a cell from loop time, one-shots from
# motion progress. The arrest rope reads its own throw progress
# (stage1_pododaejang_arrest_rope_throw_progress) and its bound phase; the guard summon reads
# boss_patrol_guards_summon_progress.
#
# Textures are made resident by the stage-entry owner (battle_resources Pododaejang specs, imported
# BPTC) and only looked up here; draw never loads.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

const POSE_KEYS := [
	"idle", "walk", "hit", "rope_throw", "rope_haul", "summon", "dash_left", "dash_right", "turn",
	"stun", "victory", "victory_loop", "defeat", "defeat_slump", "defeat_loop",
]
const POSE_PATHS := {
	"idle": BattleBossSpritePaths.PODODAEJANG_BOSS_IDLE_PATH,
	"walk": BattleBossSpritePaths.PODODAEJANG_BOSS_WALK_PATH,
	"hit": BattleBossSpritePaths.PODODAEJANG_BOSS_ATTACK_PATH,
	"rope_throw": BattleBossSpritePaths.PODODAEJANG_BOSS_ROPE_THROW_PATH,
	"rope_haul": BattleBossSpritePaths.PODODAEJANG_BOSS_ROPE_HAUL_PATH,
	"summon": BattleBossSpritePaths.PODODAEJANG_BOSS_SUMMON_PATH,
	"dash_left": BattleBossSpritePaths.PODODAEJANG_BOSS_DASH_LEFT_PATH,
	"dash_right": BattleBossSpritePaths.PODODAEJANG_BOSS_DASH_PATH,
	"turn": BattleBossSpritePaths.PODODAEJANG_BOSS_TURN_PATH,
	"stun": BattleBossSpritePaths.PODODAEJANG_BOSS_STUN_PATH,
	"victory": BattleBossSpritePaths.PODODAEJANG_BOSS_VICTORY_REACTION_PATH,
	"victory_loop": BattleBossSpritePaths.PODODAEJANG_BOSS_VICTORY_LOOP_PATH,
	"defeat": BattleBossSpritePaths.PODODAEJANG_BOSS_DEFEAT_PATH,
	"defeat_slump": BattleBossSpritePaths.PODODAEJANG_BOSS_DEFEAT_SLUMP_PATH,
	"defeat_loop": BattleBossSpritePaths.PODODAEJANG_BOSS_DEFEAT_LOOP_PATH,
}

# Declared atlas grids (columns, rows, frames), copied from
# docs/art_candidates/pododaejang_chibi_highframe_20261008/pododaejang_chibi_highframe_runtime_manifest_v1.json.
# Cells run left to right, top to bottom; trailing cells may be empty. Never inferred from texture size.
const MOTION_GRIDS := {
	"idle": Vector3i(4, 5, 19),
	"walk": Vector3i(4, 7, 26),
	"hit": Vector3i(4, 7, 26),
	"rope_throw": Vector3i(4, 7, 26),
	"rope_haul": Vector3i(4, 8, 32),
	"summon": Vector3i(5, 7, 35),
	"dash_left": Vector3i(4, 4, 16),
	"dash_right": Vector3i(4, 6, 22),
	"turn": Vector3i(5, 5, 25),
	"stun": Vector3i(6, 8, 48),
	"victory": Vector3i(4, 7, 27),
	"victory_loop": Vector3i(6, 7, 42),
	"defeat": Vector3i(4, 6, 23),
	"defeat_slump": Vector3i(4, 6, 24),
	"defeat_loop": Vector3i(4, 5, 20),
}
# Arrest rope throw: the cells before ROPE_THROW_RELEASE_CELL take the coil off his hip, whirl it
# over the gat and fling it over the throw progress before ROPE_THROW_RELEASE_PROGRESS (the same
# value as Stage1PododaejangArrestRopeSkillState.ROPE_RELEASE_PROGRESS, where the drawn rope leaves
# his fists); the release cell is the haul stance with the rope gone from the sheet, held while the
# game draws the flying rope.
const ROPE_THROW_RELEASE_CELL := 25
const ROPE_THROW_RELEASE_PROGRESS := 0.65
# His fists on the release cell and through the haul loop, in 320 px cell coords (centroid of the
# skin pixels below the face). The flying and binding rope start here:
# Stage1PododaejangArrestRopeSkillState.ROPE_HAND_OFFSET is the same point from the paddle centre.
const ROPE_HAND_POINT := Vector2(159.2, 185.5)
# Dashes: lean in, the held slide, then standing back up. Vector2i(first slide cell, first stand-up cell).
const DASH_SEGMENT_CELLS := {
	"dash_left": Vector2i(3, 13),
	"dash_right": Vector2i(3, 19),
}
const DASH_IN_PROGRESS := 0.18
const DASH_OUT_PROGRESS := 0.82
const SOURCE_CELL_SIZE := 320.0
# Every source's feet point lands here in the 320 px cell (the front-step anchor's boots, camera
# 379, 658; the gat brim and the sleeves push the alpha box to the sides).
const SOURCE_GROUND_ANCHOR := Vector2(157.917, 274.167)
# One cell -> 136 game px draws the anchor body (gat crown to soles, 225 cell px) about 96 game px
# tall at shrink 1, at the top of the boss standard's 86-96 band (the old 256 px sheets drew him
# 99-100 and squeezed him 14% narrower).
const CELL_DRAW_SIZE := 136.0
# The Pododaejang draw context keeps its 2026-06 boss_sprite_draw_size (Dalji's 96 x 112 x 1.2) and
# its visual centre 30 px below the hitbox middle (BattleDrawActorContext); the boss shrink scales
# the draw size, so the scale is read against it.
const DRAW_SIZE := Vector2(115.2, 134.4)
const VISUAL_CENTER_Y_OFFSET := 30.0
# The feet sit this far below that visual centre: 30 + 65 is the line Dalji's and Gaksital's
# high-frame feet use on the same floor (25 + 70 below the hitbox middle), and the gat clears the
# top mini scoreboard when he is centred.
const FOOT_BELOW_CENTER := 65.0
# The body rect that the shadow and the status overlays follow, placed on the feet.
const BODY_RECT_SIZE := Vector2(96.0, 112.0)
const BODY_RECT_TOP_ABOVE_FEET := 100.0
# Stun stars orbit just above the drawn gat.
const STUN_STAR_ABOVE_FEET := 104.0

# Loop lengths in seconds: the native 24 fps span each loop covers (the idle breath is slowed to 1 s).
const WALK_CYCLE_SEC := 54.0 / 24.0
const IDLE_CYCLE_SEC := 24.0 / 24.0
const ROPE_HAUL_CYCLE_SEC := 43.0 / 24.0
const STUN_CYCLE_SEC := 50.0 / 24.0
const VICTORY_LOOP_CYCLE_SEC := 47.0 / 24.0
const DEFEAT_LOOP_CYCLE_SEC := 39.0 / 24.0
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
var _haul_time := 0.0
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
		push_error("Pododaejang atlas is outside its declared grid: " + key)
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
	_haul_time = 0.0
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
		"anchor": "pododaejang",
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


# Where his drawn fists are on the rope release cell, from the same context inputs the Stage 1 boss
# renderer places the sprite with (the arrest rope starts from this point).
static func rope_hand_point(context: Dictionary) -> Vector2:
	var boss_pos: Vector2 = context.get("boss_pos", Vector2.ZERO)
	var paddle: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	var hitbox := float(context.get("boss_hitbox_height", paddle.y))
	var visual_center := Vector2(
		boss_pos.x + paddle.x * 0.5,
		boss_pos.y + hitbox * 0.5 + float(context.get("boss_visual_center_y_offset", VISUAL_CENTER_Y_OFFSET)) + float(context.get("boss_whip_bob_offset", 0.0))
	)
	var draw_size: Vector2 = context.get("boss_sprite_draw_size", DRAW_SIZE)
	var scale := visual_scale(draw_size)
	return feet_from_visual_center(visual_center, scale) + (ROPE_HAND_POINT - SOURCE_GROUND_ANCHOR) * (CELL_DRAW_SIZE / SOURCE_CELL_SIZE) * scale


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
	var rope_pose := _rope_pose(context)
	if not rope_pose.is_empty():
		return rope_pose
	if bool(context.get("boss_patrol_guards_summon_active", false)):
		return {"key": "summon", "frame": _once_cell("summon", _summon_progress(context))}
	if bool(context.get("boss_hit_active", false)):
		return {"key": "hit", "frame": _once_cell("hit", _hit_progress(context))}
	if _turn_active:
		return {"key": "turn", "frame": _once_cell("turn", _turn_time / TURN_DURATION_SEC)}
	if _is_moving or bool(context.get("boss_is_walking", false)):
		return {"key": "walk", "frame": _loop_cell("walk", _walk_time, WALK_CYCLE_SEC)}
	return {"key": "idle", "frame": _loop_cell("idle", _idle_time, IDLE_CYCLE_SEC)}


# 포승줄: the throw walks the whirl and the fling by the skill's own progress and holds the haul
# stance from the release on; while the rope binds the player he hauls on its loop.
func _rope_pose(context: Dictionary) -> Dictionary:
	if _is_rope_throwing(context):
		var progress := clampf(float(context.get("stage1_pododaejang_arrest_rope_throw_progress", 0.0)), 0.0, 1.0)
		var release := ROPE_THROW_RELEASE_PROGRESS
		if progress < release:
			return {"key": "rope_throw", "frame": _segment_cell(0, ROPE_THROW_RELEASE_CELL, progress / release)}
		return {"key": "rope_throw", "frame": ROPE_THROW_RELEASE_CELL}
	if _is_rope_hauling(context):
		return {"key": "rope_haul", "frame": _loop_cell("rope_haul", _haul_time, ROPE_HAUL_CYCLE_SEC)}
	return {}


func _is_rope_throwing(context: Dictionary) -> bool:
	return (
		bool(context.get("boss_arrest_rope_active", false))
		or bool(context.get("stage1_pododaejang_arrest_rope_active", false))
	)


func _is_rope_hauling(context: Dictionary) -> bool:
	return bool(context.get("stage1_pododaejang_arrest_rope_bound_visual_active", false))


func _summon_progress(context: Dictionary) -> float:
	return clampf(float(context.get("boss_patrol_guards_summon_progress", 0.0)), 0.0, 1.0)


# The result state's own clock wins when it is published; otherwise this renderer's clock,
# restarted whenever a result begins, stands in.
func _result_elapsed(context: Dictionary) -> float:
	return maxf(0.0, float(context.get("boss_result_elapsed", _result_time)))


# Point won: the hop, the fist on the hip and the beard stroke play once, then he keeps laughing
# on the loop whose first cell is the reaction's final pose.
func _victory_pose(elapsed: float) -> Dictionary:
	if elapsed < RESULT_ONCE_SEC:
		return {"key": "victory", "frame": _once_cell("victory", elapsed / RESULT_ONCE_SEC)}
	return {"key": "victory_loop", "frame": _loop_cell("victory_loop", elapsed - RESULT_ONCE_SEC, VICTORY_LOOP_CYCLE_SEC)}


# Point lost: he scowls, tugs his gat down and stamps but stays standing. Only the match-end loot
# phase runs past MATCH_DEFEAT_SLUMP_DELAY_SEC, where he sits down cross-legged and then sulks on a
# loop.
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
	_haul_time = _haul_time + delta if _is_rope_hauling(context) else 0.0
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
	var hit_active := bool(context.get("boss_hit_active", false))
	var hit_step := int(context.get("boss_hit_frame", 0)) if hit_active else -1
	if hit_step != _hit_step_seen:
		_hit_step_seen = hit_step
		_hit_step_time = 0.0
	else:
		_hit_step_time += delta
	# A direction change hidden by a stun, result, dash, rope, summon or ball contact re-faces
	# silently instead of queueing a late spin.
	var busy := (
		stunned
		or result_key != ""
		or bool(context.get("boss_dash_active", false))
		or hit_active
		or _is_rope_throwing(context)
		or _is_rope_hauling(context)
		or bool(context.get("boss_patrol_guards_summon_active", false))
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


# A facing change that holds for TURN_HOLD_SEC plays the spin; while another pose hides the body
# he re-faces at once.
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
