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
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const VictoryMarginRenderer := preload(
	"res://scripts/hud/victory_margin_muhon_presentation_renderer.gd"
)
const VictoryMarginState := preload(
	"res://scripts/core/victory_margin_muhon_presentation_state.gd"
)

const VIEW_SIZE := Vector2(1280.0, 720.0)

var _failures: Array[String] = []
var _finish_calls := 0


class FakeAudio:
	extends RefCounted

	var collect_calls := 0

	func play_starpoint_collect() -> void:
		collect_calls += 1


class FakeScoreboard:
	extends RefCounted

	var player_points := 7
	var boss_points := 3

	func get_player_points() -> int:
		return player_points

	func get_boss_points() -> int:
		return boss_points


class FakeTowerFlowOwner:
	extends RefCounted

	var prepare_calls := 0
	var reward_calls := 0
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


class FakeVictoryLootState:
	extends RefCounted

	var start_calls := 0
	var last_player_score := 0
	var last_boss_score := 0

	func is_active() -> bool:
		return false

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


class DrawHarness:
	extends Node2D

	var drawer: Object = null
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": VIEW_SIZE})


class FakeScoreboardRenderer:
	extends RefCounted

	var draw_calls := 0

	func draw_overlay(
		canvas: Node2D,
		_hud_state: Object,
		gameplay_width: float,
		gameplay_height: float,
		_win_goal: int,
		_fade_in_duration: float,
		_draw_context: Dictionary = {},
		_perf_logger: Object = null
	) -> void:
		draw_calls += 1
		canvas.draw_rect(
			Rect2(24.0, 185.0, gameplay_width - 48.0, gameplay_height - 370.0),
			Color(0.025, 0.035, 0.075, 1.0)
		)


