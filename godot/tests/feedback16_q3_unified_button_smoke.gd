extends SceneTree

const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneModalGateController := preload(
	"res://scripts/core/battle_scene_modal_gate_controller.gd"
)
const BattleSceneOverlayInputController := preload(
	"res://scripts/core/battle_scene_overlay_input_controller.gd"
)
const LanguageSettings := preload(
	"res://scripts/core/language_settings.gd"
)
const HwangyeokUnifiedButtonDrawer := preload(
	"res://scripts/ui/hwangyeok_unified_button_drawer.gd"
)
const PerkFusionModalLayout := preload(
	"res://scripts/characters/perk_fusion_modal_layout.gd"
)
const PerkFusionLocalization := preload(
	"res://scripts/characters/perk_fusion_localization.gd"
)
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const RuntimePerkState := preload(
	"res://scripts/characters/runtime_perk_state.gd"
)
const TowerRewardPickLocalization := preload(
	"res://scripts/tower_ascent/tower_reward_pick_localization.gd"
)
const TowerRewardPickUpgradeLayout := preload(
	"res://scripts/tower_ascent/tower_reward_pick_upgrade_layout.gd"
)

const FULL_VIEW_SIZE := Vector2(760.0, 750.0)
const COMPACT_VIEW_SIZE := Vector2(420.0, 560.0)
const BUTTON_TEXTURE_KEYS := [
	"primary_idle_v1",
	"primary_hover_v1",
	"primary_pressed_v1",
	"secondary_idle_v1",
	"secondary_hover_v1",
	"secondary_pressed_v1",
]
const LABEL_SAFE_INSET := Vector4(34.0, 7.0, 34.0, 7.0)

var _failures: Array[String] = []
var _viewport: SubViewport = null
var _owner: ProductionOwner = null
var _outer_renderer: Object = null
var _fusion_renderer: Object = null
var _button_drawer: Object = null
var _catalog: Object = null
var _snapshot_probe: Object = null


class UnlockAllStore:
	extends RefCounted

	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		return true


class ReadinessProbe:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class RegistryProbe:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class FusionSnapshotProbe:
	extends RefCounted

	var fusion_snapshot: Dictionary = {}

	func is_choice_active() -> bool:
		return true

	func get_snapshot() -> Dictionary:
		return {}

	func is_perk_fusion_modal_active() -> bool:
		return true

	func get_perk_fusion_modal_snapshot() -> Dictionary:
		return fusion_snapshot.duplicate(true)


class ProductionOwner:
	extends Node2D

	var current_stage := 1
	var selected_character_type := "smasher"
	var stage1_boss_variant := "dalji"
	var starting_dash_tokens := 1
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0
	var player_pos := Vector2(302.5, 700.0)
	var redraw_requests := 0
	var production_draw_count := 0
	var view_size := FULL_VIEW_SIZE
	var outer_renderer: Object = null
	var runtime_state: Object = null
	var catalog: Object = null

	func request_battle_redraw() -> void:
		redraw_requests += 1
		queue_redraw()

	func _draw() -> void:
		if outer_renderer == null or runtime_state == null:
			return
		production_draw_count += 1
		outer_renderer.draw(self, runtime_state, catalog, view_size)


