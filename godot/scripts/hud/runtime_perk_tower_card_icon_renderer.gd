extends RefCounted

# Owns Tower card icon dispatch, prepared active-item icons and lucky-pouch bitmap/fallback state. Uses shared card symbols and text.

const OverlayTextRenderer := preload("res://scripts/hud/runtime_perk_overlay_text_renderer.gd")

var _text: OverlayTextRenderer

const ChoiceCards := preload("res://scripts/hud/runtime_perk_choice_card_renderer.gd")

var _cards: ChoiceCards
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const ActiveItemHudSlotIconRenderer := preload("res://scripts/hud/active_item_hud_slot_icon_renderer.gd")

const SHOP_LUCKY_POUCH_FALLBACK_GLYPH := "?"

const SHOP_LUCKY_POUCH_ICON_PATH := (
	"res://assets/sprites/items/lucky_pouch_icon_hq_v1.png"
)

var _tower_active_item_icon_renderer: Object = ActiveItemHudSlotIconRenderer.new()

var _shop_lucky_pouch_icon_texture: Texture2D = null

var _last_shop_lucky_pouch_draw_source := "not_drawn"


func _init(text: OverlayTextRenderer, cards: ChoiceCards) -> void:
	_text = text
	_cards = cards


func _prewarm_tower_shop_choice(
	choice: Dictionary,
	active_item_hud_visuals: Object
) -> void:
	if str(choice.get("card_content_kind", "")) == "capsule":
		_prewarm_shop_lucky_pouch_icon()
	var item_data_value: Variant = choice.get("item_data", {})
	if item_data_value is Dictionary and not (item_data_value as Dictionary).is_empty():
		_tower_active_item_icon_renderer.prewarm_item_icon(
			item_data_value as Dictionary,
			active_item_hud_visuals
		)


func _prewarm_shop_lucky_pouch_icon() -> void:
	if _shop_lucky_pouch_icon_texture != null:
		return
	_shop_lucky_pouch_icon_texture = ProjectResourceLoader.load_imported_texture(
		SHOP_LUCKY_POUCH_ICON_PATH,
		"Missing approved shop lucky-pouch icon: %s",
		"Failed to load approved shop lucky-pouch icon: %s"
	)
	if _shop_lucky_pouch_icon_texture != null:
		_shop_lucky_pouch_icon_texture.get_size()


func get_shop_lucky_pouch_icon_status() -> Dictionary:
	return {
		"path": SHOP_LUCKY_POUCH_ICON_PATH,
		"ready": _shop_lucky_pouch_icon_texture != null,
		"source": (
			"approved_imagegen_v1"
			if _shop_lucky_pouch_icon_texture != null
			else "procedural_load_failure_fallback"
		),
		"last_draw_source": _last_shop_lucky_pouch_draw_source,
	}


func _draw_tower_node_card_icon(
	canvas: CanvasItem,
	choice: Dictionary,
	rect: Rect2,
	icon_renderer: Object,
	active_item_hud_visuals: Object
) -> void:
	var content_kind := str(choice.get("card_content_kind", ""))
	var item_data_value: Variant = choice.get("item_data", {})
	if content_kind == "guardian_spring_mystery":
		var mystery_center := rect.get_center()
		var mystery_radius := minf(rect.size.x, rect.size.y) * 0.34
		canvas.draw_circle(mystery_center, mystery_radius, Color(0.07, 0.16, 0.14, 0.90))
		canvas.draw_arc(
			mystery_center,
			mystery_radius,
			0.0,
			TAU,
			24,
			Color(0.58, 0.90, 0.75, 0.82),
			2.0
		)
		_text._draw_text_centered_fitted(
			canvas,
			"?",
			mystery_center + Vector2(0.0, mystery_radius * 0.18),
			maxi(18, int(round(mystery_radius * 1.15))),
			Color(0.82, 1.0, 0.91),
			mystery_radius * 1.2,
			14
		)
		return
	if content_kind == "guardian_portrait":
		if (
			icon_renderer != null
			and icon_renderer.has_method("draw_guardian_portrait")
			and bool(icon_renderer.call(
				"draw_guardian_portrait",
				canvas,
				str(choice.get("guardian_pet_id", "")),
				rect,
				1.0,
				true
			))
		):
			return
		_cards._draw_perk_symbol(
			canvas,
			rect,
			_get_color(choice.get("icon_color", Color(0.37, 0.72, 0.66))),
			"guardian",
			str(choice.get("guardian_pet_id", "")),
			1.0
		)
		return
	if (
		content_kind == "active_item"
		and item_data_value is Dictionary
		and not (item_data_value as Dictionary).is_empty()
	):
		_tower_active_item_icon_renderer.draw_icon(
			canvas,
			rect,
			item_data_value as Dictionary,
			1.0,
			active_item_hud_visuals
		)
		return
	if content_kind in ["capsule", "chance_gem"]:
		_draw_tower_supply_symbol(canvas, rect, content_kind, choice)
		return
	_cards._draw_icon(canvas, icon_renderer, choice, rect, 1.0)


func _draw_tower_supply_symbol(
	canvas: CanvasItem,
	rect: Rect2,
	content_kind: String,
	choice: Dictionary
) -> void:
	var center := rect.get_center()
	var radius := minf(rect.size.x, rect.size.y) * 0.34
	var color := _get_color(choice.get("icon_color", Color(0.58, 0.76, 0.92)))
	if content_kind == "chance_gem":
		var gem_points := PackedVector2Array([
			center + Vector2(0.0, -radius),
			center + Vector2(radius * 0.82, -radius * 0.18),
			center + Vector2(radius * 0.48, radius),
			center + Vector2(-radius * 0.48, radius),
			center + Vector2(-radius * 0.82, -radius * 0.18),
		])
		canvas.draw_colored_polygon(gem_points, Color(color, 0.90))
		canvas.draw_polyline(gem_points, Color(0.90, 0.96, 1.0), 1.5, true)
		canvas.draw_line(
			center + Vector2(-radius * 0.52, -radius * 0.18),
			center + Vector2(radius * 0.52, -radius * 0.18),
			Color(0.90, 0.96, 1.0, 0.82),
			1.2
		)
		return
	canvas.draw_circle(
		center,
		radius,
		Color(0.16, 0.11, 0.06, 0.92)
	)
	if content_kind == "capsule" and _shop_lucky_pouch_icon_texture != null:
		var icon_size := radius * 1.82
		canvas.draw_texture_rect(
			_shop_lucky_pouch_icon_texture,
			Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size),
			false
		)
		_last_shop_lucky_pouch_draw_source = "approved_imagegen_v1"
	else:
		_text._draw_text_centered_fitted(
			canvas,
			SHOP_LUCKY_POUCH_FALLBACK_GLYPH,
			center + Vector2(0.0, radius * 0.18),
			maxi(18, int(round(radius * 1.15))),
			Color(1.0, 0.94, 0.70),
			radius * 1.2,
			14
		)
		_last_shop_lucky_pouch_draw_source = "procedural_load_failure_fallback"
	# The shared circular shop frame is always the foreground pass. The approved
	# transparent pouch replaces only the former glyph, so no-frame and baked-
	# double-frame variants cannot enter the live path.
	canvas.draw_arc(
		center,
		radius,
		0.0,
		TAU,
		24,
		Color(color, 0.94),
		2.0
	)


func _get_color(value: Variant) -> Color:
	if value is Color:
		return value
	return Color.WHITE
