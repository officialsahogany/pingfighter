extends "res://tools/tower_reward_pick_visual_qa.gd"

const Scoreboard := preload("res://scripts/hud/scoreboard_renderer.gd")
const CorePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const ResourceLoaderOwner := preload("res://scripts/resources/project_resource_loader.gd")
const ChoiceLayout := preload("res://scripts/characters/runtime_perk_choice_layout.gd")
const ActiveLayout := preload("res://scripts/hud/active_item_hud_layout.gd")
const ActiveRenderer := preload("res://scripts/hud/active_item_hud_renderer.gd")
const CharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const RewardPanel := preload("res://scripts/ui/fb24_reward_panel_drawer.gd")
const OUTPUT := "res://../docs/art_candidates/victory_reward_polish_20260913/qa"
var failures: Array[String] = []
var receipts: Array[Dictionary] = []

class CounterTextSpy:
	extends "res://scripts/hud/runtime_perk_overlay_text_renderer.gd"
	var counter_calls: Array[String] = []
	func _draw_text_right(canvas: CanvasItem, text: String, right_baseline: Vector2, font_size: int, color: Color) -> void:
		counter_calls.append(text)
		super._draw_text_right(canvas, text, right_baseline, font_size, color)

class CounterSpy:
	extends "res://scripts/hud/runtime_perk_overlay_renderer.gd"
	var counter_text := CounterTextSpy.new()
	var counter_calls: Array[String]:
		get:
			return counter_text.counter_calls
	func _init() -> void:
		# Counters now submit through the status module to its text dependency.
		_status_panel._text = counter_text


class PolishCanvas:
	extends Node2D
	var reward: Object
	var scoreboard: Object
	var renderer: Object
	var runtime: Object
	var catalog: Object
	var view: Vector2
	var game: Dictionary
	var stakes: Dictionary
	var active_layout: Dictionary
	var active_renderer := ActiveRenderer.new()
	var legacy := false
	var panel: Rect2
	func _draw() -> void:
		if legacy:
			renderer._draw_status_panel(self, runtime, runtime.get_snapshot(), catalog, panel, null, view)
			return
		scoreboard.prepare_top_bar_layout(game.game_offset, game.game_size, 760.0, stakes, true)
		reward.draw(self, view)
		# Same late submission order as BattleSceneDrawer's opaque reward surface.
		scoreboard.draw_top_mini_immediate(self, game.game_offset, game.game_size, 760.0, 7, 3, false, 0.0, 1.0, 0.0, 1.0, stakes)
		active_renderer.draw_slots(self, active_layout, [], 0, null, null)


func _run() -> void:
	await _run_checks(true)
	if failures.is_empty():
		print("victory_reward_polish_visual_qa: ok")
	quit(0 if failures.is_empty() else 1)


