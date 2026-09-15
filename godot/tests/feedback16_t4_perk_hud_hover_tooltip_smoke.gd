extends SceneTree

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const CharacterInfoOverlaySupport := preload("res://scripts/hud/character_info_overlay_support.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkHudStripRenderer := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")

const VIEW_SIZE := Vector2(2020.0, 1246.0)
const SIX_OWNED_LEVELS := {
	"adversity_armor": 1,
	"common_bulk_up": 2,
	"common_swiftness": 3,
	"heavenly_cape": 1,
	"poseidon_trident": 1,
	"sacred_laurel": 1,
}

var _failures: Array[String] = []


class FakePerkState:
	extends RefCounted

	var runtime_skill_levels: Dictionary = {}
	var display_projection: Dictionary = {}
	var snapshot_calls := 0

	func _init(levels: Dictionary, projection: Dictionary = {}) -> void:
		runtime_skill_levels = levels.duplicate(true)
		display_projection = projection.duplicate(true)

	func get_perk_fusion_display_projection() -> Dictionary:
		return display_projection

	func get_snapshot() -> Dictionary:
		snapshot_calls += 1
		return {
			"effective_runtime_skill_levels": runtime_skill_levels.duplicate(true),
			"perk_fusion_display_projection": display_projection,
			"runtime_skill_levels": runtime_skill_levels,
		}

	func reset_observations() -> void:
		snapshot_calls = 0


class RecordingIconRenderer:
	extends RefCounted

	var draw_ids: Array[String] = []

	func draw_icon(
		canvas: CanvasItem,
		perk_id: String,
		rect: Rect2,
		_alpha: float = 1.0,
		_static_only: bool = true
	) -> bool:
		draw_ids.append(perk_id)
		canvas.draw_rect(rect, Color(0.30, 0.68, 0.96, 0.90))
		return true


class RecordingTooltipOverlay:
	extends RefCounted

	var delegate: Object = CharacterInfoOverlaySupport.new()
	var payloads: Array[Dictionary] = []
	var pointer_positions: Array[Vector2] = []

	func reset() -> void:
		payloads.clear()
		pointer_positions.clear()

	func _draw_tooltip(
		canvas: CanvasItem,
		data: Dictionary,
		mouse_pos: Vector2,
		view_size: Vector2,
		font: Font,
		perk_icon_renderer: Object = null
	) -> void:
		payloads.append(data.duplicate(true))
		pointer_positions.append(mouse_pos)
		delegate._draw_tooltip(
			canvas,
			data,
			mouse_pos,
			view_size,
			font,
			perk_icon_renderer
		)


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}
	var request_counts: Dictionary = {}

	func get_instance(key: String) -> Object:
		request_counts[key] = int(request_counts.get(key, 0)) + 1
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		request_counts[key] = int(request_counts.get(key, 0)) + 1
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func reset_observations() -> void:
		request_counts.clear()

	func requests_for(key: String) -> int:
		return int(request_counts.get(key, 0))


class ProductionDrawHarness:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": VIEW_SIZE})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	await _verify_six_slot_hover_contract()
	await _verify_folded_fusion_scope()
	Engine.max_fps = old_max_fps
	LanguageSettings.set_test_locale_override("")

	if _failures.is_empty():
		print("feedback16_t4_perk_hud_hover_tooltip_smoke: ok")
		ProjectResourceLoader.clear_caches()
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	ProjectResourceLoader.clear_caches()
	quit(1)


