extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const CharacterInfoOverlaySupport := preload("res://scripts/hud/character_info_overlay_support.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkHudStripRenderer := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const SIX_OWNED_LEVELS := {
	"adversity_armor": 1,
	"common_bulk_up": 2,
	"common_swiftness": 3,
	"heavenly_cape": 1,
	"poseidon_trident": 1,
	"sacred_laurel": 1,
}


class FakePerkState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = SIX_OWNED_LEVELS.duplicate(true)

	func get_perk_fusion_display_projection() -> Dictionary:
		return {}

	func get_snapshot() -> Dictionary:
		return {
			"effective_runtime_skill_levels": runtime_skill_levels,
			"perk_fusion_display_projection": {},
			"runtime_skill_levels": runtime_skill_levels,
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
		canvas.draw_rect(rect, Color(color.r * 0.28, color.g * 0.28, color.b * 0.28, color.a), true)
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


class RecordingTooltipOverlay:
	extends RefCounted

	var delegate: Object = CharacterInfoOverlaySupport.new()
	var payloads: Array[Dictionary] = []

	func reset() -> void:
		payloads.clear()

	func _draw_tooltip(
		canvas: CanvasItem,
		data: Dictionary,
		mouse_pos: Vector2,
		view_size: Vector2,
		font: Font,
		perk_icon_renderer: Object = null
	) -> void:
		payloads.append(data.duplicate(true))
		delegate._draw_tooltip(
			canvas,
			data,
			mouse_pos,
			view_size,
			font,
			perk_icon_renderer
		)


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

	var drawer: Object = BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": Vector2(VIEW_SIZE)})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback16 T2/T4 visual QA requires a windowed Vulkan renderer")
		quit(1)
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		push_error("feedback16 T2/T4 visual QA requires the mobile rendering method")
		quit(1)
		return
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var output_dir := ProjectSettings.globalize_path(
		"res://.godot/codex_artifacts/feedback16_t2_t4_perk_hud"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		push_error("failed to create feedback16 T2/T4 capture directory: %s" % output_dir)
		quit(1)
		return

	var catalog := RuntimePerkCatalog.new()
	var icon_renderer := RecordingIconRenderer.new()
	var tooltip_overlay := RecordingTooltipOverlay.new()
	var registry := FakeRegistry.new()
	registry.modules = {
		"battle_view_layout": BattleViewLayout.new(),
		"character_info_overlay": tooltip_overlay,
		"runtime_perk_catalog": catalog,
		"runtime_perk_icon_renderer": icon_renderer,
		"runtime_perk_state": FakePerkState.new(),
	}
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := ProductionDrawHarness.new()
	canvas.registry = registry
	viewport.add_child(canvas)

	var target_rect := _target_rect(catalog, "heavenly_cape")
	if target_rect.size == Vector2.ZERO:
		push_error("visual fixture could not resolve the heavenly_cape slot")
		quit(1)
		return
	var idle := await _capture(
		viewport,
		canvas,
		icon_renderer,
		tooltip_overlay,
		Vector2.ZERO,
		90,
		output_dir.path_join("feedback16_t2_t4_idle_2020x1246.png")
	)
	var hover := await _capture(
		viewport,
		canvas,
		icon_renderer,
		tooltip_overlay,
		target_rect.get_center(),
		90,
		output_dir.path_join("feedback16_t2_t4_hover_2020x1246.png")
	)
	var static_lod := await _capture(
		viewport,
		canvas,
		icon_renderer,
		tooltip_overlay,
		target_rect.get_center(),
		48,
		output_dir.path_join("feedback16_t2_t4_static_lod_2020x1246.png")
	)

	var idle_image: Image = idle.get("image")
	var hover_image: Image = hover.get("image")
	var static_image: Image = static_lod.get("image")
	var slot_diff := _count_pixel_differences(idle_image, hover_image, target_rect.grow(5.0), Rect2(), 1)
	var outside_diff := _count_pixel_differences(
		idle_image,
		hover_image,
		Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)),
		target_rect.grow(8.0),
		3
	)
	if slot_diff < 24:
		push_error("UI-001 hover capture did not visibly react inside the target slot: diff=%d" % slot_diff)
		quit(1)
		return
	if outside_diff < 80:
		push_error("hover capture did not visibly paint the shared wrapped tooltip: diff=%d" % outside_diff)
		quit(1)
		return
	if (idle.get("draw_ids", []) as Array).size() != 6:
		push_error("idle production capture must draw exactly six owned Mugong icons")
		quit(1)
		return
	if not (hover.get("tooltip_payloads", []) as Array).size() > 0:
		push_error("hover production capture must route through the shared tooltip owner")
		quit(1)
		return
	if not BattleRenderQuality.is_fps_cap_lod_active():
		push_error("static LOD capture must run under the 48 FPS cap")
		quit(1)
		return
	if (static_lod.get("draw_ids", []) as Array).size() != 6:
		push_error("static LOD production capture must retain all six owned Mugong icons")
		quit(1)
		return
	if (static_lod.get("tooltip_payloads", []) as Array).is_empty():
		push_error("static LOD capture must retain the hovered shared tooltip")
		quit(1)
		return

	print(
		"feedback16_t2_t4_perk_hud_visual_qa: receipt slots=6 slot_diff=%d tooltip_diff=%d target=%s"
		% [slot_diff, outside_diff, str(target_rect)]
	)
	print("feedback16_t2_t4_perk_hud_visual_qa: production_owner=battle_scene_drawer")
	print("feedback16_t2_t4_perk_hud_visual_qa: captures=3")
	print("feedback16_t2_t4_perk_hud_visual_qa: output_dir=%s" % output_dir)
	print("feedback16_t2_t4_perk_hud_visual_qa: ok")
	LanguageSettings.set_test_locale_override("")
	viewport.queue_free()
	quit(0)


