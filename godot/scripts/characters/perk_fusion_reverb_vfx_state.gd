extends RefCounted

# 상승무공 「잔향」(reverb) 시각 상태.
#
# 게임플레이 수치(+70% 이동 속도, 3초)는 perk_fusion_byproduct_runtime 이 갖고,
# 여기는 잔상 스폰·발동 플래시·상시 위상 같은 시각 상태 계약만 갖는다.
# 그리기는 분리형 호스트(perk_fusion_reverb_fx_host)가 전담한다: 절차 베이크
# 조각 + 전용 셰이더 + GPUParticles2D + Tween. 이 상태는 프레임 스냅샷만 준다.
#
# 계약(씰이 고정한다)
# - 활성 샘플 대기: 실제 플레이어 샘플 전에는 보이지 않는다.
# - 잔상 상한 MAX_ECHO_COUNT, 순간이동(TELEPORT_DISTANCE_PX 이상) 시 전량 정리,
#   정지 프레임 무스폰, 만료 틱 동시 소멸, 라운드/전체 리셋.
# - 잔상 레코드는 슬롯 풀에서 재사용한다(매 스폰 new() 금지).
# - clear_visuals/reset_round/reset_all/만료는 바인딩된 호스트까지 관통한다.

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const ReverbTextureCache := preload("res://scripts/characters/perk_fusion_reverb_texture_cache.gd")

const ACTIVATION_FLASH_SEC := 0.46
const ECHO_LIFETIME_SEC := 0.44
const ECHO_SPAWN_INTERVAL_SEC := 0.075
const MIN_ECHO_TRAVEL_PX := 5.0
const TELEPORT_DISTANCE_PX := 180.0
const MAX_ECHO_COUNT := 6
const ECHO_POOL_SIZE := MAX_ECHO_COUNT + 1
const PLAYER_SIZE_FALLBACK := Vector2(155.0, 50.0)
# 이동 비율(0..1): 잔향 +70% 로 달리는 패들 속도를 1 로 본다. 셰이더 도플러와
# 입자 여운 속도가 이 값을 쓴다.
const MOVE_RATIO_REFERENCE_SPEED_PX_PER_SEC := 820.0
const MOVE_RATIO_SMOOTHING := 0.42
# 호스트가 없는 환경(부트 소유자 부재·테스트)에서만 남는 최소 폴백 판 알파.
# 생산 경로는 항상 modular_host 여야 하고 씰이 그것을 확인한다(GRT-063).
const FALLBACK_PLATE_ALPHA := 0.14

static var QUAD_UVS := PackedVector2Array([
	Vector2(0.0, 0.0),
	Vector2(1.0, 0.0),
	Vector2(1.0, 1.0),
	Vector2(0.0, 1.0),
])

var _active := false
var _activation_flash_remaining_sec := 0.0
var _phase_sec := 0.0
var _spawn_cooldown_sec := 0.0
var _sample_ready := false
var _player_center := Vector2.ZERO
var _player_size := PLAYER_SIZE_FALLBACK
var _last_sample_center := Vector2.ZERO
var _last_move_direction := Vector2.RIGHT
var _move_ratio := 0.0
var _remaining_sec := -1.0
var _echoes: Array[Dictionary] = []
var _echo_pool: Array[Dictionary] = []
var _trigger_count := 0
var _next_echo_id := 1
var _fx_host: Node = null
var _quad_points := PackedVector2Array([
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
	Vector2.ZERO,
])
var _quad_colors := PackedColorArray([
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
	Color.WHITE,
])


func _init() -> void:
	for _slot in range(ECHO_POOL_SIZE):
		_echo_pool.append({
			"id": 0,
			"center": Vector2.ZERO,
			"size": PLAYER_SIZE_FALLBACK,
			"direction": Vector2.RIGHT,
			"age_sec": 0.0,
		})


func trigger() -> void:
	if not _active:
		_release_all_echoes()
		_sample_ready = false
	_active = true
	_activation_flash_remaining_sec = ACTIVATION_FLASH_SEC
	_spawn_cooldown_sec = 0.0
	_phase_sec = 0.0
	_trigger_count += 1


