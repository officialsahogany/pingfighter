extends SceneTree

const Controller := preload("res://scripts/core/battle_scene_input_controller.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Modal := preload("res://scripts/tower_ascent/tower_ascent_node_modal_state.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
var _failures: Array[String] = []
var _controller := Controller.new()
var _control_footprint_checks := 0
var _drag_checks := 0
var _phase_checks := 0

# Base-view dialogue box (TowerRpgDialogueState.DIALOGUE_BOX_RECT). Points on
# opposite sides of it are different pointer regions, so a press/release pair
# that crosses the edge is a drag and must never advance.
const DIALOGUE_BOX_RECT := Rect2(48.0, 520.0, 664.0, 170.0)


class ReadyFlow:
	extends Flow

	func is_node_modal_render_context_ready() -> bool:
		return true

	func _get_node_modal_view_size() -> Vector2:
		return Vector2(760, 750)


class Registry:
	extends RefCounted
	var flow: Object
	var modal: Object

	func get_cached_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else null


func _initialize() -> void:
	LanguageSettings.set_test_locale_override("ko")
	# "scripted_event" is the ordinary offer layout, whose option buttons sit in
	# the middle of the screen; "scripted_event_final" is the __final__ layout,
	# whose options move inside the dialogue box.
	for kind in ["scripted_event", "scripted_event_final", "taiji_elder", "rest"]:
		for touch in [false, true]:
			_verify(kind, touch)
	for touch in [false, true]:
		_verify_scripted_event_reply_and_result(touch)
	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print("feedback23_a_dialogue_pointer_seal: controller_to_node_progress=8 outside_skip_advance_complete=8 control_footprint=%d drag=%d unarmed=8 reply_result_phases=%d" % [_control_footprint_checks, _drag_checks, _phase_checks])
		print("feedback23_a_dialogue_pointer_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify(kind: String, touch: bool) -> void:
	# Decision-phase controls are neither drawn nor clickable while dialogue
	# copy is on screen, so a click on one of their footprints must advance the
	# line like any other click. Reserving them left invisible dead zones over
	# the dialogue box and the screen centre.
	for footprint in _control_footprint_points(kind):
		var footprint_registry := _make(kind)
		_pair(footprint_registry, footprint, footprint, touch)
		var footprint_dialogue := _dialogue(footprint_registry.modal, kind)
		_expect(
			not bool(footprint_dialogue.get("typing", true))
			and int(footprint_dialogue.get("line_index", -1)) == 0,
			"%s click on control footprint %s must skip typing" % [kind, footprint]
		)
		_control_footprint_checks += 1
		_release(footprint_registry)
	var registry := _make(kind)
	var modal: Object = registry.modal
	var outside := Vector2(30, 300)
	var inside := Vector2(690, 670)
	var initial := _dialogue(modal, kind)
	for footprint in _control_footprint_points(kind):
		var partner: Vector2 = (
			outside if DIALOGUE_BOX_RECT.has_point(footprint) else inside
		)
		_pair(registry, partner, footprint, touch)
		_expect(_dialogue(modal, kind) == initial, "%s drag into %s must not advance" % [kind, footprint])
		_pair(registry, footprint, partner, touch)
		_expect(_dialogue(modal, kind) == initial, "%s drag from %s must not advance" % [kind, footprint])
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
	_release(registry)


func _make(kind: String) -> Registry:
	var flow := ReadyFlow.new()
	var modal := Modal.new()
	var modal_kind := _modal_kind(kind)
	modal.open("fb23-pointer", modal_kind, {}, [])
	match kind:
		"scripted_event":
			modal.configure_scripted_event_presentation({"speaker": "NPC", "intro_lines": ["첫 번째 대사", "두 번째 대사"]})
		"scripted_event_final":
			modal.configure_scripted_event_presentation({"speaker": "NPC", "intro_lines": ["첫 번째 대사", "두 번째 대사"], "phase_id": "__final__"})
		"taiji_elder":
			modal.configure_taiji_elder_presentation({"dialogue_lines": ["첫 번째 대사", "두 번째 대사"], "source_id": "item_luck", "target_id": "angel_blessing"})
		"rest":
			modal.configure_campfire_presentation()
			modal.ignite_campfire()
	flow.set("_active", true)
	flow.set("_phase", Flow.PHASE_NODE_MODAL)
	flow.set("_node_modal_kind", modal_kind)
	flow.set("_node_modal_state", modal)
	var registry := Registry.new()
	registry.flow = flow
	registry.modal = modal
	return registry


func _release(registry: Registry) -> void:
	var flow: Object = registry.flow
	if flow != null:
		flow.set("_node_modal_state", null)
	registry.flow = null
	registry.modal = null


# Footprints of the decision-phase controls (option buttons, exchange cards,
# rest choices) measured in the base 760x750 view.
func _control_footprint_points(kind: String) -> Array[Vector2]:
	match kind:
		"scripted_event":
			# OPTION_LEFT_RECT / OPTION_RIGHT_RECT centres: mid-screen, well
			# above the dialogue box, so nothing is drawn there during dialogue.
			return [Vector2(384, 373), Vector2(608, 373)]
		"scripted_event_final":
			return [Vector2(496, 269), Vector2(384, 557), Vector2(608, 557)]
		"taiji_elder":
			return [Vector2(220, 350), Vector2(540, 350), Vector2(256, 614), Vector2(504, 614)]
	return [Vector2(380, 484), Vector2(380, 548), Vector2(380, 612)]


func _modal_kind(kind: String) -> String:
	return "scripted_event" if kind.begins_with("scripted_event") else kind


# Intro is only the first dialogue phase. The reply and result phases reuse the
# same typewriter through begin_action_result(), so their control footprints
# must stay clickable too.
func _verify_scripted_event_reply_and_result(touch: bool) -> void:
	var registry := _make("scripted_event")
	var modal: Object = registry.modal
	var outside := Vector2(30, 300)
	var footprints := _control_footprint_points("scripted_event")
	_expect(
		_complete_dialogue(registry, outside, touch, "scripted_event"),
		"scripted_event intro must complete before the decision phase"
	)
	_expect(
		bool(modal.is_scripted_event_decision_phase()),
		"scripted_event must reach the decision phase after the intro"
	)
	for phase_name in ["reply", "result"]:
		var snapshot := {"speaker": "NPC"}
		if phase_name == "result":
			snapshot["completed"] = true
		_expect(
			bool(modal.begin_scripted_event_action_result(
				{"accepted": true, "presentation_lines": ["첫 번째 대사", "두 번째 대사"]},
				snapshot
			))
			and bool(modal.is_scripted_event_dialogue_phase()),
			"scripted_event %s lines must open a dialogue phase" % phase_name
		)
		for footprint in footprints:
			var before := _dialogue(modal, "scripted_event")
			_pair(registry, footprint, footprint, touch)
			var after := _dialogue(modal, "scripted_event")
			_expect(
				int(after.get("visible_character_count", -1))
				> int(before.get("visible_character_count", -1))
				or int(after.get("line_index", -1)) > int(before.get("line_index", -1)),
				"scripted_event %s click on control footprint %s must advance" % [
					phase_name,
					footprint
				]
			)
			_control_footprint_checks += 1
		_expect(
			_complete_dialogue(registry, outside, touch, "scripted_event"),
			"scripted_event %s must complete through background clicks" % phase_name
		)
		_phase_checks += 1
	_release(registry)


func _complete_dialogue(
	registry: Registry,
	point: Vector2,
	touch: bool,
	kind: String
) -> bool:
	for _index in range(12):
		if _dialogue(registry.modal, kind).is_empty():
			return true
		_pair(registry, point, point, touch)
	return _dialogue(registry.modal, kind).is_empty()


func _dialogue(modal: Object, kind: String) -> Dictionary:
	var key: String = {"scripted_event": "scripted_event_presentation", "taiji_elder": "taiji_elder_presentation", "rest": "campfire_presentation"}[_modal_kind(kind)]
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
