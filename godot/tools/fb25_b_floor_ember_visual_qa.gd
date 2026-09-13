extends SceneTree

const Fixture := preload("res://tests/support/fb25_b_floor_ember_fixture.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const HudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const OUTPUT := "res://../docs/qa_evidence/fb25_b_floor_ember_20260913"

var failures: Array[String] = []
var receipts: Array[Dictionary] = []
var output := ""
var zero_receipts: Array[Dictionary] = []


func _init() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("FB25 B requires a real Vulkan window")
		quit(1)
		return
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	Pieces.prewarm()
	for path: String in [Paths.TOP_BAR_CHROME_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH, Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		Loader.load_texture(path)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	output = ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	var fixture := Fixture.new()
	fixture.prepare_visuals()
	var canvas := Fixture.SurfaceCanvas.new()
	canvas.fixture = fixture
	root.add_child(canvas)
	for size: Vector2i in [Vector2i(2020, 1246), Vector2i(3840, 2160)]:
		root.size = size
		await process_frame
		canvas.view_size = Vector2(size)
		fixture.configure(1)
		fixture.base.run.reveal_floor(2)
		fixture.start_transition()
		var fade: Object = fixture.flow.get("_transition_fade_state")
		var charge_start: float = fade.get_ember_charge_start_sec()
		fixture.advance_until(charge_start - 0.30)
		await render(canvas)
		record(fixture, size, "preview_plus2", 2)
		await verify_badge_pixels(fixture, canvas, size, "preview_plus2")
		fixture.configure(2)
		fixture.base.run.reveal_floor(2)
		fixture.start_transition()
		fixture.advance_until(charge_start - 0.30)
		await render(canvas)
		record(fixture, size, "preview_plus3", 3)
		await verify_badge_pixels(fixture, canvas, size, "preview_plus3")
		fixture.advance_until(charge_start + 0.75)
		await render(canvas)
		record(fixture, size, "charge_middle", 0)
		var charge: Dictionary = fixture.flow.get_floor_ember_charge_visual_model()
		expect(charge.active and charge.hud_available and charge.arrived == PackedByteArray([1, 0, 0]), "middle actual HUD receipt " + str(size))
		var projection: Object = HudProjection.cached_projection(fixture.base.registry)
		expect(projection.player_current == 2 and fixture.base.run.get_ember() == 4, "middle visible/economy balance " + str(size))
		var row: Dictionary = Row.last_player_layout
		var adjacent: Vector2 = row.anchor + Vector2(-(projection.floor_charge_from + 0.5) * float(row.pitch), 0.0)
		expect(charge.targets[0].is_equal_approx(adjacent) and charge.targets[0].x > charge.targets[1].x
			and charge.targets[1].x > charge.targets[2].x, "actual HUD targets start adjacent and continue outward " + str(size))
		fixture.advance_until(charge_start + Fixture.Tuning.floor_ember_charge_duration(3))
		await render(canvas)
		record(fixture, size, "charge_end", 0)
		expect(projection.display_hold.player_current_override == -1 and projection.player_current == 4, "end full row " + str(size))
		await verify_zero_count_baseline(fixture, canvas, size)
	var file := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipts, "\t"))
	var zero_file := FileAccess.open(output.path_join("zero_count_pixel_receipts.json"), FileAccess.WRITE)
	zero_file.store_string(JSON.stringify(zero_receipts, "\t"))
	fixture.close()
	canvas.free()
	Language.set_test_locale_override("")
	for failure: String in failures:
		push_error(failure)
	print("fb25_b_floor_ember_visual_qa: %s captures=%d failures=%s" % ["ok" if failures.is_empty() else "FAILED", receipts.size(), str(failures)])
	quit(0 if failures.is_empty() else 1)


func verify_badge_pixels(fixture: Object, canvas: Node2D, size: Vector2i, label: String) -> void:
	var renderer: Object = fixture.flow.get("_renderer")
	var plaque: Rect2 = renderer.last_floor_ember_badge_anchor.plaque_rect
	var region := Rect2i(plaque.grow(plaque.size.y * 0.2)).intersection(Rect2i(Vector2i.ZERO, size))
	var with_badge := root.get_texture().get_image().get_region(region)
	fixture.base.run.ember_floor_grant_history.append(2)
	await render(canvas)
	var hidden := root.get_texture().get_image()
	hidden.save_png(OS.get_environment("FB25_B_QA_RAW").path_join("%dx%d_%s_no_badge.png" % [size.x, size.y, label]))
	var without_badge := hidden.get_region(region)
	var changed := 0
	for y in range(region.size.y):
		for x in range(region.size.x):
			if with_badge.get_pixel(x, y) != without_badge.get_pixel(x, y):
				changed += 1
	expect(changed > 100, "badge has actual visible pixels " + str(size) + label)
	receipts.back()["badge_changed_pixels"] = changed
	fixture.base.run.ember_floor_grant_history.erase(2)
	await render(canvas)


