extends SceneTree

const Layout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const TouchControls := preload("res://scripts/core/mobile_touch_controls.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const OrbBody := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const TexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
var _failures: Array[String] = []


func _initialize() -> void:
	var atlas_texture := load(TexturePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH) as Texture2D
	var atlas_image := atlas_texture.get_image()
	if atlas_image.is_compressed():
		_expect(atlas_image.decompress() == OK, "imported atlas must decompress for bounds inspection")
	for resolution in [Vector2(2020, 1246), Vector2(1456, 1086)]:
		var game_layout := BattleViewLayout.new().build_game_layout(resolution, 760, 750)
		var game_size: Vector2 = game_layout.game_size
		var offset: Vector2 = game_layout.game_offset
		var scale_value: float = game_size.y / 750.0
		var layout: Dictionary = Layout.new().build_layout(offset, game_size, {"height": 750.0})
		var player: Vector2 = layout.right_center
		var boss: Vector2 = layout.boss_right_top_center
		var radius: float = layout.orb_radius
		var gap: float = player.x - radius - (offset.x + game_size.x)
		var expected_gap: float = minf(50.0 * scale_value, maxf(0.0, offset.x - 2.0 * radius))
		_expect(is_equal_approx(gap, expected_gap), "FB23-A3 wall gap must use 50px or available pillar width: %s gap=%f expected=%f" % [resolution, gap, expected_gap])
		_expect(is_equal_approx(player.x, boss.x), "boss and player must share the column")
		_expect(player.x + radius <= resolution.x + 0.01, "narrow window orb must remain within pillar")
		var atlas_rect := OrbBody.new().get_state_atlas_draw_rect(player, radius)
		# The accepted atlas has transparent padding. Check every imported cell's
		# actual alpha bounds, including a one-source-pixel filtering guard.
		for row in range(OrbBody.STATE_ATLAS_ROWS):
			for column in range(OrbBody.STATE_ATLAS_COLUMNS):
				var cell_rect := Rect2i(Vector2i(column, row) * OrbBody.STATE_ATLAS_CELL_SIZE, OrbBody.STATE_ATLAS_CELL_SIZE)
				var bounds := atlas_image.get_region(cell_rect).get_used_rect()
				var painted_right := atlas_rect.position.x + (float(bounds.end.x) + 1.0) * atlas_rect.size.x / float(OrbBody.STATE_ATLAS_CELL_SIZE.x)
				_expect(bounds.has_area() and painted_right <= resolution.x + 0.01, "painted atlas pixels must remain within the narrow pillar, state %d/%d" % [row, column])
		var screen_rect := Rect2(Vector2.ZERO, resolution)
		var avoidance: Dictionary = TouchControls.new().call("_get_pillar_hud_avoid_rects", screen_rect, {"field_height": 750.0}, Rect2(offset, game_size))
		var expected_avoidance := Rect2(player - Vector2(125, 125) * scale_value, Vector2(250, 250) * scale_value).intersection(screen_rect)
		_expect((avoidance.right as Rect2).is_equal_approx(expected_avoidance), "mobile touch avoidance must follow the clamped orb column")
		print("feedback23_a3_gap: resolution=%s gap=%f expected=%f" % [resolution, gap, expected_gap])
	var source := FileAccess.get_file_as_string("res://scripts/stages/common/lingpet_rail_card.gd")
	var start := source.find("func _draw_level_badge(")
	_expect(start >= 0, "production badge owner must exist")
	var end := source.find("\nstatic func ", start + 1)
	var badge := source.substr(start, end - start) if end >= 0 else source.substr(start)
	_expect(badge.count("draw_rect(badge_rect") == 1, "FB23-A2 star badge must not restore the blue outline")
	_expect(badge.contains("draw_rect(badge_rect") and badge.contains("draw_string"), "badge fill and star text must remain")
	if _failures.is_empty():
		print("feedback23_a_pillar_and_badge_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
