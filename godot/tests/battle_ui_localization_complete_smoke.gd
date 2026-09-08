extends SceneTree

const LS := preload("res://scripts/core/language_settings.gd")
const COPY := preload("res://scripts/core/battle_ui_localization.gd")
const SETTLEMENT := preload("res://scripts/core/defeat_settlement_screen.gd")
const LOBBY := preload("res://scenes/online_lobby.tscn")
const LOBBY_SCRIPT := preload("res://scripts/ui/online_lobby_scene.gd")
const GUARDIANS := preload("res://scripts/lingpet/lingpet_catalog.gd")
const ENHANCE := preload("res://scripts/lingpet/lingpet_guardian_enhance_offer_engine.gd")
const RESULT := preload("res://scripts/lingpet/lingpet_guardian_enhance_result_detail.gd")
const ACQUIRE := preload("res://scripts/hud/lingpet_acquire_cutin_overlay_host.gd")

var _failures: Array[String] = []
var _outputs := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var placeholders := RegEx.new()
	placeholders.compile("%[ds]")
	var settlement := SETTLEMENT.new()
	var acquire := ACQUIRE.new()
	for locale: String in LS.SUPPORTED_LANGUAGES:
		LS.set_test_locale_override(locale)
		for source: String in COPY.TEXT:
			var translated := LS.translate_text(source)
			_expect(not translated.is_empty() and (locale == "ko" or not _hangul(translated)), locale + " untranslated " + source)
			_expect(_tokens(placeholders, source) == _tokens(placeholders, translated), locale + " lost format arguments " + source)
			_outputs += 1
		var lobby: Control = LOBBY.instantiate()
		root.add_child(lobby)
		await process_frame
		_verify_controls(lobby, locale)
		lobby.address_input.text = "invalid address"
		lobby._on_join_pressed()
		_expect(lobby.status_label.text == LS.translate_text("접속할 LAN 또는 Tailscale IP를 입력하세요."), locale + " invalid address feedback")
		_expect(not lobby._transitioning, "invalid address must not request a match")
		_expect(int(lobby.port_input.value) == 24777, "locale changed protocol port")
		lobby.queue_free()
		await process_frame
		for stage_id in range(1, 7):
			_expect(locale == "ko" or not _hangul(settlement._get_stage_boss_name(stage_id)), locale + " untranslated settlement boss " + str(stage_id))
		_expect(settlement._get_stage_boss_name(99) == LS.translate_text("스테이지 %d 보스") % 99, locale + " dynamic unknown stage")
		_expect(settlement._format_labels([]) == LS.translate_text("없음"), locale + " empty settlement list")
		var long_text := LS.translate_text("광장의 보유 골드 %dG + 이번 도전 골드 %dG") % [12345, 6789]
		var lines: Array = settlement._wrap_summary_line(long_text, 330.0, ThemeDB.fallback_font, 12)
		_expect("".join(lines).replace(" ", "") == long_text.replace(" ", ""), locale + " settlement wrap lost text")
		for pet_id: String in GUARDIANS.get_pet_ids():
			acquire._sync_assets_for_pet(pet_id)
			_expect(acquire._title_text == LS.translate_text(GUARDIANS.get_display_name(pet_id)), locale + " acquisition title " + pet_id)
			for skill: Dictionary in GUARDIANS.get_active_skill_pool(pet_id):
				var id := str(skill["id"])
				var detail: Dictionary = RESULT.build({"type": "active_skill"}, pet_id, {}, {}, {}, {"active_skill_ids": [id], "active_skill_levels": {id: 2}})
				for kind: String in ["skill_level", "skill_unlock"]:
					detail["kind"] = kind
					var feedback := ENHANCE.format_result_feedback({"type": "active_skill"}, detail)
					_expect(feedback.contains(LS.translate_text(str(skill["name"]))), locale + " enhancement skill name")
					_expect(locale == "ko" or not _hangul(feedback), locale + " mixed enhancement feedback " + feedback)
					_outputs += 1
	# Same cached pet must update its title when only the locale changes.
	LS.set_test_locale_override("ko")
	acquire._sync_assets_for_pet("maribo")
	LS.set_test_locale_override("ru")
	acquire._sync_assets_for_pet("maribo")
	_expect(not _hangul(acquire._title_text), "cached acquisition title failed to refresh locale")
	await _verify_negative()
	LS.set_test_locale_override("")
	if not _failures.is_empty():
		for failure in _failures:
			push_error(failure)
		quit(1)
		return
	print("battle_ui_localization_complete_smoke: ok outputs=%d locales=7 removed_translation_red=detected removed_lobby_wiring_red=detected" % _outputs)
	quit(0)


func _verify_controls(node: Node, locale: String) -> void:
	if node is Label or node is Button:
		var visible := str(node.get("text"))
		_expect(locale == "ko" or not _hangul(visible), locale + " untranslated control " + str(node.name))
	for child in node.get_children():
		_verify_controls(child, locale)


func _verify_negative() -> void:
	LS.set_test_locale_override("en")
	var red := GDScript.new()
	var copy_script: Script = COPY
	red.source_code = FileAccess.get_file_as_string(copy_script.resource_path).replace('"도전 종료": [', '"removed_title": [')
	_expect(red.reload() == OK, "removed copy RED compilation")
	_expect(str(red.call("translate_text", "도전 종료", "en")).is_empty(), "removed copy not detected")
	var lobby_red := GDScript.new()
	var lobby_script: Script = LOBBY_SCRIPT
	lobby_red.source_code = FileAccess.get_file_as_string(lobby_script.resource_path).replace('\t_localize_controls($CenterPanel)\n', '')
	_expect(lobby_red.reload() == OK, "removed lobby wiring RED compilation")
	var lobby: Control = LOBBY.instantiate()
	lobby.set_script(lobby_red)
	root.add_child(lobby)
	await process_frame
	_expect(_hangul(str(lobby.get_node("CenterPanel/Margin/VBox/Title").text)), "removed production lobby wiring not detected")
	lobby.queue_free()
	await process_frame
	_expect(LS.translate_text("도전 종료") == "Run ended", "RED mutated live copy")


func _tokens(regex: RegEx, text: String) -> Array[String]:
	var result: Array[String] = []
	for found: RegExMatch in regex.search_all(text):
		result.append(found.get_string())
	result.sort()
	return result


func _hangul(text: String) -> bool:
	for index in range(text.length()):
		if text.unicode_at(index) >= 0xAC00 and text.unicode_at(index) <= 0xD7A3:
			return true
	return false


func _expect(value: bool, message: String) -> void:
	if not value:
		_failures.append(message)
