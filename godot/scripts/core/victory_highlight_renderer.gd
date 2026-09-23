extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const GAME_SIZE := Vector2(760.0, 750.0)
const CONTENT_TOP := 118.0
const CONTENT_BOTTOM := 678.0
const CONTENT_SCALE := (CONTENT_BOTTOM - CONTENT_TOP) / GAME_SIZE.y
const CONTENT_OFFSET := Vector2(
	(GAME_SIZE.x - GAME_SIZE.x * CONTENT_SCALE) * 0.5,
	CONTENT_TOP
)
const TITLE_KEY := "victory_highlight_title"
const SKIP_HINT_KEY := "victory_highlight_skip_hint"
const SUBTITLE_KEYS := ["victory_highlight_finisher", "victory_highlight_long_rally", "victory_highlight_clutch"]
const TITLE_FONT_SIZE := 28
const SUBTITLE_FONT_SIZE := 18
const SKIP_HINT_FONT_SIZE := 14
# Over a recorded frame the persistent skip hint and the subtitle are backed by
# a stacked lacquer glyph halo instead of a deep area scrim: a scrim box/oval sat
# on the player's lane for the whole replay, never fit long locales, and read as
# a dark smudge behind the caption (user report 2026-09-23).
const FRAME_GLYPH_HALO_OUTER_SIZE := 6
const FRAME_GLYPH_HALO_OUTER_ALPHA := 0.24
const FRAME_GLYPH_HALO_INNER_SIZE := 3
const FRAME_GLYPH_HALO_INNER_ALPHA := 0.60
const FRAME_HINT_ALPHA := 0.90
# The clip-progress dots lost the dark bottom scrim they were tuned on. A dim
# brass dot sinks into the ochre recorded floor, and a dark backing disc reads
# as a ring, so the frame lane draws the inactive dot in pale hanji instead.
const FRAME_INACTIVE_DOT_COLOR := TraditionalChrome.HANJI_LIGHT
const FRAME_INACTIVE_DOT_ALPHA := 0.78
const BALL_COLOR := Color(1.0, 0.93, 0.68, 1.0)
const SILHOUETTE_COLOR := Color(0.34, 0.28, 0.24, 1.0)
const SKIP_HOLD_GAUGE_RECT := Rect2(270.0, GAME_SIZE.y - 27.0, 220.0, 7.0)


var _game_size := GAME_SIZE
var _content_offset := CONTENT_OFFSET
var _skip_hold_gauge_rect := SKIP_HOLD_GAUGE_RECT
var _copy_glyphs_prewarmed_language := ""
var _copy_glyphs_prewarmed_oversampling := -1.0


func configure_game_size(game_size: Vector2) -> void:
	_game_size = game_size
	_content_offset = Vector2(game_size.x * (1.0 - CONTENT_SCALE) * 0.5, CONTENT_TOP)
	_skip_hold_gauge_rect = Rect2(game_size.x * 0.5 - 110.0, game_size.y - 27.0, 220.0, 7.0)


func prewarm_copy_glyphs(oversampling: float = 0.0) -> void:
	var language := LanguageSettings.get_language()
	if language == _copy_glyphs_prewarmed_language and is_equal_approx(oversampling, _copy_glyphs_prewarmed_oversampling):
		return
	_copy_glyphs_prewarmed_language = language
	_copy_glyphs_prewarmed_oversampling = oversampling
	# Font's native canvas submissions materialize the same glyph/outline cache
	# the replay bridges use, so the first replay frame does not rasterize the
	# copy. Glyph rasters are keyed by oversampling, so the caller passes the
	# viewport's value. This temporary RID never enters a visible canvas.
	var font: Font = ThemeDB.fallback_font
	var canvas_rid := RenderingServer.canvas_item_create()
	_prewarm_copy_line(font, canvas_rid, LanguageSettings.translate(TITLE_KEY, "승리의 순간"), TITLE_FONT_SIZE, 0, oversampling)
	for key in SUBTITLE_KEYS:
		var label := LanguageSettings.translate(key, "결정타")
		_prewarm_copy_line(font, canvas_rid, label, SUBTITLE_FONT_SIZE, 0, oversampling)
		_prewarm_copy_line(font, canvas_rid, label, SUBTITLE_FONT_SIZE, FRAME_GLYPH_HALO_OUTER_SIZE, oversampling)
		_prewarm_copy_line(font, canvas_rid, label, SUBTITLE_FONT_SIZE, FRAME_GLYPH_HALO_INNER_SIZE, oversampling)
	var hint := LanguageSettings.translate(SKIP_HINT_KEY, "길게 눌러 건너뛰기")
	_prewarm_copy_line(font, canvas_rid, hint, SKIP_HINT_FONT_SIZE, 0, oversampling)
	_prewarm_copy_line(font, canvas_rid, hint, SKIP_HINT_FONT_SIZE, FRAME_GLYPH_HALO_OUTER_SIZE, oversampling)
	_prewarm_copy_line(font, canvas_rid, hint, SKIP_HINT_FONT_SIZE, FRAME_GLYPH_HALO_INNER_SIZE, oversampling)
	RenderingServer.free_rid(canvas_rid)


