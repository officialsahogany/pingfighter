extends RefCounted
## Authored Oktoseonja atlases (painted chibi high-frame set, 2026-09-27).
## Physics, AI and result owners publish elapsed time or progress; this renderer
## converts them into the cells each sheet declares. Its one clock is the
## result-reaction fallback, used only while no result owner publishes
## `boss_result_elapsed` (the Stage 5 Hongryun v3 result contract).

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const ASSET_ROOT := "res://assets/sprites/stage3/oktoseonja/v4_painted/"
const MOTIONS: Array[String] = [
	"walk", "idle", "hit", "mirror_cast", "rabbit_cast", "dash_left", "dash_right",
	"turn", "stun", "victory", "victory_loop", "defeat", "defeat_slump", "defeat_loop",
]
# (columns, rows, frames) per sheet, copied from the accepted pack manifest
# (docs/art_candidates/oktoseonja_highframe_20260927/oktoseonja_highframe_runtime_manifest_v4.json).
# Every cell is a distinct AutoSprite frame at the 24 fps source rate. Cells run
# left to right, top to bottom; trailing cells may be empty. Grids are never
# inferred from texture dimensions.
const MOTION_GRIDS := {
	"walk": Vector3i(4, 6, 22),
	"idle": Vector3i(4, 7, 27),
	"hit": Vector3i(4, 8, 31),
	"mirror_cast": Vector3i(4, 7, 27),
	"rabbit_cast": Vector3i(4, 7, 26),
	"dash_left": Vector3i(4, 7, 26),
	"dash_right": Vector3i(4, 6, 24),
	"turn": Vector3i(4, 5, 19),
	"stun": Vector3i(5, 8, 38),
	"victory": Vector3i(5, 7, 34),
	"victory_loop": Vector3i(5, 8, 39),
	"defeat": Vector3i(3, 5, 14),
	"defeat_slump": Vector3i(3, 5, 14),
	"defeat_loop": Vector3i(4, 5, 20),
}
# One full loop in seconds. Walk, idle and the result loops run at the source
# pace; the X-eyed stun sway runs 1.2x faster so the wobble reads as dizziness.
const LOOP_CYCLE_SEC := {
	"walk": 0.92,
	"idle": 1.125,
	"stun": 1.30,
	"victory_loop": 1.625,
	"defeat_loop": 1.625,
}
# One-shot result reactions. The won-point burst spans the shared result
# context (8 steps of 0.18 s); the standing flinch and the sit-down play at
# their source pace and then hold their last cell.
const ONCE_SEC := {
	"victory": 1.44,
	"defeat": 0.60,
	"defeat_slump": 0.60,
}
# A lost point's result ends with the scoreboard, so only the match-end loot
# phase lasts long enough to reach the sit-down slump.
const MATCH_DEFEAT_SLUMP_DELAY_SEC := ScoreboardState.SCOREBOARD_TOTAL_DURATION + 0.05
const LEGACY_STEP_COUNT := 8
# Every cell is the 768px AutoSprite camera scaled to 320px, so the feet of the
# front-step anchor, (387, 654) in that camera, fit every sheet.
const CELL_SIZE := Vector2(320.0, 320.0)
const GROUND_ANCHOR := Vector2(161.25, 272.5)
# One camera cell -> 131 game px keeps the anchor body (ear tips to soles) about
# 96 game px tall in every pose.
const DRAW_SIZE := Vector2(131.0, 131.0)
# The top scoreboard covers the lane down to about game y 44 above a boss at
# y 25. Feet at boss hitbox middle + 104 keep both ear tips below it even at the
# top of a walking hop (ears reach 101 px above the feet there).
const GROUND_OFFSET_Y := 104.0
# The shared status overlay (stun stars, confusion, slow) centres its stun ring
# 22px above the hitbox middle; this lifts it onto the rabbit's crown, below the
# scoreboard band, instead of the paddle line the scoreboard covers.
const STATUS_RING_ABOVE_FEET := 80.0
const SHARED_STUN_RING_Y := -22.0
const RESULT_CLOCK_MAX_STEP_SEC := 0.1

var textures: Dictionary = {}
var regions: Dictionary = {}
var prewarm_usec := 0
var _prewarm_index := 0
var _loading_cursor := LoadingCursor.new()
var _result_key := ""
var _result_time := 0.0
var _last_draw_usec := 0


