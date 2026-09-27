extends "res://scripts/core/battle_field_fx_host.gd"

# 활주구슬 주머니 경고 FX 호스트 (Claude 절차 FX 레인, 2026-09-27). 소유자: hud_dash_pocket_alert_presentation.
#
# 좌표 계약(HUD 구슬 눌림 호스트와 같다): 호스트는 스크린(캔버스 px) 원점·배율 1 에 두고, 전장 단위는
# game_offset + field × render_scale 로 sync 때 변환한다. 글자를 배율 변환 없이 캔버스 px 로 그려야 선명하다.
# 스크린 스코프에 붙는다 = 경화수월 반전을 받지 않는다(HUD 구슬과 같은 자리). 전장 크기 클립 Control
# (clip_contents, GRT-045) 안에 두 겹:
#   1. 위험 빛(DangerLayer, z 936 = 구슬 눌림 호스트 940 아래): 주머니를 붉게 맥동하는 세로 빛과 공 자리 빛점.
#   2. 신호(SignalLayer, z 952): 구슬 둘레 광대(속 빈 후광이라 구슬 그림을 가리지 않음)와 은은한 들뜸, 구슬 왼쪽
#      바닥에서 구슬로 흘러드는 빛 화살 셋(진행파)과 그 줄 앞 "활주!"(구슬 가운데는 남은 활주 횟수 글자 자리라
#      비운다), 구슬 위 오른쪽 정렬 경고 두 줄(붉은 경고, 키캡이 든 행동 안내).
# 빛은 전부 프리웜에서 구운 텍스처를 MIX 로 그린다(닫힌 선 금지, GRT-065 알파² 회피, 새 셰이더·파이프라인 없음).
# 글자는 상자 없이 어두운 번짐 + 빛 외곽 + 본문(튜토리얼 힌트 키캡 렌더러와 같은 결)이고 키캡 StyleBox 는 미리 만든다.
# GRT-003: 텍스처·글꼴·키캡 스타일은 프리웜, 글자 배치는 문구/배율이 바뀔 때만 다시 잰다. GRT-039: 보간 OFF.
# GRT-062: set_active(false)·tear_down 한 질의로 내린다. UI-004: 정적 LOD 면 맥동·진행파 없이 중간 세기로 그린다.

const KeycapRenderer := preload("res://scripts/hud/tutorial_hint_keycap_renderer.gd")

const HOST_NAME := "HudDashPocketAlertFxHost"
const DANGER_Z_INDEX := 936
const SIGNAL_Z_INDEX := 952
const ACTIVE_SYNC_GRACE_MSEC := 200

# 글자 크기(캔버스 px). 캔버스가 콘텐츠 스케일(기준 2020x1246)이라 창 크기와 무관하게 같은 비율로 보인다.
const HEADLINE_FONT_SIZE := 30
const CALL_FONT_SIZE := 22
const CALL_MIN_FONT_SIZE := 15
const ORB_FONT_SIZE := 26
# 배치(전장 단위).
const TEXT_RIGHT_MARGIN_FIELD := 30.0
const TEXT_MAX_WIDTH_FIELD := 420.0
const HEADLINE_ABOVE_ORB_FIELD := 58.0
const CALL_ABOVE_ORB_FIELD := 28.0
const ENTRANCE_SLIDE_FIELD := 28.0
const ENTRANCE_SEC := 0.18
const CHEVRON_COUNT := 3
const CHEVRON_SIZE_FIELD := Vector2(24.0, 34.0)
const CHEVRON_SPACING_FIELD := 30.0
const CHEVRON_ORB_GAP_FIELD := 10.0
# 화살은 패들 밴드 윗줄 높이(구슬이 패들과 맞닿는 아래 왼쪽 호)에 선다.
const CHEVRON_ORB_DY_FIELD := 36.0
const DASH_TAG_GAP_FIELD := 6.0
const HALO_RADIUS_RATIO := 1.8
const PULSE_HZ := 3.2
const CHEVRON_WAVE_HZ := 2.2
const STATIC_PULSE := 0.82

