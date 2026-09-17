extends SceneTree

# 피드백28 A1·A2(2026-09-17): 와이드 HUD 장애물(보스 스킬카드·액티브 아이템 트레이 등)은 벽과 같은 판정이어야 한다.
# A1 달지 연환팽이: 공에 맞아 밀린 팽이가 HUD 장애물 안으로 들어가 머무르지 않고 튕겨 나온다(보스 팽이 + 플레이어 팽이 헬퍼).
# A2 풍운천선무: 무장된 반격 공이 보스 대신 HUD 장애물에 닿으면 보스 가드와 같이 회선(빙글빙글)이 걸린다.
#    눌림 채널(큰 구슬·초식구슬)은 제외, 무장 없음·회선 진행 중은 무변.
const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const Processor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const TopMotion := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_motion.gd")
const TopState := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_skill_state.gd")
const WheelState := preload("res://scripts/characters/smasher_wheel_state.gd")
const RopeContext := preload("res://scripts/hud/hud_rope_context.gd")

const CARD_RECT := Rect2(22.0, 46.0, 100.0, 34.0)

var _failures: Array[String] = []


class FakeSkillConfig:
	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "smasher_wheel"
	func get_skill_cost(skill_name: String) -> float:
		return 240.0 if skill_name == "smasher_wheel" else 0.0
	func get_cooldown_seconds(skill_name: String) -> float:
		return 28.0 if skill_name == "smasher_wheel" else 0.0


class FakeSkillState:
	func get_configured_cooldown_remaining(_skill_name: String, _current_msec: int, _skill_config: Object) -> float:
		return 0.0
	func trigger_configured_cooldown(_skill_name: String, _current_msec: int, _skill_config: Object) -> void:
		pass


func _init() -> void:
	_top_bounces_off_hud_helper()
	_boss_top_leaves_the_card_hud()
	_player_config_carries_obstacles()
	_wheel_rebound_engages_on_hud_contact()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_hud_wall_parity_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _top_bounces_off_hud_helper() -> void:
	# 사각: 카드 안(왼쪽 가장자리 근처)으로 들어간 팽이는 왼쪽으로 밀려 나오고 vx 가 뒤집힌다.
	var top := {"x": CARD_RECT.position.x + 6.0, "y": CARD_RECT.get_center().y, "vx": 5.0, "vy": 0.5}
	var id := TopMotion.bounce_off_hud_obstacles(top, [{"id": "boss_card_0", "shape": "rect", "rect": CARD_RECT}], 20.0)
	_expect(id == "boss_card_0", "rect obstacle reports its id (%s)" % id)
	_expect(is_equal_approx(float(top.x), CARD_RECT.position.x - 20.0) and float(top.vx) < 0.0 and is_equal_approx(float(top.vy), 0.5), "top is pushed out of the card by the shallowest axis and its x velocity reflects (x %.1f vx %.1f)" % [float(top.x), float(top.vx)])
	# 밑면: 카드 아래에서 위로 올라오면 아래로 밀려 나오고 vy 가 뒤집힌다.
	var rising := {"x": CARD_RECT.get_center().x, "y": CARD_RECT.end.y + 4.0, "vx": 0.0, "vy": -3.0}
	TopMotion.bounce_off_hud_obstacles(rising, [{"id": "boss_card_1", "shape": "rect", "rect": CARD_RECT}], 20.0)
	_expect(is_equal_approx(float(rising.y), CARD_RECT.end.y + 20.0) and float(rising.vy) > 0.0, "top rising into the card underside bounces down (y %.1f vy %.1f)" % [float(rising.y), float(rising.vy)])
	# 이미 나가는 중이면 위치만 정리하고 속도는 그대로.
	var leaving := {"x": CARD_RECT.position.x + 6.0, "y": CARD_RECT.get_center().y, "vx": -4.0, "vy": 0.0}
	TopMotion.bounce_off_hud_obstacles(leaving, [{"id": "boss_card_0", "shape": "rect", "rect": CARD_RECT}], 20.0)
	_expect(is_equal_approx(float(leaving.vx), -4.0), "a top already moving out keeps its velocity")
	# 원(구슬): 중심 쪽으로 들어가면 반경 밖으로 밀려 나오고 법선 성분이 뒤집힌다.
	var orb := {"id": "player_gauge", "shape": "circle", "center": Vector2(147.0, 650.0), "radius": 55.0}
	var circle_top := {"x": 147.0 + 60.0, "y": 650.0, "vx": -6.0, "vy": 0.0}
	TopMotion.bounce_off_hud_obstacles(circle_top, [orb], 20.0)
	_expect(is_equal_approx(float(circle_top.x), 147.0 + 75.0) and float(circle_top.vx) > 0.0, "top overlapping a big orb is pushed to the rim and reflected (x %.1f vx %.1f)" % [float(circle_top.x), float(circle_top.vx)])
	# 안 겹치면 무변·빈 id.
	var clear := {"x": 400.0, "y": 400.0, "vx": 1.0, "vy": 1.0}
	_expect(TopMotion.bounce_off_hud_obstacles(clear, [orb, {"id": "boss_card_0", "shape": "rect", "rect": CARD_RECT}], 20.0) == "" and is_equal_approx(float(clear.x), 400.0), "a clear top is untouched")
	_expect(TopMotion.bounce_off_hud_obstacles(clear, [], 20.0) == "", "no obstacles (760 legacy) = no-op")