func get_prewarmed_copy_glyph_language_for_tests() -> String:
	return _copy_glyphs_prewarmed_language


func get_prewarmed_copy_glyph_oversampling_for_tests() -> float:
	return _copy_glyphs_prewarmed_oversampling


func _prewarm_copy_line(
	font: Font,
	canvas_rid: RID,
	text: String,
	font_size: int,
	outline_size: int,
	oversampling: float
) -> void:
	var justification := TextServer.JUSTIFICATION_KASHIDA | TextServer.JUSTIFICATION_WORD_BOUND
	if outline_size <= 0:
		font.draw_string(
			canvas_rid,
			Vector2.ZERO,
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			font_size,
			Color.WHITE,
			justification,
			TextServer.DIRECTION_AUTO,
			TextServer.ORIENTATION_HORIZONTAL,
			oversampling
		)
		return
	font.draw_string_outline(
		canvas_rid,
		Vector2.ZERO,
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		outline_size,
		Color.WHITE,
		justification,
		TextServer.DIRECTION_AUTO,
		TextServer.ORIENTATION_HORIZONTAL,
		oversampling
	)


func draw(canvas: CanvasItem, playback: Object) -> void:
	if canvas == null or playback == null:
		return
	draw_background(canvas, playback)
	draw_content(canvas, playback)
	draw_overlay(canvas, playback)


func draw_background(canvas: CanvasItem, _playback: Object) -> void:
	if canvas == null:
		return
	canvas.draw_rect(Rect2(Vector2.ZERO, _game_size), TraditionalChrome.LACQUER_BLACK, true)


func draw_content(canvas: CanvasItem, playback: Object) -> void:
	if canvas == null or playback == null:
		return
	var clip: Dictionary = playback.get_current_clip()
	if clip.is_empty():
		return
	var alpha: float = clampf(float(playback.get_content_alpha()), 0.0, 1.0)
	var local_time: float = maxf(0.0, float(playback.get_clip_local_time()))
	var previous_clip: Dictionary = playback.get_previous_clip()
	if not previous_clip.is_empty():
		_draw_clip_content(
			canvas,
			previous_clip,
			maxf(0.0, float(playback.get_previous_clip_time())),
			1.0 - alpha
		)
	_draw_clip_content(canvas, clip, local_time, alpha)


func draw_overlay(canvas: CanvasItem, playback: Object) -> void:
	if canvas == null or playback == null:
		return
	var clip: Dictionary = playback.get_current_clip()
	if clip.is_empty():
		return
	var alpha: float = clampf(float(playback.get_content_alpha()), 0.0, 1.0)
	var previous_clip: Dictionary = playback.get_previous_clip()
	if not previous_clip.is_empty():
		draw_state_clip_overlay_for_replay(
			canvas,
			previous_clip,
			1.0 - alpha,
			int(playback.get_previous_clip_index()),
			int(playback.get_clip_count())
		)
	draw_state_clip_overlay_for_replay(
		canvas,
		clip,
		alpha,
		int(playback.get_current_clip_index()),
		int(playback.get_clip_count())
	)
	_draw_skip_hold_progress(canvas, playback)


