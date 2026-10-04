extends RefCounted

# 불씨(ember) 전투 표현 — 전투 시작 표시 / 라운드 차감 연출 / 마지막 불씨 배너.
#
# 표시 전용이다. 판정·차감·회복은 전부 배치 1(Codex) 소유이고 여기서는 배치 1 이
# 게시하는 표시용 상태 `ember_run_life_state` 를 get() 으로 읽기만 한다. 필드가 아직
# 없는 트리에서는 아무것도 그리지 않는다(조용한 no-op 이 아니라 명시적 0 — 씰이
# draw 0 을 단언한다).
#
# 읽는 상태(레지스트리 키 `ember_run_life_state`, 드로우 deps 로 전달)
#   rules_active        bool        불씨 규칙이 이 전투에 걸려 있는가
#   player_current/max  int         왼쪽 줄
#   boss_current/max    int         오른쪽 줄
#   last_event          Dictionary  {side, from, to, msec, kind}
#   last_ember_both     bool        양쪽 다 1 = 마지막 불씨
#   battle_started_msec int         전투 시작 표시 트리거
#
# 상태 수집(_ingest_*)은 서브 대기 게이트 **앞** 에서 돈다. 마지막 실점은 서브 대기
# 창으로 들어가지 않고 바로 패배 흐름으로 가기 때문에, 게이트 뒤에서 수집하면
# 0 도달 연출이 영영 시작되지 않는다(반쪽 랜딩, GRT-031).
#
# 예산(GRT-043): 배너 draw ≤ 30. 상시 줄은 top-mini 호스트가 정지 픽셀을 리테인.
# ember_top_mini_row_smoke가 정지 redraw 불변 및 연출 창 draw ≤ 30을 봉인한다.
# GRT-066: 새 조각은 전부 4점 텍스처 쿼드(draw_primitive)로 낸다.
# GRT-063: 베이크 소유자는 battle_boot_resource_prewarm_controller 와
#          tower_ascent_flow_renderer._init() 두 곳이다.
# GRT-062: 득점·서브 대기·라운드 재시작·리셋·취소·전투 종료에서 clear() 로 즉시 0.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
# 마지막 불씨 배너는 새 자산 없이 연장전 배너 크롬(프레임 텍스처·붓글씨 폰트)과
# 미니 듀스 불꽃 렌더러를 그대로 재사용한다.
const ServeWaitIndicatorRenderer := preload(
	"res://scripts/hud/serve_wait_indicator_renderer.gd"
)
const ScoreboardTopMiniDeuceEmberRenderer := preload(
	"res://scripts/hud/scoreboard_top_mini_deuce_ember_renderer.gd"
)

const SIDE_PLAYER := "player"
const SIDE_BOSS := "boss"
const KIND_ROUND := "round"

const INTRO_SCALE_IN_MSEC := 150.0
const INTRO_HOLD_MSEC := 1200.0
const INTRO_FADE_MSEC := 300.0

const ROUND_SHAKE_MSEC := 250.0
const ROUND_EXTINGUISH_MSEC := 300.0
const ROUND_SMOKE_MSEC := 500.0
const ROUND_SPARK_MSEC := 600.0
const ROUND_ROLLDOWN_MSEC := 350.0
const ROUND_WINNER_FLASH_MSEC := 200.0
const ROUND_TOTAL_MSEC := 1200.0
const ROUND_FADE_MSEC := 200.0

# 0 도달 홀드. 배치 1 이 `is_final_extinguish_active()` 를 최대 900ms 만 기다리므로
# 마지막 불씨의 꺼짐은 그 안에 완주해야 한다(220 + 300 + 360 = 880ms).
# 기획서 문구의 "0.8초 정지" 를 문자 그대로 두려면 배치 1 상한을 ~1400ms 로 올려야 한다.
const FINAL_SHAKE_MSEC := 220.0
const FINAL_EXTINGUISH_MSEC := 300.0
const FINAL_HOLD_MSEC := 360.0
const FINAL_TOTAL_MSEC := FINAL_SHAKE_MSEC + FINAL_EXTINGUISH_MSEC + FINAL_HOLD_MSEC