func prewarm_assets_step() -> bool:
	if _prewarm_index >= MOTIONS.size():
		return true
	var started := Time.get_ticks_usec()
	var motion := MOTIONS[_prewarm_index]
	var grid: Vector3i = MOTION_GRIDS[motion]
	# load_texture decodes the source PNG into an uncompressed ImageTexture in
	# editor runs (about 4x the BPTC VRAM); read the imported resource first.
	var path := ASSET_ROOT + "oktoseonja_boss_" + motion + ".png"
	var texture: Texture2D
	if LoadingCursor.slicing_enabled():
		if not _loading_cursor.texture_step(path, true):
			return false
		texture = _loading_cursor.texture(path)
	else:
		texture = ProjectResourceLoader.load_imported_texture(path)
	if texture != null and texture.get_size() == CELL_SIZE * Vector2(grid.x, grid.y):
		textures[motion] = texture
		var cells: Array[Rect2] = []
		for frame in range(grid.z):
			cells.append(Rect2(Vector2(frame % grid.x, floori(float(frame) / grid.x)) * CELL_SIZE, CELL_SIZE))
		regions[motion] = cells
	else:
		push_error("Oktoseonja atlas unavailable or outside its declared grid: " + motion)
	_prewarm_index += 1
	prewarm_usec += Time.get_ticks_usec() - started
	return _prewarm_index >= MOTIONS.size()


func is_ready() -> bool:
	return textures.size() == MOTIONS.size() and regions.size() == MOTIONS.size()


func get_prewarm_debug_label() -> String:
	return _loading_cursor.detail


func frame_count(motion: String) -> int:
	var grid: Vector3i = MOTION_GRIDS.get(motion, Vector3i(4, 2, LEGACY_STEP_COUNT))
	return grid.z


# Every stun source (central status, Ragnarok, shrapnel armor, grenade) raises
# active_item_boss_stun_active; the other keys keep replay snapshots honest.
static func is_stunned(context: Dictionary) -> bool:
	return (
		bool(context.get("active_item_boss_stun_active", false))
		or bool(context.get("status_boss_stun_active", false))
		or bool(context.get("ragnarok_hammer_boss_stun_active", false))
		or ElectricStunVisual.is_active(context)
	)


func resolve_motion(context: Dictionary) -> String:
	if bool(context.get("boss_defeat_active", false)):
		return _defeat_motion(_result_elapsed(context))
	if bool(context.get("boss_victory_active", false)):
		return "victory" if _result_elapsed(context) < float(ONCE_SEC["victory"]) else "victory_loop"
	if is_stunned(context):
		return "stun"
	if bool(context.get("boss_dash_active", false)):
		var direction := int(context.get("boss_dash_direction", 0))
		if direction == 0:
			direction = int(context.get("oktoseonja_facing", 1))
		return "dash_left" if direction < 0 else "dash_right"
	# Skills fire from a boss hit, so their casts outrank the plain contact swing.
	if float(context.get("stage3_alice_rabbit_windup_ratio", 0.0)) > 0.0:
		return "rabbit_cast"
	if float(context.get("oktoseonja_mirror_cast_progress", -1.0)) >= 0.0:
		return "mirror_cast"
	if bool(context.get("boss_hit_active", false)):
		return "hit"
	if bool(context.get("oktoseonja_turn_active", false)):
		return "turn"
	var motion := str(context.get("oktoseonja_loop_motion", "idle"))
	return "walk" if motion in ["walk_left", "walk_right"] else "idle"


func resolve_frame(context: Dictionary, motion: String) -> int:
	var count := frame_count(motion)
	match motion:
		"victory", "defeat":
			return _progress_frame(_result_elapsed(context) / float(ONCE_SEC[motion]), count)
		"victory_loop":
			return _loop_frame(_result_elapsed(context) - float(ONCE_SEC["victory"]), motion)
		"defeat_slump":
			return _progress_frame((_result_elapsed(context) - MATCH_DEFEAT_SLUMP_DELAY_SEC) / float(ONCE_SEC["defeat_slump"]), count)
		"defeat_loop":
			return _loop_frame(_result_elapsed(context) - MATCH_DEFEAT_SLUMP_DELAY_SEC - float(ONCE_SEC["defeat_slump"]), motion)
		"stun":
			return _loop_frame(float(context.get("oktoseonja_stun_elapsed", 0.0)), motion)
		"dash_left", "dash_right":
			return _progress_frame(float(context.get("boss_dash_progress", 0.0)), count)
		"rabbit_cast":
			# The burst cells sit at the end so they meet the launch when the windup runs out.
			return _progress_frame(1.0 - float(context.get("stage3_alice_rabbit_windup_ratio", 1.0)), count)
		"mirror_cast":
			return _progress_frame(float(context.get("oktoseonja_mirror_cast_progress", 0.0)), count)
		"hit":
			# The contact moment is the middle of the swing on every sheet size.
			var progress := float(context.get("boss_hit_progress", (float(context.get("boss_hit_frame", 0)) + 0.5) / LEGACY_STEP_COUNT))
			return _progress_frame(progress, count)
		"turn":
			return _progress_frame(float(context.get("oktoseonja_turn_progress", 0.0)), count)
	return _loop_frame(float(context.get("oktoseonja_loop_elapsed", 0.0)), motion)


