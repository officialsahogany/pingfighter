extends "res://tests/battle_boot_resource_prewarm_smoke.gd"


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_seed_lingpet_skillcard_texture_cache()
	var initial := BattleBootResourcePrewarmController.new()
	initial.prewarm_stage_runtime_resources(FakeOwner.new(), Callable(self, "_get_module"))
	# Reuse the production dispatch assertions independently of the repository's
	# unrelated runtime-perk-overlay stage-number baseline failures.
	_verify_stage2_staged_playfield_prewarm()
	_cleanup()
	await process_frame
	if _failures.is_empty():
		print("l1_stage2_dispatch_smoke: ok")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)
