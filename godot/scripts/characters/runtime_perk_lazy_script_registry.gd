extends RefCounted

# Shared path authority for lazy runtime owners and boot preparation.
# Metadata only: loading this registry does not compile a consumer graph.
const MYSTIC_DICE_MODAL_INPUT_PATH := "res://scripts/characters/mystic_dice_modal_input.gd"
const PATHS := {
	"fusion_state": "res://scripts/characters/perk_fusion_state.gd",
	"fusion_byproduct": "res://scripts/characters/perk_fusion_byproduct_runtime.gd",
	"fusion_projection": "res://scripts/characters/perk_fusion_display_projection.gd",
	"mystic_dice": "res://scripts/characters/mystic_dice_state.gd",
	"mystic_dice_paddle": "res://scripts/characters/mystic_dice_paddle_effect.gd",
	"mystic_dice_host": "res://scripts/characters/mystic_dice_paddle_fx_host.gd",
}
