extends SceneTree

const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Atlas := preload("res://scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd")
const ScorePanel := preload("res://scripts/hud/scoreboard_overlay_score_panel_renderer.gd")
const MiniNormal := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")
const Result := preload("res://scripts/core/stage_clear_result_runtime_context_data.gd")
const Defeat := preload("res://scripts/core/defeat_settlement_screen.gd")
const Display := preload("res://scripts/hud/ember_score_display.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const MiniRenderer := preload("res://scripts/hud/scoreboard_top_mini_renderer.gd")
class CurrencySpy:
	extends Hud
	var calls: Array[String] = []
	func _draw_gold_hud(_canvas: CanvasItem, _offset: Vector2, _size: Vector2, _context: Dictionary) -> void:
		calls.append("gold")
	func _draw_muhon_hud(_canvas: CanvasItem, _offset: Vector2, _size: Vector2, _context: Dictionary) -> void:
		calls.append("muhon")
	func _draw_ember_hud(_canvas: CanvasItem, _offset: Vector2, _size: Vector2, _context: Dictionary) -> void:
		calls.append("ember")

var failures: Array[String] = []
var checks := 0

class MiniSpy:
	extends RefCounted
	var scores := Vector2i.ZERO
	var overtime := false
	func draw_top_mini(_canvas: Node2D, _offset: Vector2, _size: Vector2, _width: float, player: int, boss: int, deuce: bool, _timer: float, _duration: float, _time: float, _quality: float, _stakes: Dictionary, _visible: bool) -> void:
		scores = Vector2i(player, boss)
		overtime = deuce

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var fixture := Fixture.new()
	_verify_values(fixture, Vector2i(7, 3))
	fixture.score_for("boss")
	_verify_values(fixture, Vector2i(6, 3))
	fixture.score_for("player")
	_verify_values(fixture, Vector2i(6, 2))
	fixture.run.apply_ember_delta(1, "fixture_live_recovery")
	fixture.ember.sync()
	_verify_values(fixture, Vector2i(7, 2))
	_expect(fixture.board.get_player_points() == 1 and fixture.board.get_boss_points() == 1, "raw score consumers unchanged")
	var terminal := Fixture.new(7, 3)
	for loss in range(4):
		terminal.score_for("boss")
	for win in range(3):
		terminal.score_for("player")
	_verify_values(terminal, Vector2i(3, 0))
	_expect(terminal.board.is_match_won(), "3:4 raw score is still player victory")
	var result := Result.get_score_snapshot(terminal.registry)
	_expect(result.player_score == 3 and result.boss_score == 4, "result rating keeps raw scores")
	_expect(result.display_player_score == 3 and result.display_boss_score == 0, "result visible score is remaining life")
	var runtime_context := preload("res://scripts/core/stage_clear_result_runtime_context_handler.gd").new()
	var shown: Dictionary = preload("res://scripts/core/stage_clear_result_show_state_data.gd").build_show_state(
		null, terminal.registry, Callable(), Callable(), {}, null, runtime_context, null, null, null, null)
	_expect(shown.shown and shown.player_score == 3 and shown.boss_score == 4, "result show-state preserves rating inputs")
	_expect(shown.last_stage_reward_snapshot.display_player_score == 3 and shown.last_stage_reward_snapshot.display_boss_score == 0, "result show-state forwards display to scene snapshot")
	var defeat := Defeat.new()
	var lost := Fixture.new(1, 3)
	lost.score_for("boss")
	var settled: Dictionary = defeat._get_score_snapshot(lost.registry)
	_expect(settled.player == 0 and settled.boss == 3 and lost.board.is_player_defeated(), "settlement score is 0:3")
	for values: Vector2i in [Vector2i(1, 3), Vector2i(3, 1), Vector2i(1, 1), Vector2i(12, 8)]:
		var stakes_fixture := Fixture.new(values.x, values.y, 12)
		var stakes := Mini.new()._build_stakes(stakes_fixture.score, stakes_fixture.ember)
		_expect(stakes.player_can_win == (values.y == 1) and stakes.boss_can_win == (values.x == 1), "remaining-one emphasis %s" % values)
		_verify_values(stakes_fixture, values)
	_verify_layout(fixture)
	_verify_legacy()
	_verify_digit_width()
	if failures.is_empty():
		print("ember_scoreboard_currency_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure in failures:
			push_error("EMBER_BATCH3_RED " + failure)
		quit(1)

func _verify_values(fixture: Object, expected: Vector2i) -> void:
	var spy := MiniSpy.new()
	fixture.registry.entries["scoreboard_renderer"] = spy
	for frame in range(3):
		fixture.ember.sync()
		_expect(Vector2i(fixture.board.get_player_display_points(), fixture.board.get_boss_display_points()) == expected, "board projection frame %d %s" % [frame, expected])
		Mini.new().draw(null, {}, fixture.registry, {"scoreboard_state": fixture.board}, Vector2(200, 60), Vector2(760, 750), 0.0)
		_expect(spy.scores == expected, "production mini projection %s" % expected)
		_expect(spy.overtime == fixture.score.is_last_ember_both(), "last ember banner trigger retained")
		var hud: Dictionary = fixture.hud_context()
		_expect(not hud.has("ember_hud_visible") and not hud.has("ember_hud_current"), "Ember mode has no currency HUD life projection")
	print("EMBER_BATCH3_FORWARD values=%s" % expected)

func _verify_layout(fixture: Object) -> void:
	var hud := Hud.new()
	for offset: Vector2 in [Vector2.ZERO, Vector2(190, 40), Vector2(378, 0)]:
		for width in [320.0, 760.0, 1263.0]:
			var context: Dictionary = fixture.hud_context()
			var layout := hud.build_currency_hud_layout(offset, Vector2(width, 750), context)
			var gold: Rect2 = layout.gold_rect
			var muhon: Rect2 = layout.muhon_rect
			var ember: Rect2 = layout.get("ember_rect", Rect2())
			_expect(not ember.has_area() and not layout.has("ember_rect"), "Ember mode has no third currency cell %s/%s" % [offset, width])
			_expect(gold.end.x <= muhon.position.x, "gold and muhon do not overlap")
			_expect(layout.pair_fits and gold.position.x >= 0.0 and muhon.end.x <= offset.x + width, "both currency cells fit offset=%s width=%s gold=%s muhon=%s fits=%s" % [offset, width, gold, muhon, layout.pair_fits])
	# Stale callers cannot restore the removed Ember rendering path.
	var stale: Dictionary = fixture.hud_context()
	stale.merge({"ember_hud_visible": true, "ember_hud_current": 7, "ember_hud_max": 9}, true)
	var spy := CurrencySpy.new()
	spy.draw_gold_hud(null, Vector2.ZERO, Vector2(760, 750), stale)
	_expect(spy.calls == ["gold", "muhon"], "Ember mode currency dispatch excludes _draw_ember_hud")
	_expect(not hud.has_method("_draw_ember_hud") and not fixture.pillar.has_method("_build_ember_hud_context"), "removed Ember presentation owners stay absent")
	print("EMBER_BATCH4_FORWARD hud=two-cells ember_dispatch=0")


func _verify_legacy() -> void:
	var fixture := Fixture.new(7, 3, 9, false)
	fixture.score_for("player")
	_expect(fixture.board.get_player_display_points() == 1 and fixture.board.get_boss_display_points() == 0, "legacy cumulative display")
	_expect(Display.cached_projection(fixture.registry) == null and not fixture.hud_context().has("ember_hud_visible"), "all modes have no ember currency cell")
	var hud := Hud.new()
	var context: Dictionary = fixture.hud_context()
	var legacy := hud.build_currency_hud_layout(Vector2(250, 40), Vector2(760, 750), context)
	context.ember_hud_visible = false
	_expect(var_to_bytes(legacy) == var_to_bytes(hud.build_currency_hud_layout(Vector2(250, 40), Vector2(760, 750), context)), "flag off layout byte identity")
	for tied in range(6, 10):
		fixture.score.force_score(tied, tied)
		fixture.board.start(tied, tied, false, "", 7, true, fixture.score.deuce_goal)
		_expect(fixture.board.get_player_display_points() == tied and fixture.board.get_deuce_goal() == mini(10, tied + 2), "legacy deuce ladder %d" % tied)
	fixture.board.reset()
	_expect(fixture.board.get_player_display_points() == 0, "reset clears projection binding")

func _verify_digit_width() -> void:
	var atlas := Atlas.new()
	var panel := ScorePanel.new()
	var mini := MiniNormal.new()
	for resolution: Vector2 in [Vector2(760, 750), Vector2(2020, 1246)]:
		var view := ViewLayout.new().build_game_layout(resolution, 760, 750)
		var scale_factor: float = view.render_scale
		var board_rect := Rect2(Vector2.ZERO, Overlay.new()._resolve_scroll_board_size(760, 750))
		var field: Rect2 = panel._get_score_field_rect(board_rect, false)
		var box_height: float = minf(maxf(30.0, floorf(41.0 * scale_factor)), view.game_offset.y * 0.86)
		var mini_fields: Dictionary = mini._get_score_layout(Rect2(0, 0, box_height * MiniRenderer.BOARD_ASPECT, box_height), scale_factor)
		for surface: String in ["overlay", "mini"]:
			var layout := panel.build_score_number_layout(field, 12) if surface == "overlay" else atlas.build_number_layout(mini_fields.player_rect, 12)
			var pixel_scale: float = scale_factor if surface == "overlay" else 1.0
			_expect(layout.content_rects.size() == 2 and layout.total_width <= layout.max_width + 0.01, "12 fits both score fields")
			print("EMBER_BATCH3_WIDTH resolution=%dx%d surface=%s number_px=%.3f limit_px=%.3f" % [int(resolution.x), int(resolution.y), surface, layout.total_width * pixel_scale, layout.max_width * pixel_scale])

func _expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)
