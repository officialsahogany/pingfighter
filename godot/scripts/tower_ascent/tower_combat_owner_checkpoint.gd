extends RefCounted

# Versioned, explicit ownership surface. Dotted paths stop at data owners;
# render hosts, audio, ball physics and input latches never enter this schema.
const VERSION := 1
# A live session briefly wrote this field during Sanjeok integration. Read and
# retire it without adding it to new checkpoints; event combat restarts on load.
const RETIRED_SANJEOK_OWNER := "tower_sanjeok_combat_state"
const GuestCheckpoint := preload("res://scripts/lingpet/lingpet_guest_companion_checkpoint.gd")
# Flow-owned data travels in combat_checkpoint.live_snapshot, not COMMON.
# This explicit manifest preserves version-1 owner images from older saves.
const FLOW_SNAPSHOT_HISTORY_FIELDS := {"_triumph_kindle_history": "triumph_kindle_history"}
# Borrowed live services are rebound by combat preparation, never serialized.
const FLOW_RUNTIME_EXCLUSIONS := ["_prepared_battle_registry"]


static func validate_flow_snapshot_histories(snapshot: Dictionary) -> bool:
	for key: String in FLOW_SNAPSHOT_HISTORY_FIELDS.values():
		var history: Variant = snapshot.get(key, []) # Legacy saves have no TK-1 rolls.
		if not history is Array:
			return false
		for record: Variant in history:
			if not record is Dictionary or str(record.get("node_resolution_id", "")).is_empty():
				return false
	return true


