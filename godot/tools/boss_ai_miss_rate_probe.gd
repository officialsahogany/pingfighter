extends SceneTree

# 보스 AI 놓침률 측정 장치 (보스 AI 사람다움 개편 1단계, 2026-10-04, 도구 전용 · CI 목록 밖).
#
# 실제 탑 전투(탑 시작 카드 진입, 실제 보스 AI·공 물리·득점 흐름)를 입력 주입 자동 플레이어로 끝까지 치며
# 보스 쪽으로 간 공마다 막았는지 놓쳤는지, 놓쳤다면 왜 놓쳤는지를 센다. 부트·층 재지정·자동 플레이어는
# scoring_feel_frequency_probe.gd 와 같은 방식이다(그 도구는 득점의 손맛 실험 전용이라 따로 둔다).
#
# 놓침률 = 보스가 못 막은 공 / (보스가 막은 공 + 못 막은 공). 기획서 정의 "보스 쪽 공 100개 중 못 막은 수".
# 보스 쪽 비행은 공이 위로 가기 시작할 때 열리고, 보스 충돌 쿨다운이 켜지거나 보스 바로 앞에서 아래로 꺾이면 "막음",
# 플레이어 득점이면 "놓침", 패들에서 먼 곳에서 꺾이거나(수호령·장애물 반사) 득점 없이 공이 1초 넘게 멈추면 "무효"로
# 닫는다. 플레이어 쪽 비행도 같은 규칙이다(플레이어 충돌 쿨다운은 플레이어 타격에 켜지지 않아 꺾임 + 패들 근처로 본다).
# 득점은 비행 판정보다 먼저 읽는다(득점 틱에 공이 멈추므로).
# 놓친 원인(먼저 맞는 것):
#   read_failure : 이 비행 동안 킥·빙혼비격 읽기 실패가 켜졌다
#   mistake      : 이 비행의 접근 주사위가 실수였다(오프셋 조준)
#   dash_stun    : 공이 보스 줄을 지날 때 대시 뒤 경직 중이었다
#   dash_miss    : 이 비행에서 대시했는데 못 닿았다
#   immobile     : 마지막 0.5초 동안 보스가 거의 움직이지 않았다(스킬 시전·정지 상태 등)
#   reach        : 쫓아갔지만 닿지 못했다(속도·거리 한계)
# near_miss = 보스 줄에서 공과 패들 판정 끝의 간격이 20px 이하.
#
# 자동 플레이어(사람 흉내, 기본 타구만): 공이 오는 동안 도착 x 를 벽 반사까지 접어 예측하고, 반응 지연(물리 틱)만큼
# 늦게 그 자리로 간다. 공마다 조준 접점(hit_pos)과 위치 오차를 한 번 뽑는다. 활주·아이템·초식은 쓰지 않는다.
#   BAMR_STYLE=neutral : 접점 −0.45..0.45 (가운데 위주)
#   BAMR_STYLE=edge    : 60% 는 보스 반대쪽 가장자리(±0.85), 40% 는 neutral
#   BAMR_STYLE=random  : 접점 −0.95..0.95
# 자동 플레이어 난수는 자체 RandomNumberGenerator 라 게임의 전역 RNG 흐름을 바꾸지 않는다.
#
# 환경 변수: BAMR_LEAGUE(junior|champion|limit|mythic), BAMR_STYLE, BAMR_SEED, BAMR_FEATURES(기본 off = 출시 규칙),
# BAMR_REACTION_FRAMES(기본 10), BAMR_AIM_SIGMA_PX(기본 9), BAMR_MAX_SECONDS(게임 초, 기본 900),
# BAMR_STAGE(층, 기본 1), BAMR_VARIANT(층 수문장 보스, 기본 = 그 층 첫 칸, 1층은 dalji),
# BAMR_UNCAPPED(기본 1: 부트 뒤 Engine.max_fps = 0, 게임 시간은 --fixed-fps 가 정하므로 결과는 같고 벽시계만 빨라진다),
# BAMR_PHYSICS_CAP(기본 72: 화면 설정의 프레임 상한 72와 같은 경로(battle_view_layout.apply_render_fps_cap)로 물리 72틱.
#   헤드리스 기본 "안정 모니터"는 주사율을 60으로 읽어 60틱이 된다. 0 이면 손대지 않는다),
# BAMR_GOAL(기본 0 = 운영 불씨 목표. 값을 주면 첫 전투 틱에 양쪽 목표를 그 값으로 늘려 한 판에 공을 더 잰다),
# BAMR_TRACE(1 이면 비행·득점·활성 전환을 BAMR_TRACE 줄로 찍는다. 진단 전용).
# 출력: 마지막에 한 줄 "BAMR_PROBE_RESULT {json}".

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const BALL_RADIUS := 14.3
const PADDLE_PADDING := 5.0
const MOVE_DEADBAND_PX := 6.0
const STALL_LIMIT_SEC := 25.0
const FIRST_COMBAT_LIMIT_SEC := 180.0
const BOOT_LIMIT_MSEC := 900000
const NEAR_MISS_PX := 20.0
# 마지막 0.5초(72Hz 기준 36틱) 보스 최고 속도가 이 값 미만이면 immobile.
const IMMOBILE_WINDOW_TICKS := 36
const IMMOBILE_SPEED := 0.5
# 꺾임을 패들 타격으로 볼 패들 근처 여유(쿨다운 에지 없이 꺾인 프레임 보정).
const RETURN_SLACK_PX := 40.0
const HALF_LINE_Y := 375.0
# 서브 대기로 넘어간 뒤 득점을 기다리는 틱 수(72Hz 기준 1초).
const INACTIVE_GRACE_TICKS := 72
# 히트스톱·연출 모달처럼 물리가 멈춘 동안 비행을 살려 두는 한도(72Hz 기준 약 8초).
const BLOCKED_GRACE_TICKS := 600
# 벽 반사로 셀 가로 속도 하한(0 근처 부호 흔들림 제외).
const WALL_VX_MIN := 0.5
# 쿨다운 없이 꺾인 것을 패들 타격으로 볼 세로 띠(보스 패들 아래 끝 / 플레이어 패들 윗면 기준). 넓은 전장 위쪽 장애물에서
# 튕긴 공이 보스 x 근처에서 꺾여도 막은 것으로 세지 않게 한다(실측: 장애물 반사 y≈175~220, 보스 반환 y≈94).
const RETURN_BAND_PX := 60.0
const RESULT_CODES := {"returned": "r", "missed": "m", "void": "v"}