func advance(delta: float, owner: Object, buff_active: bool, remaining_sec: float = -1.0) -> bool:
	var safe_delta := maxf(0.0, delta)
	if not buff_active:
		clear_visuals()
		return false
	_active = true
	_remaining_sec = remaining_sec
	_phase_sec += safe_delta
	_activation_flash_remaining_sec = maxf(0.0, _activation_flash_remaining_sec - safe_delta)
	_spawn_cooldown_sec = maxf(0.0, _spawn_cooldown_sec - safe_delta)
	_age_echoes(safe_delta)
	if owner == null:
		return has_visible_effects()

	_player_size = _read_player_size(owner)
	_player_center = BattleSceneOwnerReader.get_vector2(
		owner,
		"player_pos",
		_player_center - _player_size * 0.5
	) + _player_size * 0.5
	if not _sample_ready:
		_last_sample_center = _player_center
		_sample_ready = true
		return true

	var displacement := _player_center - _last_sample_center
	var travel := displacement.length()
	var target_move_ratio := 0.0
	if travel > TELEPORT_DISTANCE_PX:
		_release_all_echoes()
	elif travel >= MIN_ECHO_TRAVEL_PX:
		_last_move_direction = displacement / travel
		target_move_ratio = clampf(
			(travel / maxf(safe_delta, 0.0001)) / MOVE_RATIO_REFERENCE_SPEED_PX_PER_SEC,
			0.0,
			1.0
		)
		if _spawn_cooldown_sec <= 0.0:
			_spawn_echo(_last_sample_center, _last_move_direction)
			_spawn_cooldown_sec = ECHO_SPAWN_INTERVAL_SEC
	_move_ratio = lerpf(_move_ratio, target_move_ratio, MOVE_RATIO_SMOOTHING)
	if _move_ratio < 0.01:
		_move_ratio = 0.0
	_last_sample_center = _player_center
	return true


func clear_visuals() -> void:
	_active = false
	_activation_flash_remaining_sec = 0.0
	_phase_sec = 0.0
	_spawn_cooldown_sec = 0.0
	_sample_ready = false
	_player_center = Vector2.ZERO
	_last_sample_center = Vector2.ZERO
	_last_move_direction = Vector2.RIGHT
	_move_ratio = 0.0
	_remaining_sec = -1.0
	_release_all_echoes()
	# 논리 가시성이 false 로 떨어지는 것만으로는 셰이더·파티클이 멈추지 않는다.
	# 득점/서브 대기/라운드 재시작/리셋/취소/만료 틱이 전부 이 경로를 지나므로
	# 바인딩된 호스트를 여기서 직접 끈다.
	_reset_fx_host()


func reset_round() -> void:
	clear_visuals()


func reset_all() -> void:
	clear_visuals()
	_trigger_count = 0
	_next_echo_id = 1


func has_visible_effects() -> bool:
	return _active and _sample_ready


# 분리형 호스트 바인딩. 부트 프리웜 컨트롤러가 씬에 부착한 호스트를 넘긴다.
func bind_fx_host(host: Node) -> void:
	_fx_host = host


func get_fx_host() -> Node:
	if _fx_host != null and is_instance_valid(_fx_host):
		return _fx_host
	return null


func get_visual_route() -> String:
	if get_fx_host() != null:
		return "modular_host"
	if ReverbTextureCache.get_texture("echo_plate") != null:
		return "fallback_plate"
	return "none"


# 분리형 호스트가 매 프레임 읽는 스냅샷. 잔상 배열은 참조로 넘긴다(프레임마다
# 복제 금지). 논리 가시성이 false 여도 드로어는 이 스냅샷을 보내 호스트를 끈다.
func get_fx_snapshot() -> Dictionary:
	return {
		"active": has_visible_effects(),
		"player_center": _player_center,
		"player_size": _player_size,
		"move_direction": _last_move_direction,
		"move_ratio": _move_ratio,
		"phase_sec": _phase_sec,
		"flash_ratio": clampf(_activation_flash_remaining_sec / ACTIVATION_FLASH_SEC, 0.0, 1.0),
		"remaining_sec": _remaining_sec,
		"intensity": 1.0,
		"trigger_serial": _trigger_count,
		"echoes": _echoes,
		"echo_lifetime_sec": ECHO_LIFETIME_SEC,
		"visual_route": get_visual_route(),
	}