const COMMON := {
	"lingpet_egg_runtime": "_guardian_active_elapsed _duration_warning_stage",
	"dalji_vision_chosik_state": "cooldown_remaining cooldown_duration",
	"gaksital_vision_chosik_state": "cooldown_remaining cooldown_duration _rng",
	"cheongringwi_vision_chosik_state": "cooldown_remaining cooldown_duration _rng",
	"yeonmyo_vision_chosik_state": "cooldown_remaining cooldown_duration smoke_confusion_consumed",
	"molewang_vision_chosik_state": "cooldown_remaining cooldown_duration",
	"$": "special_gauge special_gauge_max chance_gems_count chance_gems_max sage_ring_count runtime_laurel_leaf_count tower_ascent_prayer_count tower_ascent_prayer_locked optimus_energy_ratio optimus_energy_initialized",
	"runtime_perk_state": "runtime_skill_levels starpoint_for_skills gold_from_perks last_selected_id last_selected_choice selected_choice_sequence item_gold_gain_multiplier item_perk_level_bonus viper_ignition_aura_active tower_spring_prayer_count tower_bag_expansion_count",
	"runtime_perk_state._fusion_runtime_state._fusion_state": "_records _next_fusion_index _revision _next_fusion_core_stabilize",
	"runtime_perk_state._fusion_runtime_state._byproduct_runtime": "_thunder_drive_active _thunder_drive_restore_effective_speed _reverb_remaining_sec _golden_trajectory_round_gold _pending_point_loss_effects",
	"runtime_perk_state._fusion_runtime_state._byproduct_runtime._returning_light_step_state": "_rolled_this_descent _last_roll_unit _trigger_count",
	"runtime_perk_state._fusion_runtime_state._byproduct_runtime._spellbreaker_guard_state": "_remaining_sec _last_roll_unit _last_skill_id _last_skill_label _trigger_count _parry_count",
	"runtime_perk_state._mystic_dice_runtime_state._state": "permanent_raw use_count eligible_offer_screen_count revision",
	"runtime_perk_state._physique_training_runtime_state._state": "acquired_counts applied_counts total_acquired_count eligible_screen_count_before_dice_exhaustion eligible_screen_count_after_dice_exhaustion revision",
	"runtime_perk_state._angel_blessing_runtime_state._state": "_rng _buff_pct _active_stage _roll_face _active_buff_ids _triggered_stages _revision",
	"runtime_perk_state._hyeonmun_charyeok_runtime_state._state": "_active _level_bonus _remaining_sec _total_duration_sec",
	"runtime_perk_state._stage_start_item_grant_state": "_processed_entries _last_result",
	"mythic_item_runtime": "inventory_items equipped_items next_inventory_id dowsing_goggles_bonus_triggered sensor_enabled sensor_cooldown_timer_frames sensor_auto_dash_tokens sensor_auto_dash_token_max sensor_auto_dash_recharge_timer_frames smartphone_cooldown_frames smartphone_last_auto_item adversity_armor_pending_invincible adversity_armor_serve_speed_boost_pending adversity_armor_invincible_timer_frames adversity_armor_invincible_total_frames adversity_armor_last_trigger_roll_pct adversity_armor_last_triggered",
	"mythic_item_runtime.revival_state": "used last_loss_type",
	"mythic_item_runtime.odins_eye_state": "active state revival_used penalty_active revival_timer_sec death_timer_sec last_loss_type last_trigger_roll_pct last_triggered revival_finalize_ready death_finalize_ready death_explosion_edge_ready death_disintegration_edge_ready death_explosion_edge_triggered death_disintegration_edge_triggered death_hide_player_paddle",
	"mythic_item_runtime.pandora_legacy_selection_state": "pending_choices active items selected_index timer_frames last_trigger_roll_pct last_triggered",
	"mythic_item_runtime.horn_strawberry_mask_state": "active state transform_timer_sec event_timer_sec used_this_stage transform_duration_sec paddle_size_bonus_pct eat_paddle_growth_bonus_pct",
	"mythic_item_runtime.horn_strawberry_bomb_state": "thrown_count cooldown_sec cooldown_pending last_explosion_count last_boss_hit_count _next_bomb_id",
	"mythic_item_runtime.horn_strawberry_eat_state": "cooldown_sec last_hit_count _next_projectile_id",
	"mythic_item_runtime.horn_strawberry_field_state": "cooldown_sec gauge_consumed last_reflect_count _next_barrier_id",
	"mythic_item_runtime.horn_strawberry_horn_charge_state": "cooldown_sec last_hit_count",
	"mythic_item_runtime.baal_boots_weather_state": "pending_weather_type trigger_timer_frames activated_this_round absorbed_weather_type round_weather_type round_effect_active sand_absorbed_total gauge_given",
	"active_item_runtime.effect_controller": "aipill_active long_boost_active long_boost_timer_frames long_boost_initial_timer_frames long_boost_scale milk_bottle_active milk_bottle_scale vitamin_pill_active vitamin_pill_timer_frames vitamin_pill_initial_timer_frames strange_vial_active strange_vial_timer_frames strange_vial_initial_timer_frames strange_vial_effect_type strange_vial_scale strange_vial_target_scale strange_vial_speed_multiplier strange_vial_target_speed_multiplier doping_potion_active doping_potion_timer_frames doping_potion_initial_timer_frames doping_potion_use_count stopwatch_active stopwatch_timer_frames stopwatch_initial_timer_frames stopwatch_recovery_timer_frames stopwatch_post_recovery_grace_frames magnet_field_active magnet_field_timer_frames magnet_field_initial_timer_frames holy_barrier_active holy_barrier_timer_frames holy_barrier_initial_timer_frames dash_boost_active dash_boost_timer_frames dash_boost_initial_timer_frames brick_walls pending_brick_wall brick_wall_installing brick_wall_install_timer_frames brick_wall_install_initial_frames trampolines campfires campfire_player_in_range campfire_vigor_accumulator campfire_cooldown_bonus_msec_carry",
}
const STAGES := {
	1: {
		"stage1_dalji_whip_skill_state": "boss_special_gauge",
		"stage1_dalji_boss_skill_cooldown_state": "skill_runtime",
		"stage1_gaksital_boss_skill_cooldown_state": "skill_runtime",
		"stage1_pododaejang_boss_skill_cooldown_state": "skill_runtime",
		"stage1_gaksital_fan_throw_skill_state": "rng",
		"stage1_gaksital_fan_wind_skill_state": "rng",
		"stage1_pododaejang_patrol_guards_skill_state": "rng",
	},
	2: {
		"stage2_boss_skill_state": "active_variant rng boss_special_gauge boss_launch_guard_pending quake_cooldown water_cannon_delay water_cannon_delay_total",
		"stage2_boss_rage_state": "crisis_triggered pending active timer stomp_count final_stomp_done ai_mode",
		"stage2_boss_skill_state.arachne_state": "rng web_rescue_break_rng web_rescue_opportunity_consumed rage_pending rage_triggered rage_active rage_cooldown rage_frame_accumulator rage_frame rage_targets",
		"stage2_boss_skill_state.molewang_state": "rng friend_moles_pending friend_moles_triggered friend_moles_active friend_moles_duration_ticks_remaining friend_moles_cooldown_ticks_remaining friend_moles_spawn_timer friend_moles",
	},
	3: {
		"stage3_boss_skill_state": "active_variant rng boss_special_gauge",
		"stage3_boss_skill_state._kuromi_awakening_state": "kuromi_petrified kuromi_awakening kuromi_awakening_timer kuromi_awakening_explosion_spawned kuromi_awakened",
		"stage3_boss_skill_state.alice_state": "rng mirror_activation_serial mirror_dialogue_index",
		"stage3_boss_skill_state.alice_state._kuromi_awakening_state": "kuromi_petrified kuromi_awakening kuromi_awakening_timer kuromi_awakening_explosion_spawned kuromi_awakened",
		"stage3_boss_skill_state.teddy_bear_state": "rng cotton_bomb_event_serial",
		"stage3_boss_skill_state.teddy_bear_state._kuromi_awakening_state": "kuromi_petrified kuromi_awakening kuromi_awakening_timer kuromi_awakening_explosion_spawned kuromi_awakened",
	},
	4: {
		"stage4_map_state": "brazier_lit destruction_pending_next_round phase2_bgm_started enraged_trigger_seen current_stage",
		"stage4_ponk_skill_state": "rng boss_special_gauge boss_special_ready",
		"stage4_ponk_skill_state._illusion_state": "illusion_unlocked illusion_awaken_stage illusion_first_cast_delay_frames illusion_awaken_burst_frames illusion_awaken_burst_played illusion_active illusion_timer_frames illusion_cooldown_seconds illusion_aura_enraged",
	},
	5: {"stage5_hongryun_state": "rng dragon_orb_count inferno_ready fireball_cooldown fireball_cooldown_total"},
	6: {
		"stage6_tetriser_state": "_rng boss_gauge",
		"stage6_tetriser_state._crystal_shield": "pending_activation score_trigger_consumed phase animation_timer shield_blocks hit_cooldown_sec",
		"stage6_tetriser_state._tetromino_state": "_timer_sec _timer_total_sec",
		"stage6_tetriser_state._guard_state": "_timer_sec _timer_total_sec",
		"stage6_tetriser_state._wall_state": "_timer_sec _timer_total_sec",
	},
	7: {
		"stage7_akamu_state": "_rng boss_special_gauge _has_score_round_generation _last_score_round_generation",
		"stage7_akamu_state._awakening_state": "awakened trigger_armed intro_pending intro_done active hit_count depleted recharge_remaining_sec hit_cooldown_remaining_sec free_clone_queued",
		"stage7_akamu_state._superspeed_state": "cooldown_remaining_sec",
		"stage7_akamu_state._escape_state": "episode_active attempted ready_remaining_sec pity_failures last_released_net_count",
		"stage7_akamu_state._cloud_state": "cooldown_remaining_sec cooldown_total_sec pity_failures",
		"stage7_akamu_state._clone_state": "cooldown_remaining_sec pity_failures next_id",
		"stage7_akamu_state._shuriken_state": "scheduler_armed cooldown_remaining_sec cooldown_total_sec",
	},
	8: {"stage8_minotaur_state": "boss_special_gauge awakened _has_score_round_generation _last_score_round_generation _awakening_trigger_armed _awakening_intro_pending _awakening_intro_done _rng"},
}
const CHARACTERS := {
	"smasher": "smasher", "viper": "viper", "soldier": "commando",
	"blacksmith": "blacksmith", "optimus": "optimus",
}


