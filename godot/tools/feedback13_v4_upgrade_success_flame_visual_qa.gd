extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
# The base game window; players see the flipbook at 1.25 screen px per sheet px
# here (0.94 at the 1400x1050 QA view), so art acceptance is captured at it.
const ART_VIEW_SIZE := Vector2i(2020, 1246)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback13_v4"
const EXPECTED_ROLES := {
	"ignition": ["motion_flame"],
	"wreath": ["motion_flame"],
	"burst": ["motion_flame", "circular_impact"],
}
const MOTION_PIECE_NODE_NAME := "MotionFlamePiece"
# A pixel counts as changed when its summed |dR|+|dG|+|dB| exceeds this.
const CHANGE_EPS := 0.08
const RISE_ABOVE_MAX_AT_IGNITION := 50
const RISE_ABOVE_MIN_WHEN_OPEN := 3000
const FRAME_STEP_MIN_PX := 500
const SAME_FRAME_MAX_PX := 50
const BORDER_RING_MAX_PX := 20
const TWEEN_SETTLE_MSEC := 350

var _captures := 0
var _static_captures := 0
var _high_refresh_captures := 0
var _map_preview_pixels := PackedInt32Array()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback13 V4 visual QA requires a real window", 0)
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback13 V4 visual QA requires Vulkan", 0)
		return
	LanguageSettings.set_test_locale_override("ko")
	var old_max_fps := int(Engine.max_fps)
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("feedback13 V4 capture directory could not be created", old_max_fps)
		return
	var viewport := _new_viewport(VIEW_SIZE)
	var fixture := UpgradeFixture.new()
	if not fixture.build(viewport, Vector2(VIEW_SIZE)):
		_fail("production reward-pick fixture could not start", old_max_fps)
		return
	if not _start_presentation(fixture):
		_fail("production input could not start the upgrade presentation", old_max_fps)
		return
	Engine.max_fps = 48
	await _settle_activation_tween(fixture)
	# --- ignition: the rise reveal keeps the crown below the card's upper band ---
	fixture.reward_state.update(0.25)
	var ignition := await _capture(fixture, viewport, output_dir, "01_ignition_static_lod", "ignition", "fps_cap")
	if ignition == null:
		_fail("ignition static-LOD capture failed", old_max_fps)
		return
	var host := _host(fixture)
	var hidden := await _capture_host_hidden(host, viewport, output_dir, "01_ignition_host_hidden")
	var target_rect := _target_rect(fixture)
	var above_line := target_rect.get_center().y - 0.25 * target_rect.size.y
	var rise_above := _count_changed(ignition, hidden, Rect2(Vector2.ZERO, Vector2(VIEW_SIZE.x, above_line)))
	# Reverse leg: force the reveal fully open in place; the same count must blow
	# past the gate, proving it can see a broken rise.
	var motion_material := _motion_material(host)
	if motion_material == null:
		_fail("production host has no flipbook material", old_max_fps)
		return
	var shipped_rise: float = float(motion_material.get_shader_parameter("rise_reveal"))
	motion_material.set_shader_parameter("rise_reveal", 1.0)
	host.visible = true
	var forced_open := await _grab(viewport, output_dir, "01_ignition_rise_forced_open", true)
	motion_material.set_shader_parameter("rise_reveal", shipped_rise)
	var rise_reverse := _count_changed(forced_open, hidden, Rect2(Vector2.ZERO, Vector2(VIEW_SIZE.x, above_line)))
	if rise_above > RISE_ABOVE_MAX_AT_IGNITION or rise_reverse < RISE_ABOVE_MIN_WHEN_OPEN:
		_fail(
			"rise reveal gate: %d px above the card band at 0.25 s (max %d), forced-open %d (min %d)" % [
				rise_above,
				RISE_ABOVE_MAX_AT_IGNITION,
				rise_reverse,
				RISE_ABOVE_MIN_WHEN_OPEN,
			],
			old_max_fps
		)
		return
	# --- wreath: frame 22 twice (control), then frame 23 ---
	fixture.reward_state.update(0.6675)
	var frame_a := await _capture(fixture, viewport, output_dir, "02_wreath_frame22_static_lod", "wreath", "fps_cap", 22)
	fixture.reward_state.update(0.04)
	var frame_b := await _capture(fixture, viewport, output_dir, "03_wreath_frame22_later_static_lod", "wreath", "fps_cap", 22)
	fixture.reward_state.update(0.04)
	var frame_c := await _capture(fixture, viewport, output_dir, "04_wreath_frame23_static_lod", "wreath", "fps_cap", 23)
	if frame_a == null or frame_b == null or frame_c == null:
		_fail("wreath frame captures failed", old_max_fps)
		return
	var flame_region := target_rect.grow_individual(
		target_rect.size.x * 0.25,
		target_rect.size.y * 0.25,
		target_rect.size.x * 0.25,
		target_rect.size.y * 0.25
	)
	var same_frame := _count_changed(frame_a, frame_b, flame_region)
	var frame_step := _count_changed(frame_b, frame_c, flame_region)
	if same_frame > SAME_FRAME_MAX_PX or frame_step < FRAME_STEP_MIN_PX:
		_fail(
			"flipbook gate: same-frame control %d px (max %d), frame step %d px (min %d)" % [
				same_frame,
				SAME_FRAME_MAX_PX,
				frame_step,
				FRAME_STEP_MIN_PX,
			],
			old_max_fps
		)
		return
	var wreath_hidden := await _capture_host_hidden(host, viewport, output_dir, "04_wreath_host_hidden")
	var border_ring := _count_changed(frame_c, wreath_hidden, Rect2(), _cell_ring_pixels(host))
	if border_ring > BORDER_RING_MAX_PX:
		_fail("flipbook cell border shows %d changed px (max %d)" % [border_ring, BORDER_RING_MAX_PX], old_max_fps)
		return
	# --- map preview (M) mid-presentation: the host hides, then resumes the same frame ---
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	fixture.route_key(KEY_M)
	var covered := await _grab_after_redraw(fixture, viewport, output_dir, "04b_wreath_map_preview_open")
	fixture.flow.read_only_map_preview_visible = false
	var reopened := await _grab_after_redraw(fixture, viewport, output_dir, "04c_wreath_map_preview_closed")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_map_preview_pixels = PackedInt32Array([
		_count_changed(covered, wreath_hidden, flame_region),
		_count_changed(reopened, frame_c, flame_region),
		_count_changed(reopened, wreath_hidden, flame_region),
	])
	if (
		int(fixture.flow.read_only_map_preview_open_calls) != 1
		or _map_preview_pixels[0] > SAME_FRAME_MAX_PX
		or _map_preview_pixels[1] > SAME_FRAME_MAX_PX
		or _map_preview_pixels[2] < FRAME_STEP_MIN_PX
	):
		_fail(
			"map preview gate: open %d px vs host hidden (max %d), closed %d px vs frame 23 (max %d), closed %d px vs hidden (min %d)" % [
				_map_preview_pixels[0],
				SAME_FRAME_MAX_PX,
				_map_preview_pixels[1],
				SAME_FRAME_MAX_PX,
				_map_preview_pixels[2],
				FRAME_STEP_MIN_PX,
			],
			old_max_fps
		)
		return
	Engine.max_fps = 144
	if await _capture(fixture, viewport, output_dir, "05_wreath_high_refresh", "wreath", "high_refresh", 23) == null:
		_fail("wreath high-refresh capture failed", old_max_fps)
		return
	# --- burst: the flipbook fades under the approved circular impact ---
	Engine.max_fps = 48
	fixture.reward_state.update(0.6525)
	if await _capture(fixture, viewport, output_dir, "06_burst_static_lod", "burst", "fps_cap") == null:
		_fail("burst static-LOD capture failed", old_max_fps)
		return
	var route_status: Dictionary = fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < 3
		or int(route_status.get("battle_scene_input_event_count", 0)) < 4
		or not bool(route_status.get("approved_flame_texture_promoted", false))
		or str(route_status.get("success_fx_source", "")) != "approved_imagegen_v1"
		or str(route_status.get("success_fx_parent_name", "")) != str(fixture.owner.name)
	):
		_fail("production route did not reach the approved V4 host", old_max_fps)
		return
	fixture.dispose()
	viewport.queue_free()
	await process_frame
	# --- art acceptance at the base game window ---
	var art_viewport := _new_viewport(ART_VIEW_SIZE)
	var art_fixture := UpgradeFixture.new()
	if not art_fixture.build(art_viewport, Vector2(ART_VIEW_SIZE)) or not _start_presentation(art_fixture):
		_fail("2020x1246 art-acceptance fixture could not start", old_max_fps)
		return
	await _settle_activation_tween(art_fixture)
	art_fixture.reward_state.update(0.9175)
	if await _capture(art_fixture, art_viewport, output_dir, "07_art_2020x1246_wreath", "wreath", "fps_cap", 22, ART_VIEW_SIZE) == null:
		_fail("2020x1246 wreath capture failed", old_max_fps)
		return
	art_fixture.reward_state.update(0.6325)
	if await _capture(art_fixture, art_viewport, output_dir, "08_art_2020x1246_burst", "burst", "fps_cap", -1, ART_VIEW_SIZE) == null:
		_fail("2020x1246 burst capture failed", old_max_fps)
		return
	art_fixture.dispose()
	art_viewport.queue_free()
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	await process_frame
	print("feedback13_v4_upgrade_success_flame_visual_qa: captures=%d" % _captures)
	print("feedback13_v4_upgrade_success_flame_visual_qa: production_drawer=true production_input=true")
	print("feedback13_v4_upgrade_success_flame_visual_qa: static_hud_captures=%d high_refresh_captures=%d" % [
		_static_captures,
		_high_refresh_captures,
	])
	print("feedback13_v4_upgrade_success_flame_visual_qa: bitmap_atlas=3x1 frames=3")
	print("feedback13_v4_upgrade_success_flame_visual_qa: motion_sheet=6x4 frames=24")
	print("feedback13_v4_upgrade_success_flame_visual_qa: motion_pixels frame_step=%d same_frame=%d rise_above=%d rise_reverse=%d border_ring=%d" % [
		frame_step,
		same_frame,
		rise_above,
		rise_reverse,
		border_ring,
	])
	print("feedback13_v4_upgrade_success_flame_visual_qa: map_preview_pixels open_vs_hidden=%d closed_vs_before=%d closed_vs_hidden=%d" % [
		_map_preview_pixels[0],
		_map_preview_pixels[1],
		_map_preview_pixels[2],
	])
	print("feedback13_v4_upgrade_success_flame_visual_qa: approved_bitmap_promoted=true")
	print("feedback13_v4_upgrade_success_flame_visual_qa: ok")
	quit(0)


