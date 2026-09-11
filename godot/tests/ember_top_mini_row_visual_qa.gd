extends SceneTree

# 실제 scene drawer -> retained host -> top-mini renderer의 Vulkan 픽셀 영수증.
# 배경/패들 위치는 QA 기준물이며 전투 시뮬레이션은 실행하지 않는다.
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const Mini := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const Host := preload("res://scripts/hud/scoreboard_top_mini_retained_host.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Presentation := preload("res://scripts/hud/ember_round_presentation.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Gauge := preload("res://scripts/hud/pillar_gauge_orb_renderer.gd")
const Dash := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const OrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const StageBackground := preload("res://scripts/stages/stage1/stage1_pillar_background.gd")

class RoundStub:
	extends RefCounted
	var waiting := false
	func is_waiting_for_serve() -> bool:
		return waiting

class MutedMini:
	extends Mini
	func _build_stakes(score: Object, ember: Object = null) -> Dictionary:
		var stakes: Dictionary = super._build_stakes(score, ember)
		stakes.erase("ember_row")
		return stakes

class QaCanvas:
	extends Node2D
	var fixture: Object
	var board := Board.new()
	var mini: Object = Mini.new()
	var layout: Dictionary
	var view_size: Vector2
	var round_state := RoundStub.new()
	var gauge := Gauge.new()
	var dash := Dash.new()
	var orb_drawer := OrbDrawer.new()
	var banner_draws := 0
	var show_currency := false
	var hud := Hud.new()
	var stage_background: Object = null
	var show_hud := true
	var currency_context: Dictionary = {}
	func _draw() -> void:
		var offset: Vector2 = layout.game_offset
		var size: Vector2 = layout.game_size
		var sf: float = layout.render_scale
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.07, 0.075, 0.085))
		if stage_background != null:
			stage_background.draw(self, view_size, offset, size, 760.0, null, 0.5)
		draw_rect(Rect2(offset, size), Color(0.045, 0.055, 0.067))
		draw_line(offset + Vector2(0, size.y * 0.5), offset + Vector2(size.x, size.y * 0.5), Color(0.35, 0.4, 0.45, 0.2))
		draw_rect(Rect2(offset + Vector2(size.x * 0.5 - 60 * sf, 32 * sf), Vector2(120, 18) * sf), Color(0.62, 0.22, 0.19))
		draw_rect(Rect2(offset + Vector2(size.x * 0.5 - 60 * sf, size.y - 48 * sf), Vector2(120, 18) * sf), Color(0.21, 0.49, 0.67))
		var radius: float = 40.0 * sf
		gauge.draw(self, offset + Vector2(65, 660) * sf, radius, 1.0, sf,
			{"pillar_drawer": orb_drawer, "gauge_value": 300.0, "gauge_max": 500.0, "pillar_hud_static_lod": true})
		dash.draw(self, offset + Vector2(695, 660) * sf, radius, 1.0, sf,
			{"pillar_drawer": orb_drawer, "tokens": 2, "max_tokens": 3, "pillar_hud_static_lod": true})
		draw_set_transform(offset, 0.0, Vector2.ONE * sf)
		banner_draws = Presentation.draw_overlay(self, 760.0, 750.0, {},
			{"ember_run_life_state": fixture.ember, "round_state": round_state})
		draw_set_transform(Vector2.ZERO)
		if not show_hud:
			return
		currency_context = {"width": 760.0, "height": 750.0}
		if show_currency:
			fixture.pillar.prepare_top_bar_currency(currency_context, fixture.registry, offset, size)
		mini.draw(self, currency_context, fixture.registry, {}, offset, size, 0.0)
		if show_currency:
			fixture.pillar._draw_gold_hud(self, {"height": 750.0}, fixture.registry, offset, size)


