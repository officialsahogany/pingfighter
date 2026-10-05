extends SceneTree

# 수호령 능력치 막대(2026-10-05, 사용자 "수호령능력치도 플레이어 능력치처럼 바 게이지형태면 좋겠음").
# 생산 경로 그대로: 패널 facade(build_stats_cached) → 투영 attach_gauge_fills → draw_lingpet_stat_rows →
# draw_lingpet_stat_gauges. 채움 수치, 실제 그리기 개수·자리, 좁은 판과 막대 없는 줄의 반대 다리를 본다.

const LingpetPresenter := preload("res://scripts/hud/character_info_overlay_lingpet_presenter.gd")
const StatsPresenter := preload("res://scripts/hud/character_info_overlay_stats_presenter.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const StatsProjection := preload("res://scripts/hud/character_info_overlay_lingpet_stats_projection.gd")

const HATCH_REQUIRED_HITS := 10
const STAT_COLOR := Color(0.45, 1.0, 0.68, 1.0)
const UI_TEXT_SCALE := 1.12
const PANEL_RECT := Rect2(12.0, 10.0, 560.0, 236.0)

var _failures: Array[String] = []


class GaugeCanvas:
	extends Node2D

	var rows: Array = []
	var rect := Rect2()
	var drawn := false

	func _draw() -> void:
		StatsPresenter.draw_lingpet_stat_rows(self, ThemeDB.fallback_font, "수호령 능력치", rows, rect, Vector2(-100.0, -100.0), {}, [], Color(0.1, 0.4, 0.6), Color(0.3, 0.25, 0.2), Color(0.5, 0.5, 0.5), UI_TEXT_SCALE)
		drawn = true


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_verify_fill_ratios()
	_verify_translated_labels_keep_fills()
	await _verify_drawn_gauges()
	if _failures.is_empty():
		print("character_info_lingpet_stat_gauge_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_fill_ratios() -> void:
	var standard := _rows(_snapshot({}))
	_expect_fill(standard, "이동 속도", 0.5, "standard guardian speed sits at the bar midpoint")
	_expect_fill(standard, "몸집크기", 0.5, "standard 100x44 catch box sits at the midpoint")
	_expect_fill(standard, "기력 획득량", 0.5, "standard 40pt gain sits at the midpoint")
	_expect_fill(standard, "술법 쿨타임", 0.5, "standard 40s cooldown sits at the midpoint")
	_expect_fill(standard, "방어율", 0.25, "defense is an absolute 0-100% bar")
	var fast := _rows(_snapshot({
		"companion_patrol_speed_default": 285.0,
		"companion_catch_width": 88.0,
		"companion_catch_height": 58.0,
		"companion_skill_cooldown_duration": 60.0,
		"companion_skill_cooldown_duration_1": 22.0,
	}))
	_expect_fill(fast, "이동 속도", 1.0, "a speed far above standard fills the bar (clamped)")
	_expect_fill(fast, "몸집크기", 88.0 * 58.0 / (100.0 * 44.0) * 0.5, "catch size compares by area")
	_expect_fill(fast, "술법 쿨타임", (2.0 - 60.0 / 40.0) * 0.5, "a longer cooldown draws a shorter bar")
	# 2번째 술법 쿨타임 줄은 줄 예산이 허락할 때만 있다. 같은 이름의 줄에 채움을 다는지는 투영에 직접 묻는다.
	for case in [[17.0, (2.0 - 17.0 / 40.0) * 0.5], [22.0, (2.0 - 22.0 / 40.0) * 0.5]]:
		var second_rows: Array = [{"label": LanguageSettings.translate_text("2번째 술법 쿨타임")}]
		StatsProjection.attach_gauge_fills(second_rows, _snapshot({"companion_skill_cooldown_duration_1": case[0]}), HATCH_REQUIRED_HITS)
		_expect_fill(second_rows, "2번째 술법 쿨타임", case[1], "a %ss second cooldown draws its bar like the first" % case[0])
	var flight := _rows(_snapshot({"companion_defense_rate": 0.0, "companion_appearance_rate": 0.35}))
	_expect_fill(flight, "출현율", 0.35, "flight guardians show appearance as an absolute bar")
	_expect(_row(flight, "방어율").is_empty(), "flight guardians keep no defense row")
	var egg := _rows({"state": "egg", "hatch_hits": 4, "required_hits": 12})
	_expect_fill(egg, "부화 진행", 4.0 / 12.0, "hatch progress fills by hits")
	_expect(not _row(egg, "상태").has("bar_fill_ratio"), "reverse leg: the egg status row has no bar")
	var none := _rows({"state": "none"})
	_expect(none.size() == 1 and not (none[0] as Dictionary).has("bar_fill_ratio"), "reverse leg: an unowned guardian has no bars")


func _verify_translated_labels_keep_fills() -> void:
	var korean_filled := _filled_count(_rows(_snapshot({})))
	LanguageSettings.set_test_locale_override("en")
	var english := _rows(_snapshot({}))
	LanguageSettings.set_test_locale_override("")
	_expect(korean_filled >= 5 and _filled_count(english) == korean_filled, "translated labels still receive fills (%d of %d)" % [_filled_count(english), korean_filled])


func _verify_drawn_gauges() -> void:
	var canvas := GaugeCanvas.new()
	root.add_child(canvas)
	canvas.rows = _rows(_snapshot({}))
	canvas.rect = PANEL_RECT
	await _redraw(canvas)
	var receipt := StatsPresenter.get_lingpet_gauge_draw_receipt()
	var expected := _filled_count(canvas.rows)
	_expect(canvas.drawn and int(receipt.get("count", -1)) == expected and expected >= 5, "every stat row draws a bar (%s of %d)" % [receipt.get("count", -1), expected])
	var column: Vector2 = receipt.get("column", Vector2.ZERO)
	var last_rect: Rect2 = receipt.get("last_rect", Rect2())
	_expect(last_rect.position.x == column.x and is_equal_approx(last_rect.end.x, column.y), "drawn bars use the shared column")
	# 막대 높이 = 줄 글자 픽셀 + 4. 같은 크기로 이름·값 폭을 재서 겹침이 없는지 본다.
	var text_pixels := int(round(last_rect.size.y - 4.0))
	if text_pixels < 12:
		_expect(false, "drawn bars report the row text size (got %dpx)" % text_pixels)
	else:
		var font := ThemeDB.fallback_font
		var label_end := 0.0
		var widest_value := 0.0
		for row_value in canvas.rows:
			var row: Dictionary = row_value
			label_end = maxf(label_end, PANEL_RECT.position.x + 2.0 + 15.0 + font.get_string_size(str(row.get("label", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, text_pixels).x)
			widest_value = maxf(widest_value, font.get_string_size(str(row.get("value", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, text_pixels).x)
		var plate_left := PANEL_RECT.end.x - 2.0 - widest_value - 8.0
		_expect(column.x > label_end and column.y < plate_left and column.y - column.x >= StatsPresenter.LINGPET_STAT_GAUGE_MIN_WIDTH, "bars sit between the longest label and the widest value plate (%s, text %dpx, label end %.1f, plate %.1f)" % [column, text_pixels, label_end, plate_left])
	# 반대 다리: 좁은 판은 이름·값을 먼저 살리고 막대를 그리지 않는다.
	canvas.rect = Rect2(PANEL_RECT.position, Vector2(220.0, PANEL_RECT.size.y))
	await _redraw(canvas)
	_expect(int(StatsPresenter.get_lingpet_gauge_draw_receipt().get("count", -1)) == 0, "reverse leg: a narrow panel draws no bars")
	# 반대 다리: 알 상태는 부화 진행 한 줄만 막대가 있다.
	canvas.rect = PANEL_RECT
	canvas.rows = _rows({"state": "egg", "hatch_hits": 4, "required_hits": 12})
	await _redraw(canvas)
	_expect(int(StatsPresenter.get_lingpet_gauge_draw_receipt().get("count", -1)) == 1, "egg state draws only the hatch-progress bar")
	canvas.queue_free()
	await process_frame


func _redraw(canvas: GaugeCanvas) -> void:
	canvas.drawn = false
	canvas.queue_redraw()
	for _frame in range(3):
		await process_frame
		if canvas.drawn:
			return


func _rows(snapshot: Dictionary) -> Array:
	var cache := LingpetPresenter.build_stats_cached(snapshot, {}, Color.WHITE, Color.WHITE, Color.WHITE, STAT_COLOR, 60.0, HATCH_REQUIRED_HITS, "방어 툴팁")
	return cache.get("rows", []) as Array


func _snapshot(overrides: Dictionary) -> Dictionary:
	var snapshot := {
		"state": "companion",
		"title": "불미르",
		"companion_patrol_speed_default": 120.0,
		"companion_patrol_speed_min": 70.0,
		"companion_patrol_speed_max": 135.0,
		"companion_catch_width": 100.0,
		"companion_catch_height": 44.0,
		"companion_hit_gauge_gain": 40.0,
		"companion_skill_id": "active_1",
		"companion_skill_name": "브레스",
		"companion_skill_cooldown_duration": 40.0,
		"companion_skill_id_1": "active_2",
		"companion_skill_name_1": "윙",
		"companion_skill_cooldown_duration_1": 17.0,
		"companion_defense_rate": 0.25,
		"companion_appearance_rate": 0.0,
	}
	snapshot.merge(overrides, true)
	return snapshot


func _filled_count(rows: Array) -> int:
	var count := 0
	for row_value in rows:
		if row_value is Dictionary and (row_value as Dictionary).has("bar_fill_ratio"):
			count += 1
	return count


func _row(rows: Array, label: String) -> Dictionary:
	for row_value in rows:
		if row_value is Dictionary and str((row_value as Dictionary).get("label", "")) == label:
			return row_value
	return {}


func _expect_fill(rows: Array, label: String, expected: float, message: String) -> void:
	var row := _row(rows, label)
	var actual := float(row.get("bar_fill_ratio", -1.0))
	_expect(absf(actual - expected) <= 0.0005, "%s (%s: %.4f, expected %.4f)" % [message, label, actual, expected])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
