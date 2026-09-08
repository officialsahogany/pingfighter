extends SceneTree

# 배치 V5 — stage5 홍련 화염 호스트의 냉간 진입 / 정상 상태 CPU 프레임 비용.
#
# 재는 것.
#   cold_prewarm    프리웜 1회. 전용 화염 연료 굽기(192x192)와 공유 굽기 두
#                   개가 여기서 전부 돈다. 이 값이 부트 스텝의 예산이다.
#   cold_entry      갓 만든 호스트의 첫 sync_state. 자식 노드 3겹 생성 포함.
#   steady_mean     프리웜·자식 생성이 끝난 뒤 sync_state 의 프레임당 평균.
#
# 경계를 정직하게 적는다. 이 프로브는 CPU 쪽(_apply_state + 노드 구축)만
# 잰다. GPU 필 비용은 실창 캡처 레인의 몫이다. 그리고 Node2D 는
# queue_redraw 없이는 한 번만 그리므로 1프레임 표본은 냉간 아티팩트다
# (그래서 steady 는 여러 프레임 평균으로 낸다).

const ChargeHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_charge_fx_host.gd")
const TrailHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_trail_fx_host.gd")
const BurstHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_burst_fx_host.gd")

const STEADY_FRAMES := 120
# 냉간 진입 상한. 전환 프레임을 통째로 잡아먹지 않는지 보는 안전망이지,
# 성능 목표치가 아니다.
const COLD_ENTRY_BUDGET_USEC := 60000
const STEADY_BUDGET_USEC := 900

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# 굽기는 static 캐시라 프로세스당 첫 호출만 실비용이다. V5 가 새로 추가한
	# 것은 flame core 하나뿐이므로, 합계에 묻히지 않게 셋을 따로 잰다.
	var bake_flame_usec: int = _timed(func() -> void:
		ChargeHost._get_flame_core_texture()
	)
	var bake_heat_usec: int = _timed(func() -> void:
		ChargeHost._get_heat_texture()
	)
	var bake_ring_usec: int = _timed(func() -> void:
		ChargeHost._get_dragon_ring_texture()
	)

	# 프리웜은 프로세스당 한 번만 유효하다(static 캐시). 첫 호출을 잰다.
	var prewarm_start: int = Time.get_ticks_usec()
	ChargeHost.prewarm_assets()
	TrailHost.prewarm_assets()
	BurstHost.prewarm_assets()
	var cold_prewarm_usec: int = Time.get_ticks_usec() - prewarm_start
	print(
		"stage5_hongryun_inferno_flame_frame_cost_probe: bake flame_core(NEW)=%dus shared_heat=%dus dragon_ring=%dus | prewarm_after_bakes=%dus"
		% [bake_flame_usec, bake_heat_usec, bake_ring_usec, cold_prewarm_usec]
	)

	var canvas := Node2D.new()
	get_root().add_child(canvas)
	await process_frame

	var charge: Node2D = ChargeHost.new()
	canvas.add_child(charge)
	var trail: Node2D = TrailHost.new()
	canvas.add_child(trail)
	var burst: Node2D = BurstHost.new()
	canvas.add_child(burst)
	await process_frame

	# 냉간 진입. 자식 3겹이 아직 없는 상태의 첫 sync_state.
	var charge_cold: int = _timed(func() -> void:
		charge.sync_state(_charge_state(0.05), true)
	)
	var trail_cold: int = _timed(func() -> void:
		trail.sync_state(_trail_state(Vector2(200.0, 300.0), 0.1), true)
	)
	var burst_cold: int = _timed(func() -> void:
		burst.trigger_burst(Vector2(380.0, 375.0), false, 1.0, 1.0)
	)
	await process_frame

	# 정상 상태. 값이 매 프레임 달라지도록 ratio / 위치를 굴린다.
	var charge_total := 0
	var trail_total := 0
	for frame_index in range(STEADY_FRAMES):
		var t: float = float(frame_index) / float(STEADY_FRAMES)
		charge_total += _timed(func() -> void:
			charge.sync_state(_charge_state(t), true)
		)
		trail_total += _timed(func() -> void:
			trail.sync_state(_trail_state(Vector2(120.0 + t * 500.0, 300.0), t * 4.0), true)
		)
		await process_frame

	var charge_steady: float = float(charge_total) / float(STEADY_FRAMES)
	var trail_steady: float = float(trail_total) / float(STEADY_FRAMES)

	charge.sync_state({}, false)
	trail.sync_state({}, false)
	burst.tear_down(false)
	await process_frame
	canvas.queue_free()
	await process_frame

	print(
		"stage5_hongryun_inferno_flame_frame_cost_probe: prewarm_excl_bakes=%dus cold_entry charge=%dus trail=%dus burst=%dus | steady_mean charge=%.1fus trail=%.1fus over %d frames"
		% [
			cold_prewarm_usec,
			charge_cold,
			trail_cold,
			burst_cold,
			charge_steady,
			trail_steady,
			STEADY_FRAMES,
		]
	)

	_expect(
		charge_cold < COLD_ENTRY_BUDGET_USEC,
		"charge cold entry %dus exceeded the %dus budget" % [charge_cold, COLD_ENTRY_BUDGET_USEC]
	)
	_expect(
		trail_cold < COLD_ENTRY_BUDGET_USEC,
		"trail cold entry %dus exceeded the %dus budget" % [trail_cold, COLD_ENTRY_BUDGET_USEC]
	)
	_expect(
		burst_cold < COLD_ENTRY_BUDGET_USEC,
		"burst cold entry %dus exceeded the %dus budget" % [burst_cold, COLD_ENTRY_BUDGET_USEC]
	)
	_expect(
		charge_steady < float(STEADY_BUDGET_USEC),
		"charge steady mean %.1fus exceeded the %dus budget" % [charge_steady, STEADY_BUDGET_USEC]
	)
	_expect(
		trail_steady < float(STEADY_BUDGET_USEC),
		"trail steady mean %.1fus exceeded the %dus budget" % [trail_steady, STEADY_BUDGET_USEC]
	)

	if _failures.is_empty():
		print("stage5_hongryun_inferno_flame_frame_cost_probe: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _timed(body: Callable) -> int:
	var start: int = Time.get_ticks_usec()
	body.call()
	return Time.get_ticks_usec() - start


func _charge_state(ratio: float) -> Dictionary:
	return {
		"phase_active": true,
		"ball_pos": Vector2(380.0, 375.0),
		"render_scale": 1.0,
		"charge_ratio": ratio,
		"enraged": false,
		"quality_scale": 1.0,
	}


func _trail_state(head_pos: Vector2, elapsed: float) -> Dictionary:
	return {
		"phase_active": true,
		"head_pos": head_pos,
		"render_scale": 1.0,
		"trail_elapsed_sec": elapsed,
		"enraged": false,
		"quality_scale": 1.0,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
