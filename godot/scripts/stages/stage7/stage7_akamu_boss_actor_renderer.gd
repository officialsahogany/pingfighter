extends RefCounted

const Geometry := preload("res://scripts/stages/stage7/stage7_akamu_geometry_state.gd")

const HitFlashVisual := preload("res://scripts/status/boss_hit_flash_visual.gd")
const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")

# Stage 7 boss actor renderer (runtime variant id stays akamu_rigo; the boss is 묵선).
#
# The sheets are prewarmed one texture per loading step. The code-native actor
# remains only as the short loading fallback; once prewarm is complete every
# runtime pose is selected from the promoted AutoSprite set.
#
# 묵선 칠한 치비 고프레임(2026-10-05 보스 기준, docs/sprites/stage7_mukseon.md): 모든 모션이 같은 정면 한발
# 기준 자세·같은 768 카메라의 원본 프레임을 320 칸에 담는다. 칸은 MOTION_GRIDS 로 선언하고 반복은 주기 시간,
# 한 번 재생은 진행도로 고른다. 모든 칸을 한 배율·한 발 앵커로 그려서 포즈가 바뀌어도 몸 크기가 튀지 않는다.
# 몸 사각형(get_visual_rect, 128)과 그 중심은 기하 소유자 그대로라 바람 방어막·분신·상태 표시는 그대로다.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

