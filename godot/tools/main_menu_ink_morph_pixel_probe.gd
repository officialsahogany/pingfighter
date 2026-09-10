extends RefCounted

const Ink := preload("res://scripts/core/loading_ink_haze_host.gd")
const Reveal := preload("res://scripts/ui/main_menu_reveal_effect.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")


# Run after the uninterrupted production boot/menu recording. Freeze the same
# reveal owner over the real baked Background to isolate its pixel contribution.
static func run(tree: SceneTree, output_dir: String) -> Dictionary:
	var result := {"failures": 0}
	var view_size := tree.root.get_visible_rect().size
	var plate := TextureRect.new()
	plate.texture = Loader.get_cached_texture(Reveal.BACKGROUND_PATH)
	plate.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	plate.size = view_size
	tree.root.add_child(plate)
	var seed_host := Ink.new()
	tree.root.add_child(seed_host)
	seed_host.show_loading(view_size, 8.6, false, true, 1.0, true, false)
	seed_host.publish_menu_handoff(8.6)
	seed_host.free()
	var reveal := Reveal.new()
	reveal.size = view_size
	tree.root.add_child(reveal)
	reveal.set_process(false)
	var source_mask: Texture2D = reveal._mask_texture
	reveal.visible = false
	var reference := await _capture(tree, output_dir, "morph_plate_reference.png")
	reveal.visible = true
	await _capture(tree, output_dir, "morph_start.png")
	reveal.elapsed = Reveal.TOTAL_DURATION_SEC * (Reveal.MASK_CLEAR_FRACTION + Reveal.MASK_CROSSFADE_FRACTION) * 0.5
	reveal._process(0.0)
	var middle := await _capture(tree, output_dir, "morph_middle.png")
	var host: Node2D = reveal.ink_haze_host
	var mask_rect: Rect2 = host.get_debug_state()["menu_mask_rect"]
	result["framebuffer"] = str(middle.get_size())
	result["logical_view_size"] = str(view_size)
	result["mask_framebuffer_rect"] = str(mask_rect)
	# Pixels outside the shared placement must already be the untouched plate;
	# inside must still contain a visible contribution from real moving smoke.
	var outside_changed := 0
	var inside_changed := 0
	for y in middle.get_height():
		for x in middle.get_width():
			if middle.get_pixel(x, y) != reference.get_pixel(x, y):
				if mask_rect.has_point(Vector2(x + 0.5, y + 0.5)):
					inside_changed += 1
				else:
					outside_changed += 1
	result["outside_changed_pixels"] = outside_changed
	result["inside_changed_pixels"] = inside_changed
	_check(outside_changed == 0 and inside_changed > 1000, "mask must retain visible smoke only inside the shared cloud footprint", result)
	# Negative/reverse leg: same alpha, adversarial RGB. Sampling .r instead of
	# .a changes this framebuffer, even though a static uniform seal still passes.
	var mask_image := source_mask.get_image()
	if mask_image.is_compressed():
		mask_image.decompress()
	mask_image.convert(Image.FORMAT_RGBA8)
	var pixels := mask_image.get_data()
	for index in range(0, pixels.size(), 4):
		pixels[index] = 255 - pixels[index]
		pixels[index + 1] = 0
		pixels[index + 2] = 255
	var rgb_fixture := ImageTexture.create_from_image(Image.create_from_data(mask_image.get_width(), mask_image.get_height(), false, Image.FORMAT_RGBA8, pixels))
	reveal._mask_texture = rgb_fixture
	reveal._sync_ink()
	var alternate_rgb := await _capture(tree, output_dir, "morph_rgb_counterproof.png")
	result["rgb_invariant"] = middle.get_data() == alternate_rgb.get_data()
	_check(result["rgb_invariant"], "RGB-only change must be pixel-identical: alpha is the sole mask channel", result)
	reveal._mask_texture = source_mask
	reveal.elapsed = Reveal.TOTAL_DURATION_SEC - 0.00001
	reveal._process(0.0)
	var crossfade_end := await _capture(tree, output_dir, "morph_crossfade_end.png")
	result["crossfade_endpoint_identical"] = crossfade_end.get_data() == reference.get_data()
	_check(result["crossfade_endpoint_identical"], "crossfade endpoint must equal baked plate before host teardown", result)
	reveal.elapsed = Reveal.TOTAL_DURATION_SEC
	reveal._process(0.0)
	var finished := await _capture(tree, output_dir, "morph_complete.png")
	result["finished_identical"] = finished.get_data() == reference.get_data()
	_check(result["finished_identical"] and reveal.ink_haze_host == null, "finished reveal must be pixel-identical and release the host", result)
	reveal.free()
	plate.free()
	return result


static func _capture(tree: SceneTree, output_dir: String, filename: String) -> Image:
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var image := tree.root.get_texture().get_image()
	image.save_png(output_dir.path_join(filename))
	return image


static func _check(condition: bool, message: String, result: Dictionary) -> void:
	if not condition:
		result["failures"] += 1
		push_error("MT-B: " + message)
