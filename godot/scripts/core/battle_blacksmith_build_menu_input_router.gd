extends RefCounted

## 벼리 화차 건설 HUD 입력(원본 pingfighter.py 187249-187277, 2026-10-06).
## HUD 가 열린 동안: 1·숫자패드1·화차 아이콘 좌클릭 = 화차 청사진, ↓·S·ESC·우클릭 = 아무것도 짓지 않고 닫기.
## 원본처럼 키 누름과 마우스 버튼 누름은 모두 HUD 가 먹는다(활성 아이템 숫자키 등이 같이 돌지 않는다).
## 마우스 움직임은 통과시키고 호버 위치만 남긴다. 패드는 A = 화차, B·↓ = 닫기.
## ESC 는 일시정지 창 라우터보다 먼저 handle_escape 로 받아 HUD 만 닫는다.

const TURRET_STATE_KEY := "blacksmith_turret_state"
const INPUT_READER_KEY := "blacksmith_input_reader"
const TURRET_OPTION := "blacksmith_turret"


func handle_escape(event: InputEvent, owner: Object, registry: Object) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo or not _is_key(key_event, KEY_ESCAPE):
		return false
	var state := _get_open_menu_state(registry)
	if state == null:
		return false
	state.close_build_menu()
	_finish(owner)
	return true


func handle_input(event: InputEvent, owner: Object, registry: Object, to_playfield: Callable) -> bool:
	var state := _get_open_menu_state(registry)
	if state == null:
		return false
	if event is InputEventMouseMotion:
		var moved: InputEvent = _localize(event, to_playfield)
		if moved is InputEventMouseMotion:
			state.set_menu_pointer((moved as InputEventMouseMotion).position)
			_queue_redraw(owner)
		return false
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed:
			return false
		if not key_event.echo:
			if _is_key(key_event, KEY_1) or _is_key(key_event, KEY_KP_1):
				state.select_build_option(TURRET_OPTION)
			elif _is_key(key_event, KEY_ESCAPE) or _is_key(key_event, KEY_DOWN) or _is_key(key_event, KEY_S):
				state.close_build_menu()
		_finish(owner)
		return true
	if event is InputEventMouseButton:
		var mouse_event := event as InputEventMouseButton
		if not mouse_event.pressed:
			return false
		if mouse_event.button_index == MOUSE_BUTTON_LEFT:
			var clicked: InputEvent = _localize(event, to_playfield)
			if clicked is InputEventMouseButton:
				var game_pos := (clicked as InputEventMouseButton).position
				state.set_menu_pointer(game_pos)
				if bool(state.is_menu_point_on_turret_icon(game_pos)):
					state.select_build_option(TURRET_OPTION)
			# 이 좌클릭이 같은 프레임 폴링에서 스윙·서브(주 동작)로 새지 않게 뗄 때까지 막는다.
			_suppress_primary_pointer(registry)
		elif mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			state.close_build_menu()
		_finish(owner)
		return true
	if event is InputEventJoypadButton:
		var pad_event := event as InputEventJoypadButton
		if not pad_event.pressed:
			return false
		if pad_event.button_index == JOY_BUTTON_A:
			state.select_build_option(TURRET_OPTION)
		elif pad_event.button_index == JOY_BUTTON_B or pad_event.button_index == JOY_BUTTON_DPAD_DOWN:
			state.close_build_menu()
		_finish(owner)
		return true
	return false


func _get_open_menu_state(registry: Object) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var state: Object = registry.get_cached_instance(TURRET_STATE_KEY)
	if state == null or not state.has_method("is_build_menu_open") or not bool(state.is_build_menu_open()):
		return null
	return state


func _localize(event: InputEvent, to_playfield: Callable) -> InputEvent:
	if not to_playfield.is_valid():
		return event
	var localized: Variant = to_playfield.call(event)
	return localized as InputEvent if localized is InputEvent else event


func _suppress_primary_pointer(registry: Object) -> void:
	if registry == null or not registry.has_method("get_cached_instance"):
		return
	var reader: Object = registry.get_cached_instance(INPUT_READER_KEY)
	if reader != null and reader.has_method("suppress_primary_pointer_until_release"):
		reader.suppress_primary_pointer_until_release()


func _is_key(key_event: InputEventKey, keycode: Key) -> bool:
	return key_event.keycode == keycode or key_event.physical_keycode == keycode


func _finish(owner: Object) -> void:
	_queue_redraw(owner)
	if owner == null or not owner.has_method("get_viewport"):
		return
	var viewport: Viewport = owner.get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


func _queue_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
	elif owner.has_method("queue_redraw"):
		owner.queue_redraw()
