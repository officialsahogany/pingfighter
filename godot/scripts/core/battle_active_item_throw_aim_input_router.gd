extends RefCounted

# 투척류 포인터 조준 확정 라우터. 조준 홀드(active_item_throw_aim)가 무장된 동안 좌클릭
# 이벤트를 받아 그 위치(전장 좌표)로 던지기를 확정하고, 같은 클릭이 물리 스냅샷의
# 캐릭터 액션(좌클릭 스매시·스킬)으로 한 번 더 읽히지 않게 입력 리더의 주 포인터를
# 놓을 때까지 억제한다(월담야습·탑 서브와 같은 계약). 입력 이벤트는 물리 틱보다 먼저
# 흐르므로 스냅샷은 억제된 상태로 계산된다.

const ActiveItemThrowAim := preload("res://scripts/items/active_item_throw_aim.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const GAME_HEIGHT := 750.0

var _character_runtime: Object = PlayerCharacterRuntime.new()


func handle_input(event: InputEvent, owner: Object, registry: Object) -> bool:
	if not (event is InputEventMouseButton):
		return false
	var mouse_event: InputEventMouseButton = event
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return false
	# 캐시 조회만 — 조준 홀드는 런타임이 이미 살아 있을 때만 존재한다(GRT-003).
	var runtime: Object = _get_cached_instance(registry, "active_item_runtime")
	if runtime == null or not runtime.has_method("has_throw_aim_hold") or not bool(runtime.has_throw_aim_hold()):
		return false
	var playfield_position: Vector2 = ActiveItemThrowAim.viewport_to_playfield(
		mouse_event.position,
		_get_view_size(owner),
		owner,
		registry
	)
	if not bool(runtime.confirm_throw_aim_hold(playfield_position, owner, registry)):
		return false
	_suppress_primary_pointer_until_release(owner, registry)
	_queue_redraw(owner)
	_mark_handled(owner)
	return true


func _suppress_primary_pointer_until_release(owner: Object, registry: Object) -> void:
	if owner == null:
		return
	var reader_key: String = _character_runtime.get_input_reader_key(owner.get("selected_character_type"))
	var reader: Object = _get_cached_instance(registry, reader_key)
	if reader != null and reader.has_method("suppress_primary_pointer_until_release"):
		reader.suppress_primary_pointer_until_release()


func _get_view_size(owner: Object) -> Vector2:
	if owner != null and owner.has_method("get_viewport_rect"):
		return owner.get_viewport_rect().size
	if owner != null and owner.has_method("get_viewport"):
		var viewport: Viewport = owner.get_viewport()
		if viewport != null:
			return viewport.get_visible_rect().size
	return Vector2(PlayfieldWidthPolicy.get_width(owner), GAME_HEIGHT)


func _get_cached_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	return registry.get_cached_instance(key)


func _queue_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
	elif owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _mark_handled(owner: Object) -> void:
	if owner == null or not owner.has_method("get_viewport"):
		return
	var viewport: Viewport = owner.get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
