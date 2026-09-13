extends Control

# NR-1 temporary texture-only presentation. Procedural FX belongs to the follow-up lane.
const CloudSource := preload("res://scripts/characters/smasher_wheel_cloud_fx_host.gd")
var _clouds: Array[Sprite2D] = []
var _attach_pending := false


func prepare() -> void:
	if not _clouds.is_empty():
		return
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	CloudSource.prewarm_assets()
	var texture: Texture2D = CloudSource._get_cloud_texture()
	for index in range(3):
		var cloud := Sprite2D.new()
		cloud.texture = texture
		cloud.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(cloud)
		_clouds.append(cloud)
	visible = false


func sync_state(canvas: CanvasItem, context: Dictionary, view_context: Dictionary, shake: Vector2) -> void:
	if get_parent() == null and not _attach_pending:
		_attach_pending = true
		canvas.add_child.call_deferred(self)
	var render_scale := maxf(0.001, float(view_context.get("render_scale", 1.0)))
	position = view_context.get("game_offset", Vector2.ZERO)
	size = Vector2(760.0, 750.0) * render_scale
	visible = bool(context.get("airborne", false))
	if not visible:
		return
	var anchor: Vector2 = context.get("cloud_anchor", Vector2.ZERO)
	var paddle_size: Vector2 = context.get("paddle_size", Vector2(155.0, 50.0))
	var phase := float(Time.get_ticks_msec()) / 1000.0
	for index in range(_clouds.size()):
		var cloud: Sprite2D = _clouds[index]
		if cloud.texture == null:
			continue
		cloud.position = (anchor + shake + Vector2((index - 1) * paddle_size.x * 0.13, -4.0 + sin(phase * 2.0 + index) * 2.0)) * render_scale
		cloud.scale = Vector2.ONE * (paddle_size.x * 0.9 / cloud.texture.get_width()) * render_scale
		cloud.modulate = Color(0.86, 0.94, 1.0, 0.65 if index == 1 else 0.32)


func clear() -> void:
	visible = false
