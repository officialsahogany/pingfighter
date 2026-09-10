extends Control

signal reveal_finished

const LoadingInkHazeHost := preload("res://scripts/core/loading_ink_haze_host.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TitleLayer := preload("res://scripts/ui/main_menu_title_layer.gd")
const BACKGROUND_PATH := TitleLayer.BACKGROUND_PATH
const InkCloudData := preload("res://assets/ui/main_menu/main_menu_ink_cloud_mask.tres")
const TOTAL_DURATION_SEC := 2.20
const MASK_CLEAR_FRACTION := 0.62
const MASK_CROSSFADE_FRACTION := 0.64

var elapsed := 0.0
var animation_done := false
var loading_elapsed := 0.0
var ink_haze_host: Node2D = null
var first_frame_debug: Dictionary = {}
var _handoff_view_size := Vector2.ZERO
var _fade_alpha := 1.0
var _mask_texture: Texture2D = null
var _title_layer: TextureRect = null
var _title_started := false


# Called in boot/loading, never on the first visible menu frame.
static func prewarm_assets() -> void:
	LoadingInkHazeHost.prewarm_assets(true)
	ProjectResourceLoader.load_texture(BACKGROUND_PATH)
	TitleLayer.prewarm_assets()
	ProjectResourceLoader.load_imported_texture(str(InkCloudData.get_meta("mask_path")))


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_title_layer = get_node_or_null("../TitleLayer") as TextureRect
	if _title_layer != null:
		_title_layer.reveal_finished.connect(_finish_reveal)
	var handoff := LoadingInkHazeHost.consume_menu_handoff()
	if handoff.is_empty():
		_finish_reveal()
		return
	loading_elapsed = float(handoff["loading_elapsed"])
	_handoff_view_size = handoff["view_size"]
	_mask_texture = ProjectResourceLoader.get_cached_texture(str(InkCloudData.get_meta("mask_path")))
	assert(_mask_texture != null, "MT-B mask must be prewarmed by boot before menu entry")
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
	_fade_alpha = 1.0 - smoothstep(0.0, TOTAL_DURATION_SEC * MASK_CLEAR_FRACTION, elapsed)
	_sync_ink()
	queue_redraw()
	if elapsed >= TOTAL_DURATION_SEC:
		_finish_ink_morph()


func _finish_ink_morph() -> void:
	_fade_alpha = 0.0
	_mask_texture = null
	_release_ink_host()
	set_process(false)
	_title_started = true
	queue_redraw()
	if _title_layer != null:
		_title_layer.begin_reveal()
	else:
		_finish_reveal()


func _sync_ink() -> void:
	ink_haze_host.show_loading(
		_handoff_view_size, loading_elapsed, false, true, 1.0,
		LoadingInkHazeHost.MENU_PREFER_LIVE_VIEWPORT
	)
	var inside_alpha := 1.0 - smoothstep(TOTAL_DURATION_SEC * MASK_CROSSFADE_FRACTION, TOTAL_DURATION_SEC, elapsed)
	ink_haze_host.sync_menu_morph(_mask_texture, mask_canvas_rect(get_viewport_rect().size), _fade_alpha, inside_alpha)


static func mask_canvas_rect(view_size: Vector2) -> Rect2:
	var target: Rect2 = InkCloudData.get_meta("target_rect")
	var source_size: Vector2 = InkCloudData.get_meta("canvas_size")
	var projection_scale := view_size / source_size
	return Rect2(target.position * projection_scale, target.size * projection_scale)


func _draw() -> void:
	if animation_done or _title_started:
		return
	# Continue the loading screen's black backing underneath its additive ink.
	# Only the outside envelope clears the backing. The retained smoke then
	# crossfades to the motif ALREADY in Background; never draw a second motif.
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color(0.0, 0.0, 0.0, _fade_alpha))


func _finish_reveal() -> void:
	if animation_done:
		return
	animation_done = true
	if _title_layer != null:
		_title_layer.finish_reveal()
	_fade_alpha = 0.0
	_mask_texture = null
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
