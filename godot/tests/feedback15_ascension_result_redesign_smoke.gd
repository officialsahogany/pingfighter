extends SceneTree

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneModalGateController := preload(
	"res://scripts/core/battle_scene_modal_gate_controller.gd"
)
const BattleSceneOverlayInputController := preload(
	"res://scripts/core/battle_scene_overlay_input_controller.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkFusionLocalization := preload(
	"res://scripts/characters/perk_fusion_localization.gd"
)
const PerkFusionByproductCatalog := preload(
	"res://scripts/characters/perk_fusion_byproduct_catalog.gd"
)
const PerkFusionModalLayout := preload(
	"res://scripts/characters/perk_fusion_modal_layout.gd"
)
const PerkFusionColdBootCinematic := preload(
	"res://scripts/hud/perk_fusion_cold_boot_cinematic.gd"
)
const PerkFusionOverlayRenderer := preload(
	"res://scripts/hud/perk_fusion_overlay_renderer.gd"
)
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkIconRenderer := preload(
	"res://scripts/hud/runtime_perk_icon_renderer.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const SourceContractFunctionBody := preload(
	"res://tests/source_contract_function_body.gd"
)

const VIEW_SIZE := Vector2(760.0, 750.0)
const PROJECT_VIEW_SIZE := Vector2(2020.0, 1246.0)
const CANONICAL_PLAYFIELD_WIDTH := 760.0
const SOURCE_IDS := ["heavenly_cape", "poseidon_trident"]
const ASCENSION_IDS := ["static_field", "reverb", "core_stabilize"]
const SLOT_COUNT := 3
const CARD_BAND_MIN_RATIO := 0.55
const CARD_BAND_MAX_RATIO := 0.65
const MAIN_ICON_MIN_SCALE := 1.70
const MAIN_ICON_MAX_SCALE := 2.00
const SECTION_RATIO_TOLERANCE := 0.025

var _failures: Array[String] = []


class FixtureRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class RevealRuntimeState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {}
	var modal_snapshot: Dictionary = {}

	func is_choice_active() -> bool:
		return true

	func get_snapshot() -> Dictionary:
		return {}

	func is_perk_fusion_modal_active() -> bool:
		return true

	func get_perk_fusion_modal_snapshot() -> Dictionary:
		return modal_snapshot.duplicate(true)


class IconRendererProbe:
	extends RefCounted

	var draw_ids: Array[String] = []

	func draw_icon(
		canvas: CanvasItem,
		perk_id: String,
		rect: Rect2,
		alpha: float = 1.0,
		_active: bool = true
	) -> bool:
		draw_ids.append(perk_id)
		canvas.draw_rect(rect, Color(0.18, 0.46, 0.78, alpha), true)
		return true


class ProductionOverlayProbe:
	extends RuntimePerkOverlayRenderer

	var remove_fusion_route := false
	var production_draw_calls := 0

	func draw(
		canvas: CanvasItem,
		runtime_state: Object,
		catalog: Object,
		view_size: Vector2,
		icon_renderer: Object = null,
		mythic_item_runtime: Object = null,
		perf_logger: Object = null
	) -> void:
		if remove_fusion_route:
			return
		production_draw_calls += 1
		super.draw(
			canvas,
			runtime_state,
			catalog,
			view_size,
			icon_renderer,
			mythic_item_runtime,
			perf_logger
		)


class DrawOwner:
	extends Node2D

	var registry: Object = null
	var view_size := Vector2.ZERO
	var production_draw_calls := 0
	var drawer := BattleSceneDrawer.new()

	func request_battle_redraw() -> void:
		queue_redraw()

	func _draw() -> void:
		production_draw_calls += 1
		drawer.draw(self, registry, {"view_size": view_size})


class InputOwner:
	extends Node2D

	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1
		queue_redraw()


class ReadinessFixture:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class ColdBootIconProbe:
	extends RefCounted

	var prepare_calls: Array[Dictionary] = []

	func has_icon(_perk_id: String) -> bool:
		return true

	func prepare_fusion_pair_icon(
		pair_id: String,
		icon_size: Vector2,
		active: bool
	) -> bool:
		prepare_calls.append({
			"pair_id": pair_id,
			"icon_size": icon_size,
			"active": active,
		})
		return true


class AscensionTextDrawSpy:
	extends PerkFusionOverlayRenderer

	var empty_card_rects: Array[Rect2] = []
	var attempted_text_draw_calls := 0
	var empty_slot_text_draw_calls := 0
	var standard_reveal_draw_calls := 0

	func reset_draw_spy(empty_rects: Array[Rect2]) -> void:
		empty_card_rects = empty_rects.duplicate()
		attempted_text_draw_calls = 0
		empty_slot_text_draw_calls = 0
		standard_reveal_draw_calls = 0

	func _capture_text_attempt(text: String, anchor: Vector2) -> void:
		if text.is_empty():
			return
		attempted_text_draw_calls += 1
		for empty_rect: Rect2 in empty_card_rects:
			if empty_rect.has_point(anchor):
				empty_slot_text_draw_calls += 1

	func _draw_standard_reveal(
		_canvas: CanvasItem,
		_record: Dictionary,
		_outcome: String,
		_catalog: Object,
		_layout: Dictionary,
		_icon_renderer: Object
	) -> void:
		standard_reveal_draw_calls += 1

	func _draw_text_fitted_centered(
		_canvas: CanvasItem,
		text: String,
		center: Vector2,
		_font_size: int,
		_color: Color,
		_max_width: float,
		_min_font_size: int = 10
	) -> void:
		_capture_text_attempt(text, center)

	func _draw_fitted_layout_centered(
		_canvas: CanvasItem,
		fit: Dictionary,
		center: Vector2,
		_color: Color
	) -> void:
		_capture_text_attempt(str(fit.get("text", "")), center)

	func _draw_text_fitted(
		_canvas: CanvasItem,
		text: String,
		baseline: Vector2,
		_font_size: int,
		_color: Color,
		_max_width: float,
		_min_font_size: int = 10
	) -> void:
		_capture_text_attempt(text, baseline)

	func _draw_text_centered(
		_canvas: CanvasItem,
		text: String,
		center: Vector2,
		_font_size: int,
		_color: Color
	) -> void:
		_capture_text_attempt(text, center)


