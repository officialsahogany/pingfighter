extends RefCounted

const CharacterInfoLingpetPrewarmFilter := preload(
	"res://scripts/hud/character_info_lingpet_prewarm_filter.gd"
)

const CHARACTER_INFO_KEY := KEY_TAB

# 상단 띠 "정보창 TAB" 힌트 클릭: 힌트 위 좌클릭 press 로 무장, release 가 힌트 위에서 끝나면
# TAB 키와 같은 열기 경로를 탄다(버튼 관례). 무장한 press/release 는 게임플레이로 흘리지
# 않는다. 히트 사각은 그린 쪽(scoreboard_renderer → ember_top_bar_info_hint)이 발행한 것만
# 쓴다 — 여기서 따로 계산하지 않는다(GRT-022 자매). 지도 힌트 라우터와 같은 문법.
var _hint_press_armed := false


func handle_active_input(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2
) -> bool:
	if not _call_modal_gate_bool(module_getter, "is_character_info_active"):
		return false
	var character_info := _get_module(module_getter, "character_info_overlay")
	if character_info != null and character_info.has_method("handle_input"):
		var handled := bool(character_info.handle_input(
			event,
			owner,
			registry,
			view_size
		))
		if handled:
			if _should_queue_input_redraw(character_info):
				_queue_overlay_redraw(owner, registry, module_getter)
			_mark_handled(owner)
	return true


func handle_open_shortcut(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2
) -> bool:
	if not _is_key_pressed(event, CHARACTER_INFO_KEY):
		return _handle_hint_click(event, owner, registry, module_getter, view_size)
	return _open_from_shortcut(owner, registry, module_getter, view_size)


func _open_from_shortcut(
	owner: Object,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2
) -> bool:
	var character_info := _get_module(module_getter, "character_info_overlay")
	if character_info != null and character_info.has_method("open"):
		_close_overlay("pause_menu_overlay", "close", module_getter)
		_prewarm(character_info, owner, registry, module_getter, view_size)
		# 열기 큐는 여기서 재생하지 않는다 — 정본은 CharacterInfoOverlay.open()이라
		# 광장 TAB / 일시정지 메뉴 진입도 같은 소리를 상속한다.
		_open(character_info, owner, registry)
		_queue_overlay_redraw(owner, registry, module_getter)
		_mark_handled(owner)
		return true
	return false


func _handle_hint_click(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2
) -> bool:
	if not (event is InputEventMouseButton):
		return false
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return false
	var hit_rect: Rect2 = _get_info_hint_hit_rect(registry)
	var inside: bool = hit_rect.has_area() and hit_rect.has_point(mouse_event.position)
	if mouse_event.pressed:
		_hint_press_armed = inside
		if inside:
			_mark_handled(owner)
		return inside
	if not _hint_press_armed:
		return false
	_hint_press_armed = false
	if inside:
		_open_from_shortcut(owner, registry, module_getter, view_size)
	# 무장한 클릭의 release 는 안에서 끝나든 밖으로 나가든 게임플레이로 흘리지 않는다.
	_mark_handled(owner)
	return true


func is_hint_press_armed() -> bool:
	return _hint_press_armed


# 그린 쪽이 발행한 클릭 사각. 캐시된 스코어보드 렌더러만 읽는다(마우스 이벤트 경로에서
# 콜드 생성 금지, GRT-003). 없거나 숨김이면 빈 사각.
func _get_info_hint_hit_rect(registry: Object) -> Rect2:
	if registry == null or not registry.has_method("get_cached_instance"):
		return Rect2()
	var board: Variant = registry.call("get_cached_instance", "scoreboard_renderer")
	if board is Object and board != null and (board as Object).has_method("get_info_hint_hit_rect"):
		return (board as Object).call("get_info_hint_hit_rect")
	return Rect2()


func open_from_pause(
	owner: Object,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2
) -> void:
	var character_info := _get_module(module_getter, "character_info_overlay")
	if character_info == null or not character_info.has_method("open"):
		return
	_prewarm(character_info, owner, registry, module_getter, view_size)
	_open(character_info, owner, registry)


func _prewarm(
	character_info: Object,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2
) -> void:
	if not character_info.has_method("prewarm_assets"):
		return
	var lingpet_prewarm_pet_ids := (
		CharacterInfoLingpetPrewarmFilter.get_slot_prewarm_pet_ids(
			owner,
			registry,
			module_getter
		)
	)
	character_info.prewarm_assets(
		owner,
		registry,
		module_getter,
		true,
		view_size,
		lingpet_prewarm_pet_ids
	)


func _open(character_info: Object, owner: Object, registry: Object) -> void:
	if _method_accepts_argument_count(character_info, "open", 2):
		character_info.open(owner, registry)
	else:
		character_info.open()


func _should_queue_input_redraw(character_info: Object) -> bool:
	if character_info.has_method("consume_input_redraw_request"):
		return bool(character_info.consume_input_redraw_request())
	return true


func _queue_overlay_redraw(
	owner: Object,
	registry: Object,
	module_getter: Callable
) -> void:
	var overlay_frame := _get_module(
		module_getter,
		"battle_scene_overlay_frame_controller"
	)
	if overlay_frame != null and overlay_frame.has_method(
		"queue_character_info_overlay_redraw"
	):
		if bool(overlay_frame.queue_character_info_overlay_redraw(
			owner,
			registry,
			module_getter,
			true
		)):
			return
	_queue_redraw(owner)


func _close_overlay(
	module_key: String,
	close_method: String,
	module_getter: Callable
) -> void:
	var module := _get_module(module_getter, module_key)
	if module != null and module.has_method(close_method):
		module.call(close_method)


func _is_key_pressed(event: InputEvent, keycode: int) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == keycode or key_event.physical_keycode == keycode


func _call_modal_gate_bool(module_getter: Callable, method_name: String) -> bool:
	var modal_gate := _get_module(
		module_getter,
		"battle_scene_modal_gate_controller"
	)
	if modal_gate == null or not modal_gate.has_method(method_name):
		return false
	return bool(modal_gate.call(method_name, module_getter))


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var value: Variant = module_getter.call(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _queue_redraw(owner: Object) -> void:
	if owner != null and owner.has_method("queue_redraw"):
		owner.call("queue_redraw")


func _mark_handled(owner: Object) -> void:
	if owner == null or not owner.has_method("get_viewport"):
		return
	var viewport: Viewport = owner.call("get_viewport")
	if viewport != null:
		viewport.set_input_as_handled()


func _method_accepts_argument_count(
	target: Object,
	method_name: String,
	argument_count: int
) -> bool:
	if target == null:
		return false
	for method_value in target.get_method_list():
		var method_info: Dictionary = (
			method_value if method_value is Dictionary else {}
		)
		if str(method_info.get("name", "")) != method_name:
			continue
		var args: Array = method_info.get("args", [])
		return args.size() >= argument_count
	return false
