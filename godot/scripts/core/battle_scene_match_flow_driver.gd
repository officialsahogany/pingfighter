extends RefCounted

const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const BattleDefeatFlowResolver := preload("res://scripts/core/battle_defeat_flow_resolver.gd")
const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const BattleSceneMatchResetResultApplier := preload("res://scripts/core/battle_scene_match_reset_result_applier.gd")
const BattleDetachedFxHostRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const StageClearResultRuntimeContextData := preload(
	"res://scripts/core/stage_clear_result_runtime_context_data.gd"
)
const TowerAscentBossRegistry := preload(
	"res://scripts/tower_ascent/tower_ascent_boss_registry.gd"
)
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")

const BATTERY_PERK_ID := "battery"
const BATTERY_STAGE_TRANSITION_EVENT_KIND := "stage_gauge_preserved"
const TOWER_MAP_DETACHED_FX_CLEANUP_REVERSE_FIXTURE_ENV := (
	"Z2R_DISABLE_TOWER_MAP_DETACHED_FX_CLEANUP_FIXTURE"
)
const STAGE4_CLEAR_FX_CLEANUP_REVERSE_FIXTURE_ENV := (
	"STAGE4_PONK_DISABLE_CLEAR_FX_CLEANUP_FIXTURE"
)

var _fallback_scene_config: Object = BattleSceneConfig.new()
var _fallback_reset_result_applier: Object = BattleSceneMatchResetResultApplier.new()
var _defeat_flow_resolver: Object = BattleDefeatFlowResolver.new()
var _trace_restart_lookups := OS.get_environment("STUTTER_F5_RESTART_LOOKUPS") == "1"
var _restart_all_deps_fixture := OS.get_environment("STUTTER_F5_RESTART_ALL_DEPS") == "1"


# Diagnostic only: preserve cache-peek semantics so tracing cannot instantiate
# the foreign stage modules that the production all-stage reset deliberately skips.
class RestartLookupRegistry:
	extends RefCounted
	var registry: Object
	var perf_logger: Object

	func _init(source: Object, logger: Object) -> void:
		registry = source
		perf_logger = logger

	func get_cached_instance(key: String) -> Object:
		return registry.get_cached_instance(key) if registry.has_method("get_cached_instance") else null

	func get_instance(key: String) -> Object:
		var cold := get_cached_instance(key) == null
		var started: int = int(perf_logger.begin_sample())
		var instance: Object = registry.get_instance(key)
		perf_logger.finish_sample(
			"physics.round_restart.lookup.%s.%s" % ["cold" if cold else "cached", key],
			started
		)
		return instance


func handle_score_event(
	registry: Object,
	scoring_side: String,
	reset_ball_callback: Callable,
	current_stage: int = 1,
	owner: Object = null
) -> void:
	var controller: Object = _get_instance(registry, "match_flow_controller")
	if controller == null:
		return
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var sample_start: int = _perf_begin(perf_logger)
	var deps: Dictionary = _get_match_flow_deps(
		registry,
		current_stage,
		owner,
		"physics.score_event.match_flow.deps",
		false
	)
	_perf_end(perf_logger, "physics.score_event.match_flow.build_deps", sample_start)
	sample_start = _perf_begin(perf_logger)
	controller.handle_score_event(scoring_side, deps, {
		"reset_ball": reset_ball_callback,
	})
	_perf_end(perf_logger, "physics.score_event.match_flow.controller", sample_start)


func handle_round_restart(registry: Object, reason: String, reset_ball_callback: Callable) -> void:
	var controller: Object = _get_instance(registry, "match_flow_controller")
	if controller == null:
		return
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var sample_start: int = _perf_begin(perf_logger)
	var lookup_registry: Object = registry
	if (
		_trace_restart_lookups and registry.has_method("get_cached_instance")
		and perf_logger != null and _perf_begin(perf_logger) > 0
	):
		lookup_registry = RestartLookupRegistry.new(registry, perf_logger)
	var deps: Dictionary
	if _restart_all_deps_fixture:
		deps = _get_match_flow_deps(
			lookup_registry, 1, null, "physics.round_restart.match_flow.deps"
		)
		deps["registry"] = registry
	else:
		# Round restart consumes only these collaborators. The full match-reset
		# graph also constructs unused character skills and the stage-1 backdrop.
		# All restart owners are stepped by the loading/transition prewarm plan.
		deps = {
			"round_state": _get_instance(lookup_registry, "round_flow_state"),
			"audio": _get_instance(lookup_registry, "game_audio"),
			"match_round_restart_controller": _get_instance(lookup_registry, "match_round_restart_controller"),
		}
	_perf_end(perf_logger, "physics.round_restart.match_flow.build_deps", sample_start)
	sample_start = _perf_begin(perf_logger)
	var callbacks := {"reset_ball": reset_ball_callback}
	var actor_driver: Object = _get_instance(registry, "battle_scene_actor_update_driver")
	if actor_driver != null and actor_driver.has_method("reset_vision_input_state"):
		callbacks["reset_vision_input_state"] = Callable(
			actor_driver,
			"reset_vision_input_state"
		)
	controller.handle_round_restart(reason, deps, callbacks)
	_perf_end(perf_logger, "physics.round_restart.match_flow.controller", sample_start)


func update_scoreboard(
	registry: Object,
	delta: float,
	reset_game_callback: Callable,
	reset_ball_callback: Callable,
	owner: Object = null,
	reset_drive_input_callback: Callable = Callable()
) -> void:
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	if scoreboard_state != null and scoreboard_state.has_method("update_scoreboard"):
		var update_result: int = int(scoreboard_state.update_scoreboard(delta))
		# Legacy direct-update fallback. Live scrolls consume this cue in
		# battle_scene_scoreboard_update_driver's process update instead.
		_play_ember_burn_out_cue(scoreboard_state, registry)
		if update_result == ScoreboardState.UPDATE_NONE:
			return
		_apply_scoreboard_update_result(
			update_result,
			registry,
			owner,
			reset_game_callback,
			reset_ball_callback,
			reset_drive_input_callback
		)
		return

	var controller: Object = _get_instance(registry, "match_flow_controller")
	if controller == null:
		return
	controller.update_scoreboard(
		delta,
		_get_match_flow_deps(registry, int(_get_owner_value(owner, "current_stage", 1)), owner),
		{
			"reset_game": reset_game_callback,
			"reset_ball": reset_ball_callback,
			"resolve_match_defeat": Callable(self, "_resolve_match_defeat").bind(
				registry,
				owner,
				reset_drive_input_callback,
				reset_ball_callback
			),
			"try_start_victory_presentation": Callable(self, "_try_start_victory_presentation").bind(registry, owner, reset_game_callback),
			"show_stage_clear_result": Callable(self, "_show_stage_clear_result").bind(registry, reset_game_callback, owner),
		},
		{
			"update_reset_game": ScoreboardState.UPDATE_RESET_GAME,
			"update_start_serve": ScoreboardState.UPDATE_START_SERVE,
		}
	)


