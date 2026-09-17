extends SceneTree

# 피드백28 B4·B5(2026-09-17): 활주로 기력구슬·활주구슬(HUD 로프)에 부딪힐 때.
# B4 경직(5프레임) 동안 반대키(=튕겨 나갈 방향)를 맞추면 더 멀리 튕기고(1.6배), 발사 순간 진행키(구슬 쪽)를 누르고 있으면
#    아주 미세하게만 튕긴다(0.15배). 중립은 1.0. 접촉 프레임에 이미 누른 반대키도 인정, 발사 뒤 반대키는 무효. 보스 무변.
# B5 구슬은 공에 맞았을 때보다 2배 탄력으로 찌그러진다(눌림 호스트 최대 깊이 24 × 2 × 튕김 배율). 발사 순간에 등록되고
#    눌림 연출 소유자가 한 번 소비한다.
const Fixture := preload("res://tests/support/hud_rope_player_fixture.gd")
const RopeMotion := preload("res://scripts/characters/hud_rope_motion_state.gd")
const Presentation := preload("res://scripts/effects/hud_orb_dent_presentation.gd")
const Dwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const Hits := preload("res://scripts/hud/hud_obstacle_hit_state.gd")
const RoundCleanup := preload("res://scripts/ball/ball_round_cleanup.gd")


class RoundCleanupRegistry extends RefCounted:
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)

const NEUTRAL_TRAVEL := 199.35

var _failures: Array[String] = []


func _init() -> void:
	_scales()
	var neutral := _bounce("neutral")
	_expect(absf(float(neutral.travel) - NEUTRAL_TRAVEL) <= 1.0 and is_equal_approx(float(neutral.speed), 28.0) and is_equal_approx(float(neutral.scale), 1.0), "neutral input: 200px / 28 px/f / scale 1 (%s)" % [neutral])
	var counter := _bounce("counter")
	_expect(absf(float(counter.travel) - NEUTRAL_TRAVEL * RopeMotion.COUNTER_BOUNCE_SCALE) <= 1.5 and is_equal_approx(float(counter.speed), 28.0 * RopeMotion.COUNTER_BOUNCE_SCALE) and is_equal_approx(float(counter.scale), RopeMotion.COUNTER_BOUNCE_SCALE), "counter key during the stagger: 1.6x travel and cue speed (%s)" % [counter])
	var into := _bounce("into")
	_expect(absf(float(into.travel) - NEUTRAL_TRAVEL * RopeMotion.INTO_BOUNCE_SCALE) <= 1.0 and is_equal_approx(float(into.speed), 28.0 * RopeMotion.INTO_BOUNCE_SCALE) and is_equal_approx(float(into.scale), RopeMotion.INTO_BOUNCE_SCALE), "holding the travel key into the orb: 0.15x (%s)" % [into])
	var early := _bounce("counter_at_contact")
	_expect(is_equal_approx(float(early.scale), RopeMotion.COUNTER_BOUNCE_SCALE), "the counter key already held on the contact frame counts (%s)" % [early])
	var late := _bounce("counter_late")
	_expect(is_equal_approx(float(late.scale), 1.0) and is_equal_approx(float(late.speed), 28.0), "a counter key pressed after the launch does not scale the bounce (scale %s speed %s)" % [late.scale, late.speed])
	# 코덱스 리뷰 P2-1: 경직 마지막(5번째) 프레임에만 누른 반대키/진행키도 발동 배율에 반영된다.
	var last_counter := _bounce_last_frame(1.0)
	_expect(is_equal_approx(float(last_counter.scale), RopeMotion.COUNTER_BOUNCE_SCALE), "counter key on the last stagger frame still scales 1.6x (%s)" % [last_counter.scale])
	var last_into := _bounce_last_frame(-1.0)
	_expect(is_equal_approx(float(last_into.scale), RopeMotion.INTO_BOUNCE_SCALE), "travel key on the last stagger frame still scales 0.15x (%s)" % [last_into.scale])
	_wobble_registration(neutral, counter, into)
	_boss_unchanged()
	_presentation_consumes_wobble()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_orb_counter_bounce_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _scales() -> void:
	_expect(RopeMotion.COUNTER_BOUNCE_SCALE == 1.6 and RopeMotion.INTO_BOUNCE_SCALE == 0.15, "bounce scales 1.6 / 0.15")
	_expect(Presentation.PADDLE_DASH_SQUASH_RATIO == 2.0, "paddle dash squash is twice the ball squash")


