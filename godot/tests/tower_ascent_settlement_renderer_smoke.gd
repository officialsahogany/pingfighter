extends SceneTree

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_settlement_renderer.gd")
const State := preload("res://scripts/tower_ascent/tower_ascent_settlement_state.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Fixture := preload("res://tests/support/tower_settlement_dashboard_fixture.gd")
var _failed: Array[String] = []
var _checks := 0

class Surface:
	extends Node2D
	var flow: Object
	var draws := 0
	func _draw() -> void:
		flow._renderer.draw(self, flow)
		draws += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	var icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd").new()
	icons.prewarm_settlement_icon("unlock_plasma")
	var skill_source: Texture2D = icons._circular_skill_sources.plasma.texture.diffuse_texture
	var manual_source: Texture2D = icons._get_icon_source("unlock_plasma").texture
	_expect(skill_source != manual_source, "circular skill keeps orb identity instead of unlock manual")
	var flow := Flow.new()
	flow._active = true
	flow._phase = flow.PHASE_RUN_SETTLEMENT
	var state := State.new()
	state.open("defeat", "renderer", 4, Fixture.lost(7, 6, 9), Fixture.income())
	flow._settlement_state = state
	var model := state.build_view_model()
	flow._renderer.prepare_settlement(model)
	var renderer: Object = flow._renderer.get_settlement_renderer()
	var initial: Dictionary = renderer.get_debug_state()
	_expect(initial.model == model, "first frame has complete data")
	_expect(initial.model.mugong.size() == 7 and initial.model.item_uses.size() == 6 and initial.model.chosik_uses.size() == 9, "overflow retains source data")
	_expect(initial.texts.mugong_badge.text == "+4" and initial.texts.item_uses_badge.text == "+2" and initial.texts.chosik_uses_badge.text == "+1", "bounded icon overflow")
	_verify_layout(initial.layout)
	renderer.set_static_hud_lod(true)
	_expect(renderer.get_debug_state().numbers == {"gold_gained": 1957, "muhon_gained": 8, "ball_hits": 128}, "static LOD final values at t0")
	var surface := Surface.new()
	surface.flow = flow
	root.add_child(surface)
	var mouse := InputEventMouseMotion.new()
	mouse.position = initial.layout.confirm_hit.get_center()
	renderer.handle_pointer(mouse)
	for _index in range(3):
		surface.queue_redraw()
		await process_frame
	var drawn: Dictionary = renderer.get_debug_state()
	_expect(surface.draws > 0 and not drawn.draw.is_empty(), "tree attached production flow_renderer.draw")
	_expect(drawn.draw.confirm_hit == drawn.layout.confirm_hit, "draw and hit use one layout")
	_expect(drawn.draw.button.get("draw_rect", Rect2()) == drawn.layout.confirm, "unified button receipt uses hit rect")
	_expect(drawn.draw.button.get("state", "") == "hover" and renderer.is_confirm_hovered(), "unified hover")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = mouse.position
	press.pressed = true
	renderer.handle_pointer(press)
	surface.queue_redraw()
	await process_frame
	await process_frame
	_expect(renderer.get_debug_state().draw.button.get("state", "") == "pressed", "unified press")
	var resource_count := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	var boot_jobs: int = drawn.asset_jobs
	for _index in range(12):
		surface.queue_redraw()
		await process_frame
	_expect(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT) == resource_count, "repeated draw creates no resources")
	_expect(renderer.get_debug_state().asset_jobs == boot_jobs and drawn.assets_ready, "draw never enters boot/load jobs")
	for locale: String in Language.SUPPORTED_LANGUAGES:
		Language.set_test_locale_override(locale)
		renderer.prepare(state.build_view_model())
		_verify_text_bounds(renderer.get_debug_state())
	Language.set_test_locale_override("")
	renderer.set_static_hud_lod(false)
	var saved_cap := Engine.max_fps
	Engine.max_fps = 90
	renderer.prepare(model)
	renderer.update(0.3)
	_expect(renderer.get_debug_state().numbers.gold_gained < 1957, "normal LOD animated intermediate value")
	renderer.update(1.0)
	_expect(renderer.get_debug_state().numbers.gold_gained == 1957, "count up ends at exact integer")
	Engine.max_fps = 144
	renderer.prepare(model)
	_expect(renderer.get_debug_state().numbers.gold_gained == 1957, "high refresh final value at t0")
	Engine.max_fps = saved_cap
	var changed := model.duplicate(true)
	changed.closing_line = "저장 폐기를 기다리는 중.."
	renderer.prepare(changed, false)
	_expect(renderer.get_debug_state().texts.has("gold_gained_value"), "prompt change preserves numeric text cache")
	var unbound := Renderer.new()
	_expect(not unbound.is_confirm_hovered(), "negative unprepared hit is false")
	surface.queue_free()
	await process_frame
	Flags.debug_clear_vertical_slice_override()
	print("SETTLEMENT_RENDERER checks=%d failures=%s" % [_checks, JSON.stringify(_failed)])
	if _failed.is_empty(): print("tower_ascent_settlement_renderer_smoke: ok")
	quit(0 if _failed.is_empty() else 1)


func _verify_layout(layout: Dictionary) -> void:
	var cells := ["gold_gained", "muhon_gained", "mugong", "ball_hits", "item_uses", "best_record", "chosik_uses"]
	for index in range(cells.size()):
		var rect: Rect2 = layout[cells[index]]
		_expect(layout.panel.encloses(rect), "cell inside panel " + cells[index])
		for other in range(index + 1, cells.size()):
			_expect(not rect.intersects(layout[cells[other]]), "cells do not overlap")
	_expect(layout.panel == Rect2(12, 22, 736, 706) and layout.confirm == Rect2(292, 664, 176, 50), "authored panel/footer anchors")
	var moved := Renderer.build_layout(Rect2(20, 40, 368, 353), {})
	_expect(moved.confirm_hit == moved.confirm and moved.panel.encloses(moved.confirm), "single layout scales and translates hits")


func _verify_text_bounds(debug: Dictionary) -> void:
	var font := ThemeDB.fallback_font
	for key: String in debug.texts:
		var entry: Dictionary = debug.texts[key]
		var size := font.get_multiline_string_size(entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1, entry.size)
		_expect(size.x <= entry.rect.size.x + 0.5 and size.y <= entry.rect.size.y + 0.5, "localized text contained " + key)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition: _failed.append(label)
