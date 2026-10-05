extends RefCounted

const FBootTrace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")

const LoadingDiagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const BootScriptQueue := preload("res://scripts/resources/boot_script_request_queue.gd")
const EntryScriptPrewarm := preload("res://scripts/core/battle_entry_script_prewarm.gd")

const BattleBootWarmupSampleLabels := preload("res://scripts/core/battle_boot_warmup_sample_labels.gd")
const BattleBootWarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ActiveItemHelperPlan := preload("res://scripts/items/active_item_runtime_helper_plan.gd")
const StageClearResultHandlerRegistry := preload(
	"res://scripts/core/stage_clear_result_handler_registry.gd"
)

const BOOT_WARMUP_TOTAL_STEPS := 21
# Frame-budgeted step batching. The boot loading path used to advance exactly
# one warmup (sub)step per process frame, so an entry loading of ~2,100 step
# invocations was paced by wall-clock frame rate (~30s at 72 FPS for ~11s of
# measured work; most substeps are sub-millisecond). The budgeted loop packs
# synchronous substeps into one frame until the time budget is spent, but must
# yield the frame whenever the current step waits on work only a real frame
# can advance:
# - the shared threaded texture/audio prewarm slot: its bounded-fallback
#   counters assume ~1 poll per frame, so same-frame spin-polling would hit
#   MAX_POLLS early and demote big threaded sheet loads to synchronous
#   main-thread fallbacks (see project_resource_loader.gd), and
# - the BattlePsoPrewarmer node: GPU pipeline warmup advances per rendered
#   frame, not per call.
# BOOT_WARMUP_MAX_STEPS_PER_FRAME bounds any unknown wait-poll step that
# returns "call me again" without making observable progress.
# Keep synchronous batching below half of the 48 FPS frame interval so the
# visible loading VFX still receives a render cadence while warmup advances.
const BOOT_WARMUP_FRAME_BUDGET_USEC := 8000
# The battle/idle contract above stays at 8ms. Only the fully obscured boot
# loading screen opts into this larger budget. If the preceding loading frame
# already missed the 30 FPS presentation floor, back off to 20ms; otherwise
# pack up to 24ms of synchronous warmup work into the frame.
const BOOT_LOADING_FRAME_BUDGET_USEC := 24000
const BOOT_LOADING_SLOW_FRAME_BUDGET_USEC := 20000
const BOOT_LOADING_30_FPS_INTERVAL_USEC := 33333
const BOOT_LOADING_BUDGET_REVERSE_FIXTURE_ENV := "STUTTER_E_DISABLE_LOADING_BUDGET_FIXTURE"
const BOOT_WARMUP_MAX_STEPS_PER_FRAME := 128
const BOOT_WARMUP_SLOW_PHASE_USEC := 50_000
const BOOT_WARMUP_READY_WAIT_MAX_USEC := 1000
const BOOT_WARMUP_FRAME_CLASSIFY_ENV := "PINGFIGHTER_BOOT_WARMUP_CLASSIFY"
const BOOT_WARMUP_FRAME_CLASS_BUDGET_EXHAUSTED := "budget_exhausted_work"
const BOOT_WARMUP_FRAME_CLASS_READY_WAIT := "ready_wait_poll"
const BOOT_WARMUP_FRAME_CLASS_OTHER := "other"
const MODULE_SCRIPT_REQUEST_AHEAD := 12
const CROSS_STEP_LOOKAHEAD_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_REV1_DISABLE_CROSS_STEP_LOOKAHEAD_FIXTURE"
)
const NEXT_MODULE_GROUP_BY_BOOT_STEP := {
	11: "item_runtime",
	12: "update_runtime",
	13: "ball_runtime",
	14: "draw_runtime",
}
const STAGE_CLEAR_RESULT_MODULE_KEY := "stage_clear_result_screen"
const STAGE_CLEAR_RESULT_USE_SUB_THREADS := false
const RESOURCE_PREWARM_CONTROLLER_MODULE_KEY := "battle_boot_resource_prewarm_controller"
const BATTLE_RESOURCES_MODULE_KEY := "battle_resources"
const GAME_AUDIO_MODULE_KEY := "game_audio"
const STAGE1_PILLAR_BACKGROUND_MODULE_KEY := "stage1_pillar_background"
const STAGE_LANDING_INTRO_MODULE_KEY := "stage_landing_intro"
const STAGE_BALL_SPAWN_INTRO_MODULE_KEY := "stage_ball_spawn_intro"
const MYTHIC_ITEM_RUNTIME_MODULE_KEY := "mythic_item_runtime"
const TOWER_ASCENT_FLOW_OWNER_MODULE_KEY := "tower_ascent_flow_owner"
const TOWER_START_CARD_STATE_MODULE_KEY := "tower_start_card_state"
const EARLY_THREADED_MODULE_KEYS := [
	RESOURCE_PREWARM_CONTROLLER_MODULE_KEY,
	BATTLE_RESOURCES_MODULE_KEY,
	GAME_AUDIO_MODULE_KEY,
	STAGE1_PILLAR_BACKGROUND_MODULE_KEY,
	STAGE_LANDING_INTRO_MODULE_KEY,
	STAGE_BALL_SPAWN_INTRO_MODULE_KEY,
	MYTHIC_ITEM_RUNTIME_MODULE_KEY,
	TOWER_ASCENT_FLOW_OWNER_MODULE_KEY,
	TOWER_START_CARD_STATE_MODULE_KEY,
	"battle_scene_config",
	"battle_scene_bootstrap",
	"battle_scene_lifecycle",
	"battle_view_layout",
	"battle_scene_update_driver",
	"battle_scene_update_prewarm_driver",
]
const PSO_PREWARMER_NODE_NAME := "BattlePsoPrewarmer"
const BOOT_WARMUP_SAMPLE_PREFIX := "process.intro.boot_warmup_step."
const BOOT_WARMUP_STATUS_BY_STEP := {
	0: "전투 화면 준비 중",
	1: "인트로 리소스 확인 중",
	2: "핵심 전투 리소스 불러오는 중",
	3: "플레이어 리소스 불러오는 중",
	4: "보스 리소스 불러오는 중",
	5: "한미량 초식 그림 준비 중",
	6: "세린 초식 그림 준비 중",
	7: "전투 캐시 정리 중",
	8: "오디오 장치 준비 중",
	9: "스테이지 BGM 준비 중",
	10: "전투 리소스 마무리 중",
	11: "전투 시작 준비 중",
	12: "아이템 런타임 준비 중",
	13: "업데이트 런타임 준비 중",
	14: "공 물리 런타임 준비 중",
	15: "드로우 런타임 준비 중",
	16: "스테이지 인트로 준비 중",
	17: "스테이지 런타임 준비 중",
	18: "결과 화면 리소스 준비 중",
	19: "전투 상태 초기화 중",
	20: "첫 프레임 정리 중",
}

var prewarmed_module_groups: Dictionary = {}
var prewarm_module_group_indices: Dictionary = {}
var boot_warmup_step: int = 0
var boot_warmup_finished: bool = false
var completed_boot_steps: Dictionary = {}
var active_helper_script_cache: RefCounted = ActiveItemHelperPlan.script_prewarm_cache
var active_helper_script_request_index := 0
var resource_script_wait_frames := 0
var _resource_script_last_wait_frame := -1
const INDEPENDENT_WORK_REVERSE_FIXTURE_ENV := "STUTTER_H_DISABLE_INDEPENDENT_WORK_FIXTURE"
var module_initialization_thread_in_flight: bool = false
var required_module_script_wait_in_flight: bool = false
var boot_module_script_requests_started: Dictionary = {}
var result_script_request_started: bool = false
var update_runtime_registry_adapter: Object = null
var boot_warmup_frame_classification_enabled := (
	OS.has_environment(BOOT_WARMUP_FRAME_CLASSIFY_ENV)
	and OS.get_environment(BOOT_WARMUP_FRAME_CLASSIFY_ENV).strip_edges() != "0"
)
var boot_warmup_frame_classification_serial := 0
var boot_warmup_last_frame_classification: Dictionary = {}
var independent_cache_completed: Dictionary = {}
var independent_cache_details: Dictionary = {}
var completed_script_cache: Dictionary = {}
var _character_info_dependency_keys: Array = []

