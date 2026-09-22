extends "res://tests/feedback24_e_ember_victory_smoke.gd"

const Pillar := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const HudDrawer := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScrollFrame := preload("res://scripts/hud/scoreboard_overlay_frame_renderer.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

class AudioSpy:
	extends RefCounted
	var calls := 0
	func play_starpoint_collect() -> void:
		calls += 1


func run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	Pieces.prewarm()
	for count in [3, 8]:
		await verify_row(count, false)
		await verify_row(count, true)
	for count in [1, 5, 16]:
		await verify_full_bleed_row(count)
	await verify_skip_and_process_owner()
	for count in range(1, 17):
		expect(VictoryFx.total_duration(count) <= 5.200001, "every supported count fits duration cap")
		expect(VictoryFx.arrivals_at(count, 5.2) == count, "duration compression never omits an orb")
	Flags.debug_clear_vertical_slice_override()
	for failure in failures:
		print("FAIL: ", failure)
	print("ember_victory_muhon_row_smoke: PASS=%d FAIL=%d" % [assertions - failures.size(), failures.size()])
	if failures.is_empty():
		print("ember_victory_muhon_row_smoke: ok")
	quit(0 if failures.is_empty() else 1)


func verify_row(count: int, inside: bool) -> void:
	var fixture := prepare(count)
	await process_frame
	var state: Object = fixture.state
	var host: Object = state.get_ember_victory_fx_host()
	var renderer := Pillar.new()
	var audio := AudioSpy.new()
	fixture.registry.instances["game_audio"] = audio
	var offset := Vector2((2020.0 / (1246.0 / 750.0) - 760.0) * 0.5, 0)
	if inside:
		offset = Vector2.ZERO
	var context := {"height": 750.0, "gold_hud_amount": 4, "tower_muhon_hud_visible": true,
		"tower_muhon_hud_amount": 27, "top_bar_currency_inside": inside}
	state.sync_ember_victory_fx(fixture.canvas, offset, Vector2(760, 750))
	state.sync_ember_victory_hud_target(renderer, offset, Vector2(760, 750), context, inside)
	var driver := Driver.new()
	expect(driver._try_start_victory_margin_transform(fixture.registry, null, Callable()), "production victory starts")
	var pool_count: int = host.get_child_count()
	var bodies: Array = host.get("_flames")
	var positions: PackedVector2Array = host.get("_row_positions")
	for index in range(count):
		var before := VictoryFx.row_arrival_time(index) - 0.001
		host.sample(before, 0.0)
		expect(bodies[index].hframes == Pieces.FLAME_FRAMES, "flame precedes its own row conversion")
		host.sample(before + VictoryFx.MORPH_DURATION + 0.002, 0.0)
		expect(bodies[index].visible and bodies[index].hframes == 1, "each stagger settles a real orb")
		expect(bodies[index].position.distance_to(positions[index]) < 0.01, "each orb settles in its own row slot")
		expect(Rect2(host.window_rect).has_point(positions[index]), "row centers lie inside window")
		if index > 0:
			expect(positions[index].x > positions[index - 1].x, "row order is strictly left to right")
	host.sample(VictoryFx.collection_start(count) - 0.01, 0.0)
	for index in range(count):
		expect(bodies[index].visible and bodies[index].hframes == 1, "hold displays every orb")
	host.sample(VictoryFx.collection_start(count) + 0.05, 0.0)
	expect(bodies[0].position.x < positions[0].x, "leftmost orb departs first")
	expect(bodies[1].position.distance_to(positions[1]) < 0.01, "next orb waits for its stagger")
	# Restore the production clock before checking every real state transition.
	host.sample(0.0, 0.0)
	var arrivals: Array[float] = []
	var last_value := 27 - count
	for index in range(count):
		var at := VictoryFx.hud_arrival_time(count, index)
		arrivals.append(at)
		state.update_victory_margin_transform(at - 0.001 - state.get_victory_margin_elapsed())
		expect(state.get_ember_victory_display_amount(27) == last_value, "balance unchanged before arrival")
		state.update_victory_margin_transform(0.001)
		last_value += 1
		expect(state.get_ember_victory_display_amount(27) == last_value, "arrival increments balance exactly once")
		expect(bodies[index].position.distance_to(renderer.build_muhon_hud_icon_center(offset, Vector2(760, 750), context)) <= 2.0, "arrival lands at drawn HUD center")
		expect(not bodies[index].visible, "arrived orb is absorbed")
		state.update_victory_margin_transform(0.02)
		expect(state.get_ember_victory_hud_pulse() > 0, "arrival pulses the HUD")
		expect(audio.calls == 1, "only first arrival plays existing reward cue")
	state.update_victory_margin_transform(0.25)
	expect(is_zero_approx(state.get_ember_victory_hud_pulse()), "pulse ends after 0.25 seconds")
	expect(state.get_ember_victory_display_amount(27) == 27, "last arrival reveals settled total")
	expect(driver.finishes == 0, "glow precedes reward callback")
	state.update_victory_margin_transform(1.0)
	state.update_victory_margin_transform(PetalTime.EXIT_DURATION)
	expect(driver.finishes == 1 and audio.calls == 1, "finish and reward cue stay exactly once")
	expect(host.get_child_count() == pool_count, "sampling creates no nodes")
	expect(pool_count <= 2 * maxi(16, count) + 8, "prewarmed capacity obeys two-node slot budget")
	for child: Node in host.get_children():
		expect(not child.visible, "teardown hides every pooled child")
	expect(host.spawned_count == 0 and host.arrived_count == 0 and host.arrival_burst_count == 0, "teardown clears counters")
	print("EMBER_VICTORY_ROW n=%d inside=%s total=%.3f arrivals=%s pool=%d" % [count, inside, VictoryFx.total_duration(count), arrivals, pool_count])
	state.reset()
	fixture.canvas.free()


# 풀블리드(1334) 전장에서도 무혼 오브 줄이 제품 소유자가 그리는 한지 창 안에 통째로 들어가는가.
# 화면 배율을 size.x / 760 으로 재는 회귀는 창과 오브를 함께 1.755배로 부풀리므로, 호스트의
# window_rect 를 그대로 기준 삼으면 공허 GREEN 이 된다. 기준은 오버레이/프레임 소유자가 실제로
# 그리는 창이고, 검사 대상은 오브 중심이 아니라 지름을 포함한 실루엣 전체다.
func verify_full_bleed_row(count: int) -> void:
	var field := Vector2(WidthPolicy.WIDE_PLAYFIELD_WIDTH, WidthPolicy.PLAYFIELD_HEIGHT)
	var render_scale := 1.62
	var offset := Vector2(37.0, 71.0)
	var fixture := prepare(count)
	await process_frame
	var state: Object = fixture.state
	var host: Object = state.get_ember_victory_fx_host()
	state.sync_ember_victory_fx(fixture.canvas, offset, field * render_scale)
	var board_size: Vector2 = Overlay.new()._resolve_scroll_board_size(field.x, field.y)
	var board := Rect2(offset + (field - board_size) * 0.5 * render_scale, board_size * render_scale)
	var drawn: Rect2 = ScrollFrame.get_score_window_inner_rect(board)
	var host_window: Rect2 = host.window_rect
	expect(host_window.position.distance_to(drawn.position) <= 0.5 and host_window.size.distance_to(drawn.size) <= 0.5,
		"full-bleed row window matches the drawn scroll paper window")
	var driver := Driver.new()
	expect(driver._try_start_victory_margin_transform(fixture.registry, null, Callable()), "full-bleed victory starts")
	host.sample(VictoryFx.collection_start(count) - 0.01, 0.0)
	var positions: PackedVector2Array = host.get("_row_positions")
	var diameter: float = float(host.get("_orb_diameter"))
	for index in range(count):
		var silhouette := Rect2(positions[index] - Vector2.ONE * diameter * 0.5, Vector2.ONE * diameter)
		expect(drawn.encloses(silhouette), "orb %d silhouette stays inside the drawn hanji window" % index)
	var span: float = positions[count - 1].x - positions[0].x + diameter
	print("EMBER_VICTORY_FULL_BLEED n=%d window_w=%.2f orb_d=%.2f span=%.2f" % [count, drawn.size.x, diameter, span])
	state.reset()
	fixture.canvas.free()


func verify_skip_and_process_owner() -> void:
	var fixture := prepare(3)
	await process_frame
	var state: Object = fixture.state
	var audio := AudioSpy.new()
	fixture.registry.instances["game_audio"] = audio
	var driver := Driver.new()
	driver._try_start_victory_margin_transform(fixture.registry, null, Callable())
	var process_driver := ProcessDriver.new()
	var physics_driver := PhysicsDriver.new()
	process_driver.update_scoreboard_overlay(fixture.canvas, fixture.registry, 0.1, {})
	expect(is_equal_approx(state.get_victory_margin_elapsed(), 0.1), "process owns Ember clock")
	var motion_time: float = state.get_victory_petal_motion_time()
	expect(is_equal_approx(motion_time, 3.1), "process advances petal sway through the held scoreboard")
	physics_driver.update(0.1, {"scoreboard_state": state}, {})
	expect(is_equal_approx(state.get_victory_margin_elapsed(), 0.1), "physics does not double-tick Ember")
	expect(is_equal_approx(state.get_victory_petal_motion_time(), motion_time), "physics does not double-tick sway")
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = KEY_SPACE
	expect(state.handle_victory_margin_input(event), "skip accepted")
	expect(is_equal_approx(state.get_victory_petal_motion_time(), motion_time), "Ember skip keeps sway continuous")
	expect(state.get_ember_victory_display_amount(27) == 27, "skip snaps full balance")
	expect(state.get_ember_victory_fx_host().arrival_burst_count == 1, "skip emits one final burst")
	state.handle_victory_margin_input(event)
	expect(state.get_ember_victory_fx_host().arrival_burst_count == 1, "repeated skip cannot replay burst")
	process_driver.update_scoreboard_overlay(fixture.canvas, fixture.registry, 0.5, {})
	expect(driver.finishes == 0, "process defers gameplay handoff")
	physics_driver.update(0.1, {"scoreboard_state": state}, {})
	expect(driver.finishes == 0 and state.is_victory_petal_exit_active(), "skip still waits for petal exit")
	process_driver.update_scoreboard_overlay(fixture.canvas, fixture.registry, PetalTime.EXIT_DURATION, {})
	expect(driver.finishes == 0, "petal completion defers gameplay handoff")
	physics_driver.update(0.1, {"scoreboard_state": state}, {})
	expect(driver.finishes == 1 and audio.calls == 1, "physics consumes finish once")
	state.reset()
	fixture.canvas.free()
