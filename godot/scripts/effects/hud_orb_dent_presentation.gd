extends RefCounted

# HUD 큰 구슬 범퍼 눌림 연출 소유자 (Claude 절차 FX 레인, 2026-09-15).
#
# 물리(hud_bumper_dwell_state)는 공을 8프레임 소유하고, 이 모듈은 그 스냅샷을
# 읽어 hud_orb_dent_fx_host 에 "보이는 것" 만 싣는다:
#   - dwell 중  : 깊이 = 물리 눌림 깊이(전장 단위), 공 사본 = 렌더 보간 위치·법선 납작.
#   - 방출 직후 : 뒤울림(구슬이 바깥으로 부풀었다 잦아듦) + 링 파동 + 스플래시 one-shot
#                 + 액체 출렁임(pillar_orb_liquid_fx_host.request_slosh) 0.30초.
# 드로어(battle_playfield_ball_drawer.draw_ball)가 매 드로우 프레임 sync() 를 부른다.
# 게임플레이 상태를 쓰지 않는다. 표시≠물리: 공 사본은 렌더 보간 위치를 쓰고, 뒤울림은
# 여기 자체 시계다(물리 dwell 은 방출 프레임에 끝난다).

const HudOrbDentFxHost := preload("res://scripts/effects/hud_orb_dent_fx_host.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const HudLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")

const FX_HOST_NAME := HudOrbDentFxHost.HOST_NAME
const LIQUID_HOST_NAME := "PillarOrbLiquidFxHost"
const WOBBLE_DURATION_SEC := 0.30
const WOBBLE_AMPLITUDE_RATIO := 0.32
const WOBBLE_FREQ_HZ := 8.5
const WOBBLE_DECAY := 6.5
const RIPPLE_AMP_FIELD := 1.1
const RIPPLE_SPEED := 22.0
const BALL_SQUASH_MAX := 0.34
# 피드백28 B5(2026-09-17): 활주로 구슬을 칠 때 구슬은 공에 맞았을 때보다 2배 탄력으로 찌그러진다. 반대키 강한 튕김
# (B4)은 그만큼 더(1.6배), 진행키 미세 튕김은 덜(0.15배). 큰 구슬(기력·활주·보스)만 눌림 호스트가 있다.
const PADDLE_DASH_SQUASH_RATIO := 2.0
const ORB_RADIUS_FIELD := HudLayout.PILLAR_ORB_RADIUS_BASE
const LIQUID_SLOT_BY_OBSTACLE := {
	"player_gauge": "ki_gauge",
	"player_dash": "player_dash",
	"boss_orb": "boss_dash",
}

var _fx_host: Node = null
var _fx_host_add_pending := false
var _seen_serial := 0
var _wobble_serial := 0
var _wobble_started_msec := -1
var _wobble_obstacle_id := ""
var _wobble_normal := Vector2.UP
var _wobble_center_field := Vector2.ZERO
var _wobble_radius_field := float(ORB_RADIUS_FIELD)
var _wobble_max_depth := Dwell.MAX_DEPTH_PX
var _splash_serial := 0
var _paddle_wobble_serial := 0


func prewarm_assets_step() -> bool:
	return HudOrbDentFxHost.prewarm_assets_step()


func prewarm_runtime_nodes(owner: Object) -> void:
	HudOrbDentFxHost.prewarm_assets()
	if not (owner is Node):
		return
	var host := _get_or_create_fx_host_for_prewarm(owner as Node)
	if host != null and host.has_method("prewarm_runtime_nodes"):
		host.prewarm_runtime_nodes()


func is_wobbling(now_msec: int = Time.get_ticks_msec()) -> bool:
	return _wobble_started_msec >= 0 and (now_msec - _wobble_started_msec) < int(WOBBLE_DURATION_SEC * 1000.0)