class Monitor extends Node:
	var callback: Callable

	func _physics_process(delta: float) -> void:
		callback.call(delta)


var scene: Node = null
var registry: Object = null
var round_state: Object = null
var modal: Object = null
var score_state: Object = null
var scoreboard: Object = null
var intensity: Object = null
var monitor: Monitor = null
var rng := RandomNumberGenerator.new()

var league := "champion"
var style := "neutral"
var features := "off"
var seed_value := 20261004
var reaction_frames := 10
var aim_sigma := 9.0
var max_seconds := 900.0
var stage_floor := 1
var stage_variant := ""
var uncapped := true
var trace := false
var last_active := false
var physics_cap := 72
var physics_cap_applied := 0
var map_seed_used := 0
var battle_stage := -1
var battle_variant := ""
var battle_enraged := false
var battle_boss_paddle_width := 0.0
var battle_playfield_width := 0.0
var battle_captured := false

var game_time := 0.0
var combat_time := 0.0
var held: Dictionary = {}
var target_queue: Array[float] = []
var aim_offset := 0.0
var aim_error := 0.0
var last_vy_positive := false
var last_player_score := 0
var last_boss_score := 0
var stall_time := 0.0
var finished := false
var end_reason := ""
var match_over_seen := false
var points: Array[Dictionary] = []

