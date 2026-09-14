extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const LOADING_CAMEO_SILHOUETTE := true
const REFERENCE_VIEW_SIZE := Vector2(1280.0, 720.0)
const CAMEO_RIGHT_MARGIN := 150.0
const CAMEO_BOTTOM_MARGIN := 120.0
# The tallest hoop-roll frame plus its 1.3x glow reaches farther down than the
# cell average. Keep the copy clear for every frame while staying in the
# handoff's compact lower-right band.
const LOADING_COPY_OFFSET_Y := 68.0
const COPY_SIDE_MARGIN := 48.0
const LOADING_COPY_FONT_SIZE := 20.0
const TIP_FONT_SIZE := 16.0
const TIP_LABEL_FONT_SIZE := 20.0
const TIP_LABEL_GAP := 10.0
const TIP_MIN_FONT_SIZE := 11
const TIP_LABEL_COLOR := Color(0.92, 0.72, 0.34, 0.98)
const TIP_COLOR := Color(0.93, 0.90, 0.84, 0.95)
const CAMEO_SILHOUETTE_COLOR := Color(0.94, 0.95, 0.98, 1.0)
const LOADING_COPY_COLOR := Color(0.94, 0.95, 0.98, 0.72)
# Calligraphy face for the tip line (환격전 rebrand tone). Resolved from the
# OS because no brush-serif ships in the repo: Windows "Gungsuh"(궁서),
# macOS "GungSeo", with Batang serif and the loading font as fallbacks.
const TIP_SYSTEM_FONT_NAMES := ["Gungsuh", "궁서", "GungSeo", "Batang", "바탕"]
const LOADING_COPY_SYSTEM_FONT_NAMES := ["Batang", "바탕", "GungSeo", "Gungsuh", "궁서"]

const SILHOUETTE_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform vec4 silhouette_color : source_color = vec4(0.94, 0.95, 0.98, 1.0);

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	COLOR = vec4(silhouette_color.rgb, source.a * COLOR.a * silhouette_color.a);
}
"""

const ENTRIES := [
	{
		"id": "dalji_hoop_roll",
		"sheet_path": "res://assets/ui/loading/loading_cameo_dalji_hoop_roll_16f_autosprite_v1.png",
		"cols": 4,
		"rows": 4,
		"frame_count": 16,
		"fps": 11.0,
		"base_height_ratio": 0.09,
		"content_height_px": 211.0,
	},
]

static var _textures_by_path: Dictionary = {}
static var _silhouette_shader: Shader = null
static var _silhouette_material: ShaderMaterial = null
static var _tip_font: Font = null
static var _loading_copy_font: Font = null
static var _tip_copy_language := ""
static var _tip_body_texts: Array[String] = []
static var _tip_size_key: Array = []
static var _tip_body_font_size := 0


static func prewarm_assets() -> void:
	for entry_value in ENTRIES:
		var entry: Dictionary = entry_value
		var path := str(entry.get("sheet_path", ""))
		if path == "" or _textures_by_path.has(path):
			continue
		_textures_by_path[path] = ProjectResourceLoader.load_texture(path)
	if LOADING_CAMEO_SILHOUETTE:
		_get_silhouette_material()


static func prewarm_assets_threaded_step() -> bool:
	for entry_value in ENTRIES:
		var entry: Dictionary = entry_value
		var path := str(entry.get("sheet_path", ""))
		if path == "" or _textures_by_path.has(path):
			continue
		var result := ProjectResourceLoader.prewarm_texture_threaded_step(
			path,
			"LoadingCameoCatalog: missing cameo sheet",
			"LoadingCameoCatalog: failed to load cameo sheet",
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS,
			false,
			true
		)
		if not bool(result.get("done", false)):
			return false
		var texture := result.get("texture", null) as Texture2D
		_textures_by_path[path] = texture
		# One resource handoff per frame keeps the loading animation cadence
		# independent of the number of future cameo entries.
		return false
	if LOADING_CAMEO_SILHOUETTE:
		_get_silhouette_material()
	return true


static func get_prewarmed_entry_count() -> int:
	var loaded := 0
	for entry_value in ENTRIES:
		var entry: Dictionary = entry_value
		if get_prewarmed_texture(entry) != null:
			loaded += 1
	return loaded


static func get_prewarmed_texture(entry: Dictionary) -> Texture2D:
	var value: Variant = _textures_by_path.get(str(entry.get("sheet_path", "")), null)
	return value as Texture2D if value is Texture2D else null


static func get_cameo_material() -> Material:
	if not LOADING_CAMEO_SILHOUETTE:
		return null
	return _get_silhouette_material()


static func pick_random_entry(rng: RandomNumberGenerator) -> Dictionary:
	if ENTRIES.is_empty():
		return {}
	var index := rng.randi_range(0, ENTRIES.size() - 1)
	return (ENTRIES[index] as Dictionary).duplicate(true)


static func get_view_scale(view_size: Vector2) -> float:
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return 1.0
	return maxf(0.01, minf(view_size.x / REFERENCE_VIEW_SIZE.x, view_size.y / REFERENCE_VIEW_SIZE.y))


static func get_cameo_center(view_size: Vector2) -> Vector2:
	var view_scale := get_view_scale(view_size)
	return Vector2(view_size.x - CAMEO_RIGHT_MARGIN * view_scale, view_size.y - CAMEO_BOTTOM_MARGIN * view_scale)


static func get_copy_band_y(view_size: Vector2) -> float:
	return get_cameo_center(view_size).y + LOADING_COPY_OFFSET_Y * get_view_scale(view_size)


# Draws the black loading ground plus (optionally) the rotating gameplay tip.
# Returns the tip layout that was drawn (see resolve_tip_layout) with a
# "drawn" flag, so the loading renderer can hand the exact glyph placement to
# the sand-transition host without re-measuring the text. `tip_alpha` scales
# the crisp text; the host owns the moments where the glyphs are sand instead.
# `resolved_tip_text` skips the rotation lookup when the caller already did it.
static func draw_minimal_chrome(
	canvas: CanvasItem,
	font: Font,
	view_size: Vector2,
	tip_tier: String,
	tip_character: String,
	tick_seconds: float,
	show_tip: bool = true,
	tip_start_slot: int = 0,
	tip_grip_style: String = "",
	tip_options: Dictionary = {},
	tip_alpha: float = 1.0,
	resolved_tip_text: String = ""
) -> Dictionary:
	if canvas == null or font == null:
		return {}
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color.BLACK)
	if not show_tip:
		return {}
	var tip_text := resolved_tip_text
	if tip_text == "":
		tip_text = resolve_tip_text(tip_tier, tip_character, tick_seconds, tip_start_slot, tip_grip_style, tip_options)
	var layout := resolve_tip_layout(font, view_size, tip_text)
	layout["drawn"] = draw_tip_layout(canvas, layout, tip_alpha)
	return layout


# Tip copy for a moment of the loading clock: the rotation pick, or the fixed
# ember first-battle intro line when that mode is active.
static func resolve_tip_text(
	tip_tier: String,
	tip_character: String,
	tick_seconds: float,
	tip_start_slot: int = 0,
	tip_grip_style: String = "",
	tip_options: Dictionary = {}
) -> String:
	if is_tip_text_static(tip_options):
		return "%s: %s" % [BattleLoadingTips.get_tip_label(),
			preload("res://scripts/tower_ascent/ember_localization.gd").text(4)]
	return BattleLoadingTips.rotation_tip_for_elapsed(
		tip_tier,
		tip_character,
		tip_start_slot,
		tick_seconds,
		tip_grip_style,
		tip_options
	)


# True when the tip line never rotates (ember first-battle intro), so the sand
# transition has nothing to hand over to.
static func is_tip_text_static(tip_options: Dictionary) -> bool:
	return bool(tip_options.get("ember_mode", false)) and bool(tip_options.get("ember_intro", false))


# Pure glyph placement for one tip line at a view size. Both the crisp shell
# draw and the sand host's off-screen glyph bake consume this, which is what
# keeps the settled grains and the crisp text on the same pixels.
static func resolve_tip_layout(font: Font, view_size: Vector2, tip_text: String) -> Dictionary:
	var view_scale := get_view_scale(view_size)
	var copy_y := get_copy_band_y(view_size)
	# Every language formats tips as "label: body"; split so the label renders
	# in the gold accent at a slightly larger size than the body copy.
	var label_text := ""
	var body_text := tip_text
	var split_index := tip_text.find(": ")
	if split_index > 0:
		label_text = tip_text.substr(0, split_index + 1)
		body_text = tip_text.substr(split_index + 2)
	var tip_font := _get_tip_font(font)
	var label_size_delta := int(round((TIP_LABEL_FONT_SIZE - TIP_FONT_SIZE) * view_scale))
	var label_gap := TIP_LABEL_GAP * view_scale
	var tip_font_size := get_uniform_tip_font_size(font, view_size)
	var tip_left := COPY_SIDE_MARGIN * view_scale
	var tip_right := get_cameo_center(view_size).x - 92.0 * view_scale
	var tip_width := maxf(80.0, tip_right - tip_left)
	var body_size := tip_font.get_string_size(body_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, tip_font_size)
	# Fallback glyphs can change a particular string's measured height (e.g.
	# Japanese copy). Anchor the line to the font metrics, not its contents.
	var baseline_y := copy_y + tip_font.get_height(tip_font_size) * 0.34
	var draw_x := tip_left
	var label_font_size := tip_font_size + label_size_delta
	var label_pos := Vector2(draw_x, baseline_y)
	if label_text != "":
		draw_x += tip_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, label_font_size).x + label_gap
	return {
		"text": tip_text,
		"font": tip_font,
		"label_text": label_text,
		"body_text": body_text,
		"label_font_size": label_font_size,
		"body_font_size": tip_font_size,
		"label_pos": label_pos,
		"body_pos": Vector2(draw_x, baseline_y),
		"baseline_y": baseline_y,
		"band_left": tip_left,
		"band_width": tip_width,
		"text_end_x": draw_x + body_size.x,
		"view_scale": view_scale,
	}


# Draws a resolved tip layout at `alpha` onto `canvas` with `origin` subtracted
# (the sand host bakes the same layout into a local-space viewport). Returns
# false when nothing was drawn because the alpha was fully transparent.
static func draw_tip_layout(canvas: CanvasItem, layout: Dictionary, alpha: float = 1.0, origin: Vector2 = Vector2.ZERO) -> bool:
	if canvas == null or layout.is_empty() or alpha <= 0.001:
		return false
	var tip_font: Font = layout.get("font", null)
	if tip_font == null:
		return false
	var label_text := str(layout.get("label_text", ""))
	var label_color := TIP_LABEL_COLOR
	var body_color := TIP_COLOR
	label_color.a *= clampf(alpha, 0.0, 1.0)
	body_color.a *= clampf(alpha, 0.0, 1.0)
	if label_text != "":
		canvas.draw_string(tip_font, Vector2(layout.get("label_pos", Vector2.ZERO)) - origin, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(layout.get("label_font_size", TIP_MIN_FONT_SIZE)), label_color)
	canvas.draw_string(tip_font, Vector2(layout.get("body_pos", Vector2.ZERO)) - origin, str(layout.get("body_text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1.0, int(layout.get("body_font_size", TIP_MIN_FONT_SIZE)), body_color)
	return true


# Fit the complete localized catalog once, then reuse ONE size for every tip.
# Fitting only the current sentence made both body and label jump in size as
# randomly selected tips rotated. Include control variants, character tips and
# the fixed ember intro so changing league/input does not change typography.
# The renderer primes this during node prewarm; the bounded single-view cache
# is refreshed only after a viewport, font or language change.
static func get_uniform_tip_font_size(fallback_font: Font, view_size: Vector2) -> int:
	var tip_font := _get_tip_font(fallback_font)
	var language := LanguageSettings.get_language()
	var key := [tip_font.get_instance_id(), language, view_size]
	if _tip_size_key == key:
		return _tip_body_font_size
	var view_scale := get_view_scale(view_size)
	var font_size := maxi(TIP_MIN_FONT_SIZE, int(round(TIP_FONT_SIZE * view_scale)))
	var label_delta := int(round((TIP_LABEL_FONT_SIZE - TIP_FONT_SIZE) * view_scale))
	var label_gap := TIP_LABEL_GAP * view_scale
	var tip_width := maxf(80.0, get_cameo_center(view_size).x - (92.0 + COPY_SIDE_MARGIN) * view_scale)
	var label := BattleLoadingTips.label_for_language(language) + ":"
	for body in _get_tip_body_texts(language):
		while font_size > TIP_MIN_FONT_SIZE and _measure_tip_line_width(tip_font, label, body, font_size, label_delta, label_gap) > tip_width:
			font_size -= 1
	_tip_size_key = key
	_tip_body_font_size = font_size
	return font_size


static func _get_tip_body_texts(language: String) -> Array[String]:
	if _tip_copy_language == language and not _tip_body_texts.is_empty():
		return _tip_body_texts
	var unique: Dictionary = {}
	for index in range(BattleLoadingTips.get_tip_count()):
		for grip in ["", "space_arrows", "wasd_mouse", "gamepad"]:
			unique[BattleLoadingTips.tip_text_for_language(index, language, {}, grip)] = true
	for character in BattleLoadingTips.CHARACTER_TIPS_KO:
		unique[BattleLoadingTips.character_tip_text_for_language(str(character), language)] = true
	# The classic 7-point copy (online route) shares the uniform size, so it
	# must take part in the shrink-to-fit pass as well.
	for classic_index in BattleLoadingTips.CLASSIC_RULE_TIP_INDICES:
		unique[BattleLoadingTips.tip_text_for_language(int(classic_index), language, {}, "", {"ember_mode": false})] = true
	unique[preload("res://scripts/tower_ascent/ember_localization.gd").text(4, language)] = true
	_tip_body_texts.assign(unique.keys())
	_tip_copy_language = language
	return _tip_body_texts


static func _measure_tip_line_width(
	tip_font: Font,
	label_text: String,
	body_text: String,
	body_font_size: int,
	label_size_delta: int,
	label_gap: float
) -> float:
	var width := tip_font.get_string_size(body_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, body_font_size).x
	if label_text != "":
		width += tip_font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, body_font_size + label_size_delta).x + label_gap
	return width


static func _get_tip_font(fallback: Font) -> Font:
	if _tip_font != null:
		return _tip_font
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(TIP_SYSTEM_FONT_NAMES)
	if fallback != null:
		system_font.fallbacks = [fallback]
	_tip_font = system_font
	return _tip_font


static func get_loading_copy_font(fallback: Font) -> Font:
	if _loading_copy_font != null:
		return _loading_copy_font
	var system_font := SystemFont.new()
	system_font.font_names = PackedStringArray(LOADING_COPY_SYSTEM_FONT_NAMES)
	system_font.font_weight = 550
	if fallback != null:
		system_font.fallbacks = [fallback]
	_loading_copy_font = system_font
	return _loading_copy_font


static func _get_silhouette_material() -> ShaderMaterial:
	if _silhouette_material != null:
		return _silhouette_material
	_silhouette_shader = Shader.new()
	_silhouette_shader.code = SILHOUETTE_SHADER
	_silhouette_material = ShaderMaterial.new()
	_silhouette_material.shader = _silhouette_shader
	_silhouette_material.set_shader_parameter("silhouette_color", CAMEO_SILHOUETTE_COLOR)
	return _silhouette_material
