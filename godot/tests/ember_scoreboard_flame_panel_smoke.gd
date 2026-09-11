extends SceneTree

const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScorePanel := preload("res://scripts/hud/scoreboard_overlay_score_panel_renderer.gd")
const Flames := preload("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const BOARD := Rect2(30, 179.41176, 700, 391.17648)
const LEGACY_FLAME_SHA256 := "b5c8ada96ef6253de93f082edb89cb3a1efba57284265fdcebf43c42f2c82000"

class Recorder:
	extends Node2D
	var calls: Array[Dictionary] = []
	@warning_ignore("native_method_override")
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		calls.append({"points": points.duplicate(), "colors": colors.duplicate(), "uvs": uvs.duplicate(), "texture": texture})

class PanelSpy:
	extends ScorePanel
	var digits: Array[Dictionary] = []
	func _draw_panel_atmosphere(_canvas: Node2D, _rect: Rect2, _alpha: float, _leading: bool, _mirrored: bool) -> void:
		pass
	func _draw_center_divider(_canvas: Node2D, _rect: Rect2, _alpha: float) -> void:
		pass
	func _draw_victory_seal(_canvas: Node2D, _rect: Rect2, _alpha: float, _finished: bool) -> void:
		pass
	func _draw_ink_score(_canvas: CanvasItem, rect: Rect2, value: int, alpha: float, leading: bool, offset: Vector2, _texture: Texture2D) -> void:
		digits.append({"layout": build_score_number_layout(rect, value, offset), "alpha": alpha, "leading": leading})

class OverlayPanelSpy:
	extends RefCounted
	var calls := 0
	func draw(_canvas: Node2D, _rect: Rect2, _player: int, _boss: int, _alpha: float,
		_emphasis: String, _player_alpha: float, _boss_alpha: float, _finished: bool,
		_texture: Texture2D, _deduction: Dictionary, _context: Dictionary) -> void:
		calls += 1

class BurnOutAudioSpy:
	extends RefCounted
	var burn_out_calls := 0
	func play_ember_burn_out() -> void:
		burn_out_calls += 1

class TransformCanvas:
	extends Node2D
	var fixture: Object
	var overlay := Overlay.new()
	func _draw() -> void:
		overlay.draw(self, fixture.board, 760, 750, 7, 0.25)

var failures: Array[String] = []
var checks := 0
var overlay := Overlay.new()
var panel := PanelSpy.new()
var recorder := Recorder.new()

func _init() -> void:
	Engine.max_fps = 90
	_run.call_deferred()

func _run() -> void:
	Cache.prewarm()
	_verify_panel_piece()
	_verify_common_size()
	_verify_color_layers()
	_verify_loss("player", Vector2i(7, 3), Vector2i(7, 2))
	_verify_loss("boss", Vector2i(7, 3), Vector2i(6, 3))
	_verify_maximum()
	_verify_final("player", 7, 1)
	_verify_final("boss", 1, 3)
	_verify_event_snapshot()
	_verify_fallbacks()
	_verify_atlas_path()
	_verify_burn_out_delay()
	await _verify_transform_gate()
	var source := FileAccess.get_file_as_string("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")
	for forbidden: String in ["ResourceLoader.load", "ImageTexture", "get_image()", "duplicate(", "PackedVector2Array("]:
		_expect(not source.contains(forbidden), "hot drawer excludes " + forbidden)
	_expect(Flames.SETTLE_TIME <= Fixture.Board.SCOREBOARD_TOTAL_DURATION - 0.2, "settled hold >= 0.2s")
	recorder.free()
	for failure: String in failures:
		push_error("EMBER_PANEL_RED " + failure)
	print("ember_scoreboard_flame_panel_smoke: %s checks=%d failures=%d" % ["ok" if failures.is_empty() else "FAILED", checks, failures.size()])
	quit(0 if failures.is_empty() else 1)

# `timer` is the burn-out-local clock; the scroll timer runs BURN_OUT_DELAY ahead of it.
func _draw_fixture(fixture: Object, timer: float, lod: bool = false) -> void:
	fixture.board.timer = timer + Flames.BURN_OUT_DELAY
	recorder.calls.clear()
	panel.digits.clear()
	var context := {"ember_panel": overlay._build_ember_panel_payload(fixture.board), "pillar_hud_static_lod": lod}
	panel.draw(recorder, BOARD, fixture.board.get_player_display_points(), fixture.board.get_boss_display_points(),
		1.0, fixture.board.get_last_scoring_side(), 1.0, 0.82, fixture.board.has_pending_game_reset(), null, {}, context)

func _count(role: String, boss_side: int = -1) -> int:
	var result := 0
	for call: Dictionary in recorder.calls:
		if call.texture != Cache.get_texture(role):
			continue
		var center: Vector2 = (call.points[0] + call.points[2]) * 0.5
		if boss_side == -1 or (center.x > BOARD.get_center().x) == bool(boss_side):
			result += 1
	return result

func _verify_loss(scoring_side: String, before: Vector2i, after: Vector2i) -> void:
	var fixture := Fixture.new(before.x, before.y)
	fixture.score_for(scoring_side)
	_draw_fixture(fixture, 0.30)
	_expect(panel.digits.is_empty(), "a: Ember branch suppresses brush atlas " + scoring_side)
	_expect(_count(Cache.PIECE_FLAME_PANEL, 0) == before.x and _count(Cache.PIECE_FLAME_PANEL, 1) == before.y, "a: before-count timer hold " + scoring_side)
	_expect(recorder.calls.size() == (before.x + before.y) * 3, "a: halo + body + core, no early evaporation FX " + scoring_side)
	var previous: Array[Dictionary] = recorder.calls.duplicate(true)
	_draw_fixture(fixture, 1.60)
	_expect(_count(Cache.PIECE_FLAME_PANEL, 0) == after.x and _count(Cache.PIECE_FLAME_PANEL, 1) == after.y, "b: settled count " + scoring_side)
	_expect(recorder.calls.size() == (after.x + after.y) * 3, "b: settled transient FX zero " + scoring_side)
	var loser := 1 if scoring_side == "player" else 0
	for call: Dictionary in recorder.calls:
		var found := false
		for old: Dictionary in previous:
			if call.points == old.points:
				found = true
		_expect(found, "survivors retain their original slots")
	var peak := 0
	for step in range(71, 150):
		_draw_fixture(fixture, step / 100.0)
		peak = maxi(peak, recorder.calls.size())
		_expect(recorder.calls.size() <= 70, "c: animated panel <=70")
	_draw_fixture(fixture, 0.85)
	_expect(_count(Cache.PIECE_SMOKE) == 3 and _count(Cache.PIECE_SPARK) == 4 and _count(Cache.PIECE_HALO) == before.x + before.y + 1, "c: steam + sparks + flash + body halos")
	var flames: Array[Dictionary] = []
	for call: Dictionary in recorder.calls:
		if call.texture == Cache.get_texture(Cache.PIECE_FLAME_PANEL) and ((call.points[0].x + call.points[2].x) * 0.5 > BOARD.get_center().x) == bool(loser):
			flames.append(call)
	if not flames.is_empty():
		var last: Dictionary = flames.back()
		var height: float = last.points[2].y - last.points[0].y
		var field: Rect2 = panel._get_score_field_rect(BOARD, bool(loser))
		var original := Flames.flame_size(field, maxi(before.x, before.y))
		_expect(is_equal_approx(height / original.y, 1.30), "upward stretch bbox ratio=1.30")
	_draw_fixture(fixture, 0.85, true)
	_expect(_count(Cache.PIECE_SMOKE) == 0 and _count(Cache.PIECE_SPARK) == 0, "i: LOD removes particles")
	_expect(_count(Cache.PIECE_FLAME_PANEL) == before.x + before.y, "i: LOD keeps fading body")
	_draw_fixture(fixture, 1.01, true)
	_expect(_count(Cache.PIECE_HALO) == after.x + after.y, "rev1: body halo ends with body in LOD")
	print("EMBER_PANEL_COUNTS scorer=%s static=%d settled=%d peak=%d" % [scoring_side, (before.x + before.y) * 3, (after.x + after.y) * 3, peak])

func _verify_maximum() -> void:
	var fixture := Fixture.new(12, 7, 12)
	fixture.score_for("player")
	_draw_fixture(fixture, 0.30)
	_expect(recorder.calls.size() == 57, "e: maximum static draw=57")
	for boss_side in 2:
		var field: Rect2 = panel._get_score_field_rect(BOARD, bool(boss_side))
		var centers_y: Dictionary = {}
		for call: Dictionary in recorder.calls:
			var center: Vector2 = (call.points[0] + call.points[2]) * 0.5
			if (center.x > BOARD.get_center().x) != bool(boss_side):
				continue
			_expect(field.has_point(center), "e: center inside field")
			for point: Vector2 in call.points:
				_expect(field.has_point(point), "e: entire quad inside field")
			centers_y[snappedf(center.y, 0.01)] = true
		_expect(centers_y.size() == 2, "e: two balanced rows")
	_draw_fixture(fixture, 0.85)
	_expect(recorder.calls.size() == 65, "maximum animated draw=65 <=70")
	print("EMBER_PANEL_MAX static=57 animated=%d" % recorder.calls.size())

func _verify_final(scorer: String, player: int, boss: int) -> void:
	var fixture := Fixture.new(player, boss)
	fixture.score_for(scorer)
	_draw_fixture(fixture, 0.30)
	_expect(_count(Cache.PIECE_FLAME_PANEL) == player + boss, "f: final starts with last flame")
	_draw_fixture(fixture, 1.60)
	_expect(_count(Cache.PIECE_FLAME_PANEL, 1 if scorer == "player" else 0) == 0 and panel.digits.is_empty(), "f: final empty field without zero")

func _verify_event_snapshot() -> void:
	var fixture := Fixture.new()
	fixture.score_for("player")
	fixture.ember.last_event["from"] = 99
	_expect(int(fixture.board.get_ember_round_event().get("from", -1)) == 3, "snapshot isolated from source mutation")
	fixture.board.start(0, 0, false, "player")
	_expect(fixture.board.get_ember_round_event().is_empty(), "start clears snapshot")
	fixture.score_for("player")
	fixture.board.last_scoring_side = "boss"
	_expect(fixture.board.get_ember_round_event().is_empty(), "same-side event rejected")
	fixture.ember.last_event.kind = "recovery"
	fixture.board.sync_score_rules(fixture.score, fixture.ember)
	_expect(fixture.board.get_ember_round_event().is_empty(), "non-round event rejected")
	fixture.board.reset()
	_expect(fixture.board.get_ember_round_event().is_empty(), "k: reset clears event")
	var no_event := Fixture.new()
	_draw_fixture(no_event, 0.85)
	_expect(recorder.calls.size() == 30 and panel.digits.is_empty(), "missing event draws current counts without transient FX")

func _verify_fallbacks() -> void:
	var legacy := Fixture.new(7, 3, 9, false)
	legacy.score_for("player")
	_draw_fixture(legacy, 0.8)
	var baseline: Array[Dictionary] = panel.digits.duplicate(true)
	_expect(baseline.size() == 2 and recorder.calls.is_empty(), "g: legacy brush calls=2")
	panel.digits.clear()
	panel.draw(recorder, BOARD, legacy.board.get_player_points(), legacy.board.get_boss_points(), 1.0, "player", 1.0, 0.82)
	_expect(panel.digits == baseline, "g: legacy no-payload digit rects/output identical")
	var no_projection := Fixture.new()
	no_projection.board._ember_projection = null
	_draw_fixture(no_projection, 0.8)
	_expect(panel.digits.size() == 2 and recorder.calls.is_empty(), "missing projection uses digits")
	Cache.reset_cache_for_test()
	var cold := Fixture.new()
	cold.score_for("player")
	_draw_fixture(cold, 0.8)
	_expect(panel.digits.size() == 2 and recorder.calls.is_empty() and Cache.get_bake_count() == 0, "h: cold fallback never bakes in draw")
	Cache.prewarm()

func _verify_transform_gate() -> void:
	var canvas := TransformCanvas.new()
	canvas.fixture = Fixture.new(7, 1)
	canvas.fixture.score_for("player")
	canvas.fixture.board.timer = 3.0
	canvas.fixture.board._ember_victory_mode = true
	canvas.fixture.board._victory_margin_transform_active = true
	var spy := OverlayPanelSpy.new()
	canvas.overlay.score_panel_renderer = spy
	root.add_child(canvas)
	await process_frame
	await process_frame
	_expect(spy.calls == 0, "j: victory transform suppresses panel")
	canvas.fixture.board._ember_victory_mode = false
	canvas.fixture.board._victory_margin_transform_active = false
	canvas.queue_redraw()
	await process_frame
	await process_frame
	_expect(spy.calls > 0, "j: panel proxy live outside transform")
	canvas.queue_free()

func _expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)


