extends SceneTree

# FB25 E1 Vulkan capture: the production drawer, B fixture and the real flight host at
# 2020x1246. Middle frame = two flights in the air + one slot lit; end frame = host closed.
# Pixel receipts: lit pixels inside every live sprite bbox and a host-hidden frame diff.
const Fixture := preload("res://tests/support/fb25_b_floor_ember_fixture.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const OUTPUT := "res://../docs/qa_evidence/fb25_e1_rev1_20260913/after"
const SIZE := Vector2i(2020, 1246)

var failures: Array[String] = []
var receipts: Array[Dictionary] = []
var output := ""


func _init() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("FB25 E1 requires a real Vulkan window")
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
	if not OS.get_environment("FB25_E1_QA_OUTPUT").is_empty():
		output = OS.get_environment("FB25_E1_QA_OUTPUT")
	DirAccess.make_dir_recursive_absolute(output)
	var fixture := Fixture.new()
	fixture.prepare_visuals()
	var canvas := Fixture.SurfaceCanvas.new()
	canvas.fixture = fixture
	root.add_child(canvas)
	root.size = SIZE
	await process_frame
	canvas.view_size = Vector2(SIZE)
	var steps := 0
	while not canvas.battle.prewarm_floor_ember_charge_fx(canvas) and steps < 8:
		steps += 1
		await process_frame
	var host: Node2D = canvas.battle.get_floor_ember_charge_fx_host()
	expect(host != null and host.is_prewarmed() and host.get_parent() == canvas, "production drawer host warmed on the window canvas")
	fixture.configure(2)
	fixture.base.run.reveal_floor(2)
	fixture.start_transition()
	var fade: Object = fixture.flow.get("_transition_fade_state")
	var charge_start: float = fade.get_ember_charge_start_sec()
	var model: Dictionary = fixture.flow.get_floor_ember_charge_visual_model()
	# A travel frame first: the plaque badge receipt (E1 origin) comes from a real fullscreen draw.
	fixture.advance_until(charge_start - Tuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC - 0.5)
	await render(canvas)
	var renderer: Object = fixture.flow.get("_renderer")
	expect(int(renderer.last_floor_ember_badge_anchor.floor) == 2, "travel frame leaves the floor-2 badge receipt")
	# Lift: the paid badge is gone (B) and the E1 badge flame rises in its place.
	fixture.advance_until(charge_start + Tuning.EMBER_CHARGE_LEAD * 0.6)
	await render(canvas)
	expect(model.active and model.origin == Vector2(renderer.last_floor_ember_badge_anchor.center) and model.origin.y > 100.0, "E1 origin is the badge centre from the receipt")
	expect(host.playing and host.badge.visible and host.flight_count() == 0, "lift frame: badge flame only")
	await record(canvas, host, model, "charge_lift", true)
	# Middle: flight 0 has just landed (slot lit, halo pop), flights 1 and 2 are airborne.
	fixture.advance_until(charge_start + Tuning.EMBER_CHARGE_LEAD + Tuning.EMBER_CHARGE_FLIGHT + 0.06)
	await render(canvas)
	expect(model.active and model.hud_available and model.arrived == PackedByteArray([1, 0, 0]), "middle model: first arrival, HUD available")
	expect(host.playing and host.flight_count() == 2 and host.halo_count() == 1, "middle host: two flights + one arrival halo")
	await record(canvas, host, model, "charge_middle", true)
	# End: the segment closed and the host retired; every target slot is lit by the B row.
	fixture.advance_until(charge_start + Tuning.floor_ember_charge_duration(3) + 0.01)
	await render(canvas)
	expect(not model.active and not host.playing and host.active_layer_count() == 0, "end host closed")
	await record(canvas, host, model, "charge_end", false)
	# B rev2 full-row contract through the same production drawer. The baseline B
	# does not open this segment yet, so only the QA fixture supplies its new model.
	var full_origin: Vector2 = model.origin
	fixture.configure(2, 7)
	fixture.base.run.reveal_floor(2)
	fixture.start_transition()
	# Run the actual preview/grant boundary first (including badge removal), then
	# supply only the future active-zero presentation contract at that visible map.
	fixture.advance_until(charge_start - Tuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC - 0.5)
	await render(canvas)
	fixture.advance_until(charge_start)
	model = fixture.flow.get_floor_ember_charge_visual_model()
	model.active = true
	model.count = 0
	model.requested = 3
	model.clamped = true
	model.targets = PackedVector2Array()
	model.arrival_times = PackedFloat32Array()
	model.arrived = PackedByteArray()
	model.origin = full_origin
	model.elapsed_sec = 0.18
	await render(canvas)
	expect(host.playing and host.flight_count() == 0 and host.halo_count() == 0 and host.badge.visible and host.launch_glow.visible and host.swirl_active, "full row: production host lift/glow/swirl without flights")
	# Let the GPU emitter receive successive B clock samples before freezing capture.
	for step in range(4):
		model.elapsed_sec = 0.19 + float(step) * 0.01
		await render(canvas)
	await record(canvas, host, model, "charge_full", true)
	var file := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipts, "\t"))
	fixture.flow.get("_floor_ember_charge").clear()
	fixture.close()
	canvas.free()
	Language.set_test_locale_override("")
	for failure: String in failures:
		push_error(failure)
	print("fb25_e1_floor_ember_visual_qa: %s captures=%d failures=%s" % ["ok" if failures.is_empty() else "FAILED", receipts.size(), str(failures)])
	quit(0 if failures.is_empty() else 1)


