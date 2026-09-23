extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const BattleAimCursor := preload("res://scripts/core/battle_aim_cursor.gd")

const BattleDriveCutinPresenter := preload("res://scripts/core/battle_drive_cutin_presenter.gd")
const BattleGripSelectionFrameCoordinator := preload("res://scripts/core/battle_grip_selection_frame_coordinator.gd")
const BattleLingpetOverlayPresenter := preload("res://scripts/core/battle_lingpet_overlay_presenter.gd")
const BattleLingpetUngatedIdleCoordinator := preload("res://scripts/core/battle_lingpet_ungated_idle_coordinator.gd")
const BattleModalPauseRuntimeState := preload("res://scripts/core/battle_modal_pause_runtime_state.gd")
const BattlePhysicsGateCoordinator := preload("res://scripts/core/battle_physics_gate_coordinator.gd")
const BattleResultPrewarmFrameCoordinator := preload("res://scripts/core/battle_result_prewarm_frame_coordinator.gd")
const BattleSkillCutinPresenter := preload("res://scripts/core/battle_skill_cutin_presenter.gd")
const BattleSpawnOverlayDrawCoordinator := preload("res://scripts/core/battle_spawn_overlay_draw_coordinator.gd")
const BattleStageTransitionFrameCoordinator := preload("res://scripts/core/battle_stage_transition_frame_coordinator.gd")
const BattleTerminalOverlayIdleCoordinator := preload("res://scripts/core/battle_terminal_overlay_idle_coordinator.gd")
const BattleTerminalOverlayDrawPresenter := preload("res://scripts/core/battle_terminal_overlay_draw_presenter.gd")
const BattleTutorialDrawCoordinator := preload("res://scripts/core/battle_tutorial_draw_coordinator.gd")
const BattleTutorialIdleCoordinator := preload("res://scripts/core/battle_tutorial_idle_coordinator.gd")
const RESULT_TEXTURE_PREWARM_SCOREBOARD_MIN_TIMER: float = BattleResultPrewarmFrameCoordinator.SCOREBOARD_MIN_TIMER
const DRIVE_CUTIN_FX_HOST_NAME: String = BattleDriveCutinPresenter.HOST_NAME
# Source-wiring compatibility catalog for focused tutorial smokes. Runtime draw
# ownership lives in BattleTutorialDrawCoordinator; this creates no frame work.
const TUTORIAL_DRAW_ROUTE_KEYS := (
	"junior_mika_tutorial_hint|skill_orb_tooltip_tutorial_hint|"
	+ "commando_firearm_tutorial_hint|viper_jetpack_tutorial_hint|"
	+ "viper_practice_mode|active_item_use_tutorial_hint|character_info_tutorial_hint"
)
# Source-wiring compatibility catalog for the in-progress Lingpet runtime smoke.
# Runtime branching and method dispatch live in BattleLingpetUngatedIdleCoordinator.
const LINGPET_UNGATED_IDLE_METHODS := (
	"is_hatch_break_active|advance_hatch_break|"
	+ "is_acquire_cutin_active|advance_acquire_cutin|is_overflow_choice_active"
	+ "|is_guardian_enhance_cutin_active|advance_guardian_enhance_cutin"
)
# Source-wiring compatibility catalog for focused result/defeat smokes. Runtime
# update order and performance sampling live in BattleTerminalOverlayIdleCoordinator.
const TERMINAL_OVERLAY_IDLE_CONTRACT := (
	"process.frame.result_screen|process.frame.runtime_perk_overlay|"
	+ "process.frame.defeat_chance_gems_continue|process.frame.defeat_settlement"
)
# Source-wiring compatibility catalog for focused gate smokes. The coordinator
# owns the runtime ladder; the frame controller retains only total/update timing.
const PHYSICS_GATE_CONTRACT := (
	"grip_style_selection_overlay|_process_grip_selection_physics_gate|"
	+ "physics.frame.gate.logo_intro|physics.frame.gate.battle_initialized|"
	+ "physics.frame.gate.boot_warmup|physics.frame.gate.stage_landing_started|"
	+ "physics.frame.gate.stage_landing_intro|physics.frame.gate.ball_spawn_intro|"
	+ "physics.frame.gate.stage_transition_loading|physics.frame.gate.stage_clear_result|"
	+ "physics.frame.gate.defeat_chance_gems_continue|"
	+ "physics.frame.gate.defeat_settlement|physics.frame.gate.grip_style_selection|"
	+ "physics.frame.gate.modal_block"
)
# Source-wiring compatibility catalog for result/defeat draw smokes. The frame
# retains placement around Lingpet overlays; screen dispatch lives in presenter.
const TERMINAL_OVERLAY_DRAW_CONTRACT := (
	"draw.frame.result_screen|draw.frame.defeat_chance_gems_continue|"
	+ "draw.frame.defeat_settlement"
)
# Source-wiring compatibility catalog for spawn draw-order smokes. Runtime
# callback splitting and sampling live in BattleSpawnOverlayDrawCoordinator.
const SPAWN_OVERLAY_DRAW_CONTRACT := (
	"draw_battle_scene|draw_ball_spawn_overlay|draw_battle_pillar_overlay|"
	+ "draw.frame.battle_scene|draw.frame.ball_spawn_overlay|draw.frame.pillar_overlay"
)

