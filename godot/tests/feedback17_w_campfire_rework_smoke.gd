extends SceneTree

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerCampfirePresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_asset_catalog.gd"
)
const TowerCampfirePresentationState := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_state.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const FEEDBACK18_BA_PRODUCTION_FLAME_PATH := (
	"res://assets/sprites/tower/noncombat/campfire_presentation/"
	+ "campfire_five_color_flame_loop_autosprite_v1_4x4_16f_256.png"
)
const FEEDBACK18_BA_STATIONARY_FLAME_FIXTURE_ENV := (
	"FEEDBACK18_BA_FORCE_STATIONARY_FLAME_FIXTURE"
)
const FEEDBACK18_BA_ALPHA_THRESHOLD := 8.0 / 255.0
const FEEDBACK18_BA_RGBA_DELTA_THRESHOLD := 8.0 / 255.0
const FEEDBACK18_BA_CHANGED_PIXELS_MIN := 12000
const FEEDBACK18_BA_ALPHA_XOR_MIN := 500
const FEEDBACK18_BA_OUTER_BAND_CHANGED_MIN := 2800
const FEEDBACK18_BA_TOP_ALPHA_XOR_MIN := 30
const FEEDBACK18_BA_BOTTOM_ALPHA_XOR_MIN := 45
const FEEDBACK18_BA_LEFT_ALPHA_XOR_MIN := 110
const FEEDBACK18_BA_RIGHT_ALPHA_XOR_MIN := 110
const ACTION_RECTS: Array[Rect2] = [
	Rect2(132.0, 458.0, 496.0, 52.0),
	Rect2(132.0, 522.0, 496.0, 52.0),
	Rect2(132.0, 586.0, 496.0, 52.0),
]

var _failures: Array[String] = []
var _viewport: SubViewport = null
var _probe: CampfireDrawProbe = null
var _campfire_asset_bundle: Dictionary = {}


