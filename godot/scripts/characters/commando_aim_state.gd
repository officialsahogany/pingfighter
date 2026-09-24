extends RefCounted

# 호란(commando) 트윈스틱 조준 상태 (사용자 결정 2026-09-22: 화기를 들면 항상 마우스를 따라
# 조준, 이동 중에도 조준 자세, 뼈대 먼저·무기 오버레이는 임시).
#
# 물리 틱마다 배틀 씬 뷰포트의 마우스를 전장 좌표로 옮겨(뷰 레이아웃의 game_offset /
# render_scale) 손 위치에서 포인터를 향한 각(0 = 수직 위, + = 오른쪽)을 잡는다. 각은
# ±MAX_ANGLE_DEGREES 로 접고, 몸 시트 띠(left / center / right)는 히스테리시스로 나눠 경계에서
# 떨리지 않게 한다. 스냅샷은 (1) 화기 발사 기하(commando_firearm_origin_geometry 가 보스 자동
# 목표 대신 이 방향으로 쏜다)와 (2) draw 컨텍스트(조준 몸 시트 선택 + 무기 오버레이 회전)가
# 같은 값을 읽는다 — 표시와 물리가 한 원천(feedback: 표시≠물리 금지).
#
# 포인터가 없는 곳(모바일·헤드리스·트리 밖·패드 사용)은 available=false 로 두고 종전 보스
# 자동 조준·정면 띠 그대로다. 씰/하네스는 set_override 로 포인터를 흉내낸다.
#
# 조준형이 아닌 화기(벽력완구 수직 발사·질려포통·화조뢰)는 포인터를 따라 기울지 않는다(사용자 2026-09-24):
# 들고 있는 동안 가운데 띠·각 0 으로 곧게 들고, 포인터 위치만 계속 적어 두어 조준형으로 바꾸면 다음 틱에 겨눈다.

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const GamepadInput := preload("res://scripts/core/gamepad_input.gd")
const CommandoAimAnchorTable := preload("res://scripts/characters/commando_aim_anchor_table.gd")
const CommandoFirearmOriginGeometry := preload("res://scripts/characters/commando_firearm_origin_geometry.gd")

const FIELD_HEIGHT := 750.0
# 좌우 끝 코너까지 겨눌 수 있어야 한다(왼쪽 끝에서 오른쪽 위 코너 ≈ 62°).
const MAX_ANGLE_DEGREES := 80.0
# 몸 시트 띠 경계와 히스테리시스(도).
const BAND_ENTER_DEGREES := 18.0
const BAND_EXIT_DEGREES := 12.0
const BAND_LEFT := "left"
const BAND_CENTER := "center"
const BAND_RIGHT := "right"
# 포인터가 손에 너무 가까우면(같은 셀 안) 이전 각을 유지한다.
const MIN_POINTER_DISTANCE := 6.0
const BASE_WEAPON_ID := "pistol"

var available: bool = false
var angle_degrees: float = 0.0
var direction: Vector2 = Vector2.UP
var band: String = BAND_CENTER
var pointer_playfield: Vector2 = Vector2.ZERO
var aim_origin: Vector2 = Vector2.ZERO
var weapon_id: String = "pistol"
var pointer_aim_weapon: bool = true
# 발사 기하용 총구 셀 좌표(무기 오버레이 회전 끝점). 조준 불가면 ZERO.
var muzzle_source: Vector2 = Vector2.ZERO
# 씰 전용: {"available": bool, "position": Vector2(전장 좌표)}. 비어 있으면 실제 뷰포트 마우스.
var _override: Dictionary = {}


func reset() -> void:
	available = false
	angle_degrees = 0.0
	direction = Vector2.UP
	band = BAND_CENTER
	pointer_playfield = Vector2.ZERO
	aim_origin = Vector2.ZERO
	muzzle_source = Vector2.ZERO


func reset_round() -> void:
	# 라운드 사이에도 조준은 이어진다(포인터는 그대로 있다). 아무것도 하지 않는다.
	pass


func set_override(override: Dictionary) -> void:
	_override = override.duplicate(true) if override != null else {}


func clear_override() -> void:
	_override = {}


# 물리 틱 진입점. origin = 손(총 그립) 위치의 전장 좌표, current_weapon_id = 들고 있는 화기.
func sample(owner: Object, registry: Object, origin: Vector2, current_weapon_id: String = "pistol") -> void:
	aim_origin = origin
	weapon_id = current_weapon_id if not current_weapon_id.is_empty() else "pistol"
	pointer_aim_weapon = CommandoFirearmOriginGeometry.is_pointer_aim_weapon(weapon_id, BASE_WEAPON_ID)
	var pointer: Dictionary = resolve_pointer(owner, registry, _override)
	if not bool(pointer.get("available", false)):
		available = false
		muzzle_source = Vector2.ZERO
		return
	available = true
	pointer_playfield = _as_vector2(pointer.get("position", origin))
	if not pointer_aim_weapon:
		angle_degrees = 0.0
		direction = Vector2.UP
		band = BAND_CENTER
		muzzle_source = CommandoAimAnchorTable.resolve_muzzle_source(BAND_CENTER, weapon_id, 0.0)
		return
	var delta: Vector2 = pointer_playfield - origin
	if delta.length_squared() >= MIN_POINTER_DISTANCE * MIN_POINTER_DISTANCE:
		angle_degrees = angle_toward(origin, pointer_playfield)
	direction = direction_from_angle(angle_degrees)
	band = band_for_angle(angle_degrees, band)
	muzzle_source = CommandoAimAnchorTable.resolve_muzzle_source(band, weapon_id, angle_degrees)