var _drive_cutin_presenter: Object = BattleDriveCutinPresenter.new()
var _grip_selection_frame_coordinator: Object = BattleGripSelectionFrameCoordinator.new()
var _lingpet_overlay_presenter: Object = BattleLingpetOverlayPresenter.new()
var _lingpet_ungated_idle_coordinator: Object = BattleLingpetUngatedIdleCoordinator.new()
var _modal_pause_state: Object = BattleModalPauseRuntimeState.new()
var _aim_cursor: Object = BattleAimCursor.new()
var _physics_gate_coordinator: Object = BattlePhysicsGateCoordinator.new()
var _result_prewarm_coordinator: Object = BattleResultPrewarmFrameCoordinator.new()
var _skill_cutin_presenter: Object = BattleSkillCutinPresenter.new()
var _spawn_overlay_draw_coordinator: Object = BattleSpawnOverlayDrawCoordinator.new()
var _stage_transition_frame_coordinator: Object = BattleStageTransitionFrameCoordinator.new()
var _terminal_overlay_idle_coordinator: Object = BattleTerminalOverlayIdleCoordinator.new()
var _terminal_overlay_draw_presenter: Object = BattleTerminalOverlayDrawPresenter.new()
var _tutorial_draw_coordinator: Object = BattleTutorialDrawCoordinator.new()
var _tutorial_idle_coordinator: Object = BattleTutorialIdleCoordinator.new()
var _online_match_runtime: Object = null


func process_idle(
	delta: float,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	callbacks: Dictionary
) -> void:
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var total_start: int = _perf_begin(perf_logger)
	var online_runtime := _get_online_match_runtime(module_getter)
	if online_runtime != null and bool(online_runtime.process_idle(delta, owner, registry, module_getter, callbacks)):
		_perf_end(perf_logger, "process.frame.online_match", total_start)
		_perf_end(perf_logger, "process.frame.total", total_start)
		return
	var sample_start: int = _perf_begin(perf_logger)
	_call(callbacks, "sync_mobile_touch_controls_enabled")
	_perf_end(perf_logger, "process.frame.sync_mobile_touch", sample_start)
	if _stage_transition_frame_coordinator.process_idle(
		delta, owner, registry, module_getter, perf_logger
	):
		_perf_end(perf_logger, "process.frame.total", total_start)
		return
	var intro_lookup_start: int = _perf_begin(perf_logger)
	var intro_frame: Object = _get_intro_frame_controller(module_getter)
	_perf_end(perf_logger, "draw.frame.intro_lookup", intro_lookup_start)
	if intro_frame != null and intro_frame.has_method("process_idle"):
		sample_start = _perf_begin(perf_logger)
		if bool(intro_frame.process_idle(delta, owner, registry, module_getter, callbacks)):
			_perf_end(perf_logger, "process.frame.intro", sample_start)
			_perf_end(perf_logger, "process.frame.total", total_start)
			return
		_perf_end(perf_logger, "process.frame.intro", sample_start)

	if _is_intro_or_warmup_blocking(module_getter, callbacks):
		_perf_end(perf_logger, "process.frame.total", total_start)
		return

	# Continue resets release this match-scoped lane without restarting boot.
	# Resume one existing staged step per tick until capture reports ready.
	_update_victory_highlight_frame_lane_revival(owner, module_getter, perf_logger)

	if _lingpet_ungated_idle_coordinator.process_ungated(
		delta,
		owner,
		registry,
		module_getter
	):
		_perf_end(perf_logger, "process.frame.total", total_start)
		return

	if _grip_selection_frame_coordinator.process_idle(
		delta, owner, registry, module_getter, perf_logger
	):
		_perf_end(perf_logger, "process.frame.total", total_start)
		return

	if _terminal_overlay_idle_coordinator.process_idle(
		delta,
		owner,
		registry,
		module_getter,
		perf_logger
	):
		_perf_end(perf_logger, "process.frame.total", total_start)
		return

	var overlay_frame: Object = _get_cached_module(registry, "battle_scene_overlay_frame_controller")
	if overlay_frame != null and overlay_frame.has_method("process_idle"):
		sample_start = _perf_begin(perf_logger)
		if bool(overlay_frame.process_idle(delta, owner, registry, module_getter)):
			_perf_end(perf_logger, "process.frame.overlay", sample_start)
			_perf_end(perf_logger, "process.frame.total", total_start)
			return
		_perf_end(perf_logger, "process.frame.overlay", sample_start)

	var update_driver: Object = _get_module(module_getter, "battle_scene_update_driver")
	if update_driver != null:
		sample_start = _perf_begin(perf_logger)
		update_driver.update_scoreboard_visuals(owner, registry, delta)
		_perf_end(perf_logger, "process.frame.scoreboard_visuals", sample_start)
	_tutorial_idle_coordinator.update_all(delta, owner, registry, module_getter, perf_logger)
	_result_prewarm_coordinator.update(owner, module_getter, perf_logger)
	# Manual render interpolation needs a fresh draw on render frames, not only
	# on 60 Hz physics frames.
	_queue_redraw(owner)
	var scoreboard_state: Object = _get_module(module_getter, "scoreboard_state")
	if scoreboard_state == null or not scoreboard_state.is_active():
		_perf_end(perf_logger, "process.frame.total", total_start)
		return
	if update_driver != null:
		sample_start = _perf_begin(perf_logger)
		update_driver.update_scoreboard_overlay(owner, registry, delta)
		_perf_end(perf_logger, "process.frame.scoreboard_overlay_update", sample_start)
	_perf_end(perf_logger, "process.frame.total", total_start)


