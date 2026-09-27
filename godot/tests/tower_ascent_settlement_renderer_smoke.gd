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
	await _verify_full_bleed_width(flow, surface, renderer, model)
	await _verify_guardian_tag(flow, surface, renderer)
	surface.queue_free()
	await process_frame
	Flags.debug_clear_vertical_slice_override()
	print("SETTLEMENT_RENDERER checks=%d failures=%s" % [_checks, JSON.stringify(_failed)])
	if _failed.is_empty(): print("tower_ascent_settlement_renderer_smoke: ok")
	quit(0 if _failed.is_empty() else 1)


# PW-11(실플레이 10차, 2026-09-16): 등정 종료는 전투 폭(1334)을 유지한다. model.field_width 로 760 저작 패널·레이아웃·
# 히트 rect 가 (폭−760)/2 = 287 만큼 x 로 옮겨지고, 어둡게 덮는 사각형은 전 폭. 760 이면 오프셋 0(기존 픽셀 무변).
func _verify_full_bleed_width(flow: Object, surface: Surface, renderer: Object, model: Dictionary) -> void:
	var narrow: Dictionary = renderer.get_debug_state()
	var narrow_panel: Rect2 = narrow.layout.panel
	_expect(narrow_panel == Renderer.PANEL and narrow.draw.get("panel_offset_x", -1.0) == 0.0 and narrow.draw.get("field_width", 0.0) == 760.0, "760 model keeps panel x=%d and offset 0" % int(Renderer.PANEL.position.x))
	var wide := model.duplicate(true)
	wide["field_width"] = 1334.0
	renderer.prepare(wide)
	var state: Dictionary = renderer.get_debug_state()
	_expect(state.layout.panel == Rect2(Renderer.PANEL.position + Vector2(287, 0), Renderer.PANEL.size), "1334 panel x = 12 + 287 = 299 (%s)" % str(state.layout.panel))
	_expect(state.layout.confirm_hit == Rect2(narrow.layout.confirm_hit.position + Vector2(287, 0), narrow.layout.confirm_hit.size), "confirm hit rect shifted by the same 287")
	var shifted := 0
	for key: String in narrow.layout:
		var before: Rect2 = narrow.layout[key]
		var after: Rect2 = state.layout[key]
		if after == Rect2(before.position + Vector2(287, 0), before.size):
			shifted += 1
		else:
			_expect(false, "layout box %s not shifted by 287 (%s -> %s)" % [key, str(before), str(after)])
	_expect(shifted == narrow.layout.size() and shifted > 40, "every layout/hit box shifted together (%d)" % shifted)
	# 실제 포인터: 옛 760 확인 버튼 자리는 더 이상 hover 가 아니고(반대 레그), 옮겨진 자리에서 hover 다.
	var mouse := InputEventMouseMotion.new()
	mouse.position = narrow.layout.confirm_hit.get_center()
	renderer.handle_pointer(mouse)
	_expect(not renderer.is_confirm_hovered(), "legacy 760 confirm position no longer hovers (negative)")
	mouse.position = state.layout.confirm_hit.get_center()
	renderer.handle_pointer(mouse)
	surface.queue_redraw()
	await process_frame
	await process_frame
	state = renderer.get_debug_state()
	_expect(renderer.is_confirm_hovered() and state.draw.button.get("state", "") == "hover", "confirm hover follows the shifted hit rect")
	_expect(state.draw.field_width == 1334.0 and state.draw.panel_offset_x == 287.0 and state.draw.panel == state.layout.panel, "draw receipt publishes width 1334 / offset 287 / same panel as layout")
	# 폭이 바뀌면 restart=false 로도 다시 배치한다(프레임 update 경로).
	var back := model.duplicate(true)
	back["field_width"] = 760.0
	renderer.prepare(back, false)
	_expect(renderer.get_debug_state().layout.panel == Renderer.PANEL, "width change re-prepares the layout without restart")
	renderer.prepare(model)
	# 흐름 소유자: get_settlement_view_model 이 소유자의 playfield_width 를 싣는다.
	var owner := preload("res://tests/support/stage1_playfield_width_fixture.gd").SelectionOwner.new()
	owner.set("playfield_width", 1334.0)
	flow.set("_active_owner", owner)
	_expect(flow.get_settlement_view_model().get("field_width", 0.0) == 1334.0, "flow settlement model carries the owner battle width")
	flow.set("_active_owner", null)
	_expect(flow.get_settlement_view_model().get("field_width", 0.0) == 760.0, "no owner → 760 default (negative)")
	flow._renderer.prepare_settlement(model)


func _verify_guardian_tag(flow: Object, surface: Surface, renderer: Object) -> void:
	var lost := Fixture.lost()
	lost["guardian"] = State.build_lost_build_summary({}, {}, Fixture.guardian_source()).guardian
	var state := State.new()
	state.open("defeat", "guardian-render", 3, lost, Fixture.income())
	flow._active = true
	flow._phase = flow.PHASE_RUN_SETTLEMENT
	flow._settlement_state = state
	var icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd").new()
	flow._renderer.prepare_settlement(state.build_view_model(), true, icons)
	var debug: Dictionary = renderer.get_debug_state()
	var tag: Rect2 = debug.layout.guardian_tag
	_expect(tag.position.x >= Renderer.PANEL.position.x + 300 and tag.end.x == Renderer.PANEL.position.x + 710, "guardian tag right aligned in header space")
	_expect(not tag.intersects(debug.layout.summary_brush) and tag.end.y < debug.layout.gold_gained.position.y, "guardian tag clears brush and first row")
	_expect(debug.layout.guardian_portrait.size == Vector2(44, 44), "guardian jade socket is 44px")
	_expect(debug.layout.gold_gained.position.y == Renderer.PANEL.position.y + 200, "grid shifts down eight pixels")
	var loads: int = debug.texture_load_count
	var mouse := InputEventMouseMotion.new()
	mouse.position = tag.get_center()
	flow.handle_input(mouse)
	surface.queue_redraw()
	await process_frame
	await process_frame
	debug = renderer.get_debug_state()
	_expect(debug.draw.guardian.symbol and not debug.draw.guardian.portrait and icons._texture_cache.is_empty(), "missing portrait uses procedural symbol without populating cache")
	_expect(debug.draw.tooltip.guardian and debug.draw.tooltip.lines == 3 and debug.layout.panel.encloses(debug.draw.tooltip.rect), "guardian tooltip has three lines inside panel")
	# A released cached owner must not be kept alive by the settlement renderer.
	var weak_icons: WeakRef = weakref(icons)
	icons = null
	_expect(weak_icons.get_ref() == null, "guardian portrait owner is weakly held")
	var touch := InputEventScreenTouch.new()
	touch.position = mouse.position
	touch.pressed = true
	flow.handle_input(touch)
	_expect(flow.is_active(), "guardian touch retains settlement")
	touch.pressed = false
	flow.handle_input(touch)
	surface.queue_redraw()
	await process_frame
	await process_frame
	_expect(renderer.get_debug_state().draw.tooltip.is_empty(), "guardian tooltip only remains while touch held")
	for locale: String in Language.SUPPORTED_LANGUAGES:
		Language.set_test_locale_override(locale)
		renderer.prepare(state.build_view_model())
		_verify_text_bounds(renderer.get_debug_state())
		_verify_record_finish(renderer.get_debug_state())
		_expect(renderer.get_debug_state().texts.guardian_title.size == 15, "guardian title retains 15px: " + locale)
	Language.set_test_locale_override("")
	lost.guardian["sealed"] = true
	state.reset()
	state.open("defeat", "guardian-sealed", 3, lost, Fixture.income())
	renderer.prepare(state.build_view_model())
	_expect(renderer.get_debug_state().texts.guardian_sealed.text == "(봉인)", "sealed suffix has separate muted text")
	_verify_text_bounds(renderer.get_debug_state())
	state.reset()
	state.open("defeat", "guardian-absent", 3, Fixture.lost(), Fixture.income())
	renderer.prepare(state.build_view_model())
	surface.queue_redraw()
	await process_frame
	await process_frame
	debug = renderer.get_debug_state()
	_expect(debug.draw.guardian_tag_draws == 0 and not debug.layout.has("guardian_portrait"), "no guardian means no tag or empty socket")
	_expect(debug.layout.gold_gained.position.y == Renderer.PANEL.position.y + 200, "absent guardian never moves grid")
	_expect(debug.texture_load_count == loads, "guardian prepare and draws perform zero settlement texture loads")
	# Ordinary mouse clicks on the guardian retain the established confirmation.
	state.reset()
	state.open("defeat", "guardian-click", 3, lost, Fixture.income())
	renderer.prepare(state.build_view_model())
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = tag.get_center()
	click.pressed = true
	flow.handle_input(click)
	_expect(state.is_active(), "a released settlement owner must not confirm a later dashboard")
	# S11's asynchronous discard completion checks the retained owner identity.
	# This model fixture uses a RefCounted owner, so it cannot touch a live save slot.
	var confirm_owner := preload("res://tests/support/stage1_playfield_width_fixture.gd").SelectionOwner.new()
	flow.set("_active_owner", confirm_owner)
	flow.handle_input(click)
	_expect(not state.is_active(), "guardian mouse click keeps existing confirmation")


