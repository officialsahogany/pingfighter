extends RefCounted

const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)

const MAP_OVERLAY_KEY := KEY_M

# 상단 띠 "지도 M" 힌트 클릭: 힌트 위에서 좌클릭 press 로 무장하고, release 가 힌트 위에서
# 끝나면 M 키와 같은 진입점으로 연다(버튼 관례). 무장한 press/release 는 게임플레이로
# 흘리지 않는다. 히트 사각은 그린 쪽(scoreboard_renderer → ember_top_bar_map_hint)이
# 발행한 것만 쓴다 — 여기서 따로 계산하지 않는다(GRT-022 자매).
var _hint_press_armed := false


func handle_open_shortcut(
	event: InputEvent,
	owner: Object,
	registry: Object
) -> bool:
	if _is_map_toggle_event(event):
		return _open_via_flow_owner(owner, registry, "open_map_overlay")
	return _handle_hint_click(event, owner, registry, "open_map_overlay")


func handle_runtime_perk_choice_preview_shortcut(
	event: InputEvent,
	owner: Object,
	registry: Object
) -> bool:
	return handle_read_only_preview_shortcut(event, owner, registry)


func handle_read_only_preview_shortcut(
	event: InputEvent,
	owner: Object,
	registry: Object
) -> bool:
	if _is_map_toggle_event(event):
		return _open_via_flow_owner(owner, registry, "open_read_only_map_preview")
	return _handle_hint_click(event, owner, registry, "open_read_only_map_preview")


func _open_via_flow_owner(owner: Object, registry: Object, method_name: String) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	var flow_owner := _get_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method(method_name):
		return false
	var opened := bool(flow_owner.call(
		method_name,
		owner,
		registry,
		{"current_stage": _get_owner_int(owner, "current_stage", 1)}
	))
	if opened:
		_mark_handled(owner)
	return opened


func _handle_hint_click(
	event: InputEvent,
	owner: Object,
	registry: Object,
	method_name: String
) -> bool:
	if not (event is InputEventMouseButton):
		return false
	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return false
	var hit_rect: Rect2 = _get_map_hint_hit_rect(registry)
	var inside: bool = hit_rect.has_area() and hit_rect.has_point(mouse_event.position)
	if mouse_event.pressed:
		_hint_press_armed = inside and TowerAscentFeatureFlags.is_vertical_slice_enabled()
		if _hint_press_armed:
			_mark_handled(owner)
		return _hint_press_armed
	if not _hint_press_armed:
		return false
	_hint_press_armed = false
	if inside:
		_open_via_flow_owner(owner, registry, method_name)
	# 무장한 클릭의 release 는 안에서 끝나든 밖으로 나가든 게임플레이로 흘리지 않는다.
	_mark_handled(owner)
	return true


func is_hint_press_armed() -> bool:
	return _hint_press_armed


# 그린 쪽이 발행한 클릭 사각. 캐시된 스코어보드 렌더러만 읽는다(마우스 이벤트 경로에서
# 콜드 생성 금지, GRT-003). 없거나 숨김이면 빈 사각.
func _get_map_hint_hit_rect(registry: Object) -> Rect2:
	if registry == null or not registry.has_method("get_cached_instance"):
		return Rect2()
	var board: Variant = registry.call("get_cached_instance", "scoreboard_renderer")
	if board is Object and board != null and (board as Object).has_method("get_map_hint_hit_rect"):
		return (board as Object).call("get_map_hint_hit_rect")
	return Rect2()


func _is_map_toggle_event(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event := event as InputEventKey
	return (
		key_event.pressed
		and not key_event.echo
		and (
			key_event.keycode == MAP_OVERLAY_KEY
			or key_event.physical_keycode == MAP_OVERLAY_KEY
		)
	)


func _get_owner_int(owner: Object, property_name: String, fallback: int) -> int:
	if owner == null:
		return fallback
	var value: Variant = owner.get(property_name)
	return fallback if value == null else int(value)


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	for method_name in ["get_instance", "get_cached_instance"]:
		if not registry.has_method(method_name):
			continue
		var value: Variant = registry.call(method_name, key)
		if value is Object and value != null:
			return value as Object
	return null


func _mark_handled(owner: Object) -> void:
	if owner == null or not owner.has_method("get_viewport"):
		return
	var viewport: Viewport = owner.call("get_viewport")
	if viewport != null:
		viewport.set_input_as_handled()
