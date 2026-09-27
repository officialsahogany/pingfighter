extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const RuntimePerkPayloadAccess := preload("res://scripts/characters/runtime_perk_payload_access.gd")
const ChosikSocketEffects := preload("res://scripts/characters/chosik_socket_effects.gd")

const PLAYER_BASE_PADDLE_WIDTH := 155.0
const PLAYER_BASE_PADDLE_HEIGHT := 50.0
const FIELD_WIDTH := 760.0
const FIELD_HEIGHT := 750.0


var _field_width := FIELD_WIDTH
# 초식 소켓 보정 동기화 키(소켓 상태 revision, 스킬 설정 revision). 같으면 다시 만들지 않는다.
var _chosik_synced_state_revision := -1
var _chosik_synced_config_revision := -1


func build_sync_context(
	effective_levels: Dictionary,
	accessory_slot_bonus: int,
	laurel_leaf_count: int,
	player_paddle_size_multiplier: float,
	player_skill_cooldown_multiplier: float
) -> Dictionary:
	return {
		"effective_levels": effective_levels.duplicate(true),
		"accessory_slot_bonus": accessory_slot_bonus,
		"laurel_leaf_count": laurel_leaf_count,
		"player_paddle_size_multiplier": player_paddle_size_multiplier,
		"player_skill_cooldown_multiplier": player_skill_cooldown_multiplier,
	}


func sync_owner_effects(
	owner: Object,
	registry: Object,
	context: Dictionary,
	get_instance: Callable,
	perf_logger: Object = null
) -> void:
	_field_width = PlayfieldWidthPolicy.get_width(owner)
	if owner == null:
		return
	var sample_start: int = _perf_begin(perf_logger)
	owner.set("runtime_perk_effective_levels", context.get("effective_levels", {}))
	owner.set("runtime_accessory_slot_bonus", int(context.get("accessory_slot_bonus", 0)))
	owner.set("runtime_laurel_leaf_count", int(context.get("laurel_leaf_count", 0)))
	_perf_end(perf_logger, "process.runtime_perk.sync_owner_effects.stats", sample_start)
	sample_start = _perf_begin(perf_logger)
	var perk_scale: float = max(0.1, float(context.get("player_paddle_size_multiplier", 1.0)))
	owner.set("runtime_paddle_scale", perk_scale)
	var base_width: float = max(1.0, RuntimePerkPayloadAccess.get_float(owner, "runtime_paddle_base_width", PLAYER_BASE_PADDLE_WIDTH))
	var base_height: float = max(1.0, RuntimePerkPayloadAccess.get_float(owner, "runtime_paddle_base_height", PLAYER_BASE_PADDLE_HEIGHT))
	var active_item_scale: float = _get_active_item_paddle_scale(registry, get_instance)
	var mythic_item_scale: float = _get_mythic_item_paddle_scale(registry, get_instance)
	var final_scale: float = max(0.1, perk_scale * active_item_scale * mythic_item_scale)
	var current_width: float = max(1.0, float(RuntimePerkPayloadAccess.get_value(owner, "player_paddle_width", PLAYER_BASE_PADDLE_WIDTH)))
	var current_height: float = max(1.0, float(RuntimePerkPayloadAccess.get_value(owner, "player_paddle_height", PLAYER_BASE_PADDLE_HEIGHT)))
	var player_pos_value: Variant = RuntimePerkPayloadAccess.get_value(owner, "player_pos", Vector2.ZERO)
	var next_width: float = base_width * final_scale
	var next_height: float = base_height * final_scale
	if player_pos_value is Vector2 and (not is_equal_approx(current_width, next_width) or not is_equal_approx(current_height, next_height)):
		var player_pos: Vector2 = player_pos_value
		var center_x: float = player_pos.x + current_width * 0.5
		player_pos.x = _clamp_synced_player_x(
			center_x - next_width * 0.5,
			next_width,
			get_instance.call(registry, "smasher_warp_gate_state")
		)
		var current_bottom: float = player_pos.y + current_height
		var floor_bottom := PlayfieldWidthPolicy.get_player_lane_y(_field_width, 0.0)
		if abs(current_bottom - floor_bottom) <= max(2.0, current_height * 0.05) or current_bottom > floor_bottom:
			player_pos.y = floor_bottom - next_height
		owner.set("player_pos", player_pos)
	owner.set("player_paddle_width", next_width)
	owner.set("player_paddle_height", next_height)
	owner.set("player_paddle_scale", max(0.1, next_width / PLAYER_BASE_PADDLE_WIDTH))
	_perf_end(perf_logger, "process.runtime_perk.sync_owner_effects.paddle", sample_start)
	sample_start = _perf_begin(perf_logger)
	apply_training_to_skill_configs(
		registry,
		float(context.get("player_skill_cooldown_multiplier", 1.0)),
		get_instance
	)
	_perf_end(perf_logger, "process.runtime_perk.sync_owner_effects.training", sample_start)
	apply_chosik_socket_modifiers(registry, get_instance)


