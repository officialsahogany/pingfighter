extends SceneTree

# 피드백28 C6·C7 비트맵 배선(2026-09-17, 코덱스 승격 6fc1c9664 뒤 관제탑 배선).
# C6(9): 근두운비행 비급책 — MANUAL_ICON_PATHS["unlock_nimbus_ride"] = accepted/feedback28 책 PNG(256×256), 초식 구슬 alias 보다
#   먼저 해석되고 원형 구슬 정규화를 건너뛰며 언락 배지를 유지한다(전리품 보상 카드·파계승 카드 공유 경로 _get_static_path).
# C7(14): 결과 전광판 패배 엠블럼 — 불씨가 모두 사라진 쪽은 마지막 소멸 연출이 끝난 뒤(아틀라스 SCORCH_END / 절차 SETTLE_TIME)
#   해골이 불씨 한 개 rect 에 페이드인, 전광판은 DEFEAT_EMBLEM_HOLD 만큼 더 머문다. 비워지지 않은 소멸은 체류·그림 무변.
#   이미 비어 있던 쪽은 처음부터 고정. 텍스처는 전투 핵심 스펙(prewarm)으로 로더 캐시에 들어온다.
const Fixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const Overlay := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScorePanel := preload("res://scripts/hud/scoreboard_overlay_score_panel_renderer.gd")
const Flames := preload("res://scripts/hud/scoreboard_overlay_ember_panel_renderer.gd")
const Cache := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const BOARD := Rect2(30, 179.41176, 700, 391.17648)
const NIMBUS_MANUAL_PATH := "res://assets/sprites/perks/accepted/feedback28/smasher_nimbus_ride_manual_icon.png"

var _failures: Array[String] = []
var _overlay := Overlay.new()
var _panel := PanelSpy.new()
var _recorder := Recorder.new()


class Recorder:
	extends Node2D
	var calls: Array[Dictionary] = []
	@warning_ignore("native_method_override")
	func draw_primitive(points: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array, texture: Texture2D = null) -> void:
		calls.append({"points": points.duplicate(), "colors": colors.duplicate(), "uvs": uvs.duplicate(), "texture": texture})


class PanelSpy:
	extends ScorePanel
	func _draw_panel_atmosphere(_canvas: Node2D, _rect: Rect2, _alpha: float, _leading: bool, _mirrored: bool) -> void:
		pass
	func _draw_center_divider(_canvas: Node2D, _rect: Rect2, _alpha: float) -> void:
		pass
	func _draw_victory_seal(_canvas: Node2D, _rect: Rect2, _alpha: float, _finished: bool) -> void:
		pass
	func _draw_ink_score(_canvas: CanvasItem, _rect: Rect2, _value: int, _alpha: float, _leading: bool, _offset: Vector2, _texture: Texture2D) -> void:
		pass


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_nimbus_manual()
	_emblem_prewarm_route()
	_emblem_procedural()
	_emblem_atlas()
	_emblem_hold()
	Loader.evict_cached_texture(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH)
	_recorder.free()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_bitmap_wiring_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


