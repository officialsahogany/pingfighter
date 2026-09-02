extends RefCounted

const PerkFusionIconKey := preload("res://scripts/characters/perk_fusion_icon_key.gd")

# Vampire-Survivors-style acquired-perk strip (2026-07-09 request): a vertical stack
# of large perk icons in the top-left letterbox margin, showing the player's current
# passive-perk build at a glance during battle.
#
# Excludes active-skill unlock perks (they live in the 5-orb skill HUD and do not
# consume a perk slot) so the strip mirrors the "현재 퍽" list.

const LEGACY_ICON_SIZE_BASE := 26.0
const ICON_SIZE_BASE := LEGACY_ICON_SIZE_BASE * 2.0
const GAP_BASE := 4.0
const MARGIN_BASE := 6.0
# Stage1PillarUiRenderer's currency band begins at +8 and is 40 source pixels
# tall. Start the vertical stack after that shared top band so the second cell
# cannot clip the gold/Muhon HUD while keeping the strip in the upper-left.
const CURRENCY_BAND_BOTTOM_BASE := 48.0
const TOP_MARGIN_BASE := CURRENCY_BAND_BOTTOM_BASE + GAP_BASE
const POINTER_OUTSIDE_VIEW := Vector2(-1.0e20, -1.0e20)

# Activation color is intentionally catalog-family based instead of amplifying
# each icon's arbitrary accent. This keeps the one-shot HUD read consistent
# across every consumer while still preserving six visibly distinct families.
const ACTIVATION_FX_FAMILY_MOBILITY := "mobility"
const ACTIVATION_FX_FAMILY_ACQUISITION := "acquisition"
const ACTIVATION_FX_FAMILY_TRAINING := "training"
const ACTIVATION_FX_FAMILY_COMBAT := "combat"
const ACTIVATION_FX_FAMILY_MYTHIC := "mythic"
const ACTIVATION_FX_FAMILY_FUSION_OTHER := "fusion_other"
const ACTIVATION_FX_PALETTE := {
	ACTIVATION_FX_FAMILY_MOBILITY: Color(0.39, 0.75, 0.84),
	ACTIVATION_FX_FAMILY_ACQUISITION: Color(0.83, 0.66, 0.36),
	ACTIVATION_FX_FAMILY_TRAINING: Color(0.41, 0.72, 0.57),
	ACTIVATION_FX_FAMILY_COMBAT: Color(0.82, 0.44, 0.41),
	ACTIVATION_FX_FAMILY_MYTHIC: Color(0.86, 0.75, 0.42),
	ACTIVATION_FX_FAMILY_FUSION_OTHER: Color(0.62, 0.51, 0.81),
}

var _cache_hash := 0
var _cache_ready := false
var _cache_entries: Array = []


