extends SceneTree

const PerkFusionModalInput := preload("res://scripts/characters/perk_fusion_modal_input.gd")
const PerkFusionModalLayout := preload("res://scripts/characters/perk_fusion_modal_layout.gd")

var _failures: Array[String] = []


func _init() -> void:
	var helper := PerkFusionModalInput.new()
	var layout_helper := PerkFusionModalLayout.new()
	var snapshot := {
		"phase": "materials",
		"candidate_ids": ["a", "b", "c"],
		"selected_source_ids": ["a", "b"],
		"highlight_index": 0,
	}
	var view_size := Vector2(760.0, 750.0)
	var layout: Dictionary = layout_helper.build_layout(snapshot, view_size)
	var candidate_rects: Array = layout.get("candidate_rects", []) as Array

	var motion := InputEventMouseMotion.new()
	motion.position = (candidate_rects[1] as Rect2).get_center()
	var hover_resolution := helper.resolve(motion, snapshot, view_size)
	var hover_visual: Dictionary = hover_resolution.get("pointer_visual_state", {}) as Dictionary
	_expect(
		int(hover_resolution.get("highlight_index", -1)) == 1
		and not bool(hover_resolution.get("navigation_focus_active", true))
		and int(hover_visual.get("hover_candidate_index", -1)) == 1
		and int(hover_visual.get("pressed_candidate_index", -1)) == -1,
		"mouse motion should expose a true unpressed material hover"
	)

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (candidate_rects[2] as Rect2).get_center()
	var candidate_down := helper.resolve(click, snapshot, view_size)
	var candidate_down_visual: Dictionary = candidate_down.get("pointer_visual_state", {}) as Dictionary
	_expect(
		not candidate_down.has("select_index")
		and int(candidate_down_visual.get("hover_candidate_index", -1)) == 2
		and int(candidate_down_visual.get("pressed_candidate_index", -1)) == 2,
		"material mouse-down should only arm and expose its pressed visual"
	)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	release.position = click.position
	var candidate_up := helper.resolve(release, snapshot, view_size)
	var candidate_up_visual: Dictionary = candidate_up.get("pointer_visual_state", {}) as Dictionary
	_expect(
		int(candidate_up.get("select_index", -1)) == 2
		and int(candidate_up_visual.get("hover_candidate_index", -1)) == 2
		and int(candidate_up_visual.get("pressed_candidate_index", 99)) == -1,
		"same-card material mouse-up should select once and clear press"
	)
	click.position = (candidate_rects[1] as Rect2).get_center()
	helper.resolve(click, snapshot, view_size)
	motion.position = Vector2(-20.0, -20.0)
	helper.resolve(motion, snapshot, view_size)
	release.position = motion.position
	_expect(
		not helper.resolve(release, snapshot, view_size).has("select_index"),
		"dragging out of an armed material card must not select it"
	)
	motion.position = Vector2(-20.0, -20.0)
	var material_hover_out := helper.resolve(motion, snapshot, view_size)
	var material_hover_out_visual: Dictionary = material_hover_out.get(
		"pointer_visual_state",
		{}
	) as Dictionary
	_expect(
		int(material_hover_out_visual.get("hover_candidate_index", 99)) == -1
		and int(material_hover_out_visual.get("pressed_candidate_index", 99)) == -1,
		"moving outside material cards must clear the actual pointer hover"
	)

	var confirm_snapshot := snapshot.duplicate(true)
	confirm_snapshot["phase"] = "confirm"
	confirm_snapshot["outcome_hover_index"] = -1
	var confirm_layout := layout_helper.build_layout(confirm_snapshot, view_size)
	var medallion_rects: Array = confirm_layout.get("outcome_medallion_rects", []) as Array
	var probability_rect: Rect2 = confirm_layout.get("probability_rect", Rect2())
	_expect(medallion_rects.size() == 5, "confirm layout must expose five outcome medallion hit rects")
	for medallion_index in range(medallion_rects.size()):
		var medallion_rect: Rect2 = medallion_rects[medallion_index]
		_expect(
			probability_rect.encloses(medallion_rect),
			"outcome medallion hit rect must stay inside the probability band"
		)
		motion.position = medallion_rect.get_center()
		var hover_action := helper.resolve(motion, confirm_snapshot, view_size)
		_expect(
			int(hover_action.get("outcome_hover_index", -1)) == medallion_index,
			"confirm motion must resolve outcome medallion %d" % medallion_index
		)
		click.position = medallion_rect.get_center()
		var medallion_click := helper.resolve(click, confirm_snapshot, view_size)
		_expect(
			int(medallion_click.get("outcome_hover_index", -1)) == medallion_index
			and not bool(medallion_click.get("confirm", false))
			and not medallion_click.has("select_index"),
			"outcome medallion click must update hover without committing"
		)
	motion.position = Vector2(-20.0, -20.0)
	_expect(
		int(helper.resolve(motion, confirm_snapshot, view_size).get("outcome_hover_index", 99)) == -1,
		"confirm motion outside all medallions must clear outcome hover"
	)
	for later_phase in ["confirm", "animation", "reveal"]:
		var later_snapshot := snapshot.duplicate(true)
		later_snapshot["phase"] = later_phase
		var later_action := helper.resolve(click, later_snapshot, view_size)
		_expect(
			int(later_action.get("select_index", -1)) < 0,
			"%s phase must not expose stale material cells as click targets" % later_phase
		)
		_expect(
			bool(later_action.get("confirm", false)) == (later_phase == "reveal"),
			"only reveal-phase left press may share the normal confirm/finish route"
		)
		if later_phase != "confirm":
			motion.position = (medallion_rects[0] as Rect2).get_center()
			_expect(
				int(helper.resolve(motion, later_snapshot, view_size).get("outcome_hover_index", 99)) == -1,
				"%s phase must not expose confirm outcome hit rects" % later_phase
			)
	click.position = (layout.get("confirm_rect", Rect2()) as Rect2).get_center()
	var confirm_down := helper.resolve(click, snapshot, view_size)
	var confirm_down_visual: Dictionary = confirm_down.get("pointer_visual_state", {}) as Dictionary
	_expect(
		not bool(confirm_down.get("confirm", false))
		and str(confirm_down_visual.get("hover_action", "")) == "confirm"
		and str(confirm_down_visual.get("pressed_action", "")) == "confirm",
		"material Confirm mouse-down must paint press without activating"
	)
	release.position = click.position
	var confirm_up := helper.resolve(release, snapshot, view_size)
	_expect(
		bool(confirm_up.get("confirm", false))
		and str((confirm_up.get("pointer_visual_state", {}) as Dictionary).get("pressed_action", "x")).is_empty(),
		"material Confirm must activate once on matching mouse-up"
	)
	click.position = (layout.get("back_rect", Rect2()) as Rect2).get_center()
	var back_down := helper.resolve(click, snapshot, view_size)
	_expect(
		not bool(back_down.get("cancel", false))
		and str((back_down.get("pointer_visual_state", {}) as Dictionary).get("pressed_action", "")) == "back",
		"material Back mouse-down must paint press without activating"
	)
	motion.position = Vector2(-20.0, -20.0)
	var dragged_out := helper.resolve(motion, snapshot, view_size)
	_expect(
		str((dragged_out.get("pointer_visual_state", {}) as Dictionary).get("pressed_action", "x")).is_empty(),
		"dragging outside a pressed button must clear its visible press"
	)
	release.position = motion.position
	_expect(
		not bool(helper.resolve(release, snapshot, view_size).get("cancel", false)),
		"releasing outside the pressed Back button must not activate it"
	)
	click.position = (layout.get("back_rect", Rect2()) as Rect2).get_center()
	helper.resolve(click, snapshot, view_size)
	release.position = click.position
	_expect(
		bool(helper.resolve(release, snapshot, view_size).get("cancel", false)),
		"material Back must activate once on matching mouse-up"
	)

	for action_name in ["back", "confirm"]:
		var action_rect: Rect2 = confirm_layout.get("%s_rect" % action_name, Rect2()) as Rect2
		click.position = action_rect.get_center()
		var confirm_phase_down := helper.resolve(click, confirm_snapshot, view_size)
		_expect(
			str((confirm_phase_down.get("pointer_visual_state", {}) as Dictionary).get("pressed_action", "")) == action_name
			and not bool(confirm_phase_down.get("cancel", false))
			and not bool(confirm_phase_down.get("confirm", false)),
			"confirm-phase %s mouse-down must expose press only" % action_name
		)
		release.position = click.position
		var confirm_phase_up := helper.resolve(release, confirm_snapshot, view_size)
		_expect(
			bool(confirm_phase_up.get("cancel" if action_name == "back" else "confirm", false)),
			"confirm-phase %s must activate on matching mouse-up" % action_name
		)

	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_RIGHT
	var key_move := helper.resolve(key, snapshot, view_size)
	var key_pointer: Dictionary = key_move.get("pointer_visual_state", {}) as Dictionary
	_expect(
		int(key_move.get("move", 0)) == 1
		and bool(key_move.get("navigation_focus_active", false))
		and int(key_pointer.get("hover_candidate_index", 99)) == -1
		and str(key_pointer.get("pressed_action", "x")).is_empty(),
		"right key should clear stale pointer visuals and restore navigation focus"
	)
	key.keycode = KEY_ENTER
	_expect(bool(helper.resolve(key, snapshot, view_size).get("confirm", false)), "enter should confirm")
	key.keycode = KEY_SPACE
	_expect(
		bool(helper.resolve(key, snapshot, view_size).get("toggle_highlighted", false)),
		"Space must still request deselection when two materials are selected"
	)
	key.keycode = KEY_ESCAPE
	_expect(bool(helper.resolve(key, snapshot, view_size).get("cancel", false)), "escape should cancel")
	var selection_snapshot := snapshot.duplicate(true)
	selection_snapshot["selected_source_ids"] = []
	key.keycode = KEY_SPACE
	_expect(
		bool(helper.resolve(key, selection_snapshot, view_size).get(
			"toggle_highlighted",
			false
		)),
		"materials Space must request selection of the navigation-highlighted card"
	)
	_expect(
		bool(helper.resolve(_gamepad_confirm(), selection_snapshot, view_size).get(
			"toggle_highlighted",
			false
		)),
		"materials gamepad confirm must request selection of the highlighted card"
	)
	_expect(
		bool(helper.resolve(_gamepad_confirm(), snapshot, view_size).get(
			"toggle_highlighted",
			false
		)),
		"gamepad face-confirm must still request deselection at two materials"
	)

	helper.suppress_confirm_until_release()
	var held_rt := helper.resolve(_rt_axis(0.60), snapshot, view_size)
	_expect(
		not bool(held_rt.get("confirm", false))
		and bool(held_rt.get("navigation_focus_active", false))
		and int((held_rt.get("pointer_visual_state", {}) as Dictionary).get(
			"hover_candidate_index",
			99
		)) == -1,
		"held RT from the parent modal should clear pointer visuals without entering fusion"
	)
	helper.resolve(_rt_axis(0.10), snapshot, view_size)
	_expect(bool(helper.resolve(_rt_axis(0.60), snapshot, view_size).get("confirm", false)), "released then pressed RT should emit one confirm edge")
	_expect(not bool(helper.resolve(_rt_axis(0.80), snapshot, view_size).get("confirm", false)), "held RT must not emit a second confirm at a higher axis sample")
	_expect(not bool(helper.resolve(_rt_axis(1.00), snapshot, view_size).get("confirm", false)), "held RT must stay latched until full release")

	if _failures.is_empty():
		print("perk_fusion_modal_input_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
		quit(1)


func _rt_axis(value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = JOY_AXIS_TRIGGER_RIGHT
	event.axis_value = value
	return event


func _gamepad_confirm() -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
