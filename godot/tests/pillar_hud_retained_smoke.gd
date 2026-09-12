extends SceneTree

const Host := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Layer := preload("res://scripts/hud/pillar_hud_retained_layer.gd")
const Ui := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Policy := preload("res://scripts/hud/pillar_hud_retained_policy.gd")
const Perf := preload("res://scripts/core/battle_perf_logger.gd")
const OverlayFrame := preload("res://scripts/core/battle_scene_overlay_frame_controller.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const SourceBody := preload("res://tests/source_contract_function_body.gd")
const Metrics := preload("res://scripts/hud/pillar_hud_retained_metrics.gd")
const Skills := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
var failures := 0
var calls := 0
var modules: Dictionary = {}

class Active:
	extends RefCounted
	func is_active() -> bool:
		return true

class HoveredItem:
	extends RefCounted
	func get_hovered_slot_index() -> int:
		return 0

class Foreground:
	extends RefCounted
	var method := ""
	var phase := "COMBAT"
	func is_active() -> bool: return method == "is_active"
	func is_reward_pick_active() -> bool: return method == "is_reward_pick_active"
	func is_reward_pick_external_modal_active() -> bool: return method == "is_reward_pick_external_modal_active"
	func is_waiting_for_serve() -> bool: return method == "is_waiting_for_serve"
	func is_perk_fusion_modal_active() -> bool: return method == "is_perk_fusion_modal_active"
	func is_unlock_showcase_active() -> bool: return method == "is_unlock_showcase_active"
	func is_map_overlay_closing() -> bool: return method == "is_map_overlay_closing"
	func is_read_only_map_preview_visible() -> bool: return method == "is_read_only_map_preview_visible"
	func get_phase_name() -> String: return phase


class SampleProbe:
	extends RefCounted
	var samples: Dictionary = {}
	func record_value_sample(label: String, elapsed: int) -> void:
		samples[label] = elapsed


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	OS.set_environment(Host.ENABLE_ENV, "0")
	Host._enabled = null
	var canvas := Node2D.new()
	root.add_child(canvas)
	_expect(Host.prepare(canvas) == null and not Host.is_active(canvas), "default/disabled route allocates no retained pool")
	OS.unset_environment(Host.ENABLE_ENV)
	Host._enabled = null
	_expect(Host.prepare(canvas) == null, "unset environment defaults to immediate")
	OS.set_environment(Host.ENABLE_ENV, "1")
	Host._enabled = null
	var host: Node2D = Host.prepare(canvas)
	_expect(Host.prepare(canvas) == host, "prewarm reuses this canvas's host")
	_expect(host.layers.size() == Host.LAYER_COUNT, "fixed pool prepared before first draw")
	var callback := Callable(self, "_count")
	_verify_metrics()
	_verify_boss_identity_pool(canvas, host)
	var state := {"score": 2, "slots": ["a"]}
	Host.dispatch(canvas, 0, callback, [state], [state])
	var layer: Node2D = host.layers[0]
	var initial: int = layer.redraw_request_count
	for frame in range(120):
		Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(layer.redraw_request_count == initial, "N=120 unchanged state requests zero static redraws")
	state.score = 3
	Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(layer.redraw_request_count == initial + 1, "score revision invalidates once")
	state.slots.append("b")
	Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(layer.redraw_request_count == initial + 2, "in-place nested slot mutation invalidates")
	_expect(layer._args[1].slots.size() == 2, "latest draw arguments owned")
	state.slots.append("c")
	_expect(layer._args[1].slots.size() == 2, "borrowed producer mutation cannot alter pending draw")
	host.finish_owner_draw()
	_expect(layer.visible, "submitted layer visible")
	host.finish_owner_draw()
	_expect(not layer.visible, "skipped owner HUD hides retained commands")
	Host.dispatch(canvas, 0, callback, [state], [state])
	host.finish_owner_draw()
	_expect(layer.visible, "HUD returns after modal/loading gate")
	var reverse_before: int = layer.redraw_request_count
	for frame in range(12):
		layer.invalidate()
		Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(layer.redraw_request_count - reverse_before == 12, "reverse invalidation restores per-frame redraw")
	host.set_immediate(true)
	var suspended_builds: int = layer.command_build_count
	for frame in range(12):
		Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(calls == 12, "reverse immediate route invokes original renderer every frame")
	host.set_immediate(false)
	Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(layer.visible, "forward route returns after reverse leg")
	_expect(layer.command_build_count == suspended_builds, "modal return reuses immutable commands without clear/rebuild")
	var other := Node2D.new()
	root.add_child(other)
	OS.set_environment(Host.REVERSE_ENV, "1")
	var reverse_host := Host.prepare(other)
	_expect(reverse_host != host and reverse_host.force_immediate, "reverse environment wins over explicit enable on an independent canvas")
	OS.unset_environment(Host.REVERSE_ENV)
	reverse_host.set_immediate(false)
	var ui := Ui.new()
	ui.prepare_retained_hud(canvas)
	ui.prepare_retained_hud(other)
	for name in [ui.BOOST_FX_HOST_NAME, ui.ORB_LIQUID_FX_HOST_NAME, ui.COMMANDO_FIREARM_RAINBOW_FX_HOST_NAME]:
		_expect(ui._find_fx_host(canvas, name) != ui._find_fx_host(other, name), "pending FX host is owned by each canvas: " + name)
	var policy := Policy.new()
	_expect(not policy.needs_inline(_get_module), "normal battle retains HUD")
	var overlay := OverlayFrame.new()
	for pair in ModalGate.FRONTMOST_SCENE_STATES:
		var foreground := Foreground.new()
		foreground.method = pair[1]
		modules = {pair[0]: foreground, "battle_scene_overlay_frame_controller": overlay}
		_expect(overlay.has_blocking_activity(_get_module), "scene-owned foreground blocks draw: " + str(pair))
		_expect(policy.needs_inline(_get_module), "foreground selects inline: " + str(pair))
		Host.begin_scene_frame(canvas, _get_module)
		_expect(not Host.is_active(canvas) and not layer.visible, "opening foreground clears old retained commands in same render")
		modules.clear()
		Host.begin_scene_frame(canvas, _get_module)
		_expect(Host.is_active(canvas), "closing foreground restores retention")
	for phase in ["MAP_OVERLAY", "MAP_TRANSITION", "NODE_MODAL", "RUN_SETTLEMENT", "ROUTE_AIM", "ENDING_CHOICE", "FAKE_ENDING_TEASER", "GAUNTLET_TRANSITION"]:
		var flow := Foreground.new()
		flow.phase = phase
		modules = {"tower_ascent_flow_owner": flow, "battle_scene_overlay_frame_controller": overlay}
		_expect(overlay.has_blocking_activity(_get_module) and policy.needs_inline(_get_module), "fullscreen Tower phase: " + phase)
	for method in ["is_map_overlay_closing", "is_read_only_map_preview_visible"]:
		var flow := Foreground.new()
		flow.method = method
		modules = {"tower_ascent_flow_owner": flow, "battle_scene_overlay_frame_controller": overlay}
		_expect(overlay.has_blocking_activity(_get_module) and policy.needs_inline(_get_module), "map presentation after combat phase resumes: " + method)
	var fallback_reward := Foreground.new()
	fallback_reward.method = "is_reward_pick_active"
	modules = {"victory_loot_phase_state": fallback_reward}
	_expect(policy.needs_inline(_get_module), "passive policy works before overlay controller materializes")
	modules.clear()
	var shell_source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_shell.gd")
	_expect(SourceBody.extract(shell_source, "func _draw(").contains("RetainedHud.begin_scene_frame("), "retained policy resolves at actual draw entry")
	_expect(not SourceBody.extract(shell_source, "func _process(").contains("RetainedHud.begin_scene_frame("), "process-entry policy cannot go stale before draw")
	for key in ["scoreboard_state", "pause_menu_overlay", "character_info_overlay", "junior_mika_tutorial_hint"]:
		modules[key] = Active.new()
		_expect(policy.needs_inline(_get_module), "later overlay uses inline HUD: " + key)
		modules.clear()
	modules["active_item_hud_interaction"] = HoveredItem.new()
	_expect(policy.needs_inline(_get_module), "actual active-item hover preserves inline tooltip order")
	modules.clear()
	Host.begin_scene_frame(canvas, _get_module)
	Host.preserve_tooltip_order(canvas, Vector2(100000, 100000), Vector2.ONE)
	_expect(Host.is_active(canvas), "pointer outside playfield alone never clears retention")
	var logger := SampleProbe.new()
	_expect(Host.defer_shell_sample(canvas, logger, Time.get_ticks_usec()), "aggregate shell sample deferred")
	host._shell_usec = 700
	host.retained_usec = 300
	host.flush_shell_sample()
	_expect(logger.samples.get("draw.shell.total", 0) == 1000, "shell total includes child CPU, not just parent callback")
	_expect(logger.samples.get("draw.pillar.retained.total", 0) == 300, "retained CPU separately attributed")
	host.set_frame_immediate(true)
	_expect(not Host.is_active(canvas) and not layer.visible, "same-frame inline gate hides retained commands")
	_expect(Host.defer_shell_sample(canvas, logger, Time.get_ticks_usec()), "inline frames share the retained metrics denominator")
	host.flush_shell_sample()
	host.set_frame_immediate(false)
	_expect(Host.is_active(canvas), "reverse modal close restores retention")
	var perf := Perf.new()
	perf.log_checked = true
	perf.log_enabled = true
	perf.record_retained_frame(0, 0, 1, 0)
	perf.record_retained_frame(30, 17, 0, 2)
	var summary: String = perf._build_sample_summary()
	_expect("draw.pillar.retained.submit avg=8.5us max=17us n=2" in summary, "zero submit frame included")
	_expect("draw.pillar.retained.inline_frames sum=1 max=1 n=2" in summary, "unitless fallback window total")
	_expect("draw.pillar.retained.static_redraws sum=2 max=2 n=2" in summary, "actual static redraw total")
	perf.samples.clear()
	perf.counters.clear()
	_expect("draw.pillar.retained.inline_frames sum=0 max=0 n=0" in perf._build_sample_summary(), "empty next window has no stale counts")
	var unprepared := Node2D.new()
	Host.mark_hud_draw(unprepared, perf)
	_expect(int(perf.counters["draw.pillar.retained.inline_frames"].total) == 1, "missing prewarm host is counted as inline fallback")
	unprepared.free()
	var builds: int = layer.command_build_count
	var same_key: Array = [17, "unchanged"]
	Host.dispatch(canvas, 0, callback, [state], same_key)
	builds = layer.command_build_count
	for frame in range(120):
		if not Host.reuse(canvas, 0, same_key):
			Host.dispatch(canvas, 0, callback, [state], same_key)
	_expect(layer.command_build_count == builds, "revision hit skips command argument submission")
	layer.invalidate()
	if not Host.reuse(canvas, 0, same_key):
		Host.dispatch(canvas, 0, callback, [state], same_key)
	_expect(layer.command_build_count == builds + 1, "reverse invalidation rebuilds once")
	await process_frame
	canvas.free()
	other.free()
	print("pillar_hud_retained_smoke: %s failures=%d N=120 reverse_frames=12" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)


func _verify_boss_identity_pool(canvas: Node2D, host: Node2D) -> void:
	Host.begin_boss(canvas)
	var first := Host.take_boss_slots(canvas, 2, "first")
	var second := Host.take_boss_slots(canvas, 2, "second")
	Host.begin_boss(canvas)
	_expect(Host.take_boss_slots(canvas, 2, "second") == second, "queue reorder preserves second card identity")
	_expect(Host.take_boss_slots(canvas, 2, "first") == first, "queue reorder preserves first card identity")
	_expect(host.layers[first]._retained_order > host.layers[second]._retained_order, "CanvasItem order follows the current rail order")
	for identity in range(90):
		Host.begin_boss(canvas)
		var slot := Host.take_boss_slots(canvas, 2, "stage_card_%d" % identity)
		_expect(slot >= 170 and slot + 2 <= 254, "long Tower runs recycle hidden cards within the fixed pool")
	var ui := Ui.new()
	var context := {"gold_hud_amount": 100, "tower_muhon_hud_visible": true, "tower_muhon_hud_amount": 20}
	var layout: Dictionary = ui.build_currency_hud_layout(Vector2(300, 60), Vector2(760, 750), context)
	_expect(is_same(layout, ui.build_currency_hud_layout(Vector2(300, 60), Vector2(760, 750), context)), "unchanged currency layout reuses its immutable result")
	context.gold_hud_amount = 1234567
	_expect(not is_same(layout, ui.build_currency_hud_layout(Vector2(300, 60), Vector2(760, 750), context)), "currency width revision rebuilds layout")


func _verify_metrics() -> void:
	var metrics := Metrics.new()
	metrics.enabled = true
	metrics.key_change("probe", ["hp", "cooldown", "slots"], [10, 2.0, {"active": 1}], [9, 1.9, {"active": 2}], true, false)
	_expect(metrics.events.get("key_changed.probe.hp", 0) == 1, "HP key changes have a named counter")
	_expect(metrics.events.get("key_changed.probe.cooldown", 0) == 1, "cooldown changes have a named counter")
	_expect(metrics.events.get("key_changed.probe.slots.active", 0) == 1, "nested state changes retain field names")
	metrics.key_change("pairs", ["geometry", "$pairs"], [1, "timer", 2.0], [1, "timer", 1.9], true, false)
	_expect(metrics.events.get("key_changed.pairs.timer", 0) == 1, "projected key pairs preserve producer field names")
	var changed_owner := RefCounted.new()
	metrics.key_change("variant", ["owner"], [false], [changed_owner], true, false)
	metrics.key_change("variant", ["owner"], [changed_owner], [null], true, false)
	_expect(metrics.events.get("key_changed.variant.owner", 0) == 2, "changing slot roles can compare bool, Object and null without an invalid operator")
	var perf := Perf.new()
	perf.log_checked = true
	perf.log_enabled = true
	metrics.key_compare = 2
	metrics.snapshot = 3
	metrics.layer_update = 4
	metrics.canvas = 5
	metrics.diagnostics = 6
	metrics.publish(perf, 30)
	_expect("draw.pillar.retained.submit.producer avg=10.0us max=10us n=1" in perf._build_sample_summary(), "submit children plus producer equal inclusive submit")
	_expect("draw.pillar.retained.clear avg=0.0us max=0us n=1" in perf._build_sample_summary(), "zero clear cost is observable")
	_expect("key_changed.probe.hp sum=1" in perf._build_sample_summary(), "sparse field counters appear in BattlePerf windows")
	metrics.reset()
	_expect(metrics.events.is_empty() and metrics.submit_calls == 0, "next frame cannot inherit field counts")
	var skills := Skills.new()
	var context := {"max_slots": 5, "duration_fill_active": false, "special_gauge": 100.0, "skill_cooldown_remaining_ratios": {"drive": 0.5}}
	var key: Array = skills.retained_underlay_key(context)
	context.duration_fill_active = true
	context.special_gauge = 95.0
	context.skill_cooldown_remaining_ratios.drive = 0.4
	_expect(key == skills.retained_underlay_key(context), "gauge/duration/cooldown changes cannot invalidate static skill chrome")
	context.max_slots = 4
	_expect(key != skills.retained_underlay_key(context), "reverse geometry mutation invalidates skill chrome")


func _count(_canvas: CanvasItem, _state: Dictionary) -> void:
	calls += 1


func _get_module(key: String) -> Object:
	return modules.get(key)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