# 비행 추적. flight_side = "boss"(공이 보스 쪽으로 감) | "player" | "".
var flight_side := ""
var flight: Dictionary = {}
var last_boss_cd := 0.0
var last_vel := Vector2.ZERO
var inactive_ticks := 0
# 득점 뒤에도 공은 2초쯤 더 활성으로 날아간다(실측). 서브 대기로 들어갔다 나올 때까지 비행을 열지 않는다.
var post_score_lock := false
var last_close: Dictionary = {}
var goal_override := 0
var goal_applied := false
var boss_speed_window: Array[float] = []
var boss_flights := {"returned": 0, "missed": 0, "void": 0}
var player_flights := {"returned": 0, "missed": 0, "void": 0}
var miss_causes := {}
var near_misses := 0
var void_zones := {}
var unattributed_boss_misses := 0
var unattributed_player_misses := 0
# 보스 쪽 비행 기록: [결과 코드, 원인, 열 때 공 속도(px/프레임), 열 때 충격 부스트, 벽 반사 수, 보스 줄 간격(px, 놓침만), 랠리 안 순번]
var boss_records: Array = []
var rally_boss_flights := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	league = _env("BAMR_LEAGUE", league)
	style = _env("BAMR_STYLE", style)
	features = _env("BAMR_FEATURES", features)
	seed_value = int(_env("BAMR_SEED", str(seed_value)))
	reaction_frames = clampi(int(_env("BAMR_REACTION_FRAMES", str(reaction_frames))), 0, 60)
	aim_sigma = maxf(0.0, float(_env("BAMR_AIM_SIGMA_PX", str(aim_sigma))))
	max_seconds = clampf(float(_env("BAMR_MAX_SECONDS", str(max_seconds))), 30.0, 3600.0)
	stage_floor = clampi(int(_env("BAMR_STAGE", "1")), 1, 8)
	stage_variant = _env("BAMR_VARIANT", "dalji" if stage_floor == 1 else _first_slot_variant(stage_floor))
	uncapped = _env("BAMR_UNCAPPED", "1") == "1"
	physics_cap = clampi(int(_env("BAMR_PHYSICS_CAP", str(physics_cap))), 0, 240)
	trace = _env("BAMR_TRACE", "0") == "1"
	goal_override = clampi(int(_env("BAMR_GOAL", "0")), 0, 99)
	var resolved: Dictionary = Experiment.resolve_features(features, false)
	Experiment.debug_set_features(resolved.keys())
	seed(seed_value)
	rng.seed = seed_value * 7919 + 13
	map_seed_used = _map_seed_for(stage_floor, stage_variant)
	if map_seed_used <= 0:
		_finish("no_map_seed_for_variant")
		return
	# 부트는 그 시드의 1층 수문장으로 한다(여는 보스 정체 검사가 1층 노드와 대조한다).
	var opening_variant := stage_variant if stage_floor == 1 else _seeded_gatekeeper_variant(1, map_seed_used)
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": "smasher", "runtime_id": "smasher", "name": "한미량"})
	selection.set_league_mode(league)
	selection.request_tower_start_card_entry()
	selection.debug_set_tower_map_seed(map_seed_used)
	selection.set_stage(1, opening_variant, true)
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_finish("scene_load_failed")
		return
	# 부트 한도는 벽시계로 잰다. 디스크가 붐비면 로딩을 기다리는 동안 프레임만 빠르게 지나가 프레임 수 한도는 일찍 끊긴다.
	var boot_deadline_msec: int = Time.get_ticks_msec() + BOOT_LIMIT_MSEC
	var retargeted := stage_floor == 1
	while Time.get_ticks_msec() < boot_deadline_msec:
		await process_frame
		scene = current_scene
		if scene == null:
			continue
		var boot_registry: Object = scene.get("gameplay_modules")
		if boot_registry != null:
			if not retargeted:
				var retarget_status := _retarget_new_run(boot_registry.get_cached_instance("tower_ascent_flow_owner"))
				if retarget_status == "ok":
					retargeted = true
				elif retarget_status != "wait":
					_finish(retarget_status)
					return
			var cards: Object = boot_registry.get_cached_instance("tower_start_card_state")
			if retargeted and cards != null and cards.is_active():
				cards.select_slot(0, false)
		if retargeted and scene.has_method("_is_mobile_touch_scene_ready") and bool(scene.call("_is_mobile_touch_scene_ready")):
			break
	if scene == null or not scene.has_method("_is_mobile_touch_scene_ready") or not bool(scene.call("_is_mobile_touch_scene_ready")):
		_finish("boot_timeout")
		return
	registry = scene.get("gameplay_modules")
	round_state = registry.get_instance("round_flow_state")
	modal = registry.get_instance("battle_scene_modal_gate_controller")
	score_state = registry.get_instance("match_score_state")
	scoreboard = registry.get_instance("scoreboard_state")
	intensity = registry.get_instance("ball_intensity")
	var tower: Object = registry.get_instance("tower_ascent_flow_owner")
	if tower != null and tower.get("combat_checkpoint_gate") != null:
		tower.combat_checkpoint_gate.prepare_owners(scene, registry)
	monitor = Monitor.new()
	monitor.process_priority = 100
	monitor.callback = Callable(self, "_tick")
	root.add_child(monitor)
	while not finished:
		await process_frame
	_release_keys()


