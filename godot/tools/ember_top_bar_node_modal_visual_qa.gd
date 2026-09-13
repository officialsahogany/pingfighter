extends SceneTree

const Fixture := preload("res://tests/support/ember_top_bar_over_surface_fixture.gd")
const Retained := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Tooltip := preload("res://scripts/hud/ember_top_bar_currency_tooltip.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const OUTPUT := "res://../docs/qa_evidence/ember_top_bar_node_modal_20260913"

var failures: Array[String] = []
var receipts: Array[Dictionary] = []


func _init() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("real window and Vulkan rendering device required")
		quit(1)
		return
	# Product-default leg, not a standalone retained child above the parent.
	OS.unset_environment(Retained.ENABLE_ENV)
	Retained._enabled = null
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	Pieces.prewarm()
	for path: String in [Paths.TOP_BAR_CHROME_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		expect(Loader.load_texture(path) != null, "authored HUD texture " + path)
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	var fixture := Fixture.new()
	var flow: Object = fixture.flow
	var board: Object = fixture.board
	expect(bool(flow.prewarm_campfire_presentation_assets().get("ready", false)), "approved campfire bundle")
	flow.prewarm_guardian_spring_presentation_assets()
	flow.prewarm_rpg_dialogue_chrome_assets()
	for kind: String in ["shop", "training", "fallen_monk", "guardian_spring", "rest"]:
		var resolution: Dictionary = flow._prewarm_noncombat_node_background(kind)
		expect(resolution.get("texture", null) is Texture2D, "production bitmap background " + kind)
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var screen := TextureRect.new()
	screen.texture = viewport.get_texture()
	screen.size = Vector2(root.size)
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(screen)
	var canvas := Fixture.ScreenCanvas.new()
	canvas.fixture = fixture
	viewport.add_child(canvas)
	expect(Retained.prepare(canvas) == null, "default unset uses no retained host")
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(760, 750), Vector2i(2560, 1440), Vector2i(3440, 1440)]:
		viewport.size = size
		canvas.view_size = Vector2(size)
		for kind: String in ["rest", "shop", "training", "guardian_spring", "fallen_monk"]:
			var prefix := "%dx%d_%s" % [size.x, size.y, kind]
			fixture.open_modal(kind, 1.0, "qa:" + prefix)
			var modal: Object = flow.get("_node_modal_state")
			if kind == "rest":
				expect(modal.is_campfire_choice_ready(), "campfire production menu reached")
			flow.omit_title = false
			board.set_top_mini_visible(canvas, true)
			await render(canvas)
			var draw_receipt: Dictionary = fixture.trace.receipt()
			expect(draw_receipt.pillar_calls == 0 and draw_receipt.late_calls == 1 and draw_receipt.samples == 1
				and draw_receipt.top_bar_commands > 0, "single production post-surface band " + kind)
			expect(canvas.get_node_or_null("TopMiniScoreboardRetainedHost") == null, "no z-order child " + kind)
			var full := viewport.get_texture().get_image()
			full.save_png(output.path_join(prefix + "_hud.png"))
			if kind == "rest":
				var result: Dictionary = flow.execute_node_action("rest:rest", "qa-heal-" + str(size))
				expect(bool(result.get("accepted", false)), "flow executes purification")
				await render(canvas)
				var healed := viewport.get_texture().get_image()
				healed.save_png(output.path_join(prefix + "_healed.png"))
				expect(fixture.base.run.get_ember() == 6 and fixture.trace.late_calls == 1, "live purification 4->6, one band per frame")
				print("NODE_MODAL_LIVE_HEAL size=%s before=4 after=%d band_calls=%d" % [size, fixture.base.run.get_ember(), fixture.trace.late_calls])
				fixture.base.run.ember_current = 4
			board.set_top_mini_visible(canvas, false)
			await render(canvas)
			var hidden := viewport.get_texture().get_image()
			hidden.save_png(output.path_join(prefix + "_no_hud.png"))
			flow.omit_title = true
			await render(canvas)
			var untitled := viewport.get_texture().get_image()
			untitled.save_png(output.path_join(prefix + "_no_title.png"))
			receipts.append({"prefix": prefix, "size": [size.x, size.y], "kind": kind,
				"player": 4, "boss": -1, "retained_env": "unset", "draw_receipt": draw_receipt,
				"currency_inside": bool(fixture.pillar.last_context.get("top_bar_currency_inside", false)) or size.x == 760,
				"title": str(modal.build_view_model(Vector2(size)).get("title", ""))})
			print("NODE_MODAL_CAPTURE ", prefix, " production_battle_draw=true retained_env=unset pillar=0 late=1 samples=1")
			flow.omit_title = false
			# Tooltip pixel capture uses this frame's late receipt on the same
			# production canvas; the analyzer compares it against the no-hover HUD.
			board.set_top_mini_visible(canvas, true)
			await render(canvas)
			board.debug_map_hint_pointer_override = board.get_top_bar_tooltip_hit_rect(Tooltip.KIND_GOLD).get_center()
			await render(canvas)
			expect(fixture.trace.early_tooltip_calls == 0 and board.overlay_calls == 1 and board.tooltip_panels == 1,
				"one tooltip above modal " + prefix)
			viewport.get_texture().get_image().save_png(output.path_join(prefix + "_tooltip.png"))
			board.debug_map_hint_pointer_override = Vector2(-1000, -1000)
	var report := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(receipts, "\t"))
	fixture.close()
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