# 연장전 배너 크롬 상수 이름(있으면 그대로 재사용, 없으면 절차 명판).
const DEUCE_FRAME_CONST := "DEUCE_ENTRY_FRAME_TEXTURE"
const DEUCE_TITLE_FONT_CONST := "DEUCE_ENTRY_TITLE_FONT"
const DEUCE_TITLE_SIZE_CONST := "DEUCE_ENTRY_TITLE_FONT_SIZE"
const DEUCE_SUBTITLE_SIZE_CONST := "DEUCE_ENTRY_SUBTITLE_FONT_SIZE"
const FALLBACK_TITLE_FONT_SIZE := 94
const FALLBACK_SUBTITLE_FONT_SIZE := 20

const LAST_EMBER_BANNER_MSEC := 1550.0
const LAST_EMBER_BANNER_FADE_MSEC := 200.0
const LAST_EMBER_TITLE_TEXT := "마지막 불씨!"
const LAST_EMBER_SUBTITLE_TEXT := "한 번만 더 놓치면 꺼집니다"

# GRT-043 예산 씰이 읽는 상한. 연출 창 안에서 이 값을 넘으면 씰이 RED 다.
const DRAW_BUDGET := 30

static var _mini_deuce_embers := ScoreboardTopMiniDeuceEmberRenderer.new()

static var _banner_chrome_resolved := false
static var _banner_frame_texture: Texture2D = null
static var _banner_title_font: Font = null
static var _banner_title_font_size := FALLBACK_TITLE_FONT_SIZE
static var _banner_subtitle_font_size := FALLBACK_SUBTITLE_FONT_SIZE

static var _intro_started_msec := -1
static var _intro_seen_start_msec := -1
static var _round_started_msec := -1
static var _round_seen_event_msec := -1
static var _round_event: Dictionary = {}
static var _banner_started_msec := -1
static var _banner_seen_both := false
static var _final_extinguish := false
static var _last_draw_count := 0
static var _row_envelope: Dictionary = {}
static var _last_display_player := -1
static var _last_display_boss := -1
static var _pickup_started_msec := -1
static var _pickup_seen_event: Dictionary = {}
static var _pickup_from := 0
static var _pickup_to := 0
# One retained side envelope; sampling only updates scalar fields.
static var _floor_glow := {"kind": "floor_glow", "side": SIDE_PLAYER,
	"active": false, "elapsed_sec": 0.0, "brightness": 1.0, "alpha": 1.0}
# 정리 시각 유예. 득점 경계에서는 clear() 와 배치 1 의 새 이벤트 게시가 같은 물리
# 틱 안에서 순서가 갈릴 수 있다(이벤트 msec 이 clear 보다 몇 ms 이를 수 있다).
# 유예보다 오래된 이벤트만 "이전 전투의 잔재"로 보고 버린다.
const CLEAR_GRACE_MSEC := 250

# 마지막 정리 시각. 리셋·취소·전투 종료 뒤 상태에 남아 있는 오래된 last_event 가
# 다시 수집돼 연출이 되살아나는 것을 막는다(같은 밀리초 이벤트는 통과시킨다 —
# 득점 경계에서 clear() 와 새 이벤트 게시가 같은 틱에 일어난다).
static var _cleared_at_msec := -1


# 연장전 배너 크롬을 부트에서 한 번 해석한다(드로우 경로 조회·할당 0, GRT-003).
# 기준 HEAD 에는 DEUCE_ENTRY_* 가 아직 없다(본 트리 미커밋 WIP). 없으면 절차
# 명판으로 떨어지고, 그 WIP 가 착지하면 자동으로 공용 크롬을 쓴다.
static func prewarm_banner_chrome() -> void:
	if _banner_chrome_resolved:
		return
	_banner_chrome_resolved = true
	# 클래스 참조가 아니라 Script 리소스로 받아야 상수 맵을 읽을 수 있다.
	var serve_wait_script: Script = ServeWaitIndicatorRenderer
	var constants: Dictionary = serve_wait_script.get_script_constant_map()
	var frame_value: Variant = constants.get(DEUCE_FRAME_CONST, null)
	if frame_value is Texture2D:
		_banner_frame_texture = frame_value
	var font_value: Variant = constants.get(DEUCE_TITLE_FONT_CONST, null)
	if font_value is Font:
		_banner_title_font = font_value
	var title_size: Variant = constants.get(DEUCE_TITLE_SIZE_CONST, null)
	if title_size is int or title_size is float:
		_banner_title_font_size = int(title_size)
	var subtitle_size: Variant = constants.get(DEUCE_SUBTITLE_SIZE_CONST, null)
	if subtitle_size is int or subtitle_size is float:
		_banner_subtitle_font_size = int(subtitle_size)