# dwell 이 살아 있거나, 아직 소비하지 않은 방출이 있거나(방출 프레임: sync 가 뒤울림을
# 시작해야 한다), 뒤울림이 남아 있으면 이 프레임에 그릴 것이 있다. 드로어는 이 값으로
# sync 호출을 게이트하므로 방출 프레임을 빠뜨리면 호스트가 눌린 채 굳는다.
func has_visible_work(dwell: Object, now_msec: int = Time.get_ticks_msec(), paddle_hits: Object = null) -> bool:
	if dwell != null:
		if dwell.has_method("is_active") and bool(dwell.is_active()):
			return true
		if dwell.has_method("consume_release") and bool(dwell.consume_release(_wobble_serial)):
			return true
	if _has_pending_paddle_wobble(paddle_hits):
		return true
	return is_wobbling(now_msec)


func _has_pending_paddle_wobble(paddle_hits: Object) -> bool:
	return paddle_hits != null and paddle_hits.has_method("has_pending_paddle_wobble") and bool(paddle_hits.has_pending_paddle_wobble(_paddle_wobble_serial))


func reset() -> void:
	_wobble_started_msec = -1
	_wobble_serial = 0
	# _paddle_wobble_serial 은 되감지 않는다(hit state 의 serial 도 단조). 리셋 뒤 옛 요청 재생 금지(코덱스 리뷰 P2-2).
	_wobble_obstacle_id = ""
	_splash_serial = 0
	_hide_fx_host()


