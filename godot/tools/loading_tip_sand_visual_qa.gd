extends SceneTree

# Vulkan pixel QA for the loading-tip sand transition. Renders the PRODUCTION
# loading renderer (black ground + tip + sand host + ink haze + cameo) into an
# off-screen viewport at the shipped 2020x1246 canvas, pins the loading clock
# to phases around the first rotation boundary, and measures where lit pixels
# land:
#   settled   : crisp text inside the tip band, nothing flying beside it
#   scatter   : grains displaced right/above the text end (wind), text band
#               partly emptied
#   gather    : grains arriving from left/below the band, crisp text absent
#   resettled : the NEXT tip crisp again (band pixels differ from the first)
#   gather_end vs resettled : pixel-identical inside the band, i.e. the settled
#               glyphs are never re-rendered or shifted after the last grain
#               lands (the host owns the text; no crisp/baked crossfade)
#   scaled    : a 0.85x canvas->framebuffer scale bakes at framebuffer
#               resolution and still reads
#   swelling  : grains never sit on top of settled glyphs — the lit share of
#               the 1px ring around the settled glyph mask stays low at the
#               scatter/gather fronts (the old lp-keyed grain/mask overlap
#               made letters look bold, i.e. "the font grows and shrinks")
# The start slot is pinned so the measured tips are deterministic.
# Every phase also saves a PNG strip for human review.
#
# Run through tools/run_loading_tip_sand_visual_qa.ps1 (windowed Vulkan). The
# wrapper promotes shader compile errors to failure, so a broken grain shader
# cannot pass silently.

