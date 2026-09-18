extends SceneTree

# 피드백29-14 (2026-09-18): 플레이어에게 보이는 "서브"·"차례"(선공권 뜻)는 전부 "선공"으로 통일한다.
# 예: "플레이어 선공", "산적 선공", "1초 후 자동 선공". 순서 뜻의 "차례로"(삼박낙뢰 설명 등)는 그대로다.
#  1) 제품 스크립트·씬의 문자열 리터럴에 선공권 뜻의 서브/차례가 남아 있지 않다(주석 제외, 허용 목록: 차례로·서브트리).
#  2) 실제 소비 경로가 새 카피를 낸다: 선공 대기 라벨·자동 선공 안내(다국어 키가 같이 옮겨졌는지 = 영어에서 번역이 나온다),
#     행로 표적 안내, 온라인 대전 상태, 정전기장 설명, 역경의 갑옷 설명.
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const BattleUiLocalization := preload("res://scripts/core/battle_ui_localization.gd")
const ServeWaitIndicatorRenderer := preload("res://scripts/hud/serve_wait_indicator_renderer.gd")
const TowerMapLocalization := preload("res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd")
const PerkFusionLocalization := preload("res://scripts/characters/perk_fusion_localization.gd")
const ByproductCatalog := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const SERVE_WAIT_PATH := "res://scripts/hud/serve_wait_indicator_renderer.gd"
const ROUTER_PATH := "res://scripts/items/mythic_item_catalog_build_router.gd"
const SESSION_PATH := "res://scripts/network/online_match_session.gd"
const ONLINE_RENDERER_PATH := "res://scripts/network/online_match_renderer.gd"
const LOBBY_SCENE_PATH := "res://scenes/online_lobby.tscn"
const SCAN_ROOTS := ["res://scripts", "res://scenes"]
# 순서·구조 뜻의 낱말은 선공권이 아니다.
const ALLOWED_FRAGMENTS := ["차례로", "차례차례", "서브트리", "서브픽셀", "서브 모니터", "서브모니터"]

var _failures: Array[String] = []


func _init() -> void:
	_scan_literals()
	_live_copy()
	LanguageSettings.set_test_locale_override("")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_first_strike_copy_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _scan_literals() -> void:
	var offenders: Array[String] = []
	var scanned := 0
	for root in SCAN_ROOTS:
		scanned += _scan_dir(root, offenders)
	_expect(scanned > 500, "copy scan covered the production tree (%d files)" % scanned)
	_expect(offenders.is_empty(), "no player-facing 서브/차례 literal remains: %s" % str(offenders.slice(0, 8)))


func _scan_dir(path: String, offenders: Array[String]) -> int:
	var count := 0
	var dir := DirAccess.open(path)
	if dir == null:
		return 0
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var full := path.path_join(name)
		if dir.current_is_dir():
			if not name.begins_with("."):
				count += _scan_dir(full, offenders)
		elif name.ends_with(".gd") or name.ends_with(".tscn"):
			count += 1
			_scan_file(full, offenders)
		name = dir.get_next()
	dir.list_dir_end()
	return count


func _scan_file(path: String, offenders: Array[String]) -> void:
	var lines := FileAccess.get_file_as_string(path).split("\n")
	for index in range(lines.size()):
		var line: String = lines[index]
		if line.strip_edges().begins_with("#"):
			continue
		var cursor := 0
		while true:
			var open := line.find("\"", cursor)
			if open < 0:
				break
			var close := open + 1
			while close < line.length():
				if line[close] == "\\":
					close += 2
					continue
				if line[close] == "\"":
					break
				close += 1
			if close >= line.length():
				break
			var literal := line.substr(open, close - open + 1)
			cursor = close + 1
			if literal.find("서브") < 0 and literal.find("차례") < 0:
				continue
			var stripped := literal
			for fragment in ALLOWED_FRAGMENTS:
				stripped = stripped.replace(fragment, "")
			if stripped.find("서브") >= 0 or stripped.find("차례") >= 0:
				offenders.append("%s:%d %s" % [path, index + 1, literal.substr(0, 60)])


func _live_copy() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	var renderer := ServeWaitIndicatorRenderer.new()
	_expect(renderer._get_serve_label(true, {"current_stage": 1}) == "플레이어 선공", "player serve label reads 플레이어 선공 (%s)" % renderer._get_serve_label(true, {"current_stage": 1}))
	var boss_label: String = renderer._get_serve_label(false, {"current_stage": 1, "stage1_boss_variant": "dalji"})
	_expect(boss_label.ends_with(" 선공") and boss_label.find("차례") < 0, "boss turn label reads <이름> 선공 (%s)" % boss_label)
	_expect(LanguageSettings.translate_text("%d초 후 자동 선공") % 1 == "1초 후 자동 선공", "auto serve countdown reads 자동 선공")
	_expect(LanguageSettings.translate_text("수동 선공 · SPACE / 클릭 / A·X·RT").begins_with("수동 선공"), "manual serve hint reads 수동 선공")
	_expect(TowerMapLocalization.text(TowerMapLocalization.KEY_ROUTE_AIM_HINT).begins_with("선공으로") and TowerMapLocalization.text(TowerMapLocalization.KEY_ROUTE_RETRY_HINT).find("다시 선공") >= 0, "route aim / retry hints use 선공")
	var detail: String = PerkFusionLocalization.byproduct_detail("static_field")
	_expect(detail.find("선공 대기") >= 0 and detail.find("서브") < 0, "static field detail reads 선공 대기 (%s)" % detail)
	var catalog_detail := str(ByproductCatalog.new().get_data("static_field").get("detail", ""))
	_expect(catalog_detail.find("선공 대기") >= 0 and catalog_detail.find("서브") < 0, "static field catalog detail reads 선공 대기")
	var router_source := FileAccess.get_file_as_string(ROUTER_PATH)
	_expect(router_source.find("다음 선공 시 공 속도도 증가합니다.") >= 0, "adversity armor description reads 다음 선공 시")
	var session_source := FileAccess.get_file_as_string(SESSION_PATH)
	_expect(session_source.count("\"선공 대기\"") == 3 and session_source.find("\"서브 대기\"") < 0, "online session status reads 선공 대기")
	var online_source := FileAccess.get_file_as_string(ONLINE_RENDERER_PATH)
	_expect(online_source.find("내 선공 · 클릭 또는 Enter") >= 0 and online_source.find("상대 선공 대기") >= 0 and online_source.find("선공 클릭/Enter") >= 0, "online renderer copy reads 선공")
	_expect(FileAccess.get_file_as_string(LOBBY_SCENE_PATH).find("수동 선공") >= 0, "online lobby scene copy reads 수동 선공")
	# 다국어 키가 같이 옮겨졌다: 영어에서 새 한국어 키가 실제 번역으로 풀린다(키만 남고 값이 안 옮겨지면 한국어가 그대로 샌다).
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_ENGLISH)
	for source in ["수동 선공 · SPACE / 클릭 / A·X·RT", "%d초 후 자동 선공", "자동 선공", "양측 155px · 7점제/듀스 · 이동/대시/수동 선공\n스킬·아이템·수호령·퍽 비활성"]:
		var english: String = BattleUiLocalization.translate_text(source, LanguageSettings.LANGUAGE_ENGLISH)
		_expect(not english.is_empty() and english.find("선공") < 0, "English catalog carries the re-keyed serve copy: %s" % source.substr(0, 20))
	_expect(renderer._get_serve_label(true, {"current_stage": 1}) == "Player Serve", "English player label still resolves after the re-key (%s)" % renderer._get_serve_label(true, {"current_stage": 1}))
	var renderer_source := FileAccess.get_file_as_string(SERVE_WAIT_PATH)
	_expect(renderer_source.find("translate_text(\"플레이어 선공\")") >= 0 and renderer_source.find("\"플레이어 서브\"") < 0, "serve-wait renderer asks for the 선공 key")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
