extends SceneTree

const Fixture := preload("res://tests/support/ember_top_bar_noncombat_fixture.gd")
const Retained := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const OUTPUT := "res://../docs/qa_evidence/ember_top_bar_noncombat_20260913"

var failures: Array[String] = []
var receipts: Array[Dictionary] = []
var output := ""
var raw_output := ""

class QaCanvas:
	extends Fixture.SurfaceCanvas
	var perk_screen := false
	func _draw() -> void:
		super._draw()
		if perk_screen:
			fixture.reward_renderer.draw(self, fixture.runtime, fixture.catalog, view_size)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("real window and Vulkan device required")
		quit(1)
		return
	OS.unset_environment(Retained.ENABLE_ENV)
	Retained._enabled = null
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	Pieces.prewarm()
	for path: String in [Paths.TOP_BAR_CHROME_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		Loader.load_texture(path)
	output = ProjectSettings.globalize_path(OUTPUT)
	raw_output = OS.get_environment("F2_QA_RAW")
	DirAccess.make_dir_recursive_absolute(output)
	DirAccess.make_dir_recursive_absolute(raw_output)
	var fixture := Fixture.new()
	expect(fixture.graph_ready and fixture.flow.get_graph_nodes().size() > 25, "real route graph prepared")
	fixture.prepare_visuals()
	var viewport := SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var screen := TextureRect.new()
	screen.texture = viewport.get_texture()
	screen.size = Vector2(root.size)
	screen.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	root.add_child(screen)
	var canvas := QaCanvas.new()
	canvas.fixture = fixture
	canvas.battle = Fixture.BattleProbe.new()
	viewport.add_child(canvas)
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = size
		canvas.view_size = Vector2(size)
		for surface: String in ["reward", "overlay", "transition", "route"]:
			var prefix := "%dx%d_%s" % [size.x, size.y, surface]
			fixture.set_surface(surface)
			await render(canvas)
			var row := fixture.surface_receipt()
			expect(row.pillar_calls == 0 and row.late_calls == 1 and row.samples == 1 and row.top_bar_commands > 0, prefix + " single late band")
			var layout: Dictionary = fixture.board.get_top_bar_layout()
			var title_rect: Rect2 = fixture.reward_renderer.title_bounds if surface == "reward" else Rect2()
			save(viewport, prefix + "_hud")
			canvas.battle.disable_late_pass = true
			await render(canvas)
			save(viewport, prefix + "_no_band", false)
			canvas.battle.disable_late_pass = false
			if surface == "reward":
				fixture.reward_renderer.hide_title = true
				await render(canvas)
				save(viewport, prefix + "_no_title", false)
				fixture.reward_renderer.hide_title = false
			var board_rect: Rect2 = layout.get("board_rect", Rect2())
			var gap := title_rect.position.y - board_rect.end.y if surface == "reward" else 0.0
			expect(surface != "reward" or gap >= 0, prefix + " title clearance")
			receipts.append({"prefix": prefix, "surface": surface, "size": [size.x, size.y],
				"draw": row, "board_bbox": box(board_rect), "title_bbox": box(title_rect), "title_gap": gap})
			print("NONCOMBAT_CAPTURE ", prefix, " pillar=0 late=1 samples=1 title_gap=", gap)
	viewport.size = Vector2i(1920, 1080)
	canvas.view_size = Vector2(1920, 1080)
	fixture.set_surface("reward")
	await render(canvas)
	var before: int = int(fixture.base.run.export_economy().get("muhon", 0))
	fixture.reward._purchase(0, canvas.view_size)
	var after: int = int(fixture.base.run.export_economy().get("muhon", 0))
	expect(after == before - 2 and fixture.reward.purchase_absorption_effects.size() == 1, "real purchase commits once and starts flight")
	if not fixture.reward.purchase_absorption_effects.is_empty():
		for progress: float in [0.05, 0.55, 0.98]:
			fixture.reward.purchase_absorption_effects[0]["elapsed"] = progress * float(fixture.reward.purchase_absorption_effects[0].duration)
			await render(canvas)
			var model: Dictionary = fixture.reward.build_view_model(canvas.view_size)
			var effect: Dictionary = model.purchase_absorption_effects[0]
			var muhon: Rect2 = fixture.board.get_top_bar_layout().get("muhon_rect", Rect2())
			expect(muhon.has_point(effect.target_pos) and effect.destination_kind == "top_bar_muhon", "flight arrives at live plaque")
			var prefix := "purchase_%02d" % int(round(progress * 100))
			save(viewport, prefix)
			receipts.append({"prefix": prefix, "purchase_before": before, "purchase_after": after,
				"progress": progress, "target": [effect.target_pos.x, effect.target_pos.y], "muhon_bbox": box(muhon)})
	fixture.set_surface("reward")
	fixture.reward.active = false
	fixture.loot.active = false
	fixture.runtime.set("choice_active", true)
	fixture.runtime.set("current_choices", fixture.reward.choices.duplicate(true))
	fixture.runtime.set("animation_time", 1.0)
	canvas.perk_screen = true
	await render(canvas)
	save(viewport, "perk_choice_out_of_scope")
	expect(fixture.mini.calls == 0, "perk choice band remains hidden")
	var file := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipts, "\t"))
	fixture.close()
	canvas.free()
	screen.free()
	viewport.free()
	Language.set_test_locale_override("")
	for failure: String in failures: push_error(failure)
	print("ember_top_bar_noncombat_visual_qa: %s captures=%d" % ["ok" if failures.is_empty() else "FAILED", receipts.size()])
	quit(0 if failures.is_empty() else 1)

func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

func save(viewport: SubViewport, name: String, publish: bool = true) -> void:
	var full := viewport.get_texture().get_image()
	full.save_png(raw_output.path_join(name + ".png"))
	if publish:
		full.resize(full.get_width() / 2, full.get_height() / 2, Image.INTERPOLATE_LANCZOS)
		full.save_png(output.path_join(name + ".png"))

func box(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

func expect(condition: bool, message: String) -> void:
	if not condition: failures.append(message)
