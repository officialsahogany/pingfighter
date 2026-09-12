extends Node2D

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")

const GameplayModuleRegistry := preload("res://scripts/resources/gameplay_module_registry.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleSceneState := preload("res://scripts/core/battle_scene_state.gd")
const BallRenderInterpolation := preload("res://scripts/ball/ball_render_interpolation.gd")
const LoadingDiagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")
const BootFramePreparation := preload("res://scripts/core/battle_boot_frame_preparation.gd")

var scene_state: Object = BattleSceneState.new()
var gameplay_modules: Object = GameplayModuleRegistry.new()
var _battle_redraw_requested := false
var _boot_warmup_previous_call_usec := 0
var _first_process_diagnostic_recorded := false
var _boot_frame_preparation: Object = BootFramePreparation.new()


func _ready() -> void:
	var ready_started := LoadingDiagnostic.begin()
	var lookup_started := LoadingDiagnostic.begin()
	var startup_controller: Object = _get_battle_startup_controller()
	LoadingDiagnostic.finish(LoadingDiagnostic.Phase.STARTUP_LOOKUP, lookup_started)
	if startup_controller != null and startup_controller.has_method("ready"):
		startup_controller.ready(self, gameplay_modules, Callable(self, "_get_module"), _get_startup_callbacks())
	_boot_frame_preparation.begin(gameplay_modules)
	LoadingDiagnostic.finish(LoadingDiagnostic.Phase.READY_CHAIN, ready_started)


func _exit_tree() -> void:
	var startup_controller: Object = _get_cached_module("battle_scene_startup_controller")
	if startup_controller == null:
		startup_controller = _get_battle_startup_controller()
	if startup_controller != null and startup_controller.has_method("exit_tree"):
		startup_controller.exit_tree(self, gameplay_modules, Callable(self, "_get_cached_module"), _get_startup_callbacks())
	elif gameplay_modules != null and gameplay_modules.has_method("clear_all"):
		gameplay_modules.clear_all()


func _initialize_battle(play_stage_bgm: bool = true) -> void:
	var flow: Object = _get_battle_flow_controller()
	if flow != null and flow.has_method("initialize_battle"):
		# 스테이지 7은 프리배틀 인트로 영상이 있으면 초기화 시점 BGM을 틀지
		# 않는다(래치 미소모) — 영상 종료 후 랜딩 lifecycle의
		# start_battle_bgm이 정확히 1회 시작한다. 영상 로드 실패로 영상이
		# 무장되지 못해도 같은 경로가 BGM을 시작하므로 무음 낙차가 없다.
		var effective_play_stage_bgm := play_stage_bgm
		if int(get("current_stage")) == 7:
			var stage7_prebattle: Object = _get_module("stage7_akamu_prebattle_presentation")
			if stage7_prebattle != null and stage7_prebattle.has_method("begin_video"):
				effective_play_stage_bgm = false
		flow.initialize_battle(self, gameplay_modules, Callable(self, "_get_module"), effective_play_stage_bgm)


func _begin_stage_landing_intro() -> void:
	var flow: Object = _get_battle_flow_controller()
	if flow != null and flow.has_method("begin_stage_landing_intro"):
		flow.begin_stage_landing_intro(self, gameplay_modules, Callable(self, "_get_module"), Callable(self, "_get_cached_module"))


func _begin_ball_spawn_intro() -> void:
	var flow: Object = _get_battle_flow_controller()
	if flow != null and flow.has_method("begin_ball_spawn_intro"):
		flow.begin_ball_spawn_intro(self, gameplay_modules, Callable(self, "_get_module"))


func _run_boot_warmup_step() -> void:
	var warmup: Object = _get_boot_warmup_controller()
	if warmup == null:
		return
	if warmup.has_method("run_boot_warmup_steps_budgeted"):
		var loading_budget_usec := _resolve_boot_loading_budget_usec(warmup)
		warmup.run_boot_warmup_steps_budgeted(
			self,
			Callable(self, "_get_module"),
			Callable(self, "_initialize_battle"),
			Callable(self, "queue_redraw"),
			loading_budget_usec
		)
		return
	if warmup.has_method("run_boot_warmup_step"):
		warmup.run_boot_warmup_step(
			self,
			Callable(self, "_get_module"),
			Callable(self, "_initialize_battle"),
			Callable(self, "queue_redraw")
		)


func _resolve_boot_loading_budget_usec(warmup: Object) -> int:
	var now_usec := Time.get_ticks_usec()
	var frame_interval_usec := 0
	if _boot_warmup_previous_call_usec > 0:
		frame_interval_usec = maxi(0, now_usec - _boot_warmup_previous_call_usec)
	_boot_warmup_previous_call_usec = now_usec
	# Loading keeps the display owner's cap/VSync and the adaptive E budget.
	if warmup != null and warmup.has_method("resolve_loading_frame_budget_usec"):
		return int(warmup.resolve_loading_frame_budget_usec(frame_interval_usec))
	return 8000


func _run_intro_parallel_prewarm_step() -> void:
	var prewarm: Object = _get_module("battle_boot_resource_prewarm_controller")
	if prewarm != null and prewarm.has_method("prewarm_intro_parallel_resources_step"):
		prewarm.prewarm_intro_parallel_resources_step(self, Callable(self, "_get_module"))


func _run_logo_intro_warmup_step() -> void:
	var warmup: Object = _get_boot_warmup_controller()
	if warmup != null and warmup.has_method("run_logo_intro_warmup_step"):
		warmup.run_logo_intro_warmup_step(Callable(self, "_get_module"))


func _is_boot_warmup_finished() -> bool:
	if not _boot_frame_preparation.finished:
		return false
	return _call_readiness_bool("is_boot_warmup_finished", true)


func _get_boot_warmup_controller() -> Object:
	return _get_module("battle_boot_warmup_controller")


func _get_module(key: String) -> Object:
	if gameplay_modules == null or not gameplay_modules.has_method("get_instance"):
		return null
	var module: Variant = gameplay_modules.get_instance(key)
	if typeof(module) == TYPE_OBJECT and is_instance_valid(module):
		return module as Object
	return null


func _get_cached_module(key: String) -> Object:
	if gameplay_modules == null or not gameplay_modules.has_method("get_cached_instance"):
		return null
	var module: Variant = gameplay_modules.get_cached_instance(key)
	if typeof(module) == TYPE_OBJECT and is_instance_valid(module):
		return module as Object
	return null


func request_threaded_script(key: String, use_sub_threads: bool = true) -> bool:
	if gameplay_modules == null or not gameplay_modules.has_method("request_threaded_script"):
		return true
	return bool(gameplay_modules.request_threaded_script(key, use_sub_threads))


func is_threaded_script_ready(key: String) -> bool:
	if gameplay_modules == null or not gameplay_modules.has_method("is_threaded_script_ready"):
		return true
	return bool(gameplay_modules.is_threaded_script_ready(key))


func _get(property: StringName) -> Variant:
	var key: String = str(property)
	if scene_state.has_key(key):
		return scene_state.get_value(key)
	return null


func _set(property: StringName, value: Variant) -> bool:
	var key: String = str(property)
	if not scene_state.has_key(key):
		return false
	scene_state.set_value(key, value)
	return true


func set_tower_ascent_guardian_projection(
	sealed_guardians: Array,
	soul_summoning_owned: bool
) -> void:
	scene_state.set_value("tower_ascent_sealed_guardians", sealed_guardians.duplicate(true))
	scene_state.set_value("tower_ascent_soul_summoning_owned", soul_summoning_owned)


func set_tower_ascent_prayer_projection(count: int, locked: bool) -> void:
	scene_state.set_value("tower_ascent_prayer_count", maxi(0, count))
	scene_state.set_value("tower_ascent_prayer_locked", locked)


func configure_ball_physics_context(
	stage: int,
	league_mode: String = "champion",
	arena_enabled: bool = false,
	active_weather_type: String = ""
) -> void:
	var api: Object = _get_battle_scene_api()
	if api != null:
		api.configure_ball_physics_context(self, gameplay_modules, stage, league_mode, arena_enabled, active_weather_type)


func configure_ball_visual_state(
	visual_type: String = "energy",
	boost_active: bool = false,
	poisoned: bool = false,
	viper_knockback: bool = false,
	bomb_loaded: bool = false
) -> void:
	var api: Object = _get_battle_scene_api()
	if api != null:
		api.configure_ball_visual_state(self, gameplay_modules, visual_type, boost_active, poisoned, viper_knockback, bomb_loaded)


func reset_ball_interpolation() -> void:
	BallRenderInterpolation.reset_ball_interpolation_on_owner(self)


func configure_player_character(character_type: String = "smasher") -> void:
	var api: Object = _get_battle_scene_api()
	if api != null:
		api.configure_player_character(self, gameplay_modules, character_type)


func activate_drive_ball(
	direction: int,
	spin_strength: float,
	speed_multiplier: float = 1.015,
	speed_bypass_bonus: float = 0.0
) -> void:
	var api: Object = _get_battle_scene_api()
	if api != null:
		api.activate_drive_ball(self, gameplay_modules, direction, spin_strength, speed_multiplier, speed_bypass_bonus)


func collect_star_point(amount: int = 1) -> void:
	var api: Object = _get_battle_scene_api()
	if api != null and api.has_method("collect_star_point"):
		api.collect_star_point(self, gameplay_modules, amount)


func debug_equip_megingjord() -> bool:
	var api: Object = _get_battle_scene_api()
	if api == null or not api.has_method("debug_equip_megingjord"):
		return false
	return bool(api.debug_equip_megingjord(self, gameplay_modules))


func _unhandled_input(event: InputEvent) -> void:
	if not _boot_frame_preparation.finished:
		return
	var perf_logger: Object = _get_perf_logger()
	var input_start := _perf_begin(perf_logger)
	var input_controller: Object = _get_battle_input_controller()
	_perf_end(perf_logger, "input.shell.controller_lookup", input_start)
	if input_controller == null or not input_controller.has_method("handle_unhandled_input"):
		return
	var dispatch_start := _perf_begin(perf_logger)
	input_controller.handle_unhandled_input(
		event,
		self,
		gameplay_modules,
		Callable(self, "_get_input_module_with_perf"),
		{
			"battle_initialized": _is_battle_initialized(),
			"stage_landing_intro_started": _is_stage_landing_intro_started(),
			"mobile_touch_scene_ready": _is_mobile_touch_scene_ready(),
			"begin_ball_spawn_intro": Callable(self, "_begin_ball_spawn_intro"),
			"collect_star_point": Callable(self, "collect_star_point"),
			"reset_game_after_stage_clear": Callable(self, "_reset_game_after_stage_clear"),
			"exit_to_menu_after_stage_clear": Callable(self, "_exit_to_main_menu_after_stage_clear"),
		}
	)
	_perf_end(perf_logger, "input.shell.dispatch", dispatch_start)
	_perf_end(perf_logger, "input.shell.total", input_start)


func _process(delta: float) -> void:
	var first_process_started := LoadingDiagnostic.begin() if not _first_process_diagnostic_recorded else 0
	ProjectResourceLoader.poll_detached_threaded_texture_results()
	var perf_logger: Object = _get_perf_logger()
	_record_perf_value(perf_logger, "process.shell.delta", int(delta * 1000000.0))
	var shell_start: int = _perf_begin(perf_logger)
	var sample_start: int = _perf_begin(perf_logger)
	var frame_ready := bool(_boot_frame_preparation.step(gameplay_modules))
	_perf_end(perf_logger, "process.shell.boot_frame_preparation", sample_start)
	if not frame_ready:
		queue_redraw()
		_perf_end(perf_logger, "process.shell.total", shell_start)
		return
	sample_start = _perf_begin(perf_logger)
	var frame_controller: Object = _get_battle_frame_controller()
	_perf_end(perf_logger, "process.shell.lookup_frame_controller", sample_start)
	if frame_controller == null or not frame_controller.has_method("process_idle"):
		_flush_battle_redraw_request()
		_perf_end(perf_logger, "process.shell.total", shell_start)
		LoadingDiagnostic.finish(LoadingDiagnostic.Phase.FIRST_PROCESS, first_process_started)
		_first_process_diagnostic_recorded = true
		return
	sample_start = _perf_begin(perf_logger)
	var frame_callbacks: Dictionary = _get_frame_callbacks()
	_perf_end(perf_logger, "process.shell.build_callbacks", sample_start)
	sample_start = _perf_begin(perf_logger)
	frame_controller.process_idle(delta, self, gameplay_modules, Callable(self, "_get_module"), frame_callbacks)
	_perf_end(perf_logger, "process.shell.frame_controller", sample_start)
	_flush_battle_redraw_request()
	_perf_end(perf_logger, "process.shell.total", shell_start)
	LoadingDiagnostic.finish(LoadingDiagnostic.Phase.FIRST_PROCESS, first_process_started)
	_first_process_diagnostic_recorded = true


# Physics-tick code must not call queue_redraw() directly: Godot flushes the
# MessageQueue after every physics tick, so each tick's queued redraw runs the
# full immediate-mode _draw again. During physics catch-up that multiplies the
# draw cost per rendered frame (the frame-drop spiral; see the BattlePerf
# draw==proc+phys identity). Tick-side code requests here instead, and
# _process flushes at most one queue_redraw per rendered frame.
func request_battle_redraw() -> void:
	_battle_redraw_requested = true


func _flush_battle_redraw_request() -> bool:
	if not _battle_redraw_requested:
		return false
	_battle_redraw_requested = false
	queue_redraw()
	return true


func _physics_process(delta: float) -> void:
	var perf_logger: Object = _get_perf_logger()
	_record_perf_value(perf_logger, "physics.shell.delta", int(delta * 1000000.0))
	var shell_start: int = _perf_begin(perf_logger)
	var sample_start: int = _perf_begin(perf_logger)
	if not _boot_frame_preparation.finished:
		_perf_end(perf_logger, "physics.shell.total", shell_start)
		return
	var frame_controller: Object = _get_battle_frame_controller()
	_perf_end(perf_logger, "physics.shell.lookup_frame_controller", sample_start)
	if frame_controller == null or not frame_controller.has_method("process_physics"):
		_perf_end(perf_logger, "physics.shell.total", shell_start)
		return
	sample_start = _perf_begin(perf_logger)
	var frame_callbacks: Dictionary = _get_frame_callbacks()
	_perf_end(perf_logger, "physics.shell.build_callbacks", sample_start)
	sample_start = _perf_begin(perf_logger)
	frame_controller.process_physics(delta, self, gameplay_modules, Callable(self, "_get_module"), frame_callbacks)
	_perf_end(perf_logger, "physics.shell.frame_controller", sample_start)
	_perf_end(perf_logger, "physics.shell.total", shell_start)


func _draw() -> void:
	var perf_logger: Object = _get_perf_logger()
	var shell_start: int = _perf_begin(perf_logger)
	# Input/process/physics may open a foreground screen after _process starts.
	# Select inline drawing and clear retained children in this same render.
	RetainedHud.begin_scene_frame(self, Callable(self, "_get_cached_module"))
	var sample_start: int = _perf_begin(perf_logger)
	# The reverse fixture restores precisely the old cold draw owner. The
	# production getter below always remains a non-instantiating peek.
	if OS.get_environment(BootFramePreparation.FRAME_REVERSE_ENV) == "1":
		_get_module("battle_scene_frame_controller")
	var frame_controller: Object = _get_battle_frame_controller()
	_perf_end(perf_logger, "draw.shell.lookup_frame_controller", sample_start)
	if not _boot_frame_preparation.finished:
		_boot_frame_preparation.draw_loading(self, gameplay_modules, get_viewport_rect().size)
		_perf_end(perf_logger, "draw.shell.total", shell_start)
		_perf_maybe_log(perf_logger)
		return
	if frame_controller == null or not frame_controller.has_method("draw"):
		_perf_end(perf_logger, "draw.shell.total", shell_start)
		return
	sample_start = _perf_begin(perf_logger)
	var frame_callbacks: Dictionary = _get_frame_callbacks()
	_perf_end(perf_logger, "draw.shell.build_callbacks", sample_start)
	sample_start = _perf_begin(perf_logger)
	frame_controller.draw(self, self, gameplay_modules, Callable(self, "_get_module"), frame_callbacks)
	_perf_end(perf_logger, "draw.shell.frame_controller", sample_start)
	_perf_end(perf_logger, "draw.shell.total", shell_start)
	_perf_maybe_log(perf_logger)


func _draw_battle_scene() -> void:
	var drawer: Object = _get_module("battle_scene_drawer")
	if drawer != null:
		drawer.draw(self, gameplay_modules)


func _suspend_battle_scene_retained_hud() -> void:
	var drawer: Object = _get_cached_module("battle_scene_drawer")
	if drawer != null and drawer.has_method("suspend_runtime_perk_activation_fx"):
		drawer.suspend_runtime_perk_activation_fx(gameplay_modules)


func _draw_battle_playfield_scene() -> void:
	var drawer: Object = _get_module("battle_scene_drawer")
	if drawer != null and drawer.has_method("draw_playfield_underlay"):
		drawer.draw_playfield_underlay(self, gameplay_modules)


func _draw_battle_pillar_overlay() -> void:
	var drawer: Object = _get_module("battle_scene_drawer")
	if drawer != null and drawer.has_method("draw_pillar_overlay"):
		drawer.draw_pillar_overlay(self, gameplay_modules)


func _sync_mobile_touch_controls_enabled() -> void:
	var mobile_touch: Object = _get_mobile_touch_controller()
	if mobile_touch != null and mobile_touch.has_method("sync_controls_enabled"):
		mobile_touch.sync_controls_enabled(self, Callable(self, "_get_module"), _is_mobile_touch_scene_ready())


func _draw_mobile_touch_controls() -> void:
	var mobile_touch: Object = _get_mobile_touch_controller()
	if mobile_touch != null and mobile_touch.has_method("draw"):
		mobile_touch.draw(self, self, Callable(self, "_get_module"), _is_mobile_touch_scene_ready())


func _get_startup_callbacks() -> Dictionary:
	return {
		"initialize_battle": Callable(self, "_initialize_battle"),
		"begin_stage_landing_intro": Callable(self, "_begin_stage_landing_intro"),
		"clear_module_cache": Callable(self, "_clear_module_cache"),
	}


func _get_frame_callbacks() -> Dictionary:
	return {
		"sync_mobile_touch_controls_enabled": Callable(self, "_sync_mobile_touch_controls_enabled"),
		"run_boot_warmup_step": Callable(self, "_run_boot_warmup_step"),
		"run_logo_intro_warmup_step": Callable(self, "_run_logo_intro_warmup_step"),
		"run_intro_parallel_prewarm_step": Callable(self, "_run_intro_parallel_prewarm_step"),
		"initialize_battle": Callable(self, "_initialize_battle"),
		"begin_stage_landing_intro": Callable(self, "_begin_stage_landing_intro"),
		"begin_ball_spawn_intro": Callable(self, "_begin_ball_spawn_intro"),
		"is_battle_initialized": Callable(self, "_is_battle_initialized"),
		"is_stage_landing_intro_started": Callable(self, "_is_stage_landing_intro_started"),
		"draw_battle_scene": Callable(self, "_draw_battle_scene"),
		"suspend_battle_scene_retained_hud": Callable(
			self,
			"_suspend_battle_scene_retained_hud"
		),
		"draw_battle_playfield_scene": Callable(self, "_draw_battle_playfield_scene"),
		"draw_battle_pillar_overlay": Callable(self, "_draw_battle_pillar_overlay"),
		"draw_mobile_touch_controls": Callable(self, "_draw_mobile_touch_controls"),
	}


func _reset_game_after_stage_clear() -> void:
	var match_event_driver: Object = _get_module("battle_scene_match_event_driver")
	if match_event_driver != null and match_event_driver.has_method("reset_after_stage_clear_result"):
		match_event_driver.reset_after_stage_clear_result(self, gameplay_modules)


func _exit_to_main_menu_after_stage_clear() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var error: int = tree.change_scene_to_file("res://scenes/character_select.tscn")
	if error != OK:
		push_warning("Failed to change scene to character_select.tscn (error %d)" % error)


func _clear_module_cache() -> void:
	if gameplay_modules != null and gameplay_modules.has_method("clear_instances"):
		gameplay_modules.clear_instances()


func _is_mobile_touch_scene_ready() -> bool:
	var readiness: Object = _get_battle_readiness_controller()
	if readiness == null or not readiness.has_method("is_mobile_touch_scene_ready"):
		return false
	return bool(readiness.is_mobile_touch_scene_ready(
		Callable(self, "_get_module"),
		_is_battle_initialized(),
		_is_stage_landing_intro_started()
	))


func _get_mobile_touch_controller() -> Object:
	return _get_module("battle_mobile_touch_controller")


func _get_battle_input_controller() -> Object:
	return _get_module("battle_scene_input_controller")


func _get_input_module_with_perf(key: String) -> Object:
	var perf_logger: Object = _get_perf_logger()
	var started := _perf_begin(perf_logger)
	var module: Object = _get_module(key)
	if started > 0:
		_perf_end(perf_logger, "input.module." + key, started)
	return module


func _get_battle_frame_controller() -> Object:
	return _get_cached_module("battle_scene_frame_controller")


func _get_battle_scene_api() -> Object:
	return _get_module("battle_scene_api")


func _get_battle_flow_controller() -> Object:
	return _get_module("battle_scene_flow_controller")


func _get_battle_readiness_controller() -> Object:
	return _get_module("battle_scene_readiness_controller")


func _get_battle_startup_controller() -> Object:
	return _get_module("battle_scene_startup_controller")


func _get_perf_logger() -> Object:
	var logger: Object = _get_cached_module("battle_perf_logger")
	if logger == null:
		logger = _get_module("battle_perf_logger")
	if logger != null and logger.has_method("set_scene_owner"):
		logger.set_scene_owner(self)
	return logger


func _is_battle_initialized() -> bool:
	var flow: Object = _get_battle_flow_controller()
	if flow == null or not flow.has_method("is_battle_initialized"):
		return false
	return bool(flow.is_battle_initialized())


func _is_stage_landing_intro_started() -> bool:
	var flow: Object = _get_battle_flow_controller()
	if flow == null or not flow.has_method("is_stage_landing_intro_started"):
		return false
	return bool(flow.is_stage_landing_intro_started())


func _call_readiness_bool(method_name: String, fallback: bool = false) -> bool:
	var readiness: Object = _get_battle_readiness_controller()
	if readiness == null or not readiness.has_method(method_name):
		return fallback
	return bool(readiness.call(method_name, Callable(self, "_get_module")))


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if label == "draw.shell.total" and RetainedHud.defer_shell_sample(self, perf_logger, start_usec):
		return
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _record_perf_value(perf_logger: Object, label: String, elapsed_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("record_value_sample"):
		perf_logger.record_value_sample(label, elapsed_usec)


func _perf_maybe_log(perf_logger: Object) -> void:
	if RetainedHud.defer_log(self):
		return
	if perf_logger != null and perf_logger.has_method("maybe_log"):
		perf_logger.maybe_log()