func _new_viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	return viewport


func _start_presentation(fixture: Object) -> bool:
	if not fixture.open_upgrade_via_production_input():
		return false
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	return success_value is Dictionary and bool((success_value as Dictionary).get("active", false))


# The activation tween runs on wall time once the host enters the tree; let it
# finish so every capture sees envelope 1.0.
func _settle_activation_tween(fixture: Object) -> void:
	fixture.owner.queue_redraw()
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < TWEEN_SETTLE_MSEC:
		await process_frame


func _host(fixture: Object) -> Node2D:
	var value: Variant = fixture.renderer_proxy.renderer.get("_tower_reward_upgrade_success_fx_host")
	return value as Node2D if value is Node2D else null


func _motion_material(host: Node2D) -> ShaderMaterial:
	if host == null:
		return null
	var piece := host.get_node_or_null(MOTION_PIECE_NODE_NAME) as Sprite2D
	return piece.material as ShaderMaterial if piece != null else null


func _target_rect(fixture: Object) -> Rect2:
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	if not (success_value is Dictionary):
		return Rect2()
	var rect_value: Variant = (success_value as Dictionary).get("target_rect", Rect2())
	return rect_value as Rect2 if rect_value is Rect2 else Rect2()


func _capture(
	fixture: Object,
	viewport: SubViewport,
	output_dir: String,
	name: String,
	expected_cut: String,
	expected_lod: String,
	expected_frame: int = -1,
	expected_size: Vector2i = VIEW_SIZE
) -> Image:
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	var success: Dictionary = success_value if success_value is Dictionary else {}
	if (
		str(success.get("cut", "")) != expected_cut
		or not bool(success.get("approved_flame_texture_promoted", false))
		or str(success.get("texture_piece_source", "")) != "approved_imagegen_v1"
	):
		return null
	fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var status: Dictionary = (
		fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	)
	if (
		str(status.get("cut", "")) != expected_cut
		or str(status.get("lod_reason", "")) != expected_lod
		or not bool(status.get("visible", false))
		or not bool(status.get("inside_tree", false))
		or not bool(status.get("approved_flame_texture_promoted", false))
		or str(status.get("texture_piece_source", "")) != "approved_imagegen_v1"
		or not bool(status.get("motion_sheet_promoted", false))
		or status.get("visible_piece_roles", []) != EXPECTED_ROLES.get(expected_cut, [])
		or (expected_frame >= 0 and int(status.get("motion_frame_index", -1)) != expected_frame)
	):
		return null
	var image := await _grab(viewport, output_dir, name, false, expected_size)
	if image == null:
		return null
	if expected_lod == "high_refresh":
		_high_refresh_captures += 1
	else:
		_static_captures += 1
	print("feedback13_v4_capture: %s cut=%s lod=%s frame=%d" % [
		output_dir.path_join("%s.png" % name),
		expected_cut,
		expected_lod,
		int(status.get("motion_frame_index", -1)),
	])
	return image


func _grab_after_redraw(fixture: Object, viewport: SubViewport, output_dir: String, name: String) -> Image:
	fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	return await _grab(viewport, output_dir, name, false)


# Hides the host WITHOUT a redraw (a redraw would re-sync and show it again).
func _capture_host_hidden(host: Node2D, viewport: SubViewport, output_dir: String, name: String) -> Image:
	host.visible = false
	var image := await _grab(viewport, output_dir, name, true)
	host.visible = true
	return image


func _grab(
	viewport: SubViewport,
	output_dir: String,
	name: String,
	settle: bool,
	expected_size: Vector2i = VIEW_SIZE
) -> Image:
	if settle:
		for _frame_index in range(3):
			await process_frame
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != expected_size:
		return null
	image.convert(Image.FORMAT_RGBA8)
	if image.save_png(output_dir.path_join("%s.png" % name)) != OK:
		return null
	_captures += 1
	return image


func _count_changed(a: Image, b: Image, region: Rect2, pixels: PackedVector2Array = PackedVector2Array()) -> int:
	if a == null or b == null or a.get_size() != b.get_size():
		return 1 << 30
	var count := 0
	if pixels.is_empty():
		var bounds := Rect2i(Vector2i(region.position.floor()), Vector2i(region.size.ceil())).intersection(
			Rect2i(Vector2i.ZERO, a.get_size())
		)
		for y in range(bounds.position.y, bounds.end.y):
			for x in range(bounds.position.x, bounds.end.x):
				if _changed(a.get_pixel(x, y), b.get_pixel(x, y)):
					count += 1
		return count
	var size := a.get_size()
	for point in pixels:
		var x := int(point.x)
		var y := int(point.y)
		if x < 0 or y < 0 or x >= size.x or y >= size.y:
			continue
		if _changed(a.get_pixel(x, y), b.get_pixel(x, y)):
			count += 1
	return count


func _changed(c1: Color, c2: Color) -> bool:
	return absf(c1.r - c2.r) + absf(c1.g - c2.g) + absf(c1.b - c2.b) > CHANGE_EPS


# Screen pixels along the drawn cell border of the flipbook sprite.
func _cell_ring_pixels(host: Node2D) -> PackedVector2Array:
	var ring := PackedVector2Array()
	var piece := host.get_node_or_null(MOTION_PIECE_NODE_NAME) as Sprite2D if host != null else null
	if piece == null:
		return ring
	var local := piece.get_rect()
	var xform := piece.get_global_transform()
	var corners := [
		xform * local.position,
		xform * Vector2(local.end.x, local.position.y),
		xform * local.end,
		xform * Vector2(local.position.x, local.end.y),
	]
	for side in range(4):
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[(side + 1) % 4]
		var steps := int(ceilf(from.distance_to(to)))
		for step in range(steps + 1):
			var point := from.lerp(to, float(step) / float(maxi(1, steps)))
			ring.append(point.round())
	return ring


func _fail(message: String, old_max_fps: int) -> void:
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")
	push_error(message)
	quit(1)