# 픽스처: 왼쪽 기력구슬 곁에서 왼쪽으로 활주 → 접촉 → 경직 5f → 오른쪽(+1)으로 튕김. 반대키 = 오른쪽.
func _bounce(mode: String) -> Dictionary:
	var fixture := Fixture.new()
	fixture.dash.reset_full(3)
	fixture.input.direction = 1.0 if mode == "counter_at_contact" else -1.0
	fixture.dash.start(-1, false)
	fixture.tick()
	var hit_ok := fixture.movement.rope_motion.stagger_frames == 5.0
	var stagger_input := 0.0
	match mode:
		"counter":
			stagger_input = 1.0
		"into":
			stagger_input = -1.0
	fixture.input.direction = stagger_input
	for tick in range(5):
		fixture.tick()
	var scale: float = float(fixture.movement.rope_motion.last_bounce_scale)
	var speed: float = float(fixture.audio.last_speed)
	fixture.input.direction = 1.0 if mode == "counter_late" else 0.0
	var start := fixture.pos.x
	if mode == "counter_late":
		fixture.tick()
		fixture.input.direction = 0.0
	for tick in range(60):
		if not fixture.movement.is_rope_bounce_travelling():
			break
		fixture.tick()
	var travel := fixture.pos.x - start
	return {"mode": mode, "hit": hit_ok, "scale": scale, "speed": speed, "travel": travel, "hits": fixture.hits, "bounces": fixture.audio.bounces}


# 접촉 뒤 경직 4프레임은 중립, 5번째(마지막) 프레임에만 last_input 을 넣는다.
func _bounce_last_frame(last_input: float) -> Dictionary:
	var fixture := Fixture.new()
	fixture.dash.reset_full(3)
	fixture.input.direction = -1.0
	fixture.dash.start(-1, false)
	fixture.tick()
	fixture.input.direction = 0.0
	for tick in range(4):
		fixture.tick()
	fixture.input.direction = last_input
	fixture.tick()
	_expect(not fixture.movement.is_rope_motion_active() and fixture.audio.bounces == 1, "the fifth stagger frame launches the bounce")
	return {"scale": fixture.movement.rope_motion.last_bounce_scale, "speed": fixture.audio.last_speed}


func _wobble_registration(neutral: Dictionary, counter: Dictionary, into: Dictionary) -> void:
	for run in [neutral, counter, into]:
		var hits: Object = run.hits
		var wobble: Dictionary = hits.paddle_wobble
		_expect(str(wobble.get("obstacle_id", "")) == "player_gauge" and int(wobble.get("bounce_dir", 0)) == 1 and is_equal_approx(float(wobble.get("bounce_scale", -1.0)), float(run.scale)) and int(wobble.get("serial", 0)) == 1, "%s: the launch registers one orb wobble carrying the bounce scale (%s)" % [run.mode, wobble])
		_expect(bool(hits.has_pending_paddle_wobble(0)) and not bool(hits.has_pending_paddle_wobble(1)), "%s: pending until the serial is consumed" % run.mode)
	var walk := Fixture.new()
	walk.tick()
	_expect(walk.hits.paddle_wobble.is_empty(), "a walk contact registers no squash (dash only)")


func _boss_unchanged() -> void:
	var boss := RopeMotion.new(false)
	boss.accept({"kind": "dash", "bounce_dir": 1, "obstacle_id": "boss_orb"}, null, null, 0)
	boss.note_input_direction(1.0)
	var moved := 0.0
	for frame in range(6):
		moved += boss.advance(1.0)
	_expect(is_equal_approx(float(boss.last_bounce_scale), 1.0) and absf(boss.velocity - 14.0 * pow(RopeMotion.DASH_DECAY, 1.0)) < 0.01, "boss rope motion ignores the counter key (scale 1, 14 px/f)")


