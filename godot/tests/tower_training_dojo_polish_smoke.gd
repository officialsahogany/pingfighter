extends SceneTree

# 수련장 도장 무드 업그레이드(2026-09-21) 씰.
#
# 봉인 대상:
#   1. C02 선택 역할 카탈로그 — C01 번들 준비 판정에 관여하지 않고, 부재 시 조용히
#      비어 있으며, 주입 시 배경 카탈로그가 C02 를 우선한다(제거 시 C01 복귀).
#   2. 실 생산 draw(`_draw_node_modal`) 수령 — 초점 후광(키보드 선택 1 + hover 1),
#      무대 명판(게이지 없을 때만·액자 윗변에 걸침), C02 안창/제목 장식(주입 시만),
#      꽃잎 드리프트(전체/정적 LOD 축소 변형 모두 그림).
#   3. 꽃잎 결정론 레인 — 같은 (index, time) 동일, 좌/우 레터박스 띠 안, 시간이
#      흐르면 낙하.
#   4. 명판 문구 7개 로케일 라이브 텍스트.

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerNoncombatNodeBackgroundCatalog := preload(
	"res://scripts/tower_ascent/tower_noncombat_node_background_catalog.gd"
)
const TowerTrainingUiArtCatalog := preload(
	"res://scripts/tower_ascent/tower_training_ui_art_catalog.gd"
)
const TowerTrainingPresentation := preload(
	"res://scripts/tower_ascent/tower_training_presentation_renderer.gd"
)
const TowerTrainingPetalDrift := preload(
	"res://scripts/tower_ascent/tower_training_petal_drift_renderer.gd"
)

const VIEW_SIZE := Vector2(760.0, 750.0)
const WIDE_VIEW_SIZE := Vector2(1920.0, 1080.0)
const PETAL_TIME := 7.25

var _failures: Array[String] = []
var _viewport: SubViewport = null
var _draw_probe: TrainingDrawProbe = null
var _flow_renderer: Object = null
var _card_renderer: Object = null


class TrainingDrawProbe:
	extends Node2D

	var flow_renderer: Object = null
	var card_renderer: Object = null
	var model: Dictionary = {}
	var render_context: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		if flow_renderer == null or model.is_empty():
			return
		draw_count += 1
		var context := {
			"card_renderer": card_renderer,
			"icon_renderer": null,
			"training_petal_time_sec": PETAL_TIME,
		}
		context.merge(render_context, true)
		flow_renderer.call("_draw_node_modal", self, model, context)


class FakeTimingPresentation:
	extends RefCounted

	func get_visual_model() -> Dictionary:
		return {
			"visible": true,
			"critical_start": 0.45,
			"critical_end": 0.55,
			"great_left_start": 0.30,
			"great_right_end": 0.70,
			"pendulum_position": 0.5,
			"judgment_kind": "",
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_stage_title_locales()
	_verify_optional_catalog_and_background_override()
	_verify_focus_strength_policy()
	_verify_petal_lanes()
	await _verify_production_draw_receipts()
	await _dispose_surface()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print(
			"tower_training_dojo_polish_seal: optional_roles=4 c02_override=inject_remove "
			+ "focus_halo=selected+hover plaque=gauge_exclusive petals=lod_variant locales=7"
		)
		print("tower_training_dojo_polish_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_stage_title_locales() -> void:
	var titles: Dictionary = {}
	for locale: String in [
		LanguageSettings.LANGUAGE_KOREAN,
		LanguageSettings.LANGUAGE_ENGLISH,
		LanguageSettings.LANGUAGE_CHINESE,
		LanguageSettings.LANGUAGE_JAPANESE,
		LanguageSettings.LANGUAGE_SPANISH,
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL,
		LanguageSettings.LANGUAGE_RUSSIAN,
	]:
		LanguageSettings.set_test_locale_override(locale)
		var title := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_STAGE_TITLE
		)
		_expect(not title.is_empty(), "%s stage plaque title must be live localized text" % locale)
		titles[title] = true
	_expect(titles.size() == 7, "all seven supported locales need distinct stage plaque titles")
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_expect(
		TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_STAGE_TITLE
		) == "수련 미리보기",
		"Korean stage plaque copy must be the approved 수련 미리보기"
	)