func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw


func record(canvas: Node2D, host: Node2D, model: Dictionary, label: String, live: bool) -> void:
	var prefix := "%dx%d_%s" % [SIZE.x, SIZE.y, label]
	var picture := root.get_texture().get_image()
	var raw_path := OS.get_environment("FB25_E1_QA_RAW").path_join(prefix + ".png")
	expect(picture.get_size() == SIZE, "actual window framebuffer " + prefix)
	expect(picture.save_png(raw_path) == OK, "preserve original " + prefix)
	var boxes: Array = []
	var lit_total := 0
	var sprites: Array[Sprite2D] = [host.badge, host.launch_glow]
	for index in range(host.count):
		sprites.append(host.flames[index])
		sprites.append(host.halos[index])
	for sprite: Sprite2D in sprites:
		if not sprite.visible:
			continue
		var half: Vector2 = Vector2(sprite.texture.get_size().x / float(sprite.hframes), sprite.texture.get_size().y) * sprite.scale * 0.5
		var box := Rect2i(Rect2(sprite.position - half, half * 2.0)).intersection(Rect2i(Vector2i.ZERO, SIZE))
		var lit := 0
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				var pixel := picture.get_pixel(x, y)
				if pixel.r + pixel.g + pixel.b > 1.8 and pixel.b > 0.55:
					lit += 1
		lit_total += lit
		boxes.append({"sprite": sprite.name, "box": [box.position.x, box.position.y, box.size.x, box.size.y], "lit": lit})
		expect(lit > 0, "%s %s bbox has lit blue-white pixels" % [prefix, sprite.name])
	var visible_snapshot := host.visible
	host.visible = false
	await render(canvas)
	var hidden := root.get_texture().get_image()
	host.visible = visible_snapshot
	var changed := 0
	for y in range(SIZE.y):
		for x in range(SIZE.x):
			if picture.get_pixel(x, y) != hidden.get_pixel(x, y):
				changed += 1
	if live:
		expect(changed > 200, "%s host contributes visible pixels (changed=%d)" % [prefix, changed])
	else:
		# Time-driven HUD/map animation keeps two consecutive frames from being byte-identical,
		# so the closed state is sealed by the host itself plus lit slots at every target.
		expect(not host.visible and host.active_layer_count() == 0, "%s host closed" % prefix)
		for point: Vector2 in model.targets:
			var box := Rect2i(Rect2(point - Vector2(12, 12), Vector2(24, 24))).intersection(Rect2i(Vector2i.ZERO, SIZE))
			var lit := 0
			for y in range(box.position.y, box.end.y):
				for x in range(box.position.x, box.end.x):
					var pixel := picture.get_pixel(x, y)
					if pixel.r + pixel.g + pixel.b > 1.8 and pixel.b > 0.55:
						lit += 1
			expect(lit > 0, "%s target slot lit at %s" % [prefix, str(point)])
	# Repository evidence keeps only the 50% PNG of the 2020x1246 capture.
	picture.resize(SIZE.x >> 1, SIZE.y >> 1, Image.INTERPOLATE_LANCZOS)
	var publish_path := output.path_join(prefix + ".png")
	expect(picture.save_png(publish_path) == OK, "save half-size evidence " + prefix)
	expect(FileAccess.get_file_as_bytes(publish_path).size() <= 1500000, "published PNG at most 1.5 MB " + prefix)
	var targets: Array = []
	for point: Vector2 in model.targets:
		targets.append([point.x, point.y])
	receipts.append({"capture": prefix, "window": [root.size.x, root.size.y], "elapsed_sec": model.elapsed_sec,
		"active": model.active, "count": model.count, "arrived": Array(model.arrived), "hud_available": model.hud_available,
		"origin": [model.origin.x, model.origin.y], "targets": targets, "flights": host.flight_count(), "halos": host.halo_count(),
		"badge": host.badge.visible, "launch_glow": host.launch_glow.visible, "swirl": host.swirl_active,
		"raw_path": raw_path, "sprite_boxes": boxes, "lit_total": lit_total, "changed_vs_hidden": changed})
	print("FB25_E1_CAPTURE ", prefix, " flights=", host.flight_count(), " halos=", host.halo_count(), " lit=", lit_total, " changed=", changed)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
