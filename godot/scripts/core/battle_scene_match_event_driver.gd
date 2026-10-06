extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const BattleDetachedFxHostRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const BattleSceneBossHealthFlow := preload("res://scripts/core/battle_scene_boss_health_flow.gd")
const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const BallDependencyContext := preload("res://scripts/ball/ball_dependency_context.gd")
const StageBossVariantCatalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const CombatSaveOverlay := preload("res://scripts/tower_ascent/tower_combat_save_overlay.gd")
const ScoringFeelExperiment := preload("res://scripts/core/scoring_feel_experiment.gd")

# Engine code-stage id where the demo sequence stops advancing automatically.
# Keep this as a code-stage boundary; public stage numbering can differ from
# the internal stage id mapping documented in AGENTS.md.
const DEMO_STAGE_SEQUENCE_END := 8
const STAGE_TRANSITION_LOADING_MIN_SECONDS := 2.20
const STAGE_TRANSITION_LOADING_START_PROGRESS := 0.0
const STAGE_TRANSITION_LOADING_PRE_COMPLETE_PROGRESS := 0.92
const STAGE_TRANSITION_LOADING_FINAL_REVEAL_SECONDS := 0.24
const STAGE_TRANSITION_WORK_STEP_DONE := 11

var _fallback_boss_health_flow: Object = BattleSceneBossHealthFlow.new()
var _stage_transition_loading_active := false
var _stage_transition_loading_next_stage := 0
var _stage_transition_loading_elapsed_sec := 0.0
var _stage_transition_loading_final_reveal_elapsed_sec := 0.0
var _stage_transition_loading_work_done := false
var _stage_transition_loading_drawn_once := false
var _stage_transition_loading_final_reveal_active := false
var _stage_transition_loading_work_step := 0
var _stage_transition_round_dep_prewarm_keys: Array[String] = []
var _stage_transition_round_dep_prewarm_index := 0
var _tower_transition_encounter: Dictionary = {}


func handle_score_event(scoring_side: String, owner: Object, registry: Object) -> void:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var current_stage := int(_get_owner_value(owner, "current_stage", 1))
	var sample_start: int = _perf_begin(perf_logger)
	_restore_pending_active_item_throw(owner, registry)
	_perf_end(perf_logger, "physics.score_event.restore_pending_throw", sample_start)
	# 혼란의 틈: 어떤 득점 경로든 라운드 경계다. 아직 날던 틈의 공은 점수 없이 흩는다
	# (틈의 최종 득점은 이 함수를 부르기 전에 이미 흩었다).
	var weather_driver: Object = _get_instance(registry, "battle_scene_weather_update_driver")
	if weather_driver != null and weather_driver.has_method("on_score_boundary"):
		weather_driver.on_score_boundary(registry)
	# 실점 파단(연출 조사 2026-09-23 P1): 모든 득점 경로가 이 한 지점으로 모인다
	# (볼 이벤트 프로세서의 두 분기 + 스테이지5 홍련 바닥 미스 우회 경로). 여기서
	# 발동해야 경로마다 중복 배선하지 않고 빠뜨리지도 않는다. 반드시 _reset_ball
	# 콜백을 넘기는 match_flow_driver 호출보다 먼저다 — 리셋 뒤에는 공이 이미 치워진다.
	sample_start = _perf_begin(perf_logger)
	_trigger_score_concede_breach(scoring_side, owner, registry)
	_perf_end(perf_logger, "physics.score_event.concede_breach", sample_start)
	# 득점의 손맛 실험(B): 결정타 자리였는지는 흐름보다 먼저 읽고(취소 경로의 reset_ball 이 헬렐레를 지우기 전),
	# 결과는 점수가 받아들여져 스코어보드가 막 섰을 때만 적용한다(취소된 득점은 게이지를 건드리지 않는다).
	var scoring_feel: Object = _get_scoring_feel_runtime(registry)
	var scoring_feel_decisive := false
	var scoreboard_was_active := false
	if scoring_feel != null:
		scoring_feel_decisive = bool(scoring_feel.capture_score(scoring_side, registry))
		scoreboard_was_active = _is_scoreboard_active(registry)
	# 즉살(2026-10-05): 공이 보스를 뚫고 지나간 득점인지는 흐름보다 먼저 잡는다(취소 경로의
	# reset_ball 이 공 접촉 기록을 지우기 전). 연출은 점수가 받아들여져 득점판이 막 섰을 때만 건다.
	# ⚠️peek 전용: 부트 선택 캐릭터 모듈이 이 모듈을 만든다. 없으면(부트를 안 탄 대역) 연출하지 않는다.
	var instant_kill: Object = _get_cached_instance(registry, "instant_kill_state")
	var instant_kill_capture: Dictionary = {}
	if instant_kill != null and instant_kill.has_method("capture_score"):
		instant_kill_capture = instant_kill.capture_score(scoring_side, registry)
	var match_flow_driver: Object = _get_match_flow_driver(registry)
	if match_flow_driver != null and match_flow_driver.has_method("handle_score_event"):
		sample_start = _perf_begin(perf_logger)
		var reset_ball_callback := Callable(self, "_reset_ball").bind(owner, registry)
		if _method_accepts_argument_count(match_flow_driver, "handle_score_event", 5):
			match_flow_driver.handle_score_event(registry, scoring_side, reset_ball_callback, current_stage, owner)
		else:
			match_flow_driver.handle_score_event(registry, scoring_side, reset_ball_callback, current_stage)
		_perf_end(perf_logger, "physics.score_event.match_flow_driver", sample_start)
	if scoring_feel != null and not scoreboard_was_active and _is_scoreboard_active(registry):
		scoring_feel.commit_score(scoring_side, scoring_feel_decisive, owner, registry)
	# 득점 박자 실험보다 뒤: 두루마리 대기는 둘 중 긴 쪽(즉살 연출 길이)이 남는다.
	if not instant_kill_capture.is_empty() and instant_kill.has_method("commit_score"):
		instant_kill.commit_score(instant_kill_capture, owner, registry)


