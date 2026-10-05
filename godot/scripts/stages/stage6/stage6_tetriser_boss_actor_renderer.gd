extends RefCounted

const Geometry := preload("res://scripts/stages/stage6/stage6_tetriser_geometry.gd")

const HitFlashVisual := preload("res://scripts/status/boss_hit_flash_visual.gd")
const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")

# Stage 6 boss actor renderer (runtime variant id stays tetriser; the boss is 돌무지 장군).
#
# 돌무지 장군 칠한 치비 고프레임(2026-10-05 보스 기준, docs/sprites/stage6_dolmuji.md): 얼굴 없는 돌탑 머리(삐죽한
# 머릿돌 아래 호박빛 눈 틈·희미하게 빛나는 금 입·굵은 먹선)의 돌탑 치비가 모든 모션에서 같은 정면 한발 기준 자세·같은 768 카메라의 원본
# 프레임을 320 칸에 담는다. 칸은 MOTION_GRIDS 로 선언하고 반복은 주기 시간, 한 번 재생은 진행도로 고른다. 모든 칸을
# 한 배율·한 발 앵커로 그려서 포즈가 바뀌어도 몸 크기가 튀지 않는다. 몸 사각형(get_visual_rect, 128 x 천하대장군
# 배율)과 그 중심·위 띠 클램프는 그대로라 상태 표시·와이드 배치는 그대로다.
# 우선순위: defeat > victory > stun > dash > 레이저 > 포효(천하대장군 등장·수정 방패 형성)
# > 돌 부르기(돌방패·낙석 조립) > 공 받아치기 > 회전 > walk > idle.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const GuardState := preload("res://scripts/stages/stage6/stage6_tetriser_guard_state.gd")
const SuperState := preload("res://scripts/stages/stage6/stage6_tetriser_super_state.gd")