func _init() -> void:
	Engine.max_fps = 90
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		push_error("Windowed Vulkan is required")
		quit(1)
		return
	var size := Vector2(root.size)
	root.content_scale_size = Vector2i(size)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	Cache.prewarm()
	Presentation.prewarm_banner_chrome()
	for path: String in [Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH,
		Paths.TOP_BAR_CHROME_TEXTURE_PATH]:
		if Loader.load_imported_texture(path) == null:
			push_error("Required mini-board texture missing: " + path)
			quit(1)
			return
	var output: String = OS.get_environment("EMBER_HUD_QA_OUTPUT")
	if output.is_empty():
		output = ProjectSettings.globalize_path("res://../docs/qa_evidence/ember_top_hud_consolidation_20260911/after/captures")
	DirAccess.make_dir_recursive_absolute(output)
	var baseline: Image = null
	var fallback_baseline: Image = null
	var chrome_texture: Texture2D = Chrome.texture()
	var stage_background := StageBackground.new()
	stage_background.prewarm_assets(size, Layout.new().build_game_layout(size, 760.0, 750.0).game_offset, Layout.new().build_game_layout(size, 760.0, 750.0).game_size)
	if stage_background.hanji_texture == null:
		push_error("Actual Dalji pillar background is required")
		quit(1)
		return
	var captured := 0
	var measurements: Dictionary = {}
	for case_name: String in ["row_off", "static_7_7", "static_repeat", "partial_4_7", "intro", "deduction", "zero_hold", "zero_settled", "compressed_12", "compressed_8", "last_banner", "thin_margin", "hidden_margin", "currency", "stage_off", "stage_currency", "fallback_reference", "fallback_missing"]:
		Loader._texture_cache[Paths.TOP_BAR_CHROME_TEXTURE_PATH] = chrome_texture
		if case_name.begins_with("fallback_"):
			Loader._texture_cache.erase(Paths.TOP_BAR_CHROME_TEXTURE_PATH)
		var fixture := Fixture.new(7, 7, 7)
		fixture.ember.battle_started_msec = 0
		fixture.ember.last_event = {}
		var canvas := QaCanvas.new()
		canvas.fixture = fixture
		canvas.show_currency = case_name in ["currency", "stage_currency", "fallback_reference", "fallback_missing"]
		if case_name.begins_with("stage_"):
			canvas.stage_background = stage_background
			canvas.show_hud = case_name != "stage_off"
		if case_name == "fallback_reference":
			var old_script: Script = load("res://.godot/ember_b_baseline/scoreboard_top_mini_renderer.gd")
			canvas.board.top_mini_renderer = old_script.new()
		fixture.registry.entries.stage1_pillar_ui_renderer = canvas.hud
		canvas.layout = Layout.new().build_game_layout(size, 760.0, 750.0)
		canvas.view_size = size
		if case_name == "row_off":
			canvas.mini = MutedMini.new()
		if case_name in ["compressed_12", "compressed_8"]:
			fixture.ember.player_max = 12
			fixture.ember.player_current = 12 if case_name == "compressed_12" else 8
			fixture.ember.boss_max = 12
			fixture.ember.boss_current = 12
		if case_name == "partial_4_7":
			fixture.ember.player_current = 4
		if case_name in ["zero_hold", "zero_settled"]:
			fixture.ember.player_current = 0
		if case_name == "last_banner":
			fixture.ember.player_current = 1
			fixture.ember.boss_current = 1
			fixture.ember.last_ember_both = true
			canvas.round_state.waiting = true
		if case_name in ["thin_margin", "hidden_margin"]:
			var offset: Vector2 = canvas.layout.game_offset
			offset.y = 21.0 if case_name == "thin_margin" else 19.0
			canvas.layout.game_offset = offset
		var sf: float = canvas.layout.render_scale
		canvas.gauge.prewarm_caches(40.0 * sf)
		canvas.dash.prewarm_caches(40.0 * sf, {"max_tokens": 3, "pillar_hud_static_lod": true})
		fixture.registry.entries.scoreboard_renderer = canvas.board
		fixture.registry.entries.round_flow_state = canvas.round_state
		Presentation.clear(0)
		var now: int = Time.get_ticks_msec()
		if case_name == "last_banner":
			Presentation.update_presentation({"ember_run_life_state": fixture.ember,
				"round_state": canvas.round_state}, now - 400)
		if case_name == "intro":
			canvas.round_state.waiting = true
			fixture.ember.battle_started_msec = now - 45
		elif case_name in ["deduction", "zero_hold"]:
			canvas.round_state.waiting = case_name == "deduction"
			fixture.ember.player_current = 6 if case_name == "deduction" else 0
			fixture.ember.last_event = {"side": "player", "from": 7 if case_name == "deduction" else 1,
				"to": fixture.ember.player_current, "msec": now - (330 if case_name == "deduction" else 640), "kind": "round"}
		root.add_child(canvas)
		var host := Host.new()
		canvas.add_child(host)
		for frame in range(3):
			canvas.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		var path: String = output.path_join("%s_%dx%d.png" % [case_name, int(size.x), int(size.y)])
		if img.get_size() != Vector2i(size) or img.save_png(path) != OK:
			push_error("Capture size/save failed")
			quit(1)
			return
		var row_draws: int = canvas.board.top_mini_renderer.last_ember_row_draw_count
		var should_show: bool = case_name not in ["row_off", "hidden_margin", "stage_off"]
		if (row_draws > 0) != should_show or row_draws > 40:
			push_error("Unexpected row receipt for " + case_name)
			quit(1)
			return
		if case_name == "last_banner" and canvas.banner_draws <= 0:
			push_error("Banner and row must be visible together")
			quit(1)
			return
		if case_name == "row_off":
			baseline = img
		elif case_name == "static_7_7":
			if baseline.get_data() == img.get_data():
				push_error("Vacuous pixels: enabled row equals disabled control")
				quit(1)
				return
			baseline = img
		if case_name == "fallback_reference":
			fallback_baseline = img
		elif case_name == "fallback_missing":
			if fallback_baseline.get_data() != img.get_data():
				push_error("FALLBACK_TEXTURE pixels differ from exact pre-B renderer")
				quit(1)
				return
			print("EMBER_CHROME_FALLBACK_PIXELS identical_to_pre_B=true resolution=%s" % str(size))
		elif case_name == "static_repeat":
			if baseline.get_data() != img.get_data():
				push_error("Stationary row pixels changed between identical captures")
				quit(1)
				return
		var payload: Dictionary = Presentation.get_row_payload(fixture.ember)
		measurements[case_name] = _measurement_regions(canvas.layout, payload)
		measurements[case_name]["currency_context"] = str(canvas.currency_context)
		print("EMBER_TOP_CAPTURE case=%s size=%s draw=%d banner=%d redraw=%d envelope=%s path=%s" %
			[case_name, img.get_size(), row_draws, canvas.banner_draws, host.redraw_request_count, payload.get("envelope", {}), path])
		canvas.free()
		await process_frame
		captured += 1
	var metadata := FileAccess.open(output.path_join("regions_%dx%d.json" % [int(size.x), int(size.y)]), FileAccess.WRITE)
	metadata.store_string(JSON.stringify(measurements, "\t") + "\n")
	metadata.close()
	print("ember_top_mini_row_visual_qa: ok captures=%d resolution=%dx%d" % [captured, int(size.x), int(size.y)])
	call_deferred("_finish")