func draw_clip_content_for_replay(
	canvas: CanvasItem,
	clip: Dictionary,
	local_time: float,
	alpha: float
) -> void:
	_draw_clip_content(canvas, clip, local_time, alpha)


func draw_state_clip_overlay_for_replay(
	canvas: CanvasItem,
	clip: Dictionary,
	alpha: float,
	clip_index: int,
	clip_count: int
) -> void:
	_draw_clip_overlay(canvas, clip, alpha, clip_index, clip_count)


func draw_frame_clip_overlay_for_replay(
	canvas: CanvasItem,
	clip: Dictionary,
	alpha: float,
	title_alpha: float,
	subtitle_alpha: float,
	clip_index: int,
	clip_count: int
) -> void:
	if alpha <= 0.001:
		return
	_draw_title(canvas, alpha * clampf(title_alpha, 0.0, 1.0))
	_draw_subtitle(canvas, clip, alpha * clampf(subtitle_alpha, 0.0, 1.0), true)
	_draw_persistent_copy(canvas, alpha, clip_index, clip_count, true)


func draw_skip_hold_progress_for_replay(canvas: CanvasItem, playback: Object) -> void:
	_draw_skip_hold_progress(canvas, playback)


func _draw_clip(
	canvas: CanvasItem,
	playback: Object,
	clip: Dictionary,
	local_time: float,
	alpha: float,
	clip_index: int
) -> void:
	if alpha <= 0.001:
		return
	_draw_clip_content(canvas, clip, local_time, alpha)
	_draw_clip_overlay(canvas, clip, alpha, clip_index, int(playback.get_clip_count()))


func _draw_clip_content(
	canvas: CanvasItem,
	clip: Dictionary,
	local_time: float,
	alpha: float
) -> void:
	if alpha <= 0.001:
		return
	# The entire recorded coordinate space shares one draw transform.
	# Do not clamp actors or remap primitives independently: that would change
	# the rally's relative geometry and turn the replay into a different shot.
	# The production host clips this whole layer to CONTENT_TOP..CONTENT_BOTTOM,
	# including out-of-bounds goal samples, rather than clipping primitives.
	_apply_content_transform(canvas)
	_draw_trail(canvas, clip, local_time, alpha)
	var sample: Dictionary = _sample_at_time(clip, local_time)
	if not sample.is_empty():
		_draw_actor(canvas, sample, "boss", alpha)
		_draw_actor(canvas, sample, "player", alpha)
		_draw_ball(canvas, sample, alpha)
	_draw_event_marks(canvas, clip, local_time, alpha)
	_clear_content_transform(canvas)


func _draw_clip_overlay(
	canvas: CanvasItem,
	clip: Dictionary,
	alpha: float,
	clip_index: int,
	clip_count: int
) -> void:
	if alpha <= 0.001:
		return
	_draw_frame(canvas, alpha)
	_draw_copy(canvas, clip, alpha, clip_index, clip_count)


func _draw_frame(canvas: CanvasItem, alpha: float) -> void:
	var frame := Rect2(18.0, 18.0, _game_size.x - 36.0, _game_size.y - 36.0)
	canvas.draw_rect(frame, _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.58 * alpha), false, 2.0)
	canvas.draw_rect(frame.grow(-7.0), _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.18 * alpha), false, 1.0)
	canvas.draw_line(Vector2(34.0, CONTENT_TOP), Vector2(_game_size.x - 34.0, CONTENT_TOP), _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.26 * alpha), 1.0)
	canvas.draw_line(Vector2(34.0, CONTENT_BOTTOM), Vector2(_game_size.x - 34.0, CONTENT_BOTTOM), _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.22 * alpha), 1.0)


func _draw_trail(canvas: CanvasItem, clip: Dictionary, local_time: float, alpha: float) -> void:
	var samples: Array = clip.get("samples", [])
	if samples.size() < 2:
		return
	var previous := Vector2.ZERO
	var has_previous := false
	var first_time: float = maxf(0.0, local_time - 0.42)
	for value in samples:
		if not (value is Dictionary):
			continue
		var sample: Dictionary = value
		var sample_time: float = float(sample.get("t_sec", 0.0))
		if sample_time < first_time:
			continue
		if sample_time > local_time + 0.0001:
			break
		var point: Vector2 = sample.get("ball_pos", Vector2.ZERO)
		if has_previous:
			var age_alpha: float = clampf(1.0 - (local_time - sample_time) / 0.42, 0.0, 1.0)
			canvas.draw_line(previous, point, _with_alpha(TraditionalChrome.SEAL_RED, 0.82 * age_alpha * alpha), 4.0)
		previous = point
		has_previous = true


