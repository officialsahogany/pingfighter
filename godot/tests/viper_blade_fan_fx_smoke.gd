extends SceneTree

# BF-FX-1 월영참/혈영참 부채꼴 검기 텍스처 씰(2026-09-20).
# 1 드로우 경로 조회 전용(프리웜 전 폴백, ImageTexture 생성 0), 2 베이크 사다리(스텝 수·조각 수·크기),
# 3 조각 프로파일(초승달 테 > 워시 > 후광, 양끝 페더, 팔레트 색상, 스크롤 주기 이음매 0),
# 4 런타임 프리웜 사다리 배선, 5 프리웜 후 텍스처 경로 드로우(신규 생성 0),
# 6 픽셀 레그(실창 전용): 부채꼴 영역 강한 임계 lit 카운트, 바깥 0, 혈영참 붉은 우세, 이전/이후 캡처.
# 헤드리스 러너는 픽셀 레그를 건너뛴다. run_blade_fan_fx_vulkan_qa.ps1 이 그 레그의 정본이다.

const Pieces := preload("res://scripts/characters/viper_blade_fan_texture_cache.gd")
const Renderer := preload("res://scripts/characters/viper_skill_blade_effect_renderer.gd")
const ViperSkillRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")

const CAPTURE_DIR := "res://.godot/codex_logs/blade_fan_fx"
const VIEW_SIZE := Vector2i(760, 750)
const BACKGROUND := Color(0.035, 0.06, 0.10)
const BLADE_POS := Vector2(380.0, 430.0)
const BLADE_WIDTH := 350.0
const RUNTIME_LADDER_BUDGET := 64

var failures: Array[String] = []
var checks := 0


class FxCanvas:
	extends Node2D
	var renderer: Object = null
	var legacy := false
	var dark := false
	var blade_pos := Vector2.ZERO
	var blade_width := 350.0
	var trail: Array = []
	var draw_background := true
	var draw_count := 0

	func _draw() -> void:
		if draw_background:
			draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), BACKGROUND, true)
		if renderer == null:
			return
		draw_count += 1
		var constants: Dictionary = renderer.get_draw_constants(350.0, 55.0, 83.0, 30.0, 66.0, 90.0)
		if legacy:
			renderer.draw_blade_projectile_legacy(self, blade_pos, blade_width, dark, trail, 1.0, Vector2.ZERO, constants)
		else:
			renderer.draw_blade_projectile(self, blade_pos, blade_width, dark, trail, 1.0, Vector2.ZERO, constants)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _test_draw_path_before_prewarm()
	_test_bake_ladder()
	_test_piece_profiles()
	_test_runtime_ladder_wiring()
	await _test_draw_path_after_prewarm()
	if DisplayServer.get_name().to_lower().find("headless") < 0:
		await _test_pixels()
	else:
		print("BFFX pixel leg skipped (headless); run tools/run_blade_fan_fx_vulkan_qa.ps1")
	for failure in failures:
		push_error(failure)
	print("BFFX checks=%d failures=%d" % [checks, failures.size()])
	if failures.is_empty():
		print("viper_blade_fan_fx_smoke: ok")
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func expect(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)


func _make_trail(head: Vector2, points: int) -> Array:
	var trail: Array = []
	for i in range(points):
		var back := float(points - 1 - i)
		trail.append(head + Vector2(-back * 1.6, back * 11.0))
	return trail


func _make_canvas(legacy: bool, dark: bool) -> FxCanvas:
	var canvas := FxCanvas.new()
	canvas.name = "BladeFanFxCanvas"
	canvas.renderer = Renderer.new()
	canvas.legacy = legacy
	canvas.dark = dark
	canvas.blade_pos = BLADE_POS
	canvas.blade_width = BLADE_WIDTH
	canvas.trail = _make_trail(BLADE_POS, 20)
	return canvas


# ---------------------------------------------------------------------------
# 1. 프리웜 전: 드로우는 조회 전용(굽지 않음) + 폴백 경로.
# ---------------------------------------------------------------------------