func refresh_item_polish_consumers(owner: Object, registry: Object, get_instance: Callable) -> void:
	refresh_mythic_runtime_perk_consumers(owner, registry, get_instance)


func refresh_mythic_runtime_perk_consumers(owner: Object, registry: Object, get_instance: Callable) -> void:
	var mythic_item_runtime: Object = get_instance.call(registry, "mythic_item_runtime")
	if mythic_item_runtime != null and mythic_item_runtime.has_method("refresh_runtime_perk_scaling"):
		mythic_item_runtime.refresh_runtime_perk_scaling(owner, registry)


func apply_training_to_skill_configs(registry: Object, multiplier: float, get_instance: Callable) -> void:
	for key in ["smasher_skill_config", "viper_skill_config", "commando_skill_config", "blacksmith_skill_config", "optimus_skill_config"]:
		var skill_config: Object = get_instance.call(registry, key)
		if skill_config != null and skill_config.has_method("set_runtime_cooldown_multiplier"):
			skill_config.set_runtime_cooldown_multiplier(multiplier)


# 초식 소켓 강화 5단 완성 옵션(쿨타임·기력)을 세린 스킬 설정에 싣는다. 소켓 상태나 설정이
# 바뀌었을 때만 보정 사전을 새로 만든다(매 프레임 할당 금지).
func apply_chosik_socket_modifiers(registry: Object, get_instance: Callable) -> void:
	var viper_config: Object = get_instance.call(registry, "viper_skill_config")
	if viper_config == null or not viper_config.has_method("set_chosik_socket_modifiers"):
		return
	var state: Object = ChosikSocketEffects.get_state(get_instance.call(registry, "runtime_perk_state"))
	var state_revision: int = int(state.get_revision()) if state != null else -1
	var config_revision: int = int(viper_config.get("chosik_socket_modifier_revision"))
	if state_revision == _chosik_synced_state_revision and config_revision == _chosik_synced_config_revision:
		return
	var modifiers: Dictionary = ChosikSocketEffects.build_skill_config_modifiers(state, "viper")
	viper_config.set_chosik_socket_modifiers(modifiers.get("cooldown_mults", {}), modifiers.get("cost_reductions", {}))
	_chosik_synced_state_revision = state_revision
	_chosik_synced_config_revision = int(viper_config.get("chosik_socket_modifier_revision"))


func _get_active_item_paddle_scale(registry: Object, get_instance: Callable) -> float:
	var active_item_runtime: Object = get_instance.call(registry, "active_item_runtime")
	if active_item_runtime != null and active_item_runtime.has_method("get_player_paddle_scale"):
		return max(0.1, float(active_item_runtime.get_player_paddle_scale()))
	return 1.0


func _get_mythic_item_paddle_scale(registry: Object, get_instance: Callable) -> float:
	var mythic_item_runtime: Object = get_instance.call(registry, "mythic_item_runtime")
	if mythic_item_runtime != null and mythic_item_runtime.has_method("get_player_paddle_scale"):
		return max(0.1, float(mythic_item_runtime.get_player_paddle_scale()))
	return 1.0


func _clamp_synced_player_x(x: float, paddle_width: float, warp_gate_state: Object) -> float:
	if warp_gate_state != null and warp_gate_state.has_method("is_active") and bool(warp_gate_state.is_active()):
		return clamp(x, -max(1.0, paddle_width), _field_width)
	return clamp(x, 0.0, max(0.0, _field_width - max(1.0, paddle_width)))


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("end_sample"):
		perf_logger.end_sample(label, start_usec)
