extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const CharacterInfoOverlayStatsPresenter := preload(
	"res://scripts/hud/character_info_overlay_stats_presenter.gd"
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

const VIEW_SIZE := Vector2(760.0, 750.0)
const MANIFEST_PATH := (
	"res://assets/ui/tower_training_screen/c01/tower_training_ui_c01_manifest.json"
)
const EXPECTED_HASHES := {
	TowerTrainingUiArtCatalog.ROLE_BACKGROUND:
		"9d0336b60edf1aa075db01266bf69d1532e5d91664969e8e485cebe85deabd74",
	TowerTrainingUiArtCatalog.ROLE_CARD_CHROME:
		"73bf2e0b868c821165f194733f5587f728447150de226a04b0ac2f3cf0ddc1ab",
	TowerTrainingUiArtCatalog.ROLE_STAGE_PANEL:
		"f726e7b8b040e234a0656eae74ce6077a48ec77bdaf012e3a96d7a8d0549f94e",
	TowerTrainingUiArtCatalog.ROLE_STATS_PANEL:
		"25450e7d85833a48d000ecc81f71d0308a1e0ccc273ef5e8a7f9845a8ffd2736",
}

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
	var draw_count := 0

	func _draw() -> void:
		if flow_renderer == null or model.is_empty():
			return
		draw_count += 1
		flow_renderer.call(
			"_draw_node_modal",
			self,
			model,
			{
				"card_renderer": card_renderer,
				"icon_renderer": null,
			}
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_manifest_and_vram_import_chain()
	_verify_measured_content_windows()
	if OS.get_environment(TowerTrainingUiArtCatalog.REMOVED_ROUTE_ENV) == "1":
		_verify_removed_route_fallback_and_red()
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	_verify_atomic_production_prewarm()
	_verify_live_localized_stats_title()
	await _verify_variable_card_production_draws()
	await _dispose_surface()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print(
			"feedback17_ab1_training_ui_wiring_seal: "
			+ "bundle=4 vram_import=4 grt042=prewarmed grt057=no_flat_backing"
		)
		print(
			"feedback17_ab1_training_ui_wiring_seal: "
			+ "variable_cards=1,3,4 ui007=unified_nine_patch live_text=1 locales=7"
		)
		print("feedback17_ab1_training_ui_wiring_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_removed_route_fallback_and_red() -> void:
	var catalog := TowerTrainingUiArtCatalog.new()
	var bundle: Dictionary = catalog.prewarm_all()
	_expect(
		not bool(bundle.get("bundle_ready", true))
		and int(bundle.get("loaded_count", -1)) == 0
		and (bundle.get("rejected_roles", []) as Array).size() == 4,
		"removed-route fixture must reject the entire C01 family"
	)
	var background_catalog := TowerNoncombatNodeBackgroundCatalog.new()
	var background: Dictionary = background_catalog.prewarm_node_kind("training")
	_expect(
		bool(background.get("ready", false))
		and str(background.get("reason", "")) == "legacy_training_ui_fallback"
		and str(background.get("background_path", ""))
		== TowerNoncombatNodeBackgroundCatalog.LEGACY_TRAINING_BACKGROUND_PATH
		and background.get("texture", null) is Texture2D,
		"removed C01 route must retain the complete legacy training presentation"
	)
	print(
		"feedback17_ab1_training_ui_removed_route: "
		+ "bundle=0 legacy_fallback=ready expected_red=1"
	)
	_failures.append("deliberate removed-route fixture must RED the C01 production seal")


func _verify_manifest_and_vram_import_chain() -> void:
	var manifest_value: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	var manifest: Dictionary = manifest_value if manifest_value is Dictionary else {}
	_expect(not manifest.is_empty(), "C01 runtime manifest must parse")
	var import_contract: Dictionary = manifest.get("import", {})
	var runtime_contract: Dictionary = manifest.get("runtime", {})
	_expect(
		int(import_contract.get("compress_mode", -1)) == 2
		and bool(import_contract.get("high_quality", false))
		and not bool(import_contract.get("mipmaps", true)),
		"manifest must seal the VRAM high-quality no-mipmap policy"
	)
	_expect(
		bool(runtime_contract.get("atomic_bundle", false))
		and str(runtime_contract.get("text_policy", ""))
		== "live_localized_runtime_text_only"
		and str(runtime_contract.get("card_count_policy", ""))
		== "repeat_one_card_chrome_for_each_visible_training_action",
		"manifest must seal atomic fallback, live text, and variable-card repetition"
	)
	for role_value: Variant in TowerTrainingUiArtCatalog.ROLES:
		var role := str(role_value)
		var source_path := str(TowerTrainingUiArtCatalog.ASSET_PATHS.get(role, ""))
		_expect(
			FileAccess.get_sha256(source_path) == str(EXPECTED_HASHES.get(role, "")),
			"approved source hash must remain exact for %s" % role
		)
		var config := ConfigFile.new()
		var import_path := source_path + ".import"
		_expect(config.load(import_path) == OK, "%s must track its .png.import" % role)
		var metadata_value: Variant = config.get_value("remap", "metadata", {})
		var metadata: Dictionary = (
			metadata_value as Dictionary if metadata_value is Dictionary else {}
		)
		var dest_files_value: Variant = config.get_value("deps", "dest_files", [])
		var dest_files: Array = dest_files_value if dest_files_value is Array else []
		_expect(
			str(config.get_value("remap", "type", "")) == "CompressedTexture2D"
			and int(config.get_value("params", "compress/mode", -1)) == 2
			and bool(config.get_value("params", "compress/high_quality", false))
			and not bool(config.get_value("params", "mipmaps/generate", true))
			and bool(metadata.get("vram_texture", false))
			and dest_files.size() == 2,
			"%s import sidecar must own the two-format VRAM chain" % role
		)
		for destination_value: Variant in dest_files:
			var destination := str(destination_value)
			var imported_file := FileAccess.open(destination, FileAccess.READ)
			_expect(
				imported_file != null and imported_file.get_length() > 0,
				"%s materialized VRAM texture must be nonempty" % destination
			)


func _verify_atomic_production_prewarm() -> void:
	var catalog := TowerTrainingUiArtCatalog.new()
	var first: Dictionary = catalog.prewarm_all()
	var second: Dictionary = catalog.prewarm_all()
	_expect(
		bool(first.get("bundle_ready", false))
		and int(first.get("loaded_count", -1)) == 4
		and int(first.get("load_attempt_count", -1)) == 4,
		"GRT-042: all four approved textures must prewarm before first draw"
	)
	_expect(
		int(second.get("load_attempt_count", -1)) == 4,
		"GRT-042: repeated prewarm must not repeat file work"
	)
	var instance_ids: Dictionary = {}
	for role_value: Variant in TowerTrainingUiArtCatalog.ROLES:
		var role := str(role_value)
		var texture: Texture2D = catalog.get_texture(role)
		_expect(texture != null, "%s must resolve from the ready atomic bundle" % role)
		if texture != null:
			_expect(
				texture.get_class() == "CompressedTexture2D"
				and Vector2i(texture.get_size())
				== TowerTrainingUiArtCatalog.EXPECTED_SIZES.get(role, Vector2i.ZERO),
				"%s must preserve imported class and approved geometry" % role
			)
			instance_ids[texture.get_instance_id()] = true
	_expect(instance_ids.size() == 4, "the four approved roles must remain distinct textures")

	var background_catalog := TowerNoncombatNodeBackgroundCatalog.new()
	var background_first: Dictionary = background_catalog.prewarm_node_kind("training")
	var background_second: Dictionary = background_catalog.prewarm_node_kind("training")
	_expect(
		str(background_first.get("reason", "")) == "training_ui_bundle_ready"
		and bool(background_first.get("training_ui_bundle_ready", false))
		and background_first.get("texture", null) is Texture2D
		and not bool(background_first.get("fallback_to_stage_background", true)),
		"production retained background owner must consume the same ready bundle"
	)
	_expect(
		bool(background_second.get("cache_hit", false))
		and int(background_second.get("cold_prewarm_usec", -1)) == 0,
		"production background owner must cache the training resolution"
	)


func _verify_measured_content_windows() -> void:
	var card_rect := Rect2(52.0, 150.0, 245.0, 114.5)
	var windows := TowerTrainingUiArtCatalog.get_card_content_windows(card_rect)
	var icon_rect: Rect2 = windows.get("icon", Rect2())
	var cost_rect: Rect2 = windows.get("cost", Rect2())
	var legacy_icon_center := card_rect.position + Vector2(
		card_rect.size.x * 0.18,
		card_rect.size.y * 0.285
	)
	_expect(
		card_rect.encloses(icon_rect)
		and icon_rect.has_area()
		and icon_rect.get_center().y > legacy_icon_center.y + 8.0,
		"BC-1 icon center must come from the measured scroll-disk inner window"
	)
	_expect(
		card_rect.encloses(cost_rect)
		and cost_rect.has_area()
		and cost_rect.end.x <= card_rect.end.x - 24.0,
		"BC-2 cost copy must fit the measured right inner window before the border"
	)
	var stats_rect := Rect2(312.0, 372.0, 405.0, 254.0)
	var stats_content := TowerTrainingUiArtCatalog.get_stats_content_window(stats_rect)
	_expect(
		stats_rect.encloses(stats_content)
		and stats_content.position.x >= stats_rect.position.x + 27.0
		and stats_content.position.y >= stats_rect.position.y + 19.0,
		"BC-3 title, glyphs, and rows must use the measured stats-panel inner window"
	)
	_expect(
		CharacterInfoOverlayStatsPresenter.player_stat_rows_visible_capacity(
			stats_content,
			10,
			true
		) == 10,
		"BC-3 measured stats inner window must retain all ten canonical rows"
	)


func _verify_live_localized_stats_title() -> void:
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
			TowerAscentNodeModalLocalization.KEY_TRAINING_STATS_TITLE
		)
		_expect(not title.is_empty(), "%s stats title must be live localized text" % locale)
		titles[title] = true
	_expect(titles.size() == 7, "all seven supported locales need distinct stats titles")
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)


func _verify_variable_card_production_draws() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(roundi(VIEW_SIZE.x), roundi(VIEW_SIZE.y))
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_flow_renderer = TowerAscentFlowRenderer.new()
	_card_renderer = RuntimePerkOverlayRenderer.new()
	var dependency_state: Dictionary = _card_renderer.prewarm_tower_training_ui_dependencies()
	_expect(
		bool(dependency_state.get("ui007_prewarmed", false))
		and bool(dependency_state.get("live_text_ready", false)),
		"training text and reused UI-007 button must prewarm outside draw"
	)
	_draw_probe = TrainingDrawProbe.new()
	_draw_probe.flow_renderer = _flow_renderer
	_draw_probe.card_renderer = _card_renderer
	_viewport.add_child(_draw_probe)

	var flow_art_catalog: Object = _flow_renderer.get("_training_ui_art_catalog")
	var card_texture: Texture2D = flow_art_catalog.get_texture(
		TowerTrainingUiArtCatalog.ROLE_CARD_CHROME
	)
	var card_texture_id := card_texture.get_instance_id() if card_texture != null else 0
	_expect(card_texture_id != 0, "flow renderer must retain the prewarmed card texture")
	for card_count: int in [1, 3, 4]:
		var modal := TowerAscentNodeModalState.new()
		modal.open(
			"feedback17_ab1_%d" % card_count,
			"training",
			{"muhon": 30, "gold": 0},
			_build_training_actions(card_count)
		)
		var model: Dictionary = modal.build_view_model(VIEW_SIZE)
		var actions: Array = model.get("actions", [])
		var rects: Array = model.get("action_rects", [])
		_expect(
			actions.size() == card_count + 1
			and rects.size() == card_count + 1,
			"production modal state must emit %d cards plus one live end-work action"
			% card_count
		)
		_draw_probe.model = model
		var draw_count_before := _draw_probe.draw_count
		_draw_probe.queue_redraw()
		for _frame in range(4):
			await process_frame
			if _draw_probe.draw_count > draw_count_before:
				break
		var receipt: Dictionary = _flow_renderer.get_training_ui_c01_last_draw_receipt()
		var button_receipt: Dictionary = receipt.get("button_receipt", {})
		_expect(
			bool(receipt.get("bundle_ready", false))
			and int(receipt.get("card_chrome_draw_count", -1)) == card_count
			and int(receipt.get("stage_panel_draw_count", -1)) == 1
			and int(receipt.get("stats_panel_draw_count", -1)) == 1,
			"production draw must repeat one C01 chrome for exactly %d visible cards"
			% card_count
		)
		var content_window_receipts: Array = receipt.get("card_content_windows", [])
		_expect(
			content_window_receipts.size() == card_count,
			"production draw must map measured icon/cost windows for every live card"
		)
		for content_window_value: Variant in content_window_receipts:
			var content_window: Dictionary = (
				content_window_value as Dictionary
				if content_window_value is Dictionary
				else {}
			)
			var live_card_rect: Rect2 = content_window.get("card_rect", Rect2())
			_expect(
				live_card_rect.encloses(content_window.get("icon_rect", Rect2()))
				and live_card_rect.encloses(content_window.get("cost_rect", Rect2())),
				"production C01 content windows must stay enclosed by their card"
			)
		_expect(
			(receipt.get("stats_content_window", Rect2()) as Rect2).has_area(),
			"production C01 draw must expose the measured stats inner window"
		)
		_expect(
			not bool(receipt.get("transparent_margin_flat_backing", true)),
			"GRT-057: promoted transparent margins must have no flat backing plane"
		)
		_expect(
			str(button_receipt.get("route", "")) == "unified_nine_patch"
			and bool(button_receipt.get("live_text", false))
			and str(button_receipt.get("label", ""))
			== TowerAscentNodeModalLocalization.text(
				TowerAscentNodeModalLocalization.KEY_END_WORK
			),
			"training end-work must reuse UI-007 with the runtime-localized label"
		)
		var current_card_texture: Texture2D = flow_art_catalog.get_texture(
			TowerTrainingUiArtCatalog.ROLE_CARD_CHROME
		)
		_expect(
			current_card_texture != null
			and current_card_texture.get_instance_id() == card_texture_id,
			"variable card counts must repeat one retained card texture, not a fixed atlas"
		)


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
