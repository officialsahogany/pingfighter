extends SceneTree

const Host := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Layer := preload("res://scripts/hud/pillar_hud_retained_layer.gd")
const Ui := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Policy := preload("res://scripts/hud/pillar_hud_retained_policy.gd")
const Perf := preload("res://scripts/core/battle_perf_logger.gd")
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


class SampleProbe:
	extends RefCounted
	var samples: Dictionary = {}
	func record_value_sample(label: String, elapsed: int) -> void:
		samples[label] = elapsed


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host: Node2D = Host.prepare(canvas)
	_expect(Host.prepare(canvas) == host, "prewarm reuses this canvas's host")
	_expect(host.layers.size() == Host.LAYER_COUNT, "fixed pool prepared before first draw")
	var callback := Callable(self, "_count")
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
	_expect(layer._args[0].slots.size() == 2, "latest draw arguments owned")
	state.slots.append("c")
	_expect(layer._args[0].slots.size() == 2, "borrowed producer mutation cannot alter pending draw")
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
	for frame in range(12):
		Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(calls == 12, "reverse immediate route invokes original renderer every frame")
	host.set_immediate(false)
	Host.dispatch(canvas, 0, callback, [state], [state])
	_expect(layer.visible, "forward route returns after reverse leg")
	var other := Node2D.new()
	root.add_child(other)
	_expect(Host.prepare(other) != host, "intro/replay canvas has independent host")
	var ui := Ui.new()
	ui.prepare_retained_hud(canvas)
	ui.prepare_retained_hud(other)
	for name in [ui.BOOST_FX_HOST_NAME, ui.ORB_LIQUID_FX_HOST_NAME, ui.COMMANDO_FIREARM_RAINBOW_FX_HOST_NAME]:
		_expect(ui._find_fx_host(canvas, name) != ui._find_fx_host(other, name), "pending FX host is owned by each canvas: " + name)
	var policy := Policy.new()
	_expect(not policy.needs_inline(_get_module), "normal battle retains HUD")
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


func _count(_canvas: CanvasItem, _state: Dictionary) -> void:
	calls += 1


func _get_module(key: String) -> Object:
	return modules.get(key)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
