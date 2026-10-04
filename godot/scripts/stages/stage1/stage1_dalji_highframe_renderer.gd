extends RefCounted

# Stage 1 Dalji high-frame battle sprites (HF-D4 sheets in the run's design, 2026-10-04).
#
# Every pose is the run sheet's Dalji from native AutoSprite frames: the shipped
# v15 run take and v2 paengi video (kept from HF-D2), and new takes that each
# start from the run character's own standing frame (or the previous take's last
# frame), so one design carries into every in-between frame.
# prepare_stage1_dalji_highframe_sprites.py keeps the distinct native frames of
# each motion's chosen span and draws them into 320 px cells, so the feet sit on
# SOURCE_GROUND_ANCHOR in every cell of every sheet and every pose keeps the run's
# in-game body size (about 96 px).
# MOTION_GRIDS declares each atlas grid (columns, rows, frames) and matches the
# packing manifests.
#
# Loops pick a cell from loop time, one-shots from motion progress. The shared
# per-boss counters (boss_sprite_frame, boss_hit_frame, boss_result_frame, ...)
# are other bosses' clocks too, so they only seed the fallback clocks here.
#
# Textures are made resident by the stage-entry owner (battle_resources Dalji
# specs, imported BPTC) and only looked up here; draw never loads.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const DaljiSpinningTopState := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_skill_state.gd")
const DaljiWhipState := preload("res://scripts/stages/stage1/stage1_dalji_whip_skill_state.gd")

const POSE_KEYS := [
	"walk_right", "walk_left", "idle", "hit", "dash_right", "dash_left", "turn", "stun",
	"whip", "paengi", "victory", "victory_loop", "defeat", "defeat_slump", "defeat_loop",
]
const POSE_PATHS := {
	"walk_right": BattleBossSpritePaths.DALJI_BOSS_WALK_RIGHT_PATH,
	"walk_left": BattleBossSpritePaths.DALJI_BOSS_WALK_LEFT_PATH,
	"idle": BattleBossSpritePaths.DALJI_BOSS_IDLE_PATH,
	"hit": BattleBossSpritePaths.DALJI_BOSS_ATTACK_PATH,
	"dash_right": BattleBossSpritePaths.DALJI_BOSS_DASH_PATH,
	"dash_left": BattleBossSpritePaths.DALJI_BOSS_DASH_LEFT_PATH,
	"turn": BattleBossSpritePaths.DALJI_BOSS_TURN_PATH,
	"stun": BattleBossSpritePaths.DALJI_BOSS_STUN_PATH,
	"whip": BattleBossSpritePaths.DALJI_BOSS_WHIP_PATH,
	"paengi": BattleBossSpritePaths.DALJI_BOSS_PAENGI_TOP_WHIP_PATH,
	"victory": BattleBossSpritePaths.DALJI_BOSS_VICTORY_REACTION_PATH,
	"victory_loop": BattleBossSpritePaths.DALJI_BOSS_VICTORY_LOOP_PATH,
	"defeat": BattleBossSpritePaths.DALJI_BOSS_DEFEAT_PATH,
	"defeat_slump": BattleBossSpritePaths.DALJI_BOSS_DEFEAT_SLUMP_PATH,
	"defeat_loop": BattleBossSpritePaths.DALJI_BOSS_DEFEAT_LOOP_PATH,
}