static func is_banner_chrome_shared() -> bool:
	return _banner_frame_texture != null


static func reset_banner_chrome_for_test() -> void:
	_banner_chrome_resolved = false
	_banner_frame_texture = null
	_banner_title_font = null
	_banner_title_font_size = FALLBACK_TITLE_FONT_SIZE
	_banner_subtitle_font_size = FALLBACK_SUBTITLE_FONT_SIZE


# 득점·서브 대기·라운드 재시작·리셋·취소·전투 종료에서 연출 상태를 즉시 0 으로
# 만든다. 남은 포락이 다음 랠리로 새는 것을 막는다(GRT-062).
static func clear(now_msec: int = -1) -> void:
	clear_floor_glow()
	_cleared_at_msec = now_msec if now_msec >= 0 else Time.get_ticks_msec()
	_intro_started_msec = -1
	_intro_seen_start_msec = -1
	_round_started_msec = -1
	_round_seen_event_msec = -1
	_round_event = {}
	_banner_started_msec = -1
	_banner_seen_both = false
	_final_extinguish = false
	_last_draw_count = 0
	_row_envelope = {}
	_last_display_player = -1
	_last_display_boss = -1
	_pickup_started_msec = -1
	_pickup_seen_event = {}
	_pickup_from = 0
	_pickup_to = 0


static func get_last_draw_count() -> int:
	return _last_draw_count


static func clear_floor_relight() -> void:
	if str(_pickup_seen_event.get("kind", "")) == "floor":
		_pickup_started_msec = -1
		_pickup_from = 0
		_pickup_to = 0
		_pickup_seen_event.clear()


static func sample_floor_glow(elapsed: float, lead: float, duration: float) -> void:
	if elapsed + 0.000001 < lead or elapsed >= duration:
		clear_floor_glow()
		return
	_floor_glow.active = true
	_floor_glow.elapsed_sec = maxf(0.0, elapsed - lead)
	_floor_glow.brightness = 1.35
	_floor_glow.alpha = 0.95 + 0.05 * cos(TAU * (elapsed - lead) / 0.60)


static func get_floor_glow() -> Dictionary:
	return _floor_glow


static func clear_floor_glow() -> void:
	_floor_glow.active = false
	_floor_glow.elapsed_sec = 0.0
	_floor_glow.brightness = 1.0
	_floor_glow.alpha = 1.0


# 이 프레임에 확정된 숫자. 서브 입력으로 창이 일찍 닫혀도 논리 값은 이미 `to` 다
# (연출 상태 머신과 논리 값 분리).
static func get_display_counts() -> Dictionary:
	return {"player": _last_display_player, "boss": _last_display_boss}


static func is_final_extinguish_running(now_msec: int = -1) -> bool:
	if not _final_extinguish or _round_started_msec < 0:
		return false
	var now: int = now_msec if now_msec >= 0 else Time.get_ticks_msec()
	return float(now - _round_started_msec) < FINAL_TOTAL_MSEC


# 배치 1 이 `has_method` 게이트로 호출하는 정확한 이름·인자 0 계약(GRT-048).
# 승리/패배 흐름은 이 값이 false 가 될 때까지(최대 900ms) 기다린다.
func is_final_extinguish_active() -> bool:
	return is_final_extinguish_running()


# 서브 대기 인디케이터와 같은 드로우 순서 자리에서 호출된다.
func draw(
	canvas: CanvasItem,
	width: float,
	height: float,
	context: Dictionary,
	deps: Dictionary
) -> void:
	draw_overlay(canvas, width, height, context, deps)