class CampfireDrawProbe:
	extends Node2D

	var renderer: Object = null
	var model: Dictionary = {}
	var presentation: Dictionary = {}
	var render_context: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		if renderer == null:
			return
		draw_count += 1
		renderer.call(
			"_draw_campfire_presentation",
			self,
			model,
			presentation,
			render_context
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_feedback18_ba_measured_anchor()
	_verify_feedback18_ba_promoted_flame_motion()
	_verify_feedback18_ba_frame_playback()
	_verify_vram_import_contract()
	_campfire_asset_bundle = _verify_asset_prewarm_contract()
	_verify_ignition_timeline_and_cleanup()
	await _build_surface()
	if _probe != null:
		await _verify_bitmap_art_states()
		_probe.model = _base_model()
		_probe.presentation = _base_presentation()
		await _verify_idle_mapping()
		await _verify_hover_and_press_motion()
	await _dispose_surface()
	if _failures.is_empty():
		print(
			"feedback17_w_campfire_button_seal: rows=3 primary=selected "
			+ "secondary=peer disabled=secondary_idle labels=live "
			+ "nine_patch=32x14 hit_rect=stable hover_lift=-5 press_offset=2"
		)
		print(
			"feedback17_w_campfire_rework_smoke: production_renderer=1 "
			+ "art=bitmap background=760x750 stages=dormant_gather_bloom_loop "
			+ "grid=4x4x16 vram=6 prewarm=atomic lifecycle=clean "
			+ "buttons=idle_hover_pressed removed_route_fixture=armed"
		)
		print(
			"feedback18_ba_campfire_finish_seal: anchor=measured_inner_rim "
			+ "playback=row_major_0_to_15 production_motion=banded "
			+ "approval=promoted stationary_fixture=armed"
		)
		print("feedback17_w_campfire_rework_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_feedback18_ba_measured_anchor() -> void:
	var renderer := TowerAscentFlowRenderer.new()
	_expect(
		renderer.has_method("build_campfire_bitmap_layout"),
		"Feedback18 BA-1 requires a measured campfire bitmap layout helper"
	)
	if not renderer.has_method("build_campfire_bitmap_layout"):
		return
	for body_scale in [0.98, 1.0, 1.04]:
		var layout: Dictionary = renderer.build_campfire_bitmap_layout(
			Vector2(380.0, 318.0),
			1.0,
			body_scale,
			1.0
		)
		var inner_source: Rect2 = layout.get(
			"brazier_inner_window_source_rect",
			Rect2()
		)
		var rim_source: Rect2 = layout.get("brazier_rim_band_source_rect", Rect2())
		var body_rect: Rect2 = layout.get("body_draw_rect", Rect2())
		var inner_rect: Rect2 = layout.get("brazier_inner_window_rect", Rect2())
		var rim_rect: Rect2 = layout.get("brazier_rim_band_rect", Rect2())
		var flame_rect: Rect2 = layout.get("flame_draw_rect", Rect2())
		_expect(
			inner_source == Rect2(108.0, 160.0, 296.0, 45.0)
			and rim_source == Rect2(108.0, 205.0, 296.0, 15.0),
			"Feedback18 BA-1 must retain the measured 512px bowl window and rim band"
		)
		_expect(
			body_rect.has_area()
			and inner_rect.has_area()
			and rim_rect.has_area()
			and flame_rect.has_area(),
			"Feedback18 BA-1 projected campfire layout must stay nonempty"
		)
		_expect(
			absf(flame_rect.get_center().x - inner_rect.get_center().x) < 0.01,
			"Feedback18 BA-1 flame must remain centered in the measured bowl window"
		)
		_expect(
			flame_rect.end.y >= rim_rect.position.y
			and flame_rect.end.y <= rim_rect.end.y,
			"Feedback18 BA-1 flame bottom must terminate inside the measured inner rim band"
		)
		var log_top_y := float(layout.get("lower_log_top_y", 0.0))
		_expect(
			flame_rect.end.y < log_top_y,
			"Feedback18 BA-1 flame must not intrude into the lower crossed-log band"
		)


func _verify_feedback18_ba_frame_playback() -> void:
	var state := TowerCampfirePresentationState.new()
	state.configure(true, [])
	_expect(state.ignite(), "Feedback18 BA-2 playback fixture must ignite")
	state.advance(0.5)
	state.advance(0.5)
	state.advance(0.081)
	var observed: Array[int] = []
	for _step in range(16):
		observed.append(int(state.build_visual_model([]).get("flame_frame_index", -1)))
		state.advance(0.081)
	var expected: Array[int] = []
	for index in range(16):
		expected.append(index)
	_expect(
		observed == expected,
		"Feedback18 BA-2 production clock must traverse row-major frames 0..15: %s"
		% str(observed)
	)


func _verify_feedback18_ba_promoted_flame_motion() -> void:
	var sheet_path := _feedback18_ba_flame_sheet_path()
	var image := Image.load_from_file(sheet_path)
	_expect(
		image != null and not image.is_empty(),
		"Feedback18 BA-2 promoted flame must be readable: %s" % sheet_path
	)
	if image == null or image.is_empty():
		return
	image.convert(Image.FORMAT_RGBA8)
	_expect(
		image.get_size() == Vector2i(1024, 1024),
		"Feedback18 BA-2 promoted flame must remain a 1024px 4x4 sheet"
	)
	if image.get_size() != Vector2i(1024, 1024):
		return
	var frames: Array[Image] = []
	var alpha_bboxes: Array[Rect2i] = []
	var stationary_fixture := (
		OS.get_environment(FEEDBACK18_BA_STATIONARY_FLAME_FIXTURE_ENV).strip_edges()
		== "1"
	)
	for frame_index in range(16):
		var source_frame_index := 0 if stationary_fixture else frame_index
		var frame := image.get_region(Rect2i(
			(source_frame_index % 4) * 256,
			floori(float(source_frame_index) / 4.0) * 256,
			256,
			256
		))
		frames.append(frame)
		var bbox := _feedback18_ba_alpha_bbox(frame)
		alpha_bboxes.append(bbox)
		_expect(bbox.has_area(), "Feedback18 BA-2 frame %d must be nonempty" % frame_index)
		_expect(
			_feedback18_ba_edge_alpha_count(frame) == 0,
			"Feedback18 BA-2 frame %d must retain transparent cell edges" % frame_index
		)

	var minimums := {
		"changed": 2147483647,
		"alpha_xor": 2147483647,
		"outer_changed": 2147483647,
		"top_xor": 2147483647,
		"bottom_xor": 2147483647,
		"left_xor": 2147483647,
		"right_xor": 2147483647,
	}
	for frame_index in range(16):
		var metrics := _feedback18_ba_pair_metrics(
			frames[frame_index],
			frames[(frame_index + 1) % 16]
		)
		for key in minimums.keys():
			minimums[key] = mini(int(minimums[key]), int(metrics.get(key, 0)))
	_expect(
		int(minimums["changed"]) >= FEEDBACK18_BA_CHANGED_PIXELS_MIN,
		"Feedback18 BA-2 adjacent RGBA motion is too weak: %s" % str(minimums)
	)
	_expect(
		int(minimums["alpha_xor"]) >= FEEDBACK18_BA_ALPHA_XOR_MIN,
		"Feedback18 BA-2 silhouette XOR is too weak: %s" % str(minimums)
	)
	_expect(
		int(minimums["outer_changed"]) >= FEEDBACK18_BA_OUTER_BAND_CHANGED_MIN,
		"Feedback18 BA-2 outer silhouette-band motion is too weak: %s" % str(minimums)
	)
	_expect(
		int(minimums["top_xor"]) >= FEEDBACK18_BA_TOP_ALPHA_XOR_MIN
		and int(minimums["bottom_xor"]) >= FEEDBACK18_BA_BOTTOM_ALPHA_XOR_MIN
		and int(minimums["left_xor"]) >= FEEDBACK18_BA_LEFT_ALPHA_XOR_MIN
		and int(minimums["right_xor"]) >= FEEDBACK18_BA_RIGHT_ALPHA_XOR_MIN,
		"Feedback18 BA-2 each outer band must move independently: %s" % str(minimums)
	)
	var bbox_span := 0
	for edge_index in range(4):
		var edge_min := 2147483647
		var edge_max := -2147483648
		for bbox in alpha_bboxes:
			var edge_values: Array[int] = [
				bbox.position.x,
				bbox.position.y,
				bbox.end.x,
				bbox.end.y,
			]
			var edge_value: int = edge_values[edge_index]
			edge_min = mini(edge_min, edge_value)
			edge_max = maxi(edge_max, edge_value)
		bbox_span += edge_max - edge_min
	_expect(
		bbox_span >= 15,
		"Feedback18 BA-2 whole silhouette bbox must vary across the loop: span=%d"
		% bbox_span
	)


func _feedback18_ba_flame_sheet_path() -> String:
	return ProjectSettings.globalize_path(FEEDBACK18_BA_PRODUCTION_FLAME_PATH)


func _feedback18_ba_alpha_bbox(image: Image) -> Rect2i:
	var left := image.get_width()
	var top := image.get_height()
	var right := -1
	var bottom := -1
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			if image.get_pixel(x, y).a <= FEEDBACK18_BA_ALPHA_THRESHOLD:
				continue
			left = mini(left, x)
			top = mini(top, y)
			right = maxi(right, x)
			bottom = maxi(bottom, y)
	return Rect2i(left, top, right - left + 1, bottom - top + 1) if right >= left else Rect2i()


func _feedback18_ba_edge_alpha_count(image: Image) -> int:
	var count := 0
	for x in range(image.get_width()):
		count += 1 if image.get_pixel(x, 0).a > FEEDBACK18_BA_ALPHA_THRESHOLD else 0
		count += 1 if image.get_pixel(x, image.get_height() - 1).a > FEEDBACK18_BA_ALPHA_THRESHOLD else 0
	for y in range(image.get_height()):
		count += 1 if image.get_pixel(0, y).a > FEEDBACK18_BA_ALPHA_THRESHOLD else 0
		count += 1 if image.get_pixel(image.get_width() - 1, y).a > FEEDBACK18_BA_ALPHA_THRESHOLD else 0
	return count


func _feedback18_ba_pair_metrics(first: Image, second: Image) -> Dictionary:
	var first_bbox := _feedback18_ba_alpha_bbox(first)
	var second_bbox := _feedback18_ba_alpha_bbox(second)
	var union_bbox := first_bbox.merge(second_bbox)
	var band := maxi(12, int(floor(mini(union_bbox.size.x, union_bbox.size.y) * 0.14)))
	var changed := 0
	var alpha_xor := 0
	var outer_changed := 0
	var top_xor := 0
	var bottom_xor := 0
	var left_xor := 0
	var right_xor := 0
	for y in range(256):
		for x in range(256):
			var first_color := first.get_pixel(x, y)
			var second_color := second.get_pixel(x, y)
			var pixel_changed := _feedback18_ba_color_changed(first_color, second_color)
			var pixel_alpha_xor := (
				(first_color.a > FEEDBACK18_BA_ALPHA_THRESHOLD)
				!= (second_color.a > FEEDBACK18_BA_ALPHA_THRESHOLD)
			)
			changed += 1 if pixel_changed else 0
			alpha_xor += 1 if pixel_alpha_xor else 0
			var in_top := y >= union_bbox.position.y and y < union_bbox.position.y + band and x >= union_bbox.position.x and x < union_bbox.end.x
			var in_bottom := y >= union_bbox.end.y - band and y < union_bbox.end.y and x >= union_bbox.position.x and x < union_bbox.end.x
			var in_left := x >= union_bbox.position.x and x < union_bbox.position.x + band and y >= union_bbox.position.y and y < union_bbox.end.y
			var in_right := x >= union_bbox.end.x - band and x < union_bbox.end.x and y >= union_bbox.position.y and y < union_bbox.end.y
			outer_changed += 1 if pixel_changed and (in_top or in_bottom or in_left or in_right) else 0
			top_xor += 1 if pixel_alpha_xor and in_top else 0
			bottom_xor += 1 if pixel_alpha_xor and in_bottom else 0
			left_xor += 1 if pixel_alpha_xor and in_left else 0
			right_xor += 1 if pixel_alpha_xor and in_right else 0
	return {
		"changed": changed,
		"alpha_xor": alpha_xor,
		"outer_changed": outer_changed,
		"top_xor": top_xor,
		"bottom_xor": bottom_xor,
		"left_xor": left_xor,
		"right_xor": right_xor,
	}


func _feedback18_ba_color_changed(first: Color, second: Color) -> bool:
	return (
		absf(first.r - second.r) > FEEDBACK18_BA_RGBA_DELTA_THRESHOLD
		or absf(first.g - second.g) > FEEDBACK18_BA_RGBA_DELTA_THRESHOLD
		or absf(first.b - second.b) > FEEDBACK18_BA_RGBA_DELTA_THRESHOLD
		or absf(first.a - second.a) > FEEDBACK18_BA_RGBA_DELTA_THRESHOLD
	)


func _build_surface() -> void:
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_probe = CampfireDrawProbe.new()
	_probe.renderer = TowerAscentFlowRenderer.new()
	_probe.model = _base_model()
	_probe.presentation = _base_presentation()
	_probe.render_context = {
		"node_modal_static_hud_lod": false,
		"campfire_presentation_assets": _campfire_asset_bundle,
	}
	_viewport.add_child(_probe)
	await process_frame
	await process_frame


func _verify_vram_import_contract() -> void:
	var catalog := TowerCampfirePresentationAssetCatalog.new()
	var asset_keys := catalog.get_asset_keys()
	_expect(asset_keys.size() == 6, "campfire manifest must own exactly six assets")
	for asset_key_value: Variant in asset_keys:
		var asset_key := str(asset_key_value)
		var path := str(catalog.resolve_declared_path(asset_key))
		var import_path := path + ".import"
		_expect(
			FileAccess.file_exists(path),
			"campfire production asset is missing: %s" % path
		)
		_expect(
			FileAccess.file_exists(import_path),
			"campfire import sidecar is missing: %s" % import_path
		)
		if not FileAccess.file_exists(import_path):
			continue
		var handle := FileAccess.open(import_path, FileAccess.READ)
		var import_text := handle.get_as_text() if handle != null else ""
		_expect(
			import_text.contains("compress/mode=2")
			and import_text.contains("compress/high_quality=true")
			and import_text.contains("\"vram_texture\": true")
			and import_text.contains("path.bptc=")
			and import_text.contains("path.astc=")
			and import_text.contains("s3tc_bptc")
			and import_text.contains("etc2_astc"),
			"campfire import must be high-quality BPTC/ASTC VRAM: %s" % asset_key
		)
	var contract: Dictionary = catalog.get_runtime_contract()
	_expect(
		int(contract.get("flame_columns", 0)) == 4
		and int(contract.get("flame_rows", 0)) == 4
		and int(contract.get("flame_frame_count", 0)) == 16
		and contract.get("flame_cell_size", Vector2i.ZERO) == Vector2i(256, 256)
		and is_equal_approx(
			float(contract.get("flame_frame_interval_sec", 0.0)),
			0.08
		),
		"AutoSprite flame grid/cadence must remain explicit 4x4/16f/256/0.08s"
	)


func _verify_asset_prewarm_contract() -> Dictionary:
	var catalog := TowerCampfirePresentationAssetCatalog.new()
	var first_bundle: Dictionary = catalog.prewarm_all()
	var first_debug: Dictionary = catalog.get_debug_state()
	_expect(
		bool(first_bundle.get("ready", false))
		and int(first_bundle.get("entry_count", 0)) == 6
		and int(first_bundle.get("expected_count", 0)) == 6
		and not bool(first_bundle.get("fallback_to_procedural", true)),
		"approved campfire bundle must prewarm atomically; removed route must RED"
	)
	_expect(
		int(first_debug.get("filesystem_probe_count", 0)) == 6
		and int(first_debug.get("resource_load_count", 0)) == 6,
		"campfire cold prewarm must resolve every asset exactly once"
	)
	var textures_value: Variant = first_bundle.get("textures", {})
	if textures_value is Dictionary:
		var textures := textures_value as Dictionary
		for asset_key_value: Variant in catalog.get_asset_keys():
			var asset_key := str(asset_key_value)
			var texture := textures.get(asset_key, null) as Texture2D
			_expect(texture != null, "campfire texture missing after prewarm: %s" % asset_key)
			if texture != null:
				_expect(
					texture.get_class() == "CompressedTexture2D",
					"campfire runtime texture must consume its imported VRAM resource: %s class=%s path=%s"
					% [asset_key, texture.get_class(), texture.resource_path]
				)
	var second_bundle: Dictionary = catalog.prewarm_all()
	var second_debug: Dictionary = catalog.get_debug_state()
	_expect(
		bool(second_bundle.get("cache_hit", false))
		and int(second_debug.get("filesystem_probe_count", 0)) == 6
		and int(second_debug.get("resource_load_count", 0)) == 6,
		"campfire warm lookup must not repeat filesystem/resource work"
	)
	return first_bundle


func _verify_ignition_timeline_and_cleanup() -> void:
	var state := TowerCampfirePresentationState.new()
	state.configure(true, ["불씨가 이상하게 흔들린다."])
	var dormant: Dictionary = state.build_visual_model([])
	_expect(
		str(dormant.get("ignition_stage", "")) == "dormant"
		and int(dormant.get("flame_frame_index", 0)) == -1,
		"campfire must open with body-only dormant projection"
	)
	_expect(state.ignite(), "production campfire ignition must accept the dormant click")
	state.advance(0.36)
	var gather: Dictionary = state.build_visual_model([])
	_expect(
		str(gather.get("ignition_stage", "")) == "gather"
		and is_equal_approx(float(gather.get("wisp_tween_progress", 0.0)), 0.5),
		"three-wisp gather must own the first 0.72 seconds"
	)
	state.advance(0.42)
	var bloom: Dictionary = state.build_visual_model([])
	_expect(
		str(bloom.get("ignition_stage", "")) == "bloom"
		and float(bloom.get("ignition_bloom_progress", 0.0)) > 0.0,
		"five-color bloom must follow wisp convergence"
	)
	state.advance(0.42)
	var loop: Dictionary = state.build_visual_model([])
	_expect(
		str(loop.get("ignition_stage", "")) == "loop"
		and int(loop.get("flame_frame_index", -1)) >= 0,
		"campfire must settle into the fixed-grid flame loop"
	)
	var snapshot: Dictionary = state.export_state()
	var restored := TowerCampfirePresentationState.new()
	restored.configure(true, ["불씨가 이상하게 흔들린다."])
	_expect(
		restored.restore_state(snapshot)
		and str(restored.get_debug_state().get("ignition_stage", "")) == "loop",
		"campfire snapshot restore must retain the ignition clock"
	)
	restored.reset()
	var cleared: Dictionary = restored.get_debug_state()
	_expect(
		str(cleared.get("phase", "")) == "closed"
		and str(cleared.get("ignition_stage", "")) == "dormant"
		and not bool(cleared.get("wisp_active", true)),
		"node close/run reset must clear the loop and all wisps"
	)


func _verify_bitmap_art_states() -> void:
	var dormant := _base_presentation()
	dormant["phase"] = "dormant"
	dormant["menu_visible"] = false
	dormant["ignition_stage"] = "dormant"
	dormant["flame_frame_index"] = -1
	_probe.presentation = dormant
	var dormant_receipt := await _redraw_art_receipt()
	_expect(
		str(dormant_receipt.get("render_mode", "")) == "bitmap"
		and bool(dormant_receipt.get("bundle_ready", false))
		and int(dormant_receipt.get("body_bitmap_draw_count", 0)) == 1
		and int(dormant_receipt.get("wisp_bitmap_draw_count", -1)) == 0
		and int(dormant_receipt.get("flame_bitmap_draw_count", -1)) == 0
		and int(dormant_receipt.get("procedural_fire_draw_count", -1)) == 0,
		"dormant bitmap state must draw only the approved unlit hearth"
	)

	var gather := dormant.duplicate(true)
	gather["phase"] = "intro"
	gather["ignition_stage"] = "gather"
	gather["wisp_tween_progress"] = 0.58
	gather["ignition_bloom_progress"] = 0.0
	gather["flame_frame_index"] = 0
	_probe.presentation = gather
	var gather_receipt := await _redraw_art_receipt()
	_expect(
		str(gather_receipt.get("render_mode", "")) == "bitmap"
		and int(gather_receipt.get("wisp_bitmap_draw_count", 0)) == 3
		and int(gather_receipt.get("wisp_light_draw_count", 0)) == 3
		and int(gather_receipt.get("flame_bitmap_draw_count", -1)) == 0,
		"gather state must tween exactly three modular light-based wisps"
	)

	var bloom := gather.duplicate(true)
	bloom["ignition_stage"] = "bloom"
	bloom["wisp_tween_progress"] = 1.0
	bloom["ignition_bloom_progress"] = 0.5
	_probe.presentation = bloom
	var bloom_receipt := await _redraw_art_receipt()
	_expect(
		int(bloom_receipt.get("wisp_bitmap_draw_count", 0)) == 3
		and int(bloom_receipt.get("flame_bitmap_draw_count", 0)) == 1
		and int(bloom_receipt.get("flame_frame_index", -1)) == 0,
		"bloom must cross-fade converged wisps into AutoSprite frame zero"
	)

	var loop := gather.duplicate(true)
	loop["phase"] = "menu"
	loop["ignition_stage"] = "loop"
	loop["wisp_tween_progress"] = 1.0
	loop["ignition_bloom_progress"] = 1.0
	loop["flame_frame_index"] = 7
	_probe.presentation = loop
	var loop_receipt := await _redraw_art_receipt()
	_expect(
		int(loop_receipt.get("wisp_bitmap_draw_count", -1)) == 0
		and int(loop_receipt.get("flame_bitmap_draw_count", 0)) == 1
		and int(loop_receipt.get("flame_frame_index", -1)) == 7
		and loop_receipt.get("flame_grid", Vector2i.ZERO) == Vector2i(4, 4)
		and int(loop_receipt.get("flame_frame_count", 0)) == 16
		and loop_receipt.get("flame_cell_size", Vector2i.ZERO) == Vector2i(256, 256),
		"loop must hide wisps and draw the declared 4x4/16f atlas cell"
	)


func _redraw_art_receipt() -> Dictionary:
	_probe.queue_redraw()
	await process_frame
	await process_frame
	var value: Variant = _probe.renderer.call("get_last_campfire_art_draw_receipt")
	return value as Dictionary if value is Dictionary else {}


func _verify_idle_mapping() -> void:
	var receipts := await _redraw_receipts()
	_expect(receipts.size() == 3, "campfire menu must draw exactly three action rows")
	if receipts.size() != 3:
		return
	var expected_keys := [
		"primary_idle_v1",
		"secondary_idle_v1",
		"secondary_idle_v1",
	]
	for index in range(3):
		var receipt: Dictionary = receipts[index]
		_expect_unified_route(receipt, "idle row %d" % index)
		_expect(
			str(receipt.get("texture_key", "")) == expected_keys[index],
			"campfire idle row %d must map to %s" % [index, expected_keys[index]]
		)
		_expect(
			_rect_equal(receipt.get("hit_rect", Rect2()), ACTION_RECTS[index])
			and _rect_equal(receipt.get("draw_rect", Rect2()), ACTION_RECTS[index]),
			"campfire idle row %d must retain its production hit/draw rect" % index
		)
		_expect(
			bool(receipt.get("live_text", false))
			and str(receipt.get("label", ""))
			== str((_probe.model.get("actions", []) as Array)[index].get("label", "")),
			"campfire row %d must retain its live localized label" % index
		)
	_expect(
		str(receipts[0].get("kind", "")) == "primary"
		and str(receipts[1].get("kind", "")) == "secondary"
		and str(receipts[2].get("kind", "")) == "secondary",
		"selected campfire row must be primary while peer rows remain secondary"
	)
	_expect(
		not bool(receipts[1].get("enabled", true))
		and str(receipts[1].get("state", "")) == "idle",
		"disabled campfire row must use the disabled secondary idle presentation"
	)


func _verify_hover_and_press_motion() -> void:
	var interactions: Array = _probe.model.get("interaction_visuals", [])
	interactions[2] = {"hover_blend": 1.0, "pressed": false}
	_probe.model["interaction_visuals"] = interactions
	var hover_receipts := await _redraw_receipts()
	if hover_receipts.size() != 3:
		_expect(false, "campfire hover draw must retain three rows")
		return
	var hover_receipt: Dictionary = hover_receipts[2]
	_expect_unified_route(hover_receipt, "hover row")
	_expect(
		str(hover_receipt.get("texture_key", "")) == "secondary_hover_v1"
		and str(hover_receipt.get("state", "")) == "hover",
		"campfire peer hover must consume the approved secondary hover texture"
	)
	_expect(
		_rect_equal(hover_receipt.get("hit_rect", Rect2()), ACTION_RECTS[2])
		and _rect_equal(
			hover_receipt.get("draw_rect", Rect2()),
			Rect2(ACTION_RECTS[2].position + Vector2(0.0, -5.0), ACTION_RECTS[2].size)
		),
		"campfire hover must lift only the visual rect while preserving the hit rect"
	)

	interactions = _probe.model.get("interaction_visuals", [])
	interactions[2] = {"hover_blend": 1.0, "pressed": true}
	_probe.model["interaction_visuals"] = interactions
	var press_receipts := await _redraw_receipts()
	if press_receipts.size() != 3:
		_expect(false, "campfire pressed draw must retain three rows")
		return
	var press_receipt: Dictionary = press_receipts[2]
	_expect_unified_route(press_receipt, "pressed row")
	_expect(
		str(press_receipt.get("texture_key", "")) == "secondary_pressed_v1"
		and str(press_receipt.get("state", "")) == "pressed",
		"campfire peer press must consume the approved secondary pressed texture"
	)
	_expect(
		_rect_equal(press_receipt.get("hit_rect", Rect2()), ACTION_RECTS[2])
		and _rect_equal(
			press_receipt.get("draw_rect", Rect2()),
			Rect2(ACTION_RECTS[2].position + Vector2(0.0, -3.0), ACTION_RECTS[2].size)
		),
		"campfire press must add the UI-001 +2px offset without moving the hit rect"
	)


func _redraw_receipts() -> Array[Dictionary]:
	_probe.queue_redraw()
	await process_frame
	await process_frame
	var value: Variant = _probe.renderer.call(
		"get_last_campfire_button_draw_receipts"
	)
	var receipts: Array[Dictionary] = []
	if value is Array:
		for receipt_value: Variant in value:
			if receipt_value is Dictionary:
				receipts.append((receipt_value as Dictionary).duplicate(true))
	return receipts


func _base_model() -> Dictionary:
	return {
		"content_scale": 1.0,
		"content_offset": Vector2.ZERO,
		"title": "모닥불",
		"status_text": "",
		"selected_index": 0,
		"has_pointer_visuals": true,
		"interaction_visuals": [
			{"hover_blend": 0.0, "pressed": false},
			{"hover_blend": 0.0, "pressed": false},
			{"hover_blend": 0.0, "pressed": false},
		],
		"actions": [
			{
				"id": "rest:recover",
				"label": "잠시 쉬어 간다",
				"cost_text": "무료",
				"enabled": true,
			},
			{
				"id": "rest:cook_banana",
				"label": "바나나를 굽는다",
				"cost_text": "바나나 필요",
				"enabled": false,
			},
			{
				"id": "rest:leave",
				"label": "길을 떠난다",
				"cost_text": "",
				"enabled": true,
			},
		],
	}


func _base_presentation() -> Dictionary:
	return {
		"phase": "menu",
		"fire_rect": Rect2(294.0, 232.0, 172.0, 172.0),
		"flame_intensity": 1.0,
		"elapsed_sec": 0.0,
		"ignition_stage": "loop",
		"ignition_elapsed_sec": 1.52,
		"wisp_tween_progress": 1.0,
		"ignition_bloom_progress": 1.0,
		"flame_frame_index": 5,
		"rainbow_glow": true,
		"rpg_dialogue": {"enabled": false},
		"dialogue_text": "",
		"menu_visible": true,
		"action_rects": ACTION_RECTS.duplicate(),
	}


func _expect_unified_route(receipt: Dictionary, label: String) -> void:
	_expect(
		str(receipt.get("route", "")) == "unified_nine_patch"
		and bool(receipt.get("nine_patch", false)),
		"%s must use the approved unified nine-patch route; deliberate removal must RED"
		% label
	)


func _rect_equal(a: Rect2, b: Rect2) -> bool:
	return a.position.is_equal_approx(b.position) and a.size.is_equal_approx(b.size)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _dispose_surface() -> void:
	if _viewport != null:
		_viewport.queue_free()
		await process_frame
	_viewport = null
	_probe = null
