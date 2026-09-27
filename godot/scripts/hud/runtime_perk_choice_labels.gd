extends RefCounted

# Canonical choice rank/effect copy and tooltip rows. Uses the shared text cache.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer
const RuntimePerkTooltipCopy := preload("res://scripts/hud/runtime_perk_tooltip_copy.gd")

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ChosikSocketLocalization := preload("res://scripts/characters/chosik_socket_localization.gd")

const CharacterInfoOverlayPerkPresenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")

const RuntimePerkOverflowDescriptions := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")


func _init(text: OverlayTextRenderer) -> void:
	_text = text


func _perk_stats_for_level(skill: Dictionary, runtime_state: Object = null) -> String:
	var descriptions: Dictionary = _get_dict(skill.get("descriptions", {}))
	if descriptions.is_empty():
		return ""
	var level: int = int(skill.get("level", 1))
	# Effective level may exceed the base cap (transcendent_crown / sage_ring):
	# resolve_stats_text generates the Lv.6+ stat line from the runtime scaling
	# patterns (Korean), falling back to the highest defined level description
	# for unregistered perks and non-Korean locales.
	var stats: String = RuntimePerkOverflowDescriptions.resolve_stats_text_with_polish(
		str(skill.get("id", "")),
		descriptions,
		level,
		runtime_state
	)
	stats = RuntimePerkOverflowDescriptions.append_polish_status(
		stats,
		str(skill.get("id", "")),
		runtime_state
	)
	if stats != "":
		return stats
	var max_level: int = int(skill.get("max_level", 1))
	return str(descriptions.get(max_level, ""))


func _perk_stat_lines(stats: String, detail: String) -> Array:
	var trimmed_stats := stats.strip_edges()
	if trimmed_stats == "" or trimmed_stats == detail.strip_edges():
		return []
	var out: Array = []
	for piece in trimmed_stats.split(",", false):
		var text: String = str(piece).strip_edges()
		if text != "":
			out.append(text)
	return out


func _perk_status_tooltip_stat_entries(skill: Dictionary, runtime_state: Object = null) -> Array:
	var stats := _perk_stats_for_level(skill, runtime_state)
	if stats == "":
		stats = str(skill.get("description", ""))
	return CharacterInfoOverlayPerkPresenter.build_perk_stat_entries(stats, str(skill.get("detail", "")))


func _perk_tooltip_body_rows(body: String, fine_print: String, width: float, line_limit: int) -> Dictionary:
	return RuntimePerkTooltipCopy.append_fine_print(
		_text._wrap_text_px(body, 15, width, line_limit),
		_text._wrap_text_px(fine_print, 15, width, fine_print.length() + 1),
		line_limit
	)


func _level_text(choice: Dictionary) -> String:
	if bool(choice.get("hide_level_text", false)):
		return ""
	var override := str(choice.get("level_text", ""))
	if override != "":
		return override
	# 초식 소켓 강화 카드: "섬영계 3단"(1단은 종파 없이 "1단"). next_level 을 읽어 강화 연출의
	# "이전 ▸ 새 단" 전환이 그대로 돈다.
	if choice.has("chosik_socket_tier"):
		return _chosik_socket_level_text(choice)
	if bool(choice.get("is_physique_training", false)):
		return LanguageSettings.translate_text("기초 수련")
	if bool(choice.get("is_gold_conversion", false)):
		return LanguageSettings.translate_text("골드")
	if bool(choice.get("is_instant", false)):
		return LanguageSettings.translate_text("즉시")
	# 호란 화기는 무공 비급이 아니라 노획·개조 병기의 밀조도다(병렬 갈래 계약).
	if bool(choice.get("is_weapon_unlock", false)):
		return LanguageSettings.translate_text("밀조도")
	if bool(choice.get("is_skill_manual", false)):
		return LanguageSettings.translate_text("비급")
	if _shows_character_unlock_badge(choice):
		return LanguageSettings.translate_text("비급")
	# 1회성 무공은 경지 대신 태그 — mythic 레어리티는 "절세무공",
	# 그 외는 "고유". 선택 카드와 획득 패널이 같은
	# 라우팅(LanguageSettings)을 쓴다.
	return LanguageSettings.format_mugong_rank(choice, int(choice.get("next_level", 1)))


func _chosik_socket_level_text(choice: Dictionary) -> String:
	var tier := int(choice.get("next_level", choice.get("chosik_socket_tier", 1)))
	var branch := str(choice.get("chosik_socket_branch", ""))
	var tier_text := ChosikSocketLocalization.text("tier_short", {"tier": tier})
	if branch.is_empty() or tier <= 1:
		return tier_text
	return "%s %s" % [ChosikSocketLocalization.branch_name(branch), tier_text]


func _long_level_text(choice: Dictionary) -> String:
	var override := str(choice.get("long_level_text", ""))
	if override != "":
		return override
	if choice.has("chosik_socket_tier"):
		return "  (%s)" % _chosik_socket_level_text(choice)
	if bool(choice.get("is_physique_training", false)):
		return "  (%s)" % LanguageSettings.translate_text("기초 수련")
	if bool(choice.get("is_gold_conversion", false)):
		return "  (500골드)"
	if bool(choice.get("is_instant", false)):
		return "  (즉시 효과)"
	if bool(choice.get("is_weapon_unlock", false)):
		return "  (%s)" % LanguageSettings.translate_text("화기 밀조도")
	if bool(choice.get("is_skill_manual", false)):
		return "  (%s)" % LanguageSettings.translate_text("초식 비급")
	if _shows_character_unlock_badge(choice):
		return "  (%s)" % LanguageSettings.translate_text("초식 비급")
	if str(choice.get("rank_tag", "")).strip_edges() != "":
		return "  (%s)" % _level_text(choice)
	if not _is_scaling_perk_choice(choice):
		return "  (%s)" % _level_text(choice)
	return "  (%s)" % LanguageSettings.format_mugong_level_transition(
		int(choice.get("current_level", 0)),
		int(choice.get("next_level", 1)),
		int(choice.get("max_level", 1))
	)


func _is_scaling_perk_choice(choice: Dictionary) -> bool:
	return (
		int(choice.get("max_level", 1)) > 1
		and not bool(choice.get("is_gold_conversion", false))
		and not bool(choice.get("is_instant", false))
		and not bool(choice.get("is_skill_manual", false))
		and not _shows_character_unlock_badge(choice)
	)


func _shows_character_unlock_badge(choice: Dictionary) -> bool:
	return int(choice.get("max_level", 1)) <= 1 and str(choice.get("character_restriction", "")) != ""


func _level_color(choice: Dictionary, unique: bool, alpha: float) -> Color:
	if unique:
		return Color(105.0 / 255.0, 67.0 / 255.0, 18.0 / 255.0, alpha)
	if bool(choice.get("is_gold_conversion", false)):
		return Color(92.0 / 255.0, 68.0 / 255.0, 22.0 / 255.0, alpha)
	if bool(choice.get("is_instant", false)):
		return Color(38.0 / 255.0, 100.0 / 255.0, 82.0 / 255.0, alpha)
	# Warm parchment needs a dark ink rank. The previous yellow 1성/2성 sat too
	# close to the hanji luminance and disappeared during play.
	return Color(76.0 / 255.0, 50.0 / 255.0, 28.0 / 255.0, alpha)


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}