const DANGER_COLOR := Color(0.97, 0.26, 0.17, 1.0)
const DANGER_CORE_COLOR := Color(1.0, 0.52, 0.40, 1.0)
const SIGNAL_COLOR := Color(1.0, 0.76, 0.34, 1.0)
# 빛 화살 몸통: 밝은 흙바닥(스테이지1)에서도 떠 보이게 채도 높은 호박색 + 먹빛 그림자 + 밝은 심.
const CHEVRON_COLOR := Color(1.0, 0.62, 0.18, 1.0)
const CHEVRON_CORE_COLOR := Color(1.0, 0.96, 0.78, 1.0)
# 구슬 빛 물결: 맥동 주기마다 테두리에서 바깥으로 퍼지며 사라지는 광대(닫힌 선 아님, 부드러운 빛 띠).
const RIPPLE_GROW := 0.85
const RIPPLE_ALPHA := 0.55
const HEADLINE_COLOR := Color(1.0, 0.52, 0.38, 1.0)
const CALL_COLOR := Color(1.0, 0.94, 0.80, 1.0)
const ORB_LABEL_COLOR := Color(1.0, 0.97, 0.88, 1.0)
const INK_COLOR := Color(0.05, 0.02, 0.02, 1.0)
const KEYCAP_SHADOW_COLOR := Color(0.02, 0.01, 0.01, 0.62)
const KEYCAP_FACE_COLOR := Color(0.14, 0.08, 0.05, 0.92)
const KEYCAP_BORDER_COLOR := Color(1.0, 0.78, 0.42, 0.92)

const GLOW_TEXTURE_SIZE := 64
const HALO_TEXTURE_SIZE := 128
const CHEVRON_TEXTURE_SIZE := Vector2i(40, 56)
# 광대 텍스처: 구슬 반지름의 0.80 안쪽은 비워 구슬 그림(액체·문양)을 가리지 않고, 테두리 바로 밖(1.08)에서
# 가장 밝다. 테두리 안쪽 띠(0.80~1.0)는 구슬 테두리가 빛을 머금은 것처럼 보인다.
const HALO_INNER := 1.0 / HALO_RADIUS_RATIO * 0.80
const HALO_PEAK := 1.0 / HALO_RADIUS_RATIO * 1.08

static var _glow_texture: ImageTexture = null
static var _halo_texture: ImageTexture = null
static var _chevron_texture: ImageTexture = null
static var _font: Font = null
static var _keycap_style: StyleBoxFlat = null
static var _keycap_shadow_style: StyleBoxFlat = null
static var _prewarm_assets_done := false

var _clip: Control = null
var _danger_layer: AlertLayer = null
var _signal_layer: AlertLayer = null
var _last_active_sync_msec := 0
# 동기화된 배치(클립 로컬 캔버스 px). draw 는 이것만 읽는다.
var _scale := 1.0
var _level := 0.0
var _flare := -1.0
var _time_sec := 0.0
var _static_lod := false
var _shown_sec := 0.0
var _orb_center := Vector2.ZERO
var _orb_radius := 0.0
var _ball_pos := Vector2.ZERO
var _field_size := Vector2.ZERO
var _danger_rect := Rect2()
var _halo_rect := Rect2()
var _chevron_rects: Array[Rect2] = []
var _headline_rect := Rect2()
var _call_rect := Rect2()
var _orb_label_rect := Rect2()
# 글자 배치 캐시(문구·배율이 바뀔 때만 다시 잰다).
var _text_ready := false
var _text_scale := -1.0
var _headline := ""
var _call := ""
var _orb_label := ""
var _headline_size := Vector2.ZERO
var _orb_label_size := Vector2.ZERO
var _call_elements: Array = []
var _call_width := 0.0
var _call_font_size := CALL_FONT_SIZE


class AlertLayer extends Node2D:
	var host: Object = null
	var kind := 0

	func _draw() -> void:
		if host != null and is_instance_valid(host):
			host.draw_layer(self, kind)


static func prewarm_assets() -> void:
	if _prewarm_assets_done:
		return
	_get_glow_texture()
	_get_halo_texture()
	_get_chevron_texture()
	_get_font()
	_get_keycap_styles()
	_prewarm_assets_done = true


static func prewarm_assets_step() -> bool:
	prewarm_assets()
	return true