# 실험이 꺼져 있으면(기본값) null — 득점 경로가 런타임을 만들지도 부르지도 않는다.
func _get_scoring_feel_runtime(registry: Object) -> Object:
	if not ScoringFeelExperiment.is_any_enabled():
		return null
	var runtime: Object = _get_instance(registry, "scoring_feel_runtime")
	if runtime == null or not runtime.has_method("capture_score") or not runtime.has_method("commit_score"):
		return null
	return runtime


func _is_scoreboard_active(registry: Object) -> bool:
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	return scoreboard_state != null and scoreboard_state.has_method("is_active") and bool(scoreboard_state.is_active())


# 공이 골라인을 넘은 자리에 지는 쪽 불씨와 같은 색의 파단을 놓는다.
# scoring_side 는 점수를 얻은 쪽이므로 불씨를 잃는 쪽은 그 반대다.
# 표시 전용: 판정·점수·오디오·게임플레이 RNG 를 건드리지 않는다.
func _trigger_score_concede_breach(scoring_side: String, owner: Object, registry: Object) -> void:
	if scoring_side != "player" and scoring_side != "boss":
		return
	var breach: Object = _get_instance(registry, "score_concede_breach_state")
	if breach == null or not breach.has_method("trigger"):
		return
	var conceding_side: String = "boss" if scoring_side == "player" else "player"
	# 공은 이미 선 밖으로 나가 있다. x 만 쓰고 y 는 상태가 골라인으로 고정한다.
	var ball_pos: Vector2 = BattleSceneOwnerReader.get_vector2(owner, "ball_pos", Vector2.ZERO)
	var ball_vel: Vector2 = BattleSceneOwnerReader.get_vector2(owner, "ball_vel", Vector2.ZERO)
	var field_size := Vector2(
		PlayfieldWidthPolicy.get_width(owner),
		PlayfieldWidthPolicy.PLAYFIELD_HEIGHT
	)
	breach.trigger(conceding_side, ball_pos, ball_vel, field_size)


func handle_round_restart_event(reason: String, owner: Object, registry: Object) -> void:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var sample_start: int = _perf_begin(perf_logger)
	_restore_pending_active_item_throw(owner, registry)
	_perf_end(perf_logger, "physics.round_restart.restore_pending_throw", sample_start)
	var match_flow_driver: Object = _get_match_flow_driver(registry)
	if match_flow_driver != null and match_flow_driver.has_method("handle_round_restart"):
		sample_start = _perf_begin(perf_logger)
		match_flow_driver.handle_round_restart(registry, reason, Callable(self, "_reset_ball").bind(owner, registry))
		_perf_end(perf_logger, "physics.round_restart.match_flow_driver", sample_start)


func update_scoreboard(delta: float, owner: Object, registry: Object) -> void:
	var match_flow_driver: Object = _get_match_flow_driver(registry)
	if match_flow_driver != null and match_flow_driver.has_method("update_scoreboard"):
		var reset_game_callback := Callable(self, "_reset_game").bind(owner, registry)
		var reset_ball_callback := Callable(self, "_reset_ball").bind(owner, registry)
		var reset_drive_input_callback := Callable(self, "_reset_drive_input_frames").bind(registry)
		if _method_accepts_argument_count(match_flow_driver, "update_scoreboard", 6):
			match_flow_driver.update_scoreboard(
				registry,
				delta,
				reset_game_callback,
				reset_ball_callback,
				owner,
				reset_drive_input_callback
			)
		elif _method_accepts_argument_count(match_flow_driver, "update_scoreboard", 5):
			match_flow_driver.update_scoreboard(
				registry,
				delta,
				reset_game_callback,
				reset_ball_callback,
				owner
			)
		else:
			match_flow_driver.update_scoreboard(
				registry,
				delta,
				reset_game_callback,
				reset_ball_callback
			)


func handle_scoreboard_update_result(update_result: int, owner: Object, registry: Object) -> void:
	var match_flow_driver: Object = _get_match_flow_driver(registry)
	if match_flow_driver == null or not match_flow_driver.has_method("apply_scoreboard_update_result"):
		return
	var reset_game_callback := Callable(self, "_reset_game").bind(owner, registry)
	var reset_ball_callback := Callable(self, "_reset_ball").bind(owner, registry)
	var reset_drive_input_callback := Callable(self, "_reset_drive_input_frames").bind(registry)
	if _method_accepts_argument_count(match_flow_driver, "apply_scoreboard_update_result", 6):
		match_flow_driver.apply_scoreboard_update_result(
			update_result,
			registry,
			owner,
			reset_game_callback,
			reset_ball_callback,
			reset_drive_input_callback
		)
	elif _method_accepts_argument_count(match_flow_driver, "apply_scoreboard_update_result", 5):
		match_flow_driver.apply_scoreboard_update_result(
			update_result,
			registry,
			owner,
			reset_game_callback,
			reset_ball_callback
		)
	else:
		match_flow_driver.apply_scoreboard_update_result(
			update_result,
			registry,
			reset_game_callback,
			reset_ball_callback
		)


func reset_after_stage_clear_result(owner: Object, registry: Object) -> void:
	_reset_game(owner, registry)


func is_stage_transition_loading_active() -> bool:
	return _stage_transition_loading_active