const SHEET_DIR := "res://assets/sprites/bosses/stage6_dolmuji/"
const SHEET_PATHS := {
	"idle": SHEET_DIR + "dolmuji_idle_chibi_hf_v2_5x7.png",
	"walk": SHEET_DIR + "dolmuji_walk_chibi_hf_v2_4x6.png",
	"hit": SHEET_DIR + "dolmuji_hit_chibi_hf_v2_4x6.png",
	"cast_summon": SHEET_DIR + "dolmuji_cast_summon_chibi_hf_v2_5x6.png",
	"cast_roar": SHEET_DIR + "dolmuji_cast_roar_chibi_hf_v2_4x8.png",
	"cast_beam": SHEET_DIR + "dolmuji_cast_beam_chibi_hf_v2_6x6.png",
	"dash_left": SHEET_DIR + "dolmuji_dash_left_chibi_hf_v2_4x7.png",
	"dash_right": SHEET_DIR + "dolmuji_dash_right_chibi_hf_v2_4x6.png",
	"turn": SHEET_DIR + "dolmuji_turn_chibi_hf_v2_6x6.png",
	"stun": SHEET_DIR + "dolmuji_stun_chibi_hf_v2_5x8.png",
	"victory": SHEET_DIR + "dolmuji_victory_chibi_hf_v2_6x6.png",
	"victory_loop": SHEET_DIR + "dolmuji_victory_loop_chibi_hf_v2_6x7.png",
	"defeat": SHEET_DIR + "dolmuji_defeat_chibi_hf_v2_4x6.png",
	"defeat_slump": SHEET_DIR + "dolmuji_defeat_slump_chibi_hf_v2_3x4.png",
	"defeat_loop": SHEET_DIR + "dolmuji_defeat_loop_chibi_hf_v2_6x7.png",
}
# Prewarm order, one texture per loading step.
const STATE_ORDER := [
	"idle",
	"walk",
	"hit",
	"cast_summon",
	"cast_roar",
	"cast_beam",
	"dash_left",
	"dash_right",
	"turn",
	"stun",
	"victory",
	"victory_loop",
	"defeat",
	"defeat_slump",
	"defeat_loop",
]
# Declared atlas grids (columns, rows, frames), copied from
# docs/art_candidates/dolmuji_chibi_highframe_20261005/dolmuji_chibi_highframe_runtime_manifest_v2.json.
# Cells run left to right, top to bottom; trailing cells may be empty. Never inferred from texture size.
const MOTION_GRIDS := {
	"idle": Vector3i(5, 7, 35),
	"walk": Vector3i(4, 6, 23),
	"hit": Vector3i(4, 6, 21),
	"cast_summon": Vector3i(5, 6, 29),
	"cast_roar": Vector3i(4, 8, 31),
	"cast_beam": Vector3i(6, 6, 36),
	"dash_left": Vector3i(4, 7, 28),
	"dash_right": Vector3i(4, 6, 22),
	"turn": Vector3i(6, 6, 36),
	"stun": Vector3i(5, 8, 40),
	"victory": Vector3i(6, 6, 36),
	"victory_loop": Vector3i(6, 7, 42),
	"defeat": Vector3i(4, 6, 23),
	"defeat_slump": Vector3i(3, 4, 11),
	"defeat_loop": Vector3i(6, 7, 41),
}
# Laser: the crouch with the amber glow gathering plays while the beam charges (cells before
# BEAM_FIRE_CELL); the forward push, the blazing hold and the rise back play while it fires.
const BEAM_FIRE_CELL := 11
# Dashes: lean in, the held lunge, then standing back up. Vector2i(first lunge cell, first stand-up cell).
const DASH_SEGMENT_CELLS := {
	"dash_left": Vector2i(4, 24),
	"dash_right": Vector2i(3, 19),
}
const DASH_IN_PROGRESS := 0.18
const DASH_OUT_PROGRESS := 0.82
# Every cell is the 768px AutoSprite camera scaled to 320px, so the feet of the front-step anchor
# sit on SOURCE_GROUND_ANCHOR in every sheet.
const SOURCE_CELL_SIZE := 320.0
const SOURCE_GROUND_ANCHOR := Vector2(159.583, 268.75)
# One camera cell -> 140 game px keeps the anchor body (cap stone to soles, 214 cell px)
# about 94 game px tall, inside the boss standard's 86-96 band. The anchor feet are (383, 645)
# in the 768px camera.
const CELL_DRAW_SIZE := 140.0
# The feet stay where the 2026-09-25 sheets put them: 55 px below the body rect centre.
const FOOT_BELOW_CENTER := 55.0
const DRAW_SIZE := Vector2(128.0, 128.0)
const VISUAL_CENTER_Y_OFFSET := 16.0
const MOVING_THRESHOLD := 0.16
const MOVE_RELEASE_SEC := 0.12
# Loop lengths in seconds.
const WALK_CYCLE_SEC := 0.96
const IDLE_CYCLE_SEC := 1.6
const STUN_CYCLE_SEC := 1.9
const VICTORY_LOOP_CYCLE_SEC := 1.9
const DEFEAT_LOOP_CYCLE_SEC := 1.7
# Ball contact follows the shared animation state's 8 steps of 0.075 s.
const HIT_STEP_COUNT := 8
const HIT_STEP_SEC := 0.075
# Stone guard bars and falling stones assemble cell by cell over this long (the tetromino owner
# uses the same 1.0 s); the two-fist slam spans it once.
const SUMMON_CAST_SEC := GuardState.ASSEMBLY_TOTAL_SEC
# The 천하대장군 roar spans the super intro.
const SUPER_INTRO_SEC := SuperState.INTRO_SEC
# Used only when a dash publishes no progress (loops the held lunge).
const DASH_FALLBACK_CYCLE_SEC := 0.48
# The direction change is a millstone grind (the cap stone and the stone rings turn one by one with the
# feet planted), heavier than the other bosses' 0.48 s twirl.
const TURN_DURATION_SEC := 0.7
const TURN_HOLD_SEC := 0.08
# The shared result context runs 8 steps of 0.18 s and then holds; each one-shot reaction spans it.
const RESULT_ONCE_SEC := 1.44
const SLUMP_ONCE_SEC := 0.60
# A lost point's result ends with the scoreboard, so only the match-end loot phase lasts long enough
# to reach the sit-down slump.
const MATCH_DEFEAT_SLUMP_DELAY_SEC := ScoreboardState.SCOREBOARD_TOTAL_DURATION + 0.05
const ASSEMBLING_LISTS := ["stage6_tetriser_guard_blocks", "stage6_tetriser_tetrominoes"]
const PLACEHOLDER_FILL := Color(0.47, 0.67, 1.0, 0.92)

