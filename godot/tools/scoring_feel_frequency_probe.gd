extends SceneTree

# 득점의 손맛 실험 빈도 프로브 (2026-09-29, 도구 전용 · CI 목록 밖).
#
# 기획 목표는 "격전 한 전투에 결정타 1~3회"다. 사람이 칠 수 없는 여행 중에 수치를 1차로 맞추기 위해, 실제 1층 달지 전투를
# (탑 시작 카드 진입, 불씨 규칙, 실제 보스 AI·공 물리·득점 흐름) 입력 주입 자동 플레이어로 끝까지 치고 사건을 센다.
# 부트·입력 방식은 stutter_m7_viper_live_probe 와 같다(change_scene_to_file + A/D 키 이벤트).
#
# 자동 플레이어(사람 흉내, 기본 타구만): 공이 오는 동안 도착 x 를 벽 반사까지 접어 예측하고, 반응 지연(프레임)만큼 늦게
# 그 자리로 간다. 공마다 조준 접점(hit_pos)과 위치 오차를 한 번 뽑는다. 활주·아이템은 쓰지 않는다. 초식은 SFB_SKILLS=1
# 일 때만 쓴다 — 끄면 초식 공 반환·상태이상 충전이 빠지므로 결과는 "기본기만 쓰는 플레이어"의 하한이다.
#   SFB_STYLE=neutral : 접점 −0.45..0.45 (가운데 위주)
#   SFB_STYLE=edge    : 60% 는 보스 반대쪽 가장자리(±0.85), 40% 는 neutral
#   SFB_STYLE=random  : 접점 −0.95..0.95
#   SFB_SKILLS=1      : 스매셔 기본 장착 초식. 기력이 되고 (프로브가 잰) 쿨타임이 지났으면 공이 오기 직전에
#                       천뢰격(SPACE 를 접촉까지 누름) 또는 벽력타(방향키 떼고 방향+SPACE 를 같은 프레임에 새로 누름).
#                       방향은 보스 반대쪽. 발동 여부는 접촉 뒤 기력 감소(천뢰격)·drive_ball_active(벽력타)로 센다.
#   SFB_AWARE=1(기본) : 게이지가 가득 차 깜빡이면(무너짐 대기) 치기 약 0.5초 전 보스의 지금 자리를 보고, 벽 반사까지
#                       접어 보스 줄에 닿는 x 가 보스에서 더 먼 쪽 가장자리(±0.85)로 친다. 보스는 이 타구에 맞춰
#                       그 자리에 멈춘다(사람은 대기 표시를 보고 멈출 보스를 피해 친다). 0 이면 스타일 그대로.
# 자동 플레이어 난수는 자체 RandomNumberGenerator 라 게임의 전역 RNG 흐름을 바꾸지 않는다.
#
# 환경 변수: SFB_LEAGUE(junior|champion|limit|mythic), SFB_STYLE, SFB_SEED, SFB_FEATURES(on|off|all|목록),
# SFB_SKILLS(0|1), SFB_AWARE(0|1), SFB_REACTION_FRAMES(기본 10), SFB_AIM_SIGMA_PX(기본 9), SFB_MAX_SECONDS(게임 초, 기본 900).
# SFB_STAGE(기본 1), SFB_VARIANT(층 수문장 보스, 기본 = 그 층 첫 칸): 2층 이상 수문장 전투(2026-10-01 추가).
#   런은 늘 1층 입구에서 시작한다(`_build_generated_graph` 는 시작 층을 받지 않는다). 그래서 그 층 수문장이 요청 보스인
#   지도 시드를 고르고, 부트는 그 시드의 1층 수문장으로 평소처럼 한 뒤, 시작 카드 전에 부트가 준비한 새 런 지도의 도착 노드
#   (`_current_node_id`)를 층 N 수문장으로 바꾼다. 그다음은 생산 경로 그대로다: 지도 전환 완료가 그 노드의 보스 전투와
#   층 불씨 지급을 하고, 전투 전환 로딩이 `configure_ember_battle` 로 그 노드의 보스 불씨를 건다.
#   층 사이의 다른 지급·손실·보상은 없다(1층 시작 불씨 + 층 N 도착 지급 한 번).
# 출력: 마지막에 한 줄 "SFB_PROBE_RESULT {json}".

const Experiment := preload("res://scripts/core/scoring_feel_experiment.gd")
const BossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const ScoringFeelRuntime := preload("res://scripts/core/scoring_feel_runtime.gd")