# 배너 draw 영수증. 상시 줄의 영수증은 top-mini renderer가 소유한다.
static func draw_overlay(
	canvas: Object, width: float, height: float, _context: Dictionary,
	deps: Dictionary, now_msec: int = -1
) -> int:
	_last_draw_count = 0
	var now: int = now_msec if now_msec >= 0 else Time.get_ticks_msec()
	update_presentation(deps, now)
	if canvas != null and not _row_envelope.is_empty() and _banner_started_msec >= 0 and _is_waiting_for_serve(deps):
		_last_draw_count = _draw_last_ember_banner(canvas, width, height, now)
	return _last_draw_count


# 미니판과 배너가 어느 순서로 그려져도 같은 상태 머신을 질의한다.
# 이벤트 수집은 서브 대기 게이트 앞에 유지한다(0 도달은 대기 밖에서도 수집).
static func update_presentation(deps: Dictionary, now_msec: int = -1) -> void:
	var state: Object = _get_state(deps)
	_row_envelope = {}
	_last_display_player = -1
	_last_display_boss = -1
	if state == null or not _get_bool(state, &"rules_active", false):
		return
	var now: int = now_msec if now_msec >= 0 else Time.get_ticks_msec()
	_ingest_intro(state)
	_ingest_round(state, now)
	var waiting: bool = _is_waiting_for_serve(deps)
	_ingest_banner(state, now, waiting)
	var strength: float = _resolve_envelope(now)
	var pickup_elapsed: float = float(now - _pickup_started_msec) if _pickup_started_msec >= 0 else -1.0
	if pickup_elapsed >= INTRO_SCALE_IN_MSEC + INTRO_FADE_MSEC:
		_pickup_started_msec = -1
		pickup_elapsed = -1.0
	# 혼란의 틈의 즉시 차감(live)은 서브 대기가 아니어도 그 자리에서 흔들고 끈다.
	var live_round: bool = bool(_round_event.get("live", false))
	var animating: bool = strength > 0.0 and (waiting or live_round or is_final_extinguish_running(now))
	var elapsed: float = float(now - _round_started_msec) if animating and _round_started_msec >= 0 else -1.0
	var intro_elapsed: float = float(now - _intro_started_msec) if animating and _intro_started_msec >= 0 else -1.0
	_last_display_player = _resolve_display_number(state, SIDE_PLAYER, elapsed)
	_last_display_boss = _resolve_display_number(state, SIDE_BOSS, elapsed)
	_row_envelope = {
		"strength": strength if animating else 0.0,
		"elapsed": elapsed, "intro_elapsed": intro_elapsed, "animating": animating or pickup_elapsed >= 0.0 or bool(_floor_glow.active),
		"pickup_elapsed": pickup_elapsed, "pickup_from": _pickup_from, "pickup_to": _pickup_to,
		"player_display": _last_display_player, "boss_display": _last_display_boss,
	}


# 상태는 get()으로만 읽는다. 판정/차감/회복 또는 별도 타이머 소유권 없음.
static func get_row_payload(state: Object) -> Dictionary:
	if state == null or not _get_bool(state, &"rules_active", false):
		return {}
	return {
		"rules_active": true,
		"player_current": _get_int(state, &"player_current", 0),
		"player_max": _get_int(state, &"player_max", 0),
		"boss_current": _get_int(state, &"boss_current", 0),
		"boss_max": _get_int(state, &"boss_max", 0),
		"floor_charge_from": _get_int(state, &"floor_charge_from", -1),
		"floor_charge_to": _get_int(state, &"floor_charge_to", -1),
		"floor_charge_arrived": _get_int(state, &"floor_charge_arrived", 0),
		"max_reveal": _get_dictionary(state, &"max_reveal"),
		"floor_glow": _floor_glow,
		"envelope": _row_envelope, "event": _round_event, "final": _final_extinguish,
	}


