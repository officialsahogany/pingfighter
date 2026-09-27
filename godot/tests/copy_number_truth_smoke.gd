extends SceneTree

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Progression := preload("res://scripts/characters/runtime_perk_progression.gd")
const CopyValues := preload("res://scripts/characters/runtime_perk_copy_number_values.gd")
const Overflow := preload("res://scripts/characters/runtime_perk_overflow_descriptions.gd")
const Drive := preload("res://scripts/characters/smasher_drive_initial_bounce_resolver.gd")
const Smash := preload("res://scripts/characters/smasher_power_smash_hit_velocity_resolver.gd")
const ViperConfig := preload("res://scripts/characters/viper_skill_config.gd")
const ViperRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const ViperScaling := preload("res://scripts/characters/viper_skill_scaling.gd")
const Ricochet := preload("res://scripts/characters/viper_skill_ricochet_slash_runtime.gd")
const CommandoConfig := preload("res://scripts/characters/commando_skill_config.gd")
const Weapons := preload("res://scripts/characters/commando_weapon_controller.gd")
const Delivery := preload("res://scripts/characters/commando_reload_delivery_state.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const FirearmTooltip := preload("res://scripts/hud/commando_firearm_tooltip_renderer.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const SmasherConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const Conversion := preload("res://scripts/characters/perk_conversion_values.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_skill_runtime.gd")
const Wheel := preload("res://scripts/characters/smasher_wheel_state.gd")
const Shield := preload("res://scripts/characters/smasher_shield_kiting_state.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const Effective := preload("res://scripts/characters/runtime_perk_effective_levels.gd")
const Byproducts := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const LANGUAGES := ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]

var _failures: Array[String] = []


class Perks:
	extends RefCounted
	var level := 3
	func get_runtime_skill_level(_id: String) -> int:
		return level


class SmashState:
	extends RefCounted
	var combo := 5
	var target := 0.0
	func get_combo_consumed() -> int:
		return combo
	func get_direction() -> int:
		return 0
	func set_original_speed(_value: float) -> void:
		pass
	func set_target_speed(value: float) -> void:
		target = value
	func start_initial_boost(_value: float) -> void:
		pass


class Owner:
	extends RefCounted
	var player_pos := Vector2(380, 670)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0


func _init() -> void:
	Language.set_test_locale_override("ko")
	_test_authored_numbers_against_runtime()
	_test_combo_production_positive_and_negative()
	_test_delivery_production_positive_and_negative()
	_test_locales_and_overflow()
	_test_stat_translation_census()
	_test_polish_and_final_bounds()
	_export_audit_values()
	Language.set_test_locale_override("ko")
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("copy_number_truth_smoke: ok (authored constants; production combo/reload; 7 locales; overflow/floors)")
	quit(0)


func _test_authored_numbers_against_runtime() -> void:
	var catalog := Catalog.new()
	var config := ViperConfig.new()
	var data: Dictionary = catalog.get_perk_data("dark_blade")
	var cost := int(config.get_skill_data("dark_blade").get("cost"))
	_expect(str(data.get("detail")).contains("기력 %d" % cost), "dark_blade manual cost must match production config")
	for level in range(1, 4):
		var values := CopyValues.combo_values(level)
		var text: String = Catalog.SMASHER_PERKS["combo_amplifier_chip"]["descriptions"][level]
		_expect(text.contains("벽력타 +%.1f%%" % values.drive_cap_pct), "combo drive authored cap L%d must match production constant" % level)
		_expect(text.contains("천뢰격 +%.1f%%" % values.smash_cap_pct), "combo smash authored cap L%d must match production constant" % level)
		var kick: String = Catalog.VIPER_PERKS["kick_enhance"]["descriptions"][level]
		_expect(kick.contains("조준 보정 %d%%" % int(round(Progression.get_value("kick_enhance", "runtime_aim_gain", level) * 100.0))), "kick authored aim uses consumed lane L%d" % level)
		_expect(kick.contains("공속 배율 +%d%%" % int(round(Progression.get_value("kick_enhance", "runtime_hit_speed_bonus", level) * 100.0))), "kick authored speed uses consumed lane L%d" % level)
	_expect(is_equal_approx(Ricochet.RECOIL_SECONDS, 0.3), "ricochet control-row 0.3s must track production recoil")
	_expect(is_equal_approx(float(ViperRuntime.DARK_BLADE_WINDOW_FRAMES) / 60.0, 1.0), "dark blade localized 1s window must track production frames")


func _test_combo_production_positive_and_negative() -> void:
	var drive := Drive.new()
	var smash := Smash.new()
	for level: int in [1, 3, 5, 7]:
		var drive_amp := Progression.get_value("combo_amplifier_chip", "drive_speed_bonus", level)
		var result: Dictionary = drive.apply(10.0, 0.0, 1, 6, 0.0, null, 2, 60.0, drive_amp)
		var expected := minf(10.0 * Drive.SMASHER_DRIVE_COMBO_SPEED_MULT * (1.0 + CopyValues.combo_values(level).drive_cap_pct / 100.0), 10.0 * Drive.DRIVE_MAX_LAUNCH_SPEED_MULT)
		_expect(is_equal_approx(result.speed, expected), "drive actual launch cap L%d" % level)
		var without_combo: Dictionary = drive.apply(10.0, 0.0, 1, 0, 0.0, null, 2, 60.0, drive_amp)
		_expect(is_equal_approx(without_combo.speed, 10.0 * Drive.DRIVE_NO_COMBO_SPEED_MULT), "drive amplifier must not apply without combo L%d" % level)
		var state := SmashState.new()
		smash.apply(state, Vector2(0, -10), Vector2.ZERO, Vector2.ZERO, 155.0, 10.0, null, 2)
		var unamplified := state.target
		var amp := Progression.get_value("combo_amplifier_chip", "smash_speed_bonus", level)
		smash.apply(state, Vector2(0, -10), Vector2.ZERO, Vector2.ZERO, 155.0, 10.0, null, 2, 1.0, amp)
		var expected_target: float = unamplified / (1.0 + Smash.POWER_SMASH_COMBO_SPEED_CAP) * (1.0 + float(CopyValues.combo_values(level).smash_cap_pct) / 100.0)
		_expect(is_equal_approx(state.target, expected_target), "smash production target uses additive combo term L%d" % level)
		state.combo = 0
		smash.apply(state, Vector2(0, -10), Vector2.ZERO, Vector2.ZERO, 155.0, 10.0, null, 2, 1.0, amp)
		var no_combo := state.target
		smash.apply(state, Vector2(0, -10), Vector2.ZERO, Vector2.ZERO, 155.0, 10.0, null, 2)
		_expect(is_equal_approx(state.target, no_combo), "smash amplifier must not apply without combo L%d" % level)


func _test_delivery_production_positive_and_negative() -> void:
	for weapon_id: String in ["bazooka", "net_gun", "bowling_trap", "suicide_drone"]:
		var config := CommandoConfig.new()
		var controller := Weapons.new()
		_expect(config.unlock_and_equip_skill(weapon_id), "unlock " + weapon_id)
		controller.sync_equipped_permanent(config)
		controller.set_current_weapon(weapon_id)
		while controller.consume_current_weapon_ammo():
			pass
		var delivery := Delivery.new()
		var owner := Owner.new()
		var deps := {"commando_weapon_controller": controller}
		_expect(delivery.start(owner, weapon_id, deps), "delivery starts " + weapon_id)
		_expect(int(controller.get_current_weapon_data().ammo_current) == 0, "radio phase does not refill early")
		for _tick in range(200):
			delivery.update_effects(0.05, {"owner": owner, "player_pos": owner.player_pos}, deps)
			if delivery.pending_refilled:
				break
		var weapon: Dictionary = controller.get_current_weapon_data()
		_expect(int(weapon.ammo_current) == int(weapon.ammo_max) and int(weapon.ammo_max) > 1, "one handover fills maximum " + weapon_id)
		controller.consume_current_weapon_ammo()
		delivery._complete_refill(deps)
		_expect(int(controller.get_current_weapon_data().ammo_current) == int(weapon.ammo_max) - 1, "handover must not refill twice")
		delivery.reset()
		_expect(int(controller.get_current_weapon_data().ammo_current) == int(weapon.ammo_max) - 1, "settled reset must not refill again")
		controller.set_current_weapon("pistol")
		_expect(int(controller.get_current_weapon_data().ammo_current) == Weapons.PISTOL_AMMO_MAX, "delivery preserves other weapon ammo")


func _test_locales_and_overflow() -> void:
	var renderer := Tooltip.new()
	var firearm := FirearmTooltip.new()
	var perks := Perks.new()
	var context := {"runtime_perk_state": perks}
	var viper := ViperConfig.new()
	var scaling := ViperScaling.new()
	for lang: String in LANGUAGES:
		Language.set_test_locale_override(lang)
		var commando := CommandoConfig.new()
		var smasher := SmasherConfig.new()
		var wheel_rows: Array = renderer._get_control_rows("smasher_wheel", "smasher")
		var wheel_control := Language.translate_text(str(wheel_rows[2][0][1])).replace(",", ".")
		_expect(wheel_control.contains("%.2f" % (float(Wheel.COMMAND_WINDOW_MSEC) / 1000.0)), lang + " visible wheel control row uses production interval")
		var shield_description: String = smasher.get_skill_data("shield_kiting").get("description", "")
		_expect(shield_description.contains("%.2f" % (float(Shield.WIND_UP_MSEC) / 1000.0)), lang + " shield windup equals runtime maximum")
		var wheel_input: String = smasher.get_skill_data("smasher_wheel").get("how_to_use", "")
		_expect(wheel_input.contains("%.2f" % (float(Wheel.COMMAND_WINDOW_MSEC) / 1000.0)), lang + " wheel input interval equals runtime window")
		for weapon_id: String in ["bazooka", "net_gun", "bowling_trap", "suicide_drone"]:
			var description: String = commando.get_skill_data(weapon_id).get("description", "")
			_expect(not description.is_empty(), lang + " localized firearm description exists")
			for stale: String in ["1발씩", "one round at a time", "每次补充一发", "1発ずつ", "de una en una", "por vez", "по одному"]:
				_expect(not description.contains(stale), lang + " stale one-round reload removed")
			var reload_text: String = firearm._get_reload_text(weapon_id, {"permanent": true}, {})
			_expect(not reload_text.is_empty(), lang + " firearm tooltip reload text exists")
		var recoil := Language.translate_text("0.3초 경직 · 뒤로 밀림")
		_expect(recoil.contains("0.3") or recoil.contains("0,3"), lang + " recoil numeric value")
		if lang != "ko":
			_expect(not recoil.contains("초"), lang + " recoil translated")
		for level: int in [1, 2, 3, 5, 7, 20]:
			perks.level = level
			var dark: Dictionary = viper.get_skill_data("dark_blade")
			var actual_cost := scaling.get_blade_skill_cost(float(dark.cost), level, "dark_blade", "blade_rush", "dark_blade")
			_expect(is_equal_approx(renderer._get_effective_skill_cost(dark, context), actual_cost), lang + " dark blade cost floor L%d" % level)
			var nerve: Dictionary = viper.get_skill_data("nerve_strike")
			var cooldown := scaling.get_four_poisons_additive_cooldown_seconds("nerve_strike", viper, 35.0, level, ViperRuntime.FOUR_POISONS_COOLDOWN_REDUCTION_PCT_BY_LEVEL, 40, 4, "nerve_strike", "dive_strike", "chaos_spear", "dual_glitch")
			_expect(is_equal_approx(renderer._get_effective_skill_cooldown_seconds(nerve, context), cooldown), lang + " nerve cooldown uses production basis L%d" % level)
			var combo: String = renderer._append_combo_amplifier_runtime_bonus("", context, "drive")
			_expect(combo.contains("%.1f%%" % CopyValues.combo_values(level).drive_cap_pct), lang + " combo cap is numeric truth L%d" % level)
	Language.set_test_locale_override("ko")
	_expect(Overflow.generate_stats_text("pistol_enhance", 7).contains("장전 11발"), "pistol +1 magazine per overflow level is preserved")


func _export_audit_values() -> void:
	var path := OS.get_environment("COPY_NUMBER_AUDIT_JSON")
	if path.is_empty():
		return
	Language.set_test_locale_override("ko")
	var catalog := Catalog.new()
	var result := {"perks": catalog.get_all_perk_data(), "raw_perks": {}, "progressions": Progression.PROGRESSIONS, "converted": Conversion.CONVERTED_PERK_VALUES, "mythic": Conversion.CONVERTED_MYTHIC_VALUES, "localized": {}, "skills": {}, "nimbus": Nimbus.CARDS, "overflow": {}}
	result["byproducts"] = Byproducts.DATA
	result["localized_nimbus"] = {}
	for pool: Dictionary in [Catalog.COMMON_PERKS, Catalog.SMASHER_PERKS, Catalog.VIPER_PERKS, Catalog.SOLDIER_PERKS, Catalog.CONVERTED_PERKS, Catalog.CONVERTED_MYTHIC_PERKS, Catalog.ACQUISITION_ONLY_PERKS, Catalog.INSTANT_PERKS]:
		result.raw_perks.merge(pool, true)
	for lang: String in LANGUAGES:
		Language.set_test_locale_override(lang)
		result.localized[lang] = catalog.get_all_perk_data()
		result.skills[lang] = {"smasher": SmasherConfig.new().get_snapshot().skill_data, "viper": ViperConfig.new().get_snapshot().skill_data, "commando": CommandoConfig.new().get_snapshot().skill_data}
		result.localized_nimbus[lang] = Nimbus.new().build_hud_snapshot({}).skill_data
	Language.set_test_locale_override("ko")
	for id: String in result.perks:
		var levels := {}
		for level: int in [1, 2, 3, 4, 5, 6, 7, 10, 20]:
			levels[str(level)] = Overflow.generate_stats_text(id, level)
		result.overflow[id] = levels
	var file := FileAccess.open(path, FileAccess.WRITE)
	_expect(file != null, "audit export opens")
	if file != null:
		file.store_string(JSON.stringify(result, "\t"))


func _test_stat_translation_census() -> void:
	var catalog := Catalog.new()
	Language.set_test_locale_override("ko")
	var data: Dictionary = catalog.get_all_perk_data()
	var numbers := RegEx.new()
	numbers.compile("[0-9]+(?:\\.[0-9]+)?")
	var hangul := RegEx.new()
	hangul.compile("[가-힣]")
	for id: String in data:
		for level: int in [1, 2, 3, 5, 7, 20]:
			var korean: String = Overflow._generate_korean_stats_text(id, level)
			if korean.is_empty():
				continue
			var expected: Array[String] = []
			for match_value: RegExMatch in numbers.search_all(korean):
				expected.append(match_value.get_string())
			for lang: String in LANGUAGES:
				Language.set_test_locale_override(lang)
				var localized: String = Overflow.generate_stats_text(id, level)
				var actual: Array[String] = []
				for match_value: RegExMatch in numbers.search_all(localized):
					actual.append(match_value.get_string())
				_expect(actual == expected, "%s %s L%d preserves every numeric field" % [lang, id, level])
				if lang != "ko":
					_expect(hangul.search(localized) == null, "%s %s L%d translates every stat label: %s" % [lang, id, level, localized])
	Language.set_test_locale_override("ko")



func _test_polish_and_final_bounds() -> void:
	Language.set_test_locale_override("ko")
	var flags := preload("res://scripts/characters/perk_conversion_flags.gd")
	flags.debug_set_enabled(true)
	var state := RuntimeState.new()
	state.runtime_skill_levels = {"combo_amplifier_chip": 3, "item_polish": 3}
	var bonus: Dictionary = state.get_combo_amplifier_chip_bonus()
	var expected := Drive.SMASHER_DRIVE_COMBO_SPEED_CAP * (1.0 + float(bonus.drive_speed)) * 100.0
	var text: String = Overflow.resolve_stats_text_with_polish("combo_amplifier_chip", Catalog.SMASHER_PERKS.combo_amplifier_chip.descriptions, 3, state)
	_expect(text.contains("벽력타 +%.1f%%" % expected), "owned combo card includes production polish multiplier")
	_expect(not text.contains("-50%(캡)"), "polish can raise base decay cap; do not claim final 50% cap")
	var offered := CopyValues.combo_values(7, state)
	var offered_expected := Drive.SMASHER_DRIVE_COMBO_SPEED_CAP * (1.0 + Progression.get_value("combo_amplifier_chip", "drive_speed_bonus", 7) * state.get_perk_amplify_multiplier("combo_amplifier_chip")) * 100.0
	_expect(is_equal_approx(float(offered.drive_cap_pct), offered_expected), "offer preview uses offered level instead of owned level")
	state.runtime_skill_levels.erase("item_polish")
	text = Overflow.resolve_stats_text_with_polish("combo_amplifier_chip", Catalog.SMASHER_PERKS.combo_amplifier_chip.descriptions, 3, state)
	_expect(text == Catalog.SMASHER_PERKS.combo_amplifier_chip.descriptions[3], "no-polish card preserves authored cap")
	var effective := Effective.new()
	_expect(is_equal_approx(effective.get_dash_recharge_frames({"dash_lightweight": 20}, 0, false, 180.0), Effective.MIN_DASH_RECHARGE_FRAMES), "production recharge final floor")
	_expect(is_equal_approx(effective.get_dash_recovery_frames({"dash_module_control": 20}, 0, false, 30.0), Effective.MIN_DASH_RECOVERY_FRAMES), "production recovery final floor")
	_expect(effective.get_item_spawn_delay_msec({"item_luck": 20}, 0, false, 10000) == Effective.MIN_ITEM_SPAWN_DELAY_MSEC, "production spawn-delay final floor")
	flags.debug_set_enabled(false)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
