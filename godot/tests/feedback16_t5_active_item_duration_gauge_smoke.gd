extends SceneTree

# expect-zero-object-leaks

const SustainedGauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")
const Stack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")
const Pillar := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const DashBody := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const ChosikRenderer := preload("res://scripts/characters/dalji_vision_chosik_renderer.gd")
const ActiveItemEffectRenderer := preload(
	"res://scripts/items/active_item_effect_renderer.gd"
)
const ActiveItemTimerGaugeRenderer := preload(
	"res://scripts/items/active_item_timer_gauge_renderer.gd"
)
const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)

const FRAME_PATH := (
	"res://assets/ui/hud/active_item_duration_gauge_frame_imagegen_v1.png"
)
const EXPECTED_SHA256 := (
	"d26a81b65703faf6dbc6774b38037311e25391b8800f45729100281c1a1a2fac"
)
const EXPECTED_SOURCE_SIZE := Vector2i(2103, 748)
const EXPECTED_ALPHA_BOUNDS := Rect2i(61, 23, 1978, 634)
const EXPECTED_CHANNEL_RECT := Rect2i(497, 275, 1449, 124)
const EXPECTED_ICON_APERTURE_RECT := Rect2i(141, 209, 254, 248)
const FIELD_RECT := Rect2(Vector2.ZERO, Vector2(760.0, 750.0))


class ClaimRowsSpy:
	extends RefCounted

	var claim_calls := 0
	var claim_rows_calls := 0
	var next_row := 0
	var keys: Array[String] = []
	var spans: Array[int] = []
	var returned_rows: Array[int] = []

	func claim(_key: String, _active: bool = true) -> int:
		claim_calls += 1
		return -1

	func claim_rows(key: String, active: bool = true, row_span: int = 1) -> int:
		claim_rows_calls += 1
		if not active:
			return -1
		var claimed_row := next_row
		keys.append(key)
		spans.append(row_span)
		returned_rows.append(claimed_row)
		next_row += maxi(1, row_span)
		return claimed_row


class ClaimOnlySpy:
	extends RefCounted

	var claim_calls := 0
	var keys: Array[String] = []

	func claim(key: String, active: bool = true) -> int:
		if not active:
			return -1
		var claimed_index := claim_calls
		claim_calls += 1
		keys.append(key)
		return claimed_index


class TimerGaugeIndexSpy:
	extends RefCounted

	var rows: Array[int] = []

	func draw_magnet_field_timer_gauge(
		_canvas: CanvasItem,
		_context: Dictionary,
		stack_index: int
	) -> void:
		rows.append(stack_index)

	func draw_holy_barrier_timer_gauge(
		_canvas: CanvasItem,
		_context: Dictionary,
		stack_index: int
	) -> void:
		rows.append(stack_index)


class EffectDrawHarness:
	extends Node2D

	var effect_renderer: Object
	var timer_stack: Object
	var draw_count := 0

	func _draw() -> void:
		if effect_renderer == null:
			return
		draw_count += 1
		effect_renderer.draw_field_effects(
			self,
			[],
			[],
			[],
			{},
			{
				"active": true,
				"timer_frames": 300.0,
				"initial_timer_frames": 600.0,
			},
			[],
			{
				"active": true,
				"timer_frames": 180.0,
				"initial_timer_frames": 360.0,
			},
			[],
			{},
			{},
			{},
			{},
			{},
			[],
			Vector2.ZERO,
			timer_stack,
			null,
			{}
		)