func apply_scoreboard_update_result(
	update_result: int,
	registry: Object,
	owner: Object,
	reset_game_callback: Callable,
	reset_ball_callback: Callable,
	reset_drive_input_callback: Callable = Callable()
) -> void:
	_apply_scoreboard_update_result(
		update_result,
		registry,
		owner,
		reset_game_callback,
		reset_ball_callback,
		reset_drive_input_callback
	)


func _apply_scoreboard_update_result(
	update_result: int,
	registry: Object,
	owner: Object,
	reset_game_callback: Callable,
	reset_ball_callback: Callable,
	reset_drive_input_callback: Callable = Callable()
) -> void:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var total_start: int = _perf_begin(perf_logger)
	if update_result == ScoreboardState.UPDATE_RESET_GAME:
		# 파워로스 진동 럼블(퀘이크 루프)의 종료 엣지 — 진동 창은 최종 스코어보드
		# 와 함께 끝난다(승/패 무관 no-op 안전).
		_stop_victory_power_loss_rumble(registry)
		var defeat_start: int = _perf_begin(perf_logger)
		if _resolve_match_defeat(registry, owner, reset_drive_input_callback, reset_ball_callback):
			_perf_end(perf_logger, "physics.scoreboard_result.resolve_defeat", defeat_start)
			_perf_end(perf_logger, "physics.scoreboard_result.total", total_start)
			return
		_perf_end(perf_logger, "physics.scoreboard_result.resolve_defeat", defeat_start)
		_clear_stage4_ponk_fx_after_victory(registry, owner)
		var victory_presentation_start: int = _perf_begin(perf_logger)
		if _try_start_victory_presentation(registry, owner, reset_game_callback):
			_perf_end(perf_logger, "physics.scoreboard_result.victory_presentation", victory_presentation_start)
			_perf_end(perf_logger, "physics.scoreboard_result.total", total_start)
			return
		_perf_end(perf_logger, "physics.scoreboard_result.victory_presentation", victory_presentation_start)
		if _try_start_tower_ascent_vertical_slice(registry, reset_game_callback, owner):
			_perf_end(perf_logger, "physics.scoreboard_result.total", total_start)
			return
		if TowerAscentFeatureFlags.is_vertical_slice_enabled():
			_finish_tower_victory_flow(reset_game_callback)
			_perf_end(perf_logger, "physics.scoreboard_result.total", total_start)
			return
		var show_result_start: int = _perf_begin(perf_logger)
		if _show_stage_clear_result(registry, reset_game_callback, owner):
			_perf_end(perf_logger, "physics.scoreboard_result.show_stage_clear", show_result_start)
			_perf_end(perf_logger, "physics.scoreboard_result.total", total_start)
			return
		_perf_end(perf_logger, "physics.scoreboard_result.show_stage_clear", show_result_start)
		var reset_game_start: int = _perf_begin(perf_logger)
		_call_callback(reset_game_callback)
		_perf_end(perf_logger, "physics.scoreboard_result.reset_game_callback", reset_game_start)
	elif update_result == ScoreboardState.UPDATE_START_SERVE:
		var current_stage: int = int(_get_owner_value(owner, "current_stage", 1))
		var deps_start: int = _perf_begin(perf_logger)
		var deps: Dictionary = _get_scoreboard_result_deps(registry, current_stage, owner)
		var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
		_perf_end(perf_logger, "physics.scoreboard_result.build_light_deps", deps_start)
		var reset_ball_start: int = _perf_begin(perf_logger)
		_call_callback(reset_ball_callback)
		_perf_end(perf_logger, "physics.scoreboard_result.reset_ball_callback", reset_ball_start)
		var prepare_serve_start: int = _perf_begin(perf_logger)
		var round_state: Object = deps.get("round_state", null)
		if round_state != null and round_state.has_method("prepare_serve_after_scoreboard"):
			var has_announcement := round_state.has_method("is_deuce_entry_announcement_active")
			var announcement_was_active := has_announcement and bool(round_state.is_deuce_entry_announcement_active())
			_queue_deuce_entry_announcement(scoreboard_state, round_state)
			round_state.prepare_serve_after_scoreboard()
			if has_announcement and not announcement_was_active and bool(round_state.is_deuce_entry_announcement_active()):
				var audio := _get_instance(registry, "game_audio")
				if audio != null and audio.has_method("play_ui_overtime_notice"):
					audio.play_ui_overtime_notice()
		_perf_end(perf_logger, "physics.scoreboard_result.prepare_serve", prepare_serve_start)
		var stage4_start: int = _perf_begin(perf_logger)
		_start_stage4_pending_destruction(deps)
		_perf_end(perf_logger, "physics.scoreboard_result.stage4_prepare", stage4_start)
		var pandora_start: int = _perf_begin(perf_logger)
		_start_pending_pandora_legacy_selection(deps)
		_perf_end(perf_logger, "physics.scoreboard_result.pandora_selection", pandora_start)
	_perf_end(perf_logger, "physics.scoreboard_result.total", total_start)


func _call_callback(callback: Callable) -> void:
	if callback.is_valid():
		callback.call()


