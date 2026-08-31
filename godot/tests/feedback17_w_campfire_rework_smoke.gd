extends SceneTree

const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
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
	await _build_surface()
	if _probe != null:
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
			+ "states=idle_hover_pressed removed_route_fixture=armed"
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
	_probe.render_context = {"node_modal_static_hud_lod": false}
	_viewport.add_child(_probe)
	await process_frame
	await process_frame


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