# 글리프 캐시 예열: 그릴 크기 그대로 모양을 잡아 둔다(첫 경고 프레임의 래스터 스톨 방지).
static func prewarm_text(headline: String, call: String, orb_label: String) -> void:
	var font := _get_font()
	if font == null:
		return
	font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1.0, HEADLINE_FONT_SIZE)
	font.get_string_size(orb_label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ORB_FONT_SIZE)
	for size in [CALL_FONT_SIZE, CALL_MIN_FONT_SIZE]:
		KeycapRenderer.build_layout(font, call, int(size))


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"hud_dash_pocket_alert_glow_ready": _glow_texture != null,
		"hud_dash_pocket_alert_halo_ready": _halo_texture != null,
		"hud_dash_pocket_alert_chevron_ready": _chevron_texture != null,
		"hud_dash_pocket_alert_font_ready": _font != null,
		"hud_dash_pocket_alert_keycap_ready": _keycap_style != null and _keycap_shadow_style != null,
	}


func _ready() -> void:
	z_as_relative = false
	z_index = DANGER_Z_INDEX
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ensure_children()
	if _last_active_sync_msec <= 0:
		set_active(false)


func prewarm_runtime_nodes() -> void:
	prewarm_assets()
	_ensure_children()
	set_active(false)


# 스크린 스코프: 경화수월 반전이 배틀 스코프를 뒤집어도 HUD 구슬 자리를 따른다.
func attach_to_canvas(canvas: Node, deferred: bool = false) -> void:
	BattleFxRegistry.attach_screen_host(self, canvas, deferred)