static func _resolve_display_number(state: Object, side: String, elapsed: float) -> int:
	var current: int = _get_int(state, StringName(side + "_current"), 0)
	var shake: float = FINAL_SHAKE_MSEC if _final_extinguish else ROUND_SHAKE_MSEC
	if _is_event_side(side) and elapsed >= 0.0 and elapsed < shake + ROUND_ROLLDOWN_MSEC:
		return _roll_number(int(_round_event.get("from", current)),
			int(_round_event.get("to", current)), (elapsed - shake) / ROUND_ROLLDOWN_MSEC)
	return current


static func _get_state(deps: Dictionary) -> Object:
	var value: Variant = deps.get("ember_run_life_state", null)
	return value as Object if value is Object else null


static func _is_waiting_for_serve(deps: Dictionary) -> bool:
	var value: Variant = deps.get("round_state", null)
	if not (value is Object):
		return false
	var round_state: Object = value
	if not round_state.has_method("is_waiting_for_serve"):
		return false
	return bool(round_state.is_waiting_for_serve())


static func _ingest_intro(state: Object) -> void:
	var started: int = _get_int(state, &"battle_started_msec", -1)
	if started <= 0 or started == _intro_seen_start_msec:
		return
	if _cleared_at_msec >= 0 and started < _cleared_at_msec - CLEAR_GRACE_MSEC:
		_intro_seen_start_msec = started
		return
	_intro_seen_start_msec = started
	_intro_started_msec = started


static func _ingest_round(state: Object, now: int) -> void:
	var event_value: Variant = state.get(&"last_event")
	if not (event_value is Dictionary):
		return
	var event: Dictionary = event_value
	# 승리 확정 직후 개선점화도 같은 불씨 점등을 사용한다.
	if str(event.get("kind", "")) in ["pickup", "floor", "card", "triumph_kindle"]:
		var pickup_msec: int = int(event.get("msec", -1))
		if event == _pickup_seen_event or pickup_msec <= 0:
			return
		_pickup_seen_event = event
		if _cleared_at_msec >= 0 and pickup_msec < _cleared_at_msec - CLEAR_GRACE_MSEC:
			return
		var from_value: int = int(event.get("from", 0))
		var to_value: int = int(event.get("to", 0))
		if to_value > from_value:
			var relight_running: bool = (
				_pickup_started_msec >= 0
				and now - _pickup_started_msec < INTRO_SCALE_IN_MSEC + INTRO_FADE_MSEC
			)
			_pickup_from = mini(_pickup_from, from_value) if relight_running and str(event.get("kind", "")) == "pickup" else from_value
			_pickup_to = to_value
			_pickup_started_msec = mini(pickup_msec, now)
		return
	if str(event.get("kind", "")) != KIND_ROUND:
		return
	var event_msec: int = int(event.get("msec", -1))
	if event_msec <= 0 or event_msec == _round_seen_event_msec:
		return
	if _cleared_at_msec >= 0 and event_msec < _cleared_at_msec - CLEAR_GRACE_MSEC:
		# 정리보다 한참 이전에 일어난 이벤트다. 다시 재생하지 않는다(GRT-062).
		_round_seen_event_msec = event_msec
		return
	_round_seen_event_msec = event_msec
	_round_started_msec = event_msec if event_msec <= now else now
	_round_event = event.duplicate()
	# 0 도달이면 승리/패배 흐름이 이 연출을 기다린다.
	_final_extinguish = int(event.get("to", 1)) <= 0
	# 차감 연출이 시작되면 전투 시작 표시는 자리를 내준다.
	_intro_started_msec = -1


static func _ingest_banner(state: Object, now: int, waiting: bool) -> void:
	var both: bool = _get_bool(state, &"last_ember_both", false)
	if both and not _banner_seen_both and waiting:
		_banner_started_msec = now
	elif not both:
		_banner_started_msec = -1
	_banner_seen_both = both
	if _banner_started_msec >= 0 and float(now - _banner_started_msec) >= LAST_EMBER_BANNER_MSEC:
		_banner_started_msec = -1