class WideDrawHarness extends EffectDrawHarness:
	var playfield_width := 1334.0
	var chosik := ChosikRenderer.new()
	func _draw() -> void:
		timer_stack.begin_frame()
		super._draw()
		chosik.draw(self, {"tops": [{"x": 850.0, "y": 500.0}], "active_duration_ratio": 0.7, "active_duration_remaining_sec": 5.0}, Vector2.ZERO, timer_stack)
		timer_stack.end_frame()

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_expect(SustainedGauge.get_timer_bar_position(0, 760) == Vector2(594, 722), "legacy timer stays fixed")
	for row in [0, 2, 4, 6]:
		var channel := Rect2(SustainedGauge.get_timer_bar_position(row, 1334), Stack.TIMER_BAR_SIZE)
		_expect(is_equal_approx(channel.position.x, SustainedGauge.get_timer_bar_position(0, 1334).x), "all item and Chosik rows share wide anchor")
		_verify_wide_clearance(channel)
	_verify_png_and_import_contract()
	_verify_prewarm_cache()
	_verify_measured_slice_layout_and_two_row_nonoverlap()
	_verify_draw_hot_path_and_pso_source_seals()
	await _verify_effect_renderer_claim_rows_production_path()
	await _verify_claim_only_and_local_fallback_spacing()
	await _verify_wide_item_and_chosik()
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print(
			"feedback16_t5_active_item_duration_gauge_smoke: ok "
			+ "png=2103x748 alpha_anchors=3 import=vram_hq rows=2 "
			+ "production_claim_rows=2 hot_loads=0 pso_regions=2"
		)
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_wide_clearance(channel: Rect2) -> void:
	# 23a9786265 derives the full atlas size from its restored glass aperture.
	# Measure actual draw rectangles so an authored atlas change cannot stale
	# a copied radius while the required twelve-unit clearance stays fixed.
	var center: Vector2 = Pillar.get_field_anchors(1334.0, 750.0, "smasher").player_dash_center
	var dash_rect: Rect2 = DashBody.new().get_state_atlas_draw_rect(center, Pillar.PILLAR_ORB_RADIUS_BASE)
	var chrome: Rect2 = SustainedGauge.get_duration_gauge_chrome_bounds(channel)
	_expect(is_equal_approx(dash_rect.position.x - chrome.end.x, 12.0), "entire timer chrome clears the current dash atlas by exactly 12")


func _verify_png_and_import_contract() -> void:
	_expect(FileAccess.file_exists(FRAME_PATH), "approved duration-gauge PNG must exist")
	if not FileAccess.file_exists(FRAME_PATH):
		return
	_expect(
		FileAccess.get_sha256(FRAME_PATH).to_lower() == EXPECTED_SHA256,
		"approved duration-gauge PNG bytes must match the reviewed candidate"
	)
	var image := Image.load_from_file(ProjectSettings.globalize_path(FRAME_PATH))
	_expect(image != null and not image.is_empty(), "approved duration-gauge PNG must decode")
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == EXPECTED_SOURCE_SIZE, "duration-gauge source must stay 2103x748")
	_expect(
		image.get_used_rect() == EXPECTED_ALPHA_BOUNDS,
		"duration-gauge alpha bounds must retain the approved 61,23..2038,656 crop"
	)
	var corner_points := [
		Vector2i.ZERO,
		Vector2i(EXPECTED_SOURCE_SIZE.x - 1, 0),
		Vector2i(0, EXPECTED_SOURCE_SIZE.y - 1),
		EXPECTED_SOURCE_SIZE - Vector2i.ONE,
	]
	for corner: Vector2i in corner_points:
		_expect(
			image.get_pixelv(corner).a <= 1.0 / 255.0,
			"duration-gauge source corners must remain transparent: %s" % corner
		)
	var channel_center := EXPECTED_CHANNEL_RECT.get_center()
	var aperture_center := EXPECTED_ICON_APERTURE_RECT.get_center()
	_expect(
		image.get_pixelv(channel_center).a <= 1.0 / 255.0,
		"live timer-channel anchor must remain transparent"
	)
	_expect(
		image.get_pixelv(aperture_center).a <= 1.0 / 255.0,
		"live item-icon aperture anchor must remain transparent"
	)
	_expect(
		ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_SOURCE_SIZE
		== Vector2(EXPECTED_SOURCE_SIZE),
		"renderer source-size contract must match the accepted PNG"
	)
	_expect(
		ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_ALPHA_BOUNDS
		== Rect2(EXPECTED_ALPHA_BOUNDS),
		"renderer alpha-bound contract must match the accepted PNG"
	)
	_expect(
		ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_CHANNEL_RECT
		== Rect2(EXPECTED_CHANNEL_RECT)
		and ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_ICON_APERTURE_RECT
		== Rect2(EXPECTED_ICON_APERTURE_RECT),
		"renderer channel and icon anchors must match the measured source"
	)
	_expect(
		ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_BAR_SOURCE_RECT
		== Rect2(459.0, 190.0, 1580.0, 290.0),
		"renderer bar slice must match the measured approved source seam"
	)
	_verify_vram_import_chain()


