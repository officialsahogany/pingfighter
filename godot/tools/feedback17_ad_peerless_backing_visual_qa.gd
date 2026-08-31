extends SceneTree

const MythicAcquisitionCinematic := preload(
	"res://scripts/items/mythic_item_acquisition_cinematic_v2.gd"
)
const MythicPerkGrantHelper := preload(
	"res://scripts/characters/mythic_perk_grant_helper.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback17_ad"
const PRODUCTION_CAPTURE := "feedback17_ad1_peerless_no_backing_760x750.png"
const TEXT_OFF_CAPTURE := "feedback17_ad1_peerless_text_off_control_760x750.png"
const MARGIN_PIXEL := Vector2i(104, 560)
const OUTSIDE_PIXEL := Vector2i(96, 560)
const ICON_REGION := Rect2i(326, 321, 108, 108)

var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("requires Vulkan")
		return
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("capture directory creation failed")
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var cinematic := MythicAcquisitionCinematic.new()
	viewport.add_child(cinematic)
	await process_frame
	var item_data := MythicPerkGrantHelper.build_acquisition_cinematic_item_data(
		"odins_eye",
		null
	)
	if str(item_data.get("reveal_description", "")).is_empty():
		_fail("production peerless payload did not enable reveal text")
		return
	cinematic.trigger(
		item_data,
		Vector2(220.0, 330.0),
		Vector2(380.0, 725.0)
	)
	cinematic.update(1.21)
	cinematic.update(0.41)
	cinematic.update(0.51)
	cinematic.update(0.46)
	for property_name in [
		"_ambient_particles",
		"_burst_particles",
		"_absorb_particles",
	]:
		var particles: CanvasItem = cinematic.get(property_name) as CanvasItem
		if particles != null:
			particles.visible = false
	var icon_sprite: Sprite2D = cinematic.get("_icon_sprite") as Sprite2D
	var name_label: Label = cinematic.get("_name_label") as Label
	var description_label: Label = cinematic.get("_description_label") as Label
	if (
		icon_sprite == null
		or icon_sprite.texture == null
		or name_label == null
		or not name_label.visible
		or description_label == null
		or not description_label.visible
	):
		_fail("production peerless reveal nodes were not visibly materialized")
		return

	var production := await _capture(viewport)
	if production == null or production.is_empty():
		_fail("production peerless capture was empty")
		return
	var production_path := output_dir.path_join(PRODUCTION_CAPTURE)
	if production.save_png(production_path) != OK:
		_fail("production peerless capture save failed")
		return

	cinematic.call("_set_reveal_text_alpha", 0.0)
	var text_off := await _capture(viewport)
	if text_off == null or text_off.is_empty():
		_fail("text-off comparison capture was empty")
		return
	var text_off_path := output_dir.path_join(TEXT_OFF_CAPTURE)
	if text_off.save_png(text_off_path) != OK:
		_fail("text-off comparison capture save failed")
		return
	var margin_delta := _pixel_delta(
		production.get_pixelv(MARGIN_PIXEL),
		text_off.get_pixelv(MARGIN_PIXEL)
	)
	var outside_delta := _pixel_delta(
		production.get_pixelv(OUTSIDE_PIXEL),
		text_off.get_pixelv(OUTSIDE_PIXEL)
	)
	if margin_delta != Vector3i.ZERO or outside_delta != Vector3i.ZERO:
		_fail(
			"transparent margin/outside pixels changed with the text lane: margin=%s outside=%s"
			% [margin_delta, outside_delta]
		)
		return

	if icon_sprite != null:
		icon_sprite.visible = false
	var icon_off := await _capture(viewport)
	var body_lit_pixels := _count_changed_pixels(production, icon_off, ICON_REGION)
	if body_lit_pixels <= 0:
		_fail("peerless animated body contributed no lit pixels")
		return

	print("feedback17_ad_peerless_backing_visual_qa: evidence=%s" % production_path)
	print(
		"feedback17_ad_peerless_backing_visual_qa: margin_delta=%s outside_delta=%s body_lit_pixels=%d"
		% [margin_delta, outside_delta, body_lit_pixels]
	)
	print("feedback17_ad_peerless_backing_visual_qa: vulkan=ok")
	print("feedback17_ad_peerless_backing_visual_qa: ok")
	quit(0)


func _capture(viewport: SubViewport) -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var texture := viewport.get_texture()
	return texture.get_image() if texture != null else null


func _pixel_delta(first: Color, second: Color) -> Vector3i:
	return Vector3i(
		absi(roundi(first.r * 255.0) - roundi(second.r * 255.0)),
		absi(roundi(first.g * 255.0) - roundi(second.g * 255.0)),
		absi(roundi(first.b * 255.0) - roundi(second.b * 255.0))
	)


func _count_changed_pixels(first: Image, second: Image, rect: Rect2i) -> int:
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if _pixel_delta(first.get_pixel(x, y), second.get_pixel(x, y)) != Vector3i.ZERO:
				count += 1
	return count


func _fail(message: String) -> void:
	if _failed:
		return
	_failed = true
	push_error(message)
	quit(1)
