extends RefCounted

const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const INLINE_STATES := [
	["scoreboard_state", "is_active"],
	["round_flow_state", "is_waiting_for_serve"],
	["tower_ascent_flow_owner", "is_map_overlay_closing"],
	["smasher_power_smash_state", "is_cutin_active"],
	["smasher_power_smash_state", "is_drive_cutin_active"],
	["viper_skill_runtime", "is_cutin_active"],
	["junior_mika_tutorial_hint", "is_active"],
	["skill_orb_tooltip_tutorial_hint", "is_active"],
	["commando_firearm_tutorial_hint", "is_active"],
	["viper_jetpack_tutorial_hint", "is_active"],
	["viper_practice_mode", "is_active"],
	["active_item_use_tutorial_hint", "is_active"],
	["character_info_tutorial_hint", "is_active"],
]
const CUTIN_STATES := ["smasher_shield_kiting_state", "smasher_magnum_grip_state", "smasher_plasma_state", "smasher_overdrive_state"]
var _modal: Object = ModalGate.new()


# Retained children follow their owner's commands. Keep the original inline
# ordering whenever a later presentation can cover the pillar, including hints
# and cutins that do not block physics. The getter must be a passive cache peek.
func needs_inline(getter: Callable) -> bool:
	if _modal.should_block_mobile_controls(getter):
		return true
	var overlay: Object = getter.call("battle_scene_overlay_frame_controller")
	if overlay != null and overlay.has_method("has_blocking_activity") and overlay.has_blocking_activity(getter):
		return true
	if overlay == null and ModalGate.has_frontmost_scene_overlay(getter):
		return true
	var active_item_hover: Object = getter.call("active_item_hud_interaction")
	if active_item_hover != null and active_item_hover.has_method("get_hovered_slot_index") and int(active_item_hover.get_hovered_slot_index()) >= 0:
		return true
	# 상단 띠 금화·무혼·불씨 툴팁이 떠 있는 프레임도 인라인(툴팁 판이 리테인드 형제 위에 남아야 한다).
	var scoreboard: Object = getter.call("scoreboard_renderer")
	if scoreboard != null and scoreboard.has_method("get_top_bar_tooltip_kind") and str(scoreboard.get_top_bar_tooltip_kind()) != "":
		return true
	var intro: Object = getter.call("battle_scene_intro_frame_controller")
	if intro != null and intro.is_ball_spawn_overlay_active(getter):
		return true
	for pair in INLINE_STATES:
		var module: Object = getter.call(pair[0])
		if module != null and module.has_method(pair[1]) and bool(module.call(pair[1])):
			return true
	for key in CUTIN_STATES:
		var module: Object = getter.call(key)
		if module == null:
			continue
		var cutin: Object = module.get("cutin_state")
		if cutin != null and cutin.is_active():
			return true
	return false