# Declared atlas grids (columns, rows, frames), from
# docs/art_candidates/dalji_highframe_canon_20261004/dalji_highframe_runtime_manifest_v4.json
# (the run pair and paengi rows repeat the HF-D2 v2 manifest).
# Cells run left to right, top to bottom; trailing cells may be empty.
const MOTION_GRIDS := {
	"walk_right": Vector3i(6, 8, 47),
	"walk_left": Vector3i(6, 8, 47),
	"idle": Vector3i(4, 7, 28),
	"hit": Vector3i(4, 6, 23),
	"dash_right": Vector3i(3, 6, 18),
	"dash_left": Vector3i(3, 6, 18),
	"turn": Vector3i(3, 4, 12),
	"stun": Vector3i(4, 7, 28),
	"whip": Vector3i(3, 4, 12),
	"paengi": Vector3i(4, 8, 32),
	"victory": Vector3i(4, 6, 23),
	"victory_loop": Vector3i(4, 7, 28),
	"defeat": Vector3i(3, 4, 12),
	"defeat_slump": Vector3i(3, 5, 13),
	"defeat_loop": Vector3i(4, 7, 28),
}
const SOURCE_CELL_SIZE := 320.0
# Every source's feet point lands here in the 320 px cell.
const SOURCE_GROUND_ANCHOR := Vector2(160.0, 261.25)
# One cell -> 150 canvas px draws the 204.8 px packed body 96 px tall, the size
# of the old in-game sheets.
const CELL_DRAW_SIZE := 150.0
# The feet sit this far below the legacy 96x112 visual centre. Lower than the
# old run sheet so the head clears the top mini scoreboard when Dalji is centred.
const FOOT_BELOW_CENTER := 70.0
# The 96x112 body rect that shadow and status overlays follow, placed on the feet.
const BODY_RECT_SIZE := Vector2(96.0, 112.0)
const BODY_RECT_TOP_ABOVE_FEET := 100.0
# Stun stars orbit just above the drawn head instead of the paddle.
const STUN_STAR_ABOVE_FEET := 92.0

# Loops play at the speed AutoSprite rendered them (24 fps native spans).
const WALK_CYCLE_SEC := 48.0 / 24.0
const IDLE_CYCLE_SEC := 55.0 / 24.0
const HIT_STEP_COUNT := 8
const HIT_STEP_SEC := 0.075
const DASH_FALLBACK_CYCLE_SEC := 0.48
const TURN_DURATION_SEC := 0.44
const TURN_HOLD_SEC := 0.08
const TURN_HOP_PX := 4.0
const STUN_CYCLE_SEC := 55.0 / 24.0
# The shared result context runs 8 steps of 0.18 s and then holds; each
# one-shot reaction spans that same time.
const RESULT_ONCE_SEC := 1.44
const VICTORY_LOOP_CYCLE_SEC := 55.0 / 24.0
const DEFEAT_LOOP_CYCLE_SEC := 55.0 / 24.0
# A lost point's result ends with the scoreboard, so only the match-end loot
# phase lasts long enough to reach the sit-down slump.
const MATCH_DEFEAT_SLUMP_DELAY_SEC := ScoreboardState.SCOREBOARD_TOTAL_DURATION + 0.05
const SKILL_FRAMES_PER_SEC := 60.0
const POST_STUN_STEP_SEC := DaljiWhipState.WHIP_POST_STUN_FRAMES / SKILL_FRAMES_PER_SEC / DaljiWhipState.WHIP_FRAME_COUNT
const MOVING_THRESHOLD := 0.16
const MOVE_RELEASE_SEC := 0.12
# Switch tip (whip-cord origin) per paengi cell, in 320 px runtime-cell coords: where the
# drawn lash leaves the switch (the raised handle's cap, then where the lash meets her body,
# then the stick end on the chest line), so the cord starts at the drawn stick end and the
# first whip's cord stays off her face (packing tool PAENGI_STICK_END_TIPS, manifest v2).
const PAENGI_STICK_TIP_POINTS := [
	Vector2(112.5, 84.5), Vector2(110.0, 86.0), Vector2(107.0, 88.0), Vector2(96.5, 98.0),
	Vector2(91.0, 118.5), Vector2(130.0, 192.0), Vector2(140.0, 205.0), Vector2(188.0, 252.0),
	Vector2(149.0, 182.0), Vector2(147.0, 182.0), Vector2(146.0, 182.0), Vector2(146.0, 182.0),
	Vector2(146.0, 182.0), Vector2(146.0, 182.0), Vector2(146.0, 182.0), Vector2(146.0, 182.0),
	Vector2(146.0, 182.0), Vector2(146.0, 182.0), Vector2(146.0, 182.0), Vector2(146.0, 182.0),
	Vector2(146.0, 182.0), Vector2(146.0, 182.0), Vector2(146.0, 182.0), Vector2(146.0, 182.0),
	Vector2(222.5, 174.5), Vector2(222.5, 174.5), Vector2(222.5, 174.5), Vector2(222.5, 174.5),
	Vector2(222.5, 174.5), Vector2(222.5, 173.5), Vector2(222.5, 173.5), Vector2(222.5, 173.5),
]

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
var _post_stun_step_seen := -1
var _post_stun_step_time := 0.0
var _stun_time := 0.0
var _result_key := ""
var _result_time := 0.0
var _last_draw_msec := 0
var time_sec := 0.0


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


