extends SceneTree

# 분노 달지 씰(2026-10-05 사용자 요청 "분노 달지가 팽이1개 1개 소환하는 시간을 3배더 빠르게 하고 팽이는 더 강렬하게 더 멀리
# 골고루 맵에 분포되게해줘, 그리고 분노 달지의 팽이는 마치 플레이어가 사용하는 비전초식 연환팽이랑 동일하게 커브 + 벽닿았을때
# 공이 빠르게 나아가게 ... 상모돌리기도 기존 상모돌리기보다 30% 더빠른속도로 공이 하강").
# - 팽이치기: 분노 시전은 팽이 하나를 12프레임(평상 36)에 쳐서 4개를 48프레임에 끝낸다(평상 2개 72프레임).
# - 분노 팽이는 판 폭 1/8·7/8·3/8·5/8 칸과 두 줄 높이로 날아가 판 전체에 고르게 깔린다(보스가 벽에 붙어 있어도).
# - 분노 팽이에 닿은 공은 연환팽이 레인을 탄다: 실 BallUpdateController 에서 1.5배 + 벽쪽 커브 -> 첫 벽 +30% -> 플레이어
#   쪽(아래). 연쇄 접촉은 가속을 겹치지 않고, 플레이어가 받아치면 레인과 캡 창이 닫힌다. 평상 팽이는 무작위 튕김 그대로.
# - 상모돌리기: 분노 전투(효과 경로가 갱신한 카드 소유자 값)에서 실 보스 패들 타격으로 시전하면 하강·흔들림·주기·회전이
#   1.3배이고 휙 소리가 피치 1.18 로 울린다. 공 경로 컨텍스트에는 분노 플래그가 없다. 평상 시전은 그대로.
# - 분노 팽이 그리기: 붉은 기운 + 발사 잔광(구운 텍스처, 그리기 경로에서 굽지 않음, 정적 LOD 축소판).

const SpinningTop := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_skill_state.gd")
const SpinningTopMotion := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_motion.gd")
const SpinningTopRenderer := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_renderer.gd")
const HighframeRenderer := preload("res://scripts/stages/stage1/stage1_dalji_highframe_renderer.gd")
const WhipState := preload("res://scripts/stages/stage1/stage1_dalji_whip_skill_state.gd")
const CooldownState := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const DaljiVisionChosikState := preload("res://scripts/characters/dalji_vision_chosik_state.gd")
const BallWallBankShotLane := preload("res://scripts/ball/ball_wall_bank_shot_lane.gd")
const BallFixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const PaddleBounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const PaddleBounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const GameAudioScript := preload("res://scripts/audio/game_audio.gd")
const HudDwell := preload("res://scripts/ball/hud_bumper_dwell_state.gd")
const HudRenderer := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const WHIP_SAMPLE_SEC := 0.3158
const LANE_METHODS: Array[String] = [
	"apply_wallward_curve",
	"consume_wall_rebound_speed_boost",
	"advance_ball_motion_modifiers",
	"get_boosted_ball_speed_cap",
	"consume_boss_guard_wall_speed_restore_effective_speed",
	"end_pending_wall_bank_shot",
]


class FakePerkState:
	extends RefCounted

	func get_runtime_skill_level(_skill_id: String) -> int:
		return 0

	func award_gold(amount: int) -> int:
		return maxi(0, amount)


class FakeAudio:
	extends RefCounted

	var whip_plain := 0
	var whip_scaled: Array[float] = []

	func play_whip() -> void:
		whip_plain += 1

	func play_whip_scaled(pitch_scale: float) -> void:
		whip_scaled.append(pitch_scale)

	func stop_whip() -> void:
		pass


class FakeImpactEffects:
	extends RefCounted

	var explosions: Array = []
	var particles: Array = []

	func create_energy_explosion(pos: Vector2, scale: float, intensity: float) -> void:
		explosions.append({"pos": pos, "scale": scale, "intensity": intensity})

	func spawn_paddle_hit_particles(pos: Vector2, _is_player: bool, ball_vel: Vector2, intensity: float) -> void:
		particles.append({"pos": pos, "vel": ball_vel, "intensity": intensity})


class FakeBallEffects:
	extends RefCounted

	var pulses: Array = []

	func register_hit_pulse(pos: Vector2, velocity: Vector2, intensity: float, kind: String) -> void:
		pulses.append({"pos": pos, "vel": velocity, "intensity": intensity, "kind": kind})


class FakeCrackAudio:
	extends RefCounted

	var cracks: Array[float] = []
	var paddle_hits := 0

	func play_whipcrack(volume: float) -> void:
		cracks.append(volume)

	func play_paddle_hit() -> void:
		paddle_hits += 1