func update_stage_transition_loading(delta: float, owner: Object, registry: Object) -> void:
	if not _stage_transition_loading_active:
		return
	if not _stage_transition_loading_drawn_once:
		_queue_redraw(owner)
		return
	var safe_delta: float = max(0.0, delta)
	if _stage_transition_loading_final_reveal_active:
		_stage_transition_loading_final_reveal_elapsed_sec += safe_delta
		if _stage_transition_loading_final_reveal_elapsed_sec >= STAGE_TRANSITION_LOADING_FINAL_REVEAL_SECONDS:
			var finish_perf_logger: Object = _get_instance(registry, "battle_perf_logger")
			var finish_start: int = _perf_begin(finish_perf_logger)
			_finish_stage_transition_loading(owner, registry)
			_perf_end(finish_perf_logger, "process.frame.stage_transition_loading.finish", finish_start)
			return
		_queue_redraw(owner)
		return

	_stage_transition_loading_elapsed_sec += safe_delta
	if not _stage_transition_loading_work_done:
		var work_perf_logger: Object = _get_instance(registry, "battle_perf_logger")
		var work_step: int = _stage_transition_loading_work_step
		var work_start: int = _perf_begin(work_perf_logger)
		_stage_transition_loading_work_done = _run_stage_transition_loading_work_step(
			owner,
			registry,
			_stage_transition_loading_next_stage
		)
		_perf_end(
			work_perf_logger,
			"process.frame.stage_transition_loading.step.%d" % work_step,
			work_start
		)
		_queue_redraw(owner)
		return
	if _stage_transition_loading_elapsed_sec >= STAGE_TRANSITION_LOADING_MIN_SECONDS:
		_stage_transition_loading_final_reveal_active = true
		_stage_transition_loading_final_reveal_elapsed_sec = 0.0
		_queue_redraw(owner)
		return
	_queue_redraw(owner)


func draw_stage_transition_loading(
	canvas: CanvasItem,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	view_size: Vector2
) -> bool:
	if not _stage_transition_loading_active:
		return false
	var renderer: Object = _get_instance(registry, "battle_loading_screen_renderer")
	if renderer != null and renderer.has_method("draw"):
		renderer.draw(
			canvas,
			owner,
			module_getter,
			view_size,
			_build_stage_transition_loading_context()
		)
	else:
		_draw_stage_transition_loading_fallback(canvas, view_size)
	_stage_transition_loading_drawn_once = true
	return true


func _reset_game(owner: Object, registry: Object) -> void:
	if _stage_transition_loading_active:
		return
	if _try_advance_demo_stage(owner, registry):
		return
	_reset_current_match(owner, registry)


func _reset_current_match(owner: Object, registry: Object) -> void:
	var match_flow_driver: Object = _get_match_flow_driver(registry)
	if match_flow_driver != null and match_flow_driver.has_method("reset_game"):
		match_flow_driver.reset_game(
			owner,
			registry,
			Callable(self, "_reset_drive_input_frames").bind(registry),
			Callable(self, "_reset_ball").bind(owner, registry)
		)


func _reset_match_for_stage_transition(owner: Object, registry: Object) -> void:
	var resume_gauntlet: bool = not _tower_transition_encounter.get("resume_gauntlet_plan", {}).is_empty()
	var combat_resume := _has_combat_checkpoint_restore(registry)
	if not resume_gauntlet and not combat_resume:
		_prepare_guardian_for_stage_transition(registry)
	var match_flow_driver: Object = _get_match_flow_driver(registry)
	if match_flow_driver == null:
		return
	var reset_drive_input_callback := Callable(self, "_reset_drive_input_frames").bind(registry)
	var reset_ball_callback := Callable(self, "_reset_ball").bind(owner, registry)
	if resume_gauntlet or combat_resume:
		# A restored intra-node opponent is not a newly cleared floor. Reuse the
		# existing match-only reset: no mythic stage advance or recovery callback.
		match_flow_driver.reset_for_continue(owner, registry, reset_drive_input_callback, reset_ball_callback)
		_begin_tower_guest_guardian(owner, registry)
		return
	var reset_applied := false
	if match_flow_driver.has_method("reset_for_stage_transition"):
		match_flow_driver.reset_for_stage_transition(
			owner,
			registry,
			reset_drive_input_callback,
			reset_ball_callback
		)
		reset_applied = true
	elif match_flow_driver.has_method("reset_game"):
		match_flow_driver.reset_game(
			owner,
			registry,
			reset_drive_input_callback,
			reset_ball_callback
		)
		reset_applied = true
	if reset_applied:
		_consume_pending_tower_full_gauge(owner, registry)
		_begin_tower_guest_guardian(owner, registry)


func _begin_tower_guest_guardian(owner: Object, registry: Object) -> void:
	var flow: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if flow != null and flow.has_method("begin_guest_guardian_battle"):
		flow.begin_guest_guardian_battle(owner, registry)


func _consume_pending_tower_full_gauge(owner: Object, registry: Object) -> void:
	var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("consume_next_battle_full_gauge"):
		return
	flow_owner.call("consume_next_battle_full_gauge", owner, registry)


func _prepare_guardian_for_stage_transition(registry: Object) -> void:
	var runtime: Object = _get_instance(registry, "lingpet_egg_runtime")
	if runtime == null:
		return
	# A real stage advance rearms stage-scoped Guardian drops, but the run-owned
	# duration pool and its exhaustion/resummon rail carry into the next battle.
	if runtime.has_method("prepare_guardian_duration_for_stage_transition"):
		runtime.prepare_guardian_duration_for_stage_transition()


func _try_advance_demo_stage(owner: Object, registry: Object) -> bool:
	var next_stage := _get_demo_next_stage(owner, registry)
	if next_stage <= 0:
		return false
	_begin_stage_transition_loading(owner, registry, next_stage)
	return true


func begin_tower_boss_transition(owner: Object, registry: Object, encounter: Dictionary, resume_gauntlet_plan: Dictionary = {}) -> bool:
	if owner == null or _stage_transition_loading_active:
		return false
	var stage_id := int(encounter.get("stage", 0))
	if stage_id < 1 or stage_id >= DEMO_STAGE_SEQUENCE_END + 1:
		return false
	var normalized := encounter.duplicate(true)
	if not resume_gauntlet_plan.is_empty():
		if str(resume_gauntlet_plan.get("reset_scope", "")) != "tower_node_match": return false
		normalized["resume_gauntlet_plan"] = resume_gauntlet_plan.duplicate(true)
	normalized["stage"] = stage_id
	_tower_transition_encounter = normalized
	var checkpoint_tower: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if checkpoint_tower != null:
		var gate: RefCounted = checkpoint_tower.get("combat_checkpoint_gate")
		if gate != null: gate.begin_entry(normalized)
	_apply_tower_encounter_identity(owner, normalized)
	_invalidate_stage_runtime_resources(registry)
	_begin_stage_transition_loading(owner, registry, stage_id)
	return true


