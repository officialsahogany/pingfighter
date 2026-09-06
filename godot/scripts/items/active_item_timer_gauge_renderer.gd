extends RefCounted

const SustainedGauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")

const LONG_BOOST_ICON_PATH := ActiveItemCatalog.LONG_BOOST_ICON_PATH
const DOPING_POTION_ICON_PATH := ActiveItemCatalog.DOPING_POTION_ICON_PATH
const VITAMIN_PILL_ICON_PATH := ActiveItemCatalog.VITAMIN_PILL_ICON_PATH
const STRANGE_VIAL_ICON_PATH := ActiveItemCatalog.STRANGE_VIAL_ICON_PATH
const MAGNET_FIELD_ICON_PATH := ActiveItemCatalog.MAGNET_FIELD_ICON_PATH
const HOLY_BARRIER_ICON_PATH := ActiveItemCatalog.HOLY_BARRIER_ICON_PATH
const DASH_BOOST_ICON_PATH := "res://assets/sprites/items/dash_boost.png"
const DURATION_GAUGE_FRAME_PATH := SustainedGauge.DURATION_GAUGE_FRAME_PATH
const FIELD_WIDTH := 760.0
const FIELD_HEIGHT := 750.0
const LONG_BOOST_TIMER_BAR_SIZE := SustainedGauge.Stack.TIMER_BAR_SIZE
const LONG_BOOST_TIMER_BAR_MARGIN := SustainedGauge.Stack.TIMER_BAR_MARGIN
const LONG_BOOST_TIMER_STACK_SPACING := SustainedGauge.Stack.TIMER_STACK_SPACING
const LONG_BOOST_TIMER_ICON_SIZE := 28.0
const DURATION_GAUGE_STACK_ROW_SPAN := SustainedGauge.DURATION_GAUGE_STACK_ROW_SPAN
const DURATION_GAUGE_FRAME_SOURCE_SIZE := SustainedGauge.DURATION_GAUGE_FRAME_SOURCE_SIZE
const DURATION_GAUGE_FRAME_ALPHA_BOUNDS := SustainedGauge.DURATION_GAUGE_FRAME_ALPHA_BOUNDS
const DURATION_GAUGE_FRAME_CHANNEL_RECT := SustainedGauge.DURATION_GAUGE_FRAME_CHANNEL_RECT
const DURATION_GAUGE_FRAME_ICON_APERTURE_RECT := SustainedGauge.DURATION_GAUGE_FRAME_ICON_APERTURE_RECT
const DURATION_GAUGE_FRAME_BAR_SOURCE_RECT := SustainedGauge.DURATION_GAUGE_FRAME_BAR_SOURCE_RECT
const DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT := SustainedGauge.DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT
const DURATION_GAUGE_ICON_APERTURE_HEIGHT := SustainedGauge.DURATION_GAUGE_ICON_APERTURE_HEIGHT
const DURATION_GAUGE_ICON_DRAW_SIZE := SustainedGauge.DURATION_GAUGE_ICON_DRAW_SIZE
const DURATION_GAUGE_CHANNEL_BACKGROUND := SustainedGauge.DURATION_GAUGE_CHANNEL_BACKGROUND

var long_boost_icon_texture: Texture2D
var doping_potion_icon_texture: Texture2D
var vitamin_pill_icon_texture: Texture2D
var strange_vial_icon_texture: Texture2D
var magnet_field_icon_texture: Texture2D
var holy_barrier_icon_texture: Texture2D
var dash_boost_icon_texture: Texture2D
var duration_gauge_frame_texture: Texture2D:
	get: return SustainedGauge.frame_texture
	set(value): SustainedGauge.frame_texture = value


func prewarm_assets() -> void:
	prewarm_duration_gauge_frame()
	_touch_texture(get_long_boost_icon_texture())
	_touch_texture(get_doping_potion_icon_texture())
	_touch_texture(get_vitamin_pill_icon_texture())
	_touch_texture(get_strange_vial_icon_texture())
	_touch_texture(get_magnet_field_icon_texture())
	_touch_texture(get_holy_barrier_icon_texture())
	_touch_texture(get_dash_boost_icon_texture())


func prewarm_duration_gauge_frame() -> void:
	SustainedGauge.prewarm()


