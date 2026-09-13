extends SceneTree

# FB25 E2 Vulkan capture: production overlay route (BattleSceneOverlayFrameController ->
# MythicItemRuntime -> Pandora runtime -> renderer -> chrome + E2 host) at 2020x1246,
# t = 0.6 / 0.8 / 1.2. Receipts: flare bbox strong-lit pixels, pearl sweep pixels outside
# the body rect (host-hidden diff with only the sweep layer visible) and host layer counts.
const Runtime := preload("res://scripts/items/mythic_item_runtime.gd")
const Catalog := preload("res://scripts/items/mythic_item_catalog.gd")
const Overlay := preload("res://scripts/core/battle_scene_overlay_frame_controller.gd")
const Modal := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const OUTPUT := "res://../docs/qa_evidence/fb25_e2_casket_open_fx_20260913"
const SIZE := Vector2i(2020, 1246)

class Surface extends Node2D:
	var runtime: Object
	var overlay := Overlay.new()
	var modal := Modal.new()
	var view := Vector2(760, 750)
	var background: Texture2D
	func module(key: String) -> Object:
		if key == "mythic_item_runtime":
			return runtime
		if key == "battle_scene_modal_gate_controller":
			return modal
		return null
	func _draw() -> void:
		draw_texture_rect(background, Rect2(Vector2.ZERO, view), false)
		overlay.draw(self, self, null, Callable(self, "module"), view)
	func request_battle_redraw() -> void:
		queue_redraw()

var failures: Array[String] = []
var receipts: Array[Dictionary] = []
var output := ""


func _init() -> void:
	call_deferred("run")


func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("FB25 E2 requires a real Vulkan window")
		quit(1)
		return
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	Pieces.prewarm()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	output = ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	var runtime := Runtime.new()
	var catalog := Catalog.new()
	var choices: Array = [{"name": "wall", "pandora_source": "active", "icon_path": "res://assets/sprites/items/wall_icon_hq_v1.png"}]
	for name in ["sensor", "ragnarok_hammer"]:
		var item: Dictionary = catalog.build_item_by_name(name)
		item["pandora_source"] = "passive" if name == "sensor" else "mythic"
		choices.append(item)
	var canvas := Surface.new()
	canvas.runtime = runtime
	canvas.background = Loader.load_texture("res://assets/sprites/stage1/stage1_center_background_python_v1.png")
	root.add_child(canvas)
	root.size = SIZE
	await process_frame
	canvas.view = Vector2(SIZE)
	runtime.start_pandora_legacy_selection(choices, canvas)
	var renderer: Object = runtime.pandora_legacy_selection_renderer
	var chrome: Object = renderer.chrome
	var deadline := Time.get_ticks_msec() + 30000
	# Same equipped-only lane as C's QA: force the equipped gate for the capture run.
	while (not chrome.prewarm_step(true) or not renderer.prewarm_open_fx_step(true, canvas)) and Time.get_ticks_msec() < deadline:
		await process_frame
	var host: Node2D = renderer.open_fx
	if not chrome.is_prewarmed() or host == null or not host.is_prewarmed():
		push_error("Missing approved C1 texture imports or E2 host prewarm")
		quit(1)
		return
	chrome.prepare_view(canvas.view)
	var state: Object = runtime.pandora_legacy_selection_state
	var body := Layout.body_rect(canvas.view)
	# Forward clock only: intermediate frames keep every jump under the skip threshold.
	for step: Dictionary in [{"t": 0.45, "capture": ""}, {"t": 0.6, "capture": "seam_light"}, {"t": 0.8, "capture": "open_burst"},
		{"t": 1.0, "capture": ""}, {"t": 1.2, "capture": "box_sparks"}]:
		state.timer_frames = float(step.t) * 60.0
		await render(canvas)
		if str(step.capture).is_empty():
			continue
		await record(canvas, host, chrome, body, float(step.t), str(step.capture))
	var file := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipts, "\t"))
	file.close()
	runtime.pandora_legacy_runtime.clear_selection(runtime)
	expect(not host.playing and host.active_layer_count() == 0, "clear retires the host")
	canvas.free()
	Language.set_test_locale_override("")
	for failure: String in failures:
		push_error(failure)
	print("fb25_e2_casket_visual_qa: %s captures=%d failures=%s" % ["ok" if failures.is_empty() else "FAILED", receipts.size(), str(failures)])
	quit(0 if failures.is_empty() else 1)


func render(canvas: Node2D) -> void:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw


func present() -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw


func lit_in(picture: Image, box: Rect2i, threshold: float) -> int:
	var lit := 0
	var clipped := box.intersection(Rect2i(Vector2i.ZERO, SIZE))
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var pixel := picture.get_pixel(x, y)
			if pixel.r + pixel.g + pixel.b > threshold:
				lit += 1
	return lit