func _draw_actor(canvas: CanvasItem, sample: Dictionary, prefix: String, alpha: float) -> void:
	var dest_value: Variant = sample.get("%s_dest" % prefix, Rect2())
	if not (dest_value is Rect2):
		return
	var dest: Rect2 = dest_value
	if dest.size.x <= 0.0 or dest.size.y <= 0.0:
		return
	var texture_value: Variant = sample.get("%s_texture" % prefix, null)
	var modulate_value: Variant = sample.get("%s_modulate" % prefix, Color.WHITE)
	var modulate: Color = modulate_value if modulate_value is Color else Color.WHITE
	modulate.a *= alpha
	if texture_value is Texture2D:
		var texture: Texture2D = texture_value
		var src_value: Variant = sample.get("%s_src" % prefix, Rect2())
		var src: Rect2 = src_value if src_value is Rect2 else Rect2(Vector2.ZERO, texture.get_size())
		if src.size.x <= 0.0 or src.size.y <= 0.0:
			src = Rect2(Vector2.ZERO, texture.get_size())
		if bool(sample.get("%s_flip" % prefix, false)):
			var center_x: float = dest.get_center().x
			canvas.draw_set_transform(
				_content_offset + Vector2(center_x * 2.0 * CONTENT_SCALE, 0.0),
				0.0,
				Vector2(-CONTENT_SCALE, CONTENT_SCALE)
			)
			canvas.draw_texture_rect_region(texture, dest, src, modulate)
			_apply_content_transform(canvas)
		else:
			canvas.draw_texture_rect_region(texture, dest, src, modulate)
		return
	var silhouette := dest.grow(-minf(dest.size.x, dest.size.y) * 0.18)
	canvas.draw_rect(silhouette, _with_alpha(SILHOUETTE_COLOR, 0.78 * alpha), true)
	canvas.draw_rect(silhouette, _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.38 * alpha), false, 2.0)


func _draw_ball(canvas: CanvasItem, sample: Dictionary, alpha: float) -> void:
	var ball_pos_value: Variant = sample.get("ball_pos", Vector2.ZERO)
	if not (ball_pos_value is Vector2):
		return
	var ball_pos: Vector2 = ball_pos_value
	var radius: float = clampf(float(sample.get("ball_radius", 18.0)), 6.0, 34.0)
	canvas.draw_circle(ball_pos, radius * 1.55, _with_alpha(TraditionalChrome.SEAL_RED, 0.18 * alpha))
	canvas.draw_circle(ball_pos, radius, _with_alpha(BALL_COLOR, alpha))
	canvas.draw_arc(ball_pos, radius + 3.0, 0.0, TAU, 28, _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.84 * alpha), 2.0)


func _draw_event_marks(canvas: CanvasItem, clip: Dictionary, local_time: float, alpha: float) -> void:
	var events: Array = clip.get("events", [])
	for value in events:
		if not (value is Dictionary):
			continue
		var event: Dictionary = value
		var age: float = local_time - float(event.get("t_sec", 0.0))
		if age < 0.0 or age > 0.18:
			continue
		var pos_value: Variant = event.get("pos", Vector2.ZERO)
		if not (pos_value is Vector2):
			continue
		var pos: Vector2 = pos_value
		var pulse: float = 1.0 - age / 0.18
		var radius: float = lerpf(42.0, 12.0, pulse)
		var kind: int = int(event.get("kind", 0))
		var color: Color = TraditionalChrome.SEAL_RED if kind == 4 else TraditionalChrome.BRASS_LIGHT
		canvas.draw_arc(pos, radius, 0.0, TAU, 24, _with_alpha(color, pulse * alpha), 3.0)


