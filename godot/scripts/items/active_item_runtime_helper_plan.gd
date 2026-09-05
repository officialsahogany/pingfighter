extends RefCounted

const ScriptInstanceCache := preload("res://scripts/resources/script_instance_cache.gd")
# Script-only cache shared by the boot requester and every runtime consumer.
# Helpers themselves remain fresh per runtime. A cancelled boot keeps the same
# request owner alive instead of abandoning a second set of script requests.
static var script_prewarm_cache: RefCounted = ScriptInstanceCache.new()

const HELPER_INIT_ORDER := [
	"slot_controller",
	"field_spawn_controller",
	"throw_controller",
	"effect_controller",
	"effect_router",
	"pickup_feedback",
	"pickup_router",
	"boomerang_return_handler",
	"pending_throw_recovery",
	"smartphone_auto_use",
	"debug_spawn_menu",
	"debug_inventory",
	"item_catalog",
	"context_facade",
	"debug_facade",
	"lifecycle_facade",
	"render_facade",
	"update_driver",
	"use_facade",
	"elixir_cinematic_draw",
]
const HELPER_SCRIPT_PATHS := {
	"slot_controller": "res://scripts/items/active_item_slot_controller.gd",
	"field_spawn_controller": "res://scripts/items/active_item_field_spawn_controller.gd",
	"throw_controller": "res://scripts/items/active_item_throw_controller.gd",
	"effect_controller": "res://scripts/items/active_item_effect_controller.gd",
	"effect_router": "res://scripts/items/active_item_effect_router.gd",
	"pickup_feedback": "res://scripts/items/active_item_pickup_feedback.gd",
	"pickup_router": "res://scripts/items/active_item_pickup_router.gd",
	"boomerang_return_handler": "res://scripts/items/active_item_boomerang_return_handler.gd",
	"pending_throw_recovery": "res://scripts/items/active_item_pending_throw_recovery.gd",
	"smartphone_auto_use": "res://scripts/items/active_item_smartphone_auto_use.gd",
	"debug_spawn_menu": "res://scripts/items/active_item_debug_spawn_menu.gd",
	"debug_inventory": "res://scripts/items/active_item_debug_inventory.gd",
	"item_catalog": "res://scripts/items/active_item_catalog.gd",
	"context_facade": "res://scripts/items/active_item_runtime_context_facade.gd",
	"debug_facade": "res://scripts/items/active_item_runtime_debug_facade.gd",
	"lifecycle_facade": "res://scripts/items/active_item_runtime_lifecycle_facade.gd",
	"render_facade": "res://scripts/items/active_item_runtime_render_facade.gd",
	"update_driver": "res://scripts/items/active_item_runtime_update_driver.gd",
	"use_facade": "res://scripts/items/active_item_runtime_use_facade.gd",
	"elixir_cinematic_draw": "res://scripts/items/elixir_of_mastery_cinematic_draw.gd",
}
