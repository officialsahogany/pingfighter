extends SceneTree

const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkDebugPicker := preload("res://scripts/hud/runtime_perk_debug_picker.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const ActiveItemFieldSpawnController := preload("res://scripts/items/active_item_field_spawn_controller.gd")
const ActiveItemRuntimeContextFacade := preload("res://scripts/items/active_item_runtime_context_facade.gd")
const ActiveItemRuntimeUseFacade := preload("res://scripts/items/active_item_runtime_use_facade.gd")
const MonkeyBlessingDeliveryState := preload("res://scripts/characters/monkey_blessing_delivery_state.gd")


class FakeOwner:
	var selected_character_type := "smasher"
	var special_gauge := 0.0
	var special_gauge_max := 137.0
	var runtime_perk_levels: Dictionary = {}
	var runtime_perk_effective_levels: Dictionary = {}
	var runtime_perk_pending_choices := 0
	var runtime_perk_starpoints := 0
	var runtime_perk_gold := 0
	var runtime_perk_choice_active := false
	var item_perk_level_bonus := 0
	var viper_ignition_aura_active := false


class FakeDashState:
	extends RefCounted

	var refill_calls := 0

	func refill_tokens() -> void:
		refill_calls += 1


class FakeSkillState:
	extends RefCounted

	var reset_calls := 0

	func reset_cooldowns() -> void:
		reset_calls += 1


class FakeCatalog:
	extends RefCounted

	var entries: Array = []

	func _init(initial_entries: Array) -> void:
		entries = initial_entries

	func get_debug_perk_entries(_character_type: String = "") -> Array:
		return entries


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func _init(initial_catalog: Object) -> void:
		instances["runtime_perk_catalog"] = initial_catalog

	func get_instance(key: String) -> Object:
		return instances.get(key)


var _failures: Array[String] = []


func _init() -> void:
	_verify_requested_tabs_and_catalog_partition()
	_verify_real_debug_grants()
	_verify_tab_input_and_local_pagination()
	if _failures.is_empty():
		print("runtime_perk_debug_picker_tabs_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_requested_tabs_and_catalog_partition() -> void:
	var picker := RuntimePerkDebugPicker.new()
	var expected_labels := ["한미량 초식", "호란 초식", "세린 초식", "비전초식", "무공", "절세무공", "즉시효과"]
	_expect(RuntimePerkDebugPicker.TAB_DEFINITIONS.size() == expected_labels.size(), "F4 picker should expose exactly seven requested tabs")
	for index in range(expected_labels.size()):
		_expect(str(RuntimePerkDebugPicker.TAB_DEFINITIONS[index].get("label", "")) == expected_labels[index], "F4 tab %d label should be %s" % [index, expected_labels[index]])

	var all_entries: Array = RuntimePerkCatalog.new().get_debug_perk_entries()
	var tab_entries: Array = []
	for tab_index in range(RuntimePerkDebugPicker.TAB_DEFINITIONS.size()):
		tab_entries.append(picker._get_entries_for_tab(all_entries, tab_index))
	_expect(_has_entry_id(tab_entries[0], "unlock_smasher_wheel"), "한미량 초식 tab should include Han Miryang manuals")
	_expect(_has_entry_id(tab_entries[1], "soldier_unlock_net_gun"), "호란 초식 tab should include Horan weapon manuals")
	_expect(_has_entry_id(tab_entries[2], "unlock_wall_leap_raid"), "세린 초식 tab should include Serin manuals")
	_expect(_has_entry_id(tab_entries[3], "unlock_dalji_vision_chain_top"), "비전초식 tab should include Dalji vision chosik")
	_expect(_has_entry_id(tab_entries[3], "unlock_cheongringwi_vision_dragon_torrent"), "비전초식 tab should include Cheongringwi vision chosik")
	_expect(_has_entry_id(tab_entries[3], "unlock_yeonmyo_vision_bonghongwe"), "비전초식 tab should include Yeonmyo vision chosik")
	_expect(_has_entry_id(tab_entries[4], "dash_spirit"), "무공 tab should include ordinary growth mugong")
	_expect(_has_entry_id(tab_entries[5], "odins_eye"), "절세무공 tab should include mythic mugong")
	_expect(_count_entry_id(all_entries, "banana_master") == 1, "F4 catalog should expose exactly one Banana Master entry")
	_expect(_has_entry_id(tab_entries[5], "banana_master"), "Banana Master rarity=mythic should route to 절세무공")
	for instant_id in ["instant_gauge_full", "instant_dimension_gate", "instant_monkey_blessing"]:
		_expect(_count_entry_id(all_entries, instant_id) == 1, "F4 catalog should expose exactly one %s entry" % instant_id)
		_expect(_has_entry_id(tab_entries[6], instant_id), "%s should route to 즉시효과" % instant_id)
		_expect(not _has_entry_id(tab_entries[4], instant_id), "%s must not leak into 무공" % instant_id)
	for chosik_tab_index in range(3):
		_expect(_has_entry_id(tab_entries[chosik_tab_index], "unlock_soul_summon_art"), "common Soul Summoning manual should appear in every character Chosik tab")
		_expect(not _has_entry_id(tab_entries[chosik_tab_index], "unlock_dalji_vision_chain_top"), "character Chosik tabs must not duplicate vision mugong")
		_expect(not _has_entry_id(tab_entries[chosik_tab_index], "unlock_cheongringwi_vision_dragon_torrent"), "character Chosik tabs must not duplicate vision mugong")
		_expect(not _has_entry_id(tab_entries[chosik_tab_index], "unlock_yeonmyo_vision_bonghongwe"), "character Chosik tabs must not duplicate Yeonmyo vision mugong")
	_expect(not _has_entry_id(tab_entries[3], "unlock_smasher_wheel"), "비전초식 tab must not mix in character Chosik manuals")
	_expect(not _has_entry_id(tab_entries[4], "unlock_smasher_wheel"), "무공 tab must not mix in Chosik manuals")
	_expect(not _has_entry_id(tab_entries[4], "odins_eye"), "무공 tab must not mix in peerless mugong")
	_expect(not _has_entry_id(tab_entries[5], "dash_spirit"), "절세무공 tab must not mix in ordinary mugong")

	for entry_value in all_entries:
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value
		var match_count := 0
		for definition_value in RuntimePerkDebugPicker.TAB_DEFINITIONS:
			if definition_value is Dictionary and picker._entry_matches_tab(entry, definition_value):
				match_count += 1
		var is_vision_mugong: bool = picker._is_vision_mugong_entry(entry)
		var is_common_chosik: bool = picker._is_chosik_entry(entry) and str(entry.get("character_restriction", "")).strip_edges().is_empty() and not picker._is_peerless_mugong_entry(entry) and not is_vision_mugong
		var expected_match_count := 3 if is_common_chosik else 1
		_expect(match_count == expected_match_count, "debug entry %s should map to %d tab view(s), got %d" % [str(entry.get("id", "")), expected_match_count, match_count])


func _verify_real_debug_grants() -> void:
	var catalog := RuntimePerkCatalog.new()
	var debug_entries: Array = catalog.get_debug_perk_entries()
	var state := RuntimePerkState.new()
	var registry := FakeRegistry.new(catalog)
	registry.instances["runtime_perk_state"] = state
	var dash_state := FakeDashState.new()
	var skill_state := FakeSkillState.new()
	var active_item_runtime := ActiveItemRuntime.new()
	active_item_runtime.field_spawn_controller = ActiveItemFieldSpawnController.new()
	active_item_runtime.context_facade = ActiveItemRuntimeContextFacade.new()
	active_item_runtime.use_facade = ActiveItemRuntimeUseFacade.new()
	active_item_runtime._helpers_initialized = true
	var monkey_delivery_state := MonkeyBlessingDeliveryState.new()
	registry.instances["smasher_dash_state"] = dash_state
	registry.instances["smasher_skill_state"] = skill_state
	registry.instances["active_item_runtime"] = active_item_runtime
	registry.instances["monkey_blessing_delivery_state"] = monkey_delivery_state
	var owner := FakeOwner.new()
	var picker := RuntimePerkDebugPicker.new()

	picker._apply_entry(_find_entry(debug_entries, "banana_master"), owner, registry, catalog)
	_expect(state.get_runtime_skill_level("banana_master") == 1, "F4 Banana Master grant should commit level 1 through the real runtime state")
	_expect(int(owner.runtime_perk_levels.get("banana_master", 0)) == 1, "F4 Banana Master grant should publish the committed owner projection")
	_expect(picker.last_applied_id == "banana_master", "F4 picker should acknowledge the applied Banana Master id")

	picker._apply_entry(_find_entry(debug_entries, "instant_gauge_full"), owner, registry, catalog)
	_expect(is_equal_approx(owner.special_gauge, owner.special_gauge_max), "F4 instant_gauge_full grant should fill the real owner gauge")
	_expect(dash_state.refill_calls == 1, "F4 instant_gauge_full grant should refill dash tokens once")
	_expect(skill_state.reset_calls == 1, "F4 instant_gauge_full grant should reset the active skill cooldowns once")
	_expect(state.last_selected_id == "instant_gauge_full", "F4 instant_gauge_full grant should commit through the real runtime state")
	_expect(picker.last_applied_id == "instant_gauge_full", "F4 picker should acknowledge instant_gauge_full")

	picker._apply_entry(_find_entry(debug_entries, "instant_dimension_gate"), owner, registry, catalog)
	_expect(active_item_runtime.is_dimension_gate_active(), "F4 instant_dimension_gate grant should activate the production dimension gate")
	_expect(state.last_selected_id == "instant_dimension_gate", "F4 instant_dimension_gate grant should commit through the real runtime state")
	_expect(picker.last_applied_id == "instant_dimension_gate", "F4 picker should acknowledge instant_dimension_gate")

	picker._apply_entry(_find_entry(debug_entries, "instant_monkey_blessing"), owner, registry, catalog)
	_expect(monkey_delivery_state.is_active(), "F4 instant_monkey_blessing grant should activate the production delivery state")
	_expect(monkey_delivery_state.phase == MonkeyBlessingDeliveryState.PHASE_DELAY, "F4 instant_monkey_blessing grant should enter the production delivery delay phase")
	_expect(state.last_selected_id == "instant_monkey_blessing", "F4 instant_monkey_blessing grant should commit through the real runtime state")
	_expect(picker.last_applied_id == "instant_monkey_blessing", "F4 picker should acknowledge instant_monkey_blessing")
	for instant_id in ["instant_gauge_full", "instant_dimension_gate", "instant_monkey_blessing"]:
		_expect(not state.runtime_skill_levels.has(instant_id), "%s debug grant must remain an instant effect instead of persisted ownership" % instant_id)
	monkey_delivery_state.reset()
	registry.instances.clear()


func _verify_tab_input_and_local_pagination() -> void:
	var picker := RuntimePerkDebugPicker.new()
	var all_entries: Array = RuntimePerkCatalog.new().get_debug_perk_entries()
	var registry := FakeRegistry.new(FakeCatalog.new(all_entries))
	var owner := FakeOwner.new()
	var view_size := Vector2(1280.0, 720.0)
	picker.toggle()
	picker.page_index = 2
	var current_entries: Array = picker._get_entries_for_tab(all_entries, picker.selected_tab_index)
	var panel_rect: Rect2 = picker._get_panel_rect(view_size, min(current_entries.size(), RuntimePerkDebugPicker.MAX_VISIBLE_CARDS))
	var tab_click := InputEventMouseButton.new()
	tab_click.button_index = MOUSE_BUTTON_LEFT
	tab_click.pressed = true
	tab_click.position = picker._get_tab_rect(3, panel_rect).get_center()
	_expect(picker.handle_input(tab_click, owner, registry, view_size), "F4 tab click should be consumed")
	_expect(picker.selected_tab_index == 3, "clicking the fourth tab should select 비전초식")
	_expect(picker.page_index == 0, "changing F4 tabs should reset tab-local pagination")

	var number_key := InputEventKey.new()
	number_key.pressed = true
	number_key.keycode = KEY_6
	_expect(picker.handle_input(number_key, owner, registry, view_size), "F4 numeric tab shortcut should be consumed")
	_expect(picker.selected_tab_index == 5, "number key 6 should select the 절세무공 tab")
	number_key.keycode = KEY_7
	_expect(picker.handle_input(number_key, owner, registry, view_size), "F4 instant tab shortcut should be consumed")
	_expect(picker.selected_tab_index == 6, "number key 7 should select the 즉시효과 tab")
	number_key.keycode = KEY_5
	_expect(picker.handle_input(number_key, owner, registry, view_size), "F4 numeric tab shortcut should be consumed")
	_expect(picker.selected_tab_index == 4, "number key 5 should select the 무공 tab")
	var mugong_entries: Array = picker._get_entries_for_tab(all_entries, picker.selected_tab_index)
	_expect(mugong_entries.size() > RuntimePerkDebugPicker.MAX_VISIBLE_CARDS, "mugong tab should preserve tab-local pagination")
	var first_page: Array = picker._get_visible_entries(mugong_entries)
	picker.page_index = 1
	var second_page: Array = picker._get_visible_entries(mugong_entries)
	_expect(not first_page.is_empty() and not second_page.is_empty(), "mugong tab should expose both first and second pages")
	_expect(str(first_page[0].get("id", "")) != str(second_page[0].get("id", "")), "mugong page changes should shift only the selected tab window")


func _has_entry_id(entries: Array, expected_id: String) -> bool:
	for entry_value in entries:
		if entry_value is Dictionary and str((entry_value as Dictionary).get("id", "")) == expected_id:
			return true
	return false


func _count_entry_id(entries: Array, expected_id: String) -> int:
	var count := 0
	for entry_value in entries:
		if entry_value is Dictionary and str((entry_value as Dictionary).get("id", "")) == expected_id:
			count += 1
	return count


func _find_entry(entries: Array, expected_id: String) -> Dictionary:
	for entry_value in entries:
		if entry_value is Dictionary and str((entry_value as Dictionary).get("id", "")) == expected_id:
			return entry_value as Dictionary
	return {}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
