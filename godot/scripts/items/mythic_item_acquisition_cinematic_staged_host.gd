extends "res://scripts/items/mythic_item_acquisition_cinematic_v2.gd"

# The production v2 owner remains untouched. This bridge only suppresses its
# monolithic _ready() while the runtime builds the detached node graph during
# loading, then lets the already-built graph enter the SceneTree cheaply.
var _incremental_prewarm_started := false


func begin_incremental_prewarm() -> void:
	_incremental_prewarm_started = true
	z_index = 100
	z_as_relative = false
	top_level = true
	visible = false
	rng.randomize()
	prewarm_assets()
	_load_effect_textures()


func build_detached_runtime_nodes() -> void:
	_build_node_tree()


func _ready() -> void:
	if _incremental_prewarm_started:
		return
	super._ready()