static func schema(stage: int, character: String) -> Dictionary:
	if not STAGES.has(stage) or not CHARACTERS.has(character): return {}
	var result := COMMON.duplicate()
	result.merge(STAGES[stage])
	var prefix: String = CHARACTERS[character]
	result[prefix + "_skill_config"] = ("equipped_permanent" if prefix == "commando" else "equipped_skills") + " runtime_cooldown_multiplier item_cooldown_multiplier"
	if prefix in ["commando", "smasher", "viper"]:
		result[prefix + "_skill_config"] += " item_skill_slot_bonus"
	if prefix != "optimus": result[prefix + "_skill_state"] = "cooldowns"
	if prefix == "commando": result["commando_weapon_controller"] = "permanent_owned equipped_permanent rental_weapons base_weapon_runtime current_weapon_id prepared_stage_id"
	if prefix == "blacksmith": result["blacksmith_thor_shield_state"] = "umbrella_gauge umbrella_recharge_timer"
	if prefix == "optimus": result["optimus_energy_state"] = "drain_buffer initialized"
	if prefix == "viper": result["viper_jetpack_state"] = "overheat"
	return result


# Called in loading, never the accepted-score hot path. Only this encounter's
# owners are instantiated; no foreign boss, image or atlas is scanned.
static func prepare(registry: Object, stage: int, character: String) -> bool:
	var fields := schema(stage, character)
	if fields.is_empty(): return false
	for path: String in fields:
		if path != "$": registry.get_instance(path.get_slice(".", 0))
	var runtime: Object = registry.get_cached_instance("runtime_perk_state")
	if runtime == null: return false
	var fusion: Object = runtime.get("_fusion_runtime_state")
	fusion.get_fusion_state()
	fusion.call("_get_byproduct_runtime")
	runtime.get("_mystic_dice_runtime_state").get_state()
	runtime.get("_physique_training_runtime_state").get_state()
	registry.get_cached_instance("active_item_runtime").call("_ensure_helpers_ready", false)
	registry.get_cached_instance("mythic_item_runtime").call("_ensure_helpers_ready", false)
	registry.get_instance("lingpet_egg_runtime")
	return true