# Point lost: she stays standing and the reaction ends with the scoreboard.
# Only the match-end loot phase runs past MATCH_DEFEAT_SLUMP_DELAY_SEC, where she
# sits down and then sulks on a loop that starts from the slump's final pose.
func _defeat_motion(elapsed: float) -> String:
	if elapsed < MATCH_DEFEAT_SLUMP_DELAY_SEC:
		return "defeat"
	return "defeat_slump" if elapsed - MATCH_DEFEAT_SLUMP_DELAY_SEC < float(ONCE_SEC["defeat_slump"]) else "defeat_loop"


# The result owner's clock wins when it is published; otherwise this renderer's
# clock, restarted whenever a result begins, stands in.
func _result_elapsed(context: Dictionary) -> float:
	return maxf(0.0, float(context.get("boss_result_elapsed", _result_time)))


## Advances the result fallback clock; draw() calls it with the wall-clock step.
func advance_result_clock(context: Dictionary, step: float) -> void:
	var key := ""
	if bool(context.get("boss_defeat_active", false)):
		key = "defeat"
	elif bool(context.get("boss_victory_active", false)):
		key = "victory"
	if key != _result_key:
		_result_key = key
		_result_time = 0.0
	elif key != "":
		_result_time += clampf(step, 0.0, RESULT_CLOCK_MAX_STEP_SEC)


func _loop_frame(elapsed: float, motion: String) -> int:
	var count := frame_count(motion)
	var cycle := float(LOOP_CYCLE_SEC.get(motion, float(count) / 24.0))
	return posmod(int(floor((maxf(0.0, elapsed) + 0.000001) / cycle * float(count))), count)


func _progress_frame(progress: float, count: int) -> int:
	return clampi(int(clampf(progress, 0.0, 0.999) * count), 0, count - 1)


## extra_y_offset for the shared boss status overlay so its rings sit on the crown.
func status_overlay_y_offset() -> float:
	return GROUND_OFFSET_Y - STATUS_RING_ABOVE_FEET - SHARED_STUN_RING_Y


func destination_rect(context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> Rect2:
	var boss_pos: Vector2 = context.get("boss_draw_pos", context.get("boss_pos", Vector2(330.0, 25.0)))
	var paddle: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	var ground := boss_pos + Vector2(paddle.x * 0.5, float(context.get("boss_hitbox_height", paddle.y)) * 0.5 + GROUND_OFFSET_Y)
	ground += shake_offset
	var hit_ratio := clampf(float(context.get("stage3_alice_hit_ratio", 0.0)), 0.0, 1.0)
	ground += Vector2(sin(hit_ratio * 29.0) * hit_ratio * 2.0, -sin(hit_ratio * PI) * 3.0)
	return Rect2(ground - GROUND_ANCHOR * DRAW_SIZE / CELL_SIZE, DRAW_SIZE)


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> bool:
	if canvas == null or str(context.get("stage_boss_variant", "")) != "alice":
		return false
	# The soul snapshot draws this same instance with its own context; only the
	# live body may move the result fallback clock.
	if not bool(context.get("boss_soul_snapshot", false)):
		var now := Time.get_ticks_usec()
		var step := 0.0 if _last_draw_usec == 0 else float(now - _last_draw_usec) / 1000000.0
		_last_draw_usec = now
		advance_result_clock(context, step)
	var motion := resolve_motion(context)
	var texture: Texture2D = textures.get(motion, null)
	var cells: Array = regions.get(motion, [])
	if texture == null or cells.size() != frame_count(motion):
		return false
	var destination := destination_rect(context, shake_offset)
	# 탑 분노 전투 몸통 틴트는 모든 모션에 건다(기절은 공용 감전 색조가 분노 틴트를 이미 곱한다).
	var modulate := BossEnragedVisual.body_modulate(context)
	if motion == "stun":
		destination.position += ElectricStunVisual.body_jitter(context)
		modulate = ElectricStunVisual.body_modulate(context)
	# All motions reuse one transform. No scan/load/trim or mirroring here.
	BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), texture, destination, cells[resolve_frame(context, motion)], modulate)
	return true
