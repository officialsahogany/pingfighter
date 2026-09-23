extends RefCounted

# Paints map travel, ending choice and gauntlet transition snapshots. Shares the existing node-button owner and leaves transition/input state in the flow.

const NodeButtons := preload("res://scripts/tower_ascent/tower_node_button_renderer.gd")

var _buttons: NodeButtons
const RoutePresentation := preload("res://scripts/tower_ascent/tower_route_presentation_renderer.gd")

const MapPresentation := preload("res://scripts/tower_ascent/tower_map_presentation_renderer.gd")

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")

const TowerAscentMapOverlayLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd"
)

const PLAYFIELD_SIZE = RoutePresentation.PLAYFIELD_SIZE

const INK = MapPresentation.INK

const INK_SOFT = MapPresentation.INK_SOFT

const PAPER = MapPresentation.PAPER

const CINNABAR = MapPresentation.CINNABAR

const CINNABAR_DARK = MapPresentation.CINNABAR_DARK

const GOLD = MapPresentation.GOLD


func _init(buttons: NodeButtons) -> void:
	_buttons = buttons


func _draw_map_transition(canvas: CanvasItem, flow: Object) -> void:
	var progress: float = clampf(float(flow.get_map_transition_progress()), 0.0, 1.0)
	var current: Vector2 = flow.get_rest_node_position()
	var target: Vector2 = flow.get_selected_target_position()
	var marker := current.lerp(target, progress)
	canvas.draw_circle(marker, 12.0 + 3.0 * sin(progress * PI), CINNABAR)
	canvas.draw_circle(marker, 18.0, GOLD, false, 3.0)
	canvas.draw_string(
		ThemeDB.fallback_font,
		Vector2(80.0, 704.0),
		TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_ROUTE_MOVING),
		HORIZONTAL_ALIGNMENT_CENTER,
		600.0,
		20,
		INK
	)


func _draw_ending_choice(canvas: CanvasItem, flow: Object) -> void:
	_buttons._last_node_modal_button_draw_receipts.clear()
	var model: Dictionary = (
		flow.get_ending_choice_view_model()
		if flow.has_method("get_ending_choice_view_model")
		else {}
	)
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color(0.02, 0.012, 0.01, 0.84), true)
	var panel := Rect2(104.0, 156.0, 552.0, 430.0)
	canvas.draw_rect(panel, Color("f3e1b8"), true)
	canvas.draw_rect(panel, CINNABAR_DARK, false, 5.0)
	canvas.draw_rect(panel.grow(-12.0), GOLD, false, 1.5)
	var font := ThemeDB.fallback_font
	canvas.draw_string(font, Vector2(144.0, 226.0), str(model.get("title", "왕의 시련")), HORIZONTAL_ALIGNMENT_CENTER, 472.0, 30, INK)
	canvas.draw_string(font, Vector2(132.0, 286.0), str(model.get("body", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 17, INK_SOFT)
	var actions: Array = model.get("actions", [])
	var selected_index := int(model.get("selected_index", 0))
	# 두 번 눌러 확정: 한 번 누른(지정된) 선택지는 통일 버튼의 눌림 상태로 그린다. 지정은 선택도
	# 그쪽으로 옮기므로 다른 선택지는 이미 비선택 모양이다. 문구도 확인 문구로 바뀐다
	# (ending_state.build_choice_view_model). other_dim_amount 는 카드 렌더러만 쓰고 통일 버튼은
	# 무시하므로 쓰지 않는다(실창 QA 에서 0px 로 확인).
	var armed_index := int(model.get("armed_index", -1))
	for index in range(actions.size()):
		var rect := Rect2(158.0, 382.0 + float(index) * 64.0, 444.0, 50.0)
		var selected := index == selected_index
		var visual_state := {"hover_blend": 1.0 if selected else 0.0}
		if index == armed_index:
			visual_state["pressed"] = true
		_buttons._draw_node_modal_unified_button(
			canvas, rect, actions[index] as Dictionary, selected, 1.0,
			visual_state,
			BattleRenderQuality.is_fps_cap_lod_active() or BattleRenderQuality.is_high_refresh_lod_active(),
			true, "ending_choice"
		)
	var prompt_color := CINNABAR if armed_index >= 0 else CINNABAR_DARK
	canvas.draw_string(font, Vector2(132.0, 548.0), str(model.get("prompt", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 14, prompt_color)


func _draw_gauntlet_transition(canvas: CanvasItem, flow: Object) -> void:
	var model: Dictionary = (
		flow.get_gauntlet_transition_view_model()
		if flow.has_method("get_gauntlet_transition_view_model")
		else {}
	)
	canvas.draw_rect(Rect2(Vector2.ZERO, PLAYFIELD_SIZE), Color(0.018, 0.012, 0.01, 0.9), true)
	var panel := Rect2(104.0, 170.0, 552.0, 390.0)
	canvas.draw_rect(panel, Color("201813"), true)
	canvas.draw_rect(panel, CINNABAR, false, 5.0)
	canvas.draw_rect(panel.grow(-12.0), GOLD, false, 1.5)
	var font := ThemeDB.fallback_font
	canvas.draw_string(font, Vector2(144.0, 242.0), str(model.get("title", "4천왕 연전")), HORIZONTAL_ALIGNMENT_CENTER, 472.0, 30, PAPER)
	canvas.draw_line(Vector2(166.0, 268.0), Vector2(594.0, 268.0), Color(GOLD, 0.72), 2.0)
	canvas.draw_string(font, Vector2(132.0, 322.0), str(model.get("body", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 19, Color("f3dba8"))
	var opponent: Dictionary = model.get("opponent", {})
	canvas.draw_rect(Rect2(176.0, 352.0, 408.0, 54.0), Color(CINNABAR_DARK, 0.82), true)
	canvas.draw_string(
		font,
		Vector2(176.0, 387.0),
		str(opponent.get("display_name", "4천왕 슬롯")),
		HORIZONTAL_ALIGNMENT_CENTER,
		408.0,
		20,
		PAPER
	)
	canvas.draw_string(font, Vector2(132.0, 450.0), str(model.get("preserve", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 15, Color(PAPER, 0.82))
	canvas.draw_string(font, Vector2(132.0, 516.0), str(model.get("prompt", "")), HORIZONTAL_ALIGNMENT_CENTER, 496.0, 15, Color(GOLD, 0.9))