func _get_demo_next_stage(owner: Object, registry: Object) -> int:
	if owner == null:
		return 0
	var current_stage: int = int(_get_owner_value(owner, "current_stage", 1))
	if current_stage < 1 or current_stage >= DEMO_STAGE_SEQUENCE_END:
		return 0
	if _get_scoreboard_last_scoring_side(registry) != "player":
		return 0
	return current_stage + 1


func _begin_stage_transition_loading(owner: Object, registry: Object, next_stage: int) -> void:
	_stage_transition_loading_active = true
	_set_top_mini_scoreboard_visible(owner, registry, false)
	_stage_transition_loading_next_stage = next_stage
	_stage_transition_loading_elapsed_sec = 0.0
	_stage_transition_loading_final_reveal_elapsed_sec = 0.0
	_stage_transition_loading_work_done = false
	_stage_transition_loading_drawn_once = false
	_stage_transition_loading_final_reveal_active = false
	_stage_transition_loading_work_step = 0
	_stage_transition_round_dep_prewarm_keys.clear()
	_stage_transition_round_dep_prewarm_index = 0
	if owner != null:
		owner.set("current_stage", next_stage)
		PlayfieldWidthPolicy.apply_stage_entry(owner)
	_clear_owner_weather(owner)
	_clear_weather_runtime_state_for_stage_transition(registry)
	_sync_selection_stage(owner, next_stage)
	var resources: Object = _get_instance(registry, "battle_resources")
	if resources != null and resources.has_method("reset_transition_texture_prewarm"):
		resources.reset_transition_texture_prewarm()
	_request_stage_transition_round_dep_scripts(owner, registry, next_stage)
	_prewarm_stage_transition_loading_assets(registry)
	_queue_redraw(owner)


func _apply_demo_stage_transition(owner: Object, registry: Object, next_stage: int) -> void:
	owner.set("current_stage", next_stage)
	PlayfieldWidthPolicy.apply_stage_entry(owner)
	_clear_owner_weather(owner)
	_clear_weather_runtime_state_for_stage_transition(registry)
	_sync_selection_stage(owner, next_stage)
	_configure_ball_physics(owner, registry, next_stage)
	_reset_match_for_stage_transition(owner, registry)
	_prepare_stage_start(owner, registry, next_stage)
	_reload_battle_textures(owner, registry, next_stage)
	_restart_stage_audio(registry, next_stage)
	_queue_redraw(owner)


func _run_stage_transition_loading_work_step(owner: Object, registry: Object, next_stage: int) -> bool:
	owner.set("current_stage", next_stage)
	PlayfieldWidthPolicy.apply_stage_entry(owner)
	_clear_owner_weather(owner)
	_clear_weather_runtime_state_for_stage_transition(registry)
	_sync_selection_stage(owner, next_stage)
	match _stage_transition_loading_work_step:
		0:
			_configure_ball_physics(owner, registry, next_stage)
		1:
			if not _prewarm_stage_transition_round_deps(owner, registry, next_stage):
				return false
		2:
			_reset_match_for_stage_transition(owner, registry)
			_sync_stage_boss_variant_states(owner, registry)
			if not _tower_transition_encounter.is_empty():
				var tower: Object = _get_instance(registry, "tower_ascent_flow_owner")
				if tower != null and tower.has_method("configure_ember_battle"):
					tower.configure_ember_battle(registry, owner)
		3:
			_prepare_stage_start(owner, registry, next_stage)
		4:
			if not _reload_battle_textures(owner, registry, next_stage):
				return false
		5:
			if not _prewarm_stage_transition_runtime_resources(owner, registry):
				return false
			if not _tower_transition_encounter.is_empty():
				var checkpoint_tower: Object = _get_instance(registry, "tower_ascent_flow_owner")
				if checkpoint_tower != null:
					var checkpoint_gate: RefCounted = checkpoint_tower.get("combat_checkpoint_gate")
					if checkpoint_gate != null:
						checkpoint_gate.prepare_owners(owner, registry)
						CombatSaveOverlay.prepare(owner, checkpoint_gate, registry)
		6:
			if not _prewarm_stage_clear_result_transition_resources(owner, registry):
				return false
		7:
			_stop_stage_gameplay_audio(registry)
		8:
			_stop_stage_bgm(registry)
		9:
			_prime_stage_bgm(registry, next_stage)
		10:
			# 스테이지 7은 전환 직후 프리배틀 영상이 오디오를 대체하므로 여기서
			# BGM을 선재생하지 않는다(선재생→영상 시작 시 단절→영상음→재시작
			# 왕복 방지). 영상 종료(또는 로드 실패 degradation) 후 랜딩
			# lifecycle의 start_battle_bgm이 1회 시작한다 — BGM 래치는
			# _replay_ball_spawn_intro_for_stage_transition에서 해제된다.
			if next_stage != 7:
				_play_stage_bgm(registry, next_stage)
		_:
			return true
	_stage_transition_loading_work_step += 1
	return _stage_transition_loading_work_step >= STAGE_TRANSITION_WORK_STEP_DONE


