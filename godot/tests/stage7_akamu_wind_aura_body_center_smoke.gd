extends SceneTree

# 묵선 각성 바람 방어막 중심 = 보스 몸 그림 중심 봉인(2026-10-05 사용자 "방어막 오오라가 묵선캐릭터
# 중앙보다살짝 위에 위치하고있음"). 와이드(1334)는 몸 사각형을 보스 열 아래로 내려 그리므로(PW-9)
# 방어막이 패들 히트박스 중심에 남으면 몸 중심보다 44px 위(머리 높이)에 뜬다. 생산 효과 컨텍스트로
# 그림 중심·각성 폭발 입자·구름 돌진 중 위치·공 경로 충돌이 모두 렌더러의 몸 그림 중심을 쓰는지 본다.

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const State := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Geometry := preload("res://scripts/stages/stage7/stage7_akamu_geometry_state.gd")
const Boss := preload("res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/core/battle_update_context.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")

const AURA_RADIUS := 90.0
const WIDTHS := [760.0, 1334.0]

# 반증 러너가 변형 상태·렌더러 스크립트를 끼우는 자리.
var _state_script: Script = State
var _boss_script: Script = Boss
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_run_legs()
	_finish()


func _run_legs() -> void:
	_verify_body_center_formula()
	_verify_draw_center_follows_body()
	_verify_awakening_completion_burst_from_body()
	_verify_cloud_dash_keeps_aura_on_body()
	_verify_collision_blocks_at_drawn_rim()


func _verify_body_center_formula() -> void:
	var size := Vector2(100.0, 40.0)
	# 760 은 히트박스 중심 +12, 와이드는 몸 사각형 위 끝을 보스 열(25)에 맞춰 중심 89.
	_expect(Geometry.body_center(Vector2(330.0, 25.0), size, 40.0, 760.0, 1.0) == Vector2(380.0, 57.0), "760 body center")
	_expect(Geometry.body_center(Vector2(617.0, 25.0), size, 40.0, 1334.0, 1.0) == Vector2(667.0, 89.0), "wide body center clamps below the lane")
	_expect(Geometry.body_center(Vector2(617.0, 25.0), size, 40.0, 1334.0, 0.5) == Vector2(667.0, 57.0), "shrunk wide body uses the shrunk clamp")
	_expect(Geometry.body_center(Vector2(617.0, 200.0), size, 40.0, 1334.0, 1.0) == Vector2(667.0, 232.0), "a boss below the clamp follows its own position")
	# 흔들림은 클램프 앞에 더한다(스프라이트 기존 동작): 작은 세로 흔들림은 클램프가 먹는다.
	_expect(Geometry.body_center(Vector2(617.0, 25.0), size, 40.0, 1334.0, 1.0, Vector2(3.0, 5.0)) == Vector2(670.0, 89.0), "small shake stays under the clamp")
	_expect(Geometry.body_center(Vector2(617.0, 25.0), size, 40.0, 1334.0, 1.0, Vector2(0.0, 40.0)) == Vector2(667.0, 97.0), "large shake passes the clamp")
	# 렌더러가 같은 공식을 쓰는지: 다른 공식을 다시 인라인하면 여기서 갈라진다.
	var renderer: Object = _boss_script.new()
	var diverged := 0
	for width: float in WIDTHS:
		for scale: float in [1.0, 0.6, 0.2]:
			for boss_y: float in [25.0, 60.0, 200.0]:
				for shake: Vector2 in [Vector2.ZERO, Vector2(4.0, -6.0)]:
					var context := {
						"width": width,
						"boss_pos": Vector2(300.0, boss_y),
						"boss_paddle_size": size,
						"boss_hitbox_height": 40.0,
						"boss_paddle_shrink_scale": scale,
					}
					var drawn: Vector2 = renderer.get_visual_rect(context, shake).get_center()
					if not drawn.is_equal_approx(Geometry.body_center(Vector2(300.0, boss_y), size, 40.0, width, scale, shake)):
						diverged += 1
	_expect(diverged == 0, "boss renderer body rect should come from the shared body center (%d diverged)" % diverged)


func _verify_draw_center_follows_body() -> void:
	for width: float in WIDTHS:
		for ratio: float in [0.5, 0.2]:
			var context := _effects_context(width, ratio)
			var label := "w%d x%.1f" % [int(width), ratio]
			_expect(
				is_equal_approx(float(context.get("width", 0.0)), width)
				and context.get("boss_pos") is Vector2
				and context.has("boss_hitbox_height"),
				"%s production effects context should carry live boss geometry" % label
			)
			var state: Object = _awakened_state(context)
			var aura: Dictionary = state.get_actor_draw_context().get("stage7_akamu_wind_aura", {})
			var body := _body_center(context)
			var hitbox_center: Vector2 = (context.get("boss_pos") as Vector2) + Vector2(50.0, 20.0)
			_expect(bool(aura.get("active", false)), "%s Awakening should publish the wind aura" % label)
			_expect(
				_as_vector2(aura.get("center")).is_equal_approx(body),
				"%s aura center %s should sit on the boss body center %s" % [label, aura.get("center"), body]
			)
			# 기하 사실 고정: 와이드는 몸이 히트박스 중심보다 44px, 760 은 12px 아래에 그려진다.
			var expected_drop := 44.0 if width > Policy.DEFAULT_PLAYFIELD_WIDTH else 12.0
			_expect(
				is_equal_approx(body.y - hitbox_center.y, expected_drop),
				"%s body center should be %.0fpx below the paddle hitbox center (got %.2f)" % [label, expected_drop, body.y - hitbox_center.y]
			)


func _verify_awakening_completion_burst_from_body() -> void:
	for width: float in WIDTHS:
		var label := "w%d" % int(width)
		var context := _effects_context(width, 0.5)
		var state: Object = _state_script.new()
		state.debug_seed_rng(20261005)
		state.update(0.0, context)
		state.handle_score_event("player", {"player_score": State.AWAKEN_SCORE_THRESHOLD})
		_expect(state.try_begin_pending_awakening(), "%s threshold score should open the Awakening freeze" % label)
		var safety := 0
		while state.is_gameplay_freeze_active() and safety < 400:
			state.advance_gameplay_freeze(1.0 / 60.0, context)
			safety += 1
		_expect(state.debug_is_awakened(), "%s the real freeze path should complete Awakening" % label)
		var actor: Dictionary = state.get_actor_draw_context()
		var body := _body_center(context)
		var aura: Dictionary = actor.get("stage7_akamu_wind_aura", {})
		_expect(
			_as_vector2(aura.get("center")).is_equal_approx(body),
			"%s freeze completion should stamp the aura on the body center (got %s, body %s)" % [label, aura.get("center"), body]
		)
		var bursts: Array = actor.get("stage7_akamu_wind_burst_particles", [])
		_expect(bursts.size() == 48, "%s Awakening should emit its 48-particle burst" % label)
		var off_center := 0
		for value in bursts:
			if not (_as_vector2((value as Dictionary).get("pos")).is_equal_approx(body)):
				off_center += 1
		_expect(off_center == 0, "%s Awakening burst should start from the body center (%d off)" % [label, off_center])


func _verify_cloud_dash_keeps_aura_on_body() -> void:
	var width := Policy.WIDE_PLAYFIELD_WIDTH
	var context := _effects_context(width, 0.5)
	var state: Object = _awakened_state(context)
	_expect(state.debug_start_cloud(context, {}, true), "cloud dash should start after Awakening")
	var lane_y := Policy.get_boss_lane_y(width)
	var max_boss_y := lane_y
	var compared := 0
	var mismatched := 0
	for tick in range(60):
		# 오라 중심은 같은 틱의 구름 이동보다 먼저 갱신된다(기존 갱신 순서). 그래서 동기화 시점의
		# 보스 위치, 곧 직전 틱이 낸 위치의 몸 그림 중심과 비교한다.
		var synced_context := context.duplicate()
		var result: Dictionary = state.update(1.0 / 60.0, context)
		if result.get("boss_pos", null) is Vector2:
			context["boss_pos"] = result.get("boss_pos")
		var aura: Dictionary = state.get_actor_draw_context().get("stage7_akamu_wind_aura", {})
		if aura.is_empty():
			continue
		compared += 1
		max_boss_y = maxf(max_boss_y, (synced_context.get("boss_pos") as Vector2).y)
		if not _as_vector2(aura.get("center")).is_equal_approx(_body_center(synced_context)):
			mismatched += 1
	_expect(compared >= 60, "cloud leg should compare every published frame (%d)" % compared)
	# 몸 사각형 클램프(열+64)가 풀리는 깊이까지 내려가야 클램프 바깥 분기도 본다.
	_expect(max_boss_y > lane_y + 40.0, "cloud dash should carry the boss below the full-bleed clamp (max y %.1f)" % max_boss_y)
	_expect(mismatched == 0, "the aura should stay on the drawn body through the cloud dash (%d/%d off)" % [mismatched, compared])