func _clear_stage4_ponk_fx_after_victory(registry: Object, owner: Object) -> void:
	if OS.has_environment(STAGE4_CLEAR_FX_CLEANUP_REVERSE_FIXTURE_ENV):
		return
	if int(_get_owner_value(owner, "current_stage", 1)) != 4:
		return
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	if (
		scoreboard_state == null
		or not scoreboard_state.has_method("get_player_points")
		or not scoreboard_state.has_method("get_boss_points")
		or not bool(scoreboard_state.is_match_won())
	):
		return
	if (
		scoreboard_state.has_method("get_last_scoring_side")
		and str(scoreboard_state.get_last_scoring_side()) != "player"
	):
		return
	# Tower victory presentation reuses the battle scene before node-map entry.
	# Clear the authoritative Stage 4 state first so later battle draws cannot
	# re-arm Ponk's aura, magnetic projectile, or meditation-ball residue, then
	# retire every detached host currently attached below the battle canvas.
	StageClearResultRuntimeContextData.reset_stage_for_result(registry, 4)
	BattleDetachedFxHostRegistry.tear_down_from_canvas(owner, false)


func _queue_deuce_entry_announcement(scoreboard_state: Object, round_state: Object) -> void:
	if (
		scoreboard_state == null
		or not scoreboard_state.has_method("is_deuce_entry_result")
		or not bool(scoreboard_state.is_deuce_entry_result())
		or round_state == null
		or not round_state.has_method("queue_deuce_entry_announcement")
	):
		return
	if scoreboard_state.has_method("get_deuce_goal"):
		round_state.queue_deuce_entry_announcement(int(scoreboard_state.get_deuce_goal()))
	else:
		round_state.queue_deuce_entry_announcement()


func _resolve_match_defeat(
	registry: Object,
	owner: Object,
	reset_drive_input_callback: Callable,
	reset_ball_callback: Callable
) -> bool:
	if TowerAscentFeatureFlags.is_vertical_slice_enabled():
		var tower_flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
		if tower_flow_owner != null and tower_flow_owner.has_method("resolve_defeat"):
			var tower_continue_callback := Callable(self, "reset_for_continue").bind(
				owner,
				registry,
				reset_drive_input_callback,
				reset_ball_callback
			)
			var tower_exit_callback := Callable(self, "_exit_to_main_menu").bind(owner)
			if bool(tower_flow_owner.resolve_defeat(
				registry,
				owner,
				tower_continue_callback,
				tower_exit_callback
			)):
				return true
	var continue_callback := Callable(self, "reset_for_continue").bind(
		owner,
		registry,
		reset_drive_input_callback,
		reset_ball_callback
	)
	var exit_callback := Callable(self, "_exit_to_main_menu").bind(owner)
	return _defeat_flow_resolver.resolve(
		registry,
		owner,
		continue_callback,
		exit_callback
	)


func _start_pending_pandora_legacy_selection(deps: Dictionary) -> void:
	var mythic_item_runtime: Object = deps.get("mythic_item_runtime", null)
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("start_pending_pandora_legacy_selection"):
		return
	mythic_item_runtime.start_pending_pandora_legacy_selection(
		deps.get("owner", null),
		deps.get("registry", null)
	)


func _start_stage4_pending_destruction(deps: Dictionary) -> void:
	if int(deps.get("current_stage", 1)) != 4:
		return
	var stage4_map_state: Object = deps.get("stage4_map_state", null)
	if stage4_map_state != null and stage4_map_state.has_method("handle_scoreboard_serve_prepare"):
		stage4_map_state.handle_scoreboard_serve_prepare(deps)


func _show_stage_clear_result(registry: Object, reset_game_callback: Callable, owner: Object) -> bool:
	var result_screen: Object = _get_instance(registry, "stage_clear_result_screen")
	if result_screen == null or not result_screen.has_method("show_from_scoreboard"):
		return false
	# Stage-clear (win) exit returns to character select to start the next run.
	var exit_callback := Callable(self, "_exit_to_character_select").bind(owner)
	return bool(result_screen.show_from_scoreboard(owner, registry, reset_game_callback, exit_callback))


func _stop_victory_power_loss_rumble(registry: Object) -> void:
	var game_audio: Object = _get_instance(registry, "game_audio")
	if game_audio != null and game_audio.has_method("stop_stage2_quake_loop"):
		game_audio.stop_stage2_quake_loop()


func _try_start_victory_presentation(
	registry: Object,
	owner: Object,
	reset_game_callback: Callable
) -> bool:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var sample_start := _perf_begin(perf_logger)
	_prepare_tower_ascent_vertical_slice(registry, owner)
	_perf_end(perf_logger, "physics.victory_presentation.prepare_tower", sample_start)
	sample_start = _perf_begin(perf_logger)
	var margin_started := _try_start_victory_margin_transform(registry, owner, reset_game_callback)
	_perf_end(perf_logger, "physics.victory_presentation.margin_transform", sample_start)
	if margin_started:
		return true
	sample_start = _perf_begin(perf_logger)
	_release_final_victory_scoreboard_handoff(registry)
	_perf_end(perf_logger, "physics.victory_presentation.scoreboard_handoff", sample_start)
	if _try_start_boss_soul_ascension(registry, owner, Callable(self, "_finish_boss_soul_ascension").bind(registry, reset_game_callback, owner)):
		return true
	return _try_start_victory_highlight_or_loot(registry, owner, reset_game_callback)


func _release_final_victory_scoreboard_handoff(registry: Object) -> void:
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	if (
		scoreboard_state != null
		and scoreboard_state.has_method("release_final_victory_handoff")
	):
		scoreboard_state.release_final_victory_handoff()


