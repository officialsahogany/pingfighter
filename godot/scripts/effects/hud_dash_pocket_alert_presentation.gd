extends RefCounted

# 활주구슬 주머니 경고 연출 소유자 (Claude 절차 FX 레인, 2026-09-27).
# 사용자 제안(2026-09-27): "공이 가끔 플레이어활주구슬 우측내부로 공이들어갈때 ... 우측에 경고 메세지를 보여주고
# 우측 활주구슬에 활주를 하라고 표시하는 경고".
#
# 공이 플레이어 활주구슬(player_dash)과 오른쪽 벽 사이 주머니(36px 틈, 패들 로프가 못 닿는 자리)에 들어가 떨어지는
# 중이면 오른쪽에 경고 문구를 띄우고 활주구슬에 "활주" 신호를 켠다. 플레이어가 활주로 구슬을 치면 활주 반동 발사
# (hud_bumper_dwell_state.consume_paddle_dash_recoil, 사용자 결정 2026-09-22)가 공을 위로 튀겨 내고, 경고는 구슬이
# 한 번 환하게 피었다 사라지며 끝난다.
#
# 판정(표시≠물리): 물리 공 위치·속도·소유 플래그와 물리가 이미 만든 HUD 장애물 목록을 읽는다.
#   - 주머니 = HudBumperDwellState.is_in_orb_wall_pocket(물리와 같은 식)이고 공이 아직 전장 바닥선 위.
#   - 자유 공은 떨어지거나 수평일 때만 갇힘(vel.y >= RISING_VEL_Y). 위로 솟는 공(스스로 빠져나가는 공, 반동 발사된
#     공)은 경고하지 않는다.
#   - 이 구슬 눌림(dwell) 중인 공은 보관된 방출 속도로 본다. 반동 테두리 굴림 중이면 구출 중이라 아니다.
#   - 다른 소유자(skip) 중인 공, 전투 국면이 아닐 때, 760 레거시(장애물 없음)는 아니다.
# 실측(2026-09-27 스크래치 프로브, 실 ball_update_controller 경로): 실점하는 공의 주머니 체류 9~44프레임(대개
# 19~44). 그래서 무장 지연은 ARM_MSEC 로 짧게 두고, 조건이 풀리면 FADE_OUT_MSEC 에 사라진다.
#
# 연출 시계는 여기 자체 ms 시계다. 게임플레이 상태·RNG·오디오를 쓰지 않는다. 드로어
# (battle_playfield_ball_drawer.draw_ball)가 매 드로우 프레임 sync() 를 부르고(peek 전용), 쉬는 프레임은 스칼라
# 판정만 하고 돌아간다. 호스트·텍스처·글리프는 부트 7단계 프리웜이 만든다(GRT-003/063). 정리: ball_round_cleanup
# (득점·서브·라운드 재시작)이 reset(), 레지스트리 전투 경계가 호스트 tear_down.

const HudDashPocketAlertFxHost := preload("res://scripts/effects/hud_dash_pocket_alert_fx_host.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const BallUpdateContext := preload("res://scripts/ball/ball_update_context.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const BattleUiLocalization := preload("res://scripts/core/battle_ui_localization.gd")

const FX_HOST_NAME := HudDashPocketAlertFxHost.HOST_NAME
const ORB_ID := "player_dash"
const ARM_MSEC := 30
const FADE_IN_MSEC := 110.0
const FADE_OUT_MSEC := 170.0
# 활주 반동으로 구출된 순간의 피어남(구슬 후광이 커졌다 잦아듦). 그동안 문구는 더 빨리 사라진다.
const CLEAR_FLARE_MSEC := 420
const CLEAR_FADE_OUT_MSEC := 110.0
# 위로 솟는 판정 문턱(px/frame). 수평에 가까운 공은 갇힌 것으로 본다.
const RISING_VEL_Y := -0.25
# 드로우가 한동안 끊겼다 돌아와도(공 숨김 등) 페이드가 한 프레임에 건너뛰지 않게 한 걸음을 자른다.
const MAX_FRAME_STEP_MSEC := 50
# 문구(한국어 원문 = battle_ui_localization 키). 키캡 토큰(→ ↓)은 공백으로 떨어져 있어야 키캡으로 그려진다.
const HEADLINE_TEXT := "공이 갇혔습니다!"
const CALL_TEXT := "→ + ↓ 활주구슬에 활주하세요"
const ORB_TEXT := "활주!"
const LOCALES: Array[String] = ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]

