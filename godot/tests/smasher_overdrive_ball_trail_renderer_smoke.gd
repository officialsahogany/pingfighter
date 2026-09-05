extends SceneTree

# 스매셔 오버드라이브 폭주 트레일 렌더러의 상태 로직 봉인(Opus 비주얼 레인).
# draw_* 는 실제 _draw 컨텍스트에서만 유효하므로, 여기서는 렌더와 분리된
# advance() 상태 전진만 검증한다: 히스토리 성장/캡, 킹크 스파크 스폰(중복 방지 +
# 상한), 스파크 수명 소멸, 비활성 시 트레일 소멸 + 페이드 감쇠, null 캔버스 no-op.

const SmasherOverdriveBallTrailRenderer := preload("res://scripts/ball/smasher_overdrive_ball_trail_renderer.gd")
const BattlePlayfieldBallDrawer := preload("res://scripts/core/battle_playfield_ball_drawer.gd")

var _failed := false


class FakeOverdriveState:
	var active := false
	var armed := false

	func is_active() -> bool:
		return active

	func is_armed() -> bool:
		return armed

	func get_snapshot() -> Dictionary:
		return {
			"smasher_overdrive_active": active,
			"smasher_overdrive_armed": armed,
			"smasher_overdrive_phase": "glide",
			"kink_serial": 0,
			"last_kink_event": {},
		}


class FakeRegistry:
	var instances: Dictionary = {}
	var get_instance_calls := 0

	func get_cached_instance(key: String):
		return instances.get(key, null)

	func get_instance(key: String):
		# 드로우 경로가 여기 오면 콜드 인스턴스화 트랩이다 — 호출을 센다.
		get_instance_calls += 1
		return instances.get(key, null)


func _init() -> void:
	_test_history_grows_and_caps()
	_test_kink_spark_dedup_and_cap()
	_test_spark_ages_out()
	_test_break_burst_captures_kink_geometry()
	_test_burst_shape_is_frame_stable()
	_test_armed_tell_envelope()
	_test_break_intensity_ramp()
	_test_drawer_publishes_armed_signal()
	_test_inactive_fades_and_drains()
	_test_null_canvas_is_noop()

	if _failed:
		quit(1)
		return
	print("smasher_overdrive_ball_trail_renderer_smoke: ok")
	quit(0)


func _test_history_grows_and_caps() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	for i in 5:
		r.advance(Vector2(float(i), 0.0), true, 0, Vector2(8.0, -6.0))
	_expect(r._history.size() == 5, "5 active frames should record 5 trail points")
	for i in 40:
		r.advance(Vector2(float(i), 1.0), true, 0, Vector2(8.0, -6.0))
	_expect(r._history.size() == SmasherOverdriveBallTrailRenderer.HISTORY_MAX, "trail history must cap at HISTORY_MAX")
	_expect(r._fade > 0.9, "sustained active frames should raise the fade envelope toward 1")


func _test_kink_spark_dedup_and_cap() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	# 첫 활성 프레임은 현재 serial 을 채택만 하고 스파크를 안 낸다.
	r.advance(Vector2.ZERO, true, 0, Vector2(8.0, -6.0))
	_expect(r._sparks.is_empty(), "adopting the first serial must not spawn a spurious spark")
	# serial 이 그대로면 스파크 없음.
	r.advance(Vector2.ZERO, true, 0, Vector2(8.0, -6.0))
	_expect(r._sparks.is_empty(), "an unchanged serial must not spawn a spark")
	# serial 증가 = 킹크 1회 = 스파크 1개.
	r.advance(Vector2(10.0, 0.0), true, 1, Vector2(8.0, -6.0))
	_expect(r._sparks.size() == 1, "a serial increment should spawn exactly one kink spark")
	# 상한 초과 스폰은 SPARK_MAX 로 유지.
	for s in range(2, 20):
		r.advance(Vector2(float(s), 0.0), true, s, Vector2(8.0, -6.0))
	_expect(r._sparks.size() <= SmasherOverdriveBallTrailRenderer.SPARK_MAX, "spark count must not exceed SPARK_MAX")


