extends SceneTree

const ScoreboardUpdateDriver := preload("res://scripts/core/battle_scene_scoreboard_update_driver.gd")
const BattleSceneUpdateDriver := preload("res://scripts/core/battle_scene_update_driver.gd")

var _failures: Array[String] = []
var _overlay_update_count := 0
var _overlay_redraw_count := 0
var _last_overlay_delta := 0.0
var _scoreboard_result_count := 0
var _last_scoreboard_result := 0


class FakeOwner:
	extends RefCounted

	var redraw_count := 0

	func queue_redraw() -> void:
		redraw_count += 1


class FakeScoreboardState:
	extends RefCounted

	var active := false
	var sparkle_timer := 0.0
	var last_sparkle_delta := 0.0
	var update_count := 0
	var last_update_delta := 0.0
	var update_result := 0

	func is_active() -> bool:
		return active

	func update_scoreboard(delta: float) -> int:
		update_count += 1
		last_update_delta = delta
		if update_result != 0:
			active = false
		return update_result

	func get_top_mini_score_sparkle_timer() -> float:
		return sparkle_timer

	func update_top_mini_sparkle(delta: float) -> void:
		last_sparkle_delta = delta
		sparkle_timer = max(0.0, sparkle_timer - delta)


class FakeMatchScoreState:
	extends RefCounted

	var deuce_mode := false

	func get_snapshot() -> Dictionary:
		return {"deuce_mode": deuce_mode}


class FakeRegistry:
	extends RefCounted

	var scoreboard_state: Object
	var match_score_state: Object
	var scoreboard_driver: Object = null
	var perf_logger: Object = null

	func _init(scoreboard: Object, match_score: Object) -> void:
		scoreboard_state = scoreboard
		match_score_state = match_score

	func get_instance(key: String) -> Object:
		match key:
			"battle_scene_scoreboard_update_driver":
				return scoreboard_driver
			"battle_perf_logger":
				return perf_logger
			"scoreboard_state":
				return scoreboard_state
			"match_score_state":
				return match_score_state
			_:
				return null


class FakePerfLogger:
	extends RefCounted

	var labels: Array[String] = []
	var _next_start := 100

	func begin_sample() -> int:
		_next_start += 1
		return _next_start

	func finish_sample(label: String, _start_usec: int) -> void:
		labels.append(label)

	func has_label(label: String) -> bool:
		return labels.has(label)