# Filtered, sorted list of {id, color, level} for the owned passive perks.
func build_strip_entries(levels: Dictionary, catalog: Object, display_projection: Dictionary = {}) -> Array:
	var entries: Array = []
	var projected_entries_value: Variant = display_projection.get("entries", [])
	if projected_entries_value is Array and not (projected_entries_value as Array).is_empty():
		return _build_projected_strip_entries(projected_entries_value as Array, catalog)
	for skill_id_value in levels.keys():
		var level: int = int(levels.get(skill_id_value, 0))
		if level <= 0:
			continue
		var skill_id: String = str(skill_id_value)
		var data: Dictionary = {}
		if catalog != null and catalog.has_method("get_perk_data"):
			var raw: Variant = catalog.get_perk_data(skill_id)
			if raw is Dictionary:
				data = raw
		# Active-skill unlocks show in the 5-orb HUD, not as perks.
		if str(data.get("unlocks_skill", "")).strip_edges() != "":
			continue
		var color := Color(0.62, 0.76, 1.0)
		if data.get("icon_color") is Color:
			color = data.get("icon_color")
		var activation_family := resolve_activation_fx_family(skill_id, data)
		entries.append({
			"id": skill_id,
			"color": color,
			"level": level,
			"activation_fx_family": activation_family,
			"activation_fx_color": get_activation_fx_color(activation_family),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return entries


func _build_projected_strip_entries(projected_entries: Array, catalog: Object) -> Array:
	var entries: Array = []
	for entry_value: Variant in projected_entries:
		if not (entry_value is Dictionary):
			continue
		var projected: Dictionary = entry_value
		if str(projected.get("type", "")) == "fusion":
			var fusion_sources: Array = (projected.get("sources", []) as Array).duplicate(true)
			var fusion_family := ACTIVATION_FX_FAMILY_FUSION_OTHER
			entries.append({
				"id": str(projected.get("fusion_id", projected.get("id", ""))),
				"draw_id": _fusion_pair_draw_id(
					str(projected.get("fusion_id", projected.get("id", ""))),
					int(projected.get("fusion_revision", 0)),
					fusion_sources
				),
				"type": "fusion",
				"color": Color(1.0, 0.70, 0.24),
				"level": 1,
				"sources": fusion_sources,
				"activation_fx_family": fusion_family,
				"activation_fx_color": get_activation_fx_color(fusion_family),
			})
			continue
		var projected_type := str(projected.get("type", "perk"))
		var perk_id: String = str(projected.get("perk_id", projected.get("id", "")))
		var level: int = int(projected.get("effective_level", projected.get("base_level", 0)))
		if perk_id == "" or level <= 0:
			continue
		var data: Dictionary = {}
		if catalog != null and catalog.has_method("get_perk_data"):
			var raw: Variant = catalog.get_perk_data(perk_id)
			if raw is Dictionary:
				data = raw
		if str(data.get("unlocks_skill", "")).strip_edges() != "":
			continue
		var color := Color(0.62, 0.76, 1.0)
		if data.get("icon_color") is Color:
			color = data.get("icon_color")
		var activation_family := resolve_activation_fx_family(perk_id, data, projected_type)
		entries.append({
			"id": perk_id,
			"draw_id": perk_id,
			"type": projected_type,
			"color": color,
			"level": level,
			"activation_fx_family": activation_family,
			"activation_fx_color": get_activation_fx_color(activation_family),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	return entries


static func resolve_activation_fx_family(
	perk_id: String,
	perk_data: Dictionary,
	projected_type: String = "perk"
) -> String:
	if projected_type == "fusion":
		return ACTIVATION_FX_FAMILY_FUSION_OTHER
	var tree := str(perk_data.get("tree", "")).strip_edges().to_lower()
	if tree == "dash":
		return ACTIVATION_FX_FAMILY_MOBILITY
	if tree == "item" or tree == "downtown":
		return ACTIVATION_FX_FAMILY_ACQUISITION
	if tree == "common" or bool(perk_data.get("is_physique_training", false)):
		return ACTIVATION_FX_FAMILY_TRAINING
	if tree == "mythic" or str(perk_data.get("rarity", "")) == "mythic":
		return ACTIVATION_FX_FAMILY_MYTHIC
	if tree in ["smasher", "viper", "optimus", "soldier"]:
		return ACTIVATION_FX_FAMILY_COMBAT
	if tree.ends_with("_unlock"):
		return ACTIVATION_FX_FAMILY_COMBAT
	if perk_id.begins_with("physique_"):
		return ACTIVATION_FX_FAMILY_TRAINING
	return ACTIVATION_FX_FAMILY_FUSION_OTHER


static func get_activation_fx_color(family: String) -> Color:
	var color_value: Variant = ACTIVATION_FX_PALETTE.get(
		family,
		ACTIVATION_FX_PALETTE[ACTIVATION_FX_FAMILY_FUSION_OTHER]
	)
	return color_value as Color


static func get_activation_fx_palette() -> Dictionary:
	return ACTIVATION_FX_PALETTE.duplicate(true)


func get_strip_entries_cached(levels: Dictionary, catalog: Object, display_projection: Dictionary = {}) -> Array:
	var levels_hash: int = hash([
		hash(levels),
		int(display_projection.get("cache_signature", 0)),
		int(display_projection.get("fusion_revision", 0)),
		int(display_projection.get("mystic_dice_revision", 0)),
	])
	if _cache_ready and levels_hash == _cache_hash:
		return _cache_entries
	_cache_hash = levels_hash
	_cache_ready = true
	_cache_entries = build_strip_entries(levels, catalog, display_projection)
	return _cache_entries


func has_visible_entries(levels: Dictionary, display_projection: Dictionary = {}) -> bool:
	if not levels.is_empty():
		return true
	var projected_entries_value: Variant = display_projection.get("entries", [])
	return projected_entries_value is Array and not (projected_entries_value as Array).is_empty()


func get_strip_layout(entry_count: int, game_offset: Vector2, game_size: Vector2) -> Dictionary:
	if entry_count <= 0:
		return {"visible": false}
	var scale: float = clampf(game_size.y / 750.0, 0.45, 3.0)
	var icon_size: float = ICON_SIZE_BASE * scale
	var gap: float = GAP_BASE * scale
	var margin: float = MARGIN_BASE * scale
	# This strip exclusively owns the left horizontal letterbox. Portrait and
	# narrow layouts can have no side letterbox, or only a sliver narrower than
	# one cell; in both cases drawing would cover the live 760x750 playfield.
	var strip_left: float = margin
	var strip_right: float = maxf(0.0, game_offset.x) - margin
	var available_width: float = strip_right - strip_left
	if available_width + 0.001 < icon_size:
		return {
			"visible": false,
			"required_letterbox_width": icon_size + margin * 2.0,
			"available_letterbox_width": maxf(0.0, game_offset.x),
		}
	# Feedback16 T2: one stable column. Do not opportunistically reflow into a row
	# when a wide desktop letterbox happens to have room for several cells.
	var columns := 1
	var rows := entry_count
	var grid_height: float = float(rows) * icon_size + float(maxi(0, rows - 1)) * gap
	return {
		"visible": true,
		"scale": scale,
		"icon_size": icon_size,
		"gap": gap,
		"margin": margin,
		"strip_left": strip_left,
		"strip_right": strip_right,
		"columns": columns,
		"rows": rows,
		"grid_height": grid_height,
		"top_y": maxf(4.0, game_offset.y + TOP_MARGIN_BASE * scale),
	}


func get_strip_entry_rect(layout: Dictionary, entry_index: int) -> Rect2:
	if not bool(layout.get("visible", false)) or entry_index < 0:
		return Rect2()
	var rows := int(layout.get("rows", 0))
	if entry_index >= rows:
		return Rect2()
	var icon_size := float(layout.get("icon_size", ICON_SIZE_BASE))
	var gap := float(layout.get("gap", GAP_BASE))
	var strip_left := float(layout.get("strip_left", MARGIN_BASE))
	var top_y := float(layout.get("top_y", TOP_MARGIN_BASE))
	return Rect2(
		Vector2(strip_left, top_y + float(entry_index) * (icon_size + gap)),
		Vector2(icon_size, icon_size)
	)


func resolve_hovered_entry(entries: Array, layout: Dictionary, pointer_position: Vector2) -> Variant:
	if not bool(layout.get("visible", false)):
		return null
	var strip_right := float(layout.get("strip_right", 0.0))
	for entry_index in range(entries.size()):
		var rect := get_strip_entry_rect(layout, entry_index)
		if rect.size == Vector2.ZERO or rect.end.x > strip_right + 0.001:
			continue
		if rect.has_point(pointer_position):
			return {
				"entry": entries[entry_index],
				"index": entry_index,
				"rect": rect,
			}
	return null


# Gameplay activations retain their canonical source id even after two source
# cards become one fusion card. Prefer the ordinary exact match, then route a
# fused source to the single projected slot that visually owns it.
func resolve_activation_slot_index(perk_id: String, entries: Array) -> int:
	var normalized_id := perk_id.strip_edges()
	if normalized_id.is_empty():
		return -1
	for entry_index in range(entries.size()):
		var entry_value: Variant = entries[entry_index]
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value
		if str(entry.get("id", "")) == normalized_id:
			return entry_index
	for entry_index in range(entries.size()):
		var entry_value: Variant = entries[entry_index]
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value
		var sources_value: Variant = entry.get("sources", [])
		if sources_value is Array and normalized_id in (sources_value as Array):
			return entry_index
	return -1


# Pure bridge between the compact strip receipt and the canonical character-info
# presentation. The drawer invokes this only after a hit, so snapshot/presenter
# work stays completely out of the hover-out hot path.
func build_hover_tooltip_model(hover_receipt: Dictionary, presented_entries: Array) -> Dictionary:
	var hovered_entry_value: Variant = hover_receipt.get("entry", {})
	if not (hovered_entry_value is Dictionary):
		return {}
	var hovered_entry: Dictionary = hovered_entry_value
	var hovered_id := str(hovered_entry.get("id", ""))
	var hovered_draw_id := str(hovered_entry.get("draw_id", hovered_id))
	if hovered_id.is_empty():
		return {}
	for presented_value: Variant in presented_entries:
		if not (presented_value is Dictionary):
			continue
		var presented: Dictionary = presented_value
		var presented_id := str(presented.get("id", ""))
		var presented_draw_id := str(presented.get("_draw_id", presented_id))
		if presented_id != hovered_id and presented_draw_id != hovered_draw_id:
			continue
		var color: Color = Color(0.62, 0.76, 1.0)
		var color_value: Variant = presented.get(
			"_draw_color",
			presented.get("icon_color", hovered_entry.get("color", color))
		)
		if color_value is Color:
			color = color_value
		var result := {
			"anchor_rect": hover_receipt.get("rect", Rect2()),
			"body": str(presented.get("description", "")),
			"color": color,
			"subtitle": str(presented.get("_level_text", "")),
			"title": str(presented.get("name", hovered_id)),
		}
		var fusion_sections_value: Variant = presented.get("fusion_sections", [])
		if str(presented.get("tree", "")) == "fusion" and fusion_sections_value is Array:
			var compact_sections := _compact_fusion_option_sections(fusion_sections_value as Array)
			if compact_sections.size() == 3:
				result["tooltip_kind"] = "fusion"
				result["fusion_sections"] = compact_sections
		return result
	return {}


func _compact_fusion_option_sections(sections: Array) -> Array:
	if sections.size() != 3:
		return []
	var compact: Array = []
	for section_value: Variant in sections:
		if not (section_value is Dictionary):
			return []
		var section: Dictionary = section_value
		# T4 is an option summary, not the longer lore tooltip. Retain source
		# identity/current stats and outcome change/byproduct rows only.
		compact.append({
			"body": "",
			"eyebrow": str(section.get("eyebrow", "")),
			"icon_id": str(section.get("icon_id", "")),
			"kind": str(section.get("kind", "")),
			"rows": (section.get("rows", []) as Array).duplicate(true),
			"source_id": str(section.get("source_id", "")),
			"stats": str(section.get("stats", "")),
			"subtitle": str(section.get("subtitle", "")),
			"title": str(section.get("title", "")),
		})
	return compact


func draw(
	canvas: CanvasItem,
	levels: Dictionary,
	catalog: Object,
	icon_renderer: Object,
	game_offset: Vector2,
	game_size: Vector2,
	display_projection: Dictionary = {},
	pointer_position: Vector2 = POINTER_OUTSIDE_VIEW
) -> Variant:
	if canvas == null or icon_renderer == null or not icon_renderer.has_method("draw_icon"):
		return null
	if not has_visible_entries(levels, display_projection):
		return null
	var entries: Array = get_strip_entries_cached(levels, catalog, display_projection)
	if entries.is_empty():
		return null

	var layout := get_strip_layout(entries.size(), game_offset, game_size)
	if not bool(layout.get("visible", false)):
		return null
	var scale := float(layout.get("scale", 1.0))
	# Span the left letterbox margin (window edge → playfield edge).
	var strip_right := float(layout.get("strip_right", game_offset.x - MARGIN_BASE))
	var border_width: float = max(1.0, 1.2 * scale)
	var icon_inset: float = 2.0 * scale
	var hover_receipt: Variant = resolve_hovered_entry(entries, layout, pointer_position)
	var hovered_index := (
		int((hover_receipt as Dictionary).get("index", -1))
		if hover_receipt is Dictionary
		else -1
	)

	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		var rect := get_strip_entry_rect(layout, i)
		if rect.end.x > strip_right + 0.001:
			continue
		var color: Color = entry.get("color", Color.WHITE) if entry.get("color") is Color else Color.WHITE
		var hovered := i == hovered_index
		canvas.draw_rect(
			rect,
			Color(10.0 / 255.0, 15.0 / 255.0, 26.0 / 255.0, 0.96)
			if hovered
			else Color(6.0 / 255.0, 9.0 / 255.0, 16.0 / 255.0, 0.82)
		)
		if hovered:
			canvas.draw_rect(
				rect.grow(2.0 * scale),
				Color(color.r, color.g, color.b, 0.34),
				false,
				maxf(1.0, 2.0 * scale)
			)
		canvas.draw_rect(
			rect,
			Color(color.r, color.g, color.b, 0.96 if hovered else 0.62),
			false,
			maxf(border_width, 2.0 * scale) if hovered else border_width
		)
		icon_renderer.draw_icon(canvas, str(entry.get("draw_id", entry.get("id", ""))), rect.grow(-icon_inset), 1.0, true)
	return hover_receipt


func _fusion_pair_draw_id(fusion_id: String, fusion_revision: int, sources: Array) -> String:
	return PerkFusionIconKey.build(fusion_id, fusion_revision, sources)