func _test_draw_path_before_prewarm() -> void:
	Pieces.reset_for_test()
	expect(Pieces.get_texture("fan_air") == null and Pieces.get_texture("wake") == null, "leg1 get_texture before prewarm returns null")
	expect(not Pieces.is_prewarmed(), "leg1 cache starts cold")
	var creates_before := Pieces.get_texture_create_count()
	var canvas := _make_canvas(false, false)
	root.add_child(canvas)
	canvas.queue_redraw()
	for _i in range(2):
		await process_frame
	if canvas.draw_count > 0:
		expect(not bool(canvas.renderer.last_projectile_draw_textured), "leg1 cold draw falls back to the legacy fan (no textured path)")
	else:
		print("BFFX leg1 note: _draw did not run in this runner; textured flag not observed")
	expect(Pieces.get_texture_create_count() == creates_before, "leg1 draw path never creates ImageTexture (GRT-003)")
	expect(not Pieces.is_prewarmed() and Pieces.get_piece_count() == 0, "leg1 draw path did not bake any piece")
	canvas.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# 2. 베이크 사다리: 스텝 수, 조각 수, 크기, 멱등.
# ---------------------------------------------------------------------------

func _test_bake_ladder() -> void:
	Pieces.reset_for_test()
	var creates_before := Pieces.get_texture_create_count()
	var steps := 0
	while not Pieces.prewarm_step():
		steps += 1
		if steps > 400:
			break
	expect(Pieces.is_prewarmed(), "leg2 ladder completes")
	expect(steps == Pieces.expected_prewarm_steps(), "leg2 ladder step count matches expected (%d vs %d)" % [steps, Pieces.expected_prewarm_steps()])
	expect(steps >= 6 and steps <= 24, "leg2 ladder is sliced but bounded (%d steps)" % steps)
	expect(Pieces.has_all_pieces() and Pieces.get_piece_count() == Pieces.PIECE_ROLES.size() and Pieces.PIECE_ROLES.size() == 6, "leg2 six pieces baked")
	expect(Pieces.get_texture_create_count() == creates_before + 6, "leg2 exactly one ImageTexture per piece")
	expect(Pieces.prewarm_step(), "leg2 completed ladder stays idempotent")
	expect(Pieces.get_texture_create_count() == creates_before + 6, "leg2 idempotent step creates nothing")
	var fan: Texture2D = Pieces.get_texture("fan_air")
	var streak: Texture2D = Pieces.get_texture("streak_air")
	var wake: Texture2D = Pieces.get_texture("wake")
	var ember: Texture2D = Pieces.get_texture("ember")
	expect(fan != null and fan.get_width() == Pieces.FAN_WIDTH and fan.get_height() == Pieces.FAN_HEIGHT, "leg2 fan piece size")
	expect(streak != null and streak.get_width() == Pieces.STREAK_PERIOD * 2 and streak.get_height() == Pieces.STREAK_HEIGHT, "leg2 streak piece holds two periods")
	expect(wake != null and wake.get_width() == Pieces.WAKE_WIDTH and wake.get_height() == Pieces.WAKE_HEIGHT, "leg2 wake piece size")
	expect(ember != null and ember.get_width() == Pieces.EMBER_SIZE, "leg2 ember piece size")
	expect(Pieces.total_baked_pixels() <= 120000, "leg2 baked pixel budget (%d)" % Pieces.total_baked_pixels())


# ---------------------------------------------------------------------------
# 3. 조각 프로파일.
# ---------------------------------------------------------------------------

func _fan_pixel(image: Image, u: float, v: float) -> Color:
	var x := clampi(int(u * float(Pieces.FAN_WIDTH)), 0, Pieces.FAN_WIDTH - 1)
	var y := clampi(int(v * float(Pieces.FAN_HEIGHT)), 0, Pieces.FAN_HEIGHT - 1)
	return image.get_pixel(x, y)


func _fan_row_alpha_avg(image: Image, v: float, u_start: float, u_end: float) -> float:
	var y := clampi(int(v * float(Pieces.FAN_HEIGHT)), 0, Pieces.FAN_HEIGHT - 1)
	var x0 := clampi(int(u_start * float(Pieces.FAN_WIDTH)), 0, Pieces.FAN_WIDTH - 1)
	var x1 := clampi(int(u_end * float(Pieces.FAN_WIDTH)), 0, Pieces.FAN_WIDTH - 1)
	var total := 0.0
	var count := 0
	for x in range(x0, x1 + 1):
		total += image.get_pixel(x, y).a
		count += 1
	return total / max(1.0, float(count))


func _test_piece_profiles() -> void:
	var fan_air: Image = Pieces.get_texture("fan_air").get_image()
	var fan_dark: Image = Pieces.get_texture("fan_dark").get_image()
	expect(fan_air != null and fan_dark != null, "leg3 fan images readable")
	if fan_air == null or fan_dark == null:
		return
	var rim_v := Pieces.RIM_V - 0.015
	var a_center := _fan_row_alpha_avg(fan_air, 0.03, 0.3, 0.7)
	var a_wash := _fan_row_alpha_avg(fan_air, 0.42, 0.3, 0.7)
	var a_rim := _fan_row_alpha_avg(fan_air, rim_v, 0.3, 0.7)
	# rev2(끝선 날카롭게): 날 바깥은 급하게 끊긴다. RIM_V+0.045 에서 거의 투명해야 한다.
	var a_haze := _fan_row_alpha_avg(fan_air, Pieces.RIM_V + 0.045, 0.3, 0.7)
	var a_outer := _fan_row_alpha_avg(fan_air, 0.995, 0.3, 0.7)
	expect(a_rim > a_wash and a_wash > a_haze and a_haze < 0.08, "leg3 radial profile rim(%.2f) > wash(%.2f) > outside(%.2f), outer contour cut sharp" % [a_rim, a_wash, a_haze])
	expect(a_rim > 0.75, "leg3 moon crescent is a strong band (%.2f)" % a_rim)
	expect(a_center > 0.15, "leg3 center core glows (%.2f)" % a_center)
	expect(a_outer < 0.06, "leg3 outer haze feathers to transparent (%.2f)" % a_outer)
	# rev2(끝선 날카롭게): 양옆 페더는 첫 텍셀 열에서만 남는다(u≈0.003 은 어둡고, 옆날선 u≈0.02 는 밝다).
	var a_side := _fan_pixel(fan_air, 0.002, rim_v).a
	var a_side_far := _fan_pixel(fan_air, 0.998, rim_v).a
	expect(a_side < a_rim * 0.5 and a_side_far < a_rim * 0.5, "leg3 angular ends feather within the first texel (%.2f/%.2f vs %.2f)" % [a_side, a_side_far, a_rim])
	var a_side_line := _fan_pixel(fan_air, 0.018, 0.5).a
	var a_side_inner := _fan_pixel(fan_air, 0.10, 0.5).a
	expect(a_side_line > a_side_inner + 0.15, "leg3 side edge line is brighter than the wash beside it (%.2f vs %.2f)" % [a_side_line, a_side_inner])
	var rim_color := _fan_pixel(fan_air, 0.5, rim_v)
	expect((rim_color.r + rim_color.g + rim_color.b) / 3.0 > 0.80, "leg3 air crescent reads as moonlight (lum %.2f)" % ((rim_color.r + rim_color.g + rim_color.b) / 3.0))
	# u=0.5 는 척추선(달빛)이라 워시 색은 옆(u=0.36)에서 읽는다.
	var wash_air := _fan_pixel(fan_air, 0.36, 0.42)
	var wash_dark := _fan_pixel(fan_dark, 0.36, 0.42)
	expect(wash_air.b > wash_air.r + 0.10, "leg3 air wash is violet (b %.2f > r %.2f)" % [wash_air.b, wash_air.r])
	expect(wash_dark.r > wash_dark.b + 0.25, "leg3 dark wash is crimson (r %.2f > b %.2f)" % [wash_dark.r, wash_dark.b])
	# 붓결: 같은 반지름에서 호를 따라 알파가 출렁인다(평면 워시가 아니다).
	var min_a := 1.0
	var max_a := 0.0
	for x in range(int(0.2 * Pieces.FAN_WIDTH), int(0.8 * Pieces.FAN_WIDTH)):
		var a := fan_air.get_pixel(x, int(0.42 * Pieces.FAN_HEIGHT)).a
		min_a = minf(min_a, a)
		max_a = maxf(max_a, a)
	expect(max_a - min_a > 0.12, "leg3 brush strands modulate the wash (%.2f..%.2f)" % [min_a, max_a])
	# 붓결 오버레이: 두 주기 이음매 없음(스크롤 래핑 금지 근거).
	var streak: Image = Pieces.get_texture("streak_air").get_image()
	var seam_error := 0.0
	var samples := 0
	for y in range(0, Pieces.STREAK_HEIGHT, 4):
		for x in range(0, Pieces.STREAK_PERIOD, 8):
			seam_error += absf(streak.get_pixel(x, y).a - streak.get_pixel(x + Pieces.STREAK_PERIOD, y).a)
			samples += 1
	expect(seam_error / max(1.0, float(samples)) < 0.004, "leg3 streak piece is periodic across its two halves (avg |da| %.4f)" % (seam_error / max(1.0, float(samples))))
	var streak_max := 0.0
	for x in range(Pieces.STREAK_PERIOD):
		streak_max = maxf(streak_max, streak.get_pixel(x, int(0.45 * Pieces.STREAK_HEIGHT)).a)
	expect(streak_max > 0.35, "leg3 streak strands are visible (%.2f)" % streak_max)
	# 잔광 띠/불티: 무채색, 가운데 밝고 가장자리 투명.
	var wake: Image = Pieces.get_texture("wake").get_image()
	var wake_mid := wake.get_pixel(Pieces.WAKE_WIDTH / 2, Pieces.WAKE_HEIGHT / 2)
	var wake_edge := wake.get_pixel(Pieces.WAKE_WIDTH / 2, 0)
	var wake_end := wake.get_pixel(0, Pieces.WAKE_HEIGHT / 2)
	expect(wake_mid.a > 0.8 and wake_edge.a < 0.15 and wake_end.a < 0.15, "leg3 wake band profile (%.2f/%.2f/%.2f)" % [wake_mid.a, wake_edge.a, wake_end.a])
	expect(absf(wake_mid.r - wake_mid.b) < 0.01, "leg3 wake is neutral (tinted by vertex color)")
	var ember: Image = Pieces.get_texture("ember").get_image()
	expect(ember.get_pixel(Pieces.EMBER_SIZE / 2, Pieces.EMBER_SIZE / 2).a > 0.8 and ember.get_pixel(0, 0).a < 0.05, "leg3 ember dot profile")