# state 키: active, view_size, game_offset, render_scale, field_size, orb_center_field, orb_radius_field,
# ball_pos_field, level(0..1), shown_sec, flare(-1 또는 0..1), time_sec, static_lod, headline, call, orb_label.
func sync_state(state: Dictionary, enabled: bool) -> void:
	_ensure_children()
	var view_size: Vector2 = _as_vector2(state.get("view_size", Vector2.ZERO), Vector2.ZERO)
	var field_size: Vector2 = _as_vector2(state.get("field_size", Vector2.ZERO), Vector2.ZERO)
	var active_state := (
		enabled and bool(state.get("active", false))
		and view_size.x > 1.0 and view_size.y > 1.0
		and field_size.x > 1.0 and field_size.y > 1.0
	)
	if not active_state:
		set_active(false)
		return
	_last_active_sync_msec = Time.get_ticks_msec()
	process_mode = Node.PROCESS_MODE_INHERIT
	set_process(true)
	visible = true
	_clip.visible = true
	_scale = maxf(0.01, float(state.get("render_scale", 1.0)))
	_field_size = field_size
	_clip.position = _as_vector2(state.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	_clip.size = field_size * _scale
	_level = clampf(float(state.get("level", 0.0)), 0.0, 1.0)
	_flare = float(state.get("flare", -1.0))
	_time_sec = float(state.get("time_sec", 0.0))
	_static_lod = bool(state.get("static_lod", false))
	_shown_sec = maxf(0.0, float(state.get("shown_sec", 0.0)))
	_orb_center = _as_vector2(state.get("orb_center_field", Vector2.ZERO), Vector2.ZERO) * _scale
	_orb_radius = maxf(1.0, float(state.get("orb_radius_field", 55.0)) * _scale)
	_ball_pos = _as_vector2(state.get("ball_pos_field", Vector2.ZERO), Vector2.ZERO) * _scale
	_refresh_text_layout(str(state.get("headline", "")), str(state.get("call", "")), str(state.get("orb_label", "")))
	_layout_geometry()
	_danger_layer.queue_redraw()
	_signal_layer.queue_redraw()


func set_active(enabled: bool) -> void:
	visible = enabled
	if _clip != null and is_instance_valid(_clip):
		_clip.visible = enabled
	if not enabled:
		set_process(false)
		_level = 0.0
		_flare = -1.0


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	_last_active_sync_msec = 0
	_text_ready = false
	super.tear_down(free_self)


func force_timeout_for_tests() -> void:
	_last_active_sync_msec = Time.get_ticks_msec() - ACTIVE_SYNC_GRACE_MSEC - 1
	_process(0.0)


func _process(_delta: float) -> void:
	if not visible:
		set_process(false)
		return
	# 소유자가 동기화를 멈추면(공 숨김·드로우 중단) 스스로 내린다 — 잔상 방지.
	if Time.get_ticks_msec() - _last_active_sync_msec > ACTIVE_SYNC_GRACE_MSEC:
		set_active(false)


# 캔버스 px(클립 로컬) 기준 배치. 캐시된 글자 크기로 오른쪽 정렬 문구, 화살, 후광, 위험 빛 사각형을 정한다.
func _layout_geometry() -> void:
	var orb_top := _orb_center.y - _orb_radius
	var right := (_field_size.x - TEXT_RIGHT_MARGIN_FIELD) * _scale
	var slide := 0.0
	if not _static_lod:
		var t := clampf(_shown_sec / ENTRANCE_SEC, 0.0, 1.0)
		slide = (1.0 - t) * (1.0 - t) * ENTRANCE_SLIDE_FIELD * _scale
	var headline_center_y := orb_top - HEADLINE_ABOVE_ORB_FIELD * _scale
	var call_center_y := orb_top - CALL_ABOVE_ORB_FIELD * _scale
	_headline_rect = Rect2(Vector2(right - _headline_size.x + slide, headline_center_y - _headline_size.y * 0.5), _headline_size)
	var call_height := float(_call_font_size) * 1.42
	_call_rect = Rect2(Vector2(right - _call_width + slide, call_center_y - call_height * 0.5), Vector2(_call_width, call_height))
	var halo_half := _orb_radius * HALO_RADIUS_RATIO
	_halo_rect = Rect2(_orb_center - Vector2(halo_half, halo_half), Vector2(halo_half, halo_half) * 2.0)
	# 화살: 구슬 아래 왼쪽 호(패들 밴드 윗줄 높이)의 왼쪽 끝에서 CHEVRON_ORB_GAP 만큼 떨어져 왼쪽으로 늘어선다.
	var chevron_y := _orb_center.y + CHEVRON_ORB_DY_FIELD * _scale
	var dy := minf(absf(chevron_y - _orb_center.y), _orb_radius)
	var chord_left := _orb_center.x - sqrt(maxf(0.0, _orb_radius * _orb_radius - dy * dy))
	var chevron_size := CHEVRON_SIZE_FIELD * _scale
	_chevron_rects.clear()
	for index in range(CHEVRON_COUNT):
		# index 0 = 구슬에서 가장 먼 화살(진행파가 먼저 켜진다).
		var from_orb := float(CHEVRON_COUNT - 1 - index)
		var right_edge := chord_left - CHEVRON_ORB_GAP_FIELD * _scale - from_orb * CHEVRON_SPACING_FIELD * _scale
		_chevron_rects.append(Rect2(Vector2(right_edge - chevron_size.x, chevron_y - chevron_size.y * 0.5), chevron_size))
	# "활주!" 는 화살 줄 왼쪽 끝 앞에 같은 높이로 선다(구슬 가운데는 남은 활주 횟수 글자 자리라 비운다).
	var first_chevron: Rect2 = _chevron_rects[0]
	var label_right := first_chevron.position.x - DASH_TAG_GAP_FIELD * _scale
	_orb_label_rect = Rect2(Vector2(label_right - _orb_label_size.x, chevron_y - _orb_label_size.y * 0.5), _orb_label_size)
	# 위험 빛: 구슬 오른쪽 테두리 조금 안쪽 ~ 벽, 구슬 꼭대기 조금 위 ~ 바닥선. 벽 너머는 클립이 자른다.
	var column_left := _orb_center.x + _orb_radius * 0.82
	var column_right := _field_size.x * _scale
	var column_width := maxf(8.0, column_right - column_left)
	var column_top := orb_top - 26.0 * _scale
	var column_bottom := _field_size.y * _scale
	_danger_rect = Rect2(Vector2(column_left - column_width * 0.35, column_top), Vector2(column_width * 1.9, column_bottom - column_top + 30.0 * _scale))


func _refresh_text_layout(headline: String, call: String, orb_label: String) -> void:
	var font := _get_font()
	if font == null:
		return
	if _text_ready and is_equal_approx(_text_scale, _scale) and headline == _headline and call == _call and orb_label == _orb_label:
		return
	_text_ready = true
	_text_scale = _scale
	_headline = headline
	_call = call
	_orb_label = orb_label
	_headline_size = font.get_string_size(headline, HORIZONTAL_ALIGNMENT_LEFT, -1.0, HEADLINE_FONT_SIZE)
	_orb_label_size = font.get_string_size(orb_label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, ORB_FONT_SIZE)
	var max_width := TEXT_MAX_WIDTH_FIELD * _scale
	_call_font_size = KeycapRenderer.fit_font_size(font, call, max_width, CALL_FONT_SIZE, CALL_MIN_FONT_SIZE)
	var layout: Dictionary = KeycapRenderer.build_layout(font, call, _call_font_size)
	_call_elements = layout.get("elements", [])
	_call_width = float(layout.get("total_width", 0.0))


func draw_layer(layer: CanvasItem, kind: int) -> void:
	if _level <= 0.0 and _flare < 0.0:
		return
	if kind == 0:
		_draw_danger(layer)
	else:
		_draw_signal(layer)


func _pulse(hz: float, phase: float = 0.0) -> float:
	if _static_lod:
		return STATIC_PULSE
	return 0.5 + 0.5 * sin((_time_sec * hz + phase) * TAU)


func _draw_danger(layer: CanvasItem) -> void:
	var glow := _get_glow_texture()
	if glow == null or _level <= 0.0:
		return
	var pulse := 0.72 + 0.28 * _pulse(PULSE_HZ)
	var alpha := _level * pulse
	layer.draw_texture_rect(glow, _danger_rect, false, _with_alpha(DANGER_COLOR, 0.26 * alpha))
	# 공 자리: 주머니는 구슬 테두리·기둥 장식에 대부분 가리므로 갇힌 공 위치를 붉은 빛점(밝은 심 포함)으로 짚는다.
	var spot := 30.0 * _scale
	layer.draw_texture_rect(glow, Rect2(_ball_pos - Vector2(spot, spot), Vector2(spot, spot) * 2.0), false, _with_alpha(DANGER_COLOR, 0.52 * alpha))
	var core := 13.0 * _scale
	layer.draw_texture_rect(glow, Rect2(_ball_pos - Vector2(core, core), Vector2(core, core) * 2.0), false, _with_alpha(DANGER_CORE_COLOR, 0.55 * alpha))


func _draw_signal(layer: CanvasItem) -> void:
	var glow := _get_glow_texture()
	var halo := _get_halo_texture()
	var chevron := _get_chevron_texture()
	var font := _get_font()
	if glow == null or halo == null or chevron == null or font == null:
		return
	var pulse := _pulse(PULSE_HZ)
	# 구슬 후광(광대)과 은은한 들뜸. 구출 피어남이면 후광이 커지며 밝아졌다 잦아든다.
	var halo_rect := _halo_rect
	var halo_alpha := _level * (0.50 + 0.35 * pulse)
	if _flare >= 0.0:
		var bloom := (1.0 - _flare) * (1.0 - _flare)
		var grow := 1.0 + 0.32 * _flare
		halo_rect = Rect2(_orb_center - _halo_rect.size * 0.5 * grow, _halo_rect.size * grow)
		halo_alpha = maxf(halo_alpha, 0.95 * bloom)
		var core := _orb_radius * 1.25
		layer.draw_texture_rect(glow, Rect2(_orb_center - Vector2(core, core), Vector2(core, core) * 2.0), false, _with_alpha(SIGNAL_COLOR, 0.42 * bloom))
	layer.draw_texture_rect(halo, halo_rect, false, _with_alpha(SIGNAL_COLOR, clampf(halo_alpha, 0.0, 1.0)))
	if _level <= 0.0:
		return
	var lift := _orb_radius * 0.95
	layer.draw_texture_rect(glow, Rect2(_orb_center - Vector2(lift, lift), Vector2(lift, lift) * 2.0), false, _with_alpha(SIGNAL_COLOR, 0.16 * _level * (0.6 + 0.4 * pulse)))
	# 빛 물결: 맥동 한 주기마다 광대가 테두리에서 바깥으로 퍼지며 사라진다("여기를 치라"는 눌림 신호). 정적 LOD 면 없음.
	if not _static_lod:
		var ripple := fposmod(_time_sec * PULSE_HZ, 1.0)
		var grow_scale := 1.0 + RIPPLE_GROW * ripple
		var fade := (1.0 - ripple) * (1.0 - ripple)
		layer.draw_texture_rect(halo, Rect2(_orb_center - _halo_rect.size * 0.5 * grow_scale, _halo_rect.size * grow_scale), false, _with_alpha(SIGNAL_COLOR, RIPPLE_ALPHA * fade * _level))
	# 화살 진행파: 구슬에서 먼 것부터 차례로 밝아져 구슬로 흘러든다. 먹빛 그림자 → 호박색 몸통 → 밝은 심.
	for index in range(_chevron_rects.size()):
		var wave := STATIC_PULSE
		if not _static_lod:
			var phase := fposmod(_time_sec * CHEVRON_WAVE_HZ - float(index) * 0.22, 1.0)
			wave = 0.35 + 0.65 * pow(1.0 - absf(phase * 2.0 - 1.0), 2.0)
		var rect: Rect2 = _chevron_rects[index]
		var shadow_rect := Rect2(rect.position - rect.size * 0.14 + Vector2(0.0, 2.0 * _scale), rect.size * 1.28)
		layer.draw_texture_rect(chevron, shadow_rect, false, _with_alpha(INK_COLOR, 0.50 * _level))
		var bloom_pad := rect.size * 0.55
		layer.draw_texture_rect(glow, Rect2(rect.position - bloom_pad, rect.size + bloom_pad * 2.0), false, _with_alpha(CHEVRON_COLOR, 0.24 * _level * wave))
		layer.draw_texture_rect(chevron, rect, false, _with_alpha(CHEVRON_COLOR, (0.55 + 0.45 * wave) * _level))
		var core_rect := Rect2(rect.position + rect.size * 0.18, rect.size * 0.64)
		layer.draw_texture_rect(chevron, core_rect, false, _with_alpha(CHEVRON_CORE_COLOR, 0.85 * wave * _level))
	# 화살 줄 앞 "활주!".
	var tag_backing := _orb_label_rect.grow_individual(_orb_label_rect.size.x * 0.20, _orb_label_rect.size.y * 0.35, _orb_label_rect.size.x * 0.20, _orb_label_rect.size.y * 0.35)
	layer.draw_texture_rect(glow, tag_backing, false, _with_alpha(SIGNAL_COLOR, 0.22 * _level * (0.75 + 0.25 * pulse)))
	_draw_glow_text(layer, font, _orb_label, _orb_label_rect, ORB_FONT_SIZE, ORB_LABEL_COLOR, SIGNAL_COLOR, _level * (0.86 + 0.14 * pulse))
	# 오른쪽 경고 두 줄.
	var headline_backing := _headline_rect.grow_individual(_headline_rect.size.x * 0.18, _headline_rect.size.y * 0.55, _headline_rect.size.x * 0.10, _headline_rect.size.y * 0.55)
	layer.draw_texture_rect(glow, headline_backing, false, _with_alpha(DANGER_COLOR, 0.26 * _level * (0.75 + 0.25 * pulse)))
	_draw_glow_text(layer, font, _headline, _headline_rect, HEADLINE_FONT_SIZE, HEADLINE_COLOR, DANGER_COLOR, _level)
	_draw_call_line(layer, font, _level)


# 상자 없는 빛 글자: 어두운 번짐(두꺼운 외곽) → 빛 외곽(얇은 색 외곽) → 본문.
func _draw_glow_text(layer: CanvasItem, font: Font, text: String, rect: Rect2, font_size: int, color: Color, glow_color: Color, alpha: float) -> void:
	if text.is_empty() or alpha <= 0.0:
		return
	var baseline := Vector2(rect.position.x, rect.position.y + font.get_ascent(font_size))
	layer.draw_string_outline(font, baseline + Vector2(0.0, 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 8, _with_alpha(INK_COLOR, 0.78 * alpha))
	layer.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, 3, _with_alpha(glow_color, 0.42 * alpha))
	layer.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, _with_alpha(color, alpha))


