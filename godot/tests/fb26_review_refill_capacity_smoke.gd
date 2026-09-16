extends SceneTree

# 코덱스 리뷰(c5854949d, 2026-09-16) 수리 3건:
# 1) 3·6층 전량 회복 비행이 효과 호스트 상한(옛 4)에 잘려 5개째부터 비행·도착이 사라졌다 → 상한 = EMBER_CAP(12).
#    실제 호스트로 7개(1/7 → 8/8)·12개 비행과 스킵을 돌려 전부 나는지 판정한다.
# 2) "MAX+1" 배지가 옛 "+N" 폭(2.1em)에 잘려 "MA" 만 보였다 → 문자열 실측 폭.
# 3) 백린 탑승 중 소모 2배가 툴팁 속도에 빠져 남은 시간이 2배로 보였다 → 외부 소모 배율 헬퍼를 표시 속도에도 곱한다.

const HostScript := preload("res://scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd")
const Charge := preload("res://scripts/tower_ascent/tower_ascent_floor_ember_charge.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const RunState := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const Badge := preload("res://scripts/tower_ascent/tower_floor_plaque_ember_badge_drawer.gd")
const Coordinator := preload("res://scripts/lingpet/lingpet_guardian_duration_lifecycle_coordinator.gd")
const DurationRuntime := preload("res://scripts/lingpet/lingpet_duration_runtime_state.gd")
const DurationState := preload("res://scripts/lingpet/lingpet_duration_state.gd")
const VIEW := Rect2(0, 0, 1520, 1500)

var _failures: Array[String] = []


class FakeMount extends RefCounted:
	var mounted := false
	func is_mounted() -> bool:
		return mounted


class FakeRunState extends RefCounted:
	var exempt := false
	func is_duration_drain_exempt_latched() -> bool:
		return exempt
	func get_duration_pool_max() -> float:
		return 60.0


class FakeTransition extends RefCounted:
	func is_summoning() -> bool:
		return false


func _init() -> void:
	call_deferred("run")


func run() -> void:
	Pieces.prewarm()
	await _refill_capacity()
	_badge_width()
	_mount_multiplier()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("fb26_review_refill_capacity_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _make_host(canvas: Node) -> Node2D:
	var host: Node2D = HostScript.new()
	host.attach(canvas)
	var steps := 0
	while not host.prewarm() and steps < 8:
		steps += 1
		await process_frame
	_expect(host.is_prewarmed(), "host prewarms")
	return host


func _make_model(count: int, before: int, maximum: int, max_bonus: int) -> RefCounted:
	Row.last_player_layout = {"anchor": Vector2(700.0, 30.0), "direction": -1.0, "pitch": 24.0, "height": 18.0, "socket_center_y": 38.0}
	Row.last_player_frame = Engine.get_process_frames()
	var charge: RefCounted = Charge.new()
	charge.prepare(3, count, before, maximum, Vector2(400.0, 500.0), max_bonus)
	charge.begin(before + count, null, null, Vector2(760.0, 20.0), maximum)
	return charge


func _refill_capacity() -> void:
	_expect(int(HostScript.CAPACITY) == RunState.EMBER_CAP and int(HostScript.CAPACITY) >= 12, "flight capacity covers a full refill to the ember cap (%d)" % int(HostScript.CAPACITY))
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host: Node2D = await _make_host(canvas)
	_expect(host.flames.size() == int(HostScript.CAPACITY) and host.halos.size() == int(HostScript.CAPACITY), "sprite pools match the capacity")
	for count in [7, 12]:
		var charge := _make_model(count, 8 - count if count == 7 else 0, 8 if count == 7 else 12, 1)
		var model: Dictionary = charge.get_visual_model()
		_expect(int(model.count) == count and model.targets.size() == count and model.arrival_times.size() == count, "model requests %d flights" % count)
		var times: PackedFloat32Array = model.arrival_times
		# 비행체마다: 비행 중간에 그 불씨가 날고 있고(옛 상한 4 에선 5개째부터 없었다), 도착 직후 그 자리 헤일로가 켜진다.
		for index in range(count):
			if index >= host.flames.size():
				_expect(false, "host has no sprite for ember %d of %d (pool %d)" % [index + 1, count, host.flames.size()])
				break
			charge.sample(float(times[index]) - Tuning.EMBER_CHARGE_FLIGHT * 0.5)
			host.sync(model, VIEW, false)
			_expect(host.playing and bool(host.flames[index].visible), "ember %d of %d is airborne mid-flight" % [index + 1, count])
			charge.sample(float(times[index]) + 0.05)
			host.sync(model, VIEW, false)
			_expect(not bool(host.flames[index].visible) and bool(host.halos[index].visible), "ember %d of %d lands with its arrival halo" % [index + 1, count])
		# 마지막 도착 직후: 비행 0, 헤일로가 마지막 것들.
		charge.sample(float(times[count - 1]) + 0.05)
		host.sync(model, VIEW, false)
		_expect(host.flight_count() == 0 and host.halo_count() >= 1, "%d embers all arrive (flights %d halos %d)" % [count, host.flight_count(), host.halo_count()])
		_expect(charge.model.arrived.count(1) == count, "model recorded %d arrivals (%d)" % [count, charge.model.arrived.count(1)])
		charge.sample(Tuning.floor_ember_charge_duration(count, 1) + 0.01)
		host.sync(charge.get_visual_model(), VIEW, false)
		_expect(not bool(charge.model.active), "segment closes after %d flights" % count)
		host.tear_down()
	# 스킵: 7개 비행 중 스킵 → 비행 0, 마지막 헤일로 1, 도착 전부 기록.
	var skip_charge := _make_model(7, 1, 8, 1)
	var skip_model: Dictionary = skip_charge.get_visual_model()
	skip_charge.sample(float(skip_model.arrival_times[2]) - 0.1)
	host.sync(skip_model, VIEW, false)
	_expect(host.flight_count() >= 3, "pre-skip: several of seven flights are airborne (%d)" % host.flight_count())
	skip_charge.skip()
	host.sync(skip_model, VIEW, false)
	_expect(bool(skip_model.skipped) and host.flight_count() == 0 and host.halo_count() == 1, "skip with seven flights removes every flight and keeps one final halo (flights %d halos %d)" % [host.flight_count(), host.halo_count()])
	_expect(skip_charge.model.arrived.count(1) == 7, "skip completes all seven arrivals")
	host.tear_down()
	canvas.queue_free()
	print("FB26_REVIEW capacity=", HostScript.CAPACITY)


func _badge_width() -> void:
	var font: Font = ThemeDB.fallback_font
	for font_size in [10, 12, 16, 20]:
		var label := Badge.badge_label({"amount": 7, "max_bonus": 1})
		var width: float = Badge.badge_label_width(font, label, font_size)
		var measured: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x
		_expect(width >= measured + float(font_size) * 0.3 - 0.01, "MAX+1 badge width fits the measured string at %dpx (%.1f >= %.1f)" % [font_size, width, measured])
		var plain: float = Badge.badge_label_width(font, Badge.badge_label({"amount": 3, "max_bonus": 0}), font_size)
		_expect(plain >= float(font_size) * 2.1 - 0.01, "+N badge keeps at least the old width at %dpx" % font_size)
		_expect(width > plain, "MAX+1 is wider than +3 at %dpx" % font_size)


func _mount_multiplier() -> void:
	var coordinator: RefCounted = Coordinator.new()
	var mount := FakeMount.new()
	coordinator._mount_state = mount
	coordinator._guardian_run_state = FakeRunState.new()
	coordinator._duration_runtime_state = DurationRuntime.new()
	coordinator._guardian_transition_state = FakeTransition.new()
	_expect(is_equal_approx(coordinator.get_external_drain_multiplier("baekrin"), 1.0), "unmounted Baekrin drains at 1x")
	mount.mounted = true
	_expect(is_equal_approx(coordinator.get_external_drain_multiplier("baekrin"), 2.0), "mounted Baekrin drains at 2x")
	_expect(is_equal_approx(coordinator.get_external_drain_multiplier("maribo"), 1.0), "other guardians ignore the mount")
	var rates: Dictionary = coordinator.get_duration_rates("companion", "companion", "baekrin")
	_expect(bool(rates.draining) and is_equal_approx(float(rates.drain_per_second), DurationState.DRAIN_PER_SECOND * 2.0), "tooltip drain rate doubles while mounted (%.2f)" % float(rates.drain_per_second))
	mount.mounted = false
	rates = coordinator.get_duration_rates("companion", "companion", "baekrin")
	_expect(is_equal_approx(float(rates.drain_per_second), DurationState.DRAIN_PER_SECOND), "tooltip drain rate returns to 1x after dismount")


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