# These entries only build detached module graphs / resource caches. They do
# not apply update/ball/draw contexts, attach runtime nodes, or start intro/PSO.
const INDEPENDENT_CACHE_KEYS := ["battle_textures", "active_item_runtime", "mythic_item_runtime",
	"dalji_vision_chosik_state", "gaksital_vision_chosik_state", "cheongringwi_vision_chosik_state",
	"molewang_vision_chosik_state",
	"lingpet_egg_runtime", "runtime_perk_state", "weather_event_renderer",
	"smasher_overdrive_state", "lingpet_rail_card", "perk_overlay_assets", "active_assets", "guardian_egg_assets", "stage_landing_intro", "mythic_cinematic_assets", "character_info_assets"]
const INDEPENDENT_RESOURCE_KEYS := {
	"battle_textures": ["battle_resources", "stage_ball_spawn_intro"],
	"perk_overlay_assets": ["runtime_perk_icon_renderer", "runtime_perk_overlay_renderer"],
	"active_assets": ["active_item_hud_visuals"],
	"guardian_egg_assets": ["lingpet_acquire_cutin_overlay_host"],
	"mythic_cinematic_assets": ["mythic_item_runtime"],
	"character_info_assets": ["character_info_overlay"],
}


static func resolve_loading_frame_budget_usec(previous_frame_interval_usec: int) -> int:
	if OS.has_environment(BOOT_LOADING_BUDGET_REVERSE_FIXTURE_ENV):
		return BOOT_WARMUP_FRAME_BUDGET_USEC
	if previous_frame_interval_usec >= BOOT_LOADING_30_FPS_INTERVAL_USEC:
		return BOOT_LOADING_SLOW_FRAME_BUDGET_USEC
	return BOOT_LOADING_FRAME_BUDGET_USEC


class ModuleGetterRegistryAdapter:
	extends RefCounted

	var module_getter: Callable = Callable()
	var required_script_wait_in_flight: bool = false

	func _init(p_module_getter: Callable = Callable()) -> void:
		module_getter = p_module_getter

	func get_instance(key: String) -> Object:
		if not module_getter.is_valid():
			return null
		var value: Variant = module_getter.call(key)
		if value is Object:
			return value
		return null

	func request_threaded_script(key: String) -> bool:
		var callable_owner: Object = module_getter.get_object() if module_getter.is_valid() else null
		if callable_owner == null or not callable_owner.has_method("request_threaded_script"):
			return true
		return bool(callable_owner.request_threaded_script(key))

	func is_threaded_script_ready(key: String) -> bool:
		var callable_owner: Object = module_getter.get_object() if module_getter.is_valid() else null
		if callable_owner == null or not callable_owner.has_method("is_threaded_script_ready"):
			return true
		var is_ready := bool(callable_owner.is_threaded_script_ready(key))
		required_script_wait_in_flight = not is_ready
		return is_ready


func is_finished() -> bool:
	return boot_warmup_finished


func set_frame_classification_enabled(enabled: bool) -> void:
	boot_warmup_frame_classification_enabled = enabled
	boot_warmup_frame_classification_serial = 0
	boot_warmup_last_frame_classification.clear()


func get_last_frame_classification() -> Dictionary:
	return boot_warmup_last_frame_classification.duplicate(true)


func get_progress(module_getter: Callable = Callable()) -> float:
	if boot_warmup_finished:
		return 1.0
	var step_progress: float = _get_current_step_progress(module_getter)
	return clampf((float(boot_warmup_step) + step_progress) / float(BOOT_WARMUP_TOTAL_STEPS), 0.0, 0.99)


func get_status_text() -> String:
	if boot_warmup_finished:
		return LanguageSettings.translate_text("전투 준비 완료")
	return LanguageSettings.translate_text(str(BOOT_WARMUP_STATUS_BY_STEP.get(boot_warmup_step, "전투 데이터 준비 중")))


func get_total_steps() -> int:
	return BOOT_WARMUP_TOTAL_STEPS


func get_current_sample_detail_label(owner: Object, module_getter: Callable) -> String:
	var sample_label := _get_boot_warmup_sample_label(owner, module_getter)
	if sample_label.begins_with(BOOT_WARMUP_SAMPLE_PREFIX):
		return sample_label.substr(BOOT_WARMUP_SAMPLE_PREFIX.length())
	return sample_label


func _get_current_step_progress(module_getter: Callable) -> float:
	if not module_getter.is_valid():
		return 0.0
	match boot_warmup_step:
		8:
			var audio: Object = _peek_cached_module(module_getter, "game_audio")
			if audio != null and audio.has_method("get_setup_progress"):
				return clampf(float(audio.get_setup_progress()), 0.0, 0.98)
	return 0.0


func prewarm_battle_resources(owner: Object, module_getter: Callable) -> void:
	var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
	if resource_prewarm != null and resource_prewarm.has_method("prewarm_battle_resources"):
		resource_prewarm.prewarm_battle_resources(owner, module_getter)


