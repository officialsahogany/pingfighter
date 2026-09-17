extends "res://scripts/core/battle_field_fx_host.gd"

const Assets := preload("res://scripts/stages/stage5/stage5_mukhyeon_assets.gd")
const State := preload("res://scripts/stages/stage5/stage5_mukhyeon_state.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
# Boot default only. sync_state() resizes the clip to the context width so the
# 1334 full-bleed field is not cut at the 760 authored edge.
const FIELD_SIZE := Vector2(760.0, 750.0)
const PORTAL_STAMP_SIZE := Vector2(96.0, 112.0)
const SHARD_STAMP_SIZE := Vector2(36.0, 66.0)

class BitmapLayer:
	extends Control
	var state: Dictionary = {}
	var shake := Vector2.ZERO
	var field_width := 760.0
	var boss_center := Vector2(380.0, 95.0)
	var ball_center := Vector2.ZERO

	# Same x source as the collision rects: the state's cached portal_x /
	# shard_x arrays when present, else the state's static width formula.
	func portal_center(index: int) -> Vector2:
		var xs: Array = state.get("portal_x", [])
		var x := float(xs[index]) if index < xs.size() else State.portal_x_for(field_width, index)
		return Vector2(x, State.PORTAL_Y)

	func shard_warning_center(index: int) -> Vector2:
		var xs: Array = state.get("shard_x", [])
		var x := float(xs[index]) if index < xs.size() else State.shard_x_for(field_width, index)
		return Vector2(x, State.SHARD_SPAWN_Y)

	func _draw() -> void:
		var frame := int(float(state.get("clock_sec", 0.0)) * 16.0) % 16
		if float(state.get("portal_warning", 0.0)) > 0.0 or float(state.get("portal_remaining", 0.0)) > 0.0:
			var opacity := 0.45 if float(state.get("portal_warning", 0.0)) > 0.0 else 1.0
			for index in range(State.PORTAL_X_RATIO.size()):
				_stamp("portal", portal_center(index), PORTAL_STAMP_SIZE, frame, opacity)
		if float(state.get("shard_warning", 0.0)) > 0.0:
			for index in range(State.SHARD_X_AUTHORED.size()):
				_stamp("shard", shard_warning_center(index), SHARD_STAMP_SIZE, frame, 0.55)
		for shard: Dictionary in state.get("shards", []):
			_stamp("shard", shard["pos"], SHARD_STAMP_SIZE, frame, 1.0)
		for flash: Dictionary in state.get("flashes", []):
			var portal := bool(flash["portal"])
			_stamp("portal" if portal else "shard", flash["pos"], Vector2(100.0, 112.0) if portal else Vector2(42.0, 72.0), frame, float(flash["remaining"]) / 0.3)
		if bool(state.get("charge_ready", false)):
			_stamp("portal", boss_center + Vector2(25.0, -10.0), Vector2(28.0, 32.0), frame, 0.9)
		if float(state.get("charge_flash", 0.0)) > 0.0:
			_stamp("portal", ball_center, Vector2(42.0, 48.0), frame, float(state["charge_flash"]) / 0.4)

	func _stamp(key: String, center: Vector2, size: Vector2, frame: int, opacity: float) -> void:
		var texture := Assets.get_texture(key)
		if texture != null:
			draw_texture_rect_region(texture, Rect2(center + shake - size * 0.5, size), Assets.fx_region(key, frame), Color(1.0, 1.0, 1.0, opacity))

var _clip: Control
var _paint: BitmapLayer

func prewarm_node_pipeline() -> void:
	if _clip != null:
		return
	_clip = Control.new()
	_clip.name = "MukhyeonPlayfieldClip"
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

static func field_size(context: Dictionary) -> Vector2:
	return Vector2(State.width_of(context), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))

func _apply_field_size(size: Vector2) -> void:
	# Control.size writes re-layout even when unchanged; gate the assignment.
	if not _clip.size.is_equal_approx(size):
		_clip.size = size
	if not _paint.size.is_equal_approx(size):
		_paint.size = size
	_paint.field_width = size.x

func sync_state(context: Dictionary, shake: Vector2) -> void:
	if _paint == null:
		return
	if int(context.get("current_stage", 0)) != 5 or str(context.get("stage_boss_variant", "")) != "mukhyeon" or not bool(context.get("ball_active", false)) or bool(context.get("waiting_for_serve", false)):
		tear_down(false)
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	var size := field_size(context)
	_apply_field_size(size)
	_paint.state = context.get("stage5_mukhyeon", {})
	_paint.shake = shake
	var paddle: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	var pos: Vector2 = context.get("boss_pos", Vector2(State.boss_center_x_for(size.x) - paddle.x * 0.5, WidthPolicy.get_boss_lane_y(size.x)))
	_paint.boss_center = pos + Vector2(paddle.x * 0.5, 65.0)
	_paint.ball_center = context.get("ball_pos", Vector2.ZERO)
	_paint.queue_redraw()
	show()

func tear_down(free_self: bool = false) -> void:
	if _paint != null:
		_paint.state = {}
		_paint.queue_redraw()
	super.tear_down(free_self)

func get_debug_state() -> Dictionary:
	return {"visible": visible, "clip_contents": _clip != null and _clip.clip_contents, "clip_size": _clip.size if _clip != null else Vector2.ZERO, "paint_size": _paint.size if _paint != null else Vector2.ZERO, "field_width": _paint.field_width if _paint != null else 0.0, "state_empty": _paint == null or _paint.state.is_empty()}
