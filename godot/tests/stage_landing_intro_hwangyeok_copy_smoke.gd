extends SceneTree

# 전투 진입 착지 인트로 환격전화 봉인 (2026-09-25).
#
# 옛 인트로는 영어 터미널 스캔 문구("[ DESCENT INITIATED ]" … "[ WARNING : HOSTILE DETECTED ]")를
# 청록색으로 깜빡이며 띄우고, 청록 스캔 고리·광선과 남색 우주 배경으로 VR 하강을 연출했다.
# 한국어 기척 문구와 먹/금빛으로 바꿨다. 이 씰은
#   1) 한국어 원문 5줄에 영문자·대괄호·엠대시가 없고 말줄임은 ".." 인지,
#   2) 7개 언어가 모두 5줄이고 한국어 외 언어에는 한글이 없으며, 모르는 언어는 한국어로 떨어지는지,
#   3) 실제 begin() 이 그 판의 언어로 문구를 고르는지(생산 경로, 언어를 바꾸면 다음 진입에서 바뀜),
#   4) 옛 청록 색 리터럴과 터미널 깜빡임(프레임 모듈로)이 소스에서 사라졌는지 본다.

const StageLandingIntro := preload("res://scripts/core/stage_landing_intro.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LOCALES := ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]

var _failed := false
var _legs := 0


class FakeOwner:
	extends RefCounted

	var current_stage := 6


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_korean_source_lines()
	_verify_every_locale()
	_verify_begin_resolves_the_language()
	_verify_no_cyan_terminal_traces()
	LanguageSettings.set_test_locale_override("")
	if _failed:
		push_error("stage_landing_intro_hwangyeok_copy_smoke: FAILED")
		quit(1)
		return
	print("stage_landing_intro_hwangyeok_copy_smoke: ok legs=%d" % _legs)
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _has_hangul(text: String) -> bool:
	for index in range(text.length()):
		var code := text.unicode_at(index)
		if code >= 0xAC00 and code <= 0xD7A3:
			return true
	return false


func _has_ascii_letter(text: String) -> bool:
	for index in range(text.length()):
		var code := text.unicode_at(index)
		if (code >= 65 and code <= 90) or (code >= 97 and code <= 122):
			return true
	return false


func _verify_korean_source_lines() -> void:
	_legs += 1
	var lines: Array = StageLandingIntro.SCAN_LINES
	_expect(lines.size() == 5, "the landing keeps five presence lines, got %d" % lines.size())
	for line in lines:
		var text := str(line)
		_expect(_has_hangul(text), "Korean presence line must be Korean: %s" % text)
		_expect(not _has_ascii_letter(text), "Korean presence line must not carry English terminal words: %s" % text)
		_expect(not text.contains("[") and not text.contains("]"), "terminal brackets are gone: %s" % text)
		_expect(not text.contains("—") and not text.contains("–"), "Korean copy never uses an em dash: %s" % text)
		_expect(not text.contains("..."), "Korean ellipsis is two dots: %s" % text)


func _verify_every_locale() -> void:
	_legs += 1
	for language in LOCALES:
		var lines: Array = StageLandingIntro.resolve_scan_lines(language)
		_expect(lines.size() == StageLandingIntro.SCAN_LINES.size(), "%s must provide every presence line" % language)
		for line in lines:
			var text := str(line)
			_expect(not text.is_empty(), "%s presence line must not be empty" % language)
			_expect(not text.contains("["), "%s presence line must not use terminal brackets" % language)
			if language != "ko":
				_expect(not _has_hangul(text), "%s presence line must be translated: %s" % [language, text])
	_expect(StageLandingIntro.resolve_scan_lines("xx") == StageLandingIntro.SCAN_LINES, "an unknown language falls back to the Korean source")
	_expect(
		StageLandingIntro.resolve_scan_lines("en") != StageLandingIntro.SCAN_LINES,
		"control: English must not silently reuse the Korean lines"
	)


# 생산 경로: begin() 이 진입 순간의 언어로 문구를 담는다. 같은 인스턴스로 언어만 바꿔 다시 들어오면 바뀐다.
func _verify_begin_resolves_the_language() -> void:
	_legs += 1
	var owner := FakeOwner.new()
	for language in ["en", "ko", "ja"]:
		LanguageSettings.set_test_locale_override(language)
		var intro: Object = StageLandingIntro.new()
		var began: bool = intro.begin(owner, null)
		_expect(began, "floor 6 landing intro must begin for %s" % language)
		var resolved: Array = intro.get("_scan_lines")
		_expect(
			resolved == StageLandingIntro.resolve_scan_lines(LanguageSettings.get_language()),
			"begin() must resolve the %s presence lines, got %s" % [language, str(resolved)]
		)
		if language == "ko":
			_expect(resolved == StageLandingIntro.SCAN_LINES, "Korean entry shows the Korean source lines")
		else:
			_expect(resolved != StageLandingIntro.SCAN_LINES, "%s entry must not show the Korean source lines" % language)


func _verify_no_cyan_terminal_traces() -> void:
	_legs += 1
	var source := FileAccess.get_file_as_string("res://scripts/core/stage_landing_intro.gd")
	for trace in [
		"DESCENT INITIATED", "HOSTILE DETECTED", "TARGET SEARCHING",
		"Color(0.0, 1.0, 0.70", "Color(0.0, 0.85, 1.0", "Color(0.0, 0.95, 1.0", "Color(0.0, 0.88, 1.0",
		"Color(0.14, 0.87, 0.92", "Color(0.1, 0.8, 0.9", "Color(0.55, 0.76, 1.0", "Color(0.72, 0.92, 1.0",
	]:
		_expect(not source.contains(str(trace)), "old cyan terminal trace must be gone: %s" % str(trace))
	var start := source.find("func _draw_scan_overlay")
	var end := source.find("\nfunc ", start + 10)
	_expect(start >= 0 and end > start, "scan overlay drawer is locatable")
	if start >= 0 and end > start:
		var body := source.substr(start, end - start)
		_expect(not body.contains("% 5"), "the terminal blink (frame modulo) is gone")
		_expect(body.contains("_scan_lines"), "the drawer reads the lines resolved at begin()")