func _finish_stage_transition_loading(owner: Object, registry: Object) -> void:
	var checkpoint_tower: Object = _get_instance(registry, "tower_ascent_flow_owner")
	var checkpoint_gate: RefCounted = checkpoint_tower.get("combat_checkpoint_gate") if checkpoint_tower != null else null
	var combat_resume: bool = checkpoint_gate != null and checkpoint_gate.has_restore()
	if combat_resume and not checkpoint_gate.finish_restore(checkpoint_tower, owner, registry):
		# Keep the loading/input barrier closed. Partial owner restoration never
		# becomes a new playable battle or a fresh-run fallback.
		return
	var loading_renderer: Object = _get_instance(registry, "battle_loading_screen_renderer")
	if loading_renderer != null and loading_renderer.has_method("hide_loading"):
		loading_renderer.hide_loading()
	if loading_renderer != null and loading_renderer.has_method("release_stained_glass_hosts"):
		loading_renderer.release_stained_glass_hosts(owner)
	_stage_transition_loading_active = false
	_stage_transition_loading_next_stage = 0
	_stage_transition_loading_elapsed_sec = 0.0
	_stage_transition_loading_final_reveal_elapsed_sec = 0.0
	_stage_transition_loading_work_done = false
	_stage_transition_loading_drawn_once = false
	_stage_transition_loading_final_reveal_active = false
	_stage_transition_loading_work_step = 0
	_stage_transition_round_dep_prewarm_keys.clear()
	_stage_transition_round_dep_prewarm_index = 0
	_tower_transition_encounter.clear()
	_set_top_mini_scoreboard_visible(owner, registry, true)
	if not combat_resume:
		_replay_ball_spawn_intro_for_stage_transition(owner, registry)
	else:
		var intro_flow: Object = _get_instance(registry, "battle_scene_flow_controller")
		if intro_flow != null:
			intro_flow.set("_stage_landing_intro_started", true)
			intro_flow.set("_ball_spawn_intro_started", true)
			intro_flow.set("_battle_bgm_started", true)
		_play_stage_bgm(registry, int(owner.get("current_stage")))
	_queue_redraw(owner)


func _set_top_mini_scoreboard_visible(owner: Object, registry: Object, is_visible: bool) -> void:
	var scoreboard_renderer: Object = _get_instance(registry, "scoreboard_renderer")
	if scoreboard_renderer != null and scoreboard_renderer.has_method("set_top_mini_visible"):
		scoreboard_renderer.set_top_mini_visible(owner, is_visible)


func _replay_ball_spawn_intro_for_stage_transition(owner: Object, registry: Object) -> void:
	var flow: Object = _get_instance(registry, "battle_scene_flow_controller")
	if flow == null:
		return
	var stage_id: int = int(owner.get("current_stage")) if owner != null else 0
	if stage_id == 7:
		# 스테이지 6→7 전환은 볼 스폰만 재생하면 아카무 인트로 영상이 통째로
		# 건너뛰어진다 — 프리배틀 엔트리를 재무장하고 전체 인트로 체인을
		# 다시 시작한다. 전환 워크스텝 9는 스테이지 7에서 BGM을 틀지 않고
		# 유예하므로(선재생→단절 왕복 방지), 여기서 BGM 래치를 풀어 영상
		# 종료(또는 로드 실패 degradation) 후 랜딩 lifecycle이 정확히 1회
		# 시작하게 한다.
		var presentation: Object = _get_instance(registry, "stage7_akamu_prebattle_presentation")
		if presentation != null and presentation.has_method("reset_for_stage_entry"):
			presentation.reset_for_stage_entry(stage_id)
		flow.set("_stage_landing_intro_started", false)
		flow.set("_ball_spawn_intro_started", false)
		flow.set("_battle_bgm_started", false)
		if flow.has_method("begin_stage_landing_intro"):
			flow.begin_stage_landing_intro(
				owner,
				registry,
				Callable(registry, "get_instance"),
				Callable(registry, "get_cached_instance")
			)
			return
	flow.set("_ball_spawn_intro_started", false)
	if not flow.has_method("begin_ball_spawn_intro"):
		return
	flow.begin_ball_spawn_intro(owner, registry, Callable(registry, "get_instance"))


func _build_stage_transition_loading_context() -> Dictionary:
	return {
		"battle_initialized": true,
		"stage_landing_intro_started": false,
		"loading_progress": _get_stage_transition_loading_progress(),
		"loading_title": LanguageSettings.translate_text("스테이지 전환 중"),
		"loading_subtitle": LanguageSettings.format_stage_transition_subtitle(_stage_transition_loading_next_stage),
		"loading_status": LanguageSettings.format_stage_transition_status(_stage_transition_loading_next_stage),
	}


func _get_stage_transition_loading_progress() -> float:
	if not _stage_transition_loading_drawn_once:
		return STAGE_TRANSITION_LOADING_START_PROGRESS
	if _stage_transition_loading_final_reveal_active:
		return 1.0
	var duration: float = max(0.001, STAGE_TRANSITION_LOADING_MIN_SECONDS)
	var elapsed_ratio: float = clampf(_stage_transition_loading_elapsed_sec / duration, 0.0, 1.0)
	var eased := elapsed_ratio * elapsed_ratio * (3.0 - 2.0 * elapsed_ratio)
	return lerpf(STAGE_TRANSITION_LOADING_START_PROGRESS, STAGE_TRANSITION_LOADING_PRE_COMPLETE_PROGRESS, eased)


func _draw_stage_transition_loading_fallback(canvas: CanvasItem, view_size: Vector2) -> void:
	if canvas == null:
		return
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color.BLACK)


func _get_scoreboard_last_scoring_side(registry: Object) -> String:
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	if scoreboard_state != null and scoreboard_state.has_method("get_last_scoring_side"):
		return str(scoreboard_state.get_last_scoring_side())
	return ""


func _clear_owner_weather(owner: Object) -> void:
	if owner == null:
		return
	owner.set("weather_type", "")
	owner.set("weather_event_active", false)
	owner.set("weather_event_context", {})


func _clear_weather_runtime_state_for_stage_transition(registry: Object) -> void:
	var weather_state: Object = _get_instance(registry, "weather_event_state")
	if weather_state == null:
		return
	if weather_state.has_method("reset"):
		weather_state.reset()


func _sync_selection_stage(owner: Object, stage_id: int) -> void:
	if owner == null or not owner.has_method("get_node_or_null"):
		return
	var selection_state: Node = owner.get_node_or_null("/root/GameSelectionState")
	if selection_state != null and selection_state.has_method("set_stage"):
		if not _tower_transition_encounter.is_empty():
			selection_state.set_stage(
				stage_id,
				str(_tower_transition_encounter.get("variant", "dalji")) if stage_id == 1 else "dalji",
				stage_id == 1,
				str(_tower_transition_encounter.get("variant", ""))
			)
		else:
			selection_state.set_stage(stage_id)