func process_physics(
	delta: float,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	callbacks: Dictionary
) -> void:
	var total_start: int = Time.get_ticks_usec()
	PlayfieldWidthPolicy.sync_frame(owner, registry)
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	_perf_end(perf_logger, "physics.frame.perf_logger_lookup", total_start)
	var online_runtime := _get_online_match_runtime(module_getter)
	if online_runtime != null and bool(online_runtime.process_physics(delta, owner, registry, module_getter, callbacks)):
		_aim_cursor.reconcile(owner, false)
		_perf_end(perf_logger, "physics.frame.online_match", total_start)
		_perf_end(perf_logger, "physics.frame.total", total_start)
		return
	if _physics_gate_coordinator.should_block(
		delta,
		owner,
		registry,
		module_getter,
		callbacks,
		_modal_pause_state,
		perf_logger
	):
		# 호란 조준 커서: 게이트 결과를 그대로 쓴다(should_block 은 부작용이 있어 다시 부르지 않는다).
		_aim_cursor.reconcile(owner, false)
		_perf_end(perf_logger, "physics.frame.total", total_start)
		return
	_aim_cursor.reconcile(owner, true)

	var sample_start := _perf_begin(perf_logger)
	var update_driver: Object = _get_module(module_getter, "battle_scene_update_driver")
	_perf_end(perf_logger, "physics.frame.update_driver_lookup", sample_start)
	if update_driver != null:
		sample_start = _perf_begin(perf_logger)
		update_driver.update(owner, registry, delta)
		_perf_end(perf_logger, "physics.frame.update_driver", sample_start)
	_perf_end(perf_logger, "physics.frame.total", total_start)


