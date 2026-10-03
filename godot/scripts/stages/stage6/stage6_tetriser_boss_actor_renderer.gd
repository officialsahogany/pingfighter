extends RefCounted

const Geometry := preload("res://scripts/stages/stage6/stage6_tetriser_geometry.gd")

const HitFlashVisual := preload("res://scripts/status/boss_hit_flash_visual.gd")
const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")

# Stage 6 boss actor renderer (runtime variant id stays tetriser; the boss is 돌무지 장군).
#
# 환격전 돌무지 장군(2026-09-25): 옛 분홍 로봇 테트리서 픽셀 시트를 서낭당 돌탑 요괴(돌무지 장군) AutoSprite
# 수채 시트 7종(idle / walk / attack / dash / victory / defeat / stun)으로 바꿨다. 각 시트는 4x2 8프레임,
# 384 셀(256 몸 셀 + 사방 64 여백). 몸 크기·발 위치는 옛 256 셀과 같고 여백은 내려찍기 먼지·돌진 흙먼지·
# 승리 빛살 자리라, 그리기 사각형도 같은 비율(1.5배)로 넓힌다. 걸음·돌진은 정면 제자리 동작이라 좌우 한 장씩이다.
# 우선순위(§17.6): defeat > victory > stun > dash > attack > walk > idle.
# 초인테트리서 발동 중에는 super_scale로 본체가 커진다(state 4a).

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")

const SHEET_DIR := "res://assets/sprites/bosses/stage6_dolmuji/"
const SHEET_PATHS := {
	"idle": SHEET_DIR + "dolmuji_idle_autosprite_v1.png",
	"walk": SHEET_DIR + "dolmuji_walk_autosprite_v1.png",
	"attack": SHEET_DIR + "dolmuji_attack_autosprite_v1.png",
	"dash": SHEET_DIR + "dolmuji_dash_autosprite_v1.png",
	"victory": SHEET_DIR + "dolmuji_victory_autosprite_v1.png",
	"defeat": SHEET_DIR + "dolmuji_defeat_autosprite_v1.png",
	"stun": SHEET_DIR + "dolmuji_stun_autosprite_v1.png",
}
const STATE_ORDER := ["idle", "walk", "attack", "dash", "victory", "defeat", "stun"]
const GRID_COLS := 4
const GRID_ROWS := 2
const FRAME_COUNT := 8
const SHEET_BODY_CELL := 256.0
const SHEET_CELL_MARGIN := 64.0
# 돌진 시트는 선 자세 → 내리 돌진 → 선 자세 원샷이라, 돌진이 이어지는 동안은 돌진 자세 칸만 돈다.
const DASH_LOOP_FRAMES := [2, 3, 4]
const DRAW_SIZE := Vector2(128.0, 128.0)
const VISUAL_CENTER_Y_OFFSET := 16.0
const MOVING_THRESHOLD := 0.16
const MOVE_RELEASE_SEC := 0.12
const ATTACK_HOLD_SEC := 0.42
const FRAME_INTERVAL := {
	"idle": 0.16, "walk": 0.10, "attack": 0.05, "dash": 0.06,
	"victory": 0.10, "defeat": 0.10, "stun": 0.085,
}
const PLACEHOLDER_FILL := Color(0.47, 0.67, 1.0, 0.92)

var _textures: Dictionary = {}
var _loaded := false
var _prewarm_idx := 0
var _last_center_x := INF
var _is_moving := false
var _move_release := 0.0
var _attack_timer := 0.0
var _prev_hit_active := false
var _last_msec := 0
var _time := 0.0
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
	_textures[key] = ProjectResourceLoader.load_texture(SHEET_PATHS[key])
	_prewarm_idx += 1
	return false


func reset() -> void:
	_last_center_x = INF
	_is_moving = false
	_move_release = 0.0
	_attack_timer = 0.0
	_prev_hit_active = false
	_last_msec = 0


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if canvas == null:
		return
	_ensure_textures()
	var dt: float = _consume_dt()
	_time += dt

	var visual_rect := get_visual_rect(context, shake_offset)
	var center := visual_rect.get_center()

	_update_motion(dt, center.x)
	_update_attack(dt, context)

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