func _run_checks(pixels: bool) -> void:
	var phase := OS.get_environment("VICTORY_POLISH_PHASE")
	var before := phase == "before"
	if not before:
		phase = "after"
	if pixels:
		check(RenderingServer.get_rendering_device() != null, "Vulkan rendering device required")
	LanguageSettings.set_test_locale_override("ko")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var output_override := OS.get_environment("VICTORY_POLISH_OUTPUT")
	var output := ProjectSettings.globalize_path(OUTPUT if output_override.is_empty() else output_override)
	DirAccess.make_dir_recursive_absolute(output)
	for path: String in [CorePaths.TOP_BAR_CHROME_TEXTURE_PATH,
		CorePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		CorePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		CorePaths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH]:
		ResourceLoaderOwner.load_texture(path)
	var renderer_script: Script = load("res://.godot/victory_polish_baseline/runtime_perk_overlay_renderer.gd" if before else "res://scripts/hud/runtime_perk_overlay_renderer.gd")
	var state_script: Script = load("res://.godot/victory_polish_baseline/tower_reward_pick_state.gd" if before else "res://scripts/tower_ascent/tower_reward_pick_state.gd")
	for dimensions: Vector2i in [Vector2i(760, 750), Vector2i(2020, 1246), Vector2i(2728, 1663)]:
		for character: String in ["smasher", "viper"]:
			var view := Vector2(dimensions)
			root.size = dimensions
			var viewport := SubViewport.new()
			viewport.size = dimensions
			viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(viewport)
			var preview := TextureRect.new()
			preview.texture = viewport.get_texture()
			preview.size = view
			root.add_child(preview)
			var flow := CaptureFlowOwner.new()
			var renderer: Object = renderer_script.new() if before else CounterSpy.new()
			var runtime := CaptureRuntimeState.new()
			var owner := CaptureOwner.new()
			owner.selected_character_type = character
			var catalog := RuntimePerkCatalog.new()
			var scoreboard := Scoreboard.new()
			var registry := CaptureRegistry.new()
			registry.instances = {"tower_ascent_flow_owner": flow, "runtime_perk_state": runtime,
				"runtime_perk_catalog": catalog, "runtime_perk_overlay_renderer": renderer,
				"runtime_perk_icon_renderer": RuntimePerkIconRenderer.new(), "scoreboard_renderer": scoreboard,
				"player_character_runtime": CharacterRuntime.new()}
			var builder := CaptureOfferBuilder.new()
			builder.offer = {"accepted": true, "boss_slot_id": "floor_01_dalji", "choices": _build_full_slot_choices()}
			runtime.runtime_skill_levels = _full_slot_levels()
			var reward: Object = state_script.new()
			reward.set("_offer_builder", builder)
			check(reward.start(owner, registry, Callable()), "production reward start")
			reward.call("_purchase", 2)
			reward.selected_index = 0
			reward.update(1.0)
			var sheet := PolishCanvas.new()
			sheet.reward = reward
			sheet.scoreboard = scoreboard
			sheet.renderer = renderer
			sheet.runtime = runtime
			sheet.catalog = catalog
			sheet.view = view
			sheet.game = BattleViewLayout.new().build_game_layout(view, 760.0, 750.0)
			sheet.stakes = {"ember_mode": true, "ember_row": {"rules_active": true, "player_current": 3, "boss_current": 0, "player_max": 7, "boss_max": 7}}
			sheet.active_layout = ActiveLayout.new().build_layout(view, sheet.game.game_offset, sheet.game.game_size, 760.0, 0, 2)
			viewport.add_child(sheet)
			for frame in range(4):
				sheet.queue_redraw()
				await process_frame
			var model: Dictionary = reward.build_view_model(view)
			var layout: Dictionary = model.layout
			var stats: Rect2 = layout.stats_rect
			var button: Rect2 = model.continue_rect
			var name := "%s_%dx%d_%s" % [phase, dimensions.x, dimensions.y, character]
			var row: Dictionary = {"name": name, "stats_budget": layout.stats_budget, "stats_min": ChoiceLayout.STATS_BAND_MIN_HEIGHT,
				"stats_capacity": RuntimePerkOverlayRenderer.tower_training_stats_visible_capacity(stats) if stats.has_area() else 0,
				"stats_rect": rect_json(stats), "continue_rect": rect_json(button), "board_rect": rect_json(scoreboard.get_top_bar_layout().get("board_rect", Rect2())),
				"active_tray": rect_json(sheet.active_layout.get("main_box_rect", Rect2()))}
			check(model.choices.size() == 4, "four production reward cards")
			check(str(model.choices[2].reward_pick_disabled_reason) == "perk_slot_limit", "full-slot card rejection retained")
			check(not bool(model.choices[2].reward_pick_enabled), "full-slot new perk disabled")
			if not before:
				var receipt: Dictionary = renderer.get_tower_reward_polish_receipt()
				var caption: Rect2 = receipt.title_caption_rect
				row["title_caption_rect"] = rect_json(caption)
				row["title_font_size"] = receipt.font_size
				row["stats_title"] = receipt.get("stats_title", "")
				row["status_counter_text_count"] = receipt.status_counter_text_count
				check(str(model.title) == "전리품 보상", "R1 reward caption copy")
				check(int(receipt.font_size) <= 22, "R1 small caption font")
				check(not caption.intersects(receipt.board_rect), "R1 caption clear of top band")
				for card: Rect2 in receipt.drawn_card_rects:
					check(not caption.intersects(card), "R1 caption clear of lifted cards")
				for acquisition: Dictionary in receipt.acquisition_rows:
					check(not caption.intersects(acquisition.rect), "R1 acquisition copy clear of caption")
				check(int(receipt.status_counter_text_count) == 0, "R2 no reward counter text")
				check(renderer.counter_calls.is_empty(), "R2 actual counter draw calls are absent")
				if stats.has_area():
					check(str(receipt.stats_title) == ("한미량 능력치" if character == "smasher" else "세린 능력치"), "R3 personal stats title")
				check(button.size.x >= 300.0 and button.size.y >= 58.0, "R4 larger continue hit area")
				check(Rect2(Vector2.ZERO, view).encloses(button), "R4 continue inside viewport")
				check(not stats.has_area() or button.position.y >= stats.end.y, "R4 continue below stats")
				check(int(receipt.continue_font_size) == 28, "R4 continue font")
				check(not button.intersects(receipt.status_text_rect), "R4 footer copy clear of continue")
				var baseline_layout := ChoiceLayout.new().build_layout(view, 4, true, state_script.TEMP_REWARD_PICK_PANEL_GAP_PX, 76.0)
				var baseline_top := minf(baseline_layout.hint_pos.y + 5.0, view.y - 34.0 - 42.0)
				var baseline_button := Rect2(Vector2((view.x - 220.0) * 0.5, baseline_top), Vector2(220.0, 42.0))
				var tray: Rect2 = sheet.active_layout.get("main_box_rect", Rect2())
				var overlap := button.intersection(tray).get_area() if button.intersects(tray) else 0.0
				var baseline_overlap := baseline_button.intersection(tray).get_area() if baseline_button.intersects(tray) else 0.0
				check(overlap <= baseline_overlap, "R4 active tray overlap does not grow")
				row["active_tray_overlap_area"] = overlap
				row["baseline_active_tray_overlap_area"] = baseline_overlap
				if dimensions.x == 2020:
					check(float(layout.stats_budget) >= ChoiceLayout.STATS_BAND_MIN_HEIGHT, "R4 LIVE full stats budget")
			if pixels:
				await RenderingServer.frame_post_draw
				var frame_image := viewport.get_texture().get_image()
				check(frame_image.get_size() == dimensions, "exact capture resolution")
				check(frame_image.save_png(output.path_join(name + ".png")) == OK, "save production capture")
				var info_rect := RewardPanel.new().information_rect(layout.panel_rect)
				check(frame_image.get_region(Rect2i(info_rect)).save_png(output.path_join(name + "_information.png")) == OK, "save information well")
			print("VICTORY_POLISH_METRIC " + JSON.stringify(row))
			receipts.append(row)
			if not before:
				var no_band_model := model.duplicate(true)
				no_band_model["top_bar_layout"] = {}
				var no_band: Dictionary = renderer.build_tower_reward_caption(no_band_model, view)
				check(is_equal_approx(no_band.title_caption_rect.get_center().y, layout.title_pos.y), "R1 no-band caption keeps layout anchor")
				var balances: Array = renderer.build_tower_reward_balance_rows(view, no_band.title_caption_rect.get_center(), 1.0, "11")
				var acquisitions: Array = renderer.build_tower_reward_acquisition_rows(view, balances, "획득 +4")
				for acquisition: Dictionary in acquisitions:
					check(not no_band.title_caption_rect.intersects(acquisition.rect), "R1 nonempty acquisition row clear of caption")
				_verify_title_cache(renderer, owner, registry)
				sheet.legacy = true
				sheet.panel = layout.panel_rect
				sheet.queue_redraw()
				await process_frame
				var legacy_receipt: Dictionary = renderer.get("_last_tower_reward_status_badge_draw_receipt")
				check(int(legacy_receipt.status_counter_text_count) > 0, "R2 reverse: legacy counters remain")
				check(renderer.counter_calls.size() == int(legacy_receipt.status_counter_text_count), "R2 legacy receipt matches actual text calls")
			reward.reset()
			registry.instances.clear()
			preview.queue_free()
			viewport.queue_free()
			await process_frame
	if pixels:
		var file := FileAccess.open(output.path_join(phase + "_measurements.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(receipts, "\t"))
		file.close()
	LanguageSettings.set_test_locale_override("")


func _verify_title_cache(renderer: Object, owner: Object, registry: Object) -> void:
	var original: String = owner.selected_character_type
	owner.selected_character_type = "smasher"
	renderer._refresh_reward_stats_title(owner, registry)
	var built: int = renderer.get("_reward_stats_title_build_count")
	renderer._refresh_reward_stats_title(owner, registry)
	check(int(renderer.get("_reward_stats_title_build_count")) == built, "R3 unchanged context does not format again")
	check(str(renderer.get("_reward_stats_title")) == "한미량 능력치", "R3 canonical smasher personal name")
	owner.selected_character_type = "viper"
	renderer._refresh_reward_stats_title(owner, registry)
	check(str(renderer.get("_reward_stats_title")) == "세린 능력치", "R3 same-owner character switch invalidates title")
	for locale: String in ["en", "zh", "ja", "es", "pt-BR", "ru"]:
		LanguageSettings.set_test_locale_override(locale)
		renderer._refresh_reward_stats_title(owner, registry)
		var expected: String = {
			"en": "Serin Stats", "zh": "瑟琳 能力值", "ja": "セリン 能力値",
			"es": "Atributos de Serin", "pt-BR": "Atributos de Serin", "ru": "Характеристики: Serin",
		}[locale]
		check(str(renderer.get("_reward_stats_title")) == expected, "R3 localized personal title " + locale)
	LanguageSettings.set_test_locale_override("ko")
	owner.selected_character_type = original


func rect_json(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]


func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
		push_error("VICTORY_POLISH " + message)
