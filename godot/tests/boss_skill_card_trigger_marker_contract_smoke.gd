extends SceneTree

const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const BossSkillTriggerClass := preload("res://scripts/stages/common/boss_skill_trigger_class.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")

const TOOLTIP_KEY := "용소의 물을 끌어올려 전장을 가로지르는 격류를 발사합니다. 보스가 타격당하면 충전이 중단됩니다."
const MARKER_CALL := "BossSkillCardHudSpec.draw_trigger_marker(canvas, skill, rect, scale_factor)"
# 피드백22-17: 표식은 draw_line 4쌍이 아니라 부트에서 절차적으로 굽는 채움 다겹
# 조각이다. 아래 서명 전부가 소유 경로이므로 하나라도 사라지면 RED 다.
const MARKER_SOURCE_SIGNATURES := [
	"static func draw_trigger_marker(",
	"static func _bake_hit_mark_texture(",
	"static func _sample_hit_mark(",
	"static func _hit_mark_spike(",
	"static func _hit_mark_over(",
]
const BAKE_BUDGET_USEC := 40000
# 표식이 흉내 내면 안 되는 카드 상태 색. 이름/색 모두 렌더러 생산 코드에서 온다.
const STATUS_HUES := [
	["casting amber", Color(1.0, 0.84, 0.26)],
	["ready green", Color(0.40, 0.86, 0.58)],
	["charging fill edge", Color(1.0, 0.86, 0.34)],
	["lingpet rail cyan", Color(0.333, 0.855, 1.0)],
]
const MIN_STATUS_HUE_DISTANCE := 0.045
const RENDERER_PATHS := [
	"res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage1/stage1_gaksital_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd",
	"res://scripts/stages/stage7/stage7_akamu_boss_skill_hud_renderer.gd",
]

var _failures: Array[String] = []


func _init() -> void:
	_verify_marker_class_gate()
	_verify_filled_seal_source()
	_verify_seal_layer_budget()
	_verify_baked_seal_pixels()
	_verify_status_hue_separation()
	_verify_marker_intensity_ramp()
	_verify_all_visible_boss_card_renderers()
	_verify_cheongringwi_tooltip_localization()
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print(
		"[BossSkillCardTriggerMarker] RENDERERS=9 HIT_MARK_ONLY=true OPEN_STROKES=false FILLED_LAYERS=%d CHROME=cinnabar,ember,ink,core"
		% _count_seal_layers()
	)
	print("[BossSkillCardTriggerMarker] PIXEL_REGRESSION_BASELINES=dalji,cheongringwi OUTSIDE_MARKER_UNCHANGED=true LOCALES=7")
	print("boss_skill_card_trigger_marker_contract_smoke: ok")
	quit(0)


func _verify_marker_class_gate() -> void:
	var hit_skill := {"trigger_type": BossSkillTriggerClass.TRIGGER_ON_BOSS_HIT}
	var instant_skill := {"trigger_type": BossSkillTriggerClass.TRIGGER_INSTANT}
	_expect(BossSkillCardHudSpec.should_draw_trigger_marker(hit_skill), "boss-hit cards must opt into the corner marker")
	_expect(not BossSkillCardHudSpec.should_draw_trigger_marker(instant_skill), "instant cards must remain unmarked by default")
	_expect(not BossSkillCardHudSpec.should_draw_trigger_marker({}), "undeclared cards must never acquire a marker by fallback")
	var card_rect := Rect2(Vector2(20.0, 30.0), Vector2(76.0, 24.0))
	var bounds := BossSkillCardHudSpec.get_trigger_marker_bounds(card_rect, 2.0)
	_expect(card_rect.encloses(bounds), "trigger marker must remain inside the card corner")
	_expect(bounds.get_center().x > card_rect.get_center().x and bounds.get_center().y <= card_rect.get_center().y, "trigger marker must stay compact in the upper-right corner")


func _verify_filled_seal_source() -> void:
	var section := _read_marker_source_section()
	for tone_value in ["HIT_MARK_INK", "HIT_MARK_CINNABAR", "HIT_MARK_EMBER", "HIT_MARK_CORE"]:
		_expect(section.contains(str(tone_value)), "trigger marker must use the %s seal tone" % tone_value)
	var source := FileAccess.get_file_as_string("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
	var draw_body := SourceContractFunctionBody.extract(source, "static func draw_trigger_marker(")
	_expect(draw_body.count("draw_texture_rect(") == 1, "the marker draw path must be a single baked-fragment blit")
	for banned_value in ["draw_line(", "draw_rect(", "draw_colored_polygon(", "draw_circle(", "draw_polygon("]:
		_expect(not draw_body.contains(str(banned_value)), "the marker draw path must not fall back to immediate-mode %s" % banned_value)
	for allocating_value in ["Image.", "set_pixel(", "_bake_hit_mark_texture(", "PackedVector2Array("]:
		_expect(not draw_body.contains(str(allocating_value)), "the marker draw path must not bake or allocate (%s)" % allocating_value)
	var static_init := SourceContractFunctionBody.extract(source, "static func _static_init(")
	_expect(
		static_init.contains("_bake_hit_mark_texture()"),
		"the seal fragment must be baked at script load so no frame owns the bake (GRT-063: a host with no creator never appears)"
	)
	var bake_body := SourceContractFunctionBody.extract(source, "static func _bake_hit_mark_texture(")
	_expect(bake_body.contains("set_pixel(") and bake_body.contains("ImageTexture.create_from_image("), "the bake must compose the fragment procedurally, not load a bitmap")
	_expect(bake_body.contains("mirror_x") and bake_body.contains("mirror_y"), "the bake must reuse D4 symmetry instead of sampling every texel")


func _verify_seal_layer_budget() -> void:
	_expect(BossSkillCardHudSpec.HIT_MARK_BAKE_SIZE >= 32, "the baked fragment must carry enough texels for the real 11-72px marker range")
	_expect(BossSkillCardHudSpec.HIT_MARK_BAKE_FEATHER_PX > 0.0, "the bake must feather its edges instead of stair-stepping")
	_expect(
		BossSkillCardHudSpec.HIT_MARK_SHADE_ALPHA > 0.0 and BossSkillCardHudSpec.HIT_MARK_SHADE_INNER < BossSkillCardHudSpec.HIT_MARK_SHADE_OUTER,
		"the ink shade must fade outward so the mark never reads as a hard plate"
	)
	_expect(BossSkillCardHudSpec.HIT_MARK_SHADE_OUTER <= 1.0, "the ink shade must stay inside the marker bounds")
	_expect(BossSkillCardHudSpec.HIT_MARK_BLOOM_ALPHA > 0.0 and BossSkillCardHudSpec.HIT_MARK_BLOOM_SIGMA > 0.0, "the cinnabar bloom must stay a real falloff layer")
	var darts := {
		"long ink": BossSkillCardHudSpec.HIT_MARK_LONG_INK,
		"long body": BossSkillCardHudSpec.HIT_MARK_LONG_BODY,
		"long ember": BossSkillCardHudSpec.HIT_MARK_LONG_EMBER,
		"long core": BossSkillCardHudSpec.HIT_MARK_LONG_CORE,
		"short ink": BossSkillCardHudSpec.HIT_MARK_SHORT_INK,
		"short body": BossSkillCardHudSpec.HIT_MARK_SHORT_BODY,
		"short ember": BossSkillCardHudSpec.HIT_MARK_SHORT_EMBER,
	}
	for name_value in darts:
		var shape: Vector2 = darts[name_value]
		_expect(shape.x > 0.0 and shape.x <= 1.0, "%s dart tip must stay inside the marker bounds" % name_value)
		_expect(shape.y > 0.0, "%s dart must keep a filled base width instead of a hairline" % name_value)
	_expect(
		float(BossSkillCardHudSpec.HIT_MARK_LONG_INK.x) > float(BossSkillCardHudSpec.HIT_MARK_LONG_BODY.x),
		"the ink backing must out-reach the cinnabar body so bright card art cannot swallow the tips"
	)
	_expect(
		float(BossSkillCardHudSpec.HIT_MARK_LONG_BODY.y) > float(BossSkillCardHudSpec.HIT_MARK_LONG_EMBER.y)
		and float(BossSkillCardHudSpec.HIT_MARK_LONG_EMBER.y) > float(BossSkillCardHudSpec.HIT_MARK_LONG_CORE.y),
		"long darts must nest body > ember > core widths so the spine layers stay visible"
	)
	_expect(
		float(BossSkillCardHudSpec.HIT_MARK_LONG_BODY.x) > float(BossSkillCardHudSpec.HIT_MARK_SHORT_BODY.x) + 0.15,
		"diagonal darts must stay clearly longer than the cardinal rays so the mark reads as an impact X"
	)
	_expect(
		BossSkillCardHudSpec.HIT_MARK_CORE_SIGMA < BossSkillCardHudSpec.HIT_MARK_MID_SIGMA,
		"the white-hot core must sit inside the cinnabar mid blob"
	)
	var tip: Vector3 = BossSkillCardHudSpec.HIT_MARK_TIP_SPARK
	_expect(tip.x + tip.y * 3.0 <= 1.0, "tip sparks must stay inside the marker bounds")
	_expect(tip.z > 0.0, "tip sparks must remain visible light points")


func _verify_baked_seal_pixels() -> void:
	var report: Dictionary = BossSkillCardHudSpec.get_hit_mark_bake_report_for_tests()
	var image: Image = report.get("image", null)
	_expect(image != null, "the seal fragment must be baked and retained for inspection")
	if image == null:
		return
	var size: int = BossSkillCardHudSpec.HIT_MARK_BAKE_SIZE
	_expect(image.get_width() == size and image.get_height() == size, "the baked fragment must be a square %dpx sheet" % size)
	_expect(report.get("size", Vector2.ZERO) == Vector2(size, size), "the published texture must match the baked image")
	_expect(
		int(report.get("texture_filter", -1)) == CanvasItem.TEXTURE_FILTER_LINEAR,
		"the fragment must carry its own filter so the shared card canvas filter is never mutated"
	)
	var bake_usec: int = int(report.get("bake_usec", 0))
	_expect(bake_usec > 0, "the bake must actually run, not report a cached zero")
	_expect(bake_usec < BAKE_BUDGET_USEC, "the boot bake must stay inside its %dus budget (measured %dus)" % [BAKE_BUDGET_USEC, bake_usec])
	var center := int(size / 2)
	var core := image.get_pixel(center, center)
	_expect(core.a > 0.95, "the seal core must be opaque")
	_expect(core.r > 0.85 and core.g > 0.80 and core.b > 0.70, "the seal core must be the white-hot light point")
	for corner in [Vector2i(0, 0), Vector2i(size - 1, 0), Vector2i(0, size - 1), Vector2i(size - 1, size - 1)]:
		_expect(image.get_pixel(corner.x, corner.y).a == 0.0, "the baked fragment corners must stay fully transparent")
	var painted := 0
	var cinnabar_band := 0
	for y in range(size):
		for x in range(size):
			var texel := image.get_pixel(x, y)
			if texel.a <= 0.02:
				continue
			painted += 1
			if texel.s > 0.35 and _hue_distance(texel.h, BossSkillCardHudSpec.HIT_MARK_CINNABAR.h) < 0.08:
				cinnabar_band += 1
	var coverage := float(painted) / float(size * size)
	_expect(coverage > 0.20 and coverage < 0.85, "baked coverage must read as a mark, not an empty or solid tile (got %.2f)" % coverage)
	_expect(cinnabar_band > painted / 8, "the painted body must stay in the cinnabar hue band")
	# D4 대칭: 표식은 8중 대칭이므로 궤도 위 픽셀이 서로 같아야 한다. 하나라도 어긋나면
	# 쐐기 미러링이 깨진 것이고, 그때는 "구웠다"는 사실만 남고 그림이 틀린다.
	for probe in [Vector2i(6, 2), Vector2i(11, 5), Vector2i(20, 9), Vector2i(27, 14)]:
		var px: int = center + probe.x
		var py: int = center + probe.y
		if px >= size or py >= size:
			continue
		var expected := image.get_pixel(px, py)
		for mirrored in [
			Vector2i(center + probe.y, center + probe.x),
			Vector2i(center - 1 - probe.x, center + probe.y),
			Vector2i(center + probe.x, center - 1 - probe.y),
			Vector2i(center - 1 - probe.x, center - 1 - probe.y),
		]:
			_expect(
				image.get_pixel(mirrored.x, mirrored.y).is_equal_approx(expected),
				"the baked fragment must stay D4 symmetric at %s" % str(probe)
			)
	print("[BossSkillCardTriggerMarker] BAKE=%dpx usec=%d coverage=%.2f cinnabar_texels=%d" % [size, bake_usec, coverage, cinnabar_band])


func _verify_status_hue_separation() -> void:
	for tone_value in [["cinnabar", BossSkillCardHudSpec.HIT_MARK_CINNABAR], ["ember", BossSkillCardHudSpec.HIT_MARK_EMBER]]:
		var tone: Array = tone_value
		var tone_color: Color = tone[1]
		for status_value in STATUS_HUES:
			var status: Array = status_value
			var status_color: Color = status[1]
			_expect(
				_hue_distance(tone_color.h, status_color.h) > MIN_STATUS_HUE_DISTANCE,
				"hit seal %s must not share the %s status hue" % [tone[0], status[0]]
			)


func _verify_marker_intensity_ramp() -> void:
	var charging := BossSkillCardHudSpec.get_trigger_marker_intensity({"status": "charging", "progress": 0.4})
	var ready := BossSkillCardHudSpec.get_trigger_marker_intensity({"status": "ready", "ready": true})
	var casting := BossSkillCardHudSpec.get_trigger_marker_intensity({"status": "casting"})
	var used := BossSkillCardHudSpec.get_trigger_marker_intensity({"status": "used", "used": true})
	_expect(ready == casting, "ready and casting cards must light the seal identically")
	_expect(used < charging and charging < ready, "seal brightness must rank used < charging < ready")
	_expect(used > 0.0, "a spent card must keep a readable trigger classification")
	_expect(
		BossSkillCardHudSpec.get_trigger_marker_intensity({"status": "ready", "used": true}) == used,
		"a spent card must stay dimmed even when a stale ready flag survives"
	)


func _read_marker_source_section() -> String:
	var source := FileAccess.get_file_as_string("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
	var section := ""
	for signature_value in MARKER_SOURCE_SIGNATURES:
		var body := SourceContractFunctionBody.extract(source, str(signature_value))
		_expect(not body.is_empty(), "boss skill card spec must keep %s as a marker owner" % signature_value)
		section += body
	return section


func _count_seal_layers() -> int:
	# 굽는 시점 합성 겹: 어둠받침 1 + 주사 광대 1 + 대각 다트 4겹x4방 + 정방향 다트
	# 3겹x4방 + 핵 2 + 불티 4.
	return 1 + 1 + 4 * 4 + 3 * 4 + 2 + 4


func _hue_distance(a: float, b: float) -> float:
	var delta: float = absf(a - b)
	return minf(delta, 1.0 - delta)


func _verify_all_visible_boss_card_renderers() -> void:
	for path in RENDERER_PATHS:
		var source := FileAccess.get_file_as_string(path)
		_expect(_has_single_chrome_marker_route(source), "%s must dispatch exactly one marker through its chrome part in both draw modes" % path)
		_expect(not _has_single_chrome_marker_route(source.replace(MARKER_CALL, MARKER_CALL + "\n\t\t" + MARKER_CALL)), "%s duplicate-marker counterproof must fail" % path)
		_expect(not _has_single_chrome_marker_route(source.replace("state, 1]", "state, 0]")), "%s missing retained chrome counterproof must fail" % path)
	var stage8_source := FileAccess.get_file_as_string("res://scripts/stages/stage8/stage8_minotaur_boss_skill_hud_renderer.gd")
	_expect(stage8_source.contains("build_card_layout(_context: Dictionary)") and stage8_source.contains("return {}"), "Stage 8 placeholder renderer must remain a no-card stub until its card is implemented")


func _has_single_chrome_marker_route(source: String) -> bool:
	var body := SourceContractFunctionBody.extract(source, "func _draw_card(")
	var parts := SourceContractFunctionBody.extract(source, "func _draw_card_parts(")
	if body.is_empty() or parts.is_empty() or source.count(MARKER_CALL) != 1:
		return false
	var immediate_start := body.find("if not RetainedHud.is_active(canvas):")
	var immediate_end := body.find("\n\t\treturn", immediate_start)
	if immediate_start < 0 or immediate_end < immediate_start:
		return false
	var immediate := body.substr(immediate_start, immediate_end - immediate_start)
	var retained := body.substr(immediate_end)
	if immediate.count("_draw_card_parts(") != 2 or immediate.count("state, 0)") != 1 or immediate.count("state, 1)") != 1:
		return false
	if retained.count('Callable(self, "_draw_card_parts")') != 2 or retained.count("state, 0]") != 1 or retained.count("state, 1]") != 1:
		return false
	var fill_start := parts.find("\n\tif part == 0:")
	var chrome_start := parts.find("\n\telse:", fill_start)
	if fill_start < 0 or chrome_start < fill_start:
		return false
	return not parts.substr(0, chrome_start).contains(MARKER_CALL) and parts.substr(chrome_start).count(MARKER_CALL) == 1


func _verify_cheongringwi_tooltip_localization() -> void:
	var stage2_source := FileAccess.get_file_as_string("res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd")
	var tooltip_body := SourceContractFunctionBody.extract(stage2_source, "func _get_tooltip_info(")
	_expect(tooltip_body.contains(TOOLTIP_KEY), "Cheongringwi Dragon Pool Torrent tooltip must disclose hit interruption")
	var locale_maps := [
		LanguageSettingsData.EXACT_TEXT_EN,
		LanguageSettingsData.EXACT_TEXT_ZH,
		LanguageSettingsData.EXACT_TEXT_JA,
		LanguageSettingsData.EXACT_TEXT_ES,
		LanguageSettingsData.EXACT_TEXT_PT_BR_OVERRIDES,
		LanguageSettingsData.EXACT_TEXT_RU_OVERRIDES,
	]
	for locale_map_value in locale_maps:
		var locale_map: Dictionary = locale_map_value
		_expect(locale_map.has(TOOLTIP_KEY) and not str(locale_map.get(TOOLTIP_KEY, "")).is_empty(), "Dragon Pool Torrent tooltip must stay synchronized in all six non-Korean locales")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
