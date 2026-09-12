extends SceneTree

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const Renderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const StartState := preload("res://scripts/tower_ascent/tower_start_card_state.gd")
const RewardState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const StartText := preload("res://scripts/tower_ascent/tower_start_card_localization.gd")
const RewardText := preload("res://scripts/tower_ascent/tower_reward_pick_localization.gd")
const Overflow := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const Flags := preload("res://scripts/characters/perk_conversion_flags.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const SIZE := Vector2(2020, 1246)
# MC-D 이후 캡처는 별도 폴더에 남긴다(MC-A~C 증거 폴더를 덮어쓰지 않는다).
const OUTPUT := "res://../docs/qa_evidence/mugong_card_hover_swap_20260912"

class CaptureCanvas:
	extends Node2D
	var renderer := Renderer.new()
	var icons := Icons.new()
	var catalog := Catalog.new()
	var runtime := RuntimeState.new()
	var model: Dictionary = {}
	var snapshot: Dictionary = {}
	var mode := "start"
	var mouse := Vector2(-1, -1)
	var draw_count := 0

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.045, 0.055, 0.075))
		if mode == "start":
			renderer.draw_tower_start_card(self, model, runtime, catalog, icons, SIZE, snapshot, mouse)
		else:
			renderer.draw_tower_reward_pick(self, model, runtime, catalog, icons, SIZE, snapshot, mouse)
		draw_count += 1

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("MC captures require a real window and Vulkan device")
		quit(1)
		return
	root.size = Vector2i(SIZE)
	var priority_gate := OS.get_environment("MC_CAPTURE_PRIORITY_GATE")
	assert(not priority_gate.is_empty())
	for _frame in 3:
		await process_frame
	var ready := FileAccess.open(priority_gate + ".ready", FileAccess.WRITE)
	ready.store_string(str(OS.get_process_id()))
	ready.close()
	var priority_deadline := Time.get_ticks_msec() + 15000
	while not FileAccess.file_exists(priority_gate) and Time.get_ticks_msec() < priority_deadline:
		await process_frame
	var priority_receipt: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(priority_gate))
	assert(int(priority_receipt["pid"]) == OS.get_process_id() and str(priority_receipt["priority"]) == "BelowNormal")
	LanguageSettings.set_test_locale_override("ko")
	Flags.debug_set_enabled(true)
	var canvas := CaptureCanvas.new()
	canvas.renderer.prewarm_assets()
	for perk_id: String in ["four_poisons", "dark_blade", "pistol_enhance", "dash_spirit", "item_recycle", "gold_digger"]:
		canvas.icons.prewarm_settlement_icon(perk_id)
	canvas.runtime.runtime_skill_levels = {"item_recycle": 1, "gold_digger": 2, "dash_spirit": 1}
	canvas.snapshot = canvas.runtime.get_snapshot()
	var output_dir := ProjectSettings.globalize_path(OUTPUT)
	DirAccess.make_dir_recursive_absolute(output_dir)
	var captures: Array = []
	for capture_index in 4:
		var ids: Array = ["four_poisons", "dark_blade", "pistol_enhance"] if capture_index == 0 else ["dash_spirit", "item_recycle", "gold_digger"]
		var choices: Array[Dictionary] = []
		for perk_id: String in ids:
			var choice := canvas.catalog.get_perk_data(perk_id)
			choice["next_level"] = 2
			choice["level"] = 2
			choice["description"] = Overflow.resolve_stats_text(perk_id, choice["descriptions"], 2)
			choice["enabled"] = true
			choice["start_card_kind" if capture_index == 0 else "reward_pick_kind"] = "mugong"
			choice["reward_pick_enabled"] = true
			choices.append(choice)
		canvas.mode = "start" if capture_index == 0 else "reward"
		canvas.mouse = Vector2(-1, -1)
		var rects: Array = []
		var layout: Dictionary = {}
		var continue_rect := Rect2()
		if capture_index == 0:
			var state := StartState.new()
			state._card_choices = choices
			state._elapsed_sec = 1.0
			layout = state._build_layout(SIZE)
			rects = state.get_card_rects(SIZE)
		else:
			var state := RewardState.new()
			state.choices = choices
			state.animation_time = 1.0
			layout = state._build_reward_layout(SIZE)
			rects = state.get_card_rects(SIZE)
			continue_rect = state.get_continue_rect(SIZE)
		canvas.model = {
			"choices": choices, "card_rects": rects, "layout": layout, "animation_time": 1.0,
			"selected_index": 1, "title": StartText.text("title") if capture_index == 0 else RewardText.text("title"),
			"status_text": StartText.text("instruction") if capture_index == 0 else RewardText.text("hint"),
			"continue_rect": continue_rect, "continue_text": RewardText.text("continue"),
			"balance_text": "11", "continue_enabled": true,
		}
		if capture_index == 2:
			canvas.mouse = (rects[1] as Rect2).get_center()
		if capture_index == 3:
			var interaction := canvas.renderer.build_tower_reward_status_interaction_model(canvas.runtime, canvas.catalog, canvas.snapshot, layout["panel_rect"], {}, true)
			canvas.model["status_interaction_model"] = interaction
			for cell: Dictionary in interaction["cells"]:
				if str(cell["canonical_id"]) == "item_recycle":
					canvas.mouse = (cell["rect"] as Rect2).get_center()
		if not canvas.is_inside_tree():
			root.add_child(canvas)
		canvas.queue_redraw()
		for _frame in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var captured := root.get_texture().get_image()
		var filename: String = ["01_start_cards.png", "02_reward_cards_rest.png", "03_reward_card_hover_swap.png", "04_upgrade_band_fine_print.png"][capture_index]
		assert(captured.get_size() == Vector2i(SIZE))
		assert(captured.save_png(output_dir.path_join(filename)) == OK)
		var receipt: Dictionary = canvas.renderer._last_perk_tooltip_copy_rows
		var hover_receipt: Dictionary = {}
		if capture_index == 3:
			assert(int(receipt.get("fine_print_appended_line_count", 0)) > 0)
			assert(int(receipt["drawn_line_count"]) == int(receipt["appended_line_count"]))
		if capture_index == 2:
			# MC-D: 카드 1 위의 마우스는 그 카드의 설명 영역을 능력치(성급 행 + fine_print)로
			# 바꾼다. 떠 있는 패널은 없다(상태 툴팁 영수증이 비어 있다).
			assert(int(canvas.renderer._last_card_desc_hovered_index) == 1)
			assert(receipt.is_empty())
			hover_receipt = (canvas.renderer._card_desc_cache[1] as Dictionary).get("hover", {})
			assert(bool(hover_receipt["swaps"]))
			assert(int(hover_receipt["rank_row_count"]) == int(choices[1]["max_level"]))
			assert(bool(hover_receipt["fits_height"]) and int(hover_receipt["discarded_line_count"]) == 0)
		elif capture_index == 1:
			assert(int(canvas.renderer._last_card_desc_hovered_index) == -1)
		captures.append({"file": filename, "size": captured.get_size(), "draw_count": canvas.draw_count, "mouse": canvas.mouse, "copy_rows": receipt.duplicate(true), "hover_variant": hover_receipt.duplicate(true), "hovered_card_index": canvas.renderer._last_card_desc_hovered_index, "card_rects": rects})
	var receipt_file := FileAccess.open(output_dir.path_join("capture_receipt.json"), FileAccess.WRITE)
	receipt_file.store_string(JSON.stringify({"renderer": RenderingServer.get_video_adapter_name(), "backend": "Vulkan", "priority": priority_receipt, "captures": captures}, "  "))
	receipt_file.close()
	canvas.queue_free()
	await process_frame
	Flags.debug_set_enabled(false)
	LanguageSettings.set_test_locale_override("")
	ProjectResourceLoader.clear_caches()
	print("mugong_card_copy_visual_qa: captures=4 resolution=2020x1246 Vulkan ok")
	quit(0)