# 전투 시작 표시와 차감 연출은 같은 배치를 쓰고 포락만 다르다.
static func _resolve_envelope(now: int) -> float:
	if _round_started_msec >= 0:
		var elapsed: float = float(now - _round_started_msec)
		var total: float = FINAL_TOTAL_MSEC if _final_extinguish else ROUND_TOTAL_MSEC
		if elapsed < 0.0:
			return 0.0
		if elapsed >= total:
			_round_started_msec = -1
			_final_extinguish = false
			return 0.0
		if elapsed < INTRO_SCALE_IN_MSEC:
			# 트리거 프레임도 보이게 바닥을 깐다(한 프레임 공백 금지).
			return maxf(0.06, _ease(elapsed / INTRO_SCALE_IN_MSEC))
		var fade: float = FINAL_HOLD_MSEC * 0.5 if _final_extinguish else ROUND_FADE_MSEC
		if elapsed > total - fade:
			return clampf((total - elapsed) / max(1.0, fade), 0.0, 1.0)
		return 1.0
	if _intro_started_msec >= 0:
		var intro_elapsed: float = float(now - _intro_started_msec)
		if intro_elapsed < 0.0:
			return 0.0
		if intro_elapsed >= INTRO_HOLD_MSEC + INTRO_FADE_MSEC:
			_intro_started_msec = -1
			return 0.0
		if intro_elapsed < INTRO_SCALE_IN_MSEC:
			return maxf(0.06, _ease(intro_elapsed / INTRO_SCALE_IN_MSEC))
		if intro_elapsed > INTRO_HOLD_MSEC:
			return clampf(
				(INTRO_HOLD_MSEC + INTRO_FADE_MSEC - intro_elapsed) / INTRO_FADE_MSEC,
				0.0,
				1.0
			)
		return 1.0
	return 0.0


# 마지막 불씨 배너: 새 자산 없이 연장전 배너 크롬과 미니 듀스 불꽃을 재사용한다.
static func _draw_last_ember_banner(
	canvas: Object,
	width: float,
	height: float,
	now: int
) -> int:
	if not canvas.has_method("draw_rect") or not canvas.has_method("draw_texture_rect"):
		return 0
	var elapsed: float = float(now - _banner_started_msec)
	# 트리거 프레임부터 보인다. 알파 0 프레임은 "배너가 안 떴다"로 읽힌다.
	var alpha: float = clampf((elapsed + 16.0) / 136.0, 0.0, 1.0)
	if elapsed > LAST_EMBER_BANNER_MSEC - LAST_EMBER_BANNER_FADE_MSEC:
		alpha = clampf(
			(LAST_EMBER_BANNER_MSEC - elapsed) / LAST_EMBER_BANNER_FADE_MSEC,
			0.0,
			1.0
		)
	if alpha <= 0.0:
		return 0
	var reveal: float = 1.0 - pow(1.0 - clampf(elapsed / 430.0, 0.0, 1.0), 3.0)
	var count := 0
	canvas.draw_rect(
		Rect2(0.0, 0.0, width, height),
		Color(0.012, 0.009, 0.010, 0.88 * alpha),
		true
	)
	count += 1
	var frame_texture: Texture2D = _banner_frame_texture
	var frame_width: float = min(width - 24.0, 720.0) * (0.94 + 0.06 * reveal)
	var frame_height: float = frame_width * 0.46
	if frame_texture != null:
		var source_size: Vector2 = frame_texture.get_size()
		frame_height = frame_width * source_size.y / max(1.0, source_size.x)
	var frame_rect := Rect2(
		Vector2((width - frame_width) * 0.5, (height - frame_height) * 0.5),
		Vector2(frame_width, frame_height)
	)
	if frame_texture != null:
		canvas.draw_texture_rect(frame_texture, frame_rect, false, Color(1.0, 1.0, 1.0, alpha))
		count += 1
	else:
		# 공용 크롬이 아직 없는 트리: 새 자산 없이 절차 명판으로 떨어진다.
		canvas.draw_rect(frame_rect, Color(0.94, 0.90, 0.82, 0.96 * alpha), true)
		canvas.draw_rect(frame_rect, Color(0.62, 0.20, 0.14, 0.90 * alpha), false, 4.0)
		count += 2
	var text_scale: float = max(0.4, frame_rect.size.x / 720.0)
	var center_x: float = frame_rect.get_center().x
	# 제목은 명판 높이에 맞춰 죈다. 공용 크롬(세로로 긴 프레임)과 절차 폴백(납작한
	# 명판)은 비율이 달라서, 스케일만 곱하면 부제와 글자가 겹친다.
	var title_size: int = mini(
		roundi(float(_banner_title_font_size) * text_scale * (0.90 + 0.10 * reveal)),
		roundi(frame_rect.size.y * 0.30)
	)
	count += _draw_banner_text(
		canvas,
		Vector2(center_x, frame_rect.position.y + frame_rect.size.y * 0.40),
		LAST_EMBER_TITLE_TEXT,
		title_size,
		Color(0.08, 0.055, 0.045, alpha),
		_banner_title_font
	)
	count += _draw_banner_text(
		canvas,
		Vector2(center_x, frame_rect.position.y + frame_rect.size.y * 0.72),
		LAST_EMBER_SUBTITLE_TEXT,
		roundi(float(_banner_subtitle_font_size) * text_scale),
		Color(0.20, 0.14, 0.11, 0.94 * alpha),
		null
	)
	# 듀스 배너와 같은 불티(기존 렌더러 재사용). CanvasItem 이 아닌 기록용 캔버스에서는
	# 건너뛰고 실제로 낸 수만 센다.
	if canvas is CanvasItem and frame_rect.size.x > 0.0:
		var before: int = _mini_deuce_ember_draw_probe(canvas as CanvasItem, frame_rect, text_scale, elapsed, alpha)
		count += before
	return count


