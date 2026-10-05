extends SceneTree

# expect-zero-object-leaks

const CharacterSelectScene := preload("res://scenes/character_select.tscn")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const CharacterSelectPrewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const CharacterLive2DFrameTiming := preload("res://scripts/ui/character_live2d_frame_timing.gd")
const GameSelectionState := preload("res://scripts/core/game_selection_state.gd")
const BattleSceneStartupController := preload("res://scripts/core/battle_scene_startup_controller.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const MainMenuAudioController := preload("res://scripts/audio/main_menu_audio_controller.gd")

# 캐릭터 선택 BGM = 메뉴 흐름 공유 트랙(조선의 달북) — 경로 단일 소스는
# main_menu_audio_controller.
const CHARACTER_SELECT_BGM_PATH := MainMenuAudioController.MAIN_MENU_BGM_PATH


class FakeBattleOwner:
	extends Node

	var data: Dictionary = {}

	func _get(property: StringName) -> Variant:
		return data.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		data[str(property)] = value
		return true

	func queue_redraw() -> void:
		pass


var failure_count: int = 0
var ran: bool = false


func _process(_delta: float) -> bool:
	if ran:
		return false
	ran = true
	_run()
	return false


func _run() -> void:
	@warning_ignore("shadowed_variable_base_class")
	var root: Window = get_root()
	var state: Node = _get_or_create_selection_state(root)
	var characters: Array = CharacterSelectData.get_characters()
	var smasher: Dictionary = _find_character(characters, "ufo_player")
	var commando: Dictionary = _find_character(characters, "soldier")
	var baltor: Dictionary = _find_character(characters, "blacksmith")
	var optimus: Dictionary = _find_character(characters, "optimus")
	var viper: Dictionary = _find_character(characters, "viper")
	_expect(not smasher.is_empty(), "character data should include smasher")
	_expect(not commando.is_empty(), "character data should include commando")
	_expect(not baltor.is_empty(), "character data should include baltor")
	_expect(not optimus.is_empty(), "character data should include optimus")
	_expect(not viper.is_empty(), "character data should include viper")
	_expect(str(smasher.get("character_name", "")) == "한미량", "Smasher select card should expose Han Miryang as the character name")
	_expect(str(commando.get("character_name", "")) == "호란", "Commando select card should expose Horan as the character name")
	_expect(str(commando.get("name_latin", "")) == "HORAN", "Commando select card should expose HORAN as the Latin character name")
	_expect(str(baltor.get("character_name", "")) == "벼리", "Baltor select card should expose Byeori as the character name")
	_expect(str(optimus.get("character_name", "")) == "이오", "Optimus select card should expose Io as the character name")
	_expect(str(viper.get("character_name", "")) == "세린", "Viper select card should expose Serin as the character name")
	_expect(str(viper.get("name", "")) == "독영객" and str(viper.get("class_name", "")) == "독영객", "Serin select surfaces should use the Dokyeong Rogue class while retaining the viper runtime id")
	_expect(str(LanguageSettingsData.CHARACTER_EN["viper"].get("class_name", "")) == "Dokyeong Rogue", "English character data should localize Serin's Dokyeong Rogue class")
	_expect(str(LanguageSettingsData.CHARACTER_ZH["viper"].get("class_name", "")) == "毒影客", "Chinese character data should localize Serin's Dokyeong Rogue class")
	_expect(str(LanguageSettingsData.CHARACTER_JA["viper"].get("class_name", "")) == "毒影客", "Japanese character data should localize Serin's Dokyeong Rogue class")
	_expect(str(LanguageSettingsData.CHARACTER_ES["viper"].get("class_name", "")) == "Pícara Dokyeong", "Spanish character data should localize Serin's Dokyeong Rogue class")
	_expect(str(LanguageSettingsData.CHARACTER_PT_BR["viper"].get("class_name", "")) == "Andarilha Dokyeong", "Brazilian Portuguese character data should localize Serin's Dokyeong Rogue class")
	_expect(str(LanguageSettingsData.CHARACTER_RU["viper"].get("class_name", "")) == "Странница Докён", "Russian character data should localize Serin's Dokyeong Rogue class")
	_expect(str(LanguageSettingsData.EXACT_TEXT_EN.get("독영객", "")) == "Dokyeong Rogue" and str(LanguageSettingsData.EXACT_TEXT_ZH.get("독영객", "")) == "毒影客" and str(LanguageSettingsData.EXACT_TEXT_JA.get("독영객", "")) == "毒影客", "direct class-label translation should cover English, Chinese, and Japanese")
	_expect(str(LanguageSettingsData.EXACT_TEXT_ES.get("독영객", "")) == "Pícara Dokyeong" and str(LanguageSettingsData.EXACT_TEXT_PT_BR_OVERRIDES.get("독영객", "")) == "Andarilha Dokyeong" and str(LanguageSettingsData.EXACT_TEXT_RU_OVERRIDES.get("독영객", "")) == "Странница Докён", "direct class-label translation should cover Spanish, Brazilian Portuguese, and Russian")
	_expect(str(smasher.get("class_name", "")) == "신계 · 격령사", "Han Miryang select card should use the approved celestial spirit-striker class")
	_expect(str(commando.get("class_name", "")) == "산군포수", "Horan select card should use Sangun Gunner as the class name")
	_expect(str(baltor.get("class_name", "")) == "야장", "벼리 select card should show 야장 as the class name")
	_expect(str(optimus.get("class_name", "")) == "옵티머스", "Optimus select card should keep Optimus as the class name")
	_expect(bool(smasher.get("unlocked", false)), "Smasher should remain playable from a fresh character-select state")
	_expect(bool(commando.get("unlocked", false)), "Commando should remain playable from a fresh character-select state")
	_expect(bool(baltor.get("unlocked", false)), "벼리 should be playable from a fresh character-select state (unlocked 2026-09-27)")
	_expect(not bool(optimus.get("unlocked", true)), "Io should start locked until explicitly unlocked")
	_expect(bool(viper.get("unlocked", false)), "Viper should remain playable from a fresh character-select state")
	var rena_cutline_ratio: float = float(commando.get("live2d_card_cutline_ratio", -1.0))
	_expect(is_equal_approx(rena_cutline_ratio, 0.79), "Rena should define the shared character-select bottom cutline baseline")
	_expect(is_equal_approx(float(smasher.get("live2d_card_cutline_ratio", -1.0)), rena_cutline_ratio), "smasher preview bottom cutline should match Rena")
	_expect(is_equal_approx(float(baltor.get("live2d_card_cutline_ratio", -1.0)), rena_cutline_ratio), "baltor preview bottom cutline should match Rena")
	_expect(is_equal_approx(float(optimus.get("live2d_card_cutline_ratio", -1.0)), rena_cutline_ratio), "optimus preview bottom cutline should match Rena")
	_expect(is_equal_approx(float(viper.get("live2d_card_cutline_ratio", -1.0)), rena_cutline_ratio), "viper preview bottom cutline should match Rena")
	_expect(
		str(smasher.get("portrait_path", "")).ends_with("han_miryang_ornate_exact5head_v5_upperbody_autosprite_v1_still_hq1024_safe.png"),
		"Han Miryang catalog portrait should share the accepted exact-five-head design"
	)
	_expect(
		str(smasher.get("live2d_preview_still_path", "")).ends_with("han_miryang_b_upperbody_idle_stillmotion194_v6_still.png"),
		"Han Miryang live actor should use the accepted painting-B idle still"
	)
	_expect(
		str(smasher.get("live2d_fullframe_sheet_path", "")).ends_with("han_miryang_ornate_exact5head_v5_upperbody_autosprite_v1_idle_loop49_realesrgan_animev3_hq1024_temporal_e2_residual_r5_global_g17_r8n_rgb_lossless_safe.png"),
		"Han Miryang should retain G17 as the one-sheet rollback"
	)
	_expect(int(smasher.get("live2d_fullframe_cols", 0)) == 5, "smasher AutoSprite idle should use five columns per page")
	_expect(int(smasher.get("live2d_fullframe_rows", 0)) == 5, "smasher AutoSprite idle should use five rows per page")
	_expect(int(smasher.get("live2d_fullframe_count", 0)) == 97, "smasher AutoSprite idle should expose all v46 frames")
	_expect(not bool(smasher.get("live2d_outer_haze_enabled", true)), "Han Miryang should disable the optional outer haze for comparison")
	_expect(str(smasher.get("live2d_outer_haze_style", "")) == "broad_orbit", "Han Miryang should retain the reversible broad-orbit recipe")
	_expect(not bool(smasher.get("live2d_deform_still", true)), "smasher AutoSprite idle should not stack GPU deformation")
	_expect(is_zero_approx(float(smasher.get("live2d_float_bob", 1.0))), "smasher AutoSprite idle should not stack bob")
	_expect(is_zero_approx(float(smasher.get("live2d_float_sway", 1.0))), "smasher AutoSprite idle should not stack sway")
	_expect(is_zero_approx(float(smasher.get("live2d_float_scale", 1.0))), "smasher AutoSprite idle should not stack scale")
	_expect(int(smasher.get("live2d_trim_sample_frame_limit", 0)) == 97, "smasher trim fallback should cover the native Max sequence")
	_expect(smasher.get("live2d_trim_rect", null) is Rect2, "smasher idle preview should have a precomputed trim rect to avoid first-click image scans")
	var smasher_full_body_path := str(smasher.get("full_body_live2d_path", ""))
	var smasher_full_body_sheet_path := str(smasher.get("full_body_live2d_sheet_path", ""))
	_expect(not smasher_full_body_path.contains("optimus"), "smasher should not use the optimus full-body panel asset")
	_expect(not smasher_full_body_sheet_path.contains("optimus"), "smasher should not prewarm or render an optimus full-body sheet")
	_expect(is_equal_approx(float(smasher.get("full_body_live2d_stage_x_scale", 0.0)), 1.0), "Han Miryang full-body rail should preserve the accepted body width")
	_expect(is_equal_approx(float(smasher.get("full_body_live2d_stage_y_scale", 0.0)), 1.0), "Han Miryang full-body rail should preserve the accepted body height")
	var smasher_texture := load(str(smasher.get("portrait_path", ""))) as Texture2D
	_expect(smasher_texture != null, "Han Miryang Hwangyeok left-card portrait should load")
	var smasher_sheet := load(str(smasher.get("live2d_fullframe_sheet_path", ""))) as Texture2D
	_expect(smasher_sheet != null, "smasher immutable clean-alpha master should load")
	_expect(
		str(smasher.get("confirm_intro_sheet_path", "")).ends_with("han_miryang_b_upperbody_click_max193_v19b_page00.png"),
		"Han Miryang confirm should replay the accepted painting-B racket-guard click"
	)
	_expect(str(smasher.get("click_motion_sheet_path", "")) == str(smasher.get("confirm_intro_sheet_path", "")), "Han Miryang preview click should share the accepted confirm reaction")
	_expect(not bool(smasher.get("click_motion_disabled", true)), "Han Miryang preview click reaction should remain enabled")
	_expect_han_miryang_painting_b_set(smasher)
	_expect(smasher.get("live2d_trim_rect", null) == Rect2(142.0, 32.0, 739.0, 957.0), "Han Miryang idle should match the reviewed click-state v46 fixed crop")
	_expect(
		str(smasher.get("confirm_intro_voice_path", "")).ends_with("voice/smasherselect.mp3"),
		"smasher confirm intro should use the unchanged original smasher select voice file"
	)
	_expect(is_equal_approx(float(smasher.get("confirm_intro_voice_delay", -1.0)), 1.45), "Han Miryang confirm voice should start with the speaking mouth in the guard (from about F74 at 1/48 s)")
	_expect(is_equal_approx(float(smasher.get("confirm_intro_voice_volume_db", 0.0)), -6.0), "smasher confirm voice should sit under the character-select BGM without jumping too loud")
	_expect(bool(smasher.get("confirm_intro_exit_flash_enabled", false)), "smasher confirm intro should hide the one-shot-to-battle cut with an exit flash")
	_expect(str(smasher.get("confirm_intro_exit_flash_style", "")) == "burst", "smasher exit flash should use the bright burst style")
	_expect(float(smasher.get("confirm_intro_exit_flash_duration", 0.0)) >= 0.50, "smasher exit flash should sustain the modular VFX through the white wash bridge")
	_expect(float(smasher.get("confirm_intro_exit_flash_white_wash_target", 0.0)) > 0.85, "smasher exit flash should bridge into the next scene with a near-full white wash")
	_expect(float(smasher.get("confirm_intro_exit_flash_field_intensity", 0.0)) > 0.0, "smasher exit flash should expose a field intensity tuning hook")
	_expect(float(smasher.get("confirm_intro_exit_flash_card_intensity", 0.0)) > 0.0, "smasher exit flash should expose a card intensity tuning hook")
	var smasher_voice := load(str(smasher.get("confirm_intro_voice_path", ""))) as AudioStream
	_expect(smasher_voice != null, "smasher confirm intro voice should load")
	var prewarm: Object = CharacterSelectPrewarm.new()
	prewarm.begin("res://scenes/character_select.tscn")
	_expect(
		_prewarm_has_job(prewarm, str(smasher.get("confirm_intro_sheet_path", "")), "Texture2D"),
		"character-select loading screen should prewarm the Han Miryang click/confirm reaction"
	)
	_expect(
		_prewarm_has_job(prewarm, str(smasher.get("confirm_intro_voice_path", "")), "AudioStream"),
		"character-select loading screen should prewarm the smasher confirm intro voice"
	)
	_expect(FileAccess.file_exists(CHARACTER_SELECT_BGM_PATH), "character-select BGM asset should exist")
	_expect(ProjectResourceLoader.load_audio_stream(CHARACTER_SELECT_BGM_PATH) != null, "character-select BGM should load")
	_expect(
		_prewarm_has_job(prewarm, CHARACTER_SELECT_BGM_PATH, "AudioStream"),
		"character-select loading screen should prewarm the character select BGM"
	)
	_expect(
		str(optimus.get("portrait_path", "")).ends_with("optimus_engineer_glasses_manual_fishnet_l2d_samecrop_cutout_v1.png"),
		"optimus portrait should use the accepted engineer glasses manual fishnet cutout"
	)
	_expect(
		str(optimus.get("live2d_preview_still_path", "")).ends_with("optimus_engineer_glasses_manual_fishnet_l2d_samecrop_cutout_v1.png"),
		"optimus preview still should use the accepted engineer glasses manual fishnet cutout"
	)
	_expect(
		str(optimus.get("live2d_fullframe_sheet_path", "")).ends_with("optimus_io_magenta_onebounce_idle_loop64_autosprite_v5_realesrgan_animev3_hq1536_safe.png"),
		"optimus preview should use the one-bounce magenta-clean engineer glasses book AutoSprite loop first"
	)
	_expect(int(optimus.get("live2d_fullframe_cols", 0)) == 8, "optimus preview should use the 8-column smooth runtime sheet")
	_expect(int(optimus.get("live2d_fullframe_rows", 0)) == 8, "optimus preview should use the 8-row smooth runtime sheet")
	_expect(int(optimus.get("live2d_fullframe_count", 0)) == 64, "optimus preview should expose the native 64-frame loop")
	_expect(is_equal_approx(float(optimus.get("live2d_fullframe_interval", 0.0)), 0.050), "optimus preview should use smooth 64-frame breathing cadence")
	_expect(bool(optimus.get("live2d_trim_transparent_source", false)), "optimus cutout loop should trim its transparent source")
	_expect(optimus.get("live2d_trim_rect", null) is Rect2, "optimus idle preview should have a precomputed trim rect")
	var optimus_idle_trim: Rect2 = optimus.get("live2d_trim_rect", Rect2())
	_expect(optimus_idle_trim.size.y >= 1500.0, "optimus smooth idle trim should preserve the padded 1536-cell xfit67 source height")
	_expect(optimus_idle_trim.size.x >= 970.0, "optimus one-bounce idle trim should keep side padding for the right hair tips")
	var optimus_texture := load(str(optimus.get("portrait_path", ""))) as Texture2D
	_expect(optimus_texture != null, "optimus engineer glasses manual cutout asset should load")
	var optimus_sheet := load(str(optimus.get("live2d_fullframe_sheet_path", ""))) as Texture2D
	_expect(optimus_sheet != null, "optimus engineer glasses manual AutoSprite sheet should load")
	_expect(
		_prewarm_has_job(prewarm, str(optimus.get("live2d_fullframe_sheet_path", "")), "Texture2D"),
		"character-select loading screen should prewarm the optimus AutoSprite card loop"
	)
	_expect(
		str(optimus.get("full_body_live2d_sheet_path", "")).ends_with("optimus_fullbody_capsule_mecha_idle_micro_loop49_autosprite_v4_realesrgan_animev3_hq1024_safe.png"),
		"optimus right-side full-body panel should use the regenerated no-racket capsule mecha Live2D loop"
	)
	_expect(int(optimus.get("full_body_live2d_cols", 0)) == 7, "optimus full-body Live2D should use the 7-column runtime sheet")
	_expect(int(optimus.get("full_body_live2d_rows", 0)) == 7, "optimus full-body Live2D should use the 7-row runtime sheet")
	_expect(int(optimus.get("full_body_live2d_count", 0)) == 49, "optimus full-body Live2D should expose the native 49-frame hover loop")
	_expect(optimus.get("full_body_live2d_trim_rect", null) is Rect2, "optimus full-body Live2D should use a precomputed trim rect")
	var optimus_full_body_trim: Rect2 = optimus.get("full_body_live2d_trim_rect", Rect2())
	_expect(optimus_full_body_trim.position.y <= 1.0, "optimus full-body Live2D trim should keep full-height top margin for ears and hair tips")
	_expect(optimus_full_body_trim.size.y >= 1024.0, "optimus full-body Live2D trim should preserve the full source height to avoid top or foot clipping")
	var optimus_full_body_sheet := load(str(optimus.get("full_body_live2d_sheet_path", ""))) as Texture2D
	_expect(optimus_full_body_sheet != null, "optimus full-body Live2D sheet should load")
	_expect(
		_prewarm_has_job(prewarm, str(optimus.get("full_body_live2d_sheet_path", "")), "Texture2D"),
		"restored full-body rail should prewarm the optimus full-body Live2D sheet"
	)
	_expect(
		str(optimus.get("confirm_intro_sheet_path", "")).ends_with("optimus_io_magenta_talk_nozoom_click_loop64_autosprite_v6_realesrgan_animev3_hq1152_safe.png"),
		"optimus confirm intro should use the no-zoom talk read-too book 64-frame click one-shot"
	)
	_expect(int(optimus.get("confirm_intro_cols", 0)) == 8, "optimus confirm intro should use the 8-column smooth runtime sheet")
	_expect(int(optimus.get("confirm_intro_rows", 0)) == 8, "optimus confirm intro should use the 8-row smooth runtime sheet")
	_expect(int(optimus.get("confirm_intro_count", 0)) == 64, "optimus confirm intro should expose the native 64-frame AutoSprite motion")
	_expect(is_equal_approx(float(optimus.get("confirm_intro_interval", 0.0)), 0.060), "optimus confirm intro should use smoother 64-frame click pacing")
	_expect(float(optimus.get("confirm_intro_min_duration", 0.0)) >= 3.95, "optimus confirm intro should hold long enough for the smoother glasses-book reaction")
	_expect(bool(optimus.get("confirm_intro_trim_transparent_source", false)), "optimus confirm intro should trim its transparent source for stable scale")
	_expect(optimus.get("confirm_intro_trim_rect", null) is Rect2, "optimus confirm intro should use a precomputed trim rect")
	var optimus_confirm_trim: Rect2 = optimus.get("confirm_intro_trim_rect", Rect2())
	_expect(optimus_confirm_trim.size.x <= 700.0, "optimus confirm intro trim should keep no-zoom side padding without over-widening the click art")
	_expect(optimus_confirm_trim.size.y >= 1110.0, "optimus confirm intro trim should preserve the padded 1152-cell click crop")
	_expect(not bool(optimus.get("confirm_intro_float_motion_enabled", true)), "optimus confirm intro should not layer runtime bob over the AutoSprite motion")
	_expect(float(optimus.get("confirm_intro_transition_duration", 0.0)) > 0.0, "optimus confirm intro should crossfade from idle")
	_expect(abs(float(optimus.get("confirm_intro_stage_x_offset_ratio", 1.0))) <= 0.001, "optimus confirm intro should stay horizontally aligned with the idle preview")
	_expect(abs(float(optimus.get("confirm_intro_stage_y_offset_ratio", 1.0))) <= 0.001, "optimus confirm intro should stay vertically aligned with the idle preview")
	_expect(
		str(optimus.get("confirm_intro_voice_path", "")).ends_with("voice/optimusselect.mp3"),
		"optimus confirm intro should use the accepted Io select voice"
	)
	_expect(is_equal_approx(float(optimus.get("confirm_intro_voice_delay", 0.0)), 1.00), "optimus confirm voice should wait for the read-too book motion")
	_expect(is_equal_approx(float(optimus.get("confirm_intro_voice_volume_db", 0.0)), -5.0), "optimus confirm voice should sit under the character-select BGM")
	_expect(
		str(optimus.get("click_motion_voice_path", "")).ends_with("voice/optimusselect.mp3"),
		"optimus click Live2D should reuse the accepted Io select voice"
	)
	_expect(is_equal_approx(float(optimus.get("click_motion_voice_delay", 0.0)), 1.00), "optimus click Live2D voice should start 1.0 seconds after click")
	_expect(is_equal_approx(float(optimus.get("click_motion_voice_volume_db", 0.0)), -5.0), "optimus click Live2D voice should use the tuned select volume")
	_expect(bool(optimus.get("confirm_intro_exit_flash_enabled", false)), "optimus confirm intro should hide the one-shot-to-battle cut with an exit flash")
	var optimus_intro_sheet := load(str(optimus.get("confirm_intro_sheet_path", ""))) as Texture2D
	_expect(optimus_intro_sheet != null, "optimus confirm intro AutoSprite sheet should load")
	var optimus_voice := load(str(optimus.get("confirm_intro_voice_path", ""))) as AudioStream
	_expect(optimus_voice != null, "optimus select voice should load")
	_expect(
		_prewarm_has_job(prewarm, str(optimus.get("confirm_intro_sheet_path", "")), "Texture2D"),
		"character-select loading screen should prewarm the optimus confirm intro sheet"
	)
	_expect(
		_prewarm_has_job(prewarm, str(optimus.get("click_motion_voice_path", "")), "AudioStream"),
		"character-select loading screen should prewarm the optimus click Live2D voice"
	)
	_expect(
		str(commando.get("portrait_path", "")) == str(commando.get("live2d_preview_still_path", "")),
		"Horan left-card portrait should use the accepted Hwangyeok upper-body still"
	)
	_expect(
		str(commando.get("live2d_fullframe_sheet_path", "")).ends_with("rena_hwangyeok_bandit_upperbody_idle_loop49_autosprite_v20_x4plusanime_hq1024_hardcut.png"),
		"Rena preview should use the cleaned Hwangyeok bandit upper-body AutoSprite loop first"
	)
	_expect(int(commando.get("live2d_fullframe_count", 0)) == 49, "Rena preview should expose the native 49-frame loop")
	_expect(is_equal_approx(float(commando.get("live2d_fullframe_interval", 0.0)), 0.042), "Rena idle should use the generated two-second cadence")
	_expect(not bool(commando.get("live2d_deform_still", true)), "Rena still should keep the musket rigid")
	_expect(not bool(commando.get("live2d_deform_fullframe_sheet", true)), "commando preview should draw the full-frame sheet as one piece")
	_expect(not bool(commando.get("live2d_motion_regions_enabled", true)), "commando preview should not use separated chest/torso overlays")
	_expect(is_zero_approx(float(commando.get("live2d_float_bob", 1.0))), "Rena preview should not double-bob the generated AutoSprite motion")
	var commando_texture := load(str(commando.get("portrait_path", ""))) as Texture2D
	_expect(commando_texture != null, "Horan Hwangyeok left-card portrait should load")
	var commando_sheet := load(str(commando.get("live2d_fullframe_sheet_path", ""))) as Texture2D
	_expect(commando_sheet != null, "commando pistol AutoSprite sheet should load")
	_expect(
		str(commando.get("confirm_intro_sheet_path", "")).ends_with("horan_click_max97_v5_hq1536_page00.png"),
		"Rena confirm intro should use the cleaned neutral-to-neutral click round-trip"
	)
	_expect(int(commando.get("confirm_intro_cols", 0)) == 5, "Horan confirm should use five-column pages")
	_expect(int(commando.get("confirm_intro_rows", 0)) == 5, "Horan confirm should use five-row pages")
	_expect(int(commando.get("confirm_intro_count", 0)) == 97, "Horan confirm should expose all 97 authored frames")
	_expect(is_equal_approx(float(commando.get("confirm_intro_interval", 0.0)), 0.021), "Horan confirm should preserve the accepted v5 base cadence")
	_expect(is_equal_approx(float(commando.get("confirm_intro_min_duration", 0.0)), 2.415), "Rena confirm intro should hold its neutral return through the restored voice tail")
	_expect(bool(commando.get("confirm_intro_trim_transparent_source", false)), "commando confirm intro should trim its transparent source for stable scale")
	_expect(commando.get("confirm_intro_trim_rect", null) == Rect2(0.0, 0.0, 1536.0, 1536.0), "Horan confirm should preserve the full 1536 cell and fixed framing")
	var commando_confirm_trim: Rect2 = commando.get("confirm_intro_trim_rect", Rect2())
	_expect(commando_confirm_trim.size.x >= 850.0 and commando_confirm_trim.size.y >= 1024.0, "Rena confirm intro trim should preserve idle-sized padding")
	_expect(not bool(commando.get("confirm_intro_float_motion_enabled", true)), "commando confirm intro should not layer runtime bob over the AutoSprite motion")
	_expect(float(commando.get("confirm_intro_transition_duration", 0.0)) > 0.0, "commando confirm intro should crossfade from idle")
	_expect(is_zero_approx(float(commando.get("confirm_intro_stage_x_offset_ratio", 1.0))), "Rena confirm intro should not need a horizontal correction")
	_expect(abs(float(commando.get("confirm_intro_stage_y_offset_ratio", 1.0))) <= 0.001, "commando confirm intro should stay vertically aligned with the idle preview")
	_expect(str(commando.get("click_motion_sheet_path", "")) == str(commando.get("confirm_intro_sheet_path", "")), "Rena preview click should share the cleaned confirm round-trip")
	_expect(is_equal_approx(float(commando.get("click_motion_return_transition_duration", 0.0)), 0.12), "Rena preview click should blend back to idle")
	_expect(str(commando.get("click_motion_restore_elapsed_mode", "")) == "restart", "Rena preview click should restart the idle loop after returning")
	_expect(
		str(commando.get("confirm_intro_voice_path", "")).ends_with("voice/commandoselect.mp3"),
		"commando confirm intro should restore the previous select voice"
	)
	_expect(is_equal_approx(float(commando.get("confirm_intro_voice_delay", -1.0)), 0.10), "Rena confirm voice should restore the previous timing")
	_expect(is_equal_approx(float(commando.get("confirm_intro_voice_volume_db", 0.0)), -5.0), "commando confirm voice should blend with the character-select BGM")
	_expect(bool(commando.get("confirm_intro_exit_flash_enabled", false)), "commando confirm intro should hide the one-shot-to-battle cut with an exit flash")
	_expect(str(commando.get("confirm_intro_exit_flash_style", "")) == "burst", "commando exit flash should use a tactical green burst")
	_expect(float(commando.get("confirm_intro_exit_flash_duration", 0.0)) >= 0.30, "commando exit flash should be long enough to mask the scene cut")
	var commando_intro_sheet := load(str(commando.get("confirm_intro_sheet_path", ""))) as Texture2D
	_expect(commando_intro_sheet != null, "commando confirm intro AutoSprite sheet should load")
	var commando_voice := load(str(commando.get("confirm_intro_voice_path", ""))) as AudioStream
	_expect(commando_voice != null, "commando confirm intro tang voice should load")
	_expect(
		_prewarm_has_job(prewarm, str(commando.get("confirm_intro_sheet_path", "")), "Texture2D"),
		"character-select loading screen should prewarm the commando confirm intro sheet"
	)
	_expect(
		_prewarm_has_job(prewarm, str(commando.get("confirm_intro_voice_path", "")), "AudioStream"),
		"character-select loading screen should prewarm the commando confirm intro voice"
	)
	_expect(
		str(baltor.get("portrait_path", "")).ends_with("baltor_kohaku_hwangyeok_compact4p5head_idle_loop49_autosprite_v2_still_safe.png"),
		"baltor portrait should use the compact 4.5-head Kohaku Live2D still"
	)
	_expect(
		str(baltor.get("live2d_fullframe_sheet_path", "")).ends_with("byeori_moe_upperbody_idle_stillmotion97_v3_page00.png"),
		"벼리 preview should use page00 of the accepted moe cel 97-frame idle as its one-sheet fallback"
	)
	_expect(
		str(baltor.get("live2d_preview_still_path", "")).ends_with("byeori_moe_upperbody_idle_stillmotion97_v3_still.png"),
		"벼리 preview still should be frame 0 of the accepted moe cel idle"
	)
	_expect(int(baltor.get("live2d_fullframe_cols", 0)) == 5, "벼리 idle pages should use five columns")
	_expect(int(baltor.get("live2d_fullframe_rows", 0)) == 5, "벼리 idle pages should use five rows")
	_expect(int(baltor.get("live2d_fullframe_count", 0)) == 97, "벼리 idle should expose all 97 native frames")
	_expect(is_equal_approx(float(baltor.get("live2d_fullframe_interval", 0.0)), 0.021), "벼리 idle should use the shared 0.021 s character-select cadence")
	_expect(not bool(baltor.get("live2d_deform_still", true)), "baltor upper-body redraw should use the generated AutoSprite loop")
	var baltor_idle_stage_scale := float(baltor.get("live2d_stage_scale", 1.0))
	_expect(is_equal_approx(baltor_idle_stage_scale, 0.92), "baltor bishoujo preview should fill the hero stage without crowding its upper-thigh crop")
	_expect(is_equal_approx(float(baltor.get("live2d_stage_x_scale", 0.0)), 1.0), "baltor bishoujo preview should preserve the accepted horizontal proportions")
	_expect(is_equal_approx(float(baltor.get("live2d_stage_y_scale", 0.0)), 1.0), "baltor bishoujo preview should preserve the accepted vertical proportions")
	_expect(is_equal_approx(float(baltor.get("live2d_card_cutline_ratio", 0.0)), 0.79), "baltor preview apron should use the same bottom cutline height as Rena")
	var baltor_stage_y_offset := float(baltor.get("live2d_stage_y_offset", 1.0))
	_expect(
		is_zero_approx(baltor_stage_y_offset),
		"baltor bottom-line alignment should not depend on a fixed viewport y offset"
	)
	_expect(bool(baltor.get("live2d_align_bottom_to_cutline", false)), "baltor preview should align its rendered bottom to the card cutline")
	var baltor_texture := load(str(baltor.get("portrait_path", ""))) as Texture2D
	_expect(baltor_texture != null, "baltor dwarf maid card asset should load")
	var baltor_sheet := load(str(baltor.get("live2d_fullframe_sheet_path", ""))) as Texture2D
	_expect(baltor_sheet != null, "벼리 idle page00 should load")
	if baltor_sheet != null:
		_expect(baltor_sheet.get_size() == Vector2(4160, 5120), "벼리 idle page should hold 5x5 cells of 832x1024")
	_expect(
		_prewarm_has_job(prewarm, str(baltor.get("live2d_fullframe_sheet_path", "")), "Texture2D"),
		"character-select loading screen should prewarm the baltor Hwangyeok bishoujo idle sheet"
	)
	var baltor_idle_candidates: Array = baltor.get("live2d_fullframe_sheet_candidates", [])
	_expect(not baltor_idle_candidates.is_empty(), "baltor idle Live2D should expose fallback candidates")
	if not baltor_idle_candidates.is_empty():
		var first_baltor_idle_candidate: Dictionary = baltor_idle_candidates[0]
		_expect(
			str(first_baltor_idle_candidate.get("path", "")).ends_with("byeori_moe_upperbody_idle_stillmotion97_v3_page00.png"),
			"벼리 idle candidate order should prefer the accepted moe cel 97-frame pages"
		)
		var first_baltor_idle_pages: Array = first_baltor_idle_candidate.get("pages", [])
		_expect(first_baltor_idle_pages.size() == 4, "벼리 idle should page its 97 frames across four 5x5 sheets")
		_expect(int(first_baltor_idle_candidate.get("count", 0)) == 97, "벼리 idle candidate should expose all 97 native frames")
		_expect(first_baltor_idle_candidate.get("trim_rect", null) is Rect2, "벼리 idle candidate should use the shared fixed-crop trim rect")
		var first_baltor_idle_trim: Rect2 = first_baltor_idle_candidate.get("trim_rect", Rect2())
		_expect(first_baltor_idle_trim.is_equal_approx(Rect2(27.0, 36.0, 773.0, 987.0)), "벼리 idle, click and chest share one trim so scale never pops")
		_expect(baltor_idle_candidates.size() > 1, "벼리 should keep a rollback idle candidate")
		if baltor_idle_candidates.size() > 1:
			var baltor_rollback_candidate: Dictionary = baltor_idle_candidates[1]
			_expect(str(baltor_rollback_candidate.get("path", "")).ends_with("baltor_kohaku_hwangyeok_compact4p5head_idle_loop49_autosprite_v2_realesrgan_animev3_hq1024_safe.png"), "벼리 should keep the compact 4.5-head idle as the first rollback candidate")
	_expect(
		str(baltor.get("full_body_live2d_sheet_path", "")).ends_with("baltor_kohaku_fullbody_proportionfix_idle_loop49_autosprite_asset_v8b_realesrgan_animev3_hq1024_safe.png"),
		"baltor full-body panel should use the proportion-fixed Kohaku AutoSprite sheet"
	)
	_expect(
		str(baltor.get("full_body_live2d_path", "")).ends_with("baltor_kohaku_fullbody_proportionfix_idle_loop49_autosprite_asset_v8b_frame0_safe.png"),
		"baltor full-body panel should keep a frame0 fallback still"
	)
	_expect(int(baltor.get("full_body_live2d_cols", 0)) == 7, "baltor full-body Live2D should use the 7-column runtime sheet")
	_expect(int(baltor.get("full_body_live2d_rows", 0)) == 7, "baltor full-body Live2D should use the 7-row runtime sheet")
	_expect(int(baltor.get("full_body_live2d_count", 0)) == 49, "baltor full-body Live2D should expose the native 49-frame idle loop")
	_expect(baltor.get("full_body_live2d_trim_rect", null) is Rect2, "baltor full-body Live2D should use a precomputed trim rect")
	var baltor_full_body_trim: Rect2 = baltor.get("full_body_live2d_trim_rect", Rect2())
	_expect(is_equal_approx(baltor_full_body_trim.position.y, 0.0), "baltor full-body trim should preserve the new top headroom")
	_expect(baltor_full_body_trim.size.y >= 1000.0, "baltor full-body trim should preserve the full headroom-safe pose")
	_expect(baltor_full_body_trim.size.x >= 900.0, "baltor full-body trim should keep the hammer and shield read wide enough")
	_expect(is_equal_approx(float(baltor.get("full_body_live2d_stage_scale", 1.0)), 1.08), "baltor full-body panel should enlarge Kohaku after the wide prop-safe trim")
	_expect(is_equal_approx(float(baltor.get("full_body_live2d_stage_x_scale", 1.0)), 0.782), "baltor full-body panel should slim the wide prop-safe trim horizontally")
	_expect(is_equal_approx(float(baltor.get("full_body_live2d_stage_y_scale", 1.0)), 1.20), "baltor full-body panel should stretch Kohaku vertically so the right panel does not look pressed")
	var baltor_full_body_sheet := load(str(baltor.get("full_body_live2d_sheet_path", ""))) as Texture2D
	_expect(baltor_full_body_sheet != null, "baltor full-body Live2D sheet should load")
	if baltor_full_body_sheet != null:
		_expect(baltor_full_body_sheet.get_size() == Vector2(7168, 7168), "baltor full-body Real-ESRGAN sheet should use 1024 px cells in a 7x7 grid")
	_expect(
		_prewarm_has_job(prewarm, str(baltor.get("full_body_live2d_sheet_path", "")), "Texture2D"),
		"restored full-body rail should prewarm the baltor full-body Live2D sheet"
	)
	_expect(
		str(baltor.get("confirm_intro_sheet_path", "")).ends_with("byeori_moe_upperbody_click_max97_v2_page00.png"),
		"벼리 confirm intro should replay the accepted click pages"
	)
	var baltor_confirm_pages: Array = baltor.get("confirm_intro_pages", [])
	_expect(baltor_confirm_pages.size() == 4, "벼리 confirm intro should page all 97 click frames")
	_expect(int(baltor.get("confirm_intro_cols", 0)) == 5, "벼리 confirm intro should use five-column pages")
	_expect(int(baltor.get("confirm_intro_rows", 0)) == 5, "벼리 confirm intro should use five-row pages")
	_expect(int(baltor.get("confirm_intro_count", 0)) == 97, "벼리 confirm intro should expose all 97 click frames")
	_expect(is_equal_approx(float(baltor.get("confirm_intro_interval", 0.0)), 0.021), "벼리 confirm intro should use the shared 0.021 s cadence")
	_expect(float(baltor.get("confirm_intro_min_duration", 0.0)) >= 2.04, "벼리 confirm intro should hold the complete click round trip")
	_expect(bool(baltor.get("confirm_intro_trim_transparent_source", false)), "baltor confirm intro should trim its transparent source for stable scale")
	_expect(baltor.get("confirm_intro_trim_rect", null) is Rect2, "baltor confirm intro should use a precomputed trim rect")
	var baltor_confirm_trim: Rect2 = baltor.get("confirm_intro_trim_rect", Rect2())
	_expect(baltor_confirm_trim.is_equal_approx(Rect2(27.0, 36.0, 773.0, 987.0)), "벼리 confirm trim should equal the idle trim so the handoff keeps scale")
	_expect(not bool(baltor.get("confirm_intro_float_motion_enabled", true)), "baltor confirm intro should not layer runtime bob over the AutoSprite hop")
	_expect(float(baltor.get("confirm_intro_transition_duration", 0.0)) > 0.0, "baltor confirm intro should crossfade from idle")
	var baltor_confirm_stage_scale := float(baltor.get("confirm_intro_stage_scale", 0.0))
	_expect(is_equal_approx(baltor_confirm_stage_scale, 1.0), "baltor confirm intro should inherit the resized idle stage scale without extra click scaling")
	_expect(is_equal_approx(float(baltor.get("confirm_intro_stage_x_offset_ratio", 0.0)), 0.0), "baltor confirm intro should not apply an extra horizontal offset over the bottom-aligned idle stage")
	_expect(is_equal_approx(float(baltor.get("confirm_intro_stage_y_offset_ratio", 0.0)), 0.0), "baltor confirm intro should not apply an extra vertical offset over the bottom-aligned idle stage")
	_expect(bool(baltor.get("confirm_intro_align_bottom_to_cutline", false)), "baltor confirm intro should align to the same bottom cutline as the idle Live2D")
	_expect(is_equal_approx(float(baltor.get("confirm_intro_return_transition_duration", 0.0)), 0.12), "baltor confirm intro should softly return to the idle anchor")
	_expect(str(baltor.get("confirm_intro_restore_elapsed_mode", "")) == "restart", "baltor preview click should restart the idle loop after the talk sheet finishes")
	_expect(str(baltor.get("confirm_intro_voice_path", "x")) == "", "벼리 confirm stays silent until a line is authored for the new mouth motion (user 2026-09-28)")
	_expect(bool(baltor.get("click_motion_voice_disabled", false)), "벼리 click stays silent instead of falling back to the old Kohaku line (user 2026-09-28)")
	_expect(str(baltor.get("chest_click_motion_voice_path", "x")) == "", "벼리 chest click stays silent (user 2026-09-28)")
	_expect(bool(baltor.get("confirm_intro_exit_flash_enabled", false)), "baltor confirm intro should hide the one-shot-to-battle cut with an exit flash")
	_expect(str(baltor.get("confirm_intro_exit_flash_style", "")) == "burst", "baltor exit flash should use a warm gold burst")
	var baltor_intro_sheet := load(str(baltor.get("confirm_intro_sheet_path", ""))) as Texture2D
	_expect(baltor_intro_sheet != null, "벼리 confirm intro click page should load")
	_expect(
		_prewarm_has_job(prewarm, str(baltor.get("confirm_intro_sheet_path", "")), "Texture2D"),
		"character-select loading screen should prewarm the baltor confirm intro sheet"
	)
	_expect(
		str(viper.get("live2d_preview_still_path", "")).ends_with("viper_serin_hwangyeok_bandit_upperbody_idle_loop97_autosprite_v5_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged_still.png"),
		"viper preview still should match the promoted Max 97-frame idle"
	)
	_expect(
		str(viper.get("portrait_path", "")).ends_with("viper_serin_hwangyeok_bandit_upperbody_autosprite_legacy1536_v1_still_hq1536_mattehair_safe.png"),
		"Serin left-card portrait should retain the accepted legacy1536 card art"
	)
	_expect(
		str(viper.get("live2d_fullframe_sheet_path", "")).ends_with("viper_serin_hwangyeok_bandit_upperbody_idle_loop49_autosprite_v4edge_mattehair_hq1024_safe.png"),
		"viper should retain the v4edge one-sheet rollback path"
	)
	_expect(int(viper.get("live2d_fullframe_count", 0)) == 49, "viper one-sheet fallback should retain its 49-frame manifest")
	_expect(is_equal_approx(float(viper.get("live2d_fullframe_interval", 0.0)), 0.0416667), "viper one-sheet fallback should retain its native cadence")
	var viper_idle_stage_scale := float(viper.get("live2d_stage_scale", 0.0))
	_expect(viper_idle_stage_scale >= 1.04 and viper_idle_stage_scale <= 1.06, "viper idle Live2D should scale up slightly while preserving the confirm one-shot apparent-size match")
	var viper_idle_stage_y_offset := float(viper.get("live2d_stage_y_offset", 0.0))
	_expect(viper_idle_stage_y_offset >= 0.055 and viper_idle_stage_y_offset <= 0.065, "viper idle Live2D should sit low enough for the thigh crop to meet the bottom line")
	_expect(float(viper.get("live2d_stage_min_top_ratio", -1.0)) > 0.0, "viper preview should reserve top margin against hair clipping")
	var viper_idle_candidates: Array = viper.get("live2d_fullframe_sheet_candidates", [])
	var viper_idle_trim := Rect2()
	if viper_idle_candidates.size() > 0 and viper_idle_candidates[0] is Dictionary:
		var viper_idle_candidate: Dictionary = viper_idle_candidates[0]
		_expect(
			str(viper_idle_candidate.get("path", "")).ends_with("viper_serin_hwangyeok_bandit_upperbody_idle_loop97_autosprite_v5_max_flagship_native97_4s_x4plusanime_hq1024_cutlinelock_paged_page00.png"),
			"viper idle candidate order should prefer the Max native97 pages"
		)
		var viper_idle_pages_value: Variant = viper_idle_candidate.get("pages", [])
		_expect(viper_idle_pages_value is Array and (viper_idle_pages_value as Array).size() == 4, "viper Max idle should declare four bounded pages")
		_expect(int(viper_idle_candidate.get("count", 0)) == 97, "viper Max idle should expose every native source frame")
		_expect(is_equal_approx(float(viper_idle_candidate.get("interval", 0.0)), 0.042), "viper Max idle should use the reviewed 0.042 cadence")
		if viper_idle_candidate.get("trim_rect", null) is Rect2:
			viper_idle_trim = viper_idle_candidate.get("trim_rect")
	_expect(viper_idle_trim == Rect2(144.0, 31.0, 749.0, 966.0), "viper Max idle trim should preserve the reviewed fixed transform and cutline")
	var viper_has_legacy1536_rollback := false
	var viper_has_v4edge_rollback := false
	var viper_has_previous_hwangyeok_fallback := false
	var viper_has_previous_idle_fallback := false
	var viper_has_v3_mattehair_rollback := false
	for candidate_value in viper_idle_candidates:
		if candidate_value is Dictionary:
			var candidate_path := str(candidate_value.get("path", ""))
			if candidate_path.ends_with("viper_serin_hwangyeok_bandit_upperbody_autosprite_legacy1536_v1_idle_loop49_realesrgan_x4plusanime_hq1536_mattehair_lossless_paged_page00_safe.png"):
				viper_has_legacy1536_rollback = true
			elif candidate_path.ends_with("viper_serin_hwangyeok_bandit_upperbody_idle_loop49_autosprite_v4edge_mattehair_hq1024_safe.png"):
				viper_has_v4edge_rollback = true
			elif candidate_path.ends_with("viper_serin_hwangyeok_bandit_upperbody_idle_loop49_autosprite_v3_mattehair_hq1024_safe.png"):
				viper_has_v3_mattehair_rollback = true
			elif candidate_path.ends_with("viper_serin_hwangyeok_bandit_upperbody_idle_loop49_autosprite_v2_x4plusanime_hq1024_safe.png"):
				viper_has_previous_hwangyeok_fallback = true
			elif candidate_path.ends_with("viper_blade_lips_headhand_idle_loop49_autosprite_v1_realesrgan_animev3_hq1536_safe.png"):
				viper_has_previous_idle_fallback = true
	_expect(viper_has_legacy1536_rollback, "viper idle candidates should retain the approved legacy1536 pages as the immediate rollback")
	_expect(viper_has_v4edge_rollback, "viper idle candidates should retain the accepted v4edge 1024 sheet as a secondary rollback")
	_expect(viper_has_v3_mattehair_rollback, "viper idle candidates should retain the v3 matte-hair redraw as a secondary rollback fallback")
	_expect(viper_has_previous_hwangyeok_fallback, "viper idle candidates should retain the previous Hwangyeok redraw as the first safe fallback")
	_expect(viper_has_previous_idle_fallback, "viper idle candidates should retain the previous safe blade-lips loop as a fallback")
	_expect(
		str(viper.get("full_body_live2d_sheet_path", "")).ends_with("viper_serin_hwangyeok_bandit_fullbody_5head_reference_verticalkick_max97_autosprite_v19_page00_safe.png"),
		"Serin right-side full-body panel should use the approved v19 reference-pose vertical-kick AutoSprite pages"
	)
	_expect(
		str(viper.get("full_body_live2d_path", "")).ends_with("viper_serin_hwangyeok_bandit_fullbody_5head_reference_verticalkick_max97_autosprite_v19_still_safe.png"),
		"Serin right-side full-body panel should retain the matching v19 frame-zero fallback"
	)
	_expect(int(viper.get("full_body_live2d_cols", 0)) == 5, "viper full-body Live2D should use five columns per v19 page")
	_expect(int(viper.get("full_body_live2d_rows", 0)) == 5, "viper full-body Live2D should use five rows per v19 page")
	_expect(int(viper.get("full_body_live2d_count", 0)) == 97, "viper full-body Live2D should expose all 97 vertical-kick frames")
	_expect(is_equal_approx(float(viper.get("full_body_live2d_interval", 0.0)), 0.021), "Serin v19 full-body vertical kick should retain the neutral-and-rise cadence")
	var viper_full_body_timing_phases: Array = viper.get("full_body_live2d_timing_phases", [])
	_expect(CharacterLive2DFrameTiming.is_valid_profile(viper_full_body_timing_phases, 97), "Serin full-body timing phases should cover the complete v19 frame order")
	_expect(is_equal_approx(CharacterLive2DFrameTiming.get_total_duration(97, 0.021, viper_full_body_timing_phases), 2.31), "Serin approved v20 timing should hold the apex and lower over 2.31 seconds")
	var viper_full_body_pages: Array = viper.get("full_body_live2d_pages", [])
	_expect(viper_full_body_pages.size() == 4, "Serin v19 full-body vertical kick should declare four fixed-grid pages")
	var viper_full_body_declared_count := 0
	for page_index in range(viper_full_body_pages.size()):
		var page: Dictionary = viper_full_body_pages[page_index]
		var expected_page_count := 22 if page_index == 3 else 25
		_expect(int(page.get("cols", 0)) == 5 and int(page.get("rows", 0)) == 5, "Serin v19 page %d should retain its 5x5 grid" % page_index)
		_expect(int(page.get("count", 0)) == expected_page_count, "Serin v19 page %d should retain its frame count" % page_index)
		viper_full_body_declared_count += int(page.get("count", 0))
		_expect(_prewarm_has_job(prewarm, str(page.get("path", "")), "Texture2D"), "character-select loading should prewarm Serin v19 page %d" % page_index)
	_expect(viper_full_body_declared_count == 97, "Serin v19 page manifest should total 97 frames")
	_expect(viper.get("full_body_live2d_trim_rect", null) is Rect2, "viper full-body Live2D should use a precomputed trim rect")
	var viper_full_body_trim: Rect2 = viper.get("full_body_live2d_trim_rect", Rect2())
	_expect(viper_full_body_trim == Rect2(4.0, 6.0, 1020.0, 1016.0), "Serin v19 trim should preserve the full 97-frame vertical-kick union plus 8px safety")
	var viper_full_body_stage_scale := float(viper.get("full_body_live2d_stage_scale", 0.0))
	_expect(is_equal_approx(viper_full_body_stage_scale, 1.0), "Serin v19 full-body AutoSprite should preserve the approved proportional scale")
	_expect(is_equal_approx(float(viper.get("full_body_live2d_stage_x_scale", 0.0)), 1.0), "Serin v19 vertical kick should not stretch horizontally")
	_expect(is_equal_approx(float(viper.get("full_body_live2d_stage_y_scale", 0.0)), 1.0), "Serin v19 vertical kick should not stretch vertically")
	var viper_full_body_sheet := load(str(viper.get("full_body_live2d_sheet_path", ""))) as Texture2D
	_expect(viper_full_body_sheet != null, "viper full-body Live2D sheet should load")
	if viper_full_body_sheet != null:
		_expect(viper_full_body_sheet.get_size() == Vector2(5120, 5120), "viper v19 page zero should use 1024px cells in a 5x5 grid")
	_expect(
		_prewarm_has_job(prewarm, str(viper.get("full_body_live2d_sheet_path", "")), "Texture2D"),
		"restored full-body rail should prewarm the first viper v19 full-body page"
	)
	_expect(
		str(viper.get("confirm_intro_sheet_path", "")).ends_with("viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_max_flagship_native97_2s_x4plusanime_hq1024_cutlinelock_paged_page00.png"),
		"Serin confirm should reuse the accepted Hwangyeok bandit click"
	)
	_expect(int(viper.get("confirm_intro_cols", 0)) == 5, "Serin confirm pages should have five columns")
	_expect(int(viper.get("confirm_intro_rows", 0)) == 5, "Serin confirm pages should have five rows")
	_expect(int(viper.get("confirm_intro_count", 0)) == 97, "Serin confirm should expose all 97 native frames")
	_expect(is_equal_approx(float(viper.get("confirm_intro_interval", 0.0)), 0.021), "Serin confirm should retain native click cadence")
	_expect(is_equal_approx(float(viper.get("confirm_intro_min_duration", 0.0)), 2.10), "Serin confirm should retain the complete neutral return")
	var viper_confirm_stage_scale := float(viper.get("confirm_intro_stage_scale", 0.0))
	_expect(is_equal_approx(viper_confirm_stage_scale, 1.0), "Serin confirm should retain idle apparent scale")
	_expect(bool(viper.get("confirm_intro_align_bottom_to_cutline", false)), "Serin confirm should retain the idle cutline")
	_expect(bool(viper.get("confirm_intro_trim_transparent_source", false)), "viper confirm intro should trim its transparent source for stable scale")
	_expect(viper.get("confirm_intro_trim_rect", null) is Rect2, "viper confirm intro should use a precomputed trim rect")
	var viper_confirm_trim: Rect2 = viper.get("confirm_intro_trim_rect", Rect2())
	_expect(viper_confirm_trim == Rect2(138.0, 34.0, 744.0, 963.0), "Serin confirm should use the accepted fixed click trim")
	_expect(is_equal_approx(float(viper.get("confirm_intro_stage_x_offset_ratio", 0.0)), -0.0085), "Serin confirm should correct the measured eight-pixel horizontal seam")
	var viper_confirm_effective_y_offset := viper_idle_stage_y_offset + float(viper.get("confirm_intro_stage_y_offset_ratio", 0.0))
	_expect(is_equal_approx(viper_confirm_effective_y_offset, viper_idle_stage_y_offset + 0.002), "Serin confirm should correct the measured two-pixel vertical seam")
	_expect(
		str(viper.get("confirm_intro_voice_path", "")).ends_with("viper_select_confirm_puppy_clean_v7_ang_wang.mp3"),
		"viper confirm intro should use the short clean puppy voice candidate"
	)
	_expect(is_equal_approx(float(viper.get("confirm_intro_voice_delay", -1.0)), 0.50), "Serin confirm voice should overlap the new mouth-open window")
	_expect(is_equal_approx(float(viper.get("confirm_intro_voice_volume_db", 0.0)), -5.0), "viper confirm voice should sit under the character-select BGM")
	_expect(bool(viper.get("confirm_intro_exit_flash_enabled", false)), "viper confirm intro should hide the one-shot-to-battle cut with an exit flash")
	_expect(str(viper.get("confirm_intro_exit_flash_style", "")) == "slash", "viper exit flash should use the blade-slash style")
	_expect(float(viper.get("confirm_intro_exit_flash_duration", 0.0)) >= 0.50, "viper exit flash should sustain the modular VFX through the white wash bridge")
	_expect(float(viper.get("confirm_intro_exit_flash_white_wash_target", 0.0)) > 0.85, "viper exit flash should bridge into the next scene with a near-full white wash")
	_expect(float(viper.get("confirm_intro_exit_flash_field_intensity", 0.0)) > 0.0, "viper exit flash should expose a field intensity tuning hook")
	_expect(float(viper.get("confirm_intro_exit_flash_chroma", 0.0)) > 0.0, "viper exit flash should expose a chromatic aberration tuning hook")
	_expect(not bool(viper.get("confirm_intro_float_motion_enabled", true)), "viper confirm intro should not layer runtime bob over the AutoSprite swing")
	var viper_texture := load(str(viper.get("live2d_preview_still_path", ""))) as Texture2D
	_expect(viper_texture != null and viper_texture.get_size() == Vector2(1024, 1024), "viper Max upper-body still should load at its runtime cell size")
	var viper_sheet := load(str(viper.get("live2d_fullframe_sheet_path", ""))) as Texture2D
	_expect(viper_sheet != null, "viper Hwangyeok bandit upper-body AutoSprite sheet should load")
	if viper_sheet != null:
		_expect(viper_sheet.get_size() == Vector2(7168, 7168), "viper Hwangyeok bandit idle sheet should use 1024 px cells in a 7x7 grid")
	if viper_idle_candidates.size() > 0 and viper_idle_candidates[0] is Dictionary:
		var promoted_pages_value: Variant = (viper_idle_candidates[0] as Dictionary).get("pages", [])
		if promoted_pages_value is Array:
			for page_value in promoted_pages_value:
				if page_value is Dictionary:
					var page_path := str((page_value as Dictionary).get("path", ""))
					_expect(
						_prewarm_has_job(prewarm, page_path, "Texture2D"),
						"character-select loading screen should prewarm every promoted Serin idle page"
					)
	var viper_intro_sheet := load(str(viper.get("confirm_intro_sheet_path", ""))) as Texture2D
	_expect(viper_intro_sheet != null, "viper Real-ESRGAN confirm intro AutoSprite sheet should load")
	if viper_intro_sheet != null:
		_expect(viper_intro_sheet.get_size() == Vector2(5120, 5120), "Serin confirm should use 1024 px cells in bounded 5x5 pages")
	for page in viper.get("confirm_intro_pages", []):
		_expect(_prewarm_has_job(prewarm, str(page.get("path", "")), "Texture2D"), "Every Serin confirm page must be prewarmed")
	var viper_voice := load(str(viper.get("confirm_intro_voice_path", ""))) as AudioStream
	_expect(viper_voice != null, "viper confirm intro puppy voice should load")
	_expect(
		_prewarm_has_job(prewarm, str(viper.get("confirm_intro_sheet_path", "")), "Texture2D"),
		"character-select loading screen should prewarm the viper confirm intro sheet"
	)
	_expect(
		_prewarm_has_job(prewarm, str(viper.get("confirm_intro_voice_path", "")), "AudioStream"),
		"character-select loading screen should prewarm the viper confirm intro voice"
	)

	state.set_character(smasher)
	state.set_league_mode("champion")
	state.set_stage(1)

	var screen: Control = CharacterSelectScene.instantiate()
	screen.auto_start_battle = false
	root.add_child(screen)
	_expect(str(screen.get("main_menu_scene_path")) == "res://scenes/main_menu.tscn", "character select back button should target the main menu scene by default")
	_expect(FileAccess.file_exists(str(screen.get("main_menu_scene_path"))), "character select back target scene should exist")
	_expect_character_select_bgm_loop(screen)
	var layout_size := Vector2(2048.0, 1365.0)
	var card_rects_value: Variant = screen._layout_cards(layout_size)
	_expect(card_rects_value is Dictionary, "character select should produce card rects for the visible characters")
	if card_rects_value is Dictionary:
		var card_rects: Dictionary = card_rects_value
		_expect(not card_rects.is_empty(), "character select should lay out at least one card")
	var preview_rect: Rect2 = screen._preview_rect(layout_size)
	_expect(preview_rect.size.x >= 280.0, "character select preview panel should keep a usable center width")
	var info_rect: Rect2 = screen._info_panel_rect(layout_size, preview_rect)
	# v2 (D7): the desktop right info panel is retired — the hero absorbs its
	# space and difficulty / skills / ring core render in the hero overlay.
	_expect(not info_rect.has_area(), "v2 desktop layout should retire the right info panel")
	_expect(preview_rect.end.x <= layout_size.x - 24.0, "expanded hero preview should stay inside the view bounds")
	# The floor-parity check survives as a data-level stage-scale seal — the
	# panel rect is synthetic post-v2 (the live panel no longer exists).
	_expect_full_body_floor_matches_rena(screen, Rect2(Vector2.ZERO, Vector2(460.0, 1200.0)))
	var preview_node: Control = screen.get_node_or_null("LivePreview")
	_expect(preview_node != null and preview_node.clip_contents, "card-style character preview should clip inside its frame")
	_expect_click_motion_voice(screen, smasher, "smasher", "voice/smasherselect.mp3", 1.45, -6.0)
	if preview_node != null:
		var smasher_click_config: Dictionary = screen._build_preview_click_motion_config(smasher)
		_expect(not smasher_click_config.is_empty(), "Han Miryang preview click config should expose the accepted exact-five-head reaction")
		_expect(str(smasher_click_config.get("path", "")) == str(smasher.get("click_motion_sheet_path", "")), "Han Miryang preview click config should route to the production click sheet")
		var smasher_confirm_started := bool(screen._try_begin_confirm_intro(smasher, ""))
		_expect(smasher_confirm_started, "Han Miryang confirm should start the accepted one-shot through the character-select gate")
		if smasher_confirm_started:
			screen._finish_confirm_intro()
			preview_node.call("clear_runtime_state")
	_expect_click_motion_voice(screen, commando, "commando", "voice/commandoselect.mp3", 0.10, -5.0)
	var baltor_index: int = _find_character_index(screen.characters, "blacksmith")
	_expect(baltor_index >= 0, "character select screen should expose the baltor card")
	# 2026-09-27: 벼리 is unlocked for the original-Kohaku re-implementation.
	# No visible roster entry ships locked any more, so the locked-confirm gate
	# keeps its negative leg by locking this screen's copy of 벼리 in place.
	_expect(screen.visible_indices.has(baltor_index), "벼리 should stay visible in character select")
	_expect_face_card_crop(screen, baltor_index, "baltor")
	_expect(screen.full_body_live2d_textures.has(baltor_index), "restored full-body rail should preload the baltor Live2D sheet")
	screen._select_index(baltor_index)
	_expect(int(screen.selected_index) == baltor_index, "selecting the 벼리 card should select 벼리")
	var baltor_entry: Dictionary = screen.characters[baltor_index]
	baltor_entry["unlocked"] = false
	var before_locked_confirm: Dictionary = state.get_selection()
	screen._confirm_selection()
	var after_locked_confirm: Dictionary = state.get_selection()
	_expect(
		str(after_locked_confirm.get("character_id", "")) == str(before_locked_confirm.get("character_id", "")),
		"a locked character confirm must not change the stored selection"
	)
	_expect(str(after_locked_confirm.get("character_id", "")) != "blacksmith", "a locked 벼리 confirm must not store Blacksmith")
	_expect(float(screen.get("locked_character_feedback_timer")) > 0.0, "a locked character confirm should arm unlock-required feedback")
	baltor_entry["unlocked"] = true
	screen._confirm_selection()
	var baltor_selection: Dictionary = state.get_selection()
	_expect(str(baltor_selection.get("character_id", "")) == "blacksmith", "confirming the unlocked 벼리 should store the blacksmith character id")
	_expect(str(baltor_selection.get("runtime_character_id", "")) == "blacksmith", "confirming the unlocked 벼리 should store the blacksmith runtime id")
	if preview_node != null:
		var baltor_one_shot_config := _confirm_intro_config(screen.characters[baltor_index])
		_expect(bool(preview_node.call("play_fullframe_one_shot", baltor_one_shot_config)), "baltor confirm intro should play through the Live2D preview one-shot path")
		await _wait_for_one_shot_load(preview_node, "baltor confirm intro")
		_expect(bool(preview_node.call("is_one_shot_playing")), "baltor confirm intro should remain active after starting")
		_expect(is_equal_approx(float(preview_node.get("one_shot_min_duration")), float(screen.characters[baltor_index].get("confirm_intro_min_duration", 0.0))), "baltor confirm intro should preserve the configured minimum duration in the preview runtime")
		_expect(int(preview_node.get("fullframe_cols")) == 5, "벼리 runtime confirm should use five-column click pages")
		_expect(int(preview_node.get("fullframe_rows")) == 5, "벼리 runtime confirm should use five-row click pages")
		_expect(int(preview_node.get("fullframe_count")) == 97, "벼리 runtime confirm should expose all 97 click frames")
		_expect((preview_node.get("fullframe_page_textures") as Array).size() == 4, "벼리 runtime confirm should keep all four click pages resident")
		_expect(preview_node.get("fullframe_sheet_texture") is Texture2D, "벼리 runtime confirm should load the click page Texture2D")
		var baltor_stage_offset_value: Variant = preview_node.get("one_shot_stage_offset_ratio")
		_expect(baltor_stage_offset_value is Vector2 and is_zero_approx(float(baltor_stage_offset_value.x)), "baltor confirm intro should keep zero extra runtime x offset")
		_expect(baltor_stage_offset_value is Vector2 and is_zero_approx(float(baltor_stage_offset_value.y)), "baltor confirm intro should keep zero extra runtime y offset")
		_expect(is_equal_approx(float(preview_node.get("one_shot_stage_scale")), 1.0), "baltor confirm intro should inherit the idle runtime scale")
		_expect(bool(preview_node.get("one_shot_align_bottom_to_cutline")), "baltor confirm intro should pass bottom cutline alignment into the one-shot preview")
	var optimus_index: int = _find_character_index(screen.characters, "optimus")
	_expect(optimus_index >= 0, "character select screen should expose the optimus card")
	_expect(screen.visible_indices.has(optimus_index), "locked Io should stay visible in character select")
	var viper_index: int = _find_character_index(screen.characters, "viper")
	_expect(viper_index >= 0, "character select screen should expose the viper card")
	_expect_face_card_crop(screen, viper_index, "viper")
	_expect(screen.full_body_live2d_textures.has(viper_index), "restored full-body rail should preload the viper v19 fallback page")
	_expect(screen.full_body_live2d_page_records.has(viper_index), "restored full-body rail should preload the viper v19 page manifest")
	if screen.full_body_live2d_page_records.has(viper_index):
		_expect((screen.full_body_live2d_page_records[viper_index] as Array).size() == 4, "restored full-body rail should retain all four viper v19 pages")
	_expect(bool(viper.get("click_motion_voice_disabled", false)), "Serin's silent dagger glance should not inherit the select-confirm voice")
	screen._stop_click_motion_voice()
	screen._prepare_click_motion_voice(viper)
	var viper_click_voice_player := screen.get("click_motion_voice_player") as AudioStreamPlayer
	_expect(viper_click_voice_player != null and viper_click_voice_player.stream == null, "Serin's silent click should leave the click voice channel empty")
	_expect(not bool(screen.get("click_motion_voice_pending")), "Serin's silent click should not arm delayed confirm audio")
	screen._select_index(viper_index)
	if preview_node != null:
		var click_motion_config: Dictionary = screen._build_preview_click_motion_config(screen.characters[viper_index])
		_expect(str(click_motion_config.get("path", "")).ends_with("viper_serin_hwangyeok_bandit_upperbody_click_coy_dagger_lick97_autosprite_v4_max_flagship_native97_2s_x4plusanime_hq1024_cutlinelock_paged_page00.png"), "viper preview click should route to the Max coy dagger-lick round trip")
		_expect(bool(click_motion_config.get("restore_after_finish", false)), "preview click Live2D should restore to the idle upper-body loop after playback")
		_expect(int(click_motion_config.get("count", 0)) == 97, "viper preview click should expose all 97 Max-native frames")
		_expect(is_equal_approx(float(click_motion_config.get("min_duration", 0.0)), float(screen.characters[viper_index].get("click_motion_min_duration", 0.0))), "viper preview click config should preserve its dedicated minimum duration")
		_expect(bool(preview_node.call("play_fullframe_one_shot", click_motion_config)), "viper preview click Live2D should start through the LivePreview one-shot path")
		await _wait_for_one_shot_load(preview_node, "viper preview click")
		_expect(bool(preview_node.call("is_one_shot_playing")), "viper preview click Live2D should remain active immediately after starting")
		var one_shot_config := _confirm_intro_config(screen.characters[viper_index])
		_expect(bool(preview_node.call("play_fullframe_one_shot", one_shot_config)), "viper confirm intro should play through the Live2D preview one-shot path")
		await _wait_for_one_shot_load(preview_node, "viper confirm intro")
		_expect(bool(preview_node.call("is_one_shot_playing")), "viper confirm intro should remain active after starting")
		_expect(is_equal_approx(float(preview_node.get("one_shot_min_duration")), float(screen.characters[viper_index].get("confirm_intro_min_duration", 0.0))), "viper confirm intro should preserve the configured minimum duration in the preview runtime")
		_expect(int(preview_node.get("fullframe_cols")) == 5, "Serin runtime confirm must use five columns")
		_expect(int(preview_node.get("fullframe_rows")) == 5, "Serin runtime confirm must use five rows")
		_expect(int(preview_node.get("fullframe_count")) == 97, "Serin runtime confirm must expose all 97 frames")
		_expect(preview_node.get("fullframe_sheet_texture") is Texture2D, "Serin runtime confirm must load the bandit Texture2D")
		_expect(is_equal_approx(float(preview_node.get("one_shot_stage_scale")), 1.0), "Serin runtime confirm must retain idle scale")
		var stage_offset_value: Variant = preview_node.get("one_shot_stage_offset_ratio")
		_expect(stage_offset_value is Vector2 and stage_offset_value.is_equal_approx(Vector2(-0.0085, 0.002)), "Serin runtime confirm must apply the measured neutral seam correction")
	if preview_node != null:
		_expect(bool(screen._try_begin_confirm_intro(screen.characters[viper_index], "")), "viper live confirm intro should start through the character-select gate")
		await _wait_for_one_shot_load(preview_node, "viper character-select confirm gate")
		_expect(is_equal_approx(float(preview_node.get("one_shot_min_duration")), float(viper.get("confirm_intro_min_duration", 0.0))), "viper live confirm intro should pass min duration to the preview runtime")
		screen._finish_confirm_intro()
	screen._confirm_selection()
	var selection: Dictionary = state.get_selection()
	_expect(str(selection.get("character_id", "")) == "viper", "confirming viper should store the viper character id")
	_expect(str(selection.get("runtime_character_id", "")) == "viper", "confirming viper should store the viper runtime id")
	_expect(str(selection.get("character_name", "")) != "", "confirming viper from character select should store Serin as the display name")

	_expect(int(screen.selected_index) == viper_index, "selection screen should keep viper selected after confirmation")

	var owner := FakeBattleOwner.new()
	root.add_child(owner)
	var startup: Object = BattleSceneStartupController.new()
	startup._apply_selection_state(owner)
	_expect(str(owner.data.get("selected_character_id", "")) == "viper", "battle startup should receive viper character id")
	_expect(str(owner.data.get("selected_runtime_character_id", "")) == "viper", "battle startup should receive viper runtime id")
	_expect(str(owner.data.get("selected_character_type", "")) == "viper", "battle startup should start as viper")

	state.set_character({"id": "soldier", "runtime_id": "soldier", "name": "Soldier"})
	selection = state.get_selection()
	_expect(str(selection.get("runtime_character_id", "")) == "soldier", "confirming soldier should keep the Commando runtime id")
	state.set_character({"id": "commando", "name": "Commando"})
	selection = state.get_selection()
	_expect(str(selection.get("runtime_character_id", "")) == "soldier", "commando alias handoffs should select the Soldier runtime")
	state.set_character({"id": "viper", "name": "Viper"})
	selection = state.get_selection()
	_expect(str(selection.get("runtime_character_id", "")) == "viper", "viper id-only handoffs should still select the viper runtime")

	prewarm.cancel_and_drain_current_request()
	if preview_node != null and preview_node.has_method("clear_runtime_state"):
		preview_node.call("clear_runtime_state")
	preview_node = null
	screen.free()
	screen = null
	# Production keeps the shared /root menu-flow BGM alive through the stage
	# loading screen and releases it when battle BGM starts. This smoke quits
	# before that owner runs, so it must simulate the same terminal handoff.
	MainMenuAudioController.release_preloaded_bgm_player(self)
	owner.free()
	owner = null
	prewarm = null
	startup = null
	if state != null and state.get_parent() == root:
		state.free()
	state = null
	ProjectResourceLoader.clear_caches()
	if failure_count > 0:
		call_deferred("_quit_with_code", 1)
		return
	print("character_selection_viper_start_smoke: ok")
	call_deferred("_quit_with_code", 0)


func _quit_with_code(exit_code: int) -> void:
	# clear_caches transfers pending texture requests to the detached owner.
	# A test that exits here must pump that owner through its terminal get.
	var deadline := Time.get_ticks_msec() + 10000
	while not ProjectResourceLoader._detached_threaded_texture_paths.is_empty() and Time.get_ticks_msec() < deadline:
		ProjectResourceLoader.poll_detached_threaded_texture_results()
		await process_frame
	_expect(ProjectResourceLoader._detached_threaded_texture_paths.is_empty(), "terminal handoff must drain detached texture requests before shutdown")
	ProjectResourceLoader.clear_caches()
	for _i in range(3):
		await process_frame
	# AudioStreamPlaybackWAV is retired by the audio mix thread after stop/free,
	# not synchronously on the scene-tree frame that releases the player.
	OS.delay_msec(250)
	await process_frame
	await process_frame
	quit(exit_code)


func _wait_for_one_shot_load(preview: Control, context: String, max_frames: int = 600) -> void:
	for _frame_index in range(max_frames):
		if not bool(preview.call("is_one_shot_loading")):
			return
		await process_frame
	_expect(false, "%s should leave the threaded loading state" % context)


@warning_ignore("shadowed_variable_base_class")
func _get_or_create_selection_state(root: Node) -> Node:
	var state: Node = root.get_node_or_null("GameSelectionState")
	if state != null:
		return state
	state = GameSelectionState.new()
	state.name = "GameSelectionState"
	root.add_child(state)
	return state



func _expect_han_miryang_painting_b_set(smasher: Dictionary) -> void:
	# 2026-10-04 painting-B set: idle 194 x 1/60 from the painting, click 97 x 1/30 in wide cells placed by a
	# framing rect, chest 97 x 0.021 in the idle's cells; one shared idle/chest trim.
	var candidates: Array = smasher.get("live2d_fullframe_sheet_candidates", [])
	_expect(not candidates.is_empty(), "Han Miryang idle should list fullframe candidates")
	if candidates.is_empty():
		return
	var idle: Dictionary = candidates[0]
	var idle_pages: Array = idle.get("pages", [])
	_expect(str(idle.get("path", "")).ends_with("han_miryang_b_upperbody_idle_stillmotion194_v6_page00.png"), "Han Miryang should load the painting-B idle first")
	_expect(idle_pages.size() == 8 and int(idle.get("count", 0)) == 194, "Han Miryang painting-B idle should page all 194 frames")
	_expect(is_equal_approx(float(idle.get("interval", 0.0)), 1.0 / 60.0), "Han Miryang painting-B idle should keep the accepted 3.23-second pace")
	var shared_trim := Rect2(127.0, 36.0, 738.0, 987.0)
	_expect(idle.get("trim_rect", null) == shared_trim, "Han Miryang idle should use the shared painting-B trim")
	_expect(smasher.get("chest_click_motion_trim_rect", null) == shared_trim, "Han Miryang chest should share the idle trim")
	_expect(smasher.get("chest_click_hit_rect", null) == Rect2(0.2954, 0.3536, 0.3659, 0.1925), "Han Miryang chest hit box should cover the painting-B bust")
	for key in ["confirm_intro", "click_motion"]:
		_expect(int(smasher.get(key + "_count", 0)) == 193, "Han Miryang %s should keep the 97 native frames plus the 96 half steps" % key)
		_expect(is_equal_approx(float(smasher.get(key + "_interval", 0.0)), 1.0 / 48.0), "Han Miryang %s should play the smoothed 1/48 s frames" % key)
		_expect(smasher.get(key + "_trim_rect", null) == Rect2(34.0, 16.0, 1144.0, 1007.0), "Han Miryang %s should trim the wide click cells" % key)
		_expect(smasher.get(key + "_framing_rect", null) == Rect2(189.0, 20.0, 738.0, 987.0), "Han Miryang %s should frame the idle reference" % key)
	_expect(str(smasher.get("chest_click_motion_sheet_path", "")).ends_with("han_miryang_b_upperbody_chest_max97_v2c_page00.png"), "Han Miryang chest should use the painting-B chest take")
	_expect(is_equal_approx(float(smasher.get("chest_click_motion_interval", 0.0)), 0.021), "Han Miryang chest should keep the shared 0.021 s cadence")
	_expect(is_equal_approx(float(smasher.get("click_motion_voice_delay", -1.0)), 1.45), "Han Miryang click voice should start with the speaking mouth in the guard")
	_expect(is_equal_approx(float(smasher.get("chest_click_motion_voice_delay", -1.0)), 0.25), "Han Miryang chest voice should start with the talking mouth")
	var page_paths: Array[String] = []
	for page: Dictionary in idle_pages:
		page_paths.append(str(page.get("path", "")))
	for key in ["click_motion_pages", "chest_click_motion_pages"]:
		for page: Dictionary in smasher.get(key, []):
			page_paths.append(str(page.get("path", "")))
	_expect(page_paths.size() == 20, "Han Miryang painting-B set should page 8 idle + 8 click + 4 chest sheets")
	var lossless: Array = smasher.get("large_live2d_lossless_exception_paths", [])
	for path in page_paths:
		_expect(FileAccess.file_exists(path), "Han Miryang painting-B page should exist: %s" % path)
		_expect(lossless.has(path), "Han Miryang painting-B page should keep the measured Lossless profile: %s" % path)

func _find_character(characters: Array, character_id: String) -> Dictionary:
	for value in characters:
		if value is Dictionary:
			var character: Dictionary = value
			if str(character.get("id", "")) == character_id:
				return character
	return {}


func _find_character_index(characters: Array, character_id: String) -> int:
	for i in range(characters.size()):
		var character: Variant = characters[i]
		if character is Dictionary and str(character.get("id", "")) == character_id:
			return i
	return -1


func _confirm_intro_config(character: Dictionary) -> Dictionary:
	return {
		"path": str(character.get("confirm_intro_sheet_path", "")),
		"pages": character.get("confirm_intro_pages", []),
		"overlay_only": bool(character.get("confirm_intro_overlay_only", false)),
		"overlay_source_rect": character.get("confirm_intro_overlay_source_rect", Rect2()),
		"cols": int(character.get("confirm_intro_cols", 1)),
		"rows": int(character.get("confirm_intro_rows", 1)),
		"count": int(character.get("confirm_intro_count", 1)),
		"interval": float(character.get("confirm_intro_interval", 0.02)),
		"min_interval": float(character.get("confirm_intro_min_interval", 0.01)),
		"min_duration": float(character.get("confirm_intro_min_duration", 0.0)),
		"trim_transparent_source": bool(character.get("confirm_intro_trim_transparent_source", true)),
		"trim_rect": character.get("confirm_intro_trim_rect", Rect2()),
		"transition_duration": float(character.get("confirm_intro_transition_duration", 0.0)),
		"stage_scale": float(character.get("confirm_intro_stage_scale", 1.0)),
		"stage_x_offset_ratio": float(character.get("confirm_intro_stage_x_offset_ratio", 0.0)),
		"stage_y_offset_ratio": float(character.get("confirm_intro_stage_y_offset_ratio", 0.0)),
		"float_motion_enabled": bool(character.get("confirm_intro_float_motion_enabled", false)),
		"align_bottom_to_cutline": bool(character.get("confirm_intro_align_bottom_to_cutline", false)),
		"restore_after_finish": true,
	}


func _prewarm_has_job(prewarm: Object, path: String, type_hint: String) -> bool:
	if prewarm == null or path == "":
		return false
	var current_job_value: Variant = prewarm.get("current_job")
	if current_job_value is Dictionary:
		var current_job: Dictionary = current_job_value
		if str(current_job.get("path", "")) == path and str(current_job.get("type", "")) == type_hint:
			return true
	var jobs_value: Variant = prewarm.get("jobs")
	if not (jobs_value is Array):
		return false
	var jobs: Array = jobs_value
	for job_value in jobs:
		if not (job_value is Dictionary):
			continue
		var job: Dictionary = job_value
		if str(job.get("path", "")) == path and str(job.get("type", "")) == type_hint:
			return true
	return false


func _expect_modular_exit_flash_overlay(flash_overlay: Control, label: String) -> void:
	var field_rect_value: Variant = flash_overlay.get("_field_rect") if flash_overlay != null else null
	_expect(field_rect_value is ColorRect, "%s exit flash should build the field aurora ColorRect with a shader" % label)
	var halo_rect_value: Variant = flash_overlay.get("_halo_rect") if flash_overlay != null else null
	_expect(halo_rect_value is ColorRect, "%s exit flash should build the card halo ColorRect with a shader" % label)
	var white_rect_value: Variant = flash_overlay.get("_white_rect") if flash_overlay != null else null
	_expect(white_rect_value is ColorRect, "%s exit flash should build the white-wash ColorRect for the scene bridge" % label)
	if field_rect_value is ColorRect:
		var field_rect: ColorRect = field_rect_value
		_expect(field_rect.material is ShaderMaterial, "%s exit flash field rect should be driven by a ShaderMaterial" % label)
	if halo_rect_value is ColorRect:
		var halo_rect: ColorRect = halo_rect_value
		_expect(halo_rect.material is ShaderMaterial, "%s exit flash halo rect should be driven by a ShaderMaterial" % label)


func _expect_face_card_crop(screen: Control, character_index: int, label: String) -> void:
	if character_index < 0:
		return
	var character_value: Variant = screen.characters[character_index]
	_expect(character_value is Dictionary, "%s left card should have character data" % label)
	if not (character_value is Dictionary):
		return
	var texture: Texture2D = screen.portrait_textures.get(character_index, null) as Texture2D
	_expect(texture != null, "%s left card portrait texture should load" % label)
	if texture == null:
		return
	var character: Dictionary = character_value
	var source: Rect2 = screen._character_card_face_source_rect(
		texture,
		Rect2(Vector2.ZERO, Vector2(220.0, 180.0)),
		character
	)
	var texture_size := texture.get_size()
	_expect(source.size.y <= texture_size.y * 0.46, "%s left card should crop to a face portrait instead of the full body image" % label)
	_expect(source.position.y <= texture_size.y * 0.36, "%s left card face crop should stay near the upper portrait" % label)
	_expect(source.end.y <= texture_size.y * 0.66, "%s left card face crop should avoid lower-body framing" % label)


func _expect_full_body_floor_matches_rena(screen: Control, info_rect: Rect2) -> void:
	var full_body_rect := Rect2(
		info_rect.position + Vector2(22.0, 252.0),
		Vector2(info_rect.size.x - 44.0, max(180.0, info_rect.size.y - 272.0))
	)
	var target := full_body_rect.grow(-10.0)
	var reference_bottom := -1.0
	for character_value in screen.characters:
		if not (character_value is Dictionary):
			continue
		var character: Dictionary = character_value
		if str(character.get("id", "")) != "soldier":
			continue
		reference_bottom = _full_body_draw_bottom(screen, target, character)
		break
	_expect(reference_bottom > 0.0, "Rena full-body panel should provide the shared floor baseline")
	if reference_bottom <= 0.0:
		return
	for character_value in screen.characters:
		if not (character_value is Dictionary):
			continue
		var character: Dictionary = character_value
		var draw_rect: Rect2 = _full_body_draw_rect(screen, target, character)
		var draw_bottom := draw_rect.end.y
		if draw_bottom <= 0.0:
			continue
		var display_name := str(character.get("character_name", character.get("name", "")))
		_expect(abs(draw_bottom - reference_bottom) <= 0.05, "%s full-body foot baseline should match Rena" % display_name)
		_expect(draw_rect.position.y >= target.position.y - 0.05, "%s full-body art should stay inside the top of the right panel after floor alignment" % display_name)


func _full_body_draw_bottom(screen: Control, target: Rect2, character: Dictionary) -> float:
	var draw_rect := _full_body_draw_rect(screen, target, character)
	return draw_rect.end.y


func _full_body_draw_rect(screen: Control, target: Rect2, character: Dictionary) -> Rect2:
	var trim_value: Variant = character.get("full_body_live2d_trim_rect", Rect2())
	if not (trim_value is Rect2):
		return Rect2()
	var trim: Rect2 = trim_value
	if trim.size.x <= 1.0 or trim.size.y <= 1.0:
		return Rect2()
	return screen._build_full_body_live2d_fit_rect(trim.size, target, character)


func _expect_click_motion_voice(screen: Control, character: Dictionary, label: String, expected_suffix: String, expected_delay: float, expected_volume: float) -> void:
	screen._stop_click_motion_voice()
	var configured_path := str(character.get("click_motion_voice_path", ""))
	if configured_path == "":
		configured_path = str(character.get("confirm_intro_voice_path", ""))
	_expect(configured_path.ends_with(expected_suffix), "%s click Live2D voice should resolve to the accepted select voice asset" % label)
	screen._prepare_click_motion_voice(character)
	var player := screen.get("click_motion_voice_player") as AudioStreamPlayer
	_expect(player != null, "%s click Live2D voice should have an AudioStreamPlayer" % label)
	if player == null:
		return
	_expect(player.stream != null, "%s click Live2D voice should load a stream" % label)
	if expected_delay > 0.0:
		_expect(bool(screen.get("click_motion_voice_pending")), "%s click Live2D voice should arm delayed playback" % label)
	else:
		_expect(not bool(screen.get("click_motion_voice_pending")), "%s zero-delay click voice should start immediately" % label)
		_expect(player.playing, "%s zero-delay click voice should already be playing" % label)
	_expect(is_equal_approx(float(screen.get("click_motion_voice_delay_remaining")), expected_delay), "%s click Live2D voice should inherit the tuned delay" % label)
	_expect(is_equal_approx(player.volume_db, expected_volume), "%s click Live2D voice should inherit the tuned volume" % label)
	screen._stop_click_motion_voice()


func _expect_character_select_bgm_loop(screen: Control) -> void:
	var player := screen.get("character_select_bgm_player") as AudioStreamPlayer
	_expect(player != null, "character-select BGM player should be created")
	if player == null:
		return
	_expect(player.stream != null, "character-select BGM player should load the BGM stream")
	var callback := Callable(screen, "_on_character_select_bgm_finished")
	_expect(player.is_connected("finished", callback), "character-select BGM should reconnect through the finished signal for looping")
	player.stop()
	screen._on_character_select_bgm_finished()
	_expect(player.playing, "character-select BGM should restart when the stream finishes")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failure_count += 1
	push_error(message)
