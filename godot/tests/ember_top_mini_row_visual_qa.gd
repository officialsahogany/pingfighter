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
const MapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const InfoHint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")
const Row := preload("res://scripts/hud/ember_top_mini_row_renderer.gd")
const Tooltip := preload("res://scripts/hud/ember_top_bar_currency_tooltip.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Gauge := preload("res://scripts/hud/pillar_gauge_orb_renderer.gd")
const Dash := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const OrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const Chrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const StageBackground := preload("res://scripts/stages/stage1/stage1_pillar_background.gd")
const StatusContext := preload("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")
const SkillOrbs := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const SkillCards := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const SkillCooldown := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const PLAYER_QA_ICON_PATHS := ["res://assets/sprites/skills/viper_shadow_step_skill_orb.png",
	"res://assets/sprites/skills/viper_blade_rush_skill_orb.png", "res://assets/sprites/skills/viper_marshal_kick_skill_orb.png"]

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
	var opaque_playfield_after_hud := false
	var overlay_enabled := true
	var currency_context: Dictionary = {}
	var rev1 := false
	var skills := SkillOrbs.new()
	var skill_cards := SkillCards.new()
	var skill_cooldown := SkillCooldown.new()
	var skill_card_context: Dictionary = {}
	var boss_context: Dictionary = {}
	var hud_rects: Dictionary = {}
	var player_top_skill_rects: Array[Rect2] = []
	var player_top_skill_icons: Array[Texture2D] = []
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
		if rev1:
			var pillar: Dictionary = hud.layout_helper.build_layout(offset, size, {"height": 750.0})
			dash.draw(self, pillar.boss_right_top_center, pillar.orb_radius, 0.0, sf, boss_context)
			var skill_context: Dictionary = hud.layout_helper.build_skill_orb_context({"skill_config_snapshot": {"max_slots": 5}, "pillar_hud_static_lod": true}, orb_drawer)
			skills.draw(self, pillar.left_center, pillar.orb_radius, 0.0, sf, skill_context)
			skill_cards.draw(self, skill_card_context)
			for index in range(player_top_skill_rects.size()):
				draw_texture_rect(player_top_skill_icons[index], player_top_skill_rects[index], false)
		draw_set_transform(offset, 0.0, Vector2.ONE * sf)
		banner_draws = Presentation.draw_overlay(self, 760.0, 750.0, {},
			{"ember_run_life_state": fixture.ember, "round_state": round_state})
		draw_set_transform(Vector2.ZERO)
		if not show_hud:
			return
		currency_context = {"width": 760.0, "height": 750.0}
		if rev1:
			# QA-only upper player row: drawing and collision consume identical rects.
			currency_context["top_left_hud_rects"] = player_top_skill_rects
		if show_currency:
			fixture.pillar.prepare_top_bar_currency(currency_context, fixture.registry, offset, size)
			hud_rects = currency_context.get("top_bar_hud_rects", {})
		mini.draw(self, currency_context, fixture.registry, {}, offset, size, 0.0)
		if show_currency:
			fixture.pillar._draw_gold_hud(self, currency_context, fixture.registry, offset, size)
		if opaque_playfield_after_hud:
			# 생산 순서 재현: 필러 단계 뒤에 불투명 플레이필드가 오고, 툴팁은 그 뒤 HUD 오버레이 단계에서 그린다.
			# overlay_enabled=false 는 대조군(오버레이 단계 생략 = 판이 플레이필드에 덮인 상태).
			draw_rect(Rect2(offset, size), Color(0.05, 0.06, 0.07))
			if overlay_enabled:
				board.draw_top_bar_tooltip_overlay(self)


func _init() -> void:
	Engine.max_fps = 90
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		push_error("Windowed Vulkan is required")
		quit(1)
		return
	var size := Vector2(root.size)
	var rev1: bool = OS.get_environment("EMBER_CHROME_REV1_QA") == "1"
	root.content_scale_size = Vector2i(size)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	Cache.prewarm()
	# 명판 왼쪽 "지도 M" 힌트 아이콘(부트 소유자와 같은 순서: 불씨 조각 뒤).
	MapHint.prewarm()
	InfoHint.prewarm()
	Presentation.prewarm_banner_chrome()
	for path: String in [Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_FRAME_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_GLOW_TEXTURE_PATH,
		Paths.SCOREBOARD_TOP_MINI_HWANGYEOK_DIGITS_TEXTURE_PATH,
		Paths.TOP_BAR_CHROME_TEXTURE_PATH]:
		if Loader.load_imported_texture(path) == null:
			push_error("Required mini-board texture missing: " + path)
			quit(1)
			return
	if rev1 and Loader.load_imported_texture(Paths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH) == null:
		push_error("Rev1 QA requires the production boss orb atlas")
		quit(1)
		return
	var player_icons: Array[Texture2D] = []
	if rev1:
		for icon_path: String in PLAYER_QA_ICON_PATHS:
			var icon: Texture2D = Loader.load_texture(icon_path)
			if icon == null:
				push_error("Rev1 QA player skill icon missing: " + icon_path)
				quit(1)
				return
			player_icons.append(icon)
	var output: String = OS.get_environment("EMBER_HUD_QA_OUTPUT")
	if output.is_empty():
		output = ProjectSettings.globalize_path("res://../docs/qa_evidence/ember_top_hud_consolidation_20260911/after/captures")
	DirAccess.make_dir_recursive_absolute(output)
	var baseline: Image = null
	var fallback_baseline: Image = null
	var chrome_texture: Texture2D = Chrome.texture()
	var stage_background := StageBackground.new()
	var background_game: Dictionary = Layout.new().build_game_layout(size, 760.0, 750.0)
	var background_ready := false
	# This owner uses threaded texture steps. Yield between polls just like the
	# production loading driver; a tight loop exhausts its poll budget early.
	for attempt in range(600):
		if stage_background.prewarm_assets_step(size, background_game.game_offset, background_game.game_size):
			background_ready = true
			break
		await process_frame
	if not background_ready:
		push_error("QA background prewarm did not complete")
		quit(1)
		return
	if stage_background.hanji_texture == null:
		push_error("Actual Dalji pillar background is required")
		quit(1)
		return
	var captured := 0
	var measurements: Dictionary = {}
	var cases: Array = ["row_off", "static_7_7", "static_repeat", "partial_4_7", "intro", "deduction", "zero_hold", "zero_settled", "compressed_12", "compressed_8", "last_banner", "thin_margin", "hidden_margin", "currency", "stage_off", "stage_currency", "map_hint_hover", "map_hint_pressed", "info_hint_hover", "info_hint_pressed", "tooltip_gold", "tooltip_muhon", "tooltip_ember_player", "tooltip_ember_boss", "fallback_reference", "fallback_missing"]
	if rev1:
		# The actual pillar background has time-driven layers. Static retained-row
		# equality remains covered by the original flat-background QA and smoke.
		cases = ["row_off", "static_7_7", "compressed_8", "deduction", "unlit_7", "unlit_12", "left_skill_collision"]
	for case_name: String in cases:
		Loader._texture_cache[Paths.TOP_BAR_CHROME_TEXTURE_PATH] = chrome_texture
		if case_name.begins_with("fallback_"):
			Loader._texture_cache.erase(Paths.TOP_BAR_CHROME_TEXTURE_PATH)
		var fixture := Fixture.new(7, 7, 7)
		fixture.ember.battle_started_msec = 0
		fixture.ember.last_event = {}
		var canvas := QaCanvas.new()
		canvas.fixture = fixture
		canvas.rev1 = rev1
		canvas.show_currency = case_name in ["currency", "stage_currency", "map_hint_hover", "map_hint_pressed", "info_hint_hover", "info_hint_pressed", "fallback_reference", "fallback_missing"] or case_name.begins_with("tooltip_")
		if rev1:
			canvas.show_currency = true
			canvas.stage_background = stage_background
		if case_name.begins_with("stage_"):
			canvas.stage_background = stage_background
			canvas.show_hud = case_name != "stage_off"
		if case_name.begins_with("map_hint_") or case_name.begins_with("info_hint_") or case_name.begins_with("tooltip_"):
			# 실제 필러 배경 위 "지도 M"/"정보창 TAB" 힌트 호버/프레스: 포인터 시임을 아이콘 가운데에 둔다
			# (히트 사각은 그린 쪽이 발행하므로 첫 프레임 뒤 두 번째 프레임부터 호버가 선다).
			# tooltip_* 는 금화·무혼·불씨 툴팁: 첫 프레임이 발행한 히트 사각 가운데로 포인터를 옮긴다.
			canvas.stage_background = stage_background
		if case_name == "fallback_reference":
			# The preparation tool materializes this external comparison from Git.
			var old_script: Script = load(ProjectSettings.globalize_path("res://.godot/ember_b_baseline/scoreboard_top_mini_renderer.gd"))
			canvas.board.top_mini_renderer = old_script.new()
		fixture.registry.entries.stage1_pillar_ui_renderer = canvas.hud
		canvas.layout = Layout.new().build_game_layout(size, 760.0, 750.0)
		canvas.view_size = size
		if case_name.begins_with("map_hint_") or case_name.begins_with("info_hint_"):
			var band: Dictionary = Chrome.build_layout(canvas.layout.game_offset, canvas.layout.game_size)
			var hint_layout: Dictionary = MapHint.build_layout(band) if case_name.begins_with("map_hint_") else InfoHint.build_layout(band)
			if hint_layout.is_empty():
				push_error("hint must fit at " + str(size) + " for " + case_name)
				quit(1)
				return
			canvas.board.debug_map_hint_pointer_override = (hint_layout.icon_rect as Rect2).get_center()
			canvas.board.debug_map_hint_pressed_override = case_name.ends_with("_pressed")
		if rev1:
			fixture.registry.entries.smasher_skill_orb_renderer = canvas.skills
			fixture.registry.entries.stage1_dalji_boss_skill_hud_renderer = canvas.skill_cards
			fixture.registry.entries.stage1_dalji_boss_skill_cooldown_state = canvas.skill_cooldown
			canvas.skill_card_context = canvas.skill_cooldown.get_hud_context()
			canvas.skill_card_context.merge({"current_stage": 1, "view_size": size, "game_offset": canvas.layout.game_offset,
				"game_size": canvas.layout.game_size, "time_seconds": 0.0}, true)
			canvas.skill_cards.prewarm_assets()
			canvas.boss_context = StatusContext.new().build_boss_dash_orb_context({"dash_orb_state_atlas_texture": Loader.get_cached_texture(Paths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH), "pillar_hud_static_lod": true}, canvas.orb_drawer)
			var pillar: Dictionary = canvas.hud.layout_helper.build_layout(canvas.layout.game_offset, canvas.layout.game_size, {"height": 750.0})
			canvas.dash.prewarm_caches(pillar.orb_radius, canvas.boss_context)
			canvas.player_top_skill_icons = player_icons
			var plaque: Dictionary = Chrome.build_layout(canvas.layout.game_offset, canvas.layout.game_size)
			var icon_size: float = 40.0 * canvas.layout.render_scale
			for index in range(player_icons.size()):
				var icon_y: float = plaque.board_rect.position.y + 4.0 if case_name == "left_skill_collision" else canvas.layout.game_offset.y + 10.0 * canvas.layout.render_scale
				canvas.player_top_skill_rects.append(Rect2(plaque.left_plaque_rect.position.x + index * icon_size * 1.15, icon_y, icon_size, icon_size))
		if case_name == "row_off":
			canvas.mini = MutedMini.new()
		if case_name in ["compressed_12", "compressed_8", "unlit_12"]:
			fixture.ember.player_max = 12
			fixture.ember.player_current = 12 if case_name == "compressed_12" else 8
			fixture.ember.boss_max = 12
			fixture.ember.boss_current = 12
		if case_name.begins_with("unlit_"):
			fixture.ember.player_current = 0
			fixture.ember.boss_current = 0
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
		var tooltip_kind: String = case_name.trim_prefix("tooltip_") if case_name.begins_with("tooltip_") else ""
		canvas.opaque_playfield_after_hud = tooltip_kind != ""
		for frame in range(3 if tooltip_kind == "" else 4):
			if tooltip_kind != "" and frame == 1:
				var tooltip_anchor: Rect2 = canvas.board.get_top_bar_tooltip_hit_rect(tooltip_kind)
				if not tooltip_anchor.has_area():
					push_error("tooltip hit rect for %s was not published by the first frame" % tooltip_kind)
					quit(1)
					return
				canvas.board.debug_map_hint_pointer_override = tooltip_anchor.get_center()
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
		# fallback_* 는 pre-B 렌더러 스크립트를 끼우므로 영수증 필드가 없을 수 있다 — get() 으로 읽는다.
		var hint_draws_raw: Variant = canvas.board.top_mini_renderer.get("last_map_hint_draw_count")
		var hint_draws: int = int(hint_draws_raw) if hint_draws_raw != null else -1
		var info_draws_raw: Variant = canvas.board.top_mini_renderer.get("last_info_hint_draw_count")
		var info_draws: int = int(info_draws_raw) if info_draws_raw != null else -1
		if case_name.begins_with("map_hint_") and (hint_draws != 7 or info_draws != 6):
			push_error("map hint %s must glow while the info hint stays idle (got %d/%d)" % [case_name, hint_draws, info_draws])
			quit(1)
			return
		if case_name.begins_with("info_hint_") and (info_draws != 8 or hint_draws != 5):
			push_error("info hint %s must glow while the map hint stays idle (got %d/%d)" % [case_name, info_draws, hint_draws])
			quit(1)
			return
		if tooltip_kind != "":
			var tooltip_draws: int = int(canvas.board.last_top_bar_tooltip_draw_count)
			var panel: Rect2 = Tooltip.get_last_panel_rect()
			if tooltip_draws <= 0 or not panel.has_area() or str(canvas.board.get_top_bar_tooltip_kind()) != tooltip_kind:
				push_error("tooltip %s must draw its panel on hover (draws=%d kind=%s)" % [tooltip_kind, tooltip_draws, str(canvas.board.get_top_bar_tooltip_kind())])
				quit(1)
				return
			# 대조군: 오버레이 단계를 빼고 같은 프레임을 다시 찍으면 판 자리는 불투명 플레이필드/필러만 남는다.
			# 판 사각 안에서 두 캡처가 다른 픽셀이 면적의 절반 이상이어야 "플레이필드 위에 판이 있다".
			canvas.overlay_enabled = false
			canvas.queue_redraw()
			await process_frame
			await RenderingServer.frame_post_draw
			var control: Image = root.get_texture().get_image()
			canvas.overlay_enabled = true
			var control_path: String = output.path_join("%s_control_%dx%d.png" % [case_name, int(size.x), int(size.y)])
			control.save_png(control_path)
			var differing := 0
			var total := 0
			for y in range(int(panel.position.y), int(panel.end.y)):
				for x in range(int(panel.position.x), int(panel.end.x)):
					total += 1
					if img.get_pixel(x, y) != control.get_pixel(x, y):
						differing += 1
			if total <= 0 or differing * 2 < total:
				push_error("tooltip %s panel is not visible above the opaque playfield (%d/%d px differ from the no-overlay control)" % [tooltip_kind, differing, total])
				quit(1)
				return
			print("EMBER_TOOLTIP_CAPTURE kind=%s draws=%d panel=%s above_playfield_px=%d/%d control=%s" % [tooltip_kind, tooltip_draws, str(panel), differing, total, control_path])
		if case_name == "stage_currency" and (hint_draws != 5 or info_draws != 6):
			push_error("idle hints must draw exactly their base sets (got map %d / info %d)" % [hint_draws, info_draws])
			quit(1)
			return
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
			# 불꽃 아트는 의도적으로 진화한다(9/12 컬러 아틀라스). 폴백 씰은 불꽃 쿼드 밖의
			# 크롬·레일·소켓·숫자 픽셀만 pre-B 와 동일함을 본다. 마스크는 드로어와 같은
			# 레이아웃 함수로 구하고, 마스크가 전체를 덮으면(공허) RED.
			var masks: Array[Rect2i] = _flame_mask_rects(canvas, fixture, size)
			var masked_ref: Image = fallback_baseline.duplicate()
			var masked_cur: Image = img.duplicate()
			var masked_pixels := 0
			for rect: Rect2i in masks:
				masked_ref.fill_rect(rect, Color.BLACK)
				masked_cur.fill_rect(rect, Color.BLACK)
				masked_pixels += rect.size.x * rect.size.y
			if masked_pixels <= 0 or masked_pixels * 4 >= int(size.x) * int(size.y):
				push_error("FALLBACK_TEXTURE flame mask is vacuous (%d px)" % masked_pixels)
				quit(1)
				return
			if masked_ref.get_data() != masked_cur.get_data():
				push_error("FALLBACK_TEXTURE pixels differ from pre-B renderer outside flame quads")
				quit(1)
				return
			if fallback_baseline.get_data() == img.get_data():
				push_error("FALLBACK_TEXTURE flames unchanged: colored HUD atlas not in effect")
				quit(1)
				return
			print("EMBER_CHROME_FALLBACK_PIXELS identical_to_pre_B_outside_flames=true masked_px=%d resolution=%s" % [masked_pixels, str(size)])
		elif case_name == "static_repeat":
			if baseline.get_data() != img.get_data():
				push_error("Stationary row pixels changed between identical captures")
				quit(1)
				return
		var payload: Dictionary = Presentation.get_row_payload(fixture.ember)
		measurements[case_name] = _measurement_regions(canvas.layout, payload, canvas.hud_rects)
		if case_name == "left_skill_collision":
			if bool(measurements[case_name].left_plaque_visible) or not bool(canvas.currency_context.get("top_bar_currency_inside", false)):
				push_error("Rev1 visible player skill row must suppress left plaque and force inside currency")
				quit(1)
				return
			print("EMBER_REV1_LEFT_PIXELS row_icons=3 same_draw_rects=true left_plaque=false currency=inside")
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
	Loader.clear_caches()
	# Short QA scenes can finish while a detached background prewarm request is
	# still decoding. Collect its terminal result, as the live frame driver does.
	for attempt in range(600):
		Loader.poll_detached_threaded_texture_results()
		if Loader._detached_threaded_texture_paths.is_empty():
			break
		await process_frame
	if not Loader._detached_threaded_texture_paths.is_empty():
		push_error("QA shutdown left detached texture requests")
		call_deferred("quit", 1)
		return
	print("EMBER_REV1_QA_TEARDOWN detached_texture_requests=0")
	for frame in range(3):
		await process_frame
	# Let this coroutine release its final continuation before shutdown too.
	call_deferred("quit", 0)


func _measurement_regions(game: Dictionary, payload: Dictionary, hud_rects: Dictionary = {}) -> Dictionary:
	var offset: Vector2 = game.game_offset
	var size: Vector2 = game.game_size
	var scale: float = size.x / 760.0
	var height: float = minf(maxf(30.0, floorf(41.0 * scale)), offset.y * 0.86)
	var box := Rect2(offset.x + (size.x - height * 3.585) * 0.5, maxf(2.0, (offset.y - height) * 0.5), height * 3.585, height)
	var chrome: Dictionary = Chrome.build_layout(offset, size, 760.0, hud_rects) if Chrome.texture() != null else {}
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
		result["left_plaque_visible"] = chrome.left_plaque_visible
		result["right_plaque_visible"] = chrome.right_plaque_visible
		result["left_plaque_rect"] = _rect_array(chrome.left_plaque_rect)
		result["right_plaque_rect"] = _rect_array(chrome.right_plaque_rect)
		result["boss_orb_rect"] = _rect_array(hud_rects.get("right", [Rect2()])[0]) if not hud_rects.get("right", []).is_empty() else []
	for side: String in ["player", "boss"]:
		var layout: Dictionary = Row.build_side_layout(box, scale, offset, size, payload, side)
		var cells: Array = []
		for slot in range(int(layout.slots)):
			var center: Vector2 = layout.anchor + Vector2(float(layout.direction) * (slot + 0.5) * float(layout.pitch), 0)
			cells.append([center.x - float(layout.pitch) * 0.42, center.y - float(layout.height) * 0.72,
				center.x + float(layout.pitch) * 0.42, center.y + float(layout.height) * 0.75])
		result[side] = {"cells": cells, "current": int(layout.current), "maximum": int(layout.maximum),
			"slots": int(layout.slots), "icon_slots": int(layout.icon_slots),
			"quad_top": layout.anchor.y - layout.height / Cache.FLAME_BODY_HEIGHT_RATIO * 0.5,
			"quad_bottom": layout.anchor.y + layout.height / Cache.FLAME_BODY_HEIGHT_RATIO * 0.5}
	return result


func _rect_array(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.end.x, rect.end.y]



# 폴백(띠 없음) 경로의 불꽃 쿼드 rect. 드로어와 같은 box_rect 공식·같은 build_side_layout 을 쓴다.
func _flame_mask_rects(canvas: Node, fixture: Object, size: Vector2) -> Array[Rect2i]:
	var offset: Vector2 = canvas.layout.game_offset
	var game_size: Vector2 = canvas.layout.game_size
	var scale_factor: float = game_size.x / 760.0
	var box_height: float = minf(maxf(30.0, floorf(41.0 * scale_factor)), offset.y * 0.86)
	var box_width: float = box_height * 3.585
	var box_rect := Rect2(offset.x + (game_size.x - box_width) * 0.5, maxf(2.0, (offset.y - box_height) * 0.5), box_width, box_height)
	var payload := {"player_max": int(fixture.ember.player_max), "player_current": int(fixture.ember.player_current),
		"boss_max": int(fixture.ember.boss_max), "boss_current": int(fixture.ember.boss_current)}
	var rects: Array[Rect2i] = []
	for side: String in ["player", "boss"]:
		var layout: Dictionary = Row.build_side_layout(box_rect, scale_factor, offset, game_size, payload, side)
		var quad_h: float = float(layout.height) / Cache.FLAME_BODY_HEIGHT_RATIO * (1.0 + Row.SLOT_SCALE_JITTER)
		var quad_w: float = quad_h * Row.QUAD_ASPECT
		var anchor: Vector2 = layout.anchor
		for slot in range(int(layout.icon_slots)):
			var center := anchor + Vector2(float(layout.direction) * (slot + 0.5) * float(layout.pitch), 0.0)
			var r := Rect2(center - Vector2(quad_w, quad_h) * 0.5, Vector2(quad_w, quad_h)).grow(2.0)
			var ri := Rect2i(Vector2i(floori(r.position.x), floori(r.position.y)), Vector2i(ceili(r.size.x), ceili(r.size.y)))
			ri = ri.intersection(Rect2i(Vector2i.ZERO, Vector2i(size)))
			if ri.size.x > 0 and ri.size.y > 0:
				rects.append(ri)
	return rects