func _draw_call_line(layer: CanvasItem, font: Font, alpha: float) -> void:
	var cursor_x := _call_rect.position.x
	var center_y := _call_rect.get_center().y
	var gap := KeycapRenderer.element_gap(_call_font_size)
	for element_value in _call_elements:
		var element: Dictionary = element_value
		var width := float(element.get("width", 0.0))
		var value := str(element.get("value", ""))
		if str(element.get("type", "text")) == "key":
			_draw_keycap(layer, font, cursor_x, center_y, value, width, alpha)
		else:
			var text_size := Vector2(width, font.get_height(_call_font_size))
			_draw_glow_text(layer, font, value, Rect2(Vector2(cursor_x, center_y - text_size.y * 0.5), text_size), _call_font_size, CALL_COLOR, SIGNAL_COLOR, alpha)
		cursor_x += width + gap


func _draw_keycap(layer: CanvasItem, font: Font, x: float, center_y: float, text: String, width: float, alpha: float) -> void:
	if _keycap_style == null or _keycap_shadow_style == null:
		return
	var height := roundf(float(_call_font_size) * 1.42)
	var top := center_y - height * 0.5
	var drop := maxf(1.0, roundf(float(_call_font_size) * 0.12))
	# 키캡 판도 글자와 같은 알파로 페이드한다. draw_style_box 는 호출 시점의 색을 명령에 굳히므로(이 호스트 전용
	# 스타일) 그리기 직전에 알파만 맞춘다.
	_keycap_shadow_style.bg_color = _with_alpha(KEYCAP_SHADOW_COLOR, KEYCAP_SHADOW_COLOR.a * alpha)
	_keycap_style.bg_color = _with_alpha(KEYCAP_FACE_COLOR, KEYCAP_FACE_COLOR.a * alpha)
	_keycap_style.border_color = _with_alpha(KEYCAP_BORDER_COLOR, KEYCAP_BORDER_COLOR.a * alpha)
	layer.draw_style_box(_keycap_shadow_style, Rect2(Vector2(x, top + drop), Vector2(width, height)))
	layer.draw_style_box(_keycap_style, Rect2(Vector2(x, top), Vector2(width, height)))
	var glyph_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _call_font_size)
	var baseline := Vector2(x + (width - glyph_size.x) * 0.5, center_y - glyph_size.y * 0.5 + font.get_ascent(_call_font_size))
	layer.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _call_font_size, 3, _with_alpha(INK_COLOR, 0.85 * alpha))
	layer.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _call_font_size, _with_alpha(ORB_LABEL_COLOR, alpha))