func _try_start_victory_margin_transform(
	registry: Object,
	owner: Object,
	reset_game_callback: Callable
) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	if (
		flow_owner == null
		or not flow_owner.has_method("apply_victory_margin_reward")
		or scoreboard_state == null
		or not scoreboard_state.has_method("get_player_points")
		or not scoreboard_state.has_method("start_victory_margin_transform")
	):
		return false
	if (
		scoreboard_state.has_method("is_victory_margin_transform_active")
		and bool(scoreboard_state.is_victory_margin_transform_active())
	):
		return false
	var player_points := int(scoreboard_state.get_player_points())
	var boss_points := (
		int(scoreboard_state.get_boss_points())
		if scoreboard_state.has_method("get_boss_points")
		else 0
	)
	if not bool(scoreboard_state.is_match_won()):
		return false
	var reward_result: Dictionary = flow_owner.apply_victory_margin_reward(
		player_points,
		boss_points
	)
	if not bool(reward_result.get("accepted", false)):
		return false
	var reward_amount := int(reward_result.get("amount", player_points - boss_points))
	var finish_callback := Callable(self, "_finish_victory_margin_transform").bind(
		registry,
		reset_game_callback,
		owner
	)
	if scoreboard_state.has_method("is_ember_mode") and bool(scoreboard_state.is_ember_mode()):
		return bool(scoreboard_state.start_ember_victory_transform(registry, reward_result, finish_callback))
	return bool(scoreboard_state.start_victory_margin_transform(
		registry,
		reward_amount,
		finish_callback
	))


func _try_start_victory_highlight_or_loot(
	registry: Object,
	owner: Object,
	reset_game_callback: Callable
) -> bool:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var recorder: Object = _get_instance(registry, "victory_highlight_recorder")
	var playback: Object = _get_instance(registry, "victory_highlight_playback_state")
	if (
		recorder != null
		and recorder.has_method("get_selected_victory_clips")
		and playback != null
		and playback.has_method("start")
		and (not playback.has_method("is_active") or not bool(playback.is_active()))
	):
		var sample_start := _perf_begin(perf_logger)
		var clips: Array[Dictionary] = recorder.get_selected_victory_clips()
		_perf_end(perf_logger, "physics.victory_presentation.select_clips", sample_start)
		if not clips.is_empty():
			var finish_callback := Callable(self, "_finish_victory_highlight").bind(
				registry,
				reset_game_callback,
				owner
			)
			sample_start = _perf_begin(perf_logger)
			var playback_started := (
				bool(playback.start(owner, registry, clips, finish_callback, perf_logger))
				if _method_accepts_argument_count(playback, "start", 5)
				else bool(playback.start(owner, registry, clips, finish_callback))
			)
			_perf_end(perf_logger, "physics.victory_presentation.playback_start", sample_start)
			if playback_started:
				return true
	if recorder != null and recorder.has_method("release_match_clips"):
		var release_start := _perf_begin(perf_logger)
		recorder.release_match_clips()
		_perf_end(perf_logger, "physics.victory_presentation.release_clips", release_start)
	var loot_start := _perf_begin(perf_logger)
	var loot_started := _try_start_victory_loot_phase(registry, owner, reset_game_callback)
	_perf_end(perf_logger, "physics.victory_presentation.loot_start", loot_start)
	return loot_started


func _finish_victory_margin_transform(
	registry: Object,
	reset_game_callback: Callable,
	owner: Object
) -> void:
	if _try_start_boss_soul_ascension(registry, owner, Callable(self, "_finish_boss_soul_ascension").bind(registry, reset_game_callback, owner)):
		return
	_finish_boss_soul_ascension(registry, reset_game_callback, owner)


func _try_start_boss_soul_ascension(registry: Object, owner: Object, next_callable: Callable) -> bool:
	var state: Object = _get_instance(registry, "boss_soul_ascension_state")
	return state != null and state.has_method("start") and bool(state.start(owner, registry, next_callable))


func _finish_boss_soul_ascension(registry: Object, reset_game_callback: Callable, owner: Object) -> void:
	if _try_start_victory_highlight_or_loot(registry, owner, reset_game_callback):
		return
	_continue_after_victory_presentation(registry, reset_game_callback, owner)


func start_debug_tower_reward_pick(
	owner: Object,
	registry: Object,
	reset_game_callback: Callable
) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	if not _prepare_tower_ascent_vertical_slice(registry, owner):
		return false
	return _try_start_victory_loot_phase(registry, owner, reset_game_callback)


func _finish_victory_highlight(
	registry: Object,
	reset_game_callback: Callable,
	owner: Object
) -> void:
	if _try_start_victory_loot_phase(registry, owner, reset_game_callback):
		return
	_continue_after_victory_presentation(registry, reset_game_callback, owner)


func _try_start_victory_loot_phase(registry: Object, owner: Object, reset_game_callback: Callable) -> bool:
	# 승리 시 결과화면 직행 대신 보스 드랍 전리품 페이즈를 먼저 연다. 시작에
	# 실패하면 false를 돌려 기존 결과화면 래더가 그대로 이어진다.
	# F5 NPC 미리보기 전투는 저장 그래프에 없는 임시 노드라 보상 영수증이 저장되지
	# 않는다(카드판이 영수증을 영원히 기다린다). 승리는 바로 이벤트 결과로 간다.
	var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if (
		flow_owner != null
		and flow_owner.has_method("is_debug_npc_preview_fight")
		and bool(flow_owner.is_debug_npc_preview_fight())
	):
		return false
	var loot_state: Object = _get_instance(registry, "victory_loot_phase_state")
	if loot_state == null or not loot_state.has_method("start"):
		return false
	if loot_state.has_method("is_active") and bool(loot_state.is_active()):
		return false
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	if scoreboard_state == null or not scoreboard_state.has_method("get_player_points"):
		return false
	var player_points: int = int(scoreboard_state.get_player_points())
	var boss_points: int = int(scoreboard_state.get_boss_points()) if scoreboard_state.has_method("get_boss_points") else 0
	if not bool(scoreboard_state.is_match_won()):
		return false
	var finish_callback := Callable(self, "_finish_victory_loot_phase").bind(registry, reset_game_callback, owner)
	return bool(loot_state.start(owner, registry, player_points, boss_points, finish_callback))


func _finish_victory_loot_phase(registry: Object, reset_game_callback: Callable, owner: Object) -> void:
	# 전리품 페이즈 종료 = 기존 스코어보드 승리 래더의 나머지 절반을 그대로 실행.
	_continue_after_victory_presentation(registry, reset_game_callback, owner)


