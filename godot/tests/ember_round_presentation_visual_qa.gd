extends SceneTree

# 불씨(ember) 표현 실창 Vulkan 캡처 QA.
#
# 7상태를 실제 뷰포트에 그려 PNG 로 남긴다.
#   1 전투 시작 표시  2 차감 중간 프레임  3 마지막 불씨 배너  4 0 도달 정지
#   5 지도 상단 + 노드 배지  6 경로 발사 픽업 아이콘  7 정산 요약 줄
#
# 배치 1 미착지 트리이므로 상태는 스텁이다(맨 RefCounted + 필드). 드로우 경로·조각·
# 색·배치는 전부 생산 코드 그대로다.

const EmberPresentationTextureCache := preload(
	"res://scripts/hud/ember_presentation_texture_cache.gd"
)
const EmberRoundPresentation := preload("res://scripts/hud/ember_round_presentation.gd")
const TowerAscentEmberMapHudRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_ember_map_hud_renderer.gd"
)
const DefeatSettlementScreen := preload("res://scripts/core/defeat_settlement_screen.gd")

const OUTPUT_DIR := "D:/tmp/ember_presentation_qa"
# 플레이필드는 풀 캔버스 760x750 이다(레거시 80px 인셋 없음).
const GAME_CANVAS_SIZE := Vector2(760.0, 750.0)
const BASE_MSEC := 40000

const PLAYFIELD_INK := Color(0.055, 0.047, 0.062)
const MAP_PAPER := Color(0.906, 0.878, 0.796)
const ROUTE_INK := Color(0.10, 0.09, 0.12)


class EmberStateStub:
	extends RefCounted

	var rules_active := true
	var player_current := 7
	var player_max := 12
	var boss_current := 5
	var boss_max := 7
	var last_event: Dictionary = {}
	var last_ember_both := false
	var battle_started_msec := 0
	var entry_ember_max := 12


class RoundStateStub:
	extends RefCounted

	var waiting := true

	func is_waiting_for_serve() -> bool:
		return waiting


class TuningStub:
	extends RefCounted

	func ember_for_node(node: Dictionary) -> int:
		return int(node.get("boss_ember", 0))


class RunStateStub:
	extends RefCounted

	var current := 8
	var maximum := 12

	func get_ember() -> int:
		return current

	func get_ember_max() -> int:
		return maximum

	func get_ember_history() -> Array:
		return [
			{"delta": -1, "reason": "round_lost"},
			{"delta": -1, "reason": "round_lost"},
			{"delta": 2, "reason": "floor"},
			{"delta": 3, "reason": "rest"},
			{"delta": -1, "reason": "round_lost"},
		]


class FlowStub:
	extends RefCounted

	var run_state: Object = null

	func get_run_state() -> Object:
		return run_state


class SettlementRegistryStub:
	extends RefCounted

	var run_state: Object = null

	func get_instance(key: String) -> Object:
		return run_state if key == "tower_ascent_run_state" else null