func draw_magnet_field_timer_gauge(canvas: CanvasItem, timer_context: Dictionary, stack_index: int) -> void:
	var timer_frames := float(timer_context.get("timer_frames", 0.0))
	if not bool(timer_context.get("active", false)) or timer_frames <= 0.0:
		return
	var ratio := clampf(timer_frames / maxf(1.0, float(timer_context.get("initial_timer_frames", 0.0))), 0.0, 1.0)
	SustainedGauge.draw(canvas, stack_index, ratio, magnet_field_icon_texture, "",
		&"violet",
		SustainedGauge.is_reduced_lod(), &"magnet_field")


func draw_doping_potion_timer_gauge(canvas: CanvasItem, timer_context: Dictionary, stack_index: int) -> void:
	var timer_frames := float(timer_context.get("timer_frames", 0.0))
	if not bool(timer_context.get("active", false)) or timer_frames <= 0.0:
		return
	var ratio := clampf(timer_frames / maxf(1.0, float(timer_context.get("initial_timer_frames", 0.0))), 0.0, 1.0)
	SustainedGauge.draw(canvas, stack_index, ratio, doping_potion_icon_texture, "",
		&"red",
		SustainedGauge.is_reduced_lod(), &"doping_potion")


func draw_holy_barrier_timer_gauge(canvas: CanvasItem, timer_context: Dictionary, stack_index: int) -> void:
	var timer_frames := float(timer_context.get("timer_frames", 0.0))
	if not bool(timer_context.get("active", false)) or timer_frames <= 0.0:
		return
	var ratio := clampf(timer_frames / maxf(1.0, float(timer_context.get("initial_timer_frames", 0.0))), 0.0, 1.0)
	SustainedGauge.draw(canvas, stack_index, ratio, holy_barrier_icon_texture, "",
		&"gold",
		SustainedGauge.is_reduced_lod(), &"holy_barrier")


func draw_dash_boost_timer_gauge(canvas: CanvasItem, timer_context: Dictionary, stack_index: int) -> void:
	var timer_frames := float(timer_context.get("timer_frames", 0.0))
	if not bool(timer_context.get("active", false)) or timer_frames <= 0.0:
		return
	var ratio := clampf(timer_frames / maxf(1.0, float(timer_context.get("initial_timer_frames", 0.0))), 0.0, 1.0)
	SustainedGauge.draw(canvas, stack_index, ratio, dash_boost_icon_texture, "",
		&"cyan",
		SustainedGauge.is_reduced_lod(), &"dash_boost")


func draw_vitamin_pill_timer_gauge(canvas: CanvasItem, timer_context: Dictionary, stack_index: int) -> void:
	var timer_frames := float(timer_context.get("timer_frames", 0.0))
	if not bool(timer_context.get("active", false)) or timer_frames <= 0.0:
		return
	var ratio := clampf(timer_frames / maxf(1.0, float(timer_context.get("initial_timer_frames", 0.0))), 0.0, 1.0)
	SustainedGauge.draw(canvas, stack_index, ratio, vitamin_pill_icon_texture, "",
		&"cyan",
		SustainedGauge.is_reduced_lod(), &"vitamin_pill")


func draw_strange_vial_timer_gauge(canvas: CanvasItem, timer_context: Dictionary, stack_index: int) -> void:
	var timer_frames := float(timer_context.get("timer_frames", 0.0))
	if not bool(timer_context.get("active", false)) or timer_frames <= 0.0:
		return
	var ratio := clampf(timer_frames / maxf(1.0, float(timer_context.get("initial_timer_frames", 0.0))), 0.0, 1.0)
	SustainedGauge.draw(canvas, stack_index, ratio, strange_vial_icon_texture, "",
		&"violet" if str(timer_context.get("effect_type", "")) == "enlarge" else &"jade",
		SustainedGauge.is_reduced_lod(), &"strange_vial")


func draw_long_boost_timer_gauge(canvas: CanvasItem, timer_context: Dictionary, stack_index: int) -> void:
	var timer_frames := float(timer_context.get("timer_frames", 0.0))
	if not bool(timer_context.get("active", false)) or timer_frames <= 0.0:
		return
	var ratio := clampf(timer_frames / maxf(1.0, float(timer_context.get("initial_timer_frames", 0.0))), 0.0, 1.0)
	SustainedGauge.draw(canvas, stack_index, ratio, long_boost_icon_texture, "",
		&"gold",
		SustainedGauge.is_reduced_lod(), &"long_boost")


