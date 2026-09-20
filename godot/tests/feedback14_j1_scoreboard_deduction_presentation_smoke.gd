extends SceneTree

const BattleFrameFlowController := preload(
	"res://scripts/core/battle_frame_flow_controller.gd"
)
const BattlePlayfieldOverlayDrawer := preload(
	"res://scripts/core/battle_playfield_overlay_drawer.gd"
)
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleSceneInputController := preload(
	"res://scripts/core/battle_scene_input_controller.gd"
)
const BattleSceneMatchFlowDriver := preload(
	"res://scripts/core/battle_scene_match_flow_driver.gd"
)
const BattleSceneScoreboardUpdateDriver := preload(
	"res://scripts/core/battle_scene_scoreboard_update_driver.gd"
)
const ScoreboardRenderer := preload("res://scripts/hud/scoreboard_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)

const VIEW_SIZE := Vector2(760.0, 750.0)
const PHASE_MINUS_REVEAL := "minus_reveal"
const PHASE_SCORE_MIRAGE := "score_mirage"
const PHASE_DEDUCTION_REVEAL := "deduction_reveal"
const MINUS_END := 1.5
const MIRAGE_END := 2.5
const TOTAL_END := 3.75

var _failures: Array[String] = []
var _assertion_count := 0
var _finish_calls := 0


class FakeAudio:
	extends RefCounted

	var collect_calls := 0

	func play_starpoint_collect() -> void:
		collect_calls += 1


class FakeTowerFlowOwner:
	extends RefCounted

	var prepare_calls := 0
	var reward_calls := 0
	var input_calls := 0
	var last_player_score := 0
	var last_boss_score := 0
	var reverse_fixture := false

	func prepare_vertical_slice_combat(_owner: Object, _context: Dictionary) -> bool:
		prepare_calls += 1
		return true

	func apply_victory_margin_reward(player_score: int, boss_score: int) -> Dictionary:
		reward_calls += 1
		last_player_score = player_score
		last_boss_score = boss_score
		var amount := player_score - boss_score
		if reverse_fixture:
			amount += 1
		return {"accepted": true, "applied": true, "amount": amount}

	func is_active() -> bool:
		return true

	func get_phase_name() -> String:
		return "NODE_MODAL"

	func handle_input(_event: InputEvent) -> void:
		input_calls += 1


class FakeVictoryHighlightRecorder:
	extends RefCounted

	var clips: Array[Dictionary] = []
	var release_calls := 0

	func get_selected_victory_clips() -> Array[Dictionary]:
		return clips

	func release_match_clips() -> void:
		release_calls += 1


class FakeVictoryHighlightPlayback:
	extends RefCounted

	var start_calls := 0
	var active := false
	var finish_callback := Callable()
	var received_clips: Array[Dictionary] = []

	func is_active() -> bool:
		return active

	func start(
		_owner: Object,
		_registry: Object,
		clips: Array[Dictionary],
		callback: Callable
	) -> bool:
		start_calls += 1
		received_clips = clips.duplicate(true)
		finish_callback = callback
		active = not clips.is_empty()
		return active

	func finish_for_tests() -> void:
		active = false
		var callback := finish_callback
		finish_callback = Callable()
		if callback.is_valid():
			callback.call()


class FakeVictoryLootState:
	extends RefCounted

	var start_calls := 0
	var active := false
	var last_player_score := 0
	var last_boss_score := 0

	func is_active() -> bool:
		return active

	func start(
		_owner: Object,
		_registry: Object,
		player_score: int,
		boss_score: int,
		_finish_callback: Callable
	) -> bool:
		start_calls += 1
		last_player_score = player_score
		last_boss_score = boss_score
		active = true
		return true


class FakeOwner:
	extends Node2D

	var current_stage := 1
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class FrameRendererProxy:
	extends RefCounted

	var delegate: Object = null
	var draw_calls := 0
	var last_rect := Rect2()

	func _init(value: Object) -> void:
		delegate = value

	func draw(canvas: Node2D, rect: Rect2, alpha: float, ember_transform: bool = false) -> void:
		draw_calls += 1
		last_rect = rect
		delegate.draw(canvas, rect, alpha, ember_transform)


class ScorePanelRendererProxy:
	extends RefCounted

	var delegate: Object = null
	var draw_calls := 0
	var last_deduction_presentation: Dictionary = {}

	func _init(value: Object) -> void:
		delegate = value

	func draw(
		canvas: Node2D,
		board_rect: Rect2,
		player_score: int,
		boss_score: int,
		alpha: float,
		emphasis_side: String = "",
		player_alpha_scale: float = 1.0,
		boss_alpha_scale: float = 1.0,
		match_finished: bool = false,
		brush_digit_texture: Texture2D = null,
		deduction_presentation: Dictionary = {},
		draw_context: Dictionary = {}
	) -> void:
		draw_calls += 1
		last_deduction_presentation = deduction_presentation.duplicate(true)
		var args: Array = [
			canvas,
			board_rect,
			player_score,
			boss_score,
			alpha,
			emphasis_side,
			player_alpha_scale,
			boss_alpha_scale,
			match_finished,
			brush_digit_texture,
			deduction_presentation,
			draw_context,
		]
		delegate.callv("draw", args.slice(0, _method_arg_count(delegate, "draw")))

	func _method_arg_count(target: Object, method_name: String) -> int:
		for method_value in target.get_method_list():
			var method: Dictionary = method_value
			if str(method.get("name", "")) == method_name:
				return (method.get("args", []) as Array).size()
		return 0

	func get_last_deduction_lod_trace() -> String:
		return _delegate_string("get_last_deduction_lod_trace", "missing")

	func get_last_deduction_lod_reason() -> String:
		return _delegate_string("get_last_deduction_lod_reason", "missing")

	func get_last_deduction_phase() -> String:
		return _delegate_string("get_last_deduction_phase", "missing")

	func _delegate_string(method_name: String, fallback: String) -> String:
		if delegate != null and delegate.has_method(method_name):
			return str(delegate.call(method_name))
		return fallback


class VictoryRendererProxy:
	extends RefCounted

	var delegate: Object = null
	var celebration_calls := 0
	var backflash_calls := 0
	var draw_calls := 0

	func _init(value: Object) -> void:
		delegate = value

	func draw_celebration_back(
		canvas: CanvasItem,
		board_rect: Rect2,
		alpha: float,
		scoreboard_timer: float
	) -> void:
		celebration_calls += 1
		delegate.draw_celebration_back(canvas, board_rect, alpha, scoreboard_timer)

	func draw_backflash(
		canvas: CanvasItem,
		board_rect: Rect2,
		alpha: float,
		scoreboard_timer: float
	) -> void:
		backflash_calls += 1
		delegate.draw_backflash(canvas, board_rect, alpha, scoreboard_timer)

	func draw(
		canvas: CanvasItem,
		board_rect: Rect2,
		alpha: float,
		draw_context: Dictionary,
		player_name: String,
		scoreboard_timer: float
	) -> void:
		draw_calls += 1
		delegate.draw(
			canvas,
			board_rect,
			alpha,
			draw_context,
			player_name,
			scoreboard_timer
		)


class FooterRendererProxy:
	extends RefCounted

	var delegate: Object = null
	var draw_calls := 0

	func _init(value: Object) -> void:
		delegate = value

	func draw(
		canvas: CanvasItem,
		board_rect: Rect2,
		alpha: float,
		overtime_mode: bool,
		victory_goal: int,
		overtime_entry: bool = false,
		scoreboard_timer: float = 1.0,
		ember_mode: bool = false
	) -> void:
		draw_calls += 1
		delegate.draw(
			canvas,
			board_rect,
			alpha,
			overtime_mode,
			victory_goal,
			overtime_entry,
			scoreboard_timer,
			ember_mode
		)


class CountingScoreboardRenderer:
	extends RefCounted

	var delegate: Object = ScoreboardRenderer.new()
	var draw_calls := 0
	var frame_proxy: Object = null
	var score_panel_proxy: Object = null
	var victory_proxy: Object = null
	var footer_proxy: Object = null

	func _init() -> void:
		var overlay: Object = delegate.overlay_renderer
		frame_proxy = FrameRendererProxy.new(overlay.frame_renderer)
		score_panel_proxy = ScorePanelRendererProxy.new(overlay.score_panel_renderer)
		victory_proxy = VictoryRendererProxy.new(overlay.victory_renderer)
		footer_proxy = FooterRendererProxy.new(overlay.footer_renderer)
		overlay.frame_renderer = frame_proxy
		overlay.score_panel_renderer = score_panel_proxy
		overlay.victory_renderer = victory_proxy
		overlay.footer_renderer = footer_proxy

	func draw_overlay(
		canvas: Node2D,
		hud_state: Object,
		gameplay_width: float,
		gameplay_height: float,
		win_goal: int,
		fade_in_duration: float,
		draw_context: Dictionary = {},
		perf_logger: Object = null
	) -> void:
		draw_calls += 1
		delegate.draw_overlay(
			canvas,
			hud_state,
			gameplay_width,
			gameplay_height,
			win_goal,
			fade_in_duration,
			draw_context,
			perf_logger
		)

	func get_last_deduction_lod_trace() -> String:
		return _delegate_string("get_last_deduction_lod_trace", "missing")

	func get_last_deduction_lod_reason() -> String:
		return _delegate_string("get_last_deduction_lod_reason", "missing")

	func get_last_deduction_phase() -> String:
		return _delegate_string("get_last_deduction_phase", "missing")

	func _delegate_string(method_name: String, fallback: String) -> String:
		if delegate != null and delegate.has_method(method_name):
			return str(delegate.call(method_name))
		return fallback


class ProductionOverlayPlayfieldHarness:
	extends RefCounted

	var overlay_drawer := BattlePlayfieldOverlayDrawer.new()
	var draw_context: Dictionary = {}

	func draw(
		canvas: CanvasItem,
		registry: Object,
		_shake_offset: Vector2,
		width: float,
		height: float,
		_pillar_width: float
	) -> void:
		overlay_drawer.draw_scoreboard_overlay(
			canvas,
			registry,
			width,
			height,
			draw_context
		)


class DrawHarness:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": VIEW_SIZE})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_test_phase_sequence_audio_and_negative_legs()
	await _test_process_physics_handoff_keeps_scroll_visible()
	_test_production_match_flow_highlight_before_loot()
	_test_empty_highlight_falls_through_to_loot()
	_test_production_input_policy_and_skip()
	_test_frame_flow_exclusive_tick()
	await _test_actual_scoreboard_renderer_and_lod_routes()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print(
			"feedback14_j1_scoreboard_deduction_presentation_smoke: PASS=%d FAIL=0 TOTAL=%d"
			% [_assertion_count, _assertion_count]
		)
		print("feedback14_j1_scoreboard_deduction_presentation_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	print(
		"feedback14_j1_scoreboard_deduction_presentation_smoke: PASS=%d FAIL=%d TOTAL=%d"
		% [_assertion_count - _failures.size(), _failures.size(), _assertion_count]
	)
	quit(1)


func _test_phase_sequence_audio_and_negative_legs() -> void:
	var audio := FakeAudio.new()
	var registry := FakeRegistry.new()
	registry.modules["game_audio"] = audio
	var state: Object = ScoreboardState.new()
	state.start(8, 5, true, "player", 7)
	_settle_final_scoreboard(state, "phase fixture")
	_finish_calls = 0
	_expect(
		_start_transform(state, registry, 3, Callable(self, "_record_finish")),
		"final 8-5 scoreboard should start an authoritative reward-3 in-place transform"
	)
	_expect(_phase(state) == PHASE_MINUS_REVEAL, "transform must begin with minus_reveal")
	_expect(not _start_transform(state, registry, 3, Callable()), "active transform must reject duplicate start")
	_update_transform(state, 1.49)
	_expect(_phase(state) == PHASE_MINUS_REVEAL, "minus_reveal must remain active through 1.49 seconds")
	_expect(_progress(state) > 0.98 and _progress(state) < 1.0, "minus reveal progress must approach one monotonically")
	_update_transform(state, 0.02)
	_expect(_phase(state) == PHASE_SCORE_MIRAGE, "score_mirage must directly follow the 1.5-second minus reveal")
	_update_transform(state, 0.99)
	_expect(_phase(state) == PHASE_DEDUCTION_REVEAL, "deduction_reveal must directly follow mirage without a breath phase")
	_expect(_reward_amount(state) == 3, "deduction reveal must retain the authoritative score-margin reward")
	_expect(audio.collect_calls == 1, "deduction reveal must play the acquisition cue exactly once")
	_update_transform(state, TOTAL_END - _elapsed(state))
	_expect(state.is_victory_petal_exit_active() and _finish_calls == 0, "reward completion begins petals before continuation")
	_update_transform(state, ScoreboardState.VictoryAzaleaTimeline.EXIT_DURATION)
	_expect(not _is_transform_active(state), "transform finishes after reward and petal exit")
	_expect(_finish_calls == 1, "natural completion must invoke its continuation exactly once")
	_expect(audio.collect_calls == 1, "natural completion must not replay acquisition audio")
	_update_transform(state, 99.0)
	_expect(_finish_calls == 1, "completed transform must remain one-shot")

	var mismatch: Object = ScoreboardState.new()
	mismatch.start(8, 5, true, "player", 7)
	_settle_final_scoreboard(mismatch, "mismatch fixture")
	_expect(
		not _start_transform(mismatch, registry, 4, Callable()),
		"reward not equal to the final scoreboard margin must be rejected"
	)
	var tied: Object = ScoreboardState.new()
	tied.start(5, 5, true, "player", 7)
	tied.update_scoreboard(ScoreboardState.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION)
	_expect(
		not _start_transform(tied, registry, 0, Callable()),
		"non-victory final scoreboard must not start the deduction transform"
	)


func _test_process_physics_handoff_keeps_scroll_visible() -> void:
	var fixture := _build_flow_fixture(false, false)
	var state: Object = fixture["scoreboard"]
	var registry: FakeRegistry = fixture["registry"]
	var owner: FakeOwner = fixture["owner"]
	var tower: FakeTowerFlowOwner = fixture["tower"]
	var update_driver := BattleSceneScoreboardUpdateDriver.new()
	var scoreboard_renderer := CountingScoreboardRenderer.new()
	var playfield_harness := ProductionOverlayPlayfieldHarness.new()
	playfield_harness.draw_context = {
		"pillar_hud_static_lod": false,
		"selected_character_type": "optimus",
		"selected_character_name": "이오",
		"current_stage": 1,
		"stage1_boss_variant": "podo",
	}
	registry.modules["battle_playfield_scene_drawer"] = playfield_harness
	registry.modules["scoreboard_renderer"] = scoreboard_renderer

	update_driver.update_scoreboard_overlay(
		owner,
		registry,
		ScoreboardState.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION,
		{}
	)
	_expect(update_driver.has_pending_scoreboard_result(), "process update must defer the final result to physics")
	_expect(state.is_active(), "settled final scoreboard must remain active across the process-to-physics gap")
	_expect(
		state.is_final_victory_handoff_pending(),
		"settled final scoreboard must expose its one-shot handoff hold"
	)
	update_driver.update_scoreboard_overlay(owner, registry, 0.5, {})
	_expect(update_driver.has_pending_scoreboard_result(), "held scoreboard must retain the original pending result")
	_expect(
		int(state.update_scoreboard(0.5)) == ScoreboardState.UPDATE_NONE,
		"held scoreboard must not emit the reset result a second time"
	)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.drawer = BattleSceneDrawer.new()
	canvas.registry = registry
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(scoreboard_renderer.draw_calls > 0, "handoff gap must still traverse actual ScoreboardRenderer")
	_expect(scoreboard_renderer.frame_proxy.draw_calls > 0, "handoff gap must retain the actual scroll frame")
	_expect(scoreboard_renderer.score_panel_proxy.draw_calls > 0, "handoff gap must retain the actual score panel")
	_expect(
		scoreboard_renderer.score_panel_proxy.last_deduction_presentation.is_empty(),
		"handoff gap must show the settled final score before the transform starts"
	)

	var match_flow_driver: Object = fixture["match_flow_driver"]
	var result_callback := Callable(
		match_flow_driver,
		"apply_scoreboard_update_result"
	).bind(registry, owner, Callable(), Callable())
	_expect(
		update_driver.dispatch_pending_scoreboard_result(
			{"handle_scoreboard_update_result": result_callback}
		),
		"physics boundary must dispatch the held final result once"
	)
	_expect(_is_transform_active(state), "physics dispatch must consume the hold into the in-place transform")
	_expect(not state.is_final_victory_handoff_pending(), "transform start must consume the handoff hold")
	_expect(tower.reward_calls == 1, "physics dispatch must apply the authoritative margin once")
	_expect(
		not update_driver.dispatch_pending_scoreboard_result(
			{"handle_scoreboard_update_result": result_callback}
		),
		"a consumed process result must not dispatch twice"
	)
	_expect(tower.reward_calls == 1, "empty second dispatch must not duplicate the reward")
	viewport.queue_free()
	await process_frame
	_cleanup_fixture(fixture)


func _test_production_match_flow_highlight_before_loot() -> void:
	var fixture := _build_flow_fixture(true)
	_start_production_transform(fixture)
	var state: Object = fixture["scoreboard"]
	var tower: FakeTowerFlowOwner = fixture["tower"]
	var playback: FakeVictoryHighlightPlayback = fixture["playback"]
	var loot: FakeVictoryLootState = fixture["loot"]
	var recorder: FakeVictoryHighlightRecorder = fixture["recorder"]
	_expect(tower.prepare_calls == 1, "production match flow must prepare Tower result ownership once")
	_expect(tower.reward_calls == 1, "production match flow must apply the authoritative reward exactly once")
	_expect(
		tower.last_player_score == 7 and tower.last_boss_score == 3,
		"authoritative reward owner must receive the final scoreboard values"
	)
	_expect(_is_transform_active(state), "production match flow must start the scoreboard-owned transform")
	_expect(playback.start_calls == 0 and loot.start_calls == 0, "highlight and loot must remain sealed during deduction")
	_update_transform(state, TOTAL_END)
	_expect(playback.start_calls == 0 and loot.start_calls == 0, "reward completion waits for petal exit")
	_update_transform(state, ScoreboardState.VictoryAzaleaTimeline.EXIT_DURATION)
	_expect(playback.start_calls == 1 and playback.active, "natural completion must start highlight playback first")
	_expect(playback.received_clips.size() == 1, "highlight handoff must retain the selected clip")
	_expect(loot.start_calls == 0 and recorder.release_calls == 0, "successful highlight start must not release clips or enter loot")
	playback.finish_for_tests()
	_expect(loot.start_calls == 1, "highlight completion must continue to loot exactly once")
	_expect(loot.last_player_score == 7 and loot.last_boss_score == 3, "post-highlight loot must retain final scores")
	_cleanup_fixture(fixture)


func _test_empty_highlight_falls_through_to_loot() -> void:
	var fixture := _build_flow_fixture(false)
	_start_production_transform(fixture)
	var state: Object = fixture["scoreboard"]
	var playback: FakeVictoryHighlightPlayback = fixture["playback"]
	var loot: FakeVictoryLootState = fixture["loot"]
	var recorder: FakeVictoryHighlightRecorder = fixture["recorder"]
	_update_transform(state, TOTAL_END)
	_update_transform(state, ScoreboardState.VictoryAzaleaTimeline.EXIT_DURATION)
	_expect(playback.start_calls == 0, "empty highlight selection must not call playback.start")
	_expect(recorder.release_calls == 1, "empty highlight selection must release match clips once")
	_expect(loot.start_calls == 1, "empty highlight selection must fall through to loot exactly once")
	_cleanup_fixture(fixture)


func _test_production_input_policy_and_skip() -> void:
	var fixture := _build_flow_fixture(true)
	_start_production_transform(fixture)
	var state: Object = fixture["scoreboard"]
	var owner: FakeOwner = fixture["owner"]
	var registry: FakeRegistry = fixture["registry"]
	var tower: FakeTowerFlowOwner = fixture["tower"]
	var playback: FakeVictoryHighlightPlayback = fixture["playback"]
	var controller := BattleSceneInputController.new()

	var released := InputEventKey.new()
	released.keycode = KEY_ENTER
	released.pressed = false
	controller.handle_unhandled_input(released, owner, registry, Callable(registry, "get_instance"), {})
	_expect(_is_transform_active(state), "key release must not skip the transform")
	_expect(tower.input_calls == 0, "active transform must consume release before Tower input")

	var echo := InputEventKey.new()
	echo.keycode = KEY_ENTER
	echo.pressed = true
	echo.echo = true
	controller.handle_unhandled_input(echo, owner, registry, Callable(registry, "get_instance"), {})
	_expect(_is_transform_active(state), "key echo must not skip the transform")
	_expect(tower.input_calls == 0, "active transform must consume key echo before Tower input")

	var motion := InputEventMouseMotion.new()
	controller.handle_unhandled_input(motion, owner, registry, Callable(registry, "get_instance"), {})
	_expect(_is_transform_active(state), "pointer motion must not skip the transform")
	_expect(tower.input_calls == 0, "active transform must consume pointer motion before Tower input")

	var f9 := InputEventKey.new()
	f9.keycode = KEY_F9
	f9.pressed = true
	controller.handle_unhandled_input(f9, owner, registry, Callable(registry, "get_instance"), {})
	_expect(_is_transform_active(state), "F9 capture input must pass through without skipping")
	_expect(tower.input_calls == 1, "F9 must pass the deduction gate to the downstream capture route")

	var redraws_before_skip := owner.redraw_requests
	var skip := InputEventMouseButton.new()
	skip.button_index = MOUSE_BUTTON_LEFT
	skip.pressed = true
	controller.handle_unhandled_input(skip, owner, registry, Callable(registry, "get_instance"), {})
	_expect(_is_transform_active(state), "A-B click skip must retain the final Muhon reveal")
	_expect(_phase(state) == PHASE_DEDUCTION_REVEAL, "A-B click skip must land at the authored final Muhon phase")
	_expect(is_equal_approx(_elapsed(state), MIRAGE_END), "A-B click skip must not advance beyond final-reveal start")
	_expect(owner.redraw_requests == redraws_before_skip + 1, "A-B click skip must request exactly one additional battle redraw")
	_expect(playback.start_calls == 0, "A-B click skip must not hand off before final Muhon completes")
	_expect(tower.input_calls == 1, "skip must not leak to Tower input")
	var locked_elapsed := _elapsed(state)
	controller.handle_unhandled_input(skip, owner, registry, Callable(registry, "get_instance"), {})
	_expect(_is_transform_active(state), "click during final Muhon reveal must not finish the transform")
	_expect(is_equal_approx(_elapsed(state), locked_elapsed), "click during final Muhon reveal must not advance its timer")
	_expect(owner.redraw_requests == redraws_before_skip + 1, "blocked final-reveal click must not request a fake skip redraw")
	_expect(playback.start_calls == 0 and tower.input_calls == 1, "blocked final-reveal click must stay inside the scoreboard gate")
	_update_transform(state, TOTAL_END - _elapsed(state))
	_expect(playback.start_calls == 0, "skipping deduction cannot bypass the petal exit")
	_update_transform(state, ScoreboardState.VictoryAzaleaTimeline.EXIT_DURATION)
	_expect(not _is_transform_active(state), "final Muhon reveal must finish only through its timer")
	_expect(playback.start_calls == 1 and playback.active, "natural final Muhon completion must hand off to highlight once")
	_cleanup_fixture(fixture)


func _test_frame_flow_exclusive_tick() -> void:
	var registry := FakeRegistry.new()
	registry.modules["game_audio"] = FakeAudio.new()
	var state: Object = ScoreboardState.new()
	state.start(7, 5, true, "player", 7)
	_settle_final_scoreboard(state, "frame-flow fixture")
	_expect(_start_transform(state, registry, 2, Callable()), "frame-flow fixture must start")
	var redraw_calls := [0]
	var effects_calls := [0]
	BattleFrameFlowController.new().update(
		0.25,
		{"scoreboard_state": state},
		{
			"queue_redraw": func() -> void: redraw_calls[0] += 1,
			"update_effects": func(_delta: float) -> void: effects_calls[0] += 1,
		}
	)
	_expect(is_equal_approx(_elapsed(state), 0.25), "frame-flow controller must tick scoreboard deduction once")
	_expect(redraw_calls[0] == 1, "frame-flow controller must request one redraw")
	_expect(effects_calls[0] == 0, "deduction frame must not tick combat effects underneath")


func _test_actual_scoreboard_renderer_and_lod_routes() -> void:
	var old_max_fps := int(Engine.max_fps)
	var registry := FakeRegistry.new()
	registry.modules["game_audio"] = FakeAudio.new()
	var state: Object = ScoreboardState.new()
	state.start(7, 3, true, "player", 7)
	_settle_final_scoreboard(state, "actual-render fixture")
	_expect(_start_transform(state, registry, 4, Callable()), "actual-render fixture must start")
	_update_transform(state, 1.25)
	var scoreboard_renderer := CountingScoreboardRenderer.new()
	var playfield_harness := ProductionOverlayPlayfieldHarness.new()
	playfield_harness.draw_context = {
		"pillar_hud_static_lod": true,
		"selected_character_type": "optimus",
		"selected_character_name": "누리",
		"current_stage": 1,
		"stage1_boss_variant": "podo",
	}
	registry.modules["battle_playfield_scene_drawer"] = playfield_harness
	registry.modules["scoreboard_renderer"] = scoreboard_renderer
	registry.modules["scoreboard_state"] = state
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.drawer = BattleSceneDrawer.new()
	canvas.registry = registry
	viewport.add_child(canvas)

	Engine.max_fps = 90
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(scoreboard_renderer.draw_calls > 0, "UI-004 must traverse BattleSceneDrawer into actual ScoreboardRenderer")
	_expect(scoreboard_renderer.frame_proxy.draw_calls > 0, "actual scroll frame renderer must be delegated")
	_expect(scoreboard_renderer.frame_proxy.last_rect.size.x > 600.0, "in-place transform must retain one fully opened scroll")
	_expect(scoreboard_renderer.score_panel_proxy.draw_calls > 0, "actual score-panel renderer must own the transform")
	_expect(scoreboard_renderer.victory_proxy.draw_calls > 0, "existing victory plaque/stamp renderer must remain active")
	_expect(scoreboard_renderer.footer_proxy.draw_calls > 0, "existing result footer must remain active")
	_expect(scoreboard_renderer.get_last_deduction_phase() == PHASE_MINUS_REVEAL, "actual renderer must receive minus_reveal")
	_expect(scoreboard_renderer.get_last_deduction_lod_trace() == "reduced-visible", "static HUD LOD must retain a visible reduced transform")
	_expect(scoreboard_renderer.get_last_deduction_lod_reason() == "static_hud", "explicit static HUD route must win LOD reason")

	playfield_harness.draw_context["pillar_hud_static_lod"] = false
	_update_transform(state, 0.75)
	Engine.max_fps = 90
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(scoreboard_renderer.get_last_deduction_phase() == PHASE_SCORE_MIRAGE, "actual renderer must receive score_mirage")
	_expect(scoreboard_renderer.get_last_deduction_lod_trace() == "full", "90 FPS route must keep the full transform")
	_expect(scoreboard_renderer.get_last_deduction_lod_reason() == "none", "full route must report no forced LOD")

	_update_transform(state, 0.75)
	Engine.max_fps = 144
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(scoreboard_renderer.get_last_deduction_phase() == PHASE_DEDUCTION_REVEAL, "actual renderer must receive deduction_reveal")
	_expect(scoreboard_renderer.get_last_deduction_lod_trace() == "reduced-visible", "high-refresh LOD must retain a visible reduced transform")
	_expect(scoreboard_renderer.get_last_deduction_lod_reason() == "high_refresh", "144 FPS route must report high_refresh")
	_expect(
		not scoreboard_renderer.score_panel_proxy.last_deduction_presentation.is_empty(),
		"actual score panel must receive the in-place deduction presentation model"
	)
	Engine.max_fps = old_max_fps
	viewport.queue_free()
	await process_frame


func _build_flow_fixture(
	with_highlight_clip: bool,
	settle_scoreboard: bool = true
) -> Dictionary:
	var audio := FakeAudio.new()
	var scoreboard: Object = ScoreboardState.new()
	scoreboard.start(7, 3, true, "player", 7)
	if settle_scoreboard:
		_settle_final_scoreboard(scoreboard, "production-flow fixture")
	var tower := FakeTowerFlowOwner.new()
	tower.reverse_fixture = OS.get_environment("FEEDBACK14_J1_REVERSE_MARGIN") == "1"
	var recorder := FakeVictoryHighlightRecorder.new()
	if with_highlight_clip:
		recorder.clips = [{"kind": "state", "duration_sec": 1.0, "goal_t_sec": 0.7}]
	var playback := FakeVictoryHighlightPlayback.new()
	var loot := FakeVictoryLootState.new()
	var match_flow_driver := BattleSceneMatchFlowDriver.new()
	var registry := FakeRegistry.new()
	registry.modules = {
		"game_audio": audio,
		"scoreboard_state": scoreboard,
		"tower_ascent_flow_owner": tower,
		"victory_highlight_recorder": recorder,
		"victory_highlight_playback_state": playback,
		"victory_loot_phase_state": loot,
	}
	var owner := FakeOwner.new()
	get_root().add_child(owner)
	return {
		"audio": audio,
		"scoreboard": scoreboard,
		"tower": tower,
		"recorder": recorder,
		"playback": playback,
		"loot": loot,
		"match_flow_driver": match_flow_driver,
		"registry": registry,
		"owner": owner,
	}


func _start_production_transform(fixture: Dictionary) -> void:
	var registry: FakeRegistry = fixture["registry"]
	var match_flow_driver: Object = fixture["match_flow_driver"]
	match_flow_driver.apply_scoreboard_update_result(
		ScoreboardState.UPDATE_RESET_GAME,
		registry,
		fixture["owner"],
		Callable(),
		Callable()
	)


func _cleanup_fixture(fixture: Dictionary) -> void:
	# The fake playback stores the production driver's bound continuation.  Break
	# that intentional registry -> playback -> callback -> registry test cycle so
	# this smoke cannot hide a production resource leak behind fixture ownership.
	var playback: FakeVictoryHighlightPlayback = fixture.get("playback", null)
	if playback != null:
		playback.finish_callback = Callable()
		playback.received_clips.clear()
	var registry: FakeRegistry = fixture.get("registry", null)
	if registry != null:
		registry.modules.clear()
	var owner: Node = fixture.get("owner", null)
	if owner != null:
		owner.free()
	fixture.clear()


func _start_transform(
	state: Object,
	registry: Object,
	reward_amount: int,
	finish_callback: Callable
) -> bool:
	if state == null or not state.has_method("start_victory_margin_transform"):
		_expect(false, "ScoreboardState.start_victory_margin_transform API must exist")
		return false
	return bool(state.call(
		"start_victory_margin_transform",
		registry,
		reward_amount,
		finish_callback
	))


func _settle_final_scoreboard(state: Object, fixture_name: String) -> void:
	_expect(
		int(state.update_scoreboard(ScoreboardState.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION))
		== ScoreboardState.UPDATE_RESET_GAME,
		"%s must emit its final reset result once" % fixture_name
	)
	_expect(state.is_active(), "%s must hold the settled scroll for handoff" % fixture_name)
	_expect(
		state.is_final_victory_handoff_pending(),
		"%s must expose the final-victory handoff hold" % fixture_name
	)


func _update_transform(state: Object, delta: float) -> void:
	if state != null and state.has_method("update_victory_margin_transform"):
		state.call("update_victory_margin_transform", delta)


func _is_transform_active(state: Object) -> bool:
	return (
		state != null
		and state.has_method("is_victory_margin_transform_active")
		and bool(state.call("is_victory_margin_transform_active"))
	)


func _phase(state: Object) -> String:
	if state != null and state.has_method("get_victory_margin_phase"):
		return str(state.call("get_victory_margin_phase"))
	return "missing"


func _progress(state: Object) -> float:
	if state != null and state.has_method("get_victory_margin_phase_progress"):
		return float(state.call("get_victory_margin_phase_progress"))
	return -1.0


func _reward_amount(state: Object) -> int:
	if state != null and state.has_method("get_victory_margin_reward_amount"):
		return int(state.call("get_victory_margin_reward_amount"))
	return -1


func _elapsed(state: Object) -> float:
	if state != null and state.has_method("get_victory_margin_elapsed"):
		return float(state.call("get_victory_margin_elapsed"))
	return -1.0


func _record_finish() -> void:
	_finish_calls += 1


func _expect(condition: bool, message: String) -> void:
	_assertion_count += 1
	if not condition:
		_failures.append(message)