static func resolve(path: String, owner: Object, registry: Object) -> Object:
	if path == "$": return owner
	var parts := path.split(".")
	var target: Object = registry.get_cached_instance(parts[0])
	for index in range(1, parts.size()):
		if target == null: return null
		target = target.get(parts[index]) as Object
	return target


static func begin_capture(owner: Object, registry: Object, stage: int, character: String) -> Dictionary:
	var fields := schema(stage, character)
	if fields.is_empty() or owner == null or registry == null: return {}
	return {"owner": owner, "registry": registry, "fields": fields, "paths": fields.keys(),
		"index": -1, "field_index": 0, "result": {"version": VERSION, "stage": stage, "character": character, "state": {}}, "failed": false}


static func capture(owner: Object, registry: Object, stage: int, character: String) -> Dictionary:
	var cursor := begin_capture(owner, registry, stage, character)
	advance_capture(cursor, 9223372036854775807)
	return {} if cursor.is_empty() or cursor.failed else cursor.result


static func _capture_guardian(registry: Object) -> Dictionary:
	var guardian: Object = registry.get_cached_instance("lingpet_egg_runtime")
	if guardian == null: return {}
	var guardian_image: Dictionary = guardian.build_tower_spring_replace_rollback_snapshot()
	# The guest receipt is stored by RunState. Preserve the suspended personal
	# guardian image here, without manufacturing a collected monkeyring loadout.
	if guardian.is_guest_companion_active():
		guardian_image["guest_runtime"] = GuestCheckpoint.capture(guardian)
		return _copy_data(guardian_image)
	# The per-pet store is refreshed on switching pets, not on every live skill
	# tick. Fold the active pet's current consumption into this private image.
	var persistence: Object = guardian.get("_companion_skill_persistence")
	var pet_id := str(guardian.get("_pet_id"))
	if not pet_id.is_empty():
		guardian_image.companion_skill_persistence.state_by_pet_id[pet_id] = persistence.build_persistent_snapshot(guardian.get("_companion_skill_states"), _guardian_skill_ids(guardian))
	return _copy_data(guardian_image)


static func advance_capture(cursor: Dictionary, deadline_usec: int) -> bool:
	if cursor.is_empty() or cursor.failed: return true
	if int(cursor.index) < 0:
		cursor.result["guardian"] = _capture_guardian(cursor.registry)
		cursor.index = 0
		if cursor.result.guardian.is_empty():
			cursor.failed = true
			return true
		if Time.get_ticks_usec() >= deadline_usec: return false
	while int(cursor.index) < cursor.paths.size():
		var path: String = cursor.paths[cursor.index]
		var target := resolve(path, cursor.owner, cursor.registry)
		if target == null:
			print("TOWER_COMBAT_INCOMPLETE owner=%s" % path)
			cursor.failed = true
			return true
		if not cursor.result.state.has(path): cursor.result.state[path] = {}
		var saved: Dictionary = cursor.result.state[path]
		var fields := str(cursor.fields[path]).split(" ")
		while int(cursor.field_index) < fields.size():
			var field: String = fields[cursor.field_index]
			var value: Variant = target.get(field)
			if path == "lingpet_egg_runtime" and target.has_method("get_personal_guardian_checkpoint_field"):
				value = target.get_personal_guardian_checkpoint_field(field)
			if value == null:
				print("TOWER_COMBAT_INCOMPLETE field=%s.%s" % [path, field])
				cursor.failed = true
				return true
			if value is RandomNumberGenerator:
				saved[field] = {"rng_seed": value.seed, "rng_state": value.state}
			elif field == "cooldowns":
				saved[field] = _capture_cooldowns(target, cursor.registry.get_cached_instance(path.replace("_skill_state", "_skill_config")))
			else:
				saved[field] = _copy_data(value)
			cursor.field_index += 1
			if Time.get_ticks_usec() >= deadline_usec: return false
		cursor.index += 1
		cursor.field_index = 0
	return true