class QaCanvas:
	extends Node2D

	var mode := "battle"
	var now_msec := 0
	var prime_msec := 0
	var ember_state: Object = null
	var round_state: Object = null
	var map_model: Dictionary = {}
	var map_flow: Object = null
	var map_tuning: Object = null
	var settlement: Object = null
	var settlement_registry: Object = null
	var view_size := Vector2(760.0, 750.0)
	var last_draws := 0

	func _draw() -> void:
		match mode:
			"battle":
				draw_rect(Rect2(Vector2.ZERO, view_size), PLAYFIELD_INK, true)
				_draw_playfield_furniture()
				# 상승 에지가 있는 연출(배너)은 트리거 프레임과 문서화 프레임이 다르다.
				# 같은 프레임에서 트리거를 먼저 흘려 보내고 목표 시각으로 다시 그린다.
				if prime_msec > 0:
					EmberRoundPresentation.draw_overlay(
						self,
						view_size.x,
						view_size.y,
						{},
						{"ember_run_life_state": ember_state, "round_state": round_state},
						prime_msec
					)
				last_draws = EmberRoundPresentation.draw_overlay(
					self,
					view_size.x,
					view_size.y,
					{},
					{"ember_run_life_state": ember_state, "round_state": round_state},
					now_msec
				)
			"map":
				draw_rect(Rect2(Vector2.ZERO, view_size), MAP_PAPER, true)
				_draw_map_furniture()
				last_draws = TowerAscentEmberMapHudRenderer.draw(
					self,
					map_model,
					map_flow,
					map_tuning
				)
			"pickup":
				draw_rect(Rect2(Vector2.ZERO, view_size), ROUTE_INK, true)
				_draw_pickup_row()
			"settlement":
				draw_rect(Rect2(Vector2.ZERO, view_size), PLAYFIELD_INK, true)
				if settlement != null:
					settlement.draw(self, null, settlement_registry, view_size)

	# 패들·공 자리를 대충 세워 불씨 줄이 전투 화면 어디에 앉는지 읽히게 한다.
	func _draw_playfield_furniture() -> void:
		draw_rect(
			Rect2(view_size.x * 0.5 - 78.0, 24.0, 156.0, 26.0),
			Color(0.62, 0.24, 0.22, 0.85),
			true
		)
		draw_rect(
			Rect2(view_size.x * 0.5 - 78.0, view_size.y - 74.0, 156.0, 26.0),
			Color(0.24, 0.52, 0.72, 0.85),
			true
		)
		draw_rect(
			Rect2(0.0, view_size.y * 0.5 - 1.0, view_size.x, 2.0),
			Color(1.0, 1.0, 1.0, 0.06),
			true
		)

	# 지도 크롬 자리(제목·부제·패널 테두리)를 흉내 내 겹침을 눈으로 확인한다.
	func _draw_map_furniture() -> void:
		var panel: Rect2 = map_model.get("panel_rect", Rect2())
		draw_rect(panel, Color(0.94, 0.92, 0.85), true)
		draw_rect(panel, Color(0.48, 0.16, 0.12), false, 5.0)
		var font: Font = ThemeDB.fallback_font
		if font == null:
			return
		draw_string(
			font,
			panel.position + Vector2(34.0, 48.0),
			"승천탑 · 인간계",
			HORIZONTAL_ALIGNMENT_LEFT,
			panel.size.x * 0.48,
			30,
			Color(0.14, 0.10, 0.08)
		)
		draw_string(
			font,
			panel.position + Vector2(34.0, 72.0),
			"3층 · 남은 경로 2",
			HORIZONTAL_ALIGNMENT_LEFT,
			panel.size.x * 0.58,
			14,
			Color(0.34, 0.26, 0.20)
		)
		for node_value: Variant in map_model.get("nodes", []):
			if not (node_value is Dictionary):
				continue
			var rect: Rect2 = (node_value as Dictionary).get("world_art_rect", Rect2())
			draw_circle(rect.get_center(), rect.size.x * 0.5, Color(0.90, 0.76, 0.36))
			draw_circle(rect.get_center(), rect.size.x * 0.5, Color(0.22, 0.16, 0.12), false, 2.0)

	# 무혼 주황 불꽃과 나란히 세워 색이 갈리는지 본다.
	func _draw_pickup_row() -> void:
		var font: Font = ThemeDB.fallback_font
		var y: float = view_size.y * 0.5
		for index in range(3):
			var radius: float = 14.0 + float(index) * 8.0
			EmberPresentationTextureCache.draw_ember_pickup(
				self,
				Vector2(view_size.x * 0.30, y - 150.0 + float(index) * 150.0),
				radius,
				1.0
			)
			draw_circle(
				Vector2(view_size.x * 0.66, y - 150.0 + float(index) * 150.0),
				radius,
				Color(1.0, 0.52, 0.18, 0.92)
			)
		if font != null:
			draw_string(
				font,
				Vector2(view_size.x * 0.30 - 60.0, 90.0),
				"불씨 픽업",
				HORIZONTAL_ALIGNMENT_LEFT,
				200.0,
				20,
				Color(0.86, 0.96, 1.0)
			)
			draw_string(
				font,
				Vector2(view_size.x * 0.66 - 60.0, 90.0),
				"무혼(대조)",
				HORIZONTAL_ALIGNMENT_LEFT,
				200.0,
				20,
				Color(1.0, 0.76, 0.42)
			)