func _verify_six_slot_hover_contract() -> void:
	var state := FakePerkState.new(SIX_OWNED_LEVELS)
	var fixture: Dictionary = await _build_fixture(state)
	var target_rect := _target_rect(
		fixture.get("catalog") as Object,
		state.runtime_skill_levels,
		state.display_projection,
		"heavenly_cape"
	)
	_expect(target_rect.size.x > 0.0, "six-slot fixture must resolve the heavenly_cape cell")
	if target_rect.size.x <= 0.0:
		await _free_fixture(fixture)
		return

	var strip_renderer := RuntimePerkHudStripRenderer.new()
	var layout := _strip_layout(6)
	var entries := strip_renderer.build_strip_entries(
		state.runtime_skill_levels,
		fixture.get("catalog") as Object,
		state.display_projection
	)
	var miss: Variant = strip_renderer.resolve_hovered_entry(entries, layout, Vector2.ZERO)
	_expect(miss == null, "hover-out must resolve zero highlighted slots")
	var hit: Variant = strip_renderer.resolve_hovered_entry(entries, layout, target_rect.get_center())
	_expect(hit is Dictionary, "hover-in must resolve exactly one highlighted slot")
	if hit is Dictionary:
		_expect(
			str(((hit as Dictionary).get("entry", {}) as Dictionary).get("id", "")) == "heavenly_cape",
			"pure hit resolver must keep the hovered Mugong identity"
		)

	await _draw_pointer(fixture, Vector2.ZERO, 90)
	var tooltip_overlay: RecordingTooltipOverlay = fixture.get("tooltip_overlay")
	var registry: FakeRegistry = fixture.get("registry")
	_expect(tooltip_overlay.payloads.is_empty(), "hover-out production draw must render zero tooltips")
	_expect(state.snapshot_calls == 0, "hover-out must not allocate the runtime snapshot")
	_expect(
		registry.requests_for("character_info_overlay") == 0,
		"hover-out must not resolve the shared tooltip owner"
	)

	await _draw_pointer(fixture, target_rect.get_center(), 90)
	_verify_normal_tooltip_payload(fixture, target_rect, "90 FPS")

	await _draw_pointer(fixture, target_rect.get_center(), 48)
	_expect(BattleRenderQuality.is_fps_cap_lod_active(), "48 FPS fixture must force static HUD LOD")
	_verify_normal_tooltip_payload(fixture, target_rect, "48 FPS static LOD")

	await _draw_pointer(fixture, target_rect.get_center(), 144)
	_expect(BattleRenderQuality.is_high_refresh_lod_active(), "144 FPS fixture must force high-refresh LOD")
	_verify_normal_tooltip_payload(fixture, target_rect, "144 FPS LOD")

	await _draw_pointer(fixture, Vector2.ZERO, 90)
	_expect(tooltip_overlay.payloads.is_empty(), "hover-out after hover must clear the tooltip immediately")
	_expect(state.snapshot_calls == 0, "hover-out after hover must return to zero snapshot builds")
	_expect(registry.requests_for("character_info_overlay") == 0, "hover-out after hover must clear owner lookups")
	await _free_fixture(fixture)


func _verify_normal_tooltip_payload(fixture: Dictionary, target_rect: Rect2, label: String) -> void:
	var tooltip_overlay: RecordingTooltipOverlay = fixture.get("tooltip_overlay")
	var state: FakePerkState = fixture.get("state")
	var registry: FakeRegistry = fixture.get("registry")
	_expect(not tooltip_overlay.payloads.is_empty(), "%s production draw must render the shared tooltip" % label)
	_expect(state.snapshot_calls > 0, "%s hover must build the snapshot only after hit-test" % label)
	_expect(registry.requests_for("character_info_overlay") > 0, "%s hover must resolve the shared tooltip owner" % label)
	if tooltip_overlay.payloads.is_empty():
		return
	var payload: Dictionary = tooltip_overlay.payloads[-1]
	var catalog: Object = fixture.get("catalog")
	var catalog_data: Dictionary = catalog.get_perk_data("heavenly_cape")
	var descriptions: Dictionary = catalog_data.get("descriptions", {}) as Dictionary
	var expected_body := str(descriptions.get("1", descriptions.get(1, "")))
	_expect(str(payload.get("title", "")) == str(catalog_data.get("name", "")), "%s title must use the canonical catalog name" % label)
	_expect(str(payload.get("body", "")) == expected_body and not expected_body.is_empty(), "%s body must contain only the current option text" % label)
	_expect(str(payload.get("body", "")) != str(catalog_data.get("detail", "")), "%s body must exclude long lore/detail copy" % label)
	_expect(not payload.has("options") and not payload.has("roll_options"), "%s must stay a compact single-option tooltip" % label)
	_expect((payload.get("anchor_rect", Rect2()) as Rect2).is_equal_approx(target_rect), "%s tooltip must anchor to the hovered slot" % label)