# Loads one sheet per call. The battle owner already makes these resident at
# stage entry; this path serves tests and owners that prewarm the renderer.
# Imported first: load_texture decodes the source PNG into an uncompressed
# ImageTexture in editor runs (about 4x the BPTC VRAM).
func prewarm_assets_step() -> bool:
	if _prewarm_step_index >= POSE_KEYS.size():
		_prewarm_step_index = 0
		return true
	var key := str(POSE_KEYS[_prewarm_step_index])
	var texture := ProjectResourceLoader.load_imported_texture(str(POSE_PATHS.get(key, "")))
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
	_post_stun_step_seen = -1
	_post_stun_step_time = 0.0
	_stun_time = 0.0
	_result_key = ""
	_result_time = 0.0
	_last_draw_msec = 0


# One draw: advance the renderer clocks, pick the pose and resolve its cell.
# Returns {} when the pose texture is not resident, so the caller falls back
# without loading anything during draw.
func select(context: Dictionary, center_x: float) -> Dictionary:
	var delta := _consume_draw_delta()
	_update_motion_state(delta, center_x, context)
	var pose := _select_pose(context)
	var key := str(pose.get("key", "idle"))
	var texture := _resident_texture(key)
	if texture == null:
		return {}
	var source_rect := _get_cell_rect(texture, key, int(pose.get("frame", 0)))
	if source_rect.size.x <= 0.0 or source_rect.size.y <= 0.0:
		return {}
	return {
		"texture": texture,
		"source_rect": source_rect,
		"key": key,
		"frame": int(pose.get("frame", 0)),
		"hop": _get_turn_hop_offset() if key == "turn" else 0.0,
	}


# The drawn cell for feet at `feet` (canvas coords): one scale, one anchor.
static func cell_target_rect(feet: Vector2) -> Rect2:
	var scale := CELL_DRAW_SIZE / SOURCE_CELL_SIZE
	return Rect2(feet - SOURCE_GROUND_ANCHOR * scale, Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE))


# Feet point below the legacy 96x112 visual centre (boss centre plus the shared
# visual-centre offset and the post-whip bob).
static func feet_from_visual_center(visual_center: Vector2) -> Vector2:
	return visual_center + Vector2(0.0, FOOT_BELOW_CENTER)


static func body_rect(feet: Vector2) -> Rect2:
	return Rect2(feet - Vector2(BODY_RECT_SIZE.x * 0.5, BODY_RECT_TOP_ABOVE_FEET), BODY_RECT_SIZE)


static func stun_star_center(feet: Vector2) -> Vector2:
	return feet - Vector2(0.0, STUN_STAR_ABOVE_FEET)


# The spinning-top renderer anchors its procedural cord here, so the cord
# leaves the switch Dalji is drawn holding in the current paengi cell.
static func paengi_stick_tip(context: Dictionary, visual_center: Vector2) -> Vector2:
	var cell := _once_cell_for(_grid_count("paengi"), paengi_progress(context))
	var points: Array = PAENGI_STICK_TIP_POINTS
	var tip: Vector2 = points[clampi(cell, 0, points.size() - 1)]
	var scale := CELL_DRAW_SIZE / SOURCE_CELL_SIZE
	return feet_from_visual_center(visual_center) + (tip - SOURCE_GROUND_ANCHOR) * scale


