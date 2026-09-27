extends Node

# Boot owns these two menu pipelines before either screen becomes visible.
# Two submitted draws are required; constructing ShaderMaterial is insufficient.
const TitleLayer := preload("res://scripts/ui/main_menu_title_layer.gd")
const PreviewVfxHost := preload("res://scripts/ui/character_select_preview_vfx_host.gd")
const REQUIRED_DRAW_FRAMES := 2

var warm_viewport: SubViewport
var title_layer: WarmTitle
var plate_quad: WarmPlate
var _draw_frames := 0
var _previous_title_draws := 0
var _previous_plate_draws := 0
var _complete := false
var _headless_skip := false


class WarmTitle:
	extends TitleLayer
	var draw_count := 0
	func _draw() -> void:
		draw_count += 1


class WarmPlate:
	extends ColorRect
	var draw_count := 0
	func _draw() -> void:
		draw_count += 1


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		_headless_skip = true
		_complete = true
		return
	warm_viewport = SubViewport.new()
	warm_viewport.name = "MenuShaderWarmViewport"
	warm_viewport.size = Vector2i(64, 32)
	warm_viewport.disable_3d = true
	warm_viewport.transparent_bg = true
	warm_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(warm_viewport)
	title_layer = WarmTitle.new()
	title_layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	title_layer.size = Vector2(32.0, 32.0)
	warm_viewport.add_child(title_layer)
	title_layer.reveal_material.set_shader_parameter("reveal_progress", 0.5)
	plate_quad = WarmPlate.new()
	plate_quad.position = Vector2(32.0, 0.0)
	plate_quad.size = Vector2(32.0, 32.0)
	plate_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_material := PreviewVfxHost._build_plate_stack_material()
	var uv_rects: Array[Vector4] = []
	var weights := PackedFloat32Array()
	for index in range(8):
		uv_rects.append(Vector4(1.0, 1.0, 0.0, 0.0))
		weights.append(1.0 if index == 0 else 0.0)
		plate_material.set_shader_parameter("plate%d" % index, title_layer.texture)
	plate_material.set_shader_parameter("plate_uv", uv_rects)
	plate_material.set_shader_parameter("plate_weight", weights)
	plate_material.set_shader_parameter("plate_count", 1)
	plate_quad.material = plate_material
	warm_viewport.add_child(plate_quad)
	RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


func _on_frame_post_draw() -> void:
	if _complete or not is_inside_tree():
		return
	# Canvas redraw notifications also run while the viewport is disabled.
	# Only an enabled offscreen target can submit these pipelines to the GPU.
	if warm_viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	if title_layer.draw_count <= _previous_title_draws or plate_quad.draw_count <= _previous_plate_draws:
		return
	_previous_title_draws = title_layer.draw_count
	_previous_plate_draws = plate_quad.draw_count
	_draw_frames += 1
	if _draw_frames >= REQUIRED_DRAW_FRAMES:
		_complete = true
		warm_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	else:
		title_layer.queue_redraw()
		plate_quad.queue_redraw()


func is_complete() -> bool:
	return _complete


func get_status() -> Dictionary:
	return {"complete": _complete, "draw_frames": _draw_frames, "headless_skip": _headless_skip,
		"title_shader": TitleLayer.REVEAL_SHADER.resource_path,
		"plate_shader": PreviewVfxHost.PLATE_STACK_SHADER.resource_path}


func _exit_tree() -> void:
	if RenderingServer.frame_post_draw.is_connected(_on_frame_post_draw):
		RenderingServer.frame_post_draw.disconnect(_on_frame_post_draw)
	title_layer = null
	plate_quad = null
	warm_viewport = null
