extends SceneTree

const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const HorizontalTimerGaugeStack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")


func _init() -> void:
	_expect(HorizontalTimerGaugeStack.get_timer_bar_position(0, 760) == Vector2(594, 722), "760 anchor unchanged")
	for row in [0, 2, 4, 6]:
		var position := HorizontalTimerGaugeStack.get_timer_bar_position(row, 1334)
		_expect(is_equal_approx(position.x, 978.3726806640625), "wide stack clears the painted dash atlas and timer ornament")
		_expect(position.y == 722 - row * 18, "wide stack y unchanged")
	var registry: Object = GameplayModuleRegistry.new()
	var registry_stack: Object = registry.get_instance("horizontal_timer_gauge_stack")
	_expect(registry_stack != null, "horizontal timer gauge stack should load from the HUD catalog")
	_expect(registry_stack.has_method("claim"), "horizontal timer gauge stack should expose claim()")
	_expect(registry_stack.has_method("claim_rows"), "horizontal timer gauge stack should expose multi-row reservations")

	var stack: Object = HorizontalTimerGaugeStack.new()
	_expect(int(stack.claim("long_boost", true)) == 0, "first active timer should own the bottom row")

	stack.begin_frame()
	_expect(int(stack.claim("recovery_boost", true)) == 1, "newer recovery timer should stack above an already-active item timer")
	_expect(int(stack.claim("long_boost", true)) == 0, "older item timer should keep the bottom row even if drawn later")
	stack.end_frame()
	_expect(_order_string(stack) == "long_boost,recovery_boost", "shared stack should preserve activation order")

	stack.begin_frame()
	_expect(int(stack.claim("recovery_boost", true)) == 1, "stale lower rows should be stable during the current draw frame")
	stack.end_frame()
	_expect(int(stack.get_index("recovery_boost")) == 0, "deactivated lower timers should compact the stack after the draw frame")

	stack.begin_frame()
	_expect(int(stack.claim("recovery_boost", true)) == 0, "remaining timer should draw on the bottom row after compaction")
	_expect(int(stack.claim("long_boost", true)) == 1, "new item timer should draw above the older recovery timer")
	stack.end_frame()
	_expect(_order_string(stack) == "recovery_boost,long_boost", "reactivated item should be appended as the newest row")

	stack.deactivate("recovery_boost")
	_expect(int(stack.get_index("long_boost")) == 0, "manual deactivation should compact remaining rows immediately")

	var reserved_stack: Object = HorizontalTimerGaugeStack.new()
	reserved_stack.begin_frame()
	_expect(int(reserved_stack.claim_rows("magnet_field", true, 2)) == 0, "first duration gauge should reserve rows zero and one")
	_expect(int(reserved_stack.claim_rows("holy_barrier", true, 2)) == 2, "second duration gauge should begin after the first two-row reservation")
	_expect(int(reserved_stack.claim("recovery_boost", true)) == 4, "one-row consumers should begin after both duration reservations")
	reserved_stack.end_frame()
	_expect(int(reserved_stack.get_index("magnet_field")) == 0, "first duration reservation should retain its row index")
	_expect(int(reserved_stack.get_index("holy_barrier")) == 2, "second duration reservation should retain its nonoverlapping row index")
	_expect(int(reserved_stack.get_index("recovery_boost")) == 4, "following one-row timer should retain the fifth row")

	reserved_stack.begin_frame()
	_expect(int(reserved_stack.claim_rows("holy_barrier", true, 2)) == 2, "stale preceding reservations should remain stable during the open frame")
	reserved_stack.end_frame()
	_expect(int(reserved_stack.get_index("holy_barrier")) == 0, "expired two-row reservations should compact only after end_frame")

	var one_two_one: Object = HorizontalTimerGaugeStack.new()
	one_two_one.begin_frame()
	_expect(int(one_two_one.claim_rows("lower_one", true, 1)) == 0, "[1,2,1] lower one-row gauge should start at zero")
	_expect(int(one_two_one.claim_rows("middle_two", true, 2)) == 2, "[1,2,1] middle two-row gauge should clear its lower neighbor")
	_expect(int(one_two_one.claim_rows("upper_one", true, 1)) == 4, "[1,2,1] upper one-row gauge should clear the middle chrome")
	one_two_one.end_frame()

	var two_one_two: Object = HorizontalTimerGaugeStack.new()
	two_one_two.begin_frame()
	_expect(int(two_one_two.claim_rows("lower_two", true, 2)) == 0, "[2,1,2] lower two-row gauge should start at zero")
	_expect(int(two_one_two.claim_rows("middle_one", true, 1)) == 2, "[2,1,2] middle one-row gauge should clear the lower chrome")
	_expect(int(two_one_two.claim_rows("upper_two", true, 2)) == 4, "[2,1,2] upper two-row gauge should clear its lower neighbor")
	two_one_two.end_frame()

	print("horizontal_timer_gauge_stack_smoke: ok")
	quit(0)


func _order_string(stack: Object) -> String:
	var order: Array = stack.get_active_order()
	var parts := PackedStringArray()
	for value in order:
		parts.append(str(value))
	return ",".join(parts)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