var _fx_host: Node = null
var _level := 0.0
var _last_msec := -1
var _trapped := false
var _trapped_since_msec := -1
var _shown_since_msec := -1
var _clear_started_msec := -1
var _recoil_launch_seen := -1
var _orb_center := Vector2.INF
var _orb_radius := 0.0
var _ball_pos := Vector2.ZERO
var _text_locale := ""
var _headline := ""
var _call := ""
var _orb_label := ""
var _state: Dictionary = {}


func prewarm_assets_step() -> bool:
	HudDashPocketAlertFxHost.prewarm_assets()
	# 글리프 캐시: 7개 언어 문구를 호스트가 그릴 크기로 미리 모양 잡아 둔다(첫 경고 프레임 래스터 스톨 방지).
	for locale in LOCALES:
		HudDashPocketAlertFxHost.prewarm_text(_translate_for(HEADLINE_TEXT, locale), _translate_for(CALL_TEXT, locale), _translate_for(ORB_TEXT, locale))
	return true


func prewarm_runtime_nodes(owner: Object) -> void:
	HudDashPocketAlertFxHost.prewarm_assets()
	if not (owner is Node):
		return
	var host := _get_or_create_fx_host(owner as Node, false)
	if host != null and host.has_method("prewarm_runtime_nodes"):
		host.prewarm_runtime_nodes()


# 공이 주머니에 갇혀 떨어지는 중인가. 순수 판정(할당 없음) — dwell 이 활성일 때만 그 스냅샷을 읽는다.
static func is_ball_trapped(
	ball_pos: Vector2,
	ball_vel: Vector2,
	ball_radius: float,
	orb_center: Vector2,
	orb_radius: float,
	field_width: float,
	field_height: float,
	ball_owned: bool,
	dwell: Object
) -> bool:
	if orb_center == Vector2.INF or orb_radius <= 0.0 or ball_radius <= 0.0:
		return false
	if ball_pos.y - ball_radius > field_height:
		return false
	if not Dwell.is_in_orb_wall_pocket(ball_pos, orb_center, orb_radius, ball_radius, field_width):
		return false
	if dwell != null and dwell.has_method("is_active") and bool(dwell.is_active()):
		if dwell.has_method("is_pocket_roll") and bool(dwell.is_pocket_roll()):
			return false
		var snapshot: Dictionary = dwell.get_visual_snapshot() if dwell.has_method("get_visual_snapshot") else {}
		if str(snapshot.get("obstacle_id", "")) != ORB_ID:
			return false
		var exit_velocity: Vector2 = dwell.get_exit_velocity() if dwell.has_method("get_exit_velocity") else Vector2.ZERO
		return exit_velocity.y >= RISING_VEL_Y
	if ball_owned:
		return false
	return ball_vel.y >= RISING_VEL_Y