static func validate(data: Dictionary) -> bool:
	if not _valid_data_tags(data): return false
	if not data.get("guardian") is Dictionary or data.guardian.is_empty(): return false
	if data.guardian.has("guest_runtime") and (not data.guardian.guest_runtime is Dictionary or not GuestCheckpoint.validate(data.guardian.guest_runtime)): return false
	if data.get("version") != VERSION or typeof(data.get("stage")) != TYPE_INT or typeof(data.get("character")) != TYPE_STRING or not data.get("state") is Dictionary: return false
	var fields := schema(data.stage, data.character)
	if fields.is_empty(): return false
	if data.state.has(RETIRED_SANJEOK_OWNER):
		var retired: Variant = data.state[RETIRED_SANJEOK_OWNER]
		if data.stage != 1 or not retired is Dictionary or retired.size() != 1: return false
		var remaining: Variant = retired.get("cooldown_remaining_frames")
		if typeof(remaining) != TYPE_FLOAT or not is_finite(remaining) or remaining < 0.0 or remaining > 1800.0: return false
		fields[RETIRED_SANJEOK_OWNER] = "cooldown_remaining_frames"
	if data.state.size() != fields.size(): return false
	for path: String in fields:
		var saved: Variant = data.state.get(path)
		if not saved is Dictionary: return false
		var names := str(fields[path]).split(" ")
		if saved.size() != names.size(): return false
		for field: String in names:
			if not saved.has(field) or saved[field] == null: return false
			if field == "cooldowns":
				if not saved[field] is Dictionary: return false
				for skill: Variant in saved[field]:
					if not skill is String or typeof(saved[field][skill]) != TYPE_INT or saved[field][skill] < 0: return false
			if field in ["rng", "_rng", "web_rescue_break_rng"]:
				if not saved[field] is Dictionary or typeof(saved[field].get("rng_seed")) != TYPE_INT or typeof(saved[field].get("rng_state")) != TYPE_INT: return false
	return true