func _tick(delta: float) -> void:
	if finished or scene == null or current_scene != scene:
		return
	_apply_physics_cap()
	if uncapped and Engine.max_fps != 0:
		Engine.max_fps = 0
	game_time += delta
	var active: bool = (
		bool(scene.get("ball_active"))
		and not bool(round_state.is_waiting_for_serve())
		and not bool(modal.should_block_battle_physics(Callable(registry, "get_cached_instance")))
	)
	var scoreboard_active: bool = scoreboard != null and bool(scoreboard.is_active())
	if trace and active != last_active:
		_trace("active=%s ball=%s vel=%s ball_active=%s waiting=%s" % [str(active), str(scene.get("ball_pos")), str(scene.get("ball_vel")), str(scene.get("ball_active")), str(round_state.is_waiting_for_serve())])
	last_active = active
	if active:
		if not battle_captured:
			_capture_battle_identity()
		combat_time += delta
		stall_time = 0.0
	elif combat_time > 0.0 and not scoreboard_active and not bool(round_state.is_waiting_for_serve()):
		stall_time += delta
	_track_points()
	_track_flight(active, bool(round_state.is_waiting_for_serve()))
	if match_over_seen and not scoreboard_active:
		_finish("match_over")
		return
	if stall_time > STALL_LIMIT_SEC:
		_finish("stalled_outside_combat")
		return
	if combat_time <= 0.0 and game_time > FIRST_COMBAT_LIMIT_SEC:
		_finish("no_combat_start")
		return
	if game_time > max_seconds:
		_finish("time_cap")
		return
	_drive_paddle(active)


# ---- 비행 추적 -------------------------------------------------------------------------------------------------

func _track_flight(active: bool, waiting: bool) -> void:
	var boss_cd := float(scene.get("boss_collision_cooldown"))
	var boss_hit: bool = boss_cd > 0.0 and last_boss_cd <= 0.0
	last_boss_cd = boss_cd
	var boss_pos: Vector2 = scene.get("boss_pos")
	boss_speed_window.append(absf(float(scene.get("boss_vel"))))
	while boss_speed_window.size() > IMMOBILE_WINDOW_TICKS:
		boss_speed_window.pop_front()
	if not active:
		if flight_side != "":
			inactive_ticks += 1
		if waiting:
			# 서브 대기 = 새 랠리. 득점 뒤 잠금을 풀고 방향 기억을 지운다. 득점 없이 서브 대기로 넘어간 비행은 무효.
			post_score_lock = false
			last_vel = Vector2.ZERO
			if flight_side != "" and inactive_ticks > INACTIVE_GRACE_TICKS:
				_close_flight("void")
		elif flight_side != "" and inactive_ticks > BLOCKED_GRACE_TICKS:
			# 타격 히트스톱·연출 모달처럼 물리가 잠깐 멈춘 것은 비행과 방향 기억을 그대로 둔다(실측: 지우면 다음 꺾임을
			# 놓쳐 반환이 득점으로 이어진다). 너무 오래 멈추면 공이 다른 곳으로 옮겨졌을 수 있어 무효로 닫는다.
			_close_flight("void")
		return
	if post_score_lock:
		last_vel = Vector2.ZERO
		return
	inactive_ticks = 0
	var ball: Vector2 = scene.get("ball_pos")
	var vel: Vector2 = scene.get("ball_vel")
	var boss_width := _boss_width()
	var boss_center := boss_pos.x + boss_width * 0.5
	var player: Vector2 = scene.get("player_pos")
	var player_width := _player_width()
	var player_center := player.x + player_width * 0.5
	var turned_down: bool = vel.y > 0.01 and last_vel.y < -0.01
	var turned_up: bool = vel.y < -0.01 and last_vel.y > 0.01
	if flight_side == "":
		if absf(vel.y) > 0.01:
			_open_flight("boss" if vel.y < 0.0 else "player", vel)
	elif flight_side == "boss" and (boss_hit or turned_down):
		# 보스 충돌 쿨다운 에지가 정본. 에지 없이 꺾였으면 보스 패들 띠 안의 보스 바로 앞일 때만 막은 것으로 본다.
		var boss_band_bottom: float = boss_pos.y + float(scene.get("boss_hitbox_height")) + RETURN_BAND_PX
		var near_boss: bool = ball.y <= boss_band_bottom and absf(ball.x - boss_center) <= boss_width * 0.5 + RETURN_SLACK_PX
		_close_flight("returned" if boss_hit or near_boss else "void")
		_open_flight("player", vel)
	elif flight_side == "player" and turned_up:
		# 플레이어 충돌 쿨다운은 플레이어 타격에 켜지지 않아 꺾임 + 패들 근처로 본다(수호령·장애물 반사는 무효).
		var near_player: bool = ball.y >= player.y - RETURN_BAND_PX and absf(ball.x - player_center) <= player_width * 0.5 + RETURN_SLACK_PX
		_close_flight("returned" if near_player else "void")
		_open_flight("boss", vel)
	if trace and flight_side == "boss" and ball.y < 140.0:
		_trace("near_boss ball=(%.1f,%.1f) vel=(%.2f,%.2f) boss_c=%.1f w=%.0f bcd=%.1f" % [ball.x, ball.y, vel.x, vel.y, boss_center, boss_width, boss_cd])
	if flight_side == "boss":
		_sample_boss_flight(ball, vel, boss_pos, boss_center, boss_width)
	# 방향 기억은 실제로 움직이는 틱에만 갱신한다(속도 0 정지 틱이 꺾임 판정을 지우지 않게).
	if absf(vel.y) > 0.01:
		last_vel = vel


