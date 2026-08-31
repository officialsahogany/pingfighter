extends SceneTree

const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const Stage2ArachneBossState := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")
const Stage2MolewangBossState := preload("res://scripts/stages/stage2/stage2_molewang_boss_state.gd")
const Stage3AliceBossState := preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd")
const Stage3TeddyBearBossState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")

const STAGE2_RENDERER_PATH := "res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd"
const STAGE3_RENDERER_PATH := "res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd"
const HUD_SPEC_PATH := "res://scripts/stages/common/boss_skill_card_hud_spec.gd"
const TARGETS := {
	"arachne": {
		"stage": 2,
		"boss_name": "거미각시",
		"source_path": "res://scripts/stages/stage2/stage2_arachne_boss_state.gd",
		"skills": {
			"web_trap": "거미줄발사",
			"web_rescue": "실공묶기",
			"spider_rage": "연쇄거미줄발사",
		},
		"legacy_labels": ["거미줄 장판", "거미줄 구출", "분노 거미줄", "천라" + "주망", "견사" + "회수", "혈주" + "망진"],
	},
	"molewang": {
		"stage": 2,
		"boss_name": "지굴왕",
		"source_path": "res://scripts/stages/stage2/stage2_molewang_boss_state.gd",
		"skills": {
			"tunnel_raid": "땅굴파기",
			"spinning_claw": "할퀴기",
			"friend_moles": "지굴원군",
		},
		"legacy_labels": ["땅굴 습격", "회전발톱", "친구두더지", "지맥잠행", "선조율풍"],
	},
	"alice": {
		"stage": 3,
		"boss_name": "옥토선자",
		"source_path": "res://scripts/stages/stage3/stage3_alice_boss_state.gd",
		"skills": {
			"mirror_world": "경화수월",
			"size_shift": "여의변화",
			"rabbit_projectile": "옥토비탄",
		},
		"legacy_labels": ["거울 세계", "사이즈 시프트", "토끼 투사체"],
	},
	"teddy_bear": {
		"stage": 3,
		"boss_name": "포웅귀",
		"source_path": "res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd",
		"skills": {
			"cotton_throw": "면운산화",
			"cotton_bomb": "면화폭뢰",
			"deadly_hug": "사혼포옹",
			"heart_beam": "심광충파",
		},
		"legacy_labels": ["솜뭉치 투척", "솜뭉치 폭탄", "죽음의 포옹", "하트 빔"],
	},
}
const EXPECTED_LOCALIZED_NAMES := {
	"ko": {
		"거미줄발사": "거미줄발사", "실공묶기": "실공묶기", "연쇄거미줄발사": "연쇄거미줄발사",
		"땅굴파기": "땅굴파기", "할퀴기": "할퀴기", "지굴원군": "지굴원군",
		"경화수월": "경화수월", "여의변화": "여의변화", "옥토비탄": "옥토비탄",
		"면운산화": "면운산화", "면화폭뢰": "면화폭뢰", "사혼포옹": "사혼포옹", "심광충파": "심광충파",
	},
	"en": {
		"거미줄발사": "Web Shot", "실공묶기": "Silken Ball Bind", "연쇄거미줄발사": "Chain Web Shot",
		"땅굴파기": "Tunnel Dig", "할퀴기": "Claw Swipe", "지굴원군": "Burrow Reinforcements",
		"경화수월": "Flowers in a Mirror, Moon on Water", "여의변화": "Willed Transformation", "옥토비탄": "Jade Rabbit Missile",
		"면운산화": "Cottoncloud Scatterbloom", "면화폭뢰": "Cottonflower Thunderbomb", "사혼포옹": "Dead Soul Embrace", "심광충파": "Heartlight Shockwave",
	},
	"zh": {
		"거미줄발사": "蛛网发射", "실공묶기": "蛛丝缚球", "연쇄거미줄발사": "连锁蛛网发射",
		"땅굴파기": "挖地道", "할퀴기": "爪击", "지굴원군": "地窟援军",
		"경화수월": "镜花水月", "여의변화": "如意变化", "옥토비탄": "玉兔飞弹",
		"면운산화": "绵云散花", "면화폭뢰": "绵花爆雷", "사혼포옹": "死魂抱拥", "심광충파": "心光冲波",
	},
	"ja": {
		"거미줄발사": "クモの巣発射", "실공묶기": "糸でボール縛り", "연쇄거미줄발사": "連続クモの巣発射",
		"땅굴파기": "穴掘り", "할퀴기": "ひっかき", "지굴원군": "地窟援軍",
		"경화수월": "鏡花水月", "여의변화": "如意変化", "옥토비탄": "玉兎飛弾",
		"면운산화": "綿雲散花", "면화폭뢰": "綿花爆雷", "사혼포옹": "死魂抱擁", "심광충파": "心光衝波",
	},
	"es": {
		"거미줄발사": "Disparo de telaraña", "실공묶기": "Atadura de bola con hilo", "연쇄거미줄발사": "Disparo encadenado de telaraña",
		"땅굴파기": "Excavar túnel", "할퀴기": "Zarpazo", "지굴원군": "Refuerzos de la madriguera",
		"경화수월": "Flores en el espejo, luna en el agua", "여의변화": "Transformación a voluntad", "옥토비탄": "Proyectil del Conejo de Jade",
		"면운산화": "Floración de nube de algodón", "면화폭뢰": "Trueno explosivo de algodón", "사혼포옹": "Abrazo del alma muerta", "심광충파": "Onda de choque del corazón",
	},
	"pt-BR": {
		"거미줄발사": "Disparo de Teia", "실공묶기": "Amarra de Bola com Fio", "연쇄거미줄발사": "Disparo em Cadeia de Teia",
		"땅굴파기": "Escavar Túnel", "할퀴기": "Golpe de Garra", "지굴원군": "Reforços da Toca",
		"경화수월": "Flor no Espelho, Lua na Água", "여의변화": "Transformação à Vontade", "옥토비탄": "Projétil do Coelho de Jade",
		"면운산화": "Florescer da Nuvem de Algodão", "면화폭뢰": "Trovão Explosivo de Algodão", "사혼포옹": "Abraço da Alma Morta", "심광충파": "Onda de Choque do Coração",
	},
	"ru": {
		"거미줄발사": "Выстрел паутиной", "실공묶기": "Опутывание мяча нитью", "연쇄거미줄발사": "Цепной выстрел паутиной",
		"땅굴파기": "Рытьё туннеля", "할퀴기": "Удар когтями", "지굴원군": "Подземное подкрепление",
		"경화수월": "Цветок в зеркале, луна в воде", "여의변화": "Преображение по воле", "옥토비탄": "Снаряд Нефритового Кролика",
		"면운산화": "Россыпь хлопковых облаков", "면화폭뢰": "Хлопковая гром-бомба", "사혼포옹": "Объятие мёртвой души", "심광충파": "Ударная волна света сердца",
	},
}
const EXPECTED_MOLEWANG_SPEECH := {
	"ko": {"땅굴파기!": "땅굴파기!", "할퀴기!": "할퀴기!"},
	"en": {"땅굴파기!": "Tunnel Dig!", "할퀴기!": "Claw Swipe!"},
	"zh": {"땅굴파기!": "挖地道！", "할퀴기!": "爪击！"},
	"ja": {"땅굴파기!": "穴掘り！", "할퀴기!": "ひっかき！"},
	"es": {"땅굴파기!": "¡Excavar túnel!", "할퀴기!": "¡Zarpazo!"},
	"pt-BR": {"땅굴파기!": "Escavar Túnel!", "할퀴기!": "Golpe de Garra!"},
	"ru": {"땅굴파기!": "Рытьё туннеля!", "할퀴기!": "Удар когтями!"},
}
const EXPECTED_SKILL_COUNT := 13
const EXPECTED_LEG_COUNT := 9
const ALICE_MIRROR_COPY := {
	"ko": ["경화수월!", "경화수월의 경지로 들라..", "실상과 허상이 뒤바뀌리라..", "어느 쪽이 참인지 알겠느냐..?"],
	"en": ["Flowers in a Mirror, Moon on Water!", "Enter the realm of mirror and moon..", "Truth and illusion shall trade places..", "Can you tell which side is real..?"],
	"zh": ["镜花水月!", "踏入镜花水月之境吧..", "实相与幻象将彼此倒转..", "你可分得清哪边是真..?"],
	"ja": ["鏡花水月!", "鏡花水月の境地へ入るがよい..", "実相と幻が入れ替わる..", "どちらが真か見抜けるか..?"],
	"es": ["¡Flores en el espejo, luna en el agua!", "Entra en el reino del espejo y la luna..", "La verdad y la ilusión cambiarán de lugar..", "¿Puedes distinguir qué lado es real..?"],
	"pt-BR": ["Flor no Espelho, Lua na Água!", "Entre no reino do espelho e da lua..", "Verdade e ilusão trocarão de lugar..", "Consegue dizer qual lado é real..?"],
	"ru": ["Цветок в зеркале, луна в воде!", "Войди в царство зеркала и луны..", "Явь и иллюзия поменяются местами..", "Сумеешь понять, какая сторона истинна..?"],
}
const ALICE_MIRROR_COPY_KEYS: Array[String] = [
	"stage3.alice.mirror.banner",
	"stage3.alice.mirror.speech.0",
	"stage3.alice.mirror.speech.1",
	"stage3.alice.mirror.speech.2",
]

var _failures: Array[String] = []
var _leg_count := 0


func _init() -> void:
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_verify_production_hud_ids_and_labels()
	_verify_molewang_speech_copy()
	_verify_additional_hud_skills_are_in_scope()
	_verify_tooltip_fallback_consumes_the_live_label()
	_verify_all_seven_locales()
	_verify_alice_mirror_presentation_copy()
	_verify_legacy_labels_left_production_sources()
	_verify_display_only_source_contract()
	_verify_korean_copy_has_no_em_dash()
	LanguageSettings.set_test_locale_override("")
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all variant boss skill-name smoke legs must execute")
	if _failures.is_empty():
		print("variant_boss_skill_name_rebrand_smoke: PASS=%d" % _leg_count)
		print("variant_boss_skill_name_rebrand_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_production_hud_ids_and_labels() -> void:
	_leg_count += 1
	var total_skill_count := 0
	for variant_id_value in TARGETS.keys():
		var variant_id := str(variant_id_value)
		var target: Dictionary = TARGETS[variant_id]
		var state: Object = _state_for_variant(variant_id)
		_expect(state != null, "%s state fixture must exist" % variant_id)
		if state == null:
			continue
		var context: Dictionary = state.call("get_hud_context") as Dictionary
		var stage_id := int(target.get("stage", 0))
		var skills: Array = context.get("stage%d_boss_skill_hud_skills" % stage_id, []) as Array
		var expected_skills: Dictionary = target.get("skills", {}) as Dictionary
		var actual_ids: Array[String] = []
		for skill_value in skills:
			if not skill_value is Dictionary:
				continue
			var skill: Dictionary = skill_value
			var skill_id := str(skill.get("id", ""))
			actual_ids.append(skill_id)
			_expect(expected_skills.has(skill_id), "%s must not publish an unapproved skill id %s" % [variant_id, skill_id])
			_expect(str(skill.get("label", "")) == str(expected_skills.get(skill_id, "")), "%s must publish the approved label for %s" % [variant_id, skill_id])
		var expected_ids: Array[String] = []
		for expected_id_value in expected_skills.keys():
			expected_ids.append(str(expected_id_value))
		actual_ids.sort()
		expected_ids.sort()
		_expect(actual_ids == expected_ids, "%s compatibility skill-id set must remain exact" % variant_id)
		_expect(str(context.get("stage%d_boss_skill_hud_boss_name" % stage_id, "")) == str(target.get("boss_name", "")), "%s must retain its approved boss display name" % variant_id)
		total_skill_count += skills.size()
	_expect(total_skill_count == EXPECTED_SKILL_COUNT, "production HUD contexts must expose all 13 approved skill ids")


func _verify_molewang_speech_copy() -> void:
	_leg_count += 1
	var state := Stage2MolewangBossState.new()
	state.tunnel_active = true
	var context: Dictionary = state.get_hud_context()
	_expect(str(context.get("stage2_boss_skill_hud_speech", "")) == "땅굴파기!", "tunnel_raid speech must expose 땅굴파기 through the live HUD context")
	state.tunnel_active = false
	state.spinning_claw_timer = 0.1
	context = state.get_hud_context()
	_expect(str(context.get("stage2_boss_skill_hud_speech", "")) == "할퀴기!", "spinning_claw speech must expose 할퀴기 through the live HUD context")


func _verify_additional_hud_skills_are_in_scope() -> void:
	_leg_count += 1
	var arachne_skills := _skills_by_id(Stage2ArachneBossState.new().get_hud_context(), 2)
	var molewang_skills := _skills_by_id(Stage2MolewangBossState.new().get_hud_context(), 2)
	_expect(str(arachne_skills.get("spider_rage", {}).get("label", "")) == "연쇄거미줄발사", "spider_rage must expose 연쇄거미줄발사 in the live Arachne HUD")
	_expect(str(molewang_skills.get("friend_moles", {}).get("label", "")) == "지굴원군", "friend_moles must expose 지굴원군 in the live Molewang HUD")


func _verify_tooltip_fallback_consumes_the_live_label() -> void:
	_leg_count += 1
	for variant_id_value in TARGETS.keys():
		var variant_id := str(variant_id_value)
		var target: Dictionary = TARGETS[variant_id]
		var state: Object = _state_for_variant(variant_id)
		var context: Dictionary = state.call("get_hud_context") as Dictionary
		var stage_id := int(target.get("stage", 0))
		for skill_value in context.get("stage%d_boss_skill_hud_skills" % stage_id, []):
			var skill: Dictionary = skill_value as Dictionary
			var tooltip_info: Dictionary = BossSkillCardHudSpec._build_tooltip_info(skill, {})
			_expect(str(tooltip_info.get("name", "")) == str(skill.get("label", "")), "%s tooltip fallback must consume the live label" % str(skill.get("id", "")))
	var stage2_renderer_source := FileAccess.get_file_as_string(STAGE2_RENDERER_PATH)
	var stage3_renderer_source := FileAccess.get_file_as_string(STAGE3_RENDERER_PATH)
	var hud_spec_source := FileAccess.get_file_as_string(HUD_SPEC_PATH)
	_expect(stage2_renderer_source.contains("BossSkillCardHudSpec.draw_skill_tooltip("), "Stage 2 production renderer must route hover labels through the shared tooltip spec")
	_expect(stage3_renderer_source.contains("BossSkillCardHudSpec.draw_skill_tooltip("), "Stage 3 production renderer must route hover labels through the shared tooltip spec")
	_expect(hud_spec_source.contains('skill.get("label"'), "shared production tooltip must retain the live label fallback")
	_expect(hud_spec_source.contains('LanguageSettings.translate_text(str(info.get("name", "")))'), "shared production tooltip must localize the resolved skill name")


func _verify_all_seven_locales() -> void:
	_leg_count += 1
	var locales: Array[String] = LanguageSettings.get_language_options()
	_expect(locales.size() == 7, "skill-name coverage seal must exercise all seven supported locales")
	for locale in locales:
		LanguageSettings.set_test_locale_override(locale)
		var expected: Dictionary = EXPECTED_LOCALIZED_NAMES.get(locale, {}) as Dictionary
		_expect(expected.size() == EXPECTED_SKILL_COUNT, "%s must define all 13 approved skill names" % locale)
		for source_name_value in expected.keys():
			var source_name := str(source_name_value)
			_expect(LanguageSettings.translate_text(source_name) == str(expected.get(source_name, "")), "%s must use the approved %s localization" % [source_name, locale])
		var expected_speech: Dictionary = EXPECTED_MOLEWANG_SPEECH.get(locale, {}) as Dictionary
		_expect(expected_speech.size() == 2, "%s must define both Molewang skill speech translations" % locale)
		for speech_source_value in expected_speech.keys():
			var speech_source := str(speech_source_value)
			_expect(LanguageSettings.translate_text(speech_source) == str(expected_speech.get(speech_source, "")), "%s must use the approved %s speech localization" % [speech_source, locale])
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)


func _verify_alice_mirror_presentation_copy() -> void:
	_leg_count += 1
	var em_dash := String.chr(0x2014)
	var en_dash := String.chr(0x2013)
	var unicode_ellipsis := String.chr(0x2026)
	for locale in LanguageSettings.get_language_options():
		LanguageSettings.set_test_locale_override(locale)
		var expected: Array = ALICE_MIRROR_COPY.get(locale, [])
		_expect(expected.size() == ALICE_MIRROR_COPY_KEYS.size(), "%s must define all four Alice mirror copy entries" % locale)
		for copy_index in range(ALICE_MIRROR_COPY_KEYS.size()):
			var actual := LanguageSettings.translate(ALICE_MIRROR_COPY_KEYS[copy_index])
			_expect(actual == str(expected[copy_index]), "%s Alice mirror copy %d must match the approved localization" % [locale, copy_index])
			_expect(not actual.contains(em_dash) and not actual.contains(en_dash), "%s Alice mirror copy must not use dash punctuation" % locale)
			_expect(not actual.contains(unicode_ellipsis) and not actual.contains("..."), "%s Alice mirror copy must not use ellipsis variants" % locale)
			_expect(not actual.replace("..", "").contains("."), "%s Alice mirror pauses must use exactly two periods" % locale)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)


func _verify_legacy_labels_left_production_sources() -> void:
	_leg_count += 1
	for variant_id_value in TARGETS.keys():
		var variant_id := str(variant_id_value)
		var target: Dictionary = TARGETS[variant_id]
		var source := FileAccess.get_file_as_string(str(target.get("source_path", "")))
		for legacy_label_value in target.get("legacy_labels", []):
			var legacy_label := str(legacy_label_value)
			_expect(not source.contains(legacy_label), "%s production state must not retain legacy display copy %s" % [variant_id, legacy_label])


func _verify_display_only_source_contract() -> void:
	_leg_count += 1
	for variant_id_value in TARGETS.keys():
		var variant_id := str(variant_id_value)
		var target: Dictionary = TARGETS[variant_id]
		var source := FileAccess.get_file_as_string(str(target.get("source_path", "")))
		for skill_id_value in (target.get("skills", {}) as Dictionary).keys():
			var skill_id := str(skill_id_value)
			_expect(source.contains('"%s"' % skill_id), "%s compatibility id must remain in its production owner" % skill_id)
	var molewang_source := FileAccess.get_file_as_string(str(TARGETS["molewang"].get("source_path", "")))
	_expect(molewang_source.contains('return "땅굴파기!"'), "Molewang tunnel speech must retain the approved display copy")
	_expect(molewang_source.contains('return "할퀴기!"'), "Molewang claw speech must retain the approved display copy")


func _verify_korean_copy_has_no_em_dash() -> void:
	_leg_count += 1
	var em_dash := String.chr(0x2014)
	var en_dash := String.chr(0x2013)
	for target_value in TARGETS.values():
		var target: Dictionary = target_value
		for label_value in (target.get("skills", {}) as Dictionary).values():
			var label := str(label_value)
			_expect(not label.contains(em_dash) and not label.contains(en_dash), "%s must not use an em dash or en dash" % label)


func _state_for_variant(variant_id: String) -> Object:
	match variant_id:
		"arachne":
			return Stage2ArachneBossState.new()
		"molewang":
			return Stage2MolewangBossState.new()
		"alice":
			return Stage3AliceBossState.new()
		"teddy_bear":
			return Stage3TeddyBearBossState.new()
	return null


func _skills_by_id(context: Dictionary, stage_id: int) -> Dictionary:
	var result := {}
	for skill_value in context.get("stage%d_boss_skill_hud_skills" % stage_id, []):
		if skill_value is Dictionary:
			var skill: Dictionary = skill_value
			result[str(skill.get("id", ""))] = skill
	return result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