func _presentation_consumes_wobble() -> void:
	var canvas := Node2D.new()
	root.add_child(canvas)
	var hits := Hits.new()
	var presentation := Presentation.new()
	var dwell := Dwell.new()
	var centers: Dictionary = Presentation.build_obstacle_centers(1334.0, 750.0, "smasher")
	var layout := {"view_size": Vector2(1920.0, 1080.0), "game_offset": Vector2(0.0, 0.27), "render_scale": 1.4393}
	var now := 20000
	_expect(not presentation.has_visible_work(dwell, now, hits), "no wobble: nothing to draw")
	hits.register_paddle_wobble("player_gauge", 1, now, RopeMotion.COUNTER_BOUNCE_SCALE)
	_expect(presentation.has_visible_work(dwell, now, hits), "a registered paddle wobble is visible work")
	var state: Dictionary = presentation.sync(canvas, dwell, layout, {}, null, Vector2.ZERO, centers, now, hits)
	_expect(str(state.get("obstacle_id", "")) == "player_gauge" and state.get("normal") == Vector2(1.0, 0.0) and state.get("orb_center_field") == centers.get("player_gauge"), "paddle wobble targets the gauge orb with the bounce normal (%s)" % [state.get("obstacle_id", "")])
	_expect(is_equal_approx(float(state.get("max_depth_field", 0.0)), Dwell.MAX_DEPTH_PX * 2.0 * RopeMotion.COUNTER_BOUNCE_SCALE), "wobble depth = 24 x 2 (twice the ball) x 1.6 counter (%s)" % [state.get("max_depth_field")])
	_expect(float(state.get("depth_field", 0.0)) < 0.0 and float(state.get("strength", 0.0)) > 0.9, "the wobble starts bulging outward at full strength")
	_expect(not presentation.has_visible_work(Dwell.new(), now + 400, hits) and hits.has_pending_paddle_wobble(0) and not hits.has_pending_paddle_wobble(1), "the wobble serial is consumed once and the presentation ends after 0.3s")
	# 코덱스 리뷰 P2-2: 서브/리셋(생산 정리 경로) 뒤 끝난 요청이 되살아나지 않고, 리셋 뒤 새 접촉은 다시 재생된다.
	var cleanup_registry := RoundCleanupRegistry.new()
	cleanup_registry.modules["hud_obstacle_hit_state"] = hits
	cleanup_registry.modules["hud_orb_dent_presentation"] = presentation
	RoundCleanup.new().reset_for_serve({"registry": cleanup_registry})
	_expect(hits.paddle_wobble.is_empty() and not presentation.has_visible_work(Dwell.new(), now + 450, hits), "reset_for_serve drops the finished wobble request (no replay)")
	hits.register_paddle_wobble("player_dash", -1, now + 460, 1.0)
	_expect(presentation.has_visible_work(Dwell.new(), now + 460, hits), "a new contact after the reset is visible again")
	var again: Dictionary = presentation.sync(canvas, Dwell.new(), layout, {}, null, Vector2.ZERO, centers, now + 460, hits)
	_expect(str(again.get("obstacle_id", "")) == "player_dash" and not presentation.has_visible_work(Dwell.new(), now + 460 + 400, hits), "the new request is consumed once")
	# 큰 구슬이 아닌 장애물(스킬카드 등)은 눌림 호스트가 없어 무시한다.
	hits.register_paddle_wobble("boss_card_0", -1, now + 500, 1.0)
	presentation.sync(canvas, dwell, layout, {}, null, Vector2.ZERO, centers, now + 500, hits)
	_expect(not presentation.is_wobbling(now + 500) or str(presentation._wobble_obstacle_id) != "boss_card_0", "non-orb obstacles start no squash")
	_expect(not presentation.has_visible_work(dwell, now + 900, hits), "the non-orb request is consumed too")
	canvas.queue_free()