var _textures: Dictionary = {}
var _loaded := false
var _prewarm_idx := 0
var _last_center_x := INF
var _facing := 1
var _is_moving := false
var _move_release := 0.0
var _last_msec := 0
var _time := 0.0
var _pending_facing := 0
var _pending_facing_time := 0.0
var _turn_active := false
var _turn_time := 0.0
var _idle_time := 0.0
var _walk_time := 0.0
var _hit_step_seen := -1
var _hit_step_time := 0.0
var _stun_time := 0.0
var _summon_time := 0.0
var _roar_time := 0.0
var _result_key := ""
var _result_time := 0.0
var _selected_pose: Dictionary = {}
var _enraged_body_modulate := Color.WHITE
var _enraged_glow := Color(1.0, 1.0, 1.0, 0.0)
var status_overlay_renderer: Object = StatusEffectOverlayRenderer.new()


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if _loaded:
		return true
	if _prewarm_idx >= STATE_ORDER.size():
		_loaded = true
		_prewarm_idx = 0
		return true
	var key: String = STATE_ORDER[_prewarm_idx]
	# The editor-imported BPTC texture, so loading never decodes the source PNG in the warmup frame.
	# The shared loader still falls back to the source when no import artifact exists (fresh checkout/tests).
	var texture: Texture2D = ProjectResourceLoader.load_imported_texture(str(SHEET_PATHS[key]))
	var grid: Vector3i = MOTION_GRIDS[key]
	if texture != null and texture.get_size() != Vector2(grid.x, grid.y) * SOURCE_CELL_SIZE:
		push_error("Dolmuji atlas is outside its declared grid: " + key)
	_textures[key] = texture
	_prewarm_idx += 1
	if _prewarm_idx >= STATE_ORDER.size():
		_loaded = true
		_prewarm_idx = 0
		return true
	return false


func reset() -> void:
	_last_center_x = INF
	_facing = 1
	_is_moving = false
	_move_release = 0.0
	_last_msec = 0
	_time = 0.0
	_pending_facing = 0
	_pending_facing_time = 0.0
	_turn_active = false
	_turn_time = 0.0
	_idle_time = 0.0
	_walk_time = 0.0
	_hit_step_seen = -1
	_hit_step_time = 0.0
	_stun_time = 0.0
	_summon_time = 0.0
	_roar_time = 0.0
	_result_key = ""
	_result_time = 0.0
	_selected_pose = {}


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null:
		return
	_ensure_textures()
	var dt: float = _consume_dt()
	_time += dt

	var visual_rect := get_visual_rect(context, shake_offset)
	var center := visual_rect.get_center()

	_update_motion_state(dt, center.x, context)

	var super_scale: float = maxf(1.0, float(context.get("stage6_tetriser_super_scale", 1.0)))
	var draw_size := visual_rect.size

	# 탑 분노 전투 몸통 붉은 기운(기획서 결정 1). _draw_frame 은 컨텍스트를 받지 않아 먼저 담아 둔다.
	_enraged_body_modulate = BossEnragedVisual.body_modulate(context)
	_enraged_glow = BossEnragedVisual.glow_modulate(context)
	var state: String = _select_state(context)
	var flash_token: Variant = HitFlashVisual.begin_body_flash(canvas, context)
	_draw_frame(canvas, state, _frame_for_state(state, context), center, draw_size)
	HitFlashVisual.end_body_flash(canvas, flash_token)
	draw_status_overlays(canvas, context, shake_offset, super_scale)