func _verify_optional_catalog_and_background_override() -> void:
	var catalog := TowerTrainingUiArtCatalog.new()
	var state: Dictionary = catalog.prewarm_all()
	_expect(
		bool(state.get("bundle_ready", false)),
		"C01 bundle must stay ready; C02 optional roles never gate it"
	)
	_expect(
		TowerTrainingUiArtCatalog.OPTIONAL_ROLES.size() == 4
		and catalog.get_optional_asset_paths().size() == 4,
		"C02 catalog must declare exactly four optional roles with paths"
	)
	for role_value: Variant in TowerTrainingUiArtCatalog.OPTIONAL_ROLES:
		var role := str(role_value)
		var path := str(TowerTrainingUiArtCatalog.OPTIONAL_ASSET_PATHS.get(role, ""))
		_expect(
			path.begins_with(TowerTrainingUiArtCatalog.ASSET_DIR_C02)
			and path.ends_with("_imagegen_c02.png"),
			"%s must live under the C02 asset directory with the imagegen suffix" % role
		)
		var expected_size: Vector2i = TowerTrainingUiArtCatalog.OPTIONAL_EXPECTED_SIZES.get(
			role, Vector2i.ZERO
		)
		_expect(expected_size.x > 0 and expected_size.y > 0, "%s needs an approved size" % role)
		var texture: Texture2D = catalog.get_optional_texture(role)
		if texture != null:
			# 착지 뒤에는 승인 크기와 정확히 일치해야 한다(다르면 카탈로그가 거부한다).
			_expect(
				Vector2i(texture.get_size()) == expected_size,
				"%s landed asset must match the approved C02 geometry" % role
			)
	var rejected: Array = state.get("optional_rejected_roles", [])
	_expect(rejected.is_empty(), "no C02 optional role may be rejected: %s" % str(rejected))
	# GRT-042 계수 분리: C01 4장 계수는 C02 가 착지해도 4 그대로, 선택 역할은 자기 계수로.
	var loaded_optional: Array = state.get("optional_loaded_roles", [])
	_expect(
		int(state.get("load_attempt_count", -1)) == 4
		and int(state.get("optional_load_attempt_count", -1)) == loaded_optional.size() + rejected.size(),
		"C02 loads must not disturb the C01 GRT-042 load count (got %s / optional %s)"
		% [state.get("load_attempt_count"), state.get("optional_load_attempt_count")]
	)

	# 배경 카탈로그: 주입 → C02 우선, 제거 → C01 복귀(부정 leg).
	var background_catalog := TowerNoncombatNodeBackgroundCatalog.new()
	var baseline: Dictionary = background_catalog.prewarm_node_kind("training")
	var baseline_texture: Texture2D = baseline.get("texture", null)
	_expect(
		bool(baseline.get("ready", false)) and baseline_texture != null,
		"training background must resolve before any C02 injection"
	)
	var fake_background := _make_fake_texture(Vector2i(1920, 1080))
	background_catalog.debug_set_training_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02,
		fake_background
	)
	var overridden: Dictionary = background_catalog.prewarm_node_kind("training")
	var overridden_texture: Texture2D = overridden.get("texture", null)
	_expect(
		overridden_texture != null
		and overridden_texture.get_instance_id() == fake_background.get_instance_id()
		and bool(overridden.get("training_ui_c02_background", false))
		and str(overridden.get("background_path", ""))
		== TowerTrainingUiArtCatalog.OPTIONAL_ASSET_PATHS[
			TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02
		]
		and str(overridden.get("reason", "")) == "training_ui_bundle_ready",
		"an injected C02 background must win over the C01 paper and report its path"
	)
	background_catalog.debug_set_training_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02,
		null
	)
	var restored: Dictionary = background_catalog.prewarm_node_kind("training")
	var restored_texture: Texture2D = restored.get("texture", null)
	_expect(
		restored_texture != null
		and restored_texture.get_instance_id() != fake_background.get_instance_id()
		and not bool(restored.get("training_ui_c02_background", true)),
		"removing the C02 background must fall back to the retained C01 route"
	)