func _boss_top_leaves_the_card_hud() -> void:
	# 운영 경로: update_and_collide 가 launched 팽이를 굴리고 HUD 장애물로 튕긴다.
	var state := TopState.new()
	var context := {"current_stage": 1, "width": 1334.0, "height": 750.0, "boss_pos": Vector2(617.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0), "boss_hitbox_height": 40.0, "ball_active": false, "hud_obstacles": [{"id": "boss_card_0", "shape": "rect", "rect": CARD_RECT}]}
	_expect(state.activate(context, {}), "spinning top activates on stage 1")
	state.timer_frames = state.DURATION_FRAMES
	# 첫 팽이를 카드 안쪽으로 밀어 넣는다(공에 맞아 밀린 상태를 흉내).
	var top: Dictionary = state.tops[0]
	top["launched"] = true
	top["x"] = CARD_RECT.get_center().x
	top["y"] = CARD_RECT.end.y - 2.0
	top["vx"] = 0.0
	top["vy"] = -6.0
	top["boost_timer"] = 30.0
	top["speed_boost"] = 3.0
	top["launch_boost"] = false
	state.tops[0] = top
	var inside_frames := 0
	for _frame in range(30):
		state.update_and_collide(1.0, {}, context, {})
		var moved: Dictionary = state.tops[0]
		if CARD_RECT.grow(19.0).has_point(Vector2(float(moved.x), float(moved.y))):
			inside_frames += 1
	var final: Dictionary = state.tops[0]
	_expect(inside_frames <= 1 and float(final.y) > CARD_RECT.end.y + 19.0, "boss top pushed into the card HUD bounces back out within a frame and stays out (inside %d frames, y %.1f)" % [inside_frames, float(final.y)])
	# 대조: 장애물 목록이 없으면(760) 예전처럼 카드 영역을 지나간다.
	var legacy := TopState.new()
	var legacy_context := context.duplicate()
	legacy_context.erase("hud_obstacles")
	legacy.activate(legacy_context, {})
	legacy.timer_frames = legacy.DURATION_FRAMES
	var legacy_top: Dictionary = legacy.tops[0]
	legacy_top.merge({"launched": true, "x": CARD_RECT.get_center().x, "y": CARD_RECT.end.y - 2.0, "vx": 0.0, "vy": -6.0, "boost_timer": 30.0, "speed_boost": 3.0, "launch_boost": false}, true)
	legacy.tops[0] = legacy_top
	legacy.update_and_collide(1.0, {}, legacy_context, {})
	_expect(float(legacy.tops[0].y) < CARD_RECT.end.y - 2.0, "control: without obstacles the top keeps rising through the card zone")


func _player_config_carries_obstacles() -> void:
	# 플레이어 팽이(달지 비전 초식)는 플레이어 config 에서 HUD 장애물을 읽는다: hud_rope_context 가 같은 공유 목록을 싣는다.
	var fixture := Fixture.new()
	var config := {"paddle_width": 155.0, "paddle_height": 50.0}
	RopeContext.new().apply(config, fixture.owner, fixture.registry, false)
	_expect(config.has("hud_obstacles") and (config.hud_obstacles as Array).size() == (fixture.context.hud_obstacles as Array).size(), "player control config carries the shared HUD obstacle list (%d)" % int((config.get("hud_obstacles", []) as Array).size()))


