extends Control
## The menu exit and character-select entry share MT-A's one-shot ink clock.
## This boundary is independent of the character confirmation/battle intro.

signal cover_finished
signal reveal_finished

const Ink := preload("res://scripts/core/loading_ink_haze_host.gd")
# Cover and uncover are deliberately separate: bright paper -> ink -> dark art.
const COVER_SECONDS := 1.40
const UNCOVER_SECONDS := 1.20
const UNCOVER_EXPONENT := 0.70
const INITIAL_INK_SECONDS := 8.60
# A fully opaque seam must remain brighter than the destination. Black would
# produce a second, upward brightness step when the dark scene is uncovered.
const SEAM_COLOR := Color(0.16, 0.171, 0.203, 1.0)

@export var incoming := false

var ink_haze_host: Node2D
var elapsed := 0.0
var loading_elapsed := INITIAL_INK_SECONDS
var fade_alpha := 0.0
var active := false
var covered := false
var first_frame_debug: Dictionary = {}
var _view_size := Vector2.ZERO
var _first_frame_pending := false


func _ready() -> void:
	z_as_relative = false
	z_index = Ink.HOST_Z_INDEX - 1
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	set_process_input(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	if not incoming:
		Ink.prewarm_assets(true)
		return
	var handoff := Ink.consume_menu_handoff()
	if handoff.is_empty():
		return
	loading_elapsed = float(handoff.get("loading_elapsed", 0.0))
	_view_size = handoff.get("view_size", size)
	fade_alpha = 1.0
	_create_host()
	ink_haze_host.seed_menu_visual_clock(handoff)
	_sync_ink()
	first_frame_debug = ink_haze_host.get_debug_state()
	_first_frame_pending = true
	_activate()


func begin_cover() -> void:
	if incoming or active:
		return
	elapsed = 0.0
	loading_elapsed = INITIAL_INK_SECONDS
	fade_alpha = 0.0
	covered = false
	_view_size = size
	_create_host()
	_sync_ink()
	_activate()


func _activate() -> void:
	active = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	set_process_input(true)
	queue_redraw()


func _create_host() -> void:
	ink_haze_host = Ink.new()
	add_child(ink_haze_host)


func _process(delta: float) -> void:
	if not active or covered:
		return
	if _first_frame_pending:
		_first_frame_pending = false
		return
	# As in main_menu_reveal_effect: use the stall-absorbing visual clock for
	# both alpha and texture motion; wall-clock stalls cannot skip the cover.
	var previous_visual: float = ink_haze_host.get_visual_elapsed_seconds()
	loading_elapsed += maxf(delta, 0.0)
	_sync_ink()
	elapsed += maxf(ink_haze_host.get_visual_elapsed_seconds() - previous_visual, 0.0)
	if incoming:
		fade_alpha = uncover_alpha(elapsed)
	else:
		fade_alpha = cover_alpha(elapsed)
	_sync_ink()
	queue_redraw()
	if incoming and elapsed >= UNCOVER_SECONDS:
		cancel()
		reveal_finished.emit()
	elif not incoming and elapsed >= COVER_SECONDS:
		covered = true
		set_process(false)
		cover_finished.emit()


static func cover_alpha(seconds: float) -> float:
	return clampf(seconds / COVER_SECONDS, 0.0, 1.0)


static func uncover_alpha(seconds: float) -> float:
	return 1.0 - pow(clampf(seconds / UNCOVER_SECONDS, 0.0, 1.0), UNCOVER_EXPONENT)


func _sync_ink() -> void:
	ink_haze_host.show_loading(
		_view_size, loading_elapsed, false, true, fade_alpha,
		Ink.MENU_PREFER_LIVE_VIEWPORT
	)


func _draw() -> void:
	if active:
		var color := SEAM_COLOR
		color.a = fade_alpha
		draw_rect(Rect2(Vector2.ZERO, size), color)


func _input(_event: InputEvent) -> void:
	if active:
		get_viewport().set_input_as_handled()


func wait_for_covered_frame() -> void:
	if not active:
		return
	if not covered:
		await cover_finished
	# Publish the frame actually presented, while its clock is frozen.
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw


func publish_handoff() -> void:
	if covered and ink_haze_host != null:
		ink_haze_host.publish_menu_handoff(loading_elapsed)
		_release_host()


func cancel() -> void:
	active = false
	covered = false
	set_process(false)
	set_process_input(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_release_host()


func _release_host() -> void:
	if ink_haze_host != null:
		ink_haze_host.tear_down()
		ink_haze_host.free()
		ink_haze_host = null


func _exit_tree() -> void:
	cancel()