func _verify_collision_blocks_at_drawn_rim() -> void:
	for width: float in WIDTHS:
		var label := "w%d" % int(width)
		var context := _effects_context(width, 0.5)
		var state: Object = _awakened_state(context)
		var body := _body_center(context)
		var hitbox_center: Vector2 = (context.get("boss_pos") as Vector2) + Vector2(50.0, 20.0)
		var motion := context.duplicate()
		motion.merge({
			"stage7_akamu_state": state,
			"boss_collision_cooldown": 0.0,
			"player_collision_cooldown": 0.0,
			"last_hit_by": "player",
			"ball_size": 20.0,
			"max_step_distance": 12.0,
			"hitbox_padding": 5.0,
		}, true)
		# 몸 기둥을 곧장 올라오는 공은 그려진 방어막 테두리(몸 중심 반경 90)에서 막힌다.
		var step: Dictionary = BallMotionStepper.new().step(
			Vector2(body.x, body.y + AURA_RADIUS + 60.0),
			Vector2(0.0, -120.0),
			Vector2(0.0, -20.0),
			motion
		)
		var block_pos := _as_vector2(step.get("ball_pos"))
		_expect(str(step.get("event", "")) == "stage7_wind_aura", "%s rising ball should hit the wind aura" % label)
		_expect(
			block_pos.distance_to(body) <= AURA_RADIUS + 0.001
			and block_pos.distance_to(body) > AURA_RADIUS - 12.5,
			"%s the block should happen on the drawn rim (distance %.2f from body)" % [label, block_pos.distance_to(body)]
		)
		_expect((_as_vector2(step.get("ball_vel"))).y > 0.0, "%s the aura should send the ball back down" % label)
		# 그려진 방어막 안이지만 옛 히트박스 원 밖인 자리: 이제는 막혀야 한다.
		state.debug_clear_wind_aura_hit_cooldown()
		var inside_drawn_only := Vector2(body.x, hitbox_center.y + AURA_RADIUS + 4.0)
		_expect(
			inside_drawn_only.distance_to(hitbox_center) > AURA_RADIUS
			and inside_drawn_only.distance_to(body) < AURA_RADIUS,
			"%s discriminating probe should lie inside the drawn shield only" % label
		)
		_expect(
			not state.resolve_wind_aura_collision(inside_drawn_only, Vector2(0.0, -20.0), motion).is_empty(),
			"%s a ball inside the drawn shield should be blocked" % label
		)
		# 그려진 테두리 바로 밖은 지나간다(음성 대조).
		state.debug_clear_wind_aura_hit_cooldown()
		_expect(
			state.resolve_wind_aura_collision(
				Vector2(body.x, body.y + AURA_RADIUS + 4.0),
				Vector2(0.0, -20.0),
				motion
			).is_empty(),
			"%s a ball just outside the drawn rim should pass" % label
		)
		var aura_after: Dictionary = state.get_actor_draw_context().get("stage7_akamu_wind_aura", {})
		_expect(
			_as_vector2(aura_after.get("center")).is_equal_approx(body),
			"%s a resolved block should keep the aura on the body center" % label
		)


func _effects_context(width: float, boss_x_ratio: float) -> Dictionary:
	var owner := Fixture.SelectionOwner.new()
	owner.set("current_stage", 7)
	owner.set("playfield_width", width)
	owner.set("ball_active", true)
	owner.set("boss_pos", Vector2(width * boss_x_ratio - 50.0, Policy.get_boss_lane_y(width)))
	var context: Dictionary = Context.new().build_effects_context(owner, null)
	context["waiting_for_serve"] = false
	context["player_pos"] = Vector2(width * 0.5 - 77.5, Policy.get_player_lane_y(width))
	context["player_paddle_size"] = Vector2(155.0, 50.0)
	return context


func _awakened_state(context: Dictionary) -> Object:
	var state: Object = _state_script.new()
	state.debug_seed_rng(20261005)
	state.update(0.0, context)
	state.debug_force_complete_awakening(context.get("boss_pos"))
	state.update(1.0 / 60.0, context)
	return state


func _body_center(context: Dictionary) -> Vector2:
	return _boss_script.new().get_visual_rect(context).get_center()


func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2(-9999.0, -9999.0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("stage7_akamu_wind_aura_body_center_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