func get_debug_status() -> Dictionary:
	var chevrons: Array = []
	for rect in _chevron_rects:
		chevrons.append(rect)
	return {
		"active": visible,
		"z_index": z_index,
		"signal_z_index": _signal_layer.z_index if _signal_layer != null else -1,
		"signal_z_relative": _signal_layer.z_as_relative if _signal_layer != null else true,
		"clip_contents": _clip != null and _clip.clip_contents,
		"clip_rect": Rect2(_clip.position, _clip.size) if _clip != null else Rect2(),
		"level": _level,
		"flare": _flare,
		"static_lod": _static_lod,
		"orb_center_px": _orb_center,
		"orb_radius_px": _orb_radius,
		"halo_rect": _halo_rect,
		"danger_rect": _danger_rect,
		"chevron_rects": chevrons,
		"headline_rect": _headline_rect,
		"call_rect": _call_rect,
		"orb_label_rect": _orb_label_rect,
		"headline": _headline,
		"orb_label": _orb_label,
		"call_font_size": _call_font_size,
		"call_element_count": _call_elements.size(),
		"call_key_count": _count_call_keys(),
	}


func _count_call_keys() -> int:
	var count := 0
	for element_value in _call_elements:
		if str((element_value as Dictionary).get("type", "")) == "key":
			count += 1
	return count