class ProductionOverlayPlayfieldHarness:
	extends RefCounted

	var overlay_drawer := BattlePlayfieldOverlayDrawer.new()

	func draw(
		canvas: CanvasItem,
		registry: Object,
		_shake_offset: Vector2,
		width: float,
		height: float,
		_pillar_width: float
	) -> void:
		overlay_drawer.draw_scoreboard_overlay(canvas, registry, width, height, {})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_test_timing_audio_and_skip_once()
	_test_production_match_flow_and_input_route()
	_test_frame_flow_exclusive_tick()
	await _test_production_drawer_lod_routes()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("feedback13_v1_victory_margin_presentation_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _test_timing_audio_and_skip_once() -> void:
	var audio := FakeAudio.new()
	var registry := FakeRegistry.new()
	registry.modules["game_audio"] = audio
	var state := VictoryMarginState.new()
	_finish_calls = 0
	_expect(state.start(registry, 8, 5, 3, Callable(self, "_record_finish")), "valid A-B=C presentation should start")
	state.update(1.49)
	_expect(state.get_phase() == "minus_reveal", "minus reveal must last 1.5 seconds")
	state.update(0.02)
	_expect(state.get_phase() == "score_burn", "score burn must follow the 1.5-second minus reveal")
	state.update(1.0)
	_expect(state.get_phase() == "breath", "score burn must last 1.0 second")
	state.update(0.99)
	_expect(state.get_phase() == "reward_reveal", "one-second breath must end at the reward reveal")
	_expect(audio.collect_calls == 1, "reward reveal must play its acquisition cue exactly once")
	var skip := InputEventKey.new()
	skip.keycode = KEY_ENTER
	skip.pressed = true
	_expect(state.handle_input(skip), "active interstitial must consume a skip press")
	_expect(_finish_calls == 1, "skip must finish the interstitial exactly once")
	_expect(audio.collect_calls == 1, "skip after reveal must not replay acquisition audio")
	state.update(99.0)
	_expect(_finish_calls == 1, "completed interstitial must not retrigger its callback")
	_expect(not state.start(registry, 8, 5, 4, Callable()), "state must reject a reward not equal to the measured score margin")


func _test_production_match_flow_and_input_route() -> void:
	var audio := FakeAudio.new()
	var scoreboard := FakeScoreboard.new()
	var tower := FakeTowerFlowOwner.new()
	tower.reverse_fixture = OS.get_environment("FEEDBACK13_V1_REVERSE") == "1"
	var presentation := VictoryMarginState.new()
	var loot := FakeVictoryLootState.new()
	var registry := FakeRegistry.new()
	registry.modules = {
		"game_audio": audio,
		"scoreboard_state": scoreboard,
		"tower_ascent_flow_owner": tower,
		"victory_margin_muhon_presentation_state": presentation,
		"victory_loot_phase_state": loot,
	}
	var owner := FakeOwner.new()
	get_root().add_child(owner)
	var driver := BattleSceneMatchFlowDriver.new()
	driver.apply_scoreboard_update_result(
		ScoreboardState.UPDATE_RESET_GAME,
		registry,
		owner,
		Callable(),
		Callable()
	)
	_expect(tower.prepare_calls == 1, "production match-flow entry must prepare the Tower result source")
	_expect(tower.reward_calls == 1, "production match-flow entry must consume the authoritative margin transaction once")
	_expect(
		tower.last_player_score == 7 and tower.last_boss_score == 3,
		"authoritative reward source must receive the two measured final scores"
	)
	_expect(presentation.is_active(), "production match-flow entry must start the interstitial before highlight/loot")
	_expect(loot.start_calls == 0, "loot phase must remain sealed while the interstitial is active")
	var skip := InputEventKey.new()
	skip.keycode = KEY_SPACE
	skip.pressed = true
	BattleSceneInputController.new().handle_unhandled_input(
		skip,
		owner,
		registry,
		Callable(registry, "get_instance"),
		{}
	)
	_expect(owner.redraw_requests == 1, "production scene input controller must request one redraw for skip")
	_expect(not presentation.is_active(), "production input skip must close the interstitial")
	_expect(loot.start_calls == 1, "skip completion must continue to highlight/loot exactly once")
	_expect(
		loot.last_player_score == 7 and loot.last_boss_score == 3,
		"post-interstitial loot must retain the same measured scoreboard values"
	)
	owner.queue_free()


func _test_frame_flow_exclusive_tick() -> void:
	var presentation := VictoryMarginState.new()
	var registry := FakeRegistry.new()
	_expect(presentation.start(registry, 6, 4, 2, Callable()), "frame-flow fixture should start")
	var redraw_calls := [0]
	BattleFrameFlowController.new().update(
		0.25,
		{"victory_margin_muhon_presentation_state": presentation},
		{"queue_redraw": func() -> void: redraw_calls[0] += 1}
	)
	_expect(is_equal_approx(presentation.get_elapsed(), 0.25), "frame-flow controller must tick the active interstitial")
	_expect(redraw_calls[0] == 1, "frame-flow controller must request exactly one redraw")


func _test_production_drawer_lod_routes() -> void:
	var old_max_fps := int(Engine.max_fps)
	var presentation := VictoryMarginState.new()
	var registry := FakeRegistry.new()
	var renderer := VictoryMarginRenderer.new()
	registry.modules = {
		"battle_playfield_scene_drawer": ProductionOverlayPlayfieldHarness.new(),
		"scoreboard_renderer": FakeScoreboardRenderer.new(),
		"victory_margin_muhon_presentation_renderer": renderer,
		"victory_margin_muhon_presentation_state": presentation,
	}
	_expect(presentation.start(registry, 7, 3, 4, Callable()), "draw fixture should start")
	presentation.update(3.6)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.drawer = BattleSceneDrawer.new()
	canvas.registry = registry
	viewport.add_child(canvas)
	Engine.max_fps = 48
	canvas.queue_redraw()
	await process_frame
	_expect(renderer.get_last_lod_trace() == "reduced-visible", "FPS-cap LOD must keep a reduced interstitial visible")
	_expect(renderer.get_last_lod_reason() == "fps_cap", "FPS-cap capture route must identify the forced static LOD")
	Engine.max_fps = 144
	canvas.queue_redraw()
	await process_frame
	_expect(renderer.get_last_lod_trace() == "reduced-visible", "high-refresh LOD must keep a reduced interstitial visible")
	_expect(renderer.get_last_lod_reason() == "high_refresh", "high-refresh capture route must identify the forced LOD")
	Engine.max_fps = old_max_fps
	viewport.queue_free()
	await process_frame


func _record_finish() -> void:
	_finish_calls += 1


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