# ---------------------------------------------------------------- C6 ----
func _nimbus_manual() -> void:
	var renderer := IconRenderer.new()
	_expect(str(IconRenderer.MANUAL_ICON_PATHS.get("unlock_nimbus_ride", "")) == NIMBUS_MANUAL_PATH, "C6: the nimbus manual book is registered")
	_expect(str(IconRenderer.UNLOCK_ALIASES.get("unlock_nimbus_ride", "")) == "nimbus_ride", "C6: the equipped-orb alias is preserved")
	_expect(str(renderer._get_static_path("unlock_nimbus_ride")) == NIMBUS_MANUAL_PATH, "C6: the manual resolves before the orb alias")
	_expect(str(renderer._get_static_path("nimbus_ride")) != NIMBUS_MANUAL_PATH, "C6: the equipped orb id keeps its own orb art")
	_expect(renderer._needs_unlock_badge("unlock_nimbus_ride"), "C6: manual acquisition art keeps the unlock badge")
	var source: Dictionary = renderer._get_icon_source("unlock_nimbus_ride")
	var texture: Texture2D = source.get("texture", null)
	_expect(texture != null and texture.resource_path == NIMBUS_MANUAL_PATH, "C6: the manual loads through the runtime source cache without orb normalization")
	_expect(texture != null and Vector2i(texture.get_width(), texture.get_height()) == Vector2i(256, 256), "C6: manual stays 256x256")
	var image := Image.new()
	if image.load(ProjectSettings.globalize_path(NIMBUS_MANUAL_PATH)) == OK:
		var used := image.get_used_rect()
		_expect(used.has_area() and used.position.x >= 1 and used.position.y >= 1 and used.end.x <= 255 and used.end.y <= 255, "C6: alpha stays clear of the canvas edge (%s)" % used)
		for corner in [Vector2i(0, 0), Vector2i(255, 0), Vector2i(0, 255), Vector2i(255, 255)]:
			_expect(is_zero_approx(image.get_pixelv(corner).a), "C6: corner %s transparent" % corner)
	var jobs: Array = renderer._build_prewarm_asset_jobs()
	var prewarmed := false
	for job in jobs:
		if str(job.get("path", "")) == NIMBUS_MANUAL_PATH:
			prewarmed = true
	_expect(prewarmed, "C6: the manual joins the icon prewarm job list")


# ---------------------------------------------------------------- C7 ----
func _emblem_prewarm_route() -> void:
	_expect(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH == "res://assets/ui/hud/accepted/feedback28/scoreboard_defeat_skull.png", "C7: emblem path constant")
	_expect(ResourceLoader.exists(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH, "Texture2D"), "C7: the skull imports as Texture2D")
	var source: String = FileAccess.get_file_as_string("res://scripts/resources/battle_resources.gd")
	_expect(source.contains("_imported_texture_spec([\"ember_panel_defeat_emblem_texture\"], BattleCoreTexturePaths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH)"), "C7: the skull is a battle core texture spec (prewarmed with the flame atlas)")
	var texture: Texture2D = load(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH) as Texture2D
	_expect(texture != null and Vector2i(texture.get_width(), texture.get_height()) == Vector2i(512, 512), "C7: skull is 512x512")
	_expect(Flames.empties_a_side({"kind": "round", "side": "player", "from": 1, "to": 0}) and not Flames.empties_a_side({"kind": "round", "side": "player", "from": 2, "to": 1}) and not Flames.empties_a_side({}) and not Flames.empties_a_side({"kind": "floor", "to": 0}), "C7: empties_a_side reads a round event that lands on zero")


func _skull() -> Texture2D:
	return Loader.get_cached_texture(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH)


func _draw_fixture(fixture: Object, timer: float, lod: bool = false) -> void:
	fixture.board.timer = timer + Flames.BURN_OUT_DELAY
	_recorder.calls.clear()
	var context := {"ember_panel": _overlay._build_ember_panel_payload(fixture.board), "pillar_hud_static_lod": lod}
	_panel.draw(_recorder, BOARD, fixture.board.get_player_display_points(), fixture.board.get_boss_display_points(),
		1.0, fixture.board.get_last_scoring_side(), 1.0, 0.82, fixture.board.has_pending_game_reset(), null, {}, context)


func _skull_calls() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for call: Dictionary in _recorder.calls:
		if call.texture == _skull():
			result.append(call)
	return result


func _quad_bounds(call: Dictionary) -> Rect2:
	var points: PackedVector2Array = call.points
	var rect := Rect2(points[0], Vector2.ZERO)
	for point in points:
		rect = rect.expand(point)
	return rect


