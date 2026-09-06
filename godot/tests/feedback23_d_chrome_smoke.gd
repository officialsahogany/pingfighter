extends SceneTree

const PerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const PerkRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const FlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const Layout := preload("res://scripts/characters/runtime_perk_unlock_swap_layout.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Localization := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const LOCALES := ["ko", "en", "ja", "zh", "es", "pt-BR", "ru"]
const IDS := ["shadow_step", "marshal_kick", "blade_rush", "chaos_spear", "phantom_kick", "dark_blade"]
const NAMES := ["선풍각", "무영발", "월영참", "혼천흑창", "연환무영각", "혈영참"]
var _failures: Array[String] = []
var _captures: Array[String] = []
var _output_dir := ""
var _live := false
var _cases := 0

class Surface extends Node2D:
	var perks: Object = PerkRenderer.new()
	var state: Object = PerkState.new()
	var icons: Object = IconRenderer.new()
	var floor_renderer: Object = FlowRenderer.new(false)
	var mode := "swap"
	var floor_number := 2
	var view_size := Vector2(760, 750)
	var draws := 0
	var first_draw_usec := 0
	var max_draw_usec := 0
	var first_chrome_usec := 0

	func _draw() -> void:
		var started := Time.get_ticks_usec()
		draw_rect(Rect2(Vector2.ZERO, view_size), Color("151a1f"))
		if mode == "swap":
			var snapshot: Dictionary = state.get_snapshot()
			var chrome_start := Time.get_ticks_usec()
			perks.draw_standalone_unlock_swap_dialog(self, state, snapshot, view_size, icons)
			if draws == 0:
				first_chrome_usec = Time.get_ticks_usec() - chrome_start
		else:
			floor_renderer._draw_floor_reveal_title(self, Rect2(Vector2.ZERO, view_size), {"active": true, "target_floor": floor_number, "progress": 0.5})
		draws += 1
		var elapsed := Time.get_ticks_usec() - started
		if draws == 1:
			first_draw_usec = elapsed
		max_draw_usec = maxi(max_draw_usec, elapsed)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_live = OS.get_cmdline_user_args().has("--live")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			_output_dir = arg.trim_prefix("--output-dir=")
	if _live:
		_expect(RenderingServer.get_rendering_device() != null, "Vulkan device required")
		_expect(not DisplayServer.get_name().contains("headless"), "window required")
		DirAccess.make_dir_recursive_absolute(_output_dir)
	var surface := Surface.new()
	var start := Time.get_ticks_usec()
	surface.perks.prewarm_assets()
	surface.floor_renderer._floor_title_chrome.prewarm_assets()
	for skill in IDS:
		surface.icons._run_prewarm_asset_job({"type": "source", "id": skill})
	var prewarm_usec := Time.get_ticks_usec() - start
	surface.perks._unlock_swap_chrome.remove_chrome_for_tests = OS.get_cmdline_user_args().has("--reverse-swap")
	surface.floor_renderer._floor_title_chrome.remove_chrome_for_tests = OS.get_cmdline_user_args().has("--reverse-floor")
	root.add_child(surface)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var receipts: Array[Dictionary] = []
	for size in [Vector2i(760, 750), Vector2i(2020, 1246)]:
		root.size = size
		surface.view_size = Vector2(size)
		for locale in LOCALES:
			Language.set_test_locale_override(locale)
			for count in [3, 5, 6]:
				surface.mode = "swap"
				var candidates: Array = []
				for index in range(count):
					candidates.append({"skill_id": IDS[index], "name": NAMES[index]})
				surface.state.pending_unlock_swap = {"unlocks_skill": "dive_strike", "new_name": "천뢰진각", "candidates": candidates,
					"dialog_title": Localization.text(Localization.KEY_SPRING_CHOSIK_SWAP_TITLE),
					"dialog_new_label": Localization.text(Localization.KEY_SPRING_CHOSIK_SWAP_NEW_LABEL),
					"dialog_hint": Localization.text(Localization.KEY_SPRING_CHOSIK_SWAP_HINT)}
				# Normal battle snapshots run before modal presentation. Exclude the
				# fresh fixture's unrelated first catalog snapshot from chrome timing.
				surface.state.get_snapshot()
				var layout: Dictionary = surface.state.build_unlock_swap_layout(surface.view_size)
				var rects: Array = surface.state.get_unlock_swap_option_rects(surface.view_size)
				var content: Rect2 = layout["inner_content_rect"]
				for index in range(count):
					_expect(content.encloses(rects[index]), "measured content contains all card/hit rectangles")
					_expect(Layout.new().get_index_at(surface.state.pending_unlock_swap, rects[index].get_center(), surface.view_size) == index, "card center must hit same index")
				for selected in [0, 1]:
					surface.state.unlock_swap_selected_index = selected
					await _frame(surface)
					var receipt: Dictionary = surface.perks.get_unlock_swap_chrome_receipt()
					_expect(int(receipt.get("panel", 0)) == 1, "D2 production panel route receipt")
					_expect(int(receipt.get("cards", 0)) == count, "D2 production card receipts")
					_expect(int(receipt.get("selection", 0)) >= 1, "D2 soft selection bitmap receipt")
					_expect(int(receipt.get("circular_icons", 0)) == count, "D2 all real icons circular clipped")
					_expect(bool(receipt.get("text_fits", false)), "D2 localized text fits: %s" % str(receipt.get("text_overflows", [])))
					_expect(bool(receipt.get("brush_title", false)) == (locale in ["ko", "ja", "zh"]), "D2 brush font locale policy")
					receipts.append({"lane": "D2", "locale": locale, "size": size, "count": count, "selected": selected, "receipt": receipt})
					if (locale == "ko" and count in [3, 5, 6]) or (locale == "ru" and count == 5) or (count == 5 and selected == 0 and size.x == 760):
						_capture("d2_%s_%d_select%d_%dx%d.png" % [locale, count, selected, size.x, size.y])
			for number in range(1, 13):
				surface.mode = "floor"
				surface.floor_number = number
				await _frame(surface)
				var receipt: Dictionary = surface.floor_renderer.get_floor_title_chrome_receipt()
				_expect(int(receipt.get("plaque", 0)) == 1, "D3 production plaque route receipt")
				_expect(int(receipt.get("bitmap_draws", 0)) == 7, "D3 seven bitmap draws including three plaque slices")
				_expect(bool(receipt.get("title_fits", false)) and bool(receipt.get("label_fits", false)), "D3 all 7 locales and 12 floors fit")
				var geometry: Dictionary = receipt.get("layout", {})
				if not geometry.is_empty():
					var seal: Rect2 = geometry["seal"]
					var plate: Rect2 = geometry["plate"]
					_expect(is_equal_approx(seal.end.y - plate.position.y, seal.size.y / 3.0), "D3 seal overlaps by one third")
					_expect(is_equal_approx(seal.size.x, 98 * 0.85 * float(geometry["scale"])), "D3 seal 0.85 scale")
				receipts.append({"lane": "D3", "locale": locale, "size": size, "floor": number, "receipt": receipt})
				if (locale == "ko" and number in [2, 9]) or (locale == "ru" and number in [2, 9, 11]) or (number == 11 and size.x == 760):
					_capture("d3_%s_floor%d_%dx%d.png" % [locale, number, size.x, size.y])
	surface.mode = "swap"
	var hover_rects: Array = surface.state.get_unlock_swap_option_rects(surface.view_size)
	var motion := InputEventMouseMotion.new()
	motion.position = hover_rects[1].get_center()
	surface.state.handle_input(motion, null, null, surface.view_size)
	root.push_input(motion, true)
	await _frame(surface)
	var hover_receipt: Dictionary = surface.perks.get_unlock_swap_chrome_receipt()
	_expect(is_equal_approx(float(hover_receipt.get("hover_alpha", 0)), 0.5), "D2 pointer hover must use alpha 0.5")
	receipts.append({"lane": "D2_hover", "receipt": hover_receipt})
	_capture("d2_ru_hover_2020x1246.png")
	Language.set_test_locale_override("")
	var first_draw_usec: int = surface.first_draw_usec
	var max_draw_usec: int = surface.max_draw_usec
	var first_chrome_usec: int = surface.first_chrome_usec
	surface.queue_free()
	await process_frame
	if not _output_dir.is_empty():
		var file := FileAccess.open(_output_dir.path_join("receipts.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"ok": _failures.is_empty(), "cases": _cases, "prewarm_usec": prewarm_usec, "first_draw_usec": first_draw_usec, "first_chrome_usec": first_chrome_usec, "max_draw_usec": max_draw_usec, "captures": _captures, "receipts": receipts}, "\t"))
	for failure in _failures:
		push_error(failure)
	print("FB23_D_CHROME_RESULT cases=%d captures=%d failures=%d prewarm_usec=%d" % [_cases, _captures.size(), _failures.size(), prewarm_usec])
	if _failures.is_empty():
		print("feedback23_d_chrome_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _frame(surface: Surface) -> void:
	var before: int = surface.draws
	surface.queue_redraw()
	await process_frame
	await process_frame
	if _live:
		await RenderingServer.frame_post_draw
	_expect(surface.draws > before, "positive production draw execution")
	_cases += 1


func _capture(name: String) -> void:
	if _live:
		_expect(root.get_texture().get_image().save_png(_output_dir.path_join(name)) == OK, "capture saved")
		_captures.append(name)


func _expect(ok: bool, message: String) -> void:
	if not ok and not _failures.has(message):
		_failures.append(message)