const BALL_RADIUS := 14.3
const MOVE_DEADBAND_PX := 6.0
const STALL_LIMIT_SEC := 25.0
const FIRST_COMBAT_LIMIT_SEC := 180.0
# 스매셔 기본 장착 초식(smasher_skill_config.gd). 쿨타임은 프로브가 발동 시각으로 따로 잰다(여유 0.5초).
const SKILL_DRIVE := "drive"
const SKILL_POWER := "power_smashing"
const SKILL_COSTS := {"drive": 150.0, "power_smashing": 300.0}
const SKILL_COOLDOWN_SEC := {"drive": 15.5, "power_smashing": 35.5}
# 벽력타 입력 버퍼는 16프레임까지 산다(smasher_drive_input_buffer_state). 접촉 예상 12프레임 안에서 넣는다.
const SKILL_ARM_FRAMES := 12.0
# 피해 치기 판단 시점(접촉 예상 프레임)과 가장자리 타구의 명목 가로 이동 비율(약 42°).
const AWARE_DECIDE_FRAMES := 30.0
const AWARE_LATERAL_RATIO := 0.9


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
var features := "on"
var seed_value := 20260929
var reaction_frames := 10
var aim_sigma := 9.0
var max_seconds := 900.0
var stage_floor := 1
var stage_variant := ""
var map_seed_used := 0
var boss_ember_goal := 0
var player_ember_goal := 0
# 첫 전투 프레임에 읽은 실제 층·보스·불씨 목표(요청과 다르면 결과에서 걸러 낸다).
var battle_stage := -1
var battle_variant := ""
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
var player_hits := 0
var last_ball_vy := 0.0
var last_stagger_snapshot: Dictionary = {}
var hit_buckets: Dictionary = {}
var skills_enabled := false
var aware := true
var aware_shots := 0
var aware_decided := false
# 0 대기, 1 방향키를 뗀 프레임(벽력타 새 에지 준비), 2 누르는 중.
var skill_step := 0
var skill_frames := 0
var skill_dir := 0
var skill_kind := ""
var skill_armed_this_ball := false
var gauge_before_contact := 0.0
var last_skill_time := {"drive": -100.0, "power_smashing": -100.0}
var skill_attempts := {"drive": 0, "power_smashing": 0}
var skill_activations := {"drive": 0, "power_smashing": 0}
# 오프라인 재계산용 사건 기록: 충전 [게임초, 종류, 랠리 단계, 그때까지 무너짐 수], 무너짐 [게임초].
var charge_counts_seen: Dictionary = {}
var charge_events: Array = []
var break_events: Array = []
var last_break_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	league = _env("SFB_LEAGUE", league)
	style = _env("SFB_STYLE", style)
	features = _env("SFB_FEATURES", features)
	seed_value = int(_env("SFB_SEED", str(seed_value)))
	reaction_frames = clampi(int(_env("SFB_REACTION_FRAMES", str(reaction_frames))), 0, 60)
	aim_sigma = maxf(0.0, float(_env("SFB_AIM_SIGMA_PX", str(aim_sigma))))
	max_seconds = clampf(float(_env("SFB_MAX_SECONDS", str(max_seconds))), 30.0, 3600.0)
	skills_enabled = _env("SFB_SKILLS", "0") == "1"
	aware = _env("SFB_AWARE", "1") == "1"
	stage_floor = clampi(int(_env("SFB_STAGE", "1")), 1, 8)
	stage_variant = _env("SFB_VARIANT", "dalji" if stage_floor == 1 else _first_slot_variant(stage_floor))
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
	var boot_frames := 0
	var retargeted := stage_floor == 1
	while boot_frames < 60 * 600:
		await process_frame
		boot_frames += 1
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
	game_time += delta
	var active: bool = (
		bool(scene.get("ball_active"))
		and not bool(round_state.is_waiting_for_serve())
		and not bool(modal.should_block_battle_physics(Callable(registry, "get_cached_instance")))
	)
	var scoreboard_active: bool = scoreboard != null and bool(scoreboard.is_active())
	if active:
		if not battle_captured:
			_capture_battle_identity()
		combat_time += delta
		stall_time = 0.0
	elif combat_time > 0.0 and not scoreboard_active and not bool(round_state.is_waiting_for_serve()):
		# 첫 전투 전(새 런 지도·층 전환 로딩)은 세지 않는다. 그 구간은 아래 첫 전투 한도가 맡는다.
		stall_time += delta
	_track_points()
	_poll_stagger_events()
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