func run_boot_warmup_step(
	owner: Object,
	module_getter: Callable,
	initialize_battle: Callable,
	request_redraw: Callable = Callable()
) -> void:
	if boot_warmup_finished:
		return
	module_initialization_thread_in_flight = false
	required_module_script_wait_in_flight = false
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var perf_label: String = _get_boot_warmup_sample_label(owner, module_getter)
	var perf_start: int = _perf_begin(perf_logger)
	var should_advance := true
	match boot_warmup_step:
		0:
			var step_zero_started := LoadingDiagnostic.begin()
			if owner is Node and not BootScriptQueue.active:
				EntryScriptPrewarm.start(str(owner.get("selected_character_type")), _get_current_stage(owner), (owner as Node).get_tree())
			LoadingDiagnostic.finish(LoadingDiagnostic.Phase.BOOT_STEP0_REGISTRATION, step_zero_started)
			_request_early_boot_module_scripts(module_getter)
			var loading_renderer: Object = _get_module(module_getter, "battle_loading_screen_renderer")
			if loading_renderer != null and loading_renderer.has_method("prewarm_assets_step"):
				should_advance = bool(loading_renderer.prewarm_assets_step())
			elif loading_renderer != null and loading_renderer.has_method("prewarm_assets"):
				loading_renderer.prewarm_assets()
			if should_advance:
				_request_early_boot_module_scripts(module_getter)
		1:
			# The normal menu route explicitly skips the battle logo. Loading its
			# fullscreen sheet here froze an otherwise visible haze frame for
			# hundreds of milliseconds. On routes that do play the logo, begin()
			# has already loaded the exact sheet, font, and sound before activation.
			if not _is_threaded_module_script_ready(
				module_getter,
				RESOURCE_PREWARM_CONTROLLER_MODULE_KEY
			):
				required_module_script_wait_in_flight = true
				should_advance = false
		2:
			var resource_controller_ready := _is_threaded_module_script_ready(
				module_getter,
				RESOURCE_PREWARM_CONTROLLER_MODULE_KEY
			)
			if not resource_controller_ready:
				required_module_script_wait_in_flight = true
				should_advance = false
			else:
				var resource_script_poll_start := _perf_begin(perf_logger)
				var resource_script_ready := _is_threaded_module_script_ready(
					module_getter,
					BATTLE_RESOURCES_MODULE_KEY
				)
				_perf_end(
					perf_logger,
					"process.intro.boot_warmup_step.02.battle_resources_script_ready_poll",
					resource_script_poll_start
				)
				if not resource_script_ready:
					if _resource_script_last_wait_frame != Engine.get_process_frames():
						_resource_script_last_wait_frame = Engine.get_process_frames()
						resource_script_wait_frames += 1
					required_module_script_wait_in_flight = true
					should_advance = false
				else:
					var resource_step_start := _perf_begin(perf_logger)
					should_advance = _call_resource_prewarm_bool(
						owner,
						module_getter,
						"prewarm_battle_texture_resources_step"
					)
					_perf_end(
						perf_logger,
						"process.intro.boot_warmup_step.02.resource_step_call",
						resource_step_start
					)
		3:
			_call_resource_prewarm_with_owner(owner, module_getter, "prewarm_battle_player_resources")
		4:
			_call_resource_prewarm_with_owner(owner, module_getter, "prewarm_battle_boss_resources")
		5:
			_call_resource_prewarm_with_owner(owner, module_getter, "prewarm_battle_smasher_skill_icons")
		6:
			_call_resource_prewarm_with_owner(owner, module_getter, "prewarm_battle_viper_skill_icons")
		7:
			_call_resource_prewarm_with_owner(owner, module_getter, "finalize_battle_resource_cache")
		8:
			should_advance = _call_resource_prewarm_bool(owner, module_getter, "prewarm_battle_audio_setup_step")
			if should_advance:
				_request_stage_clear_result_script(module_getter)
		9:
			_call_resource_prewarm_with_owner(owner, module_getter, "prime_battle_bgm")
		10:
			should_advance = _call_resource_prewarm_bool(owner, module_getter, "finish_battle_resource_prewarm")
		11:
			_request_stage_clear_result_script(module_getter)
			var result_script_poll_start := _perf_begin(perf_logger)
			var result_script_ready := _is_threaded_module_script_ready(
				module_getter,
				STAGE_CLEAR_RESULT_MODULE_KEY
			)
			_perf_end(
				perf_logger,
				"process.intro.boot_warmup_step.11.result_script_ready_poll",
				result_script_poll_start
			)
			if not result_script_ready:
				required_module_script_wait_in_flight = true
				should_advance = false
			else:
				var battle_startup_group_start := _perf_begin(perf_logger)
				should_advance = _prewarm_module_group_step(owner, module_getter, "battle_startup")
				_perf_end(
					perf_logger,
					"process.intro.boot_warmup_step.11.battle_startup_group",
					battle_startup_group_start
				)
		12:
			should_advance = _prewarm_module_group_step(owner, module_getter, "item_runtime")
		13:
			should_advance = _prewarm_module_group_step(owner, module_getter, "update_runtime")
			if should_advance:
				should_advance = _prewarm_update_runtime_step(owner, module_getter)
		14:
			should_advance = _prewarm_module_group_step(owner, module_getter, "ball_runtime")
		15:
			should_advance = _prewarm_module_group_step(owner, module_getter, "draw_runtime")
		16:
			should_advance = _call_resource_prewarm_bool(owner, module_getter, "prewarm_stage_intro_resources_step")
		17:
			should_advance = _call_resource_prewarm_bool(owner, module_getter, "prewarm_stage_runtime_resources_step")
		18:
			if not _is_threaded_module_script_ready(module_getter, STAGE_CLEAR_RESULT_MODULE_KEY):
				required_module_script_wait_in_flight = true
				should_advance = false
			else:
				should_advance = _defer_stage_clear_result_resources_to_intro(
					owner,
					module_getter
				)
		19:
			if initialize_battle.is_valid():
				initialize_battle.call(false)
		20:
			should_advance = _call_resource_prewarm_bool(owner, module_getter, "prewarm_tower_resume_after_bootstrap")
			if request_redraw.is_valid():
				request_redraw.call()
		_:
			boot_warmup_finished = true
			# Intro-deferred consumers (notably result services) still need these
			# compiled scripts after StopAtWarmup. Retain them for this battle only.
			completed_script_cache = BootScriptQueue.scripts.duplicate()
			BootScriptQueue.release_completed()
	_perf_end(perf_logger, perf_label, perf_start)
	if not should_advance:
		return
	completed_boot_steps[boot_warmup_step] = true
	boot_warmup_step += 1
	while completed_boot_steps.has(boot_warmup_step):
		boot_warmup_step += 1


func run_boot_warmup_steps_budgeted(
	owner: Object,
	module_getter: Callable,
	initialize_battle: Callable,
	request_redraw: Callable = Callable(),
	budget_usec: int = BOOT_WARMUP_FRAME_BUDGET_USEC
) -> void:
	var classification_start_usec := (
		Time.get_ticks_usec() if boot_warmup_frame_classification_enabled else 0
	)
	var classification_primary_label := get_current_sample_detail_label(owner, module_getter)
	var classification_primary_work_usec := -1
	var classification_step_work_usec: Dictionary = {}
	var classification_step_calls: Dictionary = {}
	var common_phase_start := FBootTrace.begin()
	BootScriptQueue.pump()
	FBootTrace.finish("boot.common.script_pump", common_phase_start)
	common_phase_start = FBootTrace.begin()
	ProjectResourceLoader.pump_boot_audio_requests()
	FBootTrace.finish("boot.common.audio_pump", common_phase_start)
	# A slot orphaned by the menu-idle entry prewarmer (scene changed mid-load)
	# would otherwise hold the in-flight gate true and throttle this whole loop
	# to one step per frame. Resolve a finished foreign load before batching.
	common_phase_start = FBootTrace.begin()
	ProjectResourceLoader.try_resolve_finished_threaded_prewarm()
	FBootTrace.finish("boot.common.texture_terminal", common_phase_start)
	var deadline_usec: int = Time.get_ticks_usec() + max(0, budget_usec)
	common_phase_start = FBootTrace.begin()
	_pump_active_helper_scripts(owner)
	FBootTrace.finish("boot.common.active_helper_pump", common_phase_start)
	var steps_left: int = BOOT_WARMUP_MAX_STEPS_PER_FRAME
	var frontier := boot_warmup_step
	var waiting_steps: Dictionary = {}
	ProjectResourceLoader.begin_boot_texture_batch()
	while not boot_warmup_finished and steps_left > 0:
		if result_script_request_started and boot_warmup_step >= 12:
			common_phase_start = FBootTrace.begin()
			StageClearResultHandlerRegistry.pump_service_script_requests()
			FBootTrace.finish("boot.common.result_service_pump", common_phase_start)
		var previous_step := boot_warmup_step
		var previous_detail := get_current_sample_detail_label(owner, module_getter)
		var classification_step_start_usec := (
			Time.get_ticks_usec() if boot_warmup_frame_classification_enabled else 0
		)
		run_boot_warmup_step(owner, module_getter, initialize_battle, request_redraw)
		var executed_step_after := boot_warmup_step
		while completed_boot_steps.has(frontier):
			frontier += 1
		if boot_warmup_frame_classification_enabled:
			var classification_step_elapsed_usec := (
				Time.get_ticks_usec() - classification_step_start_usec
			)
			classification_step_work_usec[previous_detail] = (
				int(classification_step_work_usec.get(previous_detail, 0))
				+ classification_step_elapsed_usec
			)
			classification_step_calls[previous_detail] = (
				int(classification_step_calls.get(previous_detail, 0)) + 1
			)
			if classification_step_elapsed_usec > classification_primary_work_usec:
				classification_primary_work_usec = classification_step_elapsed_usec
				classification_primary_label = previous_detail
		steps_left -= 1
		if Time.get_ticks_usec() >= deadline_usec:
			boot_warmup_step = frontier
			ProjectResourceLoader.end_boot_texture_batch()
			_record_boot_warmup_frame_classification(
				_classify_boot_warmup_frame_exit(true, false, 0),
				classification_start_usec,
				classification_primary_label,
				classification_step_work_usec,
				classification_step_calls
			)
			return
		var made_progress := (
			executed_step_after != previous_step
			or get_current_sample_detail_label(owner, module_getter) != previous_detail
		)
		if not made_progress:
			var diagnostic_started := LoadingDiagnostic.begin()
			LoadingDiagnostic.in_lookahead = LoadingDiagnostic.enabled
			_request_cross_step_lookahead(owner, module_getter)
			LoadingDiagnostic.in_lookahead = false
			LoadingDiagnostic.finish(9, diagnostic_started)
		common_phase_start = FBootTrace.begin()
		var waiting_on_frame := _is_waiting_on_frame_gated_work(owner, module_getter, made_progress)
		FBootTrace.finish("boot.common.wait_inventory", common_phase_start)
		if waiting_on_frame:
			common_phase_start = FBootTrace.begin()
			_run_independent_cache_work(owner, module_getter, deadline_usec,
				classification_step_work_usec, classification_step_calls)
			FBootTrace.finish("boot.common.independent_cache_work", common_phase_start)
			waiting_steps[previous_step] = true
			var next_step := _find_independent_boot_step(frontier, waiting_steps)
			if next_step >= 0:
				boot_warmup_step = next_step
				continue
			boot_warmup_step = frontier
			ProjectResourceLoader.end_boot_texture_batch()
			var classification_elapsed_usec := (
				Time.get_ticks_usec() - classification_start_usec
				if boot_warmup_frame_classification_enabled
				else BOOT_WARMUP_READY_WAIT_MAX_USEC
			)
			var classification := _classify_boot_warmup_frame_exit(
				false,
				true,
				classification_elapsed_usec
			)
			_record_boot_warmup_frame_classification(
				classification,
				classification_start_usec,
				classification_primary_label,
				classification_step_work_usec,
				classification_step_calls
			)
			return
		if executed_step_after != previous_step:
			boot_warmup_step = frontier
			if waiting_steps.has(frontier):
				var next_step := _find_independent_boot_step(frontier, waiting_steps)
				if next_step < 0:
					break
				boot_warmup_step = next_step
	boot_warmup_step = frontier
	ProjectResourceLoader.end_boot_texture_batch()
	if boot_warmup_finished:
		common_phase_start = FBootTrace.begin()
		_pump_active_helper_scripts(owner)
		FBootTrace.finish("boot.common.active_helper_pump", common_phase_start)
	_record_boot_warmup_frame_classification(
		_classify_boot_warmup_frame_exit(false, false, 0),
		classification_start_usec,
		classification_primary_label,
		classification_step_work_usec,
		classification_step_calls
	)