func _verify_focus_strength_policy() -> void:
	_expect(
		is_zero_approx(TowerTrainingPresentation.resolve_training_card_focus_strength(false, 0.0, false)),
		"an idle unfocused card draws no halo"
	)
	_expect(
		is_equal_approx(
			TowerTrainingPresentation.resolve_training_card_focus_strength(true, 0.0, false),
			TowerTrainingPresentation.TRAINING_CARD_FOCUS_SELECTED_STRENGTH
		),
		"keyboard focus alone yields the soft selected strength"
	)
	_expect(
		is_equal_approx(
			TowerTrainingPresentation.resolve_training_card_focus_strength(false, 0.5, false),
			0.5
		)
		and is_equal_approx(
			TowerTrainingPresentation.resolve_training_card_focus_strength(true, 0.9, false),
			0.9
		),
		"pointer hover blend wins over the selected floor"
	)
	_expect(
		is_equal_approx(
			TowerTrainingPresentation.resolve_training_card_focus_strength(false, 0.2, true),
			1.0
		),
		"a pressed card is fully lit"
	)


func _verify_petal_lanes() -> void:
	var drift := TowerTrainingPetalDrift.new()
	var content_scale := minf(WIDE_VIEW_SIZE.x / 760.0, WIDE_VIEW_SIZE.y / 750.0)
	var content_offset_x := (WIDE_VIEW_SIZE.x - 760.0 * content_scale) * 0.5
	var band := TowerTrainingPetalDrift.side_band_width(WIDE_VIEW_SIZE, content_offset_x, content_scale)
	_expect(
		band >= content_offset_x and band < WIDE_VIEW_SIZE.x * 0.3,
		"the petal side band must cover the letterbox margin without reaching the cards"
	)
	var sway_limit := TowerTrainingPetalDrift.SWAY_AMP_MAX * content_scale + 0.5
	var margin := TowerTrainingPetalDrift.EDGE_MARGIN * content_scale + 0.5
	for index in range(TowerTrainingPetalDrift.PETAL_COUNT):
		var first := drift.petal_state(index, PETAL_TIME, WIDE_VIEW_SIZE, content_offset_x, content_scale)
		var again := drift.petal_state(index, PETAL_TIME, WIDE_VIEW_SIZE, content_offset_x, content_scale)
		_expect(
			(first.get("center", Vector2.ZERO) as Vector2).is_equal_approx(again.get("center", Vector2.ONE))
			and is_equal_approx(float(first.get("rotation", 0.0)), float(again.get("rotation", 1.0))),
			"petal %d must be deterministic for the same time" % index
		)
		var center: Vector2 = first.get("center", Vector2.ZERO)
		if bool(first.get("left_side", false)):
			_expect(
				center.x <= band + sway_limit,
				"left petal %d must stay inside the left letterbox band" % index
			)
		else:
			_expect(
				center.x >= WIDE_VIEW_SIZE.x - band - sway_limit,
				"right petal %d must stay inside the right letterbox band" % index
			)
		_expect(
			center.y >= -margin and center.y <= WIDE_VIEW_SIZE.y + margin,
			"petal %d must loop inside the vertical margin" % index
		)
		var later := drift.petal_state(index, PETAL_TIME + 0.5, WIDE_VIEW_SIZE, content_offset_x, content_scale)
		var later_center: Vector2 = later.get("center", Vector2.ZERO)
		var span := WIDE_VIEW_SIZE.y + margin * 2.0
		var fell := later_center.y > center.y or (center.y - later_center.y) > span * 0.5
		_expect(fell, "petal %d must fall over time (or wrap at the seam)" % index)
	_expect(
		TowerTrainingPetalDrift.petal_count_for_lod(true) < TowerTrainingPetalDrift.petal_count_for_lod(false)
		and TowerTrainingPetalDrift.petal_count_for_lod(true) > 0,
		"static LOD keeps a reduced but non-zero petal count (UI-004)"
	)


