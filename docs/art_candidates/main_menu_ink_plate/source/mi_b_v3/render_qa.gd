extends SceneTree
## Candidate-only Vulkan composition. Does not switch production assets.

const VIEW_SIZE := Vector2i(1920, 1080)
const BASE := "res://../docs/art_candidates/main_menu_ink_plate/"
const CANDIDATE := BASE + "candidate/mi_b_v3/"
const OUTPUT := BASE + "qa/mi_b_v3/"


func _init() -> void:
	call_deferred("_run")


func _texture(path: String, host: Control) -> TextureRect:
	var source := Image.load_from_file(ProjectSettings.globalize_path(path))
	assert(source != null and not source.is_empty(), path)
	var layer := TextureRect.new()
	layer.texture = ImageTexture.create_from_image(source)
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.size = Vector2(VIEW_SIZE)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(layer)
	return layer


func _capture(filename: String) -> void:
	for _index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	assert(pixels.get_size() == VIEW_SIZE, "Frame buffer must be 1920x1080")
	assert(root.size == VIEW_SIZE, "Window must be 1920x1080")
	var result := pixels.save_png(ProjectSettings.globalize_path(OUTPUT + filename))
	assert(result == OK, "Capture save failed")
	print("capture=%s logical=%s window=%s framebuffer=%s scale=1.0" % [filename, VIEW_SIZE, root.size, pixels.get_size()])


func _run() -> void:
	assert(DisplayServer.get_name().to_lower() != "headless", "Windowed renderer required")
	root.size = VIEW_SIZE
	root.content_scale_size = VIEW_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	var host := Control.new()
	host.size = Vector2(VIEW_SIZE)
	root.add_child(host)
	_texture(CANDIDATE + "plate_paper_1920x1080.png", host)
	_texture(CANDIDATE + "plate_distant_ink_1920x1080.png", host)
	await _capture("vulkan_plate_separate_layers_1920x1080.png")
	_texture("res://assets/ui/main_menu/main_menu_hwangyeokjeon_title_lockup_a.png", host)
	var motif_image := Image.load_from_file(ProjectSettings.globalize_path(BASE + "candidate/ink_cloud_motif_alpha_2048.png"))
	var motif_crop := motif_image.get_region(Rect2i(343, 777, 1343, 621))
	var motif := TextureRect.new()
	motif.texture = ImageTexture.create_from_image(motif_crop)
	motif.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	motif.size = Vector2(1000.0, 621.0 * 1000.0 / 1343.0)
	motif.position = Vector2(460.0, 870.0 - motif.size.y)
	host.add_child(motif)
	await _capture("vulkan_title_motif1000_QA_ONLY_1920x1080.png")
	# Use serialized production UI nodes without starting gameplay, audio, or
	# prewarm. This is a layout preview, not the live menu/MI-E readability seal.
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	var template := packed.instantiate()
	for node_name in ["ButtonStack", "OnlineButton"]:
		var source := template.get_node(NodePath(node_name))
		var ui_copy := source.duplicate(0) as Control
		host.add_child(ui_copy)
		print("serialized_ui=%s rect=%s" % [node_name, ui_copy.get_rect()])
	template.free()
	await _capture("vulkan_serialized_buttons_QA_ONLY_1920x1080.png")
	print("MI-B v3 candidate Vulkan QA: ok")
	host.queue_free()
	await process_frame
	await process_frame
	quit(0)
