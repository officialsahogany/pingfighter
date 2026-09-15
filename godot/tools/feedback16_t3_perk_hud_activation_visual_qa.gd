extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkHudStripRenderer := preload(
	"res://scripts/hud/runtime_perk_hud_strip_renderer.gd"
)
const RuntimePerkHudActivationFxHost := preload(
	"res://scripts/hud/runtime_perk_hud_activation_fx_host.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
# 22-9 강도 3단 + 맨 앞의 DE-1 재현 기준선. 이름은 호스트 상수를 그대로 따라가
# 락스텝을 유지한다. 첫 칸이 있어야 "무엇 대비 강해졌는가"가 한 장에 남는다.
const TIER_ORDER: Array[String] = [
	RuntimePerkHudActivationFxHost.TIER_DE1_REFERENCE,
	RuntimePerkHudActivationFxHost.TIER_SOFT,
	RuntimePerkHudActivationFxHost.TIER_MEDIUM,
	RuntimePerkHudActivationFxHost.TIER_STRONG,
]
const OWNED_LEVELS := {
	"sensor": 1,
	"item_caffeine": 1,
}
const MYTHIC_LEVELS := {
	"megingjord": 1,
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

	var drawer: Object = BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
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
	var baseline_dir := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--output-dir="):
			output_dir = argument.substr("--output-dir=".length())
		elif argument.begins_with("--baseline-dir="):
			baseline_dir = argument.substr("--baseline-dir=".length())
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
	perk_state.notify_runtime_perk_activated("item_caffeine", "duration_extended")
	var acquisition := await _capture(
		viewport,
		canvas,
		icon_renderer,
		90,
		output_dir.path_join("feedback20_de_activation_acquisition_2020x1246.png")
	)
	var acquisition_status: Dictionary = canvas.drawer.get_perk_hud_activation_fx_status_for_test()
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

	var mythic_state := RuntimePerkState.new()
	mythic_state.runtime_skill_levels = MYTHIC_LEVELS.duplicate(true)
	var mythic_registry := FakeRegistry.new()
	mythic_registry.modules = {
		"battle_view_layout": BattleViewLayout.new(),
		"runtime_perk_catalog": catalog,
		"runtime_perk_icon_renderer": icon_renderer,
		"runtime_perk_state": mythic_state,
	}
	var mythic_viewport := SubViewport.new()
	mythic_viewport.size = VIEW_SIZE
	mythic_viewport.transparent_bg = false
	mythic_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(mythic_viewport)
	var mythic_canvas := ProductionDrawHarness.new()
	mythic_canvas.registry = mythic_registry
	mythic_viewport.add_child(mythic_canvas)
	var mythic_target_rect := _target_rect_for_levels(catalog, "megingjord", MYTHIC_LEVELS)
	var mythic_idle := await _capture(mythic_viewport, mythic_canvas, icon_renderer, 90, "")
	mythic_state.notify_runtime_perk_activated("megingjord", "muhon_waived")
	var mythic := await _capture(
		mythic_viewport,
		mythic_canvas,
		icon_renderer,
		90,
		output_dir.path_join("feedback20_de_activation_mythic_2020x1246.png")
	)
	var mythic_status: Dictionary = mythic_canvas.drawer.get_perk_hud_activation_fx_status_for_test()

	# 22-9 강도 3단 비교. 같은 슬롯·같은 프레임 조건에서 단수만 바꿔 3장을 뽑는다.
	# 최종 단수는 사용자 판정이므로 여기서 한 장을 고르지 않는다.
	var tier_images: Array[Image] = []
	var tier_amounts: Array[int] = []
	for tier_name: String in TIER_ORDER:
		canvas.drawer.suspend_runtime_perk_activation_fx(registry)
		await process_frame
		canvas.drawer.set_perk_hud_activation_fx_intensity_tier_for_test(tier_name)
		perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
		var tier_capture := await _capture(
			viewport,
			canvas,
			icon_renderer,
			90,
			output_dir.path_join("feedback22_ca_tier_%s_2020x1246.png" % tier_name)
		)
		var tier_image_value: Variant = tier_capture.get("image")
		if not (tier_image_value is Image):
			return
		tier_images.append(tier_image_value as Image)
		var tier_status: Dictionary = (
			canvas.drawer.get_perk_hud_activation_fx_status_for_test()
		)
		if str(tier_status.get("intensity_tier", "")) != tier_name:
			_fail(
				"tier switch did not reach the production host: expected=%s actual=%s"
				% [tier_name, str(tier_status.get("intensity_tier", ""))]
			)
			return
		tier_amounts.append(int(tier_status.get("last_ember_amount", 0)))

	# 프레임 비용 before/after. 벽시계는 max_fps 페이싱에 묻히므로 뷰포트의
	# 실측 렌더 타임을 쓴다. DE-1 재현 단수와 3단을 같은 프로세스에서 잰다.
	var cost_tiers: Array[String] = [
		RuntimePerkHudActivationFxHost.TIER_DE1_REFERENCE,
		RuntimePerkHudActivationFxHost.TIER_SOFT,
		RuntimePerkHudActivationFxHost.TIER_MEDIUM,
		RuntimePerkHudActivationFxHost.TIER_STRONG,
	]
	var idle_cost := await _measure_render_cost(viewport, canvas, registry, perk_state, "", false)
	var cost_report: Array[String] = []
	for tier_name: String in cost_tiers:
		var peak_cost := await _measure_render_cost(
			viewport, canvas, registry, perk_state, tier_name, true
		)
		cost_report.append("%s=%.3fms" % [tier_name, peak_cost])
	print(
		"feedback22_ca_frame_cost: idle=%.3fms peak %s"
		% [idle_cost, " ".join(cost_report)]
	)

	canvas.drawer.set_perk_hud_activation_fx_intensity_tier_for_test(
		RuntimePerkHudActivationFxHost.ACTIVE_INTENSITY_TIER
	)
	Engine.max_fps = previous_max_fps

	var idle_image: Image = idle.get("image")
	var normal_image: Image = normal.get("image")
	var acquisition_image: Image = acquisition.get("image")
	var static_image: Image = static_lod.get("image")
	var mythic_idle_image: Image = mythic_idle.get("image")
	var mythic_image: Image = mythic.get("image")
	var effect_region := target_rect.grow(52.0)
	var acquisition_rect := _target_rect(catalog, "item_caffeine")
	var mythic_region := mythic_target_rect.grow(52.0)
	var normal_diff := _count_pixel_differences(idle_image, normal_image, effect_region)
	var acquisition_diff := _count_pixel_differences(
		idle_image,
		acquisition_image,
		acquisition_rect.grow(52.0)
	)
	var static_diff := _count_pixel_differences(idle_image, static_image, effect_region)
	var mythic_diff := _count_pixel_differences(mythic_idle_image, mythic_image, mythic_region)
	if normal_diff < 40:
		_fail("normal activation capture did not visibly change the source slot: diff=%d" % normal_diff)
		return
	if acquisition_diff < 32:
		_fail("acquisition-family activation capture did not visibly change its slot: diff=%d" % acquisition_diff)
		return
	if mythic_diff < 32:
		_fail("mythic-family activation capture did not visibly change its slot: diff=%d" % mythic_diff)
		return
	if static_diff < 24:
		_fail("static-LOD activation must remain visibly reduced, not disappear: diff=%d" % static_diff)
		return
	if int(normal_status.get("event_trigger_count", 0)) != 1:
		_fail("normal production capture must consume exactly one activation")
		return
	if int(normal_status.get("last_particle_amount", 0)) != 10:
		_fail("normal production capture must use the restrained particle amount")
		return
	if not is_equal_approx(float(normal_status.get("last_motion_scale", 0.0)), 1.0):
		_fail("normal production capture must retain shader motion")
		return
	if not BattleRenderQuality.is_fps_cap_lod_active():
		_fail("static capture must run under the 48 FPS-cap LOD")
		return
	if int(static_status.get("event_trigger_count", 0)) != 3:
		_fail("static production capture must consume the third activation")
		return
	if int(static_status.get("last_particle_amount", 0)) != 4:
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
	if str(normal_status.get("last_palette_family", "")) != "mobility":
		_fail("sensor production capture must use the mobility palette")
		return
	if str(acquisition_status.get("last_palette_family", "")) != "acquisition":
		_fail("item production capture must use the acquisition palette")
		return
	if str(mythic_status.get("last_palette_family", "")) != "mythic":
		_fail("Megin production capture must use the mythic palette")
		return
	var palette: Dictionary = RuntimePerkHudStripRenderer.get_activation_fx_palette()
	var mobility_pixels := _count_palette_delta_pixels(
		idle_image,
		normal_image,
		effect_region,
		palette.get("mobility", Color.WHITE)
	)
	var acquisition_pixels := _count_palette_delta_pixels(
		idle_image,
		acquisition_image,
		acquisition_rect.grow(52.0),
		palette.get("acquisition", Color.WHITE)
	)
	var mythic_pixels := _count_palette_delta_pixels(
		mythic_idle_image,
		mythic_image,
		mythic_region,
		palette.get("mythic", Color.WHITE)
	)
	if mini(mobility_pixels, mini(acquisition_pixels, mythic_pixels)) < 12:
		_fail(
			"all three catalog-family captures need visible hue pixels: mobility=%d acquisition=%d mythic=%d"
			% [mobility_pixels, acquisition_pixels, mythic_pixels]
		)
		return
	var baseline_diff := -1
	if not baseline_dir.is_empty():
		var baseline_idle := Image.load_from_file(
			baseline_dir.path_join("feedback16_t3_idle_2020x1246.png")
		)
		var baseline_peak := Image.load_from_file(
			baseline_dir.path_join("feedback16_t3_activation_2020x1246.png")
		)
		if baseline_idle == null or baseline_idle.is_empty() or baseline_peak == null or baseline_peak.is_empty():
			_fail("baseline comparison images are missing or unreadable: %s" % baseline_dir)
			return
		baseline_diff = _count_pixel_differences(baseline_idle, baseline_peak, effect_region)
		# 22-9 는 FB20-18 의 극성 반전이다. DE-1 은 "점등 면적이 줄어야 한다"를
		# 게이트로 걸었지만 이번 요구는 정반대이므로 게이트도 뒤집는다.
		# 이건 tests/ 의 CI 씰이 아니라 tools/ 의 QA 게이트다.
		if normal_diff <= baseline_diff:
			_fail(
				"candidate peak lit area must grow: baseline=%d candidate=%d"
				% [baseline_diff, normal_diff]
			)
			return
		if not _save_pair_strip(
			baseline_peak,
			normal_image,
			effect_region,
			output_dir.path_join("feedback20_de_before_after_peak_comparison.png")
		):
			return
	if not _save_family_strip(
		normal_image,
		target_rect.grow(4.0),
		acquisition_image,
		acquisition_rect.grow(4.0),
		mythic_image,
		mythic_target_rect.grow(4.0),
		output_dir.path_join("feedback20_de_three_family_peak_strip.png")
	):
		return
	var tier_diffs: Array[int] = []
	for tier_image: Image in tier_images:
		tier_diffs.append(_count_pixel_differences(idle_image, tier_image, effect_region))
	# DE-1 재현 → 약 → 중 → 강 순으로 점등 면적이 엄격히 커져야 한다. 첫 칸 대비
	# 커지지 않으면 22-9 의 강화 요구가 픽셀에서 성립하지 않은 것이다.
	for tier_index in range(1, tier_diffs.size()):
		if tier_diffs[tier_index] <= tier_diffs[tier_index - 1]:
			_fail(
				"intensity tiers must be strictly increasing in lit area: %s=%d then %s=%d"
				% [
					TIER_ORDER[tier_index - 1],
					tier_diffs[tier_index - 1],
					TIER_ORDER[tier_index],
					tier_diffs[tier_index],
				]
			)
			return
	if not _save_tier_strip(
		tier_images,
		target_rect.grow(64.0),
		output_dir.path_join("feedback22_ca_tier_comparison_strip.png")
	):
		return
	var tier_diff_report: Array[String] = []
	for tier_index in range(TIER_ORDER.size()):
		tier_diff_report.append("%s=%d" % [TIER_ORDER[tier_index], tier_diffs[tier_index]])
	print(
		"feedback22_ca_intensity_tiers: lit_area %s embers=%s"
		% [" ".join(tier_diff_report), str(tier_amounts)]
	)
	print(
		"feedback22_ca_intensity_tiers: production_default=%s (user decision pending)"
		% RuntimePerkHudActivationFxHost.ACTIVE_INTENSITY_TIER
	)

	print(
		"feedback16_t3_perk_hud_activation_visual_qa: receipt baseline_diff=%d normal_diff=%d acquisition_diff=%d mythic_diff=%d static_diff=%d"
		% [baseline_diff, normal_diff, acquisition_diff, mythic_diff, static_diff]
	)
	print(
		"feedback16_t3_perk_hud_activation_visual_qa: palette_pixels mobility=%d acquisition=%d mythic=%d"
		% [mobility_pixels, acquisition_pixels, mythic_pixels]
	)
	print("feedback16_t3_perk_hud_activation_visual_qa: production_owner=battle_scene_drawer")
	print(
		"feedback16_t3_perk_hud_activation_visual_qa: captures=%d"
		% (12 if not baseline_dir.is_empty() else 11)
	)
	print("feedback16_t3_perk_hud_activation_visual_qa: output_dir=%s" % output_dir)
	print("feedback16_t3_perk_hud_activation_visual_qa: ok")
	viewport.queue_free()
	mythic_viewport.queue_free()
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
	if image == null or image.is_empty():
		_fail("failed to save feedback16 T3 capture: %s" % capture_path)
		return {}
	if not capture_path.is_empty() and image.save_png(capture_path) != OK:
		_fail("failed to save feedback16 T3 capture: %s" % capture_path)
		return {}
	return {
		"draw_ids": icon_renderer.draw_ids.duplicate(),
		"image": image,
	}


func _target_rect(catalog: Object, target_id: String) -> Rect2:
	return _target_rect_for_levels(catalog, target_id, OWNED_LEVELS)


func _target_rect_for_levels(catalog: Object, target_id: String, levels: Dictionary) -> Rect2:
	var game_layout := BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var renderer := RuntimePerkHudStripRenderer.new()
	var entries := renderer.build_strip_entries(levels, catalog)
	var layout := renderer.get_strip_layout(
		entries.size(),
		game_layout.get("game_offset", Vector2.ZERO),
		game_layout.get("game_size", Vector2.ZERO)
	)
	for entry_index in range(entries.size()):
		if str((entries[entry_index] as Dictionary).get("id", "")) == target_id:
			return renderer.get_strip_entry_rect(layout, entry_index)
	return Rect2()


func _count_palette_delta_pixels(before: Image, after: Image, region: Rect2, target: Color) -> int:
	var bounds := _image_region_bounds(before, region)
	var target_vector := Vector3(target.r, target.g, target.b).normalized()
	var count := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var before_pixel := before.get_pixel(x, y)
			var after_pixel := after.get_pixel(x, y)
			var delta := Vector3(
				maxf(0.0, after_pixel.r - before_pixel.r),
				maxf(0.0, after_pixel.g - before_pixel.g),
				maxf(0.0, after_pixel.b - before_pixel.b)
			)
			if delta.length() > 0.05 and delta.normalized().dot(target_vector) > 0.88:
				count += 1
	return count


func _image_region_bounds(image: Image, region: Rect2) -> Rect2i:
	var left := maxi(0, int(floor(region.position.x)))
	var top := maxi(0, int(floor(region.position.y)))
	var right := mini(image.get_width(), int(ceil(region.end.x)))
	var bottom := mini(image.get_height(), int(ceil(region.end.y)))
	return Rect2i(left, top, maxi(0, right - left), maxi(0, bottom - top))


func _save_pair_strip(before: Image, after: Image, region: Rect2, path: String) -> bool:
	var bounds := _image_region_bounds(before, region)
	var before_crop := before.get_region(bounds)
	var after_crop := after.get_region(bounds)
	before_crop.convert(Image.FORMAT_RGBA8)
	after_crop.convert(Image.FORMAT_RGBA8)
	var strip := Image.create(bounds.size.x * 2, bounds.size.y, false, Image.FORMAT_RGBA8)
	strip.blit_rect(before_crop, Rect2i(Vector2i.ZERO, bounds.size), Vector2i.ZERO)
	strip.blit_rect(after_crop, Rect2i(Vector2i.ZERO, bounds.size), Vector2i(bounds.size.x, 0))
	if strip.save_png(path) != OK:
		_fail("failed to save before/after peak comparison: %s" % path)
		return false
	return true


func _save_family_strip(
	mobility: Image,
	mobility_region: Rect2,
	acquisition: Image,
	acquisition_region: Rect2,
	mythic: Image,
	mythic_region: Rect2,
	path: String
) -> bool:
	var mobility_bounds := _image_region_bounds(mobility, mobility_region)
	var acquisition_bounds := _image_region_bounds(acquisition, acquisition_region)
	var mythic_bounds := _image_region_bounds(mythic, mythic_region)
	var cell_size := Vector2i(
		mini(mobility_bounds.size.x, mini(acquisition_bounds.size.x, mythic_bounds.size.x)),
		mini(mobility_bounds.size.y, mini(acquisition_bounds.size.y, mythic_bounds.size.y))
	)
	var mobility_crop := mobility.get_region(Rect2i(mobility_bounds.position, cell_size))
	var acquisition_crop := acquisition.get_region(Rect2i(acquisition_bounds.position, cell_size))
	var mythic_crop := mythic.get_region(Rect2i(mythic_bounds.position, cell_size))
	mobility_crop.convert(Image.FORMAT_RGBA8)
	acquisition_crop.convert(Image.FORMAT_RGBA8)
	mythic_crop.convert(Image.FORMAT_RGBA8)
	var strip := Image.create(cell_size.x * 3, cell_size.y, false, Image.FORMAT_RGBA8)
	strip.blit_rect(mobility_crop, Rect2i(Vector2i.ZERO, cell_size), Vector2i.ZERO)
	strip.blit_rect(acquisition_crop, Rect2i(Vector2i.ZERO, cell_size), Vector2i(cell_size.x, 0))
	strip.blit_rect(mythic_crop, Rect2i(Vector2i.ZERO, cell_size), Vector2i(cell_size.x * 2, 0))
	if strip.save_png(path) != OK:
		_fail("failed to save three-family peak strip: %s" % path)
		return false
	return true


# 활성 구간의 뷰포트 실측 렌더 타임(CPU+GPU) 평균을 ms 로 돌려준다.
# activate=false 면 발동 없이 유휴 비용만 잰다(GRT-043 확인용).
func _measure_render_cost(
	viewport: SubViewport,
	canvas: ProductionDrawHarness,
	registry: FakeRegistry,
	perk_state: RuntimePerkState,
	tier_name: String,
	activate: bool
) -> float:
	const ROUNDS := 6
	const FRAMES_PER_ROUND := 14
	var viewport_rid := viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	if not tier_name.is_empty():
		canvas.drawer.set_perk_hud_activation_fx_intensity_tier_for_test(tier_name)
	var total_ms := 0.0
	var samples := 0
	for _round_index in range(ROUNDS):
		canvas.drawer.suspend_runtime_perk_activation_fx(registry)
		await process_frame
		if activate:
			perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
		for _frame_index in range(FRAMES_PER_ROUND):
			canvas.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			total_ms += (
				RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
				+ RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
			)
			samples += 1
	RenderingServer.viewport_set_measure_render_time(viewport_rid, false)
	if samples == 0:
		return 0.0
	return total_ms / float(samples)


# 약/중/강 3단을 같은 크롭으로 가로로 붙인다. 사용자 판정용 단일 이미지다.
func _save_tier_strip(tier_images: Array[Image], region: Rect2, path: String) -> bool:
	if tier_images.size() != TIER_ORDER.size():
		_fail(
			"tier strip needs %d captures, got %d"
			% [TIER_ORDER.size(), tier_images.size()]
		)
		return false
	var bounds := _image_region_bounds(tier_images[0], region)
	var cell_size := bounds.size
	var strip := Image.create(
		cell_size.x * tier_images.size(), cell_size.y, false, Image.FORMAT_RGBA8
	)
	for tier_index in range(tier_images.size()):
		var crop := tier_images[tier_index].get_region(Rect2i(bounds.position, cell_size))
		crop.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(
			crop, Rect2i(Vector2i.ZERO, cell_size), Vector2i(cell_size.x * tier_index, 0)
		)
	if strip.save_png(path) != OK:
		_fail("failed to save intensity tier comparison strip: %s" % path)
		return false
	return true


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