func _capture(
	viewport: SubViewport,
	canvas: ProductionDrawHarness,
	icon_renderer: RecordingIconRenderer,
	tooltip_overlay: RecordingTooltipOverlay,
	pointer_position: Vector2,
	max_fps: int,
	capture_path: String
) -> Dictionary:
	Engine.max_fps = max_fps
	icon_renderer.reset()
	tooltip_overlay.reset()
	var event := InputEventMouseMotion.new()
	event.position = pointer_position
	event.global_position = pointer_position
	viewport.push_input(event, true)
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(capture_path) != OK:
		push_error("failed to save feedback16 T2/T4 capture: %s" % capture_path)
		quit(1)
		return {}
	return {
		"draw_ids": icon_renderer.draw_ids.duplicate(),
		"image": image,
		"tooltip_payloads": tooltip_overlay.payloads.duplicate(true),
	}


func _target_rect(catalog: Object, target_id: String) -> Rect2:
	var game_layout := BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var renderer := RuntimePerkHudStripRenderer.new()
	var entries := renderer.build_strip_entries(SIX_OWNED_LEVELS, catalog)
	var layout := renderer.get_strip_layout(
		entries.size(),
		game_layout.get("game_offset", Vector2.ZERO),
		game_layout.get("game_size", Vector2.ZERO)
	)
	for entry_index in range(entries.size()):
		if str((entries[entry_index] as Dictionary).get("id", "")) == target_id:
			return renderer.get_strip_entry_rect(layout, entry_index)
	return Rect2()


func _count_pixel_differences(
	before: Image,
	after: Image,
	region: Rect2,
	excluded: Rect2,
	stride: int
) -> int:
	var left := maxi(0, int(floor(region.position.x)))
	var top := maxi(0, int(floor(region.position.y)))
	var right := mini(before.get_width(), int(ceil(region.end.x)))
	var bottom := mini(before.get_height(), int(ceil(region.end.y)))
	var count := 0
	for y in range(top, bottom, maxi(1, stride)):
		for x in range(left, right, maxi(1, stride)):
			if excluded.size != Vector2.ZERO and excluded.has_point(Vector2(x, y)):
				continue
			var a := before.get_pixel(x, y)
			var b := after.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) + absf(a.a - b.a) > 0.08:
				count += 1
	return count
