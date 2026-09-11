extends "res://tests/battle_boot_resource_prewarm_smoke.gd"


# Run the P2 production step independently of the broader boot smoke's
# unrelated perk-overlay baseline. The same assertions remain in that suite.
func _run() -> void:
	_verify_boot_warmup_result_step_uses_result_prewarm_signature()
	if _failures.is_empty():
		print("result_texture_loading_barrier_fixture: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
