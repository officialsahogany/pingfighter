extends SceneTree

# 엔딩 선택 확정 계약 봉인 (화면 전환 연출 조사 2026-09-23 §3 결함).
#
# 결함: 첫 좌클릭·첫 Enter/Space 가 곧바로 choose_ending_route() 를 불렀다. 기본 선택이
# "하산한다"(= 런 종료·기록 확정)라 전투에서 넘어온 Space 한 번, 또는 호버 표시가 없던
# 오클릭 한 번으로 런이 끝날 수 있었다.
#
# 계약(tower_ascent_ending_state + tower_ascent_flow_ending_progress):
#   1. 패널이 처음 그려지기 전과, 그려진 뒤 CHOICE_ENTRY_GRACE_MSEC 동안 확정 입력은 버린다.
#   2. 첫 확정 입력은 지정만 한다. 같은 선택지에 한 번 더 와야 커밋한다.
#   3. 선택이 옮겨 가면(키·호버) 지정이 풀린다. ESC·우클릭도 푼다.
#   4. 지정·유예는 저장하지 않는다. 복원은 지정 없음·미표시에서 시작한다.
#   5. 호버가 선택(강조)을 옮긴다(UI-001).
# 모든 입력은 생산 진입점 flow.handle_input() 으로만 넣는다(UI-004).