func _draw_copy(
	canvas: CanvasItem,
	clip: Dictionary,
	alpha: float,
	clip_index: int,
	clip_count: int
) -> void:
	_draw_title(canvas, alpha)
	_draw_subtitle(canvas, clip, alpha)
	_draw_persistent_copy(canvas, alpha, clip_index, clip_count)


func _draw_title(canvas: CanvasItem, alpha: float) -> void:
	if alpha <= 0.001:
		return
	var font: Font = ThemeDB.fallback_font
	var title := LanguageSettings.translate(TITLE_KEY, "승리의 순간")
	_draw_centered_text(canvas, font, title, 54.0, TITLE_FONT_SIZE, _with_alpha(TraditionalChrome.BRASS_LIGHT, alpha))


func _draw_subtitle(canvas: CanvasItem, clip: Dictionary, alpha: float, glyph_halo: bool = false) -> void:
	if alpha <= 0.001:
		return
	var font: Font = ThemeDB.fallback_font
	var label_key: String = str(clip.get("label_key", "victory_highlight_finisher"))
	var label := LanguageSettings.translate(label_key, "결정타")
	if glyph_halo:
		_draw_glyph_halo(canvas, font, label, 96.0, SUBTITLE_FONT_SIZE, alpha)
	_draw_centered_text(canvas, font, label, 96.0, SUBTITLE_FONT_SIZE, _with_alpha(Color.WHITE, 0.90 * alpha))


func _draw_persistent_copy(
	canvas: CanvasItem,
	alpha: float,
	clip_index: int,
	clip_count: int,
	glyph_halo: bool = false
) -> void:
	if alpha <= 0.001:
		return
	var font: Font = ThemeDB.fallback_font
	clip_count = maxi(1, clip_count)
	var dot_y := _game_size.y - 94.0
	var dot_start := _game_size.x * 0.5 - float(clip_count - 1) * 10.0
	for index in range(clip_count):
		var dot_center := Vector2(dot_start + float(index) * 20.0, dot_y)
		var dot_color := TraditionalChrome.SEAL_RED
		var dot_alpha := 0.95
		if index != clip_index:
			dot_color = FRAME_INACTIVE_DOT_COLOR if glyph_halo else TraditionalChrome.BRASS_LIGHT
			dot_alpha = FRAME_INACTIVE_DOT_ALPHA if glyph_halo else 0.34
		canvas.draw_circle(dot_center, 4.0, _with_alpha(dot_color, dot_alpha * alpha), true, -1.0, glyph_halo)
	var hint := LanguageSettings.translate(SKIP_HINT_KEY, "길게 눌러 건너뛰기")
	var hint_baseline := _game_size.y - 42.0
	if not glyph_halo:
		_draw_centered_text(canvas, font, hint, hint_baseline, SKIP_HINT_FONT_SIZE, _with_alpha(Color.WHITE, 0.64 * alpha))
		return
	_draw_glyph_halo(canvas, font, hint, hint_baseline, SKIP_HINT_FONT_SIZE, alpha)
	_draw_centered_text(canvas, font, hint, hint_baseline, SKIP_HINT_FONT_SIZE, _with_alpha(Color.WHITE, FRAME_HINT_ALPHA * alpha))


func _draw_skip_hold_progress(canvas: CanvasItem, playback: Object) -> void:
	if playback == null or not playback.has_method("get_skip_hold_progress"):
		return
	var progress: float = clampf(float(playback.get_skip_hold_progress()), 0.0, 1.0)
	if progress <= 0.001:
		return
	var fill_rect := get_skip_hold_fill_rect_for_tests(progress)
	canvas.draw_rect(_skip_hold_gauge_rect.grow(3.0), _with_alpha(TraditionalChrome.LACQUER_BLACK, 0.72), true)
	canvas.draw_rect(fill_rect.grow(2.0), _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.22), true)
	canvas.draw_rect(fill_rect, _with_alpha(TraditionalChrome.BRASS_LIGHT, 0.92), true)


func _draw_centered_text(canvas: CanvasItem, font: Font, text: String, baseline_y: float, size: int, color: Color) -> void:
	canvas.draw_string(font, Vector2(34.0, baseline_y), text, HORIZONTAL_ALIGNMENT_CENTER, _game_size.x - 68.0, size, color)


