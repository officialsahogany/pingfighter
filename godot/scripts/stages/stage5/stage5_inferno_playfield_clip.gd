extends Node2D

const Geometry := preload("res://scripts/stages/stage5/stage5_inferno_geometry.gd")
const ClipMaterial := preload("res://scripts/effects/screen_clip_canvas_material.gd")

var _playfield_clip: Control
var _layers: Node2D


func _get_fx_layer_root() -> Node2D:
	if _layers == null:
		_playfield_clip = Control.new()
		_playfield_clip.name = "PlayfieldClip"
		_playfield_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_playfield_clip)
		_layers = Node2D.new()
		_layers.name = "Layers"
		_playfield_clip.add_child(_layers)
	return _layers


func _apply_playfield_clip(state: Dictionary, materials: Array) -> void:
	_get_fx_layer_root()
	var rect: Rect2 = state.get("playfield_clip_rect", Rect2())
	var enabled := rect.has_area()
	_playfield_clip.clip_contents = enabled
	var local_origin := (rect.position - position) / scale
	_playfield_clip.position = local_origin if enabled else Vector2.ZERO
	_playfield_clip.size = rect.size / scale if enabled else Vector2.ZERO
	_layers.position = -_playfield_clip.position
	var transform := Transform2D.IDENTITY
	if is_inside_tree() and get_viewport() != null:
		transform = get_viewport().get_final_transform() * get_canvas_transform()
	for material: ShaderMaterial in materials:
		ClipMaterial.apply_clip(material, enabled, transform * rect.position, transform * rect.end)


static func field_size(context: Dictionary) -> Vector2:
	return Geometry.field_size(context)


static func field_center(context: Dictionary) -> Vector2:
	return Geometry.field_center(context)


static func clip_rect(context: Dictionary) -> Rect2:
	return Geometry.clip_rect(context)
