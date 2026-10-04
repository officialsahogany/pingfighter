extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const View := preload("res://scripts/core/battle_view_layout.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Orbit := preload("res://scripts/hud/smasher_skill_orb_layout.gd")
var _failures: Array[String] = []

func _init() -> void:
	preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd").debug_set_vertical_slice_enabled(true)
	preload("res://scripts/hud/ember_top_bar_map_hint.gd").prewarm()
	preload("res://scripts/hud/ember_top_bar_info_hint.gd").prewarm()
	var view := View.new()
	var hud := Hud.new()
	_expect(Policy.STAGE1_PLAYFIELD_WIDTH == 1334.0, "PW2 width decision")
	_expect(Hud.get_field_anchors(760.0, 750.0, "smasher").is_empty(), "760 no field anchors")
	for size in [Vector2(1920, 1080), Vector2(2560, 1600), Vector2(2020, 1246), Vector2(1600, 1200)]:
		var layout := view.build_game_layout(size, Policy.STAGE1_PLAYFIELD_WIDTH, 750.0)
		var hud_rects := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd").new().build_top_bar_hud_rects(layout.game_offset, layout.game_size, {"tower_muhon_hud_visible": true, "height": 750.0})
		_expect(hud_rects.left.is_empty(), "currency does not veto its owning wide plaque")
		var chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd").build_layout(layout.game_offset, layout.game_size, Policy.STAGE1_PLAYFIELD_WIDTH, hud_rects)
		_expect(not chrome.is_empty(), "full bleed top bar remains visible")
		if not chrome.is_empty():
			# PW-10 A(실플레이 7차, 2026-09-16): 풀블리드 띠는 전장 위(offset.y)가 아니라 창 위쪽(y 0)에 붙는다.
			_expect(is_zero_approx(chrome.board_rect.position.y), "top bar hugs the window top")
			_expect(chrome.board_rect.position.y <= layout.game_offset.y + 0.5, "top bar never starts below the field origin")
			var map_hint := preload("res://scripts/hud/ember_top_bar_map_hint.gd").build_layout(chrome)
			var info_hint := preload("res://scripts/hud/ember_top_bar_info_hint.gd").build_layout(chrome)
			_expect(not map_hint.is_empty() and not info_hint.is_empty(), "M and TAB hints remain visible inside")
			if not map_hint.is_empty() and not info_hint.is_empty():
				_expect(chrome.left_plaque_rect.end.x < map_hint.bounds.position.x and map_hint.bounds.end.x < info_hint.bounds.position.x, "mirrored currency map and info order")
		# 프레임 레이아웃(2026-09-18): 창에 맞추는 것은 [상단 바 띠 44][전장 750][하단 0] 프레임이다(하단은 2026-10-04 에 8 → 0). 배율은 폭/높이 중 작은 쪽.
		var reserve: Dictionary = Policy.get_frame_reserve(1334.0)
		var frame_height: float = 750.0 + float(reserve.top) + float(reserve.bottom)
		var expected_scale: float = minf(size.x / 1334.0, size.y / frame_height)
		var expected_size := Vector2(1334.0 * expected_scale, 750.0 * expected_scale)
		_expect(layout.game_size.is_equal_approx(expected_size), "frame full bleed size %s" % str(layout.game_size))
		var leftover: float = size.y - frame_height * expected_scale
		var expected_top: float = float(reserve.top) * expected_scale + minf(leftover, float(reserve.top_grow_max) * expected_scale)
		_expect(layout.game_offset.is_equal_approx(Vector2((size.x - expected_size.x) * 0.5, expected_top)), "frame full bleed origin %s" % str(layout.game_offset))
		_expect(chrome.is_empty() or (chrome.board_rect.end.y <= layout.game_offset.y + 0.5 and chrome.left_plaque_rect.end.y <= layout.game_offset.y + 0.5), "top bar and plaques sit inside the band, never over the field")
		for character in ["smasher", "viper"]:
			var anchors := Hud.get_field_anchors(1334.0, 750.0, character)
			_expect(anchors.gauge_center == Vector2(147, 650), "gauge shared field anchor")
			_expect(anchors.player_dash_center == Vector2(1243, 653), "player dash anchor")
			_expect(anchors.boss_orb_center == Vector2(1243, 104), "boss orb anchor (boss lane 25 + 79, 2026-09-20)")
			_expect(anchors.item_tray_rect == Rect2(1250, 321, 50, 138), "three slot anchor")
			_expect(anchors.boss_card_origin == Vector2(24, 52), "card origin below top boundary")
			var context := {"height": 750.0, "selected_character_type": character}
			var screen := hud.build_layout(layout.game_offset, layout.game_size, context)
			_expect(screen.left_center.is_equal_approx(layout.game_offset + anchors.gauge_center * expected_scale), "gauge screen from field")
			_expect(screen.right_center.is_equal_approx(layout.game_offset + anchors.player_dash_center * expected_scale), "dash screen from field")
			_expect(screen.boss_right_top_center.is_equal_approx(layout.game_offset + anchors.boss_orb_center * expected_scale), "boss screen from field")
			var skill_context := hud.build_skill_orb_context(context, null, layout.game_size)
			_expect(is_same(skill_context.field_anchors, hud.build_skill_orb_context(context, null, layout.game_size).field_anchors), "production context reuses cached field anchors")
			# The screen consumer must not run its former orbit formula again.
			skill_context.slot_base_angle = 0.0
			skill_context.slot_angle_step = 0.0
			var orbit := Orbit.new().get_slot_positions(screen.left_center, screen.orb_radius, screen.scale_factor, skill_context)
			for i in range(orbit.size()):
				_expect(orbit[i].is_equal_approx(layout.game_offset + anchors.skill_orb_centers[i] * expected_scale), character + " production orbit from field")
		var legacy := view.build_game_layout(size, 760.0, 750.0)
		var margin: float = maxf(floor(size.y * 0.065), 30.0)
		var old_scale: float = minf(size.x / 760.0, (size.y - margin * 2.0) / 750.0)
		var old_size := Vector2(760.0 * old_scale, 750.0 * old_scale)
		_expect(var_to_bytes(legacy.game_size) == var_to_bytes(old_size), "760 size byte identity")
		_expect(var_to_bytes(legacy.game_offset) == var_to_bytes((size - old_size) * 0.5), "760 offset byte identity")
		print("PW2_LAYOUT view=%s field=%s" % [size, Rect2(layout.game_offset, layout.game_size)])
	var smasher := Hud.get_field_anchors(1334.0, 750.0, "smasher")
	var serin := Hud.get_field_anchors(1334.0, 750.0, "viper")
	_expect(not smasher.skill_orb_centers[0].is_equal_approx(serin.skill_orb_centers[0]), "Serin independent orbit")
	var sixth := Hud.get_field_anchors(1334.0, 750.0, "smasher", 6)
	_expect(sixth.skill_orb_centers.size() == 6, "sixth visible socket retained")
	_finish()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)

func _finish() -> void:
	if _failures.is_empty():
		print("stage1_playfield_full_bleed_layout_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
