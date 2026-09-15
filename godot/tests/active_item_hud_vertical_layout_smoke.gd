extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Layout := preload("res://scripts/hud/active_item_hud_layout.gd")
const Interaction := preload("res://scripts/hud/active_item_hud_interaction_controller.gd")
var _failures: Array[String] = []

func _init() -> void:
	var builder := Layout.new()
	var interaction := Interaction.new()
	for scale: float in [1.0, 1920.0 / 1334.0, 2560.0 / 1334.0]:
		var offset := Vector2(0, 80)
		var size := Vector2(Policy.STAGE1_PLAYFIELD_WIDTH, 750) * scale
		var layout := builder.build_layout(Vector2(size.x, size.y + 160), offset, size, Policy.STAGE1_PLAYFIELD_WIDTH, 5, 3)
		_expect(layout.orientation == "vertical", "wide vertical")
		_expect(is_equal_approx(layout.main_box_rect.end.x, offset.x + (Policy.STAGE1_PLAYFIELD_WIDTH - 34.0) * scale), "tray right edge")
		_expect(layout.overflow_box_rect.position.y >= layout.main_box_rect.end.y, "overflow below main")
		for i in range(5):
			var rect: Rect2 = layout.slot_rects[i]
			_expect(is_equal_approx(rect.position.x, layout.slot_rects[0].position.x), "vertical x")
			if i > 0:
				_expect(rect.position.y > layout.slot_rects[i - 1].end.y, "separate increasing y")
			_expect(interaction.resolve_hovered_slot(layout, 5, rect.get_center()) == i, "production hit test follows rendered slot")
			_expect(interaction.resolve_hovered_slot(layout, 5, rect.position - Vector2.ONE) == -1, "gap is not a slot")
		var empty := builder.build_layout(Vector2(size.x, size.y + 160), offset, size, Policy.STAGE1_PLAYFIELD_WIDTH, 0, 3)
		_expect(empty.slot_rects.size() == 3 and not empty.overflow_visible, "empty sockets still visible")
	var old := builder.build_layout(Vector2(1280, 800), Vector2(260, 25), Vector2(760, 750), 760.0, 3, 3)
	_expect(old.orientation == "horizontal", "760 horizontal")
	_expect(old.main_box_rect == Rect2(571, 777, 138, 50), "760 original panel exact")
	_expect(old.slot_rects == [Rect2(575, 781, 42, 42), Rect2(619, 781, 42, 42), Rect2(663, 781, 42, 42)], "760 original slot rectangles")
	_finish()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	if _failures.is_empty():
		print("active_item_hud_vertical_layout_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