func _verify_vram_import_chain() -> void:
	var import_path := "%s.import" % FRAME_PATH
	_expect(FileAccess.file_exists(import_path), "approved duration-gauge PNG needs a committed .import")
	var config := ConfigFile.new()
	var load_error := config.load(import_path)
	_expect(load_error == OK, "duration-gauge .import must parse")
	if load_error != OK:
		return
	_expect(str(config.get_value("remap", "importer", "")) == "texture", "duration-gauge import must use the texture importer")
	_expect(str(config.get_value("remap", "type", "")) == "CompressedTexture2D", "duration-gauge import must produce CompressedTexture2D")
	_expect(str(config.get_value("deps", "source_file", "")) == FRAME_PATH, "duration-gauge import source must match the runtime PNG")
	_expect(int(config.get_value("params", "compress/mode", -1)) == 2, "duration-gauge import must use VRAM compression mode 2")
	_expect(bool(config.get_value("params", "compress/high_quality", false)), "duration-gauge import must use high-quality VRAM compression")
	_expect(not bool(config.get_value("params", "mipmaps/generate", true)), "compact HUD chrome must not generate mipmaps")
	var metadata_value: Variant = config.get_value("remap", "metadata", {})
	var metadata: Dictionary = metadata_value if metadata_value is Dictionary else {}
	_expect(bool(metadata.get("vram_texture", false)), "duration-gauge import metadata must declare a VRAM texture")
	var destinations := _as_string_array(config.get_value("deps", "dest_files", []))
	var bptc_path := str(config.get_value("remap", "path.bptc", ""))
	var astc_path := str(config.get_value("remap", "path.astc", ""))
	_expect(
		destinations.size() == 2
		and bptc_path in destinations
		and astc_path in destinations,
		"duration-gauge import must declare matching BPTC and ASTC destinations"
	)
	for destination: String in destinations:
		_expect(
			destination.begins_with("res://.godot/imported/")
			and destination.ends_with(".ctex")
			and FileAccess.file_exists(destination),
			"duration-gauge imported destination must be materialized: %s" % destination
		)


func _verify_prewarm_cache() -> void:
	ProjectResourceLoader.clear_caches()
	var effect_renderer := ActiveItemEffectRenderer.new()
	effect_renderer._prewarm_step_index = 7
	_expect(
		not bool(effect_renderer.prewarm_assets_step())
		and effect_renderer._prewarm_step_index == 8,
		"active-item staged prewarm must execute the approved duration-frame step"
	)
	var staged_texture: Texture2D = (
		effect_renderer._timer_gauge_renderer.duration_gauge_frame_texture
	)
	_expect(
		staged_texture is CompressedTexture2D,
		"production active-item prewarm must resolve the imported VRAM texture"
	)
	var renderer := ActiveItemTimerGaugeRenderer.new()
	_expect(renderer.duration_gauge_frame_texture == staged_texture, "fresh timer facade must reuse the already warmed shared frame")
	renderer.prewarm_duration_gauge_frame()
	var texture: Texture2D = renderer.duration_gauge_frame_texture
	_expect(texture is CompressedTexture2D, "duration-gauge prewarm must resolve the imported VRAM texture before battle draw")
	_expect(
		ProjectResourceLoader.get_cached_texture(FRAME_PATH) == texture
		and texture == staged_texture,
		"duration-gauge prewarm must populate the shared project texture cache"
	)
	renderer.prewarm_duration_gauge_frame()
	_expect(
		renderer.duration_gauge_frame_texture == texture,
		"repeated duration-gauge prewarm must reuse one cached texture"
	)


func _verify_measured_slice_layout_and_two_row_nonoverlap() -> void:
	var renderer := ActiveItemTimerGaugeRenderer.new()
	var lower_frame := Rect2(
		renderer._get_timer_bar_position(0),
		ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE
	)
	var upper_frame := Rect2(
		renderer._get_timer_bar_position(Stack.SUSTAINED_ROW_SPAN),
		ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE
	)
	var lower_layout: Dictionary = ActiveItemTimerGaugeRenderer.get_duration_gauge_chrome_layout(lower_frame)
	var upper_layout: Dictionary = ActiveItemTimerGaugeRenderer.get_duration_gauge_chrome_layout(upper_frame)
	var lower_bounds: Rect2 = lower_layout.get("bounds", Rect2())
	var upper_bounds: Rect2 = upper_layout.get("bounds", Rect2())
	_expect(lower_frame == Rect2(Stack.get_timer_bar_position(0), Stack.TIMER_BAR_SIZE), "bottom timer channel must keep the live 760x750 anchor")
	_expect(
		(lower_layout.get("bar_destination", Rect2()) as Rect2).encloses(lower_frame),
		"approved bar slice must align its transparent 150x12 channel to the live fill"
	)
	_expect(
		(lower_layout.get("collar_destination", Rect2()) as Rect2).has_point(lower_layout.get("icon_center", Vector2.ZERO)),
		"approved collar slice must use the measured icon aperture"
	)
	_expect(
		FIELD_RECT.encloses(lower_bounds) and FIELD_RECT.encloses(upper_bounds),
		"both retained chrome slices must remain inside the 760x750 playfield"
	)
	_expect(
		not lower_bounds.intersection(upper_bounds).has_area(),
		"two duration gauges reserving two rows each must not overlap"
	)
	var one_row_lower_bounds := Rect2(
		renderer._get_timer_bar_position(0),
		ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE
	).grow(5.0)
	var one_row_upper_bounds := Rect2(
		renderer._get_timer_bar_position(Stack.SUSTAINED_ROW_SPAN),
		ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE
	).grow(5.0)
	_expect(
		not one_row_lower_bounds.intersection(upper_bounds).has_area(),
		"a two-row chrome above a one-row timer must not overlap the lower gauge"
	)
	_expect(
		not lower_bounds.intersection(one_row_upper_bounds).has_area(),
		"a one-row timer above a two-row chrome must not overlap the lower gauge"
	)
	_expect(
		is_equal_approx(lower_frame.position.y - upper_frame.position.y, Stack.TIMER_STACK_SPACING * Stack.SUSTAINED_ROW_SPAN),
		"two-row reservation must map to two shared 18px timer rows"
	)
	_expect(
		ActiveItemTimerGaugeRenderer.DURATION_GAUGE_STACK_ROW_SPAN == Stack.SUSTAINED_ROW_SPAN,
		"approved chrome must reserve exactly two shared timer rows"
	)