class CompactUpgradeButtonProbe:
	extends Node2D

	var renderer: Object = null
	var button_rect := Rect2()
	var label := ""
	var secondary := ""
	var receipt: Dictionary = {}

	func _draw() -> void:
		if renderer == null:
			return
		receipt = renderer.draw_hwangyeok_unified_button(
			self,
			button_rect,
			label,
			true,
			true,
			secondary
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	await _build_production_surface()
	if _owner != null and _button_drawer != null:
		await _verify_six_state_nine_patch_matrix()
		await _verify_live_localized_labels()
		await _verify_compact_upgrade_two_line_layout()
		await _verify_production_input_arm_release_and_disabled()
	Engine.max_fps = old_max_fps
	await _dispose_surface()
	if _failures.is_empty():
		print(
			"feedback16_q3_unified_button_seal: assets=6 states=6 "
			+ "matrix=2views_x2lod label_safe=exact draw_rect=exact "
			+ "nine_patch=1 compact_upgrade=159x33_two_line "
			+ "static48=visible high_refresh120=visible"
		)
		print(
			"feedback16_q3_production_input_seal: "
			+ "BattleSceneInputController=1 arm_on_down=1 release_once=1 "
			+ "disabled_0_of_2=blocked reselect=1 commit=1 removed_route_red=1"
		)
		print("feedback16_q3_unified_button_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _build_production_surface() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(760, 750)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_outer_renderer = RuntimePerkOverlayRenderer.new()
	_fusion_renderer = _outer_renderer.get("_perk_fusion_overlay_renderer")
	_button_drawer = _outer_renderer.get("_hwangyeok_unified_button_drawer")
	_catalog = RuntimePerkCatalog.new()
	_snapshot_probe = FusionSnapshotProbe.new()
	_owner = ProductionOwner.new()
	_owner.outer_renderer = _outer_renderer
	_owner.runtime_state = _snapshot_probe
	_owner.catalog = _catalog
	_viewport.add_child(_owner)
	_expect(
		_fusion_renderer != null,
		"production RuntimePerkOverlayRenderer must own the fusion renderer"
	)
	_expect(
		_button_drawer != null
		and _button_drawer.get_script() == HwangyeokUnifiedButtonDrawer,
		"production RuntimePerkOverlayRenderer must own HwangyeokUnifiedButtonDrawer"
	)
	if _button_drawer == null:
		return
	_button_drawer.prewarm_assets()
	var textures_value: Variant = _button_drawer.get("_textures")
	var textures: Dictionary = textures_value if textures_value is Dictionary else {}
	_expect(
		bool(_button_drawer.get("_approved_asset_set_ready"))
		and textures.size() == BUTTON_TEXTURE_KEYS.size(),
		"all six approved button textures must prewarm atomically before production draw"
	)
	var texture_instance_ids: Dictionary = {}
	for texture_key: String in BUTTON_TEXTURE_KEYS:
		var texture_value: Variant = textures.get(texture_key, null)
		var texture := texture_value as Texture2D
		_expect(texture != null, "approved texture must load for %s" % texture_key)
		if texture == null:
			continue
		_expect(
			texture.get_size().is_equal_approx(Vector2(400.0, 108.0)),
			"approved texture must preserve the 400x108 source contract for %s" % texture_key
		)
		texture_instance_ids[texture.get_instance_id()] = true
	_expect(
		texture_instance_ids.size() == BUTTON_TEXTURE_KEYS.size(),
		"all six states must resolve to distinct runtime textures"
	)


func _verify_six_state_nine_patch_matrix() -> void:
	var seen_texture_keys: Dictionary = {}
	var matrix_specs := [
		{"view_size": FULL_VIEW_SIZE, "fps": 48, "lod_mode": "static_hud_lod"},
		{"view_size": FULL_VIEW_SIZE, "fps": 120, "lod_mode": "high_refresh_lod"},
		{"view_size": COMPACT_VIEW_SIZE, "fps": 48, "lod_mode": "static_hud_lod"},
		{"view_size": COMPACT_VIEW_SIZE, "fps": 120, "lod_mode": "high_refresh_lod"},
	]
	var action_specs := [
		{"action": "back", "kind": "secondary"},
		{"action": "confirm", "kind": "primary"},
	]
	for matrix_value: Variant in matrix_specs:
		var matrix: Dictionary = matrix_value
		var view_size: Vector2 = matrix["view_size"]
		Engine.max_fps = int(matrix["fps"])
		_viewport.size = Vector2i(roundi(view_size.x), roundi(view_size.y))
		_owner.view_size = view_size
		for action_value: Variant in action_specs:
			var action_spec: Dictionary = action_value
			var action := str(action_spec["action"])
			var kind := str(action_spec["kind"])
			for state: String in ["idle", "hover", "pressed"]:
				var snapshot := _materials_snapshot(
					action if state != "idle" else "",
					action if state == "pressed" else ""
				)
				_snapshot_probe.fusion_snapshot = snapshot
				var draw_receipt: Dictionary = await _redraw_material_receipt()
				var button_receipt := _button_receipt(draw_receipt, action)
				var layout := PerkFusionModalLayout.new().build_layout(snapshot, view_size)
				var expected_draw_rect: Rect2 = layout.get(
					"back_rect" if action == "back" else "confirm_rect",
					Rect2()
				)
				var expected_label_rect := _expected_label_rect(
					expected_draw_rect,
					state == "pressed"
				)
				var expected_texture_key := "%s_%s_v1" % [kind, state]
				seen_texture_keys[str(button_receipt.get("texture_key", ""))] = true
				_expect(
					str(button_receipt.get("route", "")) == "unified_nine_patch"
					and bool(button_receipt.get("nine_patch", false))
					and bool(button_receipt.get("unified_button_route", false)),
					"%s %s must use the production nine-patch route; removed fixture must RED"
					% [kind, state]
				)
				_expect(
					str(button_receipt.get("kind", "")) == kind
					and str(button_receipt.get("state", "")) == state
					and str(button_receipt.get("texture_key", "")) == expected_texture_key,
					"production receipt must preserve exact kind/state/texture identity"
				)
				var receipt_draw_rect: Rect2 = button_receipt.get("draw_rect", Rect2())
				var receipt_label_rect: Rect2 = button_receipt.get("label_rect", Rect2())
				_expect(
					_rect_equal(receipt_draw_rect, expected_draw_rect),
					"button chrome must not grow or shrink the production layout rect"
				)
				_expect(
					_rect_equal(receipt_label_rect, expected_label_rect)
					and _rect_inside(receipt_label_rect, expected_draw_rect),
					"label receipt must use the measured safe center inside the exact draw rect"
				)
				_expect(
					bool(button_receipt.get("reduced_lod", false))
					and str(draw_receipt.get("lod_mode", "")) == str(matrix["lod_mode"]),
					"48/120 FPS LOD must retain all button-state chrome"
				)
	_expect(
		seen_texture_keys.size() == BUTTON_TEXTURE_KEYS.size(),
		"production matrix must consume all six approved state texture keys"
	)


func _verify_live_localized_labels() -> void:
	_snapshot_probe.fusion_snapshot = _materials_snapshot("", "")
	var materials_receipt: Dictionary = await _redraw_material_receipt()
	_expect_live_label(
		_button_receipt(materials_receipt, "back"),
		PerkFusionLocalization.text("cancel"),
		"materials Cancel"
	)
	_expect_live_label(
		_button_receipt(materials_receipt, "confirm"),
		PerkFusionLocalization.text("confirm"),
		"materials Confirm"
	)
	var confirm_snapshot := _materials_snapshot("", "")
	confirm_snapshot["phase"] = "confirm"
	confirm_snapshot["source_previews"] = []
	confirm_snapshot["outcome_hover_index"] = -1
	_snapshot_probe.fusion_snapshot = confirm_snapshot
	var confirm_receipt: Dictionary = await _redraw_confirm_receipt()
	_expect_live_label(
		_button_receipt(confirm_receipt, "back"),
		PerkFusionLocalization.text("reselect"),
		"confirm Reselect"
	)
	_expect_live_label(
		_button_receipt(confirm_receipt, "confirm"),
		PerkFusionLocalization.text("commit"),
		"confirm Commit"
	)


func _verify_compact_upgrade_two_line_layout() -> void:
	var approved_layout := TowerRewardPickUpgradeLayout.new().build_layout(
		COMPACT_VIEW_SIZE,
		2,
		false,
		true,
		true
	)
	var confirm_rect: Rect2 = approved_layout.get("confirm_button_rect", Rect2())
	_expect(
		confirm_rect.has_area()
		and absf(confirm_rect.size.x - 158.87) <= 0.1
		and absf(confirm_rect.size.y - 33.36) <= 0.1,
		"approved compact upgrade layout must retain the measured 159x33 confirm target"
	)
	for locale: String in [
		LanguageSettings.LANGUAGE_KOREAN,
		LanguageSettings.LANGUAGE_ENGLISH,
	]:
		LanguageSettings.set_test_locale_override(locale)
		var probe := CompactUpgradeButtonProbe.new()
		probe.renderer = _outer_renderer
		probe.button_rect = confirm_rect
		probe.label = TowerRewardPickLocalization.text("upgrade_confirm")
		probe.secondary = TowerRewardPickLocalization.text(
			"upgrade_cost",
			{"amount": 3}
		)
		_viewport.add_child(probe)
		probe.queue_redraw()
		await process_frame
		await process_frame
		var receipt := probe.receipt.duplicate(true)
		var label_fit: Dictionary = receipt.get("label_fit", {})
		var secondary_fit: Dictionary = receipt.get("secondary_fit", {})
		var label_safe_rect: Rect2 = receipt.get("label_rect", Rect2())
		var label_draw_bounds: Rect2 = receipt.get(
			"label_draw_bounds",
			Rect2()
		)
		var secondary_draw_bounds: Rect2 = receipt.get(
			"secondary_draw_bounds",
			Rect2()
		)
		var label_center: Vector2 = receipt.get("label_center", Vector2.ZERO)
		var secondary_center: Vector2 = receipt.get(
			"secondary_center",
			Vector2.ZERO
		)
		_expect(
			str(receipt.get("route", "")) == "unified_nine_patch"
			and bool(receipt.get("two_line_overlap_free", false))
			and float(receipt.get("two_line_vertical_gap", -1.0)) >= -0.01
			and bool(receipt.get("label_safe_vertical_contained", false))
			and label_safe_rect.grow(0.01).encloses(label_draw_bounds)
			and label_safe_rect.grow(0.01).encloses(secondary_draw_bounds),
			(
				"%s compact upgrade CTA must keep separated rows inside safe=%s "
				+ "label=%s secondary=%s gap=%.2f contained=%s"
			) % [
				locale,
				label_safe_rect,
				label_draw_bounds,
				secondary_draw_bounds,
				float(receipt.get("two_line_vertical_gap", -1.0)),
				str(receipt.get("label_safe_vertical_contained", false)),
			]
		)
		_expect(
			confirm_rect.has_point(label_center)
			and confirm_rect.has_point(secondary_center)
			and label_center.y < secondary_center.y,
			"%s compact upgrade CTA text centers must remain ordered inside its hit rect"
			% locale
		)
		_expect(
			str(label_fit.get("text", "")) == probe.label
			and str(secondary_fit.get("text", "")) == probe.secondary
			and not bool(label_fit.get("ellipsized", true))
			and not bool(secondary_fit.get("ellipsized", true))
			and float(label_fit.get("width", 1.0))
				<= float(label_fit.get("max_width", 0.0)) + 0.01
			and float(secondary_fit.get("width", 1.0))
				<= float(secondary_fit.get("max_width", 0.0)) + 0.01,
			"%s compact upgrade CTA must preserve both localized lines without clipping or ellipsis"
			% locale
		)
		probe.queue_free()
		await process_frame
	LanguageSettings.set_test_locale_override("")


func _verify_production_input_arm_release_and_disabled() -> void:
	Engine.max_fps = 48
	_viewport.size = Vector2i(760, 750)
	_owner.view_size = FULL_VIEW_SIZE
	var state := RuntimePerkState.new()
	var registry := RegistryProbe.new()
	registry.instances = {
		"battle_scene_readiness_controller": ReadinessProbe.new(),
		"battle_scene_modal_gate_controller": BattleSceneModalGateController.new(),
		"battle_scene_overlay_input_controller": BattleSceneOverlayInputController.new(),
		"runtime_perk_state": state,
		"runtime_perk_catalog": _catalog,
		"runtime_perk_overlay_renderer": _outer_renderer,
		"tower_ascent_unlock_store": UnlockAllStore.new(),
	}
	_configure_open_fusion_state(state, _catalog)
	state.choose_selected(null, registry, FULL_VIEW_SIZE)
	_owner.runtime_state = state
	_expect(
		state.is_perk_fusion_modal_active(),
		"production input fixture must open the real fusion materials phase"
	)
	var input_controller := BattleSceneInputController.new()
	var layout_helper := PerkFusionModalLayout.new()
	var snapshot: Dictionary = state.get_perk_fusion_modal_snapshot()
	var layout: Dictionary = layout_helper.build_layout(snapshot, FULL_VIEW_SIZE)
	var disabled_confirm: Rect2 = layout.get("confirm_rect", Rect2())
	_route_mouse_motion(input_controller, registry, disabled_confirm.get_center())
	_route_mouse_button(input_controller, registry, disabled_confirm.get_center(), true)
	var disabled_down: Dictionary = state.get_perk_fusion_modal_snapshot()
	var disabled_pointer: Dictionary = disabled_down.get(
		"pointer_visual_state",
		{}
	)
	var disabled_draw: Dictionary = await _redraw_material_receipt()
	var disabled_receipt := _button_receipt(disabled_draw, "confirm")
	_expect(
		str(disabled_down.get("phase", "")) == "materials"
		and (disabled_down.get("selected_source_ids", []) as Array).is_empty()
		and str(disabled_pointer.get("pressed_action", "")).is_empty(),
		"0-of-2 Confirm mouse-down must not arm the disabled production action"
	)
	_expect(
		not bool(disabled_receipt.get("enabled", true))
		and str(disabled_receipt.get("state", "")) == "idle"
		and str(disabled_receipt.get("texture_key", "")) == "primary_idle_v1",
		"disabled primary must remain muted idle even under pointer down"
	)
	_route_mouse_button(input_controller, registry, disabled_confirm.get_center(), false)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "materials",
		"disabled Confirm release must not advance the modal"
	)

	for candidate_index in range(2):
		snapshot = state.get_perk_fusion_modal_snapshot()
		layout = layout_helper.build_layout(snapshot, FULL_VIEW_SIZE)
		var candidate_rects: Array = layout.get("candidate_rects", [])
		_expect(
			candidate_rects.size() > candidate_index,
			"production input fixture must expose two material cards"
		)
		if candidate_rects.size() <= candidate_index:
			return
		var center: Vector2 = (candidate_rects[candidate_index] as Rect2).get_center()
		_route_mouse_motion(input_controller, registry, center)
		_route_mouse_button(input_controller, registry, center, true)
		_route_mouse_button(input_controller, registry, center, false)
	_expect(
		(state.get_perk_fusion_modal_snapshot().get(
			"selected_source_ids",
			[]
		) as Array).size() == 2,
		"two production pointer releases must select exactly two materials"
	)

	snapshot = state.get_perk_fusion_modal_snapshot()
	layout = layout_helper.build_layout(snapshot, FULL_VIEW_SIZE)
	var materials_confirm: Rect2 = layout.get("confirm_rect", Rect2())
	_route_mouse_motion(input_controller, registry, materials_confirm.get_center())
	_route_mouse_button(input_controller, registry, materials_confirm.get_center(), true)
	var armed_materials: Dictionary = state.get_perk_fusion_modal_snapshot()
	var armed_materials_pointer: Dictionary = armed_materials.get(
		"pointer_visual_state",
		{}
	)
	var armed_materials_draw: Dictionary = await _redraw_material_receipt()
	_expect(
		str(armed_materials.get("phase", "")) == "materials"
		and str(armed_materials_pointer.get("pressed_action", "")) == "confirm"
		and str(_button_receipt(
			armed_materials_draw,
			"confirm"
		).get("state", "")) == "pressed",
		"enabled materials Confirm must arm and paint pressed without early activation"
	)
	_route_mouse_button(input_controller, registry, materials_confirm.get_center(), false)
	_route_mouse_button(input_controller, registry, materials_confirm.get_center(), false)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm"
		and state.get_perk_fusion_revision() == 0,
		"materials Confirm must enter confirm exactly once on matching release"
	)

	snapshot = state.get_perk_fusion_modal_snapshot()
	layout = layout_helper.build_layout(snapshot, FULL_VIEW_SIZE)
	var reselect_rect: Rect2 = layout.get("back_rect", Rect2())
	_route_mouse_motion(input_controller, registry, reselect_rect.get_center())
	_route_mouse_button(input_controller, registry, reselect_rect.get_center(), true)
	var armed_reselect_draw: Dictionary = await _redraw_confirm_receipt()
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm"
		and str(_button_receipt(
			armed_reselect_draw,
			"back"
		).get("state", "")) == "pressed",
		"confirm Reselect must arm and paint secondary pressed before release"
	)
	_route_mouse_button(input_controller, registry, reselect_rect.get_center(), false)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "materials",
		"Reselect must return to materials on matching release"
	)

	snapshot = state.get_perk_fusion_modal_snapshot()
	layout = layout_helper.build_layout(snapshot, FULL_VIEW_SIZE)
	materials_confirm = layout.get("confirm_rect", Rect2())
	_route_mouse_motion(input_controller, registry, materials_confirm.get_center())
	_route_mouse_button(input_controller, registry, materials_confirm.get_center(), true)
	_route_mouse_button(input_controller, registry, materials_confirm.get_center(), false)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm",
		"selected materials must survive Reselect and re-enter confirm"
	)

	snapshot = state.get_perk_fusion_modal_snapshot()
	layout = layout_helper.build_layout(snapshot, FULL_VIEW_SIZE)
	var commit_rect: Rect2 = layout.get("confirm_rect", Rect2())
	var revision_before := int(state.get_perk_fusion_revision())
	_route_mouse_motion(input_controller, registry, commit_rect.get_center())
	_route_mouse_button(input_controller, registry, commit_rect.get_center(), true)
	var armed_commit_draw: Dictionary = await _redraw_confirm_receipt()
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "confirm"
		and state.get_perk_fusion_revision() == revision_before
		and str(_button_receipt(
			armed_commit_draw,
			"confirm"
		).get("state", "")) == "pressed",
		"Commit mouse-down must arm and paint primary pressed without early mutation"
	)
	_route_mouse_button(input_controller, registry, commit_rect.get_center(), false)
	_route_mouse_button(input_controller, registry, commit_rect.get_center(), false)
	_expect(
		str(state.get_perk_fusion_modal_snapshot().get("phase", "")) == "animation"
		and state.get_perk_fusion_revision() == revision_before + 1
		and (state.get_perk_fusion_snapshot().get("records", []) as Array).size() == 1,
		"Commit must mutate exactly once on matching production release"
	)
	_expect(
		_owner.redraw_requests >= 12,
		"BattleSceneInputController must request redraw for routed fusion input"
	)