# F5 디버그 피커 같은 자연 전환 밖의 직접 진입도 같은 정체성 매핑(스테이지·변형 정규화·
# 카탈로그 boss_paddle_scale 기반 보스 패들 폭/히트박스)을 밟아야 이전 보스의 충돌
# 크기가 새 보스에 남지 않는다.
func apply_tower_encounter_identity(owner: Object, encounter: Dictionary) -> void:
	_apply_tower_encounter_identity(owner, encounter)


func _apply_tower_encounter_identity(owner: Object, encounter: Dictionary) -> void:
	var stage_id := int(encounter.get("stage", 1))
	var requested_variant := str(encounter.get("variant", ""))
	var stage_variant := StageBossVariantCatalog.normalize_variant(stage_id, requested_variant)
	var stage1_variant := stage_variant if stage_id == 1 else "dalji"
	var entry := StageBossVariantCatalog.get_entry(stage_id, stage_variant)
	var paddle_scale := maxf(0.1, float(entry.get("boss_paddle_scale", 1.0)))
	owner.set("current_stage", stage_id)
	PlayfieldWidthPolicy.apply_stage_entry(owner)
	owner.set("stage1_boss_variant", stage1_variant)
	owner.set("stage_boss_variant", stage_variant)
	owner.set("boss_paddle_width", 100.0 * paddle_scale)
	owner.set("boss_hitbox_height", 40.0 * paddle_scale)
	# 분노 노드 여부는 노드 encounter 가 싣는다. 키가 없는 진입(F5 피커, 이벤트 전투,
	# 관문 재개)은 일반 전투로 되돌린다. 이전 분노 전투의 플래그가 다음 노드로 새면 안 된다.
	owner.set("enraged_boss_active", bool(encounter.get("enraged", false)))


# 스테이지 2/3 변형 보스 스킬 상태는 `update()` 안에서만 오너의
# `stage_boss_variant` 를 읽어 `active_variant` 를 고른다. 공 생성 인트로
# 동안은 update 가 돌지 않으므로, 전환 리셋 직후 여기서 한 번 동기화하지
# 않으면 이전 노드의 변형(예: 아라크네)이 인트로 내내 draw/HUD/AI 컨텍스트에
# 남아 이전 보스가 그려진다.
func _sync_stage_boss_variant_states(owner: Object, registry: Object) -> void:
	var context := {
		"current_stage": int(_get_owner_value(owner, "current_stage", 1)),
		"stage_boss_variant": str(_get_owner_value(owner, "stage_boss_variant", "")),
	}
	for key in ["stage2_boss_skill_state", "stage3_boss_skill_state"]:
		var state: Object = _get_instance(registry, key)
		if state != null and state.has_method("sync_variant_for_stage_entry"):
			state.sync_variant_for_stage_entry(context)


func _configure_ball_physics(owner: Object, registry: Object, stage_id: int) -> void:
	var ball_physics: Object = _get_instance(registry, "ball_physics")
	if ball_physics == null or not ball_physics.has_method("configure_context"):
		return
	ball_physics.configure_context(
		stage_id,
		str(_get_owner_value(owner, "ai_mode", "champion")),
		bool(_get_owner_value(owner, "arena_mode_enabled", false)),
		str(_get_owner_value(owner, "weather_type", ""))
	)


func _prepare_stage_start(owner: Object, registry: Object, stage_id: int) -> void:
	var commando_weapon_controller: Object = _get_instance(registry, "commando_weapon_controller")
	if not _has_combat_checkpoint_restore(registry) and commando_weapon_controller != null and commando_weapon_controller.has_method("prepare_stage_start"):
		commando_weapon_controller.prepare_stage_start(stage_id, true)
	var result_screen: Object = _get_instance(registry, "stage_clear_result_screen")
	if result_screen != null and result_screen.has_method("prepare_stage_start"):
		result_screen.prepare_stage_start(owner, registry, stage_id)


func _has_combat_checkpoint_restore(registry: Object) -> bool:
	if registry == null or not registry.has_method("get_cached_instance"): return false
	var tower: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	var gate: RefCounted = tower.get("combat_checkpoint_gate") if tower != null else null
	return gate != null and bool(gate.has_restore())


func _reload_battle_textures(owner: Object, registry: Object, stage_id: int) -> bool:
	var resources: Object = _get_instance(registry, "battle_resources")
	if resources == null:
		return true
	var context := {
		"selected_character_type": str(_get_owner_value(owner, "selected_character_type", "smasher")),
		"current_stage": stage_id,
		"stage1_boss_variant": str(_get_owner_value(owner, "stage1_boss_variant", "dalji")),
		"include_result_sheets": true,
		"include_all_characters": false,
		"include_all_stages": false,
	}
	# A tower transition already knows the next battle's encounter. Name it, or battle_resources
	# reuses the last entry's marker: an ordinary Pododaejang marker would then leave a following
	# Sanjeok event fight without its sheets, and ordinary node battles would carry its art.
	if not _tower_transition_encounter.is_empty():
		context["event_encounter_known"] = true
		context["event_encounter_id"] = str(_tower_transition_encounter.get("encounter_id", ""))
	var textures: Variant = {}
	if resources.has_method("prewarm_transition_textures_step"):
		if not bool(resources.prewarm_transition_textures_step(context)):
			return false
		if resources.has_method("get_resource_cache"):
			textures = resources.get_resource_cache()
		elif resources.has_method("load_all"):
			textures = resources.load_all(context)
	elif resources.has_method("load_all"):
		textures = resources.load_all(context)
	else:
		return true
	if textures is Dictionary:
		var texture_dict: Dictionary = textures
		owner.set("battle_textures", texture_dict)
		owner.set("smasher_skill_icon_textures", _get_dictionary(texture_dict.get("smasher_skill_icon_textures", {})))
		owner.set("viper_skill_icon_textures", _get_dictionary(texture_dict.get("viper_skill_icon_textures", {})))
		owner.set("commando_skill_icon_textures", _get_dictionary(texture_dict.get("commando_skill_icon_textures", {})))
	return true