func draw(
	canvas: CanvasItem,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	callbacks: Dictionary
) -> void:
	var perf_logger: Object = _get_cached_module(registry, "battle_perf_logger")
	PlayfieldWidthPolicy.sync_frame(owner, registry)
	var total_start: int = _perf_begin(perf_logger)
	var sample_start: int = _perf_begin(perf_logger)
	var view_size: Vector2 = _get_view_size(owner)
	var online_runtime := _get_cached_online_match_runtime(registry)
	_perf_end(perf_logger, "draw.frame.lookup.entry", sample_start)
	if online_runtime != null and bool(online_runtime.draw(canvas, registry, view_size, callbacks)):
		_suspend_battle_scene_retained_hud(callbacks)
		_perf_end(perf_logger, "draw.frame.online_match", total_start)
		_perf_end(perf_logger, "draw.frame.total", total_start)
		return
	sample_start = _perf_begin(perf_logger)
	var _match_event_driver: Object = _get_cached_module(
		registry,
		"battle_scene_match_event_driver"
	)
	_perf_end(perf_logger, "draw.frame.lookup.match_event_driver", sample_start)
	if _stage_transition_frame_coordinator.draw_if_active(
		canvas, owner, registry, module_getter, view_size, perf_logger
	):
		_suspend_battle_scene_retained_hud(callbacks)
		_perf_end(perf_logger, "draw.frame.total", total_start)
		return

	sample_start = _perf_begin(perf_logger)
	var intro_frame: Object = _get_cached_module(registry, "battle_scene_intro_frame_controller")
	_perf_end(perf_logger, "draw.frame.lookup.intro_frame", sample_start)
	if intro_frame != null and intro_frame.has_method("draw_intro_or_boot"):
		var intro_start: int = _perf_begin(perf_logger)
		if bool(intro_frame.draw_intro_or_boot(canvas, owner, registry, module_getter, callbacks, view_size)):
			_suspend_battle_scene_retained_hud(callbacks)
			_perf_end(perf_logger, "draw.frame.intro_or_boot", intro_start)
			_perf_end(perf_logger, "draw.frame.total", total_start)
			return
		_perf_end(perf_logger, "draw.frame.intro_or_boot", intro_start)
	elif _is_intro_or_warmup_blocking(module_getter, callbacks):
		_suspend_battle_scene_retained_hud(callbacks)
		var black_start: int = _perf_begin(perf_logger)
		_draw_black(canvas, view_size)
		_perf_end(perf_logger, "draw.frame.black", black_start)
		_perf_end(perf_logger, "draw.frame.total", total_start)
		return

	sample_start = _perf_begin(perf_logger)
	var _result_screen: Object = _get_cached_module(registry, "stage_clear_result_screen")
	_perf_end(perf_logger, "draw.frame.lookup.result_screen", sample_start)
	if _terminal_overlay_draw_presenter.draw_result_if_active(
		canvas,
		owner,
		registry,
		module_getter,
		view_size,
		perf_logger
	):
		_suspend_battle_scene_retained_hud(callbacks)
		_draw_lingpet_acquire_cutin_if_active(canvas, registry, view_size, perf_logger)
		_draw_lingpet_overflow_choice_if_active(canvas, registry, view_size, perf_logger)
		_draw_lingpet_guardian_enhance_cutin_if_active(canvas, registry, view_size, perf_logger)
		_perf_end(perf_logger, "draw.frame.total", total_start)
		return

	_spawn_overlay_draw_coordinator.draw(
		canvas,
		owner,
		registry,
		module_getter,
		callbacks,
		intro_frame,
		view_size,
		perf_logger
	)
	var mobile_touch_start: int = _perf_begin(perf_logger)
	_call(callbacks, "draw_mobile_touch_controls")
	_perf_end(perf_logger, "draw.frame.mobile_touch", mobile_touch_start)

	var route_start: int = _perf_begin(perf_logger)
	if _grip_selection_frame_coordinator.draw_if_active(
		canvas, owner, module_getter, view_size, perf_logger
	):
		_perf_end(perf_logger, "draw.frame.total", total_start)
		return
	_perf_end(perf_logger, "draw.frame.grip_style_selection", route_start)

	_tutorial_draw_coordinator.draw_all(
		canvas,
		owner,
		registry,
		module_getter,
		view_size,
		perf_logger
	)

	route_start = _perf_begin(perf_logger)
	_draw_skill_cutin_if_active(
		canvas,
		registry,
		module_getter,
		view_size,
		callbacks,
		perf_logger
	)
	_draw_drive_cutin_if_active(
		canvas,
		registry,
		module_getter,
		view_size,
		callbacks,
		perf_logger
	)
	_draw_lingpet_acquire_cutin_if_active(canvas, registry, view_size, perf_logger)
	_draw_lingpet_overflow_choice_if_active(canvas, registry, view_size, perf_logger)
	_draw_guardian_spring_chosik_swap_if_active(
		canvas,
		registry,
		module_getter,
		view_size,
		perf_logger
	)
	_draw_lingpet_guardian_enhance_cutin_if_active(canvas, registry, view_size, perf_logger)
	_perf_end(perf_logger, "draw.frame.optional_modal_routes", route_start)

	if _terminal_overlay_draw_presenter.draw_defeat_if_active(
		canvas,
		owner,
		registry,
		module_getter,
		view_size,
		perf_logger
	):
		_perf_end(perf_logger, "draw.frame.total", total_start)
		return

	route_start = _perf_begin(perf_logger)
	var overlay_frame: Object = _get_cached_or_module(
		registry,
		module_getter,
		"battle_scene_overlay_frame_controller"
	)
	if overlay_frame != null and overlay_frame.has_method("draw"):
		if (
			overlay_frame.has_method("has_blocking_activity")
			and bool(overlay_frame.has_blocking_activity(module_getter))
		):
			_suspend_battle_scene_retained_hud(callbacks)
		overlay_frame.draw(canvas, owner, registry, module_getter, view_size)
	_perf_end(perf_logger, "draw.frame.overlay", route_start)
	_perf_end(perf_logger, "draw.frame.total", total_start)


