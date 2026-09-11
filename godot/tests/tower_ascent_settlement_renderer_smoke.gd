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
	var loads: int = drawn.texture_load_count
	for _index in range(12):
		surface.queue_redraw()
		await process_frame
	_expect(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT) == resource_count, "repeated draw creates no resources")
	_expect(renderer.get_debug_state().asset_jobs == boot_jobs and drawn.assets_ready, "draw never enters boot/load jobs")
	_expect(renderer.get_debug_state().texture_load_count == loads, "draw performs no settlement texture loads")
	await _verify_polish(flow, surface, renderer)
	flow._settlement_state = state
	flow._renderer.prepare_settlement(model)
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


func _verify_polish(flow: Object, surface: Surface, renderer: Object) -> void:
	var registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd").new()
	var icon_count := 0
	for floor_number in range(1, 9):
		for slot: Dictionary in registry.get_floor_slots(floor_number):
			var fixture := State.new()
			fixture.open("defeat", "boss-icons", floor_number, {}, State.build_persistent_income({
				"highest_floor": floor_number, "highest_floor_boss_id": slot.boss_id}, []))
			var model := fixture.build_view_model()
			var expected: String = registry.resolve_boss_icon_id_for_node({"boss_slot_id": slot.slot_id})
			_expect(model.best_record.boss_icon_id is String and model.best_record.boss_icon_id == expected, "boss map identity: " + str(slot.boss_id))
			_expect(Renderer._assets.get("boss:" + expected) is Texture2D, "boss map texture ready at boot: " + expected)
			icon_count += 1
	_expect(icon_count == 14, "all fourteen shipped boss icons prewarmed")
	for id in ["akamu_rigo", "hongryun", "event:sanjeok", "unknown_boss", ""]:
		var fixture := State.new()
		fixture.open("defeat", "icon-draw", 7, {}, State.build_persistent_income({
			"highest_floor": 7, "highest_floor_boss_id": id, "highest_floor_boss_name": "저장 이름"}, []))
		var model := fixture.build_view_model()
		var should_show: bool = id in ["akamu_rigo", "hongryun"]
		_expect(not str(model.best_record.boss_icon_id).is_empty() if should_show else str(model.best_record.boss_icon_id).is_empty(), "only resolvable roster identity receives icon: " + id)
		if id == "event:sanjeok" and OS.get_environment("TOWER_SETTLEMENT_POLISH_REVERSE") == "1":
			# Counterproof: an event accidentally borrowing its reused podo portrait.
			model.best_record.boss_icon_id = "podo"
		flow._settlement_state = fixture
		flow._renderer.prepare_settlement(model)
		surface.queue_redraw()
		await process_frame
		await process_frame
		var debug: Dictionary = renderer.get_debug_state()
		_expect(debug.draw.boss_icon_drawn == should_show and debug.draw.boss_socket_drawn == should_show, "actual draw omits unknown/event socket: " + id)
		if should_show:
			var rect: Rect2 = debug.layout.best_record_icon
			_expect(rect.size == Vector2(72, 72) and debug.layout.best_record.encloses(rect), "boss icon inside record cell")
			_expect(not rect.intersects(debug.layout.best_record_value) and not rect.intersects(debug.layout.codex_discovery_line), "boss portrait leaves record copy and discovery clear")
	var missing := State.new()
	missing.open("defeat", "missing-texture", 7, {}, State.build_persistent_income({"highest_floor": 7, "highest_floor_boss_id": "akamu_rigo"}, []))
	var saved_texture: Texture2D = Renderer._assets["boss:akamu_rigo"]
	Renderer._assets["boss:akamu_rigo"] = null
	flow._settlement_state = missing
	flow._renderer.prepare_settlement(missing.build_view_model())
	surface.queue_redraw()
	await process_frame
	await process_frame
	_expect(not renderer.get_debug_state().draw.boss_socket_drawn, "missing cached icon draws no empty socket")
	Renderer._assets["boss:akamu_rigo"] = saved_texture
	var empty := State.new()
	empty.open("defeat", "centered-empty", 1, {}, State.build_persistent_income({"highest_floor": 0}, []))
	flow._settlement_state = empty
	flow._renderer.prepare_settlement(empty.build_view_model())
	surface.queue_redraw()
	await process_frame
	await process_frame
	var debug: Dictionary = renderer.get_debug_state()
	for key in ["mugong", "item_uses", "chosik_uses", "best_record"]:
		var entry: Dictionary = debug.texts[key + "_empty"]
		_expect(entry.rect.get_center().distance_to(debug.layout[key].get_center()) <= 2.0, "empty rect centered in cell: " + key)
		_expect(entry.alignment == HORIZONTAL_ALIGNMENT_CENTER and entry.size == 15, "empty centered 15px copy: " + key)
		_expect(entry.rect.position.y >= debug.layout[key + "_label"].end.y, "empty copy clears label: " + key)
	_verify_text_bounds(debug)
	var seal: Image = Renderer._assets.strike_seal.get_image()
	var wash: Image = Renderer._assets.header_wash.get_image()
	_expect(seal.get_size() == Vector2i(52, 52) and Renderer._assets.strike_seal != Renderer._assets.cross, "strike seal is a separate 52px boot fragment")
	_expect(seal.get_pixel(0, 0).a == 0.0 and seal.get_pixel(26, 4).a > 0.0, "strike seal has circular vermilion rim and transparent corners")
	_expect(wash.get_pixel(0, 20).a == 0.0 and wash.get_pixel(255, 20).a == 0.0 and wash.get_pixel(128, 20).a > 0.0, "header wash fades at both ends")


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
