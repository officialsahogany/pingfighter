extends SceneTree

# 피드백30 (2026-09-19): 주인공 선택 화면 11항목.
#  1  대표 초식 호버 툴팁이 빈 상자로 뜸 → 아이콘 파일명 꼬리("_skill_orb_watercolor_unified_v1")를 잘라 초식 id 를 추론하고,
#     제목 없는 자료({"cooldown": 0} 껍데기)는 자료가 아니다. 자료에는 skill_preview_ids 를 명시.
#  2  "전신 LIVE2D" 구획 라벨 제거.   3  "<이름> 선택" 패 확대 + 호버 연출.   4  엽전 5개·"상태" 토글 제거, 정보 구획만.
#  5  두루마리 안쪽 여백 42→56(첫 글자가 테두리 금선과 겹침).   6  뒤로/LANGUAGE = 환격전 규격 버튼.
#  7  직업 패 리디자인(옻칠 판 + 청동 이중 테 + 주사 낙관).   8  "캐릭터 선택" → "주인공 선택"(6개 언어).
#  9  링피아 시절 역할 문구 → 계열에 맞는 문구(6개 언어).   10 주인공 교체 연출(배경 교차 페이드 1.1초·주인공 떠오름 0.55초).
#  11 초상화 카드 인장 = 계열 문양(뇌령·조준·검영·망치·기관·연꽃).
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const CharacterSelectScreen := preload("res://scripts/ui/character_select_screen.gd")
const CharacterSelectLayout := preload("res://scripts/ui/character_select_layout.gd")
const SkillPreviewResolver := preload("res://scripts/ui/character_select_skill_preview_resolver.gd")
const CharacterSelectPreviewVfxHost := preload("res://scripts/ui/character_select_preview_vfx_host.gd")
const CrossfadeModel := preload("res://scripts/ui/character_select_backdrop_crossfade_model.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const HwangyeokUnifiedButtonDrawer := preload("res://scripts/ui/hwangyeok_unified_button_drawer.gd")

const SCREEN_PATH := "res://scripts/ui/character_select_screen.gd"
const PREVIEW_PATH := "res://scripts/ui/character_live_preview.gd"
const LEGACY_ROLES := ["궤적 제압", "화력 교란", "사이버 어쌔신", "단조 수호자", "카드 사이클러"]

var _failures: Array[String] = []
var _language_settings_snapshot: Dictionary = {}
var _ran := false


class PlaqueRecorder extends RefCounted:
	var polygons := 0
	var polylines := 0
	var strings: Array[String] = []
	var circles := 0
	func draw_colored_polygon(_points: PackedVector2Array, _color: Color, _uvs: PackedVector2Array = PackedVector2Array(), _texture: Texture2D = null) -> void:
		polygons += 1
	func draw_polyline(_points: PackedVector2Array, _color: Color, _width: float = -1.0, _antialiased: bool = false) -> void:
		polylines += 1
	func draw_string(_font: Font, _pos: Vector2, text: String, _alignment: int = HORIZONTAL_ALIGNMENT_LEFT, _width: float = -1, _font_size: int = 16, _modulate: Color = Color.WHITE) -> void:
		strings.append(text)
	func draw_circle(_position: Vector2, _radius: float, _color: Color) -> void:
		circles += 1
	func draw_rect(_rect: Rect2, _color: Color, _filled: bool = true, _width: float = -1.0) -> void:
		pass


# 규격 버튼 드로어는 진짜 CanvasItem 의 _draw 안에서만 그릴 수 있다.
class ChromeProbe extends Control:
	var drawer: RefCounted = null
	var receipt: Dictionary = {}
	func _draw() -> void:
		if drawer == null:
			return
		receipt = drawer.draw_chrome(self, Rect2(10.0, 10.0, 132.0, 44.0), true, false, true, false, false)


# SceneTree._process 가 true 를 돌려주면 메인 루프가 끝나 await 가 다시 깨어나지 못한다 → 끝날 때까지 false.
func _process(_delta: float) -> bool:
	if _ran:
		return false
	_ran = true
	_run()
	return false


func _run() -> void:
	_language_settings_snapshot = _snapshot_settings_file(LanguageSettings.SETTINGS_PATH)
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)
	_tooltip_data_contract()
	_copy_contract()
	_layout_contract()
	await _screen_draw_contract()
	_switch_transition_contract()
	_crossfade_continuity_contract()
	_restore_language_settings_snapshot()
	ProjectResourceLoader.clear_caches()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback30_character_select_smoke: ok")
	for _i in range(3):
		await process_frame
	quit(0 if _failures.is_empty() else 1)


