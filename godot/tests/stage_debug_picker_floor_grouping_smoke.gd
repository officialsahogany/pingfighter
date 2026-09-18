extends SceneTree

const Picker := preload("res://scripts/core/stage_debug_picker.gd")
const Roster := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const Titles := preload("res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Shortcuts := preload("res://scripts/core/battle_debug_menu_shortcut_router.gd")
const InputRouter := preload("res://scripts/core/battle_debug_menu_input_router.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const ResetSmoke := preload("res://tests/stage_debug_picker_runtime_reset_smoke.gd")
const SelectionState := preload("res://scripts/core/game_selection_state.gd")


class ExpandedRoster:
	extends Roster

	func get_floor_slots(floor_number: int) -> Array[Dictionary]:
		var slots: Array[Dictionary] = super.get_floor_slots(floor_number)
		if floor_number == 4:
			slots[0]["status"] = STATUS_UNPORTED
			slots.append({
				"slot_id": "floor_04_added_fixture", "display_name": "추가 로스터 검증",
				"stage": 4, "variant": "added_fixture", "status": STATUS_PORTED,
			})
		if floor_number == 12:
			slots[0]["status"] = STATUS_PORTED
		return slots


class MenuRegistry:
	extends RefCounted
	var picker: RefCounted
	var gate := ModalGate.new()

	func get_instance(key: String) -> Object:
		if key == "stage_debug_picker":
			return picker
		if key == "battle_scene_modal_gate_controller":
			return gate
		return null


var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var picker := Picker.new()
	var roster := Roster.new()
	for locale in Language.SUPPORTED_LANGUAGES:
		Language.set_test_locale_override(locale)
		picker.close()
		picker.toggle()
		_expect(picker.floor_groups.size() == Roster.FLOOR_BOSS_SLOTS.size() + 3, "floor count including legacy 10/11/12")
		for group in picker.floor_groups:
			var floor_number: int = int(group["floor"])
			_expect(group["title"] == Titles.floor_title(floor_number), "catalog title locale=%s floor=%d" % [locale, floor_number])
			var expected: Array[Dictionary] = roster.get_floor_slots(floor_number)
			var entries: Array = group["entries"]
			var count := expected.size() if Roster.FLOOR_BOSS_SLOTS.has(floor_number) else 1
			_expect(entries.size() == count, "roster boss count floor=%d" % floor_number)
			for index in range(mini(entries.size(), count)):
				var slot: Dictionary = expected[index]
				var entry: Dictionary = entries[index]
				_expect(entry["id"] == int(slot.get("stage", floor_number)), "unchanged entry ID floor=%d" % floor_number)
				_expect(entry["variant"] == str(slot.get("variant", "")), "unchanged variant floor=%d" % floor_number)
				_expect(entry["display_name"] == slot["display_name"], "canonical boss name floor=%d" % floor_number)
				_expect(entry["implemented"] == (slot["status"] == Roster.STATUS_PORTED), "roster status floor=%d" % floor_number)
	print("stage_debug_picker_floor_grouping_smoke: catalog locales=7 floors=11 entries=%d" % picker.stage_options.size())

	var expanded: Array[Dictionary] = picker.build_floor_groups(ExpandedRoster.new())
	var floor4: Array = expanded[3]["entries"]
	var expanded_count: int = roster.get_floor_slots(4).size() + 1
	_expect(floor4.size() == expanded_count, "roster addition must automatically reach picker")
	if floor4.size() == expanded_count:
		_expect(floor4.back()["variant"] == "added_fixture" and floor4.back()["display_name"] == "추가 로스터 검증", "added boss identity must survive projection")
	_expect(not floor4[0]["implemented"], "unported low ID must not be marked implemented")
	_expect(expanded.back()["entries"][0]["implemented"], "ported high ID must be marked implemented")
	print("stage_debug_picker_floor_grouping_smoke: roster_addition=1 status_differential=2")

	Language.set_test_locale_override("ko")
	var owner := ResetSmoke.FakeOwner.new()
	owner.selection_state = ResetSmoke.FakeSelectionState.new()
	var menus := MenuRegistry.new()
	menus.picker = picker
	var shortcuts := Shortcuts.new()
	var input_router := InputRouter.new()
	picker.close()
	_expect(shortcuts.handle_input(_key(KEY_F5), owner, menus.get_instance), "production F5 shortcut")
	_expect(menus.gate.is_stage_debug_picker_open(menus.get_instance), "production modal gate")
	var size := Vector2(760.0, 750.0)
	var panel: Rect2 = picker._get_panel_rect(size)
	var list_rect: Rect2 = picker._get_list_rect(panel)
	# 4·5층 변형 보스 착지로 목록이 760x750 한 화면을 넘는다: 마지막 행은 키보드 스크롤(_ensure_selected_visible)로 닿아야 한다.
	picker.selected_index = picker.stage_options.size() - 1
	picker._ensure_selected_visible(size)
	_expect(list_rect.encloses(picker._get_card_rect(picker.stage_options.size() - 1, panel)), "last boss row is reachable by scrolling at 760x750")
	picker.selected_index = 0
	picker._ensure_selected_visible(size)
	_expect(list_rect.encloses(picker._get_card_rect(0, panel)), "first boss row is reachable by scrolling back at 760x750")
	# 이후 헤더 좌표 검사는 스크롤 0 기준.
	picker._scroll_offset = 0.0
	for offset in picker._floor_offsets:
		_expect(picker._get_card_index_at(list_rect.position + Vector2(24.0, offset + 10.0), size) == -1, "floor headers cannot be selected")
	picker.selected_index = 2
	input_router.handle_open_menu_input(_key(KEY_DOWN), owner, null, menus.get_instance, size)
	_expect(picker.selected_index == 3, "Down skips floor header")
	input_router.handle_open_menu_input(_key(KEY_UP), owner, null, menus.get_instance, size)
	_expect(picker.selected_index == 2, "Up skips floor header")
	picker.selected_index = 0
	input_router.handle_open_menu_input(_key(KEY_UP), owner, null, menus.get_instance, size)
	_expect(picker.selected_index == picker.stage_options.size() - 1, "Up wraps to last boss")
	var small_size := Vector2(760.0, 400.0)
	picker._ensure_selected_visible(small_size)
	var small_panel: Rect2 = picker._get_panel_rect(small_size)
	_expect(picker._get_list_rect(small_panel).encloses(picker._get_card_rect(picker.selected_index, small_panel)), "keyboard scroll reveals last row")
	var scroll_before: float = picker._scroll_offset
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	input_router.handle_open_menu_input(wheel, owner, null, menus.get_instance, small_size)
	_expect(picker._scroll_offset < scroll_before, "wheel scroll")
	input_router.handle_open_menu_input(_key(KEY_ESCAPE), owner, null, menus.get_instance, size)
	_expect(not picker.is_open(), "Escape closes production modal")

	for digit in range(10):
		var code: int = KEY_0 + digit
		var stage_id := 10 if digit == 0 else digit
		var expected_index: int = picker._find_stage_index(stage_id)
		_expect(picker._digit_to_index(_key(code)) == expected_index, "numeric stage shortcut stays ID-based")
	for index in range(picker.stage_options.size()):
		var entry: Dictionary = picker.stage_options[index]
		var route_owner := ResetSmoke.FakeOwner.new()
		var selection := SelectionState.new()
		route_owner.selection_state = selection
		var runtime_registry := ResetSmoke.FakeRegistry.new()
		picker.close()
		picker.toggle(route_owner)
		picker.selected_index = index
		picker.handle_input(_key(KEY_ENTER), route_owner, runtime_registry, size)
		_expect(route_owner.current_stage == entry["id"], "Enter keeps entry stage ID")
		_expect(runtime_registry.audio.played_stage == entry["id"], "production reset receives entry ID")
		if entry["id"] == 1:
			_expect(route_owner.stage1_boss_variant == entry["variant"], "Stage 1 variant reaches production owner")
			_expect(route_owner.selection_state.stage1_boss_variant == entry["variant"], "Stage 1 variant reaches selection state")
		elif entry["id"] in [2, 3, 4, 5]:
			_expect(route_owner.stage_boss_variant == entry["variant"], "Stage 2~5 variant reaches production owner")
			_expect(selection.stage_boss_variant == entry["variant"], "Stage 2~5 variant reaches real selection state")
		picker.toggle(route_owner)
		_expect(picker.selected_index == index, "reopen selects current boss variant")
		var current_count := 0
		for option in picker.stage_options:
			if picker._is_current_option(option, route_owner.current_stage, picker._get_current_boss_variant(route_owner)):
				current_count += 1
		_expect(current_count == 1, "only current variant is highlighted")
		selection.free()
	Language.set_test_locale_override("")
	if _failures > 0:
		print("stage_debug_picker_floor_grouping_smoke: FAIL=%d" % _failures)
		quit(1)
		return
	print("stage_debug_picker_floor_grouping_smoke: routes=%d variants=9 real_selection_state=%d navigation=ok" % [picker.stage_options.size(), picker.stage_options.size()])
	print("stage_debug_picker_floor_grouping_smoke: ok")
	quit(0)


func _key(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		push_error(message)
