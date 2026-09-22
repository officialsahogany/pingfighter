extends RefCounted

# 투척류 포인터 조준 (사용자 결정 2026-09-21).
#
# 번호키 / HUD 슬롯 클릭으로 투척류를 쓰면 곧바로 던지지 않고 아이템을 든 채 머리 위에
# 부채꼴 + 화살표가 뜬다(탑 경로 선택 게이지와 같은 그림). 화살표는 마우스를 따라 돌고,
# 좌클릭이 종전 와인드업(들어올림 → 유지 → 릴리즈, 준비동작 전체)을 시작해 그 방향으로
# 던진다(사용자 2026-09-22: 방향 결정 뒤 최종 투척의 준비동작은 종전 그대로). 착지점은
# 화살표 방향선이 아이템 고유의 착지 줄(y)과 만나는 x 다 — 각 아이템의 착지 y 상수와
# 벽 / HUD 장애물 클램프는 종전 그대로. 조준 중에는 이동·스킬이 자유롭고(플레이어 제어
# 잠금은 릴리즈 구간만), 같은 번호키를 다시 누르면 취소되어 아이템이 슬롯으로 돌아간다.
#
# 포인터가 없는 곳(패드 사용 버튼·모바일·헤드리스·트리 밖 픽스처)은 종전 보스 자동 조준
# 그대로 즉시 던진다. 부메랑(유도·귀환)과 귀주뢰(발밑 설치)는 조준 의미가 없어 제외.

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const GamepadInput := preload("res://scripts/core/gamepad_input.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const ThrowAimSettings := preload("res://scripts/core/throw_aim_settings.gd")

const FIELD_HEIGHT := 750.0

# pending_throw 사전에 실리는 조준 필드.
const HOLD_KEY := "aim_hold"
const ANGLE_KEY := "aim_angle_degrees"
const ORIGIN_KEY := "aim_origin"
const LANDING_Y_KEY := "aim_landing_y"
const AIM_ERROR_SCALE_KEY := "aim_error_scale"
const POINTER_AIMED_KEY := "aim_pointer_confirmed"

# 부채꼴 텍스처(탑 경로 조준 게이지)가 그리는 각. 화살표는 이 밖으로 못 나간다.
const MAX_ANGLE_DEGREES := 55.0
# 조준 투척 오차(사용자 2026-09-22: 마우스 조준도 무조건 그 방향은 아니다). 클릭 확정 각에
# 아이템 조준 오차(`<ITEM>_AIM_ERROR_DEGREES`, 없으면 기본값) × 이 배율의 균등 난수를 한 번
# 더한다. 종전 자동 조준의 ±15°/±12° 대비 0.4 배 = ±6° / ±4.8°.
const POINTER_AIM_ERROR_SCALE := 0.4
const POINTER_AIM_DEFAULT_ERROR_DEGREES := 15.0
const POINTER_ANGLE_KEY := "aim_pointer_angle_degrees"
# 게이지 원점 = 패들 위 이만큼(탑 경로 게이지와 같은 간격).
const GAUGE_PLAYER_GAP := 100.0
const GAUGE_RADIUS := 58.0
# 무장 상태의 release_msec. 시계가 절대 못 닿는 값이라 시간 릴리즈가 일어나지 않고, 모달
# 시간 이동(+delta)을 더해도 오버플로하지 않는다.
const HOLD_RELEASE_SENTINEL_MSEC := 1 << 40

const POINTER_AIM_ITEM_NAMES := {
	"grenade": true,
	"flare": true,
	"tear_gas": true,
	"dynamite": true,
	"molotov": true,
	"banana": true,
	"soap": true,
}


static func is_pointer_aim_item(item_name: String) -> bool:
	return bool(POINTER_AIM_ITEM_NAMES.get(item_name.strip_edges(), false))


static func is_hold(pending_throw: Dictionary) -> bool:
	return bool(pending_throw.get(HOLD_KEY, false))


# 포인터 조준을 쓸 수 있는가. override 는 씰 전용(헤드리스에서 포인터를 흉내낸다).
static func is_pointer_aim_available(owner: Object, override: Dictionary = {}) -> bool:
	if not override.is_empty():
		return bool(override.get("available", false))
	# ESC → 설정 → 게임 탭 "투척 아이템 조준": 자동 조준이면 종전 즉시 자동 목표 경로다.
	if not ThrowAimSettings.is_manual_throw_aim():
		return false
	if OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios"):
		return false
	if DisplayServer.get_name().to_lower().contains("headless"):
		return false
	# 패드 사용 버튼(Y)으로 쓴 아이템은 종전처럼 즉시 던진다 — 패드에는 조준 포인터가 없다.
	if GamepadInput.is_active_item_use_pressed():
		return false
	return owner is CanvasItem and (owner as CanvasItem).is_inside_tree()


# 현재 포인터의 전장 좌표. {"available": bool, "position": Vector2}.
static func resolve_pointer(owner: Object, registry: Object, override: Dictionary = {}) -> Dictionary:
	if not override.is_empty():
		return {
			"available": bool(override.get("available", false)),
			"position": _as_vector2(override.get("position", Vector2.ZERO)),
		}
	if not (owner is CanvasItem) or not (owner as CanvasItem).is_inside_tree():
		return {"available": false, "position": Vector2.ZERO}
	var canvas: CanvasItem = owner as CanvasItem
	var viewport: Viewport = canvas.get_viewport()
	if viewport == null:
		return {"available": false, "position": Vector2.ZERO}
	return {
		"available": true,
		"position": viewport_to_playfield(viewport.get_mouse_position(), canvas.get_viewport_rect().size, owner, registry),
	}


# 뷰포트 좌표 → 전장 좌표. 레이아웃은 부트 프리웜이 만든 캐시 인스턴스만 조회한다(핫 패스
# 지연 생성 없음, GRT-003). 없으면 링펫 클릭 라우터와 같은 중앙 정렬 폴백.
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


# 게이지 원점: 손(start_position) 바로 위, 패들 상단에서 GAUGE_PLAYER_GAP 만큼.
static func gauge_origin(start_position: Vector2, player_pos: Vector2) -> Vector2:
	return Vector2(start_position.x, player_pos.y - GAUGE_PLAYER_GAP)


# 원점에서 포인터를 향한 각(도). 0 = 수직 위, + = 오른쪽. 부채꼴 밖은 가장자리로 접는다.
static func angle_toward(origin: Vector2, pointer: Vector2) -> float:
	var delta: Vector2 = pointer - origin
	if delta.length_squared() < 0.000001:
		return 0.0
	var angle_degrees: float = rad_to_deg(atan2(delta.x, -delta.y))
	return clampf(angle_degrees, -MAX_ANGLE_DEGREES, MAX_ANGLE_DEGREES)


# 각(도)을 단위 방향으로. angle_toward 와 같은 규약(0 = 위).
static func direction_from_angle(angle_degrees: float) -> Vector2:
	var radians: float = deg_to_rad(angle_degrees)
	return Vector2(sin(radians), -cos(radians))


# 손(start)에서 각도 방향으로 던진 선이 착지 줄 y 와 만나는 x.
static func landing_x(start_position: Vector2, angle_degrees: float, landing_y: float) -> float:
	var rise: float = maxf(1.0, start_position.y - landing_y)
	return start_position.x + tan(deg_to_rad(angle_degrees)) * rise


# 무장(hold) 필드 — 활성화가 pending_throw 의 extra_fields 로 싣는다.
static func build_hold_fields(start_position: Vector2, player_pos: Vector2, target_position: Vector2) -> Dictionary:
	var origin: Vector2 = gauge_origin(start_position, player_pos)
	return {
		HOLD_KEY: true,
		ORIGIN_KEY: origin,
		# 첫 화살표는 종전 자동 목표(보스 쪽)를 가리켰다가 다음 물리 틱부터 포인터를 따른다.
		ANGLE_KEY: angle_toward(origin, target_position),
		LANDING_Y_KEY: target_position.y,
		# 조준 오차는 클릭 확정 때 각에 한 번 더한다(pointer_aim_error_degrees). 릴리즈 시 오차는
		# 0 으로 곱해 두 번 적용되지 않게 한다.
		AIM_ERROR_SCALE_KEY: 0.0,
	}


# 클릭 확정 때 더하는 조준 오차의 반폭(도). 아이템 상수가 있으면 그것 × 배율, 없으면 기본 × 배율.
static func pointer_aim_error_degrees(controller: Object, item_name: String) -> float:
	var base_degrees: float = POINTER_AIM_DEFAULT_ERROR_DEGREES
	if controller != null:
		var value: Variant = controller.get(item_name.strip_edges().to_upper() + "_AIM_ERROR_DEGREES")
		if value is float or value is int:
			base_degrees = float(value)
	return maxf(0.0, base_degrees * POINTER_AIM_ERROR_SCALE)


static func player_pos(owner: Object) -> Vector2:
	return BattleSceneOwnerReader.get_vector2(
		owner,
		"player_pos",
		Vector2(PlayfieldWidthPolicy.get_width(owner) * 0.5 - 77.5, FIELD_HEIGHT - 50.0)
	)


static func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO
