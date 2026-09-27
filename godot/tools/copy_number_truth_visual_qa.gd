extends SceneTree

const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const Smasher := preload("res://scripts/characters/smasher_skill_config.gd")
const Viper := preload("res://scripts/characters/viper_skill_config.gd")
const Commando := preload("res://scripts/characters/commando_skill_config.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const Cards := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const StartState := preload("res://scripts/tower_ascent/tower_start_card_state.gd")
const Flags := preload("res://scripts/characters/perk_conversion_flags.gd")
const ProjectLoader := preload("res://scripts/resources/project_resource_loader.gd")
const FirearmTooltip := preload("res://scripts/hud/commando_firearm_tooltip_renderer.gd")
const SIZE := Vector2(2020, 1246)


class CaptureCanvas:
	extends Node2D
	var tooltip := Tooltip.new()
	var runtime := RuntimeState.new()
	var cards := Cards.new()
	var icons := Icons.new()
	var catalog := Catalog.new()
	var firearm := FirearmTooltip.new()
	var entries: Array[Dictionary] = []
	var model: Dictionary = {}
	var snapshot: Dictionary = {}
	var mouse := Vector2(-1, -1)
	var mode := "skills"
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.035, 0.045, 0.065))
		if mode == "cards":
			cards.draw_tower_start_card(self, model, runtime, catalog, icons, SIZE, snapshot, mouse)
			return
		if mode == "firearms":
			for index in entries.size():
				var entry: Dictionary = entries[index]
				var panel := {"current_weapon_id": entry.id, "title": entry.title, "rect": Rect2(10 + 330 * index, 300, 1, 1), "weapon": {"ammo_max": entry.ammo, "permanent": true}}
				firearm.draw(self, firearm.build_tooltip_state(panel, SIZE, 1.0, {"skill_config_snapshot": Commando.new().get_snapshot()}))
			return
		for index in entries.size():
			var entry: Dictionary = entries[index]
			var context := {"view_size": SIZE, "game_offset": Vector2(20 + (index % 6) * 330, 0), "mouse_pos": Vector2(0, 290 + int(index / 6.0) * 590), "scale_factor": 1.0, "runtime_perk_state": runtime, "selected_character_type": entry.character}
			tooltip._draw_tooltip(self, context, entry.data)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	assert(not DisplayServer.get_name().to_lower().contains("headless") and RenderingServer.get_rendering_device() != null)
	root.size = Vector2i(SIZE)
	var gate := OS.get_environment("COPY_NUMBER_CAPTURE_PRIORITY_GATE")
	assert(not gate.is_empty())
	for _frame in 3:
		await process_frame
	var ready := FileAccess.open(gate + ".ready", FileAccess.WRITE)
	ready.store_string(str(OS.get_process_id()))
	ready.close()
	var deadline := Time.get_ticks_msec() + 15000
	while not FileAccess.file_exists(gate) and Time.get_ticks_msec() < deadline:
		await process_frame
	var priority: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(gate))
	assert(int(priority.pid) == OS.get_process_id() and str(priority.priority) == "BelowNormal")
	var output := OS.get_environment("COPY_NUMBER_CAPTURE_ROOT")
	assert(not output.is_empty())
	DirAccess.make_dir_recursive_absolute(output)
	Flags.debug_set_enabled(true)
	var canvas := CaptureCanvas.new()
	canvas.cards.prewarm_assets()
	for id: String in ["combo_amplifier_chip", "kick_enhance", "dark_blade", "downtown_treasure_map", "gold_digger"]:
		canvas.icons.prewarm_settlement_icon(id)
	root.add_child(canvas)
	var captures: Array[Dictionary] = []
	for lang: String in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		Language.set_test_locale_override(lang)
		for level: int in [3, 7]:
			canvas.runtime.runtime_skill_levels = {"combo_amplifier_chip": level, "blade_amp": level, "kick_enhance": level, "four_poisons": level}
			canvas.entries.clear()
			var smasher := Smasher.new()
			var viper := Viper.new()
			var commando := Commando.new()
			for id: String in ["drive", "power_smashing"]:
				canvas.entries.append({"character": "smasher", "data": smasher.get_skill_data(id)})
			for id: String in ["dark_blade", "core_flip", "nerve_strike", "ricochet_slash"]:
				canvas.entries.append({"character": "viper", "data": viper.get_skill_data(id)})
			for id: String in ["bazooka", "net_gun", "bowling_trap", "suicide_drone"]:
				canvas.entries.append({"character": "commando", "data": commando.get_skill_data(id)})
			for id: String in ["shield_kiting", "smasher_wheel"]:
				canvas.entries.append({"character": "smasher", "data": smasher.get_skill_data(id)})
			await _capture(canvas, output, "%s_level%d.png" % [lang, level], captures)
	canvas.mode = "cards"
	canvas.runtime.runtime_skill_levels.clear()
	canvas.snapshot = canvas.runtime.get_snapshot()
	for lang: String in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		Language.set_test_locale_override(lang)
		await _capture_cards(canvas, output, lang, captures)
		await _capture_cards(canvas, output, lang + "_treasure", captures, "downtown_treasure_map", [2])
		await _capture_cards(canvas, output, lang + "_gold", captures, "gold_digger", [2])
	Language.set_test_locale_override("ko")
	canvas.runtime.runtime_skill_levels = {"combo_amplifier_chip": 3, "item_polish": 3}
	canvas.snapshot = canvas.runtime.get_snapshot()
	await _capture_cards(canvas, output, "ko_polish", captures)
	canvas.mode = "firearms"
	for lang: String in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		Language.set_test_locale_override(lang)
		canvas.entries.clear()
		for id: String in ["pistol", "commando_pistol", "bazooka", "net_gun", "bowling_trap", "suicide_drone"]:
			var data := Commando.new().get_skill_data(id)
			canvas.entries.append({"id": id, "title": data.get("korean", "단총통"), "ammo": 5 if id == "pistol" else 12})
		await _capture(canvas, output, "%s_firearms.png" % lang, captures)
	var receipt := FileAccess.open(output.path_join("capture_receipt.json"), FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"backend": "Vulkan", "adapter": RenderingServer.get_video_adapter_name(), "priority": priority, "captures": captures}, "\t"))
	receipt.close()
	canvas.queue_free()
	await process_frame
	Flags.debug_set_enabled(false)
	Language.set_test_locale_override("")
	ProjectLoader.clear_caches()
	print("copy_number_truth_visual_qa: captures=59 resolution=2020x1246 Vulkan ok")
	quit(0)


