extends SceneTree

const LoadingInkHazeHost := preload("res://scripts/core/loading_ink_haze_host.gd")
const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")
const WritheEmberMaterial := preload("res://scripts/effects/writhe_ember_material.gd")

const EXPECTED_SHADER_HASH := "f1237757fc4b0a7d743dc27162625193490e1badcdcee37d6e30797525e06e6b"
const VIEW_SIZE := Vector2(1280.0, 720.0)
const ASSET_SPECS := {
	"res://assets/ui/loading/hwangyeok_ink_body_l1_v1.png": Vector2i(1024, 1024),
	"res://assets/ui/loading/hwangyeok_ink_tendril_l2_v1.png": Vector2i(1024, 1024),
	"res://assets/ui/loading/hwangyeok_ink_wisp_l3_v1.png": Vector2i(512, 512),
}
const MIN_BOTTOM_TENTH_MEAN_BY_PATH := {
	"res://assets/ui/loading/hwangyeok_ink_body_l1_v1.png": 0.08,
	"res://assets/ui/loading/hwangyeok_ink_tendril_l2_v1.png": 0.03,
	"res://assets/ui/loading/hwangyeok_ink_wisp_l3_v1.png": 0.003,
}
const FILAMENT_ALPHA_THRESHOLD := 0.15
const FILAMENT_EROSION_RADIUS := 4

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_asset_contract()
	_verify_shader_contract()
	_verify_envelope_contract()
	_verify_scroll_contract()
	_verify_visual_time_contract()
	_verify_resolution_independent_scroll_contract()
	_verify_screen_space_unit_contract()
	_verify_boot_lightweight_contract()
	_verify_full_host_contract()

	if _failures.is_empty():
		print("loading_ink_haze_host_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_asset_contract() -> void:
	for path_value in ASSET_SPECS:
		var path := str(path_value)
		_expect(FileAccess.file_exists(path), "%s should exist" % path)
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		_expect(image != null and not image.is_empty(), "%s should decode" % path)
		if image == null or image.is_empty():
			continue
		_expect(image.get_size() == ASSET_SPECS[path], "%s should keep its authored dimensions" % path)
		_expect(image.get_format() in [Image.FORMAT_RGBA8, Image.FORMAT_RGBAF], "%s should carry an alpha channel" % path)
		var opaque_samples := 0
		var rgb_violations := 0
		for y in range(0, image.get_height(), 8):
			for x in range(0, image.get_width(), 8):
				var color := image.get_pixel(x, y)
				if color.a < 0.15:
					continue
				opaque_samples += 1
				if minf(color.r, minf(color.g, color.b)) < 0.94 or maxf(color.r, maxf(color.g, color.b)) > 1.0:
					rgb_violations += 1
		_expect(opaque_samples > 8, "%s should contain a readable alpha mask" % path)
		_expect(rgb_violations == 0, "%s RGB should remain near-white while alpha owns the shape" % path)
		_verify_corrected_tile_contract(path, image)
		if path == LoadingInkHazeHost.INK_BODY_PATH:
			_expect(_measure_filament_fraction(image) <= 0.35, "L1 should remain a broad fluid body instead of becoming filament noise")
		elif path == LoadingInkHazeHost.INK_TENDRIL_PATH:
			_expect(_measure_filament_fraction(image) >= 0.60, "L2 should preserve its high-frequency fractal ink character")
		var import_path := path + ".import"
		_expect(FileAccess.file_exists(import_path), "%s should have committed import settings" % path)
		var import_text := FileAccess.get_file_as_string(import_path)
		_expect(import_text.contains("compress/mode=0"), "%s should stay lossless for v1" % path)
		_expect(import_text.contains("mipmaps/generate=true"), "%s should generate mipmaps" % path)
		_expect(import_text.contains("process/fix_alpha_border=true"), "%s should fix alpha borders" % path)
		_expect(import_text.contains("process/size_limit=0"), "%s should not introduce a size limit" % path)


func _verify_corrected_tile_contract(path: String, image: Image) -> void:
	var width := image.get_width()
	var height := image.get_height()
	var seam_max := 0.0
	var side_max := 0.0
	var terminal_max := 0.0
	var alpha_sum := 0.0
	var weighted_y := 0.0
	var row_maxes: Array[float] = []
	var row_means: Array[float] = []
	for y in range(height):
		var row_max := 0.0
		var row_sum := 0.0
		for x in range(width):
			var alpha := image.get_pixel(x, y).a
			row_max = maxf(row_max, alpha)
			row_sum += alpha
			alpha_sum += alpha
			weighted_y += float(y) * alpha
		row_maxes.append(row_max)
		row_means.append(row_sum / float(width))
		side_max = maxf(side_max, image.get_pixel(0, y).a)
		side_max = maxf(side_max, image.get_pixel(width - 1, y).a)
	for x in range(width):
		seam_max = maxf(seam_max, absf(image.get_pixel(x, 0).a - image.get_pixel(x, height - 1).a))
		terminal_max = maxf(terminal_max, image.get_pixel(x, height - 1).a)
	var max_blank_run := 0
	var blank_run := 0
	for row_max in row_maxes:
		if row_max <= 0.01:
			blank_run += 1
			max_blank_run = maxi(max_blank_run, blank_run)
		else:
			blank_run = 0
	var bottom_start := int(float(height) * 0.90)
	var bottom_mean := 0.0
	for y in range(bottom_start, height):
		bottom_mean += row_means[y]
	bottom_mean /= float(height - bottom_start)
	var center_y := weighted_y / maxf(alpha_sum, 0.000001) / float(height - 1)
	_expect(seam_max <= (1.0 / 255.0 + 0.0001), "%s should keep an exact vertical wrap seam" % path)
	_expect(terminal_max <= 0.05, "%s bottom row should keep a short terminal fade instead of hitting the runtime clamp at full alpha" % path)
	_expect(side_max <= 0.01, "%s should keep both extreme side columns transparent" % path)
	_expect(max_blank_run <= maxi(2, int(float(height) * 0.015)), "%s should not contain a moving horizontal wrap gap" % path)
	_expect(bottom_mean >= float(MIN_BOTTOM_TENTH_MEAN_BY_PATH[path]), "%s should carry ink content through the bottom edge" % path)
	_expect(center_y >= 0.38 and center_y <= 0.62, "%s alpha mass should stay vertically balanced instead of hanging from the top" % path)


func _measure_filament_fraction(image: Image) -> float:
	var width := image.get_width()
	var height := image.get_height()
	var stride := width + 1
	var integral := PackedInt32Array()
	integral.resize(stride * (height + 1))
	var coverage_count := 0
	for y in range(height):
		var row_sum := 0
		for x in range(width):
			if image.get_pixel(x, y).a >= FILAMENT_ALPHA_THRESHOLD:
				row_sum += 1
				coverage_count += 1
			integral[(y + 1) * stride + x + 1] = integral[y * stride + x + 1] + row_sum
	var eroded_count := 0
	var diameter := FILAMENT_EROSION_RADIUS * 2 + 1
	var required_count := diameter * diameter
	for y in range(FILAMENT_EROSION_RADIUS, height - FILAMENT_EROSION_RADIUS):
		var y0 := y - FILAMENT_EROSION_RADIUS
		var y1 := y + FILAMENT_EROSION_RADIUS + 1
		for x in range(FILAMENT_EROSION_RADIUS, width - FILAMENT_EROSION_RADIUS):
			var x0 := x - FILAMENT_EROSION_RADIUS
			var x1 := x + FILAMENT_EROSION_RADIUS + 1
			var neighborhood := (
				integral[y1 * stride + x1]
				- integral[y0 * stride + x1]
				- integral[y1 * stride + x0]
				+ integral[y0 * stride + x0]
			)
			if neighborhood == required_count:
				eroded_count += 1
	return 1.0 - float(eroded_count) / maxf(float(coverage_count), 1.0)


func _verify_shader_contract() -> void:
	_expect(WritheEmberMaterial.has_preset("hwangyeok_ink_haze"), "ink haze shader preset should exist")
	_expect(
		WritheEmberMaterial.SHADER_CODE.sha256_text() == EXPECTED_SHADER_HASH,
		"shared WritheEmber SHADER_CODE should not change for this preset-only slice"
	)
	var host_source := FileAccess.get_file_as_string("res://scripts/core/loading_ink_haze_host.gd")
	_expect(host_source.contains("WritheEmberMaterial.SCREEN_CLIP_UNIFORMS"), "plain haze shader should reuse the shared screen-clip uniforms")
	_expect(host_source.contains("WritheEmberMaterial.SCREEN_CLIP_FRAGMENT_GUARD"), "plain haze shader should reuse the shared screen-clip guard")
	_expect(not host_source.contains("uniform bool screen_clip_enabled"), "plain haze host should not carry a private copy of the shared clip uniforms")
	_expect(not host_source.contains("vec2 screen_px = SCREEN_UV / SCREEN_PIXEL_SIZE"), "plain haze host should not carry a private copy of the shared clip math")
	_expect(WritheEmberMaterial.SCREEN_CLIP_UNIFORMS.contains("screen_clip_bottom_wave_amp_px"), "shared clip uniforms should own the irregular bottom-boundary amplitude")
	_expect(WritheEmberMaterial.SCREEN_CLIP_FRAGMENT_GUARD.contains("screen_clip_effective_max.y"), "shared clip guard should apply one irregular bottom boundary to every haze material")
	_expect(host_source.contains("haze_warp_strength"), "plain L1 material should deform the broad ink body instead of sliding a rigid image")
	_expect(host_source.contains("haze_rise_dissipation"), "upper L1 should thin as it rises instead of filling the screen uniformly")
	_expect(host_source.contains("haze_origin_ramp_enabled"), "the lower L1 source should own a screen-space origin ramp")


func _verify_envelope_contract() -> void:
	_expect(is_equal_approx(LoadingInkHazeHost.HAZE_VISIBILITY_GAIN, 1.36), "haze should strengthen the current authored alpha by about 15% without lifting the ink color")
	_expect(is_equal_approx(LoadingInkHazeHost.L1_UPPER_MAX_ALPHA, 0.22), "upper L1 should recede so the plume mass sits near screen center")
	_expect(is_equal_approx(LoadingInkHazeHost.L1_SOURCE_MAX_ALPHA, 0.70), "the lower source should retain the authored base density")
	_expect(is_equal_approx(LoadingInkHazeHost.L1_SOURCE_TOP_RATIO, 0.45), "source ramp start should stay clear of the terminal fade")
	_expect(is_equal_approx(LoadingInkHazeHost.L1_SOURCE_FULL_RATIO, 0.60), "source ramp completion should stay clear of the terminal fade")
	_expect(is_equal_approx(LoadingInkHazeHost.COPY_PROTECTION_BUFFER_PX, 24.0), "ink should keep a 24px authored margin above the loading copy")
	_expect(is_equal_approx(LoadingInkHazeHost.BOOT_COPY_PROTECTION_BUFFER_PX, 12.0), "tip-free boot loading should spend the lower 12px margin on a deeper origin")
	_expect(is_equal_approx(LoadingInkHazeHost.BOOT_TERMINAL_FEATHER_PX, 128.0), "boot loading should keep the long residual fade into black")
	_expect(is_equal_approx(LoadingInkHazeHost.BOOT_TERMINAL_WAVE_AMPLITUDE_PX, 36.0), "boot loading should keep an irregular lower edge after widening the field")
	var at_zero := LoadingInkHazeHost.resolve_stage(0.0, false)
	_expect(is_zero_approx(float(at_zero.get("l1_alpha", -1.0))), "L1 should begin transparent")
	_expect(is_equal_approx(float(at_zero.get("l1_scale", 0.0)), 0.55), "L1 should begin at drop scale 0.55")
	_expect(is_zero_approx(float(at_zero.get("l2_alpha", -1.0))), "L2 should self-gate Stage 7's first frame")
	_expect(is_zero_approx(float(at_zero.get("l3_alpha", -1.0))), "L3 should self-gate Stage 7's first frame")

	var drop_end := LoadingInkHazeHost.resolve_stage(0.10, false)
	_expect(is_equal_approx(float(drop_end.get("l1_alpha", 0.0)), 0.22), "DROP should end at L1 alpha 0.22")
	_expect(is_equal_approx(float(drop_end.get("l1_scale", 0.0)), 0.78), "DROP should end at L1 scale 0.78")
	_expect(is_zero_approx(float(LoadingInkHazeHost.resolve_stage(0.16, false).get("l2_alpha", -1.0))), "L2 should enter at 0.16s")
	_expect(is_zero_approx(float(LoadingInkHazeHost.resolve_stage(0.24, false).get("l3_alpha", -1.0))), "L3 should enter at 0.24s")

	var settled := LoadingInkHazeHost.resolve_stage(0.55, false)
	_expect(is_equal_approx(float(settled.get("l1_alpha", 0.0)), 1.0), "L1 should settle within 0.55s")
	_expect(is_equal_approx(float(settled.get("l1_scale", 0.0)), 1.0), "L1 scale should settle within 0.55s")
	_expect(is_equal_approx(float(settled.get("l2_alpha", 0.0)), 1.0), "L2 should settle within 0.55s")
	_expect(is_equal_approx(float(settled.get("l3_alpha", 0.0)), 1.0), "L3 should settle within 0.55s")

	var forced := LoadingInkHazeHost.resolve_stage(0.02, true)
	for key in ["l1_alpha", "l1_scale", "l2_alpha", "l3_alpha"]:
		_expect(is_equal_approx(float(forced.get(key, 0.0)), 1.0), "force_settled should snap %s to its final value" % key)


func _verify_scroll_contract() -> void:
	var early := LoadingInkHazeHost.resolve_stage(1.0, false)
	var late := LoadingInkHazeHost.resolve_stage(31.0, false)
	for key in ["l1_scroll_y", "l1_source_scroll_y", "l2a_scroll_y", "l2b_scroll_y", "l3_scroll_y"]:
		var early_scroll := float(early.get(key, 0.0))
		var late_scroll := float(late.get(key, 0.0))
		_expect(late_scroll > early_scroll, "%s should advance its sample window in the direction that moves ink upward" % key)
		var texture_row := 500.0
		var early_quad_y := texture_row - early_scroll
		var late_quad_y := texture_row - late_scroll
		_expect(late_quad_y < early_quad_y, "%s should move a texture feature upward on the rendered quad" % key)
	_expect(is_equal_approx(float(late.get("l1_scroll_y", 0.0)), 434.0), "L1 scroll should preserve its rising 14 px/s contract")
	_expect(is_equal_approx(float(late.get("l1_source_scroll_y", 0.0)), 875.0), "the lower source should keep a distinct rising phase and 18 px/s contract")
	_expect(is_equal_approx(float(late.get("l2a_scroll_y", 0.0)), 806.0), "L2a scroll should preserve its rising 26 px/s contract")
	_expect(is_equal_approx(float(late.get("l2b_scroll_y", 0.0)), 682.0), "L2b scroll should preserve its rising 22 px/s contract")
	_expect(is_equal_approx(float(late.get("l3_scroll_y", 0.0)), 1240.0), "L3 scroll should preserve its rising 40 px/s contract")


func _verify_visual_time_contract() -> void:
	LoadingInkHazeHost.prewarm_assets(true)
	var host := LoadingInkHazeHost.new()
	get_root().add_child(host)
	host.show_loading(VIEW_SIZE, 1.0, false, true)
	var first_visual := float(host.get_debug_state().get("visual_elapsed_seconds", -1.0))
	host.show_loading(VIEW_SIZE, 1.20, false, true)
	var stalled_state := host.get_debug_state()
	var stalled_visual := float(stalled_state.get("visual_elapsed_seconds", -1.0))
	_expect(is_equal_approx(first_visual, 1.0), "the visual clock should initialize from the renderer clock")
	_expect(
		is_equal_approx(stalled_visual - first_visual, LoadingInkHazeHost.MAX_VISUAL_STEP_SECONDS),
		"a 200ms loading stall should resume with one bounded visual step instead of teleporting the texture"
	)
	_expect(float(stalled_state.get("absorbed_stall_seconds", 0.0)) > 0.16, "the visual clock should account for the hidden stalled interval")
	host.show_loading(VIEW_SIZE, 1.216, false, true)
	var resumed_visual := float(host.get_debug_state().get("visual_elapsed_seconds", -1.0))
	_expect(
		is_equal_approx(resumed_visual - stalled_visual, 0.016 * LoadingInkHazeHost.VISUAL_CATCHUP_RATE),
		"the visual clock should catch up through bounded smooth steps instead of one large jump"
	)
	_expect(float(host.get_debug_state().get("pending_visual_seconds", 0.0)) > 0.13, "unshown stall time should remain queued for gradual catch-up")
	host.hide_loading()
	var reset_state := host.get_debug_state()
	_expect(float(reset_state.get("last_source_elapsed_seconds", 0.0)) < 0.0, "hide_loading should reset the session visual clock")
	get_root().remove_child(host)
	host.free()


func _verify_resolution_independent_scroll_contract() -> void:
	LoadingInkHazeHost.prewarm_assets(true)
	var reference_host := LoadingInkHazeHost.new()
	var large_host := LoadingInkHazeHost.new()
	get_root().add_child(reference_host)
	get_root().add_child(large_host)
	reference_host.show_loading(VIEW_SIZE, 3.0, false, true, 1.0, false, false)
	large_host.show_loading(Vector2(3670.0, 2131.0), 3.0, false, true, 1.0, false, false)
	var reference_l1 := reference_host.get_node_or_null(NodePath("InkL1")) as Sprite2D
	var large_l1 := large_host.get_node_or_null(NodePath("InkL1")) as Sprite2D
	_expect(
		reference_l1 != null and large_l1 != null and is_equal_approx(reference_l1.region_rect.position.y, large_l1.region_rect.position.y),
		"texture scroll should stay resolution-independent instead of applying view scale twice"
	)
	get_root().remove_child(reference_host)
	reference_host.free()
	get_root().remove_child(large_host)
	large_host.free()


# 종단선 / 페더 / 발원 램프는 셰이더에서 `SCREEN_UV / SCREEN_PIXEL_SIZE`
# (= 프레임버퍼 픽셀)와 비교된다. 캔버스 단위 그대로 올리면 창 크기가 기준
# 해상도와 다른 순간 종단선이 절대 프레임버퍼 y에 고정돼 화면이 클수록 구도가
# 위로 뜬다(전체화면 vs 창모드 불일치). 스트레치 != 1 레그가 없으면 이 계약은
# 공허 GREEN 이 되므로, 배율을 실제로 흔들어서 판정한다.
func _verify_screen_space_unit_contract() -> void:
	var identity := Transform2D.IDENTITY
	var stretched := Transform2D.IDENTITY.scaled(Vector2(1.7335, 1.7335))
	_expect(
		is_equal_approx(LoadingInkHazeHost.canvas_y_to_framebuffer(identity, 1114.5), 1114.5),
		"stretch 1.0 control leg: canvas y should pass through unchanged"
	)
	_expect(
		is_equal_approx(LoadingInkHazeHost.canvas_y_to_framebuffer(stretched, 1114.5), 1114.5 * 1.7335),
		"the terminal line must scale into framebuffer pixels instead of staying at its canvas value"
	)
	_expect(
		is_equal_approx(LoadingInkHazeHost.canvas_length_to_framebuffer(stretched, 128.0), 128.0 * 1.7335),
		"the terminal feather must scale with the framebuffer"
	)
	_expect(
		is_equal_approx(LoadingInkHazeHost.canvas_length_to_framebuffer(stretched, 520.0, false), 520.0 * 1.7335),
		"the terminal wave period lives on screen_px.x and must scale horizontally"
	)

	var root := get_root()
	var restore_scale_size: Vector2i = root.content_scale_size
	root.content_scale_size = Vector2i(root.size.x / 2, root.size.y / 2)
	var live_scale: Vector2 = root.get_final_transform().get_scale()
	_expect(
		live_scale.y > 1.5,
		"content_scale_size halving should force a non-unit stretch (got %s) — without it this leg cannot detect canvas/framebuffer mixing" % str(live_scale)
	)
	if live_scale.y > 1.5:
		LoadingInkHazeHost.prewarm_assets(true)
		var host := LoadingInkHazeHost.new()
		root.add_child(host)
		host.show_loading(VIEW_SIZE, 0.55, false, true, 1.0, false, false)
		var terminal_y := float(host.get_debug_state().get("composition_terminal_y", 0.0))
		var expected_fb_y := LoadingInkHazeHost.canvas_y_to_framebuffer(
			root.get_final_transform() * host.get_canvas_transform(),
			terminal_y
		)
		var sprite := host.get_node_or_null(NodePath("InkL1")) as Sprite2D
		var material: ShaderMaterial = sprite.material as ShaderMaterial if sprite != null else null
		_expect(material != null, "the stretched leg should still own the clipped material")
		if material != null:
			var clip_max: Vector2 = material.get_shader_parameter("screen_clip_max_px")
			_expect(
				is_equal_approx(clip_max.y, expected_fb_y),
				"uploaded terminal line should be %.1f framebuffer px, got %.1f" % [expected_fb_y, clip_max.y]
			)
			_expect(
				not is_equal_approx(clip_max.y, terminal_y),
				"uploading the raw canvas terminal line is the fullscreen-vs-windowed drift bug"
			)
			var source_sprite := host.get_node_or_null(NodePath("InkL1Source")) as Sprite2D
			var source_material: ShaderMaterial = source_sprite.material as ShaderMaterial if source_sprite != null else null
			var ramp: Vector2 = source_material.get_shader_parameter("haze_origin_ramp_px") if source_material != null else Vector2.ZERO
			var canvas_ramp_full := float(host.get_debug_state().get("l1_source_full_y", 0.0))
			_expect(
				canvas_ramp_full > 1.0 and ramp.y > canvas_ramp_full + 1.0,
				"the origin ramp must be converted into framebuffer pixels too"
			)
		host.tear_down()
		root.remove_child(host)
		host.free()
	root.content_scale_size = restore_scale_size


func _verify_boot_lightweight_contract() -> void:
	LoadingInkHazeHost.prewarm_assets(true)
	var host := LoadingInkHazeHost.new()
	get_root().add_child(host)
	host.show_loading(VIEW_SIZE, 0.55, false, true, 1.0, false, false)
	var debug := host.get_debug_state()
	_expect(int(debug.get("sprite_count", 0)) == 2, "boot loading should instantiate the upper L1 and lower source only")
	_expect(int(debug.get("visible_sprite_count", 0)) == 2, "boot loading should draw the upper L1 and lower source")
	var expected_protection_y := LoadingCameoCatalog.get_copy_band_y(VIEW_SIZE) - LoadingInkHazeHost.BOOT_COPY_PROTECTION_BUFFER_PX
	_expect(is_equal_approx(float(debug.get("protection_y", -1.0)), expected_protection_y), "tip-free boot loading should reach the deeper protection line")
	var boot_composition_scale := LoadingInkHazeHost.resolve_composition_scale(VIEW_SIZE, expected_protection_y)
	_expect(is_equal_approx(float(debug.get("terminal_feather_px", -1.0)), 128.0 * boot_composition_scale), "boot loading should keep a gradual lower afterimage")
	_expect(is_equal_approx(float(debug.get("terminal_wave_amp_px", -1.0)), 36.0 * boot_composition_scale), "boot loading should preserve a soft non-horizontal lower boundary")
	_expect(
		float(debug.get("composition_terminal_y", 0.0)) < expected_protection_y - 1.0,
		"tip-free boot loading should still terminate above the protection line instead of hugging the bottom"
	)
	host.tear_down()
	get_root().remove_child(host)
	host.free()


func _verify_full_host_contract() -> void:
	LoadingInkHazeHost.prewarm_assets()
	LoadingInkHazeHost.prewarm_assets()
	var host := LoadingInkHazeHost.new()
	get_root().add_child(host)
	host.show_loading(VIEW_SIZE, 0.55, false, false, 1.0, false, false)
	var debug := host.get_debug_state()
	_expect(host.name == LoadingInkHazeHost.HOST_NAME, "host should keep its stable scene-tree name")
	_expect(host.z_index == 2850 and not host.z_as_relative, "host should render above immediate tips and below the cameo")
	_expect(host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "host should disable physics interpolation")
	_expect(not host.is_processing(), "host should be driven by the loading renderer instead of its own process loop")
	_expect(int(debug.get("sprite_count", 0)) == 5, "full loading should own five sprites including the lower source")
	_expect(int(debug.get("visible_sprite_count", 0)) == 5, "full settled loading should show five sprites")
	_expect(int(debug.get("l1_material_id", 0)) != 0, "L1 should own its fluid-warp material")
	_expect(int(debug.get("l1_source_material_id", 0)) != 0, "the lower source should own its own material instance")
	_expect(int(debug.get("l3_material_id", 0)) != 0, "L3 should own a separate plain material")
	_expect(int(debug.get("l1_material_id", 0)) != int(debug.get("l3_material_id", 0)), "L1 warp uniforms must not leak into L3 through a shared material")
	_expect(int(debug.get("l1_source_material_id", 0)) != int(debug.get("l1_material_id", 0)), "the source ramp must not leak into the upper L1")
	_expect(int(debug.get("l1_source_material_id", 0)) != int(debug.get("l3_material_id", 0)), "the source ramp must not leak into L3")
	_expect(int(debug.get("l2a_material_id", 0)) != 0, "L2a should own a shader material")
	_expect(int(debug.get("l2b_material_id", 0)) != 0, "L2b should own a shader material")
	_expect(int(debug.get("l2a_material_id", 0)) != int(debug.get("l2b_material_id", 0)), "L2 materials should be separate instances")
	var expected_protection_y := LoadingCameoCatalog.get_copy_band_y(VIEW_SIZE) - LoadingInkHazeHost.COPY_PROTECTION_BUFFER_PX * LoadingCameoCatalog.get_view_scale(VIEW_SIZE)
	_expect(is_equal_approx(float(debug.get("protection_y", -1.0)), expected_protection_y), "runtime clamp should protect the copy band")
	var runtime_composition_scale := LoadingInkHazeHost.resolve_composition_scale(VIEW_SIZE, expected_protection_y)
	_expect(is_equal_approx(float(debug.get("terminal_feather_px", -1.0)), 128.0 * runtime_composition_scale), "runtime terminal feather should resolve through a long afterimage instead of separating from black")
	_expect(is_equal_approx(float(debug.get("terminal_wave_amp_px", -1.0)), 36.0 * runtime_composition_scale), "runtime terminal wave should stay irregular without taking excess vertical range")
	_expect(is_equal_approx(float(debug.get("terminal_wave_period_px", -1.0)), 520.0), "runtime terminal variation should remain low-frequency")
	var expected_source_top := VIEW_SIZE.y * 0.45 * LoadingInkHazeHost.resolve_composition_scale(VIEW_SIZE, expected_protection_y)
	var expected_source_full := VIEW_SIZE.y * 0.60 * LoadingInkHazeHost.resolve_composition_scale(VIEW_SIZE, expected_protection_y)
	_expect(is_equal_approx(float(debug.get("l1_source_top_y", -1.0)), expected_source_top), "the source window should begin at 45% of the composition")
	_expect(is_equal_approx(float(debug.get("l1_source_full_y", -1.0)), expected_source_full), "the source ramp should reach full strength at 60% of the composition")
	# 셰이더는 프레임버퍼 픽셀로 비교하므로 기대값도 같은 공간으로 환산한다.
	var to_fb: Transform2D = get_root().get_final_transform() * host.get_canvas_transform()
	var expected_terminal_y := LoadingInkHazeHost.resolve_composition_terminal_y(VIEW_SIZE, expected_protection_y)
	var composition_scale := LoadingInkHazeHost.resolve_composition_scale(VIEW_SIZE, expected_protection_y)
	var expected_clip_fb_y := LoadingInkHazeHost.canvas_y_to_framebuffer(to_fb, expected_terminal_y)
	_expect(
		expected_terminal_y < expected_protection_y - 1.0,
		"the composition terminal must sit above the copy-protection line instead of hugging the bottom"
	)
	_expect(
		is_equal_approx(expected_terminal_y, VIEW_SIZE.y * LoadingInkHazeHost.COMPOSITION_TERMINAL_RATIO),
		"the terminal line should be authored as a screen-height ratio"
	)
	for node_name in ["InkL1", "InkL1Source", "InkL2a", "InkL2b", "InkL3"]:
		var sprite := host.get_node_or_null(NodePath(node_name)) as Sprite2D
		_expect(sprite != null and sprite.material is ShaderMaterial, "%s should own the screen-space terminal fade" % node_name)
		if sprite == null or not sprite.material is ShaderMaterial:
			continue
		var material := sprite.material as ShaderMaterial
		var clip_max: Vector2 = material.get_shader_parameter("screen_clip_max_px")
		_expect(bool(material.get_shader_parameter("screen_clip_enabled")), "%s terminal clip should be enabled" % node_name)
		_expect(is_equal_approx(clip_max.y, expected_clip_fb_y), "%s terminal fade should end exactly at the copy-protection line" % node_name)
		_expect(is_equal_approx(float(material.get_shader_parameter("screen_clip_feather_px")), LoadingInkHazeHost.canvas_length_to_framebuffer(to_fb, 128.0 * composition_scale)), "%s terminal fade should share the long residual transition" % node_name)
		_expect(is_equal_approx(float(material.get_shader_parameter("screen_clip_bottom_wave_amp_px")), LoadingInkHazeHost.canvas_length_to_framebuffer(to_fb, 36.0 * composition_scale)), "%s should share the compact irregular terminal amplitude" % node_name)
		_expect(is_equal_approx(float(material.get_shader_parameter("screen_clip_bottom_wave_period_px")), LoadingInkHazeHost.canvas_length_to_framebuffer(to_fb, 520.0, false)), "%s should share the irregular terminal period" % node_name)
	var l1_sprite := host.get_node_or_null(NodePath("InkL1")) as Sprite2D
	var l1_source_sprite := host.get_node_or_null(NodePath("InkL1Source")) as Sprite2D
	var l3_sprite := host.get_node_or_null(NodePath("InkL3")) as Sprite2D
	var l1_material: ShaderMaterial = l1_sprite.material as ShaderMaterial if l1_sprite != null else null
	var l1_source_material: ShaderMaterial = l1_source_sprite.material as ShaderMaterial if l1_source_sprite != null else null
	var l3_material: ShaderMaterial = l3_sprite.material as ShaderMaterial if l3_sprite != null else null
	_expect(l1_material != null and is_equal_approx(float(l1_material.get_shader_parameter("haze_warp_strength")), 0.012), "L1 should receive the slow domain warp")
	_expect(l1_material != null and is_equal_approx(float(l1_material.get_shader_parameter("haze_rise_expansion")), 0.085), "L1 should widen as smoke rises")
	_expect(l1_material != null and is_equal_approx(float(l1_material.get_shader_parameter("haze_rise_dissipation")), 0.45), "upper L1 should thin by 45% across one screen of rise")
	_expect(l1_material != null and not bool(l1_material.get_shader_parameter("haze_origin_ramp_enabled")), "upper L1 should remain a background layer instead of owning the source ramp")
	_expect(l1_source_material != null and bool(l1_source_material.get_shader_parameter("haze_origin_ramp_enabled")), "the lower source should enable its origin ramp")
	_expect(l1_source_material != null and is_equal_approx(float(l1_source_material.get_shader_parameter("haze_warp_strength")), 0.016), "the lower source should deform independently")
	var source_ramp: Vector2 = l1_source_material.get_shader_parameter("haze_origin_ramp_px") if l1_source_material != null else Vector2.ZERO
	var expected_ramp := Vector2(
		LoadingInkHazeHost.canvas_y_to_framebuffer(to_fb, expected_source_top),
		LoadingInkHazeHost.canvas_y_to_framebuffer(to_fb, expected_source_full)
	)
	_expect(source_ramp.is_equal_approx(expected_ramp), "the source ramp should rise from 45% to 60% of the composition")
	_expect(
		l1_material != null and is_equal_approx(
			float(l1_material.get_shader_parameter("haze_rise_span_px")),
			LoadingInkHazeHost.canvas_length_to_framebuffer(to_fb, VIEW_SIZE.y * composition_scale)
		),
		"the rise span should be uploaded in framebuffer pixels and follow the composition terminal"
	)
	_expect(l1_source_sprite != null and l1_sprite != null and l1_source_sprite.texture == l1_sprite.texture, "the lower source should reuse L1 without adding another texture")
	if l1_source_sprite != null:
		var source_top := l1_source_sprite.position.y - l1_source_sprite.texture.get_height() * l1_source_sprite.scale.y * 0.5
		var source_bottom := l1_source_sprite.position.y + l1_source_sprite.texture.get_height() * l1_source_sprite.scale.y * 0.5
		_expect(source_top <= expected_source_top, "the undistorted source quad should cover the whole origin ramp")
		_expect(is_equal_approx(source_bottom, expected_protection_y), "the source quad should stay pinned to the protection line")
		_expect(is_equal_approx(l1_source_sprite.scale.x, l1_source_sprite.scale.y), "the square L1 source must not be crushed into horizontal bands")
	_expect(l3_material != null and is_zero_approx(float(l3_material.get_shader_parameter("haze_warp_strength"))), "L3 should remain on the cheap unwarped plain path")
	host.hide_loading()
	_expect(not host.visible, "hide_loading should hide the detached host directly")
	host.tear_down()
	_expect(int(host.get_debug_state().get("sprite_count", -1)) == 0, "tear_down should release sprite references")
	get_root().remove_child(host)
	host.free()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