func _init() -> void:
	var driver: Object = ScoreboardUpdateDriver.new()
	var owner := FakeOwner.new()
	var scoreboard := FakeScoreboardState.new()
	var match_score := FakeMatchScoreState.new()
	var registry := FakeRegistry.new(scoreboard, match_score)

	scoreboard.active = true
	driver.update_scoreboard_overlay(owner, registry, 0.125, {
		"update_scoreboard": Callable(self, "_record_overlay_update"),
		"handle_scoreboard_update_result": Callable(self, "_record_scoreboard_result"),
		"queue_redraw": Callable(self, "_record_overlay_redraw"),
	})
	_expect(_overlay_update_count == 0, "active scoreboard overlay should use direct state update when available")
	_expect(scoreboard.update_count == 1, "active scoreboard overlay should tick state once")
	_expect(abs(scoreboard.last_update_delta - 0.125) <= 0.001, "overlay driver should forward delta to scoreboard state")
	_expect(_overlay_redraw_count == 1, "active scoreboard overlay should request redraw callback")

	scoreboard.active = false
	driver.update_scoreboard_overlay(owner, registry, 0.25, {
		"update_scoreboard": Callable(self, "_record_overlay_update"),
		"queue_redraw": Callable(self, "_record_overlay_redraw"),
	})
	_expect(_overlay_update_count == 0, "inactive scoreboard overlay should not use legacy callback")
	_expect(_overlay_redraw_count == 1, "inactive scoreboard overlay should not redraw")

	scoreboard.active = true
	scoreboard.update_result = 2
	var perf_logger := FakePerfLogger.new()
	driver.update_scoreboard_overlay(owner, registry, 0.25, {
		"update_scoreboard": Callable(self, "_record_overlay_update"),
		"handle_scoreboard_update_result": Callable(self, "_record_scoreboard_result"),
		"queue_redraw": Callable(self, "_record_overlay_redraw"),
	}, perf_logger)
	_expect(_scoreboard_result_count == 0, "scoreboard completion should defer result callback out of idle process")
	_expect(_overlay_redraw_count == 2, "scoreboard completion should redraw the final overlay frame")
	_expect(perf_logger.has_label("process.scoreboard_overlay.active_check"), "overlay driver should profile active checks")
	_expect(perf_logger.has_label("process.scoreboard_overlay.state_update"), "overlay driver should profile scoreboard state updates")
	_expect(perf_logger.has_label("process.scoreboard_overlay.result_defer"), "overlay driver should profile result deferral separately")
	_expect(perf_logger.has_label("process.scoreboard_overlay.queue_redraw"), "overlay driver should profile redraw callbacks")
	_expect(driver.has_pending_scoreboard_result(), "scoreboard completion should leave a pending physics result")
	_expect(driver.dispatch_pending_scoreboard_result({
		"handle_scoreboard_update_result": Callable(self, "_record_scoreboard_result"),
	}, perf_logger), "pending scoreboard result should dispatch during physics update")
	_expect(_scoreboard_result_count == 1, "pending scoreboard result should dispatch once")
	_expect(_last_scoreboard_result == 2, "pending scoreboard result should forward result code")
	_expect(not driver.has_pending_scoreboard_result(), "pending scoreboard result should clear after dispatch")
	_expect(not driver.dispatch_pending_scoreboard_result({
		"handle_scoreboard_update_result": Callable(self, "_record_scoreboard_result"),
	}, perf_logger), "empty pending scoreboard result should be a no-op")
	_expect(perf_logger.has_label("physics.scoreboard_overlay.result_callback"), "physics dispatch should profile result callbacks separately")

	scoreboard.sparkle_timer = 0.5
	driver.update_scoreboard_visuals(owner, registry, 0.1)
	_expect(abs(scoreboard.last_sparkle_delta - 0.1) <= 0.001, "top mini sparkle should tick during idle visuals")
	_expect(owner.redraw_count == 1, "top mini sparkle should queue owner redraw")

	match_score.deuce_mode = true
	driver.update_scoreboard_visuals(owner, registry, 0.1)
	_expect(owner.redraw_count == 2, "deuce top mini mode should keep owner redraws alive")
	_verify_parent_dispatch_equivalence()

	if _failures.is_empty():
		print("scoreboard_update_driver_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_parent_dispatch_equivalence() -> void:
	var variable := "STUTTER_F_SCOREBOARD_REFLECTION_REVERSE"
	var had_variable := OS.has_environment(variable)
	var previous := OS.get_environment(variable)
	var receipts: Array[Dictionary] = []
	for reverse in [false, true]:
		OS.set_environment(variable, "1" if reverse else "0")
		var parent := BattleSceneUpdateDriver.new()
		var child := ScoreboardUpdateDriver.new()
		var owner := FakeOwner.new()
		var scoreboard := FakeScoreboardState.new()
		var registry := FakeRegistry.new(scoreboard, FakeMatchScoreState.new())
		registry.scoreboard_driver = child
		var logger := FakePerfLogger.new()
		registry.perf_logger = logger
		seed(130806)
		scoreboard.active = true
		parent.update_scoreboard_overlay(owner, registry, 0.125)
		parent.update_scoreboard_overlay(owner, registry, 0.0625)
		scoreboard.active = false
		parent.update_scoreboard_overlay(owner, registry, 0.25)
		scoreboard.active = true
		scoreboard.update_result = 2
		parent.update_scoreboard_overlay(owner, registry, 0.5)
		var dispatched: Array[int] = []
		var dispatch_ok := child.dispatch_pending_scoreboard_result({
			"handle_scoreboard_update_result": func(value: int) -> void: dispatched.append(value)
		}, logger)
		receipts.append({"updates": scoreboard.update_count, "last_delta": scoreboard.last_update_delta,
			"redraws": owner.redraw_count, "pending": child.has_pending_scoreboard_result(),
			"dispatch_ok": dispatch_ok, "dispatched": dispatched, "labels": logger.labels.duplicate(),
			"next_rng": randi()})
		# The optional benchmark measures the real parent -> child inactive route.
		if OS.get_environment("STUTTER_F_SCOREBOARD_DISPATCH_DIAGNOSTIC") == "1":
			registry.perf_logger = null
			var start_usec := Time.get_ticks_usec()
			for _call_index in range(2000):
				parent.update_scoreboard_overlay(owner, registry, 1.0 / 72.0)
			print("[F-scoreboard-dispatch] reverse=%s calls=2000 total_usec=%d" % [reverse, Time.get_ticks_usec() - start_usec])
		registry.scoreboard_driver = null
	if had_variable:
		OS.set_environment(variable, previous)
	else:
		OS.unset_environment(variable)
	_expect(receipts[0] == receipts[1], "direct and reflection dispatch must preserve full update/redraw/result/logger/RNG receipts")
	_expect(receipts[0]["updates"] == 3 and receipts[0]["redraws"] == 3,
		"parent route must tick active frames exactly once and leave inactive frames unchanged")
	_expect(receipts[0]["dispatched"] == [2] and not receipts[0]["pending"],
		"parent route must retain one deferred completion through the child owner")


func _record_overlay_update(delta: float) -> void:
	_overlay_update_count += 1
	_last_overlay_delta = delta


func _record_overlay_redraw() -> void:
	_overlay_redraw_count += 1


func _record_scoreboard_result(update_result: int) -> void:
	_scoreboard_result_count += 1
	_last_scoreboard_result = update_result


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
