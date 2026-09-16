extends RefCounted

# Cumulative integers only at production event ingress. No ring, clock, RNG,
# collection or registry lookup is needed to observe content with LOG+SAMPLES.
static var boss_casts := 0
static var vfx_spawns := 0
static var paddle_contacts := 0
static var particle_host_activations := 0
static var particle_host_retirements := 0
static var particle_host_peak := 0
# 플레이어 패들 히트 기력 진단(2026-09-17 실플레이 "기력 안 오름"): 히트 수·획득 합(정수)·게이트별 건너뜀 수·마지막 전후 값.
static var player_hits := 0
static var player_hit_gauge_gain_total := 0
static var player_hit_gauge_skip_drive := 0
static var player_hit_gauge_skip_power := 0
static var player_hit_gauge_skip_dash := 0
static var player_hit_gauge_skip_nimbus := 0
static var player_hit_gauge_skip_aipill := 0
static var player_hit_gauge_zero_gain := 0
static var player_hit_gauge_last_before := 0
static var player_hit_gauge_last_after := 0


static func observe_event(code: int) -> void:
	if code == 11:
		boss_casts += 1
	elif code == 15:
		vfx_spawns += 1


static func paddle_contact() -> void:
	paddle_contacts += 1


static func host_activated() -> void:
	particle_host_activations += 1
	particle_host_peak = maxi(particle_host_peak, active_hosts())


static func host_retired() -> void:
	particle_host_retirements += 1


# reason: "" = 정상 획득, drive/power/dash/nimbus/aipill = 게이트로 건너뜀, zero = 산식 결과 0.
static func player_hit_gauge(reason: String, before: float, after: float) -> void:
	player_hits += 1
	player_hit_gauge_last_before = int(before)
	player_hit_gauge_last_after = int(after)
	match reason:
		"drive":
			player_hit_gauge_skip_drive += 1
		"power":
			player_hit_gauge_skip_power += 1
		"dash":
			player_hit_gauge_skip_dash += 1
		"nimbus":
			player_hit_gauge_skip_nimbus += 1
		"aipill":
			player_hit_gauge_skip_aipill += 1
		"zero":
			player_hit_gauge_zero_gain += 1
		_:
			player_hit_gauge_gain_total += int(maxf(0.0, after - before))


static func active_hosts() -> int:
	return particle_host_activations - particle_host_retirements


# Only called at an existing logger/fixture window boundary, never per frame.
static func snapshot() -> Dictionary:
	return {
		"boss_casts": boss_casts, "vfx_spawns": vfx_spawns,
		"paddle_contacts": paddle_contacts,
		"particle_host_activations": particle_host_activations,
		"particle_host_retirements": particle_host_retirements,
		"active_particle_hosts": active_hosts(),
		"player_hits": player_hits,
		"player_hit_gauge_gain_total": player_hit_gauge_gain_total,
		"player_hit_gauge_skip_drive": player_hit_gauge_skip_drive,
		"player_hit_gauge_skip_power": player_hit_gauge_skip_power,
		"player_hit_gauge_skip_dash": player_hit_gauge_skip_dash,
		"player_hit_gauge_skip_nimbus": player_hit_gauge_skip_nimbus,
		"player_hit_gauge_skip_aipill": player_hit_gauge_skip_aipill,
		"player_hit_gauge_zero_gain": player_hit_gauge_zero_gain,
		"player_hit_gauge_last_before": player_hit_gauge_last_before,
		"player_hit_gauge_last_after": player_hit_gauge_last_after,
	}


static func begin_window() -> void:
	particle_host_peak = active_hosts()