# ---------------------------------------------------------------------------
# 4. 런타임 프리웜 사다리 배선.
# ---------------------------------------------------------------------------

func _test_runtime_ladder_wiring() -> void:
	Pieces.reset_for_test()
	var runtime: Object = ViperSkillRuntime.new()
	var done := false
	var steps := 0
	for _i in range(RUNTIME_LADDER_BUDGET):
		steps += 1
		done = bool(runtime.prewarm_assets_step())
		if done:
			break
	expect(done, "leg4 viper runtime asset ladder completes within %d steps (took %d)" % [RUNTIME_LADDER_BUDGET, steps])
	expect(Pieces.is_prewarmed() and Pieces.has_all_pieces(), "leg4 runtime asset ladder bakes the blade fan pieces")
	print("BFFX runtime ladder steps=%d fan_steps=%d" % [steps, Pieces.expected_prewarm_steps()])
	var runtime_source: String = FileAccess.get_file_as_string("res://scripts/characters/viper_skill_runtime.gd")
	expect(runtime_source.find("BladeFanTextureCache.prewarm_step()") >= 0, "leg4 runtime source advances the fan cache through the step ladder")
	var renderer_source: String = FileAccess.get_file_as_string("res://scripts/characters/viper_skill_blade_effect_renderer.gd")
	expect(renderer_source.find("Pieces.prewarm") < 0 and renderer_source.find("create_from_image") < 0, "leg4 renderer never bakes (draw path is lookup-only)")
	expect(renderer_source.find("draw_primitive(") >= 0, "leg4 renderer submits textured fan via draw_primitive (GRT-066)")


# ---------------------------------------------------------------------------
# 5. 프리웜 후 텍스처 경로 드로우.
# ---------------------------------------------------------------------------

func _test_draw_path_after_prewarm() -> void:
	Pieces.prewarm()
	ImpactFlareTextureCache.prewarm()
	var creates_before := Pieces.get_texture_create_count()
	var canvas := _make_canvas(false, false)
	root.add_child(canvas)
	canvas.queue_redraw()
	for _i in range(2):
		await process_frame
	if canvas.draw_count > 0:
		expect(bool(canvas.renderer.last_projectile_draw_textured), "leg5 warm draw uses the textured fan path")
	else:
		print("BFFX leg5 note: _draw did not run in this runner; textured flag not observed")
	expect(Pieces.get_texture_create_count() == creates_before, "leg5 warm draw creates no ImageTexture")
	canvas.queue_free()
	await process_frame


# ---------------------------------------------------------------------------
# 6. 픽셀 레그(실창 Vulkan 전용).
# ---------------------------------------------------------------------------

func _make_viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport


func _capture(viewport: SubViewport, fx_canvas: Node2D, path: String) -> Image:
	fx_canvas.queue_redraw()
	for _i in range(2):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	expect(image != null and not image.is_empty(), "pixel leg must render through a real viewport")
	if image != null and not image.is_empty() and not path.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		expect(image.save_png(ProjectSettings.globalize_path(path)) == OK, "capture must save: " + path)
	return image