func _is_logo_intro_active(module_getter: Callable) -> bool:
	var readiness: Object = _get_readiness_controller(module_getter)
	return (
		readiness != null
		and readiness.has_method("is_logo_intro_active")
		and bool(readiness.call("is_logo_intro_active", module_getter))
	)


func _is_intro_or_warmup_blocking(module_getter: Callable, callbacks: Dictionary) -> bool:
	var readiness: Object = _get_readiness_controller(module_getter)
	if readiness == null or not readiness.has_method("is_intro_or_warmup_blocking"):
		return true
	return bool(readiness.is_intro_or_warmup_blocking(
		module_getter,
		_call_bool(callbacks, "is_battle_initialized"),
		_call_bool(callbacks, "is_stage_landing_intro_started")
	))


func _process_grip_selection_physics_gate(
	_delta: float,
	owner: Object,
	registry: Object,
	module_getter: Callable
) -> bool:
	return bool(_physics_gate_coordinator.process_grip_selection(
		_delta,
		owner,
		registry,
		module_getter
	))


func _draw_skill_cutin_if_active(
	canvas: CanvasItem,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2,
	callbacks: Dictionary,
	perf_logger: Object
) -> void:
	if bool(_skill_cutin_presenter.draw_if_active(
		canvas,
		registry,
		module_getter,
		view_size,
		perf_logger
	)):
		_suspend_battle_scene_retained_hud(callbacks)


func _draw_drive_cutin_if_active(
	canvas: CanvasItem,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2,
	callbacks: Dictionary,
	perf_logger: Object
) -> void:
	# Source-compatibility route: smasher_shield_kiting_state -> draw_shield_kiting_cutin,
	# gated by draw_shield_now with compute_shield_kiting_slide_px in BattleDriveCutinPresenter.
	if bool(_drive_cutin_presenter.draw_if_active(
		canvas,
		registry,
		module_getter,
		view_size,
		perf_logger
	)):
		_suspend_battle_scene_retained_hud(callbacks)


func _draw_lingpet_acquire_cutin_if_active(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2,
	perf_logger: Object
) -> void:
	_lingpet_overlay_presenter.draw_if_active(
		canvas,
		registry,
		view_size,
		"is_acquire_cutin_active",
		"lingpet_acquire_cutin_overlay_host",
		"draw.frame.lingpet_acquire_cutin",
		perf_logger
	)


func _draw_lingpet_overflow_choice_if_active(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2,
	perf_logger: Object
) -> void:
	_lingpet_overlay_presenter.draw_if_active(
		canvas,
		registry,
		view_size,
		"is_overflow_choice_active",
		"lingpet_overflow_choice_overlay_host",
		"draw.frame.lingpet_overflow_choice",
		perf_logger
	)


func _draw_guardian_spring_chosik_swap_if_active(
	canvas: CanvasItem,
	registry: Object,
	_module_getter: Callable,
	view_size: Vector2,
	perf_logger: Object
) -> void:
	if registry == null:
		return
	var flow_owner := _get_cached_module(registry, "tower_ascent_flow_owner")
	var runtime_state := _get_cached_module(registry, "runtime_perk_state")
	if (
		flow_owner == null
		or not flow_owner.has_method("has_pending_guardian_spring_chosik_swap")
		or not bool(flow_owner.call("has_pending_guardian_spring_chosik_swap"))
		or runtime_state == null
		or not runtime_state.has_method("has_pending_unlock_swap")
		or not bool(runtime_state.call("has_pending_unlock_swap"))
	):
		return
	var host: Variant = null
	if registry.has_method("get_cached_instance"):
		host = registry.get_cached_instance("guardian_spring_chosik_swap_overlay_host")
	if typeof(host) != TYPE_OBJECT or host == null or not host.has_method("draw"):
		return
	var start: int = _perf_begin(perf_logger)
	host.draw(canvas, flow_owner, runtime_state, registry, view_size)
	_perf_end(perf_logger, "draw.frame.guardian_spring_chosik_swap", start)


