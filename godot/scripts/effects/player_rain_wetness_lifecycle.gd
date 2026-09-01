extends RefCounted

const BattleDetachedFxHostRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")

# The live wetness host is attached directly to the battle canvas by
# Stage1PlayerActorRenderer. Keep lifecycle routing independent from the
# renderer's dirty implementation layer so score/map/scene owners can retire
# the detached node before their own state disappears.
const HOST_NAME := "PlayerRainWetnessFxHost"


static func tear_down_from_canvas(canvas: Object, free_self: bool = false) -> bool:
	return BattleDetachedFxHostRegistry.tear_down_group_from_canvas(
		canvas,
		free_self,
		BattleDetachedFxHostRegistry.GROUP_PLAYER_RAIN_WETNESS,
		[HOST_NAME]
	) > 0