func verify_zero_count_baseline(fixture: Object, canvas: Node2D, size: Vector2i) -> void:
	fixture.configure(0, 7)
	fixture.base.run.reveal_floor(2)
	fixture.start_transition()
	fixture.base.run.ember_floor_grant_history.append(2)
	var candidate: Object = fixture.flow.get("_transition_fade_state")
	candidate.begin_map_transition(0)
	var original: Object = load(OS.get_environment("FB25_B_BASELINE_FADE")).new()
	original.begin_map_transition()
	expect(is_equal_approx(candidate.get_map_transition_duration_sec(), original.get_map_transition_duration_sec()), "zero duration against immutable F2")
	for progress: float in [0.0, 0.1, 0.3, 0.55, 0.86, 0.95, 1.0]:
		candidate.set_map_transition_progress_for_qa(progress)
		original.set_map_transition_progress_for_qa(progress)
		var current_model: Dictionary = candidate.get_map_transition_visual_model()
		current_model.erase("charge_progress")
		expect(current_model == original.get_map_transition_visual_model(), "zero visual fields against F2 " + str(progress))
		fixture.flow.set("_transition_fade_state", candidate)
		await render(canvas)
		var current_bytes := root.get_texture().get_image().get_data()
		fixture.flow.set("_transition_fade_state", original)
		await render(canvas)
		var baseline_bytes := root.get_texture().get_image().get_data()
		var equal := current_bytes == baseline_bytes
		expect(equal, "zero full framebuffer against F2 " + str(size) + " " + str(progress))
		zero_receipts.append({"size": [size.x, size.y], "progress": progress,
			"segment": current_model.segment, "duration": candidate.get_map_transition_duration_sec(), "pixels_equal": equal})
	fixture.flow.set("_transition_fade_state", candidate)


func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw


func record(fixture: Object, size: Vector2i, label: String, amount: int) -> void:
	var renderer: Object = fixture.flow.get("_renderer")
	var anchor: Dictionary = renderer.last_floor_ember_badge_anchor
	var model: Dictionary = renderer.get("_last_fullscreen_model")
	var prefix := "%dx%d_%s" % [size.x, size.y, label]
	var picture := root.get_texture().get_image()
	expect(picture.get_size() == size, "actual window framebuffer " + prefix)
	expect(root.get_visible_rect().size == Vector2(size), "screen coordinates match framebuffer " + prefix)
	var hud: Dictionary = fixture.surface_receipt()
	expect(hud.late_calls == 1 and hud.pillar_calls == 0 and hud.top_bar_commands > 0, "production top bar over map " + prefix)
	expect(picture.save_png(OS.get_environment("FB25_B_QA_RAW").path_join(prefix + ".png")) == OK, "preserve original " + prefix)
	# Keep full-resolution framebuffers in the ignored raw area. The repository
	# carries only 50% versions of the 2020x1246 captures, never the 4K originals.
	if size == Vector2i(2020, 1246):
		picture.resize(size.x >> 1, size.y >> 1, Image.INTERPOLATE_LANCZOS)
		var publish_path := output.path_join(prefix + ".png")
		expect(picture.save_png(publish_path) == OK, "save half-size evidence " + prefix)
		expect(FileAccess.get_file_as_bytes(publish_path).size() <= 1500000, "published PNG at most 1.5 MB " + prefix)
	if amount > 0:
		expect(int(anchor.floor) == 2 and int(model.floor_ember_preview.amount) == amount, "real fullscreen plaque receipt " + prefix)
	else:
		expect(int(anchor.floor) == 0, "paid badge absent " + prefix)
	var charge: Dictionary = fixture.flow.get_floor_ember_charge_visual_model()
	var targets: Array = []
	for point: Vector2 in charge.targets:
		targets.append([point.x, point.y])
	receipts.append({"capture": prefix, "window": [root.size.x, root.size.y],
		"floor": anchor.floor, "badge_center": [anchor.center.x, anchor.center.y],
		"plaque_rect": box(anchor.plaque_rect), "hud_draw": fixture.surface_receipt(),
		"charge_active": charge.active, "count": charge.count, "elapsed_sec": charge.elapsed_sec,
		"origin": [charge.origin.x, charge.origin.y], "targets": targets,
		"arrival_times": Array(charge.arrival_times), "arrived": Array(charge.arrived),
		"hud_available": charge.hud_available, "economy": fixture.base.run.get_ember()})
	print("FB25_B_CAPTURE ", prefix, " floor=", anchor.floor, " charge=", charge.active, " arrived=", charge.arrived)


func box(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
