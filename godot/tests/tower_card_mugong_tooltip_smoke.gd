extends SceneTree

# MC-D (사용자 결정 2026-09-12): 무공 카드 호버는 떠 있는 툴팁 패널이 아니라
# 카드 설명 영역 안에서 본문 ↔ 능력치(성급별 행 + fine_print) 전환이다.
# 봉인:
#  - 실제 보상 픽 draw 경로(TowerRewardPickState.draw → draw_tower_reward_pick)에서
#    마우스가 카드 위면 그 카드만 hover 변형을 그리고, 벗어나면 되돌아간다.
#  - hover 변형은 1성~최대 성급 행 전부(오버플로 제공 성급이면 그 성급까지),
#    제공 성급 행은 통째 강조, 그 아래 fine_print. 예산 안에서 버려진 행 0.
#  - 떠 있는 무공 패널은 그려지지 않는다(상태 툴팁 영수증이 비어 있고, 시작/보상
#    draw 함수 본문에 패널 호출이 없다).
#  - 합일/새로고침/골드/불씨 카드와 흡수 중·소비 카드는 전환하지 않는다.
#  - 승인 표 81장 전수: rest 에 수치 줄 없음, 성급 무공은 hover 행 == max_level.

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Renderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const ChoiceLayout := preload("res://scripts/characters/runtime_perk_choice_layout.gd")
const Overflow := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Loot := preload("res://scripts/core/victory_loot_phase_state.gd")
const VIEW := Vector2(2020, 1246)
var _failures: Array[String] = []


class Factory:
	extends "res://tools/tower_reward_pick_visual_qa.gd"
	func _init() -> void:
		pass