func _verify_draw_hot_path_and_pso_source_seals() -> void:
	var timer_source := FileAccess.get_file_as_string(
		"res://scripts/items/active_item_timer_gauge_renderer.gd"
	)
	var shared_source := FileAccess.get_file_as_string("res://scripts/hud/sustained_timer_gauge_drawer.gd")
	var chrome_body := _function_body(shared_source, "static func draw_chrome")
	_expect(not chrome_body.is_empty(), "duration-gauge chrome draw body must be inspectable")
	_expect(
		chrome_body.count("draw_texture_rect_region") == 2,
		"live chrome draw must use exactly one bar slice and one collar slice"
	)
	_expect(
		not chrome_body.contains("ProjectResourceLoader")
		and not chrome_body.contains("ResourceLoader")
		and not chrome_body.contains("get_duration_gauge_frame_texture")
		and not chrome_body.contains("get_duration_gauge_chrome_layout")
		and not chrome_body.contains("Dictionary")
		and not chrome_body.contains("load("),
		"duration-gauge draw hot path must stay allocation-free and cache-only"
	)
	_expect(
		timer_source.count("SustainedGauge.draw(canvas, stack_index, ratio") == 7,
		"all seven duration-item gauges must share the accepted chrome/fallback choke point"
	)
	for signature: String in [
		"func draw_magnet_field_timer_gauge",
		"func draw_doping_potion_timer_gauge",
		"func draw_holy_barrier_timer_gauge",
		"func draw_dash_boost_timer_gauge",
		"func draw_vitamin_pill_timer_gauge",
		"func draw_strange_vial_timer_gauge",
		"func draw_long_boost_timer_gauge",
	]:
		var gauge_body := _function_body(timer_source, signature)
		_expect(
			gauge_body.contains("SustainedGauge.draw(")
			and not gauge_body.contains("canvas.draw_"),
			"duration facade must delegate chrome/fill/icon to the shared drawer: %s" % signature
		)

	var effect_source := FileAccess.get_file_as_string(
		"res://scripts/items/active_item_effect_renderer.gd"
	)
	var prewarm_body := _function_body(effect_source, "func prewarm_assets_step")
	_expect(
		prewarm_body.contains("_timer_gauge_renderer.prewarm_duration_gauge_frame()"),
		"active-item staged prewarm must cache the approved duration frame"
	)
	var pso_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_pso_prewarmer.gd"
	)
	var step_body := _function_body(pso_source, "func _prewarm_draw_step")
	var timer_pso_body := _function_body(pso_source, "func _prewarm_timer_stack_primitives")
	_expect(
		step_body.contains("5:")
		and step_body.contains("_prewarm_timer_stack_primitives()"),
		"PSO draw step 5 must dispatch the timer-stack warmup"
	)
	_expect(
		timer_pso_body.contains("ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_PATH")
		and timer_pso_body.contains("get_duration_gauge_bar_destination")
		and timer_pso_body.contains("get_duration_gauge_collar_destination")
		and timer_pso_body.count("draw_texture_rect_region") == 2,
		"timer PSO warmup must issue the accepted bar and collar texture-region draws"
	)