func get_visual_rect(context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> Rect2:
	var boss_pos := Geometry.boss_position(context)
	var boss_size := _as_vector2(context.get("boss_paddle_size", Geometry.DEFAULT_BOSS_SIZE), Geometry.DEFAULT_BOSS_SIZE)
	var hitbox_h := float(context.get("boss_hitbox_height", boss_size.y))
	var draw_size := DRAW_SIZE * maxf(1.0, float(context.get("stage6_tetriser_super_scale", 1.0)))
	var center := Vector2(boss_pos.x + boss_size.x * 0.5, boss_pos.y + hitbox_h * 0.5 + VISUAL_CENTER_Y_OFFSET) + shake_offset
	# The 49px collision row alone does not clear the 128/256px sprite.
	# Keep the complete body below the floating top strip, including shake.
	var field_width := Geometry.width(context)
	if Geometry.Policy.is_full_bleed(field_width):
		center.y = maxf(center.y, Geometry.Policy.get_boss_lane_y(field_width) + draw_size.y * 0.5)
	return Rect2(center - draw_size * 0.5, draw_size)


func draw_status_overlays(
	canvas: CanvasItem,
	context: Dictionary,
	shake_offset: Vector2 = Vector2.ZERO,
	visual_scale: float = 1.0
) -> void:
	if status_overlay_renderer == null or not status_overlay_renderer.has_method("draw_boss_status_overlays"):
		return
	var boss_pos := Geometry.boss_position(context)
	var boss_size := _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	var hitbox_height := float(context.get("boss_hitbox_height", boss_size.y))
	var clamped_visual_scale := maxf(1.0, visual_scale)
	var legacy_center_y := boss_pos.y + hitbox_height * 0.5 + VISUAL_CENTER_Y_OFFSET + shake_offset.y
	var body_shift_y := get_visual_rect(context, shake_offset).get_center().y - legacy_center_y
	status_overlay_renderer.draw_boss_status_overlays(
		canvas,
		context,
		boss_pos,
		boss_size,
		hitbox_height,
		shake_offset,
		{
			"marker_scale": clamped_visual_scale,
			"extra_y_offset": body_shift_y - (DRAW_SIZE.y * (clamped_visual_scale - 1.0)) * 0.5,
		}
	)


# draw() asks for the state and then its frame; both read one pose selection per frame.
func _select_state(context: Dictionary) -> String:
	_selected_pose = _select_pose(context)
	return str(_selected_pose.get("key", "idle"))


func _frame_for_state(state: String, context: Dictionary) -> int:
	if str(_selected_pose.get("key", "")) != state:
		_selected_pose = _select_pose(context)
	return int(_selected_pose.get("frame", 0))


func _select_pose(context: Dictionary) -> Dictionary:
	if bool(context.get("boss_defeat_active", false)):
		return _defeat_pose(_result_elapsed(context))
	if bool(context.get("boss_victory_active", false)):
		return _victory_pose(_result_elapsed(context))
	if _is_stunned(context):
		return {"key": "stun", "frame": _loop_cell("stun", _stun_time, STUN_CYCLE_SEC)}
	if bool(context.get("boss_dash_active", false)):
		# Dashes have native left/right sheets: the declared facing, then the tracked facing.
		var declared_facing: int = int(context.get("boss_facing", 0))
		var dash_direction: int = declared_facing if declared_facing != 0 else _facing
		var dash_key := "dash_left" if dash_direction < 0 else "dash_right"
		return {"key": dash_key, "frame": _dash_cell(dash_key, context)}
	# Skill casts outrank the plain contact swing.
	var laser := _as_dictionary(context.get("stage6_tetriser_laser", {}))
	if not laser.is_empty():
		var laser_progress: float = float(laser.get("progress", 0.0))
		if str(laser.get("state", "")) == "charging":
			return {"key": "cast_beam", "frame": _segment_cell(0, BEAM_FIRE_CELL, laser_progress)}
		return {"key": "cast_beam", "frame": _segment_cell(BEAM_FIRE_CELL, _frame_count("cast_beam"), laser_progress)}
	if bool(context.get("stage6_tetriser_super_intro", false)):
		return {"key": "cast_roar", "frame": _once_cell("cast_roar", _roar_time / SUPER_INTRO_SEC)}
	if str(context.get("stage6_tetriser_crystal_shield_phase", "")) == "forming":
		return {"key": "cast_roar", "frame": _once_cell("cast_roar", float(context.get("stage6_tetriser_crystal_shield_progress", 0.0)))}
	if _is_summoning(context):
		return {"key": "cast_summon", "frame": _once_cell("cast_summon", _summon_time / SUMMON_CAST_SEC)}
	if bool(context.get("boss_hit_active", false)):
		return {"key": "hit", "frame": _once_cell("hit", _hit_progress(context))}
	if _turn_active:
		return {"key": "turn", "frame": _once_cell("turn", _turn_time / TURN_DURATION_SEC)}
	if _is_moving or bool(context.get("boss_is_walking", false)):
		return {"key": "walk", "frame": _loop_cell("walk", _walk_time, WALK_CYCLE_SEC)}
	return {"key": "idle", "frame": _loop_cell("idle", _idle_time, IDLE_CYCLE_SEC)}


# The result state's own clock wins when it is published; otherwise this renderer's clock,
# restarted whenever a result begins, stands in.
func _result_elapsed(context: Dictionary) -> float:
	return maxf(0.0, float(context.get("boss_result_elapsed", _result_time)))


# Point won: the hop and fist flex play once, then he keeps laughing on the loop whose first cell is
# the flex's final pose.
func _victory_pose(elapsed: float) -> Dictionary:
	if elapsed < RESULT_ONCE_SEC:
		return {"key": "victory", "frame": _once_cell("victory", elapsed / RESULT_ONCE_SEC)}
	return {"key": "victory_loop", "frame": _loop_cell("victory_loop", elapsed - RESULT_ONCE_SEC, VICTORY_LOOP_CYCLE_SEC)}


# Point lost: he stays standing. Only the match-end loot phase runs past
# MATCH_DEFEAT_SLUMP_DELAY_SEC, where he sits down and then sulks on a loop.
func _defeat_pose(elapsed: float) -> Dictionary:
	if elapsed < MATCH_DEFEAT_SLUMP_DELAY_SEC:
		return {"key": "defeat", "frame": _once_cell("defeat", elapsed / RESULT_ONCE_SEC)}
	var slump_elapsed := elapsed - MATCH_DEFEAT_SLUMP_DELAY_SEC
	if slump_elapsed < SLUMP_ONCE_SEC:
		return {"key": "defeat_slump", "frame": _once_cell("defeat_slump", slump_elapsed / SLUMP_ONCE_SEC)}
	return {"key": "defeat_loop", "frame": _loop_cell("defeat_loop", slump_elapsed - SLUMP_ONCE_SEC, DEFEAT_LOOP_CYCLE_SEC)}


# Ball contact runs on the shared state's steps, which can start mid-way for an anticipated strike;
# inside each step this renderer's clock fills the cells.
func _hit_progress(context: Dictionary) -> float:
	if context.has("boss_hit_progress"):
		return float(context.get("boss_hit_progress", 0.0))
	var steps := maxi(1, int(context.get("boss_hit_frame_count", HIT_STEP_COUNT)))
	var step_sec := maxf(0.001, float(context.get("boss_hit_frame_speed", HIT_STEP_SEC)))
	var within := clampf(_hit_step_time / step_sec, 0.0, 0.999)
	return (float(int(context.get("boss_hit_frame", 0))) + within) / float(steps)


# Dash progress walks the lean-in, the held lunge and the stand-up; a dash that publishes no
# progress loops the held lunge.
func _dash_cell(key: String, context: Dictionary) -> int:
	var segments: Vector2i = DASH_SEGMENT_CELLS.get(key, Vector2i(0, _frame_count(key)))
	if not context.has("boss_dash_progress"):
		var hold_count := maxi(1, segments.y - segments.x)
		return segments.x + int(floor(_time / DASH_FALLBACK_CYCLE_SEC * float(hold_count))) % hold_count
	var progress := clampf(float(context.get("boss_dash_progress", 0.0)), 0.0, 1.0)
	if progress < DASH_IN_PROGRESS:
		return _segment_cell(0, segments.x, progress / DASH_IN_PROGRESS)
	if progress < DASH_OUT_PROGRESS:
		return _segment_cell(segments.x, segments.y, (progress - DASH_IN_PROGRESS) / (DASH_OUT_PROGRESS - DASH_IN_PROGRESS))
	return _segment_cell(segments.y, _frame_count(key), (progress - DASH_OUT_PROGRESS) / (1.0 - DASH_OUT_PROGRESS))


func _frame_count(key: String) -> int:
	var grid: Vector3i = MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
	return maxi(1, grid.z)


func _motion_frame_counts() -> Dictionary:
	var counts := {}
	for key in STATE_ORDER:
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


func _is_stunned(context: Dictionary) -> bool:
	return bool(context.get("active_item_boss_stun_active", false)) \
		or bool(context.get("status_boss_stun_active", false)) \
		or bool(context.get("ragnarok_hammer_boss_stun_active", false)) \
		or bool(context.get("boss_electric_stun_active", false))


func _is_assembling(context: Dictionary) -> bool:
	for list_key in ASSEMBLING_LISTS:
		var blocks: Variant = context.get(list_key, null)
		if not (blocks is Array):
			continue
		for block in blocks:
			if block is Dictionary and str((block as Dictionary).get("state", "")) == "assembling":
				return true
	return false


# The slam plays once when stones start assembling; stones that keep assembling past it (overlapping
# drops) leave the boss to his other poses instead of holding the last cell.
func _is_summoning(context: Dictionary) -> bool:
	return _summon_time < SUMMON_CAST_SEC and _is_assembling(context)


func _is_casting(context: Dictionary) -> bool:
	return not _as_dictionary(context.get("stage6_tetriser_laser", {})).is_empty() \
		or bool(context.get("stage6_tetriser_super_intro", false)) \
		or str(context.get("stage6_tetriser_crystal_shield_phase", "")) == "forming" \
		or _is_summoning(context)


func _update_motion_state(dt: float, center_x: float, context: Dictionary) -> void:
	var stunned := _is_stunned(context)
	_stun_time = _stun_time + dt if stunned else 0.0
	_summon_time = _summon_time + dt if _is_assembling(context) else 0.0
	_roar_time = _roar_time + dt if bool(context.get("stage6_tetriser_super_intro", false)) else 0.0
	var result_key := ""
	if bool(context.get("boss_defeat_active", false)):
		result_key = "defeat"
	elif bool(context.get("boss_victory_active", false)):
		result_key = "victory"
	if result_key != _result_key:
		_result_key = result_key
		_result_time = 0.0
	elif result_key != "":
		_result_time += dt
	var hit_active: bool = bool(context.get("boss_hit_active", false))
	var hit_step := int(context.get("boss_hit_frame", 0)) if hit_active else -1
	if hit_step != _hit_step_seen:
		_hit_step_seen = hit_step
		_hit_step_time = 0.0
	else:
		_hit_step_time += dt
	# A direction change inside a stun, result, dash, cast or strike is hidden by that pose, so it
	# re-faces silently instead of queueing a late twirl.
	var busy := stunned or result_key != "" or bool(context.get("boss_dash_active", false)) \
		or hit_active or _is_casting(context)
	if busy:
		_turn_active = false
		_turn_time = 0.0
	if is_inf(_last_center_x):
		_last_center_x = center_x
		var declared_facing: int = int(context.get("boss_facing", 0))
		if declared_facing != 0:
			_facing = -1 if declared_facing < 0 else 1
		_is_moving = bool(context.get("boss_is_walking", false))
		if _is_moving:
			_move_release = MOVE_RELEASE_SEC
		return
	var delta_x: float = center_x - _last_center_x
	_last_center_x = center_x
	if absf(delta_x) > MOVING_THRESHOLD:
		_is_moving = true
		_move_release = MOVE_RELEASE_SEC
		_update_requested_facing(dt, -1 if delta_x < 0.0 else 1, busy)
	elif bool(context.get("boss_is_walking", false)):
		_is_moving = true
		_move_release = MOVE_RELEASE_SEC
	else:
		_move_release = maxf(0.0, _move_release - dt)
		if _move_release <= 0.0:
			_is_moving = false
	_idle_time = 0.0 if _is_moving else _idle_time + dt
	_walk_time = _walk_time + dt if _is_moving else 0.0
	if _turn_active:
		_turn_time += dt
		if _turn_time >= TURN_DURATION_SEC:
			_turn_active = false
			_turn_time = 0.0


# A facing change that holds for TURN_HOLD_SEC plays the twirl; while another pose hides the body
# the boss re-faces at once.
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
		_turn_active = _textures.get("turn", null) is Texture2D
		_turn_time = 0.0
		_pending_facing = 0
		_pending_facing_time = 0.0


func _draw_frame(canvas: CanvasItem, state: String, frame: int, center: Vector2, draw_size: Vector2) -> void:
	var key := state
	var texture: Texture2D = _textures.get(key, null)
	if texture == null:
		key = "idle"
		texture = _textures.get("idle", null)
	if texture == null:
		canvas.draw_rect(Rect2(center - draw_size * 0.5, draw_size), PLACEHOLDER_FILL)
		return
	var src := _get_cell_rect(key, frame)
	BossEnragedVisual.draw_body_region(canvas, _enraged_glow, texture, _sheet_target_rect(center, draw_size), src, _enraged_body_modulate)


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


# 모든 칸을 한 배율로 그리고 기준 자세 발 앵커를 몸 중심 아래 FOOT_BELOW_CENTER 에 놓는다(천하대장군 배율이면
# 칸과 발 거리가 함께 커진다).
func _sheet_target_rect(center: Vector2, draw_size: Vector2) -> Rect2:
	var visual_scale := draw_size.y / DRAW_SIZE.y
	var cell_scale := CELL_DRAW_SIZE / SOURCE_CELL_SIZE * visual_scale
	var feet := center + Vector2(0.0, FOOT_BELOW_CENTER * visual_scale)
	return Rect2(feet - SOURCE_GROUND_ANCHOR * cell_scale, Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE) * visual_scale)