# 1) 툴팁 자료: 화풍 꼬리가 붙은 아이콘 파일명도 초식 id 로, 껍데기 자료는 거부, 세 주인공 모두 제목 있는 자료.
func _tooltip_data_contract() -> void:
	var smasher := {"id": "ufo_player", "runtime_id": "smasher"}
	_expect(SkillPreviewResolver.infer_skill_id_from_icon_path("res://assets/sprites/skills/smasher_power_smashing_skill_orb_watercolor_unified_v1.png", smasher) == "power_smashing", "watercolor-unified icon names still resolve to the skill id")
	_expect(SkillPreviewResolver.infer_skill_id_from_icon_path("res://assets/sprites/skills/smasher_power_smashing_skill_orb.png", smasher) == "power_smashing", "plain icon names keep resolving")
	var viper := {"id": "viper", "runtime_id": "viper"}
	_expect(SkillPreviewResolver.infer_skill_id_from_icon_path("res://assets/sprites/skills/viper_blade_rush_skill_orb_watercolor_unified_v1.png", viper) == "blade_rush", "viper watercolor icon resolves")
	# 껍데기 자료: 모르는 id 로 이름만 있는 아이콘 → config 가 {"cooldown": 0} 을 돌려줘도 툴팁 자료는 비어야 한다.
	var bogus := {"id": "ufo_player", "runtime_id": "smasher", "skill_icon_paths": ["res://assets/sprites/skills/smasher_nonexistent_skill_orb_v9.png"]}
	var cache := {}
	_expect(SkillPreviewResolver.get_preview_data(bogus, 0, cache).is_empty(), "an unknown skill id yields no tooltip data instead of a titleless shell")
	var characters: Array = CharacterSelectData.get_characters()
	for character_value in characters:
		if not character_value is Dictionary:
			continue
		var character: Dictionary = character_value
		var ids: Array[String] = SkillPreviewResolver.get_character_skill_preview_ids(character)
		var icon_count: int = (character.get("skill_icon_paths", []) as Array).size()
		if icon_count == 0:
			continue
		_expect(character.has("skill_preview_ids") and ids.size() == icon_count, "%s declares explicit skill_preview_ids for its signature icons" % str(character.get("id", "")))
		for index in range(ids.size()):
			var data: Dictionary = SkillPreviewResolver.get_preview_data(character, index, cache)
			var title := str(data.get("korean", data.get("name", ""))).strip_edges()
			_expect(title != "" and str(data.get("description", "")).strip_edges() != "", "%s signature icon %d resolves a titled tooltip (%s)" % [str(character.get("id", "")), index, ids[index]])


# 8·9) 문구: 제목·역할, 6개 언어 동기화, 링피아 문구 잔존 없음.
func _copy_contract() -> void:
	var screen_source: String = FileAccess.get_file_as_string(SCREEN_PATH)
	_expect(screen_source.contains('translate_text("주인공 선택")') and not screen_source.contains('translate_text("캐릭터 선택")'), "the header title is 주인공 선택")
	_expect(screen_source.contains('"SELECT YOUR HERO"') and not screen_source.contains('"SELECT YOUR CHARACTER"'), "the English rule text follows the hero title")
	_expect(not screen_source.contains('"전신 LIVE2D"'), "the 전신 LIVE2D section label is gone from the screen")
	_expect(not screen_source.contains('translate_text("상태")') and not screen_source.contains("_draw_jade_live_toggle("), "the 상태 jade toggle strip is gone")
	for table_value in [LanguageSettingsData.EXACT_TEXT_EN, LanguageSettingsData.EXACT_TEXT_ZH, LanguageSettingsData.EXACT_TEXT_JA, LanguageSettingsData.EXACT_TEXT_ES, LanguageSettingsData.EXACT_TEXT_PT_BR_OVERRIDES, LanguageSettingsData.EXACT_TEXT_RU_OVERRIDES]:
		var table: Dictionary = table_value
		_expect(str(table.get("주인공 선택", "")).strip_edges() != "", "every language table translates 주인공 선택")
	for language_value in [LanguageSettings.LANGUAGE_ENGLISH, LanguageSettings.LANGUAGE_CHINESE, LanguageSettings.LANGUAGE_JAPANESE, LanguageSettings.LANGUAGE_SPANISH, LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL, LanguageSettings.LANGUAGE_RUSSIAN]:
		var language := str(language_value)
		LanguageSettings.set_language(language)
		var translated := LanguageSettings.translate_text("주인공 선택")
		_expect(translated != "주인공 선택" and translated != "", "주인공 선택 is translated for %s (%s)" % [language, translated])
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)
	var seen_roles: Dictionary = {}
	for language_value in [LanguageSettings.LANGUAGE_KOREAN, LanguageSettings.LANGUAGE_ENGLISH, LanguageSettings.LANGUAGE_CHINESE, LanguageSettings.LANGUAGE_JAPANESE, LanguageSettings.LANGUAGE_SPANISH, LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL, LanguageSettings.LANGUAGE_RUSSIAN]:
		var language := str(language_value)
		LanguageSettings.set_language(language)
		for character_value in LanguageSettings.localize_character_list(CharacterSelectData.get_characters()):
			if not character_value is Dictionary:
				continue
			var character: Dictionary = character_value
			var role := str(character.get("role", "")).strip_edges()
			_expect(not LEGACY_ROLES.has(role), "%s/%s role is no longer a Lingpia-era phrase (%s)" % [language, str(character.get("id", "")), role])
			if language == LanguageSettings.LANGUAGE_KOREAN and role != "" and role != "준비중":
				seen_roles[role] = true
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)
	for role_value in ["뇌령 강타", "화승총 포화", "그림자 검격", "단조 방벽", "기공 증강"]:
		_expect(seen_roles.has(str(role_value)), "Korean roster carries the class role %s" % str(role_value))