func _continue_after_victory_presentation(
	registry: Object,
	reset_game_callback: Callable,
	owner: Object
) -> void:
	if _try_start_tower_ascent_vertical_slice(registry, reset_game_callback, owner):
		return
	if TowerAscentFeatureFlags.is_vertical_slice_enabled():
		_finish_tower_victory_flow(reset_game_callback)
		return
	_finish_legacy_victory_flow(registry, reset_game_callback, owner)


func _prepare_tower_ascent_vertical_slice(registry: Object, owner: Object) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("prepare_vertical_slice_combat"):
		return false
	return bool(flow_owner.prepare_vertical_slice_combat(
		owner,
		_build_tower_flow_context(registry, owner)
	))


func try_start_tower_resume(registry: Object, owner: Object) -> bool:
	if owner == null or not owner.has_method("get_node_or_null"): return false
	var selection: Object = owner.get_node_or_null("/root/GameSelectionState")
	var entry: Object = selection.get("tower_resume_entry") if selection != null else null
	if entry == null: return false
	if str(entry.state) == "failed":
		entry.fallback_once(owner.get_tree())
		return true
	if not entry.claim_activation(): return true
	var tower: Object = _get_instance(registry, "tower_ascent_flow_owner")
	var event_driver: Object = _get_instance(registry, "battle_scene_match_event_driver")
	if tower == null or event_driver == null:
		entry.fail("resume_callbacks_missing")
		entry.fallback_once(owner.get_tree())
		return true
	var reset_callback := Callable(event_driver, "reset_after_stage_clear_result").bind(owner, registry)
	var route_callback := Callable(self, "_finish_tower_boss_route").bind(registry, owner, reset_callback)
	var finish_callback := route_callback
	if tower.get_phase_name() in ["RUN_SETTLEMENT", "FAKE_ENDING_TEASER", "ENDING_CHOICE"]:
		finish_callback = Callable(self, "_exit_to_main_menu").bind(owner)
	# The map starts BGM inside activation; combat starts it later in the stage
	# loader. GameAudio releases the menu only when both events have succeeded.
	var audio: Object = _get_instance(registry, "game_audio")
	if audio != null and audio.has_method("begin_resume_menu_bgm_handoff"):
		audio.begin_resume_menu_bgm_handoff(owner)
	var activated: bool = tower.activate_prepared_resume(
		finish_callback,
		Callable(self, "_resume_gauntlet_transition").bind(registry, owner),
		Callable(self, "_start_restored_event_victory").bind(registry, owner, route_callback)
	)
	if audio != null and audio.has_method("finish_resume_menu_bgm_handoff"):
		audio.finish_resume_menu_bgm_handoff(activated)
	if activated:
		entry.finish_activation()
	else:
		var loot: Object = _get_instance(registry, "victory_loot_phase_state")
		if loot != null: loot.reset(owner)
		entry.fail("restore_activation_failed")
		entry.fallback_once(owner.get_tree())
	return true


func _start_restored_event_victory(registry: Object, owner: Object, route_callback: Callable) -> bool:
	var loot: Object = _get_instance(registry, "victory_loot_phase_state")
	if loot == null: return false
	return bool(loot.start_restored_event_victory(owner, registry,
		Callable(self, "_finish_restored_event_victory").bind(registry, owner, route_callback)))


func _finish_restored_event_victory(registry: Object, owner: Object, route_callback: Callable) -> void:
	var tower: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if tower != null and tower.begin_vertical_slice(owner, route_callback, _build_tower_flow_context(registry, owner)):
		return
	push_warning("[TowerAscent] restored event victory completion failed")
	_change_to_scene(owner, "res://scenes/main_menu.tscn")


func _resume_gauntlet_transition(plan: Dictionary, registry: Object, owner: Object) -> void:
	var opponent: Dictionary = plan.get("opponent", {})
	var encounter := TowerAscentBossRegistry.new().resolve_battle_encounter(str(opponent.get("slot_id", "")))
	var event_driver: Object = _get_instance(registry, "battle_scene_match_event_driver")
	if not encounter.is_empty() and event_driver != null and event_driver.begin_tower_boss_transition(owner, registry, encounter, plan):
		return
	push_warning("[TowerAscent] restored gauntlet opponent is unavailable")
	_change_to_scene(owner, "res://scenes/main_menu.tscn")


func try_start_tower_new_run_map(registry: Object, owner: Object) -> bool:
	if try_start_tower_resume(registry, owner): return true
	var tower: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if tower == null or not tower.has_method("has_pending_new_run_map") or not bool(tower.has_pending_new_run_map()):
		return false
	var event_driver: Object = _get_instance(registry, "battle_scene_match_event_driver")
	var reset_callback := Callable(event_driver, "reset_after_stage_clear_result").bind(owner, registry)
	return bool(tower.begin_new_run_map(
		owner,
		Callable(self, "_finish_tower_boss_route").bind(registry, owner, reset_callback),
		_build_tower_flow_context(registry, owner)
	))


func _try_start_tower_ascent_vertical_slice(
	registry: Object,
	reset_game_callback: Callable,
	owner: Object
) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return false
	var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("begin_vertical_slice"):
		return false
	var finish_callback := Callable(self, "_finish_tower_boss_route").bind(
		registry,
		owner,
		reset_game_callback
	)
	var started: bool = bool(flow_owner.begin_vertical_slice(
		owner,
		finish_callback,
		_build_tower_flow_context(registry, owner)
	))
	if started:
		# Tower clear enters the node map without leaving the battle scene, so
		# BattleSceneTeardownLifecycle is not reached. Retire detached battle FX
		# state here, but retain warmed hosts for the next fight.
		if not OS.has_environment(TOWER_MAP_DETACHED_FX_CLEANUP_REVERSE_FIXTURE_ENV):
			BattleDetachedFxHostRegistry.tear_down_from_canvas(owner, false)
	return started


func _build_tower_flow_context(registry: Object, owner: Object) -> Dictionary:
	var context := {
		"current_stage": int(_get_owner_value(owner, "current_stage", 1)),
		"registry": registry,
		"run_finish_callback": Callable(self, "_exit_to_main_menu").bind(owner),
	}
	var map_seed := _get_tower_map_seed(owner)
	if map_seed != 0:
		context["map_seed"] = map_seed
	return context