# Paengi progress comes only from context so the cord helper and the drawn
# cell always agree: the continuous whip timer while a hit cycle runs, else the
# shared 32-step frame.
static func paengi_progress(context: Dictionary) -> float:
	var timer := float(context.get("stage1_spinning_top_whip_timer", 0.0))
	if timer > 0.0:
		# 분노 시전은 팽이 하나를 12프레임에 친다(상태가 그 시전의 주기를 싣는다). 없으면 기본 36.
		var cycle_frames := float(context.get("stage1_spinning_top_whip_frames", DaljiSpinningTopState.PER_HIT_WHIP_FRAMES))
		return clampf(1.0 - timer / maxf(1.0, cycle_frames), 0.0, 0.999)
	var steps := float(DaljiSpinningTopState.PAENGI_SPRITE_FRAME_COUNT)
	return clampf(float(int(context.get("boss_paengi_top_whip_frame", 0))) / steps, 0.0, 0.999)


# The sangmo spin follows the whip skill's visual angle (published through the
# active and deactivation phases), one full turn per sheet loop.
static func whip_progress(context: Dictionary) -> float:
	return fposmod(float(context.get("boss_whip_deactivation_angle_degrees", 0.0)), 360.0) / 360.0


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
	if _is_stunned(context):
		return {"key": "stun", "frame": _loop_cell("stun", _stun_time, STUN_CYCLE_SEC)}
	if bool(context.get("boss_whip_post_stun_active", false)):
		return {"key": "stun", "frame": _once_cell("stun", _post_stun_progress(context))}
	if bool(context.get("boss_dash_active", false)):
		var direction := int(context.get("boss_dash_direction", 0))
		if direction == 0:
			direction = _facing
		var dash_key := "dash_left" if direction < 0 else "dash_right"
		return {"key": dash_key, "frame": _dash_frame(dash_key, context)}
	if bool(context.get("boss_paengi_top_whip_active", false)):
		return {"key": "paengi", "frame": _once_cell("paengi", paengi_progress(context))}
	if bool(context.get("boss_whip_active", false)):
		return {"key": "whip", "frame": _once_cell("whip", whip_progress(context))}
	if bool(context.get("boss_hit_active", false)):
		return {"key": "hit", "frame": _once_cell("hit", _hit_progress(context))}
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


# Point won: the cheer plays once and she keeps celebrating on the loop, whose
# first cell is the cheer's final pose.
func _victory_pose(elapsed: float) -> Dictionary:
	if elapsed < RESULT_ONCE_SEC:
		return {"key": "victory", "frame": _once_cell("victory", elapsed / RESULT_ONCE_SEC)}
	return {"key": "victory_loop", "frame": _loop_cell("victory_loop", elapsed - RESULT_ONCE_SEC, VICTORY_LOOP_CYCLE_SEC)}


# Point lost: she pouts and stamps but stays standing. Only the match-end loot
# phase runs past MATCH_DEFEAT_SLUMP_DELAY_SEC, where she plops down and then
# sulks on a loop that starts from the slump's final pose.
func _defeat_pose(elapsed: float) -> Dictionary:
	if elapsed < MATCH_DEFEAT_SLUMP_DELAY_SEC:
		return {"key": "defeat", "frame": _once_cell("defeat", elapsed / RESULT_ONCE_SEC)}
	var slump_elapsed := elapsed - MATCH_DEFEAT_SLUMP_DELAY_SEC
	if slump_elapsed < RESULT_ONCE_SEC:
		return {"key": "defeat_slump", "frame": _once_cell("defeat_slump", slump_elapsed / RESULT_ONCE_SEC)}
	return {"key": "defeat_loop", "frame": _loop_cell("defeat_loop", slump_elapsed - RESULT_ONCE_SEC, DEFEAT_LOOP_CYCLE_SEC)}


# Ball contact runs on the shared state's steps, which can start mid-way for an
# anticipated strike; inside each step this renderer's clock fills the cells.
func _hit_progress(context: Dictionary) -> float:
	if context.has("boss_hit_progress"):
		return float(context.get("boss_hit_progress", 0.0))
	var steps := maxi(1, int(context.get("boss_hit_frame_count", HIT_STEP_COUNT)))
	var step_sec := maxf(0.001, float(context.get("boss_hit_frame_speed", HIT_STEP_SEC)))
	var within := clampf(_hit_step_time / step_sec, 0.0, 0.999)
	return (float(int(context.get("boss_hit_frame", 0))) + within) / float(steps)