# 즉시모드 진입점(플레이필드 팬아웃). 호스트가 바인딩된 생산 경로에서는 호스트가
# 전 겹을 그리므로 아무것도 그리지 않는다. 호스트가 없을 때만 최소 폴백 판.
func draw(canvas: CanvasItem, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null or not has_visible_effects():
		return
	if get_fx_host() != null:
		return
	_draw_fallback_plates(canvas, shake_offset)


func get_snapshot() -> Dictionary:
	return {
		"reverb_vfx_active": has_visible_effects(),
		"reverb_vfx_activation_flash_remaining_sec": _activation_flash_remaining_sec,
		"reverb_vfx_phase_sec": _phase_sec,
		"reverb_vfx_echo_count": _echoes.size(),
		"reverb_vfx_echoes": _echoes.duplicate(true),
		"reverb_vfx_player_center": _player_center,
		"reverb_vfx_player_size": _player_size,
		"reverb_vfx_move_direction": _last_move_direction,
		"reverb_vfx_move_ratio": _move_ratio,
		"reverb_vfx_remaining_sec": _remaining_sec,
		"reverb_vfx_trigger_count": _trigger_count,
		"reverb_vfx_visual_route": get_visual_route(),
		"reverb_vfx_echo_pool_free": _echo_pool.size(),
		"reverb_vfx_echo_pool_capacity": ECHO_POOL_SIZE,
	}


func get_echo_pool_stats() -> Dictionary:
	return {
		"capacity": ECHO_POOL_SIZE,
		"free": _echo_pool.size(),
		"active": _echoes.size(),
	}


func _reset_fx_host() -> void:
	var host: Node = get_fx_host()
	if host != null and host.has_method("reset_host"):
		host.reset_host()


func _age_echoes(delta: float) -> void:
	for index in range(_echoes.size() - 1, -1, -1):
		var echo: Dictionary = _echoes[index]
		echo["age_sec"] = float(echo.get("age_sec", 0.0)) + delta
		if float(echo.get("age_sec", 0.0)) >= ECHO_LIFETIME_SEC:
			_echoes.remove_at(index)
			_echo_pool.append(echo)


# 슬롯 풀: 상한을 넘기면 가장 오래된 잔상을 먼저 풀로 돌려보내고 그 슬롯을 다시
# 쓴다. 풀 크기가 상한 + 1 이므로 정상 경로에서 풀이 비는 일은 없다.
func _spawn_echo(center: Vector2, direction: Vector2) -> void:
	while _echoes.size() >= MAX_ECHO_COUNT:
		_echo_pool.append(_echoes.pop_front())
	var echo: Dictionary
	if _echo_pool.is_empty():
		echo = _echoes.pop_front()
	else:
		echo = _echo_pool.pop_back()
	echo["id"] = _next_echo_id
	echo["center"] = center
	echo["size"] = _player_size
	echo["direction"] = direction
	echo["age_sec"] = 0.0
	_echoes.append(echo)
	_next_echo_id += 1


func _release_all_echoes() -> void:
	while not _echoes.is_empty():
		_echo_pool.append(_echoes.pop_back())


# 프리웜 미완/호스트 부재 안전망. 생산 경로에서는 절대 여기 오면 안 된다.
# 선을 긋지 않고 굽힌 캡슐 판만 MIX 로 옅게 올린다.
func _draw_fallback_plates(canvas: CanvasItem, shake_offset: Vector2) -> void:
	var plate: Texture2D = ReverbTextureCache.get_texture("echo_plate")
	if plate == null:
		return
	for echo: Dictionary in _echoes:
		var age := clampf(float(echo.get("age_sec", 0.0)), 0.0, ECHO_LIFETIME_SEC)
		var life := 1.0 - age / ECHO_LIFETIME_SEC
		var direction: Vector2 = echo.get("direction", Vector2.RIGHT)
		if direction.length_squared() <= 0.0001:
			direction = Vector2.RIGHT
		var echo_size: Vector2 = echo.get("size", PLAYER_SIZE_FALLBACK)
		var center: Vector2 = echo.get("center", Vector2.ZERO) + shake_offset
		_draw_piece(
			canvas,
			plate,
			center,
			echo_size,
			direction.angle(),
			Color(0.36, 0.96, 1.0, FALLBACK_PLATE_ALPHA * life * life)
		)
	var flash_fade := clampf(_activation_flash_remaining_sec / ACTIVATION_FLASH_SEC, 0.0, 1.0)
	_draw_piece(
		canvas,
		plate,
		_player_center + shake_offset,
		_player_size * (1.15 + 0.35 * flash_fade),
		_last_move_direction.angle(),
		Color(0.36, 0.96, 1.0, FALLBACK_PLATE_ALPHA * (0.6 + 0.4 * flash_fade))
	)


func _draw_piece(
	canvas: CanvasItem,
	texture: Texture2D,
	center: Vector2,
	piece_size: Vector2,
	rotation_rad: float,
	color: Color
) -> void:
	if texture == null or color.a <= 0.002:
		return
	var half_x := piece_size.x * 0.5
	var half_y := piece_size.y * 0.5
	var cs := cos(rotation_rad)
	var sn := sin(rotation_rad)
	var axis_x := Vector2(cs, sn) * half_x
	var axis_y := Vector2(-sn, cs) * half_y
	_quad_points[0] = center - axis_x - axis_y
	_quad_points[1] = center + axis_x - axis_y
	_quad_points[2] = center + axis_x + axis_y
	_quad_points[3] = center - axis_x + axis_y
	_quad_colors[0] = color
	_quad_colors[1] = color
	_quad_colors[2] = color
	_quad_colors[3] = color
	canvas.draw_primitive(_quad_points, _quad_colors, QUAD_UVS, texture)


func _read_player_size(owner: Object) -> Vector2:
	return Vector2(
		maxf(1.0, float(BattleSceneOwnerReader.get_value(owner, "player_paddle_width", PLAYER_SIZE_FALLBACK.x))),
		maxf(1.0, float(BattleSceneOwnerReader.get_value(owner, "player_paddle_height", PLAYER_SIZE_FALLBACK.y)))
	)
