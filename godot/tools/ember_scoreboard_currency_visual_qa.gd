extends SceneTree

const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const BoardRenderer := preload("res://scripts/hud/scoreboard_renderer.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const EmberCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const EmberPresentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ResultContent := preload("res://scripts/ui/stage_clear_result_scroll_content_draw_helper.gd")
const ResultShow := preload("res://scripts/core/stage_clear_result_show_state_data.gd")
const ResultContext := preload("res://scripts/core/stage_clear_result_runtime_context_handler.gd")
const Defeat := preload("res://scripts/core/defeat_settlement_screen.gd")

class QaCanvas:
	extends Node2D
	var fixture: Object
	var board_renderer := BoardRenderer.new()
	var mini := Mini.new()
	var hud := Hud.new()
	var layout: Dictionary
	var view_size: Vector2
	var mode := "board"
	var cold_icon := false
	var result_context: Dictionary = {}
	var settlement: Object = null
	func _draw() -> void:
		var offset: Vector2 = layout.game_offset
		var size: Vector2 = layout.game_size
		var sf: float = layout.render_scale
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.11, 0.12, 0.16))
		if mode == "result":
			var content_rect := Rect2(offset + Vector2(30, 35) * sf, Vector2(700, 670) * sf)
			draw_rect(content_rect.grow(12 * sf), Color(0.90, 0.83, 0.67))
			ResultContent.draw_scroll_contents(self, ThemeDB.fallback_font, content_rect, sf, 1.0, result_context)
			return
		if mode == "settlement":
			settlement.draw(self, null, fixture.registry, view_size)
			return
		draw_rect(Rect2(offset, size), Color(0.045, 0.065, 0.085))
		draw_line(offset + Vector2(0, size.y * 0.5), offset + Vector2(size.x, size.y * 0.5), Color(0.4, 0.5, 0.6, 0.2))
		fixture.registry.entries["scoreboard_renderer"] = board_renderer
		fixture.registry.entries["stage1_pillar_ui_renderer"] = hud
		if mode == "board":
			draw_set_transform(offset, 0, Vector2.ONE * sf)
			board_renderer.overlay_renderer.draw(self, fixture.board, 760, 750, 7, 0.25, {"current_stage": 1, "selected_character_type": "smasher"})
			draw_set_transform(Vector2.ZERO)
		mini.draw(self, {"width": 760.0}, fixture.registry, {"scoreboard_state": fixture.board}, offset, size, 0.0)
		if cold_icon:
			var context: Dictionary = fixture.hud_context()
			context.ember_icon_cache = null
			hud.draw_gold_hud(self, offset, size, context)
		else:
			fixture.pillar._draw_gold_hud(self, {"height": 750.0}, fixture.registry, offset, size)
		if fixture.score.is_last_ember_both():
			draw_set_transform(offset, 0, Vector2.ONE * sf)
			var states := {"ember_run_life_state": fixture.ember, "round_state": fixture.round_state}
			EmberPresentation.draw_overlay(self, 760, 750, {}, states, 40000)
			EmberPresentation.draw_overlay(self, 760, 750, {}, states, 40400)
			draw_set_transform(Vector2.ZERO)

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("windowed Vulkan required")
		quit(1)
		return
	var output := ProjectSettings.globalize_path("res://../docs/qa_evidence/ember_batch3_20260909/captures")
	DirAccess.make_dir_recursive_absolute(output)
	var size := Vector2(get_root().size)
	# The fixture owns framebuffer coordinates, matching the production layout's
	# view size. Do not apply project.godot's 2020-wide stretch a second time.
	get_root().content_scale_size = Vector2i(size)
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var viewport_layout := Layout.new().build_game_layout(size, 760, 750)
	# All texture preparation is before the first visible test frame.
	EmberCache.prewarm()
	for path: String in [Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH,
		Paths.SCOREBOARD_OVERLAY_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		if Loader.load_texture(path) == null:
			push_error("missing QA texture " + path)
			quit(1)
			return
	var captured := 0
	for case_name: String in ["start_7_3", "loss_6_3", "win_6_2", "last_1_1", "currency_three", "double_12", "legacy_off", "cold_icon", "result_3_0", "settlement_0_3"]:
		var fixture := Fixture.new()
		match case_name:
			"loss_6_3":
				fixture.score_for("boss")
			"win_6_2", "currency_three", "cold_icon":
				fixture.score_for("boss")
				fixture.score_for("player")
			"last_1_1":
				fixture = Fixture.new(1, 1)
			"double_12":
				fixture = Fixture.new(12, 8, 12)
			"legacy_off":
				fixture = Fixture.new(7, 3, 9, false)
				fixture.score_for("player")
			"result_3_0":
				for loss in range(4):
					fixture.score_for("boss")
				for win in range(3):
					fixture.score_for("player")
			"settlement_0_3":
				fixture = Fixture.new(1, 3)
				fixture.score_for("boss")
		fixture.board.timer = 0.8
		fixture.ember.battle_started_msec = 0
		fixture.ember.first_battle_intro = false
		var canvas := QaCanvas.new()
		canvas.fixture = fixture
		canvas.layout = viewport_layout
		canvas.view_size = size
		canvas.mode = "currency" if case_name in ["currency_three", "cold_icon"] else "board"
		canvas.cold_icon = case_name == "cold_icon"
		if case_name == "result_3_0":
			var shown := ResultShow.build_show_state(null, fixture.registry, Callable(), Callable(), {}, null, ResultContext.new(), null, null, null, null)
			canvas.mode = "result"
			canvas.result_context = {"current_stage": 1, "player_score": shown.player_score,
				"boss_score": shown.boss_score, "stage_reward_snapshot": shown.last_stage_reward_snapshot}
		elif case_name == "settlement_0_3":
			canvas.mode = "settlement"
			canvas.settlement = Defeat.new()
			canvas.settlement.show(null, fixture.registry, Callable())
		EmberPresentation.clear()
		get_root().add_child(canvas)
		canvas.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var image := get_root().get_texture().get_image()
		var path := output.path_join("%s_%dx%d.png" % [case_name, int(size.x), int(size.y)])
		if image.get_size() != Vector2i(size) or image.save_png(path) != OK:
			push_error("capture size/save failure")
			quit(1)
			return
		print("EMBER_BATCH3_CAPTURE %s display=%d:%d" % [path, fixture.board.get_player_display_points(), fixture.board.get_boss_display_points()])
		get_root().remove_child(canvas)
		canvas.queue_free()
		await process_frame
		captured += 1
	print("ember_scoreboard_currency_visual_qa: ok captures=%d resolution=%dx%d" % [captured, int(size.x), int(size.y)])
	quit(0)