func _track_points() -> void:
	var player_score := int(score_state.get("player_score"))
	var boss_score := int(score_state.get("boss_score"))
	if player_score == last_player_score and boss_score == last_boss_score:
		return
	var side := "player" if player_score > last_player_score else "boss"
	var runtime: Object = registry.get_cached_instance("scoring_feel_runtime")
	var decisive := false
	if runtime != null and runtime.has_method("get_last_score_result"):
		decisive = bool(runtime.get_last_score_result().get("decisive", false))
		# 전투 경계(리셋)가 게이지를 0 으로 되돌리기 전에 득점마다 떠 둔다.
		last_stagger_snapshot = runtime.stagger.get_debug_state()
	points.append({
		"side": side,
		"exchanges": int(intensity.get_rally_exchange_count()) if intensity != null else -1,
		"decisive": decisive,
		"t": snappedf(game_time, 0.01),
	})
	last_player_score = player_score
	last_boss_score = boss_score
	if scoreboard != null and scoreboard.has_method("has_pending_game_reset") and bool(scoreboard.has_pending_game_reset()):
		match_over_seen = true


# 충전 횟수가 늘어난 종류를 사건으로 적는다(도구 전용이라 프레임마다 디버그 사전을 읽어도 된다).
func _poll_stagger_events() -> void:
	var runtime: Object = registry.get_cached_instance("scoring_feel_runtime")
	if runtime == null or runtime.get("stagger") == null:
		return
	var state: Dictionary = runtime.stagger.get_debug_state()
	var counts: Dictionary = state.get("charge_counts", {})
	var tier: int = ScoringFeelRuntime.read_rally_tier_from_registry(registry)
	for kind in counts.keys():
		var now := int(counts[kind])
		var before := int(charge_counts_seen.get(kind, 0))
		for i in range(maxi(0, now - before)):
			charge_events.append([snappedf(game_time, 0.01), str(kind), tier, last_break_count])
		charge_counts_seen[kind] = now
	var breaks := int(state.get("break_count", 0))
	if breaks > last_break_count:
		break_events.append(snappedf(game_time, 0.01))
	last_break_count = breaks


func _drive_paddle(active: bool) -> void:
	if not active:
		_press(KEY_A, false)
		_press(KEY_D, false)
		_press(KEY_SPACE, false)
		skill_step = 0
		skill_kind = ""
		# 서브 대기 동안 남은 아래쪽 속도가 서브 첫 프레임을 플레이어 타격으로 세지 않게.
		last_ball_vy = 0.0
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
	if last_ball_vy > 0.01 and velocity.y < -0.01 and ball.y > 375.0:
		player_hits += 1
		# 접점 분포(반환 직후 한 프레임의 공 x 로 근사): 정타 <0.05, 중앙 옆 <0.15, 보통, 가장자리 >0.75.
		var contact: float = absf((ball.x - (player.x + width * 0.5)) / maxf(1.0, width * 0.5))
		var bucket := "edge" if contact > 0.75 else ("normal" if contact >= 0.15 else ("mid" if contact >= 0.05 else "sweet"))
		hit_buckets[bucket] = int(hit_buckets.get(bucket, 0)) + 1
		_note_skill_contact()
	# 천뢰격 정지 동안 세로 속도가 0 이 되어도 반환 에지를 놓치지 않게, 움직이는 프레임의 부호만 기억한다.
	if absf(velocity.y) > 0.01:
		last_ball_vy = velocity.y
	last_vy_positive = incoming
	var desired: float = field_width * 0.5
	var frames_to_paddle := INF
	if incoming:
		frames_to_paddle = maxf(0.0, (player.y - ball.y) / velocity.y)
		var landing: float = _fold(ball.x + velocity.x * frames_to_paddle, BALL_RADIUS, field_width - BALL_RADIUS)
		if aware and not aware_decided and frames_to_paddle <= AWARE_DECIDE_FRAMES and _is_break_pending():
			aware_decided = true
			aware_shots += 1
			aim_offset = _aware_offset(landing, player.y, field_width)
		desired = landing - aim_offset * width * 0.5 + aim_error
	target_queue.append(desired)
	while target_queue.size() > reaction_frames + 1:
		target_queue.pop_front()
	var delayed: float = target_queue[0]
	var error: float = delayed - (player.x + width * 0.5)
	if skills_enabled and _step_skill(incoming, frames_to_paddle, field_width):
		return
	_press(KEY_A, error < -MOVE_DEADBAND_PX)
	_press(KEY_D, error > MOVE_DEADBAND_PX)


