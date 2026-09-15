extends RefCounted

const FORM_SKILLS := {
	"horn_strawberry": ["horn_strawberry_horn_charge", "horn_strawberry_field", "horn_strawberry_eat", "horn_strawberry_bomb"],
	"odins_eye": ["odins_eye_dark_swamp"],
	"baekrin_mount": [], # Both displayed mount sockets are sealed.
}

const Reader := preload("res://scripts/core/battle_scene_owner_reader.gd")

# Called only by the wide Stage 1 HUD collision event, after reflection.
func resolve(obstacle_id: String, last_hit_by: String, context: Dictionary, deps: Dictionary) -> Dictionary:
	var result := {"applied": [], "snapshot": {}}
	if not bool(context.get("combat_phase_active", false)):
		return result
	var hits: Object = deps.get("hud_obstacle_hit_state")
	var now := int(context.get("current_msec", Time.get_ticks_msec()))
	if last_hit_by not in ["player", "boss"] or (hits != null and not hits.can_apply_payload(obstacle_id, now)):
		if hits != null:
			hits.record_payload(obstacle_id, now, result)
		return result
	var form := str(context.get("hud_skill_form", ""))
	var skill_state: Object = deps.get("skill_state")
	match obstacle_id:
		"player_gauge":
			if last_hit_by == "boss":
				result.snapshot["special_gauge"] = float(context.get("special_gauge_max", 500.0))
				if skill_state != null:
					skill_state.reset_cooldowns()
				for name in FORM_SKILLS.get(form, []):
					_reset_form_skill(str(name), deps)
				result.applied.append("player_gauge")
		"player_dash":
			if last_hit_by == "boss" and deps.get("dash_state") != null:
				deps.dash_state.refill_tokens()
				result.applied.append("player_dash")
		"boss_orb":
			if last_hit_by == "player" and deps.get("ai_state") != null:
				deps.ai_state.refill_dash_tokens()
				result.applied.append("boss_orb")
		_:
			if obstacle_id.begins_with("skill_orb_") and last_hit_by == "boss":
				var index := _slot_index(obstacle_id, "skill_orb_")
				if not form.is_empty():
					var form_skills: Array = FORM_SKILLS.get(form, [])
					if index >= 0 and index < form_skills.size() and _reset_form_skill(str(form_skills[index]), deps):
						result.applied.append("skill:" + str(form_skills[index]))
					if hits != null:
						hits.record_payload(obstacle_id, now, result)
					return result
				var config: Object = deps.get("skill_config")
				var snapshot: Dictionary = config.get_snapshot() if config != null else {}
				var skills: Array = snapshot.get("equipped_skills", [])
				var locked: Array = context.get("hud_locked_skill_slots", [])
				var name := str(skills[index]) if index >= 0 and index < skills.size() else ""
				var nimbus: Object = deps.get("smasher_nimbus_ride_state")
				var sealed: bool = nimbus != null and nimbus.is_sealing_skill(name)
				if not name.is_empty() and index not in locked and not sealed and skill_state != null:
					skill_state.reset_slot_cooldown(name)
					result.applied.append("skill:" + name)
			elif obstacle_id.begins_with("item_slot_"):
				var index := _slot_index(obstacle_id, "item_slot_")
				var runtime: Object = deps.get("active_item_runtime")
				var owner: Object = deps.get("owner")
				var slots: Array = Reader.get_array(owner, "active_item_slots")
				if index >= 0 and index < slots.size() and slots[index] is Dictionary and not slots[index].is_empty() and runtime != null:
					if _use_item(runtime, index, owner, deps.get("registry"), context.get("ball_snapshot", {}), result.snapshot):
						result.applied.append("item_slot_%d" % index)
			elif obstacle_id.begins_with("boss_card_"):
				if last_hit_by == "player":
					for obstacle in context.get("hud_obstacles", []):
						if str(obstacle.get("id", "")) != obstacle_id:
							continue
						var registry: Object = deps.get("registry")
						var key := str(obstacle.get("cooldown_key", ""))
						var state: Object = registry.get_cached_instance(key) if registry != null and not key.is_empty() else null
						var skill_id := str(obstacle.get("skill_id", ""))
						if state != null and state.has_method("reset_slot_cooldown") and state.reset_slot_cooldown(skill_id):
							result.applied.append("boss_skill:" + skill_id)
						break
	if hits != null:
		hits.record_payload(obstacle_id, now, result)
	return result


func _reset_form_skill(name: String, deps: Dictionary) -> bool:
	var mythic: Object = deps.get("mythic_item_runtime")
	var state: Object = mythic.get(name + "_state") if mythic != null else null
	if state == null or not state.has_method("reset_cooldown"):
		return false
	state.reset_cooldown()
	return true


func _slot_index(id: String, prefix: String) -> int:
	var suffix := id.trim_prefix(prefix)
	return int(suffix) if suffix.is_valid_int() else -1


# Input-use effects read/write the real scene owner. Expose this frame's current
# snapshot for that synchronous call, then carry its writes back through the
# ordinary frame result. This preserves gauge/velocity effects (GRT-049) while
# inventory consumption and throw-controller state retain their original owners.
func _use_item(runtime: Object, index: int, owner: Object, registry: Object, snapshot: Dictionary, changed: Dictionary) -> bool:
	var previous: Dictionary = {}
	for key in snapshot:
		var current: Variant = owner.get(key)
		if current == null:
			continue # Frame-local interpolation/limit keys have no scene property.
		previous[key] = current
		owner.set(key, snapshot[key])
	var used: bool = runtime.use_slot(index, owner, registry)
	for key in previous:
		var value: Variant = owner.get(key)
		if used and value != snapshot[key]:
			changed[key] = value
		owner.set(key, previous[key])
	return used
