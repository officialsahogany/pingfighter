extends SceneTree

const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const PerkFusionModalFlow := preload(
	"res://scripts/characters/perk_fusion_modal_flow.gd"
)
const PerkFusionModalInput := preload(
	"res://scripts/characters/perk_fusion_modal_input.gd"
)

const VIEW_SIZE := Vector2(760.0, 750.0)
const TITLE_POS := Vector2(380.0, 72.0)

var _checks := 0
var _failures: Array[String] = []
var _finish_calls := 0


class AudioProbe:
	extends RefCounted

	var collect_calls := 0

	func play_starpoint_collect() -> void:
		collect_calls += 1


class RegistryProbe:
	extends RefCounted

	var audio := AudioProbe.new()

	func get_instance(key: String) -> Object:
		return audio if key == "game_audio" else null


func _init() -> void:
	_test_scoreboard_phase_specific_skip_lock()
	_test_reward_balance_scale_and_measured_alignment()
	_test_fusion_result_left_click_contract()
	if _failures.is_empty():
		print("feedback19_ca_result_display_smoke: PASS=%d FAIL=0 TOTAL=%d" % [_checks, _checks])
		print("feedback19_ca_result_display_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	print(
		"feedback19_ca_result_display_smoke: PASS=%d FAIL=%d TOTAL=%d"
		% [_checks - _failures.size(), _failures.size(), _checks]
	)
	quit(1)


func _test_scoreboard_phase_specific_skip_lock() -> void:
	_finish_calls = 0
	var registry := RegistryProbe.new()
	var state: Object = ScoreboardState.new()
	state.start(7, 5, true, "player", 7)
	_expect(
		int(state.update_scoreboard(ScoreboardState.SCOREBOARD_FINAL_VICTORY_TOTAL_DURATION))
		== ScoreboardState.UPDATE_RESET_GAME,
		"final scoreboard must reach the production handoff"
	)
	_expect(
		bool(state.start_victory_margin_transform(
			registry,
			2,
			Callable(self, "_record_finish")
		)),
		"production score-margin transform must start"
	)
	state.update_victory_margin_transform(0.75)
	var click := _left_click(Vector2(620.0, 72.0))
	_expect(bool(state.handle_victory_margin_input(click)), "A-B left click must remain an accepted skip")
	_expect(
		is_equal_approx(
			float(state.get_victory_margin_elapsed()),
			ScoreboardState.VICTORY_MARGIN_DEDUCTION_REVEAL_START
		),
		"A-B skip must land exactly at final Muhon reveal start"
	)
	_expect(
		state.is_victory_margin_transform_active() and _finish_calls == 0,
		"A-B skip must keep the final Muhon reveal active"
	)
	var locked_elapsed := float(state.get_victory_margin_elapsed())
	_expect(not bool(state.handle_victory_margin_input(click)), "final Muhon click must be rejected as a skip")
	_expect(
		is_equal_approx(float(state.get_victory_margin_elapsed()), locked_elapsed)
		and state.is_victory_margin_transform_active(),
		"final Muhon click must neither advance nor finish the timeline"
	)
	state.update_victory_margin_transform(
		ScoreboardState.VICTORY_MARGIN_TOTAL_DURATION - locked_elapsed - 0.01
	)
	_expect(state.is_victory_margin_transform_active(), "final Muhon timer must remain active before its last frame")
	state.update_victory_margin_transform(0.01)
	_expect(state.is_victory_petal_exit_active() and _finish_calls == 0, "final Muhon completion must start petal exit before handoff")
	_expect(bool(state.handle_victory_margin_input(click)), "petal exit consumes downstream clicks")
	state.update_victory_margin_transform(ScoreboardState.VictoryAzaleaTimeline.EXIT_DURATION)
	_expect(
		not state.is_victory_margin_transform_active()
		and _finish_calls == 1
		and registry.audio.collect_calls == 1,
		"natural final Muhon completion must finish and hand off exactly once"
	)
	_expect(not bool(state.handle_victory_margin_input(click)), "post-animation click must remain available to downstream input")


func _test_reward_balance_scale_and_measured_alignment() -> void:
	var renderer := RuntimePerkOverlayRenderer.new()
	var rows: Array[Dictionary] = renderer.build_tower_reward_balance_rows(
		VIEW_SIZE,
		TITLE_POS,
		1.0,
		"9"
	)
	_expect(rows.size() == 1, "reference-sized victory header must expose one Muhon balance row")
	if rows.size() != 1:
		return
	var row: Dictionary = rows[0]
	var row_rect: Rect2 = row.get("rect", Rect2())
	var glyph_bounds: Rect2 = row.get("text_glyph_bounds", Rect2())
	_expect(int(row.get("font_size", 0)) == 52, "Muhon digits must be two times the former 26px size")
	_expect(float(row.get("icon_size", 0.0)) >= 47.0, "Muhon icon geometry must be approximately two times the former size")
	_expect(
		float(row.get("icon_text_center_delta_y", INF)) <= 0.01,
		"font ascent/descent measurement must vertically center the icon and digit glyph"
	)
	_expect(
		row_rect.encloses(glyph_bounds)
		and row_rect.end.x <= VIEW_SIZE.x - 18.0
		and row_rect.position.x >= TITLE_POS.x + 150.0,
		"2x balance row must remain inside the header fitting envelope without title overlap: row=%s glyph=%s"
		% [row_rect, glyph_bounds]
	)


func _test_fusion_result_left_click_contract() -> void:
	var input := PerkFusionModalInput.new()
	var animation_snapshot := {"phase": "animation"}
	var click := _left_click(Vector2(380.0, 330.0))
	var early_resolution: Dictionary = input.resolve(click, animation_snapshot, VIEW_SIZE)
	_expect(
		not bool(early_resolution.get("confirm", false)),
		"left click during locked fusion animation must not skip or finish"
	)
	var reveal_snapshot := {"phase": "reveal"}
	var pointer_resolution: Dictionary = input.resolve(click, reveal_snapshot, VIEW_SIZE)
	_expect(
		bool(pointer_resolution.get("consumed", false))
		and bool(pointer_resolution.get("confirm", false)),
		"reveal left click must request the shared confirm route"
	)
	var flow := _build_reveal_flow()
	var pointer_finish: Dictionary = flow.confirm_current()
	_expect(
		bool(pointer_finish.get("finish_requested", false))
		and str((pointer_finish.get("record", {}) as Dictionary).get("id", "")) == "feedback19",
		"pointer confirm must enter the existing reveal finish request"
	)
	var keyboard := InputEventKey.new()
	keyboard.keycode = KEY_ENTER
	keyboard.pressed = true
	var keyboard_resolution: Dictionary = input.resolve(keyboard, reveal_snapshot, VIEW_SIZE)
	_expect(
		bool(keyboard_resolution.get("confirm", false)),
		"existing keyboard reveal close must remain on the same confirm route"
	)


func _build_reveal_flow() -> Object:
	var flow := PerkFusionModalFlow.new()
	flow.start(
		{"id": "perk_fusion"},
		[],
		["common_bulk_up", "common_swiftness"]
	)
	flow.select_source_at(0)
	flow.select_source_at(1)
	flow.confirm_current()
	flow.confirm_current()
	flow.begin_committed_result({"id": "feedback19"})
	flow.update(PerkFusionModalFlow.DEFAULT_ANIMATION_DURATION)
	return flow


func _left_click(position: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = position
	event.pressed = true
	return event


func _record_finish() -> void:
	_finish_calls += 1


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures.append(message)
