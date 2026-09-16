extends RefCounted

# PW-11(실플레이 10차, 2026-09-16): 탑 비전투 국면(등정 종료·엔딩 선택·가짜 엔딩·연전 전환)은 전투 폭(1334)을 유지한다.
# 흐름 렌더러의 세 패널(가짜 엔딩·엔딩 선택·연전 전환)은 760x750 저작이므로 두 드로어 경로(전투 플레이필드 전체 패스의
# battle_playfield_scene_drawer._draw_tower_ascent_flow / 리테인드 배경 위 battle_scene_drawer 의 flow-only 패스)가
# 공통으로 이 헬퍼를 거친다:
#   (1) 풀블리드 세로 레터박스 띠(필드 위·아래, 바닥 거울이 비치는 곳)를 그 국면의 덮개색으로 덮고,
#   (2) 760 저작 패널은 좌우 여백을 덮은 뒤 호출자가 깐 origin/scale 을 x 로 (폭-760)/2·scale 만큼 밀어 그리고,
#   (3) 끝나면 호출자의 origin/scale 로 되돌린다(IDENTITY 리셋 금지: 부모 변환을 지운다).
# 등정 종료(RUN_SETTLEMENT)는 정산 렌더러가 model.field_width 로 스스로 중앙 정렬·전 폭 덮개를 그리므로 띠만 덮는다.
# 덮개색은 tower_ascent_flow_renderer 의 각 패널 덮개·tower_ascent_settlement_renderer 의 덮개와 같은 값이다.
# 히트 판정(엔딩 선택 rect)은 흐름 쪽이 PlayfieldWidthPolicy.get_legacy_panel_offset_x 로 같은 오프셋을 쓴다.
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")

const DIM_BY_PHASE := {
	"FAKE_ENDING_TEASER": Color(0.02, 0.012, 0.01, 0.84),
	"ENDING_CHOICE": Color(0.02, 0.012, 0.01, 0.84),
	"GAUNTLET_TRANSITION": Color(0.018, 0.012, 0.01, 0.9),
	"RUN_SETTLEMENT": Color(0.018, 0.012, 0.01, 0.9),
}
const CENTERED_PHASES := ["FAKE_ENDING_TEASER", "ENDING_CHOICE", "GAUNTLET_TRANSITION"]


# 드로어의 draw_set_transform 상태(origin/scale)와 띠 두께를 draw_context(게임 좌표 컨텍스트: game_offset·render_scale·
# shake_offset)로부터 만든다. battle_scene_drawer 는 자기 transform_state 에 letterbox_band 만 얹어 쓴다.
static func build_transform_state(draw_context: Dictionary, width: float) -> Dictionary:
	var offset_value: Variant = draw_context.get("game_offset", Vector2.ZERO)
	var shake_value: Variant = draw_context.get("shake_offset", Vector2.ZERO)
	var scale := maxf(0.001, float(draw_context.get("render_scale", 1.0)))
	var offset: Vector2 = offset_value if offset_value is Vector2 else Vector2.ZERO
	var shake: Vector2 = shake_value if shake_value is Vector2 else Vector2.ZERO
	return {
		"origin": offset + shake * scale,
		"scale": Vector2(scale, scale),
		"letterbox_band": WideFloor.grade_band_field_px(draw_context, width),
	}


static func panel_offset_x(phase_name: String, width: float) -> float:
	if phase_name not in CENTERED_PHASES:
		return 0.0
	return WidthPolicy.get_legacy_panel_offset_x(width)


# 흐름 draw 직전에 호출. 반환값을 end() 에 그대로 넘긴다(중앙 정렬 변환을 깔았는지).
# canvas 는 Object 타입: 씰의 기록용 fake 캔버스도 같은 프로덕션 본문을 탄다(CanvasItem 의 draw_* 는 오버라이드 불가).
static func begin(canvas: Object, phase_name: String, width: float, height: float, transform_state: Dictionary) -> bool:
	if canvas == null or not DIM_BY_PHASE.has(phase_name) or not WidthPolicy.is_full_bleed(width):
		return false
	var dim: Color = DIM_BY_PHASE[phase_name]
	var band := float(transform_state.get("letterbox_band", 0.0))
	if band > 0.0:
		canvas.draw_rect(Rect2(0.0, -band, width, band), dim, true)
		canvas.draw_rect(Rect2(0.0, height, width, band), dim, true)
	var offset_x := panel_offset_x(phase_name, width)
	if offset_x <= 0.0:
		return false
	canvas.draw_rect(Rect2(0.0, 0.0, offset_x, height), dim, true)
	canvas.draw_rect(Rect2(width - offset_x, 0.0, offset_x, height), dim, true)
	var origin := _vector2(transform_state, "origin", Vector2.ZERO)
	var scale := _vector2(transform_state, "scale", Vector2.ONE)
	canvas.draw_set_transform(origin + Vector2(offset_x * scale.x, 0.0), 0.0, scale)
	return true


static func end(canvas: Object, centered: bool, transform_state: Dictionary) -> void:
	if canvas == null or not centered:
		return
	canvas.draw_set_transform(
		_vector2(transform_state, "origin", Vector2.ZERO),
		0.0,
		_vector2(transform_state, "scale", Vector2.ONE)
	)


static func _vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	return value if value is Vector2 else fallback
