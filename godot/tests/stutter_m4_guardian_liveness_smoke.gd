extends "res://tests/lingpet_solar_bolt_skill_smoke.gd"

# The full inherited Solar Bolt smoke additionally pins an obsolete icon name.
# This executes its unchanged GRT-016 production gate/host counterproof directly;
# the unrelated full-smoke failure remains reported separately.
func _init() -> void:
	_verify_pending_refire_survives_idle_update_gate()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stutter_m4_guardian_liveness_smoke: ok")
	quit(0 if _failures.is_empty() else 1)