func _verify_panel_piece() -> void:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(Cache.get_texture(Cache.PIECE_FLAME).get_image().get_data())
	var legacy_hash := hash.finish().hex_encode()
	_expect(legacy_hash == LEGACY_FLAME_SHA256, "rev1 legacy flame RGBA+mipmap hash equals 805df50a8")
	print("EMBER_PANEL_LEGACY_HASH candidate=%s baseline=%s" % [legacy_hash, LEGACY_FLAME_SHA256])
	var reverse := OS.get_environment("EMBER_PANEL_REVERSE_SHAPE") == "1"
	var image := Cache.get_texture(Cache.PIECE_FLAME if reverse else Cache.PIECE_FLAME_PANEL).get_image()
	var cell := image.get_height()
	var base := Cache.FLAME_BASE_V if reverse else Cache.PANEL_FLAME_BASE_V
	var span := Cache.PANEL_FLAME_BODY_HEIGHT_RATIO
	for frame in 3:
		var split_rows := 0
		var max_segments := 0
		for row in cell:
			var t := (1.0 - (row + 0.5) / cell - base) / span
			if t < 0.55 or t > 0.75:
				continue
			var segments := 0
			var previous := false
			for x in cell:
				var alive := image.get_pixel(frame * cell + x, row).a > 0.35
				if alive and not previous:
					segments += 1
				previous = alive
			max_segments = maxi(max_segments, segments)
			if segments >= 2:
				split_rows += 1
		_expect(split_rows > 0, "rev1 shape: forked alpha band frame=%d" % frame)
		var core_image := Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE).get_image()
		var core := core_image.get_pixel(frame * cell + cell / 2, int((1.0 - base - span * 0.23) * cell))
		var body := image.get_pixel(frame * cell + cell / 2, int((1.0 - base - span * 0.64) * cell))
		_expect(core.r >= 0.99 and core.a >= 0.99, "rev2 separate core opaque center luminance 1 frame=%d" % frame)
		_expect(body.r >= 0.85 and body.r <= 0.95, "rev2 inward body ramp .85-.95 frame=%d" % frame)
		var body_min := 1.0
		var body_max := 0.0
		var core_pixels := 0
		var body_pixels := 0
		for y in cell:
			for x in cell:
				var pixel := image.get_pixel(frame * cell + x, y)
				if pixel.a > 0.04:
					body_pixels += 1
					body_min = minf(body_min, pixel.r)
					body_max = maxf(body_max, pixel.r)
				if core_image.get_pixel(frame * cell + x, y).a > 0.95:
					core_pixels += 1
		_expect(body_max - body_min >= 0.40, "rev2 smooth depth spans edge .50 to interior .95")
		_expect(float(core_pixels) / body_pixels >= 0.12, "rev2 separate core occupies >=12 percent of body")
		var edge_max := 0.0
		for edge in 4:
			for index in cell:
				edge_max = maxf(edge_max, image.get_pixel(frame * cell + edge, index).a)
				edge_max = maxf(edge_max, image.get_pixel((frame + 1) * cell - edge - 1, index).a)
				edge_max = maxf(edge_max, image.get_pixel(frame * cell + index, edge).a)
				edge_max = maxf(edge_max, image.get_pixel(frame * cell + index, cell - edge - 1).a)
		_expect(edge_max == 0.0, "rev1 shape: cell four-pixel border alpha zero frame=%d" % frame)
		print("EMBER_PANEL_SHAPE frame=%d split_rows=%d max_segments=%d core=%.6f body=%.6f border=%.6f reverse=%s" % [frame, split_rows, max_segments, core.r, body.r, edge_max, reverse])


func _verify_common_size() -> void:
	var one_row := Flames.flame_size(panel._get_score_field_rect(BOARD, false), 6)
	_expect(one_row.x / one_row.y >= 0.45 - 0.00001, "rev1 single row width-fit keeps quad aspect >= .45")
	for counts: Vector2i in [Vector2i(7, 3), Vector2i(3, 7), Vector2i(12, 7), Vector2i(5, 2)]:
		var fixture := Fixture.new(counts.x, counts.y, 12)
		fixture.score_for("player")
		_draw_fixture(fixture, 0.35)
		var first := Vector2.ZERO
		for call: Dictionary in recorder.calls:
			if call.texture != Cache.get_texture(Cache.PIECE_FLAME_PANEL):
				continue
			var size: Vector2 = call.points[2] - call.points[0]
			if first == Vector2.ZERO:
				first = size
			_expect(size.is_equal_approx(first), "rev1 common size %s" % counts)
		if counts == Vector2i(5, 2):
			var field: Rect2 = panel._get_score_field_rect(BOARD, false)
			_expect(first.y * Cache.PANEL_FLAME_BODY_HEIGHT_RATIO >= field.size.y * 0.33, "rev1 5:2 body height >= .33H")
		print("EMBER_PANEL_COMMON counts=%s flame_size=%s" % [counts, first])


func _verify_color_layers() -> void:
	_draw_fixture(Fixture.new(5, 2), 0.35)
	for start in range(0, recorder.calls.size(), 3):
		var glow: Dictionary = recorder.calls[start]
		var body: Dictionary = recorder.calls[start + 1]
		var core: Dictionary = recorder.calls[start + 2]
		var boss: bool = (body.points[0].x + body.points[2].x) * 0.5 > BOARD.get_center().x
		var halo_color: Color = Row.BOSS_HALO_COLOR if boss else Row.PLAYER_HALO_COLOR
		var core_color: Color = Row.BOSS_CORE_COLOR if boss else Row.PLAYER_CORE_COLOR
		var expected_top := halo_color.lerp(core_color, 0.35)
		var top: Color = body.colors[0]
		var bottom: Color = body.colors[2]
		var wick: Color = core.colors[0]
		_expect(glow.texture == Cache.get_texture(Cache.PIECE_HALO) and body.texture == Cache.get_texture(Cache.PIECE_FLAME_PANEL) and core.texture == Cache.get_texture(Cache.PIECE_FLAME_PANEL_CORE), "rev2 halo/body/core order")
		_expect(body.points == core.points and body.uvs == core.uvs, "rev2 core shares body transform and pose")
		_expect(Vector3(top.r, top.g, top.b).is_equal_approx(Vector3(expected_top.r, expected_top.g, expected_top.b)) and Vector3(bottom.r, bottom.g, bottom.b).is_equal_approx(Vector3(halo_color.r, halo_color.g, halo_color.b)), "rev2 body uses shared colors without WHITE addition")
		_expect(Vector3(wick.r, wick.g, wick.b).is_equal_approx(Vector3(core_color.r, core_color.g, core_color.b)) and core.colors[0] == core.colors[2], "rev2 separate core keeps shared side color")
		_expect(is_equal_approx(glow.colors[0].a, top.a * 0.36) and is_equal_approx(wick.a, top.a), "rev2 layers follow the same presentation alpha")


# v3: painted atlas path. A tiny stand-in texture is enough to drive the branch
# (draw counts, regions, budgets, containment); pixels are judged by the Vulkan QA.
func _atlas_calls(atlas: Texture2D, region: Rect2 = Rect2()) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for call: Dictionary in recorder.calls:
		if call.texture != atlas:
			continue
		if region.size != Vector2.ZERO and not region.has_point(call.uvs[0] + Vector2.ONE * 0.0001):
			continue
		result.append(call)
	return result


func _verify_atlas_path() -> void:
	var image := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var atlas := ImageTexture.create_from_image(image)
	Loader.store_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH, atlas)
	_expect(Flames.atlas_texture() == atlas and Flames.is_ready(), "v3: cached atlas selects the painted path")
	var fixture := Fixture.new(7, 3)
	fixture.score_for("player")
	_draw_fixture(fixture, 0.30)
	_expect(Flames.get_last_mode() == "atlas", "v3: drawer reports atlas mode")
	_expect(panel.digits.is_empty(), "v3: atlas path suppresses brush digits")
	var player_flames := _atlas_calls(atlas, Flames.ATLAS_FLAME_PLAYER)
	var boss_flames := _atlas_calls(atlas, Flames.ATLAS_FLAME_BOSS)
	_expect(player_flames.size() == 7 and boss_flames.size() == 3 and recorder.calls.size() == 10, "v3: one painted quad per flame, no extras before the flare")
	var first: Vector2 = player_flames[0].points[2] - player_flames[0].points[0]
	_expect(is_equal_approx(first.x, first.y), "v3: painted cell is square")
	for call: Dictionary in player_flames + boss_flames:
		_expect((call.points[2] - call.points[0]).is_equal_approx(first), "v3: both sides share one cell size")
		var tint: Color = call.colors[0]
		# Painted cells are never recoloured; only the presentation alpha (trailing side .82) varies.
		_expect(tint.r == 1.0 and tint.g == 1.0 and tint.b == 1.0 and call.colors[2] == tint, "v3: painted cells are untinted")
	var player_field: Rect2 = panel._get_score_field_rect(BOARD, false)
	var boss_field: Rect2 = panel._get_score_field_rect(BOARD, true)
	_expect(first.y * Flames.ATLAS_BODY_SPAN >= player_field.size.y * 0.21, "v3: 7:3 (two rows) body height >= .21H")
	var reference := Fixture.new(5, 2)
	reference.score_for("player")
	_draw_fixture(reference, 0.30)
	var reference_cell: Vector2 = _atlas_calls(atlas, Flames.ATLAS_FLAME_PLAYER)[0].points[2] - _atlas_calls(atlas, Flames.ATLAS_FLAME_PLAYER)[0].points[0]
	# Five square cells share the row with .62-cell pitch; the painted body then spans >= .28H
	# (85px on the 1080p panel, the accepted reference size).
	_expect(reference_cell.y * Flames.ATLAS_BODY_SPAN >= player_field.size.y * 0.28, "v3: 5:2 (one row) body height >= .28H")
	# Flare: the lost flame swells and a white flash copy is added.
	_draw_fixture(fixture, 0.60)
	_expect(recorder.calls.size() == 11 and _atlas_calls(atlas, Flames.ATLAS_FLAME_BOSS).size() == 4, "v3: flare adds exactly one flash quad")
	# Burn-out window: ribbons, embers, smoke and scorch stay inside the boss field.
	var peak := 0
	for step in range(71, 170):
		_draw_fixture(fixture, step / 100.0)
		peak = maxi(peak, recorder.calls.size())
		_expect(recorder.calls.size() <= 50, "v3: burn-out draw budget <= 50")
		for call: Dictionary in recorder.calls:
			var center: Vector2 = (call.points[0] + call.points[2]) * 0.5
			if center.x <= BOARD.get_center().x:
				continue
			for point: Vector2 in call.points:
				_expect(boss_field.grow(1.0).has_point(point), "v3: burn-out transient inside its field at t=%.2f" % (step / 100.0))
	_draw_fixture(fixture, 0.85)
	var ribbons := 0
	for call: Dictionary in _atlas_calls(atlas, Flames.ATLAS_FLAME_BOSS):
		if call.uvs[2].y - call.uvs[0].y < Flames.ATLAS_FLAME_BOSS.size.y * 0.5:
			ribbons += 1
	_expect(ribbons >= 4, "v3: ribbons tear the lost flame at t=0.85")
	_expect(_atlas_calls(atlas, Flames.ATLAS_EMBER_BOSS).size() >= 6, "v3: embers scatter at t=0.85")
	_expect(_atlas_calls(atlas, Flames.ATLAS_SMOKE).size() >= 1, "v3: smoke rises at t=0.85")
	_expect(_atlas_calls(atlas, Flames.ATLAS_SCORCH).size() == 1, "v3: scorch smudge on the paper at t=0.85")
	_expect(_atlas_calls(atlas, Flames.ATLAS_FLAME_PLAYER).size() == 7, "v3: winners untouched during the burn-out")
	_draw_fixture(fixture, 1.60)
	_expect(_atlas_calls(atlas, Flames.ATLAS_FLAME_BOSS).size() == 2 and _atlas_calls(atlas, Flames.ATLAS_EMBER_BOSS).is_empty() and _atlas_calls(atlas, Flames.ATLAS_SMOKE).is_empty(), "v3: settled at t=1.60 with only the scorch left")
	_draw_fixture(fixture, 1.70)
	_expect(recorder.calls.size() == 9, "v3: fully settled at t=1.70 (7 + 2 painted quads)")
	_expect(Flames.SETTLE_V2 <= Fixture.Board.SCOREBOARD_TOTAL_DURATION - 0.05, "v3: scorch ends inside the scroll window")
	# Reduced LOD: only the plain fade, no transients.
	_draw_fixture(fixture, 0.85, true)
	_expect(recorder.calls.size() == 10 and _atlas_calls(atlas, Flames.ATLAS_EMBER_BOSS).is_empty() and _atlas_calls(atlas, Flames.ATLAS_SMOKE).is_empty() and _atlas_calls(atlas, Flames.ATLAS_SCORCH).is_empty(), "v3: LOD keeps a single fading quad")
	# Maximum layout: two balanced rows inside each field, static 19 painted quads.
	var maximum := Fixture.new(12, 7, 12)
	maximum.score_for("player")
	_draw_fixture(maximum, 0.30)
	_expect(recorder.calls.size() == 19, "v3: maximum static draw=19")
	for call: Dictionary in recorder.calls:
		var center: Vector2 = (call.points[0] + call.points[2]) * 0.5
		var field := boss_field if center.x > BOARD.get_center().x else player_field
		_expect(field.has_point(center), "v3: maximum centers inside their field")
	_draw_fixture(maximum, 0.85)
	_expect(recorder.calls.size() <= 50, "v3: maximum burn-out <= 50")
	print("EMBER_PANEL_V3 static=10 flare=11 peak=%d maximum_static=19 maximum_animated=%d" % [peak, recorder.calls.size()])
	# Cold atlas falls back to the procedural path.
	Loader.evict_cached_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH)
	_expect(Flames.atlas_texture() == null, "v3: evicted atlas restores the procedural path")
	_draw_fixture(fixture, 0.30)
	_expect(Flames.get_last_mode() == "procedural" and recorder.calls.size() == 30, "v3: procedural fallback still draws halo + body + core")


# 2026-09-12: the burn-out starts half a second later than its local timeline and
# the Ember-round scroll holds that much longer; a one-shot sound cue fires on the
# physics tick that crosses the flare start, played by battle_scene_match_flow_driver
# (the production physics path); the scoreboard flow controller only mirrors it as fallback.
func _verify_burn_out_delay() -> void:
	var fixture := Fixture.new(7, 3)
	fixture.score_for("player")
	var board: Object = fixture.board
	var extended_total: float = board.get_total_duration()
	_expect(Flames.BURN_OUT_DELAY == 0.5, "delay: half-second burn-out delay")
	_expect(board.has_ember_burn_out() and is_equal_approx(board.get_ember_burn_out_delay(), Flames.BURN_OUT_DELAY), "delay: ember round exposes the delay")
	_expect(is_equal_approx(board.get_total_duration(), Fixture.Board.SCOREBOARD_TOTAL_DURATION + Flames.BURN_OUT_DELAY), "delay: ember round scroll holds the delay longer")
	_expect(Flames.SETTLE_V2 + Flames.BURN_OUT_DELAY <= board.get_total_duration() - 0.05, "delay: painted burn-out settles inside the extended scroll")
	_expect(Flames.SETTLE_TIME + Flames.BURN_OUT_DELAY <= board.get_total_duration() - 0.2, "delay: procedural fallback settles inside the extended scroll")
	board.timer = Flames.BURN_OUT_DELAY + 0.30
	_expect(is_equal_approx(float(overlay._build_ember_panel_payload(board).timer), 0.30), "delay: payload clock = scroll timer - delay")
	board.timer = 0.0
	board.update_scoreboard(Fixture.Board.EMBER_BURN_OUT_CUE_TIME - 0.02)
	_expect(not board.consume_ember_burn_out_cue(), "delay: no cue before the flare")
	board.update_scoreboard(0.04)
	_expect(board.consume_ember_burn_out_cue(), "delay: cue on the flare tick")
	_expect(not board.consume_ember_burn_out_cue(), "delay: cue consumed once")
	board.update_scoreboard(0.5)
	_expect(not board.consume_ember_burn_out_cue(), "delay: cue never repeats within a scroll")
	board.start(7, 2, false, "player")
	_expect(not board.consume_ember_burn_out_cue(), "delay: start clears a stale cue")
	# Production physics path: battle_scene_match_flow_driver drives scoreboard_state
	# directly and returns early on UPDATE_NONE, so the cue must be played there.
	var driver := preload("res://scripts/core/battle_scene_match_flow_driver.gd").new()
	var audio := BurnOutAudioSpy.new()
	var fresh := Fixture.new(7, 3)
	fresh.score_for("player")
	fresh.registry.entries["game_audio"] = audio
	fresh.board.timer = 0.0
	driver.update_scoreboard(fresh.registry, Fixture.Board.EMBER_BURN_OUT_CUE_TIME - 0.02, Callable(), Callable())
	_expect(audio.burn_out_calls == 0, "delay: driver silent before the flare")
	driver.update_scoreboard(fresh.registry, 0.04, Callable(), Callable())
	_expect(audio.burn_out_calls == 1, "delay: driver plays the burn-out cue once on the production path")
	driver.update_scoreboard(fresh.registry, 0.30, Callable(), Callable())
	_expect(audio.burn_out_calls == 1, "delay: driver never repeats the cue")
	# Fallback controller path (used only without a scoreboard_state instance) plays it once too.
	var controller := preload("res://scripts/core/match_scoreboard_flow_controller.gd").new()
	var fallback_audio := BurnOutAudioSpy.new()
	var fallback := Fixture.new(7, 3)
	fallback.score_for("player")
	fallback.registry.entries["game_audio"] = fallback_audio
	fallback.board.timer = 0.0
	var deps := {"scoreboard_state": fallback.board, "registry": fallback.registry, "round_state": fallback.round_state}
	var config := {"update_reset_game": Fixture.Board.UPDATE_RESET_GAME, "update_start_serve": Fixture.Board.UPDATE_START_SERVE}
	controller.update_scoreboard(Fixture.Board.EMBER_BURN_OUT_CUE_TIME + 0.02, deps, {}, config)
	_expect(fallback_audio.burn_out_calls == 1, "delay: controller fallback plays the cue once")
	controller.update_scoreboard(0.30, deps, {}, config)
	_expect(fallback_audio.burn_out_calls == 1, "delay: controller fallback never repeats")
	# Legacy seven-point scroll keeps its duration and never cues.
	var legacy := Fixture.new(7, 3, 9, false)
	legacy.score_for("player")
	_expect(is_equal_approx(legacy.board.get_total_duration(), Fixture.Board.SCOREBOARD_TOTAL_DURATION), "delay: legacy duration unchanged")
	legacy.board.timer = 0.0
	legacy.board.update_scoreboard(Fixture.Board.EMBER_BURN_OUT_CUE_TIME + 0.1)
	_expect(not legacy.board.consume_ember_burn_out_cue(), "delay: legacy never cues")
	print("EMBER_PANEL_DELAY delay=%.2f cue=%.2f ember_round_total=%.2f" % [Flames.BURN_OUT_DELAY, Fixture.Board.EMBER_BURN_OUT_CUE_TIME, extended_total])