func _verify_effect_renderer_claim_rows_production_path() -> void:
	var effect_renderer := ActiveItemEffectRenderer.new()
	var cached_frame := ProjectResourceLoader.get_cached_texture(FRAME_PATH)
	if cached_frame == null:
		var timer_renderer := ActiveItemTimerGaugeRenderer.new()
		timer_renderer.prewarm_duration_gauge_frame()
		cached_frame = timer_renderer.duration_gauge_frame_texture
	effect_renderer._timer_gauge_renderer.duration_gauge_frame_texture = cached_frame
	var dummy_image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	dummy_image.fill(Color.WHITE)
	var dummy_icon := ImageTexture.create_from_image(dummy_image)
	effect_renderer._timer_gauge_renderer.magnet_field_icon_texture = dummy_icon
	effect_renderer._timer_gauge_renderer.holy_barrier_icon_texture = dummy_icon
	var timer_stack := ClaimRowsSpy.new()
	var harness := EffectDrawHarness.new()
	harness.effect_renderer = effect_renderer
	harness.timer_stack = timer_stack
	get_root().add_child(harness)
	harness.queue_redraw()
	await process_frame
	await process_frame
	_expect(harness.draw_count >= 1, "production effect renderer must draw through a CanvasItem frame")
	_expect(
		timer_stack.claim_rows_calls == 2
		and timer_stack.claim_calls == 0
		and timer_stack.keys == ["magnet_field", "holy_barrier"]
		and timer_stack.spans == [2, 2]
		and timer_stack.returned_rows == [0, 2],
		"production active-item renderer must reserve two nonoverlapping rows per visible duration gauge"
	)
	harness.free()


func _verify_claim_only_and_local_fallback_spacing() -> void:
	var claim_only := ClaimOnlySpy.new()
	var claimed_rows: Array[int] = await _capture_effect_timer_rows(claim_only)
	_expect(
		claim_only.claim_calls == 0
		and claim_only.keys.is_empty()
		and claimed_rows == [0, 2],
		"claim-only stacks must use isolated local two-row spacing instead of mixing span semantics"
	)
	var local_rows: Array[int] = await _capture_effect_timer_rows(null)
	_expect(
		local_rows == [0, 2],
		"null-stack fallback must advance duration gauges by two rows"
	)


func _verify_wide_item_and_chosik() -> void:
	var harness := WideDrawHarness.new()
	harness.effect_renderer = ActiveItemEffectRenderer.new()
	harness.timer_stack = Stack.new()
	SustainedGauge.receipts_enabled = true
	SustainedGauge.receipts.clear()
	root.add_child(harness)
	await process_frame
	await process_frame
	for route in [&"magnet_field", &"holy_barrier", &"dalji_vision_chain_top"]:
		_expect(SustainedGauge.receipts.has(route), "production item / Chosik route reaches shared draw: " + str(route))
		if SustainedGauge.receipts.has(route):
			var receipt: Dictionary = SustainedGauge.receipts[route]
			_verify_wide_clearance(receipt.channel)
	_expect(harness.timer_stack.get_index("dalji_vision_chain_top") == 4, "Chosik clears two item rows")
	harness.free()
	SustainedGauge.receipts.clear()
	SustainedGauge.receipts_enabled = false


func _capture_effect_timer_rows(timer_stack: Object) -> Array[int]:
	var effect_renderer := ActiveItemEffectRenderer.new()
	var timer_spy := TimerGaugeIndexSpy.new()
	effect_renderer._timer_gauge_renderer = timer_spy
	var harness := EffectDrawHarness.new()
	harness.effect_renderer = effect_renderer
	harness.timer_stack = timer_stack
	get_root().add_child(harness)
	harness.queue_redraw()
	await process_frame
	await process_frame
	var result: Array[int] = timer_spy.rows.duplicate()
	harness.free()
	return result


func _as_string_array(value: Variant) -> Array[String]:
	var result: Array[String] = []
	if value is PackedStringArray or value is Array:
		for entry: Variant in value:
			result.append(str(entry))
	return result


func _rect_approx(actual_value: Variant, expected: Rect2) -> bool:
	if not (actual_value is Rect2):
		return false
	var actual := actual_value as Rect2
	return actual.position.distance_to(expected.position) <= 0.01 and actual.size.distance_to(expected.size) <= 0.01


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_func := source.find("\nfunc ", start + signature.length())
	var next_static_func := source.find("\nstatic func ", start + signature.length())
	if next_func < 0 or (next_static_func >= 0 and next_static_func < next_func):
		next_func = next_static_func
	if next_func < 0:
		return source.substr(start)
	return source.substr(start, next_func - start)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