# 불티는 크기·알파 필터에 걸리면 그려지지 않는다. 실제 호출 수를 세어 예산 영수증을
# 부풀리지 않는다(입자 하나당 원 3개, 최대 EMBER_COUNT * 3).
static func _mini_deuce_ember_draw_probe(
	canvas: CanvasItem,
	frame_rect: Rect2,
	text_scale: float,
	elapsed: float,
	alpha: float
) -> int:
	_mini_deuce_embers.draw(
		canvas,
		frame_rect.grow(-frame_rect.size.x * 0.18),
		text_scale,
		elapsed * 0.001,
		alpha
	)
	return ScoreboardTopMiniDeuceEmberRenderer.EMBER_COUNT * 3


static func _draw_banner_text(
	canvas: Object,
	center: Vector2,
	text: String,
	font_size: int,
	color: Color,
	font_override: Font
) -> int:
	if not canvas.has_method("draw_string"):
		return 0
	var font: Font = font_override if font_override != null else ThemeDB.fallback_font
	if font == null:
		return 0
	var localized: String = LanguageSettings.translate_text(text)
	var size: Vector2 = font.get_string_size(
		localized,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size
	)
	var baseline := Vector2(center.x - size.x * 0.5, center.y + size.y * 0.35)
	canvas.draw_string(
		font,
		baseline + Vector2(2.0, 2.0),
		localized,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(0.0, 0.0, 0.0, 0.30 * color.a)
	)
	canvas.draw_string(
		font,
		baseline,
		localized,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		color
	)
	return 2


static func _is_event_side(side: String) -> bool:
	if _round_started_msec < 0:
		return false
	return str(_round_event.get("side", "")) == side


# 롤다운은 정수 단계로 떨어진다(중간 프레임에서 숫자가 흔들리지 않게).
static func _roll_number(from_value: int, to_value: int, progress: float) -> int:
	return to_value if clampf(progress, 0.0, 1.0) >= 0.5 else from_value


static func _ease(t: float) -> float:
	var clamped: float = clampf(t, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)


static func _get_dictionary(state: Object, key: StringName) -> Dictionary:
	var value: Variant = state.get(key)
	return value if value is Dictionary else {}


static func _get_int(state: Object, key: StringName, fallback: int) -> int:
	var value: Variant = state.get(key)
	if value is int or value is float:
		return int(value)
	return fallback


static func _get_bool(state: Object, key: StringName, fallback: bool) -> bool:
	var value: Variant = state.get(key)
	return bool(value) if value != null else fallback
