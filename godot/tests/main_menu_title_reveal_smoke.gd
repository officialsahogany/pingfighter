extends SceneTree

const Ink := preload("res://scripts/core/loading_ink_haze_host.gd")
const Reveal := preload("res://scripts/ui/main_menu_reveal_effect.gd")
const Title := preload("res://scripts/ui/main_menu_title_layer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const BAKED_PATH := "res://assets/ui/main_menu/lingpia_main_menu_bg_logo.png"
const MANIFEST_PATH := "res://assets/ui/main_menu/main_menu_hwangyeokjeon_artwork_manifest.json"
const VIEW_SIZE := Vector2i(1920, 1080)

var failures := 0
var capture_dir := ""
var red_glint := false
var red_offset := false
var receipts: Dictionary = {}
var title_signals := 0
var reveal_signals := 0


func _init() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--mt-c-capture-dir="):
			capture_dir = argument.trim_prefix("--mt-c-capture-dir=")
		red_glint = red_glint or argument == "--mt-c-red-glint"
		red_offset = red_offset or argument == "--mt-c-red-offset"
	call_deferred("_run")


func _run() -> void:
	root.size = VIEW_SIZE
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.gui_disable_input = true
	if not capture_dir.is_empty():
		_expect(DisplayServer.get_name() != "headless", "pixel evidence requires a real window")
		DirAccess.make_dir_recursive_absolute(capture_dir)
	var save_service := root.get_node_or_null("TowerRunSaveCoordinator")
	if save_service != null:
		_expect(bool(save_service.call("set_save_path", ProjectSettings.globalize_path("res://.godot/mt_c_%d.cfg" % OS.get_process_id()))), "use a private empty save slot")
	Reveal.prewarm_assets()
	for path in [Title.BACKGROUND_PATH, Title.TITLE_PATH, Title.FRAME_PATH]:
		_expect(Loader.get_cached_texture(path) != null, "boot prewarm must include " + path)
	var title_image := Image.load_from_file(ProjectSettings.globalize_path(Title.TITLE_PATH))
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	_expect(title_image.get_used_rect() == Rect2i(684, 57, 643, 233), "authored alpha bbox must stay (684,57)-(1327,290)")
	var target: Array = manifest["title_target_box"]
	_expect(Vector4i(int(target[0]), int(target[1]), int(target[2]), int(target[3])) == Vector4i(688, 58, 1232, 284), "accepted title target box must remain unchanged")
	var seed_host := Ink.new()
	root.add_child(seed_host)
	seed_host.show_loading(Vector2(VIEW_SIZE), 8.6, false, true, 1.0, true, false)
	seed_host.publish_menu_handoff(8.6)
	seed_host.free()
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	var menu := packed.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	menu.set_process(false)
	var reveal := menu.get_node("RevealLayer")
	var title := menu.get_node("TitleLayer")
	var ambient := menu.get_node("AmbientLayer")
	var background := menu.get_node("Background") as TextureRect
	title.reveal_finished.connect(func() -> void: title_signals += 1)
	reveal.reveal_finished.connect(func() -> void: reveal_signals += 1)
	reveal.set_process(false)
	_expect(background.texture.resource_path == Title.BACKGROUND_PATH, "production Background must use no_logo")
	_expect(title.texture == Loader.get_cached_texture(Title.TITLE_PATH), "production title must reuse prewarmed RGBA lockup")
	_expect(title.position == background.position and title.size == background.size, "full-canvas placement must match exactly")
	_expect(title.get_index() > background.get_index() and title.get_index() < ambient.get_index(), "title must be between Background and AmbientLayer")
	_expect(menu.intro_reveal_active and ambient.intro_reveal_active and title.elapsed == 0.0, "smoke phase must hide title and suppress glints")
	for _frame in range(180):
		reveal._process(1.0 / 60.0)
	title.set_process(false)
	_expect(reveal._title_started and reveal.ink_haze_host == null, "cloud must settle and release its host before title growth")
	_expect(menu.intro_reveal_active and ambient.intro_reveal_active, "cloud completion must not release input or glints")
	_expect(title.elapsed == 0.0 and title_signals == 0 and reveal_signals == 0, "title must start at zero without a premature completion signal")
	await _capture("title_start")
	for _frame in range(37):
		title._process(1.0 / 60.0)
	_expect(title.elapsed > 0.5 and title.elapsed < 0.75 and not title.animation_done, "exercise a real middle alpha-growth frame")
	_expect(menu.intro_reveal_active and ambient.intro_reveal_active, "middle frame must retain shared gate")
	if red_glint:
		# Deliberately remove the real production gate. All other ambient state
		# stays fixed; the paired empty-mask image isolates only glint pixels.
		ambient.intro_reveal_active = false
	ambient.set_process(false)
	ambient.elapsed_time = ambient.GLINT_SWEEP_DURATION_SEC * 0.5
	ambient.queue_redraw()
	var middle := await _capture("title_middle")
	var letter_mask: PackedByteArray = ambient.logo_letter_mask
	var no_letter_mask := letter_mask.duplicate()
	no_letter_mask.fill(0)
	ambient.logo_letter_mask = no_letter_mask
	ambient.queue_redraw()
	var no_glint := await _capture("title_middle_without_glint_mask")
	ambient.logo_letter_mask = letter_mask
	ambient.queue_redraw()
	if middle != null:
		var glint_pixels := _changed_pixels(middle, no_glint)
		receipts["middle_glint_pixels"] = glint_pixels
		_expect(glint_pixels == 0, "middle frame glint emission must be 0 pixels, got %d" % glint_pixels)
	ambient.intro_reveal_active = true
	for _frame in range(90):
		title._process(1.0 / 60.0)
	ambient.set_process(false)
	_expect(title.animation_done and not reveal.is_reveal_active(), "title completion must finish the intro")
	_expect(not menu.intro_reveal_active and not ambient.intro_reveal_active, "one completion signal must release input and glints")
	_expect(title_signals == 1 and reveal_signals == 1, "each completion signal must fire exactly once")
	title.finish_reveal()
	reveal._finish_reveal()
	_expect(title_signals == 1 and reveal_signals == 1, "duplicate finish must be idempotent")
	await _capture("title_complete")
	if not capture_dir.is_empty():
		# Compare production layers with the unchanged imported baked plate in
		# the SAME live viewport. Hide UI/ambient for an exact artwork oracle.
		for child in menu.get_children():
			if child is CanvasItem and child != title and child != background:
				child.hide()
		if red_offset:
			title.position.x += 1.0
		var finished := await _capture("split_complete")
		title.hide()
		background.texture = Loader.load_texture(BAKED_PATH)
		var reference := await _capture("baked_reference")
		var changed := _changed_pixels(finished, reference)
		receipts["framebuffer"] = str(finished.get_size())
		receipts["logical_view_size"] = str(root.get_visible_rect().size)
		receipts["completed_changed_pixels"] = changed
		_expect(changed == 0, "completed split artwork must equal baked plate at every pixel, got %d" % changed)
		title.show()
		background.texture = Loader.get_cached_texture(Title.BACKGROUND_PATH)
		# Also test the production boot's 2020x1246 logical projection at the
		# same native 1920x1080 framebuffer; no reduced offscreen capture.
		root.content_scale_size = Vector2i(2020, 1246)
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		await process_frame
		var scaled := await _capture("split_boot_projection")
		title.hide()
		background.texture = Loader.get_cached_texture(BAKED_PATH)
		var scaled_reference := await _capture("baked_boot_projection")
		var scaled_changed := _changed_pixels(scaled, scaled_reference)
		receipts["boot_projection_changed_pixels"] = scaled_changed
		_expect(scaled_changed == 0, "boot projection must also be pixel-identical, got %d" % scaled_changed)
	current_scene = null
	menu.queue_free()
	await process_frame
	# A cancelled/unconsumed title callback must never reach the next menu.
	var reentry := packed.instantiate() as Control
	root.add_child(reentry)
	_expect(reentry.get_node("TitleLayer").animation_done and not reentry.intro_reveal_active, "direct reentry must settle immediately without stale intro")
	reentry.queue_free()
	await process_frame
	Loader.clear_caches()
	receipts["failures"] = failures
	if not capture_dir.is_empty():
		FileAccess.open(capture_dir.path_join("pixel_receipts.json"), FileAccess.WRITE).store_string(JSON.stringify(receipts, "\t"))
	print("MT-C: " + JSON.stringify(receipts))
	if failures == 0:
		print("main_menu_title_reveal_smoke: ok")
	quit(0 if failures == 0 else 1)


func _capture(tag: String) -> Image:
	if capture_dir.is_empty():
		return null
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image()
	# Opaque Vulkan viewports return RGB8, not RGBA8. Normalize before the
	# byte-wise pixel counter; a four-byte stride on RGB8 miscounts pixels.
	result.convert(Image.FORMAT_RGBA8)
	_expect(result.get_size() == VIEW_SIZE, "acceptance framebuffer must be native 1920x1080")
	_expect(result.save_png(capture_dir.path_join(tag + ".png")) == OK, "capture must save: " + tag)
	return result


func _changed_pixels(left: Image, right: Image) -> int:
	var a := left.get_data()
	var b := right.get_data()
	if a == b:
		return 0
	var changed := 0
	for index in range(0, a.size(), 4):
		if a[index] != b[index] or a[index + 1] != b[index + 1] or a[index + 2] != b[index + 2] or a[index + 3] != b[index + 3]:
			changed += 1
	return changed


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error("MT-C: " + message)