func _open_flight(side: String, vel: Vector2) -> void:
	if trace:
		_trace("open %s vel=(%.2f,%.2f) ball=%s" % [side, vel.x, vel.y, str(scene.get("ball_pos"))])
	flight_side = side
	inactive_ticks = 0
	flight = {
		"speed": snappedf(vel.length(), 0.01),
		"boost": snappedf(float(scene.get("ball_impact_boost")), 0.001),
		"walls": 0,
		"mistake": false,
		"read_failure": false,
		"dash": false,
		"crossed": false,
		"cross_gap": INF,
		"cross_stun": false,
		"vx_sign": signf(vel.x) if absf(vel.x) > WALL_VX_MIN else 0.0,
	}
	if side == "boss":
		rally_boss_flights += 1
		flight["rally_index"] = rally_boss_flights


func _sample_boss_flight(ball: Vector2, vel: Vector2, boss_pos: Vector2, boss_center: float, boss_width: float) -> void:
	if absf(vel.x) > WALL_VX_MIN:
		var vx_sign := signf(vel.x)
		var last_sign := float(flight.get("vx_sign", 0.0))
		if last_sign != 0.0 and vx_sign != last_sign:
			flight["walls"] = int(flight["walls"]) + 1
		flight["vx_sign"] = vx_sign
	var ai: Object = registry.get_cached_instance("boss_ai_state")
	var stunned := false
	if ai != null:
		var prediction: Object = ai.get("prediction_state")
		if prediction != null:
			if bool(prediction.get("approach_mistake_active")):
				flight["mistake"] = true
			if bool(prediction.get("kick_read_failure_active")):
				flight["read_failure"] = true
		if bool(ai.get("boss_dash_active")):
			flight["dash"] = true
		stunned = float(ai.get("boss_dash_stun_timer_frames")) > 0.0
	# 보스 패들 판정선(패들 아래 끝 + 여유 + 공 반지름)을 처음 지나는 순간의 간격을 적는다.
	var cross_line: float = boss_pos.y + float(scene.get("boss_hitbox_height")) + PADDLE_PADDING + BALL_RADIUS
	if not bool(flight["crossed"]) and ball.y <= cross_line:
		flight["crossed"] = true
		flight["cross_gap"] = absf(ball.x - boss_center) - (boss_width * 0.5 + PADDLE_PADDING + BALL_RADIUS)
		flight["cross_stun"] = stunned