func _get_tower_map_seed(owner: Object) -> int:
	if owner == null or not owner.has_method("get_node_or_null"):
		return 0
	var selection_state: Object = owner.get_node_or_null("/root/GameSelectionState")
	if selection_state == null or not selection_state.has_method("get_selection"):
		return 0
	var selection: Dictionary = selection_state.get_selection()
	return int(selection.get("tower_map_seed", 0))


func _finish_tower_victory_flow(reset_game_callback: Callable) -> void:
	_call_callback(reset_game_callback)


func _finish_tower_boss_route(
	encounter: Dictionary,
	registry: Object,
	owner: Object,
	reset_game_callback: Callable
) -> void:
	if encounter.is_empty():
		_call_callback(reset_game_callback)
		return
	var routed_encounter := _rebuild_arrived_tower_encounter(registry, encounter)
	if routed_encounter.is_empty():
		push_warning("[TowerAscent] blocked boss transition: arrived identity could not be rebuilt")
		_recover_tower_route_or_reset(registry, owner, reset_game_callback)
		return
	var event_driver: Object = _get_instance(registry, "battle_scene_match_event_driver")
	if (
		event_driver != null
		and event_driver.has_method("begin_tower_boss_transition")
		and bool(event_driver.begin_tower_boss_transition(owner, registry, routed_encounter))
	):
		return
	push_warning("[TowerAscent] failed to enter arrived boss encounter; rearming tower route")
	_recover_tower_route_or_reset(registry, owner, reset_game_callback)


func _rebuild_arrived_tower_encounter(
	registry: Object,
	fallback_encounter: Dictionary
) -> Dictionary:
	if fallback_encounter.has("encounter_id"):
		var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
		if flow_owner == null or not flow_owner.has_method("get_event_combat_encounter"):
			return {}
		var event_encounter: Dictionary = flow_owner.get_event_combat_encounter()
		if str(event_encounter.get("encounter_id", "")) != str(fallback_encounter.get("encounter_id", "")):
			return {}
		return event_encounter
	var arrived_node := _get_current_tower_node(registry)
	if not arrived_node.is_empty():
		var node_encounter := (
			TowerAscentBossRegistry.new().resolve_battle_encounter_for_node(arrived_node)
		)
		return node_encounter
	var slot_id := str(fallback_encounter.get("boss_slot_id", "")).strip_edges()
	return TowerAscentBossRegistry.new().resolve_battle_encounter(slot_id)


func _get_current_tower_node(registry: Object) -> Dictionary:
	var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if (
		flow_owner == null
		or not flow_owner.has_method("get_current_node_id")
		or not flow_owner.has_method("get_graph_nodes")
	):
		return {}
	var current_node_id := str(flow_owner.get_current_node_id())
	for node_variant in flow_owner.get_graph_nodes():
		if (
			node_variant is Dictionary
			and str((node_variant as Dictionary).get("id", "")) == current_node_id
		):
			return (node_variant as Dictionary).duplicate(true)
	return {}


func _recover_tower_route_or_reset(
	registry: Object,
	owner: Object,
	reset_game_callback: Callable
) -> void:
	if _reopen_tower_map_after_failed_transition(
		registry,
		owner,
		reset_game_callback
	):
		return
	push_warning(
		"[TowerAscent] failed tower route recovery; using legacy reset fallback"
	)
	_call_callback(reset_game_callback)


func _reopen_tower_map_after_failed_transition(
	registry: Object,
	owner: Object,
	reset_game_callback: Callable
) -> bool:
	var flow_owner: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if (
		flow_owner == null
		or not flow_owner.has_method("rearm_route_aim_after_failed_combat_arrival")
	):
		return false
	var finish_callback := Callable(self, "_finish_tower_boss_route").bind(
		registry,
		owner,
		reset_game_callback
	)
	return bool(flow_owner.rearm_route_aim_after_failed_combat_arrival(
		owner,
		registry,
		finish_callback
	))


func _finish_legacy_victory_flow(
	registry: Object,
	reset_game_callback: Callable,
	owner: Object
) -> void:
	if _show_stage_clear_result(registry, reset_game_callback, owner):
		return
	_call_callback(reset_game_callback)


func exit_to_main_menu(owner: Object) -> void:
	# Public entry for non-defeat run-ending exits (pause menu 나가기). Same
	# semantics as the settlement exit: rewind to Stage 1 + return to title.
	_exit_to_main_menu(owner)


func _exit_to_main_menu(owner: Object) -> void:
	# True defeat (chance gems exhausted) returns to the main menu / title.
	_reset_run_selection_state(owner)
	_change_to_scene(owner, "res://scenes/main_menu.tscn")


func _exit_to_character_select(owner: Object) -> void:
	_reset_run_selection_state(owner)
	_change_to_scene(owner, "res://scenes/character_select.tscn")


func _reset_run_selection_state(owner: Object) -> void:
	# Roguelike run grammar: every run-ending exit starts the NEXT run from
	# Stage 1. Mid-run stage advances persist the reached stage into
	# GameSelectionState (battle_scene_match_event_driver._sync_selection_stage),
	# so without this rewind the next character-select entry re-enters the
	# stage the player was defeated on. Resolve through tree.root (relative
	# lookup, same as ExhibitionResetHandler) -- absolute get_node paths error
	# outside the active scene tree.
	if not (owner is Node):
		return
	var tree: SceneTree = (owner as Node).get_tree()
	if tree == null or tree.root == null:
		return
	var selection_state: Node = tree.root.get_node_or_null("GameSelectionState")
	if selection_state != null and selection_state.has_method("set_stage"):
		selection_state.set_stage(1)


func _change_to_scene(owner: Object, scene_path: String) -> void:
	if not (owner is Node):
		return
	var tree: SceneTree = (owner as Node).get_tree()
	if tree == null:
		return
	var error: int = tree.change_scene_to_file(scene_path)
	if error != OK:
		push_warning("Failed to change scene to %s (error %d)" % [scene_path, error])