func _run_independent_cache_work(owner: Object, module_getter: Callable, deadline_usec: int,
	work: Dictionary, calls: Dictionary) -> void:
	if not (owner is Node) or OS.has_environment("STUTTER_H_REV1_DISABLE_READY_WORK_FIXTURE"):
		return
	if _is_pso_prewarmer_node_alive(owner):
		return
	var waiting: Dictionary = {}
	var progressed := true
	var calls_left := BOOT_WARMUP_MAX_STEPS_PER_FRAME
	while progressed and calls_left > 0 and Time.get_ticks_usec() < deadline_usec:
		progressed = false
		for key_value in INDEPENDENT_CACHE_KEYS:
			var key := str(key_value)
			if independent_cache_completed.has(key) or waiting.has(key):
				continue
			if key == "smasher_overdrive_state" and str(owner.get("selected_character_type")) != "smasher":
				continue
			var module: Object
			if key == "active_assets" and not independent_cache_completed.has("active_item_runtime"):
				continue
			if key == "mythic_cinematic_assets" and not independent_cache_completed.has("mythic_item_runtime"):
				continue
			if key == "character_info_assets" and (not independent_cache_completed.has("active_item_runtime") or not independent_cache_completed.has("mythic_item_runtime") or not independent_cache_completed.has("runtime_perk_state")):
				continue
			if key == "character_info_assets" or key.ends_with("_vision_chosik_state"):
				if _character_info_dependency_keys.is_empty():
					var update_plan := EntryScriptPrewarm.UpdatePlan.new()
					var character := str(owner.get("selected_character_type"))
					_character_info_dependency_keys = BattleBootWarmupPlan.get_selected_character_runtime_module_keys(character)
					_character_info_dependency_keys.append_array(update_plan.get_player_control_context_keys(character))
					_character_info_dependency_keys.append_array(update_plan.get_effects_context_keys(owner))
					_character_info_dependency_keys.append_array(update_plan.get_match_flow_context_keys(owner))
				var info_ready := true
				if key == "character_info_assets" and BootScriptQueue.active:
					for path in EntryScriptPrewarm.LazyScripts.PATHS.values():
						BootScriptQueue.enqueue(str(path), false)
						if not BootScriptQueue.is_ready(str(path), true):
							info_ready = false
				for dependency in _character_info_dependency_keys:
					_request_threaded_module_script(module_getter, str(dependency))
					if not _is_threaded_module_script_ready(module_getter, str(dependency)):
						info_ready = false
				if not info_ready:
					continue
			var dependencies_ready := true
			for dependency in INDEPENDENT_RESOURCE_KEYS.get(key, []):
				_request_threaded_module_script(module_getter, str(dependency))
				if not _is_threaded_module_script_ready(module_getter, str(dependency)):
					dependencies_ready = false
			if not dependencies_ready:
				continue
			if key == "lingpet_rail_card" or INDEPENDENT_RESOURCE_KEYS.has(key):
				module = _peek_cached_module(module_getter, RESOURCE_PREWARM_CONTROLLER_MODULE_KEY)
			else:
				_request_threaded_module_script(module_getter, key)
				if not _is_threaded_module_script_ready(module_getter, key):
					waiting[key] = true
					continue
				module = _peek_cached_module(module_getter, key)
				if module == null:
					var construct_started := Time.get_ticks_usec()
					module = _get_module(module_getter, key)
					var construct_label := "ready_cache." + key + ".construct"
					if FBootTrace.enabled:
						FBootTrace.finish(construct_label, construct_started)
					work[construct_label] = int(work.get(construct_label, 0)) + Time.get_ticks_usec() - construct_started
					calls[construct_label] = int(calls.get(construct_label, 0)) + 1
			if module == null:
				waiting[key] = true
				continue
			var before := _independent_cache_detail(key, module)
			var previous_resource_detail := str(module.get("stage_runtime_prewarm_detail_label")) if INDEPENDENT_RESOURCE_KEYS.has(key) else ""
			var label := "ready_cache." + key + "." + before
			calls_left -= 1
			var started := Time.get_ticks_usec()
			var complete := true
			if key == "lingpet_rail_card":
				complete = bool(module.call("prewarm_lingpet_rail_cache_step"))
			elif key == "battle_textures":
				complete = bool(module.prewarm_battle_texture_resources_step(owner, module_getter))
				var resources := _peek_cached_module(module_getter, "battle_resources")
				independent_cache_details[key] = str(resources.get_transition_texture_prewarm_debug_label()) if resources != null and resources.has_method("get_transition_texture_prewarm_debug_label") else "instance"
			elif key == "perk_overlay_assets":
				complete = bool(module.call("prewarm_runtime_perk_overlay_assets_step", module_getter))
			elif key == "active_assets":
				complete = bool(module.call("prewarm_active_item_runtime_resources_step", module_getter))
			elif key == "guardian_egg_assets":
				complete = bool(module.call("_prewarm_guardian_egg_cutin_assets_step", module_getter))
			elif key == "mythic_cinematic_assets":
				# Static sheets only. The cinematic host stays behind step 17.
				var mythic := _peek_cached_module(module_getter, "mythic_item_runtime")
				complete = mythic != null and bool(mythic.prewarm_acquisition_cinematic_assets_step())
			elif key == "character_info_assets":
				complete = bool(module.prewarm_character_info_resources_step(owner, module_getter))
			elif key == "stage_landing_intro":
				complete = bool(module.prewarm_assets_step(int(owner.get("current_stage"))))
			elif key == "active_item_runtime" or key == "mythic_item_runtime":
				if module.has_method("prewarm_initialization_step"):
					complete = bool(module.prewarm_initialization_step(true, true))
			elif module.has_method("prewarm_assets_step"):
				complete = bool(module.prewarm_assets_step())
			if INDEPENDENT_RESOURCE_KEYS.has(key) and key != "battle_textures":
				independent_cache_details[key] = str(module.get("stage_runtime_prewarm_detail_label"))
				module.set("stage_runtime_prewarm_detail_label", previous_resource_detail)
			work[label] = int(work.get(label, 0)) + Time.get_ticks_usec() - started
			if FBootTrace.enabled:
				FBootTrace.finish(label, started)
			calls[label] = int(calls.get(label, 0)) + 1
			if complete:
				independent_cache_completed[key] = true
				progressed = true
			elif before != _independent_cache_detail(key, module):
				progressed = true
			else:
				waiting[key] = true
			if calls_left <= 0 or Time.get_ticks_usec() >= deadline_usec:
				return


