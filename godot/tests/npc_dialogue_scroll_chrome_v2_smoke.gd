extends SceneTree

const Catalog := preload("res://scripts/tower_ascent/tower_rpg_dialogue_chrome_asset_catalog.gd")
const Dialogue := preload("res://scripts/tower_ascent/tower_rpg_dialogue_state.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd")
const LocalizedCopy := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const SIZES := {"panel_left": Vector2(812, 635), "panel_mid": Vector2(364, 635), "panel_right": Vector2(840, 635), "nameplate": Vector2(768, 131), "advance_marker": Vector2(256, 256)}
const VIEWS := [Vector2(760, 750), Vector2(1000, 750), Vector2(1440, 900), Vector2(2020, 1246), Vector2(2856, 2151)]
const LATIN_CAPACITY_SAMPLE := "A stranger approaches through the forest, wearing a tiger hide. Keep your distance and watch his hands before you reply."

class DrawCanvas extends Node2D:
	var model: Dictionary
	var bundle: Dictionary
	var receipt: Dictionary = {}
	func _draw() -> void:
		receipt = Renderer.draw(self, model, true, true, bundle)

var _failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog := Catalog.new()
	var bundle := catalog.prewarm_all()
	_expect(bundle.ready and bundle.entry_count == 5 and bundle.expected_count == 5, "V2_ASSETS: five imported layers must be ready")
	for key: String in SIZES:
		var texture: Texture2D = bundle.textures.get(key)
		_expect(texture is CompressedTexture2D and texture.get_size() == SIZES[key] if texture != null else false, "V2_ASSETS: imported size " + key)
	var cached := catalog.prewarm_all()
	_expect(cached.cache_hit and catalog.get_debug_state().resource_load_count == 5, "V2_PREWARM: second pass must have zero loads")
	var state := Dialogue.new()
	var long_name := "천하제일장백산태극무극진인님"
	_expect(long_name.length() == 14, "V2_NAME: fixture must contain exactly fourteen Korean glyphs")
	state.configure(long_name, ["어이 형씨 좋게 협조하면 그냥 보내줄게"])
	for view: Vector2 in VIEWS:
		_verify_layout(state, view)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 750)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var typing := await _draw(viewport, state.build_visual_model(), bundle)
	_expect(typing.panel_bitmap_draw_count == 3 and typing.nameplate_bitmap_draw_count == 1 and typing.advance_marker_bitmap_draw_count == 0, "V2_DRAW: typing draws three slices, one nameplate, no marker")
	state.reveal_current_line()
	var revealed := await _draw(viewport, state.build_visual_model(), bundle)
	_expect(revealed.advance_marker_bitmap_draw_count == 1, "V2_DRAW: revealed marker must draw once")
	state.configure("   ", ["이름 없는 독백"])
	state.reveal_current_line()
	var monologue := await _draw(viewport, state.build_visual_model(), bundle)
	_expect(monologue.nameplate_bitmap_draw_count == 0 and monologue.panel_bitmap_draw_count == 3, "V2_DRAW: blank name suppresses nameplate only")
	for key: String in SIZES:
		var incomplete := bundle.duplicate(true)
		incomplete.textures.erase(key)
		var fallback := await _draw(viewport, state.build_visual_model(), incomplete)
		_expect(fallback.render_mode == "procedural_fallback" and fallback.panel_bitmap_draw_count == 0 and fallback.procedural_chrome_draw_count == 1, "V2_FALLBACK: missing " + key + " must invalidate whole bundle")
	_expect(catalog.get_debug_state().resource_load_count == 5, "V2_PREWARM: draw and fallback must not load")
	_expect(Renderer.build_lod_contract(true).ambient_mote_count == 0 and Renderer.build_lod_contract(false).ambient_mote_count == 9, "V2_LOD: static/full contracts preserved")
	viewport.queue_free()
	await process_frame
	if _failures.is_empty():
		print("npc_dialogue_scroll_chrome_v2_seal: imported=5 views=5 intermediate_extension=120 cap=200 panels=3 missing_layers=5 name14=fit typing_marker=0 revealed_marker=1")
		print("npc_dialogue_scroll_chrome_v2_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)

func _verify_layout(state: RefCounted, view: Vector2) -> void:
	var model: Dictionary = state.build_visual_model(view)
	var scale_value := minf(view.x / 760.0, view.y / 750.0)
	var offset := (view - Vector2(760, 750) * scale_value) * 0.5
	var expected_extension := minf(200.0, maxf(0.0, (view.x / scale_value - 760.0) * 0.5))
	var body: Rect2 = model.dialogue_box_rect
	_expect(is_equal_approx(model.wide_extension_px, expected_extension), "V2_WIDE: exact extension at %s" % view)
	_expect(body.is_equal_approx(state.get_input_rect(view)), "V2_INPUT: shared input/body at %s" % view)
	_expect(is_equal_approx(body.get_center().x, view.x * 0.5) and is_equal_approx(body.size.x, (664.0 + 2.0 * expected_extension) * scale_value), "V2_WIDE: symmetric body at %s" % view)
	if view == Vector2(760, 750):
		_expect(body == Rect2(48, 520, 664, 170), "V2_INPUT: v1 base rectangle preserved")
	if view == Vector2(1000, 750):
		_expect(is_equal_approx(model.wide_extension_px, 120.0), "V2_WIDE: intermediate view must extend exactly 120")
	var chrome: Rect2 = model.dialogue_chrome_rect
	_expect(body.encloses(model.body_text_rect) and chrome.position.y > offset.y + 56.0 * scale_value and chrome.end.y <= view.y, "V2_LAYOUT: body text, HUD and tassels clear at %s" % view)
	var left: Rect2 = model.panel_left_rect
	var mid: Rect2 = model.panel_mid_rect
	var right: Rect2 = model.panel_right_rect
	_expect(is_equal_approx(left.end.x, mid.position.x) and is_equal_approx(mid.end.x, right.position.x) and left.position == chrome.position and right.end.is_equal_approx(chrome.end), "V2_SEAM: three rectangles meet without gaps or overlap")
	var art_scale := body.size.y / 393.0
	_expect((left.size / Vector2(812, 635)).is_equal_approx(Vector2.ONE * art_scale) and (right.size / Vector2(840, 635)).is_equal_approx(Vector2.ONE * art_scale) and is_equal_approx(mid.size.y / 635.0, art_scale), "V2_SCALE: uniform caps and shared vertical scale")
	_expect(not is_equal_approx(mid.size.x / 364.0, art_scale), "V2_SCALE: only middle stretches horizontally")
	var body_rect: Rect2 = model.body_text_rect
	var socket: Rect2 = model.marker_socket_rect
	_expect(body_rect.end.x <= socket.position.x - 12.0 * scale_value + 0.01, "V2_COPY_WIDTH: body must stop twelve base pixels before socket at %s" % view)
	if view == Vector2(760, 750):
		_expect(body_rect.size.x >= 480.0, "V2_COPY_WIDTH: base body must retain at least 480 pixels after socket cap")
		_verify_copy_capacity(body_rect)
	if view == Vector2(2020, 1246):
		_expect(body_rect.end.x <= right.position.x - 12.0 * scale_value + 0.01, "V2_COPY_WIDTH: wide body must stop twelve base pixels before right cap")
	_expect((model.marker_socket_rect as Rect2).encloses(model.advance_marker_chrome_rect), "V2_MARKER: marker canvas remains in socket")
	var layout := Renderer.build_nameplate_text_layout(model)
	_expect(bool(layout.fits) and (model.nameplate_content_rect as Rect2).encloses(layout.glyph_rect), "V2_NAME: fourteen Korean glyphs fit measured window")
	var font_size := maxi(14, int(round(21.0 * maxf(0.5, body_rect.size.x / 608.0))))
	var full_monologue := LocalizedCopy.text(LocalizedCopy.KEY_SANJEOK_INTRO_2)
	var full_copy_size := ThemeDB.fallback_font.get_multiline_string_size(full_monologue, HORIZONTAL_ALIGNMENT_LEFT, body_rect.size.x, font_size)
	_expect(full_copy_size.x <= body_rect.size.x + 0.01 and full_copy_size.y <= body_rect.size.y, "V2_COPY: complete Sanjeok monologue must fit measured body, including its final word")

func _verify_copy_capacity(body_rect: Rect2) -> void:
	# Read the production Korean source without changing the user's locale settings.
	var korean_sample := str(LocalizedCopy.TEXT_BY_LOCALE["ko"][LocalizedCopy.KEY_SANJEOK_INTRO_2])
	_expect(korean_sample.length() == 49 and LATIN_CAPACITY_SAMPLE.length() == 120, "V2_CAPACITY: fixtures must contain Korean 49 and Latin 120 characters")
	var font := ThemeDB.fallback_font
	var font_size := 21
	var line_height := font.get_height(font_size)
	var max_lines := int(floor(body_rect.size.y / line_height))
	_expect(is_equal_approx(body_rect.size.y, 103.0) and max_lines > 0, "V2_CAPACITY: base body keeps its 103-pixel height")
	for sample: String in [korean_sample, LATIN_CAPACITY_SAMPLE]:
		# Leave max_lines unlimited here: a capped measurement could hide truncation.
		var measured := font.get_multiline_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, body_rect.size.x, font_size)
		var line_count := int(ceil(measured.y / line_height - 0.001))
		print("npc_dialogue_v2_capacity: chars=%d width=%.4f font=%d line_height=%.4f lines=%d max_lines=%d measured=%s" % [sample.length(), body_rect.size.x, font_size, line_height, line_count, max_lines, measured])
		_expect(measured.x <= body_rect.size.x + 0.01 and line_count <= max_lines, "V2_CAPACITY: all %d characters must fit at 21px without max_lines truncation" % sample.length())

func _draw(viewport: SubViewport, model: Dictionary, bundle: Dictionary) -> Dictionary:
	var canvas := DrawCanvas.new()
	canvas.model = model
	canvas.bundle = bundle
	viewport.add_child(canvas)
	for _frame in range(5):
		await process_frame
		if not canvas.receipt.is_empty(): break
	_expect(not canvas.receipt.is_empty(), "V2_DRAW: real CanvasItem callback must execute")
	var receipt := canvas.receipt
	canvas.queue_free()
	await process_frame
	return receipt

func _expect(condition: bool, message: String) -> void:
	if not condition: _failures.append(message)