func reset_game(
	owner: Object,
	registry: Object,
	reset_drive_input_callback: Callable,
	reset_ball_callback: Callable
) -> void:
	var controller: Object = _get_instance(registry, "match_flow_controller")
	if controller == null or owner == null:
		return
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var sample_start: int = _perf_begin(perf_logger)
	var deps: Dictionary = _get_match_flow_deps(
		registry,
		int(_get_owner_value(owner, "current_stage", 1)),
		owner,
		"physics.match_reset.deps"
	)
	_perf_end(perf_logger, "physics.match_reset.build_deps", sample_start)
	sample_start = _perf_begin(perf_logger)
	var result: Dictionary = controller.reset_game(deps, {
		"reset_drive_input": reset_drive_input_callback,
		"reset_ball": reset_ball_callback,
	})
	_perf_end(perf_logger, "physics.match_reset.controller_total", sample_start)
	sample_start = _perf_begin(perf_logger)
	_get_reset_result_applier(registry).apply_reset_result(owner, result)
	_perf_end(perf_logger, "physics.match_reset.apply_result", sample_start)


func reset_for_stage_transition(
	owner: Object,
	registry: Object,
	reset_drive_input_callback: Callable,
	reset_ball_callback: Callable
) -> void:
	var controller: Object = _get_instance(registry, "match_flow_controller")
	if controller == null or owner == null:
		return
	_clear_battery_deferred_activation(registry)
	if not controller.has_method("reset_for_stage_transition"):
		reset_game(owner, registry, reset_drive_input_callback, reset_ball_callback)
		return
	var battery_receipt := _resolve_battery_stage_transition(owner, registry)
	var result: Dictionary = controller.reset_for_stage_transition(_get_match_flow_deps(
		registry,
		int(_get_owner_value(owner, "current_stage", 1)),
		owner
	), {
		"reset_drive_input": reset_drive_input_callback,
		"reset_ball": reset_ball_callback,
	})
	if battery_receipt.has("special_gauge"):
		result["special_gauge"] = float(battery_receipt["special_gauge"])
	_get_reset_result_applier(registry).apply_reset_result(owner, result)
	_reset_active_item_cooldowns_for_stage_transition(owner, registry)
	_notify_mythic_stage_advance(owner, registry)
	_latch_applied_battery_stage_transition(owner, registry, battery_receipt)


func reset_for_continue(
	owner: Object,
	registry: Object,
	reset_drive_input_callback: Callable,
	reset_ball_callback: Callable
) -> void:
	var controller: Object = _get_instance(registry, "match_flow_controller")
	if controller == null or owner == null:
		return
	if not controller.has_method("reset_for_stage_transition"):
		return
	var result: Dictionary = controller.reset_for_stage_transition(_get_match_flow_deps(
		registry,
		int(_get_owner_value(owner, "current_stage", 1)),
		owner
	), {
		"reset_drive_input": reset_drive_input_callback,
		"reset_ball": reset_ball_callback,
	})
	_get_reset_result_applier(registry).apply_reset_result(owner, result)
	_reset_active_item_cooldowns_for_stage_transition(owner, registry)


func _get_match_flow_deps(
	registry: Object,
	current_stage: int = 1,
	owner: Object = null,
	perf_label_prefix: String = "",
	include_all_stage_deps: bool = true
) -> Dictionary:
	var context_builder: Object = _get_instance(registry, "battle_update_context")
	if context_builder == null:
		return {}
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var context_perf_logger: Object = perf_logger if perf_label_prefix != "" else null
	var character_type := ""
	if owner != null:
		character_type = str(BattleSceneOwnerReader.get_value(owner, "selected_character_type", "smasher"))
	var deps: Dictionary
	if _method_accepts_argument_count(context_builder, "build_match_flow_deps", 6):
		deps = context_builder.build_match_flow_deps(
			registry,
			current_stage,
			context_perf_logger,
			perf_label_prefix,
			include_all_stage_deps,
			character_type
		)
	elif _method_accepts_argument_count(context_builder, "build_match_flow_deps", 5):
		deps = context_builder.build_match_flow_deps(
			registry,
			current_stage,
			context_perf_logger,
			perf_label_prefix,
			include_all_stage_deps
		)
	elif _method_accepts_argument_count(context_builder, "build_match_flow_deps", 4):
		deps = context_builder.build_match_flow_deps(
			registry,
			current_stage,
			context_perf_logger,
			perf_label_prefix
		)
	elif _method_accepts_argument_count(context_builder, "build_match_flow_deps", 3):
		deps = context_builder.build_match_flow_deps(registry, current_stage, context_perf_logger)
	else:
		deps = context_builder.build_match_flow_deps(registry, current_stage)
	deps["registry"] = registry
	if perf_logger != null:
		deps["perf_logger"] = perf_logger
	if owner != null:
		var owner_start: int = _perf_begin(context_perf_logger)
		deps["owner"] = owner
		deps["starting_dash_tokens"] = _get_starting_dash_tokens(owner, registry)
		deps["league_player_paddle_scale"] = _get_league_player_paddle_scale(owner, registry)
		deps["league_boss_paddle_scale"] = _get_league_boss_paddle_scale(owner, registry)
		_perf_end(context_perf_logger, "%s.owner_extras" % perf_label_prefix, owner_start)
	return deps


func _resolve_battery_stage_transition(owner: Object, registry: Object) -> Dictionary:
	var mythic_item_runtime: Object = _get_instance(registry, "mythic_item_runtime")
	if (
		mythic_item_runtime == null
		or not mythic_item_runtime.has_method("get_stage_transition_gauge")
	):
		return {}
	var active_item_runtime: Object = _get_instance(registry, "active_item_runtime")
	var aipill_active := (
		active_item_runtime != null
		and active_item_runtime.has_method("is_aipill_active")
		and bool(active_item_runtime.is_aipill_active())
	)
	var current_gauge := maxf(0.0, float(_get_owner_value(owner, "special_gauge", 0.0)))
	var gauge_max := maxf(0.0, float(_get_owner_value(owner, "special_gauge_max", 500.0)))
	var preserved_gauge := clampf(float(mythic_item_runtime.get_stage_transition_gauge(
		current_gauge,
		gauge_max,
		aipill_active
	)), 0.0, gauge_max)
	var preserve_pct := 0.0
	if mythic_item_runtime.has_method("get_battery_gauge_preserve_pct"):
		preserve_pct = maxf(0.0, float(mythic_item_runtime.get_battery_gauge_preserve_pct()))
	return {
		"special_gauge": preserved_gauge,
		"battery_effect_applied": not aipill_active and preserve_pct > 0.0 and preserved_gauge > 0.0,
		"current_gauge": current_gauge,
		"gauge_max": gauge_max,
		"preserved_gauge": preserved_gauge,
		"preserve_pct": preserve_pct,
	}


