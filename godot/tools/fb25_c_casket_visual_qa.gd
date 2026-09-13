extends SceneTree

const Runtime := preload("res://scripts/items/mythic_item_runtime.gd")
const Catalog := preload("res://scripts/items/mythic_item_catalog.gd")
const Overlay := preload("res://scripts/core/battle_scene_overlay_frame_controller.gd")
const Modal := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const TopBar := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const OUTPUT := "res://../docs/qa_evidence/fb25_c_forbidden_casket_20260913"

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

func _init() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("FB25 C requires a real Vulkan window")
		quit(1)
		return
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var runtime := Runtime.new()
	var catalog := Catalog.new()
	var choices: Array = [{"name": "wall", "pandora_source": "active", "icon_path": "res://assets/sprites/items/wall_icon_hq_v1.png"}]
	for name in ["sensor", "ragnarok_hammer"]:
		var item: Dictionary = catalog.build_item_by_name(name)
		item["pandora_source"] = "passive" if name == "sensor" else "mythic"
		choices.append(item)
	runtime.start_pandora_legacy_selection(choices)
	var chrome: Object = runtime.pandora_legacy_selection_renderer.chrome
	var deadline := Time.get_ticks_msec() + 30000
	while not chrome.prewarm_step(true) and Time.get_ticks_msec() < deadline:
		await process_frame
	if not chrome.is_prewarmed():
		push_error("Missing approved C1 texture imports")
		quit(1)
		return
	var canvas := Surface.new()
	canvas.runtime = runtime
	canvas.background = Loader.load_texture("res://assets/sprites/stage1/stage1_center_background_python_v1.png")
	root.add_child(canvas)
	var receipts: Array = []
	var output := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output)
	for size: Vector2i in [Vector2i(760, 750), Vector2i(2020, 1246), Vector2i(3840, 2160)]:
		root.size = size
		await process_frame
		canvas.view = Vector2(size)
		runtime.start_pandora_legacy_selection(choices)
		chrome.prepare_view(canvas.view)
		for sample in [{"name": "rattle", "t": 0.6}, {"name": "opening", "t": 1.0}, {"name": "launch", "t": 1.3}, {"name": "selectable_hover", "t": 1.8}, {"name": "confirm_tail", "t": 1.8}]:
			if size.x == 760 and sample.name != "selectable_hover":
				continue
			var state: Object = runtime.pandora_legacy_selection_state
			state.timer_frames = float(sample.t) * 60.0
			if sample.name == "selectable_hover" or sample.name == "confirm_tail":
				var hover := InputEventMouseMotion.new()
				hover.position = Layout.card_rect(1, canvas.view).get_center()
				runtime.handle_pandora_legacy_selection_input(hover, null, null, canvas.view)
			if sample.name == "confirm_tail":
				runtime.confirm_pandora_legacy_selection(1, null)
				state.confirm_timer_frames = Layout.CONFIRM_DURATION * 60.0 * 0.5
			canvas.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var capture := root.get_texture().get_image()
			var filename: String = "%dx%d_%s.png" % [size.x, size.y, sample.name]
			var saved := capture.save_png(output.path_join(filename))
			var receipt: Dictionary = chrome.last_receipt.duplicate(true)
			receipt.merge({"file": filename, "requested_size": str(size), "actual_size": str(capture.get_size()), "time": sample.t, "selected": state.selected_index, "confirming": state.confirming, "names": chrome._names, "badges": chrome._badges, "name_layouts": chrome._name_layouts, "badge_sizes": chrome._badge_sizes, "production_route": "BattleSceneOverlayFrameController -> MythicItemRuntime -> Pandora runtime -> renderer -> chrome", "renderer": RenderingServer.get_current_rendering_method()})
			receipts.append(receipt.duplicate(true))
			if saved != OK or capture.get_size() != size or not chrome.last_receipt.text_fits:
				push_error("Capture size/write/text fit failed: " + filename)
				quit(1)
				return
			print("FB25_C_CAPTURE ", filename, " minimum_box_width=", chrome.last_receipt.minimum_box_width)
	var file := FileAccess.open(output.path_join("capture_receipts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipts, "\t"))
	file.close()
	canvas.free()
	print("fb25_c_casket_visual_qa: ok")
	quit(0)
