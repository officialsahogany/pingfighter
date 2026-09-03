extends SceneTree

const ActiveItemEffectActionFacade := preload(
	"res://scripts/items/active_item_effect_action_facade.gd"
)
const BattleBootResourcePrewarmController := preload(
	"res://scripts/core/battle_boot_resource_prewarm_controller.gd"
)
const BattleSceneState := preload("res://scripts/core/battle_scene_state.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const LingpetAcquireCutinOverlayHost := preload(
	"res://scripts/hud/lingpet_acquire_cutin_overlay_host.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")

const TARGET_PET_ID := "lunabi"
const PREWARM_MAX_FRAMES := 3600


class ProbeOwner:
	extends Node2D
	var scene_state := BattleSceneState.new()
	var extra := {
		"ai_mode": "champion",
		"selected_character_type": "smasher",
	}

	func _init() -> void:
		scene_state.reset()
		scene_state.set_value("player_pos", Vector2(380.0, 675.0))

	func _get(property: StringName) -> Variant:
		var key := str(property)
		return scene_state.get_value(key) if scene_state.has_key(key) else extra.get(key, null)

	func _set(property: StringName, value: Variant) -> bool:
		var key := str(property)
		if scene_state.has_key(key):
			scene_state.set_value(key, value)
		else:
			extra[key] = value
		return true


class SoulSummonRuntimePerkState:
	extends RefCounted

	func get_runtime_skill_level(skill_id: String) -> int:
		return 1 if skill_id in [
			CommonSkillCatalog.SOUL_SUMMON_ART_ID,
			CommonSkillCatalog.SOUL_SUMMON_ART_UNLOCK_ID,
		] else 0