const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentRecordStore := preload("res://scripts/tower_ascent/tower_ascent_record_store.gd")
const EndingState := preload("res://scripts/tower_ascent/tower_ascent_ending_state.gd")
const EndingLocalization := preload("res://scripts/tower_ascent/tower_ascent_ending_localization.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

var _failures: Array[String] = []
var _save_path := ""


class FakeRuntimeState:
	extends RefCounted
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void:
		pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void:
		pass
	func _resume_skill_cooldowns_for_choice() -> void:
		pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void:
		pass


class FakeAudio:
	extends RefCounted
	func stop_all() -> void:
		pass


class FakeRegistry:
	extends RefCounted
	var runtime := FakeRuntimeState.new()
	var audio := FakeAudio.new()
	func get_instance(key: String) -> Object:
		if key == "runtime_perk_state":
			return runtime
		if key == "game_audio":
			return audio
		return null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class FakeOwner:
	extends RefCounted
	var current_stage := 9
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraws := 0
	func request_battle_redraw() -> void:
		redraws += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	# 재클리어 선택(하산/더 오른다)·신선계 길을 시험한다: 신선계 깃발(기본 꺼짐, 2026-10-07)을 켠다.
	TowerAscentFeatureFlags.debug_set_immortal_realm_enabled(true)
	_save_path = "user://tower_ascent_ending_choice_confirm_%d.cfg" % Time.get_ticks_usec()
	_cleanup()
	_seed_fake_ending_record()
	_verify_grace_and_lazy_clock()
	_verify_keyboard_double_confirm_and_disarm()
	_verify_mouse_hover_and_double_click()
	_verify_touch_double_tap()
	_verify_restore_forgets_arm()
	_verify_localization()
	_cleanup()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	TowerAscentFeatureFlags.debug_clear_immortal_realm_override()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("tower_ascent_ending_choice_confirm_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


# 1. 그리기 전엔 확정이 안 먹고, 그린 직후에도 유예 동안 안 먹는다.
func _verify_grace_and_lazy_clock() -> void:
	var flow := _begin_choice("confirm-grace")
	if flow == null:
		return
	var state: Object = flow.get("_ending_state")
	_expect(flow.handle_input(_key(KEY_SPACE)), "grace: the choice phase consumes confirm keys")
	_expect(flow.get_phase_name() == "ENDING_CHOICE", "grace: confirm before the panel is ever drawn does not commit")
	_expect(int(state.get_armed_choice_index()) == -1, "grace: confirm before the panel is ever drawn does not even arm")
	flow.get_ending_choice_view_model() # 생산 그리기 경로의 첫 호출 = 패널이 보이기 시작
	flow.handle_input(_key(KEY_SPACE))
	_expect(flow.get_phase_name() == "ENDING_CHOICE", "grace: a Space carried over from battle does not commit")
	_expect(int(state.get_armed_choice_index()) == -1, "grace: a carried-over Space does not arm either")
	_open_grace(state)
	flow.handle_input(_key(KEY_ENTER))
	_expect(int(state.get_armed_choice_index()) == 0, "grace over: the first Enter arms the selected (descend) choice")
	_expect(flow.get_phase_name() == "ENDING_CHOICE", "grace over: the first Enter never commits")
	var model: Dictionary = flow.get_ending_choice_view_model()
	_expect(int(model.get("armed_index", -1)) == 0, "view model publishes the armed choice")
	_expect(
		str(model.get("prompt", "")) == EndingLocalization.text(EndingLocalization.KEY_CHOICE_CONFIRM_DESCEND),
		"armed descend swaps the prompt to its confirm copy"
	)
	flow.handle_input(_key(KEY_ENTER))
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "the second Enter on the armed choice commits descend")


# 2. 키보드: 선택 이동은 지정을 풀고, ESC 도 푼다.
func _verify_keyboard_double_confirm_and_disarm() -> void:
	var flow := _begin_choice("confirm-keys")
	if flow == null:
		return
	var state: Object = flow.get("_ending_state")
	_present(flow, state)
	flow.handle_input(_key(KEY_ENTER))
	_expect(int(state.get_armed_choice_index()) == 0, "keys: Enter arms")
	flow.handle_input(_key(KEY_RIGHT))
	_expect(int(state.get_armed_choice_index()) == -1, "keys: moving the selection disarms")
	_expect(int(state.get_selected_choice_index()) == 1, "keys: RIGHT still moves the selection")
	var model: Dictionary = flow.get_ending_choice_view_model()
	_expect(
		str(model.get("prompt", "")) == EndingLocalization.text(EndingLocalization.KEY_CHOICE_PROMPT),
		"keys: a disarmed panel shows the ordinary prompt again"
	)
	flow.handle_input(_key(KEY_ENTER))
	_expect(int(state.get_armed_choice_index()) == 1, "keys: Enter arms the newly selected choice")
	flow.handle_input(_key(KEY_ESCAPE))
	_expect(int(state.get_armed_choice_index()) == -1, "keys: ESC disarms")
	_expect(flow.get_phase_name() == "ENDING_CHOICE", "keys: nothing committed through arm/move/escape")


# 3. 마우스: 호버가 선택을 옮기고, 첫 클릭은 지정, 같은 자리 두 번째 클릭이 커밋.
func _verify_mouse_hover_and_double_click() -> void:
	var owner := FakeOwner.new()
	var flow := _begin_choice("confirm-mouse", owner)
	if flow == null:
		return
	var state: Object = flow.get("_ending_state")
	_present(flow, state)
	var descend_point := _find_choice_point(flow, 0)
	var continue_point := _find_choice_point(flow, 1)
	_expect(descend_point.x >= 0.0 and continue_point.x >= 0.0, "mouse: both choice hit rects resolve through the production hit test")
	if descend_point.x < 0.0 or continue_point.x < 0.0:
		return
	var redraws_before := owner.redraws
	flow.handle_input(_motion(continue_point))
	_expect(int(state.get_selected_choice_index()) == 1, "mouse: hovering 'climb higher' moves the highlight to it")
	_expect(owner.redraws > redraws_before, "mouse: a hover change requests a redraw")
	flow.handle_input(_motion(descend_point))
	_expect(int(state.get_selected_choice_index()) == 0, "mouse: hovering back moves the highlight back")
	flow.handle_input(_click(continue_point, MOUSE_BUTTON_LEFT))
	_expect(int(state.get_armed_choice_index()) == 1, "mouse: the first click arms the clicked choice")
	_expect(flow.get_phase_name() == "ENDING_CHOICE", "mouse: the first click never commits")
	flow.handle_input(_motion(descend_point))
	_expect(int(state.get_armed_choice_index()) == -1, "mouse: hovering the other choice disarms")
	flow.handle_input(_click(descend_point, MOUSE_BUTTON_LEFT))
	_expect(int(state.get_armed_choice_index()) == 0, "mouse: clicking the other choice arms that one instead")
	flow.handle_input(_click(descend_point, MOUSE_BUTTON_RIGHT))
	_expect(int(state.get_armed_choice_index()) == -1, "mouse: right click disarms")
	flow.handle_input(_click(Vector2(2.0, 2.0), MOUSE_BUTTON_LEFT))
	_expect(int(state.get_armed_choice_index()) == -1, "mouse: a click outside both choices is ignored")
	flow.handle_input(_click(continue_point, MOUSE_BUTTON_LEFT))
	flow.handle_input(_click(continue_point, MOUSE_BUTTON_LEFT))
	_expect(flow.get_phase_name() == "MAP_TRANSITION", "mouse: the second click on the armed choice commits continue")


# 4. 터치: 호버가 없으니 첫 탭 = 지정, 두 번째 탭 = 커밋.
func _verify_touch_double_tap() -> void:
	var flow := _begin_choice("confirm-touch")
	if flow == null:
		return
	var state: Object = flow.get("_ending_state")
	_present(flow, state)
	var descend_point := _find_choice_point(flow, 0)
	if descend_point.x < 0.0:
		_expect(false, "touch: descend hit rect resolves")
		return
	flow.handle_input(_tap(descend_point))
	_expect(int(state.get_armed_choice_index()) == 0 and flow.get_phase_name() == "ENDING_CHOICE", "touch: the first tap only arms")
	flow.handle_input(_tap(descend_point))
	_expect(flow.get_phase_name() == "RUN_SETTLEMENT", "touch: the second tap commits")


# 5. 복원: 지정·유예는 저장되지 않는다.
func _verify_restore_forgets_arm() -> void:
	var registry := FakeRegistry.new()
	var owner := FakeOwner.new()
	var flow := _begin_choice("confirm-restore", owner, registry)
	if flow == null:
		return
	var state: Object = flow.get("_ending_state")
	_present(flow, state)
	flow.handle_input(_key(KEY_RIGHT))
	flow.handle_input(_key(KEY_ENTER))
	_expect(int(state.get_armed_choice_index()) == 1, "restore: fixture armed 'climb higher' before the crash")
	var exported: Dictionary = state.export_state()
	# teaser_presented 는 원래 저장되는 정당한 필드다. 확정 계약의 두 일시 필드만 없어야 한다.
	for key in exported.keys():
		_expect(not str(key).contains("armed") and str(key) != "choice_presented_msec", "restore: arm/grace state is not persisted (%s)" % str(key))
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	var restored := TowerAscentFlowOwner.new()
	restored.set_record_store_path_for_tests(_save_path)
	_expect(restored.restore_snapshot(snapshot, Callable(), FakeOwner.new(), FakeRegistry.new()), "restore: snapshot restores")
	var restored_state: Object = restored.get("_ending_state")
	_expect(restored.get_phase_name() == "ENDING_CHOICE", "restore: still unanswered")
	_expect(int(restored_state.get_armed_choice_index()) == -1, "restore: comes back disarmed")
	_expect(int(restored_state.get_selected_choice_index()) == 1, "restore: the persisted selection itself survives")
	restored.handle_input(_key(KEY_ENTER))
	_expect(
		restored.get_phase_name() == "ENDING_CHOICE" and int(restored_state.get_armed_choice_index()) == -1,
		"restore: a confirm before the restored panel is drawn is ignored"
	)


# 6. 7개 언어 전부 같은 키 집합, 엠대시 없음.
func _verify_localization() -> void:
	_expect(EndingLocalization.get_missing_translation_locales().is_empty(), "l10n: every supported locale has an ending table")
	var korean_keys: Array[String] = EndingLocalization.get_registered_keys()
	_expect(korean_keys.has(EndingLocalization.KEY_CHOICE_CONFIRM_DESCEND) and korean_keys.has(EndingLocalization.KEY_CHOICE_CONFIRM_CONTINUE), "l10n: confirm keys are registered")
	# 이 표의 문구는 전부 draw_string 한 줄이라 폭을 넘으면 잘리지 않고 패널 밖으로 흐른다.
	# 생산 그리기와 같은 폰트·크기·폭으로 잰다(가짜 끝: tower_ascent_flow_renderer._draw_fake_ending_teaser,
	# 선택: tower_transition_presentation_renderer._draw_ending_choice). 버튼 라벨은 ui007 씰이 7개 언어로 잰다.
	var font: Font = ThemeDB.fallback_font
	var line_specs := {
		EndingLocalization.KEY_TEASER_TITLE: [30, 472.0],
		EndingLocalization.KEY_TEASER_BODY: [24, 496.0],
		EndingLocalization.KEY_TEASER_PROMPT: [15, 496.0],
		EndingLocalization.KEY_CHOICE_TITLE: [30, 472.0],
		EndingLocalization.KEY_CHOICE_BODY: [17, 496.0],
		EndingLocalization.KEY_CHOICE_PROMPT: [14, 496.0],
		EndingLocalization.KEY_CHOICE_CONFIRM_DESCEND: [14, 496.0],
		EndingLocalization.KEY_CHOICE_CONFIRM_CONTINUE: [14, 496.0],
	}
	for locale in LanguageSettings.SUPPORTED_LANGUAGES:
		var table: Dictionary = EndingLocalization.TEXT_BY_LOCALE.get(locale, {})
		for key in korean_keys:
			var value := str(table.get(key, ""))
			_expect(not value.is_empty(), "l10n: %s has %s" % [locale, key])
			_expect(not value.contains("—"), "l10n: %s/%s has no em dash" % [locale, key])
		for key in line_specs.keys():
			var spec: Array = line_specs[key]
			var width := font.get_string_size(str(table.get(key, "")), HORIZONTAL_ALIGNMENT_LEFT, -1, int(spec[0])).x
			_expect(width <= float(spec[1]), "l10n: %s/%s fits its %dpx line at %dpx (%.0fpx)" % [locale, key, int(spec[1]), int(spec[0]), width])


func _begin_choice(run_id: String, owner: Object = null, registry: Object = null) -> Object:
	var flow := TowerAscentFlowOwner.new()
	flow.set_record_store_path_for_tests(_save_path)
	var started: bool = flow.begin_vertical_slice(owner, Callable(), {
		"run_id": run_id,
		"current_stage": 9,
		"map_seed": 9410,
		"registry": registry,
	})
	_expect(started, "%s: flow starts" % run_id)
	if not started:
		return null
	flow.begin_floor_nine_resolution(run_id + ":floor09", Callable(), owner, registry)
	_expect(flow.get_phase_name() == "ENDING_CHOICE", "%s: reclear opens the ending choice" % run_id)
	if flow.get_phase_name() != "ENDING_CHOICE":
		return null
	return flow


# 패널을 그린 것으로 치고(생산 뷰모델 호출) 유예를 지난 상태로 만든다.
func _present(flow: Object, state: Object) -> void:
	flow.get_ending_choice_view_model()
	_open_grace(state)


# 벽시계 유예를 기다리지 않도록 "처음 그려진 시각"만 과거로 민다(유일한 테스트 이음새).
func _open_grace(state: Object) -> void:
	state.set("_choice_presented_msec", Time.get_ticks_msec() - EndingState.CHOICE_ENTRY_GRACE_MSEC - 50)


# 생산 히트 테스트(_ending_choice_index_at)로 선택지 안의 한 점을 찾는다. 좌표 오프셋을 복제하지 않는다.
func _find_choice_point(flow: Object, index: int) -> Vector2:
	for y in range(300, 520, 4):
		for x in range(100, 1400, 8):
			var point := Vector2(float(x), float(y))
			if int(flow.call("_ending_choice_index_at", point)) == index:
				return point + Vector2(20.0, 10.0)
	return Vector2(-1.0, -1.0)


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	return event


func _motion(position: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.position = position
	return event


func _click(position: Vector2, button: MouseButton) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = button
	event.position = position
	return event


func _tap(position: Vector2) -> InputEventScreenTouch:
	var event := InputEventScreenTouch.new()
	event.pressed = true
	event.position = position
	return event


func _seed_fake_ending_record() -> void:
	var store := TowerAscentRecordStore.new()
	store.set_save_path(_save_path)
	var result := store.record_clear(9, TowerAscentRecordStore.ENDING_STANDARD, false, "seed:standard")
	_expect(bool(result.get("accepted", false)), "fixture seeds the prior fake-ending clear")


func _cleanup() -> void:
	if not _save_path.is_empty() and FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("tower_ascent_ending_choice_confirm_smoke: " + message)