func _verify_production_draw_receipts() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(roundi(VIEW_SIZE.x), roundi(VIEW_SIZE.y))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_flow_renderer = TowerAscentFlowRenderer.new()
	_card_renderer = RuntimePerkOverlayRenderer.new()
	_card_renderer.prewarm_tower_training_ui_dependencies()
	var presentation: Object = _flow_renderer.get("_training_presentation")
	var dojo_state: Dictionary = presentation.get_training_dojo_debug_state()
	_expect(
		bool(dojo_state.get("petal_drift_ready", false))
		and bool(dojo_state.get("card_focus_halo_ready", false)),
		"boot prewarm must ready the petal atlas and the focus halo before any draw"
	)
	_draw_probe = TrainingDrawProbe.new()
	_draw_probe.flow_renderer = _flow_renderer
	_draw_probe.card_renderer = _card_renderer
	_viewport.add_child(_draw_probe)

	var modal := TowerAscentNodeModalState.new()
	modal.open("dojo_polish", "training", {"muhon": 30, "gold": 0}, _build_training_actions(4))
	var model: Dictionary = modal.build_view_model(VIEW_SIZE)
	var stage_rect: Rect2 = model.get("training_stage_rect", Rect2())
	_expect(stage_rect.has_area() and int(model.get("selected_index", -1)) == 0,
		"production training model must expose the stage rect and keyboard focus on card 0")

	# 1) 유휴 프레임: 선택 후광 1, 명판 표시, 꽃잎 전체. C02 안창/장식/낙관은 실제
	# 착지 여부를 그대로 반영해야 한다(착지 전 0, 착지 후 안창 1·장식 2·낙관 1).
	var art_catalog: Object = _flow_renderer.get("_training_ui_art_catalog")
	var landed_interior: bool = art_catalog.has_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_STAGE_INTERIOR_C02
	)
	var landed_flourish: bool = art_catalog.has_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_TITLE_FLOURISH_C02
	)
	var landed_seal: bool = art_catalog.has_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_TITLE_SEAL_C02
	)
	var receipt := await _draw_and_take_receipt(model, {})
	_expect(
		int(receipt.get("card_focus_halo_draw_count", -1)) == 1,
		"idle frame draws exactly one focus halo for the keyboard-selected card"
	)
	# 상태 문구: C02 도장 배경이 있으면 마루 위 한지색+외곽선, 없으면 먹색.
	var landed_background: bool = art_catalog.has_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02
	)
	_expect(
		str(receipt.get("status_text_style", "")) == ("deck_paper_outlined" if landed_background else "ink"),
		"status text style must follow the landed C02 background (landed=%s got=%s)"
		% [landed_background, receipt.get("status_text_style", "")]
	)
	_expect(
		bool(receipt.get("stage_plaque_drawn", false)),
		"idle frame draws the 수련 미리보기 plaque"
	)
	var plaque_rect: Rect2 = receipt.get("stage_plaque_rect", Rect2())
	_expect(
		plaque_rect.has_area()
		and plaque_rect.position.y < stage_rect.position.y
		and plaque_rect.end.y > stage_rect.position.y - 0.5
		and absf(plaque_rect.get_center().x - stage_rect.get_center().x) < 1.0
		and plaque_rect.size.x <= stage_rect.size.x * 0.72 + 0.5,
		"plaque must straddle the stage top edge, centered, within the stage width"
	)
	_expect(
		int(receipt.get("petal_draw_count", 0)) >= TowerTrainingPetalDrift.PETAL_COUNT - 2
		and int(receipt.get("petal_draw_count", 0)) <= TowerTrainingPetalDrift.PETAL_COUNT
		and not bool(receipt.get("petal_reduced_lod", true)),
		"idle frame draws the full petal lane set"
	)
	_expect(
		int(receipt.get("stage_interior_draw_count", -1)) == (1 if landed_interior else 0)
		and int((receipt.get("title_ornament_receipt", {}) as Dictionary).get("flourish_draw_count", -1))
			== (2 if landed_flourish else 0)
		and int((receipt.get("title_ornament_receipt", {}) as Dictionary).get("seal_draw_count", -1))
			== (1 if landed_seal else 0),
		"idle frame must draw C02 interior/ornaments exactly when they are landed (interior=%s flourish=%s seal=%s)"
		% [landed_interior, landed_flourish, landed_seal]
	)
	# 부정 leg: 세 역할을 비우면(착지 여부와 무관하게) 안창·장식·낙관은 0 이어야 한다.
	for role: String in [
		TowerTrainingUiArtCatalog.ROLE_STAGE_INTERIOR_C02,
		TowerTrainingUiArtCatalog.ROLE_TITLE_FLOURISH_C02,
		TowerTrainingUiArtCatalog.ROLE_TITLE_SEAL_C02,
	]:
		art_catalog.debug_set_optional_texture(role, null)
	receipt = await _draw_and_take_receipt(model, {})
	_expect(
		int(receipt.get("stage_interior_draw_count", -1)) == 0
		and int((receipt.get("title_ornament_receipt", {}) as Dictionary).get("flourish_draw_count", -1)) == 0
		and int((receipt.get("title_ornament_receipt", {}) as Dictionary).get("seal_draw_count", -1)) == 0,
		"with the C02 roles cleared the interior and title ornaments draw nothing"
	)
	var full_petals := int(receipt.get("petal_draw_count", 0))

	# 2) 정적 HUD LOD: 꽃잎 축소 변형이 여전히 그려진다(UI-004).
	receipt = await _draw_and_take_receipt(model, {"node_modal_static_hud_lod": true})
	_expect(
		bool(receipt.get("petal_reduced_lod", false))
		and int(receipt.get("petal_draw_count", 0)) > 0
		and int(receipt.get("petal_draw_count", 0)) <= TowerTrainingPetalDrift.STATIC_LOD_PETAL_COUNT
		and int(receipt.get("petal_draw_count", 0)) < full_petals,
		"static LOD must still draw a reduced petal set"
	)

	# 3) 포인터 hover: 선택 카드 + hover 카드 = 후광 2.
	var hover_model := model.duplicate(true)
	var visuals: Array = []
	for index in range(4):
		visuals.append({"hover_blend": 1.0 if index == 2 else 0.0, "pressed": false})
	hover_model["interaction_visuals"] = visuals
	hover_model["has_pointer_visuals"] = true
	receipt = await _draw_and_take_receipt(hover_model, {})
	_expect(
		int(receipt.get("card_focus_halo_draw_count", -1)) == 2,
		"a hovered card adds a second halo beside the keyboard-selected one"
	)

	# 4) 판정 게이지가 보이는 동안 명판은 숨는다(겹침 금지).
	receipt = await _draw_and_take_receipt(
		model,
		{"training_timing_presentation": FakeTimingPresentation.new()}
	)
	_expect(
		not bool(receipt.get("stage_plaque_drawn", true))
		and not (receipt.get("stage_plaque_rect", Rect2(0, 0, 1, 1)) as Rect2).has_area(),
		"the plaque must yield the top band to the visible timing gauge"
	)

	# 5) C02 주입: 안창 1, 장식 2, 낙관 1 — 제목 양옆·설명 오른쪽에 자리한다.
	art_catalog.debug_set_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_STAGE_INTERIOR_C02,
		_make_fake_texture(Vector2i(1024, 500))
	)
	art_catalog.debug_set_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_TITLE_FLOURISH_C02,
		_make_fake_texture(Vector2i(512, 160))
	)
	art_catalog.debug_set_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_TITLE_SEAL_C02,
		_make_fake_texture(Vector2i(160, 160))
	)
	receipt = await _draw_and_take_receipt(model, {})
	var ornament: Dictionary = receipt.get("title_ornament_receipt", {})
	var content_scale := float(model.get("content_scale", 1.0))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var title_center_x := content_offset.x + 380.0 * content_scale
	var left_rect: Rect2 = ornament.get("flourish_left_rect", Rect2())
	var right_rect: Rect2 = ornament.get("flourish_right_rect", Rect2())
	var seal_rect: Rect2 = ornament.get("seal_rect", Rect2())
	_expect(
		int(receipt.get("stage_interior_draw_count", -1)) == 1,
		"an injected C02 interior draws once inside the stage frame"
	)
	_expect(
		int(ornament.get("flourish_draw_count", -1)) == 2
		and left_rect.has_area() and right_rect.has_area()
		and left_rect.end.x < title_center_x
		and right_rect.position.x > title_center_x
		and is_equal_approx(left_rect.size.x, right_rect.size.x),
		"title flourishes must flank the centered title symmetrically"
	)
	_expect(
		int(ornament.get("seal_draw_count", -1)) == 1
		and seal_rect.has_area()
		and seal_rect.position.x > title_center_x
		and seal_rect.position.y > left_rect.end.y,
		"the seal must sit right of the description line below the title"
	)
	# 부정 leg: 제거하면 다시 0.
	for role: String in [
		TowerTrainingUiArtCatalog.ROLE_STAGE_INTERIOR_C02,
		TowerTrainingUiArtCatalog.ROLE_TITLE_FLOURISH_C02,
		TowerTrainingUiArtCatalog.ROLE_TITLE_SEAL_C02,
	]:
		art_catalog.debug_set_optional_texture(role, null)
	receipt = await _draw_and_take_receipt(model, {})
	_expect(
		int(receipt.get("stage_interior_draw_count", -1)) == 0
		and int((receipt.get("title_ornament_receipt", {}) as Dictionary).get("flourish_draw_count", -1)) == 0,
		"removing injected C02 art must return the draw to the C01-only path"
	)