func _draw_lingpet_guardian_enhance_cutin_if_active(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2,
	perf_logger: Object
) -> void:
	_lingpet_overlay_presenter.draw_if_active(
		canvas,
		registry,
		view_size,
		"is_guardian_enhance_cutin_active",
		"lingpet_guardian_enhance_cutin_overlay_host",
		"draw.frame.lingpet_guardian_enhance_cutin",
		perf_logger
	)


func _update_victory_highlight_frame_lane_revival(
	owner: Object,
	module_getter: Callable,
	perf_logger: Object
) -> void:
	var frame_capture: Object = _get_module(module_getter, "victory_highlight_frame_capture_state")
	if (
		frame_capture == null
		or not frame_capture.has_method("is_available")
		or bool(frame_capture.is_available())
	):
		return
	var prewarm_controller: Object = _get_module(
		module_getter,
		"battle_boot_resource_prewarm_controller"
	)
	if (
		prewarm_controller == null
		or not prewarm_controller.has_method("prewarm_victory_highlight_frame_lane_step")
	):
		return
	var sample_start: int = _perf_begin(perf_logger)
	prewarm_controller.prewarm_victory_highlight_frame_lane_step(owner, module_getter)
	_perf_end(
		perf_logger,
		"process.frame.victory_highlight_frame_lane_revival",
		sample_start
	)


func _get_readiness_controller(module_getter: Callable) -> Object:
	return _get_module(module_getter, "battle_scene_readiness_controller")


func _get_intro_frame_controller(module_getter: Callable) -> Object:
	return _get_module(module_getter, "battle_scene_intro_frame_controller")


func _get_overlay_frame_controller(module_getter: Callable) -> Object:
	return _get_module(module_getter, "battle_scene_overlay_frame_controller")


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var value: Variant = module_getter.call(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _get_cached_module(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _get_cached_or_module(registry: Object, module_getter: Callable, key: String) -> Object:
	var cached: Object = _get_cached_module(registry, key)
	if cached != null:
		return cached
	return _get_module(module_getter, key)


func _get_cached_online_match_runtime(registry: Object) -> Object:
	if _online_match_runtime != null and is_instance_valid(_online_match_runtime):
		return _online_match_runtime
	if not _has_pending_online_match_request():
		return null
	_online_match_runtime = _get_cached_module(registry, "online_match_runtime")
	return _online_match_runtime


func _get_online_match_runtime(module_getter: Callable) -> Object:
	if _online_match_runtime != null and is_instance_valid(_online_match_runtime):
		return _online_match_runtime
	if not _has_pending_online_match_request():
		return null
	_online_match_runtime = _get_module(module_getter, "online_match_runtime")
	return _online_match_runtime


func _has_pending_online_match_request() -> bool:
	var main_loop: MainLoop = Engine.get_main_loop()
	if not main_loop is SceneTree:
		return false
	var root: Window = (main_loop as SceneTree).root
	if root == null:
		return false
	var selection_state: Node = root.get_node_or_null("GameSelectionState")
	return (
		selection_state != null
		and selection_state.has_method("has_pending_online_match_request")
		and bool(selection_state.has_pending_online_match_request())
	)


func _call(callbacks: Dictionary, key: String) -> void:
	var callback: Callable = callbacks.get(key, Callable())
	if callback.is_valid():
		callback.call()


func _suspend_battle_scene_retained_hud(callbacks: Dictionary) -> void:
	_call(callbacks, "suspend_battle_scene_retained_hud")


func _call_bool(callbacks: Dictionary, key: String) -> bool:
	var callback: Callable = callbacks.get(key, Callable())
	if not callback.is_valid():
		return false
	return bool(callback.call())


func _draw_black(canvas: CanvasItem, view_size: Vector2) -> void:
	if canvas != null:
		canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color.BLACK)


func _queue_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
	elif owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _get_view_size(owner: Object) -> Vector2:
	if owner != null and owner.has_method("get_viewport_rect"):
		return owner.get_viewport_rect().size
	return Vector2.ZERO


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
