extends SceneTree

# 액티브 아이템 트레이 밑면 발사 씰(사용자 결정 2026-09-17).
# 계약: 와이드 전장에서 공이 아이템 트레이 밑면(아래에서 올라와 맞음)에 닿으면 정상 반사(우측 아래 구석) 대신
# 트레이 아래 모서리(전장 중앙 쪽) 바깥으로 빠져나가 좌측 상단 대각선으로 랜덤 각(25~65도) 발사된다(속력 보존).
# 각은 전역 RNG(같은 시드 = 같은 각, 시드 다르면 다름). 트레이 옆면·윗면 접촉과 다른 장애물은 종전 반사 그대로.

const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")

var _failures: Array[String] = []


class Audio extends RefCounted:
	var calls := 0
	func play_wall_hit(_value: float, _x: float = 0.0) -> void:
		calls += 1
	func play_gauge_full() -> void:
		pass


func _init() -> void:
	_underside_launch()
	_other_faces_unchanged()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("hud_item_tray_underside_launch_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _tray(fixture: RefCounted) -> Rect2:
	return Dwell.item_tray_union_rect(fixture.context.hud_obstacles)


func _hit_underside(fixture: RefCounted, seed_value: int) -> Dictionary:
	var tray := _tray(fixture)
	var half := float(fixture.context.ball_size) * 0.5
	var audio := Audio.new()
	fixture.deps.merge({"audio": audio}, true)
	fixture.context.current_msec = 1000
	# 트레이 바로 아래 가운데에서 위로 올라가 밑면에 닿는다.
	var scene := {"ball_pos": Vector2(tray.get_center().x, tray.end.y + half + 6.0), "ball_vel": Vector2(0.0, -20.0), "ball_impact_boost": 1.0}
	seed(seed_value)
	Processor.new().step_motion(scene, 1.0, fixture.context, fixture.deps, {})
	scene["audio_calls"] = audio.calls
	return scene


func _underside_launch() -> void:
	var fixture := Fixture.new()
	var tray := _tray(fixture)
	_expect(tray.has_area() and tray.get_center().x > float(fixture.context.width) * 0.5, "fixture: wide field has the item tray on the right (%s)" % tray)
	var half := float(fixture.context.ball_size) * 0.5
	var seen_elevations := {}
	for seed_value in [11, 22, 33, 44, 55, 66]:
		var scene := _hit_underside(Fixture.new(), seed_value)
		var vel: Vector2 = scene.ball_vel
		var pos: Vector2 = scene.ball_pos
		_expect(int(scene.audio_calls) == 1, "underside contact still plays the wall cue (seed %d)" % seed_value)
		_expect(vel.x < 0.0 and vel.y < 0.0, "underside hit launches up-left toward the field centre (seed %d, vel %s)" % [seed_value, vel])
		_expect(is_equal_approx(vel.length(), 20.0), "launch preserves the ball speed (seed %d, %.2f)" % [seed_value, vel.length()])
		var elevation := rad_to_deg(atan2(-vel.y, -vel.x))
		_expect(elevation >= Dwell.ITEM_TRAY_UNDERSIDE_MIN_ELEVATION_DEG - 0.01 and elevation <= Dwell.ITEM_TRAY_UNDERSIDE_MAX_ELEVATION_DEG + 0.01, "launch elevation stays inside 25..65 degrees (seed %d, %.1f)" % [seed_value, elevation])
		seen_elevations[snappedf(elevation, 0.01)] = true
		_expect(pos.x + half < tray.position.x and pos.y - half >= tray.end.y, "ball is placed just outside the tray's bottom-left corner so the climb is clear (seed %d, pos %s tray %s)" % [seed_value, pos, tray])
		# 다음 틱: 위로 오르며 트레이와 다시 닿지 않는다(즉시 재반사 없음).
		var next := {"ball_pos": pos, "ball_vel": vel, "ball_impact_boost": 1.0}
		var audio := Audio.new()
		var fresh := Fixture.new()
		fresh.deps.merge({"audio": audio}, true)
		fresh.context.current_msec = 1016
		Processor.new().step_motion(next, 1.0, fresh.context, fresh.deps, {})
		_expect(audio.calls == 0 and (next.ball_vel as Vector2).y < 0.0, "the climb clears the tray without an immediate re-bounce (seed %d)" % seed_value)
	_expect(seen_elevations.size() >= 3, "launch angle is random across seeds (%d distinct of 6)" % seen_elevations.size())
	# 같은 시드 = 같은 각(리플레이 결정성).
	var first := _hit_underside(Fixture.new(), 99)
	var second := _hit_underside(Fixture.new(), 99)
	_expect((first.ball_vel as Vector2).is_equal_approx(second.ball_vel as Vector2), "same seed reproduces the same launch angle")
	# 계획 함수 자체: 밑면이 아니면 빈 계획.
	_expect(Dwell.build_item_tray_underside_launch(Vector2(-20.0, 0.0), Vector2.LEFT, tray, half, 1334.0).is_empty(), "side-face contact yields no launch plan")
	_expect(Dwell.build_item_tray_underside_launch(Vector2(0.0, 20.0), Vector2.UP, tray, half, 1334.0).is_empty(), "top-face contact yields no launch plan")
	_expect(Dwell.build_item_tray_underside_launch(Vector2.ZERO, Vector2.DOWN, tray, half, 1334.0).is_empty(), "a stationary ball yields no launch plan")
	# 트레이가 전장 왼쪽 절반에 있으면 오른쪽 위로(전장 중앙 쪽).
	var left_tray := Rect2(40.0, 300.0, 50.0, 140.0)
	seed(5)
	var mirrored: Dictionary = Dwell.build_item_tray_underside_launch(Vector2(0.0, 20.0), Vector2.DOWN, left_tray, half, 1334.0)
	_expect((mirrored.ball_vel as Vector2).x > 0.0 and (mirrored.ball_pos as Vector2).x > left_tray.end.x, "a left-side tray launches up-right instead")


func _other_faces_unchanged() -> void:
	# 옆면(왼쪽 면) 접촉: 종전 물리 반사 그대로(x 만 뒤집힘, y 유지), 위치 이동 없음.
	var fixture := Fixture.new()
	var tray := _tray(fixture)
	var half := float(fixture.context.ball_size) * 0.5
	var audio := Audio.new()
	fixture.deps.merge({"audio": audio}, true)
	fixture.context.current_msec = 1000
	var scene := {"ball_pos": Vector2(tray.position.x - half - 6.0, tray.get_center().y), "ball_vel": Vector2(20.0, 4.0), "ball_impact_boost": 1.0}
	Processor.new().step_motion(scene, 1.0, fixture.context, fixture.deps, {})
	var vel: Vector2 = scene.ball_vel
	_expect(vel.x < 0.0 and is_equal_approx(vel.y, 4.0) and is_equal_approx(vel.length(), Vector2(20.0, 4.0).length()), "side-face contact keeps the plain reflection (%s)" % vel)
	_expect((scene.ball_pos as Vector2).y > tray.position.y and (scene.ball_pos as Vector2).y < tray.end.y, "side-face contact does not relocate the ball to a corner")
	# 윗면 접촉(위에서 내려와 맞음): 위로 되튀는 종전 반사.
	var top := Fixture.new()
	top.deps.merge({"audio": Audio.new()}, true)
	top.context.current_msec = 1000
	var top_scene := {"ball_pos": Vector2(tray.get_center().x, tray.position.y - half - 6.0), "ball_vel": Vector2(0.0, 20.0), "ball_impact_boost": 1.0}
	Processor.new().step_motion(top_scene, 1.0, top.context, top.deps, {})
	_expect((top_scene.ball_vel as Vector2).y < 0.0 and is_zero_approx((top_scene.ball_vel as Vector2).x), "top-face contact keeps the plain vertical reflection (%s)" % top_scene.ball_vel)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