const BattleLoadingScreenRenderer := preload("res://scripts/core/battle_loading_screen_renderer.gd")
const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")
const LoadingTipSandHost := preload("res://scripts/core/loading_tip_sand_host.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/loading_tip_sand"
const VIEW_SIZE := Vector2i(2020, 1246)
const LIT_LUMINANCE := 0.22
# Ring-swell ceilings, calibrated with a RED counterproof (the old lp-keyed
# grain/mask overlap re-applied on the pinned tips): scatter front 0.0178 vs
# 0.0098 with the distance-keyed handoff; mid-gather 0.0118 vs 0.0089 (the
# flying cloud ahead of the landing front dilutes that leg, so it is only a
# gross guard). The scatter leg is the discriminating seal.
const SWELL_LIMIT_SCATTER := 0.012
const SWELL_LIMIT_GATHER := 0.020

var _failures: Array[String] = []
var _output_dir := ""


class CaptureSurface:
	extends Node2D

	var current_stage := 3
	var selected_character_name := "세린"
	var selected_character_type := "viper"
	var ai_mode := "champion"
	var renderer: Object = null
	var view_size := Vector2(2020.0, 1246.0)

	func _draw() -> void:
		if renderer != null:
			renderer.draw(self, self, Callable(self, "_get_module"), view_size, {"loading_progress": 0.46})

	func _get_module(_key: String) -> Object:
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_output_dir = OS.get_environment("LOADING_TIP_SAND_QA_DIR").strip_edges()
	if _output_dir == "":
		_output_dir = ProjectSettings.globalize_path(OUTPUT_DIR)
	DirAccess.make_dir_recursive_absolute(_output_dir)
	var period: float = BattleLoadingTips.TIP_ROTATE_SECONDS
	var out_start := period - LoadingTipSandHost.OUT_LEAD
	var phases := [
		{"key": "settled", "elapsed": period * 0.5},
		{"key": "scatter_early", "elapsed": out_start + LoadingTipSandHost.OUT_DURATION * 0.35},
		{"key": "scatter_late", "elapsed": out_start + LoadingTipSandHost.OUT_DURATION * 0.72},
		{"key": "handover", "elapsed": period - 0.05},
		{"key": "gather_mid", "elapsed": period + 0.30},
		{"key": "gather_late", "elapsed": period + LoadingTipSandHost.IN_TAIL - 0.22},
		{"key": "gather_end", "elapsed": period + LoadingTipSandHost.IN_TAIL - 0.001},
		{"key": "resettled", "elapsed": period + LoadingTipSandHost.IN_TAIL + 0.4},
	]
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	get_root().add_child(viewport)
	var renderer := BattleLoadingScreenRenderer.new()
	renderer.prewarm_assets()
	var surface := CaptureSurface.new()
	surface.renderer = renderer
	surface.view_size = Vector2(VIEW_SIZE)
	viewport.add_child(surface)
	renderer.prewarm_runtime_nodes(surface)
	# Pin the rotation start so the measured tips (and thresholds) are stable.
	renderer._tip_start_slot = 0
	# Layout of the first tip decides the measurement rects.
	renderer.debug_visible_elapsed_override = period * 0.5
	surface.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var start_slot: int = renderer._tip_start_slot
	var grip: String = renderer._resolve_tip_grip_style(surface)
	var first_text: String = LoadingCameoCatalog.resolve_tip_text(BattleLoadingTips.TIER_ADVANCED, "viper", period * 0.5, start_slot, grip, {})
	var second_text: String = LoadingCameoCatalog.resolve_tip_text(BattleLoadingTips.TIER_ADVANCED, "viper", period * 1.5, start_slot, grip, {})
	var font: Font = renderer.loading_font if renderer.loading_font != null else ThemeDB.fallback_font
	var first_layout: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, Vector2(VIEW_SIZE), first_text)
	var second_layout: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, Vector2(VIEW_SIZE), second_text)
	var band: Rect2i = _text_band(first_layout)
	var band_next: Rect2i = _text_band(second_layout)
	var right_zone: Rect2i = _right_flight_zone(first_layout)
	# The second tip can be longer than the first: judge its resettled frame
	# with a wind zone measured from ITS text end, not the first tip's.
	var right_zone_next: Rect2i = _right_flight_zone(second_layout)
	var above_zone := Rect2i(band.position.x, band.position.y - 70, band.size.x, 60)
	var below_zone := Rect2i(band.position.x, band.end.y + 6, band.size.x, mini(60, VIEW_SIZE.y - band.end.y - 8))
	var left_zone := Rect2i(0, band.position.y - 20, maxi(1, band.position.x - 6), band.size.y + 60)
	print("loading_tip_sand_visual_qa: first tip = %s" % first_text)
	print("loading_tip_sand_visual_qa: second tip = %s" % second_text)
	print("loading_tip_sand_visual_qa: band=%s right_zone=%s" % [band, right_zone])

	var images: Dictionary = {}
	var states: Dictionary = {}
	for phase_value in phases:
		var phase: Dictionary = phase_value
		renderer.debug_visible_elapsed_override = float(phase.get("elapsed", 0.0))
		# Two frames: the first bakes glyph viewports (UPDATE_ONCE) if needed,
		# the second is the measured production frame.
		for _index in range(2):
			surface.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
		var image: Image = viewport.get_texture().get_image()
		images[str(phase.get("key", ""))] = image
		var state: Dictionary = renderer.get_loading_tip_sand_debug_state()
		states[str(phase.get("key", ""))] = state
		print("loading_tip_sand_visual_qa: %s elapsed=%.2f text_alpha=%.3f visible_sets=%s modes=%s progresses=%s band_lit=%d right=%d above=%d below=%d left=%d" % [
			str(phase.get("key", "")), float(phase.get("elapsed", 0.0)), float(state.get("text_alpha", -1.0)),
			str(state.get("visible_sets", [])), str(state.get("modes", [])), str(state.get("progresses", [])),
			_count_lit(image, band), _count_lit(image, right_zone), _count_lit(image, above_zone), _count_lit(image, below_zone), _count_lit(image, left_zone),
		])
	renderer.hide_loading()

	var settled: Image = images["settled"]
	var scatter_early: Image = images["scatter_early"]
	var scatter_late: Image = images["scatter_late"]
	var handover: Image = images["handover"]
	var gather_mid: Image = images["gather_mid"]
	var gather_late: Image = images["gather_late"]
	var gather_end: Image = images["gather_end"]
	var resettled: Image = images["resettled"]

	var settled_band := _count_lit(settled, band)
	_expect(settled_band > 400, "settled frame draws the crisp first tip inside its band (lit=%d)" % settled_band)
	_expect(not right_zone.has_area() or _count_lit(settled, right_zone) < 8, "settled frame has nothing flying right of the text")
	_expect(_count_lit(settled, above_zone) < 8, "settled frame has nothing flying above the band")
	_expect(_count_lit(settled, below_zone) < 8, "settled frame has nothing flying below the band")

	var early_band := _count_lit(scatter_early, band)
	var early_right := _count_lit(scatter_early, right_zone)
	var late_band := _count_lit(scatter_late, band)
	var late_right := _count_lit(scatter_late, right_zone)
	var late_above := _count_lit(scatter_late, above_zone)
	_expect(early_band > 60, "early scatter still shows grains/glyphs in the band (lit=%d)" % early_band)
	if right_zone.has_area():
		_expect(late_right > 40, "late scatter blows grains past the text end into the wind zone (lit=%d)" % late_right)
		_expect(late_right > early_right, "wind-zone grains grow as the scatter sweeps left to right (%d -> %d)" % [early_right, late_right])
	else:
		print("loading_tip_sand_visual_qa: first tip reaches the cameo margin; wind-zone legs skipped, above-zone legs still apply")
	_expect(late_band < settled_band * 0.7, "late scatter has emptied most of the band (%d vs settled %d)" % [late_band, settled_band])
	_expect(late_above + late_right > 60, "scattered grains leave the text line (above=%d right=%d)" % [late_above, late_right])

	var handover_band := _count_lit(handover, band)
	_expect(handover_band < settled_band * 0.6, "handover frame is not the crisp first tip (lit=%d vs %d)" % [handover_band, settled_band])

	var mid_band := _count_lit(gather_mid, band_next)
	var mid_below := _count_lit(gather_mid, below_zone)
	var mid_left := _count_lit(gather_mid, left_zone)
	var mid_above := _count_lit(gather_mid, above_zone)
	_expect(mid_band > 60, "mid gather already seats the earliest grains in the band (lit=%d)" % mid_band)
	_expect(mid_below + mid_left + mid_above > 40, "mid gather shows grains still arriving around the band (below=%d left=%d above=%d)" % [mid_below, mid_left, mid_above])
	var resettled_band := _count_lit(resettled, band_next)
	_expect(mid_band < resettled_band, "mid gather has fewer band pixels than the resettled text (%d vs %d)" % [mid_band, resettled_band])
	var late_gather_band := _count_lit(gather_late, band_next)
	_expect(late_gather_band > mid_band, "late gather fills the band further (%d -> %d)" % [mid_band, late_gather_band])

	_expect(resettled_band > 400, "resettled frame draws the crisp second tip (lit=%d)" % resettled_band)
	# A very long second tip can leave no wind zone before the cameo; the
	# zone helper returns an empty rect then and the right-side check is moot.
	var resettled_right := _count_lit(resettled, right_zone_next) if right_zone_next.has_area() else 0
	_expect(resettled_right < 8 and _count_lit(resettled, below_zone) < 8, "resettled frame has no stray grains (right=%d below=%d)" % [resettled_right, _count_lit(resettled, below_zone)])
	_expect(first_text != second_text, "fixture rotation changes the tip across the boundary")
	var band_union := band.merge(band_next)
	var diff := _count_diff(settled, resettled, band_union)
	_expect(diff > 200, "resettled band differs from the first tip's band (changed=%d)" % diff)
	# Stroke swelling: grains must not overlap settled glyph pixels. Measured
	# as the lit share of the 1px ring around the reference glyph mask.
	var swell_scatter := _ring_swell(scatter_early, settled, band)
	var swell_gather := _ring_swell(gather_mid, resettled, band_next)
	var swell_late := _ring_swell(gather_late, resettled, band_next)
	print("loading_tip_sand_visual_qa: ring swell scatter_early=%.4f gather_mid=%.4f gather_late=%.4f" % [swell_scatter, swell_gather, swell_late])
	_expect(swell_scatter < SWELL_LIMIT_SCATTER, "departing grains do not thicken the still-settled glyphs (ring lit share %.4f)" % swell_scatter)
	_expect(swell_gather < SWELL_LIMIT_GATHER, "arriving grains do not grossly thicken the already-settled glyphs (ring lit share %.4f)" % swell_gather)
	_expect(swell_late < SWELL_LIMIT_GATHER, "late gather keeps settled glyph weight (ring lit share %.4f)" % swell_late)
	# The moment the last grain lands must already be the final image: no
	# renderer swap, no shift, no second reveal afterwards.
	var settle_diff := _count_diff(gather_end, resettled, band_union.grow(40))
	_expect(settle_diff == 0, "gather end and resettled frames are pixel-identical around the band (changed=%d)" % settle_diff)
	var settled_state: Dictionary = states.get("resettled", {})
	_expect(float(settled_state.get("text_alpha", 1.0)) <= 0.001, "the shell never draws its own crisp tip while the host is live")
	_expect(Array(settled_state.get("visible_text_layers", [])) == [1] and Array(settled_state.get("visible_sets", [0])).is_empty(), "resettled frame is the host's baked glyph layer alone")
	await _verify_scaled_canvas_bake(period)
	await _verify_rotation_font_sizes(period)

	_save_strip(images, phases, band_union.grow(80))
	get_root().remove_child(viewport)
	viewport.free()
	if _failures.is_empty():
		print("loading_tip_sand_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error("loading_tip_sand_visual_qa: %s" % failure)
	quit(1)


# A window that is not exactly 2020x1246 stretches the canvas; the bake must
# follow that scale (sharp glyphs at framebuffer resolution) and still read.
func _verify_scaled_canvas_bake(period: float) -> void:
	var scale := 0.85
	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(round(VIEW_SIZE.x * scale)), int(round(VIEW_SIZE.y * scale)))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	get_root().add_child(viewport)
	var renderer := BattleLoadingScreenRenderer.new()
	renderer.prewarm_assets()
	var surface := CaptureSurface.new()
	surface.renderer = renderer
	surface.view_size = Vector2(VIEW_SIZE)
	viewport.add_child(surface)
	# canvas_transform needs an attached canvas; set it after the first child.
	viewport.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(scale, scale))
	renderer.prewarm_runtime_nodes(surface)
	renderer.debug_visible_elapsed_override = period * 0.5
	for _index in range(2):
		surface.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var state: Dictionary = renderer.get_loading_tip_sand_debug_state()
	var start_slot: int = renderer._tip_start_slot
	var grip: String = renderer._resolve_tip_grip_style(surface)
	var text: String = LoadingCameoCatalog.resolve_tip_text(BattleLoadingTips.TIER_ADVANCED, "viper", period * 0.5, start_slot, grip, {})
	var font: Font = renderer.loading_font if renderer.loading_font != null else ThemeDB.fallback_font
	var layout: Dictionary = LoadingCameoCatalog.resolve_tip_layout(font, Vector2(VIEW_SIZE), text)
	var band: Rect2i = _text_band(layout)
	var scaled_band := Rect2i(Vector2i((Vector2(band.position) * scale).floor()), Vector2i((Vector2(band.size) * scale).ceil()))
	var lit := _count_lit(image, scaled_band)
	print("loading_tip_sand_visual_qa: scaled bake_scale=%.3f viewport_sizes=%s band_lit=%d" % [float(state.get("bake_scale", 0.0)), str(state.get("viewport_sizes", [])), lit])
	_expect(absf(float(state.get("bake_scale", 0.0)) - scale) < 0.001, "the host bakes at the canvas->framebuffer scale (%.3f)" % float(state.get("bake_scale", 0.0)))
	_expect(lit > 300, "scaled settled frame still reads the tip glyphs (lit=%d)" % lit)
	image.save_png(_output_dir.path_join("loading_tip_sand_settled_scaled_085.png"))
	renderer.hide_loading()
	get_root().remove_child(viewport)
	viewport.free()