var _canvas: QaCanvas = null
var _stages: Array = []
var _stage_index := 0
var _frames := 0
var _failures: Array[String] = []
var _captured: Array[String] = []


func _init() -> void:
	Engine.max_fps = 90
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	EmberPresentationTextureCache.reset_cache_for_test()
	EmberPresentationTextureCache.prewarm()
	EmberRoundPresentation.prewarm_banner_chrome()
	_canvas = QaCanvas.new()
	root.add_child(_canvas)
	_build_stages()


func _build_stages() -> void:
	_stages = [
		{"label": "01_battle_start", "mode": "battle", "kind": "start"},
		{"label": "02_round_deduction_mid", "mode": "battle", "kind": "deduction"},
		{"label": "03_last_ember_banner", "mode": "battle", "kind": "banner"},
		{"label": "04_final_extinguish_hold", "mode": "battle", "kind": "final"},
		{"label": "05_map_chrome_and_badges", "mode": "map", "kind": "map"},
		{"label": "06_route_pickup_icon", "mode": "pickup", "kind": "pickup"},
		{"label": "07_settlement_summary", "mode": "settlement", "kind": "settlement"},
	]


func _process(_delta: float) -> bool:
	_frames += 1
	if _stage_index >= _stages.size():
		_finish()
		return true
	var stage: Dictionary = _stages[_stage_index]
	if _frames % 3 == 1:
		_apply_stage(stage)
		_canvas.queue_redraw()
		return false
	if _frames % 3 == 2:
		return false
	_capture(str(stage.get("label", "")))
	_stage_index += 1
	return false


func _apply_stage(stage: Dictionary) -> void:
	var kind := str(stage.get("kind", ""))
	_canvas.mode = str(stage.get("mode", "battle"))
	# 전투 오버레이와 경로 픽업은 760x750 게임 캔버스 표면이고, 지도·정산은
	# 풀스크린 표면이다. 둘을 같은 크기로 그리면 실제 크기 판정이 어긋난다.
	if _canvas.mode == "map" or _canvas.mode == "settlement":
		_canvas.view_size = Vector2(
			float(root.get_visible_rect().size.x),
			float(root.get_visible_rect().size.y)
		)
	else:
		_canvas.view_size = GAME_CANVAS_SIZE
	EmberRoundPresentation.clear(BASE_MSEC - 1000)
	_canvas.prime_msec = 0
	var state := EmberStateStub.new()
	var round_state := RoundStateStub.new()
	_canvas.ember_state = state
	_canvas.round_state = round_state
	match kind:
		"start":
			state.player_current = 9
			state.player_max = 12
			state.boss_current = 5
			state.boss_max = 7
			state.battle_started_msec = BASE_MSEC
			_canvas.now_msec = BASE_MSEC + 400
		"deduction":
			state.player_current = 8
			state.player_max = 12
			state.boss_current = 5
			state.boss_max = 7
			state.last_event = {
				"side": "player",
				"from": 9,
				"to": 8,
				"msec": BASE_MSEC,
				"kind": "round",
			}
			# 흔들림이 끝나고 꺼짐·연기·불티가 같이 보이는 프레임.
			_canvas.now_msec = BASE_MSEC + 400
		"banner":
			state.player_current = 1
			state.player_max = 12
			state.boss_current = 1
			state.boss_max = 7
			state.last_ember_both = true
			_canvas.prime_msec = BASE_MSEC
			_canvas.now_msec = BASE_MSEC + 620
		"final":
			state.player_current = 0
			state.player_max = 12
			state.boss_current = 3
			state.boss_max = 7
			state.last_event = {
				"side": "player",
				"from": 1,
				"to": 0,
				"msec": BASE_MSEC,
				"kind": "round",
			}
			round_state.waiting = false
			# 흔들림 220 + 꺼짐 300 이 끝난 정지 구간.
			_canvas.now_msec = BASE_MSEC + 640
		"map":
			_canvas.map_model = _build_map_model()
			var flow := FlowStub.new()
			flow.run_state = RunStateStub.new()
			_canvas.map_flow = flow
			_canvas.map_tuning = TuningStub.new()
		"settlement":
			var settlement: Object = DefeatSettlementScreen.new()
			var registry := SettlementRegistryStub.new()
			registry.run_state = RunStateStub.new()
			if settlement.has_method("show"):
				settlement.call("show", null, registry, Callable())
			_canvas.settlement = settlement
			_canvas.settlement_registry = registry