func _verify_folded_fusion_scope() -> void:
	var projection := {
		"cache_signature": 904,
		"entries": [
			_fusion_entry_fixture(),
			{
				"base_level": 1,
				"effective_level": 1,
				"id": "heavenly_cape",
				"perk_id": "heavenly_cape",
				"type": "perk",
			},
		],
		"fusion_revision": 9,
	}
	var levels := {
		"common_bulk_up": 5,
		"dash_lightweight": 5,
		"heavenly_cape": 1,
	}
	var state := FakePerkState.new(levels, projection)
	var fixture: Dictionary = await _build_fixture(state)
	var target_rect := _target_rect(
		fixture.get("catalog") as Object,
		state.runtime_skill_levels,
		state.display_projection,
		"fusion_t4_scope_fixture"
	)
	_expect(target_rect.size.x > 0.0, "folded fusion fixture must resolve its one composite slot")
	if target_rect.size.x <= 0.0:
		await _free_fixture(fixture)
		return

	await _draw_pointer(fixture, target_rect.get_center(), 90)
	var tooltip_overlay: RecordingTooltipOverlay = fixture.get("tooltip_overlay")
	_expect(not tooltip_overlay.payloads.is_empty(), "folded fusion hover must render one shared tooltip route")
	if not tooltip_overlay.payloads.is_empty():
		var payload: Dictionary = tooltip_overlay.payloads[-1]
		var sections: Array = payload.get("fusion_sections", []) as Array
		_expect(str(payload.get("tooltip_kind", "")) == "fusion", "folded fusion must retain the existing fusion tooltip renderer")
		_expect(sections.size() == 3, "folded fusion must show two source cards plus its outcome card")
		if sections.size() == 3:
			var source_ids := [
				str((sections[0] as Dictionary).get("source_id", "")),
				str((sections[1] as Dictionary).get("source_id", "")),
			]
			_expect(source_ids == ["common_bulk_up", "dash_lightweight"], "fusion tooltip must contain only its two source Mugong")
			_expect(str((sections[0] as Dictionary).get("stats", "")) != "", "source A must show its current option effect")
			_expect(str((sections[1] as Dictionary).get("stats", "")) != "", "source B must show its current option effect")
			for section_value: Variant in sections:
				_expect(str((section_value as Dictionary).get("body", "")) == "", "compact fusion tooltip must remove long lore/detail copy")
		var serialized := JSON.stringify(payload)
		var unrelated: Dictionary = (fixture.get("catalog") as Object).get_perk_data("heavenly_cape")
		_expect(not serialized.contains("heavenly_cape"), "fusion tooltip must not leak another owned Mugong id")
		_expect(not serialized.contains(str(unrelated.get("name", ""))), "fusion tooltip must not leak another owned Mugong name")
		var unrelated_descriptions: Dictionary = unrelated.get("descriptions", {}) as Dictionary
		_expect(not serialized.contains(str(unrelated_descriptions.get("1", unrelated_descriptions.get(1, "")))), "fusion tooltip must not leak another owned Mugong option")
	await _free_fixture(fixture)