func _select_state(context: Dictionary) -> String:
	if bool(context.get("boss_defeat_active", false)):
		return "defeat"
	if bool(context.get("boss_victory_active", false)):
		return "victory"
	if _is_stunned(context):
		return "stun"
	if bool(context.get("boss_dash_active", false)):
		return "dash"
	if _attack_timer > 0.0:
		return "attack"
	if _is_moving:
		return "walk"
	return "idle"


func _is_stunned(context: Dictionary) -> bool:
	return bool(context.get("active_item_boss_stun_active", false)) \
		or bool(context.get("ragnarok_hammer_boss_stun_active", false))


func _frame_for_state(state: String, context: Dictionary) -> int:
	match state:
		"attack":
			var prog: float = clampf(1.0 - _attack_timer / ATTACK_HOLD_SEC, 0.0, 1.0)
			return clampi(int(prog * float(FRAME_COUNT)), 0, FRAME_COUNT - 1)
		"dash":
			var raw: int = _loop_frame(state)
			if context.has("boss_dash_frame"):
				raw = int(context.get("boss_dash_frame", 0))
			return int(DASH_LOOP_FRAMES[posmod(raw, DASH_LOOP_FRAMES.size())])
		"victory":
			return clampi(int(context.get("boss_victory_frame", _loop_frame(state))), 0, FRAME_COUNT - 1)
		"defeat":
			return clampi(int(context.get("boss_defeat_frame", _loop_frame(state))), 0, FRAME_COUNT - 1)
		_:
			return _loop_frame(state)


func _loop_frame(state: String) -> int:
	var interval: float = float(FRAME_INTERVAL.get(state, 0.12))
	return int(_time / maxf(0.001, interval)) % FRAME_COUNT


func _update_motion(dt: float, center_x: float) -> void:
	if is_inf(_last_center_x):
		_last_center_x = center_x
		return
	if absf(center_x - _last_center_x) > MOVING_THRESHOLD:
		_is_moving = true
		_move_release = MOVE_RELEASE_SEC
	else:
		_move_release = maxf(0.0, _move_release - dt)
		if _move_release <= 0.0:
			_is_moving = false
	_last_center_x = center_x


func _update_attack(dt: float, context: Dictionary) -> void:
	var hit: bool = bool(context.get("boss_hit_active", false))
	if hit and not _prev_hit_active:
		_attack_timer = ATTACK_HOLD_SEC   # boss_hit_active 상승 에지 → attack 1회 재생
	_prev_hit_active = hit
	_attack_timer = maxf(0.0, _attack_timer - dt)


func _draw_frame(canvas: CanvasItem, state: String, frame: int, center: Vector2, draw_size: Vector2) -> void:
	var texture: Texture2D = _textures.get(state, null)
	if texture == null:
		texture = _textures.get("idle", null)
	if texture == null:
		canvas.draw_rect(Rect2(center - draw_size * 0.5, draw_size), PLACEHOLDER_FILL)
		return
	var tex_size: Vector2 = texture.get_size()
	var cell_w: float = tex_size.x / float(GRID_COLS)
	var cell_h: float = tex_size.y / float(GRID_ROWS)
	var safe_frame: int = posmod(frame, FRAME_COUNT)
	var col: int = safe_frame % GRID_COLS
	var row: int = int(floor(float(safe_frame) / float(GRID_COLS)))
	var src := Rect2(Vector2(float(col) * cell_w, float(row) * cell_h), Vector2(cell_w, cell_h))
	BossEnragedVisual.draw_body_region(canvas, _enraged_glow, texture, _sheet_target_rect(center, draw_size), src, _enraged_body_modulate)


# 몸 사각형(draw_size)을 여백 비율만큼 사방으로 넓힌 시트 그리기 사각형. 몸 중심·크기는 그대로다.
func _sheet_target_rect(center: Vector2, draw_size: Vector2) -> Rect2:
	var grow := draw_size * (SHEET_CELL_MARGIN / SHEET_BODY_CELL)
	return Rect2(center - draw_size * 0.5 - grow, draw_size + grow * 2.0)


func get_debug_sheet_target_rect(center: Vector2, draw_size: Vector2) -> Rect2:
	return _sheet_target_rect(center, draw_size)


func get_asset_status() -> Dictionary:
	_ensure_textures()
	var out: Dictionary = {}
	for key in STATE_ORDER:
		out["stage6_tetriser_" + key] = _textures.get(key, null) != null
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
