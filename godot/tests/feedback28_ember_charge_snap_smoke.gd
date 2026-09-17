extends SceneTree

# 피드백28 A8·C9(2026-09-17) 층 전환 불씨 충전 연출.
# A8 불씨는 느리게 떠서 빠르게 자기 받침에 꽂힌다(ease-in, 착지 핸들은 받침 아래). 옛 sine in-out + 받침 위 핸들은
#    비행 마지막 40% 를 HUD 줄을 따라 빈 받침 위에서 머뭇거려 "다 왔는데 안 켜진다 / 빈 받침에 불씨"로 보였다.
#    도착 헤일로와 받침 점등(arrived)은 같은 순간이다.
# C9 최대치 +1 층(3층·6층): 새 받침 공개가 구간 첫 샘플에서 먼저 열리고, 출발 들림·발광은 공개 창(charge_start_sec)
#    뒤에 시작한다. 옛 코드는 공개를 창 절반 뒤에 열고 발광은 0초부터라 순서가 뒤집혀 보였다.
const Charge := preload("res://scripts/tower_ascent/tower_ascent_floor_ember_charge.gd")
const Host := preload("res://scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const HudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")

const VIEW := Rect2(0, 0, 1334, 750)
const ORIGIN := Vector2(1200.0, 600.0)

var _failures: Array[String] = []


class AudioProbe extends RefCounted:
	var collects := 0
	var reveals := 0
	func play_starpoint_collect() -> void:
		collects += 1
	func play_gauge_full() -> void:
		reveals += 1


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Pieces.prewarm()
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host: Node2D = Host.new()
	host.attach(canvas)
	var warm_frames := 0
	while not host.prewarm() and warm_frames < 240:
		await process_frame
		warm_frames += 1
	_expect(host.is_prewarmed(), "host prewarmed (%d frames)" % warm_frames)
	if host.is_prewarmed():
		_flight_snaps_into_its_socket(host)
		_reveal_first_then_charge(host)
	host.tear_down(true)
	canvas.queue_free()
	await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_ember_charge_snap_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _hud_row() -> void:
	Row.last_player_layout = {"anchor": Vector2(879.0, 25.6), "direction": -1.0, "pitch": 33.5, "height": 22.0, "socket_center_y": 34.0}
	Row.last_player_frame = Engine.get_process_frames()


func _make(count: int, max_bonus: int, projection: Object, audio: Object) -> Charge:
	_hud_row()
	var charge := Charge.new()
	charge.prepare(3, count, 2, 7 + max_bonus, ORIGIN, max_bonus)
	charge.begin(2 + count, projection, audio, Vector2(380, 20), 7 + max_bonus if max_bonus > 0 else -1)
	return charge


func _flight_snaps_into_its_socket(host: Node2D) -> void:
	var charge := _make(4, 0, null, null)
	var model: Dictionary = charge.get_visual_model()
	var target: Vector2 = model.targets[0]
	var depart: float = float(model.arrival_times[0]) - Tuning.EMBER_CHARGE_FLIGHT
	var pitch: float = float(Row.last_player_layout.pitch)
	_expect(Host.FLIGHT_EASE == Tween.EASE_IN and Host.FLIGHT_TRANS == Tween.TRANS_QUAD, "flight easing accelerates into the socket (ease-in)")
	# 시간 60% 지점: 아직 받침 근처(1.5칸 안)에 오지 않았다(옛 in-out 은 이미 줄 위에서 머뭇거림).
	charge.sample(depart + Tuning.EMBER_CHARGE_FLIGHT * 0.6)
	host.sync(model, VIEW, false)
	var at_60: Vector2 = host.flames[0].position
	_expect(host.flames[0].visible and at_60.distance_to(target) > pitch * 1.5, "at 60%% of the flight the flame is still away from the row (dist %.0f)" % at_60.distance_to(target))
	# 시간 90%: 마지막 스냅 직전. 자기 받침 아래쪽(줄 아래)에서 들어오고 옆 받침 위에 있지 않다.
	charge.sample(depart + Tuning.EMBER_CHARGE_FLIGHT * 0.9)
	host.sync(model, VIEW, false)
	var at_90: Vector2 = host.flames[0].position
	_expect(at_90.distance_to(target) < pitch * 3.0 and at_90.y >= target.y + pitch * 0.5 and absf(at_90.x - target.x) < pitch * 1.5, "at 90%% the flame closes on its own socket from below (pos %s target %s)" % [at_90, target])
	var away := 0
	for step in range(1, 40):
		charge.sample(depart + Tuning.EMBER_CHARGE_FLIGHT * float(step) / 40.0)
		host.sync(model, VIEW, false)
		var pos: Vector2 = host.flames[0].position
		if pos.y < target.y + pitch * 1.5 and absf(pos.x - target.x) > pitch * 0.9:
			away += 1
	_expect(away == 0, "the flame never glides along the row over other sockets (%d samples)" % away)
	# 도착 순간: 비행 소거 + 헤일로 + arrived 동시에.
	charge.sample(float(model.arrival_times[0]) - 0.01)
	host.sync(model, VIEW, false)
	_expect(host.flames[0].visible and model.arrived[0] == 0 and not host.halos[0].visible, "one frame before arrival: still flying, socket not lit")
	charge.sample(float(model.arrival_times[0]) + 0.005)
	host.sync(model, VIEW, false)
	_expect(not host.flames[0].visible and model.arrived[0] == 1 and host.halos[0].visible and host.halos[0].position == target, "at arrival the flame vanishes, the socket lights and the halo pops in the same frame")
	charge.clear()
	host.tear_down()