func _build_map_model() -> Dictionary:
	var view: Vector2 = _canvas.view_size
	var panel := Rect2(20.0, 20.0, view.x - 40.0, view.y - 40.0)
	var nodes: Array = []
	var kinds := ["combat", "boss", "rest", "combat", "shop", "combat", "combat", "boss"]
	for index in range(kinds.size()):
		nodes.append({
			"id": "n%d" % index,
			"kind": kinds[index],
			"world_art_rect": Rect2(
				110.0 + float(index % 4) * 150.0,
				180.0 + float(index / 4) * 190.0,
				46.0,
				46.0
			),
			"boss_ember": 3 + index % 4,
		})
	return {
		"panel_rect": panel,
		"viewport_rect": Rect2(Vector2.ZERO, view),
		"camera_view_rect": Rect2(Vector2.ZERO, view),
		"camera": {"render_zoom_multiplier": 1.0, "offset": Vector2.ZERO},
		"nodes": nodes,
	}


func _capture(label: String) -> void:
	var viewport: Viewport = root
	var texture: ViewportTexture = viewport.get_texture()
	if texture == null:
		_failures.append("%s: viewport texture unavailable" % label)
		return
	var image: Image = texture.get_image()
	if image == null:
		_failures.append("%s: viewport image unavailable" % label)
		return
	var size: Vector2i = image.get_size()
	var path := "%s/%s_%dx%d.png" % [OUTPUT_DIR, label, size.x, size.y]
	var error: int = image.save_png(path)
	if error != OK:
		_failures.append("%s: save_png failed (%d)" % [label, error])
		return
	_captured.append("%s (%dx%d, draws=%d)" % [label, size.x, size.y, _canvas.last_draws])
	# 게임 캔버스 표면은 좌상단 760x750 을 1:1 로 함께 남긴다.
	if _canvas.mode == "map" or _canvas.mode == "settlement":
		return
	if size.x < int(GAME_CANVAS_SIZE.x) or size.y < int(GAME_CANVAS_SIZE.y):
		return
	var crop: Image = image.get_region(
		Rect2i(Vector2i.ZERO, Vector2i(int(GAME_CANVAS_SIZE.x), int(GAME_CANVAS_SIZE.y)))
	)
	var crop_path := "%s/%s_760x750.png" % [OUTPUT_DIR, label]
	if crop.save_png(crop_path) == OK:
		_captured.append("%s (760x750 game-canvas crop)" % label)


func _finish() -> void:
	for line: String in _captured:
		print("ember_round_presentation_visual_qa: captured %s" % line)
	if _failures.is_empty():
		print("ember_round_presentation_visual_qa: %d captures -> %s" % [_captured.size(), OUTPUT_DIR])
		print("ember_round_presentation_visual_qa: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	print("ember_round_presentation_visual_qa: %d FAILED" % _failures.size())
	quit(1)