func _close_flight(result: String) -> void:
	if flight_side == "":
		return
	if trace:
		_trace("close %s %s ball=%s vel=%s active=%s" % [flight_side, result, str(scene.get("ball_pos")), str(scene.get("ball_vel")), str(scene.get("ball_active"))])
	var side := flight_side
	flight_side = ""
	var close_ball: Vector2 = scene.get("ball_pos")
	last_close = {"side": side, "result": result, "t": snappedf(game_time, 0.01), "ball_y": snappedf(close_ball.y, 0.1)}
	var counts: Dictionary = boss_flights if side == "boss" else player_flights
	counts[result] = int(counts[result]) + 1
	var zone := ""
	if result == "void":
		# 무효가 어디서 났는지: 위쪽 절반(넓은 전장 위쪽 범퍼 반사 등) / 아래쪽 절반 / 정지(서브 대기·긴 멈춤).
		zone = "stopped" if not bool(scene.get("ball_active")) else ("top" if close_ball.y < HALF_LINE_Y else "bottom")
		var zone_key := "%s_%s" % [side, zone]
		void_zones[zone_key] = int(void_zones.get(zone_key, 0)) + 1
	if side != "boss":
		flight = {}
		return
	var cause := ""
	var gap := -1.0
	if result == "void":
		cause = zone
	elif result == "missed":
		cause = _classify_miss()
		miss_causes[cause] = int(miss_causes.get(cause, 0)) + 1
		var cross_gap := float(flight.get("cross_gap", INF))
		if cross_gap != INF:
			gap = snappedf(cross_gap, 0.1)
			if cross_gap <= NEAR_MISS_PX:
				near_misses += 1
	boss_records.append([
		RESULT_CODES[result],
		cause,
		float(flight.get("speed", 0.0)),
		float(flight.get("boost", 0.0)),
		int(flight.get("walls", 0)),
		gap,
		int(flight.get("rally_index", 0)),
	])
	flight = {}


func _classify_miss() -> String:
	if bool(flight.get("read_failure", false)):
		return "read_failure"
	if bool(flight.get("mistake", false)):
		return "mistake"
	if bool(flight.get("cross_stun", false)):
		return "dash_stun"
	if bool(flight.get("dash", false)):
		return "dash_miss"
	var top_speed := 0.0
	for speed in boss_speed_window:
		top_speed = maxf(top_speed, speed)
	if top_speed < IMMOBILE_SPEED:
		return "immobile"
	return "reach"


func _track_points() -> void:
	var player_score := int(score_state.get("player_score"))
	var boss_score := int(score_state.get("boss_score"))
	if player_score == last_player_score and boss_score == last_boss_score:
		return
	var side := "player" if player_score > last_player_score else "boss"
	if trace:
		_trace("score %d-%d side=%s open=%s ball=%s vel=%s" % [player_score, boss_score, side, flight_side, str(scene.get("ball_pos")), str(scene.get("ball_vel"))])
	var open_side := flight_side
	var lock_at_score := post_score_lock
	var attributed := false
	if side == "player":
		if flight_side == "boss":
			_close_flight("missed")
			attributed = true
		else:
			unattributed_boss_misses += 1
	else:
		if flight_side == "player":
			_close_flight("missed")
			attributed = true
		else:
			unattributed_player_misses += 1
	var point := {
		"side": side,
		"exchanges": int(intensity.get_rally_exchange_count()) if intensity != null else -1,
		"boss_flights": rally_boss_flights,
		"t": snappedf(game_time, 0.01),
	}
	# 귀속 못 한 득점은 그 순간 열린 비행·잠금·마지막으로 닫힌 비행을 남긴다(진단용).
	if not attributed:
		var ball_now: Vector2 = scene.get("ball_pos")
		point["open"] = open_side
		point["lock"] = lock_at_score
		point["last_close"] = last_close.duplicate()
		point["ball"] = [snappedf(ball_now.x, 0.1), snappedf(ball_now.y, 0.1)]
	points.append(point)
	rally_boss_flights = 0
	post_score_lock = true
	last_player_score = player_score
	last_boss_score = boss_score
	if scoreboard != null and scoreboard.has_method("has_pending_game_reset") and bool(scoreboard.has_pending_game_reset()):
		match_over_seen = true


# ---- 자동 플레이어 ----------------------------------------------------------------------------------------------