func _emblem_procedural() -> void:
	Loader.evict_cached_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH)
	Loader.store_texture(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH, load(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH))
	Cache.prewarm()
	_expect(Flames.is_ready() and Flames.atlas_texture() == null, "C7: procedural path armed")
	_expect(is_equal_approx(Flames.defeat_emblem_start(), Flames.SETTLE_TIME), "C7: procedural emblem starts at SETTLE_TIME")
	# 플레이어 불씨 1 → 0 (보스 득점).
	var fixture := Fixture.new(1, 3)
	fixture.score_for("boss")
	_expect(int(fixture.board.get_ember_round_event().get("to", -1)) == 0, "C7: the fixture round empties the player side")
	_draw_fixture(fixture, 0.30)
	_expect(_skull_calls().is_empty(), "C7: no emblem while the last flame still burns")
	_draw_fixture(fixture, Flames.SETTLE_TIME - 0.01)
	_expect(_skull_calls().is_empty(), "C7: no emblem before the burn-out settles")
	_draw_fixture(fixture, Flames.SETTLE_TIME + Flames.DEFEAT_EMBLEM_FADE * 0.5)
	var mid := _skull_calls()
	_expect(mid.size() == 1, "C7: one emblem quad mid-fade (%d)" % mid.size())
	if mid.size() == 1:
		var alpha: float = (mid[0].colors as PackedColorArray)[0].a
		_expect(alpha > 0.05 and alpha < 0.99, "C7: mid-fade alpha is partial (%.2f)" % alpha)
	# 입장 확대는 정적 LOD 가 아닐 때만(헤드리스는 fps/refresh LOD 가 켜질 수 있어 드로어를 직접 부른다).
	var field := _player_field()
	var settled := Flames.flame_size(field, 1)
	_recorder.calls.clear()
	Flames._draw_defeat_emblem(_recorder, field, true, Flames.SETTLE_TIME + Flames.DEFEAT_EMBLEM_FADE * 0.5, 1.0, false)
	var entry := _skull_calls()
	_expect(entry.size() == 1 and _quad_bounds(entry[0]).size.x > settled.x + 0.5 and _quad_bounds(entry[0]).size.x < settled.x * Flames.DEFEAT_EMBLEM_ENTRY_SCALE + 0.5, "C7: the stamp enters slightly enlarged and shrinks in (%.1f vs %.1f)" % [_quad_bounds(entry[0]).size.x if entry.size() == 1 else -1.0, settled.x])
	_recorder.calls.clear()
	Flames._draw_defeat_emblem(_recorder, field, true, Flames.SETTLE_TIME + Flames.DEFEAT_EMBLEM_FADE * 0.5, 1.0, true)
	var lod_entry := _skull_calls()
	_expect(lod_entry.size() == 1 and _quad_bounds(lod_entry[0]).size.is_equal_approx(settled), "C7: static LOD keeps the settled size while fading")
	_draw_fixture(fixture, Flames.SETTLE_TIME + Flames.DEFEAT_EMBLEM_FADE + 0.05)
	var done := _skull_calls()
	_expect(done.size() == 1, "C7: one emblem quad after the fade")
	if done.size() == 1:
		var bounds := _quad_bounds(done[0])
		var expected_center := Flames.flame_center(field, 1, 0, Flames.flame_size(field, 1))
		_expect(bounds.get_center().distance_to(expected_center) < 0.5 and bounds.size.is_equal_approx(Flames.flame_size(field, 1)), "C7: the emblem occupies exactly one flame rect (%s vs %s)" % [bounds, expected_center])
		_expect(field.encloses(bounds), "C7: the emblem stays inside the player field")
		_expect(is_equal_approx((done[0].colors as PackedColorArray)[0].a, 1.0), "C7: settled alpha 1.0")
		_expect(Rect2(Vector2.ZERO, Vector2.ONE).is_equal_approx(Rect2((done[0].uvs as PackedVector2Array)[0], (done[0].uvs as PackedVector2Array)[2] - (done[0].uvs as PackedVector2Array)[0])), "C7: the whole skull texture is used")
	# 패널 경로 + 정적 LOD 컨텍스트: 엠블럼은 그려지고 크기는 정착값.
	_draw_fixture(fixture, Flames.SETTLE_TIME + Flames.DEFEAT_EMBLEM_FADE * 0.5, true)
	var lod := _skull_calls()
	_expect(lod.size() == 1 and _quad_bounds(lod[0]).size.is_equal_approx(settled), "C7: static LOD panel path keeps the settled size")
	# 비워지지 않은 소멸(보스 3 → 2)은 엠블럼이 없다.
	var partial := Fixture.new(7, 3)
	partial.score_for("player")
	_draw_fixture(partial, Flames.SETTLE_TIME + 1.0)
	_expect(_skull_calls().is_empty(), "C7: a side that still holds embers never shows the emblem")
	# 이벤트 없이 이미 비어 있는 쪽은 처음부터 고정.
	var empty := Fixture.new(0, 3)
	_draw_fixture(empty, 0.0)
	_expect(_skull_calls().size() == 1 and is_equal_approx((_skull_calls()[0].colors as PackedColorArray)[0].a, 1.0), "C7: an already-empty side shows the emblem from the first frame")
	# 텍스처가 캐시에 없으면(콜드 픽스처) 조용히 생략.
	Loader.evict_cached_texture(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH)
	_draw_fixture(fixture, Flames.SETTLE_TIME + 1.0)
	_expect(_skull_calls().is_empty() and _recorder.calls.size() > 0, "C7: without the cached texture the panel still draws and skips the emblem")
	Loader.store_texture(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH, load(Paths.EMBER_PANEL_DEFEAT_EMBLEM_TEXTURE_PATH))