func _build_fixture(state: FakePerkState) -> Dictionary:
	var catalog := RuntimePerkCatalog.new()
	var tooltip_overlay := RecordingTooltipOverlay.new()
	var registry := FakeRegistry.new()
	registry.modules = {
		"battle_view_layout": BattleViewLayout.new(),
		"character_info_overlay": tooltip_overlay,
		"runtime_perk_catalog": catalog,
		"runtime_perk_icon_renderer": RecordingIconRenderer.new(),
		"runtime_perk_state": state,
	}
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	_push_pointer(viewport, Vector2.ZERO)
	var canvas := ProductionDrawHarness.new()
	canvas.drawer = BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
	canvas.registry = registry
	viewport.add_child(canvas)
	await process_frame
	await process_frame
	tooltip_overlay.reset()
	state.reset_observations()
	registry.reset_observations()
	return {
		"canvas": canvas,
		"catalog": catalog,
		"registry": registry,
		"state": state,
		"tooltip_overlay": tooltip_overlay,
		"viewport": viewport,
	}


func _draw_pointer(fixture: Dictionary, pointer_position: Vector2, max_fps: int) -> void:
	Engine.max_fps = max_fps
	var viewport: SubViewport = fixture.get("viewport")
	var canvas: ProductionDrawHarness = fixture.get("canvas")
	var tooltip_overlay: RecordingTooltipOverlay = fixture.get("tooltip_overlay")
	var state: FakePerkState = fixture.get("state")
	var registry: FakeRegistry = fixture.get("registry")
	tooltip_overlay.reset()
	state.reset_observations()
	registry.reset_observations()
	_push_pointer(viewport, pointer_position)
	canvas.queue_redraw()
	await process_frame
	await process_frame


func _push_pointer(viewport: SubViewport, pointer_position: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pointer_position
	event.global_position = pointer_position
	viewport.push_input(event, true)


func _target_rect(
	catalog: Object,
	levels: Dictionary,
	display_projection: Dictionary,
	target_id: String
) -> Rect2:
	var renderer := RuntimePerkHudStripRenderer.new()
	var entries := renderer.build_strip_entries(levels, catalog, display_projection)
	var layout := _strip_layout(entries.size())
	for entry_index in range(entries.size()):
		var entry: Dictionary = entries[entry_index]
		if str(entry.get("id", "")) == target_id:
			return renderer.get_strip_entry_rect(layout, entry_index)
	return Rect2()


func _strip_layout(entry_count: int) -> Dictionary:
	var game_layout := BattleViewLayout.new().build_game_layout(VIEW_SIZE, 760.0, 750.0)
	return RuntimePerkHudStripRenderer.new().get_strip_layout(
		entry_count,
		game_layout.get("game_offset", Vector2.ZERO),
		game_layout.get("game_size", Vector2.ZERO)
	)


func _fusion_entry_fixture() -> Dictionary:
	return {
		"base_levels": {"common_bulk_up": 5, "dash_lightweight": 5},
		"effective_levels": {"common_bulk_up": 5, "dash_lightweight": 5},
		"fusion_id": "fusion_t4_scope_fixture",
		"fusion_revision": 9,
		"id": "fusion_t4_scope_fixture",
		"live_source_options": {
			"common_bulk_up": {
				"runtime_skill_bonus": {"adjusted_value": 0.24, "value": 0.30},
			},
		},
		"record_payload": {
			"byproduct_payloads": {},
			"byproducts": [],
			"deleted_options": {},
			"fusion_id": "fusion_t4_scope_fixture",
			"option_penalties": {
				"common_bulk_up": {
					"runtime_skill_bonus": {
						"adjusted_value": 0.24,
						"nominal_pct": 20.0,
						"original_value": 0.30,
					},
				},
			},
			"outcome": "side_effect",
			"sources": ["common_bulk_up", "dash_lightweight"],
		},
		"slot_cost": 1,
		"source_names": ["source A", "source B"],
		"sources": ["common_bulk_up", "dash_lightweight"],
		"summary": "fusion T4 scope fixture",
		"type": "fusion",
	}


func _free_fixture(fixture: Dictionary) -> void:
	var viewport: SubViewport = fixture.get("viewport")
	viewport.queue_free()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("feedback16_t4_perk_hud_hover_tooltip_smoke FAIL: " + message)