func _reveal_first_then_charge(host: Node2D) -> void:
	var projection := HudProjection.new()
	var audio := AudioProbe.new()
	var charge := _make(4, 1, projection, audio)
	var model: Dictionary = charge.get_visual_model()
	_expect(is_equal_approx(float(model.charge_start_sec), Tuning.EMBER_MAX_REVEAL_SEC), "charge presentation starts after the reveal window (%.2f)" % float(model.charge_start_sec))
	_expect(projection.player_max == 7 and audio.reveals == 0, "before sampling the HUD holds the old max")
	charge.sample(0.0)
	host.sync(model, VIEW, false)
	_expect(bool(model.max_revealed) and projection.player_max == 8 and audio.reveals == 1, "first sample opens the new socket (reveal first)")
	_expect(host.playing and not host.launch_glow.visible and host.badge.visible and is_equal_approx(host.badge.position.y, ORIGIN.y), "during the reveal window no launch glow and no lift yet")
	charge.sample(Tuning.EMBER_MAX_REVEAL_SEC * 0.5)
	host.sync(model, VIEW, false)
	_expect(not host.launch_glow.visible and is_equal_approx(host.badge.position.y, ORIGIN.y) and host.flight_count() == 0, "mid reveal: still no charge presentation")
	charge.sample(Tuning.EMBER_MAX_REVEAL_SEC + Tuning.EMBER_CHARGE_LEAD * 0.5)
	host.sync(model, VIEW, false)
	_expect(host.launch_glow.visible and host.badge.position.y < ORIGIN.y - 1.0, "after the reveal window the lift and launch glow begin")
	_expect(audio.collects == 0 and projection.player_current == 2, "no ember arrives before its flight")
	charge.sample(float(model.arrival_times[0]) + 0.01)
	host.sync(model, VIEW, false)
	_expect(projection.player_current == 3 and audio.collects == 1, "first refill lands after reveal + lead + flight")
	# 최대치만 늘고 비행이 없는 구간(count 0): 소용돌이도 공개 뒤에.
	var only_max := _make(0, 1, HudProjection.new(), AudioProbe.new())
	var only_model: Dictionary = only_max.get_visual_model()
	only_max.sample(0.1)
	host.tear_down()
	host.sync(only_model, VIEW, false)
	_expect(host.playing and not host.swirl_active and not host.launch_glow.visible, "max-only segment: no swirl during the reveal window")
	only_max.sample(Tuning.EMBER_MAX_REVEAL_SEC + 0.1)
	host.sync(only_model, VIEW, false)
	_expect(host.swirl_active and host.launch_glow.visible, "max-only segment: swirl and glow start after the reveal")
	charge.clear()
	only_max.clear()
	host.tear_down()