func _verify_polish(flow: Object, surface: Surface, renderer: Object) -> void:
	var registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd").new()
	var icon_count := 0
	for floor_number in range(1, 9):
		for slot: Dictionary in registry.get_floor_slots(floor_number):
			var expected: String = registry.resolve_boss_icon_id_for_node({"boss_slot_id": slot.slot_id})
			_expect(Renderer._assets.get("boss:" + expected) is Texture2D, "boss map texture ready at boot: " + expected)
			icon_count += 1
	_expect(icon_count == 14, "all fourteen shipped boss icons prewarmed")
	var loads: int = renderer.get_debug_state().texture_load_count
	for count in [0, 2, 12, 16]:
		var fixture := State.new()
		var lost := Fixture.lost()
		lost["defeated"] = Fixture.defeated(count)
		var income := Fixture.income()
		income.record_snapshot["undefeated_true_ending_medal"] = count >= 12
		if count in [2, 12]:
			income["codex_new_discoveries"] = [{"pet_id": "baekrin", "display_name": "백린"}]
		fixture.open("defeat", "record-icons", 12 if count >= 12 else 3, lost, income)
		flow._settlement_state = fixture
		flow._renderer.prepare_settlement(fixture.build_view_model())
		surface.queue_redraw()
		await process_frame
		await process_frame
		var debug: Dictionary = renderer.get_debug_state()
		if count == 2 and OS.get_environment("TOWER_SETTLEMENT_CELL_REVERSE") == "1":
			# Counterproof: rev2's 25px value box silently shrank the cached font.
			debug.texts.run_record_value.size = 18
		_verify_record_finish(debug)
		_expect(debug.draw.run_record_icon_count == mini(count, 14), "bounded record icon count")
		_expect(not debug.layout.has("best_record") and not debug.texts.has("best_record_value"), "all-time record never owns the main cell")
		_expect(debug.texts.run_record_badge.text == ("+2" if count == 16 else ""), "overflow badge")
		_expect(debug.draw.tooltip.is_empty(), "non-hover has no tooltip")
		_expect(not debug.layout.run_record_value.intersects(debug.layout.run_record_sub), "value and subline do not overlap")
		for index in range(mini(count, 14)):
			var rect: Rect2 = debug.layout["run_record_icon_%d" % index]
			_expect(rect.size == Vector2(38, 38) and debug.layout.run_record.encloses(rect), "38px icon inside record cell")
			for text_key in ["run_record_label", "run_record_value", "run_record_sub", "run_record_badge", "codex_discovery_line", "medal_text"]:
				if debug.layout.has(text_key):
					_expect(not rect.intersects(debug.layout[text_key]), "icon clears " + text_key)
			for other in range(index):
				_expect(not rect.intersects(debug.layout["run_record_icon_%d" % other]), "record icons never overlap")
		if count == 2:
			var mouse := InputEventMouseMotion.new()
			mouse.position = debug.layout.run_record_icon_0.get_center()
			flow.handle_input(mouse)
			surface.queue_redraw()
			await process_frame
			await process_frame
			var hover: Dictionary = renderer.get_debug_state().draw.tooltip
			_expect(not hover.is_empty() and hover.get("text", "") == "1층 - 달지", "production pointer route draws localized tooltip")
			_expect(debug.layout.panel.encloses(hover.get("rect", Rect2())), "tooltip remains inside panel in static LOD")
			var touch := InputEventScreenTouch.new()
			touch.position = mouse.position
			touch.pressed = true
			flow.handle_input(touch)
			surface.queue_redraw()
			await process_frame
			await process_frame
			_expect(not renderer.get_debug_state().draw.tooltip.is_empty(), "pressed touch can hover")
			_expect(flow.is_active() and fixture.is_active(), "record icon touch must not confirm settlement")
			var synthetic := InputEventMouseButton.new()
			synthetic.device = -1
			synthetic.button_index = MOUSE_BUTTON_LEFT
			synthetic.position = touch.position
			synthetic.pressed = true
			flow.handle_input(synthetic)
			_expect(flow.is_active(), "emulated touch mouse press cannot confirm")
			var drag := InputEventScreenDrag.new()
			drag.position = Vector2(1, 1)
			flow.handle_input(drag)
			surface.queue_redraw()
			await process_frame
			await process_frame
			_expect(flow.is_active() and renderer.get_debug_state().draw.tooltip.is_empty(), "dragging off an icon hides its tooltip without confirming")
			touch.pressed = false
			flow.handle_input(touch)
			var synthetic_motion := InputEventMouseMotion.new()
			synthetic_motion.device = -1
			synthetic_motion.position = touch.position
			flow.handle_input(synthetic_motion)
			surface.queue_redraw()
			await process_frame
			await process_frame
			_expect(renderer.get_debug_state().draw.tooltip.is_empty(), "released touch does not retain hover")
			_expect(flow.is_active(), "record touch release leaves settlement open")
		for locale: String in Language.SUPPORTED_LANGUAGES:
			Language.set_test_locale_override(locale)
			renderer.prepare(fixture.build_view_model())
			_verify_text_bounds(renderer.get_debug_state())
			_verify_record_finish(renderer.get_debug_state())
		Language.set_test_locale_override("")
	var placement := Renderer.record_tooltip_placement(Renderer.PANEL.position + Vector2(730, 1), Vector2(150, 38), Renderer.PANEL)
	_expect(placement.flip_x and placement.flip_y and Renderer.PANEL.encloses(placement.rect), "right/top boundary flips to opposite sides")
	# Real hover draw at the right boundary: translated/scaled layout and same hit rect.
	var edge := State.new()
	edge.open("defeat", "edge", 3, {"defeated": Fixture.defeated(14)}, Fixture.income())
	flow._settlement_state = edge
	var narrow := edge.build_view_model()
	narrow.run_record.defeated[6].tooltip = "1층 - " + "달지".repeat(35)
	renderer.prepare(narrow, true, Rect2(410, 30, 336, 690))
	var motion := InputEventMouseMotion.new()
	motion.position = renderer.get_debug_state().layout.run_record_icon_6.get_center()
	renderer.handle_pointer(motion)
	surface.queue_redraw()
	await process_frame
	await process_frame
	var flipped: Dictionary = renderer.get_debug_state().draw.tooltip
	_expect(flipped.get("flip_x", false) and renderer.get_debug_state().layout.panel.encloses(flipped.get("rect", Rect2())), "real tooltip draw flips and clamps on narrow panel")
	var missing := State.new()
	missing.open("defeat", "missing-texture", 3, {"defeated": Fixture.defeated(1)}, Fixture.income())
	var saved_texture: Texture2D = Renderer._assets["boss:dalji"]
	Renderer._assets["boss:dalji"] = null
	flow._settlement_state = missing
	flow._renderer.prepare_settlement(missing.build_view_model())
	surface.queue_redraw()
	await process_frame
	await process_frame
	_expect(renderer.get_debug_state().draw.run_record_icon_count == 0 and not renderer.get_debug_state().layout.has("run_record_icon_0"), "missing cached texture creates neither socket nor hit area")
	Renderer._assets["boss:dalji"] = saved_texture
	var empty := State.new()
	empty.open("defeat", "centered-empty", 1, {}, State.build_persistent_income({"highest_floor": 0}, []))
	flow._settlement_state = empty
	flow._renderer.prepare_settlement(empty.build_view_model())
	var debug: Dictionary = renderer.get_debug_state()
	for key in ["mugong", "item_uses", "chosik_uses"]:
		var entry: Dictionary = debug.texts[key + "_empty"]
		_expect(entry.rect.get_center().distance_to(debug.layout[key].get_center()) <= 2.0, "empty rect centered in cell: " + key)
		_expect(entry.alignment == HORIZONTAL_ALIGNMENT_CENTER and entry.size == 15, "empty centered 15px copy: " + key)
	_verify_text_bounds(debug)
	var seal: Image = Renderer._assets.strike_seal.get_image()
	var wash: Image = Renderer._assets.header_wash.get_image()
	var tip: Image = Renderer._assets.record_tooltip.get_image()
	_expect(seal.get_size() == Vector2i(52, 52) and Renderer._assets.strike_seal != Renderer._assets.cross, "strike seal remains separate")
	_expect(seal.get_pixel(0, 0).a == 0.0 and seal.get_pixel(26, 4).a > 0.0, "strike seal rim and transparent corners preserved")
	_expect(wash.get_pixel(0, 20).a == 0.0 and wash.get_pixel(128, 20).a > 0.0, "header wash fade preserved")
	_expect(tip.get_pixel(0, 0).a == 0.0 and absf(tip.get_pixel(128, 32).a - 0.90) < 0.005, "tooltip paper is 90 percent with transparent corners")
	_expect(tip.get_pixel(6, 32).a < tip.get_pixel(12, 32).a and Renderer._tooltip_plate.get_texture_margin(SIDE_LEFT) == 12, "tooltip preserves twelve-pixel edge fade")
	_expect(tip.get_pixel(128, 4).r > 0.95 and tip.get_pixel(4, 32).r > 0.95, "top and sides have paper rather than gold border")
	_expect(tip.get_pixel(128, 52).r < 0.8 and tip.get_pixel(128, 51).r > 0.95 and tip.get_pixel(128, 53).r > 0.95, "only the lower one-pixel line is gold")
	_expect(renderer.get_debug_state().texture_load_count == loads, "all hover/localization/overflow draws perform zero texture loads")


func _verify_record_finish(debug: Dictionary) -> void:
	var layout: Dictionary = debug.layout
	var shaped_height := ThemeDB.fallback_font.get_multiline_string_size(debug.model.run_record.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).y
	_expect(debug.texts.run_record_value.size == 26, "Q1 cached record font stays 26px: locale=%s actual=%d shaped_height26=%.1f" % [Language.get_language(), debug.texts.run_record_value.size, shaped_height])
	var count: int = debug.model.run_record.defeated.size()
	if count > 0 and count <= 7:
		_expect(absf(layout.run_record_icon_0.get_center().y - layout.run_record_icon_area.get_center().y) < 0.1, "Q4 one row centered in remaining icon area")
	elif count > 7:
		_expect(layout.run_record_icon_0.position.y == layout.run_record_icon_area.position.y, "Q4 two rows start at top")
		_expect(absf(layout.run_record.end.y - layout.run_record_icon_7.end.y - 4) < 0.1, "two rows retain four-pixel bottom clearance")
	var discovery := not str(debug.model.get("codex_discovery_line", "")).is_empty()
	_expect(debug.texts.has("codex_discovery_line") == (discovery and count <= 7), "Q2 discovery only rendered when a full line fits")
	if debug.texts.has("medal_text"):
		_expect(layout.run_record.encloses(layout.medal_badge) and not layout.medal_badge.intersects(layout.run_record_value), "Q2 medal badge belongs beside the value inside record cell")
		_expect(debug.texts.medal_text.text == State.TowerAscentSettlementLocalization.text("tower_ascent.settlement.medal_badge"), "medal uses complete localized short badge")
		_expect(debug.texts.medal_text.size == 12, "medal badge retains 12px copy")
	var owners: Array[Rect2] = [layout.header, layout.summary_brush, layout.closing_line, layout.confirm]
	if layout.has("guardian_tag"):
		owners.append(layout.guardian_tag)
	for key in ["gold_gained", "muhon_gained", "mugong", "ball_hits", "item_uses", "run_record", "chosik_uses"]:
		owners.append(layout[key])
	for key: String in debug.texts:
		# Tooltip caches use local coordinates; the actual popup has a separate
		# panel-containment seal above. Every regular text must have a cell owner.
		if key.begins_with("run_record_tooltip_") or key.begins_with("guardian_tooltip_"):
			continue
		var rect: Rect2 = debug.texts[key].rect
		_expect(owners.any(func(owner: Rect2) -> bool: return owner.encloses(rect)), "Q2 no orphan text: " + key)
	var locale := Language.get_language()
	_expect(State.TowerAscentSettlementLocalization.TEXT_BY_LOCALE[locale].has("tower_ascent.settlement.medal_badge"), "medal_badge locale key exists: " + locale)


func _verify_layout(layout: Dictionary) -> void:
	var cells := ["gold_gained", "muhon_gained", "mugong", "ball_hits", "item_uses", "run_record", "chosik_uses"]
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