# The whip skill publishes its 0.5 s post-whip stun as 8 steps; the renderer
# clock fills each step so the dizzy cells keep moving.
func _post_stun_progress(context: Dictionary) -> float:
	var steps := float(DaljiWhipState.WHIP_FRAME_COUNT)
	var within := clampf(_post_stun_step_time / POST_STUN_STEP_SEC, 0.0, 0.999)
	return clampf((float(int(context.get("boss_whip_post_stun_frame", 0))) + within) / steps, 0.0, 0.999)


func _dash_frame(key: String, context: Dictionary) -> int:
	# The shared AI publishes a continuous progress; its 4-step boss_dash_frame
	# would skip most of the sheet.
	if context.has("boss_dash_progress"):
		return _once_cell(key, float(context.get("boss_dash_progress", 0.0)))
	return _loop_cell(key, time_sec, DASH_FALLBACK_CYCLE_SEC)


# Every stun source (central status, Ragnarok, shrapnel armor, grenade) raises
# active_item_boss_stun_active; the other keys keep replay snapshots honest.
func _is_stunned(context: Dictionary) -> bool:
	return (
		bool(context.get("active_item_boss_stun_active", false))
		or bool(context.get("status_boss_stun_active", false))
		or bool(context.get("ragnarok_hammer_boss_stun_active", false))
		or ElectricStunVisual.is_active(context)
	)


static func _grid_count(key: String) -> int:
	var grid: Vector3i = MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
	return maxi(1, grid.z)


func _motion_frame_counts() -> Dictionary:
	var counts := {}
	for key in POSE_KEYS:
		counts[str(key)] = _grid_count(str(key))
	return counts


static func _once_cell_for(count: int, progress: float) -> int:
	return clampi(int(floor(clampf(progress, 0.0, 1.0) * float(count))), 0, count - 1)


func _once_cell(key: String, progress: float) -> int:
	return _once_cell_for(_grid_count(key), progress)


func _loop_cell(key: String, elapsed: float, cycle_sec: float) -> int:
	var count := _grid_count(key)
	return int(floor(maxf(0.0, elapsed) / cycle_sec * float(count))) % count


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


# center_x is the paddle centre without shake, so a screen shake never reads
# as travel or a direction change.
func _update_motion_state(delta: float, center_x: float, context: Dictionary) -> void:
	if _last_center_x == INF:
		_last_center_x = center_x
	var dx := center_x - _last_center_x
	_last_center_x = center_x
	var moving_now := absf(dx) > MOVING_THRESHOLD or bool(context.get("boss_is_walking", false))
	var item_stunned := _is_stunned(context)
	_stun_time = _stun_time + delta if item_stunned else 0.0
	var result_key := ""
	if bool(context.get("boss_defeat_active", false)):
		result_key = "defeat"
	elif bool(context.get("boss_victory_active", false)):
		result_key = "victory"
	if result_key != _result_key:
		_result_key = result_key
		_result_time = 0.0
	if result_key != "":
		_result_time += delta
	# A direction change hidden by a stun, result, dash, skill or ball contact
	# re-faces silently instead of queueing a late twirl.
	var busy := (
		item_stunned
		or bool(context.get("boss_whip_post_stun_active", false))
		or result_key != ""
		or bool(context.get("boss_dash_active", false))
		or bool(context.get("boss_paengi_top_whip_active", false))
		or bool(context.get("boss_whip_active", false))
		or bool(context.get("boss_whip_deactivation_active", false))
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
	_walk_time = _walk_time + delta if _is_moving else 0.0
	var hit_step := int(context.get("boss_hit_frame", 0)) if bool(context.get("boss_hit_active", false)) else -1
	if hit_step != _hit_step_seen:
		_hit_step_seen = hit_step
		_hit_step_time = 0.0
	else:
		_hit_step_time += delta
	var post_stun_step := int(context.get("boss_whip_post_stun_frame", 0)) if bool(context.get("boss_whip_post_stun_active", false)) else -1
	if post_stun_step != _post_stun_step_seen:
		_post_stun_step_seen = post_stun_step
		_post_stun_step_time = 0.0
	else:
		_post_stun_step_time += delta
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
		_turn_active = _resident_texture("turn") != null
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