func record(canvas: Node2D, host: Node2D, chrome: Object, body: Rect2, t: float, label: String) -> void:
	var prefix := "%dx%d_%s" % [SIZE.x, SIZE.y, label]
	var picture := root.get_texture().get_image()
	expect(picture.get_size() == SIZE, "actual window framebuffer " + prefix)
	expect(picture.save_png(OS.get_environment("FB25_E2_QA_RAW").path_join(prefix + ".png")) == OK, "preserve original " + prefix)
	expect(chrome.last_receipt.body == 1 and chrome.last_receipt.lid == 1, "C casket drawn under the E2 pass " + prefix)
	var receipt := {"capture": prefix, "time": t, "transient_layers": host.transient_layer_count(), "afterglow": host.afterglow.visible,
		"burst": host.burst_count, "pops": host.pop_count, "landings": host.landing_count, "body_rect": [body.position.x, body.position.y, body.size.x, body.size.y],
		"production_route": "BattleSceneOverlayFrameController -> MythicItemRuntime -> Pandora runtime -> renderer -> chrome + E2 host"}
	if label == "seam_light":
		expect(host.seam.visible and host.transient_layer_count() == 4, "seam light + 3 rays at 0.6 " + prefix)
		var seam_box := Rect2i(Rect2(host.seam.position - Vector2(body.size.x * 0.2, body.size.y * 0.06), Vector2(body.size.x * 0.4, body.size.y * 0.12)))
		receipt["seam_lit"] = lit_in(picture, seam_box, 1.9)
		expect(int(receipt.seam_lit) > 0, "seam band has lit warm pixels " + prefix)
	if label == "open_burst":
		expect(host.flare.visible and host.sweep.visible and host.gold.visible and host.dust.visible and host.burst_count == 1, "flare + sweep + gold + dust at 0.8 " + prefix)
		var half: Vector2 = Vector2(host.flare.texture.get_size()) * host.flare.scale * 0.25
		var flare_box := Rect2i(Rect2(host.flare.position - half, half * 2.0))
		receipt["flare_strong_lit"] = lit_in(picture, flare_box, 2.4)
		expect(int(receipt.flare_strong_lit) > 0, "flare bbox has strong-lit pixels " + prefix)
		# Pearl sweep clip: only the sweep layer visible vs host hidden -> zero changes outside the
		# body rect. No canvas redraw between the toggles, so the draw-pass sync cannot re-show layers.
		var hidden_nodes: Array = []
		for node: CanvasItem in [host.flare, host.gold, host.dust, host.seam, host.sparks, host.afterglow] + Array(host.rays):
			if node.visible:
				hidden_nodes.append(node)
				node.visible = false
		await present()
		var sweep_only := root.get_texture().get_image()
		host.visible = false
		await present()
		var without := root.get_texture().get_image()
		host.visible = true
		for node: CanvasItem in hidden_nodes:
			node.visible = true
		var outside := 0
		var inside := 0
		var body_i := Rect2i(body)
		for y in range(SIZE.y):
			for x in range(SIZE.x):
				if sweep_only.get_pixel(x, y) != without.get_pixel(x, y):
					if body_i.has_point(Vector2i(x, y)):
						inside += 1
					else:
						outside += 1
		receipt["sweep_changed_inside_body"] = inside
		receipt["sweep_changed_outside_body"] = outside
		expect(inside > 100 and outside == 0, "pearl sweep stays inside the body rect (%d inside / %d outside) %s" % [inside, outside, prefix])
		await render(canvas)
	if label == "box_sparks":
		expect(host.sparks.visible and host.pop_count == 3 and host.afterglow.visible, "box spark pops + afterglow at 1.2 " + prefix)
		receipt["opening_lit"] = lit_in(picture, Rect2i(Rect2(body.position + Vector2(body.size.x * 0.3, body.size.y * 0.1), Vector2(body.size.x * 0.4, body.size.y * 0.3))), 1.9)
		expect(int(receipt.opening_lit) > 0, "casket opening glows " + prefix)
	# Repository evidence keeps only the 50% PNG of the 2020x1246 capture.
	picture.resize(SIZE.x >> 1, SIZE.y >> 1, Image.INTERPOLATE_LANCZOS)
	var publish_path := output.path_join(prefix + ".png")
	expect(picture.save_png(publish_path) == OK, "save half-size evidence " + prefix)
	expect(FileAccess.get_file_as_bytes(publish_path).size() <= 1500000, "published PNG at most 1.5 MB " + prefix)
	receipts.append(receipt)
	print("FB25_E2_CAPTURE ", prefix, " layers=", host.transient_layer_count(), " burst=", host.burst_count, " pops=", host.pop_count)


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
