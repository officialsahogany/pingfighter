extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
var _failures: Array[String] = []

func _init() -> void:
	var view := preload("res://scripts/core/battle_view_layout.gd").new()
	var hud := preload("res://scripts/hud/stage1_pillar_ui_layout.gd").new()
	for size in [Vector2(2020, 1246), Vector2(1920, 1080), Vector2(2560, 1600), Vector2(1600, 1200)]:
		var layout: Dictionary = view.build_game_layout(size, Policy.width_for_stage(1), 750.0)
		var s: float = layout.render_scale
		var pillar: Dictionary = hud.build_layout(layout.game_offset, layout.game_size, {"height": 750.0, "width": Policy.STAGE1_PLAYFIELD_WIDTH, "current_stage": 1})
		var hover: Dictionary = preload("res://scripts/hud/stage1_pillar_ui_layout.gd").new().build_layout(layout.game_offset, layout.game_size, {"height": 750.0})
		_expect(pillar == hover, "render and hover layout identical")
		var hover_gate := preload("res://scripts/hud/skill_orb_tooltip_hover_state.gd").new()
		_expect(hover_gate._is_mouse_near_skill_hover_area(pillar.left_center + Vector2(60.0 * s, 0.0), layout, {"height": 750.0}), "clamped cluster survives hover early gate")
		_expect(is_equal_approx(pillar.left_center.x, layout.game_offset.x + 127.0 * s), "full bleed gauge anchor")
		if size.x / size.y > 1.5:
			_expect(pillar.right_center.x + pillar.orb_radius <= size.x, "right orb fits widescreen")
		if size == Vector2(2020, 1246):
			_expect(absf(layout.game_size.x - 2020.0) < 1.0, "2020 wide field size")
			_expect(absf(layout.game_offset.x - 0.0) < 1.0, "2020 wide field origin")
		print("PW1_LAYOUT view=%s field=%s left=%f right=%f" % [size, Rect2(layout.game_offset, layout.game_size), pillar.left_center.x - 141.0 * s, pillar.right_center.x + pillar.orb_radius])
	var old: Dictionary = view.build_game_layout(Vector2(2020, 1246), 760.0, 750.0)
	var old_hud: Dictionary = hud.build_layout(old.game_offset, old.game_size, {"height": 750.0})
	_expect(is_equal_approx(old_hud.left_center.x, old.game_offset.x - 95.0 * old.render_scale), "760 legacy left center")
	if _failures.is_empty():
		print("stage1_playfield_width_layout_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