func _draw_glyph_halo(canvas: CanvasItem, font: Font, text: String, baseline_y: float, size: int, alpha: float) -> void:
	_draw_centered_text_outline(
		canvas,
		font,
		text,
		baseline_y,
		size,
		FRAME_GLYPH_HALO_OUTER_SIZE,
		_with_alpha(TraditionalChrome.LACQUER_BLACK, FRAME_GLYPH_HALO_OUTER_ALPHA * alpha)
	)
	_draw_centered_text_outline(
		canvas,
		font,
		text,
		baseline_y,
		size,
		FRAME_GLYPH_HALO_INNER_SIZE,
		_with_alpha(TraditionalChrome.LACQUER_BLACK, FRAME_GLYPH_HALO_INNER_ALPHA * alpha)
	)


func _draw_centered_text_outline(
	canvas: CanvasItem,
	font: Font,
	text: String,
	baseline_y: float,
	size: int,
	outline_size: int,
	color: Color
) -> void:
	canvas.draw_string_outline(
		font,
		Vector2(34.0, baseline_y),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		_game_size.x - 68.0,
		size,
		outline_size,
		color
	)


func get_content_transform_for_tests() -> Dictionary:
	return {
		"scale": CONTENT_SCALE,
		"offset": _content_offset,
		"source_rect": Rect2(Vector2.ZERO, _game_size),
		"content_rect": Rect2(_content_offset, _game_size * CONTENT_SCALE),
	}


func get_skip_hold_gauge_rect_for_tests() -> Rect2:
	return _skip_hold_gauge_rect


func get_skip_hold_fill_rect_for_tests(progress: float) -> Rect2:
	return Rect2(
		_skip_hold_gauge_rect.position,
		Vector2(_skip_hold_gauge_rect.size.x * clampf(progress, 0.0, 1.0), _skip_hold_gauge_rect.size.y)
	)


func transform_content_point_for_tests(point: Vector2) -> Vector2:
	return _transform_content_point(point)


func transform_content_rect_for_tests(rect: Rect2) -> Rect2:
	return Rect2(_transform_content_point(rect.position), rect.size * CONTENT_SCALE)


func _apply_content_transform(canvas: CanvasItem) -> void:
	canvas.draw_set_transform(_content_offset, 0.0, Vector2(CONTENT_SCALE, CONTENT_SCALE))


func _clear_content_transform(canvas: CanvasItem) -> void:
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _transform_content_point(point: Vector2) -> Vector2:
	return _content_offset + point * CONTENT_SCALE


func _sample_at_time(clip: Dictionary, local_time: float) -> Dictionary:
	var samples: Array = clip.get("samples", [])
	if samples.is_empty():
		return {}
	var previous: Dictionary = samples[0] if samples[0] is Dictionary else {}
	for index in range(1, samples.size()):
		if not (samples[index] is Dictionary):
			continue
		var next_sample: Dictionary = samples[index]
		var next_time: float = float(next_sample.get("t_sec", 0.0))
		if next_time >= local_time:
			var previous_time: float = float(previous.get("t_sec", 0.0))
			var span: float = maxf(0.0001, next_time - previous_time)
			var weight: float = clampf((local_time - previous_time) / span, 0.0, 1.0)
			var blended: Dictionary = previous.duplicate()
			blended["ball_pos"] = _lerp_vector2(previous.get("ball_pos", Vector2.ZERO), next_sample.get("ball_pos", Vector2.ZERO), weight)
			blended["ball_radius"] = lerpf(float(previous.get("ball_radius", 18.0)), float(next_sample.get("ball_radius", 18.0)), weight)
			return blended
		previous = next_sample
	return previous


func _lerp_vector2(from_value: Variant, to_value: Variant, weight: float) -> Vector2:
	var from_vec: Vector2 = from_value if from_value is Vector2 else Vector2.ZERO
	var to_vec: Vector2 = to_value if to_value is Vector2 else from_vec
	return from_vec.lerp(to_vec, weight)


func _with_alpha(color: Color, alpha: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(alpha, 0.0, 1.0))
