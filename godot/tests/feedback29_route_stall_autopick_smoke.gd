extends SceneTree

# 피드백29-6 (2026-09-18): 노드 경로 선택 공이 바람에 밀려 옆 벽에 붙은 채 바닥 → 위 되감기를 되풀이하면(실플레이: 오른쪽
# 벽 무한 낙하) 표적에 닿을 길이 없다. 벽에 붙은 채 되감기 3번이면 노드 하나를 자동 선택한다.
#  - 픽커: 흐름의 게임플레이 RNG 스트림(바람·픽업 굴림과 같은 시드/상태)을 한 번 전진시켜 고른다. 픽스처(픽커 없음)는 첫 표적.
#  - 벽에서 떨어진 채 되감기만 되풀이하는 공(플레이어가 패들로 받을 수 있는 경우)은 자동 선택 대상이 아니다.
#  - 패들 타격·표적 명중·새 선공은 계수를 0 으로 되돌린다.
const Runtime := preload("res://scripts/tower_ascent/tower_ascent_route_serve_runtime.gd")
const WindPolicy := preload("res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const FLOW_PATH := "res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd"

const DELTA := 1.0 / 60.0
const MAX_FRAMES := 2400

var _failures: Array[String] = []
var _no_pickups: Array[Dictionary] = []


class PickerSpy:
	extends RefCounted
	var calls: Array = []
	var answer := ""

	func pick(target_ids: Array) -> String:
		calls.append(target_ids.duplicate())
		return answer


func _init() -> void:
	_wall_hug_auto_picks_first_target()
	_wall_hug_uses_the_flow_picker()
	_free_vertical_loop_never_auto_picks()
	_counter_resets_on_serve()
	_roll_is_gameplay_rng()
	_flow_wiring()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback29_route_stall_autopick_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _targets() -> Array[Dictionary]:
	return [
		{"id": "node_left", "position": Vector2(200.0, 190.0), "hit_radius": 49.0},
		{"id": "node_mid", "position": Vector2(420.0, 190.0), "hit_radius": 49.0},
	]


# 오른쪽 벽에 붙어 위로 쏜 공 + 오른쪽 강풍: 벽에 붙은 채 되감기를 되풀이한다.
func _glue_to_right_wall(runtime: Object) -> void:
	var width: float = PlayfieldWidthPolicy.get_width(null)
	runtime.debug_serve_toward(Vector2(width * 0.5, -60.0))
	var radius: float = runtime._ball_radius()
	runtime._fixture_ball_position = Vector2(width - radius - 1.0, 600.0)
	runtime._fixture_ball_velocity = Vector2(0.0, -Runtime.DEBUG_SERVE_SPEED_PER_FRAME)


func _fly(runtime: Object, targets: Array[Dictionary], frames: int) -> Dictionary:
	var wraps_seen := 0
	var last_count := 0
	for frame in range(frames):
		var result: Dictionary = runtime.update(DELTA, targets, _no_pickups)
		var count: int = runtime.get_stall_wrap_count()
		if count > last_count:
			wraps_seen += 1
		last_count = count
		if str(result.get("status", "")) != Runtime.STATUS_FLIGHT:
			result["frames"] = frame + 1
			result["wraps_seen"] = wraps_seen
			return result
	return {"status": Runtime.STATUS_FLIGHT, "frames": frames, "wraps_seen": wraps_seen}


func _wall_hug_auto_picks_first_target() -> void:
	var runtime: Object = Runtime.new()
	var wind: Dictionary = WindPolicy.build_model(WindPolicy.DIRECTION_RIGHT, WindPolicy.STRENGTH_MAX)
	_expect(bool(runtime.begin(null, null, wind).get("accepted", false)), "fixture route begins")
	_glue_to_right_wall(runtime)
	var outcome: Dictionary = _fly(runtime, _targets(), MAX_FRAMES)
	_expect(str(outcome.get("status", "")) == Runtime.STATUS_HIT and bool(outcome.get("auto_selected", false)), "wall-glued selector ball auto-selects a node (%s)" % str(outcome))
	_expect(str(outcome.get("target_id", "")) == "node_left", "without a picker the first target is chosen (%s)" % str(outcome.get("target_id", "")))
	# 계수는 한계에 닿는 되감기에서 곧바로 0 으로 비워지므로 밖에서는 (한계 - 1)번의 증가만 보인다.
	_expect(int(outcome.get("wraps_seen", 0)) == Runtime.STALL_WRAP_LIMIT - 1, "auto-select fires on the %dth wall-hugging bottom wrap (%d increments seen)" % [Runtime.STALL_WRAP_LIMIT, int(outcome.get("wraps_seen", 0))])
	_expect(int(outcome.get("frames", 0)) > 200, "the ball really cycled the field a few times first (%d frames)" % int(outcome.get("frames", 0)))
	_expect(not runtime.is_ball_in_flight() and runtime.get_stall_wrap_count() == 0, "auto-select hides the ball and clears the counter")
	# 벽에서 되튄 뒤에도 공은 반지름+여유 안에 머문다(옆 벽 반사가 픽스처에도 있다).
	var width: float = PlayfieldWidthPolicy.get_width(null)
	_expect(runtime.get_ball_position().x >= width - runtime._ball_radius() - Runtime.STALL_WALL_MARGIN_PX, "fixture wall reflection keeps the glued ball inside the field (%s)" % str(runtime.get_ball_position()))


func _wall_hug_uses_the_flow_picker() -> void:
	var runtime: Object = Runtime.new()
	var spy := PickerSpy.new()
	spy.answer = "node_mid"
	var wind: Dictionary = WindPolicy.build_model(WindPolicy.DIRECTION_RIGHT, WindPolicy.STRENGTH_MAX)
	runtime.begin(null, null, wind, Callable(spy, "pick"))
	_glue_to_right_wall(runtime)
	var outcome: Dictionary = _fly(runtime, _targets(), MAX_FRAMES)
	_expect(str(outcome.get("target_id", "")) == "node_mid" and bool(outcome.get("auto_selected", false)), "auto-select takes the picker's node (%s)" % str(outcome))
	_expect(spy.calls.size() == 1 and spy.calls[0] == ["node_left", "node_mid"], "picker is asked once with every target id (%s)" % str(spy.calls))
	# 픽커가 엉뚱한 id 를 주면 첫 표적으로 방어한다.
	var bad: Object = Runtime.new()
	var bad_spy := PickerSpy.new()
	bad_spy.answer = "node_nowhere"
	bad.begin(null, null, wind, Callable(bad_spy, "pick"))
	_glue_to_right_wall(bad)
	_expect(str(_fly(bad, _targets(), MAX_FRAMES).get("target_id", "")) == "node_left", "an invalid picker answer falls back to the first target")


func _free_vertical_loop_never_auto_picks() -> void:
	# 바람 없이 가운데 기둥으로 쏜 공: 표적을 비켜 위아래 되감기만 되풀이하지만 벽에 붙지 않았으므로 자동 선택하지 않는다.
	var runtime: Object = Runtime.new()
	runtime.begin(null, null, WindPolicy.calm_model())
	var width: float = PlayfieldWidthPolicy.get_width(null)
	runtime.debug_serve_toward(Vector2(width * 0.5, -60.0))
	runtime._fixture_ball_position = Vector2(width * 0.5 + 120.0, 600.0)
	runtime._fixture_ball_velocity = Vector2(0.0, -Runtime.DEBUG_SERVE_SPEED_PER_FRAME)
	var outcome: Dictionary = _fly(runtime, _targets(), MAX_FRAMES)
	_expect(str(outcome.get("status", "")) == Runtime.STATUS_FLIGHT and int(outcome.get("wraps_seen", 0)) == 0 and runtime.get_stall_wrap_count() == 0, "a free vertical loop away from the walls keeps flying (%s)" % str(outcome))


func _counter_resets_on_serve() -> void:
	var runtime: Object = Runtime.new()
	var wind: Dictionary = WindPolicy.build_model(WindPolicy.DIRECTION_RIGHT, WindPolicy.STRENGTH_MAX)
	runtime.begin(null, null, wind)
	_glue_to_right_wall(runtime)
	var frames := 0
	while runtime.get_stall_wrap_count() < 2 and frames < MAX_FRAMES:
		runtime.update(DELTA, _targets(), _no_pickups)
		frames += 1
	_expect(runtime.get_stall_wrap_count() == 2, "two wall-hugging wraps are counted before the limit (%d)" % runtime.get_stall_wrap_count())
	_glue_to_right_wall(runtime)
	_expect(runtime.get_stall_wrap_count() == 0, "a new serve clears the stall counter")
	runtime.cancel()
	_expect(runtime.get_stall_wrap_count() == 0, "cancel clears the stall counter")


func _roll_is_gameplay_rng() -> void:
	var ids := ["node_left", "node_mid"]
	var state := {"seed": 140913, "state": 777}
	var first: Dictionary = Runtime.roll_stalled_target(state, ids)
	var again: Dictionary = Runtime.roll_stalled_target(state, ids)
	_expect(str(first.get("target_id", "")) in ids and first.get("target_id") == again.get("target_id"), "the roll is deterministic for one gameplay RNG state")
	var advanced: Dictionary = first.get("gameplay_rng_state", {})
	_expect(int(advanced.get("state", 0)) != 777 and int(advanced.get("seed", 0)) == 140913, "the roll advances the gameplay RNG state (%s)" % str(advanced))
	var seen := {}
	var cursor: Dictionary = state
	for _step in range(40):
		var roll: Dictionary = Runtime.roll_stalled_target(cursor, ids)
		seen[str(roll.get("target_id", ""))] = true
		cursor = roll.get("gameplay_rng_state", {})
	_expect(seen.size() == 2, "consecutive rolls visit both nodes (%s)" % str(seen.keys()))
	_expect(str(Runtime.roll_stalled_target(state, []).get("target_id", "x")) == "", "no targets → empty id")


func _flow_wiring() -> void:
	var flow: Object = Flow.new()
	flow._gameplay_rng_state = {"seed": 140913, "state": 424242}
	var before: Dictionary = flow._gameplay_rng_state.duplicate()
	var picked: String = flow._pick_stalled_route_target(["node_left", "node_mid"])
	_expect(picked in ["node_left", "node_mid"], "flow picker returns one of the nodes (%s)" % picked)
	_expect(flow._gameplay_rng_state != before and int(flow._gameplay_rng_state.get("seed", 0)) == 140913, "flow picker advances the authoritative gameplay RNG stream")
	_expect(picked == str(Runtime.roll_stalled_target(before, ["node_left", "node_mid"]).get("target_id", "")), "flow picker is the shared roll on the same stream")
	var source: String = FileAccess.get_file_as_string(FLOW_PATH)
	_expect(source.find("Callable(self, \"_pick_stalled_route_target\")") >= 0 and source.find("_route_serve_runtime.begin(") >= 0, "route aim begin hands the flow picker to the serve runtime")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
