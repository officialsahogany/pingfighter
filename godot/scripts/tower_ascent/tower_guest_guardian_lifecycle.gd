extends RefCounted

const Guest := preload("res://scripts/lingpet/lingpet_guest_companion_state.gd")


static func begin_battle(run_state: Object, owner: Object, registry: Object) -> bool:
	if run_state == null or not run_state.has_started() or registry == null:
		return false
	var receipt: Dictionary = run_state.guest_guardian
	if receipt.get("status", "") not in ["pending", "active"]:
		return false
	var runtime: Object = registry.get_instance("lingpet_egg_runtime")
	if runtime == null or not runtime.begin_guest_companion(owner, registry, Guest.SPEC):
		return false
	run_state.guest_guardian = {"pet_id": "monkeyring", "status": "active"}
	return true


static func finish_battle(run_state: Object, owner: Object, registry: Object, run_ended: bool = false) -> bool:
	if run_state == null:
		return false
	if run_state.guest_guardian.status != "active" and not run_ended:
		return false
	# Empty/pending receipts have no live guest to release. In particular, run
	# settlement must not instantiate a guardian for a run which never had one.
	if run_state.guest_guardian.status != "active":
		run_state.guest_guardian = {"pet_id": "", "status": ""}
		return true
	var runtime: Object = registry.get_cached_instance("lingpet_egg_runtime") if registry != null and registry.has_method("get_cached_instance") else null
	if runtime != null:
		runtime.end_guest_companion(owner, registry)
	run_state.guest_guardian = {"pet_id": "", "status": ""}
	return true