func _player_field() -> Rect2:
	# 점수 패널이 EmberPanel.draw 에 넘기는 플레이어 필드(_get_score_field_rect(board, false)).
	return _panel._get_score_field_rect(BOARD, false)


func _emblem_atlas() -> void:
	var atlas: Texture2D = load(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH) as Texture2D
	if atlas == null:
		_expect(false, "C7: the flame atlas should load for the painted leg")
		return
	Loader.store_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH, atlas)
	_expect(Flames.atlas_texture() != null and is_equal_approx(Flames.defeat_emblem_start(), Flames.SCORCH_END), "C7: painted emblem starts once the scorch fades (SCORCH_END)")
	var fixture := Fixture.new(1, 3)
	fixture.score_for("boss")
	_draw_fixture(fixture, Flames.SCORCH_END - 0.05)
	_expect(_skull_calls().is_empty(), "C7 painted: no emblem before SCORCH_END")
	_draw_fixture(fixture, Flames.SCORCH_END + Flames.DEFEAT_EMBLEM_FADE + 0.05)
	_expect(_skull_calls().size() == 1, "C7 painted: emblem after the scorch")
	Loader.evict_cached_texture(Paths.EMBER_PANEL_FLAMES_TEXTURE_PATH)


func _emblem_hold() -> void:
	var emptied := Fixture.new(1, 3)
	emptied.score_for("boss")
	var base_total: float = Fixture.Board.SCOREBOARD_TOTAL_DURATION + Flames.BURN_OUT_DELAY
	_expect(is_equal_approx(emptied.board.get_total_duration(), base_total + Flames.DEFEAT_EMBLEM_HOLD), "C7: emptying scroll holds DEFEAT_EMBLEM_HOLD longer (%.2f)" % emptied.board.get_total_duration())
	_expect(Flames.SCORCH_END + Flames.DEFEAT_EMBLEM_FADE + Flames.BURN_OUT_DELAY <= emptied.board.get_total_duration() - 0.5, "C7: the painted emblem is fully in with >= 0.5s of scroll left")
	var partial := Fixture.new(7, 3)
	partial.score_for("player")
	_expect(is_equal_approx(partial.board.get_total_duration(), base_total), "C7: a non-emptying burn-out keeps the previous hold")
	var legacy := Fixture.new(7, 3, 9, false)
	legacy.score_for("player")
	_expect(is_equal_approx(legacy.board.get_total_duration(), Fixture.Board.SCOREBOARD_TOTAL_DURATION), "C7: legacy scroll unchanged")