const SHEET_DIR := "res://assets/sprites/bosses/stage7_mukseon/"
const SHEET_PATHS := {
	"idle": SHEET_DIR + "mukseon_idle_chibi_hf_v2_4x6.png",
	"walk": SHEET_DIR + "mukseon_walk_chibi_hf_v2_5x5.png",
	"hit": SHEET_DIR + "mukseon_hit_chibi_hf_v2_5x5.png",
	"cast_shuriken": SHEET_DIR + "mukseon_cast_shuriken_chibi_hf_v2_5x6.png",
	"cast_clone": SHEET_DIR + "mukseon_cast_clone_chibi_hf_v2_5x6.png",
	"dash_left": SHEET_DIR + "mukseon_dash_left_chibi_hf_v2_5x5.png",
	"dash_right": SHEET_DIR + "mukseon_dash_right_chibi_hf_v2_5x5.png",
	"turn": SHEET_DIR + "mukseon_turn_chibi_hf_v2_4x5.png",
	"stun": SHEET_DIR + "mukseon_stun_chibi_hf_v2_5x8.png",
	"victory": SHEET_DIR + "mukseon_victory_chibi_hf_v2_4x8.png",
	"victory_loop": SHEET_DIR + "mukseon_victory_loop_chibi_hf_v2_6x8.png",
	"defeat": SHEET_DIR + "mukseon_defeat_chibi_hf_v2_3x5.png",
	"defeat_slump": SHEET_DIR + "mukseon_defeat_slump_chibi_hf_v2_3x6.png",
	"defeat_loop": SHEET_DIR + "mukseon_defeat_loop_chibi_hf_v2_5x7.png",
}
const PREWARM_TEXTURE_KEYS := [
	"idle",
	"walk",
	"hit",
	"cast_shuriken",
	"cast_clone",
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
# docs/art_candidates/mukseon_chibi_highframe_20261005/mukseon_chibi_highframe_runtime_manifest_v2.json.
# Cells run left to right, top to bottom; trailing cells may be empty. Never inferred from texture size.
const MOTION_GRIDS := {
	"idle": Vector3i(4, 6, 21),
	"walk": Vector3i(5, 5, 25),
	"hit": Vector3i(5, 5, 25),
	"cast_shuriken": Vector3i(5, 6, 29),
	"cast_clone": Vector3i(5, 6, 29),
	"dash_left": Vector3i(5, 5, 25),
	"dash_right": Vector3i(5, 5, 25),
	"turn": Vector3i(4, 5, 19),
	"stun": Vector3i(5, 8, 40),
	"victory": Vector3i(4, 8, 32),
	"victory_loop": Vector3i(6, 8, 46),
	"defeat": Vector3i(3, 5, 13),
	"defeat_slump": Vector3i(3, 6, 17),
	"defeat_loop": Vector3i(5, 7, 35),
}
# Segments inside one sheet (first cell of each later segment, from the manifest). Throwing stars:
# the fan guard charges while the cast runs (cells 0-12), the flick and the rise back play during the
# throw window that starts with the projectiles (cell 13 on).
const SHURIKEN_RELEASE_CELL := 13
# Dashes: lean in, the held low lunge, then the lean-in frames reversed to stand back up.
# Vector2i(first lunge cell, first stand-up cell).
const DASH_SEGMENT_CELLS := {
	"dash_left": Vector2i(5, 20),
	"dash_right": Vector2i(6, 19),
}
const DASH_IN_PROGRESS := 0.18
const DASH_OUT_PROGRESS := 0.82
# Every cell is the 768px AutoSprite camera scaled to 320px, so the feet of the front-step anchor,
# (383, 644) in that camera, sit on SOURCE_GROUND_ANCHOR in every sheet.
const SOURCE_CELL_SIZE := 320.0
const SOURCE_GROUND_ANCHOR := Vector2(159.583, 268.333)
# One camera cell -> 144 game px keeps the anchor body (ponytail tip to soles, 205 cell px) about
# 92 game px tall, inside the boss standard's 86-96 band.
const CELL_DRAW_SIZE := 144.0
# The feet stay where the 2026-09-25 sheets put them: 55 px below the body rect centre (0.93 of 128).
const FOOT_BELOW_CENTER := 55.0
const DRAW_SIZE := Geometry.BODY_DRAW_SIZE
const VISUAL_CENTER_Y_OFFSET := Geometry.BODY_CENTER_Y_OFFSET
const MOVING_THRESHOLD := 0.12
const MOVE_RELEASE_SEC := 0.12
# Loop lengths in seconds (walk a little faster than the take, the dizzy sway near its speed).
const WALK_CYCLE_SEC := 0.84
const IDLE_CYCLE_SEC := 1.25
const STUN_CYCLE_SEC := 1.60
const VICTORY_LOOP_CYCLE_SEC := 1.60
const DEFEAT_LOOP_CYCLE_SEC := 1.60
# Ball contact follows the shared animation state's 8 steps of 0.075 s.
const HIT_STEP_COUNT := 8
const HIT_STEP_SEC := 0.075
# stage7_akamu_shuriken_state.CAST_SEC: the guard charges this long before the stars fly.
const SHURIKEN_WINDUP_SEC := 0.30
# Used only when a dash publishes no progress (the Superspeed dash loops the held lunge).
const DASH_FALLBACK_CYCLE_SEC := 0.48
const TURN_DURATION_SEC := 0.48
const TURN_HOLD_SEC := 0.08
# The shared result context runs 8 steps of 0.18 s and then holds; each one-shot reaction spans it.
const RESULT_ONCE_SEC := 1.44
const SLUMP_ONCE_SEC := 0.60
# A lost point's result ends with the scoreboard, so only the match-end loot phase lasts long enough
# to reach the sit-down slump.
const MATCH_DEFEAT_SLUMP_DELAY_SEC := ScoreboardState.SCOREBOARD_TOTAL_DURATION + 0.05
const HOOD_COLOR := Color(0.12, 0.15, 0.23, 0.98)
const MASK_COLOR := Color(0.30, 0.34, 0.42, 0.96)
const EYE_COLOR := Color(0.86, 0.30, 0.22, 0.95)
# 초각성 바람 고리: 옛 시안 → 진홍 잿빛(2026-09-25 묵선). 극정호신(주황)은 SUPERSPEED_AURA_COLOR 그대로.
const AWAKENED_COLOR := Color(0.94, 0.52, 0.44, 0.62)
const SUPERSPEED_AURA_COLOR := Color(1.0, 0.34, 0.08, 0.90)
const SUPERSPEED_HOOD_COLOR := Color(0.075, 0.025, 0.095, 0.98)
const SUPERSPEED_MASK_COLOR := Color(0.24, 0.10, 0.14, 0.98)
const SUPERSPEED_EYE_COLOR := Color(1.0, 0.46, 0.10, 1.0)
const ATTACK_HOOD_COLOR := Color(0.28, 0.16, 0.42, 0.98)
const ATTACK_STEEL_COLOR := Color(0.82, 0.90, 1.0, 0.92)
const SUPERSPEED_SPRITE_MODULATE := Color(1.0, 0.58, 0.42, 1.0)
const SHADOW_CLONE_TINT := Color(150.0 / 255.0, 150.0 / 255.0, 180.0 / 255.0)

var status_overlay_renderer: Object = StatusEffectOverlayRenderer.new()
var _textures: Dictionary = {}
var _assets_prewarmed := false
var _prewarm_step_index := 0
var _last_center_x := INF
var _facing := 1
var _is_moving := false
var _move_release_sec := 0.0
var _last_msec := 0
var _time := 0.0
var _wind_aura_superspeed := false
var _pending_facing := 0
var _pending_facing_time := 0.0
var _turn_active := false
var _turn_time := 0.0
var _idle_time := 0.0
var _walk_time := 0.0
var _hit_step_seen := -1
var _hit_step_time := 0.0
var _stun_time := 0.0
var _shuriken_windup_time := 0.0
var _result_key := ""
var _result_time := 0.0


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if _assets_prewarmed:
		return true
	if _prewarm_step_index >= PREWARM_TEXTURE_KEYS.size():
		_assets_prewarmed = true
		_prewarm_step_index = 0
		return true
	var key: String = str(PREWARM_TEXTURE_KEYS[_prewarm_step_index])
	# Prefer the editor-imported texture so loading never decodes the source PNG
	# in the warmup frame. The shared loader still falls back to source-first
	# when an import artifact is genuinely unavailable (fresh checkout/tests).
	var texture: Texture2D = ProjectResourceLoader.load_imported_texture(str(SHEET_PATHS[key]))
	var grid: Vector3i = MOTION_GRIDS[key]
	if texture != null and texture.get_size() != Vector2(grid.x, grid.y) * SOURCE_CELL_SIZE:
		push_error("Mukseon atlas is outside its declared grid: " + key)
	_textures[key] = texture
	_prewarm_step_index += 1
	if _prewarm_step_index >= PREWARM_TEXTURE_KEYS.size():
		_assets_prewarmed = true
		_prewarm_step_index = 0
		return true
	return false


func reset() -> void:
	_last_center_x = INF
	_facing = 1
	_is_moving = false
	_move_release_sec = 0.0
	_last_msec = 0
	_time = 0.0
	_wind_aura_superspeed = false
	_pending_facing = 0
	_pending_facing_time = 0.0
	_turn_active = false
	_turn_time = 0.0
	_idle_time = 0.0
	_walk_time = 0.0
	_hit_step_seen = -1
	_hit_step_time = 0.0
	_stun_time = 0.0
	_shuriken_windup_time = 0.0
	_result_key = ""
	_result_time = 0.0


func clear_transient_canvas_items() -> void:
	pass


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null:
		return
	var dt: float = _consume_dt()
	_time += dt
	var boss_pos: Vector2 = _as_vector2(context.get("boss_pos", Geometry.default_position(context)), Geometry.default_position(context))
	var boss_size: Vector2 = _as_vector2(context.get("boss_paddle_size", Vector2(100.0, 40.0)), Vector2(100.0, 40.0))
	var hitbox_h: float = float(context.get("boss_hitbox_height", boss_size.y))
	var visual_rect := get_visual_rect(context, shake_offset)
	var center := visual_rect.get_center()
	_update_motion_state(dt, center.x, context)

	var draw_size := visual_rect.size
	var wind_aura := _as_dictionary(context.get("stage7_akamu_wind_aura", {}))
	var wind_aura_active: bool = not wind_aura.is_empty() and bool(wind_aura.get("active", false))
	var wind_aura_depleted: bool = bool(wind_aura.get("depleted", false))
	_wind_aura_superspeed = bool(wind_aura.get(
		"superspeed",
		context.get("stage7_akamu_superspeed_active", false)
	))
	# The physical wind shield owns the ring. Awakening alone no longer leaves
	# an always-on ring behind while the five-hit shield is depleted.
	if wind_aura_active and not wind_aura_depleted:
		_draw_awakened_aura(canvas, center, draw_size)
	var flash_token: Variant = HitFlashVisual.begin_body_flash(canvas, context)
	if not _assets_prewarmed:
		_draw_placeholder_actor(canvas, context, center, draw_size)
	else:
		var pose: Dictionary = _select_pose(context)
		_draw_sprite_pose(canvas, pose, context, center, draw_size)
	HitFlashVisual.end_body_flash(canvas, flash_token)
	# 원본 파리티(2026-07-11): 바람 오오라 내구 피드백은 점 카운터가 아니라
	# 오라 자체가 남은 횟수에 비례해 약해지는 것(playfield 오라 strength
	# 스케일)이다. 점 5개 + 재충전 바 오버레이는 원본에 없어 제거했고,
	# 소진 중 재충전 진행은 playfield 오라의 회색 링 + 진행 아크가 담당한다.
	_draw_status_overlays(canvas, context, boss_pos, boss_size, hitbox_h, shake_offset)


func get_visual_rect(context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> Rect2:
	var boss_pos := Geometry.default_position(context)
	boss_pos = _as_vector2(context.get("boss_pos", boss_pos), boss_pos)
	var boss_size := _as_vector2(context.get("boss_paddle_size", Vector2(100, 40)), Vector2(100, 40))
	var hitbox_h := float(context.get("boss_hitbox_height", boss_size.y))
	var visual_scale := clampf(float(context.get("boss_paddle_shrink_scale", 1.0)), 0.2, 1.0)
	var draw_size := DRAW_SIZE * visual_scale
	var width := float(context.get("width", Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
	# 몸 중심 공식은 기하 소유자 한 곳에 있다. 바람 방어막(그림·충돌)이 같은 점을 쓴다.
	var center := Geometry.body_center(boss_pos, boss_size, hitbox_h, width, visual_scale, shake_offset)
	return Rect2(center - draw_size * 0.5, draw_size)


func get_asset_status() -> Dictionary:
	var status: Dictionary = {}
	var all_loaded := true
	for key_value in PREWARM_TEXTURE_KEYS:
		var key := str(key_value)
		var loaded: bool = _textures.get(key, null) is Texture2D
		status["stage7_akamu_" + key] = loaded
		all_loaded = all_loaded and loaded
	status["motion_frame_counts"] = _motion_frame_counts()
	status["prewarm_complete"] = _assets_prewarmed
	status["generated_art_loaded"] = all_loaded
	status["uses_code_native_placeholder"] = not _assets_prewarmed
	return status


func get_imagegen_asset_status() -> Dictionary:
	return get_asset_status()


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
		"body_box": _body_box_in_cell(),
	}


func get_debug_sheet_target_rect(center: Vector2, draw_size: Vector2) -> Rect2:
	return _sheet_target_rect(center, draw_size)


func get_debug_selected_pose(context: Dictionary) -> Dictionary:
	return _select_pose(context).duplicate()


func get_debug_source_rect(state: String, frame: int) -> Rect2:
	if not (_textures.get(state, null) is Texture2D):
		return Rect2()
	return _get_cell_rect(state, frame)


# 그림자분신은 보스의 "현재" 포즈 프레임을 어둡고 반투명한 틴트로 복제한다
# (Python stage8 parity: stage8_boss_sprite.get_current_frame +
# BLEND_RGBA_MULT(150,150,180)). 시트 프리웜 전에는 {}를 돌려주어
# 플레이필드 렌더러가 코드-네이티브 로딩 폴백을 유지한다.
func get_shadow_clone_frame_spec(context: Dictionary) -> Dictionary:
	if not _assets_prewarmed:
		return {}
	var pose: Dictionary = _select_pose(context)
	var key: String = str(pose.get("key", "idle"))
	var texture_value: Variant = _textures.get(key, null)
	if not (texture_value is Texture2D):
		key = "idle"
		texture_value = _textures.get("idle", null)
	if not (texture_value is Texture2D):
		return {}
	var texture: Texture2D = texture_value as Texture2D
	# 분신은 지금 칸에서 몸 사각형(128)에 해당하는 정사각 영역만 복제해 몸과 같은 크기·자리에 그려진다.
	return {
		"texture": texture,
		"source_rect": _get_body_source_rect(key, int(pose.get("frame", 0))),
		"tint": SHADOW_CLONE_TINT,
	}


func _select_pose(context: Dictionary) -> Dictionary:
	if bool(context.get("boss_defeat_active", false)):
		return _defeat_pose(_result_elapsed(context))
	if bool(context.get("boss_victory_active", false)):
		return _victory_pose(_result_elapsed(context))
	if _is_stunned(context):
		return {"key": "stun", "frame": _loop_cell("stun", _stun_time, STUN_CYCLE_SEC)}
	if _is_dash_active(context):
		# 원본 파리티: 대시는 방향별 시트. 극정호신 대시 방향 → 선언된 facing
		# → 이동 추적 facing 순으로 해석한다.
		var dash_direction: int = clampi(
			int(context.get("stage7_akamu_superspeed_dash_direction", 0)),
			-1,
			1
		)
		if dash_direction == 0:
			var declared_facing: int = int(context.get("boss_facing", 0))
			dash_direction = declared_facing if declared_facing != 0 else _facing
		var dash_key := "dash_left" if dash_direction < 0 else "dash_right"
		return {"key": dash_key, "frame": _dash_cell(dash_key, context)}
	# Skill casts outrank the plain contact swing.
	if bool(context.get("stage7_akamu_clone_casting", false)):
		return {"key": "cast_clone", "frame": _once_cell("cast_clone", float(context.get("stage7_akamu_clone_cast_progress", 0.0)))}
	if str(context.get("stage7_akamu_cloud_dash_phase", "")) == "pre":
		return {"key": "cast_clone", "frame": _once_cell("cast_clone", float(context.get("stage7_akamu_cloud_phase_progress", 0.0)))}
	if bool(context.get("stage7_akamu_shuriken_casting", false)):
		return {"key": "cast_shuriken", "frame": _segment_cell(0, SHURIKEN_RELEASE_CELL, _shuriken_windup_time / SHURIKEN_WINDUP_SEC)}
	var attack_active: bool = bool(context.get("stage7_akamu_boss_attack_active", false))
	if attack_active and str(context.get("stage7_akamu_boss_attack_source", "")) == "shuriken":
		return {"key": "cast_shuriken", "frame": _segment_cell(SHURIKEN_RELEASE_CELL, _frame_count("cast_shuriken"), _attack_progress(context))}
	if bool(context.get("boss_hit_active", false)):
		return {"key": "hit", "frame": _once_cell("hit", _hit_progress(context))}
	if attack_active:
		return {"key": "hit", "frame": _once_cell("hit", _attack_progress(context))}
	if _turn_active:
		return {"key": "turn", "frame": _once_cell("turn", _turn_time / TURN_DURATION_SEC)}
	if _is_moving or bool(context.get("boss_is_walking", false)):
		return {"key": "walk", "frame": _loop_cell("walk", _walk_time, WALK_CYCLE_SEC)}
	return {"key": "idle", "frame": _loop_cell("idle", _idle_time, IDLE_CYCLE_SEC)}


# The result state's own clock wins when it is published; otherwise this renderer's clock,
# restarted whenever a result begins, stands in.
func _result_elapsed(context: Dictionary) -> float:
	return maxf(0.0, float(context.get("boss_result_elapsed", _result_time)))


# Point won: the hop and fan flourish play once, then she keeps laughing on the loop whose first
# cell is the flourish's final pose.
func _victory_pose(elapsed: float) -> Dictionary:
	if elapsed < RESULT_ONCE_SEC:
		return {"key": "victory", "frame": _once_cell("victory", elapsed / RESULT_ONCE_SEC)}
	return {"key": "victory_loop", "frame": _loop_cell("victory_loop", elapsed - RESULT_ONCE_SEC, VICTORY_LOOP_CYCLE_SEC)}


# Point lost: she stays standing. Only the match-end loot phase runs past
# MATCH_DEFEAT_SLUMP_DELAY_SEC, where she sits down and then sulks on a loop.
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


# Progress through the 0.2 s boss attack window (1 - remaining / total).
func _attack_progress(context: Dictionary) -> float:
	var total: float = float(context.get("stage7_akamu_boss_attack_total", 0.0))
	if total <= 0.0:
		return 0.0
	return clampf(1.0 - float(context.get("stage7_akamu_boss_attack_remaining", 0.0)) / total, 0.0, 1.0)


# Dash progress walks the lean-in, the held lunge and the stand-up. The cloud veil's dive runs the
# first half while it goes down and the second half on the way up; the Superspeed dash publishes no
# progress and loops the held lunge.
func _dash_cell(key: String, context: Dictionary) -> int:
	var segments: Vector2i = DASH_SEGMENT_CELLS.get(key, Vector2i(0, _frame_count(key)))
	var progress := -1.0
	var cloud_phase: String = str(context.get("stage7_akamu_cloud_dash_phase", ""))
	if bool(context.get("stage7_akamu_escape_active", false)):
		progress = float(context.get("stage7_akamu_escape_progress", 0.0))
	elif cloud_phase == "down":
		progress = 0.5 * clampf(float(context.get("stage7_akamu_cloud_phase_progress", 0.0)), 0.0, 1.0)
	elif cloud_phase == "up":
		progress = 0.5 + 0.5 * clampf(float(context.get("stage7_akamu_cloud_phase_progress", 0.0)), 0.0, 1.0)
	elif bool(context.get("boss_dash_active", false)) and context.has("boss_dash_progress"):
		progress = float(context.get("boss_dash_progress", 0.0))
	if progress < 0.0:
		var hold_count := maxi(1, segments.y - segments.x)
		return segments.x + int(floor(_time / DASH_FALLBACK_CYCLE_SEC * float(hold_count))) % hold_count
	progress = clampf(progress, 0.0, 1.0)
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
	for key in PREWARM_TEXTURE_KEYS:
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


func _draw_sprite_pose(
	canvas: CanvasItem,
	pose: Dictionary,
	context: Dictionary,
	center: Vector2,
	draw_size: Vector2
) -> void:
	var key: String = str(pose.get("key", "idle"))
	var texture_value: Variant = _textures.get(key, null)
	if not (texture_value is Texture2D):
		key = "idle"
		texture_value = _textures.get("idle", null)
	if not (texture_value is Texture2D):
		return
	var intangible: bool = bool(context.get("stage7_akamu_boss_ball_intangible", false))
	var alpha: float = 0.44 if intangible else 1.0
	var modulate := Color(1.0, 1.0, 1.0, alpha)
	if bool(context.get("stage7_akamu_superspeed_active", false)):
		modulate = Color(
			SUPERSPEED_SPRITE_MODULATE.r,
			SUPERSPEED_SPRITE_MODULATE.g,
			SUPERSPEED_SPRITE_MODULATE.b,
			alpha
		)
	var target_rect := _sheet_target_rect(center, draw_size)
	BossEnragedVisual.draw_body_region(
		canvas,
		BossEnragedVisual.glow_modulate(context),
		texture_value as Texture2D,
		target_rect,
		_get_cell_rect(key, int(pose.get("frame", 0))),
		modulate * BossEnragedVisual.body_modulate(context)
	)
	# 원본 파리티(2026-07-11): 무형은 판정 전용 — 파란 펄스 사각 아웃라인은
	# 128 셀 기준이라 몸보다 큰 "사각 그리드"로 읽혀 제거(분신/구름 시전 중
	# 리포트). 반투명 알파(0.44)만 무형 피드백으로 유지한다.
	# 승격된 공격 시트가 공격 모션 전체를 소유한다. 코드-네이티브 팔/검격
	# 오버레이는 프리웜 전 플레이스홀더 액터 전용 — 스프라이트 위에 겹치면
	# 원본에 없는 V자 잔상이 붙는다(2026-07-11 라이브 QA 리포트).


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


# 몸 사각형(DRAW_SIZE, 몸 중심)이 칸 안에서 차지하는 정사각 영역. 분신·잔상은 이 영역을 몸 크기 사각형에 복제한다.
static func _body_box_in_cell() -> Rect2:
	var cell_per_game := SOURCE_CELL_SIZE / CELL_DRAW_SIZE
	var size := DRAW_SIZE * cell_per_game
	var centre := SOURCE_GROUND_ANCHOR - Vector2(0.0, FOOT_BELOW_CENTER * cell_per_game)
	return Rect2(centre - size * 0.5, size)


func _get_body_source_rect(key: String, frame: int) -> Rect2:
	var box := _body_box_in_cell()
	return Rect2(_get_cell_rect(key, frame).position + box.position, box.size)


# 모든 칸을 한 배율로 그리고 기준 자세 발 앵커를 몸 중심 아래 FOOT_BELOW_CENTER 에 놓는다(난쟁이 축소면 함께 준다).
func _sheet_target_rect(center: Vector2, draw_size: Vector2) -> Rect2:
	var visual_scale := draw_size.y / DRAW_SIZE.y
	var cell_scale := CELL_DRAW_SIZE / SOURCE_CELL_SIZE * visual_scale
	var feet := center + Vector2(0.0, FOOT_BELOW_CENTER * visual_scale)
	return Rect2(feet - SOURCE_GROUND_ANCHOR * cell_scale, Vector2(CELL_DRAW_SIZE, CELL_DRAW_SIZE) * visual_scale)


func _is_stunned(context: Dictionary) -> bool:
	return bool(context.get("active_item_boss_stun_active", false)) \
		or bool(context.get("status_boss_stun_active", false)) \
		or bool(context.get("ragnarok_hammer_boss_stun_active", false)) \
		or bool(context.get("boss_electric_stun_active", false))


func _is_dash_active(context: Dictionary) -> bool:
	var cloud_phase: String = str(context.get("stage7_akamu_cloud_dash_phase", ""))
	return bool(context.get("boss_dash_active", false)) \
		or cloud_phase in ["down", "up"] \
		or bool(context.get("stage7_akamu_superspeed_dash_active", false)) \
		or bool(context.get("stage7_akamu_escape_active", false))


func _is_attack_active(context: Dictionary) -> bool:
	return bool(context.get("stage7_akamu_boss_attack_active", false)) \
		or bool(context.get("boss_hit_active", false)) \
		or bool(context.get("stage7_akamu_clone_casting", false)) \
		or bool(context.get("stage7_akamu_shuriken_casting", false)) \
		or str(context.get("stage7_akamu_cloud_dash_phase", "")) == "pre"


func _update_motion_state(dt: float, center_x: float, context: Dictionary) -> void:
	var stunned := _is_stunned(context)
	_stun_time = _stun_time + dt if stunned else 0.0
	_shuriken_windup_time = _shuriken_windup_time + dt if bool(context.get("stage7_akamu_shuriken_casting", false)) else 0.0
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
	var hit_step := int(context.get("boss_hit_frame", 0)) if bool(context.get("boss_hit_active", false)) else -1
	if hit_step != _hit_step_seen:
		_hit_step_seen = hit_step
		_hit_step_time = 0.0
	else:
		_hit_step_time += dt
	# A direction change inside a stun, result, dash, cast or strike is hidden by that pose, so it
	# re-faces silently instead of queueing a late twirl.
	var busy := stunned or result_key != "" or _is_dash_active(context) or _is_attack_active(context)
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
			_move_release_sec = MOVE_RELEASE_SEC
		return
	var delta_x: float = center_x - _last_center_x
	_last_center_x = center_x
	if absf(delta_x) > MOVING_THRESHOLD:
		_is_moving = true
		_move_release_sec = MOVE_RELEASE_SEC
		_update_requested_facing(dt, -1 if delta_x < 0.0 else 1, busy)
	elif bool(context.get("boss_is_walking", false)):
		_is_moving = true
		_move_release_sec = MOVE_RELEASE_SEC
	else:
		_move_release_sec = maxf(0.0, _move_release_sec - dt)
		if _move_release_sec <= 0.0:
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


func _draw_placeholder_actor(canvas: CanvasItem, context: Dictionary, center: Vector2, draw_size: Vector2) -> void:
	var attack_active: bool = bool(context.get("stage7_akamu_boss_attack_active", false)) \
		or bool(context.get("boss_hit_active", false)) \
		or bool(context.get("stage7_akamu_clone_casting", false))
	var superspeed_active: bool = bool(context.get("stage7_akamu_superspeed_active", false))
	var intangible_alpha: float = 0.44 if bool(context.get("stage7_akamu_boss_ball_intangible", false)) else 1.0
	var attack_target_x: float = float(context.get("stage7_akamu_boss_attack_target_x", center.x + 1.0))
	var attack_direction := -1.0 if attack_target_x < center.x else 1.0
	var pose_center: Vector2 = center + Vector2(attack_direction * 4.0, 0.0) if attack_active else center
	var body_rect := Rect2(pose_center - draw_size * 0.5, draw_size)
	var hood_color := HOOD_COLOR
	if bool(context.get("boss_defeat_active", false)):
		hood_color = Color(0.16, 0.16, 0.18, 0.72)
	elif bool(context.get("boss_victory_active", false)):
		hood_color = Color(0.20, 0.16, 0.30, 0.98)
	elif superspeed_active:
		hood_color = SUPERSPEED_HOOD_COLOR
	elif attack_active:
		hood_color = ATTACK_HOOD_COLOR
	elif bool(context.get("stage7_akamu_gameplay_freeze_active", false)):
		hood_color = Color(0.18, 0.30, 0.42, 0.98)
	hood_color.a *= intangible_alpha

	canvas.draw_rect(body_rect, hood_color)
	var mask_rect := Rect2(
		pose_center + Vector2(-draw_size.x * 0.33, -draw_size.y * 0.13),
		Vector2(draw_size.x * 0.66, draw_size.y * 0.28)
	)
	var mask_color := SUPERSPEED_MASK_COLOR if superspeed_active else MASK_COLOR
	mask_color.a *= intangible_alpha
	canvas.draw_rect(mask_rect, mask_color)
	var eye_y: float = pose_center.y - draw_size.y * 0.02
	var eye_span: float = draw_size.x * 0.20
	var eye_half_width: float = maxf(3.0, draw_size.x * 0.075)
	var pulse: float = 0.72 + 0.28 * sin(_time * 3.2)
	var eye_base := SUPERSPEED_EYE_COLOR if superspeed_active else EYE_COLOR
	var eye_color := Color(eye_base.r, eye_base.g, eye_base.b, eye_base.a * pulse * intangible_alpha)
	canvas.draw_line(Vector2(pose_center.x - eye_span - eye_half_width, eye_y), Vector2(pose_center.x - eye_span + eye_half_width, eye_y), eye_color, 2.0, true)
	canvas.draw_line(Vector2(pose_center.x + eye_span - eye_half_width, eye_y), Vector2(pose_center.x + eye_span + eye_half_width, eye_y), eye_color, 2.0, true)
	canvas.draw_line(
		body_rect.position + Vector2(draw_size.x * 0.12, draw_size.y * 0.80),
		body_rect.end - Vector2(draw_size.x * 0.12, draw_size.y * 0.20),
		(
			Color(1.0, 0.26, 0.07, 0.68 * intangible_alpha)
			if superspeed_active
			else Color(0.46, 0.40, 0.62, 0.56 * intangible_alpha)
		),
		2.0,
		true
	)
	# 무형 사각 아웃라인 제거 — 스프라이트 경로와 동일한 파리티 결정.
	if attack_active:
		_draw_attack_pose(canvas, context, pose_center, draw_size, attack_direction, intangible_alpha)


func _draw_attack_pose(
	canvas: CanvasItem,
	context: Dictionary,
	center: Vector2,
	draw_size: Vector2,
	direction: float,
	alpha_scale: float
) -> void:
	var source: String = (
		"clone"
		if bool(context.get("stage7_akamu_clone_casting", false))
		else str(context.get("stage7_akamu_boss_attack_source", "boss_paddle_hit"))
	)
	var shoulder := center + Vector2(direction * draw_size.x * 0.22, draw_size.y * 0.08)
	var hand := center + Vector2(direction * draw_size.x * 0.52, draw_size.y * 0.28)
	canvas.draw_line(shoulder, hand, Color(0.48, 0.42, 0.66, 0.92 * alpha_scale), maxf(2.0, draw_size.x * 0.045), true)
	if source == "shuriken":
		var radius: float = maxf(5.0, draw_size.x * 0.08)
		for index in range(4):
			var blade_direction := Vector2.RIGHT.rotated(_time * 10.0 + float(index) * PI * 0.5)
			var steel_color := ATTACK_STEEL_COLOR
			steel_color.a *= alpha_scale
			canvas.draw_line(hand, hand + blade_direction * radius, steel_color, 2.0, true)
	elif source == "clone":
		var cast_progress: float = clampf(float(context.get("stage7_akamu_clone_cast_progress", 0.0)), 0.0, 1.0)
		var ring_radius: float = draw_size.x * (0.24 + cast_progress * 0.24)
		var ring_color := Color(0.70, 0.52, 1.0, (0.36 + cast_progress * 0.42) * alpha_scale)
		canvas.draw_arc(center, ring_radius, 0.0, TAU, 28, ring_color, 3.0, true)
		canvas.draw_circle(center + Vector2(-ring_radius, 0.0), 4.0, ring_color)
		canvas.draw_circle(center + Vector2(ring_radius, 0.0), 4.0, ring_color)
	else:
		var slash_end := hand + Vector2(direction * draw_size.x * 0.24, -draw_size.y * 0.24)
		var steel_color := ATTACK_STEEL_COLOR
		steel_color.a *= alpha_scale
		canvas.draw_line(hand, slash_end, steel_color, 3.0, true)


func _draw_awakened_aura(canvas: CanvasItem, center: Vector2, draw_size: Vector2) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_time * 4.0)
	var radius: float = maxf(draw_size.x, draw_size.y) * (0.58 + pulse * 0.05)
	var color := SUPERSPEED_AURA_COLOR if _wind_aura_superspeed else AWAKENED_COLOR
	color.a *= 0.65 + pulse * 0.35
	canvas.draw_arc(center, radius, 0.0, TAU, 36, color, 3.0, true)
	if _wind_aura_superspeed:
		canvas.draw_arc(
			center,
			radius * 0.82,
			_time * 2.0,
			_time * 2.0 + PI * 1.45,
			30,
			Color(0.12, 0.02, 0.14, 0.68 + pulse * 0.16),
			2.0,
			true
		)


func _draw_status_overlays(
	canvas: CanvasItem,
	context: Dictionary,
	boss_pos: Vector2,
	boss_size: Vector2,
	boss_hitbox_height: float,
	shake_offset: Vector2
) -> void:
	if status_overlay_renderer != null and status_overlay_renderer.has_method("draw_boss_status_overlays"):
		var legacy_center_y := boss_pos.y + boss_hitbox_height * 0.5 + VISUAL_CENTER_Y_OFFSET + shake_offset.y
		var body_shift := get_visual_rect(context, shake_offset).get_center().y - legacy_center_y
		status_overlay_renderer.draw_boss_status_overlays(canvas, context, boss_pos, boss_size, boss_hitbox_height, shake_offset, {"extra_y_offset": body_shift})
	elif status_overlay_renderer != null and status_overlay_renderer.has_method("draw_boss_cooldown_pause_marker"):
		status_overlay_renderer.draw_boss_cooldown_pause_marker(canvas, context, boss_pos, boss_size, boss_hitbox_height, shake_offset)


func _consume_dt() -> float:
	var now := Time.get_ticks_msec()
	if _last_msec == 0:
		_last_msec = now
		return 0.0
	var delta := float(now - _last_msec) / 1000.0
	_last_msec = now
	return clampf(delta, 0.0, 0.1)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _as_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}
