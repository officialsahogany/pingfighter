extends SceneTree

# Retained-host projection/publication contract only (including heal 4->6).
# Actual NODE_MODAL visibility under default env, full scene ordering and the
# immediate route is sealed by ember_top_bar_node_modal_over_surface_smoke.gd
# and the production battle_scene_drawer Vulkan QA.
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const RunProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Rest := preload("res://scripts/tower_ascent/tower_ascent_rest_node.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const Atlas := preload("res://scripts/hud/scoreboard_top_mini_digit_atlas_renderer.gd")
const Text := preload("res://scripts/hud/scoreboard_top_mini_text_renderer.gd")
const Normal := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")
const Deuce := preload("res://scripts/hud/scoreboard_top_mini_deuce_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Catalog := preload("res://scripts/resources/gameplay_core_module_catalog.gd")

class Flow:
	extends RefCounted
	var run: Object
	var active := true
	var phase := "NODE_MODAL"
	func is_active() -> bool:
		return active
	func get_phase_name() -> String:
		return phase
	func get_ember_run_state() -> Object:
		return run
	func get_run_id() -> String:
		return run.get_run_id()
	func get_run_state_snapshot() -> Dictionary:
		return run.export_economy()

class Choices:
	extends RefCounted
	var active := false
	func is_reward_pick_active() -> bool:
		return active
	func is_choice_active() -> bool:
		return active

class CurrencySpy:
	extends Hud
	var calls := 0
	var last_context: Dictionary = {}
	func draw_gold_hud(_canvas: CanvasItem, _offset: Vector2, _size: Vector2, context: Dictionary = {}) -> void:
		calls += 1
		last_context = context.duplicate(true)

class GlyphSpy:
	extends RefCounted
	var values: Array[int] = []
	func draw_number(_canvas: CanvasItem, _texture: Texture2D, _rect: Rect2, value: int,
		_body: Color, _glow: Color, _intensity: float, _alpha: float, _quality: float = 1.0,
		_offset: Vector2 = Vector2.ZERO) -> bool:
		# Count the actual production atlas layout, including all body/core passes.
		if not Atlas.new().build_number_layout(_rect, value).draw_rects.is_empty():
			values.append(value)
		return value >= 0

class DrawProbe:
	extends Node2D
	var render: Callable
	func _draw() -> void:
		render.call(self)

var failures: Array[String] = []
var checks := 0


func _init() -> void:
	call_deferred("run")


func run() -> void:
	OS.set_environment("PILLAR_HUD_RETAINED_ENABLE", "1")
	preload("res://scripts/hud/pillar_hud_retained_host.gd")._enabled = null
	var saved_flag := OS.get_environment("TOWER_ASCENT_EMBER_RULES")
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
	Pieces.prewarm()
	check(Loader.load_texture(Paths.TOP_BAR_CHROME_TEXTURE_PATH) != null, "approved c07 available")
	check("ember_run_hud_projection" in Catalog.MODULES, "projection registered")
	var fixture := Fixture.new(4, 3, 7)
	var flow := Flow.new()
	flow.run = fixture.run
	var board := Board.new()
	var hud := CurrencySpy.new()
	var choice := Choices.new()
	fixture.registry.entries.merge({"tower_ascent_flow_owner": flow, "scoreboard_renderer": board,
		"stage1_pillar_ui_renderer": hud, "ember_run_hud_projection": RunProjection.new(),
		"victory_loot_phase_state": choice}, true)
	# Production transition resets battle scores/life. The run remains authoritative.
	fixture.score.reset()
	fixture.ember.reset()
	Presentation.clear(0)
	check(not fixture.score.is_ember_mode() and not fixture.ember.rules_active, "battle reset fixture")
	check(fixture.pillar.BASE_PREWARM_MODULE_KEYS.has("ember_run_hud_projection"), "projection is prewarmed, never lazy-created by draw")
	if "--disable-run-projection" in OS.get_cmdline_user_args():
		fixture.registry.entries.erase("ember_run_hud_projection")
	var canvas := Node2D.new()
	root.add_child(canvas)
	var host := Host.new()
	canvas.add_child(host)
	var mini := Mini.new()
	for spec: Dictionary in [{"size": Vector2(1920, 1080)}, {"size": Vector2(760, 750)},
		{"size": Vector2(1920, 1080), "collision": true}]:
		var size: Vector2 = spec.size
		var layout: Dictionary = Layout.new().build_game_layout(size, 760, 750)
		var context := {"width": 760.0, "height": 750.0}
		if bool(spec.get("collision", false)):
			context["top_left_hud_rects"] = [Chrome.build_layout(layout.game_offset, layout.game_size).left_plaque_rect]
		fixture.pillar.prepare_top_bar_currency(context, fixture.registry, layout.game_offset, layout.game_size)
		mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		var args: Array = host.get("_draw_args")
		var stakes: Dictionary = args[10]
		var row: Dictionary = stakes.get("ember_row", {})
		print("NODE_MODAL_PROJECTION size=%s ember_mode=%s player=%d boss=%d row=%s" % [size, stakes.get("ember_mode", false), args[3], args[4], row])
		check(host.visible and host.is_presentation_visible(), "retained-only fixture accepts run projection")
		check(bool(stakes.get("ember_mode", false)), "run projection must choose c07, not legacy 0|0")
		check(args[3] == fixture.run.get_ember() and int(row.get("player_max", -1)) == fixture.run.get_ember_max(), "live run current/max")
		check(args[4] == -1, "boss window blank sentinel")
		check(int(row.get("boss_max", -1)) == 0 and int(row.get("boss_current", -1)) == 0, "no boss outside battle")
		var chrome: Dictionary = Chrome.build_layout(layout.game_offset, layout.game_size)
		var side: Dictionary = Row.build_side_layout(chrome.board_rect, layout.render_scale, layout.game_offset, layout.game_size, row, "boss")
		check(Row._draw_side(canvas, null, null, side, row, "boss", false) == 0, "right flame row draw=0")
		var before := hud.calls
		fixture.pillar._draw_gold_hud(canvas, context, fixture.registry, layout.game_offset, layout.game_size)
		check(hud.calls == before, "pillar immediate currency draw=0")
		# Let the engine dispatch the real retained child, including currency.
		await process_frame
		await process_frame
		check(hud.calls == before + 1, "host currency draw=1")
		check(hud.last_context.get("gold_hud_amount", -1) == 1234 and hud.last_context.get("tower_muhon_hud_amount", -1) == 56, "live gold/muhon forwarded")
		check(bool(hud.last_context.get("top_bar_currency_inside", false)) == (size.x == 760 or bool(spec.get("collision", false))), "currency plaque/inside/collision route")
		var baseline: int = host.redraw_request_count
		for repeat in range(120):
			mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		check(host.redraw_request_count == baseline, "stationary node publishes no extra draw")
		var rest := Rest.new()
		fixture.run.ember_current = 4
		mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		baseline = host.redraw_request_count
		var receipt: Dictionary = rest.execute_action(Rest.ACTION_REST, "node-modal-heal", "node:rest", fixture.run, {}, null)
		check(bool(receipt.get("accepted", false)) and fixture.run.get_ember() == 6, "production campfire purification heals 4 to 6")
		mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		check(host.redraw_request_count == baseline + 1, "purification reissues exactly one retained publication")
		mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		check(host.redraw_request_count == baseline + 1, "purification settles after one publication")
		print("NODE_MODAL_RETAINED size=%s heal=4->6 redraw_delta=%d host_currency=1 pillar_currency=0" % [size, host.redraw_request_count - baseline])
		choice.active = true
		mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		check(host.visible, "reward selection now retains band")
		fixture.registry.entries.erase("victory_loot_phase_state")
		fixture.registry.entries.runtime_perk_state = choice
		mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		check(not host.visible, "perk selection still hidden")
		choice.active = false
		fixture.registry.entries.erase("runtime_perk_state")
		fixture.registry.entries.victory_loot_phase_state = choice
		flow.phase = "MAP"
		check(RunProjection.cached_projection(fixture.registry) != null, "active run survives noncombat phase")
		flow.phase = "NODE_MODAL"
		flow.active = false
		mini.draw(canvas, context, fixture.registry, {}, layout.game_offset, layout.game_size, 0.0)
		check(host.get("_draw_args")[3] == 0 and host.get("_draw_args")[4] == 0, "inactive tower keeps legacy scores")
		flow.active = true
		OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
		check(RunProjection.cached_projection(fixture.registry) == null, "Ember OFF has no run projection")
		OS.set_environment("TOWER_ASCENT_EMBER_RULES", "1")
		fixture.run.ember_current = 4
	await verify_blank_digits()
	canvas.free()
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", saved_flag)
	if failures.is_empty():
		print("NODE_MODAL_SEALS run=PASS blank_glyphs=0 right_row_draw=0 heal_redraw=1 currency_host=1 currency_pillar=0 perks=HIDDEN rewards=VISIBLE campaign=UNCHANGED")
		print("ember_top_bar_node_modal_smoke: ok checks=%d" % checks)
		quit(0)
	else:
		for message: String in failures:
			push_error(message)
		print("ember_top_bar_node_modal_smoke: FAILED checks=%d failures=%d" % [checks, failures.size()])
		quit(1)


func verify_blank_digits() -> void:
	var atlas := Atlas.new()
	var panel := Rect2(20, 20, 60, 40)
	check(atlas.build_number_layout(panel, -1).draw_rects.is_empty(), "blank atlas glyph count=0")
	check(atlas.build_number_layout(panel, 0).draw_rects.size() == 1, "real zero still draws one glyph")
	check(Text.new().get_segment_number_size(-1, 32) == Vector2.ZERO, "blank fallback occupies no glyphs")
	for renderer: Object in [Normal.new(), Deuce.new()]:
		var spy := GlyphSpy.new()
		renderer.atlas_renderer = spy
		var probe := DrawProbe.new()
		probe.render = func(item: Node2D) -> void:
			spy.values.clear()
			renderer.draw(item, panel, 1.0, 0.0, 0.0, 4, -1, 1.0, {}, {
				"frame": Pieces.get_texture(Pieces.PIECE_FLAME), "glow": Pieces.get_texture(Pieces.PIECE_FLAME), "digits": Pieces.get_texture(Pieces.PIECE_FLAME)})
		root.add_child(probe)
		await process_frame
		await process_frame
		check(spy.values == [4], "normal/deuce atlas forwards only player glyphs")
		probe.free()


func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