static func restore(data: Dictionary, owner: Object, registry: Object) -> bool:
	if not validate(data): return false
	# Validate every destination before changing any of them.
	for path: String in data.state:
		# The version-1 field remains readable but retired bonuses are not restored.
		if path in ["runtime_perk_state._mystic_dice_runtime_state._state", RETIRED_SANJEOK_OWNER]:
			continue
		var target := resolve(path, owner, registry)
		if target == null: return false
		for field: String in data.state[path]:
			var current: Variant = target.get(field)
			var saved: Variant = data.state[path][field]
			if current is RandomNumberGenerator:
				if not saved is Dictionary or typeof(saved.get("rng_seed")) != TYPE_INT or typeof(saved.get("rng_state")) != TYPE_INT: return false
			elif typeof(current) != typeof(saved): return false
	var guardian: Object = registry.get_cached_instance("lingpet_egg_runtime")
	if guardian == null or not guardian.restore_tower_spring_replace_rollback_snapshot(_restore_data(data.guardian), owner, registry): return false
	# The transaction codec installs the per-pet store after loading the pet.
	# Reapply that store to the live skill owners before opening the input gate.
	var pet_id := str(guardian.get("_pet_id"))
	if not pet_id.is_empty() and not guardian.get("_companion_skill_persistence").restore_current(pet_id, guardian.get("_companion_skill_states"), _guardian_skill_ids(guardian)): return false
	for path: String in data.state:
		# The version-1 field remains readable but retired bonuses are not restored.
		if path in ["runtime_perk_state._mystic_dice_runtime_state._state", RETIRED_SANJEOK_OWNER]:
			continue
		var target := resolve(path, owner, registry)
		for field: String in data.state[path]:
			var saved: Variant = data.state[path][field]
			var current: Variant = target.get(field)
			if current is RandomNumberGenerator:
				current.seed = saved.rng_seed
				current.state = saved.rng_state
			elif field == "cooldowns":
				var restored := {}
				for skill: String in saved:
					restored[skill] = {"start_msec": Time.get_ticks_msec(), "cooldown_msec": saved[skill]}
				target.set(field, restored)
				target.set("cooldown_pause_started_msec", -1)
			elif current is Array: current.assign(_restore_data(saved))
			elif current is Dictionary: current.clear(); current.merge(_restore_data(saved))
			else: target.set(field, saved)
	registry.get_cached_instance("mythic_item_runtime").call("_sync_owner", owner, registry)
	registry.get_cached_instance("runtime_perk_state").call("reset_mystic_dice_state")
	registry.get_cached_instance("runtime_perk_state").call("_sync_owner", owner)
	registry.get_cached_instance("active_item_runtime").effect_controller.sync_long_boost_owner_state(owner, null, registry.get_cached_instance("mythic_item_runtime"))
	# Revisions are serialized values, so an old projection with the same revision
	# is not evidence that its payload matches this restored image.
	registry.get_cached_instance("runtime_perk_state").get("_display_projection_state").set("_projection_cache_ready", false)
	# Projection sync must not refill an authoritative resource counter.
	for field: String in data.state["$"]: owner.set(field, data.state["$"][field])
	return true


static func _capture_cooldowns(target: Object, config: Object) -> Dictionary:
	var result := {}
	var now := Time.get_ticks_msec()
	if int(target.cooldown_pause_started_msec) >= 0: now = target.cooldown_pause_started_msec
	for skill: String in target.cooldowns:
		var entry: Variant = target.cooldowns[skill]
		var duration := float(target.call("_get_config_cooldown", skill, config))
		if entry is Dictionary:
			var stored_msec := int(entry.get("cooldown_msec", entry.get("cooldown_ms", 0)))
			if stored_msec > 0: duration = float(stored_msec) / 1000.0
		# The production query handles legacy integer clocks, pause, negative-start
		# reductions and both old dictionary spellings. Persist only remaining time.
		result[skill] = maxi(0, int(round(float(target.get_cooldown_remaining(skill, now, duration)) * duration * 1000.0)))
	return result


static func _copy_data(value: Variant) -> Variant:
	# Installed gameplay objects use Rect2. Keep this translation inside the
	# combat owner schema instead of widening the existing S1 wire allowlist.
	if value is Rect2: return {"$combat_rect2": [value.position.x, value.position.y, value.size.x, value.size.y]}
	if value is Array:
		var result := []
		for entry: Variant in value: result.append(_copy_data(entry))
		return result
	if value is Dictionary:
		var result := {}
		for key: Variant in value: result[key] = _copy_data(value[key])
		return result
	return value


static func _restore_data(value: Variant) -> Variant:
	if value is Dictionary:
		if value.has("$combat_rect2"):
			var rect: Array = value["$combat_rect2"]
			return Rect2(rect[0], rect[1], rect[2], rect[3])
		var result := {}
		for key: Variant in value: result[key] = _restore_data(value[key])
		return result
	if value is Array:
		var result := []
		for entry: Variant in value: result.append(_restore_data(entry))
		return result
	return value


static func _valid_data_tags(value: Variant, depth: int = 0) -> bool:
	if depth > 32: return false
	if value is Dictionary:
		if value.has("$combat_rect2"):
			var rect: Variant = value["$combat_rect2"]
			if value.size() != 1 or not rect is Array or rect.size() != 4: return false
			for coordinate: Variant in rect:
				if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coordinate)): return false
		for key: Variant in value:
			if not _valid_data_tags(value[key], depth + 1): return false
	elif value is Array:
		for entry: Variant in value:
			if not _valid_data_tags(entry, depth + 1): return false
	return true


static func _guardian_skill_ids(guardian: Object) -> Array:
	return guardian.get("_skill_runtime_surface").get_active_skill_ids(guardian.get("_current_profile"), guardian.get("_active_skill_slot_resolver"), guardian.get("_skill_runtime_host"))