func get_debug_sheet_target_rect(center: Vector2, draw_size: Vector2) -> Rect2:
	return _sheet_target_rect(center, draw_size)


func get_debug_sheet_paths() -> Dictionary:
	return SHEET_PATHS.duplicate()


func get_debug_grid_contract() -> Dictionary:
	return {
		"motion_grids": MOTION_GRIDS.duplicate(),
		"source_cell_size": SOURCE_CELL_SIZE,
		"source_ground_anchor": SOURCE_GROUND_ANCHOR,
		"cell_draw_size": CELL_DRAW_SIZE,
		"foot_below_center": FOOT_BELOW_CENTER,
		"draw_size": DRAW_SIZE,
	}


func get_debug_selected_pose(context: Dictionary) -> Dictionary:
	return _select_pose(context).duplicate()


func get_debug_source_rect(state: String, frame: int) -> Rect2:
	if not (_textures.get(state, null) is Texture2D):
		return Rect2()
	return _get_cell_rect(state, frame)


func get_asset_status() -> Dictionary:
	_ensure_textures()
	var out: Dictionary = {}
	for key in STATE_ORDER:
		out["stage6_tetriser_" + key] = _textures.get(key, null) != null
	out["motion_frame_counts"] = _motion_frame_counts()
	return out


func _ensure_textures() -> void:
	if _loaded:
		return
	while not prewarm_assets_step():
		pass


func _consume_dt() -> float:
	var now: int = Time.get_ticks_msec()
	if _last_msec == 0:
		_last_msec = now
		return 0.0
	var dt: float = float(now - _last_msec) / 1000.0
	_last_msec = now
	return clampf(dt, 0.0, 0.1)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _as_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}
