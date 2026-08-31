extends SceneTree

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerCampfirePresentationAssetCatalog := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_asset_catalog.gd"
)
const TowerCampfirePresentationState := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_state.gd"
)

const VIEW_SIZE := Vector2i(760, 750)
const ACTION_RECTS: Array[Rect2] = [
	Rect2(132.0, 458.0, 496.0, 52.0),
	Rect2(132.0, 522.0, 496.0, 52.0),
	Rect2(132.0, 586.0, 496.0, 52.0),
]

var _failures: Array[String] = []
var _viewport: SubViewport = null
var _probe: CampfireDrawProbe = null
var _campfire_asset_bundle: Dictionary = {}


class CampfireDrawProbe:
	extends Node2D

	var renderer: Object = null
	var model: Dictionary = {}
	var presentation: Dictionary = {}
	var render_context: Dictionary = {}
	var draw_count := 0

	func _draw() -> void:
		if renderer == null:
			return
		draw_count += 1
		renderer.call(
			"_draw_campfire_presentation",
			self,
			model,
			presentation,
			render_context
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_vram_import_contract()
	_campfire_asset_bundle = _verify_asset_prewarm_contract()
	_verify_ignition_timeline_and_cleanup()
	await _build_surface()
	if _probe != null:
		await _verify_bitmap_art_states()
		_probe.model = _base_model()
		_probe.presentation = _base_presentation()
		await _verify_idle_mapping()
		await _verify_hover_and_press_motion()
	await _dispose_surface()
	if _failures.is_empty():
		print(
			"feedback17_w_campfire_button_seal: rows=3 primary=selected "
			+ "secondary=peer disabled=secondary_idle labels=live "
			+ "nine_patch=32x14 hit_rect=stable hover_lift=-5 press_offset=2"
		)
		print(
			"feedback17_w_campfire_rework_smoke: production_renderer=1 "
			+ "art=bitmap background=760x750 stages=dormant_gather_bloom_loop "
			+ "grid=4x4x16 vram=6 prewarm=atomic lifecycle=clean "
			+ "buttons=idle_hover_pressed removed_route_fixture=armed"
		)
		print("feedback17_w_campfire_rework_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _build_surface() -> void:
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_probe = CampfireDrawProbe.new()
	_probe.renderer = TowerAscentFlowRenderer.new()
	_probe.model = _base_model()
	_probe.presentation = _base_presentation()
	_probe.render_context = {
		"node_modal_static_hud_lod": false,
		"campfire_presentation_assets": _campfire_asset_bundle,
	}
	_viewport.add_child(_probe)
	await process_frame
	await process_frame


func _verify_vram_import_contract() -> void:
	var catalog := TowerCampfirePresentationAssetCatalog.new()
	var asset_keys := catalog.get_asset_keys()
	_expect(asset_keys.size() == 6, "campfire manifest must own exactly six assets")
	for asset_key_value: Variant in asset_keys:
		var asset_key := str(asset_key_value)
		var path := str(catalog.resolve_declared_path(asset_key))
		var import_path := path + ".import"
		_expect(
			FileAccess.file_exists(path),
			"campfire production asset is missing: %s" % path
		)
		_expect(
			FileAccess.file_exists(import_path),
			"campfire import sidecar is missing: %s" % import_path
		)
		if not FileAccess.file_exists(import_path):
			continue
		var handle := FileAccess.open(import_path, FileAccess.READ)
		var import_text := handle.get_as_text() if handle != null else ""
		_expect(
			import_text.contains("compress/mode=2")
			and import_text.contains("compress/high_quality=true")
			and import_text.contains("\"vram_texture\": true")
			and import_text.contains("path.bptc=")
			and import_text.contains("path.astc=")
			and import_text.contains("s3tc_bptc")
			and import_text.contains("etc2_astc"),
			"campfire import must be high-quality BPTC/ASTC VRAM: %s" % asset_key
		)
	var contract: Dictionary = catalog.get_runtime_contract()
	_expect(
		int(contract.get("flame_columns", 0)) == 4
		and int(contract.get("flame_rows", 0)) == 4
		and int(contract.get("flame_frame_count", 0)) == 16
		and contract.get("flame_cell_size", Vector2i.ZERO) == Vector2i(256, 256)
		and is_equal_approx(
			float(contract.get("flame_frame_interval_sec", 0.0)),
			0.08
		),
		"AutoSprite flame grid/cadence must remain explicit 4x4/16f/256/0.08s"
	)


func _verify_asset_prewarm_contract() -> Dictionary:
	var catalog := TowerCampfirePresentationAssetCatalog.new()
	var first_bundle: Dictionary = catalog.prewarm_all()
	var first_debug: Dictionary = catalog.get_debug_state()
	_expect(
		bool(first_bundle.get("ready", false))
		and int(first_bundle.get("entry_count", 0)) == 6
		and int(first_bundle.get("expected_count", 0)) == 6
		and not bool(first_bundle.get("fallback_to_procedural", true)),
		"approved campfire bundle must prewarm atomically; removed route must RED"
	)
	_expect(
		int(first_debug.get("filesystem_probe_count", 0)) == 6
		and int(first_debug.get("resource_load_count", 0)) == 6,
		"campfire cold prewarm must resolve every asset exactly once"
	)
	var textures_value: Variant = first_bundle.get("textures", {})
	if textures_value is Dictionary:
		var textures := textures_value as Dictionary
		for asset_key_value: Variant in catalog.get_asset_keys():
			var asset_key := str(asset_key_value)
			var texture := textures.get(asset_key, null) as Texture2D
			_expect(texture != null, "campfire texture missing after prewarm: %s" % asset_key)
			if texture != null:
				_expect(
					texture.get_class() == "CompressedTexture2D",
					"campfire runtime texture must consume its imported VRAM resource: %s class=%s path=%s"
					% [asset_key, texture.get_class(), texture.resource_path]
				)
	var second_bundle: Dictionary = catalog.prewarm_all()
	var second_debug: Dictionary = catalog.get_debug_state()
	_expect(
		bool(second_bundle.get("cache_hit", false))
		and int(second_debug.get("filesystem_probe_count", 0)) == 6
		and int(second_debug.get("resource_load_count", 0)) == 6,
		"campfire warm lookup must not repeat filesystem/resource work"
	)
	return first_bundle


func _verify_ignition_timeline_and_cleanup() -> void:
	var state := TowerCampfirePresentationState.new()
	state.configure(true, ["불씨가 이상하게 흔들린다."])
	var dormant: Dictionary = state.build_visual_model([])
	_expect(
		str(dormant.get("ignition_stage", "")) == "dormant"
		and int(dormant.get("flame_frame_index", 0)) == -1,
		"campfire must open with body-only dormant projection"
	)
	_expect(state.ignite(), "production campfire ignition must accept the dormant click")
	state.advance(0.36)
	var gather: Dictionary = state.build_visual_model([])
	_expect(
		str(gather.get("ignition_stage", "")) == "gather"
		and is_equal_approx(float(gather.get("wisp_tween_progress", 0.0)), 0.5),
		"three-wisp gather must own the first 0.72 seconds"
	)
	state.advance(0.42)
	var bloom: Dictionary = state.build_visual_model([])
	_expect(
		str(bloom.get("ignition_stage", "")) == "bloom"
		and float(bloom.get("ignition_bloom_progress", 0.0)) > 0.0,
		"five-color bloom must follow wisp convergence"
	)
	state.advance(0.42)
	var loop: Dictionary = state.build_visual_model([])
	_expect(
		str(loop.get("ignition_stage", "")) == "loop"
		and int(loop.get("flame_frame_index", -1)) >= 0,
		"campfire must settle into the fixed-grid flame loop"
	)
	var snapshot: Dictionary = state.export_state()
	var restored := TowerCampfirePresentationState.new()
	restored.configure(true, ["불씨가 이상하게 흔들린다."])
	_expect(
		restored.restore_state(snapshot)
		and str(restored.get_debug_state().get("ignition_stage", "")) == "loop",
		"campfire snapshot restore must retain the ignition clock"
	)
	restored.reset()
	var cleared: Dictionary = restored.get_debug_state()
	_expect(
		str(cleared.get("phase", "")) == "closed"
		and str(cleared.get("ignition_stage", "")) == "dormant"
		and not bool(cleared.get("wisp_active", true)),
		"node close/run reset must clear the loop and all wisps"
	)


func _verify_bitmap_art_states() -> void:
	var dormant := _base_presentation()
	dormant["phase"] = "dormant"
	dormant["menu_visible"] = false
	dormant["ignition_stage"] = "dormant"
	dormant["flame_frame_index"] = -1
	_probe.presentation = dormant
	var dormant_receipt := await _redraw_art_receipt()
	_expect(
		str(dormant_receipt.get("render_mode", "")) == "bitmap"
		and bool(dormant_receipt.get("bundle_ready", false))
		and int(dormant_receipt.get("body_bitmap_draw_count", 0)) == 1
		and int(dormant_receipt.get("wisp_bitmap_draw_count", -1)) == 0
		and int(dormant_receipt.get("flame_bitmap_draw_count", -1)) == 0
		and int(dormant_receipt.get("procedural_fire_draw_count", -1)) == 0,
		"dormant bitmap state must draw only the approved unlit hearth"
	)

	var gather := dormant.duplicate(true)
	gather["phase"] = "intro"
	gather["ignition_stage"] = "gather"
	gather["wisp_tween_progress"] = 0.58
	gather["ignition_bloom_progress"] = 0.0
	gather["flame_frame_index"] = 0
	_probe.presentation = gather
	var gather_receipt := await _redraw_art_receipt()
	_expect(
		str(gather_receipt.get("render_mode", "")) == "bitmap"
		and int(gather_receipt.get("wisp_bitmap_draw_count", 0)) == 3
		and int(gather_receipt.get("wisp_light_draw_count", 0)) == 3
		and int(gather_receipt.get("flame_bitmap_draw_count", -1)) == 0,
		"gather state must tween exactly three modular light-based wisps"
	)

	var bloom := gather.duplicate(true)
	bloom["ignition_stage"] = "bloom"
	bloom["wisp_tween_progress"] = 1.0
	bloom["ignition_bloom_progress"] = 0.5
	_probe.presentation = bloom
	var bloom_receipt := await _redraw_art_receipt()
	_expect(
		int(bloom_receipt.get("wisp_bitmap_draw_count", 0)) == 3
		and int(bloom_receipt.get("flame_bitmap_draw_count", 0)) == 1
		and int(bloom_receipt.get("flame_frame_index", -1)) == 0,
		"bloom must cross-fade converged wisps into AutoSprite frame zero"
	)

	var loop := gather.duplicate(true)
	loop["phase"] = "menu"
	loop["ignition_stage"] = "loop"
	loop["wisp_tween_progress"] = 1.0
	loop["ignition_bloom_progress"] = 1.0
	loop["flame_frame_index"] = 7
	_probe.presentation = loop
	var loop_receipt := await _redraw_art_receipt()
	_expect(
		int(loop_receipt.get("wisp_bitmap_draw_count", -1)) == 0
		and int(loop_receipt.get("flame_bitmap_draw_count", 0)) == 1
		and int(loop_receipt.get("flame_frame_index", -1)) == 7
		and loop_receipt.get("flame_grid", Vector2i.ZERO) == Vector2i(4, 4)
		and int(loop_receipt.get("flame_frame_count", 0)) == 16
		and loop_receipt.get("flame_cell_size", Vector2i.ZERO) == Vector2i(256, 256),
		"loop must hide wisps and draw the declared 4x4/16f atlas cell"
	)


func _redraw_art_receipt() -> Dictionary:
	_probe.queue_redraw()
	await process_frame
	await process_frame
	var value: Variant = _probe.renderer.call("get_last_campfire_art_draw_receipt")
	return value as Dictionary if value is Dictionary else {}


func _verify_idle_mapping() -> void:
	var receipts := await _redraw_receipts()
	_expect(receipts.size() == 3, "campfire menu must draw exactly three action rows")
	if receipts.size() != 3:
		return
	var expected_keys := [
		"primary_idle_v1",
		"secondary_idle_v1",
		"secondary_idle_v1",
	]
	for index in range(3):
		var receipt: Dictionary = receipts[index]
		_expect_unified_route(receipt, "idle row %d" % index)
		_expect(
			str(receipt.get("texture_key", "")) == expected_keys[index],
			"campfire idle row %d must map to %s" % [index, expected_keys[index]]
		)
		_expect(
			_rect_equal(receipt.get("hit_rect", Rect2()), ACTION_RECTS[index])
			and _rect_equal(receipt.get("draw_rect", Rect2()), ACTION_RECTS[index]),
			"campfire idle row %d must retain its production hit/draw rect" % index
		)
		_expect(
			bool(receipt.get("live_text", false))
			and str(receipt.get("label", ""))
			== str((_probe.model.get("actions", []) as Array)[index].get("label", "")),
			"campfire row %d must retain its live localized label" % index
		)
	_expect(
		str(receipts[0].get("kind", "")) == "primary"
		and str(receipts[1].get("kind", "")) == "secondary"
		and str(receipts[2].get("kind", "")) == "secondary",
		"selected campfire row must be primary while peer rows remain secondary"
	)
	_expect(
		not bool(receipts[1].get("enabled", true))
		and str(receipts[1].get("state", "")) == "idle",
		"disabled campfire row must use the disabled secondary idle presentation"
	)


func _verify_hover_and_press_motion() -> void:
	var interactions: Array = _probe.model.get("interaction_visuals", [])
	interactions[2] = {"hover_blend": 1.0, "pressed": false}
	_probe.model["interaction_visuals"] = interactions
	var hover_receipts := await _redraw_receipts()
	if hover_receipts.size() != 3:
		_expect(false, "campfire hover draw must retain three rows")
		return
	var hover_receipt: Dictionary = hover_receipts[2]
	_expect_unified_route(hover_receipt, "hover row")
	_expect(
		str(hover_receipt.get("texture_key", "")) == "secondary_hover_v1"
		and str(hover_receipt.get("state", "")) == "hover",
		"campfire peer hover must consume the approved secondary hover texture"
	)
	_expect(
		_rect_equal(hover_receipt.get("hit_rect", Rect2()), ACTION_RECTS[2])
		and _rect_equal(
			hover_receipt.get("draw_rect", Rect2()),
			Rect2(ACTION_RECTS[2].position + Vector2(0.0, -5.0), ACTION_RECTS[2].size)
		),
		"campfire hover must lift only the visual rect while preserving the hit rect"
	)

	interactions = _probe.model.get("interaction_visuals", [])
	interactions[2] = {"hover_blend": 1.0, "pressed": true}
	_probe.model["interaction_visuals"] = interactions
	var press_receipts := await _redraw_receipts()
	if press_receipts.size() != 3:
		_expect(false, "campfire pressed draw must retain three rows")
		return
	var press_receipt: Dictionary = press_receipts[2]
	_expect_unified_route(press_receipt, "pressed row")
	_expect(
		str(press_receipt.get("texture_key", "")) == "secondary_pressed_v1"
		and str(press_receipt.get("state", "")) == "pressed",
		"campfire peer press must consume the approved secondary pressed texture"
	)
	_expect(
		_rect_equal(press_receipt.get("hit_rect", Rect2()), ACTION_RECTS[2])
		and _rect_equal(
			press_receipt.get("draw_rect", Rect2()),
			Rect2(ACTION_RECTS[2].position + Vector2(0.0, -3.0), ACTION_RECTS[2].size)
		),
		"campfire press must add the UI-001 +2px offset without moving the hit rect"
	)


func _redraw_receipts() -> Array[Dictionary]:
	_probe.queue_redraw()
	await process_frame
	await process_frame
	var value: Variant = _probe.renderer.call(
		"get_last_campfire_button_draw_receipts"
	)
	var receipts: Array[Dictionary] = []
	if value is Array:
		for receipt_value: Variant in value:
			if receipt_value is Dictionary:
				receipts.append((receipt_value as Dictionary).duplicate(true))
	return receipts


func _base_model() -> Dictionary:
	return {
		"content_scale": 1.0,
		"content_offset": Vector2.ZERO,
		"title": "모닥불",
		"status_text": "",
		"selected_index": 0,
		"has_pointer_visuals": true,
		"interaction_visuals": [
			{"hover_blend": 0.0, "pressed": false},
			{"hover_blend": 0.0, "pressed": false},
			{"hover_blend": 0.0, "pressed": false},
		],
		"actions": [
			{
				"id": "rest:recover",
				"label": "잠시 쉬어 간다",
				"cost_text": "무료",
				"enabled": true,
			},
			{
				"id": "rest:cook_banana",
				"label": "바나나를 굽는다",
				"cost_text": "바나나 필요",
				"enabled": false,
			},
			{
				"id": "rest:leave",
				"label": "길을 떠난다",
				"cost_text": "",
				"enabled": true,
			},
		],
	}


func _base_presentation() -> Dictionary:
	return {
		"phase": "menu",
		"fire_rect": Rect2(294.0, 232.0, 172.0, 172.0),
		"flame_intensity": 1.0,
		"elapsed_sec": 0.0,
		"ignition_stage": "loop",
		"ignition_elapsed_sec": 1.52,
		"wisp_tween_progress": 1.0,
		"ignition_bloom_progress": 1.0,
		"flame_frame_index": 5,
		"rainbow_glow": true,
		"rpg_dialogue": {"enabled": false},
		"dialogue_text": "",
		"menu_visible": true,
		"action_rects": ACTION_RECTS.duplicate(),
	}


func _expect_unified_route(receipt: Dictionary, label: String) -> void:
	_expect(
		str(receipt.get("route", "")) == "unified_nine_patch"
		and bool(receipt.get("nine_patch", false)),
		"%s must use the approved unified nine-patch route; deliberate removal must RED"
		% label
	)


func _rect_equal(a: Rect2, b: Rect2) -> bool:
	return a.position.is_equal_approx(b.position) and a.size.is_equal_approx(b.size)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _dispose_surface() -> void:
	if _viewport != null:
		_viewport.queue_free()
		await process_frame
	_viewport = null
	_probe = null