func _verify_rotation_font_sizes(period: float) -> void:
	# Compare the SAME label glyphs across every production rotation slot,
	# including reuse of both bake sets. Layout numbers alone miss bake faults.
	var saved_override: String = LanguageSettings._test_locale_override
	for config in [
		{"size": Vector2i(2020, 1246), "language": "ko"},
		{"size": Vector2i(1920, 1080), "language": "ko"},
		{"size": Vector2i(2020, 1246), "language": "en"},
		{"size": Vector2i(2020, 1246), "language": "ja"},
		{"size": Vector2i(2020, 1246), "language": "ko", "window": true},
	]:
		LanguageSettings.set_test_locale_override(str(config.language))
		var is_window := bool(config.get("window", false))
		var view_size := Vector2i(config.size)
		var viewport: Viewport = get_root() if is_window else SubViewport.new()
		if is_window:
			view_size = Vector2i(viewport.get_visible_rect().size)
		else:
			(viewport as SubViewport).size = view_size
			(viewport as SubViewport).render_target_update_mode = SubViewport.UPDATE_ALWAYS
			get_root().add_child(viewport)
		var renderer := BattleLoadingScreenRenderer.new()
		renderer.prewarm_assets()
		var surface := CaptureSurface.new()
		surface.renderer = renderer
		surface.view_size = Vector2(view_size)
		viewport.add_child(surface)
		renderer.prewarm_runtime_nodes(surface)
		renderer._tip_start_slot = 0
		var reference: Image = null
		var reference_rect := Rect2i()
		var sizes := {}
		var different_labels := []
		var slug := "%s_%dx%d%s" % [str(config.language), view_size.x, view_size.y, "_window" if is_window else ""]
		var count: int = BattleLoadingTips.get_rotation_tip_count(BattleLoadingTips.TIER_ADVANCED, "viper")
		var sheet := Image.create(420, count * 64, false, Image.FORMAT_RGBA8)
		sheet.fill(Color.BLACK)
		for slot in range(count):
			renderer.debug_visible_elapsed_override = period * (slot + 0.5)
			for _frame in range(2):
				surface.queue_redraw()
				await process_frame
				await RenderingServer.frame_post_draw
			var host: Node2D = renderer.loading_tip_sand_host
			var layout: Dictionary = host._surfaces[slot % 2].layout
			var size := int(layout.body_font_size)
			sizes[size] = int(sizes.get(size, 0)) + 1
			var image: Image = viewport.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			if reference == null:
				reference = image
				var band := _text_band(layout)
				reference_rect = Rect2i(band.position, Vector2i(int(Vector2(layout.body_pos).x) - band.position.x - 2, band.size.y))
				var xform: Transform2D = viewport.get_final_transform() * surface.get_canvas_transform()
				reference_rect = Rect2i(xform * Rect2(reference_rect))
			elif _count_diff(image, reference, reference_rect) > 0:
				different_labels.append(slot)
			var crop := Rect2i(reference_rect.position, Vector2i(420, mini(64, image.get_height() - reference_rect.position.y)))
			sheet.blit_rect(image, crop, Vector2i(0, slot * 64))
			if is_window and slot in [0, 9]:
				image.save_png(_output_dir.path_join("rotation_%s_slot_%02d.png" % [slug, slot]))
		print("loading_tip_sand_visual_qa: rotation %s sizes=%s different_label_slots=%s" % [slug, sizes, different_labels])
		sheet.save_png(_output_dir.path_join("rotation_fonts_%s.png" % slug))
		_expect(sizes.size() == 1, "one body font size across every rotation slot at %s (got %s)" % [view_size, sizes])
		_expect(different_labels.is_empty(), "identical label glyph pixels across every rotation slot at %s (changed slots %s)" % [view_size, different_labels])
		renderer.hide_loading()
		if is_window:
			viewport.remove_child(surface)
			surface.free()
		else:
			get_root().remove_child(viewport)
			viewport.free()
	LanguageSettings.set_test_locale_override(saved_override)


