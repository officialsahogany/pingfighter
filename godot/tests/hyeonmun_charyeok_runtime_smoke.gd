extends SceneTree

const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const PerkConversionValues := preload("res://scripts/characters/perk_conversion_values.gd")
const PaddleBouncePostHitHandler := preload("res://scripts/ball/paddle_bounce_post_hit_handler.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkProgression := preload("res://scripts/characters/runtime_perk_progression.gd")
const RuntimePerkHyeonmunCharyeokState := preload("res://scripts/characters/runtime_perk_hyeonmun_charyeok_state.gd")
const RuntimePerkHyeonmunCharyeokRenderer := preload("res://scripts/characters/runtime_perk_hyeonmun_charyeok_renderer.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")

var _failures: Array[String] = []


class FakeTimerStack:
	extends RefCounted

	var claims: Array[String] = []

	func claim(key: String, active: bool) -> int:
		if not active:
			return -1
		claims.append(key)
		return claims.size() - 1


class FakeCrownRuntime:
	extends RefCounted

	func get_transcendent_crown_skill_bonus() -> int:
		return 2


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func _init(source: Dictionary = {}) -> void:
		instances = source

	func get_instance(key: String) -> Object:
		return instances.get(key, null)


class FakePolishFusionRuntime:
	extends RefCounted

	func get_perk_amplify_multiplier(_perk_id: String) -> float:
		return 1.10

	func apply_perk_fusion_option_value(
		_perk_id: String,
		_option_key: String,
		base_value: float
	) -> float:
		return base_value * 0.80


func _init() -> void:
	PerkConversionFlags.debug_set_enabled(true)
	_verify_catalog_and_curve()
	_verify_probability_boundary()
	_verify_fusion_and_live_refresh_policy()
	_verify_runtime_activation_refresh_and_expiry()
	_verify_crown_composition_and_round_reset()
	_verify_timer_stack_contract()
	_verify_production_wiring()
	_verify_production_hit_path_polish_boundary()
	PerkConversionFlags.debug_set_enabled(false)
	if _failures.is_empty():
		print("hyeonmun_charyeok_runtime_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_catalog_and_curve() -> void:
	var data: Dictionary = RuntimePerkCatalog.new().get_perk_data("sage_ring")
	var max_level := int(data.get("max_level", 0))
	_expect(str(data.get("name", "")) == "현문차력", "compatibility id sage_ring should keep the Hyeonmun Charyeok player-facing name")
	var expected_chances: Array[float] = [5.0, 5.0, 5.0]
	var expected_bonuses: Array[int] = [1, 2, 3]
	var expected_durations: Array[float] = [2.5, 5.8, 10.0]
	_expect(max_level == expected_chances.size(), "Hyeonmun Charyeok should expose the accepted three-star curve")
	var descriptions: Dictionary = data.get("descriptions", {})
	for level in range(1, max_level + 1):
		var expected_chance := expected_chances[level - 1]
		var expected_bonus := expected_bonuses[level - 1]
		var expected_duration := expected_durations[level - 1]
		_expect_close(RuntimePerkHyeonmunCharyeokState.resolve_trigger_chance_pct(level), expected_chance, "fixed trigger chance Lv.%d" % level)
		_expect(RuntimePerkHyeonmunCharyeokState.resolve_level_bonus(level) == expected_bonus, "level bonus tier Lv.%d" % level)
		_expect_close(RuntimePerkHyeonmunCharyeokState.resolve_duration_sec(level), expected_duration, "duration Lv.%d" % level)
		var copy := str(descriptions.get(level, ""))
		_expect(copy.find("5%") >= 0, "catalog copy should show fixed 5%% at Lv.%d" % level)
		_expect(copy.find("+%d" % expected_bonus) >= 0, "catalog copy should show the level bonus at Lv.%d" % level)
		_expect(copy.find("%s초" % _format_number(expected_duration)) >= 0, "catalog copy should show duration at Lv.%d" % level)


func _verify_probability_boundary() -> void:
	var miss_state := RuntimePerkHyeonmunCharyeokState.new()
	var miss: Dictionary = miss_state.try_proc(1, 0.05)
	_expect(not bool(miss.get("activated", false)), "a roll exactly at 5% should fail the [0, 5%) proc window")
	var hit_state := RuntimePerkHyeonmunCharyeokState.new()
	var hit: Dictionary = hit_state.try_proc(1, 0.049999)
	_expect(bool(hit.get("activated", false)), "a roll just below 5% should proc")


func _verify_fusion_and_live_refresh_policy() -> void:
	var overlay := FakePolishFusionRuntime.new()
	_expect_close(
		RuntimePerkHyeonmunCharyeokState.resolve_trigger_chance_pct(1, overlay),
		4.4,
		"Hyeonmun trigger chance should compose Polish with its fusion scar"
	)
	var overlay_state := RuntimePerkHyeonmunCharyeokState.new()
	var overlay_miss: Dictionary = overlay_state.try_proc(1, 0.045, overlay)
	_expect(not bool(overlay_miss.get("activated", false)), "fusion-scarred 4.4% Hyeonmun should reject a 4.5% roll")
	var overlay_hit: Dictionary = overlay_state.try_proc(1, 0.043, overlay)
	_expect(bool(overlay_hit.get("activated", false)), "fusion-scarred 4.4% Hyeonmun should accept a 4.3% roll")
	_expect_close(float(overlay_hit.get("total_duration_sec", 0.0)), RuntimePerkProgression.get_value("sage_ring", "duration_sec", 1) * 1.10 * 0.80, "fusion and Polish should compose on Hyeonmun duration")

	var live_state := RuntimePerkState.new()
	live_state.runtime_skill_levels = {"item_polish": 2, "sage_ring": 1}
	var initial_chance := PerkConversionValues.get_value("sage_ring", "trigger_chance_pct", 1, live_state)
	var initial_duration := PerkConversionValues.get_value("sage_ring", "duration_sec", 1, live_state)
	var first: Dictionary = live_state.try_proc_hyeonmun_charyeok({"hyeonmun_charyeok_roll_unit": 0.0})
	_expect_close(float(first.get("trigger_chance_pct", 0.0)), initial_chance, "first Hyeonmun proc should use the pre-buff live Polish level")
	_expect_close(float(first.get("total_duration_sec", 0.0)), initial_duration, "first Hyeonmun proc should use the pre-buff polished duration")
	var refreshed_chance := PerkConversionValues.get_value("sage_ring", "trigger_chance_pct", 1, live_state)
	var refreshed_duration := PerkConversionValues.get_value("sage_ring", "duration_sec", 1, live_state)
	var refreshed: Dictionary = live_state.try_proc_hyeonmun_charyeok({"hyeonmun_charyeok_roll_unit": 0.056})
	_expect(bool(refreshed.get("activated", false)) and bool(refreshed.get("refreshed", false)), "active Hyeonmun should refresh from the current live canonical state")
	_expect_close(float(refreshed.get("trigger_chance_pct", 0.0)), refreshed_chance, "active refresh should see Hyeonmun's current effective-level contribution to Polish")
	_expect_close(float(refreshed.get("total_duration_sec", 0.0)), refreshed_duration, "active refresh should replace duration without stacking the level bonus")
	_expect(live_state.get_hyeonmun_charyeok_level_bonus() == 1, "active refresh must replace rather than stack Hyeonmun's level bonus")


func _verify_runtime_activation_refresh_and_expiry() -> void:
	var state := RuntimePerkState.new()
	state.runtime_skill_levels["sage_ring"] = 1
	var first: Dictionary = state.try_proc_hyeonmun_charyeok({"hyeonmun_charyeok_roll_unit": 0.0})
	_expect(bool(first.get("activated", false)), "forced Lv.1 hit should activate Hyeonmun")
	_expect(state.get_hyeonmun_charyeok_level_bonus() == 1, "Lv.1 activation should grant +1")
	_expect(state.get_item_perk_level_bonus() == 1, "activation should immediately feed the canonical effective-level source")
	_expect(state.get_runtime_skill_level("sage_ring") == 1, "Hyeonmun should remain self-exempt from free effective levels")
	_expect(state.update_hyeonmun_charyeok(2.0), "active timer should request redraw while ticking")
	_expect_close(float(state.get_hyeonmun_charyeok_snapshot().get("remaining_sec", 0.0)), RuntimePerkProgression.get_value("sage_ring", "duration_sec", 1) - 2.0, "Lv.1 remaining duration after two seconds")

	var max_level := _catalog_max_level("sage_ring")
	state.runtime_skill_levels["sage_ring"] = max_level
	var refresh: Dictionary = state.try_proc_hyeonmun_charyeok({"hyeonmun_charyeok_roll_unit": 0.0})
	_expect(bool(refresh.get("refreshed", false)), "re-proc while active should report a refresh")
	var max_bonus := RuntimePerkProgression.get_int_value("sage_ring", "perk_level_bonus", max_level)
	var max_duration := RuntimePerkProgression.get_value("sage_ring", "duration_sec", max_level)
	_expect(state.get_hyeonmun_charyeok_level_bonus() == max_bonus, "refresh should adopt the current catalog-endpoint bonus tier")
	_expect(state.get_item_perk_level_bonus() == max_bonus, "refresh should replace the old bonus rather than stack it")
	_expect_close(float(state.get_hyeonmun_charyeok_snapshot().get("remaining_sec", 0.0)), max_duration, "refresh should refill the catalog-endpoint duration")
	state.update_hyeonmun_charyeok(max_duration - 0.5)
	_expect(state.is_hyeonmun_charyeok_active(), "buff should remain active before the final half-second")
	state.update_hyeonmun_charyeok(0.5)
	_expect(not state.is_hyeonmun_charyeok_active(), "buff should expire at its authored duration")
	_expect(state.get_item_perk_level_bonus() == 0, "expiry should remove the temporary canonical bonus")
	_expect(state.get_hyeonmun_charyeok_snapshot().is_empty() == false, "snapshot surface should remain available while inactive")
	_expect(state.get_snapshot().has("hyeonmun_charyeok"), "runtime perk snapshot should expose Hyeonmun timer state")


func _verify_crown_composition_and_round_reset() -> void:
	var state := RuntimePerkState.new()
	var sage_level := _catalog_max_level("sage_ring")
	var sage_bonus := RuntimePerkProgression.get_int_value("sage_ring", "perk_level_bonus", sage_level)
	state.runtime_skill_levels["sage_ring"] = sage_level
	var crown_runtime := FakeCrownRuntime.new()
	var registry := FakeRegistry.new({"mythic_item_runtime": crown_runtime})
	var proc: Dictionary = state.try_proc_hyeonmun_charyeok(
		{"hyeonmun_charyeok_roll_unit": 0.0},
		{"mythic_item_runtime": crown_runtime, "registry": registry}
	)
	_expect(bool(proc.get("activated", false)), "Lv.3 crown fixture should proc")
	_expect(state.get_item_perk_level_bonus() == 2 + sage_bonus, "Crown and active Hyeonmun should compose through the authored bonus lane")
	_expect(state.reset_hyeonmun_charyeok_round(registry), "round reset should clear an active Hyeonmun buff")
	_expect(not state.is_hyeonmun_charyeok_active(), "round reset should end the buff")
	_expect(state.get_item_perk_level_bonus() == 2, "round reset should remove Hyeonmun while preserving Crown +2")
	_expect(not state.reset_hyeonmun_charyeok_round(registry), "repeated round reset should be a no-op")

	PerkConversionFlags.debug_set_enabled(false)
	var disabled: Dictionary = state.try_proc_hyeonmun_charyeok({"hyeonmun_charyeok_roll_unit": 0.0})
	_expect(not bool(disabled.get("activated", false)), "flag-OFF legacy Sage Ring must not arm the converted Hyeonmun proc")
	PerkConversionFlags.debug_set_enabled(true)


func _verify_timer_stack_contract() -> void:
	var renderer := RuntimePerkHyeonmunCharyeokRenderer.new()
	var stack := FakeTimerStack.new()
	_expect(renderer.claim_timer_stack_index(stack) == 0, "a lone Hyeonmun bar should claim bottom stack index 0")
	_expect(stack.claims == [RuntimePerkHyeonmunCharyeokRenderer.TIMER_STACK_KEY], "timer should use its stable shared-stack key")
	var bottom := renderer.get_timer_bar_position(0)
	var upper := renderer.get_timer_bar_position(1)
	_expect_close(bottom.y - upper.y, RuntimePerkHyeonmunCharyeokRenderer.TIMER_STACK_SPACING, "additional timer bars should stack upward")
	_expect(RuntimePerkHyeonmunCharyeokRenderer.ICON_TEXTURE != null, "timer gauge should preload the accepted Hyeonmun icon")


func _verify_production_wiring() -> void:
	var paddle_source := FileAccess.get_file_as_string("res://scripts/ball/paddle_bounce_post_hit_handler.gd")
	var update_source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_runtime_perk_update_driver.gd")
	var cleanup_source := FileAccess.get_file_as_string("res://scripts/ball/ball_round_actor_cleanup.gd")
	var drawer_source := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_scene_drawer.gd")
	_expect(paddle_source.find("try_proc_hyeonmun_charyeok(context, deps)") >= 0, "real player paddle-hit fanout should attempt the 5% proc")
	_expect(update_source.find("update_hyeonmun_charyeok(delta, owner, registry)") >= 0, "battle runtime-perk driver should tick the gameplay-time duration")
	_expect(update_source.find("_request_battle_redraw(owner)") >= 0, "physics timer should use the coalesced battle redraw path")
	_expect(cleanup_source.find("reset_hyeonmun_charyeok_round") >= 0, "round cleanup should clear the temporary buff")
	_expect(drawer_source.find("draw_runtime_perk_timer_effects") >= 0, "playfield draw fanout should include the shared timer bar")


func _verify_production_hit_path_polish_boundary() -> void:
	var hit_state := RuntimePerkState.new()
	hit_state.runtime_skill_levels = {"item_polish": 2, "sage_ring": 1}
	var hit_chance_pct := PerkConversionValues.get_value("sage_ring", "trigger_chance_pct", 1, hit_state)
	var hit_duration_sec := PerkConversionValues.get_value("sage_ring", "duration_sec", 1, hit_state)
	var handler := PaddleBouncePostHitHandler.new()
	var hit_result: Dictionary = handler.apply(
		true,
		Vector2(380.0, 690.0),
		Vector2(0.0, -12.0),
		0.5,
		155.0,
		false,
		false,
		false,
		0.0,
		0.0,
		false,
		false,
		0.0,
		{
			"hyeonmun_charyeok_roll_unit": (hit_chance_pct - 0.1) / 100.0,
			"selected_character": "smasher",
			"special_gauge": 0.0,
		},
		{"runtime_perk_state": hit_state}
	)
	_expect(bool(hit_result.get("hyeonmun_charyeok_activated", false)), "a roll just under the authored polished boundary should proc through the real hit path")
	_expect_close(float(hit_result.get("hyeonmun_charyeok_duration_sec", 0.0)), hit_duration_sec, "production hit result should expose the polished Hyeonmun duration")

	var miss_state := RuntimePerkState.new()
	miss_state.runtime_skill_levels = {"item_polish": 2, "sage_ring": 1}
	var miss_result: Dictionary = handler.apply(
		true,
		Vector2(380.0, 690.0),
		Vector2(0.0, -12.0),
		0.5,
		155.0,
		false,
		false,
		false,
		0.0,
		0.0,
		false,
		false,
		0.0,
		{
			"hyeonmun_charyeok_roll_unit": hit_chance_pct / 100.0,
			"selected_character": "smasher",
			"special_gauge": 0.0,
		},
		{"runtime_perk_state": miss_state}
	)
	_expect(not bool(miss_result.get("hyeonmun_charyeok_activated", false)), "a roll exactly at the authored polished boundary should fail through the real hit path")


func _catalog_max_level(perk_id: String) -> int:
	return int(RuntimePerkCatalog.new().get_perk_data(perk_id).get("max_level", 0))


func _format_number(value: float) -> String:
	var rounded := roundf(value * 100.0) / 100.0
	if is_equal_approx(rounded, roundf(rounded)):
		return str(int(roundf(rounded)))
	var rendered := "%.2f" % rounded
	while rendered.ends_with("0"):
		rendered = rendered.left(-1)
	return rendered


func _expect_close(actual: float, expected: float, message: String) -> void:
	_expect(absf(actual - expected) <= 0.0001, "%s: got %.6f expected %.6f" % [message, actual, expected])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