func get_duration_gauge_frame_texture() -> Texture2D:
	SustainedGauge.prewarm()
	return SustainedGauge.frame_texture


static func get_duration_gauge_chrome_layout(frame_rect: Rect2) -> Dictionary:
	return SustainedGauge.get_duration_gauge_chrome_layout(frame_rect)


static func get_duration_gauge_bar_destination(frame_rect: Rect2) -> Rect2:
	return SustainedGauge.get_duration_gauge_bar_destination(frame_rect)


static func get_duration_gauge_icon_center(frame_rect: Rect2) -> Vector2:
	return SustainedGauge.get_duration_gauge_icon_center(frame_rect)


static func get_duration_gauge_collar_destination(frame_rect: Rect2) -> Rect2:
	return SustainedGauge.get_duration_gauge_collar_destination(frame_rect)


static func get_duration_gauge_chrome_bounds(frame_rect: Rect2) -> Rect2:
	return SustainedGauge.get_duration_gauge_chrome_bounds(frame_rect)


func _draw_duration_gauge_chrome(canvas: CanvasItem, frame_rect: Rect2) -> bool:
	return SustainedGauge.draw_chrome(canvas, frame_rect) == 2


func get_long_boost_icon_texture() -> Texture2D:
	if long_boost_icon_texture == null:
		long_boost_icon_texture = ProjectResourceLoader.load_texture(
			LONG_BOOST_ICON_PATH,
			"Missing long boost icon at %s",
			"Failed to load long boost icon at %s"
		)
	return long_boost_icon_texture


func get_doping_potion_icon_texture() -> Texture2D:
	if doping_potion_icon_texture == null:
		doping_potion_icon_texture = ProjectResourceLoader.load_texture(
			DOPING_POTION_ICON_PATH,
			"Missing doping potion icon at %s",
			"Failed to load doping potion icon at %s"
		)
	return doping_potion_icon_texture


func get_vitamin_pill_icon_texture() -> Texture2D:
	if vitamin_pill_icon_texture == null:
		vitamin_pill_icon_texture = ProjectResourceLoader.load_texture(
			VITAMIN_PILL_ICON_PATH,
			"Missing vitamin pill icon at %s",
			"Failed to load vitamin pill icon at %s"
		)
	return vitamin_pill_icon_texture


func get_strange_vial_icon_texture() -> Texture2D:
	if strange_vial_icon_texture == null:
		strange_vial_icon_texture = ProjectResourceLoader.load_texture(
			STRANGE_VIAL_ICON_PATH,
			"Missing strange vial icon at %s",
			"Failed to load strange vial icon at %s"
		)
	return strange_vial_icon_texture


func get_magnet_field_icon_texture() -> Texture2D:
	if magnet_field_icon_texture == null:
		magnet_field_icon_texture = ProjectResourceLoader.load_texture(
			MAGNET_FIELD_ICON_PATH,
			"Missing magnet field icon at %s",
			"Failed to load magnet field icon at %s"
		)
	return magnet_field_icon_texture


func get_holy_barrier_icon_texture() -> Texture2D:
	if holy_barrier_icon_texture == null:
		holy_barrier_icon_texture = ProjectResourceLoader.load_texture(
			HOLY_BARRIER_ICON_PATH,
			"Missing holy barrier icon at %s",
			"Failed to load holy barrier icon at %s"
		)
	return holy_barrier_icon_texture


func get_dash_boost_icon_texture() -> Texture2D:
	if dash_boost_icon_texture == null:
		dash_boost_icon_texture = ProjectResourceLoader.load_texture(
			DASH_BOOST_ICON_PATH,
			"Missing dash boost icon at %s",
			"Failed to load dash boost icon at %s"
		)
	return dash_boost_icon_texture


func _get_timer_bar_position(stack_index: int) -> Vector2:
	return SustainedGauge.get_timer_bar_position(stack_index)


func _touch_texture(texture: Texture2D) -> void:
	if texture != null:
		texture.get_size()