func _independent_cache_detail(key: String, module: Object) -> String:
	if key == "lingpet_rail_card":
		return str(module.call("get_lingpet_rail_cache_debug_label"))
	if key == "guardian_egg_assets":
		return str(module.get("battle_guardian_egg_cutin_prewarm_pet_index"))
	if INDEPENDENT_RESOURCE_KEYS.has(key):
		return str(independent_cache_details.get(key, "assets"))
	if module.has_method("get_initialization_prewarm_debug_label"):
		return str(module.get_initialization_prewarm_debug_label())
	if module.has_method("get_prewarm_assets_debug_label"):
		return str(module.get_prewarm_assets_debug_label())
	return "assets"


func _find_independent_boot_step(frontier: int, waiting_steps: Dictionary) -> int:
	if OS.has_environment(INDEPENDENT_WORK_REVERSE_FIXTURE_ENV):
		return -1
	for step_value in BattleBootWarmupPlan.INDEPENDENT_STEP_DEPENDENCIES:
		var step := int(step_value)
		if step <= frontier or completed_boot_steps.has(step) or waiting_steps.has(step):
			continue
		var ready := true
		for dependency in BattleBootWarmupPlan.INDEPENDENT_STEP_DEPENDENCIES[step]:
			if int(dependency) >= frontier and not completed_boot_steps.has(dependency):
				ready = false
				break
		if ready:
			return step
	return -1


func _pump_active_helper_scripts(owner: Object) -> void:
	# Request-only: hold compiled scripts through the texture/audio lane so
	# item initialization consumes ready scripts in its original group order.
	# Four submissions per loading frame keep the initial request burst small.
	if not (owner is Node) or OS.has_environment(INDEPENDENT_WORK_REVERSE_FIXTURE_ENV):
		return
	var end := mini(active_helper_script_request_index + 4, ActiveItemHelperPlan.HELPER_INIT_ORDER.size())
	while active_helper_script_request_index < end:
		var key := str(ActiveItemHelperPlan.HELPER_INIT_ORDER[active_helper_script_request_index])
		var path := str(ActiveItemHelperPlan.HELPER_SCRIPT_PATHS[key])
		active_helper_script_cache.request_threaded_script(path, "boot active item " + key)
		active_helper_script_request_index += 1
	active_helper_script_cache.has_threaded_script_request_in_flight()


func _classify_boot_warmup_frame_exit(
	budget_exhausted: bool,
	waiting_on_ready_work: bool,
	work_usec: int
) -> String:
	if budget_exhausted:
		return BOOT_WARMUP_FRAME_CLASS_BUDGET_EXHAUSTED
	if waiting_on_ready_work and work_usec < BOOT_WARMUP_READY_WAIT_MAX_USEC:
		return BOOT_WARMUP_FRAME_CLASS_READY_WAIT
	return BOOT_WARMUP_FRAME_CLASS_OTHER


func _record_boot_warmup_frame_classification(
	classification: String,
	started_usec: int,
	primary_label: String,
	step_work_usec: Dictionary,
	step_calls: Dictionary
) -> void:
	if not boot_warmup_frame_classification_enabled or started_usec <= 0:
		return
	boot_warmup_frame_classification_serial += 1
	boot_warmup_last_frame_classification = {
		"serial": boot_warmup_frame_classification_serial,
		"classification": classification,
		"work_usec": maxi(0, Time.get_ticks_usec() - started_usec),
		"primary_label": primary_label,
		"step_work_usec": step_work_usec.duplicate(),
		"step_calls": step_calls.duplicate(),
		"finished": boot_warmup_finished,
	}


func _is_waiting_on_frame_gated_work(
	owner: Object,
	module_getter: Callable,
	made_progress: bool = false
) -> bool:
	if required_module_script_wait_in_flight:
		return true
	if module_initialization_thread_in_flight:
		return true
	# A foreign/global loader request must not turn every cheap slice into a
	# frame. Yield only when this call made no observable progress, which is the
	# signature of the current consumer actually polling a not-ready resource.
	if not made_progress and _is_threaded_prewarm_in_flight(module_getter):
		return true
	return _is_pso_prewarmer_node_alive(owner)


func get_empty_frame_wait_inventory(owner: Object, calls: Dictionary) -> Dictionary:
	# Invoked after the recorded work interval by the diagnostic probe. This
	# reports observable owners; it does not infer disk/compile-lock/GPU time
	# from an asynchronous IN_PROGRESS status.
	var remaining: Array[String] = []
	var polled: Array[String] = []
	for key in INDEPENDENT_CACHE_KEYS:
		if independent_cache_completed.has(key):
			continue
		if key == "smasher_overdrive_state" and str(owner.get("selected_character_type")) != "smasher":
			continue
		remaining.append(key)
		for label in calls:
			if str(label).begins_with("ready_cache." + key + "."):
				polled.append(key)
				break
	return {"independent_remaining": remaining, "independent_polled": polled,
		"script_engine_requests": BootScriptQueue.in_flight.keys(),
		"script_not_admitted": BootScriptQueue.pending.size(),
		"resources": ProjectResourceLoader.get_boot_wait_diagnostics(),
		"pso_render_wait": _is_pso_prewarmer_node_alive(owner)}


func _request_threaded_module_script(
	module_getter: Callable,
	key: String,
	use_sub_threads: bool = true
) -> void:
	if not module_getter.is_valid():
		return
	var callable_owner: Object = module_getter.get_object()
	if callable_owner == null or not is_instance_valid(callable_owner):
		return
	if callable_owner.has_method("request_threaded_script"):
		var trace_start := FBootTrace.begin()
		if use_sub_threads:
			callable_owner.call("request_threaded_script", key)
		else:
			callable_owner.call("request_threaded_script", key, false)
		if trace_start > 0:
			FBootTrace.finish("boot.module.request." + key, trace_start)


func _request_boot_module_script_once(module_getter: Callable, module_key: String) -> void:
	if module_key == "" or boot_module_script_requests_started.has(module_key):
		return
	# Requests are cheap and idempotent. Submit all large residual owners during
	# steps 0-1, then let each consumer be a poll-only readiness barrier. A batch
	# stops only when a consumer observes not-ready, never merely because a
	# request was submitted or harvested.
	_request_threaded_module_script(module_getter, module_key, true)
	boot_module_script_requests_started[module_key] = true


func _request_early_boot_module_scripts(module_getter: Callable) -> void:
	for module_key_value in EARLY_THREADED_MODULE_KEYS:
		_request_boot_module_script_once(module_getter, str(module_key_value))


func _request_cross_step_lookahead(owner: Object, module_getter: Callable) -> void:
	if OS.has_environment(CROSS_STEP_LOOKAHEAD_REVERSE_FIXTURE_ENV):
		return
	# Keep initialization/consumption in plan order, but let the next group's
	# script workers run while the current step is genuinely waiting.
	var next_group := str(NEXT_MODULE_GROUP_BY_BOOT_STEP.get(boot_warmup_step, ""))
	if next_group != "":
		var next_keys := _get_warmup_module_group_for_owner(
			owner,
			module_getter,
			next_group
		)
		for request_index in range(mini(MODULE_SCRIPT_REQUEST_AHEAD, next_keys.size())):
			_request_boot_module_script_once(module_getter, str(next_keys[request_index]))
	# Step 16 owns intro resources. Its waits are the first safe point where all
	# first-draw modules have been instantiated, so request-only texture discovery
	# can fill the shared eight-wide batch for step 17 without reordering module
	# initialization or any owner-dependent runtime-node construction.
	if boot_warmup_step == 16:
		var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
		if (
			resource_prewarm != null
			and resource_prewarm.has_method("request_stage_runtime_resource_lookahead")
		):
			resource_prewarm.request_stage_runtime_resource_lookahead(owner, module_getter)


