extends SceneTree

const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Perks := preload("res://scripts/characters/runtime_perk_state.gd")
const Loot := preload("res://scripts/core/victory_loot_phase_state.gd")
const Spring := preload("res://scripts/tower_ascent/tower_guardian_spring_presentation_state.gd")
const UiAudio := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const Audio := preload("res://scripts/audio/game_audio.gd")
const Factory := preload("res://scripts/audio/game_audio_player_factory.gd")

var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

static func make_route_fixture() -> Dictionary:
	var fixture := Fixture.new(4, 3, 7)
	fixture.ember.battle_started_msec = 0
	var flow: Object = Flow.new()
	if OS.get_environment("FEEDBACK24_B_REVERSE") == "B1":
		flow = mutated_copy(Flow, "ember_projection.sync()", "pass").new()
	flow._run_state = fixture.run
	flow._phase = Flow.PHASE_ROUTE_AIM
	flow._active_registry = fixture.registry
	flow._route_pickup_state._pickups.append({"id": "b1-ember", "kind": "ember", "amount": 1,
		"position": Vector2(380.0, 650.0), "hit_radius": 18.0, "consumed": false})
	flow._route_serve_runtime.begin(null, fixture.registry)
	flow._route_serve_runtime.debug_serve_toward(Vector2(380.0, 100.0))
	return {"fixture": fixture, "flow": flow}

static func mutated_copy(original: Script, needle: String, replacement: String) -> GDScript:
	var copy := GDScript.new()
	copy.source_code = original.source_code.replace(needle, replacement)
	assert(copy.source_code != original.source_code, "Reverse mutation must match production source")
	assert(copy.reload() == OK, "Reverse copy must compile")
	return copy

func _run() -> void:
	await process_frame
	var route := make_route_fixture()
	var fixture: Object = route.fixture
	var flow: Object = route.flow
	Presentation.clear(0)
	_expect(not fixture.board.is_active(), "B1 route scoreboard is inactive")
	flow._update_route_serve(1.0 / 60.0)
	var payload := Presentation.get_row_payload(fixture.ember)
	_expect(fixture.run.get_ember() == 5, "B1 production serve contact credits exactly one ember")
	_expect(int(payload.get("player_current", -1)) == 5, "B1 same-frame HUD payload is +1")
	Presentation.update_presentation({"ember_run_life_state": fixture.ember})
	payload = Presentation.get_row_payload(fixture.ember)
	var envelope: Dictionary = payload.get("envelope", {})
	_expect(bool(envelope.get("animating", false)) and float(envelope.get("pickup_elapsed", -1.0)) >= 0.0,
		"B1 pickup relights outside serve-wait")
	_expect(int(envelope.get("pickup_from", -1)) == 4 and int(envelope.get("pickup_to", -1)) == 5,
		"B1 relight targets only the newly lit slot")
	_expect(not Presentation.is_final_extinguish_running(), "B1 pickup never starts final extinguish")
	flow._update_route_serve(1.0 / 60.0)
	_expect(fixture.run.get_ember() == 5, "B1 consumed pickup cannot credit twice")
	Presentation.update_presentation({"ember_run_life_state": fixture.ember}, Time.get_ticks_msec() + 500)
	_expect(not bool(Presentation.get_row_payload(fixture.ember).envelope.animating), "B1 relight settles")
	print("feedback24_b1: route_contact=1 same_frame=5 relight=1 duplicate=0 settled=1")

	var perks := Perks.new()
	fixture.registry.entries.runtime_perk_state = perks
	var mini: Object = Mini.new()
	if OS.get_environment("FEEDBACK24_B_REVERSE") == "B5":
		mini = mutated_copy(Mini, "\n\t\treturn false", "\n\t\treturn true").new()
	var board := Board.new()
	board.top_mini_renderer = preload("res://tests/scoreboard_top_mini_retained_host_smoke.gd").FakeForwardTopMiniRenderer.new()
	fixture.registry.entries.scoreboard_renderer = board
	var canvas := Node2D.new()
	root.add_child(canvas)
	perks.choice_active = false
	mini.draw(canvas, {}, fixture.registry, {}, Vector2(100, 100), Vector2(760, 750), 0.0)
	await process_frame
	await process_frame
	var host: Object = board._get_or_create_top_mini_retained_host(canvas)
	_expect(host != null and host.is_presentation_visible(), "B5 mini visible before reward")
	perks.choice_active = true
	mini.draw(canvas, {}, fixture.registry, {}, Vector2(100, 100), Vector2(760, 750), 0.0)
	var before: int = host.draw_invocation_count
	host._draw()
	_expect(not host.is_presentation_visible() and host.draw_invocation_count == before,
		"B5 active reward suppresses production retained mini draw count to zero")
	perks.choice_active = false
	mini.draw(canvas, {}, fixture.registry, {}, Vector2(100, 100), Vector2(760, 750), 0.0)
	_expect(host.is_presentation_visible(), "B5 mini restored after reward")
	var loot := Loot.new()
	fixture.registry.entries.victory_loot_phase_state = loot
	loot.active = true
	loot._reward_pick_state.active = true
	mini.draw(canvas, {}, fixture.registry, {}, Vector2(100, 100), Vector2(760, 750), 0.0)
	before = host.draw_invocation_count
	host._draw()
	_expect(not host.is_presentation_visible() and host.draw_invocation_count == before, "B5 tower victory reward owner also suppresses mini draws")
	loot.reset()
	canvas.queue_free()
	print("feedback24_b5: visible_before=1 reward_draw_delta=0 restored=1")
	await _verify_one_shot()
	Presentation.clear()
	for failure: String in failures:
		push_error(failure)
	print("feedback24_b_bugfix_smoke: %s" % ("ok" if failures.is_empty() else "FAILED"))
	quit(0 if failures.is_empty() else 1)

func _verify_one_shot() -> void:
	var host := Node.new()
	root.add_child(host)
	var catalog: Object = UiAudio.new()
	if OS.get_environment("FEEDBACK24_B_REVERSE") == "B3":
		catalog = mutated_copy(UiAudio, '"gain_db": -6.0}', '"gain_db": -6.0, "loop": true}').new()
	catalog.setup(host, Factory.new())
	var audio := Audio.new()
	audio.game_ui_feedback_audio = catalog
	var spring := Spring.new()
	spring.configure(true, Vector2(380, 690), audio)
	spring.reveal_menu()
	_expect(spring.begin_ritual({"payload": {"operation": "palm"}}), "B3 production palm ritual starts")
	var player: AudioStreamPlayer = catalog.get_player("tower_spring_palm_touch")
	_expect(player.playing and player.stream is AudioStreamWAV, "B3 real WAV player starts")
	_expect((player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, "B3 WAV looping disabled")
	spring.advance(Spring.PALM_ASCEND_DURATION_SEC)
	spring.advance(Spring.PALM_REVEAL_DURATION_SEC)
	_expect(spring.is_confirmation_active(), "B3 production ritual reaches CONFIRM")
	# 실시간 오디오 스레드는 길이 +0.25s 안에 끝나는 것을 보장하지 않는다(본 트리 착지
	# 게이트에서 12.35s 관측, 후보 트리 12.2s). 종료를 폴링하되 길이의 90% 전에 끊기면 RED.
	var stream_length: float = player.stream.get_length()
	var probe_started_msec: int = Time.get_ticks_msec()
	while player.playing and float(Time.get_ticks_msec() - probe_started_msec) < (stream_length + 1.5) * 1000.0:
		await create_timer(0.1).timeout
	var stopped_after_sec: float = float(Time.get_ticks_msec() - probe_started_msec) / 1000.0
	_expect(not player.playing and spring.is_confirmation_active(), "B3 CONFIRM stays open after one-shot naturally ends")
	_expect(stopped_after_sec >= stream_length * 0.9, "B3 one-shot plays to its natural end (%.2fs of %.2fs)" % [stopped_after_sec, stream_length])
	print("feedback24_b3: loop_disabled=%s confirm=%s playing_after_length=%s" % [
		(player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_DISABLED, spring.is_confirmation_active(), player.playing])
	spring.close_scene()
	host.queue_free()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
