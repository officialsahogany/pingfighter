extends SceneTree

const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const FlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const BattleDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const RunProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const OUTPUT := "res://../docs/qa_evidence/ember_top_bar_node_modal_20260912"

# The production flow, modal state, action execution and fullscreen renderer are
# used unchanged. The sole override removes title text for a pixel-mask capture.
class QaFlow:
	extends FlowOwner
	var omit_title := false
	func get_node_modal_view_model(view_size: Vector2 = Vector2(760, 750)) -> Dictionary:
		var model: Dictionary = super.get_node_modal_view_model(view_size)
		if omit_title:
			model["title"] = ""
		return model

class ScreenCanvas:
	extends Node2D
	var fixture: Object
	var flow: Object
	var board: Object
	var mini := Mini.new()
	var battle := BattleDrawer.new()
	var layout: Dictionary
	var view_size: Vector2
	var context := {"width": 760.0, "height": 750.0}
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, view_size), Color("11141a"))
		fixture.pillar.prepare_top_bar_currency(context, fixture.registry, layout.game_offset, layout.game_size)
		mini.draw(self, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		fixture.pillar._draw_gold_hud(self, context, fixture.registry, layout.game_offset, layout.game_size)
		# Exact production screen-space owner, after the pillar, on the same parent.
		battle._draw_tower_ascent_fullscreen_map(self, fixture.registry, view_size)

var failures: Array[String] = []
var receipts: Array[Dictionary] = []


func _init() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("real window and Vulkan rendering device required")
		quit(1)
		return
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	Pieces.prewarm()
	for path: String in [Paths.TOP_BAR_CHROME_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		expect(Loader.load_texture(path) != null, "authored HUD texture " + path)
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	var flow := QaFlow.new()
	expect(bool(flow.prewarm_campfire_presentation_assets().get("ready", false)), "approved campfire bundle")
	flow.prewarm_guardian_spring_presentation_assets()
	flow.prewarm_rpg_dialogue_chrome_assets()
	for kind: String in ["shop", "training", "fallen_monk", "guardian_spring", "rest"]:
		var resolution: Dictionary = flow._prewarm_noncombat_node_background(kind)
		expect(resolution.get("texture", null) is Texture2D, "production bitmap background " + kind)
	var fixture := Fixture.new(4, 3, 7)
	var board := Board.new()
	var hud := Hud.new()
	fixture.score.reset()
	fixture.ember.reset()
	fixture.registry.entries.merge({"tower_ascent_flow_owner": flow, "scoreboard_renderer": board,
		"stage1_pillar_ui_renderer": hud, "ember_run_hud_projection": RunProjection.new()}, true)
	flow.set("_run_state", fixture.run)
	flow.set("_active", true)
	flow.set("_active_registry", fixture.registry)
	flow.set("_node_modal_render_prewarm_complete", true)
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var screen := TextureRect.new()
	screen.texture = viewport.get_texture()
	screen.size = Vector2(root.size)
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(screen)
	var canvas := ScreenCanvas.new()
	canvas.fixture = fixture
	canvas.flow = flow
	canvas.board = board
	viewport.add_child(canvas)
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(760, 750), Vector2i(2560, 1440), Vector2i(3440, 1440)]:
		viewport.size = size
		canvas.view_size = Vector2(size)
		canvas.layout = Layout.new().build_game_layout(Vector2(size), 760, 750)
		for kind: String in ["rest", "shop", "training", "guardian_spring", "fallen_monk"]:
			fixture.run.ember_current = 4
			flow.set("_node_modal_kind", kind)
			flow.set("_retained_noncombat_background_kind", kind)
			flow.set("_current_node_id", "qa:" + kind + str(size))
			flow.set("_phase", flow.PHASE_NODE_MODAL)
			flow._open_node_modal()
			flow.set_node_modal_fade_progress_for_qa(1.0)
			var modal: Object = flow.get("_node_modal_state")
			if kind == "rest":
				modal.ignite_campfire()
				for step in range(12):
					modal.advance_campfire_presentation(1.0)
					modal.advance_campfire_intro_dialogue()
				expect(modal.is_campfire_choice_ready(), "campfire production menu reached")
			flow.omit_title = false
			board.set_top_mini_visible(canvas, true)
			await render(canvas)
			var host: Node2D = canvas.get_node("TopMiniScoreboardRetainedHost")
			expect(host.visible, "retained host visible " + kind)
			var prefix := "%dx%d_%s" % [size.x, size.y, kind]
			var full := viewport.get_texture().get_image()
			full.save_png(output.path_join(prefix + "_hud.png"))
			var before: int = host.redraw_request_count
			if kind == "rest":
				var result: Dictionary = flow.execute_node_action("rest:rest", "qa-heal-" + str(size))
				expect(bool(result.get("accepted", false)), "flow executes purification")
				await render(canvas)
				var healed := viewport.get_texture().get_image()
				healed.save_png(output.path_join(prefix + "_healed.png"))
				expect(fixture.run.get_ember() == 6 and host.redraw_request_count == before + 1, "live purification 4->6, one publication")
				print("NODE_MODAL_LIVE_HEAL size=%s before=4 after=%d redraw_delta=%d" % [size, fixture.run.get_ember(), host.redraw_request_count - before])
				fixture.run.ember_current = 4
			board.set_top_mini_visible(canvas, false)
			await render(canvas)
			var hidden := viewport.get_texture().get_image()
			hidden.save_png(output.path_join(prefix + "_no_hud.png"))
			flow.omit_title = true
			await render(canvas)
			var untitled := viewport.get_texture().get_image()
			untitled.save_png(output.path_join(prefix + "_no_title.png"))
			receipts.append({"prefix": prefix, "size": [size.x, size.y], "kind": kind,
				"player": 4, "boss": -1, "host_z_index": host.z_index,
				"host_parent": str(host.get_parent().get_path()), "currency_inside": bool(canvas.context.get("top_bar_currency_inside", false)) or size.x == 760,
				"title": str(modal.build_view_model(Vector2(size)).get("title", ""))})
			print("NODE_MODAL_CAPTURE ", prefix, " host_above_production_fullscreen_parent=true")
			flow.omit_title = false
	var report := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(receipts, "\t"))
	flow.set("_active_registry", null)
	fixture.registry.entries.erase("tower_ascent_flow_owner")
	flow.get("_node_modal_state").close()
	canvas.free()
	screen.free()
	viewport.free()
	Language.set_test_locale_override("")
	for failure: String in failures:
		push_error(failure)
	print("ember_top_bar_node_modal_visual_qa: %s captures=%d" % ["ok" if failures.is_empty() else "FAILED", receipts.size()])
	quit(0 if failures.is_empty() else 1)


func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
