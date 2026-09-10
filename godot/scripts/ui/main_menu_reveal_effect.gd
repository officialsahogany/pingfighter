extends Control

signal reveal_finished

const LoadingInkHazeHost := preload("res://scripts/core/loading_ink_haze_host.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BACKGROUND_PATH := "res://assets/ui/main_menu/lingpia_main_menu_bg_logo.png"
const TOTAL_DURATION_SEC := 2.20

var elapsed := 0.0
var animation_done := false
var loading_elapsed := 0.0
var ink_haze_host: Node2D = null
var first_frame_debug: Dictionary = {}
var _handoff_view_size := Vector2.ZERO
var _fade_alpha := 1.0


# Called in boot/loading, never on the first visible menu frame.
static func prewarm_assets() -> void:
	LoadingInkHazeHost.prewarm_assets(true)
	ProjectResourceLoader.load_texture(BACKGROUND_PATH)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var handoff := LoadingInkHazeHost.consume_menu_handoff()
	if handoff.is_empty():
		_finish_reveal()
		return
	loading_elapsed = float(handoff["loading_elapsed"])
	_handoff_view_size = handoff["view_size"]
	ink_haze_host = LoadingInkHazeHost.new()
	add_child(ink_haze_host)
	ink_haze_host.seed_menu_visual_clock(handoff)
	_sync_ink()
	first_frame_debug = ink_haze_host.get_debug_state()
	set_process(true)


func _process(delta: float) -> void:
	if animation_done or ink_haze_host == null:
		return
	var previous_visual: float = ink_haze_host.get_visual_elapsed_seconds()
	loading_elapsed += maxf(delta, 0.0)
	_sync_ink()
	var current_visual: float = ink_haze_host.get_visual_elapsed_seconds()
	# The fade shares the stall-absorbing visual clock, so a long scene-change
	# frame cannot skip a chunk of the reveal while the smoke barely moves.
	elapsed += maxf(0.0, current_visual - previous_visual)
	_fade_alpha = 1.0 - smoothstep(0.0, TOTAL_DURATION_SEC, elapsed)
	_sync_ink()
	queue_redraw()
	if elapsed >= TOTAL_DURATION_SEC:
		_finish_reveal()


func _sync_ink() -> void:
	ink_haze_host.show_loading(
		_handoff_view_size, loading_elapsed, false, true, _fade_alpha,
		LoadingInkHazeHost.MENU_PREFER_LIVE_VIEWPORT
	)


func _draw() -> void:
	if animation_done:
		return
	# Continue the loading screen's black backing underneath its additive ink.
	# Its alpha uses the same envelope; no cream, image copy, zoom or light band.
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.0, 0.0, 0.0, _fade_alpha))


func _finish_reveal() -> void:
	if animation_done:
		return
	animation_done = true
	_release_ink_host()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(false)
	reveal_finished.emit()


func _exit_tree() -> void:
	set_process(false)
	_release_ink_host()


func _release_ink_host() -> void:
	if is_instance_valid(ink_haze_host):
		ink_haze_host.tear_down()
		remove_child(ink_haze_host)
		ink_haze_host.free()
	ink_haze_host = null


func is_reveal_active() -> bool:
	return not animation_done