func _request_stage_clear_result_script(module_getter: Callable) -> void:
	if result_script_request_started:
		return
	result_script_request_started = true
	# Handler services are lazy/sliced, so this lightweight shell request can
	# begin after audio without contending with the texture decoder lane. Steps
	# 9-10 overlap compilation and step 11 remains a poll-only barrier.
	_request_threaded_module_script(
		module_getter,
		STAGE_CLEAR_RESULT_MODULE_KEY,
		STAGE_CLEAR_RESULT_USE_SUB_THREADS
	)
	var callable_owner: Object = module_getter.get_object() if module_getter.is_valid() else null
	# Production passes the BattleSceneShell Node. Direct registry/unit fixtures
	# deliberately omit the 21-service side effect so their narrow script barrier
	# does not leave unrelated ResourceLoader workers alive at process exit.
	if callable_owner is Node:
		StageClearResultHandlerRegistry.request_all_service_scripts_threaded()


func _is_threaded_module_script_ready(module_getter: Callable, key: String) -> bool:
	# fail-open: a getter owner without the threaded-script API (unit fixtures,
	# direct registry callables) must not stall the boot warmup step forever.
	if not module_getter.is_valid():
		return true
	var callable_owner: Object = module_getter.get_object()
	if callable_owner == null or not is_instance_valid(callable_owner):
		return true
	if callable_owner.has_method("is_threaded_script_ready"):
		var trace_start := FBootTrace.begin()
		var ready := bool(callable_owner.call("is_threaded_script_ready", key))
		if trace_start > 0:
			FBootTrace.finish("boot.module.ready." + key, trace_start)
		return ready
	return true


func _is_threaded_prewarm_in_flight(module_getter: Callable) -> bool:
	if ProjectResourceLoader.has_threaded_prewarm_in_flight():
		return true
	# Stage 7 프리배틀 영상은 ResourceLoader에 직접 스레드 요청을 건다(공유
	# 슬롯 밖). in-flight를 여기 등재하지 않으면 budgeted 루프가 같은 스텝을
	# 프레임당 128회 폴링해 냉부트에서 poll 예산이 수 프레임 만에 소진된다.
	# 캐시 peek 전용 — 타 스테이지 부트에서 Stage 7 presentation을 생성하지
	# 않는다(핫패스 lazy-init 금지와 같은 취지).
	var stage7_prebattle: Object = _peek_cached_module(module_getter, "stage7_akamu_prebattle_presentation")
	if (
		stage7_prebattle != null
		and stage7_prebattle.has_method("is_video_thread_load_in_flight")
		and bool(stage7_prebattle.is_video_thread_load_in_flight())
	):
		return true
	# battle_resources owns separate transition/result threaded slots that do
	# not go through the shared ProjectResourceLoader slot.
	var resources: Object = _peek_cached_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("is_threaded_prewarm_in_flight"):
		return bool(resources.is_threaded_prewarm_in_flight())
	return false


func _is_pso_prewarmer_node_alive(owner: Object) -> bool:
	if owner == null or not (owner is Node):
		return false
	var prewarmer: Node = (owner as Node).get_node_or_null(PSO_PREWARMER_NODE_NAME)
	return prewarmer != null and is_instance_valid(prewarmer) and not prewarmer.is_queued_for_deletion()


func run_logo_intro_warmup_step(module_getter: Callable) -> void:
	if boot_warmup_finished:
		return
	match boot_warmup_step:
		0:
			var registration_started := LoadingDiagnostic.begin()
			boot_warmup_step += 1
			LoadingDiagnostic.finish(LoadingDiagnostic.Phase.BOOT_STEP0_REGISTRATION,
				registration_started, false, 0, "logo_entry_already_registered")
		1:
			# begin() already owns logo preparation on the only path that reaches
			# this active-logo branch; do not repeat it during the animation.
			boot_warmup_step += 1
	if not module_getter.is_valid() or OS.has_environment("STUTTER_H_REV2_DISABLE_LOGO_CACHE_FIXTURE"):
		return
	var owner: Object = module_getter.get_object()
	if not (owner is Node):
		return
	# The logo clock/animation and all ordered boot barriers stay unchanged.
	# Its otherwise idle frames may build the same detached caches used by the
	# loading scheduler. No initialize_battle, context apply, node/PSO or redraw
	# completion is admitted here. Use the visible-animation 8ms budget.
	var started := Time.get_ticks_usec()
	var work: Dictionary = {}
	var calls: Dictionary = {}
	_get_resource_prewarm_controller(module_getter)
	ProjectResourceLoader.begin_boot_texture_batch()
	_run_independent_cache_work(owner, module_getter, started + BOOT_WARMUP_FRAME_BUDGET_USEC, work, calls)
	ProjectResourceLoader.end_boot_texture_batch()
	_record_boot_warmup_frame_classification(BOOT_WARMUP_FRAME_CLASS_OTHER,
		started, "logo_independent_cache", work, calls)


func _prewarm_module_group(owner: Object, module_getter: Callable, group_name: String) -> void:
	if prewarmed_module_groups.has(group_name):
		return
	var module_keys: Array = _get_warmup_module_group_for_owner(owner, module_getter, group_name)
	for module_key in module_keys:
		_get_module(module_getter, str(module_key))
	prewarmed_module_groups[group_name] = true
	prewarm_module_group_indices.erase(group_name)


func _prewarm_module_group_step(owner: Object, module_getter: Callable, group_name: String) -> bool:
	if prewarmed_module_groups.has(group_name):
		return true
	var module_keys: Array = _get_warmup_module_group_for_owner(owner, module_getter, group_name)
	if module_keys.is_empty():
		prewarmed_module_groups[group_name] = true
		prewarm_module_group_indices.erase(group_name)
		return true
	var module_index := int(prewarm_module_group_indices.get(group_name, 0))
	if module_index >= module_keys.size():
		prewarmed_module_groups[group_name] = true
		prewarm_module_group_indices.erase(group_name)
		return true
	# Script compilation used to be strictly serial: request one dependency tree,
	# wait for it, instantiate it, then request the next. Keep instance creation in
	# the stable plan order, but let a bounded worker window compile upcoming
	# scripts in parallel while the loading animation continues to render.
	var request_end := mini(module_keys.size(), module_index + MODULE_SCRIPT_REQUEST_AHEAD)
	for request_index in range(module_index, request_end):
		_request_threaded_module_script(module_getter, str(module_keys[request_index]))
	var module_key := str(module_keys[module_index])
	var ready_poll_started_usec := Time.get_ticks_usec()
	var module_script_ready := _is_threaded_module_script_ready(module_getter, module_key)
	_log_slow_warmup_phase(
		module_key,
		"script_ready_poll",
		Time.get_ticks_usec() - ready_poll_started_usec
	)
	if not module_script_ready:
		required_module_script_wait_in_flight = true
		prewarm_module_group_indices[group_name] = module_index
		return false
	var instance_started_usec := Time.get_ticks_usec()
	var module: Object = _get_module(module_getter, module_key)
	if FBootTrace.enabled:
		FBootTrace.finish("boot.module.instance." + module_key, instance_started_usec)
	_log_slow_warmup_phase(
		module_key,
		"instance",
		Time.get_ticks_usec() - instance_started_usec
	)
	if not _prewarm_module_initialization_step(group_name, module):
		prewarm_module_group_indices[group_name] = module_index
		return false
	module_index += 1
	if module_index >= module_keys.size():
		prewarmed_module_groups[group_name] = true
		prewarm_module_group_indices.erase(group_name)
		return true
	prewarm_module_group_indices[group_name] = module_index
	return false