func _configure_open_fusion_state(state: Object, catalog: Object) -> void:
	var source_ids := ["item_luck", "common_bulk_up"]
	var runtime_levels: Dictionary = {}
	for source_id: String in source_ids:
		var data: Dictionary = catalog.get_perk_data(source_id)
		runtime_levels[source_id] = maxi(1, int(data.get("max_level", 1)))
	state.runtime_skill_levels = runtime_levels
	state.pending_skill_choices = 1
	state.choice_active = true
	state.animation_time = 10.0
	state.current_choice_context = {"source": "feedback16_q3_production_input"}
	state.current_choices = [
		{
			"id": "perk_fusion",
			"name": "무공 합일",
			"is_perk_fusion": true,
			"eligible_sources": source_ids.duplicate(),
			"offer_lane": "fusion",
			"offer_protected": true,
		},
		{"id": "reserved", "offer_lane": "owned_upgrade_reserved", "offer_protected": true},
		{"id": "convert_to_gold", "offer_lane": "gold", "offer_protected": true},
	]
	state.selected_index = 0


func _materials_snapshot(hover_action: String, pressed_action: String) -> Dictionary:
	return {
		"phase": "materials",
		"candidate_ids": ["item_luck", "common_bulk_up"],
		"selected_source_ids": ["item_luck", "common_bulk_up"],
		"highlight_index": 0,
		"navigation_focus_active": false,
		"pointer_visual_state": {
			"hover_candidate_index": -1,
			"pressed_candidate_index": -1,
			"hover_action": hover_action,
			"pressed_action": pressed_action,
		},
	}


