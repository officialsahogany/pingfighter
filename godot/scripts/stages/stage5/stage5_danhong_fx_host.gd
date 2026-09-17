extends "res://scripts/core/battle_field_fx_host.gd"

const Assets := preload("res://scripts/stages/stage5/stage5_danhong_assets.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
# Boot default only. sync_state() resizes the clip to the context width so the
# 1334 full-bleed field is not cut at the 760 authored edge.
const FIELD_SIZE := Vector2(760.0, 750.0)

class BitmapLayer:
	extends Control
	var state: Dictionary = {}
	var shake := Vector2.ZERO

	func _draw() -> void:
		for talisman: Dictionary in state.get("talismans", []):
			if bool(talisman.get("alive", false)):
				var rect: Rect2 = talisman["rect"]
				_stamp("talisman", Rect2(rect.position + shake, rect.size), Color.WHITE)
		for flash: Dictionary in state.get("break_flashes", []):
			var center: Vector2 = flash["pos"]
			_stamp("seal", Rect2(center + shake - Vector2(43.0, 43.0), Vector2(86.0, 86.0)), Color(1.0, 0.7, 0.35, float(flash["remaining"]) / 0.28))
		for fire: Dictionary in state.get("fires", []):
			var age := float(fire["age"])
			var x := float(fire["x"])
			var bottom := float(fire["bottom"])
			if age < 1.0:
				# Fixed footprint, full one-second anticipation. Bitmap source owns
				# the shape; only position, size and opacity are animated here.
				_stamp("seal", Rect2(Vector2(x - 38.0, bottom - 55.0) + shake, Vector2(76.0, 40.0)), Color(1.0, 0.72, 0.44, 0.55 + age * 0.45))
			else:
				var texture := Assets.get_texture("flame")
				if texture != null:
					var frame := clampi(int((age - 1.0) / 0.35 * 16.0), 0, 15)
					var region := Rect2(Vector2(float(frame % 4), floorf(float(frame) / 4.0)) * 256.0, Vector2(256.0, 256.0))
					draw_texture_rect_region(texture, Rect2(Vector2(x - 43.0, bottom - 205.0) + shake, Vector2(86.0, 215.0)), region, Color(1.0, 1.0, 1.0, 0.88))

	func _stamp(key: String, rect: Rect2, tint: Color) -> void:
		var texture := Assets.get_texture(key)
		if texture != null:
			draw_texture_rect(texture, rect, false, tint)

var _clip: Control
var _paint: BitmapLayer


static func field_size(context: Dictionary) -> Vector2:
	return Vector2(maxf(1.0, float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


func _apply_field_size(size: Vector2) -> void:
	# Control.size writes re-layout even when unchanged; gate the assignment.
	if not _clip.size.is_equal_approx(size):
		_clip.size = size
	if not _paint.size.is_equal_approx(size):
		_paint.size = size


func prewarm_node_pipeline() -> void:
	if _clip != null:
		return
	_clip = Control.new()
	_clip.name = "DanhongPlayfieldClip"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size = FIELD_SIZE
	add_child(_clip)
	_paint = BitmapLayer.new()
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.size = FIELD_SIZE
	_clip.add_child(_paint)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top_level = true
	z_as_relative = false
	z_index = 6
	hide()


func sync_state(context: Dictionary, shake: Vector2) -> void:
	if _paint == null:
		return
	var data: Dictionary = context.get("stage5_danhong", {})
	var enabled := str(context.get("stage_boss_variant", "")) == "danhong" and bool(context.get("ball_active", false)) and not bool(context.get("waiting_for_serve", false))
	if not enabled:
		tear_down(false)
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	_apply_field_size(field_size(context))
	_paint.state = data
	_paint.shake = shake
	_paint.queue_redraw()
	show()


func tear_down(free_self: bool = false) -> void:
	if _paint != null:
		_paint.state = {}
		_paint.queue_redraw()
	super.tear_down(free_self)


func get_debug_state() -> Dictionary:
	return {"visible": visible, "clip_contents": _clip != null and _clip.clip_contents, "clip_size": _clip.size if _clip != null else Vector2.ZERO, "paint_size": _paint.size if _paint != null else Vector2.ZERO, "state_empty": _paint == null or _paint.state.is_empty()}