func _armed_wheel() -> Object:
	var wheel := WheelState.new()
	var deps := {"skill_config": FakeSkillConfig.new(), "skill_state": FakeSkillState.new()}
	var config := {"paddle_width": 155.0, "paddle_height": 50.0, "paddle_max_speed": 6.0, "paddle_accel": 0.5, "paddle_decel": 0.5, "paddle_turn_decel": 1.0, "ball_active": true}
	wheel.update_input({"left_pressed": true}, 1000, 250.0, Vector2(300.0, 700.0), config, deps)
	wheel.update_input({"up_pressed": true}, 1100, 250.0, Vector2(300.0, 700.0), config, deps)
	var result: Dictionary = wheel.update_input({"right_pressed": true}, 1200, 250.0, Vector2(300.0, 700.0), config, deps)
	_expect(bool(result.get("activated", false)), "precondition: A->W->D activates the wheel")
	var hit: Dictionary = wheel.consume_ball_hit(Vector2(350.0, 690.0), Vector2(0.0, 12.0), {"base_ball_speed": 9.0, "width": 1334.0, "height": 750.0, "player_pos": Vector2(300.0, 700.0), "paddle_height": 50.0}, deps)
	_expect(not hit.is_empty() and bool(wheel.is_rebound_armed()), "precondition: the wheel counter arms the rebound")
	return wheel


func _wheel_rebound_engages_on_hud_contact() -> void:
	var fixture := Fixture.new()
	var obstacles: Array = (fixture.context.hud_obstacles as Array).duplicate()
	obstacles.append({"id": "boss_card_0", "shape": "rect", "rect": CARD_RECT})
	fixture.context["hud_obstacles"] = obstacles
	fixture.context["selected_character_type"] = "smasher"
	fixture.context["current_msec"] = 2000
	var wheel := _armed_wheel()
	fixture.deps["smasher_wheel_state"] = wheel
	# 반격 공이 카드 HUD 밑면으로 올라간다(보스 대신 HUD 에 먼저 닿는 경우).
	var scene := {"ball_pos": Vector2(CARD_RECT.get_center().x, CARD_RECT.end.y + 14.3 + 8.0), "ball_vel": Vector2(1.0, -22.0), "ball_impact_boost": 1.0}
	Processor.new().step_motion(scene, 1.0, fixture.context, fixture.deps, {})
	_expect(bool(wheel.is_rebound_active()) and not bool(wheel.is_rebound_armed()), "HUD contact of the armed counter ball starts the rebound loop like a boss guard")
	var vel: Vector2 = scene.ball_vel
	_expect(vel.y > 0.0 and vel.length() > 14.0, "the ball leaves the HUD in the rebound's downward swirl, not a limp drop (%s)" % str(vel))
	_expect(float(scene.get("smasher_wheel_speed_cap", 0.0)) > 0.0, "rebound speed cap is carried on the scene")
	# 회선 진행 중 HUD 접촉은 회선을 끝내지 않는다.
	var during := {"ball_pos": Vector2(CARD_RECT.get_center().x, CARD_RECT.end.y + 14.3 + 8.0), "ball_vel": Vector2(1.0, -22.0), "ball_impact_boost": 1.0}
	Processor.new().step_motion(during, 1.0, fixture.context, fixture.deps, {})
	_expect(bool(wheel.is_rebound_active()), "a HUD contact while the loop runs does not end the loop")
	# 무장 없음: 평범한 벽 반사(회선 없음).
	var plain := WheelState.new()
	fixture.deps["smasher_wheel_state"] = plain
	var plain_scene := {"ball_pos": Vector2(CARD_RECT.get_center().x, CARD_RECT.end.y + 14.3 + 8.0), "ball_vel": Vector2(1.0, -22.0), "ball_impact_boost": 1.0}
	Processor.new().step_motion(plain_scene, 1.0, fixture.context, fixture.deps, {})
	_expect(not bool(plain.is_rebound_active()) and Vector2(plain_scene.ball_vel).is_equal_approx(Vector2(1.0, 22.0)), "an unarmed ball just reflects off the card (%s)" % str(plain_scene.ball_vel))
	# 눌림 채널(초식구슬)은 제외: 무장이 남아 있고 회선은 시작되지 않는다.
	var orb_wheel := _armed_wheel()
	fixture.deps["smasher_wheel_state"] = orb_wheel
	var orb: Dictionary = {}
	for candidate in obstacles:
		if str(candidate.id) == "skill_orb_2":
			orb = candidate
	var orb_scene := {"ball_pos": Vector2(orb.center) + Vector2(0.0, float(orb.radius) + 14.3 + 6.0), "ball_vel": Vector2(0.0, -12.0), "ball_impact_boost": 1.0}
	Processor.new().step_motion(orb_scene, 1.0, fixture.context, fixture.deps, {})
	_expect(bool(orb_wheel.is_rebound_armed()) and not bool(orb_wheel.is_rebound_active()), "dwell-channel orbs leave the arm intact (no rebound from a sink/hold contact)")