func _draw_and_take_receipt(model: Dictionary, render_context: Dictionary) -> Dictionary:
	_draw_probe.model = model
	_draw_probe.render_context = render_context
	var draw_count_before := _draw_probe.draw_count
	_draw_probe.queue_redraw()
	for _frame in range(6):
		await process_frame
		if _draw_probe.draw_count > draw_count_before:
			break
	_expect(_draw_probe.draw_count > draw_count_before, "production draw probe must redraw")
	return _flow_renderer.get_training_ui_c01_last_draw_receipt()


func _make_fake_texture(size: Vector2i) -> Texture2D:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.5, 0.4, 0.3, 1.0))
	return ImageTexture.create_from_image(image)


func _build_training_actions(card_count: int) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	for index in range(card_count):
		actions.append({
			"id": "training_choice_%d" % index,
			"label": "수련 선택 %d" % (index + 1),
			"cost_text": "1 무혼",
			"enabled": true,
			"payload": {
				"choice": {
					"id": "training_choice_%d" % index,
					"name": "수련 선택 %d" % (index + 1),
					"description": "런타임에서 조립한 수련 설명입니다.",
					"level_text": "Lv.0",
					"icon_color": Color("c79643"),
				},
			},
		})
	return actions


func _dispose_surface() -> void:
	if _draw_probe != null and is_instance_valid(_draw_probe):
		_draw_probe.queue_free()
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
	_draw_probe = null
	_viewport = null
	_flow_renderer = null
	_card_renderer = null
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
