extends SceneTree

const Controller := preload("res://scripts/core/battle_scene_input_controller.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Modal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
var _failures: Array[String] = []
var _controller := Controller.new()
var _reserved_checks := 0
var _drag_checks := 0


class ReadyFlow:
	extends Flow

	func is_node_modal_render_context_ready() -> bool:
		return true

	func _get_node_modal_view_size() -> Vector2:
		return Vector2(760, 750)


class Registry:
	extends RefCounted
	var flow: Object

	func get_cached_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else null


func _initialize() -> void:
	LanguageSettings.set_test_locale_override("ko")
	for kind in ["scripted_event", "taiji_elder", "rest"]:
		for touch in [false, true]:
			_verify(kind, touch)
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("feedback23_a_dialogue_pointer_seal: controller_to_node_progress=6 outside_skip_advance_complete=6 reserved=%d drag=%d unarmed=6" % [_reserved_checks, _drag_checks])
		print("feedback23_a_dialogue_pointer_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify(kind: String, touch: bool) -> void:
	var flow := ReadyFlow.new()
	var modal := Modal.new()
	modal.open("fb23-pointer", kind, {}, [])
	match kind:
		"scripted_event":
			modal.configure_scripted_event_presentation({"speaker": "NPC", "intro_lines": ["첫 번째 대사", "두 번째 대사"], "phase_id": "__final__"})
		"taiji_elder":
			modal.configure_taiji_elder_presentation({"dialogue_lines": ["첫 번째 대사", "두 번째 대사"], "source_id": "item_luck", "target_id": "angel_blessing"})
		"rest":
			modal.configure_campfire_presentation()
			modal.ignite_campfire()
	flow.set("_active", true)
	flow.set("_phase", Flow.PHASE_NODE_MODAL)
	flow.set("_node_modal_kind", kind)
	flow.set("_node_modal_state", modal)
	var registry := Registry.new()
	registry.flow = flow
	var outside := Vector2(30, 300)
	var inside := Vector2(690, 670)
	var initial := _dialogue(modal, kind)
	for reserved in _reserved_points(kind):
		_pair(registry, reserved, reserved, touch)
		_expect(_dialogue(modal, kind) == initial, "%s reserved element %s must not skip typing" % [kind, reserved])
		_reserved_checks += 1
		_pair(registry, outside, reserved, touch)
		_expect(_dialogue(modal, kind) == initial, "%s drag into reserved element must not advance" % kind)
		_pair(registry, reserved, outside, touch)
		_expect(_dialogue(modal, kind) == initial, "%s drag from reserved element must not advance" % kind)
		_drag_checks += 2
	_pair(registry, inside, outside, touch)
	_expect(_dialogue(modal, kind) == initial, "%s inside-to-outside drag must not advance" % kind)
	_pair(registry, outside, inside, touch)
	_expect(_dialogue(modal, kind) == initial, "%s outside-to-inside drag must not advance" % kind)
	_drag_checks += 2
	_send(registry, outside, false, touch)
	_expect(_dialogue(modal, kind) == initial, "%s unarmed release must not advance" % kind)
	_pair(registry, outside, outside, touch)
	var skipped := _dialogue(modal, kind)
	_expect(not bool(skipped.get("typing", true)) and int(skipped.get("line_index", -1)) == 0, "%s outside pair must skip typing" % kind)
	_pair(registry, outside, outside, touch)
	var advanced := _dialogue(modal, kind)
	_expect(bool(advanced.get("typing", false)) and int(advanced.get("line_index", -1)) == 1, "%s outside pair must advance to second line" % kind)
	_pair(registry, outside, outside, touch)
	_pair(registry, outside, outside, touch)
	_expect(_dialogue(modal, kind).is_empty(), "%s outside pair must complete intro" % kind)
	registry.flow = null
	flow.set("_node_modal_state", null)


func _reserved_points(kind: String) -> Array[Vector2]:
	match kind:
		"scripted_event":
			return [Vector2(496, 269), Vector2(384, 557), Vector2(608, 557)]
		"taiji_elder":
			return [Vector2(220, 350), Vector2(540, 350), Vector2(256, 614), Vector2(504, 614)]
	return [Vector2(380, 484), Vector2(380, 548), Vector2(380, 612)]


func _dialogue(modal: Object, kind: String) -> Dictionary:
	var key: String = {"scripted_event": "scripted_event_presentation", "taiji_elder": "taiji_elder_presentation", "rest": "campfire_presentation"}[kind]
	return (modal.build_view_model(Vector2(760, 750)).get(key, {}) as Dictionary).get("rpg_dialogue", {})


func _pair(registry: Object, start: Vector2, end: Vector2, touch: bool) -> void:
	_send(registry, start, true, touch)
	_send(registry, end, false, touch)


func _send(registry: Object, position: Vector2, pressed: bool, touch: bool) -> void:
	var event: InputEvent
	if touch:
		var pointer := InputEventScreenTouch.new()
		pointer.position = position
		pointer.pressed = pressed
		event = pointer
	else:
		var pointer := InputEventMouseButton.new()
		pointer.position = position
		pointer.pressed = pressed
		pointer.button_index = MOUSE_BUTTON_LEFT
		event = pointer
	_controller.handle_unhandled_input(event, null, registry, Callable(), {})


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