class RendererProbeOwner:
	extends Node2D

	var renderer: Object = null
	var snapshot: Dictionary = {}
	var catalog: Object = null
	var icon_renderer: Object = null
	var draw_calls := 0

	func _draw() -> void:
		draw_calls += 1
		renderer.draw(
			self,
			snapshot,
			catalog,
			VIEW_SIZE,
			icon_renderer
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	Engine.max_fps = 48
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)

	var catalog := RuntimePerkCatalog.new()
	_verify_static_field_icon_resource()
	_verify_reusable_slot_binding(catalog)
	_verify_project_viewport_layout_contract()
	_verify_continue_pointer_hit_contract()
	_verify_all_runtime_byproduct_descriptions_fit(catalog)
	_verify_cold_boot_default_pair_size_contract()

	var viewport := SubViewport.new()
	viewport.size = Vector2i(int(VIEW_SIZE.x), int(VIEW_SIZE.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	await _verify_production_draw_route(viewport, catalog)
	await _verify_empty_slot_text_and_legacy_route_draw_spy(viewport, catalog)
	await _verify_production_input_entry_and_finish(viewport, catalog)
	viewport.queue_free()

	var project_viewport := SubViewport.new()
	project_viewport.size = Vector2i(
		int(PROJECT_VIEW_SIZE.x),
		int(PROJECT_VIEW_SIZE.y)
	)
	project_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(project_viewport)
	await _verify_project_viewport_production_draw(project_viewport, catalog)
	project_viewport.queue_free()

	LanguageSettings.set_test_locale_override("")
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print(
			"feedback15_ascension_result_redesign_seal: "
			+ "slots=1/2/3 empty_text=0 legacy_summary=0 "
			+ "ui=UI-004 production_path=drawer/overlay/fusion "
			+ "static_lod=48 removed_route_red=1"
		)
		print("feedback15_ascension_result_redesign_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_static_field_icon_resource() -> void:
	var icon_paths: Dictionary = RuntimePerkIconRenderer.PERK_ICON_PATHS
	var static_field_path := str(icon_paths.get("static_field", ""))
	_expect(
		static_field_path == (
			"res://assets/sprites/perks/fusion_byproducts/static_field_orb.png"
		),
		"the acquired static-field slot must reuse the production static-field icon mapping"
	)
	_expect(
		not static_field_path.is_empty()
		and (FileAccess.file_exists(static_field_path) or ResourceLoader.exists(static_field_path)),
		"the production static-field icon resource must exist"
	)


func _verify_project_viewport_layout_contract() -> void:
	var layout_helper := PerkFusionModalLayout.new()
	var snapshot := _build_reveal_snapshot(_build_record(1))
	var layout: Dictionary = layout_helper.build_layout(snapshot, PROJECT_VIEW_SIZE)
	var panel_rect := _rect(layout, "panel_rect")
	var card_band_rect := _rect(layout, "ascension_card_band_rect")
	var pair_name_center_value: Variant = layout.get("ascension_pair_name_center", Vector2.ZERO)
	var pair_name_center := (
		pair_name_center_value as Vector2
		if pair_name_center_value is Vector2
		else Vector2.ZERO
	)
	var header_icon_rect := _rect(layout, "ascension_header_icon_rect")
	var header_text_center_value: Variant = layout.get(
		"ascension_header_text_center",
		Vector2.ZERO
	)
	var header_text_center := (
		header_text_center_value as Vector2
		if header_text_center_value is Vector2
		else Vector2.ZERO
	)
	_expect(panel_rect.has_area(), "2020x1246 ascension layout must retain the production panel")
	_expect(card_band_rect.has_area(), "2020x1246 ascension layout must retain the three-card band")
	if not panel_rect.has_area() or not card_band_rect.has_area():
		return
	var panel_ratio := card_band_rect.size.x / panel_rect.size.x
	var canonical_ratio := card_band_rect.size.x / CANONICAL_PLAYFIELD_WIDTH
	_expect(
		panel_ratio >= CARD_BAND_MIN_RATIO and panel_ratio <= CARD_BAND_MAX_RATIO,
		"2020x1246 card band must occupy 55-65% of its production panel"
	)
	_expect(
		canonical_ratio >= CARD_BAND_MIN_RATIO and canonical_ratio <= CARD_BAND_MAX_RATIO,
		"2020x1246 card band must occupy 55-65% of the canonical 760px playfield"
	)
	_expect(
		is_equal_approx(card_band_rect.get_center().x, panel_rect.get_center().x),
		"2020x1246 card band must remain centered on the production panel"
	)
	var renderer := PerkFusionOverlayRenderer.new()
	var font_value: Variant = renderer.call("_get_font")
	var font: Font = font_value as Font if font_value is Font else null
	_expect(font != null, "reward-stack spacing seal requires the production Korean UI font")
	if font != null:
		var pair_text_height := font.get_height(
			int(PerkFusionOverlayRenderer.ASCENSION_PAIR_NAME_FONT_SIZE)
		)
		var header_text_height := font.get_height(
			int(PerkFusionOverlayRenderer.ASCENSION_HEADER_FONT_SIZE)
		)
		var pair_text_rect := Rect2(
			Vector2(panel_rect.position.x, pair_name_center.y - pair_text_height * 0.5),
			Vector2(panel_rect.size.x, pair_text_height)
		)
		var header_text_rect := Rect2(
			Vector2(
				panel_rect.position.x,
				header_text_center.y - header_text_height * 0.5
			),
			Vector2(panel_rect.size.x, header_text_height)
		)
		var header_group_rect := header_icon_rect.merge(header_text_rect)
		_expect(
			pair_text_rect.end.y + 6.0 <= header_group_rect.position.y,
			"completed-art name and ascension glyph/header must retain a visible vertical gap"
		)
		_expect(
			header_group_rect.end.y + 6.0 <= card_band_rect.position.y,
			"ascension glyph/header and three-card row must retain a visible vertical gap"
		)
	var slot_rects: Array = layout.get("ascension_slot_rects", []) as Array
	var slot_sections: Array = layout.get("ascension_slot_sections", []) as Array
	_expect(slot_rects.size() == SLOT_COUNT, "2020x1246 layout must expose three horizontal slot rects")
	_expect(slot_sections.size() == SLOT_COUNT, "2020x1246 layout must expose three slot section models")
	for slot_index in range(mini(slot_rects.size(), slot_sections.size())):
		var slot_rect: Rect2 = slot_rects[slot_index] as Rect2
		var sections: Dictionary = slot_sections[slot_index] as Dictionary
		_expect(_rect_inside(card_band_rect, slot_rect), "2020x1246 slot %d must stay inside the card band" % slot_index)
		_expect(_rect(sections, "description_rect").has_area(), "2020x1246 slot %d must retain its own description box" % slot_index)


func _verify_continue_pointer_hit_contract() -> void:
	var layout_helper := PerkFusionModalLayout.new()
	var snapshot := _build_reveal_snapshot(_build_record(1))
	for view_size: Vector2 in [VIEW_SIZE, PROJECT_VIEW_SIZE]:
		var layout: Dictionary = layout_helper.build_layout(snapshot, view_size)
		var continue_rect := _rect(layout, "ascension_continue_rect")
		_expect(continue_rect.has_area(), "%s continue rect must exist" % str(view_size))
		if not continue_rect.has_area():
			continue
		var inset := Vector2(
			minf(1.0, continue_rect.size.x * 0.1),
			minf(1.0, continue_rect.size.y * 0.1)
		)
		var hit_points: Array[Vector2] = [
			continue_rect.position + inset,
			Vector2(continue_rect.end.x - inset.x, continue_rect.position.y + inset.y),
			Vector2(continue_rect.position.x + inset.x, continue_rect.end.y - inset.y),
			continue_rect.end - inset,
			continue_rect.get_center(),
		]
		for point_index in range(hit_points.size()):
			var action := str(layout_helper.get_action_at(snapshot, hit_points[point_index], view_size))
			_expect(
				action == "confirm",
				"%s continue corner/center %d must resolve only to confirm, not back/cancel"
				% [str(view_size), point_index]
			)
			_expect(
				layout_helper.hit_test_candidate(snapshot, hit_points[point_index], view_size) == -1,
				"%s continue corner/center %d must not hit a stale material candidate"
				% [str(view_size), point_index]
			)


func _verify_all_runtime_byproduct_descriptions_fit(catalog: Object) -> void:
	var layout_helper := PerkFusionModalLayout.new()
	var layout: Dictionary = layout_helper.build_layout(
		_build_reveal_snapshot(_build_record(3)),
		PROJECT_VIEW_SIZE
	)
	var slot_sections: Array = layout.get("ascension_slot_sections", []) as Array
	_expect(slot_sections.size() == SLOT_COUNT, "description-fit seal requires all three slot boxes")
	if slot_sections.size() != SLOT_COUNT:
		return
	var renderer := PerkFusionOverlayRenderer.new()
	var font_value: Variant = renderer.call("_get_font")
	var font: Font = font_value as Font if font_value is Font else null
	_expect(font != null, "description-fit seal requires the production Korean UI font")
	if font == null:
		return
	var byproduct_catalog := PerkFusionByproductCatalog.new()
	var all_data: Dictionary = byproduct_catalog.get_all_data()
	var runtime_ids: Array[String] = []
	for byproduct_id_value: Variant in all_data.keys():
		var byproduct_id := str(byproduct_id_value)
		if byproduct_catalog.is_runtime_enabled(byproduct_id):
			runtime_ids.append(byproduct_id)
	runtime_ids.sort()
	_expect(runtime_ids.size() > 0, "description-fit seal must cover the runtime-enabled byproduct catalog")
	var source_labels := _source_labels(catalog)
	for byproduct_id: String in runtime_ids:
		var payload: Dictionary = {}
		if byproduct_id == "limit_break":
			payload["eligible_sources"] = SOURCE_IDS.duplicate()
		var detail := PerkFusionLocalization.byproduct_detail(
			byproduct_id,
			payload,
			source_labels
		)
		_expect(not detail.is_empty(), "%s must retain a Korean runtime description" % byproduct_id)
		for slot_index in range(SLOT_COUNT):
			var sections: Dictionary = slot_sections[slot_index] as Dictionary
			var description_rect := _rect(sections, "description_rect").grow(-9.0)
			var model_value: Variant = renderer.call(
				"_build_ascension_description_layout",
				detail,
				description_rect
			)
			var model: Dictionary = model_value as Dictionary if model_value is Dictionary else {}
			var lines: Array = model.get("draw_lines", []) as Array
			var font_size := int(model.get("font_size", 0))
			var line_height := float(model.get("line_height", 0.0))
			_expect(not lines.is_empty(), "%s slot %d must prepare wrapped lines" % [byproduct_id, slot_index])
			_expect(
				bool(model.get("fits", false)),
				"%s slot %d production description model must fit without truncation"
				% [byproduct_id, slot_index]
			)
			_expect(
				int(model.get("line_count", -1))
				== int(model.get("drawn_line_count", -2)),
				"%s slot %d must draw every prepared description line"
				% [byproduct_id, slot_index]
			)
			_expect(
				float(lines.size()) * line_height <= description_rect.size.y + 0.5,
				"%s slot %d wrapped lines must not overflow the description box height"
				% [byproduct_id, slot_index]
			)
			_expect(
				_normalize_wrapped_lines(lines) == _normalize_spaces(detail),
				"%s slot %d must wrap only between words, never inside Korean/numeric tokens"
				% [byproduct_id, slot_index]
			)
			for line_value: Variant in lines:
				var line := str(line_value)
				var line_width := font.get_string_size(
					line,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1.0,
					font_size
				).x
				_expect(
					line_width <= description_rect.size.x + 0.5,
					"%s slot %d wrapped line must not overflow the description box width"
					% [byproduct_id, slot_index]
				)


func _verify_cold_boot_default_pair_size_contract() -> void:
	var probe := ColdBootIconProbe.new()
	var previous_icon_renderer: Object = PerkFusionColdBootCinematic._icon_renderer
	PerkFusionColdBootCinematic._icon_renderer = probe
	var host := PerkFusionColdBootCinematic.new()
	host.prepare_committed_icons(_build_record(1))
	PerkFusionColdBootCinematic._icon_renderer = previous_icon_renderer
	_expect(
		probe.prepare_calls.size() == 1,
		"cold-boot prepare_committed_icons must prewarm one record-derived pair icon"
	)
	if probe.prepare_calls.size() == 1:
		var call: Dictionary = probe.prepare_calls[0]
		_expect(
			(call.get("icon_size", Vector2.ZERO) as Vector2)
			== RuntimePerkIconRenderer.FUSION_PAIR_DEFAULT_SIZE,
			"cold-boot pair prewarm must consume the production FUSION_PAIR_DEFAULT_SIZE"
		)
		_expect(bool(call.get("active", false)), "cold-boot pair prewarm must prepare the active icon")
		_expect(
			str(call.get("pair_id", "")) == str(host.get_prepared_pair_icon_id()),
			"cold-boot must publish exactly the pair id accepted by the prewarm probe"
		)
	host.free()

	var cold_boot_source := FileAccess.get_file_as_string(
		"res://scripts/hud/perk_fusion_cold_boot_cinematic.gd"
	)
	var prepare_body := SourceContractFunctionBody.extract(
		cold_boot_source,
		"func prepare_committed_icons("
	)
	_expect(not prepare_body.is_empty(), "cold-boot prepare_committed_icons body must remain discoverable")
	_expect(
		prepare_body.contains("RuntimePerkIconRenderer.FUSION_PAIR_DEFAULT_SIZE"),
		"cold-boot prepare_committed_icons must source its pair size from the production default constant"
	)
	_expect(
		not prepare_body.contains("CORE_FACE_ICON_SPAN"),
		"cold-boot prewarm must not regress to the smaller B4 core-face draw span"
	)


func _verify_reusable_slot_binding(catalog: Object) -> void:
	var renderer := PerkFusionOverlayRenderer.new()
	for acquired_count in range(SLOT_COUNT + 1):
		var slots: Array = renderer.bind_ascension_slots(
			_build_record(acquired_count),
			catalog
		)
		_verify_slot_content(
			slots,
			acquired_count,
			catalog,
			"direct binding %d/3" % acquired_count
		)

	# Null must clear only content. The renderer retains a complete three-card
	# shell, including the empty card's dedicated description band at draw time.
	renderer.set_ascension_slot(2, "temporary", "static_field", "temporary")
	renderer.set_ascension_slot(2, null, null, null)
	var cleared_slots: Array = renderer.get_ascension_slots_snapshot()
	_expect(cleared_slots.size() == SLOT_COUNT, "null slot binding must retain all three slot shells")
	if cleared_slots.size() == SLOT_COUNT:
		_verify_empty_slot(cleared_slots[2] as Dictionary, "explicit null slot")


func _verify_empty_slot_text_and_legacy_route_draw_spy(
	viewport: SubViewport,
	catalog: Object
) -> void:
	var renderer := AscensionTextDrawSpy.new()
	var icon_probe := IconRendererProbe.new()
	var owner := RendererProbeOwner.new()
	owner.renderer = renderer
	owner.catalog = catalog
	owner.icon_renderer = icon_probe
	viewport.add_child(owner)
	var layout_helper := PerkFusionModalLayout.new()
	for acquired_count in range(1, SLOT_COUNT + 1):
		var snapshot := _build_reveal_snapshot(_build_record(acquired_count))
		var layout: Dictionary = layout_helper.build_layout(snapshot, VIEW_SIZE)
		var slot_rects: Array = layout.get("ascension_slot_rects", []) as Array
		var empty_rects: Array[Rect2] = []
		for slot_index in range(acquired_count, mini(SLOT_COUNT, slot_rects.size())):
			empty_rects.append(slot_rects[slot_index] as Rect2)
		renderer.reset_draw_spy(empty_rects)
		owner.snapshot = snapshot
		var owner_draw_calls_before := owner.draw_calls
		owner.queue_redraw()
		await process_frame
		_expect(
			owner.draw_calls > owner_draw_calls_before
			and renderer.attempted_text_draw_calls > 0,
			"%d/3 draw spy must intercept the live ascension text path" % acquired_count
		)
		_expect(
			renderer.empty_slot_text_draw_calls == 0,
			"%d/3 actual draw path must issue no text call inside any empty card"
			% acquired_count
		)
		_expect(
			renderer.standard_reveal_draw_calls == 0,
			"%d/3 ascension draw must never enter the legacy shared-summary renderer"
			% acquired_count
		)
	owner.queue_free()
	await process_frame


func _verify_production_draw_route(viewport: SubViewport, catalog: Object) -> void:
	var state := RevealRuntimeState.new()
	var icon_probe := IconRendererProbe.new()
	var overlay := ProductionOverlayProbe.new()
	overlay.remove_fusion_route = (
		OS.get_environment("FEEDBACK15_ASCENSION_REMOVED_ROUTE") == "1"
	)
	var registry := FixtureRegistry.new()
	registry.instances = {
		"runtime_perk_state": state,
		"runtime_perk_catalog": catalog,
		"runtime_perk_icon_renderer": icon_probe,
		"runtime_perk_overlay_renderer": overlay,
	}
	var owner := DrawOwner.new()
	owner.registry = registry
	owner.view_size = VIEW_SIZE
	viewport.add_child(owner)

	var fusion_renderer_value: Variant = overlay.get("_perk_fusion_overlay_renderer")
	var fusion_renderer: Object = (
		fusion_renderer_value as Object
		if typeof(fusion_renderer_value) == TYPE_OBJECT
		else null
	)
	_expect(
		fusion_renderer != null
		and fusion_renderer.get_script() == PerkFusionOverlayRenderer,
		"the production RuntimePerkOverlayRenderer must retain the real PerkFusionOverlayRenderer"
	)
	if fusion_renderer == null:
		owner.queue_free()
		return

	for acquired_count in range(1, SLOT_COUNT + 1):
		state.modal_snapshot = _build_reveal_snapshot(_build_record(acquired_count))
		icon_probe.draw_ids.clear()
		var draw_calls_before := overlay.production_draw_calls
		var receipt := await _draw_until_receipt(owner, fusion_renderer)
		_expect(
			overlay.production_draw_calls > draw_calls_before,
			"BattleSceneDrawer must invoke RuntimePerkOverlayRenderer for %d/3" % acquired_count
		)
		_verify_reveal_receipt(
			receipt,
			acquired_count,
			catalog,
			icon_probe.draw_ids
		)

		# One more production frame must retain identical static geometry at the
		# sealed 48-fps LOD. This rejects frame-index or sparse-list layout drift.
		owner.queue_redraw()
		await process_frame
		var stable_receipt: Dictionary = fusion_renderer.get_last_reveal_draw_receipt()
		_verify_static_receipt_geometry(receipt, stable_receipt, acquired_count)

	_expect(owner.production_draw_calls >= SLOT_COUNT, "the UI-004 fixture must traverse BattleSceneDrawer")
	_expect(
		overlay.production_draw_calls >= SLOT_COUNT,
		"removed production overlay routing must make this smoke RED"
	)
	owner.queue_free()


func _verify_project_viewport_production_draw(
	viewport: SubViewport,
	catalog: Object
) -> void:
	var state := RevealRuntimeState.new()
	state.modal_snapshot = _build_reveal_snapshot(_build_record(1))
	var icon_probe := IconRendererProbe.new()
	var overlay := ProductionOverlayProbe.new()
	overlay.remove_fusion_route = (
		OS.get_environment("FEEDBACK15_ASCENSION_REMOVED_ROUTE") == "1"
	)
	var registry := FixtureRegistry.new()
	registry.instances = {
		"runtime_perk_state": state,
		"runtime_perk_catalog": catalog,
		"runtime_perk_icon_renderer": icon_probe,
		"runtime_perk_overlay_renderer": overlay,
	}
	var owner := DrawOwner.new()
	owner.registry = registry
	owner.view_size = PROJECT_VIEW_SIZE
	viewport.add_child(owner)
	var fusion_renderer_value: Variant = overlay.get("_perk_fusion_overlay_renderer")
	var fusion_renderer: Object = (
		fusion_renderer_value as Object
		if typeof(fusion_renderer_value) == TYPE_OBJECT
		else null
	)
	_expect(fusion_renderer != null, "2020x1246 production route requires the real fusion renderer")
	if fusion_renderer == null:
		owner.queue_free()
		return
	var receipt := await _draw_until_receipt(owner, fusion_renderer)
	_expect(
		overlay.production_draw_calls > 0 and owner.production_draw_calls > 0,
		"2020x1246 fixture must traverse BattleSceneDrawer and RuntimePerkOverlayRenderer"
	)
	_expect(not receipt.is_empty(), "2020x1246 production reveal must emit an ascension receipt")
	if not receipt.is_empty():
		var layout: Dictionary = PerkFusionModalLayout.new().build_layout(
			state.modal_snapshot,
			PROJECT_VIEW_SIZE
		)
		var panel_rect := _rect(layout, "panel_rect")
		var slot_row_rect := _rect(receipt, "slot_row_rect")
		_expect(
			slot_row_rect == _rect(layout, "ascension_card_band_rect"),
			"2020x1246 production receipt must expose the canonical ascension card band"
		)
		_expect(
			float(receipt.get("card_band_panel_width_ratio", 0.0))
			>= CARD_BAND_MIN_RATIO
			and float(receipt.get("card_band_panel_width_ratio", 0.0))
			<= CARD_BAND_MAX_RATIO,
			"2020x1246 production card band must occupy 55-65% of its panel"
		)
		_expect(
			slot_row_rect.size.x / CANONICAL_PLAYFIELD_WIDTH >= CARD_BAND_MIN_RATIO
			and slot_row_rect.size.x / CANONICAL_PLAYFIELD_WIDTH <= CARD_BAND_MAX_RATIO,
			"2020x1246 production card band must occupy 55-65% of canonical 760px width"
		)
		_expect(
			_rect_inside(panel_rect, slot_row_rect),
			"2020x1246 production card band must remain inside its painted panel"
		)
	owner.queue_free()


func _draw_until_receipt(owner: DrawOwner, fusion_renderer: Object) -> Dictionary:
	for _attempt in range(5):
		owner.queue_redraw()
		await process_frame
		var receipt: Dictionary = fusion_renderer.get_last_reveal_draw_receipt()
		if str(receipt.get("phase", "")) == "reveal":
			return receipt
	return fusion_renderer.get_last_reveal_draw_receipt()


func _verify_reveal_receipt(
	receipt: Dictionary,
	acquired_count: int,
	catalog: Object,
	drawn_icon_ids: Array[String]
) -> void:
	var context := "production receipt %d/3" % acquired_count
	_expect(not receipt.is_empty(), "%s must be emitted by the real reveal renderer" % context)
	if receipt.is_empty():
		return
	_expect(str(receipt.get("phase", "")) == "reveal", "%s must identify reveal phase" % context)
	_expect(str(receipt.get("mode", "")) == "ascension", "%s must identify ascension mode" % context)
	_expect(int(receipt.get("slot_count", -1)) == SLOT_COUNT, "%s must retain exactly three slots" % context)
	_expect(int(receipt.get("filled_count", -1)) == acquired_count, "%s filled count mismatch" % context)
	_expect(int(receipt.get("empty_count", -1)) == SLOT_COUNT - acquired_count, "%s empty count mismatch" % context)
	_expect(int(receipt.get("empty_text_draw_count", -1)) == 0, "%s must draw no text in empty slots" % context)
	_expect(int(receipt.get("legacy_summary_draw_count", -1)) == 0, "%s must not draw the removed shared summary line" % context)
	_expect(
		str(receipt.get("metrics_source", "")) == "draw_helper_counters",
		"%s empty/legacy counts must come from actual draw-helper counters" % context
	)
	_expect(
		str(receipt.get("legacy_summary_route", ""))
		== "excluded_by_ascension_branch",
		"%s must record the ascension branch's legacy-summary exclusion" % context
	)
	_expect(
		float(receipt.get("card_band_width_ratio", 0.0)) >= CARD_BAND_MIN_RATIO
		and float(receipt.get("card_band_width_ratio", 0.0)) <= CARD_BAND_MAX_RATIO,
		"%s card band must occupy 55-65%% of the screen width" % context
	)
	_expect(
		float(receipt.get("main_icon_scale_vs_legacy", 0.0)) >= MAIN_ICON_MIN_SCALE
		and float(receipt.get("main_icon_scale_vs_legacy", 0.0)) <= MAIN_ICON_MAX_SCALE,
		"%s main reward icon must be 1.7-2.0x the legacy icon" % context
	)
	_expect(
		(receipt.get("slot_ids", []) as Array) == _acquired_ids(acquired_count),
		"%s must report the data-bound acquired slot ids in order" % context
	)
	_expect(
		str(receipt.get("fusion_name", "")) == _expected_fusion_name(catalog),
		"%s must use the live catalog names for the completed fusion" % context
	)

	var result_icon_rect := _rect(receipt, "result_icon_rect")
	var panel_rect := _rect(receipt, "panel_rect")
	var heading_subtitle_bounds := _rect(receipt, "heading_subtitle_bounds")
	var pair_name_bounds := _rect(receipt, "pair_name_bounds")
	var header_glyph_bounds := _rect(receipt, "header_glyph_bounds")
	var header_text_bounds := _rect(receipt, "header_text_bounds")
	var slot_row_rect := _rect(receipt, "slot_row_rect")
	var continue_rect := _rect(receipt, "continue_rect")
	_expect(panel_rect.has_area(), "%s must expose the painted modal panel rect" % context)
	_expect(result_icon_rect.has_area(), "%s must expose the enlarged result icon rect" % context)
	_expect(heading_subtitle_bounds.has_area(), "%s must expose actual reveal-subtitle glyph bounds" % context)
	_expect(
		float(receipt.get("subtitle_icon_vertical_gap", -1.0)) >= 8.0,
		"%s AA4 reveal subtitle and result icon must retain at least 8px breathing room"
		% context
	)
	_expect(
		float(receipt.get("icon_pair_vertical_gap", -1.0)) >= 8.0,
		"%s AA4 result icon and completed-art name must retain at least 8px breathing room"
		% context
	)
	_expect(
		RuntimePerkIconRenderer.FUSION_PAIR_DEFAULT_SIZE.x >= result_icon_rect.size.x
		and RuntimePerkIconRenderer.FUSION_PAIR_DEFAULT_SIZE.y >= result_icon_rect.size.y,
		"%s production pair texture must be prepared at or above both result-icon axes"
		% context
	)
	_expect(pair_name_bounds.has_area(), "%s must expose actual completed-art name bounds" % context)
	_expect(header_glyph_bounds.has_area(), "%s must expose actual ascension glyph bounds" % context)
	_expect(header_text_bounds.has_area(), "%s must expose actual ascension header bounds" % context)
	if pair_name_bounds.has_area() and header_glyph_bounds.has_area() and header_text_bounds.has_area():
		var header_group_bounds := header_glyph_bounds.merge(header_text_bounds)
		_expect(
			float(receipt.get("pair_header_vertical_gap", -1.0)) >= 12.0,
			"%s completed-art name and ascension header must retain the sealed 12px gap"
			% context
		)
		_expect(
			header_group_bounds.end.y + 6.0 <= slot_row_rect.position.y,
			"%s ascension glyph/header must not touch the card row"
			% context
		)
	_expect(slot_row_rect.has_area(), "%s must expose the three-card row rect" % context)
	_expect(continue_rect.has_area(), "%s must expose the unchanged continue affordance" % context)
	if slot_row_rect.has_area():
		var measured_ratio := slot_row_rect.size.x / VIEW_SIZE.x
		_expect(
			measured_ratio >= CARD_BAND_MIN_RATIO and measured_ratio <= CARD_BAND_MAX_RATIO,
			"%s measured card row must occupy 55-65%% of the screen width" % context
		)
		_expect(
			is_equal_approx(
				measured_ratio,
				float(receipt.get("card_band_width_ratio", 0.0))
			),
			"%s ratio receipt must reflect the actual card row" % context
		)
	_expect(
		not slot_row_rect.intersects(continue_rect),
		"%s cards must not overlap the continue affordance" % context
	)

	var slots: Array = receipt.get("slots", []) as Array
	_verify_slot_content(slots, acquired_count, catalog, context)
	_expect(slots.size() == SLOT_COUNT, "%s receipt must include three card geometries" % context)
	var previous_card := Rect2()
	for slot_index in range(slots.size()):
		if not (slots[slot_index] is Dictionary):
			continue
		var slot := slots[slot_index] as Dictionary
		var card_rect := _rect(slot, "card_rect")
		var name_rect := _rect(slot, "name_rect")
		var icon_rect := _rect(slot, "icon_rect")
		var description_rect := _rect(slot, "description_rect")
		_expect(card_rect.has_area(), "%s slot %d must retain its card frame" % [context, slot_index])
		_expect(description_rect.has_area(), "%s slot %d must retain its dedicated description box" % [context, slot_index])
		_expect(_rect_inside(slot_row_rect, card_rect), "%s slot %d must stay in the HBox row" % [context, slot_index])
		_expect(_rect_inside(card_rect, name_rect), "%s slot %d name band must stay in its card" % [context, slot_index])
		_expect(_rect_inside(card_rect, icon_rect), "%s slot %d icon band must stay in its card" % [context, slot_index])
		_expect(_rect_inside(card_rect, description_rect), "%s slot %d description band must stay in its card" % [context, slot_index])
		_expect(bool(slot.get("description_fits", false)), "%s slot %d description model must fit" % [context, slot_index])
		if slot_index < acquired_count:
			_expect(
				int(slot.get("description_line_count", 0)) > 0
				and int(slot.get("description_line_count", -1))
				== int(slot.get("description_drawn_line_count", -2)),
				"%s slot %d must draw every prepared description line"
				% [context, slot_index]
			)
			_expect(
				int(slot.get("description_font_size", 0))
				>= int(PerkFusionOverlayRenderer.ASCENSION_DESCRIPTION_MIN_FONT_SIZE),
				"%s slot %d description must stay at or above the readable minimum"
				% [context, slot_index]
			)
		else:
			_expect(
				int(slot.get("description_line_count", -1)) == 0
				and int(slot.get("description_drawn_line_count", -1)) == 0,
				"%s empty slot %d must prepare and draw zero description lines"
				% [context, slot_index]
			)
		if card_rect.has_area():
			_expect(
				absf(name_rect.size.y / card_rect.size.y - 0.15) <= SECTION_RATIO_TOLERANCE,
				"%s slot %d name band must be 15%%" % [context, slot_index]
			)
			_expect(
				absf(icon_rect.size.y / card_rect.size.y - 0.40) <= SECTION_RATIO_TOLERANCE,
				"%s slot %d icon band must be 40%%" % [context, slot_index]
			)
			_expect(
				absf(description_rect.size.y / card_rect.size.y - 0.45) <= SECTION_RATIO_TOLERANCE,
				"%s slot %d description band must be 45%%" % [context, slot_index]
			)
		if slot_index > 0 and previous_card.has_area() and card_rect.has_area():
			_expect(
				previous_card.end.x <= card_rect.position.x
				and is_equal_approx(previous_card.position.y, card_rect.position.y)
				and previous_card.size.is_equal_approx(card_rect.size),
				"%s slots must be equal-sized, non-overlapping, and left-to-right" % context
			)
		previous_card = card_rect

	for acquired_id: String in _acquired_ids(acquired_count):
		_expect(
			acquired_id in drawn_icon_ids,
			"%s must route the acquired %s icon through the production icon renderer" % [context, acquired_id]
		)


func _verify_static_receipt_geometry(
	first: Dictionary,
	second: Dictionary,
	acquired_count: int
) -> void:
	var context := "static LOD %d/3" % acquired_count
	_expect(not first.is_empty() and not second.is_empty(), "%s requires two production draw receipts" % context)
	if first.is_empty() or second.is_empty():
		return
	for key: String in ["result_icon_rect", "slot_row_rect", "continue_rect"]:
		_expect(_rect(first, key) == _rect(second, key), "%s %s must not drift between frames" % [context, key])
	var first_slots: Array = first.get("slots", []) as Array
	var second_slots: Array = second.get("slots", []) as Array
	_expect(first_slots.size() == second_slots.size(), "%s slot count must remain stable" % context)
	for slot_index in range(mini(first_slots.size(), second_slots.size())):
		if not (first_slots[slot_index] is Dictionary) or not (second_slots[slot_index] is Dictionary):
			continue
		for key: String in ["card_rect", "name_rect", "icon_rect", "description_rect"]:
			_expect(
				_rect(first_slots[slot_index] as Dictionary, key)
				== _rect(second_slots[slot_index] as Dictionary, key),
				"%s slot %d %s must not drift between frames" % [context, slot_index, key]
			)


func _verify_production_input_entry_and_finish(
	viewport: SubViewport,
	catalog: Object
) -> void:
	var state := RuntimePerkState.new()
	state.runtime_skill_levels = {
		SOURCE_IDS[0]: 1,
		SOURCE_IDS[1]: 1,
	}
	state.pending_skill_choices = 1
	state.choice_active = true
	state.animation_time = 10.0
	state.current_choice_context = {"source": "battle_starpoint"}
	state.current_choices = [_fusion_choice()]
	state.selected_index = 0

	var registry := FixtureRegistry.new()
	registry.instances = {
		"battle_scene_modal_gate_controller": BattleSceneModalGateController.new(),
		"battle_scene_overlay_input_controller": BattleSceneOverlayInputController.new(),
		"battle_scene_readiness_controller": ReadinessFixture.new(),
		"runtime_perk_state": state,
		"runtime_perk_catalog": catalog,
	}
	var owner := InputOwner.new()
	viewport.add_child(owner)
	var input_controller := BattleSceneInputController.new()

	_route_key(input_controller, owner, registry, KEY_ENTER)
	_expect(
		state.is_perk_fusion_modal_active()
		and str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "materials",
		"production BattleSceneInputController must preserve fusion-modal entry"
	)
	_expect(
		state.choice_active and state.pending_skill_choices == 1,
		"opening the nested modal must leave the raw choice transaction frozen"
	)

	var flow_value: Variant = state.get("_perk_fusion_modal_flow")
	var flow: Object = flow_value as Object if typeof(flow_value) == TYPE_OBJECT else null
	_expect(flow != null, "the production runtime state must expose its active fusion flow")
	if flow != null:
		flow.select_source_at(0)
		flow.select_source_at(1)
		var confirm_action: Dictionary = flow.confirm_current()
		_expect(bool(confirm_action.get("entered_confirm", false)), "the input fixture must reach fusion confirmation")
		var commit_latch: Dictionary = flow.confirm_current()
		_expect(bool(commit_latch.get("commit_requested", false)), "the input fixture must arm one commit request")
		_expect(flow.begin_committed_result(_build_record(1)), "the input fixture must accept the committed ascension record")
		var reveal_action: Dictionary = flow.confirm_current()
		_expect(bool(reveal_action.get("entered_reveal", false)), "the input fixture must reach the reveal phase")

	_route_key(input_controller, owner, registry, KEY_ENTER)
	_expect(not state.is_perk_fusion_modal_active(), "production Enter on reveal must close the nested modal")
	_expect(not state.choice_active, "production reveal finish must close the raw choice modal")
	_expect(state.pending_skill_choices == 0, "production reveal finish must consume exactly one pending choice")
	_expect(state.selected_choice_sequence == 1, "production reveal finish must advance the choice sequence once")
	_expect(owner.redraw_requests >= 2, "entry and finish must retain battle redraw requests")
	owner.queue_free()
	await process_frame


func _route_key(
	controller: Object,
	owner: Object,
	registry: FixtureRegistry,
	keycode: Key
) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	controller.handle_unhandled_input(
		event,
		owner,
		registry,
		Callable(registry, "get_instance"),
		{
			"battle_initialized": true,
			"stage_landing_intro_started": true,
		}
	)


func _verify_slot_content(
	slots: Array,
	acquired_count: int,
	catalog: Object,
	context: String
) -> void:
	_expect(slots.size() == SLOT_COUNT, "%s must always bind exactly three slots" % context)
	var source_labels := _source_labels(catalog)
	for slot_index in range(mini(slots.size(), SLOT_COUNT)):
		_expect(slots[slot_index] is Dictionary, "%s slot %d must be a dictionary" % [context, slot_index])
		if not (slots[slot_index] is Dictionary):
			continue
		var slot := slots[slot_index] as Dictionary
		_expect(int(slot.get("index", -1)) == slot_index, "%s slot index %d must remain stable" % [context, slot_index])
		if slot_index >= acquired_count:
			_verify_empty_slot(slot, "%s slot %d" % [context, slot_index])
			continue
		var byproduct_id: String = ASCENSION_IDS[slot_index]
		_expect(bool(slot.get("occupied", false)), "%s slot %d must be occupied" % [context, slot_index])
		_expect(str(slot.get("icon_id", "")) == byproduct_id, "%s slot %d icon binding mismatch" % [context, slot_index])
		_expect(
			str(slot.get("name", "")) == PerkFusionLocalization.byproduct_name(byproduct_id),
			"%s slot %d must use the existing byproduct name" % [context, slot_index]
		)
		_expect(
			str(slot.get("description", ""))
			== PerkFusionLocalization.byproduct_detail(byproduct_id, {}, source_labels),
			"%s slot %d must use the existing byproduct description" % [context, slot_index]
		)


func _verify_empty_slot(slot: Dictionary, context: String) -> void:
	_expect(not bool(slot.get("occupied", true)), "%s must remain unoccupied" % context)
	_expect(str(slot.get("name", "")) == "", "%s must have no name text" % context)
	_expect(str(slot.get("icon_id", "")) == "", "%s must have no icon token" % context)
	_expect(str(slot.get("description", "")) == "", "%s must have no description text" % context)
	var combined := "%s%s%s" % [
		str(slot.get("name", "")),
		str(slot.get("icon_id", "")),
		str(slot.get("description", "")),
	]
	for forbidden: String in ["-", "?", "???", "????", "미획득"]:
		_expect(not combined.contains(forbidden), "%s must not render the forbidden '%s' placeholder" % [context, forbidden])


func _normalize_wrapped_lines(lines: Array) -> String:
	var line_strings: Array[String] = []
	for line_value: Variant in lines:
		line_strings.append(str(line_value).strip_edges())
	return _normalize_spaces(" ".join(line_strings))


func _normalize_spaces(text: String) -> String:
	var tokens := text.replace("\n", " ").replace("\r", " ").split(" ", false)
	# Korean catalog copy uses the middle dot as an authored list delimiter.
	# Wrapping immediately after that delimiter is semantic; an arbitrary split
	# inside `주화입마`, `-30%`, or another undelimited token is not.
	return " ".join(tokens).replace("· ", "·")


func _build_record(acquired_count: int) -> Dictionary:
	return {
		"fusion_id": "feedback15_ascension_%d" % acquired_count,
		"created_revision": acquired_count,
		"outcome": "byproduct",
		"raw_outcome": "byproduct",
		"sources": SOURCE_IDS.duplicate(),
		"byproducts": _acquired_ids(acquired_count),
		"byproduct_payloads": {},
	}


func _build_reveal_snapshot(record: Dictionary) -> Dictionary:
	return {
		"phase": "reveal",
		"committed_record": record.duplicate(true),
		"cold_boot_host_live": false,
	}


func _fusion_choice() -> Dictionary:
	return {
		"id": "perk_fusion",
		"name": "무공 합일",
		"is_perk_fusion": true,
		"eligible_sources": SOURCE_IDS.duplicate(),
		"offer_lane": "fusion",
		"offer_protected": true,
	}


func _acquired_ids(acquired_count: int) -> Array[String]:
	var result: Array[String] = []
	for slot_index in range(clampi(acquired_count, 0, SLOT_COUNT)):
		result.append(ASCENSION_IDS[slot_index])
	return result


func _source_labels(catalog: Object) -> Dictionary:
	var result: Dictionary = {}
	for source_id: String in SOURCE_IDS:
		var data: Dictionary = catalog.get_perk_data(source_id)
		result[source_id] = str(data.get("name", source_id))
	return result


func _expected_fusion_name(catalog: Object) -> String:
	var names: Array[String] = []
	for source_id: String in SOURCE_IDS:
		var data: Dictionary = catalog.get_perk_data(source_id)
		names.append(str(data.get("name", source_id)))
	return " + ".join(names)


func _rect(source: Dictionary, key: String) -> Rect2:
	var value: Variant = source.get(key, Rect2())
	return value as Rect2 if value is Rect2 else Rect2()


func _rect_inside(outer: Rect2, inner: Rect2) -> bool:
	const EPSILON := 0.02
	return (
		outer.has_area()
		and inner.has_area()
		and inner.position.x >= outer.position.x - EPSILON
		and inner.position.y >= outer.position.y - EPSILON
		and inner.end.x <= outer.end.x + EPSILON
		and inner.end.y <= outer.end.y + EPSILON
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