# 드로어 진입점. 매 드로우 프레임 부른다. 반환 = 호스트에 실은 상태(쉬면 빈 Dictionary).
#   registry     : 전투 국면(BallUpdateContext.is_combat_phase_active)과 물리가 이미 만든 HUD 장애물 목록
#                  (ball_update_context.hud_obstacle_layout.get_cached_obstacles())을 peek 한다 — 공이 오른쪽
#                  아래 사분면에 있을 때만.
#   draw_context : 드로어의 플레이필드 컨텍스트. ball_pos(물리 위치, 보간 아님)·ball_vel·ball_size 를 읽는다.
#                  공 소유(skip_ball_motion_step)는 컨텍스트에 있으면 그것, 없으면 캔버스(배틀 씬 오너) 필드.
#   layout       : 드로어의 node_fx_layout(game_offset / render_scale). view_size 는 캔버스에서 읽는다.
func sync(
	canvas: CanvasItem,
	registry: Object,
	dwell: Object,
	draw_context: Dictionary,
	field_width: float,
	field_height: float,
	layout: Dictionary,
	now_msec: int = Time.get_ticks_msec()
) -> Dictionary:
	var step_msec := 0 if _last_msec < 0 else clampi(now_msec - _last_msec, 0, MAX_FRAME_STEP_MSEC)
	_last_msec = now_msec
	var trapped := false
	var ball_pos: Vector2 = _as_vector2(draw_context.get("ball_pos", Vector2.ZERO), Vector2.ZERO)
	if _is_near_right_floor(ball_pos, field_width, field_height) and BallUpdateContext.is_combat_phase_active(registry):
		var orb: Dictionary = Dwell.find_circle_obstacle(peek_hud_obstacles(registry), ORB_ID)
		if not orb.is_empty():
			var center: Vector2 = orb.get("center", Vector2.INF)
			var radius := float(orb.get("radius", 0.0))
			var ball_vel: Vector2 = _as_vector2(draw_context.get("ball_vel", Vector2.ZERO), Vector2.ZERO)
			var ball_radius := float(draw_context.get("ball_size", 28.6)) * 0.5
			var owned_value: Variant = draw_context.get("skip_ball_motion_step", null)
			if owned_value == null and canvas != null:
				owned_value = canvas.get("skip_ball_motion_step")
			var ball_owned: bool = owned_value == true
			trapped = is_ball_trapped(ball_pos, ball_vel, ball_radius, center, radius, field_width, field_height, ball_owned, dwell)
			if trapped:
				_orb_center = center
				_orb_radius = radius
				_ball_pos = ball_pos
	_observe_recoil(dwell, trapped, now_msec)
	_advance(trapped, step_msec, now_msec)
	if not is_visible_at(now_msec):
		_hide_fx_host()
		_state = {}
		return {}
	var host := _get_or_create_fx_host(canvas as Node, true) if canvas is Node else null
	if host == null or not host.has_method("sync_state"):
		return {}
	_refresh_text()
	var render_scale := maxf(0.01, float(layout.get("render_scale", 1.0)))
	var game_offset: Vector2 = _as_vector2(layout.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var flare := get_clear_flare_progress(now_msec)
	# GRT-044: 트리 안이면 실제 뷰포트 크기, 트리 밖(스모크 캔버스)이면 layout 의 view_size.
	var view_size: Vector2 = canvas.get_viewport_rect().size if canvas.is_inside_tree() else _as_vector2(layout.get("view_size", Vector2.ZERO), Vector2.ZERO)
	_state = {
		"active": true,
		"view_size": view_size,
		"game_offset": game_offset,
		"render_scale": render_scale,
		"field_size": Vector2(field_width, field_height),
		"orb_center_field": _orb_center,
		"orb_radius_field": _orb_radius,
		"ball_pos_field": _ball_pos,
		"level": _level,
		"shown_sec": float(now_msec - _shown_since_msec) / 1000.0 if _shown_since_msec >= 0 else 0.0,
		"flare": flare,
		"time_sec": float(now_msec) / 1000.0,
		"static_lod": is_static_lod(draw_context),
		"headline": _headline,
		"call": _call,
		"orb_label": _orb_label,
	}
	host.sync_state(_state, true)
	return _state


func is_visible_at(now_msec: int) -> bool:
	return _level > 0.0 or get_clear_flare_progress(now_msec) >= 0.0


func is_trapped() -> bool:
	return _trapped


func get_level() -> float:
	return _level


# 구출 피어남 진행도(0..1). 없으면 -1.
func get_clear_flare_progress(now_msec: int) -> float:
	if _clear_started_msec < 0:
		return -1.0
	var elapsed := now_msec - _clear_started_msec
	if elapsed < 0 or elapsed >= CLEAR_FLARE_MSEC:
		return -1.0
	return float(elapsed) / float(CLEAR_FLARE_MSEC)


func get_fx_host() -> Node:
	return _fx_host if _is_valid_fx_host() else null


func get_debug_status() -> Dictionary:
	return {
		"level": _level,
		"trapped": _trapped,
		"trapped_since_msec": _trapped_since_msec,
		"shown_since_msec": _shown_since_msec,
		"clear_started_msec": _clear_started_msec,
		"recoil_launch_seen": _recoil_launch_seen,
		"orb_center": _orb_center,
		"headline": _headline,
		"call": _call,
		"orb_label": _orb_label,
	}


# 득점·서브·라운드 재시작·취소 경계: 즉시 내린다. 반동 serial 은 되감지 않고 "아직 못 봄"으로 돌린다
# (dwell 의 serial 은 단조라 다음 sync 가 현재 값을 기준으로 다시 잡는다).
func reset() -> void:
	_level = 0.0
	_last_msec = -1
	_trapped = false
	_trapped_since_msec = -1
	_shown_since_msec = -1
	_clear_started_msec = -1
	_recoil_launch_seen = -1
	_state = {}
	_hide_fx_host()


static func translate_for_locale(source: String, locale: String) -> String:
	return _translate_for(source, locale)


# UI-004 축소판 판정. 경고가 보일 때만 부른다. 명시적 정적 HUD 플래그나 고주사율 LOD(120fps 이상, 프레임 예산이 가장
# 빠듯한 경우)면 맥동·진행파·미끄럼 없이 그린다. FPS 상한 LOD(72fps 이하 = 출시 기본 "안정" 72·60Hz 60)에서는 기둥 HUD 가
# 정적이지만 이 경고는 드물고 1초 안쪽인 긴급 신호라(드로우 명령 약 20개) 움직임을 유지한다 — 멈춘 경고는 눈에 덜 띈다.
static func is_static_lod(draw_context: Dictionary) -> bool:
	return bool(draw_context.get("pillar_hud_static_lod", false)) or BattleRenderQuality.is_high_refresh_lod_active()


# 물리가 이번 틱에 만든 HUD 장애물 목록(재구성 없음, stage1_pillar_hud_scene_drawer 의 HUD 피드백과 같은 읽기).
static func peek_hud_obstacles(registry: Object) -> Array:
	var context: Object = registry.get_cached_instance("ball_update_context") if registry != null and registry.has_method("get_cached_instance") else null
	if context == null or not ("hud_obstacle_layout" in context):
		return []
	var layout: Object = context.get("hud_obstacle_layout")
	if layout == null or not layout.has_method("get_cached_obstacles"):
		return []
	return layout.get_cached_obstacles()


# 주머니 근처(전장 오른쪽 아래 사분면)가 아니면 장애물 목록도 보지 않는다(쉬는 프레임 비용 = 비교 두 번).
static func _is_near_right_floor(ball_pos: Vector2, field_width: float, field_height: float) -> bool:
	return ball_pos.x > field_width * 0.5 and ball_pos.y > field_height * 0.5


# 구출 = 경고가 보이던 중 활주 반동이 **실제로 성공**했고(get_recoil_launch_serial 증가: 방출 속도 교체·즉시 발사·테두리
# 굴림) 공이 더는 갇혀 있지 않은 것. 요청 소비 번호(get_recoil_serial_seen)는 실패한 요청(기력구슬 활주·주머니 밖 공·다른
# 소유자)에도 올라, 공이 스스로 빠져나가는 중에 다른 구슬을 치면 구출로 오판했다(b80aca359 리뷰 P2, 2026-09-28).
func _observe_recoil(dwell: Object, trapped: bool, now_msec: int) -> void:
	var serial := int(dwell.get_recoil_launch_serial()) if dwell != null and dwell.has_method("get_recoil_launch_serial") else -1
	if serial < 0:
		return
	var fresh := _recoil_launch_seen >= 0 and serial != _recoil_launch_seen
	_recoil_launch_seen = serial
	if fresh and not trapped and _level > 0.0:
		_clear_started_msec = now_msec


func _advance(trapped: bool, step_msec: int, now_msec: int) -> void:
	_trapped = trapped
	var armed := false
	if trapped:
		if _trapped_since_msec < 0:
			_trapped_since_msec = now_msec
		armed = _level > 0.0 or now_msec - _trapped_since_msec >= ARM_MSEC
		# 다시 갇히면 구출 피어남은 끝낸다(경고가 다시 선다).
		if armed:
			_clear_started_msec = -1
	else:
		_trapped_since_msec = -1
	if armed:
		_level = minf(1.0, _level + float(step_msec) / FADE_IN_MSEC)
	else:
		var fade := CLEAR_FADE_OUT_MSEC if _clear_started_msec >= 0 else FADE_OUT_MSEC
		_level = maxf(0.0, _level - float(step_msec) / fade)
	if _level > 0.0:
		if _shown_since_msec < 0:
			_shown_since_msec = now_msec
	elif get_clear_flare_progress(now_msec) < 0.0:
		_shown_since_msec = -1


func _refresh_text() -> void:
	var locale := LanguageSettings.get_language()
	if locale == _text_locale and not _headline.is_empty():
		return
	_text_locale = locale
	_headline = LanguageSettings.translate_text(HEADLINE_TEXT)
	_call = LanguageSettings.translate_text(CALL_TEXT)
	_orb_label = LanguageSettings.translate_text(ORB_TEXT)


static func _translate_for(source: String, locale: String) -> String:
	if locale == "ko":
		return source
	var translated := str(BattleUiLocalization.translate_text(source, locale))
	return translated if not translated.is_empty() else source


func _is_valid_fx_host() -> bool:
	return _fx_host != null and is_instance_valid(_fx_host) and not _fx_host.is_queued_for_deletion()


func _get_or_create_fx_host(parent: Node, deferred: bool) -> Node:
	if _is_valid_fx_host():
		return _fx_host
	_fx_host = null
	if parent == null:
		return null
	var existing: Node = BattleFxRegistry.find_host(parent, FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_fx_host = existing
		return _fx_host
	_fx_host = HudDashPocketAlertFxHost.new()
	_fx_host.name = FX_HOST_NAME
	_fx_host.visible = false
	_fx_host.attach_to_canvas(parent, deferred)
	return _fx_host


func _hide_fx_host() -> void:
	if _is_valid_fx_host() and _fx_host.visible and _fx_host.has_method("set_active"):
		_fx_host.set_active(false)


static func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