func _prewarm_module_initialization_step(group_name: String, module: Object) -> bool:
	if group_name != "item_runtime":
		return true
	if module == null or not module.has_method("prewarm_initialization_step"):
		return true
	var before: String = str(module.get_initialization_prewarm_debug_label()) if module.has_method("get_initialization_prewarm_debug_label") else ""
	var is_complete: bool = bool(module.prewarm_initialization_step(true, true))
	var progressed := before != "" and before != str(module.get_initialization_prewarm_debug_label())
	module_initialization_thread_in_flight = (
		not is_complete
		and not progressed
		and module.has_method("has_threaded_initialization_in_flight")
		and bool(module.has_threaded_initialization_in_flight())
	)
	return is_complete


func _get_warmup_module_group(_module_getter: Callable, group_name: String) -> Array:
	return BattleBootWarmupPlan.get_effective_module_group(group_name)


func _get_warmup_module_group_for_owner(owner: Object, module_getter: Callable, group_name: String) -> Array:
	return _filter_current_stage_module_group(owner, group_name, _get_warmup_module_group(module_getter, group_name))


func _filter_current_stage_module_group(owner: Object, group_name: String, module_keys: Array) -> Array:
	if group_name != "update_runtime" and group_name != "draw_runtime":
		return module_keys
	var current_stage := _get_current_stage(owner)
	var filtered_keys: Array = []
	for module_key_value in module_keys:
		var module_key := str(module_key_value)
		if _is_stage_scoped_module_key(module_key) and not _is_module_key_for_stage(module_key, current_stage):
			continue
		filtered_keys.append(module_key_value)
	return filtered_keys


func _is_stage_scoped_module_key(module_key: String) -> bool:
	return (
		module_key.begins_with("stage1_")
		or module_key.begins_with("stage2_")
		or module_key.begins_with("stage3_")
		or module_key.begins_with("stage4_")
		or module_key.begins_with("stage5_")
	)


func _is_module_key_for_stage(module_key: String, current_stage: int) -> bool:
	match current_stage:
		1:
			return module_key.begins_with("stage1_")
		2:
			return module_key.begins_with("stage2_")
		3:
			return module_key.begins_with("stage3_")
		4:
			return module_key.begins_with("stage4_")
		5:
			return module_key.begins_with("stage5_")
	return true


func _call_resource_prewarm(module_getter: Callable, method_name: String) -> void:
	var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
	if resource_prewarm != null and resource_prewarm.has_method(method_name):
		resource_prewarm.call(method_name, module_getter)


func _call_resource_prewarm_with_owner(owner: Object, module_getter: Callable, method_name: String) -> void:
	var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
	if resource_prewarm != null and resource_prewarm.has_method(method_name):
		resource_prewarm.call(method_name, owner, module_getter)


func _call_resource_prewarm_bool(owner: Object, module_getter: Callable, method_name: String) -> bool:
	var resolve_started_usec := Time.get_ticks_usec()
	var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
	_log_slow_warmup_phase(
		"battle_boot_resource_prewarm_controller",
		"resolve_for_%s" % method_name,
		Time.get_ticks_usec() - resolve_started_usec
	)
	if resource_prewarm == null or not resource_prewarm.has_method(method_name):
		return true
	var call_started_usec := Time.get_ticks_usec()
	var is_complete := bool(resource_prewarm.call(method_name, owner, module_getter))
	_log_slow_warmup_phase(
		"battle_boot_resource_prewarm_controller",
		"call_%s" % method_name,
		Time.get_ticks_usec() - call_started_usec
	)
	if (
		resource_prewarm.has_method("is_waiting_on_required_module_script")
		and bool(resource_prewarm.is_waiting_on_required_module_script())
	):
		required_module_script_wait_in_flight = true
	return is_complete


func _log_slow_warmup_phase(owner_key: String, phase: String, elapsed_usec: int) -> void:
	if elapsed_usec < BOOT_WARMUP_SLOW_PHASE_USEC:
		return
	print("[BootWarmup-Slice] owner=%s phase=%s elapsed=%.2fms" % [
		owner_key,
		phase,
		float(elapsed_usec) / 1000.0,
	])


func _call_resource_prewarm_bool_no_owner(module_getter: Callable, method_name: String) -> bool:
	var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
	if resource_prewarm == null or not resource_prewarm.has_method(method_name):
		return true
	return bool(resource_prewarm.call(method_name, module_getter))


func _call_stage_clear_result_resources_prewarm_bool(owner: Object, module_getter: Callable) -> bool:
	var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
	if resource_prewarm == null or not resource_prewarm.has_method("prewarm_stage_clear_result_resources_step"):
		return true
	return bool(resource_prewarm.call("prewarm_stage_clear_result_resources_step", module_getter, owner))


func _defer_stage_clear_result_resources_to_intro(
	owner: Object,
	module_getter: Callable
) -> bool:
	var resource_prewarm: Object = _get_resource_prewarm_controller(module_getter)
	# Round-result sheets are first-score resources. Finish their texture handoff
	# behind loading even when the much larger settlement scene is intro-deferred.
	if resource_prewarm != null and resource_prewarm.has_method("prewarm_round_result_textures_step"):
		if not bool(resource_prewarm.prewarm_round_result_textures_step(owner, module_getter)):
			return false
	if (
		resource_prewarm != null
		and resource_prewarm.has_method("is_intro_parallel_prewarm_enabled")
		and bool(resource_prewarm.is_intro_parallel_prewarm_enabled())
		and resource_prewarm.has_method("mark_stage_clear_result_resources_intro_deferred")
	):
		resource_prewarm.mark_stage_clear_result_resources_intro_deferred()
		return true
	return _call_stage_clear_result_resources_prewarm_bool(owner, module_getter)