# 3·5·6) 배치: 선택 패 크기, 두루마리 여백, 규격 버튼 크기, 겹침 없음.
func _layout_contract() -> void:
	_expect(CharacterSelectScreen.SCROLL_CONTENT_INSET_LEFT >= 56.0, "scroll content inset clears the frame's gold line (%.0f)" % CharacterSelectScreen.SCROLL_CONTENT_INSET_LEFT)
	_expect(CharacterSelectLayout.RAIL_CTA_HEIGHT >= 64.0 and CharacterSelectLayout.RAIL_CTA_INSET_X <= 40.0, "the select plaque is taller and wider than before")
	_expect(CharacterSelectLayout.BACK_BUTTON_SIZE.y >= 44.0 and CharacterSelectLayout.LANGUAGE_BUTTON_HEIGHT >= 40.0, "back and language buttons use the unified button height")
	for view_value in [Vector2(1920.0, 1080.0), Vector2(2020.0, 1246.0), Vector2(1366.0, 768.0), Vector2(2560.0, 1440.0)]:
		var view: Vector2 = view_value
		var tag := "%dx%d" % [int(view.x), int(view.y)]
		var bar: Dictionary = CharacterSelectLayout.action_bar_layout(view, CharacterSelectScreen.LEAGUE_BUTTONS)
		var confirm: Rect2 = bar.get("confirm", Rect2())
		var back: Rect2 = bar.get("back", Rect2())
		var rail: Rect2 = CharacterSelectLayout.full_body_rail_rect(view)
		var language: Rect2 = CharacterSelectLayout.language_button_rect(view)
		var column: Rect2 = CharacterSelectLayout.card_column_rect(view)
		if rail.has_area():
			_expect(rail.encloses(confirm) and confirm.size.y == CharacterSelectLayout.RAIL_CTA_HEIGHT, "the select plaque stays inside the rail at %s" % tag)
			_expect(confirm.end.y <= rail.end.y - 8.0, "the select plaque keeps the rail's bottom margin at %s" % tag)
		_expect(back.size == CharacterSelectLayout.BACK_BUTTON_SIZE and back.end.y <= view.y, "back button has the unified size inside the view at %s" % tag)
		_expect(not back.intersects(language) and not back.intersects(confirm), "back button overlaps neither language nor select at %s" % tag)
		_expect(column.encloses(language), "language button stays inside the card column at %s" % tag)
		for mode_value in ["junior", "champion", "limit", "mythic"]:
			var league: Rect2 = bar.get(str(mode_value), Rect2())
			_expect(not league.intersects(back), "league tab %s does not overlap the back button at %s" % [str(mode_value), tag])
	# 코덱스 리뷰 P2(2026-09-19): compact(760×750, 640 미만 포함)에서 뒤로 버튼(90/78px)이 드로어 라벨 안전 여백(34+34)과 화면의 8px 을
	# 빼면 글자 자리가 2~14px 이라 "뒤로" 가 `…` 로, LANGUAGE 버튼(156px)은 "LANGUAGE  KO" 가 잘렸다. 규격 폭으로 넓혀 줄임표 없이 들어간다.
	var font: Font = ThemeDB.fallback_font
	var inset: Vector4 = HwangyeokUnifiedButtonDrawer.LABEL_SAFE_INSET
	var back_label_width: float = font.get_string_size("뒤로", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18).x
	var language_label_width: float = font.get_string_size("LANGUAGE  KO", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18).x
	for view_value in [Vector2(760.0, 750.0), Vector2(900.0, 700.0), Vector2(560.0, 900.0), Vector2(420.0, 700.0)]:
		var view: Vector2 = view_value
		var tag := "%dx%d" % [int(view.x), int(view.y)]
		var bar: Dictionary = CharacterSelectLayout.action_bar_layout(view, CharacterSelectScreen.LEAGUE_BUTTONS)
		var back: Rect2 = bar.get("back", Rect2())
		var language: Rect2 = CharacterSelectLayout.language_button_rect(view)
		var back_text_width: float = back.size.x - inset.x - inset.z - 8.0
		var language_text_width: float = language.size.x - inset.x - inset.z - 8.0
		_expect(back_text_width >= back_label_width, "compact back button fits '뒤로' at 18px without an ellipsis at %s (%.0f >= %.0f)" % [tag, back_text_width, back_label_width])
		_expect(view.x < 640.0 or language_text_width >= language_label_width, "compact language button fits 'LANGUAGE  KO' at 18px without an ellipsis at %s (%.0f >= %.0f)" % [tag, language_text_width, language_label_width])
		# 코덱스 재리뷰 P3(2026-09-19): 좁은 화면에서도 LANGUAGE 라벨은 화면의 실제 맞춤(18→11px 축소 뒤 줄임표) 경로에서 줄임표 없이,
		# 제목 "주인공 선택" 도 최소 24px 에서 줄임표 없이 들어간다(420 에서 버튼이 제목에 양보).
		var language_fit_size: int = CharacterSelectLayout.fitted_font_size(font, "LANGUAGE  KO", language_text_width, 18, 11)
		_expect(CharacterSelectLayout.ellipsized_text(font, "LANGUAGE  KO", language_text_width, language_fit_size) == "LANGUAGE  KO" and language_fit_size >= 16, "compact language label keeps its full text at >= 16px at %s (%dpx)" % [tag, language_fit_size])
		var title_width: float = CharacterSelectLayout.compact_header_title_width(view)
		var title_fit_size: int = CharacterSelectLayout.fitted_font_size(font, "주인공 선택", title_width, 28, 24)
		_expect(CharacterSelectLayout.ellipsized_text(font, "주인공 선택", title_width, title_fit_size) == "주인공 선택", "compact header title '주인공 선택' is not ellipsized at %s (width %.0f, %dpx)" % [tag, title_width, title_fit_size])
		_expect(screen_source_has_compact_title_owner(), "the screen takes the compact title width from the layout owner")
		_expect(back.position.x >= 0.0 and back.end.x <= view.x and language.end.x <= view.x, "compact back/language buttons stay inside the view at %s" % tag)
		for mode_value in ["junior", "champion", "limit", "mythic"]:
			var league: Rect2 = bar.get(str(mode_value), Rect2())
			_expect(league.has_area() and not league.intersects(back) and not league.intersects(bar.get("confirm", Rect2())) and league.end.x <= view.x, "league tab %s still fits between back and select at %s" % [str(mode_value), tag])


# 6·7·11) 그리기: 규격 버튼 드로어 경로, 직업 패 기하, 계열 문양 표.
func _screen_draw_contract() -> void:
	var screen_source: String = FileAccess.get_file_as_string(SCREEN_PATH)
	_expect(screen_source.contains("_unified_button_drawer.draw_chrome(self, rect, true, false, hovered, pressed, false)"), "back/language buttons draw through the unified 환격전 secondary chrome with hover/pressed state")
	_expect(screen_source.contains('_draw_unified_secondary_button(back_rect, LanguageSettings.translate_text("뒤로"))') and screen_source.contains('_draw_unified_secondary_button(rect, "LANGUAGE  %s"'), "both the back and language buttons use the unified button")
	_expect(screen_source.contains("_scale_rect(rect, 1.03) if hovered else rect") and screen_source.contains("_scale_rect(rect, 1.07), SELECT_BUTTON_SLICE"), "the select plaque grows and blooms on hover")
	var preview_source: String = FileAccess.get_file_as_string(PREVIEW_PATH)
	_expect(preview_source.contains("CharacterSelectLayout.draw_class_plaque(self, Vector2(left, base_y - 28.0), label, accent, font, chip_font_size)") and not preview_source.contains("draw_rect(chip_rect"), "the nameplate class chip is the shared class plaque")
	_expect(screen_source.contains("CharacterSelectLayout.draw_class_plaque(self, top_left, label, accent, ThemeDB.fallback_font, 13"), "the info-panel badge is the same class plaque")
	# 규격 버튼 드로어: 6장 프리웜 뒤 9-patch 경로(진짜 Control 의 _draw 안에서).
	var drawer: RefCounted = HwangyeokUnifiedButtonDrawer.new()
	drawer.prewarm_assets()
	var probe := ChromeProbe.new()
	probe.drawer = drawer
	probe.size = Vector2(200.0, 80.0)
	get_root().add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	var receipt: Dictionary = probe.receipt
	_expect(str(receipt.get("route", "")) == HwangyeokUnifiedButtonDrawer.ROUTE_NINE_PATCH and str(receipt.get("state", "")) == HwangyeokUnifiedButtonDrawer.STATE_HOVER, "unified secondary chrome draws the hover 9-patch (%s)" % str(receipt))
	probe.queue_free()
	# 직업 패: 옻칠 판(다각형) + 테두리 2겹(폴리라인) + 낙관(다각형 + 폴리라인 + 점) + 글자.
	var recorder := PlaqueRecorder.new()
	var plaque_rect: Rect2 = CharacterSelectLayout.draw_class_plaque(recorder, Vector2(20.0, 20.0), "신계 · 격령사", Color(0.24, 0.54, 0.48), ThemeDB.fallback_font, 13)
	_expect(plaque_rect.size.y == CharacterSelectLayout.CLASS_PLAQUE_HEIGHT and plaque_rect.size.x > 60.0, "class plaque sizes to its label (%s)" % str(plaque_rect))
	_expect(recorder.polygons == 2 and recorder.polylines == 3 and recorder.circles == 1 and recorder.strings.has("신계 · 격령사"), "class plaque = lacquer plate + bronze double border + cinnabar seal + label (%d/%d/%d)" % [recorder.polygons, recorder.polylines, recorder.circles])
	_expect(CharacterSelectLayout.draw_class_plaque(recorder, Vector2.ZERO, "   ", Color.WHITE, ThemeDB.fallback_font) == Rect2(), "an empty label draws no plaque")
	var points: PackedVector2Array = CharacterSelectLayout.class_plaque_points(Rect2(0.0, 0.0, 100.0, 26.0))
	_expect(points.size() == 8 and points[0] == Vector2(5.0, 0.0) and points[2] == Vector2(100.0, 5.0), "the plaque outline is an octagon with cut corners")
	# 계열 문양: 보이는 주인공 전원이 표에 있고, 모르는 id 는 옛 다각형으로 돌아간다.
	var kinds: Dictionary = {}
	for character_value in CharacterSelectData.get_characters():
		if not character_value is Dictionary:
			continue
		var character: Dictionary = character_value
		var kind := CharacterSelectLayout.roster_emblem_kind(character)
		_expect(kind != "", "%s has a class emblem" % str(character.get("id", "")))
		kinds[kind] = true
	_expect(kinds.size() >= 5, "emblems differ per class (%d kinds)" % kinds.size())
	_expect(CharacterSelectLayout.roster_emblem_kind({"id": "someone_new"}) == "", "unknown characters fall back to the polygon seal")
	var screen: Control = CharacterSelectScreen.new()
	screen.size = Vector2(1920.0, 1080.0)
	var drew_polygon: bool = screen.call("_draw_roster_emblem_glyph", "definitely_not_a_kind", Vector2(20.0, 20.0), 16.0, Color.WHITE, 1.0)
	_expect(not drew_polygon, "an unknown emblem kind reports false so the caller draws the polygon")
	screen.free()


# 10) 교체 연출: 드러남 곡선(순수), 배경판 교차 페이드(실제 호스트 노드).
func _switch_transition_contract() -> void:
	_expect(is_equal_approx(CharacterSelectLayout.switch_reveal_progress(5.0, -10.0), 1.0), "no switch yet → fully revealed")
	_expect(is_zero_approx(CharacterSelectLayout.switch_reveal_progress(3.0, 3.0)), "the reveal starts from zero on the switch frame")
	var mid := CharacterSelectLayout.switch_reveal_progress(3.0 + CharacterSelectLayout.SWITCH_REVEAL_SECONDS * 0.5, 3.0)
	_expect(mid > 0.4 and mid < 0.6, "the reveal eases through the middle (%.2f)" % mid)
	_expect(is_equal_approx(CharacterSelectLayout.switch_reveal_progress(3.0 + CharacterSelectLayout.SWITCH_REVEAL_SECONDS, 3.0), 1.0), "the reveal completes after its duration")
	var host: Control = CharacterSelectPreviewVfxHost.new()
	host.size = Vector2(1920.0, 1080.0)
	get_root().add_child(host)
	var characters: Array = CharacterSelectData.get_characters()
	var first: Dictionary = characters[0]
	var second: Dictionary = characters[1]
	host.call("set_character", first)
	host.call("_process", 0.05)
	var status: Dictionary = host.call("get_runtime_status")
	_expect(is_equal_approx(float(status.get("backdrop_crossfade", 0.0)), 1.0) and not bool(status.get("previous_backplate_visible", true)), "the first backdrop appears immediately (no previous plate)")
	host.call("set_character", second)
	status = host.call("get_runtime_status")
	_expect(float(status.get("backdrop_crossfade", 1.0)) < 0.01 and bool(status.get("previous_backplate_visible", false)), "switching keeps the previous backplate visible under the incoming one")
	host.call("_process", CharacterSelectPreviewVfxHost.BACKDROP_CROSSFADE_SECONDS * 0.5)
	status = host.call("get_runtime_status")
	var half := float(status.get("backdrop_crossfade", 0.0))
	_expect(half > 0.3 and half < 0.7 and bool(status.get("previous_backplate_visible", false)) and bool(host.call("is_backdrop_crossfading")), "halfway through, both plates are on screen (%.2f)" % half)
	host.call("_process", CharacterSelectPreviewVfxHost.BACKDROP_CROSSFADE_SECONDS)
	status = host.call("get_runtime_status")
	_expect(is_equal_approx(float(status.get("backdrop_crossfade", 0.0)), 1.0) and not bool(status.get("previous_backplate_visible", true)) and not bool(host.call("is_backdrop_crossfading")), "after the crossfade only the new backplate remains")
	_expect(int(status.get("texture_layers", -1)) == 2, "the crossfade helper does not change the counted texture layers")
	# 같은 주인공을 다시 고르면 교차 페이드가 다시 시작되지 않는다.
	host.call("set_character", second)
	status = host.call("get_runtime_status")
	_expect(is_equal_approx(float(status.get("backdrop_crossfade", 0.0)), 1.0), "re-selecting the same character does not restart the crossfade")
	# 코덱스 리뷰 P2-1: 진행 중(0.15초) 다른 주인공을 고르면 지금 보이는 합성이 그대로 출발점이다(옛 두 판의 알파 불변, 새 판 0).
	var third: Dictionary = characters[2]
	host.call("set_character", first)
	host.call("_process", 0.15)
	var before: Dictionary = host.call("get_runtime_status")
	var alphas_before: Array = before.get("backdrop_plate_alphas", [])
	host.call("set_character", third)
	var after: Dictionary = host.call("get_runtime_status")
	var alphas_after: Array = after.get("backdrop_plate_alphas", [])
	_expect(alphas_before.size() == 2 and alphas_after.size() == 3, "an interrupted crossfade keeps both old plates and adds the new one (%d → %d)" % [alphas_before.size(), alphas_after.size()])
	if alphas_before.size() == 2 and alphas_after.size() == 3:
		_expect(absf(float(alphas_after[0]) - float(alphas_before[0])) < 0.0005 and absf(float(alphas_after[1]) - float(alphas_before[1])) < 0.0005 and float(alphas_after[2]) == 0.0, "re-selecting mid-fade changes no plate alpha on the switch frame (%s → %s)" % [str(alphas_before), str(alphas_after)])
	_expect(int(after.get("mandala_plate_count", 0)) == 3, "the mandala ring stack follows the same model (%d)" % int(after.get("mandala_plate_count", 0)))
	# 코덱스 리뷰 P2-2: 완료 직전 옛 판 알파 ≈ 0, 총 덮임률은 완료 전후 모두 목표(0.88)와 같다 → 숨겨도 밝기가 안 튄다.
	host.call("_process", CharacterSelectPreviewVfxHost.BACKDROP_CROSSFADE_SECONDS - 0.001)
	var near_end: Dictionary = host.call("get_runtime_status")
	var near_alphas: Array = near_end.get("backdrop_plate_alphas", [])
	_expect(near_alphas.size() == 3 and float(near_alphas[0]) < 0.001 and float(near_alphas[1]) < 0.001 and absf(float(near_end.get("backdrop_coverage", 0.0)) - CharacterSelectPreviewVfxHost.BACKPLATE_TARGET_ALPHA) < 0.0005, "1ms before completion the old plates are already at alpha ~0 and coverage is the target (%s, %.4f)" % [str(near_alphas), float(near_end.get("backdrop_coverage", 0.0))])
	host.call("_process", 0.002)
	var done: Dictionary = host.call("get_runtime_status")
	_expect(int(done.get("backdrop_plate_count", 0)) == 1 and absf(float(done.get("backdrop_coverage", 0.0)) - CharacterSelectPreviewVfxHost.BACKPLATE_TARGET_ALPHA) < 0.0005 and not bool(done.get("previous_backplate_visible", true)), "completion drops the old plates without changing coverage (%s)" % str(done.get("backdrop_plate_alphas", [])))
	# 코덱스 리뷰 P2 후속-2: 진행 중 같은 주인공의 자료가 다시 오면(LANGUAGE 변경 경로) 페이드는 그대로 이어진다.
	host.call("set_character", first)
	host.call("_process", 0.15)
	var mid_fade: Dictionary = host.call("get_runtime_status")
	host.call("set_character", first)
	var refreshed: Dictionary = host.call("get_runtime_status")
	_expect(refreshed.get("backdrop_plate_weights", []) == mid_fade.get("backdrop_plate_weights", []) and is_equal_approx(float(refreshed.get("backdrop_crossfade", 1.0)), float(mid_fade.get("backdrop_crossfade", 0.0))) and int(refreshed.get("backdrop_plate_count", 0)) == 2, "re-sending the same character mid-fade neither resets nor restarts the crossfade (%s → %s)" % [str(mid_fade.get("backdrop_plate_weights", [])), str(refreshed.get("backdrop_plate_weights", []))])
	# 코덱스 리뷰 P2 후속-1(호스트): 로스터 전원을 0.1초 간격으로 두 바퀴 돌아도 판은 버려지지 않는다(텍스처별 몫 보존·판 ≤ 배경 수).
	var roster_ids: Array = []
	for character_value in characters:
		if character_value is Dictionary:
			roster_ids.append(character_value)
	var max_plates := 0
	for cycle in range(2):
		for character_value in roster_ids:
			var before_cycle: Dictionary = host.call("get_runtime_status")
			var shares_before := _texture_shares(before_cycle)
			host.call("set_character", character_value)
			var after_cycle: Dictionary = host.call("get_runtime_status")
			var shares_after := _texture_shares(after_cycle)
			# 새 판(몫 0)을 빼면, 텍스처별 몫은 교체 전과 같아야 한다(버린 판 없음·합친 몫 보존).
			var preserved := true
			for texture_id in shares_before:
				preserved = preserved and absf(float(shares_after.get(texture_id, -1.0)) - float(shares_before[texture_id])) < 0.000001
			_expect(preserved, "every roster switch keeps each texture's visible share (%s → %s)" % [str(shares_before), str(shares_after)])
			max_plates = maxi(max_plates, int(after_cycle.get("backdrop_plate_count", 0)))
			host.call("_process", 0.1)
	_expect(max_plates <= CrossfadeModel.MAX_PLATES and max_plates <= roster_ids.size() + 1, "cycling the roster twice never exceeds the distinct-backdrop count (%d plates)" % max_plates)
	host.call("clear_runtime_state")
	host.free()
	# 화면: 교체 직후 프리뷰는 아래에서 떠오르며 투명, 0.55초 뒤 제자리·불투명.
	var screen_source: String = FileAccess.get_file_as_string(SCREEN_PATH)
	_expect(screen_source.contains("preview.modulate = Color(1.0, 1.0, 1.0, reveal)") and screen_source.contains("CharacterSelectLayout.SWITCH_REVEAL_RISE_PX * (1.0 - reveal)"), "the hero preview fades in and rises on a switch")
	_expect(screen_source.contains("_draw_full_body_live2d_pages(page_records_value as Array, inner_rect, character, reveal_modulate)"), "the rail art fades in with the same reveal")


# 상태의 판 텍스처 id → 몫 (같은 텍스처는 합산).
func _texture_shares(status: Dictionary) -> Dictionary:
	var shares: Dictionary = {}
	var ids: Array = status.get("backdrop_plate_texture_ids", [])
	var weights: Array = status.get("backdrop_plate_weights", [])
	for index in range(mini(ids.size(), weights.size())):
		if float(weights[index]) <= 0.0:
			continue
		shares[ids[index]] = float(shares.get(ids[index], 0.0)) + float(weights[index])
	return shares


# 누적 가중치 모델(순수): 덮임률 불변, 몫 합 1, 재선택 시 얼림, 판 상한.
func _crossfade_continuity_contract() -> void:
	var model: RefCounted = CrossfadeModel.new()
	var a := ImageTexture.new()
	var b := ImageTexture.new()
	var c := ImageTexture.new()
	model.begin(a)
	_expect(model.plate_count() == 1 and not model.is_crossfading() and is_equal_approx(float(model.plate_alphas(0.88)[0]), 0.88), "a single plate draws at the target coverage")
	model.switch_to(b)
	var start_alphas: Array = model.plate_alphas(0.88)
	_expect(start_alphas.size() == 2 and is_equal_approx(float(start_alphas[0]), 0.88) and float(start_alphas[1]) == 0.0, "the switch frame keeps the old plate exactly as it was (%s)" % str(start_alphas))
	var max_drift := 0.0
	var previous_new_alpha := 0.0
	for step in range(1, 116):
		model.advance(0.01, 1.1)
		var alphas: Array = model.plate_alphas(0.88)
		max_drift = maxf(max_drift, absf(CrossfadeModel.total_coverage(alphas) - 0.88))
		var weights: Array = model.effective_weights()
		var weight_sum := 0.0
		for weight in weights:
			weight_sum += float(weight)
		max_drift = maxf(max_drift, absf(weight_sum - 1.0))
		if alphas.size() == 2:
			_expect(float(alphas[1]) >= previous_new_alpha - 0.000001, "the incoming plate only ever brightens (step %d)" % step)
			previous_new_alpha = float(alphas[1])
	_expect(max_drift < 0.0005, "coverage stays at the target and weights sum to 1 through the whole fade (drift %.6f)" % max_drift)
	_expect(model.plate_count() == 1 and model.top_texture() == b, "the fade settles on the new plate alone")
	# 재선택: 0.15초 시점의 몫을 얼린다.
	model.switch_to(c)
	model.advance(0.15, 1.1)
	var mid_weights: Array = model.effective_weights()
	model.switch_to(a)
	var frozen: Array = model.effective_weights()
	_expect(frozen.size() == 3 and absf(float(frozen[0]) - float(mid_weights[0])) < 0.000001 and absf(float(frozen[1]) - float(mid_weights[1])) < 0.000001 and float(frozen[2]) == 0.0, "re-selecting mid-fade freezes the visible mix as the new starting point (%s → %s)" % [str(mid_weights), str(frozen)])
	# 코덱스 리뷰 P2 후속-1: 같은 텍스처의 몫은 합쳐진다(a 가 옛 판과 새 판에 함께 있을 때 → 한 판).
	var dedup: RefCounted = CrossfadeModel.new()
	dedup.begin(a)
	dedup.switch_to(b)
	dedup.advance(0.3, 1.1)
	dedup.switch_to(a)
	dedup.advance(0.3, 1.1)
	var before_dedup: Array = dedup.effective_weights()
	var a_share := float(before_dedup[0]) + float(before_dedup[2])
	dedup.switch_to(c)
	var after_dedup: Array = dedup.effective_weights()
	_expect(dedup.plate_count() == 3 and (dedup.get("textures") as Array).count(a) == 1 and absf(float(after_dedup[1]) - a_share) < 0.000001 and absf(float(after_dedup[0]) - float(before_dedup[1])) < 0.000001, "re-selecting a character already in the stack merges its share instead of adding a plate (%s → %s)" % [str(before_dedup), str(after_dedup)])
	# 리뷰 재현: 판 넷이 25% 씩인 상태에서 다섯째를 고르면 어떤 판도 버려지지 않는다.
	var quarter: RefCounted = CrossfadeModel.new()
	var plates: Array[Texture2D] = [ImageTexture.new(), ImageTexture.new(), ImageTexture.new(), ImageTexture.new(), ImageTexture.new()]
	quarter.begin(plates[0])
	for index in range(1, 4):
		quarter.switch_to(plates[index])
		# 새 판의 몫이 정확히 1/(index+1) 이 되도록 진행도를 역산(곡선은 smoothstep).
		var target_share := 1.0 / float(index + 1)
		var linear := 0.0
		for step in range(1, 2001):
			linear = float(step) / 2000.0
			if CrossfadeModel.crossfade_curve(linear) >= target_share:
				break
		quarter.set("progress", linear)
	var quarters: Array = quarter.effective_weights()
	var quarters_ok := quarters.size() == 4
	for weight in quarters:
		quarters_ok = quarters_ok and absf(float(weight) - 0.25) < 0.002
	_expect(quarters_ok, "the review fixture reaches four plates at ~25%% each (%s)" % str(quarters))
	quarter.switch_to(plates[4])
	var fifth: Array = quarter.effective_weights()
	var fifth_ok := fifth.size() == 5 and float(fifth[4]) == 0.0
	for index in range(4):
		fifth_ok = fifth_ok and absf(float(fifth[index]) - float(quarters[index])) < 0.000001
	_expect(fifth_ok, "selecting a fifth character keeps all four visible plates untouched (%s → %s)" % [str(quarters), str(fifth)])
	# 상한(8)은 서로 다른 텍스처가 8장을 넘을 때만: 9장째에서 가장 작은 몫 하나만 버린다(로스터 > 8 의 최후 수단).
	var many: RefCounted = CrossfadeModel.new()
	many.begin(ImageTexture.new())
	for index in range(9):
		many.switch_to(ImageTexture.new())
		many.advance(0.05, 1.1)
	var capped: Array = many.effective_weights()
	var capped_sum := 0.0
	for weight in capped:
		capped_sum += float(weight)
	_expect(many.plate_count() == CrossfadeModel.MAX_PLATES and absf(capped_sum - 1.0) < 0.000001, "beyond %d distinct textures the smallest share is the only casualty (%d)" % [CrossfadeModel.MAX_PLATES, many.plate_count()])
	var model_source: String = FileAccess.get_file_as_string("res://scripts/ui/character_select_backdrop_crossfade_model.gd")
	_expect(model_source.contains("const MAX_PLATES := 8") and model_source.contains("kept_textures.find(textures[index])"), "the model caps at 8 plates and merges duplicate textures")
	var host_source: String = FileAccess.get_file_as_string("res://scripts/ui/character_select_preview_vfx_host.gd")
	_expect(host_source.contains("if changed or _backplate_stack.is_empty():") and host_source.contains("res://shaders/character_select_plate_stack.gdshader"), "the host keeps same-id refreshes out of the stack and composites plates in the stack shader")
	model.advance(1.1, 1.1)
	# 완료 순간: 옛 판 알파 0 → 숨겨도 합성 불변.
	model.advance(1.1, 1.1)
	_expect(model.plate_count() == 1 and is_equal_approx(CrossfadeModel.total_coverage(model.plate_alphas(0.96)), 0.96), "completion keeps the coverage at the (hover-lifted) target")


func _snapshot_settings_file(path: String) -> Dictionary:
	var had_original := FileAccess.file_exists(path)
	var original_bytes := PackedByteArray()
	if had_original:
		original_bytes = FileAccess.get_file_as_bytes(path)
	return {"had": had_original, "bytes": original_bytes}


func _restore_language_settings_snapshot() -> void:
	if _language_settings_snapshot.is_empty():
		return
	if bool(_language_settings_snapshot.get("had", false)):
		var file := FileAccess.open(LanguageSettings.SETTINGS_PATH, FileAccess.WRITE)
		if file != null:
			file.store_buffer(_language_settings_snapshot.get("bytes", PackedByteArray()))
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LanguageSettings.SETTINGS_PATH))
	LanguageSettings.reset_cache_for_tests()
	LanguageSettings.apply_saved_language()


func screen_source_has_compact_title_owner() -> bool:
	return FileAccess.get_file_as_string(SCREEN_PATH).contains("CharacterSelectLayout.compact_header_title_width(view_size)")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