func _ensure_children() -> void:
	if _clip == null or not is_instance_valid(_clip):
		_clip = Control.new()
		_clip.name = "HudDashPocketAlertPlayfieldClip"
		# GRT-045: Control.clip_contents 는 Node2D 자식도 rect 로 자른다(z 가 다른 자식 포함).
		_clip.clip_contents = true
		_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_clip.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(_clip)
	if _danger_layer == null or not is_instance_valid(_danger_layer):
		_danger_layer = AlertLayer.new()
		_danger_layer.name = "HudDashPocketAlertDanger"
		_danger_layer.host = self
		_danger_layer.kind = 0
		_danger_layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_clip.add_child(_danger_layer)
	if _signal_layer == null or not is_instance_valid(_signal_layer):
		_signal_layer = AlertLayer.new()
		_signal_layer.name = "HudDashPocketAlertSignal"
		_signal_layer.host = self
		_signal_layer.kind = 1
		_signal_layer.z_as_relative = false
		_signal_layer.z_index = SIGNAL_Z_INDEX
		_signal_layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_clip.add_child(_signal_layer)


static func _with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))


static func _get_font() -> Font:
	if _font == null:
		_font = ThemeDB.fallback_font
	return _font


static func _get_keycap_styles() -> void:
	if _keycap_style != null:
		return
	_keycap_shadow_style = StyleBoxFlat.new()
	_keycap_shadow_style.bg_color = KEYCAP_SHADOW_COLOR
	_keycap_shadow_style.set_corner_radius_all(6)
	_keycap_style = StyleBoxFlat.new()
	_keycap_style.bg_color = KEYCAP_FACE_COLOR
	_keycap_style.border_color = KEYCAP_BORDER_COLOR
	_keycap_style.set_border_width_all(2)
	_keycap_style.set_corner_radius_all(6)


# 방사 빛(가운데가 찬 부드러운 빛). 스트레이트 알파.
static func _get_glow_texture() -> ImageTexture:
	if _glow_texture != null:
		return _glow_texture
	var size := GLOW_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size - 1, size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x, y).distance_to(center) / (float(size) * 0.5)
			var a := clampf(1.0 - d, 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a * (3.0 - 2.0 * a)))
	_glow_texture = ImageTexture.create_from_image(image)
	return _glow_texture


# 광대(속 빈 후광): HALO_INNER 안쪽은 0, 테두리 바로 밖 HALO_PEAK 에서 최대, 바깥으로 부드럽게 사라진다.
static func _get_halo_texture() -> ImageTexture:
	if _halo_texture != null:
		return _halo_texture
	var size := HALO_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size - 1, size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var d := Vector2(x, y).distance_to(center) / (float(size) * 0.5)
			var a := 0.0
			if d > HALO_INNER and d < 1.0:
				if d < HALO_PEAK:
					a = smoothstep(HALO_INNER, HALO_PEAK, d)
				else:
					var t := (d - HALO_PEAK) / (1.0 - HALO_PEAK)
					a = pow(1.0 - t, 2.2)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_halo_texture = ImageTexture.create_from_image(image)
	return _halo_texture


# 빛 화살(열린 ">" 모양, 오른쪽을 가리킴): 두 팔 선분까지 거리로 부드러운 빛 띠를 굽는다(닫힌 둘레 아님).
static func _get_chevron_texture() -> ImageTexture:
	if _chevron_texture != null:
		return _chevron_texture
	var w := CHEVRON_TEXTURE_SIZE.x
	var h := CHEVRON_TEXTURE_SIZE.y
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var tip := Vector2(float(w) * 0.78, float(h) * 0.5)
	var top := Vector2(float(w) * 0.22, float(h) * 0.12)
	var bottom := Vector2(float(w) * 0.22, float(h) * 0.88)
	var half_width := float(w) * 0.13
	var feather := float(w) * 0.12
	for y in range(h):
		for x in range(w):
			var p := Vector2(x, y)
			var d := minf(_segment_distance(p, top, tip), _segment_distance(p, bottom, tip))
			var core := 1.0 - smoothstep(half_width, half_width + feather, d)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(core, 0.0, 1.0)))
	_chevron_texture = ImageTexture.create_from_image(image)
	return _chevron_texture


static func _segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