class CaptureCanvas:
	extends Node2D
	var loot: Object
	var painted := false
	func _draw() -> void:
		loot.draw_reward_pick(self, VIEW)
		painted = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	LanguageSettings.set_test_locale_override("ko")
	root.size = Vector2i(2020, 1246)
	var factory := Factory.new()
	var choices: Array[Dictionary] = factory._build_general_choices()
	var fixture: Dictionary = factory._build_z16_capture_fixture(choices, {"megingjord": 1})
	_expect(not fixture.is_empty(), "reward capture fixture must start")
	if fixture.is_empty():
		_finish(factory)
		return
	var renderer: Object = fixture["renderer"]
	var reward_state: Object = fixture["reward_state"]
	var rects: Array = reward_state.get_card_rects(VIEW)
	_expect(rects.size() >= 3, "fixture must lay out at least three cards")
	var canvas := CaptureCanvas.new()
	canvas.loot = Loot.new()
	canvas.loot.active = true
	canvas.loot._reward_pick_state = reward_state
	root.add_child(canvas)

	# 1) 카드 1(유운보, 성급 무공) 위에 마우스 → 그 카드만 hover 변형.
	reward_state.reward_hover_mouse_pos = (rects[1] as Rect2).get_center()
	await _redraw(canvas)
	_expect(canvas.painted, "production reward draw must execute")
	_expect(int(renderer._last_card_desc_hovered_index) == 1, "hovered scaling card must swap to its hover variant (got %d)" % int(renderer._last_card_desc_hovered_index))
	var cache: Array = renderer._card_desc_cache
	_expect(cache.size() == choices.size(), "description cache must hold every card")
	var hovered_entry: Dictionary = cache[1] if cache.size() > 1 else {}
	var hover: Dictionary = hovered_entry.get("hover", {})
	var skill: Dictionary = choices[1]
	_expect(bool(hover.get("swaps", false)), "scaling card must carry a hover variant")
	_expect(int(hover.get("rank_row_count", 0)) == int(skill.get("max_level", 0)), "hover variant must list every authored rank (%d vs %d)" % [int(hover.get("rank_row_count", 0)), int(skill.get("max_level", 0))])
	_expect(bool(hover.get("fits_height", false)) and int(hover.get("discarded_line_count", -1)) == 0, "hover variant must fit the card budget without discarding rows")
	var offered_indices: Array = hover.get("offered_line_indices", [])
	_expect(offered_indices.size() >= 1, "offered rank row must be marked")
	var hover_lines: Array = hover.get("lines", [])
	var offered_text := ""
	for offered_index in offered_indices:
		offered_text += str(hover_lines[int(offered_index)])
	var offered_rank := int(skill.get("next_level", 1))
	_expect(offered_text.begins_with(LanguageSettings.format_mugong_level(offered_rank, int(skill.get("max_level", 1))) + ":"), "offered rank row must start with its rank label: " + offered_text)
	_expect(offered_text.replace(" ", "").ends_with(str(skill.get("description", "")).replace(" ", "")), "offered rank row must carry the offered numeric text")
	_expect((hovered_entry.get("accent_lines", []) as Array).is_empty(), "rest variant must not carry the numeric line")
	_expect(not (hovered_entry.get("body_lines", []) as Array).is_empty(), "rest variant must keep the friendly detail")
	# 떠 있는 무공 패널은 없다: 상태 툴팁 영수증이 비어 있어야 한다.
	_expect((renderer._last_perk_tooltip_copy_rows as Dictionary).is_empty(), "no floating status tooltip may be drawn for a hovered Mugong card")

	# 2) 마우스가 카드 밖 → 전환 없음.
	reward_state.reward_hover_mouse_pos = Vector2(-1.0, -1.0)
	await _redraw(canvas)
	_expect(int(renderer._last_card_desc_hovered_index) == -1, "leaving the cards must restore the rest variant")

	# 3) 합일 카드(2)·절세무공 카드(3) 호버: 합일은 전환 없음, 절세는 fine_print 있을 때만.
	reward_state.reward_hover_mouse_pos = (rects[2] as Rect2).get_center()
	await _redraw(canvas)
	_expect(int(renderer._last_card_desc_hovered_index) == -1, "fusion card must not swap on hover")
	if rects.size() > 3:
		reward_state.reward_hover_mouse_pos = (rects[3] as Rect2).get_center()
		await _redraw(canvas)
		var supreme_hover: Dictionary = (cache[3] as Dictionary).get("hover", {})
		var supreme_has_fine := str(choices[3].get("fine_print", "")).strip_edges() != ""
		_expect(bool(supreme_hover.get("swaps", false)) == supreme_has_fine, "supreme card swaps only when it carries fine_print")
		_expect((int(renderer._last_card_desc_hovered_index) == 3) == supreme_has_fine, "supreme hover draw must follow its swap flag")
		_expect(int(supreme_hover.get("rank_row_count", -1)) == 0, "supreme (single rank) card must not list rank rows")

	# 4) 흡수 중·소비 카드는 인덱스 자체가 -1.
	for flag: String in ["reward_pick_spent", "reward_pick_absorbing", "start_card_absorbing"]:
		var excluded: Dictionary = choices[1].duplicate(true)
		excluded[flag] = true
		var model := {"choices": [choices[0], excluded, choices[2]], "card_rects": rects}
		_expect(int(renderer._hovered_card_index(model, (rects[1] as Rect2).get_center())) == -1, "hover index must be -1 for " + flag)
	_expect(int(renderer._hovered_card_index({"choices": choices, "card_rects": rects}, (rects[1] as Rect2).get_center())) == 1, "hover index must resolve the card under the mouse")

	# 5) 오버플로 제공 성급: 그 성급까지 행이 늘고 마지막 행은 생산 생성기 문구.
	var overflow_choice: Dictionary = choices[1].duplicate(true)
	var offered := int(overflow_choice["max_level"]) + 2
	overflow_choice["next_level"] = offered
	overflow_choice["description"] = Overflow.resolve_stats_text(str(overflow_choice["id"]), overflow_choice["descriptions"], offered)
	var probe := Renderer.new()
	probe._ensure_card_desc_cache([overflow_choice], (rects[1] as Rect2).size.x, null, (rects[1] as Rect2).size.y * ChoiceLayout.CARD_DESCRIPTION_HEIGHT_RATIO)
	var overflow_hover: Dictionary = (probe._card_desc_cache[0] as Dictionary).get("hover", {})
	_expect(int(overflow_hover.get("rank_row_count", 0)) == offered, "offered overflow rank must extend the rank list (%d vs %d)" % [int(overflow_hover.get("rank_row_count", 0)), offered])
	var last_offered: Array = overflow_hover.get("offered_line_indices", [])
	_expect(not last_offered.is_empty() and int(last_offered.back()) == (overflow_hover.get("rank_line_count", 0) as int) - 1, "overflow offered rank must be the last rank row")

	# 6) 승인 표 전수: rest 에 수치 줄 없음(수련 제외), 성급 무공 hover 행 == max_level, 예산 안.
	var catalog := Catalog.new()
	var card_size: Vector2 = (rects[1] as Rect2).size
	var desc_height := card_size.y * ChoiceLayout.CARD_DESCRIPTION_HEIGHT_RATIO
	var fixtures: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/mugong_card_copy_20260912.json"))
	var checked := 0
	var swapped := 0
	var fine_only := 0
	for entry: Dictionary in fixtures:
		if not bool(entry["accepted"]):
			continue
		var choice := catalog.get_perk_data(str(entry["id"]))
		if choice.is_empty():
			continue
		choice["next_level"] = 1
		choice["current_level"] = 0
		if choice.has("descriptions") and (choice["descriptions"] as Dictionary).has(1):
			choice["description"] = str((choice["descriptions"] as Dictionary)[1])
		probe._ensure_card_desc_cache([choice], card_size.x, null, desc_height)
		var cached: Dictionary = probe._card_desc_cache[0]
		var label := str(entry["id"])
		_expect((cached.get("accent_lines", []) as Array).is_empty(), label + " rest face must not carry a numeric line")
		_expect(int(cached.get("discarded_line_count", -1)) == 0, label + " rest face must discard zero rows")
		var entry_hover: Dictionary = cached.get("hover", {})
		var fine_print := str(choice.get("fine_print", "")).strip_edges()
		if probe._is_scaling_perk_choice(choice):
			_expect(bool(entry_hover.get("swaps", false)), label + " scaling card must swap on hover")
			_expect(int(entry_hover.get("rank_row_count", 0)) == int(choice.get("max_level", 0)), label + " hover must list every authored rank (%d vs %d)" % [int(entry_hover.get("rank_row_count", 0)), int(choice.get("max_level", 0))])
			_expect(bool(entry_hover.get("fits_height", false)) and int(entry_hover.get("discarded_line_count", -1)) == 0, label + " hover must fit the card budget (required %.1f / available %.1f, fine_print_omitted=%s)" % [float(entry_hover.get("required_text_height", 0.0)), float(entry_hover.get("available_text_height", 0.0)), str(entry_hover.get("fine_print_omitted", false))])
			_expect(not (entry_hover.get("offered_line_indices", []) as Array).is_empty(), label + " hover must mark the offered rank")
			swapped += 1
		else:
			_expect(bool(entry_hover.get("swaps", false)) == (fine_print != ""), label + " non-scaling card swaps only with fine_print")
			if fine_print != "":
				var joined := "".join(entry_hover.get("lines", [])).replace(" ", "")
				_expect(joined.ends_with(fine_print.replace(" ", "")) or bool(entry_hover.get("fine_print_omitted", false)), label + " non-scaling hover must end with its fine_print")
				_expect(bool(entry_hover.get("fits_height", false)), label + " non-scaling hover must fit the card budget")
				fine_only += 1
		checked += 1
	_expect(checked >= 80, "approved table must be probed (checked=%d)" % checked)

	# 7) 생산 draw 함수 본문에 떠 있는 무공 패널 호출이 없다.
	var source := FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_overlay_renderer.gd") + FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_start_screen_renderer.gd") + FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_reward_screen_renderer.gd")
	_expect(not source.contains("_draw_hovered_tower_mugong_tooltip("), "floating Mugong tooltip must be gone from the renderer")
	var routes := {"res://scripts/hud/runtime_perk_start_screen_renderer.gd": "func draw_tower_start_card(", "res://scripts/hud/runtime_perk_reward_screen_renderer.gd": "func draw_tower_reward_pick("}
	for path: String in routes:
		var owner_source := FileAccess.get_file_as_string(path)
		var begin := owner_source.find(str(routes[path]))
		var end := owner_source.find("\nfunc ", begin + 5)
		_expect(begin >= 0 and end > begin, "production screen body must remain discoverable: " + path)
		_expect(owner_source.substr(begin, end - begin).contains("_hovered_card_index("), "production draw must feed the hovered card index into the card descriptions: " + path)

	canvas.queue_free()
	await process_frame
	print("tower_card_mugong_tooltip_smoke: in-card swap checked=%d scaling=%d fine_print_only=%d viewport=2020x1246" % [checked, swapped, fine_only])
	_finish(factory)


func _redraw(canvas: CaptureCanvas) -> void:
	canvas.painted = false
	canvas.queue_redraw()
	for _frame in 3:
		await process_frame


func _finish(factory: Object) -> void:
	factory.free()
	LanguageSettings.set_test_locale_override("")
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("tower_card_mugong_tooltip_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error("tower_card_mugong_tooltip_smoke FAIL: " + failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
