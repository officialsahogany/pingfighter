extends RefCounted

# Composition and lifecycle owner for the Sanjeok club-strike charge gauge and
# impact light. Stage 1 actor prewarm bakes the fragments one per step and
# attaches the registered host; the actor draw only synchronises it.
const Textures := preload("res://scripts/tower_ascent/tower_sanjeok_club_fx_textures.gd")
const FxHost := preload("res://scripts/tower_ascent/tower_sanjeok_club_fx_host.gd")
# The unified camera shake lives in the canvas draw transform and actors get
# ZERO. A detached node does not inherit that transform, so read the sample
# the scene drawer publishes for this canvas's playfield pass. Without it the
# host stays unshaken, like every other detached battle host.
const PLAYFIELD_SURFACE_META := &"_battle_playfield_draw_surface"

var host: Node2D


func prewarm_assets_step() -> bool:
	return Textures.prewarm_step()


func prewarm_runtime_nodes(owner: Object) -> void:
	if is_instance_valid(host) or not (owner is CanvasItem):
		return
	host = FxHost.new()
	host.name = "SanjeokClubFx"
	host.prepare()
	host.attach_to_canvas(owner)


func draw(canvas: CanvasItem, context: Dictionary, shake_offset: Vector2) -> void:
	if is_instance_valid(host):
		host.sync(context, shake_offset + camera_shake(canvas))


func clear_transient_canvas_items() -> void:
	if is_instance_valid(host):
		host.tear_down()


static func camera_shake(canvas: Object) -> Vector2:
	if canvas == null or not canvas.has_meta(PLAYFIELD_SURFACE_META):
		return Vector2.ZERO
	var surface: Variant = canvas.get_meta(PLAYFIELD_SURFACE_META)
	if not surface is Dictionary:
		return Vector2.ZERO
	var shake: Variant = (surface as Dictionary).get("shake_offset", Vector2.ZERO)
	return shake if shake is Vector2 else Vector2.ZERO