func _expected_label_rect(draw_rect: Rect2, pressed: bool) -> Rect2:
	var label_rect := Rect2(
		draw_rect.position + Vector2(LABEL_SAFE_INSET.x, LABEL_SAFE_INSET.y),
		Vector2(
			draw_rect.size.x - LABEL_SAFE_INSET.x - LABEL_SAFE_INSET.z,
			draw_rect.size.y - LABEL_SAFE_INSET.y - LABEL_SAFE_INSET.w
		)
	)
	if pressed:
		label_rect.position += Vector2(0.0, 2.0)
	return label_rect


func _redraw_material_receipt() -> Dictionary:
	for _attempt in range(5):
		_owner.queue_redraw()
		await process_frame
		var receipt: Dictionary = _fusion_renderer.get_last_material_card_draw_receipt()
		if (receipt.get("button_receipts", []) as Array).size() == 2:
			return receipt
	return _fusion_renderer.get_last_material_card_draw_receipt()


func _redraw_confirm_receipt() -> Dictionary:
	for _attempt in range(5):
		_owner.queue_redraw()
		await process_frame
		var receipt: Dictionary = _fusion_renderer.get_last_confirm_draw_receipt()
		if (receipt.get("button_receipts", []) as Array).size() == 2:
			return receipt
	return _fusion_renderer.get_last_confirm_draw_receipt()