func _is_lit(color: Color, strong: bool) -> bool:
	var delta := maxf(maxf(absf(color.r - BACKGROUND.r), absf(color.g - BACKGROUND.g)), absf(color.b - BACKGROUND.b))
	return delta > (0.45 if strong else 0.08)


func _count_lit(image: Image, rect: Rect2i, strong: bool) -> int:
	var count := 0
	for y in range(max(0, rect.position.y), min(image.get_height(), rect.end.y)):
		for x in range(max(0, rect.position.x), min(image.get_width(), rect.end.x)):
			if _is_lit(image.get_pixel(x, y), strong):
				count += 1
	return count


func _count_hue(image: Image, rect: Rect2i) -> Vector2i:
	var red := 0
	var blue := 0
	for y in range(max(0, rect.position.y), min(image.get_height(), rect.end.y)):
		for x in range(max(0, rect.position.x), min(image.get_width(), rect.end.x)):
			var c := image.get_pixel(x, y)
			if not _is_lit(c, false):
				continue
			if c.r > c.b + 0.12:
				red += 1
			elif c.b > c.r + 0.12:
				blue += 1
	return Vector2i(red, blue)


func _test_pixels() -> void:
	Pieces.prewarm()
	ImpactFlareTextureCache.prewarm()
	var viewport := _make_viewport()
	var half_w := BLADE_WIDTH * 0.5
	var rx := half_w * 1.12 * Pieces.FAN_DRAW_SCALE
	var ry := 55.0 * 1.08 * Pieces.FAN_DRAW_SCALE
	# 부채꼴 호 영역(히트박스 테 + 후광). 아래쪽 여유는 중심 발광/잔광 몫.
	var fan_rect := Rect2i(int(BLADE_POS.x - rx) - 4, int(BLADE_POS.y - ry) - 4, int(rx * 2.0) + 8, int(ry) + 12)
	var far_rect := Rect2i(0, 0, VIEW_SIZE.x, int(BLADE_POS.y - ry) - 30)

	var legacy_air := _make_canvas(true, false)
	viewport.add_child(legacy_air)
	var before_air := await _capture(viewport, legacy_air, CAPTURE_DIR.path_join("before_air.png"))
	legacy_air.queue_free()
	var legacy_dark := _make_canvas(true, true)
	viewport.add_child(legacy_dark)
	await _capture(viewport, legacy_dark, CAPTURE_DIR.path_join("before_dark.png"))
	legacy_dark.queue_free()

	var air := _make_canvas(false, false)
	viewport.add_child(air)
	var after_air := await _capture(viewport, air, CAPTURE_DIR.path_join("after_air.png"))
	expect(bool(air.renderer.last_projectile_draw_textured), "leg6 after_air rendered through the textured path")
	air.queue_free()
	var dark := _make_canvas(false, true)
	viewport.add_child(dark)
	var after_dark := await _capture(viewport, dark, CAPTURE_DIR.path_join("after_dark.png"))
	dark.queue_free()
	if after_air == null or after_dark == null or before_air == null:
		return
	var lit_any := _count_lit(after_air, fan_rect, false)
	var lit_strong := _count_lit(after_air, fan_rect, true)
	var before_strong := _count_lit(before_air, fan_rect, true)
	var far_lit := _count_lit(after_air, far_rect, false)
	print("BFFX pixels air: lit=%d strong=%d before_strong=%d far=%d rect=%s" % [lit_any, lit_strong, before_strong, far_lit, str(fan_rect)])
	expect(lit_any >= 9000, "leg6 textured fan fills the fan region (lit %d)" % lit_any)
	expect(lit_strong >= 1500, "leg6 moon crescent reads at a strong threshold (strong %d, GRT-047)" % lit_strong)
	expect(far_lit == 0, "leg6 nothing is drawn above the fan region (far lit %d)" % far_lit)
	var hue_air := _count_hue(after_air, fan_rect)
	var hue_dark := _count_hue(after_dark, fan_rect)
	print("BFFX hue air(red,blue)=%s dark(red,blue)=%s" % [str(hue_air), str(hue_dark)])
	expect(hue_air.y > hue_air.x * 2, "leg6 월영참 reads violet (blue-dominant %s)" % str(hue_air))
	expect(hue_dark.x > hue_dark.y * 2, "leg6 혈영참 reads crimson (red-dominant %s)" % str(hue_dark))
	viewport.queue_free()
	await process_frame
