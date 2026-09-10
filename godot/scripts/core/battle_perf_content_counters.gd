extends RefCounted

# Cumulative integers only at production event ingress. No ring, clock, RNG,
# collection or registry lookup is needed to observe content with LOG+SAMPLES.
static var boss_casts := 0
static var vfx_spawns := 0
static var paddle_contacts := 0
static var particle_host_activations := 0
static var particle_host_retirements := 0
static var particle_host_peak := 0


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
	}


static func begin_window() -> void:
	particle_host_peak = active_hosts()
