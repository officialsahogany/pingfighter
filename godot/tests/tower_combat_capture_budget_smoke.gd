extends SceneTree

const Budget := preload("res://scripts/tower_ascent/tower_combat_capture_budget.gd")
const Fingerprint := preload("res://scripts/tower_ascent/tower_combat_fingerprint_budget.gd")
const Checkpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")
var _checks := 0
var _failures: Array[String] = []


func _initialize() -> void:
	call_deferred("_run")


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition: _failures.append(label)


func _run() -> void:
	var typed: Array[Dictionary] = [{"value": [1, 2, {"flag": true}]}]
	var source := {"nested": typed, "packed": PackedInt32Array([1, 2]), "position": Vector2(3, 4)}
	var expected := source.duplicate(true)
	var typed_dict: Dictionary[String, int] = {"one": 1, "two": 2}
	for base: Dictionary in [{}, source, {"typed": typed_dict, "nested": [null, -4, 5.25, true, "한글", Vector2(1, 2)], "combat_checkpoint": {"ignored": 1}}]:
		var fingerprint := Fingerprint.new()
		fingerprint.begin(base)
		var hash_steps := 0
		while not fingerprint.advance(0): hash_steps += 1
		_expect(not fingerprint.failed and fingerprint.digest == Checkpoint.fingerprint(base), "budget fingerprint matches v1 native bytes including typed containers")
		_expect(hash_steps > 0, "fingerprint yields at an expired deadline")
	var cursor := Budget.new()
	cursor.begin(source)
	_expect(cursor.take_snapshot().is_empty(), "partial image cannot be admitted")
	var steps := 0
	while not cursor.advance(0): steps += 1
	_expect(steps > 1 and cursor.is_complete(), "expired budget yields between traversal entries")
	var saved := cursor.take_snapshot()
	_expect(saved == expected, "budgeted image equals native deep copy")
	_expect(saved.nested.get_typed_builtin() == TYPE_DICTIONARY, "typed array retained")
	source.nested[0].value[2].flag = false
	source.packed[0] = 9
	_expect(saved.nested[0].value[2].flag == true and saved.packed[0] == 1, "completed image does not alias mutable source")
	_expect(cursor.take_snapshot().is_empty(), "ownership transfer is single use")
	var object := RefCounted.new()
	for invalid: Dictionary in [{"value": object}, {"value": [object]}, {"value": Callable(self, "_run")}]:
		cursor.begin(invalid)
		while not cursor.advance(0): pass
		_expect(cursor.failed and cursor.take_snapshot().is_empty(), "live reference rejected")
	var deep := {}
	var tail := deep
	for index in range(66):
		tail.child = {}
		tail = tail.child
	cursor.begin(deep)
	while not cursor.advance(0): pass
	_expect(cursor.failed, "depth limit rejects cyclic or overdeep image")
	var large := {"history": []}
	for index in range(12000): large.history.append({"id": index, "data": [index, "entry"]})
	cursor.begin(large)
	var slices := 0
	var worst_usec := 0
	while not cursor.is_complete() and not cursor.failed:
		var started := Time.get_ticks_usec()
		cursor.advance(started + Budget.FRAME_BUDGET_USEC)
		worst_usec = maxi(worst_usec, Time.get_ticks_usec() - started)
		slices += 1
	_expect(slices > 1 and cursor.take_snapshot() == large, "large image spreads across budgeted slices without dropping data")
	var large_hash := Fingerprint.new()
	large_hash.begin(large)
	var hash_slices := 0
	while not large_hash.advance(Time.get_ticks_usec() + Budget.FRAME_BUDGET_USEC): hash_slices += 1
	_expect(hash_slices > 1 and large_hash.digest == Checkpoint.fingerprint(large), "large fingerprint spans slices without changing the on-disk digest")
	print("COMBAT_CAPTURE_BUDGET_DIAGNOSTIC slices=%d worst_usec=%d performance_accepted=false" % [slices, worst_usec])
	print("COMBAT_CAPTURE_BUDGET_CHECKS assertions=%d failures=%s" % [_checks, JSON.stringify(_failures)])
	print("COMBAT_CAPTURE_BUDGET_DONE failures=%d" % _failures.size())
	if _failures.is_empty(): print("tower_combat_capture_budget_smoke: ok")
	quit(0 if _failures.is_empty() else 1)