func get_snapshot() -> Dictionary:
	return {
		"available": available,
		"angle_degrees": angle_degrees,
		"direction": direction,
		"band": band,
		"pointer": pointer_playfield,
		"origin": aim_origin,
		"weapon_id": weapon_id,
		"pointer_aim_weapon": pointer_aim_weapon,
		"muzzle_source": muzzle_source,
	}


# --- 순수 계산 (씰이 직접 호출) ---

# 원점에서 포인터를 향한 각(도). 0 = 수직 위, + = 오른쪽. 부채꼴 밖은 가장자리로 접는다.
static func angle_toward(origin: Vector2, pointer: Vector2) -> float:
	var delta: Vector2 = pointer - origin
	if delta.length_squared() < 0.000001:
		return 0.0
	return clampf(rad_to_deg(atan2(delta.x, -delta.y)), -MAX_ANGLE_DEGREES, MAX_ANGLE_DEGREES)


static func direction_from_angle(degrees: float) -> Vector2:
	var radians: float = deg_to_rad(degrees)
	return Vector2(sin(radians), -cos(radians))


# 히스테리시스 띠: 경계를 BAND_ENTER 로 넘어야 옆 띠로 가고, BAND_EXIT 안으로 돌아와야 가운데로 온다.
static func band_for_angle(degrees: float, previous_band: String) -> String:
	match previous_band:
		BAND_LEFT:
			if degrees > -BAND_EXIT_DEGREES:
				return BAND_RIGHT if degrees >= BAND_ENTER_DEGREES else BAND_CENTER
			return BAND_LEFT
		BAND_RIGHT:
			if degrees < BAND_EXIT_DEGREES:
				return BAND_LEFT if degrees <= -BAND_ENTER_DEGREES else BAND_CENTER
			return BAND_RIGHT
		_:
			if degrees <= -BAND_ENTER_DEGREES:
				return BAND_LEFT
			if degrees >= BAND_ENTER_DEGREES:
				return BAND_RIGHT
			return BAND_CENTER


# 포인터를 쓸 수 있는가. 패드 사용 버튼·모바일·헤드리스·트리 밖은 불가.
static func is_pointer_available(owner: Object, override: Dictionary = {}) -> bool:
	if not override.is_empty():
		return bool(override.get("available", false))
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		return false
	if DisplayServer.get_name().to_lower().contains("headless"):
		return false
	if GamepadInput.is_active_item_use_pressed():
		return false
	return owner is CanvasItem and (owner as CanvasItem).is_inside_tree()


# {"available": bool, "position": Vector2(전장 좌표)}.
static func resolve_pointer(owner: Object, registry: Object, override: Dictionary = {}) -> Dictionary:
	if not override.is_empty():
		return {
			"available": bool(override.get("available", false)),
			"position": _as_vector2(override.get("position", Vector2.ZERO)),
		}
	if not is_pointer_available(owner):
		return {"available": false, "position": Vector2.ZERO}
	var canvas: CanvasItem = owner as CanvasItem
	var viewport: Viewport = canvas.get_viewport()
	if viewport == null:
		return {"available": false, "position": Vector2.ZERO}
	return {
		"available": true,
		"position": viewport_to_playfield(viewport.get_mouse_position(), canvas.get_viewport_rect().size, owner, registry),
	}


# 뷰포트 좌표 → 전장 좌표. 레이아웃은 부트가 만든 캐시 인스턴스만 조회한다(핫 패스 지연 생성
# 없음, GRT-003). 없으면 중앙 정렬 폴백.
static func viewport_to_playfield(viewport_position: Vector2, view_size: Vector2, owner: Object, registry: Object) -> Vector2:
	var game_width: float = PlayfieldWidthPolicy.get_width(owner)
	var game_size := Vector2(game_width, FIELD_HEIGHT)
	var game_offset: Vector2 = (view_size - game_size) * 0.5
	var render_scale := 1.0
	var layout_module: Object = null
	if registry != null and registry.has_method("get_cached_instance"):
		layout_module = registry.get_cached_instance("battle_view_layout")
	if layout_module != null and layout_module.has_method("build_game_layout"):
		var layout: Variant = layout_module.build_game_layout(view_size, game_width, FIELD_HEIGHT)
		if layout is Dictionary:
			game_offset = _as_vector2((layout as Dictionary).get("game_offset", game_offset))
			render_scale = maxf(0.001, float((layout as Dictionary).get("render_scale", 1.0)))
	return (viewport_position - game_offset) / render_scale


static func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO
