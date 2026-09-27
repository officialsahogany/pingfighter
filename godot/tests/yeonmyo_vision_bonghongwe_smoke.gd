extends SceneTree

const BossAiState := preload("res://scripts/ai/boss_ai_state.gd")
const BattleSkillIconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const SmasherSkillOrbSlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const StatusEffectState := preload("res://scripts/status/status_effect_state.gd")
const YeonmyoVisionChosikRenderer := preload("res://scripts/characters/yeonmyo_vision_chosik_renderer.gd")
const YeonmyoVisionChosikState := preload("res://scripts/characters/yeonmyo_vision_chosik_state.gd")

const SKILL_ID := "yeonmyo_vision_bonghongwe"
const UNLOCK_ID := "unlock_yeonmyo_vision_bonghongwe"
const SOURCE := "yeonmyo_vision_bonghongwe"
const RENDERER_SOURCE_PATH := "res://scripts/characters/yeonmyo_vision_chosik_renderer.gd"
const ORB_ICON_PATH := "res://assets/sprites/skills/yeonmyo_vision_bonghongwe_skill_orb_imagegen_v1.png"
const MANUAL_ICON_PATH := "res://assets/sprites/perks/yeonmyo_vision_bonghongwe_manual_icon_imagegen_v1.png"
const LANE_Y := 25.0
const BOSS_HEIGHT := 40.0
# Production landing: the targeted boss center (380, 45) plus 70px forward.
const PRODUCTION_CHEST_POS := Vector2(380.0, 115.0)
# Nearest hitbox corner of a boss at x=480 to the smoke center (380, 101).
const NEAREST_BESIDE_BOSS := 106.283
const FRAME_72 := 1.0 / 72.0
# Mid-field chest so every sampled direction of the widest cloud stays inside
# the field (the contact circle itself does not care about walls).
const MID_FIELD_CHEST_POS := Vector2(380.0, 420.0)
const EDGE_SAMPLE_OFFSET := 2.0
const EDGE_SAMPLE_DIRECTIONS := 64
const EXPECTED_NAMES := {
	"ko": "연묘 비전 · 봉혼궤",
	"en": "Yeonmyo Vision · Soul-Sealing Chest",
	"zh": "莲妙秘传 · 封魂柜",
	"ja": "蓮妙秘伝・封魂櫃",
	"es": "Visión de Yeonmyo · Cofre sellalmas",
	"pt-BR": "Visão de Yeonmyo · Baú sela-almas",
	"ru": "Тайное искусство Ёнмё · Ларец печати душ",
}

var _failures: Array[String] = []


class FakeOwner:
	extends RefCounted
	var selected_character_type := "smasher"
	var current_stage := 3
	var special_gauge := 250.0
	var boss_pos := Vector2(330.0, 25.0)
	var boss_pos_prev := Vector2(330.0, 25.0)
	var boss_vel := 0.0
	var boss_paddle_width := 100.0
	var boss_interp_last_physics_usec := 0
	var weather_event_active := false


class FakeSkillConfig:
	extends RefCounted
	func is_skill_equipped(skill_id: String) -> bool:
		return skill_id == SKILL_ID

	func get_cooldown_seconds(_skill_id: String) -> float:
		return 35.0


class FakeStage2State:
	extends RefCounted
	var immune := true
	func is_boss_status_immune() -> bool:
		return immune


class FakeRegistry:
	extends RefCounted
	var stage2 := FakeStage2State.new()
	func get_instance(key: String) -> Object:
		return stage2 if key == "stage2_boss_skill_state" else null