func _drive_paddle(active: bool) -> void:
	if not active:
		_press(KEY_A, false)
		_press(KEY_D, false)
		return
	var player: Vector2 = scene.get("player_pos")
	var width := 155.0
	var width_value: Variant = scene.get("player_paddle_width")
	if width_value is float or width_value is int:
		width = float(width_value)
	var ball: Vector2 = scene.get("ball_pos")
	var velocity: Vector2 = scene.get("ball_vel")
	var field_width: float = Policy.get_width(scene)
	var incoming: bool = velocity.y > 0.01
	if incoming and not last_vy_positive:
		_new_incoming_ball(field_width)
	last_vy_positive = incoming
	var desired: float = field_width * 0.5
	if incoming:
		var frames_to_paddle: float = maxf(0.0, (player.y - ball.y) / velocity.y)
		var landing: float = _fold(ball.x + velocity.x * frames_to_paddle, BALL_RADIUS, field_width - BALL_RADIUS)
		desired = landing - aim_offset * width * 0.5 + aim_error
	target_queue.append(desired)
	while target_queue.size() > reaction_frames + 1:
		target_queue.pop_front()
	var error: float = target_queue[0] - (player.x + width * 0.5)
	_press(KEY_A, error < -MOVE_DEADBAND_PX)
	_press(KEY_D, error > MOVE_DEADBAND_PX)


func _new_incoming_ball(field_width: float) -> void:
	aim_error = rng.randfn(0.0, aim_sigma)
	match style:
		"random":
			aim_offset = rng.randf_range(-0.95, 0.95)
		"edge":
			if rng.randf() < 0.6:
				aim_offset = _away_from_boss_offset(field_width)
			else:
				aim_offset = rng.randf_range(-0.45, 0.45)
		_:
			aim_offset = rng.randf_range(-0.45, 0.45)


func _away_from_boss_offset(field_width: float) -> float:
	var boss_pos: Vector2 = scene.get("boss_pos")
	return 0.85 if boss_pos.x + _boss_width() * 0.5 < field_width * 0.5 else -0.85


func _boss_width() -> float:
	var value: Variant = scene.get("boss_paddle_width")
	return float(value) if value is float or value is int else 100.0


func _player_width() -> float:
	var value: Variant = scene.get("player_paddle_width")
	return float(value) if value is float or value is int else 155.0


# 화면 설정에서 프레임 상한을 고른 것과 같은 경로로 물리 틱을 맞춘다(바뀌면 다시 건다).
func _apply_physics_cap() -> void:
	if physics_cap <= 0 or registry == null or int(Engine.physics_ticks_per_second) == physics_cap:
		return
	var layout: Object = registry.get_cached_instance("battle_view_layout")
	if layout != null and layout.has_method("apply_render_fps_cap"):
		layout.apply_render_fps_cap(root, physics_cap)
		physics_cap_applied += 1


func _fold(x: float, low: float, high: float) -> float:
	var span: float = maxf(1.0, high - low)
	var t: float = fposmod(x - low, span * 2.0)
	if t > span:
		t = span * 2.0 - t
	return low + t


func _press(key: Key, pressed: bool) -> void:
	if bool(held.get(key, false)) == pressed:
		return
	held[key] = pressed
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)


func _release_keys() -> void:
	for key in held.keys():
		_press(key, false)


# ---- 결과 ------------------------------------------------------------------------------------------------------

func _finish(reason: String) -> void:
	if finished:
		return
	finished = true
	end_reason = reason
	_release_keys()
	var player_points := 0
	var boss_points := 0
	var exchanges_total := 0
	for point in points:
		if str(point["side"]) == "player":
			player_points += 1
		else:
			boss_points += 1
		exchanges_total += maxi(0, int(point["exchanges"]))
	var boss_resolved: int = int(boss_flights["returned"]) + int(boss_flights["missed"])
	var player_resolved: int = int(player_flights["returned"]) + int(player_flights["missed"])
	var result := {
		"probe": "boss_ai_miss_rate",
		"league": league,
		"stage": stage_floor,
		"variant": stage_variant,
		"battle_stage": battle_stage,
		"battle_variant": battle_variant,
		"battle_enraged": battle_enraged,
		"boss_paddle_width": battle_boss_paddle_width,
		"playfield_width": battle_playfield_width,
		"physics_tps": int(Engine.physics_ticks_per_second),
		"physics_cap": physics_cap,
		"physics_cap_applied": physics_cap_applied,
		"goal_override": goal_override,
		"goal_applied": goal_applied,
		"win_goal": int(score_state.get_win_goal()) if score_state != null else -1,
		"loss_goal": int(score_state.get_loss_goal()) if score_state != null else -1,
		"map_seed": map_seed_used,
		"style": style,
		"features": features,
		"seed": seed_value,
		"reaction_frames": reaction_frames,
		"aim_sigma_px": aim_sigma,
		"end_reason": end_reason,
		"game_seconds": snappedf(game_time, 0.1),
		"combat_seconds": snappedf(combat_time, 0.1),
		"points_player": player_points,
		"points_boss": boss_points,
		"rallies": points.size(),
		"avg_exchanges": snappedf(float(exchanges_total) / maxf(1.0, float(points.size())), 0.01),
		"boss_flights": boss_flights,
		"player_flights": player_flights,
		"boss_miss_rate": snappedf(float(boss_flights["missed"]) / maxf(1.0, float(boss_resolved)), 0.0001),
		"player_miss_rate": snappedf(float(player_flights["missed"]) / maxf(1.0, float(player_resolved)), 0.0001),
		"miss_causes": miss_causes,
		"near_misses": near_misses,
		"void_zones": void_zones,
		"unattributed_boss_misses": unattributed_boss_misses,
		"unattributed_player_misses": unattributed_player_misses,
		"points": points,
		"boss_records": boss_records,
	}
	print("BAMR_PROBE_RESULT " + JSON.stringify(result))
	# 경기 중인 씬을 그대로 두고 끄면 종료 때 자원 누수 경고가 쏟아진다. 씬을 먼저 내리고 몇 프레임 뒤 끈다.
	_teardown_and_quit.call_deferred()