func _capture_cards(canvas: CaptureCanvas, output: String, lang: String, captures: Array[Dictionary], third_id: String = "dark_blade", capture_indices: Array[int] = [0, 1, 2]) -> void:
	var choices: Array[Dictionary] = []
	for id: String in ["combo_amplifier_chip", "kick_enhance", third_id]:
		var choice: Dictionary = canvas.catalog.get_perk_data(id)
		choice["next_level"] = 3 if id != "dark_blade" else 1
		choice["level"] = choice.next_level
		choice["enabled"] = true
		choice["start_card_kind"] = "mugong"
		choices.append(choice)
	var state := StartState.new()
	state._card_choices = choices
	state._elapsed_sec = 1.0
	var rects: Array = state.get_card_rects(SIZE)
	canvas.model = {"choices": choices, "card_rects": rects, "layout": state._build_layout(SIZE), "animation_time": 1.0, "selected_index": 0, "title": "설명 숫자 검증", "status_text": "", "balance_text": "0", "continue_enabled": true}
	for index: int in capture_indices:
		canvas.mouse = (rects[index] as Rect2).get_center()
		await _capture(canvas, output, "%s_card_%d.png" % [lang, index], captures)
		if index < 2 or third_id in ["downtown_treasure_map", "gold_digger"]:
			var cached: Dictionary = canvas.cards._card_desc_cache[index]
			var hover: Dictionary = cached.get("hover", {})
			if index == 2 and third_id == "gold_digger" and Language.get_language() != "ko":
				# Identical translated rank summaries deliberately keep the rest
				# face on hover; no separate hover layout is built for this contract.
				assert(not bool(hover.get("swaps", false)))
				assert(bool(cached.get("fits_height", false)))
				assert(int(cached.get("discarded_line_count", -1)) == 0)
				var body := " ".join(cached.get("body_lines", []))
				assert(body.contains("40%") and body.contains("80%") and body.contains("150%"))
				captures[captures.size() - 1]["gold_summary"] = {"body": body, "fits_height": cached.fits_height, "discarded_line_count": cached.discarded_line_count, "swaps": hover.get("swaps", false)}
			else:
				assert(bool(hover.get("fits_height", false)) and int(hover.get("discarded_line_count", -1)) == 0)


func _capture(canvas: CaptureCanvas, output: String, filename: String, captures: Array[Dictionary]) -> void:
	canvas.queue_redraw()
	for _frame in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	assert(picture.get_size() == Vector2i(SIZE))
	assert(picture.save_png(output.path_join(filename)) == OK)
	captures.append({"file": filename, "size": picture.get_size()})
