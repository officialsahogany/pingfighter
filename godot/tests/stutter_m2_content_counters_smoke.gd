extends SceneTree

const Counts := preload("res://scripts/core/battle_perf_content_counters.gd")
const Trace := preload("res://scripts/core/battle_perf_event_trace.gd")
const HostCounter := preload("res://scripts/core/battle_perf_particle_host_counter.gd")
const Fixture := preload("res://tools/stutter_m2_content_fixture.gd")

var _failures := 0


class FlowSpy extends RefCounted:
	var calls := 0
	var received_delta := 0.0
	var left_seen := false
	var right_seen := false
	func update(delta: float, _deps: Dictionary, _callbacks: Dictionary) -> void:
		calls += 1
		received_delta = delta
		left_seen = Input.is_action_pressed("ui_left")
		right_seen = Input.is_action_pressed("ui_right")


class OwnerFixture extends RefCounted:
	var ball_pos := Vector2(700.0, 400.0)
	var ball_vel := Vector2(0.0, 10.0)
	var player_pos := Vector2(350.0, 680.0)
	var player_paddle_width := 80.0


class CacheFixture extends RefCounted:
	var instance_cache: Dictionary = {}


class RegistryFixture extends RefCounted:
	var cache := CacheFixture.new()
	func get_cached_instance(_key: String) -> Object:
		return cache.instance_cache.get(Fixture.FLOW_PATH)


func _init() -> void:
	call_deferred("_run")


func _expect(okay: bool, message: String) -> void:
	if not okay:
		_failures += 1
		push_error("M2_CONTENT_SEAL: " + message)


func _run() -> void:
	var before := Counts.snapshot()
	Trace.detach()
	Trace.emit(11, 701)
	Trace.emit(15, 500)
	Trace.emit(10, 0) # Includes guardian contacts; not the paddle ingress.
	Trace.emit(9, 1)
	_expect(Counts.boss_casts == int(before.boss_casts) + 1, "casts must count with ring OFF")
	_expect(Counts.vfx_spawns == int(before.vfx_spawns) + 1, "spawns must count with ring OFF")
	_expect(Counts.paddle_contacts == int(before.paddle_contacts), "generic/serve contacts must not count as paddles")
	Counts.paddle_contact()
	_expect(Counts.paddle_contacts == int(before.paddle_contacts) + 1, "paddle ingress must count once")

	var parent := Node2D.new()
	var host := Node2D.new()
	host.hide()
	var observer := HostCounter.new(host)
	var initial_active := Counts.active_hosts()
	parent.add_child(host)
	root.add_child(parent)
	_expect(Counts.active_hosts() == initial_active, "hidden prewarm host is inactive")
	Counts.begin_window()
	host.show()
	_expect(Counts.active_hosts() == initial_active + 1, "visible host activation")
	host.show()
	observer._sync()
	_expect(Counts.active_hosts() == initial_active + 1, "repeated sync must not double count")
	parent.hide()
	_expect(Counts.active_hosts() == initial_active, "hidden parent retires host")
	parent.show()
	_expect(Counts.active_hosts() == initial_active + 1, "parent reactivation")
	parent.remove_child(host)
	_expect(Counts.active_hosts() == initial_active, "tree removal retires visible host")
	parent.add_child(host)
	_expect(Counts.active_hosts() == initial_active + 1, "tree reentry activates once")
	parent.free()
	_expect(Counts.active_hosts() == initial_active, "free retires host")
	_expect(Counts.particle_host_peak == initial_active + 1, "window maximum retains transient active host")
	Counts.begin_window()
	_expect(Counts.particle_host_peak == initial_active, "next window maximum clears without resetting live totals")

	var scene := OwnerFixture.new()
	var registry := RegistryFixture.new()
	var flow := FlowSpy.new()
	registry.cache.instance_cache[Fixture.FLOW_PATH] = flow
	var content := Fixture.new()
	_expect(content.install(scene, registry, "A", 0), "A installs on cached production owner")
	var original_ball := scene.ball_pos
	var original_player := scene.player_pos
	content.update(1.0 / 72.0, {}, {})
	_expect(flow.calls == 1 and flow.right_seen and not flow.left_seen, "A input reaches delegated production update")
	_expect(scene.ball_pos == original_ball and scene.player_pos == original_player, "A must not teleport game entities")
	content.retire(registry)
	_expect(registry.get_cached_instance("") == flow and not Input.is_action_pressed("ui_right"), "retirement restores owner and releases inputs")
	var synthetic := Fixture.new()
	_expect(synthetic.install(scene, registry, "B", 5000), "B installs")
	var previous_sink := synthetic.spin_sink
	synthetic.update(1.0 / 72.0, {}, {})
	_expect(flow.calls == 2 and synthetic.spin_sink != previous_sink, "B executes real integer work after production flow")
	_expect(not flow.left_seen and not flow.right_seen and synthetic.input_changes == 0, "B injects no content input")
	_expect(is_equal_approx(flow.received_delta, 1.0 / 72.0), "both arms preserve delta")
	synthetic.retire(registry)
	var invalid := Fixture.new()
	_expect(not invalid.install(scene, registry, "A", 1), "A synthetic contamination rejected")
	_expect(not invalid.install(scene, registry, "B", -1), "negative synthetic work rejected")
	_expect(not invalid.install(scene, registry, "unknown", 0), "unknown arm rejected")
	if _failures == 0:
		print("stutter_m2_content_counters_smoke: ok")
	quit(0 if _failures == 0 else 1)