func _clear_battery_deferred_activation(registry: Object) -> void:
	var perk_state: Object = _get_instance(registry, "runtime_perk_state")
	if (
		perk_state != null
		and perk_state.has_method("clear_runtime_perk_hud_deferred_activation")
	):
		perk_state.clear_runtime_perk_hud_deferred_activation(BATTERY_PERK_ID)


func _latch_applied_battery_stage_transition(
	owner: Object,
	registry: Object,
	receipt: Dictionary
) -> void:
	if not bool(receipt.get("battery_effect_applied", false)):
		return
	var preserved_gauge := float(receipt.get("preserved_gauge", 0.0))
	if (
		preserved_gauge <= 0.0
		or not is_equal_approx(
			float(_get_owner_value(owner, "special_gauge", 0.0)),
			preserved_gauge
		)
	):
		return
	var perk_state: Object = _get_instance(registry, "runtime_perk_state")
	if (
		perk_state == null
		or not perk_state.has_method("latch_runtime_perk_hud_deferred_activation")
	):
		return
	perk_state.latch_runtime_perk_hud_deferred_activation(
		BATTERY_PERK_ID,
		BATTERY_STAGE_TRANSITION_EVENT_KIND,
		{
			"previous_gauge": float(receipt.get("current_gauge", 0.0)),
			"preserved_gauge": preserved_gauge,
			"gauge_max": float(receipt.get("gauge_max", 0.0)),
			"preserve_pct": float(receipt.get("preserve_pct", 0.0)),
		}
	)


func _get_scoreboard_result_deps(registry: Object, current_stage: int, owner: Object) -> Dictionary:
	var deps := {
		"current_stage": current_stage,
		"owner": owner,
		"registry": registry,
		"round_state": _get_instance(registry, "round_flow_state"),
		"mythic_item_runtime": _get_instance(registry, "mythic_item_runtime"),
	}
	if current_stage == 4:
		deps["stage4_map_state"] = _get_instance(registry, "stage4_map_state")
		deps["stage4_temple_destruction_event"] = _get_instance(registry, "stage4_temple_destruction_event")
		deps["audio"] = _get_instance(registry, "game_audio")
	return deps


func _play_ember_burn_out_cue(scoreboard_state: Object, registry: Object) -> void:
	if not scoreboard_state.has_method("consume_ember_burn_out_cue") or not bool(scoreboard_state.consume_ember_burn_out_cue()):
		return
	var audio: Object = _get_instance(registry, "game_audio")
	if audio != null and audio.has_method("play_ember_burn_out"):
		audio.play_ember_burn_out()


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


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


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _get_reset_result_applier(registry: Object) -> Object:
	var applier: Object = _get_instance(registry, "battle_scene_match_reset_result_applier")
	if applier != null and applier.has_method("apply_reset_result"):
		return applier
	return _fallback_reset_result_applier


func _get_starting_dash_tokens(owner: Object, registry: Object) -> int:
	if owner == null:
		return BattleSceneConfig.DEFAULT_STARTING_DASH_TOKENS
	var owner_value: Variant = owner.get("starting_dash_tokens")
	if owner_value != null:
		return max(1, int(owner_value))
	var config: Object = _get_instance(registry, "battle_scene_config")
	if config == null:
		config = _fallback_scene_config
	if config != null and config.has_method("get_starting_dash_tokens"):
		return max(1, int(config.get_starting_dash_tokens(owner)))
	return BattleSceneConfig.DEFAULT_STARTING_DASH_TOKENS


func _get_league_player_paddle_scale(owner: Object, registry: Object) -> float:
	if owner == null:
		return 1.0
	var config: Object = _get_instance(registry, "battle_scene_config")
	if config == null:
		config = _fallback_scene_config
	if config != null and config.has_method("get_league_player_paddle_scale"):
		return max(0.1, float(config.get_league_player_paddle_scale(owner)))
	return 1.0


func _get_league_boss_paddle_scale(owner: Object, registry: Object) -> float:
	if owner == null:
		return 1.0
	var config: Object = _get_instance(registry, "battle_scene_config")
	if config == null:
		config = _fallback_scene_config
	if config != null and config.has_method("get_league_boss_paddle_scale"):
		return max(0.1, float(config.get_league_boss_paddle_scale(owner)))
	return 1.0


func _get_owner_value(owner: Object, key: String, fallback: Variant) -> Variant:
	return BattleSceneOwnerReader.get_value(owner, key, fallback)


func _reset_active_item_cooldowns_for_stage_transition(owner: Object, registry: Object) -> void:
	if owner == null:
		return
	var active_item_runtime: Object = _get_instance(registry, "active_item_runtime")
	if active_item_runtime == null:
		return
	if active_item_runtime.has_method("reset_for_stage_transition"):
		active_item_runtime.reset_for_stage_transition(owner, registry)
		return
	var slot_controller_value: Variant = active_item_runtime.get("slot_controller")
	if not (slot_controller_value is Object):
		return
	var slot_controller: Object = slot_controller_value
	if not slot_controller.has_method("reset_cooldowns_for_stage_transition"):
		return
	var current_slots: Array = BattleSceneOwnerReader.get_array(owner, "active_item_slots")
	var cleaned_slots: Array = slot_controller.reset_cooldowns_for_stage_transition(current_slots)
	owner.set("active_item_slots", cleaned_slots)


func _notify_mythic_stage_advance(owner: Object, registry: Object) -> void:
	var mythic_item_runtime: Object = _get_instance(registry, "mythic_item_runtime")
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("on_stage_advance"):
		return
	mythic_item_runtime.on_stage_advance(owner, registry)
