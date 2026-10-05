extends SceneTree

const Entry := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const Warmup := preload("res://scripts/core/battle_boot_warmup_controller.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Queue := preload("res://scripts/resources/boot_script_request_queue.gd")
const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")

# Measured on dcde9b488 (338 / 214 / 59), Smasher S1 / Dalji, result sheets excluded.
# Re-measured by the control tower on HEAD 58f9d9568 after FB23 R1 phase 2 landed
# (new-run map + floor-title chrome preparation moved into boot): 339 / 214 / 85.
# Content growth requires a reviewed explicit change to these ceilings.
# Counts are unique registrations, not uncached requests or elapsed time.
# F rev5 rebase onto a4b89184b: the base metadata is 340 after Ember landed.
# F adds exactly seven unique registrations: Viper/Commando skill configs,
# modal gate and character/stage/weather/Lingpet debug pickers (347 total).
# These are loading owners replacing cold first-use work, not new content.
# 2026-09-09 S5~7 계측 착지로 +1(진단 전용 `battle_perf_event_trace.gd` 가 확정 경로
# 스크립트에 preload 됨). 게임플레이 콘텐츠 증가가 아니므로 상한만 올린다.
# F rev6 adds the frame and warmup controllers before first-use callbacks.
# battle_resources was already registered; its priority changes, not its count.
# 관제탑 합산 재측정(2026-09-09, S5~7 계측 + F rev6 부트 오너 동시 착지 기준): 351.
# 2026-09-09 트레저 헌트 런타임 제거로 -2(폐지된 instant_treasure_hunt 의 잔재인
# treasure_hunt_runtime 과 그 프리웜 키가 확정 큐에서 빠졌다). 상한은 상한이라
# 줄어도 GREEN 이 나므로 실측 349 로 함께 내려 게이트를 조인다(c4 요청).
# 2026-09-10 관제탑 클린 실측 재정렬: 351 / 220 / 59.
#   scripts +2 = 새 확정 경로 스크립트 2종(short_hitstop_state, battle_perf_loadout_snapshot).
#   audio +6 = 사운드작업1 효과음 6종(db055c3e1)이 상한 동반 조정 없이 착지해 HEAD 가 RED 였다.
#   textures 85 -> 59 = 85 는 본 트리 battle_resources.gd WIP 가 만든 값이었다.
#     클린 HEAD 실측 59 로 조인다. 판정 환경은 그 축의 입력 오너가 clean 한 트리다.
# 2026-09-12 audio 220 -> 225: 사운드작업2(match_defeat_stinger, tower_floor_reveal
#   0f6285408) +2, 불씨 전광판 소멸 큐(41d2a11e2) +1 이 상한 동반 조정 없이 착지해
#   HEAD 가 223 RED 였고, 사운드작업3 수호령 소환/귀환 큐 2종이 +2. 실측 225 로 맞춘다.
# 2026-09-14 관제탑 클린 실측 재정렬: 357 / 225 / 61 (근두운비행 NR-1 착지 b6932fc87 뒤,
#   격리 게이트 트리 HEAD 재실행). scripts 351 -> 357 = 9/10 이후 상한 동반 조정 없이 착지한
#   부트 오너 5종(HEAD 288a19ae4 시점 356) + 근두운 상태 프리웜 모듈 1. textures 59 -> 61 =
#   기준선 60 + 근두운 오브 전환 프리웜 1. 게임플레이 콘텐츠 증가분이라 실측에 맞춘다.
# NR-3 (fc286c685 baseline): removing the assetless Nimbus module from explicit
# plans AND the catalog consumer lane measures 356 / 225 / 61. Tighten by one.
# NR-FX-2 rev1 (cf6275740 baseline): the Nimbus launch FX presentation module
# (boot plan + catalog consumer lane) and its Node host script are two new
# confirmed-path scripts, measured 358 / 225 / 61. Loading owners replacing a
# cold first-launch particle/material build, so the ceiling follows the measure.
# 2026-09-14 audio 225 -> 227: 노드 경로 선택 공 발사 장면의 노드 접촉 큐
#   (tower_route_node_hit) + 불씨 픽업 접촉 큐(tower_route_ember_pickup) 2종.
#   game_ui_feedback_audio step 0 확정 경로에 실리는 게임플레이 콘텐츠 증가분이라
#   실측 227 로 맞춘다(사용자 제공 WAV, GRT-036 인테이크 정규화).
# RS-10: 검기파 보스 적중 SFX +1 (cf9c53410의 노드/불씨 2종 유지): 227 -> 228.
# 2026-09-27 사용자 결정(G1 E 항목): 새 초식·자산 증가분을 반영해 확정 스크립트 364, 전환 텍스처 71 로 상한 갱신.
# G1 실측(0d68414e0) 364/228/71/4. 성능 개선 기록이 아니며, 첫 진입이 끊기면 예열을 줄이는 쪽으로 다시 본다.
# 2026-09-27 audio 228 -> 233: 무공 강화 연출 합성 큐(tower_reward_upgrade_forge) 1 + 수치 증가분
#   띵(tower_reward_upgrade_delta_ping_1..4) 4. game_ui_feedback_audio step 0 확정 경로에 실리는
#   콘텐츠 증가분이라 실측 233 으로 맞춘다(사용자 청감 선택 A안, 597303481 기준 228 + 5).
# 2026-09-27 audio 233 -> 234: 합성 큐 대신 사용자 지정 구매음(tower_reward_upgrade_press)과
#   강화 카드 등장음(tower_reward_upgrade_reveal) 2종, 띵 4 유지. 순증 +1, 실측 234.
# 2026-09-27 scripts +1: 활주구슬 주머니 경고 연출 모듈(hud_dash_pocket_alert_presentation)이 부트 7단계
#   get_selected_character_runtime_module_keys 목록 끝에 들어가 확정 경로가 1 늘었다(호스트는 preload 라 세지 않는다). 364 -> 365.
# 2026-10-04 scripts 365 -> 366: 득점의 손맛 실험 착지(사용자 결정 "게이지만 켜서"). 실제 플레이 기본값이 보스 다음 스킬
#   게이지(B7)를 켜서 부트 계획에 scoring_feel_runtime 이 들어가고, 이 씰도 그 기본값으로 잰다(_run 첫 줄). 실측 366/234/78/4.
#   연출 모듈의 로딩 오너 증가분이라 실측에 맞춘다. 텍스처 축 78 > 71 은 착지 전 HEAD(111260c0c)에서도 같은 RED 다
#   (달지 고프레임 시트 등 코드 상수, 이번 착지와 무관). 그 축의 상한 조정은 그 착지 몫으로 남긴다.
# 2026-10-05 audio 234 -> 236: 모닥불 노드 점화 연출의 도깨비불 모임(tower_campfire_wisp_merge)과 불 붙음
#   (tower_campfire_ignite) 2종. game_ui_feedback_audio step 0 확정 경로에 실리는 콘텐츠 증가분이라 실측 236.
# 2026-10-05 audio 236 -> 237: 오색 영기 구슬 전용 효과음(tower_route_magnet_orb) 1종, game_ui_feedback_audio step 0.
# 2026-10-05 scripts 366 -> 367: 즉살 연출 착지. 부트 선택 캐릭터 모듈에 instant_kill_state 가 들어가 확정 경로가 1 늘었다(호스트·렌더러·판정 규칙은 preload 라 세지 않는다). 착지 트리 사본 실측 367/237/76/4, 텍스처 축 76 > 71 은 순수 HEAD 사본도 같은 RED.
#   같은 날 관통 판정으로 넓히며(지맥진동 바위로도 난다) 모든 캐릭터가 같은 모듈을 받는다. 이 씰이 재는 한미량 경로는 그대로 367.
const MAX_CONFIRM_SCRIPTS := 367
const MAX_CONFIRM_AUDIO := 237
const MAX_TRANSITION_TEXTURES := 71
const MAX_SYNTHETIC_FRAMES := 4
const REVERSE_ENV := "LOADING_I_BUDGET_REVERSE"

var failures: Array[String] = []

class Owner:
	extends RefCounted
	var current_stage := 1
	var selected_character_type := "smasher"

class Item:
	extends RefCounted
	var tick := 0
	var last_tick := -1
	var steps := 0
	func prewarm_initialization_step(_reset: bool, _threaded: bool) -> bool:
		if tick != last_tick:
			last_tick = tick
			steps += 1
		return steps >= 3
	func get_initialization_prewarm_debug_label() -> String:
		return str(steps)
	func has_threaded_initialization_in_flight() -> bool:
		return steps < 3

class Registry:
	extends RefCounted
	var tick := 0
	var item := Item.new()
	func get_instance(key: String) -> Object:
		return item if key == "active_item_runtime" else null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)
	func request_threaded_script(_key: String, _subthreads: bool = true) -> bool:
		return true
	func is_threaded_script_ready(key: String) -> bool:
		return key != "battle_resources" or tick >= 4

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	# 실제 플레이 기본값으로 잰다. 스크립트 스모크는 득점의 손맛 실험을 꺼진 채 돌리지만(실험 스위치 주석), 실제 플레이는
	# 보스 다음 스킬 게이지를 기본으로 켜므로 부트 계획에 실험 런타임이 들어간다(2026-10-04 착지).
	ScoringFeelExperiment.debug_set_features(ScoringFeelExperiment.GAME_DEFAULT_FEATURES)
	var scripts: Dictionary = {}
	for request in Entry.collect_script_requests("smasher", 1):
		scripts[request["path"]] = true
	var audio_paths: Dictionary = {}
	for path in Entry.collect_audio_paths():
		audio_paths[path] = true
	var textures: Dictionary = {}
	var resources := Resources.new()
	for job in resources.get_transition_texture_prewarm_jobs({
		"selected_character_type": "smasher", "current_stage": 1,
		"stage1_boss_variant": "dalji", "include_result_sheets": false,
	}):
		textures[job["path"]] = true
	match OS.get_environment(REVERSE_ENV):
		"script":
			for index in range(MAX_CONFIRM_SCRIPTS + 1):
				scripts["fixture://script/%d" % index] = true
		"audio":
			for index in range(MAX_CONFIRM_AUDIO + 1):
				audio_paths["fixture://audio/%d" % index] = true
		"texture":
			for index in range(MAX_TRANSITION_TEXTURES + 1):
				textures["fixture://texture/%d" % index] = true
	var frames := _synthetic_frames()
	_expect(scripts.size() <= MAX_CONFIRM_SCRIPTS, "confirmed script budget exceeded")
	_expect(audio_paths.size() <= MAX_CONFIRM_AUDIO, "confirmed audio budget exceeded")
	_expect(textures.size() <= MAX_TRANSITION_TEXTURES, "transition texture budget exceeded")
	_expect(frames <= MAX_SYNTHETIC_FRAMES, "synthetic warmup frame budget exceeded")
	_expect(not Queue.active and Queue.jobs.is_empty(), "seal must not enqueue/load scripts")
	_expect(Loader.boot_audio_jobs.is_empty(), "seal must not enqueue/load audio")
	_expect(Loader.get_threaded_texture_batch_request_count() == 0, "seal must not enqueue/load textures")
	print("LOADING_I_BUDGET scripts=%d audio=%d textures=%d synthetic_frames=%d" % [scripts.size(), audio_paths.size(), textures.size(), frames])
	ScoringFeelExperiment.debug_clear_override()
	for failure in failures:
		push_error(failure)
	print("loading_i_budget_tripwire_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "FAILED", failures.size()])
	quit(0 if failures.is_empty() else 1)

func _synthetic_frames() -> int:
	var reverse := OS.get_environment(REVERSE_ENV) == "frames"
	if reverse:
		OS.set_environment(Warmup.INDEPENDENT_WORK_REVERSE_FIXTURE_ENV, "1")
	var warmup := Warmup.new()
	var registry := Registry.new()
	var owner := Owner.new()
	# Bypass registration: this fixture never calls a loader or creates assets.
	warmup.boot_warmup_step = 2
	var frames := 0
	while not warmup.is_finished() and frames < 30:
		frames += 1
		registry.tick = frames
		registry.item.tick = frames
		warmup.run_boot_warmup_steps_budgeted(owner, Callable(registry, "get_instance"), Callable(), Callable(), 1_000_000)
	_expect(warmup.is_finished(), "production scheduler must reach its terminal barrier")
	_expect(not Loader.is_boot_texture_batch_enabled(), "scheduler must release its batch scope")
	if reverse:
		OS.unset_environment(Warmup.INDEPENDENT_WORK_REVERSE_FIXTURE_ENV)
	return frames

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