func _text_band(layout: Dictionary) -> Rect2i:
	var rect: Rect2 = LoadingTipSandHost.resolve_grid_rect(layout)
	var end_x := float(layout.get("text_end_x", rect.end.x))
	return Rect2i(Vector2i(rect.position), Vector2i(int(ceil(end_x - rect.position.x)) + 4, int(ceil(rect.size.y))))


func _right_flight_zone(layout: Dictionary) -> Rect2i:
	var band := _text_band(layout)
	var cameo_left := int(LoadingCameoCatalog.get_cameo_center(Vector2(VIEW_SIZE)).x) - 260
	var start_x := band.end.x + 10
	if cameo_left - start_x < 40:
		return Rect2i(start_x, band.position.y - 60, 0, 0)
	var width := mini(cameo_left - start_x, 320)
	return Rect2i(start_x, band.position.y - 60, width, band.size.y + 90)


func _count_lit(image: Image, rect: Rect2i) -> int:
	if image == null:
		return 0
	var clipped := rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			if image.get_pixel(x, y).get_luminance() > LIT_LUMINANCE:
				count += 1
	return count


# Lit share of the 1px ring around the reference frame's glyph mask inside
# rect: 0 when nothing but the settled glyphs is drawn, rising when grains or
# halos sit on the strokes.
func _ring_swell(frame: Image, reference: Image, rect: Rect2i) -> float:
	var clipped := rect.intersection(Rect2i(Vector2i.ZERO, reference.get_size()))
	if not clipped.has_area():
		return 0.0
	var width := clipped.size.x
	var height := clipped.size.y
	var ref_mask := PackedByteArray()
	ref_mask.resize(width * height)
	for y in range(height):
		for x in range(width):
			ref_mask[y * width + x] = 1 if reference.get_pixel(clipped.position.x + x, clipped.position.y + y).get_luminance() > LIT_LUMINANCE else 0
	var ring_total := 0
	var ring_lit := 0
	for y in range(height):
		for x in range(width):
			if ref_mask[y * width + x] == 1:
				continue
			var near_glyph := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := x + dx
					var ny := y + dy
					if nx < 0 or ny < 0 or nx >= width or ny >= height:
						continue
					if ref_mask[ny * width + nx] == 1:
						near_glyph = true
						break
				if near_glyph:
					break
			if not near_glyph:
				continue
			ring_total += 1
			if frame.get_pixel(clipped.position.x + x, clipped.position.y + y).get_luminance() > LIT_LUMINANCE:
				ring_lit += 1
	if ring_total <= 0:
		return 0.0
	return float(ring_lit) / float(ring_total)


