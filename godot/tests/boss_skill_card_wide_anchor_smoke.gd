extends SceneTree

const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const RENDERERS := [
	preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd"),
	preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_hud_renderer.gd"),
	preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd"),
]
var _failures: Array[String] = []

func _init() -> void:
	for scale: float in [1.0, 1920.0 / 1334.0, 2560.0 / 1334.0]:
		for index in range(RENDERERS.size()):
			var prefix: String = ["stage1_dalji", "stage1_gaksital", "stage1_pododaejang"][index]
			var offset := Vector2(0, 80)
			var context := {
				"view_size": Vector2(1334, 850) * scale,
				"game_offset": offset, "game_size": Vector2(1334, 750) * scale,
				"boss_skill_card_top_limit": offset.y + 48.0 * scale,
			}
			context[prefix + "_boss_skill_hud_active"] = true
			context[prefix + "_boss_skill_hud_skills"] = [{"id": "probe", "name": "probe", "status": "ready"}]
			var layout: Dictionary = RENDERERS[index].new().build_card_layout(context)
			_expect(not layout.is_empty(), prefix + " wide rail survives zero pillar")
			if layout.is_empty():
				continue
			var tray := Spec.get_tray_rect(layout.stack_rect, context)
			var anchors := Hud.get_field_anchors(1334.0, 750.0, "smasher")
			_expect(tray.position.is_equal_approx(offset + anchors.boss_card_origin * scale), prefix + " top and left shared anchor")
			_expect(Rect2(offset, context.game_size).encloses(tray), prefix + " inside playfield")
	var old := {"game_offset": Vector2(260, 25), "game_size": Vector2(760, 750)}
	var metrics := Spec.get_card_metrics(260.0)
	var y := Spec.resolve_tray_stack_start_y(old.game_offset, 750, 90, 48, 120, 100, 3.25, Rect2(), 100)
	_expect(y == 371.0, "760 legacy vertical centering")
	_expect(Spec.get_card_pillar_width(old.game_offset, old.game_size) == 260.0, "760 original metrics width")
	var frame := Spec.get_tray_rect(Rect2(120, 371, 100, 90), old)
	_expect(frame.is_equal_approx(Rect2(112, 351.16, 116, 129.68)), "760 original frame intersection")
	_expect(metrics.card_size == Vector2(124, 39), "760 original card size")
	_finish()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	if _failures.is_empty():
		print("boss_skill_card_wide_anchor_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
