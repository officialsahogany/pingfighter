extends SceneTree

# battle_perf_frame_ring 계약 봉인.
#
# 봉인 항목(리뷰 조건 그대로):
#   1. 비활성 비용 — 링이 꺼져 있으면 배열 할당조차 없다(frame_ring == null).
#   2. 링 wrap 순서 — 용량 초과 시 오래된 것부터 버리고 덤프는 시간순이다.
#   3. 다중 physics tick — 한 프로세스 프레임에 물린 여러 틱이 정확히 연결된다.
#   4. 이벤트 선후 — 발행 순서와 frame_id/tick_id 귀속이 보존된다.
#   5. 트리거 후 후속 N 프레임까지 받고 얼린다(전투 중 파일 쓰기 없음).
#   6. reset/teardown — 얼림/대기/카운트가 모두 풀린다.

const BattlePerfFrameRing := preload("res://scripts/core/battle_perf_frame_ring.gd")
const BattlePerfLogger := preload("res://scripts/core/battle_perf_logger.gd")
const EventTrace := preload("res://scripts/core/battle_perf_event_trace.gd")
const BallIntensity := preload("res://scripts/ball/ball_intensity.gd")
const PayloadFactory := preload("res://scripts/ball/ball_effect_payload_factory.gd")

const DELTA := "process.shell.delta"
const PHYS := "physics.shell.total"
const DRAW := "draw.shell.total"

class DelayedBoundaryLogger extends BattlePerfLogger:
	func _build_boundary_summary() -> String:
		OS.delay_usec(12000)
		return "controlled diagnostic cost"

var _failed := false


func _init() -> void:
	call_deferred("_run")


func _fail(message: String) -> void:
	_failed = true
	push_error("battle_perf_frame_ring_smoke: %s" % message)
	print("FAIL: %s" % message)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_fail(message)