func _test_spark_ages_out() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	r.advance(Vector2.ZERO, true, 0, Vector2(8.0, -6.0))
	r.advance(Vector2.ZERO, true, 1, Vector2(8.0, -6.0))
	_expect(r._sparks.size() == 1, "break should have spawned a spark to age out")
	# 상수 구동: SPARK_LIFE 를 재튜닝해도 이 레그가 조용히 깨지지 않게 한다.
	for i in int(SmasherOverdriveBallTrailRenderer.SPARK_LIFE) + 1:
		r.advance(Vector2.ZERO, false, 1, Vector2(8.0, -6.0))
	_expect(r._sparks.is_empty(), "a spark must be removed once it exceeds SPARK_LIFE")


# 급전 폭발은 꺾임 각을 실제 기하로 그린다 — 상태가 실어 준 in/out heading 이
# 버스트에 그대로 실려야 V자 레이어가 진짜 꺾임을 그린다. heading 을 안 실으면
# 폭발은 나지만 방향 서사가 사라진다(무방향 방사형으로 퇴화).
func _test_break_burst_captures_kink_geometry() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	r.advance(Vector2.ZERO, true, 0, Vector2(8.0, -6.0))
	var incoming := Vector2(0.31, -0.95).normalized()
	var outgoing := Vector2(-0.56, -0.83).normalized()
	r.advance(Vector2(120.0, 300.0), true, 1, outgoing * 14.0, {
		"heading": outgoing,
		"incoming_heading": incoming,
	})
	_expect(r._sparks.size() == 1, "a break should spawn exactly one burst")
	var burst: Dictionary = r._sparks[0]
	_expect(
		burst.get("dir", Vector2.ZERO).dot(outgoing) > 0.999,
		"the burst must take its outgoing direction from the state's break heading"
	)
	_expect(
		burst.get("in_dir", Vector2.ZERO).dot(incoming) > 0.999,
		"the burst must carry the INCOMING heading so the break-angle V can be drawn"
	)
	# heading 신호가 없으면 V 는 그려질 수 없어야 한다(0 벡터로 폴백).
	var bare := SmasherOverdriveBallTrailRenderer.new()
	bare.advance(Vector2.ZERO, true, 0, Vector2(8.0, -6.0))
	bare.advance(Vector2(10.0, 10.0), true, 1, Vector2(8.0, -6.0))
	_expect(
		bare._sparks.size() == 1
		and bare._sparks[0].get("in_dir", Vector2.ONE) == Vector2.ZERO,
		"with no break event the burst must fall back to a directionless radial (no bogus V)"
	)


# 폭발 형태는 시드로 고정돼야 한다. 매 프레임 재추첨하면 방전 갈래가
# 지글거려 "한 번 터짐"이 아니라 노이즈로 읽힌다.
func _test_burst_shape_is_frame_stable() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	r.advance(Vector2.ZERO, true, 0, Vector2(8.0, -6.0))
	r.advance(Vector2(50.0, 50.0), true, 1, Vector2(8.0, -6.0))
	var seed_at_spawn: float = float(r._sparks[0].get("seed", -1.0))
	_expect(seed_at_spawn != -1.0, "a burst must carry a deterministic shape seed")
	for i in 4:
		r.advance(Vector2(50.0, 50.0), true, 1, Vector2(8.0, -6.0))
	_expect(
		is_equal_approx(float(r._sparks[0].get("seed", -1.0)), seed_at_spawn),
		"the burst seed must stay fixed across frames so the discharge shape does not re-roll"
	)
	# 위치도 고정 — 폭발은 공을 따라다니지 않고 꺾인 지점에 남는다.
	_expect(
		r._sparks[0].get("pos", Vector2.ZERO) == Vector2(50.0, 50.0),
		"the burst must stay anchored at the break point, not follow the ball"
	)


# 무장 예고는 "발동 전"에만 산다. 발동하면 즉시 꺼져야 발동 연출과 안 겹친다.
func _test_armed_tell_envelope() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	for i in 12:
		r.advance(Vector2.ZERO, false, 0, Vector2.ZERO, {}, true, false)
	_expect(r._armed_fade > 0.9, "holding the arm should raise the armed tell envelope")
	_expect(r._fade < 0.01, "arming alone must not raise the ACTIVE envelope")
	# 발동 = armed 신호가 남아 있더라도 예고는 내려가야 한다.
	for i in 12:
		r.advance(Vector2(float(i), 0.0), true, 0, Vector2(4.0, -12.0), {}, true, false)
	_expect(r._armed_fade < 0.05, "once active, the armed tell must fade out instead of stacking")
	_expect(r._fade > 0.9, "activation should raise the active envelope")