func _count_diff(a: Image, b: Image, rect: Rect2i) -> int:
	var clipped := rect.intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	var count := 0
	for y in range(clipped.position.y, clipped.end.y):
		for x in range(clipped.position.x, clipped.end.x):
			var la := a.get_pixel(x, y).get_luminance()
			var lb := b.get_pixel(x, y).get_luminance()
			if absf(la - lb) > 0.2:
				count += 1
	return count


func _save_strip(images: Dictionary, phases: Array, crop: Rect2i) -> void:
	var first: Image = images.get(str((phases[0] as Dictionary).get("key", "")), null)
	if first == null:
		return
	var clipped := crop.intersection(Rect2i(Vector2i.ZERO, first.get_size()))
	var strip := Image.create(clipped.size.x, clipped.size.y * phases.size() + 4 * (phases.size() - 1), false, Image.FORMAT_RGBA8)
	strip.fill(Color(0.12, 0.08, 0.04, 1.0))
	var y := 0
	for phase_value in phases:
		var image: Image = images.get(str((phase_value as Dictionary).get("key", "")), null)
		if image == null:
			continue
		var row := image.get_region(clipped)
		row.convert(Image.FORMAT_RGBA8)
		strip.blit_rect(row, Rect2i(Vector2i.ZERO, row.get_size()), Vector2i(0, y))
		image.save_png(_output_dir.path_join("loading_tip_sand_%s.png" % str((phase_value as Dictionary).get("key", ""))))
		y += clipped.size.y + 4
	strip.save_png(_output_dir.path_join("loading_tip_sand_phase_strip.png"))
	print("loading_tip_sand_visual_qa: captures in %s" % _output_dir)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