func _get_boot_warmup_sample_label(owner: Object, module_getter: Callable) -> String:
	var label := str(BattleBootWarmupSampleLabels.BOOT_WARMUP_SAMPLE_LABEL_BY_STEP.get(
		boot_warmup_step,
		"%02d_unknown" % boot_warmup_step
	))
	match boot_warmup_step:
		2:
			var resources: Object = _peek_cached_module(module_getter, "battle_resources")
			if resources != null and resources.has_method("get_transition_texture_prewarm_debug_label"):
				label += ".%s" % _sanitize_sample_token(str(resources.get_transition_texture_prewarm_debug_label()))
			elif resources == null:
				# This is sampled before the call: a completed script can enter
				# texture requests in this same slice. Actual owners have sublabels.
				label += ".sub_00_battle_resources_not_instantiated"
		8:
			var audio: Object = _peek_cached_module(module_getter, "game_audio")
			var audio_step := _get_int_property(audio, "_audio_setup_step", -1)
			if audio_step >= 0:
				label += ".sub_%02d" % audio_step
				var stream_prewarm_group := _get_int_property(audio, "_audio_setup_stream_prewarm_group", -1)
				var stream_prewarm_index := _get_int_property(audio, "_audio_setup_stream_prewarm_index", -1)
				if stream_prewarm_group == audio_step and stream_prewarm_index >= 0:
					label += ".stream_%02d" % stream_prewarm_index
					if audio.has_method("get_setup_debug_label"):
						label += ".%s" % _sanitize_sample_token(str(audio.get_setup_debug_label()))
			if audio_step == 6:
				var bgm_step := _get_int_property(audio, "_bgm_setup_step", -1)
				if bgm_step >= 0:
					label += ".%s" % BattleBootWarmupSampleLabels.get_bgm_setup_sample_label(bgm_step)
		10:
			if _get_current_stage(owner) == 1:
				var stage1_background: Object = _peek_cached_module(module_getter, "stage1_pillar_background")
				var stage1_background_step := _get_int_property(stage1_background, "_prewarm_assets_step_index", -1)
				if stage1_background_step >= 0:
					label += ".stage1_bg_%02d" % stage1_background_step
		11:
			label += _get_module_group_sample_suffix(owner, module_getter, "battle_startup")
		12:
			label += _get_module_group_sample_suffix(owner, module_getter, "item_runtime")
		13:
			var update_prewarm: Object = _peek_cached_module(module_getter, "battle_scene_update_prewarm_driver")
			if _get_bool_property(update_prewarm, "battle_update_prewarmed", false):
				label += ".prewarm_update.done"
			elif prewarmed_module_groups.has("update_runtime"):
				var update_step := _get_int_property(update_prewarm, "update_prewarm_step_index", 0)
				label += ".prewarm_update.%02d" % update_step
				var update_detail := _get_update_prewarm_detail_label(update_prewarm, owner)
				if update_detail != "":
					label += "_%s" % _sanitize_sample_token(update_detail)
			else:
				label += _get_module_group_sample_suffix(owner, module_getter, "update_runtime")
		14:
			label += _get_module_group_sample_suffix(owner, module_getter, "ball_runtime")
		15:
			label += _get_module_group_sample_suffix(owner, module_getter, "draw_runtime")
		16:
			var resource_prewarm_intro: Object = _peek_cached_module(module_getter, "battle_boot_resource_prewarm_controller")
			var stage_intro_step := _get_int_property(resource_prewarm_intro, "stage_intro_resources_prewarm_step_index", -1)
			if stage_intro_step >= 0:
				label += ".%s" % BattleBootWarmupSampleLabels.get_stage_intro_sample_label(stage_intro_step)
			if (
				resource_prewarm_intro != null
				and resource_prewarm_intro.has_method("get_stage_intro_prewarm_debug_label")
			):
				var intro_detail := str(resource_prewarm_intro.get_stage_intro_prewarm_debug_label())
				if intro_detail != "":
					label += ".%s" % _sanitize_sample_token(intro_detail)
		17:
			var resource_prewarm: Object = _peek_cached_module(module_getter, "battle_boot_resource_prewarm_controller")
			var stage_detail_label := _get_stage_runtime_prewarm_detail_label(owner, resource_prewarm)
			if stage_detail_label != "":
				label += ".%s" % stage_detail_label
		18:
			var result_screen: Object = _peek_cached_module(module_getter, STAGE_CLEAR_RESULT_MODULE_KEY)
			if result_screen != null and result_screen.has_method("get_prewarm_assets_debug_label"):
				label += ".%s" % _sanitize_sample_token(str(result_screen.get_prewarm_assets_debug_label()))
	return "process.intro.boot_warmup_step.%s" % label


func _get_stage_runtime_prewarm_detail_label(owner: Object, resource_prewarm: Object) -> String:
	if resource_prewarm == null:
		return ""
	if resource_prewarm.has_method("get_stage_runtime_prewarm_debug_label"):
		var debug_label := str(resource_prewarm.get_stage_runtime_prewarm_debug_label(owner))
		if debug_label != "":
			return debug_label
	var stage_step := _get_int_property(resource_prewarm, "stage_runtime_prewarm_step_index", -1)
	if stage_step >= 0:
		return BattleBootWarmupSampleLabels.get_stage_runtime_sample_label(_get_current_stage(owner), stage_step)
	return ""


func _get_module_group_sample_suffix(owner: Object, _module_getter: Callable, group_name: String) -> String:
	var module_keys: Array = _filter_current_stage_module_group(
		owner,
		group_name,
		_get_warmup_module_group(_module_getter, group_name)
	)
	if module_keys.is_empty():
		return ".empty"
	var module_index := int(prewarm_module_group_indices.get(group_name, 0))
	if module_index >= module_keys.size():
		return ".done"
	var suffix := ".%02d_%s" % [module_index, _sanitize_sample_token(str(module_keys[module_index]))]
	if group_name == "item_runtime":
		var module := _peek_cached_module(_module_getter, str(module_keys[module_index]))
		if module != null and module.has_method("get_initialization_prewarm_debug_label"):
			suffix += ".%s" % str(module.get_initialization_prewarm_debug_label())
	return suffix


func _sanitize_sample_token(value: String) -> String:
	return value.replace("/", "_").replace("\\", "_").replace(":", "_").replace(" ", "_")


func _get_current_stage(owner: Object) -> int:
	if owner == null:
		return 1
	var value: Variant = owner.get("current_stage")
	if typeof(value) == TYPE_INT:
		return int(value)
	if typeof(value) == TYPE_FLOAT:
		return int(value)
	return 1


func _get_int_property(source: Object, property_name: String, fallback: int) -> int:
	if source == null:
		return fallback
	var value: Variant = source.get(property_name)
	if typeof(value) == TYPE_INT:
		return int(value)
	if typeof(value) == TYPE_FLOAT:
		return int(value)
	return fallback


func _get_bool_property(source: Object, property_name: String, fallback: bool) -> bool:
	if source == null:
		return fallback
	var value: Variant = source.get(property_name)
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return fallback


func _get_string_property(source: Object, property_name: String, fallback: String) -> String:
	if source == null:
		return fallback
	var value: Variant = source.get(property_name)
	if typeof(value) == TYPE_STRING:
		return str(value)
	return fallback


func _get_update_prewarm_detail_label(update_prewarm: Object, owner: Object) -> String:
	if update_prewarm == null:
		return ""
	if update_prewarm.has_method("get_update_prewarm_detail_label"):
		var value: Variant = update_prewarm.get_update_prewarm_detail_label(owner)
		if typeof(value) == TYPE_STRING:
			return str(value)
	return _get_string_property(update_prewarm, "update_prewarm_detail_label", "")


func _prewarm_update_runtime_step(owner: Object, module_getter: Callable) -> bool:
	var prewarm_driver: Object = _get_module(module_getter, "battle_scene_update_prewarm_driver")
	if prewarm_driver == null:
		return true
	var registry := _get_update_runtime_registry_adapter(module_getter)
	if prewarm_driver.has_method("prewarm_update_step"):
		var is_complete := bool(prewarm_driver.prewarm_update_step(owner, registry))
		required_module_script_wait_in_flight = registry.required_script_wait_in_flight
		return is_complete
	if prewarm_driver.has_method("prewarm_update"):
		prewarm_driver.prewarm_update(owner, registry)
	return true


func _get_update_runtime_registry_adapter(module_getter: Callable) -> Object:
	if update_runtime_registry_adapter == null:
		update_runtime_registry_adapter = ModuleGetterRegistryAdapter.new(module_getter)
	else:
		update_runtime_registry_adapter.module_getter = module_getter
		update_runtime_registry_adapter.required_script_wait_in_flight = false
	return update_runtime_registry_adapter


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _get_resource_prewarm_controller(module_getter: Callable) -> Object:
	return _get_module(module_getter, "battle_boot_resource_prewarm_controller")


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var module: Variant = module_getter.call(key)
	if typeof(module) == TYPE_OBJECT and is_instance_valid(module):
		return module as Object
	return null


func _peek_cached_module(module_getter: Callable, key: String) -> Object:
	# 비생성 peek 전용 — 미등록 키를 생성형 getter로 조회하면 모듈이 '생성'
	# 된다. 실제 셸은 Callable(self, "_get_module")을 넘기고 캐시 peek는
	# `_get_cached_module`로 노출하므로(레지스트리 직결 시엔
	# get_cached_instance) 두 형태 모두 지원해야 실셸에서 peek가 된다.
	if not module_getter.is_valid():
		return null
	var callable_owner: Object = module_getter.get_object()
	if callable_owner != null and is_instance_valid(callable_owner):
		if callable_owner.has_method("_get_cached_module"):
			var shell_cached: Variant = callable_owner.call("_get_cached_module", key)
			if typeof(shell_cached) == TYPE_OBJECT and is_instance_valid(shell_cached):
				return shell_cached as Object
			return null
		if callable_owner.has_method("get_cached_instance"):
			var cached: Variant = callable_owner.call("get_cached_instance", key)
			if typeof(cached) == TYPE_OBJECT and is_instance_valid(cached):
				return cached as Object
			return null
	return null
