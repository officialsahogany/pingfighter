extends SceneTree

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Renderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const ChoiceLayout := preload("res://scripts/characters/runtime_perk_choice_layout.gd")
const Overflow := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const VIEW := Vector2(2020, 1246)
var _failures: Array[String] = []

class TooltipCanvas:
	extends Node2D
	var renderer := Renderer.new()
	var model: Dictionary = {}
	var mouse := Vector2.ZERO
	var painted := false
	func _draw() -> void:
		renderer._draw_hovered_tower_mugong_tooltip(self, model, Vector2(760, 750), mouse)
		painted = true

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	LanguageSettings.set_test_locale_override("ko")
	root.size = Vector2i(2020, 1246)
	var canvas := TooltipCanvas.new()
	root.add_child(canvas)
	await process_frame
	var catalog := Catalog.new()
	var rects: Array = ChoiceLayout.new().get_card_rects(VIEW, 3, 1.0, true)
	var skill := catalog.get_perk_data("item_recycle")
	skill["reward_pick_kind"] = "mugong"
	skill["next_level"] = 2
	canvas.model = {"choices": [skill, skill, skill], "card_rects": rects}
	canvas.mouse = (rects[1] as Rect2).get_center()
	canvas.queue_redraw()
	for _frame in 4:
		await process_frame
	_expect(canvas.painted, "production tooltip draw must execute")
	var state: Dictionary = canvas.renderer._last_tower_mugong_tooltip_state
	_verify_state(state, rects, "reward")
	_expect(state.get("view_size", Vector2.ZERO) == VIEW, "GRT-044 live viewport must replace supplied fallback")
	var receipt: Dictionary = canvas.renderer._last_perk_tooltip_copy_rows
	_expect(int(receipt.get("fine_print_appended_line_count", 0)) > 0, "card tooltip must append fine_print")
	_expect(int(receipt.get("drawn_line_count", -1)) == int(receipt.get("appended_line_count", -2)), "actual draw must consume all appended body rows")
	var ranks: Array = state.get("rank_entries", [])
	_expect(ranks.size() == int(skill["max_level"]), "all authored ranks must appear")
	var highlighted := 0
	for row: Dictionary in ranks:
		if bool(row["offered"]):
			highlighted += 1
			_expect(int(row["rank"]) == 2, "only offered rank must be highlighted")
	_expect(highlighted == 1, "exactly one offered rank must be highlighted")
	var fixtures: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/mugong_card_copy_20260912.json"))
	var checked := 0
	for fixture: Dictionary in fixtures:
		if not bool(fixture["accepted"]):
			continue
		var choice := catalog.get_perk_data(str(fixture["id"]))
		if choice.is_empty():
			continue
		choice["start_card_kind"] = "mugong"
		choice["next_level"] = 1
		for index in 3:
			var model := {"choices": [choice, choice, choice], "card_rects": rects}
			var candidate: Dictionary = canvas.renderer.build_tower_mugong_tooltip_state(canvas, model, Vector2(760, 750), (rects[index] as Rect2).get_center())
			if str(choice.get("tree", "")) == "fusion" or bool(choice.get("is_skill_manual", false)) or bool(choice.get("is_instant", false)) or bool(choice.get("is_gold_conversion", false)):
				_expect(candidate.is_empty(), "fusion/manual must remain excluded")
				continue
			_verify_state(candidate, rects, str(fixture["id"]))
			if not candidate.is_empty():
				var expected := int(choice["max_level"]) if canvas.renderer._is_scaling_perk_choice(choice) and str(choice.get("rank_tag", "")).is_empty() and not bool(choice.get("is_weapon_unlock", false)) else 0
				_expect(int(candidate["rank_row_count"]) == expected, "all authored ranks or left-only contract: " + str(fixture["id"]))
		checked += 1
	var overflow_choice := skill.duplicate(true)
	var offered := int(skill["max_level"]) + 2
	overflow_choice["next_level"] = offered
	var overflow_rows: Array = canvas.renderer._perk_card_rank_entries(overflow_choice)
	_expect(overflow_rows.size() == offered, "offered overflow ranks must extend the panel")
	_expect(str(overflow_rows.back()["text"]).ends_with(Overflow.resolve_stats_text(str(skill["id"]), skill["descriptions"], offered)), "overflow must use production generator")
	for kind: String in ["chosik", "vision", "fusion", "refresh", "gold", "ember"]:
		var excluded := skill.duplicate(true)
		excluded["reward_pick_kind"] = kind
		canvas.model["choices"] = [excluded, excluded, excluded]
		_expect(canvas.renderer.build_tower_mugong_tooltip_state(canvas, canvas.model, VIEW, canvas.mouse).is_empty(), "negative route must remain empty: " + kind)
	for flag: String in ["is_instant", "is_gold_conversion", "is_skill_manual", "reward_pick_spent", "reward_pick_absorbing", "start_card_absorbing"]:
		var excluded := skill.duplicate(true)
		excluded[flag] = true
		canvas.model["choices"] = [excluded, excluded, excluded]
		_expect(canvas.renderer.build_tower_mugong_tooltip_state(canvas, canvas.model, VIEW, canvas.mouse).is_empty(), "negative flag must remain empty: " + flag)
	canvas.queue_redraw()
	for _frame in 3:
		await process_frame
	_expect(canvas.renderer._last_tower_mugong_tooltip_state.is_empty(), "negative draw must clear previously visible state")
	var source := FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_overlay_renderer.gd")
	for boundary: String in ["func draw_tower_start_card(", "func draw_tower_reward_pick("]:
		var begin := source.find(boundary)
		var end := source.find("\nfunc ", begin + 5)
		_expect(source.substr(begin, end - begin).contains("_draw_hovered_tower_mugong_tooltip("), "production draw must route Mugong hover: " + boundary)
	canvas.queue_free()
	await process_frame
	LanguageSettings.set_test_locale_override("")
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("tower_card_mugong_tooltip_smoke: ok checked=%d viewport=2020x1246" % checked)
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)

func _verify_state(state: Dictionary, cards: Array, label: String) -> void:
	_expect(not state.is_empty(), label + " must resolve an existing-owner tooltip")
	if state.is_empty():
		return
	var rect: Rect2 = state["tooltip_rect"]
	_expect(Rect2(Vector2.ZERO, VIEW).encloses(rect), label + " tooltip must stay inside viewport")
	for card: Rect2 in cards:
		_expect(not rect.intersects(card), label + " tooltip must not cover any choice card")
	var rows: Array = state["right_rows"]
	for rank: Dictionary in state["rank_entries"]:
		var reconstructed := ""
		for row: Dictionary in rows:
			if int(row["rank"]) == int(rank["rank"]):
				reconstructed += str(row["text"]).replace(" ", "")
		_expect(reconstructed == str(rank["text"]).replace(" ", ""), label + " rank text must wrap without discarded characters")

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