# 반환 true = 이번 프레임의 A/D 는 초식 입력이 정했다(이동 제어를 건너뛴다).
func _step_skill(incoming: bool, frames_to_paddle: float, field_width: float) -> bool:
	if skill_step == 0:
		if not incoming or skill_armed_this_ball or frames_to_paddle > SKILL_ARM_FRAMES or frames_to_paddle < 2.0:
			return false
		var gauge := float(scene.get("special_gauge"))
		var kind := ""
		if gauge >= float(SKILL_COSTS[SKILL_POWER]) and game_time - float(last_skill_time[SKILL_POWER]) >= float(SKILL_COOLDOWN_SEC[SKILL_POWER]):
			kind = SKILL_POWER
		elif gauge >= float(SKILL_COSTS[SKILL_DRIVE]) and game_time - float(last_skill_time[SKILL_DRIVE]) >= float(SKILL_COOLDOWN_SEC[SKILL_DRIVE]):
			kind = SKILL_DRIVE
		if kind == "":
			return false
		skill_armed_this_ball = true
		skill_kind = kind
		skill_attempts[kind] = int(skill_attempts[kind]) + 1
		gauge_before_contact = gauge
		var boss_pos: Vector2 = scene.get("boss_pos")
		skill_dir = 1 if boss_pos.x + 50.0 < field_width * 0.5 else -1
		skill_frames = 0
		if kind == SKILL_POWER:
			# 천뢰격: 접촉 순간 SPACE 가 눌려 있으면 된다. 이동은 그대로 둔다.
			_press(KEY_SPACE, true)
			skill_step = 2
			return false
		_press(KEY_A, false)
		_press(KEY_D, false)
		_press(KEY_SPACE, false)
		skill_step = 1
		return true
	if skill_step == 1:
		_press(KEY_D if skill_dir > 0 else KEY_A, true)
		_press(KEY_SPACE, true)
		skill_step = 2
		return true
	skill_frames += 1
	if skill_kind == SKILL_POWER:
		if not incoming or skill_frames > 30:
			_press(KEY_SPACE, false)
			skill_step = 0
		return false
	# 벽력타: 에지만 있으면 버퍼가 잡는다. 한 프레임 뒤 SPACE 를 떼고 이동 제어로 돌아간다.
	_press(KEY_SPACE, false)
	skill_step = 0
	return false


func _note_skill_contact() -> void:
	if not skills_enabled or skill_kind == "":
		return
	var spent: float = gauge_before_contact - float(scene.get("special_gauge"))
	var activated := false
	if skill_kind == SKILL_DRIVE:
		activated = bool(scene.get("drive_ball_active")) or spent >= float(SKILL_COSTS[SKILL_DRIVE]) * 0.6
	else:
		activated = spent >= float(SKILL_COSTS[SKILL_POWER]) * 0.7
	if activated:
		skill_activations[skill_kind] = int(skill_activations[skill_kind]) + 1
		last_skill_time[skill_kind] = game_time
	_press(KEY_SPACE, false)
	skill_step = 0
	skill_kind = ""


func _new_incoming_ball(field_width: float) -> void:
	skill_armed_this_ball = false
	aware_decided = false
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


func _is_break_pending() -> bool:
	var runtime: Object = registry.get_cached_instance("scoring_feel_runtime") if registry != null else null
	return runtime != null and runtime.get("stagger") != null and bool(runtime.stagger.is_pending_break())


# 보스는 무너짐 타구를 치는 순간 그 자리에 멈춘다. 오른쪽·왼쪽 가장자리 타구가 보스 줄에 닿는 x 를 벽 반사까지 접어
# 보고, 보스 중심에서 더 먼 쪽을 고른다.
func _aware_offset(landing: float, player_y: float, field_width: float) -> float:
	var boss_pos: Vector2 = scene.get("boss_pos")
	var boss_width := 100.0
	var boss_width_value: Variant = scene.get("boss_paddle_width")
	if boss_width_value is float or boss_width_value is int:
		boss_width = float(boss_width_value)
	var boss_center: float = boss_pos.x + boss_width * 0.5
	var lateral: float = maxf(0.0, player_y - boss_pos.y) * AWARE_LATERAL_RATIO
	var right: float = _fold(landing + lateral, BALL_RADIUS, field_width - BALL_RADIUS)
	var left: float = _fold(landing - lateral, BALL_RADIUS, field_width - BALL_RADIUS)
	return 0.85 if absf(right - boss_center) >= absf(left - boss_center) else -0.85


func _away_from_boss_offset(field_width: float) -> float:
	var boss_pos: Vector2 = scene.get("boss_pos")
	return 0.85 if boss_pos.x + 50.0 < field_width * 0.5 else -0.85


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


func _finish(reason: String) -> void:
	if finished:
		return
	finished = true
	end_reason = reason
	_release_keys()
	var runtime: Object = registry.get_cached_instance("scoring_feel_runtime") if registry != null else null
	var stagger_state: Dictionary = last_stagger_snapshot
	if stagger_state.is_empty() and runtime != null and runtime.get("stagger") != null:
		stagger_state = runtime.stagger.get_debug_state()
	var player_points := 0
	var boss_points := 0
	var decisive := 0
	var exchanges_total := 0
	for point in points:
		if str(point["side"]) == "player":
			player_points += 1
		else:
			boss_points += 1
		if bool(point["decisive"]):
			decisive += 1
		exchanges_total += maxi(0, int(point["exchanges"]))
	var result := {
		"league": league,
		"stage": stage_floor,
		"variant": stage_variant,
		"battle_stage": battle_stage,
		"battle_variant": battle_variant,
		"map_seed": map_seed_used,
		"boss_ember": boss_ember_goal,
		"player_ember": player_ember_goal,
		"style": style,
		"features": features,
		"seed": seed_value,
		"reaction_frames": reaction_frames,
		"aim_sigma_px": aim_sigma,
		"skills": skills_enabled,
		"aware": aware,
		"aware_shots": aware_shots,
		"skill_attempts": skill_attempts,
		"skill_activations": skill_activations,
		"end_reason": end_reason,
		"game_seconds": snappedf(game_time, 0.1),
		"combat_seconds": snappedf(combat_time, 0.1),
		"points_player": player_points,
		"points_boss": boss_points,
		"rallies": points.size(),
		"avg_exchanges": snappedf(float(exchanges_total) / maxf(1.0, float(points.size())), 0.01),
		"player_hits": player_hits,
		"hit_buckets": hit_buckets,
		"decisive_points": decisive,
		"breaks": int(stagger_state.get("break_count", 0)),
		"stagger_value_end": snappedf(float(stagger_state.get("value", 0.0)), 0.1),
		"charge_counts": stagger_state.get("charge_counts", {}),
		"charge_total": snappedf(float(stagger_state.get("charge_total", 0.0)), 0.1),
		"points": points,
		"charge_events": charge_events,
		"break_events": break_events,
	}
	print("SFB_PROBE_RESULT " + JSON.stringify(result))
	quit(0)


# 그 층 수문장(섞인 칸의 첫 칸)이 요청 보스인 첫 지도 시드. 1층 달지는 예전 달지 전용 함수와 같은 값이다.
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


# 2층 이상: 부트가 준비한 새 런 지도(시작 카드 뒤 첫 도착)의 도착 노드를 층 N 수문장으로 바꾼다.
# 반환 "ok" = 바꿈, "wait" = 탑 준비 전, 그 밖 = 실패 사유. set() 뒤 실제로 바뀌었는지 읽어 확인한다(GRT-040).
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


# 첫 전투 프레임: 실제로 붙은 층·보스와 불씨 목표(보스 불씨 = 이길 득점, 플레이어 불씨 = 질 실점).
func _capture_battle_identity() -> void:
	battle_captured = true
	var stage_value: Variant = scene.get("current_stage")
	battle_stage = int(stage_value) if stage_value != null else -1
	var variant_value: Variant = scene.get("stage1_boss_variant" if battle_stage == 1 else "stage_boss_variant")
	battle_variant = str(variant_value) if variant_value != null else ""
	boss_ember_goal = int(score_state.get_win_goal())
	player_ember_goal = int(score_state.get_loss_goal())


func _env(key: String, fallback: String) -> String:
	var value := OS.get_environment(key).strip_edges()
	return fallback if value.is_empty() else value