# 급전 페이즈는 램프여야 한다 — 계단식이면 꼬리가 한 프레임에 튄다.
func _test_break_intensity_ramp() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	for i in 6:
		r.advance(Vector2(float(i), 0.0), true, 0, Vector2(4.0, -12.0), {}, false, false)
	_expect(r._break_intensity < 0.01, "glide phase must keep break intensity at rest")
	r.advance(Vector2(9.0, 0.0), true, 0, Vector2(4.0, -12.0), {}, false, true)
	var first_step: float = r._break_intensity
	_expect(first_step > 0.0 and first_step < 1.0, "the break must RAMP, not snap to full intensity in one frame")
	for i in 20:
		r.advance(Vector2(10.0, 0.0), true, 0, Vector2(4.0, -12.0), {}, false, true)
	_expect(r._break_intensity > 0.99, "sustained break phase should reach full intensity")


# 배선 씰: 렌더러가 armed 를 처리해도 드로어가 안 실어 보내면 예고는 라이브에서
# 죽는다(공허-GREEN). 실제 _build_overdrive_fx 를 관통해 신호를 확인한다.
func _test_drawer_publishes_armed_signal() -> void:
	var drawer := BattlePlayfieldBallDrawer.new()
	var state := FakeOverdriveState.new()
	var registry := FakeRegistry.new()
	registry.instances["smasher_overdrive_state"] = state

	state.armed = false
	state.active = false
	var idle_fx: Dictionary = drawer._build_overdrive_fx(registry)
	_expect(not bool(idle_fx.get("smasher_overdrive_armed", false)), "an idle skill must not publish the armed signal")

	state.armed = true
	var armed_fx: Dictionary = drawer._build_overdrive_fx(registry)
	_expect(
		bool(armed_fx.get("smasher_overdrive_armed", false))
		and not bool(armed_fx.get("smasher_overdrive_active", true)),
		"a held arm must publish smasher_overdrive_armed while still inactive"
	)

	state.active = true
	var active_fx: Dictionary = drawer._build_overdrive_fx(registry)
	_expect(bool(active_fx.get("smasher_overdrive_active", false)), "an active skill must publish the full snapshot")

	# peek 전용 계약: 미캐시 모듈을 드로우 경로에서 콜드 생성하면 안 된다.
	var empty_registry := FakeRegistry.new()
	_expect(
		drawer._build_overdrive_fx(empty_registry).is_empty(),
		"an uncached module must yield no FX instead of being cold-instantiated on the draw path"
	)
	_expect(empty_registry.get_instance_calls == 0, "the ball draw path must never call get_instance for overdrive FX")


func _test_inactive_fades_and_drains() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	for i in 30:
		r.advance(Vector2(float(i), 0.0), true, 0, Vector2(8.0, -6.0))
	_expect(r._history.size() == SmasherOverdriveBallTrailRenderer.HISTORY_MAX and r._fade > 0.9, "precondition: full trail + high fade")
	for i in 40:
		r.advance(Vector2.ZERO, false, 0, Vector2.ZERO)
	_expect(r._history.size() == 0, "inactive frames must drain the trail history to empty")
	_expect(r._fade < 0.001, "inactive frames must decay the fade envelope to ~0")


func _test_null_canvas_is_noop() -> void:
	var r := SmasherOverdriveBallTrailRenderer.new()
	# null 캔버스에서 draw() 는 조용히 반환해야 한다(크래시 없음).
	r.draw(null, Vector2.ZERO, {"smasher_overdrive_active": true, "kink_serial": 1}, Vector2(8.0, -6.0), 1.0)
	_expect(true, "draw() with a null canvas must not crash")
	# clear() 는 모든 상태를 초기화한다.
	r.advance(Vector2.ONE, true, 0, Vector2(8.0, -6.0))
	r.clear()
	_expect(r._history.size() == 0 and r._sparks.is_empty() and r._last_serial == -1 and r._fade == 0.0, "clear() must reset all trail state")


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)