# layout: game_offset / render_scale / view_size (드로어의 node_fx_layout).
# ball_context: 실제 공이 소비한 완성 렌더 컨텍스트(alpha 0 으로 숨기기 전 사본).
func sync(
	canvas: CanvasItem,
	dwell: Object,
	layout: Dictionary,
	ball_context: Dictionary,
	ball_renderer: Object,
	draw_pos: Vector2,
	obstacle_centers: Dictionary,
	now_msec: int = Time.get_ticks_msec(),
	paddle_hits: Object = null
) -> Dictionary:
	var snapshot: Dictionary = dwell.get_visual_snapshot() if dwell != null and dwell.has_method("get_visual_snapshot") else {}
	var active := bool(snapshot.get("active", false))
	if active:
		var serial := int(snapshot.get("serial", 0))
		if serial != _seen_serial:
			_seen_serial = serial
	elif _has_pending_paddle_wobble(paddle_hits):
		# 활주 접촉(B5): 공 방출 뒤울림과 같은 연출을 2배 깊이 × 튕김 배율로 시작한다. 큰 구슬이 아니면(중심 표에 없음) 무시.
		var wobble: Dictionary = paddle_hits.paddle_wobble
		_paddle_wobble_serial = int(wobble.get("serial", _paddle_wobble_serial))
		var target_id := str(wobble.get("obstacle_id", ""))
		if obstacle_centers.has(target_id):
			_wobble_obstacle_id = target_id
			_wobble_normal = Vector2(float(int(wobble.get("bounce_dir", 1))), 0.0)
			_wobble_center_field = _as_vector2(obstacle_centers.get(target_id, _wobble_center_field), _wobble_center_field)
			_wobble_radius_field = float(ORB_RADIUS_FIELD)
			_wobble_max_depth = maxf(1.0, Dwell.MAX_DEPTH_PX * PADDLE_DASH_SQUASH_RATIO * float(wobble.get("bounce_scale", 1.0)))
			_wobble_started_msec = now_msec
			_splash_serial = _wobble_serial * 1000 + _paddle_wobble_serial
			_request_liquid_slosh(canvas)
	elif dwell != null and dwell.has_method("consume_release") and bool(dwell.consume_release(_wobble_serial)):
		# 방출 프레임: 뒤울림·스플래시·출렁임을 한 번 시작한다. 정체는 dwell 이 남긴
		# 방출 기록에서 읽는다(dwell 중 드로우가 한 번도 없었어도 맞는 구슬을 울린다).
		var release: Dictionary = dwell.get_last_release() if dwell.has_method("get_last_release") else {}
		_wobble_serial = int(release.get("serial", _seen_serial))
		_seen_serial = _wobble_serial
		_wobble_obstacle_id = str(release.get("obstacle_id", _wobble_obstacle_id))
		_wobble_normal = _as_vector2(release.get("normal", _wobble_normal), _wobble_normal)
		_wobble_center_field = _resolve_center(release, obstacle_centers, _wobble_obstacle_id, _wobble_center_field)
		_wobble_radius_field = _resolve_radius(release)
		_wobble_max_depth = maxf(1.0, float(release.get("max_depth_px", Dwell.MAX_DEPTH_PX)))
		_wobble_started_msec = now_msec
		_splash_serial = _wobble_serial
		_request_liquid_slosh(canvas)
	var wobbling := is_wobbling(now_msec)
	if not active and not wobbling:
		_hide_fx_host()
		return {}
	var host := _get_or_create_fx_host(canvas)
	if host == null or not host.has_method("sync_state"):
		return {}
	var obstacle_id: String = str(snapshot.get("obstacle_id", _wobble_obstacle_id)) if active else _wobble_obstacle_id
	var normal: Vector2 = _as_vector2(snapshot.get("normal", _wobble_normal), _wobble_normal) if active else _wobble_normal
	if active:
		_wobble_obstacle_id = obstacle_id
		_wobble_normal = normal
		_wobble_center_field = _resolve_center(snapshot, obstacle_centers, obstacle_id, _wobble_center_field)
		_wobble_radius_field = _resolve_radius(snapshot)
		_wobble_max_depth = maxf(1.0, float(snapshot.get("max_depth_px", Dwell.MAX_DEPTH_PX)))
	var center_field: Vector2 = _wobble_center_field
	var radius_field: float = _wobble_radius_field
	var max_depth: float = _wobble_max_depth
	var depth_field := 0.0
	var ripple_amp := 0.0
	var ripple_phase := 0.0
	var strength := 1.0
	if active:
		depth_field = float(snapshot.get("depth_px", 0.0))
	else:
		var age_sec := float(now_msec - _wobble_started_msec) / 1000.0
		var decay := exp(-age_sec * WOBBLE_DECAY)
		# 방출 직후 바깥으로 부풀었다(음수 깊이) 잦아드는 감쇠 진동.
		depth_field = -max_depth * WOBBLE_AMPLITUDE_RATIO * decay * cos(age_sec * WOBBLE_FREQ_HZ * TAU * 0.5)
		ripple_amp = RIPPLE_AMP_FIELD * decay * (max_depth / Dwell.MAX_DEPTH_PX)
		ripple_phase = age_sec * RIPPLE_SPEED
		strength = clampf(1.0 - age_sec / WOBBLE_DURATION_SEC, 0.0, 1.0)
	var ball_copy := {}
	if active and not ball_context.is_empty() and ball_renderer != null:
		var copy_context: Dictionary = ball_context.duplicate()
		copy_context["ball_render_alpha"] = 1.0
		copy_context["node_fx_layout"] = {}
		copy_context["ball_contact_deformation_override"] = build_ball_squash(normal, float(snapshot.get("depth_ratio", 0.0)))
		# 사본은 공 몸체·상태 오버레이만: HUD 구슬 위에 바닥 그림자를 찍지 않고, 궤적
		# 렌더러(자기 이력 보유)를 같은 프레임에 두 번 먹이지 않는다.
		copy_context["ball_ground_shadow_enabled"] = false
		copy_context["smasher_overdrive_fx"] = {}
		copy_context["smasher_wheel_rebound_fx"] = {}
		ball_copy = {
			"active": true,
			"draw_pos": draw_pos,
			"ball_context": copy_context,
			"ball_renderer": ball_renderer,
		}
	var state := {
		"active": true,
		"view_size": _as_vector2(layout.get("view_size", Vector2.ZERO), Vector2.ZERO),
		"game_offset": _as_vector2(layout.get("game_offset", Vector2.ZERO), Vector2.ZERO),
		"render_scale": maxf(0.01, float(layout.get("render_scale", 1.0))),
		"orb_center_field": center_field,
		"orb_radius_field": radius_field,
		"obstacle_id": obstacle_id,
		"normal": normal,
		"depth_field": depth_field,
		"max_depth_field": max_depth,
		"splash_scale": clampf(radius_field / float(ORB_RADIUS_FIELD), 0.45, 1.0),
		"ripple_amp_field": ripple_amp,
		"ripple_phase": ripple_phase,
		"strength": strength,
		"ball_copy": ball_copy,
		"splash_serial": _splash_serial if wobbling else 0,
		"elapsed_sec": float(now_msec) / 1000.0,
	}
	host.sync_state(state, true)
	return state


# 공 사본의 법선 방향 납작함: 눌림 깊이 비율에 비례해 최대 34% 압축, 체적 근사 보존.
# ball_contact_deformation_state.get_snapshot() 와 같은 키 집합.
static func build_ball_squash(normal: Vector2, depth_ratio: float) -> Dictionary:
	var ratio := clampf(depth_ratio, 0.0, 1.0)
	var axis_scale := clampf(1.0 - BALL_SQUASH_MAX * ratio, 0.66, 1.0)
	return {
		"active": true,
		"axis": normal.normalized() if normal.length_squared() > 0.0001 else Vector2.UP,
		"axis_scale": axis_scale,
		"perpendicular_scale": 1.0 / sqrt(axis_scale),
		"strength": ratio,
		"elapsed_msec": 0.0,
		"phase": "bumper_dwell",
	}


static func build_obstacle_centers(width: float, height: float, character_type: String) -> Dictionary:
	var anchors: Dictionary = HudLayout.get_field_anchors(width, height, character_type)
	if anchors.is_empty():
		return {}
	return {
		"player_gauge": anchors.get("gauge_center", Vector2.ZERO),
		"player_dash": anchors.get("player_dash_center", Vector2.ZERO),
		"boss_orb": anchors.get("boss_orb_center", Vector2.ZERO),
	}


func get_fx_host() -> Node:
	return _fx_host if _is_valid_fx_host() else null


# 구슬 중심/반경: dwell 스냅샷(충돌기가 넘긴 장애물 기하)이 우선, 없으면 공용 앵커 표.
static func _resolve_center(record: Dictionary, obstacle_centers: Dictionary, obstacle_id: String, fallback: Vector2) -> Vector2:
	var recorded: Vector2 = _as_vector2(record.get("obstacle_center", Vector2.INF), Vector2.INF)
	if recorded != Vector2.INF:
		return recorded
	return _as_vector2(obstacle_centers.get(obstacle_id, fallback), fallback)


static func _resolve_radius(record: Dictionary) -> float:
	var recorded := float(record.get("obstacle_radius", 0.0))
	return recorded if recorded > 0.5 else float(ORB_RADIUS_FIELD)


func _request_liquid_slosh(canvas: CanvasItem) -> void:
	var slot_key: String = str(LIQUID_SLOT_BY_OBSTACLE.get(_wobble_obstacle_id, ""))
	if slot_key.is_empty() or canvas == null:
		return
	var liquid: Node = canvas.get_node_or_null(LIQUID_HOST_NAME)
	if liquid != null and liquid.has_method("request_slosh"):
		liquid.request_slosh(slot_key)


func _is_valid_fx_host() -> bool:
	return _fx_host != null and is_instance_valid(_fx_host) and not _fx_host.is_queued_for_deletion()


func _get_or_create_fx_host(canvas: CanvasItem) -> Node:
	if _is_valid_fx_host():
		return _fx_host
	_fx_host = null
	_fx_host_add_pending = false
	if not (canvas is Node):
		return null
	var parent := canvas as Node
	var existing: Node = BattleFxRegistry.find_host(parent, FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		return _fx_host
	_fx_host = HudOrbDentFxHost.new()
	_fx_host.name = FX_HOST_NAME
	_fx_host.visible = false
	if not _fx_host_add_pending:
		_fx_host_add_pending = true
		_fx_host.attach_to_canvas(parent, true)
	return _fx_host


func _get_or_create_fx_host_for_prewarm(parent: Node) -> Node:
	if _is_valid_fx_host():
		return _fx_host
	_fx_host = null
	_fx_host_add_pending = false
	var existing: Node = BattleFxRegistry.find_host(parent, FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		return _fx_host
	_fx_host = HudOrbDentFxHost.new()
	_fx_host.name = FX_HOST_NAME
	_fx_host.visible = false
	_fx_host.attach_to_canvas(parent, false)
	return _fx_host


func _hide_fx_host() -> void:
	if _is_valid_fx_host() and _fx_host.has_method("set_active"):
		_fx_host.set_active(false)


static func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