func _prewarm_stage_transition_loading_assets(registry: Object) -> void:
	var loading_renderer: Object = _get_instance(registry, "battle_loading_screen_renderer")
	if loading_renderer != null and loading_renderer.has_method("prewarm_stage_assets"):
		loading_renderer.prewarm_stage_assets(_stage_transition_loading_next_stage)
	elif loading_renderer != null and loading_renderer.has_method("prewarm_assets"):
		loading_renderer.prewarm_assets()


func _prewarm_stage_transition_round_deps(
	owner: Object,
	registry: Object,
	next_stage: int
) -> bool:
	if registry == null or not registry.has_method("get_instance"):
		return true
	if _stage_transition_round_dep_prewarm_keys.is_empty() and _stage_transition_round_dep_prewarm_index <= 0:
		_stage_transition_round_dep_prewarm_keys = BallDependencyContext.get_stage_round_dep_keys(
			next_stage,
			_stage1_boss_variant_for_stage(owner, next_stage)
		)
	if _stage_transition_round_dep_prewarm_index >= _stage_transition_round_dep_prewarm_keys.size():
		return true

	var module_key: String = _stage_transition_round_dep_prewarm_keys[_stage_transition_round_dep_prewarm_index]
	if registry.has_method("request_threaded_script"):
		registry.request_threaded_script(module_key)
	if registry.has_method("is_threaded_script_ready") and not bool(registry.is_threaded_script_ready(module_key)):
		return false
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var sample_start := _perf_begin(perf_logger)
	registry.get_instance(module_key)
	_perf_end(
		perf_logger,
		"process.frame.stage_transition_loading.step.1.round_dep.%s" % module_key,
		sample_start
	)
	_stage_transition_round_dep_prewarm_index += 1
	return _stage_transition_round_dep_prewarm_index >= _stage_transition_round_dep_prewarm_keys.size()


func _request_stage_transition_round_dep_scripts(
	owner: Object,
	registry: Object,
	next_stage: int
) -> void:
	if registry == null or not registry.has_method("request_threaded_script"):
		return
	for module_key in BallDependencyContext.get_stage_round_dep_keys(
		next_stage,
		_stage1_boss_variant_for_stage(owner, next_stage)
	):
		registry.request_threaded_script(str(module_key))


func _stage1_boss_variant_for_stage(owner: Object, stage_id: int) -> String:
	if stage_id != 1:
		return "dalji"
	return str(_get_owner_value(owner, "stage1_boss_variant", "dalji"))


func _prewarm_stage_transition_runtime_resources(owner: Object, registry: Object) -> bool:
	var prewarm_controller: Object = _get_instance(registry, "battle_boot_resource_prewarm_controller")
	if prewarm_controller == null:
		return true
	if registry == null or not registry.has_method("get_instance"):
		return true
	if prewarm_controller.has_method("prewarm_stage_runtime_resources_step"):
		return bool(prewarm_controller.prewarm_stage_runtime_resources_step(owner, Callable(registry, "get_instance")))
	if not prewarm_controller.has_method("prewarm_stage_runtime_resources"):
		return true
	prewarm_controller.prewarm_stage_runtime_resources(owner, Callable(registry, "get_instance"))
	return true


func _invalidate_stage_runtime_resources(registry: Object) -> void:
	var prewarm_controller: Object = _get_instance(registry, "battle_boot_resource_prewarm_controller")
	if prewarm_controller != null and prewarm_controller.has_method("invalidate_stage_runtime_resources"):
		prewarm_controller.invalidate_stage_runtime_resources()


func _prewarm_stage_clear_result_transition_resources(owner: Object, registry: Object) -> bool:
	var prewarm_controller: Object = _get_instance(registry, "battle_boot_resource_prewarm_controller")
	if prewarm_controller == null:
		return true
	if registry == null or not registry.has_method("get_instance"):
		return true
	if prewarm_controller.has_method("prewarm_stage_clear_result_resources_step"):
		return bool(prewarm_controller.prewarm_stage_clear_result_resources_step(Callable(registry, "get_instance"), owner))
	if not prewarm_controller.has_method("prewarm_stage_clear_result_resources"):
		return true
	prewarm_controller.prewarm_stage_clear_result_resources(Callable(registry, "get_instance"), owner)
	return true


func _restart_stage_audio(registry: Object, stage_id: int) -> void:
	_stop_stage_gameplay_audio(registry)
	_stop_stage_bgm(registry)
	_prime_stage_bgm(registry, stage_id)
	_play_stage_bgm(registry, stage_id)


func _stop_stage_gameplay_audio(registry: Object) -> void:
	var audio: Object = _get_instance(registry, "game_audio")
	if audio == null:
		return
	GameplayLoopAudioCleanup.stop_all(audio)


func _stop_stage_bgm(registry: Object) -> void:
	var audio: Object = _get_instance(registry, "game_audio")
	if audio == null:
		return
	if audio.has_method("stop_bgm"):
		audio.stop_bgm()


func _prime_stage_bgm(registry: Object, stage_id: int) -> void:
	var audio: Object = _get_instance(registry, "game_audio")
	if audio == null:
		return
	if audio.has_method("prime_stage_bgm"):
		audio.prime_stage_bgm(stage_id)


func _play_stage_bgm(registry: Object, stage_id: int) -> void:
	var audio: Object = _get_instance(registry, "game_audio")
	if audio == null:
		return
	if audio.has_method("play_stage_bgm"):
		audio.play_stage_bgm(stage_id)


# Score / scoreboard-result / match-reset events reach this helper from
# physics ticks; see battle_scene_shell.request_battle_redraw.
func _queue_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
		return
	if owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _reset_drive_input_frames(registry: Object) -> void:
	var ball_driver: Object = _get_instance(registry, "battle_scene_ball_update_driver")
	if ball_driver != null:
		ball_driver.reset_drive_input_frames(registry)


