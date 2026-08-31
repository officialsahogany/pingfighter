extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkHudStripRenderer := preload(
	"res://scripts/hud/runtime_perk_hud_strip_renderer.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const OWNED_LEVELS := {
	"sensor": 1,
	"item_caffeine": 1,
}


class RecordingIconRenderer:
	extends RefCounted

	var draw_ids: Array[String] = []

	func reset() -> void:
		draw_ids.clear()

	func has_icon(_perk_id: String) -> bool:
		return true

	func draw_icon(
		canvas: CanvasItem,
		perk_id: String,
		rect: Rect2,
		alpha: float = 1.0,
		active: bool = true
	) -> bool:
		draw_ids.append(perk_id)
		var hue := float(absi(hash(perk_id)) % 1000) / 1000.0
		var color := Color.from_hsv(hue, 0.58, 0.94, alpha if active else alpha * 0.52)
		canvas.draw_rect(
			rect,
			Color(color.r * 0.25, color.g * 0.25, color.b * 0.25, color.a),
			true
		)
		canvas.draw_circle(rect.get_center(), minf(rect.size.x, rect.size.y) * 0.34, color)
		canvas.draw_arc(
			rect.get_center(),
			minf(rect.size.x, rect.size.y) * 0.40,
			0.0,
			TAU,
			24,
			Color(color.r, color.g, color.b, color.a * 0.92),
			2.0,
			true
		)
		return true


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class ProductionDrawHarness:
	extends Node2D

	var drawer: Object = BattleSceneDrawer.new()
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": Vector2(VIEW_SIZE)})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback16 T3 visual QA requires a windowed Vulkan renderer")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("feedback16 T3 visual QA requires the mobile rendering method")
		return
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback16_t3_perk_hud_activation"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("failed to create feedback16 T3 capture directory: %s" % output_dir)
		return

	var catalog := RuntimePerkCatalog.new()
	var icon_renderer := RecordingIconRenderer.new()
	var perk_state := RuntimePerkState.new()
	perk_state.runtime_skill_levels = OWNED_LEVELS.duplicate(true)
	var registry := FakeRegistry.new()
	registry.modules = {
		"battle_view_layout": BattleViewLayout.new(),
		"runtime_perk_catalog": catalog,
		"runtime_perk_icon_renderer": icon_renderer,
		"runtime_perk_state": perk_state,
	}
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := ProductionDrawHarness.new()
	canvas.registry = registry
	viewport.add_child(canvas)

	var target_rect := _target_rect(catalog, "sensor")
	if target_rect.size == Vector2.ZERO:
		_fail("visual fixture could not resolve the sensor slot")
		return
	var previous_max_fps := Engine.max_fps
	var idle := await _capture(
		viewport,
		canvas,
		icon_renderer,
		90,
		output_dir.path_join("feedback16_t3_idle_2020x1246.png")
	)
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	var normal := await _capture(
		viewport,
		canvas,
		icon_renderer,
		90,
		output_dir.path_join("feedback16_t3_activation_2020x1246.png")
	)
	var normal_status: Dictionary = canvas.drawer.get_perk_hud_activation_fx_status_for_test()
	canvas.drawer.suspend_runtime_perk_activation_fx(registry)
	await process_frame
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	var static_lod := await _capture(
		viewport,
		canvas,
		icon_renderer,
		48,
		output_dir.path_join("feedback16_t3_static_lod_activation_2020x1246.png")
	)
	var static_status: Dictionary = canvas.drawer.get_perk_hud_activation_fx_status_for_test()
	Engine.max_fps = previous_max_fps

	var idle_image: Image = idle.get("image")
	var normal_image: Image = normal.get("image")
	var static_image: Image = static_lod.get("image")
	var effect_region := target_rect.grow(52.0)
	var normal_diff := _count_pixel_differences(idle_image, normal_image, effect_region)
	var static_diff := _count_pixel_differences(idle_image, static_image, effect_region)
	if normal_diff < 40:
		_fail("normal activation capture did not visibly change the source slot: diff=%d" % normal_diff)
		return
	if static_diff < 24:
		_fail("static-LOD activation must remain visibly reduced, not disappear: diff=%d" % static_diff)
		return
	if int(normal_status.get("event_trigger_count", 0)) != 1:
		_fail("normal production capture must consume exactly one activation")
		return
	if int(normal_status.get("last_particle_amount", 0)) != 24:
		_fail("normal production capture must use the full particle amount")
		return
	if not is_equal_approx(float(normal_status.get("last_motion_scale", 0.0)), 1.0):
		_fail("normal production capture must retain shader motion")
		return
	if not BattleRenderQuality.is_fps_cap_lod_active():
		_fail("static capture must run under the 48 FPS-cap LOD")
		return
	if int(static_status.get("event_trigger_count", 0)) != 2:
		_fail("static production capture must consume one additional activation")
		return
	if int(static_status.get("last_particle_amount", 0)) != 8:
		_fail("static production capture must use the reduced particle amount")
		return
	if not is_zero_approx(float(static_status.get("last_motion_scale", 1.0))):
		_fail("static production capture must disable shader motion")
		return
	var normal_draw_ids: Array = normal.get("draw_ids", [])
	if not ("sensor" in normal_draw_ids and "item_caffeine" in normal_draw_ids):
		_fail("normal production capture must retain both owned Mugong cells")
		return
	var static_draw_ids: Array = static_lod.get("draw_ids", [])
	if not ("sensor" in static_draw_ids and "item_caffeine" in static_draw_ids):
		_fail("static production capture must retain both owned Mugong cells")
		return

	print(
		"feedback16_t3_perk_hud_activation_visual_qa: receipt normal_diff=%d static_diff=%d target=%s"
		% [normal_diff, static_diff, str(target_rect)]
	)
	print("feedback16_t3_perk_hud_activation_visual_qa: production_owner=battle_scene_drawer")
	print("feedback16_t3_perk_hud_activation_visual_qa: captures=3")
	print("feedback16_t3_perk_hud_activation_visual_qa: output_dir=%s" % output_dir)
	print("feedback16_t3_perk_hud_activation_visual_qa: ok")
	viewport.queue_free()
	quit(0)


