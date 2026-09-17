extends RefCounted

# Compose shipped Pokhwatan pixels inside the registered, prewarmed field host.
const GrenadeRenderer := preload("res://scripts/items/active_item_throw_grenade_renderer.gd")
const RingCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")
const FxHost := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_fx_host.gd")
var _grenade := GrenadeRenderer.new()
var _ring: Texture2D
var host: Node2D


func prewarm_assets() -> void:
	_grenade.prewarm_assets()
	_ring = RingCache.get_full_ring_texture()


func prewarm_runtime_nodes(owner: Object) -> void:
	if is_instance_valid(host) or not (owner is CanvasItem): return
	host = FxHost.new()
	host.name = "SanjeokBombFx"
	host.prepare(_grenade, _ring)
	host.attach_to_canvas(owner)


func draw(_canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if is_instance_valid(host): host.sync(context, shake_offset)


func clear_transient_canvas_items() -> void:
	if is_instance_valid(host): host.tear_down()
