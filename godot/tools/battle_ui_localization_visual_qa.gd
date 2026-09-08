extends SceneTree

const LS := preload("res://scripts/core/language_settings.gd")
const COPY := preload("res://scripts/core/battle_ui_localization.gd")
const LOBBY := preload("res://scenes/online_lobby.tscn")
const ACQUIRE := preload("res://scripts/hud/lingpet_acquire_cutin_overlay_host.gd")
const DISCARD := preload("res://scripts/hud/character_info_overlay_discard_confirm.gd")
const SCORE := preload("res://scripts/hud/scoreboard_overlay_score_panel_renderer.gd")
const GUARDIANS := preload("res://scripts/lingpet/lingpet_catalog.gd")
const OFFER := preload("res://scripts/lingpet/lingpet_guardian_enhance_offer_engine.gd")
const ACTIVE := preload("res://scripts/items/active_item_catalog.gd")
const MYTHIC := preload("res://scripts/items/mythic_item_catalog.gd")
const PERKS := preload("res://scripts/characters/runtime_perk_catalog.gd")
const VIEW := Vector2(760, 750)
const RESOLUTION := Vector2i(2020, 1246)


class RecordedSettlement:
	extends "res://scripts/core/defeat_settlement_screen.gd"
	var rows: Array[Dictionary] = []
	var section_bottom := 750.0
	func _draw_section(canvas: CanvasItem, font: Font, rect: Rect2, title: String, lines: Array, accent: Color) -> void:
		section_bottom = rect.end.y - 6.0
		super._draw_section(canvas, font, rect, title, lines, accent)
		section_bottom = 750.0
	func _draw_text(canvas: CanvasItem, font: Font, text: String, baseline: Vector2, size: int, color: Color, width: float) -> void:
		super._draw_text(canvas, font, text, baseline, size, color, width)
		var visible := LS.translate_text(text)
		var fitted := _fit_font_size(font, visible, size, width)
		rows.append({"text": visible, "width": font.get_string_size(visible, HORIZONTAL_ALIGNMENT_LEFT, -1.0, fitted).x, "limit": width, "x": baseline.x, "y": baseline.y, "max_y": section_bottom})
	func _draw_centered_text(canvas: CanvasItem, font: Font, text: String, center: Vector2, size: int, color: Color) -> void:
		super._draw_centered_text(canvas, font, text, center, size, color)
		var visible := LS.translate_text(text)
		var width := font.get_string_size(visible, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		rows.append({"text": visible, "width": width, "limit": 650.0, "x": center.x - width * 0.5, "y": center.y})


class RecordedEnhance:
	extends "res://scripts/hud/lingpet_guardian_enhance_cutin_overlay_host.gd"
	var rows: Array[Dictionary] = []
	var header_title_right := 760.0
	func _draw_copy(canvas: CanvasItem, panel: Rect2, snapshot: Dictionary) -> void:
		# The painted red seal starts beyond 70% of the source panel width.
		# Keep the title inside the central ink field with a gap before the seal.
		header_title_right = panel.position.x + panel.size.x * 0.70
		super._draw_copy(canvas, panel, snapshot)
	func _draw_centered_text(canvas: CanvasItem, text: String, y: float, rect: Rect2, size: int, color: Color, font: Font = BODY_FONT, shadow: Color = Color(0, 0, 0, 0.6)) -> void:
		super._draw_centered_text(canvas, text, y, rect, size, color, font, shadow)
		if font == BODY_FONT:
			font = _body_font()
		while size > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > rect.size.x * 0.90:
			size -= 1
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
		var max_x := header_title_right if text == LS.translate_text("수호령 강화") else 760.5
		rows.append({"text": text, "width": width, "limit": rect.size.x, "x": rect.get_center().x - width * 0.5, "y": y, "max_x": max_x})
	func _draw_text_segment(canvas: CanvasItem, text: String, pos: Vector2, size: int, color: Color) -> void:
		super._draw_text_segment(canvas, text, pos, size, color)
		rows.append({"text": text, "width": _body_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x, "limit": 320.0, "x": pos.x, "y": pos.y})


class RecordedServe:
	extends "res://scripts/hud/serve_wait_indicator_renderer.gd"
	var rows: Array[Dictionary] = []
	func _draw_text_centered(canvas: CanvasItem, center: Vector2, text: String, size: int, color: Color, shadow: float = 1.0, font: Font = null) -> Rect2:
		var result := super._draw_text_centered(canvas, center, text, size, color, shadow, font)
		rows.append({"text": LS.translate_text(text), "width": result.size.x, "limit": 664.0, "x": result.position.x, "y": result.get_center().y})
		return result


class Canvas:
	extends Node2D
	var entry: Dictionary = {}
	var settlement := RecordedSettlement.new()
	var enhance := RecordedEnhance.new()
	var serve := RecordedServe.new()
	var acquire := ACQUIRE.new()
	var discard := DISCARD.new()
	var score := SCORE.new()
	var rows: Array[Dictionary] = []
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, VIEW), Color("161823"))
		rows.clear()
		settlement.rows.clear()
		enhance.rows.clear()
		serve.rows.clear()
		match str(entry.get("kind", "")):
			"glyphs":
				var font: Font = ACQUIRE.TITLE_FONT if bool(entry.get("red", false)) else acquire._copy_font()
				var characters: Array = entry["characters"]
				for index in range(characters.size()):
					var origin := Vector2(20 + (index % 20) * 36, 20 + int(index / 20) * 36)
					draw_string(font, origin + Vector2(2, 26), str(characters[index]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)
			"settlement":
				settlement.active = true
				settlement.settlement_snapshot = entry["snapshot"]
				settlement.draw(self, null, null, VIEW)
				rows = settlement.rows.duplicate(true)
			"acquire":
				acquire._draw_title(self, VIEW, 1.0)
				acquire._draw_dismiss_hint(self, VIEW, 1.0)
				for text: String in [acquire._title_text, LS.translate_text(ACQUIRE.SUBTITLE_TEXT), LS.translate_text("클릭하여 계속")]:
					var preferred := 54 if text == acquire._title_text else 24
					var size := acquire._fit_copy_size(text, preferred, VIEW.x * 0.88)
					var width := acquire._copy_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x
					rows.append({"text": text, "width": width, "limit": 690.0, "x": (VIEW.x - width) * 0.5, "y": 600.0})
			"enhance":
				var panel := enhance._build_panel_rect(VIEW)
				enhance._draw_backdrop(self, VIEW, panel, 0.72, 1.0)
				enhance._draw_copy(self, panel, entry["snapshot"])
				rows = enhance.rows.duplicate(true)
			"discard":
				discard.draw(self, ThemeDB.fallback_font, Rect2(Vector2.ZERO, VIEW), VIEW)
			"serve":
				serve._draw_player_serve(self, 760, 750, float(entry.get("timer", 0.0)), serve._get_serve_label(true, {}), Color.GREEN)
				serve._draw_boss_serve(self, 760, float(entry.get("timer", 0.0)), 1.0, serve._get_serve_label(false, {"current_stage": 4}), Color.RED)
				rows = serve.rows.duplicate(true)
			"restart":
				serve._draw_round_restart_notice(self, 760, 750, {"round_restart_notice_timer": 0.5, "round_restart_notice_duration": 1.0})
				rows = serve.rows.duplicate(true)
			"score":
				score._draw_reward_caption(self, Vector2(380, 375), 420, 1.0)
				rows.append({"text": LS.translate_text("무혼 획득!"), "width": 0.0, "limit": 660.0, "x": 380.0, "y": 375.0})


func _init() -> void:
	root.unfocusable = true
	call_deferred("_run")


func _run() -> void:
	var locale := OS.get_environment("BATTLE_UI_LOCALIZATION_QA_LOCALE")
	var output := OS.get_environment("BATTLE_UI_LOCALIZATION_QA_OUTPUT_DIR")
	if locale not in LS.SUPPORTED_LANGUAGES or output.is_empty() or RenderingServer.get_rendering_device() == null:
		push_error("Locale, unique output directory and Vulkan required")
		quit(1)
		return
	LS.set_test_locale_override(locale)
	root.size = Vector2i(1280, 800)
	var viewport := SubViewport.new()
	viewport.size = RESOLUTION
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := Canvas.new()
	canvas.scale = Vector2.ONE * float(RESOLUTION.y) / VIEW.y
	canvas.position.x = (float(RESOLUTION.x) - VIEW.x * canvas.scale.x) * 0.5
	viewport.add_child(canvas)
	var entries: Array[Dictionary] = _entries()
	var results: Dictionary = {}
	var failures: Array[String] = []
	for entry: Dictionary in entries:
		canvas.entry = entry
		var lobby: Control = null
		if entry["kind"] == "online":
			lobby = LOBBY.instantiate()
			lobby.set_anchors_preset(Control.PRESET_TOP_LEFT)
			lobby.size = VIEW
			canvas.add_child(lobby)
			if bool(entry.get("error", false)):
				lobby.address_input.text = "invalid"
				lobby._on_join_pressed()
		if entry["kind"] == "acquire":
			canvas.acquire._sync_assets_for_pet(str(entry["pet_id"]))
		if entry["kind"] == "discard":
			canvas.discard.open(str(entry["title"]), {"item_id": "transcendent_crown"})
		canvas.queue_redraw()
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var rows: Array = canvas.rows.duplicate(true)
		if lobby != null:
			_lobby_rows(lobby, lobby, rows)
		var issues: Array[String] = []
		var missing_glyphs: Array[String] = []
		if entry["kind"] == "glyphs":
			missing_glyphs = _missing_glyphs(viewport.get_texture().get_image(), entry["characters"], canvas.position, canvas.scale.x)
			if bool(entry.get("red", false)):
				if missing_glyphs.is_empty():
					issues.append("legacy blank-glyph RED was not detected")
			elif not missing_glyphs.is_empty():
				issues.append("blank glyphs: " + "".join(missing_glyphs))
		if entry["kind"] == "discard":
			if canvas.discard.handle_mouse_button(canvas.discard._confirm_rect.get_center(), MOUSE_BUTTON_LEFT) != &"confirmed" or canvas.discard.handle_mouse_button(canvas.discard._cancel_rect.get_center(), MOUSE_BUTTON_LEFT) != &"cancelled" or canvas.discard.handle_mouse_button(Vector2.ZERO, MOUSE_BUTTON_LEFT) != &"cancelled" or canvas.discard.handle_mouse_button(canvas.discard._confirm_rect.get_center(), MOUSE_BUTTON_RIGHT) != &"":
				issues.append("discard input hit regions changed")
		var rendered := ""
		for row: Dictionary in rows:
			var text := str(row["text"])
			rendered += text.replace(" ", "").replace("\n", "")
			if locale != "ko" and _hangul(text):
				issues.append("untranslated: " + text)
			if float(row["width"]) > float(row["limit"]) + 0.5 or float(row["x"]) < -0.5 or float(row["x"]) + float(row["width"]) > float(row.get("max_x", 760.5)) or float(row["y"]) > float(row.get("max_y", 750.5)):
				issues.append("overflow: " + text)
		for expected: String in entry.get("expected", []):
			if not rendered.contains(expected.replace(" ", "").replace("\n", "")):
				issues.append("missing: " + expected)
		var id := str(entry["id"])
		results[id] = {"rows": rows, "issues": issues, "missing_glyphs": missing_glyphs}
		if not issues.is_empty():
			failures.append(id)
		if bool(entry.get("capture", false)):
			viewport.get_texture().get_image().save_png(output.path_join(locale + "_" + id + ".png"))
		if lobby != null:
			lobby.queue_free()
			await process_frame
	var file := FileAccess.open(output.path_join(locale + "_layouts.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify({"locale": locale, "cases": results, "failures": failures}, "\t"))
	file.close()
	LS.set_test_locale_override("")
	if not failures.is_empty():
		push_error("battle_ui_localization_visual_qa: failed %d/%d: %s" % [failures.size(), entries.size(), str(failures.slice(0, 8))])
		quit(1)
		return
	print("battle_ui_localization_visual_qa: ok cases=%d resolution=2020x1246" % entries.size())
	quit(0)


func _entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = [
		{"id": "online", "kind": "online", "capture": true},
		{"id": "online_error", "kind": "online", "error": true, "capture": true},
		{"id": "serve_manual", "kind": "serve", "timer": 0.0, "capture": true},
		{"id": "serve_countdown", "kind": "serve", "timer": 1.5, "capture": false},
		{"id": "serve_auto", "kind": "serve", "timer": 3.0, "capture": false},
		# The new deuce-entry announcement is a separate unlanded gameplay/art slice.
		# Exercise the existing restart surface in this fixed-HEAD localization probe.
		{"id": "restart", "kind": "restart", "capture": true},
		{"id": "score_reward", "kind": "score", "capture": true},
	]
	var settlement := RecordedSettlement.new()
	var active := ACTIVE.new()
	var mythic := MYTHIC.new()
	var active_names: Array[String] = []
	for id: String in ACTIVE.FIELD_SPAWN_ORDER:
		active_names.append(str(active.get_display_name(id)))
	active_names.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	active_names.resize(5)
	var passive_names: Array[String] = []
	for id: String in MYTHIC.FIELD_SPAWN_ORDER:
		passive_names.append(str(mythic.get_display_name(id)))
	passive_names.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	passive_names.resize(5)
	var perk_names: Array[String] = []
	var all: Dictionary = PERKS.new().get_all_perk_data()
	for id: String in all:
		var perk: Dictionary = all[id]
		perk_names.append(str(perk["name"]) + " " + LS.format_mugong_rank(perk, 7))
	perk_names.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	perk_names.resize(5)
	var snapshot := {"gold": {"total": 19134, "plaza": 12345, "runtime": 6789}, "score": {"player": 5, "boss": 7}, "stage": settlement._build_stage_snapshot(6), "active_items": active_names, "passive_items": passive_names, "perks": perk_names}
	entries.append({"id": "settlement", "kind": "settlement", "snapshot": snapshot, "expected": active_names + passive_names + perk_names, "capture": true})
	entries.append({"id": "discard", "kind": "discard", "title": mythic.get_display_name("transcendent_crown"), "capture": true})
	for pet_id: String in GUARDIANS.get_pet_ids():
		entries.append({"id": "acquire_" + pet_id, "kind": "acquire", "pet_id": pet_id, "capture": pet_id == "maribo"})
	entries.append({"id": "enhance_roll", "kind": "enhance", "snapshot": {"phase": "roll", "roll_progress": 0.5, "result": {}}, "capture": true})
	var details: Array[Dictionary] = [
		{"kind": "stat", "stat_amount": 15, "stat_unit": "seconds", "fallback": true},
		{"kind": "stat", "stat_amount": 10, "stat_unit": "percent", "type": "defense"},
		{"kind": "stat", "stat_amount": 5, "stat_unit": "seconds", "type": "duration"},
	]
	for pet_id: String in GUARDIANS.get_pet_ids():
		for skill: Dictionary in GUARDIANS.get_active_skill_pool(pet_id):
			for kind: String in ["skill_level", "skill_unlock"]:
				details.append({"kind": kind, "skill_display_name": skill["name"], "previous_level": 5, "new_level": 6, "type": "active_skill"})
	for index in range(details.size()):
		var detail: Dictionary = details[index]
		var feedback := OFFER.format_result_feedback({"type": detail.get("type", "duration")}, detail, bool(detail.get("fallback", false)))
		entries.append({"id": "enhance_" + str(index), "kind": "enhance", "snapshot": {"phase": "reaction", "feedback_text": feedback, "result": {"result_detail": detail, "trigger_source_label": OFFER.get_trigger_source_label("absorb")}}, "expected": [feedback], "capture": index in [0, 1, 9]})
	var glyphs: Array[String] = []
	var copy_text := ""
	for source: String in COPY.TEXT:
		copy_text += LS.translate_text(source)
	for pet_id: String in GUARDIANS.get_pet_ids():
		copy_text += LS.translate_text(GUARDIANS.get_display_name(pet_id))
	for entry: Dictionary in entries:
		for expected: String in entry.get("expected", []):
			copy_text += expected
	for index in range(copy_text.length()):
		var character := copy_text.substr(index, 1)
		if copy_text.unicode_at(index) > 32 and not glyphs.has(character):
			glyphs.append(character)
	for start in range(0, glyphs.size(), 360):
		entries.append({"id": "glyphs_" + str(start), "kind": "glyphs", "characters": glyphs.slice(start, start + 360), "capture": true})
	if LS.get_language() == "zh":
		entries.append({"id": "glyph_legacy_red", "kind": "glyphs", "characters": ["丽", "博", "守", "得", "武", "魂"], "red": true, "capture": true})
	return entries


func _missing_glyphs(image: Image, characters: Array, offset: Vector2, scale_factor: float) -> Array[String]:
	var missing: Array[String] = []
	for index in range(characters.size()):
		var origin := offset + Vector2(20 + (index % 20) * 36, 20 + int(index / 20) * 36) * scale_factor
		var bright := 0
		for y in range(int(origin.y), int(origin.y + 34 * scale_factor)):
			for x in range(int(origin.x), int(origin.x + 34 * scale_factor)):
				var color := image.get_pixel(x, y)
				if color.r > 0.6 and color.g > 0.6 and color.b > 0.6:
					bright += 1
		if bright < 2:
			missing.append(str(characters[index]))
	return missing


func _lobby_rows(node: Node, lobby: Control, rows: Array) -> void:
	if node is Label or node is Button:
		var control := node as Control
		var local_pos := lobby.get_global_transform().affine_inverse() * control.global_position
		rows.append({"text": str(control.get("text")), "x": local_pos.x, "y": local_pos.y + control.size.y, "width": control.size.x, "limit": 760.0})
	for child in node.get_children():
		_lobby_rows(child, lobby, rows)


func _hangul(text: String) -> bool:
	for index in range(text.length()):
		if text.unicode_at(index) >= 0xAC00 and text.unicode_at(index) <= 0xD7A3:
			return true
	return false