func _reset_ball(owner: Object, registry: Object) -> void:
	# Accepted scores, serve starts, true round restarts, and score-cancel holds
	# all converge here. Reset every registered detached battle FX target before
	# the new ball (and potentially a new weather roll) starts, while retaining
	# warmed runtime nodes for reuse on this battle canvas.
	BattleDetachedFxHostRegistry.tear_down_from_canvas(owner, false)
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var ball_driver: Object = _get_instance(registry, "battle_scene_ball_update_driver")
	if ball_driver != null:
		var ball_start: int = _perf_begin(perf_logger)
		ball_driver.reset_ball(owner, registry)
		_perf_end(perf_logger, "physics.reset_ball.ball_driver", ball_start)
	# 융합 점수손실 부산물(정전기장/절처봉생)은 볼 리셋(구 라운드
	# 상태 정리) 뒤에 정확히 1회 적용된다 — reset_ball 이전에 적용하면
	# status_effect_state.reset_round()가 새로 깐 슬로우를 지운다.
	var fusion_start: int = _perf_begin(perf_logger)
	_apply_pending_perk_fusion_round_start(registry)
	_perf_end(perf_logger, "physics.reset_ball.perk_fusion_round_start", fusion_start)
	var health_start: int = _perf_begin(perf_logger)
	_reset_boss_round_health(owner, registry)
	_perf_end(perf_logger, "physics.reset_ball.boss_health", health_start)
	var mythic_start: int = _perf_begin(perf_logger)
	_notify_mythic_round_start(owner, registry)
	_perf_end(perf_logger, "physics.reset_ball.mythic_round_start", mythic_start)
	var weather_driver: Object = _get_instance(registry, "battle_scene_weather_update_driver")
	if weather_driver != null and weather_driver.has_method("on_round_start"):
		var weather_start: int = _perf_begin(perf_logger)
		weather_driver.on_round_start(owner, registry)
		_perf_end(perf_logger, "physics.reset_ball.weather_round_start", weather_start)


# 융합 점수손실 부산물의 새 라운드 적용(정확히 1회 — pending은 소비형):
# 정전기장=보스 slow 채널(60fps 프레임 환산, 공용 WEAK 배수),
# 절처봉생=대시 토큰 전량 리필+HUD 오브 동기.
func _apply_pending_perk_fusion_round_start(registry: Object) -> void:
	var runtime_perk_state: Object = _get_instance(registry, "runtime_perk_state")
	if runtime_perk_state == null or not runtime_perk_state.has_method("consume_pending_perk_fusion_point_loss_effects"):
		return
	var pending: Dictionary = runtime_perk_state.consume_pending_perk_fusion_point_loss_effects()
	if pending.is_empty():
		return
	var static_field: Dictionary = pending.get("static_field", {}) as Dictionary
	if not static_field.is_empty():
		var status_state: Object = _get_instance(registry, "status_effect_state")
		if status_state != null and status_state.has_method("apply_status"):
			status_state.apply_status(
				"boss",
				"slow",
				maxf(0.0, float(static_field.get("duration_sec", 0.0))) * 60.0,
				{
					"multiplier": float(static_field.get("boss_slow_multiplier", 1.0)),
					# `waiting_for_serve` is the production serve-time owner. The field
					# counts down only as a serve-wait effect and is removed on the first
					# update after that state closes, before live-rally boss AI reads it.
					"clear_when_serve_ends": true,
				},
				"perk_fusion_static_field"
			)
			var game_audio: Object = _get_instance(registry, "game_audio")
			if game_audio != null and game_audio.has_method("play_mini_spark"):
				game_audio.play_mini_spark()
	if bool(pending.get("restore_dash_tokens", false)):
		var dash_state: Object = _get_instance(registry, "smasher_dash_state")
		if dash_state != null and dash_state.has_method("refill_tokens"):
			dash_state.refill_tokens()
			var orb_hud_state: Object = _get_instance(registry, "orb_hud_state")
			if orb_hud_state != null and orb_hud_state.has_method("reset_dash_tokens") and dash_state.has_method("get_snapshot"):
				orb_hud_state.reset_dash_tokens(int((dash_state.get_snapshot() as Dictionary).get("tokens", 0)))


func _notify_mythic_round_start(owner: Object, registry: Object) -> void:
	var mythic_item_runtime: Object = _get_instance(registry, "mythic_item_runtime")
	if mythic_item_runtime != null and mythic_item_runtime.has_method("on_round_start"):
		mythic_item_runtime.on_round_start(owner, registry)


func _restore_pending_active_item_throw(owner: Object, registry: Object) -> void:
	var item_driver: Object = _get_instance(registry, "battle_scene_item_update_driver")
	if item_driver != null and item_driver.has_method("restore_pending_throw_item_on_round_end"):
		item_driver.restore_pending_throw_item_on_round_end(owner, registry)


func _get_match_flow_driver(registry: Object) -> Object:
	return _get_instance(registry, "battle_scene_match_flow_driver")


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


func _get_cached_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance(key)
	if value is Object and is_instance_valid(value):
		return value as Object
	return null


func _method_accepts_argument_count(target: Object, method_name: String, argument_count: int) -> bool:
	if target == null:
		return false
	for method_value in target.get_method_list():
		var method_info: Dictionary = method_value if method_value is Dictionary else {}
		if str(method_info.get("name", "")) != method_name:
			continue
		var args: Array = method_info.get("args", [])
		return args.size() >= argument_count
	return false


func _reset_boss_round_health(owner: Object, registry: Object) -> void:
	var flow: Object = _get_instance(registry, "battle_scene_boss_health_flow")
	if flow == null or not flow.has_method("reset_round_health"):
		flow = _fallback_boss_health_flow
	flow.reset_round_health(owner)


func _get_owner_value(owner: Object, key: String, fallback: Variant) -> Variant:
	return BattleSceneOwnerReader.get_value(owner, key, fallback)


func _get_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