func _route_mouse_motion(
	input_controller: Object,
	registry: Object,
	position: Vector2
) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	event.global_position = position
	_route_input(input_controller, registry, event)


func _route_mouse_button(
	input_controller: Object,
	registry: Object,
	position: Vector2,
	pressed: bool
) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.global_position = position
	event.pressed = pressed
	_route_input(input_controller, registry, event)


func _route_input(
	input_controller: Object,
	registry: Object,
	event: InputEvent
) -> void:
	input_controller.handle_unhandled_input(
		event,
		_owner,
		registry,
		Callable(registry, "get_instance"),
		{
			"battle_initialized": true,
			"stage_landing_intro_started": true,
		}
	)


func _button_receipt(draw_receipt: Dictionary, action: String) -> Dictionary:
	for receipt_value: Variant in draw_receipt.get("button_receipts", []) as Array:
		if not receipt_value is Dictionary:
			continue
		var receipt: Dictionary = receipt_value
		if str(receipt.get("action", "")) == action:
			return receipt
	return {}


func _expect_live_label(
	receipt: Dictionary,
	expected_label: String,
	context: String
) -> void:
	_expect(
		bool(receipt.get("live_text", false))
		and str(receipt.get("label", "")) == expected_label
		and not expected_label.is_empty(),
		"%s must preserve the actual localized label as live text" % context
	)


func _rect_equal(left: Rect2, right: Rect2) -> bool:
	return (
		left.position.is_equal_approx(right.position)
		and left.size.is_equal_approx(right.size)
	)


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return (
		inner.has_area()
		and inner.position.x >= outer.position.x - 0.01
		and inner.position.y >= outer.position.y - 0.01
		and inner.end.x <= outer.end.x + 0.01
		and inner.end.y <= outer.end.y + 0.01
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _dispose_surface() -> void:
	if _owner != null and is_instance_valid(_owner):
		_owner.outer_renderer = null
		_owner.runtime_state = null
		_owner.catalog = null
		_owner.queue_free()
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
	_owner = null
	_viewport = null
	_outer_renderer = null
	_fusion_renderer = null
	_button_drawer = null
	_catalog = null
	_snapshot_probe = null
	await process_frame