class ProbeRegistry:
	extends RefCounted
	var runtime: Object = null
	var host: Object = null
	var perk_state: Object = SoulSummonRuntimePerkState.new()
	var host_create_usec := 0

	func get_instance(key: String) -> Object:
		match key:
			"lingpet_egg_runtime":
				return runtime
			"runtime_perk_state":
				return perk_state
			"lingpet_acquire_cutin_overlay_host":
				if host == null:
					var started := Time.get_ticks_usec()
					host = LingpetAcquireCutinOverlayHost.new()
					host_create_usec = Time.get_ticks_usec() - started
				return host
		return null

	func get_cached_instance(key: String) -> Object:
		match key:
			"lingpet_egg_runtime":
				return runtime
			"runtime_perk_state":
				return perk_state
			"lingpet_acquire_cutin_overlay_host":
				return host
		return null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var registry := ProbeRegistry.new()
	var runtime_started := Time.get_ticks_usec()
	registry.runtime = LingpetEggRuntime.new()
	var runtime_new_usec := Time.get_ticks_usec() - runtime_started
	var owner := _build_owner()
	registry.runtime.update(0.0, owner, registry)

	var facade := ActiveItemEffectActionFacade.new()
	var cold_started := Time.get_ticks_usec()
	var cold_accepted := facade.activate_lingpet_egg(null, owner, registry, null)
	var cold_activate_usec := Time.get_ticks_usec() - cold_started
	var selected_pet_id := str(registry.runtime.get_item_egg_pet_id())
	if selected_pet_id == "":
		selected_pet_id = str(registry.runtime.get_snapshot().get("pet_id", ""))
	print(
		"feedback22_ec_guardian_egg_cold_entry_probe: before ",
		"runtime_new_ms=%.3f activate_ms=%.3f host_new_ms=%.3f accepted=%s pet=%s" % [
			float(runtime_new_usec) / 1000.0,
			float(cold_activate_usec) / 1000.0,
			float(registry.host_create_usec) / 1000.0,
			str(cold_accepted),
			selected_pet_id,
		]
	)
	if not cold_accepted or registry.host == null or selected_pet_id == "":
		push_error("feedback22_ec_guardian_egg_cold_entry_probe: cold production call did not deploy")
		owner.free()
		quit(1)
		return

	var prewarm_started := Time.get_ticks_usec()
	var loading_owner := BattleBootResourcePrewarmController.new()
	loading_owner.battle_guardian_egg_cutin_prewarm_pet_ids = [selected_pet_id]
	var max_step_usec := 0
	var prewarm_steps := 0
	var prewarm_done := false
	while prewarm_steps < PREWARM_MAX_FRAMES:
		var visual_index := int(registry.host.get("_pet_texture_prewarm_index"))
		var visual_key := "reconstruction_mask"
		if visual_index >= 0 and visual_index < registry.host.CUTIN_PREWARM_VISUAL_KEYS.size():
			visual_key = str(registry.host.CUTIN_PREWARM_VISUAL_KEYS[visual_index])
		var step_started := Time.get_ticks_usec()
		prewarm_done = bool(loading_owner._prewarm_guardian_egg_cutin_assets_step(
			Callable(registry, "get_instance")
		))
		var step_usec := Time.get_ticks_usec() - step_started
		max_step_usec = maxi(max_step_usec, step_usec)
		if step_usec >= 10_000 or prewarm_done:
			print(
				"feedback22_ec_guardian_egg_cold_entry_probe: prewarm_step ",
				"index=%d visual=%s elapsed_ms=%.3f done=%s" % [
					visual_index,
					visual_key,
					float(step_usec) / 1000.0,
					str(prewarm_done),
				]
			)
		prewarm_steps += 1
		if prewarm_done:
			break
		await process_frame
	var prewarm_wall_usec := Time.get_ticks_usec() - prewarm_started
	print(
		"feedback22_ec_guardian_egg_cold_entry_probe: prewarm ",
		"steps=%d wall_ms=%.3f max_step_ms=%.3f done=%s" % [
			prewarm_steps,
			float(prewarm_wall_usec) / 1000.0,
			float(max_step_usec) / 1000.0,
			str(prewarm_done),
		]
	)
	if not prewarm_done:
		push_error("feedback22_ec_guardian_egg_cold_entry_probe: pet asset prewarm did not finish")
		owner.free()
		quit(1)
		return

	var warm_runtime := LingpetEggRuntime.new()
	var warm_owner := _build_owner()
	registry.runtime = warm_runtime
	warm_runtime.update(0.0, warm_owner, registry)
	var warm_started := Time.get_ticks_usec()
	var warm_accepted := facade.activate_lingpet_egg(null, warm_owner, registry, null)
	var warm_activate_usec := Time.get_ticks_usec() - warm_started
	print(
		"feedback22_ec_guardian_egg_cold_entry_probe: after ",
		"activate_ms=%.3f accepted=%s pet=%s" % [
			float(warm_activate_usec) / 1000.0,
			str(warm_accepted),
			str(warm_runtime.get_snapshot().get("pet_id", "")),
		]
	)
	owner.free()
	warm_owner.free()
	if not warm_accepted:
		push_error("feedback22_ec_guardian_egg_cold_entry_probe: warm production call did not deploy")
		quit(1)
		return
	print("feedback22_ec_guardian_egg_cold_entry_probe: ok")
	quit(0)


func _build_owner() -> ProbeOwner:
	var owner := ProbeOwner.new()
	var owned: Array[String] = []
	for pet_id_value in LingpetCatalog.get_pet_ids():
		var pet_id := str(pet_id_value)
		if pet_id != TARGET_PET_ID:
			owned.append(pet_id)
	owner.set("lingpet_owned_pet_ids", owned)
	owner.set("owned_lingpet_ids", owned.duplicate())
	owner.set("owned_ringpet_ids", owned.duplicate())
	owner.set("lingpet_slots", ["maribo", "", ""])
	owner.set("ringpet_slots", ["maribo", "", ""])
	owner.set("lingpet_slot_pet_ids", ["maribo", "", ""])
	owner.set("ringpet_slot_pet_ids", ["maribo", "", ""])
	owner.set("lingpet_active_slot_index", 0)
	owner.set("ringpet_active_slot_index", 0)
	return owner