func _teardown_and_quit() -> void:
	if monitor != null and is_instance_valid(monitor):
		monitor.queue_free()
	if current_scene != null:
		current_scene.queue_free()
	for _i in range(4):
		await process_frame
	quit(0)


func _capture_battle_identity() -> void:
	battle_captured = true
	var stage_value: Variant = scene.get("current_stage")
	battle_stage = int(stage_value) if stage_value != null else -1
	var variant_value: Variant = scene.get("stage1_boss_variant" if battle_stage == 1 else "stage_boss_variant")
	battle_variant = str(variant_value) if variant_value != null else ""
	battle_enraged = bool(scene.get("enraged_boss_active"))
	battle_boss_paddle_width = _boss_width()
	battle_playfield_width = Policy.get_width(scene)
	# BAMR_GOAL: 불씨 전투 목표를 늘려 부트 한 번에 공을 더 많이 잰다(기본 0 = 운영 목표). 점수에 기대는 보스 장치가
	# 운영 판과 달라질 수 있어 결과에 표시한다.
	if goal_override > 0 and score_state.has_method("configure_ember_goal") and bool(score_state.is_ember_mode()):
		score_state.configure_ember_goal(goal_override, goal_override)
		goal_applied = true


func _map_seed_for(floor_number: int, variant: String) -> int:
	var registry_script: Object = BossRegistry.new()
	for candidate in range(1, 513):
		var slots: Array = registry_script.get_seeded_floor_slots(floor_number, candidate)
		if not slots.is_empty() and str((slots[0] as Dictionary).get("variant", "")) == variant:
			return candidate
	return 0


func _first_slot_variant(floor_number: int) -> String:
	for slot: Variant in BossRegistry.FLOOR_BOSS_SLOTS.get(floor_number, []):
		if slot is Dictionary:
			return str((slot as Dictionary).get("variant", ""))
	return ""


func _retarget_new_run(tower: Object) -> String:
	if tower == null or not tower.has_method("has_pending_new_run_map") or not bool(tower.has_pending_new_run_map()):
		return "wait"
	var gate_id := ""
	for node: Variant in tower.get("_graph_nodes"):
		if node is Dictionary and int((node as Dictionary).get("floor", 0)) == stage_floor and bool((node as Dictionary).get("gatekeeper", false)):
			gate_id = str((node as Dictionary).get("id", ""))
	if gate_id.is_empty():
		return "retarget_no_gatekeeper"
	tower.set("_current_node_id", gate_id)
	tower.set("_route_source_node_id", gate_id)
	if str(tower.get("_current_node_id")) != gate_id or str(tower.get("_route_source_node_id")) != gate_id:
		return "retarget_not_applied"
	return "ok"


func _seeded_gatekeeper_variant(floor_number: int, map_seed: int) -> String:
	var slots: Array = BossRegistry.new().get_seeded_floor_slots(floor_number, map_seed)
	return str((slots[0] as Dictionary).get("variant", "")) if not slots.is_empty() else ""


func _trace(message: String) -> void:
	print("BAMR_TRACE t=%.3f %s" % [game_time, message])


func _env(key: String, fallback: String) -> String:
	var value := OS.get_environment(key).strip_edges()
	return fallback if value.is_empty() else value