var _failures: Array[String] = []
var _draw_canvas: Node2D = null
var _draw_renderer: Object = null
var _draw_context: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_enraged_cycle_timing()
	_test_enraged_tops_spread()
	_test_enraged_launch_feedback()
	_test_chained_contacts_do_not_compound()
	_test_calm_tops_keep_random_deflection()
	_test_player_lane_keeps_bossward_rebound()
	_test_owner_registration_and_cleanup()
	_test_enraged_bank_shot_full_ball_path()
	_test_enraged_whip_full_ball_path()
	_test_enraged_whip_sound_cadence()
	_test_enraged_card_tooltip()
	await _test_enraged_top_drawing()
	if _failures.is_empty():
		print("stage1_dalji_enraged_skill_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# ---------------------------------------------------------------- fixtures
func _top_ctx(width: float, boss_x: float, enraged: bool) -> Dictionary:
	var ctx := {
		"current_stage": 1,
		"width": width,
		"height": 750.0,
		"boss_pos": Vector2(boss_x, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_hitbox_height": 40.0,
		# 공이 비활성이라 팽이 배치 측정 중 공 충돌이 끼어들지 않는다.
		"ball_active": false,
		"ball_size": 28.6,
	}
	if enraged:
		ctx["enraged_boss_active"] = true
	return ctx


func _idle_scene() -> Dictionary:
	return {"ball_pos": Vector2(-500.0, -500.0), "ball_vel": Vector2.ZERO}


func _freeze_frames(state: Object, ctx: Dictionary) -> int:
	var frames := 0
	while frames < 400 and bool(state.get_ai_context()["stage1_dalji_spinning_top_freeze_active"]):
		state.update_and_collide(1.0, _idle_scene(), ctx, {})
		frames += 1
	return frames


# 분노 팽이 시전이 끝난(4개 모두 친) 상태에 팽이를 직접 놓는다.
func _bank_state(width: float, positions: Array) -> Object:
	var state: Object = SpinningTop.new()
	state.active = true
	state.timer_frames = 200.0
	state.enraged_activation = true
	state.per_hit_whip_frames = SpinningTop.ENRAGED_PER_HIT_WHIP_FRAMES
	state.field_width = width
	var tops: Array = []
	for pos: Vector2 in positions:
		tops.append({
			"x": pos.x, "y": pos.y, "vx": 0.0, "vy": 0.0, "rotation": 0.0, "rotation_speed": 20.0,
			"tilt": 0.0, "alpha": 255.0, "whip_phase": "spinning", "zigzag_timer": 1.0, "speed_boost": 0.0,
			"boost_timer": 0.0, "launch_boost": false, "is_golden": false, "star_spawned": false,
			"launched": true, "enraged": true,
		})
	state.tops = tops
	state.hit_index = tops.size()
	return state


func _contact(state: Object, top_index: int, ball_vel: Vector2, width: float, deps: Dictionary = {}) -> Dictionary:
	var top: Dictionary = state.tops[top_index]
	var scene := {"ball_pos": Vector2(float(top["x"]), float(top["y"]) + 8.0), "ball_vel": ball_vel}
	var ctx := {"current_stage": 1, "width": width, "height": 750.0, "ball_active": true, "ball_size": 28.6}
	return state.update_and_collide(1.0, scene, ctx, deps)


func _lane(state: Object) -> Dictionary:
	return state.get_bank_shot_snapshot()


func _make_ball(width: float) -> BallFixture:
	var ball := BallFixture.new(width)
	ball.context["selected_character_type"] = "smasher"
	ball.context["current_msec"] = 1000
	ball.context["last_hit_by"] = "player"
	ball.deps["paddle_bounce_controller"] = PaddleBounceController.new()
	ball.deps["paddle_bounce_state"] = PaddleBounceState.new()
	ball.deps["runtime_perk_state"] = FakePerkState.new()
	return ball


func _attach(ball: BallFixture, key: String, module: Object) -> void:
	ball.deps[key] = module
	ball.registry.modules[key] = module


func _tick(ball: BallFixture) -> Dictionary:
	ball.stepper.last_result = {}
	var update: Dictionary = ball.controller.update(1.0 / 60.0, ball.context, ball.deps)
	ball.context.merge(update.get("snapshot", {}), true)
	return {"event": str(ball.stepper.last_result.get("event", "")), "side": str(ball.stepper.last_result.get("side", "")), "id": str(ball.stepper.last_result.get("obstacle_id", "")), "score": str(update.get("score_event", ""))}


# ---------------------------------------------------------------- 팽이치기 주기
func _test_enraged_cycle_timing() -> void:
	seed(20261005)
	var calm: Object = SpinningTop.new()
	var calm_ctx := _top_ctx(760.0, 330.0, false)
	_expect(calm.activate(calm_ctx, {}), "calm spinning top should activate")
	_expect_close(float(calm.per_hit_whip_frames), SpinningTop.PER_HIT_WHIP_FRAMES, "a calm cast keeps the 36-frame whip cycle")
	var calm_frames := _freeze_frames(calm, calm_ctx)
	var enraged: Object = SpinningTop.new()
	var enraged_ctx := _top_ctx(760.0, 330.0, true)
	_expect(enraged.activate(enraged_ctx, {}), "enraged spinning top should activate")
	_expect(enraged.tops.size() == 4, "an enraged cast still spawns four tops")
	_expect_close(float(enraged.per_hit_whip_frames), SpinningTop.ENRAGED_PER_HIT_WHIP_FRAMES, "an enraged cast whips each top in 12 frames")
	_expect_close(SpinningTop.PER_HIT_WHIP_FRAMES / SpinningTop.ENRAGED_PER_HIT_WHIP_FRAMES, 3.0, "the enraged whip cycle is three times faster than the calm cycle")
	var draw: Dictionary = enraged.get_draw_context()
	_expect_close(float(draw.get("stage1_spinning_top_whip_frames", -1.0)), SpinningTop.ENRAGED_PER_HIT_WHIP_FRAMES, "the draw context publishes the enraged whip cycle for the paengi sprite")
	_expect(bool(draw.get("stage1_spinning_top_enraged", false)), "the draw context publishes the enraged cast flag")
	var enraged_frames := _freeze_frames(enraged, enraged_ctx)
	_expect(absi(calm_frames - 72) <= 1, "the calm two-top cast keeps Dalji planted 72 frames (got %d)" % calm_frames)
	_expect(absi(enraged_frames - 48) <= 1, "the enraged four-top cast keeps Dalji planted only 48 frames (got %d)" % enraged_frames)
	_expect(enraged_frames < calm_frames, "the enraged cast frees Dalji sooner than the calm cast (%d vs %d)" % [enraged_frames, calm_frames])
	# 첫 주기 6프레임: 분노 팽이 시트는 절반(16/32)까지 간다. 평상이면 6/36(5/32).
	var probe: Object = SpinningTop.new()
	probe.activate(enraged_ctx, {})
	for _i in range(6):
		probe.update_and_collide(1.0, _idle_scene(), enraged_ctx, {})
	_expect(int(probe.get_paengi_sprite_frame_index()) == 16, "the enraged paengi sheet reaches frame 16 of 32 halfway through its 12-frame cycle (got %d)" % int(probe.get_paengi_sprite_frame_index()))
	_expect_close(HighframeRenderer.paengi_progress({"stage1_spinning_top_whip_timer": 6.0, "stage1_spinning_top_whip_frames": 12.0}), 0.5, "the high-frame paengi progress follows the published enraged cycle")
	_expect_close(HighframeRenderer.paengi_progress({"stage1_spinning_top_whip_timer": 6.0}), 1.0 - 6.0 / 36.0, "the high-frame paengi progress keeps the 36-frame default without the key")


# ---------------------------------------------------------------- 판 전체 분포
func _launch_spread(width: float, boss_x: float, enraged: bool, seed_value: int) -> Array:
	seed(seed_value)
	var state: Object = SpinningTop.new()
	var ctx := _top_ctx(width, boss_x, enraged)
	state.activate(ctx, {})
	var launch_frame := {}
	var landed := {}
	var last_vx_sign := {}
	var bounced := {}
	var boost := int(SpinningTop.ENRAGED_LAUNCH_BOOST_FRAMES) if enraged else int(SpinningTopMotion.LAUNCH_BOOST_FRAMES)
	for frame in range(1, 170):
		state.update_and_collide(1.0, _idle_scene(), ctx, {})
		for i in range(state.tops.size()):
			var top: Dictionary = state.tops[i]
			if bool(top.get("launched", false)) and not launch_frame.has(i):
				launch_frame[i] = frame
			# 발사 미끄러짐 동안 가로 속도의 방향은 바뀌지 않아야 한다(옆 벽 여백 밖에서 출발하면 첫 틱들에 좌우로 튄다).
			if launch_frame.has(i) and not landed.has(i) and top.has("enraged_target") and float(top.get("boost_timer", 0.0)) > 0.0:
				var vx := float(top.get("vx", 0.0))
				if absf(vx) > 0.5:
					if last_vx_sign.has(i) and signf(vx) != float(last_vx_sign[i]):
						bounced[i] = true
					last_vx_sign[i] = signf(vx)
			if launch_frame.has(i) and not landed.has(i) and frame >= int(launch_frame[i]) + boost:
				landed[i] = {
					"pos": Vector2(float(top.get("x", 0.0)), float(top.get("y", 0.0))),
					"target": top.get("enraged_target", Vector2.INF),
					"bounced": bool(bounced.get(i, false)),
				}
		if landed.size() == state.tops.size():
			break
	var rows: Array = []
	for i in range(state.tops.size()):
		rows.append(landed.get(i, {}))
	return rows


func _test_enraged_tops_spread() -> void:
	# [판 폭, 보스 패들 x, 시드]: 가운데·왼쪽 벽·오른쪽 벽 보스(1334), 레거시 760.
	for spec: Array in [[1334.0, 617.0, 61], [1334.0, 20.0, 62], [1334.0, 1214.0, 63], [760.0, 330.0, 64]]:
		var width: float = spec[0]
		var label := "W%d boss_x %d" % [int(width), int(spec[1])]
		var rows := _launch_spread(width, float(spec[1]), true, int(spec[2]))
		var xs: Array[float] = []
		for i in range(rows.size()):
			var row: Dictionary = rows[i]
			if row.is_empty():
				continue
			var pos: Vector2 = row["pos"]
			var target: Vector2 = row["target"]
			xs.append(pos.x)
			_expect(target != Vector2.INF, "%s top %d carries its spread target" % [label, i])
			var slot_x: float = width * float(SpinningTop.ENRAGED_TARGET_X_RATIOS[i])
			_expect(absf(target.x - slot_x) <= width * SpinningTop.ENRAGED_TARGET_JITTER_X_RATIO + 0.5, "%s top %d aims at its 1/8-column slot (%.0f vs %.0f)" % [label, i, target.x, slot_x])
			_expect(pos.distance_to(target) <= width * 0.04, "%s top %d lands on its spread slot (%.0f,%.0f vs %.0f,%.0f)" % [label, i, pos.x, pos.y, target.x, target.y])
			_expect(pos.y >= 750.0 * 0.25 and pos.y <= 750.0 * 0.65, "%s top %d stays in the middle band (y %.0f)" % [label, i, pos.y])
			_expect(not bool(row.get("bounced", false)), "%s top %d glides straight to its slot without bouncing off the side wall" % [label, i])
		_expect(xs.size() == 4, "%s all four enraged tops finish their launch inside the skill window (%d)" % [label, xs.size()])
		if xs.size() != 4:
			continue
		var left := 0
		var lowest := xs[0]
		var highest := xs[0]
		for x: float in xs:
			if x < width * 0.5:
				left += 1
			lowest = minf(lowest, x)
			highest = maxf(highest, x)
		_expect(left == 2, "%s two tops land on each half (left %d)" % [label, left])
		_expect(highest - lowest >= width * 0.6, "%s enraged tops spread across at least 60%% of the field (%.0f of %.0f)" % [label, highest - lowest, width])
	var calm_rows := _launch_spread(1334.0, 617.0, false, 65)
	var calm_xs: Array[float] = []
	for row: Dictionary in calm_rows:
		if not row.is_empty():
			calm_xs.append(Vector2(row["pos"]).x)
	var calm_span := absf(calm_xs[1] - calm_xs[0]) if calm_xs.size() == 2 else -1.0
	_expect(calm_span >= 0.0 and calm_span < 1334.0 * 0.35, "calm tops keep their short skid near the boss (span %.0f)" % calm_span)


func _test_enraged_launch_feedback() -> void:
	seed(20261010)
	var state: Object = SpinningTop.new()
	var ctx := _top_ctx(1334.0, 617.0, true)
	var impacts := FakeImpactEffects.new()
	state.activate(ctx, {"impact_effects": impacts})
	for _i in range(4):
		state.update_and_collide(1.0, _idle_scene(), ctx, {"impact_effects": impacts})
	_expect(int(state.debug_enraged_launch_count) == 1, "the first enraged strike launches one spread top (%d)" % int(state.debug_enraged_launch_count))
	_expect(impacts.explosions.size() == 1 and is_equal_approx(float(impacts.explosions[0]["scale"]), SpinningTop.ENRAGED_LAUNCH_IMPACT_SCALE), "the enraged strike bursts bigger than the calm strike")
	if impacts.particles.size() == 1:
		var launch_vel: Vector2 = impacts.particles[0]["vel"]
		var top: Dictionary = state.tops[0]
		_expect(launch_vel.dot(Vector2(float(top["enraged_target"].x), float(top["enraged_target"].y)) - Vector2(667.0 - 60.0, 85.0)) > 0.0, "the strike sparks fly along the launch toward the slot")
	else:
		_expect(false, "the enraged strike spawns one directed spark burst (%d)" % impacts.particles.size())


# ---------------------------------------------------------------- 뱅크샷 규칙(단위)
func _test_chained_contacts_do_not_compound() -> void:
	seed(20261006)
	var state := _bank_state(1334.0, [Vector2(300.0, 300.0), Vector2(700.0, 300.0), Vector2(1000.0, 300.0)])
	var audio := FakeCrackAudio.new()
	var effects := FakeBallEffects.new()
	var first := _contact(state, 0, Vector2(0.0, -10.0), 1334.0, {"audio": audio, "ball_effects": effects})
	var first_vel := _get_vector2(first, "ball_vel", Vector2.ZERO)
	_expect(bool(first.get("stage1_dalji_spinning_top_bank_shot", false)), "an enraged top contact arms the bank shot")
	_expect_close(first_vel.length(), 10.0 * SpinningTop.ENRAGED_TOP_BALL_SPEED_MULT, "the first enraged top contact speeds the ball up x1.5 like Linked Tops")
	var side := str(_lane(state).get("pending_wall_boost_side", ""))
	_expect(side in ["left", "right"], "the contact arms a wall side (%s)" % side)
	_expect(first_vel.y > 0.0 and signf(first_vel.x) == (-1.0 if side == "left" else 1.0), "the armed ball leaves toward its wall, diving first from the upper half (%s)" % str(first_vel))
	_expect_close(float(_lane(state).get("wall_rebound_mult", 0.0)), BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "a fresh contact keeps the +30 percent wall boost")
	var placed := _get_vector2(first, "ball_pos", Vector2.INF)
	_expect(placed != Vector2.INF and placed.distance_to(Vector2(300.0, 300.0)) > SpinningTop.TOP_RADIUS + 14.3, "the ball is placed outside the top along its launch (%.1f px)" % placed.distance_to(Vector2(300.0, 300.0)))
	_expect(audio.cracks.size() == 1 and effects.pulses.size() == 1 and str(effects.pulses[0]["kind"]) == "dalji_vision_chain_top", "the bank shot cracks and pulses like Linked Tops")
	var again := _contact(state, 0, first_vel, 1334.0)
	_expect(again.is_empty(), "the same top cannot re-arm the ball during its collision cooldown")
	var second := _contact(state, 1, first_vel, 1334.0)
	var second_vel := _get_vector2(second, "ball_vel", Vector2.ZERO)
	_expect_close(second_vel.length(), first_vel.length(), "a second top contact before the wall only re-aims (no second x1.5)")
	_expect_close(float(_lane(state).get("wall_rebound_mult", 0.0)), BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "the re-aimed ball keeps its unspent wall boost")
	_expect_close(float(_lane(state).get("pending_pre_hit_speed", 0.0)), 10.0, "the lane remembers the first pre-top speed")
	var wall_side := str(_lane(state).get("pending_wall_boost_side", ""))
	var wall: Dictionary = state.consume_wall_rebound_speed_boost(second_vel, wall_side, second_vel.length(), 1.0)
	var wall_vel := _get_vector2(wall, "ball_vel", Vector2.ZERO)
	_expect_close(wall_vel.length(), first_vel.length() * BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "the first wall adds +30 percent once")
	_expect(wall_vel.y > 0.0, "the enraged wall rebound goes toward the player (%s)" % str(wall_vel))
	_expect(state.get_boosted_ball_speed_cap() > 0.0 and str(_lane(state).get("pending_wall_boost_side", "x")) == "", "after the wall the cap window stays open and nothing is pending")
	var third := _contact(state, 2, wall_vel, 1334.0)
	var third_vel := _get_vector2(third, "ball_vel", Vector2.ZERO)
	_expect_close(third_vel.length(), wall_vel.length(), "a top contact after the wall boost re-aims without x1.5")
	_expect_close(float(_lane(state).get("wall_rebound_mult", 0.0)), 1.0, "a top contact after the wall boost arms no second wall boost")
	var third_side := str(_lane(state).get("pending_wall_boost_side", ""))
	var second_wall: Dictionary = state.consume_wall_rebound_speed_boost(third_vel, third_side, third_vel.length(), 1.0)
	_expect_close(_get_vector2(second_wall, "ball_vel", Vector2.ZERO).length(), wall_vel.length(), "the ball never exceeds x1.5 x 1.3 of its pre-top speed")


func _test_calm_tops_keep_random_deflection() -> void:
	seed(20261007)
	var state := _bank_state(760.0, [Vector2(300.0, 300.0)])
	state.enraged_activation = false
	var top: Dictionary = state.tops[0]
	top.erase("enraged")
	state.tops[0] = top
	var result := _contact(state, 0, Vector2(0.0, -10.0), 760.0)
	_expect(bool(result.get("stage1_dalji_spinning_top_hit", false)), "a calm top contact still deflects the ball")
	_expect(not result.has("ball_pos") and not bool(result.get("stage1_dalji_spinning_top_bank_shot", false)), "a calm top contact does not take the bank-shot path")
	_expect_close(_get_vector2(result, "ball_vel", Vector2.ZERO).length(), 10.0, "a calm top contact keeps the ball speed (random direction)")
	_expect_close(float(result.get("ball_impact_boost", -1.0)), SpinningTop.HIT_IMPACT_BOOST, "a calm top contact keeps its impact boost reset")
	_expect(str(_lane(state).get("pending_wall_boost_side", "x")) == "" and state.get_boosted_ball_speed_cap() == 0.0, "a calm top contact never arms the wall lane")


func _test_player_lane_keeps_bossward_rebound() -> void:
	var player_state: Object = DaljiVisionChosikState.new()
	var player_lane: Object = player_state.get("_bank_shot")
	_expect(not bool(player_lane.rebound_toward_player), "the player's Linked Tops lane keeps the bossward rebound")
	player_lane.arm("left", 15.0, 10.0, 0.5, Vector2(300.0, 300.0), 760.0)
	var rebound: Dictionary = player_lane.consume_wall_rebound_speed_boost(Vector2(-15.0, 0.0), "left", 15.0, 1.0)
	_expect(_get_vector2(rebound, "ball_vel", Vector2.ZERO).y < 0.0, "Linked Tops still rebounds toward the boss (up)")
	var boss_state: Object = SpinningTop.new()
	var boss_lane: Object = boss_state.get("_bank_shot")
	_expect(bool(boss_lane.rebound_toward_player), "the enraged Dalji lane rebounds toward the player")
	boss_lane.arm("left", 15.0, 10.0, 0.5, Vector2(300.0, 300.0), 760.0)
	var boss_rebound: Dictionary = boss_state.consume_wall_rebound_speed_boost(Vector2(-15.0, 0.0), "left", 15.0, 1.0)
	var boss_vel := _get_vector2(boss_rebound, "ball_vel", Vector2.ZERO)
	_expect(boss_vel.y > 0.0 and boss_vel.x > 0.0, "the enraged Dalji wall rebound goes down and away from the wall (%s)" % str(boss_vel))
	_expect_close(boss_vel.length(), 15.0 * BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "the enraged Dalji wall rebound adds +30 percent")
	_expect(bool(boss_rebound.get("stage1_dalji_spinning_top_wall_rebound_boosted", false)), "the boss rebound carries its tag")


func _test_owner_registration_and_cleanup() -> void:
	var state: Object = SpinningTop.new()
	_expect(BallWallBankShotLane.BANK_SHOT_OWNER_DEP_KEYS.has("stage1_dalji_spinning_top_skill_state"), "the spinning top state is a registered bank-shot owner key")
	for method_name: String in LANE_METHODS:
		var owners: Array = BallWallBankShotLane.owners({"stage1_dalji_spinning_top_skill_state": state}, method_name)
		_expect(owners.size() == 1 and owners[0] == state, "the ball path discovers the spinning top state for %s" % method_name)
	var lane: Object = state.get("_bank_shot")
	lane.arm("right", 15.0, 10.0, 0.5, Vector2(300.0, 300.0), 760.0)
	_expect(state.get_boosted_ball_speed_cap() > 0.0, "precondition: arming opens the boosted cap window")
	_expect_close(state.consume_boss_guard_wall_speed_restore_effective_speed(), 0.0, "a boss guard never restores an enraged-top ball")
	state.end_pending_wall_bank_shot()
	_expect(not bool(lane.is_pending()) and state.get_boosted_ball_speed_cap() == 0.0, "a foreign contact closes the enraged lane and its cap window")
	state.activate(_top_ctx(760.0, 330.0, true), {})
	lane.arm("left", 15.0, 10.0, 0.5, Vector2(300.0, 300.0), 760.0)
	state.reset_round()
	_expect(not bool(state.enraged_activation) and is_equal_approx(float(state.per_hit_whip_frames), SpinningTop.PER_HIT_WHIP_FRAMES), "reset_round clears the enraged cast")
	_expect(not bool(lane.is_pending()) and state.get_boosted_ball_speed_cap() == 0.0, "reset_round clears the enraged lane")


# ---------------------------------------------------------------- 뱅크샷(실 공 업데이트)
func _test_enraged_bank_shot_full_ball_path() -> void:
	seed(20261008)
	var ball := _make_ball(1334.0)
	var state := _bank_state(1334.0, [Vector2(667.0, 300.0)])
	_attach(ball, "stage1_dalji_spinning_top_skill_state", state)
	ball.context["ball_pos"] = Vector2(667.0, 400.0)
	ball.context["ball_vel"] = Vector2(0.0, -10.0)
	ball.context["ball_impact_boost"] = 1.0
	var armed_frame := -1
	var armed_speed := 0.0
	var armed_side := ""
	var dived := false
	var rose := false
	var resolve := ""
	var resolve_before := Vector2.ZERO
	var resolve_after := Vector2.ZERO
	for frame in range(200):
		var before: Vector2 = ball.context.ball_vel
		var was_pending := str(_lane(state).get("pending_wall_boost_side", "")) != ""
		var row := _tick(ball)
		var pending_side := str(_lane(state).get("pending_wall_boost_side", ""))
		var vel: Vector2 = ball.context.ball_vel
		if armed_frame < 0 and pending_side != "":
			armed_frame = frame
			armed_speed = vel.length()
			armed_side = pending_side
		elif armed_frame >= 0 and pending_side != "":
			dived = dived or vel.y > 0.5
			rose = rose or vel.y < -0.5
		if armed_frame >= 0 and was_pending and pending_side == "":
			resolve = "%s/%s%s" % [row.event, row.side, row.id]
			resolve_before = before
			resolve_after = vel
			break
		if row.score != "":
			break
	_expect(armed_frame >= 0, "the real ball update arms the enraged bank shot on the top contact")
	_expect_close(armed_speed, 15.0, "the real ball path keeps the x1.5 top speed through the speed limits", 0.3)
	_expect(dived and rose, "the armed ball curves on the real path: it dives first, then rises into the wall (dived=%s rose=%s)" % [str(dived), str(rose)])
	# 넓은 판에서는 그 쪽 벽 앞의 액티브 아이템 트레이가 벽을 대신한다(벽 뱅크샷 규칙 "슬롯도 벽처럼").
	var resolved_at_side := resolve == "wall/" + armed_side or (resolve.begins_with("hud_obstacle/") and HudDwell.is_item_tray(resolve.trim_prefix("hud_obstacle/")))
	_expect(resolved_at_side, "the lane resolves at its own wall or that wall's item tray (%s, armed %s)" % [resolve, armed_side])
	_expect(resolve_after.y > 0.0, "the first wall sends the ball down toward the player (%s)" % str(resolve_after))
	_expect_close(resolve_after.length() / maxf(0.001, resolve_before.length()), BallWallBankShotLane.WALL_REBOUND_SPEED_MULT, "the first wall adds +30 percent on the real path", 0.05)
	_expect(bool(ball.context.get("stage1_dalji_spinning_top_wall_rebound_boosted", false)), "the real wall path publishes the enraged tag")
	_expect(state.get_boosted_ball_speed_cap() > 0.0, "the cap window stays open after the wall")
	# 플레이어 받아치기: 실 paddle_bounce_post_hit_handler 경로가 레인과 캡 창을 닫는다.
	var player_pos: Vector2 = ball.context.player_pos
	var paddle_size: Vector2 = ball.context.get("player_paddle_size", Vector2(155.0, 50.0))
	ball.context["ball_pos"] = Vector2(player_pos.x + paddle_size.x * 0.5, player_pos.y - 14.3 - 30.0)
	ball.context["ball_vel"] = Vector2(0.0, 8.0)
	var event := ""
	for _frame in range(12):
		event = str(_tick(ball).event)
		if event == "player_paddle":
			break
	_expect(event == "player_paddle", "the player paddle returns the enraged-top ball (%s)" % event)
	_expect(state.get_boosted_ball_speed_cap() == 0.0 and str(_lane(state).get("pending_wall_boost_side", "x")) == "", "a player return closes the enraged lane and its cap window")
	# 내려오는 공(보스 반환이 팽이를 지날 때): 연환팽이처럼 팽이 반경 밖 발사 방향에 놓여야 팽이와 겹친 채 출발하지 않는다.
	seed(20261011)
	var down_ball := _make_ball(1334.0)
	var down_state := _bank_state(1334.0, [Vector2(667.0, 300.0)])
	_attach(down_ball, "stage1_dalji_spinning_top_skill_state", down_state)
	down_ball.context["ball_pos"] = Vector2(667.0, 200.0)
	down_ball.context["ball_vel"] = Vector2(0.0, 10.0)
	down_ball.context["ball_impact_boost"] = 1.0
	var gap := -1.0
	for _frame in range(30):
		_tick(down_ball)
		if str(_lane(down_state).get("pending_wall_boost_side", "")) != "":
			var top_now: Dictionary = down_state.tops[0]
			gap = Vector2(down_ball.context.ball_pos).distance_to(Vector2(float(top_now["x"]), float(top_now["y"])))
			break
	_expect(gap >= SpinningTop.TOP_RADIUS + 14.3, "a descending ball leaves the enraged top from outside its radius (gap %.1f)" % gap)


# ---------------------------------------------------------------- 상모돌리기(실 공 업데이트)
func _whip_boss_hit(enraged: bool) -> Dictionary:
	var ball := _make_ball(760.0)
	var whip: Object = WhipState.new()
	var cooldown: Object = CooldownState.new()
	# 효과 경로 갱신(실전은 battle_effects_update_controller): 분노 전투 플래그는 카드 소유자가 받는다.
	cooldown.update(1.0, {"current_stage": 1, "ball_active": true, "enraged_boss_active": enraged}, {})
	cooldown.reset_slot_cooldown("whip")
	_attach(ball, "stage1_dalji_whip_skill_state", whip)
	_attach(ball, "stage1_dalji_boss_skill_cooldown_state", cooldown)
	var boss_pos: Vector2 = ball.context.boss_pos
	ball.context["ball_pos"] = Vector2(boss_pos.x + 50.0, 260.0)
	ball.context["ball_vel"] = Vector2(0.0, -9.0)
	ball.context["ball_impact_boost"] = 1.0
	var hit_frame := -1
	var cast_vel := Vector2.ZERO
	var max_abs_vx := 0.0
	var min_vy := INF
	var max_vy := -INF
	var phase := -1.0
	var vy_sum := 0.0
	var vy_count := 0
	for frame in range(90):
		var row := _tick(ball)
		var vel: Vector2 = ball.context.ball_vel
		if hit_frame < 0:
			if row.event == "boss_paddle":
				hit_frame = frame
				cast_vel = vel
			continue
		max_abs_vx = maxf(max_abs_vx, absf(vel.x))
		min_vy = minf(min_vy, vel.y)
		max_vy = maxf(max_vy, vel.y)
		vy_sum += vel.y
		vy_count += 1
		if frame - hit_frame >= 30:
			phase = float(whip.wave_phase)
			break
	return {
		"hit_frame": hit_frame, "cast_vel": cast_vel, "active": bool(whip.active), "enraged_cast": bool(whip.enraged_cast),
		"max_abs_vx": max_abs_vx, "min_vy": min_vy, "max_vy": max_vy, "mean_vy": vy_sum / float(maxi(1, vy_count)), "phase": phase,
		"context_flag": bool(ball.context.get("enraged_boss_active", false)),
	}


func _test_enraged_whip_full_ball_path() -> void:
	seed(20261009)
	var calm := _whip_boss_hit(false)
	seed(20261009)
	var enraged := _whip_boss_hit(true)
	_expect(int(calm["hit_frame"]) >= 0 and int(enraged["hit_frame"]) >= 0, "both runs reach the real boss paddle (%d / %d)" % [int(calm["hit_frame"]), int(enraged["hit_frame"])])
	_expect(not bool(enraged["context_flag"]), "precondition: the ball-path context carries no enraged flag, so the cast must read the card owner")
	_expect(bool(enraged["active"]) and bool(enraged["enraged_cast"]), "an enraged-battle boss hit casts the enraged 상모돌리기")
	_expect(bool(calm["active"]) and not bool(calm["enraged_cast"]), "a calm-battle boss hit casts the calm 상모돌리기")
	var calm_vy: float = Vector2(calm["cast_vel"]).y
	var enraged_vy: float = Vector2(enraged["cast_vel"]).y
	_expect(calm_vy > 0.0 and enraged_vy > 0.0, "both casts send the ball down (%.2f / %.2f)" % [calm_vy, enraged_vy])
	# 시전 프레임은 보스 타격 부스트·속도 상한이 두 시전을 같은 속도로 깎는다. 그 뒤 실제로 내려오는 속도를 비교한다.
	_expect(float(enraged["min_vy"]) >= float(calm["min_vy"]) * WhipState.ENRAGED_WHIP_SPEED_MULT - 0.05, "the enraged descent never drops below 1.3x the calm descent floor (%.2f vs %.2f)" % [float(enraged["min_vy"]), float(calm["min_vy"])])
	var descent_ratio := float(enraged["mean_vy"]) / maxf(0.001, float(calm["mean_vy"]))
	_expect(descent_ratio >= 1.2 and descent_ratio <= 1.4, "the enraged ball comes down about 30 percent faster on the real path (ratio %.2f, %.2f vs %.2f)" % [descent_ratio, float(enraged["mean_vy"]), float(calm["mean_vy"])])
	_expect_close(float(enraged["phase"]), 30.0 * WhipState.WHIP_WAVE_SPEED * WhipState.ENRAGED_WHIP_SPEED_MULT, "the enraged sway cycles 1.3x faster", 0.05)
	_expect_close(float(calm["phase"]), 30.0 * WhipState.WHIP_WAVE_SPEED, "the calm sway cycle is unchanged", 0.05)
	_expect(float(enraged["max_abs_vx"]) > WhipState.WHIP_WAVE_AMPLITUDE * 1.25 and float(enraged["max_abs_vx"]) <= WhipState.WHIP_WAVE_AMPLITUDE * WhipState.ENRAGED_WHIP_SPEED_MULT + 0.01, "the enraged sway speed is 1.3x (max |vx| %.2f)" % float(enraged["max_abs_vx"]))
	_expect(float(calm["max_abs_vx"]) <= WhipState.WHIP_WAVE_AMPLITUDE + 0.01, "the calm sway speed is unchanged (max |vx| %.2f)" % float(calm["max_abs_vx"]))
	_expect(float(enraged["min_vy"]) >= WhipState.MIN_ACTIVE_DOWNWARD_SPEED * WhipState.ENRAGED_WHIP_SPEED_MULT - 0.01 and float(enraged["max_vy"]) <= WhipState.MAX_ACTIVE_DOWNWARD_SPEED * WhipState.ENRAGED_WHIP_SPEED_MULT + 0.01, "the enraged descent stays in the 1.3x band (%.2f..%.2f)" % [float(enraged["min_vy"]), float(enraged["max_vy"])])


func _whip_sound_run(enraged: bool) -> FakeAudio:
	var audio := FakeAudio.new()
	var whip: Object = WhipState.new()
	var cooldown: Object = CooldownState.new()
	cooldown.update(1.0, {"current_stage": 1, "ball_active": true, "enraged_boss_active": enraged}, {})
	cooldown.reset_slot_cooldown("whip")
	var ctx := {"current_stage": 1}
	var cast: Dictionary = whip.register_boss_hit(Vector2(0.0, 10.0), ctx, {"audio": audio, "stage1_dalji_boss_skill_cooldown_state": cooldown})
	var vel: Vector2 = cast.get("ball_vel", Vector2.ZERO)
	audio.set_meta("cast_vy", vel.y)
	for _i in range(100):
		var step: Dictionary = whip.update_ball_motion(1.0, vel, ctx)
		vel = step.get("ball_vel", vel)
	return audio


func _test_enraged_whip_sound_cadence() -> void:
	var calm := _whip_sound_run(false)
	var enraged := _whip_sound_run(true)
	var calm_expected := 1 + int(100.0 * WhipState.WHIP_WAVE_SPEED / TAU)
	var enraged_expected := 1 + int(100.0 * WhipState.WHIP_WAVE_SPEED * WhipState.ENRAGED_WHIP_SPEED_MULT / TAU)
	_expect(calm.whip_plain == calm_expected and calm.whip_scaled.is_empty(), "a calm cast whooshes once per sway cycle at the normal cue (%d plain, %d scaled, expected %d)" % [calm.whip_plain, calm.whip_scaled.size(), calm_expected])
	_expect(enraged.whip_plain == 0 and enraged.whip_scaled.size() == enraged_expected, "an enraged cast whooshes 1.3x as often through the scaled cue (%d scaled, expected %d)" % [enraged.whip_scaled.size(), enraged_expected])
	_expect_close(float(enraged.get_meta("cast_vy", 0.0)) / maxf(0.001, float(calm.get_meta("cast_vy", 0.0))), WhipState.ENRAGED_WHIP_SPEED_MULT, "the enraged cast itself sends the ball down 1.3x faster", 0.001)
	var pitch_ok := not enraged.whip_scaled.is_empty()
	for pitch: float in enraged.whip_scaled:
		pitch_ok = pitch_ok and is_equal_approx(pitch, WhipState.ENRAGED_WHIP_SOUND_PITCH)
	_expect(pitch_ok, "every enraged whoosh plays at pitch %.2f" % WhipState.ENRAGED_WHIP_SOUND_PITCH)
	var cycle_sec := TAU / (WhipState.WHIP_WAVE_SPEED * WhipState.ENRAGED_WHIP_SPEED_MULT * 60.0)
	_expect(WHIP_SAMPLE_SEC / WhipState.ENRAGED_WHIP_SOUND_PITCH <= cycle_sec + 0.002, "the pitched whoosh sample fits inside the faster sway cycle (%.3f vs %.3f s)" % [WHIP_SAMPLE_SEC / WhipState.ENRAGED_WHIP_SOUND_PITCH, cycle_sec])
	var scaled_args := -1
	var audio_script: Script = GameAudioScript
	for method: Dictionary in audio_script.get_script_method_list():
		if str(method.get("name", "")) == "play_whip_scaled":
			scaled_args = (method.get("args", []) as Array).size()
	_expect(scaled_args == 1, "GameAudio exposes play_whip_scaled(pitch) for the enraged whoosh (args %d)" % scaled_args)


# ---------------------------------------------------------------- 분노 카드 설명
# 효과 경로가 갱신한 카드 소유자(쿨타임 상태)의 HUD 카드 -> 실제 툴팁 정보. 분노 전투면 두 카드 모두 분노 설명, 평상이면
# 원래 설명이고, 분노 설명은 여섯 언어로 번역된다(한글이 남으면 번역 누락).
func _test_enraged_card_tooltip() -> void:
	var renderer: Object = HudRenderer.new()
	var calm_text := {
		"spinning_top": "달지가 팽이를 소환합니다. 팽이에 닿은 공은 무작위 방향으로 튕깁니다.",
		"whip": "공을 휘감아 아래로 몰아붙입니다. 플레이어가 가드하면 즉시 멈춥니다.",
	}
	var enraged_text := {
		"spinning_top": HudRenderer.ENRAGED_SPINNING_TOP_DESCRIPTION,
		"whip": HudRenderer.ENRAGED_WHIP_DESCRIPTION,
	}
	for enraged: bool in [false, true]:
		var cooldown: Object = CooldownState.new()
		cooldown.update(1.0, {"current_stage": 1, "ball_active": true, "enraged_boss_active": enraged}, {})
		var skills: Array = cooldown.get_hud_context().get("stage1_dalji_boss_skill_hud_skills", [])
		_expect(skills.size() == 2, "the Dalji card rail carries both skills (%d)" % skills.size())
		for skill: Dictionary in skills:
			var id := str(skill.get("id", ""))
			var description := str(renderer._get_tooltip_info(skill).get("description", ""))
			var want := str(enraged_text.get(id, "")) if enraged else str(calm_text.get(id, ""))
			_expect(description == want, "the %s card tooltip shows the %s description (%s)" % [id, "enraged" if enraged else "calm", description])
	# 포르투갈어·러시아어는 항목이 없으면 영어로 대신 나온다. 영어가 아닌 언어는 영어와도 달라야 번역이 있는 것이다.
	var english := {}
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_ENGLISH)
	for text: String in [HudRenderer.ENRAGED_SPINNING_TOP_DESCRIPTION, HudRenderer.ENRAGED_WHIP_DESCRIPTION]:
		english[text] = LanguageSettings.translate_text(text)
	for language: String in [LanguageSettings.LANGUAGE_ENGLISH, LanguageSettings.LANGUAGE_CHINESE, LanguageSettings.LANGUAGE_JAPANESE, LanguageSettings.LANGUAGE_SPANISH, LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL, LanguageSettings.LANGUAGE_RUSSIAN]:
		LanguageSettings.set_test_locale_override(language)
		for text: String in [HudRenderer.ENRAGED_SPINNING_TOP_DESCRIPTION, HudRenderer.ENRAGED_WHIP_DESCRIPTION]:
			var translated := LanguageSettings.translate_text(text)
			var own_text := language == LanguageSettings.LANGUAGE_ENGLISH or translated != str(english[text])
			_expect(translated != text and own_text and not _has_hangul(translated), "%s translates the enraged Dalji card text (%s)" % [language, translated])
	LanguageSettings.set_test_locale_override("")


func _has_hangul(text: String) -> bool:
	for index in range(text.length()):
		var code := text.unicode_at(index)
		if code >= 0xAC00 and code <= 0xD7A3:
			return true
	return false


# ---------------------------------------------------------------- 분노 팽이 그리기
func _render_top(overrides: Dictionary) -> Dictionary:
	var top := {
		"x": 380.0, "y": 300.0, "vx": 0.0, "vy": 0.0, "rotation": 30.0, "rotation_speed": 32.0, "tilt": 0.0,
		"alpha": 255.0, "launched": true, "boost_timer": 0.0, "is_golden": false,
	}
	top.merge(overrides, true)
	return top


func _draw_quads(renderer: Object, tops: Array, extra: Dictionary) -> int:
	if _draw_canvas == null:
		_draw_canvas = Node2D.new()
		root.add_child(_draw_canvas)
		_draw_canvas.draw.connect(_on_draw)
	_draw_renderer = renderer
	_draw_context = {
		"stage1_spinning_top_active": true,
		"stage1_spinning_top_tops": tops,
		"stage1_spinning_top_whip_target_index": -1,
	}
	_draw_context.merge(extra, true)
	renderer.debug_enraged_aura_quads = 0
	_draw_canvas.queue_redraw()
	await process_frame
	await process_frame
	return int(renderer.debug_enraged_aura_quads)


func _on_draw() -> void:
	if _draw_renderer != null:
		_draw_renderer.draw(_draw_canvas, _draw_context, Vector2.ZERO)


func _test_enraged_top_drawing() -> void:
	var renderer: Object = SpinningTopRenderer.new()
	var moving := _render_top({"enraged": true, "vx": 20.0, "vy": 6.0})
	ImpactFlareTextureCache.reset_for_test()
	var cold: int = await _draw_quads(renderer, [moving], {})
	_expect(cold == 0 and ImpactFlareTextureCache.peek_glow_texture() == null, "before prewarm the enraged aura draws nothing and never bakes on the draw path (quads %d)" % cold)
	ImpactFlareTextureCache.prewarm()
	var full: int = await _draw_quads(renderer, [moving], {})
	_expect(full == 4, "a launching enraged top draws its two-layer comet trail, aura and hot core (quads %d)" % full)
	var slow: int = await _draw_quads(renderer, [_render_top({"enraged": true, "vx": 1.0, "vy": 0.6})], {})
	_expect(slow == 2, "a drifting enraged top keeps its aura without the trail (quads %d)" % slow)
	var lod: int = await _draw_quads(renderer, [moving], {"selected_character_type": "viper", "viper_jetpack_airborne": true})
	_expect(lod == 1, "static LOD keeps a reduced one-quad enraged aura (quads %d)" % lod)
	var calm: int = await _draw_quads(renderer, [_render_top({"vx": 20.0, "vy": 6.0})], {})
	_expect(calm == 0, "a calm top draws no enraged aura (quads %d)" % calm)


# ---------------------------------------------------------------- helpers
func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _expect_close(actual: float, expected: float, message: String, epsilon: float = 0.01) -> void:
	_expect(absf(actual - expected) <= epsilon, "%s (expected %.4f, got %.4f)" % [message, expected, actual])


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback
