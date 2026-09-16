extends SceneTree

const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Ledger := preload("res://scripts/tower_ascent/tower_ascent_floor_combat_ledger.gd")
const Fade := preload("res://scripts/tower_ascent/tower_ascent_transition_fade_state.gd")
const Run := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const HudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Fixture := preload("res://tests/support/fb25_b_floor_ember_fixture.gd")

var failures: Array[String] = []
var checks := 0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	var saved_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	for pair: Vector2i in [Vector2i(0, 2), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4), Vector2i(5, 4)]:
		expect(Tuning.floor_ember_amount(pair.x) == pair.y, "amount %d -> %d" % [pair.x, pair.y])
	var entries := Ledger.collect([
		{"node_id": "a", "resolution_kind": "combat_victory"},
		{"node_id": "a", "resolution_kind": "combat_victory"},
		{"node_id": "lost", "resolution_kind": "combat_defeat"}], [
		{"node_id": "b", "combat": {"status": "resolved", "result": "victory"}},
		{"node_id": "b", "combat": {"status": "resolved", "result": "victory"}},
		{"node_id": "a", "combat": {"status": "resolved", "result": "victory"}},
		{"node_id": "pending", "combat": {"status": "victory_pending", "result": "victory"}},
		{"node_id": "lost", "combat": {"status": "resolved", "result": "defeat"}}],
		func(id: String) -> Dictionary: return {"id": id, "floor": 9, "segment_floor": 1})
	expect(Ledger.count_floor(entries, 1) == 2 and Ledger.count_floor(entries, 9) == 0, "shared ledger deduplicates normal/events using segment floor")
	expect(Tuning.floor_ember_amount(Ledger.count_floor(entries, 1)) == 3, "normal plus event victory -> 3")
	var fade := Fade.new()
	fade.begin_map_transition()
	var baseline := fade.get_map_transition_duration_sec()
	expect(is_equal_approx(Tuning.floor_ember_charge_duration(0), 1.20), "full row minimum duration 1.20")
	expect(Tuning.floor_ember_charge_duration(1) >= 1.20, "one arrival minimum duration 1.20")
	for count in [0, 1, 2, 4]:
		fade.begin_map_transition(count)
		fade.set_ember_charge_count(count, 3)
		var extra := Tuning.floor_ember_charge_duration(count)
		expect(is_equal_approx(fade.get_map_transition_duration_sec(), baseline + extra), "duration count=%d extra=%.2f" % [count, extra])
		print("FB25_B_DURATION count=%d extra=%.2f total=%.2f" % [count, extra, fade.get_map_transition_duration_sec()])
	var zero_default := Fade.new()
	var zero_explicit := Fade.new()
	zero_default.begin_map_transition()
	zero_explicit.begin_map_transition(0)
	for progress in [0.0, 0.04, 0.10, 0.25, 0.70, 0.90, 0.96, 1.0]:
		zero_default.set_map_transition_progress_for_qa(progress)
		zero_explicit.set_map_transition_progress_for_qa(progress)
		expect(zero_default.get_map_transition_visual_model() == zero_explicit.get_map_transition_visual_model(), "zero count preserves every visual field %.2f" % progress)
	var fixture := Fixture.new()
	print("FB25_B_PHASE production_fixture_ready")
	expect(fixture.graph_ready and fixture.floor_one.size() >= 2 and not fixture.target_id.is_empty(), "production graph fixture")
	fixture.configure(1)
	expect(fixture.flow.get_pending_floor_ember_preview() == {"floor": 2, "amount": 2, "fights": 1, "max_bonus": 0}, "preview after first victory")
	fixture.flow._commit_node_resolution(str(fixture.floor_one[1].id), "combat_victory", {}, "fb25-second")
	var preview: Dictionary = fixture.flow.get_pending_floor_ember_preview().duplicate()
	var cached_entries: Array = fixture.flow.get("_floor_combat_entries")
	for sample in range(8):
		fixture.flow.get_pending_floor_ember_preview()
	expect(is_same(cached_entries, fixture.flow.get("_floor_combat_entries")), "preview queries retain the mutation cache")
	expect(preview.amount == 3 and preview.fights == 2, "preview refreshes on production victory commit")
	fixture.start_transition()
	expect(fixture.flow.get_phase_name() == "MAP_TRANSITION", "production route selector commits transition")
	var snapshot: Dictionary = fixture.flow.export_snapshot()
	var restored := Fixture.new()
	print("FB25_B_PHASE restore_fixture_ready")
	expect(restored.flow.restore_snapshot(snapshot, Callable(), null, restored.base.registry), "production snapshot restore")
	expect(restored.flow.get_pending_floor_ember_preview() == preview, "restored preview round trip")
	restored.close()
	print("FB25_B_PHASE restore_complete")
	var transition: Object = fixture.flow.get("_transition_fade_state")
	var charge_start: float = transition.get_ember_charge_start_sec()
	fixture.advance_until(charge_start - Tuning.TEMP_MAP_TRANSITION_ARRIVE_VANISH_SEC)
	expect(fixture.base.run.get_ember() == 1 and fixture.flow.get_floor_ember_charge_visual_model().count == 3, "arrive_vanish freezes count without early payment")
	fixture.advance_until(charge_start)
	print("FB25_B_PHASE charge_started")
	var charge: Dictionary = fixture.flow.get_floor_ember_charge_visual_model()
	expect(is_same(charge, fixture.flow.get_floor_ember_charge_visual_model()) and typeof(charge.targets) == TYPE_PACKED_VECTOR2_ARRAY
		and typeof(charge.arrival_times) == TYPE_PACKED_FLOAT32_ARRAY and typeof(charge.arrived) == TYPE_PACKED_BYTE_ARRAY, "E1 dictionary identity and packed types")
	expect(charge.active and charge.count == 3 and fixture.base.run.get_ember() == 4, "charge starts and pays immediately")
	expect(charge.requested == 3 and not charge.clamped, "requested model preserves unclamped preview")
	expect(not Presentation.get_floor_glow().active, "glow waits for LEAD")
	expect(preload("res://scripts/tower_ascent/tower_ascent_screen_space_surface_policy.gd").uses_screen_space_flow_phase("MAP_TRANSITION", fixture.flow.get_map_transition_visual_model()) and fixture.flow.get_map_transition_visual_model().map_visible, "charge retains fullscreen map and late HUD surface")
	expect(fixture.base.run.ember_floor_grant_history == [2] and fixture.base.run.ember_history.size() == 1 and fixture.base.run.ember_history[0].delta == 3, "one floor receipt with actual amount")
	expect(fixture.flow.get_pending_floor_ember_preview().is_empty(), "paid badge disappears")
	expect(fixture.flow.export_persistable_snapshot().is_empty(), "no mid-charge persistable snapshot")
	expect(not fixture.flow.export_snapshot().stable_boundary, "mid-charge raw snapshot is not restorable")
	var projection: Object = HudProjection.cached_projection(fixture.base.registry)
	expect(projection.player_current == 1, "economy held behind display")
	var early := InputEventKey.new()
	early.keycode = KEY_ENTER
	early.pressed = true
	fixture.flow.handle_input(early)
	expect(fixture.flow.get_map_transition_visual_model().segment == "ember_charge", "early confirm ignored")
	fixture.advance_until(charge_start + 0.30)
	var glow := Presentation.get_floor_glow()
	expect(glow.active and glow.kind == "floor_glow" and glow.side == "player", "LEAD opens player side glow")
	expect(is_equal_approx(float(glow.brightness), 1.35) and is_equal_approx(float(glow.alpha), 1.0), "glow brightness plus 35 percent")
	fixture.advance_until(charge_start + 0.60)
	expect(is_same(glow, Presentation.get_floor_glow()) and is_equal_approx(float(glow.alpha), 0.90), "retained glow half-period alpha trough")
	fixture.advance_until(charge_start + 0.73)
	projection = HudProjection.cached_projection(fixture.base.registry)
	expect(projection.player_current == 2 and charge.arrived == PackedByteArray([1, 0, 0]), "first arrival display count")
	Presentation.update_presentation({"ember_run_life_state": projection})
	var payload := Presentation.get_row_payload(projection)
	expect(Row.is_slot_lit(0, 2, payload, "player") and Row.is_slot_lit(1, 2, payload, "player")
		and not Row.is_slot_lit(2, 2, payload, "player") and not Row.is_slot_lit(3, 2, payload, "player"), "adjacent slot lights first")
	expect(payload.envelope.pickup_from == 1 and payload.envelope.pickup_to == 2, "floor arrival uses pickup envelope exactly on adjacent target slot")
	expect(payload.floor_glow.active and payload.envelope.animating, "relight and floor glow coexist and invalidate retained HP draw")
	expect(charge.targets[0].x > charge.targets[1].x and charge.targets[1].x > charge.targets[2].x, "E1 targets continue outward from the adjacent slot")
	expect(fixture.sound.collects == 1, "one collect cue at first arrival")
	fixture.advance_until(charge_start + Tuning.floor_ember_charge_duration(3))
	projection = HudProjection.cached_projection(fixture.base.registry)
	expect(projection.player_current == 4 and projection.display_hold.player_current_override == -1, "segment end releases display")
	expect(not Presentation.get_floor_glow().active, "natural end clears floor glow")
	expect(fixture.sound.collects == 3 and charge.arrived == PackedByteArray([1, 1, 1]), "all natural arrivals exactly once")
	fixture.advance_until(transition.get_map_transition_duration_sec())
	print("FB25_B_PHASE arrival_completed")
	expect(fixture.base.run.ember_history.size() == 1 and not fixture.base.run.try_grant_floor_transition_ember(2, 3), "completion payment is no-op")
	for input_kind in ["click", "enter", "space", "pad", "action"]:
		fixture.configure(2)
		fixture.start_transition()
		fixture.advance_until(charge_start + 0.5)
		send_confirm(fixture, input_kind, true)
		expect(not fixture.flow.get_floor_ember_charge_visual_model().skipped, "0.5s press ignored " + input_kind)
		send_confirm(fixture, input_kind, false)
		fixture.advance_until(charge_start + 0.9)
		expect(is_equal_approx(float(Presentation.get_floor_glow().alpha), 1.0), "glow repeats after 0.6s " + input_kind)
		var cues_before: int = fixture.sound.collects
		send_confirm(fixture, input_kind, true)
		projection = HudProjection.cached_projection(fixture.base.registry)
		expect(projection.player_current == 4 and projection.display_hold.player_current_override == -1 and fixture.sound.collects == cues_before + 1, "skip confirms remainder and only final cue " + input_kind)
		expect(fixture.flow.get_map_transition_visual_model().segment == "map_fade_out" and fixture.flow.get_floor_ember_charge_visual_model().skipped, "skip jumps to fade " + input_kind)
		expect(not Presentation.get_floor_glow().active, "skip clears glow within 0.25s " + input_kind)
		send_confirm(fixture, input_kind, false)
		# Feed real Input state before grant, then repeat without release at 1s.
		fixture.configure(2)
		send_confirm(fixture, input_kind, true, false)
		fixture.start_transition()
		fixture.advance_until(charge_start + 1.0)
		expect(not fixture.flow.get("_floor_ember_charge").get("_charge_skip_armed"), "held start remains disarmed at 1.0s " + input_kind)
		send_confirm(fixture, input_kind, true)
		expect(fixture.flow.get_map_transition_visual_model().segment == "ember_charge" and not fixture.flow.get_floor_ember_charge_visual_model().skipped, "held start cannot skip at 1.0s " + input_kind)
		send_confirm(fixture, input_kind, false)
		send_confirm(fixture, input_kind, true)
		expect(fixture.flow.get_floor_ember_charge_visual_model().skipped, "release then new press rearms skip " + input_kind)
		send_confirm(fixture, input_kind, false)
	fixture.configure(2)
	fixture.start_transition()
	fixture.advance_until(charge_start + 0.5)
	expect(Presentation.get_floor_glow().active, "phase exit starts with active glow")
	fixture.flow.set("_phase", fixture.flow.PHASE_COMBAT)
	fixture.flow.update_selective(0.0)
	projection = fixture.base.registry.entries.ember_run_hud_projection
	expect(projection.display_hold.player_current_override == -1, "phase exit clears display override without a HUD query")
	expect(not Presentation.get_floor_glow().active, "phase exit clears glow without a HUD query")
	fixture.configure(2, 7)
	fixture.start_transition()
	fixture.advance_until(charge_start)
	charge = fixture.flow.get_floor_ember_charge_visual_model()
	expect(charge.count == 0 and charge.active and charge.requested == 3 and charge.clamped, "full row active model keeps requested amount")
	expect(charge.targets.is_empty() and charge.arrival_times.is_empty() and charge.arrived.is_empty(), "full row has no flight or arrival buffers")
	expect(is_equal_approx(transition.get_map_transition_duration_sec(), baseline + 1.20), "full row production segment lasts 1.20")
	expect(fixture.flow.get_map_transition_visual_model().segment == "ember_charge" and fixture.base.run.ember_history[0].delta == 0, "full row opens segment and keeps zero receipt")
	fixture.advance_until(charge_start + 0.9)
	expect(Presentation.get_floor_glow().active and fixture.sound.collects == 0, "full row glow without false arrivals or collect cues")
	send_confirm(fixture, "enter", true)
	expect(charge.skipped and not Presentation.get_floor_glow().active, "full row can skip and clears glow")
	send_confirm(fixture, "enter", false)
	fixture.configure(2, 6)
	fixture.start_transition()
	fixture.advance_until(charge_start)
	expect(fixture.flow.get_floor_ember_charge_visual_model().count == 1 and fixture.base.run.ember_history[0].delta == 1, "partial clamp publishes actual grant, not requested three")
	expect(fixture.flow.get_floor_ember_charge_visual_model().clamped and is_equal_approx(transition.get_ember_charge_duration_sec(), 1.20), "one arrival production duration is 1.20")
	fixture.advance_until(charge_start + 1.19)
	expect(fixture.flow.get_floor_ember_charge_visual_model().active and Presentation.get_floor_glow().active, "single charge survives until minimum duration")
	fixture.advance_until(charge_start + 1.20)
	expect(not fixture.flow.get_floor_ember_charge_visual_model().active and not Presentation.get_floor_glow().active, "single charge and glow finish at minimum")
	fixture.flow.get("_floor_ember_charge").clear()
	expect(fixture.flow.get_floor_ember_charge_visual_model().targets.is_empty() and not fixture.flow.get_floor_ember_charge_visual_model().active, "clear discards stale E1 buffers")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	expect(fixture.flow.get_pending_floor_ember_preview().is_empty(), "rules off hides preview")
	fixture.close()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", saved_flag)
	for failure: String in failures:
		push_error(failure)
	print("FB25_B_CHECKS checks=%d failures=%s" % [checks, str(failures)])
	print("fb25_b_floor_ember_charge_smoke: %s" % ["ok" if failures.is_empty() else "FAILED"])
	quit(0 if failures.is_empty() else 1)


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func send_confirm(fixture: Object, kind: String, pressed: bool, dispatch: bool = true) -> void:
	var event: InputEvent
	if kind == "click":
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
	elif kind == "pad":
		event = InputEventJoypadButton.new()
		event.device = 15
		event.button_index = JOY_BUTTON_A
	elif kind == "action":
		event = InputEventAction.new()
		event.action = "ui_accept"
	else:
		event = InputEventKey.new()
		event.keycode = KEY_ENTER if kind == "enter" else KEY_SPACE
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	if dispatch:
		fixture.flow.handle_input(event)
