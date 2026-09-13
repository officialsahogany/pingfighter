extends RefCounted

# Combat-only consumption. Never included in the personal guardian save.
static func capture(runtime: Object) -> Dictionary:
	if runtime == null or not runtime.is_guest_companion_active(): return {}
	var persistence: Object = runtime.get("_companion_skill_persistence")
	var skills: Dictionary = persistence.build_store_snapshot()
	skills.state_by_pet_id["monkeyring"] = persistence.build_persistent_snapshot(
		runtime.get("_companion_skill_states"), runtime.get("_current_profile").active_skill_ids)
	return {"version": 1, "skills": skills, "elapsed": float(runtime.get("_guardian_active_elapsed")),
		"warning": int(runtime.get("_duration_warning_stage"))}


static func validate(data: Dictionary) -> bool:
	return data.get("version") == 1 and data.get("skills") is Dictionary \
		and data.skills.get("state_by_pet_id") is Dictionary \
		and data.skills.state_by_pet_id.get("monkeyring") is Dictionary \
		and typeof(data.get("elapsed")) in [TYPE_FLOAT, TYPE_INT] and float(data.elapsed) >= 0.0 \
		and typeof(data.get("warning")) == TYPE_INT


static func restore(data: Dictionary, runtime: Object, owner: Object, registry: Object) -> bool:
	if not validate(data) or runtime == null or not runtime.is_guest_companion_active(): return false
	var persistence: Object = runtime.get("_companion_skill_persistence")
	if not persistence.restore_store_snapshot(data.skills): return false
	if not persistence.restore_current("monkeyring", runtime.get("_companion_skill_states"), runtime.get("_current_profile").active_skill_ids): return false
	runtime.set("_guardian_active_elapsed", float(data.elapsed))
	runtime.set("_duration_warning_stage", int(data.warning))
	runtime.call("_invalidate_runtime_snapshot_cache")
	runtime.call("_sync_owner", owner, registry)
	return true