func _finish() -> void:
	# Release _run's local resource graph before asking the engine to quit.
	Presentation.clear(0)
	for frame in range(3):
		await process_frame
	quit(0)


func _measurement_regions(game: Dictionary, payload: Dictionary) -> Dictionary:
	var offset: Vector2 = game.game_offset
	var size: Vector2 = game.game_size
	var scale: float = size.x / 760.0
	var height: float = minf(maxf(30.0, floorf(41.0 * scale)), offset.y * 0.86)
	var box := Rect2(offset.x + (size.x - height * 3.585) * 0.5, maxf(2.0, (offset.y - height) * 0.5), height * 3.585, height)
	var chrome: Dictionary = Chrome.build_layout(offset, size) if Chrome.texture() != null else {}
	if not chrome.is_empty():
		box = chrome.board_rect
		payload = payload.duplicate()
		payload["top_bar_layout"] = chrome
	var result: Dictionary = {"board": [box.position.x, box.position.y, box.end.x, box.end.y]}
	if not chrome.is_empty():
		result["windows"] = [_rect_array(chrome.windows[0]), _rect_array(chrome.windows[1])]
		result["currency_well"] = _rect_array(chrome.currency_rect)
		result["groove_center_y"] = chrome.groove_center_y
		result["groove_height"] = chrome.groove_height
		result["plaque_count"] = chrome.plaque_count
	for side: String in ["player", "boss"]:
		var layout: Dictionary = Row.build_side_layout(box, scale, offset, size, payload, side)
		var cells: Array = []
		for slot in range(int(layout.slots)):
			var center: Vector2 = layout.anchor + Vector2(float(layout.direction) * (slot + 0.5) * float(layout.pitch), 0)
			cells.append([center.x - float(layout.pitch) * 0.42, center.y - float(layout.height) * 0.72,
				center.x + float(layout.pitch) * 0.42, center.y + float(layout.height) * 0.75])
		result[side] = {"cells": cells, "current": int(layout.current), "maximum": int(layout.maximum),
			"slots": int(layout.slots), "icon_slots": int(layout.icon_slots)}
	return result


func _rect_array(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.end.x, rect.end.y]
