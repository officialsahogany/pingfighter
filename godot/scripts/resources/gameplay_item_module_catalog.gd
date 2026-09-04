extends RefCounted

const MODULES := {
	"active_item_runtime": {
		"path": "res://scripts/items/active_item_runtime.gd",
		"label": "active item runtime",
	},
	"active_item_yosul_pocket_watch_renderer": {
		"path": "res://scripts/items/active_item_yosul_pocket_watch_renderer.gd",
		"label": "Yosul Pocket Watch modular renderer",
	},
	"active_item_brick_wall_particles": {
		"path": "res://scripts/items/active_item_brick_wall_particles.gd",
		"label": "Brick Wall particle lifecycle",
	},
	"active_item_brick_wall_particle_payload_factory": {
		"path": "res://scripts/items/active_item_brick_wall_particle_payload_factory.gd",
		"label": "Brick Wall particle payload factory",
	},
	"active_item_dash_boost_particles": {
		"path": "res://scripts/items/active_item_dash_boost_particles.gd",
		"label": "Chukjibu particle lifecycle",
	},
	"active_item_dash_boost_particle_payload_factory": {
		"path": "res://scripts/items/active_item_dash_boost_particle_payload_factory.gd",
		"label": "Chukjibu particle payload factory",
	},
	"active_item_chukjibu_renderer": {
		"path": "res://scripts/items/active_item_chukjibu_renderer.gd",
		"label": "Chukjibu modular renderer",
	},
	"active_item_holy_barrier_particles": {
		"path": "res://scripts/items/active_item_holy_barrier_particles.gd",
		"label": "Geumgang Barrier particle lifecycle",
	},
	"active_item_holy_barrier_particle_payload_factory": {
		"path": "res://scripts/items/active_item_holy_barrier_particle_payload_factory.gd",
		"label": "Geumgang Barrier particle payload factory",
	},
	"active_item_geumgang_barrier_renderer": {
		"path": "res://scripts/items/active_item_geumgang_barrier_renderer.gd",
		"label": "Geumgang Barrier modular renderer",
	},
	"active_item_magnet_field_particles": {
		"path": "res://scripts/items/active_item_magnet_field_particles.gd",
		"label": "Heupinjin particle lifecycle",
	},
	"active_item_magnet_field_particle_payload_factory": {
		"path": "res://scripts/items/active_item_magnet_field_particle_payload_factory.gd",
		"label": "Heupinjin particle payload factory",
	},
	"active_item_heupinjin_renderer": {
		"path": "res://scripts/items/active_item_heupinjin_renderer.gd",
		"label": "Heupinjin modular renderer",
	},
	"active_item_life_elixir_particles": {
		"path": "res://scripts/items/active_item_life_elixir_particles.gd",
		"label": "Life Elixir particle helper",
	},
	"active_item_life_elixir_particle_payload_factory": {
		"path": "res://scripts/items/active_item_life_elixir_particle_payload_factory.gd",
		"label": "Life Elixir particle payload factory",
	},
	"active_item_regeneration_potion_effect": {
		"path": "res://scripts/items/active_item_regeneration_potion_effect.gd",
		"label": "Wongitang effect lifecycle",
	},
	"active_item_regeneration_potion_payload_factory": {
		"path": "res://scripts/items/active_item_regeneration_potion_payload_factory.gd",
		"label": "Wongitang payload factory",
	},
	"active_item_pickup_effect_state": {
		"path": "res://scripts/items/active_item_pickup_effect_state.gd",
		"label": "active item pickup effect state",
	},
	"active_item_pickup_effect_payload_factory": {
		"path": "res://scripts/items/active_item_pickup_effect_payload_factory.gd",
		"label": "active item pickup effect payload factory",
	},
	"mythic_item_catalog": {
		"path": "res://scripts/items/mythic_item_catalog.gd",
		"label": "mythic item catalog",
	},
	"mythic_item_runtime": {
		"path": "res://scripts/items/mythic_item_runtime.gd",
		"label": "mythic item runtime",
	},
	"treasure_hunt_runtime": {
		"path": "res://scripts/items/treasure_hunt_runtime.gd",
		"label": "treasure hunt runtime",
	},
}


func get_spec(key: String) -> Dictionary:
	if MODULES.has(key):
		return MODULES[key]
	return {}