func _expect_eq(actual: Variant, expected: Variant, message: String) -> void:
	if actual != expected:
		_fail("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


# 프로덕션 덤프 산출물을 그대로 파싱한다(내부 배열 훔쳐보기 금지).
func _section_rows(dump_text: String, section: String) -> Array:
	var rows: Array = []
	var in_section := false
	var header_seen := false
	for raw_line in dump_text.split("\n"):
		var line: String = raw_line.strip_edges()
		if line == "":
			continue
		if line.begins_with("["):
			in_section = line == "[%s]" % section
			header_seen = false
			continue
		if not in_section or line.begins_with("#"):
			continue
		if not header_seen:
			header_seen = true
			continue
		rows.append(line.split("\t"))
	return rows


func _new_ring(frame_capacity: int, tick_capacity: int, event_capacity: int, trigger_usec: int, post_frames: int) -> Object:
	var ring: Object = BattlePerfFrameRing.new()
	ring.configure(frame_capacity, tick_capacity, event_capacity, trigger_usec, post_frames)
	ring.set_active(true)
	return ring


func _run() -> void:
	_test_flags_off_public_surface()
	_test_inactive_costs_nothing()
	_test_logger_ingress_and_stage_arm()
	_test_component_frame_join()
	_test_explicit_capture_boundary()
	_test_tick_components_and_producer_trace()
	_test_logger_flush_attribution()
	_test_multi_physics_tick_linkage()
	_test_doubling_tick_summary()
	_test_ring_wrap_order()
	_test_event_ordering()
	_test_trigger_freezes_after_post_frames()
	_test_reset_clears_state()

	if _failed:
		print("battle_perf_frame_ring_smoke: FAILED")
		quit(1)
		return
	print("battle_perf_frame_ring_smoke: ok")
	quit(0)


func _test_explicit_capture_boundary() -> void:
	var ring := _new_ring(8, 8, 32, 999999, 0)
	if OS.get_environment("STUTTER_F_BOUNDARY_REVERSE") != "1":
		_expect(ring.begin_capture_interval(), "capture opens before first input")
	ring.mark_event(BattlePerfFrameRing.EVENT_SERVE)
	ring.observe_sample(PHYS, 1200)
	var requested_end := Time.get_ticks_usec()
	ring.observe_sample(DELTA, 31000)
	_expect(ring.has_closed_interval_through(requested_end), "capture must close through its requested end")
	_expect(not ring.has_closed_interval_through(Time.get_ticks_usec() + 1000000), "capture cannot certify an unobserved future boundary")
	var dump: String = ring.build_dump_text()
	_expect_eq(_section_rows(dump, "frames").size(), 1, "initial interval cannot disappear")
	_expect_eq(_section_rows(dump, "ticks").size(), 1, "initial catch-up tick cannot disappear")
	_expect_eq(_section_rows(dump, "events").size(), 1, "initial serve belongs to captured interval")


func _test_tick_components_and_producer_trace() -> void:
	var ring := _new_ring(8, 8, 32, 999999, 0)
	ring.configure_component_labels(PackedStringArray(["physics.callback.ball"]))
	ring.observe_sample(DELTA, 13888)
	var reverse := OS.get_environment("STUTTER_F_TRACE_REVERSE") == "1"
	if not reverse:
		EventTrace.attach(Callable(ring, "mark_event"))
	var intensity: Object = BallIntensity.new()
	intensity.register_contact("player", "player")
	ring.observe_sample("physics.callback.ball", 7100)
	ring.observe_sample(PHYS, 8200)
	intensity.register_contact("boss", "boss")
	ring.observe_sample("physics.callback.ball", 700)
	ring.observe_sample(PHYS, 1400)
	ring.observe_sample(DELTA, 29000)
	EventTrace.detach()
	var dump: String = ring.build_dump_text()
	var ticks := _section_rows(dump, "tick_components")
	_expect_eq(ticks.size(), 2, "two separately attributed tick components")
	if ticks.size() == 2:
		_expect_eq(int(ticks[0][3]), 7100, "earliest tick keeps its own component cost")
		_expect_eq(int(ticks[1][3]), 700, "catch-up tick cannot inherit the first cost")
	var events := _section_rows(dump, "events")
	_expect_eq(events.size(), 2, "actual contact producer must reach the ring")
	if events.size() == 2:
		_expect_eq(int(events[0][5]), 0, "first contact belongs to first tick")
		_expect_eq(int(events[1][5]), 1, "second contact belongs to catch-up tick")
	_expect_eq(intensity.get_rally_contact_count(), 2, "trace preserves production contact count")
	var colors: Array[Color] = [Color.RED, Color.BLUE]
	seed(71623)
	var without_trace := PayloadFactory.build_intensity_particle(Vector2(5, 9), Vector2(8, 7), 0.7, colors)
	var next_without := randi()
	seed(71623)
	EventTrace.attach(Callable(ring, "mark_event"))
	var with_trace := PayloadFactory.build_intensity_particle(Vector2(5, 9), Vector2(8, 7), 0.7, colors)
	var next_with := randi()
	EventTrace.detach()
	_expect_eq(with_trace, without_trace, "trace preserves the actual VFX payload")
	_expect_eq(next_with, next_without, "trace does not consume authoritative RNG")


func _test_logger_flush_attribution() -> void:
	var logger := DelayedBoundaryLogger.new()
	logger.log_checked = true
	logger.log_enabled = true
	logger.debug_enable_frame_ring()
	logger.frame_ring.configure_component_labels(PackedStringArray(["diagnostic.logger.boundary", "diagnostic.logger.total"]))
	logger.frame_ring.set_active(true)
	logger.frame_ring.observe_sample(DELTA, 13888)
	logger.record_value_sample("00.playfield_frame_total", 1000)
	logger.maybe_log({"current_stage": 2})
	logger.frame_ring.observe_sample(DELTA, 29000)
	var components := _section_rows(logger.frame_ring.build_dump_text(), "components")
	_expect_eq(components.size(), 2, "logger flush writes both declared components")
	if components.size() == 2:
		_expect(int(components[0][4]) >= 12000, "actual flush boundary includes the controlled delay")
	_expect_eq(logger.samples.size(), 0, "diagnostic flush costs must not change canonical sample windows")


func _test_flags_off_public_surface() -> void:
	var previous: Dictionary = {}
	var env_names := ["PINGFIGHTER_BATTLE_PERF_LOG", "PINGFIGHTER_BATTLE_PERF_RING"]
	for env_name: String in env_names:
		previous[env_name] = {"present": OS.has_environment(env_name), "value": OS.get_environment(env_name)}
		# Deliberately hostile ambient configuration. The off-state fixture must
		# exercise the public ingress without depending on project flag files.
		OS.set_environment(env_name, "1")
	var logger: Object = BattlePerfLogger.new()
	logger.log_checked = true
	logger.log_enabled = false
	logger.debug_enable_frame_ring(false)
	_expect_eq(logger.begin_sample(), 0, "flags off must disable clocks on the public timing surface")
	logger.record_value_sample(DELTA, 40000)
	logger.arm_frame_ring_for_battle(1)
	logger.record_value_sample(PHYS, 6000)
	logger.record_value_sample(DELTA, 40000)
	_expect_eq(logger.samples.size(), 0, "flags off must not record sample dictionaries")
	_expect(logger.frame_ring == null, "flags off must not allocate a ring through arm or ingress")
	_expect_eq(logger.dump_frame_ring_after_battle(), "", "flags off retirement must not write a dump")
	for env_name: String in env_names:
		var saved: Dictionary = previous[env_name]
		if bool(saved["present"]):
			OS.set_environment(env_name, str(saved["value"]))
		else:
			OS.unset_environment(env_name)


# 1. 비활성 비용 — 배열 할당도, 기록도 없다.
func _test_inactive_costs_nothing() -> void:
	var logger: Object = BattlePerfLogger.new()
	logger.debug_enable_frame_ring(false)
	for i in range(200):
		logger._store_sample(DELTA, 13889)
		logger._store_sample(PHYS, 2000)
		logger._store_sample(DRAW, 6000)
	_expect(logger.frame_ring == null, "inactive logger must never allocate the frame ring")
	_expect_eq(logger.is_frame_ring_enabled(), false, "inactive logger must report the ring disabled")
	_expect_eq(logger.has_pending_frame_ring_dump(), false, "inactive logger must not report a pending dump")
	_expect_eq(logger.dump_frame_ring("user://should_not_exist.tsv"), "", "inactive logger must not write a dump file")

	# 링 인스턴스 자체도 비활성이면 기록하지 않는다.
	var ring: Object = BattlePerfFrameRing.new()
	ring.set_active(false)
	for i in range(50):
		ring.observe_sample(DELTA, 13889)
		ring.observe_sample(PHYS, 2000)
	ring.mark_event(BattlePerfFrameRing.EVENT_SCORE, 1)
	_expect_eq(ring.get_frame_count(), 0, "inactive ring must record no frames")
	_expect_eq(ring.get_tick_count(), 0, "inactive ring must record no ticks")
	_expect_eq(ring.get_event_count(), 0, "inactive ring must record no events")


# 3. 다중 physics tick 이 한 프레임에 정확히 연결된다.
func _test_logger_ingress_and_stage_arm() -> void:
	var logger: Object = BattlePerfLogger.new()
	logger.log_checked = true
	logger.log_enabled = true
	logger.debug_enable_frame_ring(true)
	logger.ring_target_stage = 4
	logger.reset_frame_ring()
	logger.arm_frame_ring_for_battle(1)
	logger.record_value_sample(DELTA, 40000)
	logger.record_value_sample(DELTA, 40000)
	_expect_eq(logger.frame_ring.get_frame_count(), 0, "startup and non-target stages must not trigger the ring")
	logger.arm_frame_ring_for_battle(4)
	logger.record_value_sample(DELTA, 13889)
	logger.record_value_sample("process.shell.total", 3210)
	logger.record_value_sample(PHYS, 7000)
	logger.record_value_sample(PHYS, 7100)
	logger.record_value_sample(DRAW, 9000)
	logger.record_value_sample(DELTA, 30000)
	logger.arm_frame_ring_for_battle(4)
	var rows := _section_rows(logger.frame_ring.build_dump_text(), "frames")
	_expect_eq(rows.size(), 1, "repeated battle arm must preserve captured data")
	if rows.size() == 1:
		_expect_eq(int(rows[0][3]), 3210, "process time must be measured inside the same interval")
		_expect_eq(int(rows[0][2]), 30000, "logger ingress must join the closing delta")
		_expect_eq(int(rows[0][6]), 2, "logger ingress must preserve both physics ticks")
	# GRT-031: 직접 링을 채우지 않고 실제 로거 퍼널로 쓴 파일이 있어야 한다.
	var dump_path: String = logger.dump_frame_ring_after_battle()
	_expect(not dump_path.is_empty(), "logger funnel bridge missing must produce zero dumps and fail")
	if not dump_path.is_empty():
		var disk_rows := _section_rows(FileAccess.get_file_as_string(dump_path), "frames")
		_expect_eq(disk_rows.size(), 1, "production logger dump must contain the ingested frame")
		var dump_error := DirAccess.remove_absolute(ProjectSettings.globalize_path(dump_path))
		_expect_eq(dump_error, OK, "remove only the smoke-owned unique dump")
	logger.debug_enable_frame_ring(false)
	logger.record_value_sample(DELTA, 40000)
	_expect_eq(logger.frame_ring.get_frame_count(), 1, "disabled collector must stop ingesting")


func _test_component_frame_join() -> void:
	var ring: Object = _new_ring(8, 16, 8, 1000000, 0)
	ring.configure_component_labels(PackedStringArray(["01.actors.total", "09.ball"]))
	for index in range(12):
		ring.observe_sample(DELTA, 13889)
		ring.observe_sample("01.actors.total", 100 + index)
		ring.observe_sample("01.actors.total", 200 + index)
		ring.observe_sample(PHYS, 1000)
	var frames := _section_rows(ring.build_dump_text(), "frames")
	var components := _section_rows(ring.build_dump_text(), "components")
	_expect_eq(frames.size(), 8, "component ring must share the frame wrap capacity")
	_expect_eq(components.size(), 16, "every closed frame must include zero-call labels for unbiased p95")
	if components.size() == 16 and frames.size() == 8:
		var row: PackedStringArray = components[0]
		_expect_eq(int(row[0]), int(frames[0][0]), "component frame ID must join its shell frame")
		_expect_eq(int(row[1]), int(frames[0][1]), "component monotonic end must join its shell frame")
		_expect_eq(int(row[3]), 2, "multiple component calls must retain their count")
		_expect_eq(int(row[4]), 306, "wrapped frame 3 total must not contain stale frame costs")
		_expect_eq(int(row[5]), 203, "component peak must differ from its frame total")
		_expect_eq(int(components[1][3]), 0, "absent label is zero-call, not missing from the population")
		_expect(int(frames[0][9]) >= 0, "monotonic wall distance is separate from engine delta")


func _test_multi_physics_tick_linkage() -> void:
	var ring: Object = _new_ring(64, 128, 32, 1000000, 0)
	# 프레임 A: 물리 3틱 + draw
	ring.observe_sample(DELTA, 13889)
	ring.observe_sample(PHYS, 7000)
	ring.observe_sample(PHYS, 7100)
	ring.observe_sample(PHYS, 7200)
	ring.observe_sample(DRAW, 13000)
	# 프레임 B 시작이 프레임 A 를 확정한다.
	ring.observe_sample(DELTA, 41000)
	ring.observe_sample(PHYS, 2000)
	ring.observe_sample(DRAW, 6000)
	ring.observe_sample(DELTA, 13889)

	var rows := _section_rows(ring.build_dump_text(), "frames")
	_expect_eq(rows.size(), 2, "two closed frames expected")
	if rows.size() < 2:
		return
	var a: PackedStringArray = rows[0]
	_expect_eq(int(a[0]), 0, "first frame id")
	_expect_eq(int(a[2]), 41000, "frame A delta")
	_expect_eq(int(a[4]), 13000, "frame A draw")
	_expect_eq(int(a[5]), 21300, "frame A summed physics usec")
	_expect_eq(int(a[6]), 3, "frame A physics tick count")
	_expect_eq(int(a[7]), 0, "frame A first tick id")
	var b: PackedStringArray = rows[1]
	_expect_eq(int(b[0]), 1, "second frame id")
	_expect_eq(int(b[6]), 1, "frame B physics tick count")
	_expect_eq(int(b[7]), 3, "frame B first tick id must continue the tick sequence")

	var tick_rows := _section_rows(ring.build_dump_text(), "ticks")
	_expect_eq(tick_rows.size(), 4, "four physics ticks recorded")
	if tick_rows.size() == 4:
		# 처음 3틱은 프레임 0, 마지막 1틱은 프레임 1 에 귀속.
		_expect_eq(int((tick_rows[0] as PackedStringArray)[3]), 0, "tick 0 belongs to frame 0")
		_expect_eq(int((tick_rows[2] as PackedStringArray)[3]), 0, "tick 2 belongs to frame 0")
		_expect_eq(int((tick_rows[3] as PackedStringArray)[3]), 1, "tick 3 belongs to frame 1")


func _test_doubling_tick_summary() -> void:
	var ring: Object = _new_ring(64, 128, 32, 1000000, 0)
	ring.observe_sample(DELTA, 13889)
	ring.observe_sample(PHYS, 7000)
	ring.observe_sample(PHYS, 7100)
	ring.observe_sample(DELTA, 30000)
	ring.observe_sample(PHYS, 2000)
	ring.observe_sample(DELTA, 20000)
	ring.observe_sample(PHYS, 4000)
	ring.observe_sample(DELTA, 27776)
	var summary: Dictionary = ring.build_doubling_tick_summary()
	_expect_eq(int(summary.get("threshold_usec", 0)), 27776, "doubling summary should use the canonical 72fps boundary")
	_expect_eq(int(summary.get("frame_count", 0)), 3, "doubling summary should scan every closed frame")
	_expect_eq(int(summary.get("doubling_frames", 0)), 2, "doubling summary should count delta >= 27.776ms")
	_expect_eq(int(summary.get("doubling_with_multiple_physics_ticks", 0)), 1, "doubling summary should count catch-up frames independently")
	_expect(is_equal_approx(float(summary.get("doubling_with_multiple_physics_ticks_pct", 0.0)), 50.0), "doubling catch-up share should use doubling frames as its denominator")
	_expect(ring.build_dump_text().contains("# doubling_threshold_usec=27776 doubling_frames=2 doubling_with_phys_ticks_ge_2=1 pct=50.0"), "frame-ring dump should carry the canonical doubling/catch-up summary")


# 2. 링 wrap — 용량 초과 시 오래된 것부터 버리고 시간순으로 편다.
func _test_ring_wrap_order() -> void:
	var capacity := 8
	var ring: Object = _new_ring(capacity, 64, 16, 1000000, 0)
	# 20 프레임을 연다. 마지막 delta 는 프레임을 열기만 하므로 확정은 19개.
	for i in range(20):
		ring.observe_sample(DELTA, 10000 + i)
	var rows := _section_rows(ring.build_dump_text(), "frames")
	_expect_eq(rows.size(), capacity, "wrapped ring must hold exactly its capacity")
	if rows.size() != capacity:
		return
	var previous_id := -1
	for row in rows:
		var current_id := int((row as PackedStringArray)[0])
		_expect(current_id > previous_id, "dump must be chronological (id %d after %d)" % [current_id, previous_id])
		previous_id = current_id
	# 확정된 프레임은 0..18. 마지막 8개는 11..18 이어야 한다.
	_expect_eq(int((rows[0] as PackedStringArray)[0]), 11, "oldest surviving frame id after wrap")
	_expect_eq(int((rows[capacity - 1] as PackedStringArray)[0]), 18, "newest surviving frame id after wrap")
	_expect_eq(int((rows[0] as PackedStringArray)[2]), 10012, "oldest surviving interval keeps its closing delta")


# 4. 이벤트 선후와 귀속.
func _test_event_ordering() -> void:
	var ring: Object = _new_ring(64, 128, 32, 1000000, 0)
	ring.observe_sample(DELTA, 13889)
	ring.mark_event(BattlePerfFrameRing.EVENT_MODAL_OPEN, 7)
	ring.observe_sample(PHYS, 2000)
	ring.mark_event(BattlePerfFrameRing.EVENT_SCORE, 1)
	ring.observe_sample(DELTA, 13889)
	ring.mark_event(BattlePerfFrameRing.EVENT_MODAL_CLOSE, 7)
	ring.observe_sample(DELTA, 13889)

	var rows := _section_rows(ring.build_dump_text(), "events")
	_expect_eq(rows.size(), 3, "three events recorded")
	if rows.size() != 3:
		return
	var first: PackedStringArray = rows[0]
	var second: PackedStringArray = rows[1]
	var third: PackedStringArray = rows[2]
	_expect_eq(first[2], "modal_open", "first event name")
	_expect_eq(second[2], "score", "second event name")
	_expect_eq(third[2], "modal_close", "third event name")
	_expect_eq(int(first[3]), 7, "event param preserved")
	# 발행 순서대로 단조시각이 증가한다.
	_expect(int(first[0]) <= int(second[0]), "event mono clock must not go backwards")
	_expect(int(second[0]) <= int(third[0]), "event mono clock must not go backwards")
	# modal_open/score 는 아직 열려 있던 프레임 0, modal_close 는 프레임 1.
	_expect_eq(int(first[4]), 0, "modal_open belongs to the open frame 0")
	_expect_eq(int(second[4]), 0, "score belongs to the open frame 0")
	_expect_eq(int(third[4]), 1, "modal_close belongs to frame 1")
	# score 는 물리 틱 1개가 지난 뒤라 tick_id 커서가 1이다.
	_expect_eq(int(second[5]), 1, "score event must carry the physics tick cursor")


# 5. 트리거 후 후속 프레임까지 받고 얼린다. 전투 중 파일 쓰기 없음.
func _test_trigger_freezes_after_post_frames() -> void:
	var post_frames := 3
	var ring: Object = _new_ring(64, 128, 32, 25000, post_frames)
	for i in range(4):
		ring.observe_sample(DELTA, 13889)
	_expect_eq(ring.is_frozen(), false, "normal frames must not freeze the ring")
	_expect_eq(ring.has_pending_dump(), false, "normal frames must not request a dump")

	# 느린 구간의 닫는 delta가 즉시 트리거를 무장시킨다.
	ring.observe_sample(DELTA, 43000)
	_expect_eq(ring.is_frozen(), false, "must keep capturing during the post-trigger window")
	for i in range(post_frames):
		ring.observe_sample(DELTA, 13889)
	_expect_eq(ring.is_frozen(), true, "ring must freeze after the post-trigger window")
	_expect_eq(ring.has_pending_dump(), true, "ring must request a dump after freezing")

	var frozen_frames: int = ring.get_frame_count()
	for i in range(20):
		ring.observe_sample(DELTA, 13889)
		ring.observe_sample(PHYS, 2000)
	ring.mark_event(BattlePerfFrameRing.EVENT_SCORE, 1)
	_expect_eq(ring.get_frame_count(), frozen_frames, "frozen ring must not overwrite the captured window")

	var rows := _section_rows(ring.build_dump_text(), "frames")
	var trigger_seen := false
	for row in rows:
		if int((row as PackedStringArray)[2]) == 43000:
			trigger_seen = true
	_expect(trigger_seen, "the triggering slow frame must survive inside the frozen window")

	var events := _section_rows(ring.build_dump_text(), "events")
	var armed_seen := false
	for row in events:
		if (row as PackedStringArray)[2] == "trigger_armed":
			armed_seen = true
	_expect(armed_seen, "arming the trigger must leave a marker event")


# 6. reset 이 얼림/대기/카운트를 모두 푼다.
func _test_reset_clears_state() -> void:
	var ring: Object = _new_ring(32, 64, 16, 25000, 0)
	ring.observe_sample(DELTA, 13889)
	ring.observe_sample(DELTA, 43000)
	ring.observe_sample(DELTA, 13889)
	_expect_eq(ring.is_frozen(), true, "precondition: ring froze")
	ring.reset()
	_expect_eq(ring.is_frozen(), false, "reset must unfreeze")
	_expect_eq(ring.has_pending_dump(), false, "reset must clear the pending dump")
	_expect_eq(ring.get_frame_count(), 0, "reset must clear frames")
	_expect_eq(ring.get_tick_count(), 0, "reset must clear ticks")
	_expect_eq(ring.get_event_count(), 0, "reset must clear events")
	# reset 뒤에도 정상 기록이 재개된다.
	ring.observe_sample(DELTA, 13889)
	ring.observe_sample(DELTA, 13889)
	_expect_eq(ring.get_frame_count(), 1, "ring must record again after reset")
