extends SceneTree

# F7 수호령 디버그 덮어쓰기 수명(2026-10-06, 사용자 "f7 수호령 디버그키에서 방어율 100%로 수정했는데
# 적용이제대로 안되고있는거같음").
# 1) 실제 F7 열기 경로(battle_debug_menu_switcher)와 적용 버튼으로 방어율 100%·이동속도 1.25배를 건 뒤,
#    득점·서브마다 도는 실제 공 리셋 경로(ball_round_actor_cleanup.reset_actor_round_state → lingpet reset_round)를
#    지나도 네 덮어쓰기와 수호령의 실제 방어율 100%가 남는다(예전에는 첫 득점에서 지워졌다).
# 2) F7 을 다시 열면 슬라이더가 걸린 값을 보여 주고, 그대로 적용해도 유지된다. "기본"으로 내려 적용하면
#    풀린다(반대 다리). 출현율을 쓰는 비행 수호령은 출현율 채널을 읽는다.

const PickerSmoke := preload("res://tests/lingpet_debug_picker_smoke.gd")
const LingpetDebugPicker := preload("res://scripts/core/lingpet_debug_picker.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const BallRoundActorCleanup := preload("res://scripts/ball/ball_round_actor_cleanup.gd")
const BattleDebugMenuSwitcher := preload("res://scripts/core/battle_debug_menu_switcher.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2(1280.0, 720.0)

var _failures: Array[String] = []


func _init() -> void:
	_verify_patrol_overrides_survive_point_reset_and_reopen()
	_verify_flight_reopen_reads_appearance_channel()
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("lingpet_debug_override_lifetime_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_patrol_overrides_survive_point_reset_and_reopen() -> void:
	var picker := LingpetDebugPicker.new()
	var runtime := LingpetEggRuntime.new()
	var owner := PickerSmoke.FakeOwner.new()
	var registry := PickerSmoke.FakeRegistry.new({
		"lingpet_debug_picker": picker,
		"lingpet_egg_runtime": runtime,
	})
	var getter := func(key: String) -> Object: return registry.get_instance(key)
	var switcher := BattleDebugMenuSwitcher.new()

	# F7: 물보라를 고르고 방어율 100%(막대 오른쪽 끝)·이동속도 1.25배(막대 가운데)를 걸어 적용한다.
	switcher.switch_menu(BattleDebugMenuSwitcher.DEBUG_MENU_LINGPET_PICKER, owner, getter)
	_expect(picker.is_open(), "F7 opens through the production debug-menu switcher")
	_click_card(picker, "maribo", owner, registry)
	var defense_bar: Rect2 = picker.get_defense_bar_rect_for_tests(VIEW_SIZE)
	picker.handle_input(_mouse_click(Vector2(defense_bar.end.x - 0.5, defense_bar.get_center().y)), owner, registry, VIEW_SIZE)
	var speed_bar: Rect2 = picker.get_move_speed_bar_rect_for_tests(VIEW_SIZE)
	picker.handle_input(_mouse_click(speed_bar.get_center()), owner, registry, VIEW_SIZE)
	_apply(picker, owner, registry)
	# 기력·생명력 슬라이더는 적용 버튼이 이 두 setter 로 넘긴다.
	runtime.set_debug_hit_gauge_gain_override(80.0)
	runtime.set_debug_vitality_override(150.0)
	_expect(is_equal_approx(runtime.get_debug_defense_rate_override(), 1.0), "F7 apply commits the 100% defense override")
	_expect(is_equal_approx(runtime.get_debug_move_speed_override(), 1.25), "F7 apply commits the 1.25x move-speed override")
	runtime.update(0.0, owner, registry)
	_expect(is_equal_approx(float(owner.lingpet_companion_defense_rate), 1.0), "the guardian runs at 100% defense after F7 apply")

	# 득점·서브마다 도는 실제 공 리셋 경로.
	for _point in range(3):
		BallRoundActorCleanup.new().reset_actor_round_state({
			"lingpet_egg_runtime": runtime,
			"owner": owner,
			"registry": registry,
		})
		runtime.update(0.0, owner, registry)
	_expect(is_equal_approx(runtime.get_debug_defense_rate_override(), 1.0), "the 100% defense override survives three point resets")
	_expect(is_equal_approx(runtime.get_debug_move_speed_override(), 1.25), "the move-speed override survives point resets")
	_expect(is_equal_approx(runtime.get_debug_hit_gauge_gain_override(), 80.0), "the hit-gauge override survives point resets")
	_expect(is_equal_approx(runtime.get_debug_vitality_override(), 150.0), "the vitality override survives point resets")
	_expect(is_equal_approx(float(owner.lingpet_companion_defense_rate), 1.0), "the live guardian defense stays 100%% after point resets (got %s)" % owner.lingpet_companion_defense_rate)

	# 다시 열면 걸린 값이 보이고, 그대로 적용해도 유지된다.
	switcher.switch_menu(BattleDebugMenuSwitcher.DEBUG_MENU_LINGPET_PICKER, owner, getter)
	_expect(picker.is_open(), "F7 reopens")
	_expect(is_equal_approx(picker.get_defense_override_for_tests(), 1.0), "reopened F7 shows the active 100%% defense override (got %s)" % picker.get_defense_override_for_tests())
	_expect(is_equal_approx(picker.get_move_speed_override_for_tests(), 1.25), "reopened F7 shows the active move-speed override")
	_expect(is_equal_approx(float(picker.selected_hit_gauge_gain_override), 80.0), "reopened F7 shows the active hit-gauge override")
	_expect(is_equal_approx(float(picker.selected_vitality_override), 150.0), "reopened F7 shows the active vitality override")
	_apply(picker, owner, registry)
	_expect(is_equal_approx(runtime.get_debug_defense_rate_override(), 1.0), "re-applying F7 without touching the slider keeps 100% defense")
	_expect(is_equal_approx(runtime.get_debug_vitality_override(), 150.0), "re-applying F7 keeps the vitality override")

	# 반대 다리: "기본"으로 내려 적용하면 풀리고 물보라 본래 30%로 돌아간다.
	switcher.switch_menu(BattleDebugMenuSwitcher.DEBUG_MENU_LINGPET_PICKER, owner, getter)
	picker.handle_input(_mouse_click(Vector2(defense_bar.position.x, defense_bar.get_center().y)), owner, registry, VIEW_SIZE)
	var dec: Rect2 = picker.get_defense_dec_rect_for_tests(VIEW_SIZE)
	picker.handle_input(_mouse_click(dec.get_center()), owner, registry, VIEW_SIZE)
	_expect(picker.get_defense_override_for_tests() < 0.0, "stepping below 0% returns the slider to 기본")
	_apply(picker, owner, registry)
	runtime.update(0.0, owner, registry)
	_expect(runtime.get_debug_defense_rate_override() < 0.0, "applying 기본 clears the defense override")
	_expect(is_equal_approx(float(owner.lingpet_companion_defense_rate), 0.30), "clearing restores Maribo's 30%% defense (got %s)" % owner.lingpet_companion_defense_rate)
	_cleanup(picker, runtime, registry)


func _verify_flight_reopen_reads_appearance_channel() -> void:
	var picker := LingpetDebugPicker.new()
	var runtime := LingpetEggRuntime.new()
	var owner := PickerSmoke.FakeOwner.new()
	var registry := PickerSmoke.FakeRegistry.new({
		"lingpet_debug_picker": picker,
		"lingpet_egg_runtime": runtime,
	})
	var getter := func(key: String) -> Object: return registry.get_instance(key)
	var switcher := BattleDebugMenuSwitcher.new()
	switcher.switch_menu(BattleDebugMenuSwitcher.DEBUG_MENU_LINGPET_PICKER, owner, getter)
	_click_card(picker, "lunabi", owner, registry)
	var bar: Rect2 = picker.get_defense_bar_rect_for_tests(VIEW_SIZE)
	picker.handle_input(_mouse_click(bar.get_center()), owner, registry, VIEW_SIZE)
	_apply(picker, owner, registry)
	_expect(is_equal_approx(runtime.get_debug_appearance_rate_override(), 0.5), "fixture: a flight guardian takes the override on the appearance channel")
	BallRoundActorCleanup.new().reset_actor_round_state({"lingpet_egg_runtime": runtime, "owner": owner, "registry": registry})
	switcher.switch_menu(BattleDebugMenuSwitcher.DEBUG_MENU_LINGPET_PICKER, owner, getter)
	_expect(picker.get_stat_override_label_for_tests() == "출현율 강제", "reopened F7 keeps the flight guardian selected")
	_expect(is_equal_approx(picker.get_defense_override_for_tests(), 0.5), "reopened F7 shows the flight guardian's active appearance override (got %s)" % picker.get_defense_override_for_tests())
	_cleanup(picker, runtime, registry)


func _click_card(picker: Object, pet_id: String, owner: Object, registry: Object) -> void:
	for index in range(64):
		if picker.get_pet_id_for_tests(index) == pet_id:
			var rect: Rect2 = picker.get_card_rect_for_tests(index, VIEW_SIZE)
			picker.handle_input(_mouse_click(rect.get_center()), owner, registry, VIEW_SIZE)
			_expect(picker.get_selected_pet_id_for_tests() == pet_id, "fixture: F7 selects %s" % pet_id)
			return
	_expect(false, "fixture: %s is listed in F7" % pet_id)


func _apply(picker: Object, owner: Object, registry: Object) -> void:
	var rect: Rect2 = picker.get_apply_button_rect_for_tests(VIEW_SIZE)
	picker.handle_input(_mouse_click(rect.get_center()), owner, registry, VIEW_SIZE)


func _cleanup(picker: Object, runtime: Object, registry: Object) -> void:
	picker.clear_for_tests()
	runtime.reset_for_tests()
	registry.clear_refs()
	ProjectResourceLoader.clear_caches()


func _mouse_click(position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