func _capture(
	viewport: SubViewport,
	canvas: ProductionDrawHarness,
	icon_renderer: RecordingIconRenderer,
	max_fps: int,
	capture_path: String
) -> Dictionary:
	Engine.max_fps = max_fps
	icon_renderer.reset()
	for _frame_index in range(3):
		canvas.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(capture_path) != OK:
		_fail("failed to save feedback16 T3 capture: %s" % capture_path)
		return {}
	return {
		"draw_ids": icon_renderer.draw_ids.duplicate(),
		"image": image,
	}


func _target_rect(catalog: Object, target_id: String) -> Rect2:
	var game_layout := BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var renderer := RuntimePerkHudStripRenderer.new()
	var entries := renderer.build_strip_entries(OWNED_LEVELS, catalog)
	var layout := renderer.get_strip_layout(
		entries.size(),
		game_layout.get("game_offset", Vector2.ZERO),
		game_layout.get("game_size", Vector2.ZERO)
	)
	for entry_index in range(entries.size()):
		if str((entries[entry_index] as Dictionary).get("id", "")) == target_id:
			return renderer.get_strip_entry_rect(layout, entry_index)
	return Rect2()


func _count_pixel_differences(before: Image, after: Image, region: Rect2) -> int:
	var left := maxi(0, int(floor(region.position.x)))
	var top := maxi(0, int(floor(region.position.y)))
	var right := mini(before.get_width(), int(ceil(region.end.x)))
	var bottom := mini(before.get_height(), int(ceil(region.end.y)))
	var count := 0
	for y in range(top, bottom):
		for x in range(left, right):
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a) > 0.08:
				count += 1
	return count


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