class FakeAudio:
	extends RefCounted
	var whip_calls := 0
	var dollcurse_calls := 0
	var chest_land_calls := 0
	var box_open_calls := 0
	var vent_calls := 0
	func play_whip() -> void:
		whip_calls += 1
	func play_stage3_dollcurse() -> void:
		dollcurse_calls += 1
	func play_stage3_chest_land() -> void:
		chest_land_calls += 1
	func play_result_box_open() -> void:
		box_open_calls += 1
	func play_stage3_bonghongwe_vent() -> void:
		vent_calls += 1
	func stop_dash_delay() -> void:
		pass


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_catalog_and_debug_grant()
	_verify_copy_states_new_rules_and_fits_tooltip()
	_verify_icon_pair_registration()
	_verify_renderer_preserves_parent_transform()
	_verify_activation_landing_and_recast_block()
	_verify_throw_target_follows_field_width()
	_verify_unpassed_chest_stays_closed_until_expiry()
	_verify_walking_pass_opens_without_dash()
	_verify_pass_during_landing_opens_after_settle()
	_verify_narrow_fast_sweep_opens_but_relocation_does_not()
	_verify_confused_only_while_touching_spreading_smoke()
	_verify_rim_exit_is_immediate_and_keeps_other_sources()
	_verify_dash_into_smoke_is_cancelled()
	_verify_stage2_immunity_blocks_and_releases()
	_verify_stage2_registry_immunity_matches_production_route()
	_verify_smoke_vents_seven_seconds_then_fades()
	_verify_round_cleanup_clears_only_owned_confusion()
	await _verify_visible_smoke_edge_is_the_contact_edge()
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("yeonmyo_vision_bonghongwe_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_catalog_and_debug_grant() -> void:
	_expect_eq(CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID, SKILL_ID, "canonical skill id")
	_expect_eq(CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_UNLOCK_ID, UNLOCK_ID, "canonical unlock id")
	var data := CommonSkillCatalog.get_skill_data(SKILL_ID)
	_expect_eq(str(data.get("korean", "")), "연묘 비전 · 봉혼궤", "Korean display name")
	_expect_eq(float(data.get("cost", 0.0)), 200.0, "gauge cost")
	_expect_eq(float(data.get("cooldown", 0.0)), 35.0, "base cooldown")
	_expect(bool(data.get("vision_chosik", false)), "catalog vision marker")
	_expect_eq(CommonSkillCatalog.get_unlock_id_for_skill(SKILL_ID), UNLOCK_ID, "skill to unlock mapping")
	_expect_eq(CommonSkillCatalog.get_skill_id_for_unlock(UNLOCK_ID), SKILL_ID, "unlock to skill mapping")
	for language: String in EXPECTED_NAMES:
		LanguageSettings.set_test_locale_override(language)
		var localized := CommonSkillCatalog.get_skill_data(SKILL_ID)
		_expect_eq(str(localized.get("korean", "")), str(EXPECTED_NAMES[language]), "%s localized display name" % language)
		_expect(not str(localized.get("description", "")).is_empty(), "%s localized description" % language)
	LanguageSettings.set_test_locale_override("")
	var found_debug_entry := false
	for entry_value in RuntimePerkCatalog.new().get_debug_perk_entries():
		if entry_value is Dictionary and str((entry_value as Dictionary).get("id", "")) == UNLOCK_ID:
			found_debug_entry = str((entry_value as Dictionary).get("debug_group", "")) == "vision"
	_expect(found_debug_entry, "F4 debug grant should expose the Vision Chosik")


func _verify_copy_states_new_rules_and_fits_tooltip() -> void:
	# The tooltip silently drops wrapped lines past description_max_lines, so every
	# locale must fit its three hard lines at the real width, or the "only while
	# touching" sentence disappears in play.
	var tooltip_renderer := SmasherSkillOrbTooltipRenderer.new()
	var max_width := SmasherSkillOrbTooltipRenderer.TOOLTIP_WIDTH - SmasherSkillOrbTooltipRenderer.PADDING * 2.0
	for language: String in EXPECTED_NAMES:
		LanguageSettings.set_test_locale_override(language)
		var skill_data := CommonSkillCatalog.get_skill_data(SKILL_ID)
		var unlock_data := CommonSkillCatalog.get_unlock_perk_data(UNLOCK_ID)
		var description := str(skill_data.get("description", ""))
		var manual_description := str((unlock_data.get("descriptions", {}) as Dictionary).get(1, ""))
		_expect(description.contains("12"), "%s description keeps the 12-second chest lifetime" % language)
		_expect(description.contains("7"), "%s description publishes the 7-second smoke" % language)
		_expect(not description.contains("3"), "%s description must not keep the retired 3-second rules" % language)
		_expect(manual_description.contains("7"), "%s manual publishes the 7-second smoke" % language)
		_expect(not manual_description.contains("3"), "%s manual must not keep the retired 3-second confusion" % language)
		var max_lines := int(skill_data.get("description_max_lines", 3))
		var wrapped: Array[String] = tooltip_renderer._wrap_text(description, ThemeDB.fallback_font, 12, max_width, 99)
		_expect(
			wrapped.size() <= max_lines,
			"%s description should fit %d tooltip lines, got %d: %s" % [language, max_lines, wrapped.size(), " | ".join(wrapped)]
		)
	LanguageSettings.set_test_locale_override("ko")
	var ko_data := CommonSkillCatalog.get_skill_data(SKILL_ID)
	var ko_unlock := CommonSkillCatalog.get_unlock_perk_data(UNLOCK_ID)
	for text: String in [
		str(ko_data.get("description", "")),
		str(ko_data.get("motion_hint", "")),
		str((ko_unlock.get("descriptions", {}) as Dictionary).get(1, "")),
	]:
		_expect(text.find("대시") < 0 and text.find("대쉬") < 0, "ko copy must not leak the dash loanword: %s" % text)
		_expect(text.find("—") < 0, "ko copy must not use an em dash: %s" % text)
		_expect(text.find("지나") >= 0 or text.find("번집") >= 0, "ko copy should describe the pass or the spreading smoke: %s" % text)
	LanguageSettings.set_test_locale_override("")


func _verify_icon_pair_registration() -> void:
	_expect(ResourceLoader.exists(ORB_ICON_PATH), "runtime Chosik orb PNG should exist")
	_expect(ResourceLoader.exists(MANUAL_ICON_PATH), "unlock perk manual PNG should exist")
	_expect(ResourceLoader.load(ORB_ICON_PATH) is Texture2D, "runtime Chosik orb PNG should load")
	_expect(ResourceLoader.load(MANUAL_ICON_PATH) is Texture2D, "unlock perk manual PNG should load")
	_expect_eq(str(RuntimePerkIconRenderer.SKILL_ICON_PATHS.get(SKILL_ID, "")), ORB_ICON_PATH, "perk renderer runtime icon path")
	_expect_eq(str(RuntimePerkIconRenderer.MANUAL_ICON_PATHS.get(UNLOCK_ID, "")), MANUAL_ICON_PATH, "perk renderer manual icon path")
	for icon_paths: Dictionary in [
		BattleSkillIconPaths.SMASHER_SKILL_ICON_PATHS,
		BattleSkillIconPaths.VIPER_SKILL_ICON_PATHS,
		BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS,
	]:
		_expect_eq(str(icon_paths.get(SKILL_ID, "")), ORB_ICON_PATH, "shared battle icon map")
	var slot_renderer := SmasherSkillOrbSlotRenderer.new()
	_expect(
		slot_renderer._resolve_skill_icon_texture(SKILL_ID, {}) is Texture2D,
		"shared orb slot should select the Chosik PNG before procedural fallback"
	)
	var perk_renderer := RuntimePerkIconRenderer.new()
	_expect(perk_renderer.has_icon(SKILL_ID), "perk renderer should resolve the runtime Chosik PNG")
	_expect(perk_renderer.has_icon(UNLOCK_ID), "perk renderer should resolve the dedicated manual PNG")


func _verify_renderer_preserves_parent_transform() -> void:
	var renderer_source := FileAccess.get_file_as_string(RENDERER_SOURCE_PATH).replace("\r\n", "\n")
	_expect(not renderer_source.is_empty(), "should read Yeonmyo Vision renderer source")
	_expect(
		renderer_source.find("draw_set_transform") < 0,
		"Yeonmyo Vision renderer must not replace the active playfield transform"
	)
	_expect(
		renderer_source.find("draw_colored_polygon") >= 0,
		"Yeonmyo Vision rotated shapes should transform polygon points directly"
	)
	_expect(
		renderer_source.find("draw_circle") < 0,
		"Yeonmyo Vision smoke should blit the baked puff instead of triangulated circles"
	)


func _verify_activation_landing_and_recast_block() -> void:
	var state := YeonmyoVisionChosikState.new()
	var status := StatusEffectState.new()
	var owner := FakeOwner.new()
	var audio := FakeAudio.new()
	var deps := {
		"owner": owner,
		"skill_config": FakeSkillConfig.new(),
		"status_effect_state": status,
		"audio": audio,
	}
	var config := _base_player_config(owner)
	var result: Dictionary = state.update(0.0, {"down_pressed": true}, true, Vector2(300.0, 700.0), config, deps)
	_expect(bool(result.get("activated", false)), "Shift+S should activate")
	_expect_eq(float(result.get("special_gauge", -1.0)), 50.0, "activation spends 200 gauge once")
	_expect_eq(audio.dollcurse_calls, 1, "activation uses the curse-cast cue")
	_expect_eq(audio.whip_calls, 0, "specific curse-cast cue suppresses the whip fallback")
	# The boss walks away while the chest flies, so the landing itself stays closed.
	_place_boss(owner, Vector2(600.0, LANE_Y))
	state.update(0.41, {"down_pressed": false}, false, Vector2.ZERO, config, deps)
	var airborne := state.get_snapshot()
	_expect_eq(str(airborne.get("phase", "")), "throw", "chest remains airborne at half time")
	_expect(float(airborne.get("throw_height", 0.0)) > 140.0, "throw follows a high gravity arc")
	_expect(
		_as_vector2(airborne.get("chest_pos", Vector2.ZERO)).y
		< _as_vector2(airborne.get("throw_ground_pos", Vector2.ZERO)).y,
		"airborne chest is separated from its moving ground projection"
	)
	_expect(absf(float(airborne.get("throw_rotation", 0.0))) > 1.0, "airborne chest visibly tumbles")
	state.update(0.41, {"down_pressed": false}, false, Vector2.ZERO, config, deps)
	var landed := state.get_snapshot()
	_expect_eq(str(landed.get("phase", "")), "closed", "throw should land as a closed chest")
	_expect_eq(state.chest_pos, PRODUCTION_CHEST_POS, "chest lands 70px in front of the boss center it targeted")
	_expect(not bool(landed.get("chest_opened", true)), "landing alone must not open the chest")
	_expect(not bool(landed.get("smoke_confusion_consumed", true)), "landing alone must not confuse the boss")
	_expect_eq(float(landed.get("active_remaining", 0.0)), 12.0, "chest lifetime")
	_expect_eq(audio.chest_land_calls, 1, "landing impact cue fires once")
	_expect_eq(audio.box_open_calls + audio.vent_calls, 0, "landing alone plays no lid or smoke sound")
	_expect(status.get_status("boss", "confusion").is_empty(), "landing emits no confusion")
	_tick(state, config, deps, 1.0, 0.1)
	_expect_eq(state.phase, "closed", "a boss that never crosses the chest leaves it closed")
	state.reset_cooldowns()
	state.update(0.0, {"down_pressed": false}, true, Vector2.ZERO, config, deps)
	var blocked: Dictionary = state.update(0.0, {"down_pressed": true}, true, Vector2.ZERO, config, deps)
	_expect(not bool(blocked.get("activated", false)), "active chest hard-blocks recast after cooldown reset")
	_expect_eq(owner.special_gauge, 50.0, "blocked recast does not spend gauge")


func _verify_throw_target_follows_field_width() -> void:
	var wide_owner := FakeOwner.new()
	_place_boss(wide_owner, Vector2(1100.0, LANE_Y))
	var wide_state := YeonmyoVisionChosikState.new()
	var wide_config := _base_player_config(wide_owner)
	wide_config["width"] = 1334.0
	wide_state.update(0.0, {"down_pressed": true}, true, Vector2(300.0, 700.0), wide_config, _deps(wide_owner, StatusEffectState.new()))
	_expect_eq(wide_state.throw_target_pos.x, 1150.0, "wide 1334px field lands the chest in front of a right-side boss")
	var narrow_owner := FakeOwner.new()
	_place_boss(narrow_owner, Vector2(700.0, LANE_Y))
	var narrow_state := YeonmyoVisionChosikState.new()
	narrow_state.update(0.0, {"down_pressed": true}, true, Vector2(300.0, 700.0), _base_player_config(narrow_owner), _deps(narrow_owner, StatusEffectState.new()))
	_expect_eq(narrow_state.throw_target_pos.x, 720.0, "760px field still keeps the chest off the side wall")


func _verify_unpassed_chest_stays_closed_until_expiry() -> void:
	var owner := FakeOwner.new()
	var status := StatusEffectState.new()
	# Right edge 350 stays left of the chest column 354..406.
	_place_boss(owner, Vector2(250.0, LANE_Y))
	var state := _landed_state()
	var config := _base_player_config(owner)
	var deps := _deps(owner, status)
	_tick(state, config, deps, 11.9, 0.1)
	_expect_eq(state.phase, "closed", "a boss beside the chest column does not open it")
	_tick(state, config, deps, 0.3, 0.1)
	_expect_eq(state.phase, "idle", "an unopened chest expires after its lifetime")
	_expect(not state.chest_opened, "expiry is not an opening")
	_expect(status.get_status("boss", "confusion").is_empty(), "expired chest never confuses")


func _verify_walking_pass_opens_without_dash() -> void:
	var owner := FakeOwner.new()
	var status := StatusEffectState.new()
	var ai := BossAiState.new()
	var state := _landed_state()
	var config := _base_player_config(owner)
	var deps := _deps(owner, status, ai)
	var audio: FakeAudio = deps["audio"]
	_move_boss(owner, Vector2(224.0, LANE_Y), Vector2(240.0, LANE_Y))
	state.update(0.016, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(state.phase, "closed", "approaching boss has not reached the chest column yet")
	_expect_eq(audio.box_open_calls + audio.vent_calls, 0, "a closed chest is silent")
	_move_boss(owner, Vector2(240.0, LANE_Y), Vector2(256.0, LANE_Y))
	state.update(0.016, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(audio.box_open_calls, 1, "the lid opens with the result-box open cue once")
	_expect_eq(audio.vent_calls, 1, "the smoke vent cue starts with the lid once")
	_expect(not bool(ai.get_dash_token_snapshot().get("active", true)), "the opener is a plain walk, not a dash")
	_expect_eq(state.phase, "open", "a walking boss crossing the chest column opens it")
	_expect(state.chest_opened, "opened chest state is latched")
	_expect_eq(state.smoke_elapsed, 0.0, "smoke starts on the opening frame")
	_expect_eq(state.get_smoke_radius(), YeonmyoVisionChosikState.SMOKE_RADIUS_START, "smoke starts small")
	_expect(not state.is_boss_in_smoke(), "opening is separate from touching the smoke")
	_expect(status.get_status("boss", "confusion").is_empty(), "the boss at the column edge is not yet in the smoke")
	state.update(0.5, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(audio.box_open_calls + audio.vent_calls, 2, "venting does not retrigger the opening sounds")


func _verify_pass_during_landing_opens_after_settle() -> void:
	var owner := FakeOwner.new()
	var state := _landed_state()
	state.landing_elapsed = 0.0
	var config := _base_player_config(owner)
	var deps := _deps(owner, StatusEffectState.new())
	var audio: FakeAudio = deps["audio"]
	_move_boss(owner, Vector2(300.0, LANE_Y), Vector2(330.0, LANE_Y))
	state.update(0.1, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(state.phase, "closed", "the lid waits for the landing bounce to settle")
	_expect_eq(audio.box_open_calls, 0, "no lid sound before the chest settles")
	_place_boss(owner, Vector2(600.0, LANE_Y))
	state.update(0.1, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(state.phase, "closed", "still settling after the boss has left")
	state.update(0.2, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(state.phase, "open", "a pass during the landing bounce opens the chest once it settles")
	_expect_eq(audio.box_open_calls, 1, "the deferred opening plays the lid sound on the settle frame")
	_expect_eq(audio.vent_calls, 1, "the deferred opening starts the smoke vent on the settle frame")


func _verify_narrow_fast_sweep_opens_but_relocation_does_not() -> void:
	var owner := FakeOwner.new()
	owner.boss_paddle_width = 20.0
	var state := _landed_state()
	# Neither 20px endpoint touches the 354..406 column; only the sweep does.
	_move_boss(owner, Vector2(320.0, LANE_Y), Vector2(410.0, LANE_Y))
	state.update(0.016, {}, false, Vector2.ZERO, _base_player_config(owner), _deps(owner, StatusEffectState.new()))
	_expect_eq(state.phase, "open", "a fast narrow boss cannot tunnel past the chest")
	var relocated_owner := FakeOwner.new()
	var relocated_state := _landed_state()
	_move_boss(relocated_owner, Vector2(100.0, LANE_Y), Vector2(600.0, LANE_Y))
	relocated_state.update(0.016, {}, false, Vector2.ZERO, _base_player_config(relocated_owner), _deps(relocated_owner, StatusEffectState.new()))
	_expect_eq(relocated_state.phase, "closed", "a relocation jump across the field is not a pass")


func _verify_confused_only_while_touching_spreading_smoke() -> void:
	var owner := FakeOwner.new()
	var status := StatusEffectState.new()
	var state := _opened_state()
	var config := _base_player_config(owner)
	var deps := _deps(owner, status)
	# Beside the chest: 106px from the smoke center, outside the young cloud.
	_place_boss(owner, Vector2(480.0, LANE_Y))
	var young_radius: float = state.get_smoke_radius()
	var first_touch_time := -1.0
	var touching_frames := 0
	var frames := 0
	while state.smoke_elapsed < 6.5:
		state.update(FRAME_72, {}, false, Vector2.ZERO, config, deps)
		var confused := not status.get_status_source("boss", "confusion", SOURCE).is_empty()
		if confused and first_touch_time < 0.0:
			first_touch_time = state.smoke_elapsed
			_expect(
				state.get_smoke_radius() >= NEAREST_BESIDE_BOSS - 0.01,
				"confusion starts only once the drawn radius reaches the boss (r=%.2f)" % state.get_smoke_radius()
			)
		if first_touch_time >= 0.0:
			frames += 1
			touching_frames += 1 if confused else 0
		# The effects path ticks the status after the boss AI read it this frame.
		status.update(FRAME_72 * 60.0)
	_expect(young_radius < NEAREST_BESIDE_BOSS, "the young cloud does not reach the boss beside the chest")
	_expect(first_touch_time > 1.0, "the spreading smoke catches the boss later (first touch %.2fs)" % first_touch_time)
	_expect(frames > 0 and touching_frames == frames, "confusion holds on every frame inside at 72Hz (%d/%d)" % [touching_frames, frames])
	_expect(state.smoke_confusion_consumed, "the cast records that the boss touched its smoke")
	# Leave: the owned confusion ends on the same update, before any status tick.
	_place_boss(owner, Vector2(650.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(status.get_status_source("boss", "confusion", SOURCE).is_empty(), "leaving the smoke ends the confusion at once")
	_expect(not state.is_boss_in_smoke(), "boss is tracked as outside")
	_expect(state.smoke_confusion_consumed, "the touched-this-cast latch survives leaving")
	# Re-enter: confused again.
	_place_boss(owner, Vector2(330.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(not status.get_status_source("boss", "confusion", SOURCE).is_empty(), "re-entering the smoke confuses again")


func _verify_rim_exit_is_immediate_and_keeps_other_sources() -> void:
	# "Only while touching" (user 2026-09-27): entering and leaving use the same
	# circle, with no exit grace band.
	var owner := FakeOwner.new()
	var status := StatusEffectState.new()
	var state := _opened_state()
	state.smoke_elapsed = 3.0
	var config := _base_player_config(owner)
	var deps := _deps(owner, status)
	var radius: float = state.get_smoke_radius()
	_place_boss(owner, Vector2(330.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(state.is_boss_in_smoke(), "boss over the chest is inside")
	status.apply_status("boss", "confusion", 150.0, {}, "viper_nerve_strike")
	_place_boss(owner, Vector2(_boss_x_at_rim_gap(radius, 1.0), LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(not state.is_boss_in_smoke(), "a boss 1px past the rim is already outside (no exit grace)")
	_expect(status.get_status_source("boss", "confusion", SOURCE).is_empty(), "exit clears the owned source")
	_expect(not status.get_status_source("boss", "confusion", "viper_nerve_strike").is_empty(), "exit keeps another skill's confusion")
	_expect(not status.get_status("boss", "confusion").is_empty(), "the boss stays confused by the other source")
	_place_boss(owner, Vector2(_boss_x_at_rim_gap(radius, -1.0), LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(state.is_boss_in_smoke(), "touching the rim enters the smoke")
	_expect(not status.get_status_source("boss", "confusion", SOURCE).is_empty(), "re-entry at the rim confuses again")


func _verify_dash_into_smoke_is_cancelled() -> void:
	var owner := FakeOwner.new()
	var status := StatusEffectState.new()
	var ai := BossAiState.new()
	ai.boss_dash_active = true
	ai.boss_dash_timer_frames = 10.0
	var state := _opened_state()
	state.smoke_elapsed = 1.0
	var config := _base_player_config(owner)
	var deps := _deps(owner, status, ai)
	_place_boss(owner, Vector2(650.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(ai.boss_dash_active, "a dash outside the smoke is untouched")
	_place_boss(owner, Vector2(330.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(not ai.boss_dash_active, "a dash carried into the smoke ends there")
	_expect_eq(ai.boss_dash_stun_timer_frames, 0.0, "smoke contact adds no recovery stun")
	_expect(not status.get_status_source("boss", "confusion", SOURCE).is_empty(), "the dashing boss is confused inside")


func _verify_stage2_immunity_blocks_and_releases() -> void:
	var owner := FakeOwner.new()
	owner.current_stage = 2
	var status := StatusEffectState.new()
	var ai := BossAiState.new()
	ai.boss_dash_active = true
	ai.boss_dash_timer_frames = 10.0
	var state := _opened_state()
	state.smoke_elapsed = 1.0
	var config := _base_player_config(owner)
	config["stage2_speed_defense_status_immunity_active"] = true
	var deps := _deps(owner, status, ai)
	_place_boss(owner, Vector2(330.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(status.get_status("boss", "confusion").is_empty(), "Stage 2 immunity applies nothing")
	_expect(ai.boss_dash_active, "Stage 2 immunity keeps the dash")
	_expect(not state.smoke_confusion_consumed, "immune contact is not recorded as a touch")
	config["stage2_speed_defense_status_immunity_active"] = false
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(not status.get_status_source("boss", "confusion", SOURCE).is_empty(), "immunity ending inside the smoke confuses")
	_expect(not ai.boss_dash_active, "and then ends the dash")
	config["stage2_speed_defense_status_immunity_active"] = true
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(status.get_status_source("boss", "confusion", SOURCE).is_empty(), "immunity returning releases the owned confusion")


func _verify_stage2_registry_immunity_matches_production_route() -> void:
	# Production player-control config carries no stage2_* keys; immunity reaches
	# the state only through the registry fallback.
	var owner := FakeOwner.new()
	owner.current_stage = 2
	var status := StatusEffectState.new()
	var registry := FakeRegistry.new()
	var state := _opened_state()
	state.smoke_elapsed = 1.0
	var config := _base_player_config(owner)
	var deps := _deps(owner, status)
	deps["registry"] = registry
	_place_boss(owner, Vector2(330.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(status.get_status("boss", "confusion").is_empty(), "registry-reported Stage 2 immunity applies nothing")
	registry.stage2.immune = false
	state.update(0.0, {}, false, Vector2.ZERO, config, deps)
	_expect(not status.get_status_source("boss", "confusion", SOURCE).is_empty(), "registry immunity ending confuses the boss inside")


func _verify_smoke_vents_seven_seconds_then_fades() -> void:
	var owner := FakeOwner.new()
	var status := StatusEffectState.new()
	var state := _opened_state()
	var config := _base_player_config(owner)
	var deps := _deps(owner, status)
	_place_boss(owner, Vector2(330.0, LANE_Y))
	var previous_radius: float = state.get_smoke_radius()
	_expect_eq(previous_radius, YeonmyoVisionChosikState.SMOKE_RADIUS_START, "radius starts at the opening puff")
	for step in range(7):
		state.update(1.0 if step < 6 else 0.99, {}, false, Vector2.ZERO, config, deps)
		var radius: float = state.get_smoke_radius()
		_expect(radius > previous_radius, "smoke keeps widening at %.2fs" % state.smoke_elapsed)
		previous_radius = radius
	_expect(not status.get_status_source("boss", "confusion", SOURCE).is_empty(), "the boss inside is confused at 6.99s")
	state.update(0.02, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(state.phase, "open", "the cloud lingers briefly after venting")
	_expect(is_equal_approx(state.get_smoke_radius(), YeonmyoVisionChosikState.SMOKE_RADIUS_END), "radius holds its widest size while fading")
	_expect(state.get_smoke_alpha() < 1.0, "the lingering cloud is fading")
	_expect(status.get_status_source("boss", "confusion", SOURCE).is_empty(), "confusion stops when the 7-second vent ends")
	state.update(YeonmyoVisionChosikState.SMOKE_FADE_SEC, {}, false, Vector2.ZERO, config, deps)
	_expect_eq(state.phase, "idle", "the chest and smoke clean up after the fade")
	_expect_eq(state.get_smoke_radius(), 0.0, "no smoke after cleanup")


func _verify_round_cleanup_clears_only_owned_confusion() -> void:
	var owner := FakeOwner.new()
	var status := StatusEffectState.new()
	var state := _opened_state()
	state.smoke_elapsed = 2.0
	var deps := _deps(owner, status)
	_place_boss(owner, Vector2(330.0, LANE_Y))
	state.update(0.0, {}, false, Vector2.ZERO, _base_player_config(owner), deps)
	status.apply_status("boss", "confusion", 150.0, {}, "viper_nerve_strike")
	state.cooldown_remaining = 19.0
	state.reset_round(deps)
	_expect_eq(state.phase, "idle", "round cleanup removes the chest")
	_expect(not state.chest_opened and not state.smoke_confusion_consumed, "round cleanup clears open and touch flags")
	_expect(not state.is_boss_in_smoke(), "round cleanup clears contact")
	_expect(status.get_status_source("boss", "confusion", SOURCE).is_empty(), "round cleanup clears the owned confusion")
	_expect(not status.get_status_source("boss", "confusion", "viper_nerve_strike").is_empty(), "round cleanup keeps other sources")
	_expect_eq(state.cooldown_remaining, 19.0, "round cleanup preserves cooldown")


func _verify_visible_smoke_edge_is_the_contact_edge() -> void:
	# Composite the quads the production draw really submitted (same baked images,
	# GPU-style bilinear sampling) and compare visibility with the contact test in
	# every direction, across the whole vent.
	var probe := VisionDrawProbe.new()
	root.add_child(probe)
	var state: Object = probe.state
	state.phase = "open"
	state.chest_opened = true
	state.chest_pos = MID_FIELD_CHEST_POS
	var renderer: Object = state.renderer
	var visible_level := YeonmyoVisionChosikRenderer.SMOKE_VISIBLE_COVERAGE
	var young_radius := 0.0
	var wide_radius := 0.0
	for elapsed: float in [0.0, 0.5, 3.0, 6.0, 6.99]:
		state.smoke_elapsed = elapsed
		var radius: float = state.get_smoke_radius()
		var center: Vector2 = state.get_smoke_center()
		if elapsed == 0.5:
			young_radius = radius
		if elapsed == 6.0:
			wide_radius = radius
		await _redraw(probe)
		var hidden_contact := 0
		var visible_outside := 0
		var contact_mismatch := 0
		for index in range(EDGE_SAMPLE_DIRECTIONS):
			var direction := Vector2.from_angle(TAU * float(index) / float(EDGE_SAMPLE_DIRECTIONS))
			var inside := center + direction * (radius - EDGE_SAMPLE_OFFSET)
			var outside := center + direction * (radius + EDGE_SAMPLE_OFFSET)
			if float(renderer.get_smoke_coverage_at(inside)) < visible_level:
				hidden_contact += 1
			if float(renderer.get_smoke_coverage_at(outside)) >= visible_level:
				visible_outside += 1
			if not _point_touches_smoke(state, inside) or _point_touches_smoke(state, outside):
				contact_mismatch += 1
		_expect(hidden_contact == 0, "at %.2fs (r=%.1f) the smoke is visible just inside every contact point (%d hidden)" % [elapsed, radius, hidden_contact])
		_expect(visible_outside == 0, "at %.2fs (r=%.1f) no visible smoke lies outside the contact circle (%d visible)" % [elapsed, radius, visible_outside])
		_expect(contact_mismatch == 0, "at %.2fs (r=%.1f) contact is true just inside and false just outside (%d mismatches)" % [elapsed, radius, contact_mismatch])
	_expect(probe.draw_count > 0, "the probe drew through the production state draw")
	# Minimum under severe LOD is 1 veil + 2 inner + 8 rim + 2 plumes + 1 core; a
	# thinned rim (the hazard edge) would drop below it.
	_expect(int(renderer.last_smoke_quad_count) >= 14 and int(renderer.last_smoke_quad_count) <= 18, "smoke keeps the full rim in a bounded puff stack (%d)" % int(renderer.last_smoke_quad_count))
	var puff: Texture2D = renderer.get_puff_texture()
	_expect(puff is CanvasTexture, "the baked puff carries its own filter")
	_expect(
		puff is CanvasTexture and (puff as CanvasTexture).texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR,
		"the magnified puff stays LINEAR under the NEAREST battle shell"
	)
	_expect(wide_radius > young_radius + 60.0, "the smoke visibly widens (%.1f -> %.1f)" % [young_radius, wide_radius])
	state.smoke_elapsed = 6.0
	state.chest_pos = Vector2(40.0, PRODUCTION_CHEST_POS.y)
	await _redraw(probe)
	var bounds: Rect2 = renderer.last_smoke_drawn_bounds
	_expect(bounds.size.x > 0.0, "wall-side smoke still draws")
	_expect(bounds.position.x >= -0.01 and bounds.position.y >= -0.01, "wall-side smoke is clipped to the field (%s)" % str(bounds))
	_expect(bounds.end.x <= 760.01 and bounds.end.y <= 750.01, "wall-side smoke stays inside the field (%s)" % str(bounds))
	var wall_center: Vector2 = state.get_smoke_center()
	_expect(
		float(renderer.get_smoke_coverage_at(Vector2(1.0, wall_center.y))) >= visible_level,
		"the cloud visibly reaches the wall, so the clip is what stops it"
	)
	state.field_size = Vector2(1334.0, 750.0)
	state.chest_pos = Vector2(1300.0, PRODUCTION_CHEST_POS.y)
	await _redraw(probe)
	var wide_bounds: Rect2 = renderer.last_smoke_drawn_bounds
	_expect(wide_bounds.end.x > 760.0, "a 1334px field is not clipped at the 760px edge (%s)" % str(wide_bounds))
	_expect(wide_bounds.end.x <= 1334.01, "the right wall of a 1334px field clips the smoke (%s)" % str(wide_bounds))
	probe.queue_free()


class VisionDrawProbe:
	extends Node2D
	var state: Object = YeonmyoVisionChosikState.new()
	var draw_count := 0

	func _draw() -> void:
		state.draw(self)
		draw_count += 1


func _point_touches_smoke(state: Object, point: Vector2) -> bool:
	# A 1px boss hitbox at the point, through the production contact test.
	var config := {
		"boss_pos": point - Vector2(0.5, 0.5),
		"boss_paddle_width": 1.0,
		"boss_hitbox_height": 1.0,
	}
	return bool(state._is_boss_touching_smoke(config, {}))


func _redraw(probe: Node2D) -> void:
	probe.queue_redraw()
	await process_frame
	await process_frame


func _landed_state() -> Object:
	var state := YeonmyoVisionChosikState.new()
	state.phase = "closed"
	state.active_remaining = 12.0
	state.landing_elapsed = YeonmyoVisionChosikState.LANDING_SETTLE_SEC
	state.chest_pos = PRODUCTION_CHEST_POS
	return state


func _opened_state() -> Object:
	var state := _landed_state()
	state.phase = "open"
	state.chest_opened = true
	state.active_remaining = 0.0
	state.smoke_elapsed = 0.0
	return state


# Boss x for a boss beside the smoke whose nearest hitbox corner sits `gap` px
# outside the given radius (negative = inside).
func _boss_x_at_rim_gap(radius: float, gap: float) -> float:
	var center := PRODUCTION_CHEST_POS - Vector2(0.0, YeonmyoVisionChosikState.SMOKE_CENTER_LIFT)
	var dy := center.y - (LANE_Y + BOSS_HEIGHT)
	var distance := radius + gap
	return center.x + sqrt(maxf(0.0, distance * distance - dy * dy))


func _tick(state: Object, config: Dictionary, deps: Dictionary, seconds: float, step: float) -> void:
	var remaining := seconds
	while remaining > 0.0001:
		var delta := minf(step, remaining)
		state.update(delta, {}, false, Vector2.ZERO, config, deps)
		remaining -= delta


func _place_boss(owner: FakeOwner, pos: Vector2) -> void:
	owner.boss_pos_prev = pos
	owner.boss_pos = pos


func _move_boss(owner: FakeOwner, from: Vector2, to: Vector2) -> void:
	owner.boss_pos_prev = from
	owner.boss_pos = to


func _deps(owner: FakeOwner, status: Object, ai: Object = null) -> Dictionary:
	var deps := {
		"owner": owner,
		"skill_config": FakeSkillConfig.new(),
		"status_effect_state": status,
		"audio": FakeAudio.new(),
	}
	if ai != null:
		deps["boss_ai_state"] = ai
	return deps


func _base_player_config(owner: FakeOwner) -> Dictionary:
	return {
		"ball_active": true,
		"player_skill_input_locked": false,
		"special_gauge": owner.special_gauge,
		"paddle_width": 155.0,
		"paddle_height": 50.0,
		"boss_pos": owner.boss_pos,
		"boss_paddle_width": owner.boss_paddle_width,
		"boss_hitbox_height": BOSS_HEIGHT,
		"width": 760.0,
		"height": 750.0,
		"current_stage": owner.current_stage,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		_failures.append("%s (actual=%s expected=%s)" % [message, actual, expected])


func _as_vector2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO
