extends SceneTree

const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Normal := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")
const Deuce := preload("res://scripts/hud/scoreboard_top_mini_deuce_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const FlameCache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const PillarLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Mini := preload("res://scripts/hud/scoreboard_top_mini_renderer.gd")

var checks := 0
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var resources := Resources.new()
	check(Chrome.texture() == null, "cold cache starts empty")
	var specs: Array = resources._get_core_texture_specs()
	var chrome_step := -1
	for index in range(specs.size()):
		if specs[index].get("path", "") == Paths.TOP_BAR_CHROME_TEXTURE_PATH:
			chrome_step = index
			check(bool(specs[index].get("prefer_imported", false)), "core prewarm prefers VRAM import")
	check(chrome_step >= 0, "production core prewarm owns c07")
	if chrome_step >= 0:
		for frame in range(300):
			if resources._prewarm_core_texture_step(chrome_step):
				break
			await process_frame
	check(Chrome.texture() != null, "production cold prewarm publishes c07 cache")
	var hud := Hud.new()
	var fixture := Fixture.new(7, 7, 7)
	fixture.registry.entries.stage1_pillar_ui_renderer = hud
	for size: Vector2 in [Vector2(1920, 1080), Vector2(760, 750), Vector2(2560, 1440)]:
		var game: Dictionary = Layout.new().build_game_layout(size, 760, 750)
		var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size)
		var box: Rect2 = chrome.board_rect
		check(absf(box.size.x / box.size.y - 476.0 / 142.0) < 0.0001, "board aspect source-preserving " + str(size))
		var region: Dictionary = chrome.regions[2]
		var source: Rect2 = region.source
		var target: Rect2 = region.rect
		var draw_scale: Vector2 = target.size / source.size
		check(absf(draw_scale.x - draw_scale.y) < 0.0001, "actual board draw region preserves aspect")
		var mapped_body := Rect2(target.position + (Chrome.BOARD_SOURCE.position - source.position) * draw_scale, Chrome.BOARD_SOURCE.size * draw_scale)
		check(mapped_body.is_equal_approx(box), "actual drawn body matches number/socket anchor authority")
		check(chrome.regions.size() <= 7, "chrome draw budget")
		check(int(chrome.plaque_count) == (0 if size.x == 760 else 2), "plaque 46/478 gate " + str(size))
		for renderer: Object in [Normal.new(), Deuce.new()]:
			var digits: Dictionary = renderer._get_score_layout(box, 1.0, chrome.windows)
			check((chrome.windows[0] as Rect2).encloses(digits.player_rect), "player digit window")
			check((chrome.windows[1] as Rect2).encloses(digits.boss_rect), "boss digit window")
		for maximum: int in [7, 12]:
			var payload := {"player_max": maximum, "player_current": maximum - 3, "boss_max": maximum, "boss_current": maximum, "top_bar_layout": chrome}
			for side: String in ["player", "boss"]:
				var row: Dictionary = Row.build_side_layout(box, game.render_scale, game.game_offset, game.game_size, payload, side)
				check(bool(row.hide_rail), "old rail suppressed")
				check(absf(row.socket_center_y + row.height * Row.SOCKET_BOTTOM - (float(chrome.groove_center_y) + float(chrome.groove_height) * 0.44)) < 0.001, "socket bottom inset")
				var geometry: Dictionary = Row.build_dish_geometry(row)
				var fallback: Dictionary = row.duplicate()
				fallback.hide_rail = false
				check(geometry.points.size() < Row.build_dish_geometry(fallback).points.size(), "only plates/caps removed")
				for point: Vector2 in geometry.points:
					check(absf(point.y - float(chrome.groove_center_y)) <= float(chrome.groove_height) * 0.5, "dish inside groove")
		var context := {"width": 760.0, "height": 750.0}
		fixture.pillar.prepare_top_bar_currency(context, fixture.registry, game.game_offset, game.game_size)
		if size.x == 760:
			check(not context.has("top_bar_currency_rect"), "FALLBACK_SPACE plaques=0 currency=inside")
			var fallback: Dictionary = hud.build_currency_hud_layout(game.game_offset, game.game_size, fixture.hud_context())
			check(fallback.gold_rect.position.x > game.game_offset.x, "inside fallback gold")
		else:
			check(context.has("top_bar_currency_rect"), "currency anchor supplied by production owner")
			var currency: Dictionary = context.top_bar_currency_context
			currency.gold_hud_amount = 99999
			currency.tower_muhon_hud_amount = 99999
			var pair: Dictionary = hud.build_currency_hud_layout(game.game_offset, game.game_size, currency)
			check((chrome.currency_rect as Rect2).encloses(pair.gold_rect) and (chrome.currency_rect as Rect2).encloses(pair.muhon_rect), "currency inside plaque")
			check(pair.gold_rect.end.x < chrome.currency_divider_x and pair.muhon_rect.position.x > chrome.currency_divider_x, "divider respected")
			check(Hud.GOLD_HUD_COIN_SIZE * pair.content_scale <= chrome.currency_rect.size.y * 0.55 + 0.001, "currency icon height cap")
	check(Chrome.build_layout(Vector2(478, 19), Vector2(964, 952)).is_empty(), "FALLBACK_MARGIN top_bar=none")
	check(Chrome.build_layout(Vector2(46, 45), Vector2(668, 660)).plaque_count == 0, "explicit offset.x=46 plaques=0")
	check(Chrome.build_layout(Vector2(478, 64), Vector2(964, 952)).plaque_count == 2, "explicit offset.x=478 plaques=2")
	var old: Texture2D = Chrome.texture()
	Loader._texture_cache.erase(Paths.TOP_BAR_CHROME_TEXTURE_PATH)
	var absent_context := {}
	fixture.pillar.prepare_top_bar_currency(absent_context, fixture.registry, Vector2(478, 64), Vector2(964, 952))
	check(Chrome.texture() == null and not absent_context.has("top_bar_currency_rect"), "FALLBACK_TEXTURE legacy route")
	Loader._texture_cache[Paths.TOP_BAR_CHROME_TEXTURE_PATH] = old
	_verify_retention()
	_verify_rev1(hud, fixture)
	_verify_painted_clouds()
	_verify_shared_strip_mapping()
	if failures.is_empty():
		print("EMBER_CHROME_SEALS fallback_texture=PASS fallback_space=PASS fallback_margin=PASS aspect=PASS plaques=PASS retained=PASS")
		print("ember_top_bar_chrome_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		print("ember_top_bar_chrome_smoke: FAILED checks=%d failures=%d" % [checks, failures.size()])
		quit(1)


func _verify_retention() -> void:
	var board := Board.new()
	var host := Host.new()
	var stakes := {"ember_mode": true, "top_bar_currency_context": {"gold_hud_amount": 1, "tower_muhon_hud_amount": 2, "tower_muhon_hud_visible": true}}
	var args: Array = [Vector2(478, 64), Vector2(964, 952), 760.0, 7, 7, false, 0.0, 0.35, 0.0, 1.0, stakes]
	for index in range(121):
		host.update_state(board.top_mini_renderer, args, _key(board, stakes), false)
	check(host.redraw_request_count == 1, "121 stationary updates = one initial command publication")
	for key: String in ["gold_hud_amount", "tower_muhon_hud_amount"]:
		stakes.top_bar_currency_context[key] += 1
		var before: int = host.redraw_request_count
		host.update_state(board.top_mini_renderer, args, _key(board, stakes), false)
		check(host.redraw_request_count == before + 1, key + " invalidates retained key")
	var before_key: Array = _key(board, stakes)
	var old: Texture2D = Chrome.texture()
	Loader._texture_cache.erase(Paths.TOP_BAR_CHROME_TEXTURE_PATH)
	check(_key(board, stakes) != before_key, "chrome readiness invalidates independent of legacy readiness")
	Loader._texture_cache[Paths.TOP_BAR_CHROME_TEXTURE_PATH] = old
	check(host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "screen host interpolation off")
	print("EMBER_CHROME_RETAINED calls=121 initial_redraw=1 static_reissue=0 currency_updates=2 args=%d" % args.size())
	host.free()


func _key(board: Object, stakes: Dictionary) -> Array:
	return board._build_top_mini_state_key(Vector2(478, 64), Vector2(964, 952), 760.0, 7, 7, false, 1.0, stakes, 0.0, true)


func _verify_rev1(hud: Object, fixture: Object) -> void:
	for size: Vector2 in [Vector2(1920, 1080), Vector2(2560, 1440), Vector2(3440, 1440)]:
		var game: Dictionary = Layout.new().build_game_layout(size, 760, 750)
		var context := {"width": 760.0, "height": 750.0}
		fixture.pillar.prepare_top_bar_currency(context, fixture.registry, game.game_offset, game.game_size)
		var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size, 760.0, context.top_bar_hud_rects)
		var orb: Rect2 = PillarLayout.new().build_layout(game.game_offset, game.game_size, context).boss_dash_rect
		check(context.top_bar_hud_rects.right[0] == orb, "R2 production owner forwards exact boss rect")
		var before: float = (chrome.right_plaque_rect as Rect2).intersection(orb).get_area()
		var after: float = before if chrome.right_plaque_visible else 0.0
		check(before > 0.0, "R2 fixture reproduces old overlap " + str(size))
		check(after == 0.0, "R2 visible boss overlap must be zero " + str(size))
		check(chrome.regions.size() == 6 and chrome.left_plaque_visible and chrome.right_cap_visible, "R2 right-only suppression keeps left plaque, rail, and closes the right end with joint + tip")
		check(not chrome.left_cap_visible, "V3 no left cap while the left plaque is visible")
		check(absf(chrome.right_cap_rect.end.x - (game.game_offset.x + game.game_size.x)) < 0.01, "V3 right end cap ends exactly at the playfield edge " + str(size))
		check(not chrome.right_cap_rect.intersects(orb), "V3 right end cap never touches the boss orb " + str(size))
		for maximum: int in [7, 12]:
			var payload := {"player_max": maximum, "player_current": maximum, "top_bar_layout": chrome}
			var row: Dictionary = Row.build_side_layout(chrome.board_rect, game.render_scale, game.game_offset, game.game_size, payload, "player")
			var quad_height: float = row.height / FlameCache.FLAME_BODY_HEIGHT_RATIO
			var top: float = row.anchor.y - quad_height * 0.5
			var bottom: float = row.anchor.y + quad_height * 0.5
			var groove_top: float = chrome.groove_center_y - chrome.groove_height * 0.5
			var groove_bottom: float = chrome.groove_center_y + chrome.groove_height * 0.5
			check(top >= groove_top + chrome.groove_height * 0.04 - 0.001, "R1 quad top inside groove " + str(size))
			check(bottom <= groove_bottom, "R1 quad bottom inside groove")
			# 불꽃 쿼드 밑변은 접시 위 끝(SOCKET_TOP)보다 FLAME_FOOT_OVERLAP 만큼 내려와 접시 안에 앉는다.
			check(absf(bottom - (row.socket_center_y + row.height * (Row.SOCKET_TOP + Row.FLAME_FOOT_OVERLAP))) < 0.001, "R1 quad foot sits inside the dish")
			check(bottom > row.socket_center_y + row.height * Row.SOCKET_TOP and bottom < row.socket_center_y + row.height * Row.SOCKET_BOTTOM, "R1 quad foot stays inside the dish span")
			var old_height: float = chrome.board_rect.size.y * 0.62
			var old_top: float = chrome.groove_center_y - old_height * 0.4 - old_height / FlameCache.FLAME_BODY_HEIGHT_RATIO * 0.5
			print("EMBER_REV1_FLAME size=%s max=%d groove=[%.4f,%.4f] before_top=%.4f after=[%.4f,%.4f]" % [size, maximum, groove_top, groove_bottom, old_top, top, bottom])
			# V2: 첫 불꽃 쿼드는 판 몸체 밖 고리 장식(소스 50px = flame_inset - 12px)과 겹치지 않는다.
			var quad_half_w: float = quad_height * Row.QUAD_ASPECT * 0.5 * (1.0 + Row.SLOT_SCALE_JITTER)
			var first_inner_edge: float = row.anchor.x - float(row.direction) * 0.0 + float(row.direction) * (0.5 * float(row.pitch)) - float(row.direction) * quad_half_w
			var ring_edge: float = chrome.board_rect.position.x - 50.0 * float(chrome.scale)
			check(first_inner_edge <= ring_edge - 4.0 * float(chrome.scale), "V2 first player flame clears the ring ornament by >=4px(src) " + str(size))
			check(float(chrome.flame_inset) > chrome.board_rect.size.y * 0.24, "V2 flame_inset exceeds the legacy 0.24H gap")
		# Exact touching and 8px-only overlap must also reject the left plaque.
		context.top_left_hud_rects = [Rect2(chrome.left_plaque_rect.end + Vector2(3, -10), Vector2(5, 5))]
		fixture.pillar.prepare_top_bar_currency(context, fixture.registry, game.game_offset, game.game_size)
		check(not context.has("top_bar_currency_rect") and context.top_bar_currency_inside, "R2 left collision selects inside currency")
		var fallback: Dictionary = fixture.hud_context()
		fallback.top_bar_currency_inside = context.top_bar_currency_inside
		check(hud.build_currency_hud_layout(game.game_offset, game.game_size, fallback).gold_rect.position.x > game.game_offset.x, "R2 inside fallback reaches currency renderer")
	var board := Board.new()
	var stakes := {"ember_mode": true, "top_bar_hud_rects": {"left": [], "right": []}}
	var base_key: Array = _key(board, stakes)
	var plaque: Dictionary = Chrome.build_layout(Vector2(478, 64), Vector2(964, 952))
	stakes.top_bar_hud_rects.left = [plaque.left_plaque_rect]
	var left_key: Array = _key(board, stakes)
	stakes.top_bar_hud_rects.left = []
	stakes.top_bar_hud_rects.right = [plaque.right_plaque_rect]
	var right_key: Array = _key(board, stakes)
	check(base_key != left_key and base_key != right_key and left_key != right_key, "R2 independent left/right retained keys")
	if failures.is_empty():
		print("EMBER_REV1_SEALS flame_containment=PASS boss_overlap=PASS left_inside=PASS independent_keys=PASS")


func _verify_painted_clouds() -> void:
	check(Chrome.texture() is CompressedTexture2D, "painted strip uses the imported core prewarm")
	var image := Image.load_from_file(ProjectSettings.globalize_path(Paths.TOP_BAR_CHROME_TEXTURE_PATH))
	check(image != null and image.get_size() == Vector2i(1920, 819), "painted source retains measured dimensions")
	check(image.get_pixel(0, 0).a == 0.0 and image.get_pixel(550, 405).g > image.get_pixel(550, 405).r * 2.0, "transparent exterior and painted teal interior")
	for view: Vector2 in [Vector2(1334, 750), Vector2(1920, 1080), Vector2(1600, 1000), Vector2(2560, 1080)]:
		var game: Dictionary = Layout.new().build_game_layout(view, 1334, 750)
		var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size, 1334)
		for region: Dictionary in chrome.regions:
			check(Rect2(Vector2.ZERO, Chrome.ART_SIZE).encloses(region.art_source), "painted slices stay within the source")
		var board_region: Dictionary = chrome.regions[2]
		var mapped_scale: Vector2 = board_region.rect.size / Chrome.ART_BOARD.size
		var digit_layout: Dictionary = Normal.new()._get_score_layout(chrome.board_rect, 1.0, chrome.windows)
		var index := 0
		for well: Rect2 in [Rect2(797, 373, 148, 73), Rect2(977, 373, 149, 73)]:
			var painted_well := Rect2(board_region.rect.position + (well.position - Chrome.ART_BOARD.position) * mapped_scale, well.size * mapped_scale)
			check(painted_well.encloses(digit_layout.player_rect if index == 0 else digit_layout.boss_rect), "live digits fit inside painted apertures")
			index += 1
		for maximum: int in [0, 3, 7, 12]:
			var row := {"rules_active": true, "player_max": maximum, "boss_max": maximum}
			var protected := Mini.build_cloud_protected_rects(chrome, {"ember_row": row}, game.render_scale, game.game_offset, game.game_size)
			var clouds := Chrome.build_cloud_regions(chrome, protected)
			check(not clouds.is_empty(), "empty rail space receives painted clouds")
			for rect: Rect2 in clouds:
				check(Rect2(0, 0, view.x, chrome.board_rect.size.y).encloses(rect), "painted clouds stay within the top band")
				for blocked: Rect2 in protected:
					check(not blocked.has_area() or not blocked.intersects(rect), "cloud never overlaps a live flame or hint")
			check(Chrome.build_cloud_regions(chrome, protected) == clouds, "unchanged protected geometry reuses cloud placement")
		check(Chrome.build_cloud_regions(chrome, [Rect2(0, 0, view.x, 100)]).is_empty(), "fully occupied rail suppresses motifs")
	_verify_cloud_retention()


func _verify_cloud_retention() -> void:
	var board := Board.new()
	var host := Host.new()
	var stakes := {"ember_mode": true, "ember_row": {"rules_active": true, "player_current": 7, "boss_current": 3, "player_max": 7, "boss_max": 3}}
	var args: Array = [Vector2.ZERO, Vector2(1334, 750), 1334.0, 7, 3, false, 0.0, 0.35, 0.0, 1.0, stakes]
	var key := board._build_top_mini_state_key(Vector2.ZERO, Vector2(1334, 750), 1334, 7, 3, false, 1.0, stakes, 0.0, true)
	host.update_state(board.top_mini_renderer, args, key, false)
	var before: int = host.part_layers[0].command_build_count
	stakes.ember_row.player_current = 6
	key = board._build_top_mini_state_key(Vector2.ZERO, Vector2(1334, 750), 1334, 6, 3, false, 1.0, stakes, 0.0, true)
	host.update_state(board.top_mini_renderer, args, key, false)
	check(host.part_layers[0].command_build_count == before, "life loss keeps static painted chrome retained")
	for maximum: int in [12, 7]:
		stakes.ember_row.player_max = maximum
		key = board._build_top_mini_state_key(Vector2.ZERO, Vector2(1334, 750), 1334, 6, 3, false, 1.0, stakes, 0.0, true)
		host.update_state(board.top_mini_renderer, args, key, false)
		before += 1
		check(host.part_layers[0].command_build_count == before, "capacity changes reflow painted clouds in both directions")
	host.free()


# The board's flower-side rail stubs, the plaques and the stretched rail columns are cut from
# one painted strip. A slice with its own vertical mapping steps the gold rules at its join
# (2026-09-28: rails/plaques drawn 5 art px off the board read as a cut seam beside the flowers).
func _verify_shared_strip_mapping() -> void:
	var cover := [Rect2(-100000, -100000, 200000, 200000)]
	var legs := 0
	for view: Vector2 in [Vector2(1334, 750), Vector2(1920, 1080), Vector2(1600, 1000), Vector2(2560, 1080)]:
		var game: Dictionary = Layout.new().build_game_layout(view, 1334, 750)
		for hud_rects: Dictionary in [{}, {"left": cover, "right": cover}]:
			var chrome: Dictionary = Chrome.build_layout(game.game_offset, game.game_size, 1334, hud_rects)
			check(bool(chrome.left_cap_visible) != hud_rects.is_empty() and bool(chrome.right_cap_visible) != hud_rects.is_empty(), "strip mapping legs reach both plaques and end caps")
			for region: Dictionary in chrome.regions:
				check(_strip_step(region, chrome.regions[2]) < 0.01, "painted slice shares the board mapping %s" % region.art_source)
			legs += 1
	var legacy: Dictionary = Chrome.build_layout(Vector2(46, 45), Vector2(668, 660))
	check(int(legacy.plaque_count) == 0 and bool(legacy.left_cap_visible), "760 strip mapping leg draws end caps")
	for region: Dictionary in legacy.regions:
		check(_strip_step(region, legacy.regions[2]) < 0.01, "760 end-cap slice shares the board mapping %s" % region.art_source)
	var wide_game: Dictionary = Layout.new().build_game_layout(Vector2(1920, 1080), 1334, 750)
	var wide: Dictionary = Chrome.build_layout(wide_game.game_offset, wide_game.game_size, 1334)
	var stepped_rail := {"art_source": Rect2(520, 360, 1, 107), "rect": wide.regions[0].rect}
	var stepped_plaque := {"art_source": Rect2(4, 347, 500, 122), "rect": wide.left_plaque_rect}
	check(_strip_step(stepped_rail, wide.regions[2]) > 4.0 and _strip_step(stepped_plaque, wide.regions[2]) > 4.0, "strip mapping seal rejects the stepped 9/17 rail and plaque origins")
	print("EMBER_STRIP_MAPPING legs=%d legacy_regions=%d stepped_rejected=true" % [legs, legacy.regions.size()])


# Largest vertical disagreement (art px) between a slice's own mapping and the board's at the
# slice's top and bottom edges. Both mappings are linear in y, so two edges decide the span.
func _strip_step(region: Dictionary, board: Dictionary) -> float:
	var rect: Rect2 = region.rect
	var step := 0.0
	for y: float in [rect.position.y, rect.end.y]:
		step = maxf(step, absf(_art_y(region, y) - _art_y(board, y)))
	return step


func _art_y(region: Dictionary, y: float) -> float:
	var art: Rect2 = region.art_source
	var rect: Rect2 = region.rect
	return art.position.y + (y - rect.position.y) * art.size.y / rect.size.y


func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)
