extends SceneTree

# 피드백23-E2 씰: 층 제목 등장 / 소멸 모션 (배치 D 크롬 위 재구성).
#
# 검사 축
#   1) FB2-9 계약: 2.0초 · 알파 곡선을 카탈로그와 공유 · 스윕은 유지 구간 안
#   2) 진행 0 / 0.2 / 0.9 / 1.0 receipt (알파 · 스케일 · 드리프트)
#   3) 스킵(progress 1.0) 전 요소 소멸 — 0.15초 조건
#   4) 축소 LOD: 원호 / 광선 / 스윕 생략, 먹 번짐과 구름 드리프트는 유지
#   5) 앵커는 배치 D 의 batch_e_anchors 에서만 나온다 (여기서 발명하지 않는다)
#   6) 구름은 D 자산이다 — 절차 대역이 없고, 예산이 자산 착지 여부를 따른다
#   7) 프리웜 소유자 부재 -> 라이브 드로우 0 (GRT-063), 베이크 비용 상한
#   8) 라이브 드로우: backdrop -> D 크롬 -> overlay 순서와 예측 예산 일치

const TowerAscentFloorRevealPresentation := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_reveal_presentation.gd"
)
const TowerAscentFloorTitleCatalog := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd"
)
const FloorTitleChrome := preload("res://scripts/tower_ascent/tower_floor_title_chrome_drawer.gd")
const TowerAscentTuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

const VIEW_RECT := Rect2(Vector2.ZERO, Vector2(1520.0, 750.0))
const TARGET_FLOOR := 2
# backdrop 먹 2(번짐 겹 포함) + 원호 2 + 광선 4 = 8, overlay 구름 4 + 스윕 1 = 5.
const MAX_DRAW_CALLS := 13

var _failures: Array[String] = []


# 실제 CanvasItem `_draw` 안에서 세 층을 생산 순서대로 돌리는 프로브.
class PresentationProbeCanvas:
	extends Node2D

	var presentation: Object = null
	var chrome: Object = null
	var anchors: Dictionary = {}
	var visual: Dictionary = {}
	var progress := 0.5
	var reduced_lod := false
	var backdrop_model: Dictionary = {}
	var overlay_model: Dictionary = {}
	var order: Array[String] = []
	var completed := false

	func _draw() -> void:
		order.clear()
		if presentation != null:
			backdrop_model = presentation.draw_backdrop(self, anchors, progress, reduced_lod)
			order.append("backdrop")
		if chrome != null:
			chrome.draw(self, VIEW_RECT, visual)
			order.append("chrome")
		if presentation != null:
			overlay_model = presentation.draw_overlay(self, anchors, progress, reduced_lod)
			order.append("overlay")
		completed = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_contract_constants()
	_verify_anchor_ownership()
	_verify_timeline_receipts()
	_verify_skip_and_completion()
	_verify_reduced_lod_branch()
	_verify_cloud_asset_ownership()
	await _verify_live_draw_order_and_budget()
	if _failures.is_empty():
		print("floor_reveal_presentation_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# ---- 1) FB2-9 계약 ---------------------------------------------------------
func _verify_contract_constants() -> void:
	_expect(
		is_equal_approx(TowerAscentTuning.TEMP_MAP_FLOOR_REVEAL_SEC, 2.0),
		"FB2-9: the floor reveal must stay a 2.0s single-shot"
	)
	# 글자 알파(배치 D 가 그린다)와 모션이 갈라지지 않도록 같은 상수를 참조한다.
	_expect(
		is_equal_approx(
			TowerAscentFloorRevealPresentation.INTRO_END,
			TowerAscentFloorTitleCatalog.TITLE_FADE_IN_END
		),
		"the motion intro must reuse the catalog fade-in boundary"
	)
	_expect(
		is_equal_approx(
			TowerAscentFloorRevealPresentation.HOLD_END,
			TowerAscentFloorTitleCatalog.TITLE_HOLD_END
		),
		"the motion hold must reuse the catalog hold boundary"
	)
	_expect(
		(
			TowerAscentFloorRevealPresentation.SWEEP_START > TowerAscentFloorRevealPresentation.INTRO_END
			and TowerAscentFloorRevealPresentation.SWEEP_END < TowerAscentFloorRevealPresentation.HOLD_END
		),
		"the gold sweep must stay inside the hold window"
	)


# ---- 5) 앵커 소유권 --------------------------------------------------------
func _verify_anchor_ownership() -> void:
	var chrome := FloorTitleChrome.new()
	chrome.prewarm_assets()
	var layout: Dictionary = chrome.build_layout(VIEW_RECT, TARGET_FLOOR)
	_expect(not layout.is_empty(), "batch D must produce a floor-title layout")
	if layout.is_empty():
		return
	var anchors: Dictionary = TowerAscentFloorRevealPresentation.anchors_from_chrome_layout(layout)
	_expect(not anchors.is_empty(), "the motion layer must accept batch D's batch_e_anchors")
	for key: String in ["center", "seal_center", "plate_rect"]:
		_expect(anchors.has(key), "batch_e_anchors must carry %s" % key)
	if anchors.has("plate_rect"):
		var plate: Rect2 = anchors["plate_rect"]
		_expect(plate.has_area(), "the plate anchor must have area")
		# 앵커는 D 가 소유한다: 모션이 자체 계산으로 갈라지지 않는지 못박는다.
		_expect(
			plate == layout.get("plate", Rect2()),
			"the motion plate anchor must be batch D's plate rect verbatim"
		)
		_expect(
			anchors.get("center", Vector2.ZERO) == plate.get_center(),
			"the motion centre must be batch D's plate centre"
		)
	# 빈 레이아웃(자산 미로드 / 미지원 층)에서는 앵커도 비어야 한다.
	_expect(
		TowerAscentFloorRevealPresentation.anchors_from_chrome_layout({}).is_empty(),
		"an empty chrome layout must yield no motion anchors"
	)


# ---- 2) 진행별 receipt -----------------------------------------------------
func _verify_timeline_receipts() -> void:
	var start := TowerAscentFloorRevealPresentation.build_timeline_model(0.0)
	_expect(str(start.get("phase", "")) == "intro", "progress 0.0 should report the intro phase")
	_expect(float(start.get("ink_alpha", 1.0)) <= 0.001, "the ink wash must start unrevealed")
	_expect(float(start.get("ink_scale", 1.0)) < 0.80, "the ink wash must start contracted")
	_expect(float(start.get("cloud_drift", 0.0)) > 0.90, "drift clouds must start off to the sides")

	var early := TowerAscentFloorRevealPresentation.build_timeline_model(0.2)
	_expect(str(early.get("phase", "")) == "hold", "progress 0.2 should already be holding")
	_expect(float(early.get("ink_alpha", 0.0)) > 0.99, "the ink wash must be full once the intro ends")
	_expect(is_equal_approx(float(early.get("ink_scale", 0.0)), 1.0), "the revealed wash must settle at anchor scale")
	_expect(float(early.get("arc_alpha", 0.0)) > 0.99, "the gold arcs must be fully open during the hold")
	_expect(
		float(early.get("arc_rotation_a", 0.0)) > 0.0 and float(early.get("arc_rotation_b", 0.0)) < 0.0,
		"the two arcs must rotate in opposite directions"
	)
	_expect(float(early.get("cloud_drift", 1.0)) < 0.10, "drift clouds must have arrived by the hold")

	var late := TowerAscentFloorRevealPresentation.build_timeline_model(0.9)
	_expect(str(late.get("phase", "")) == "outro", "progress 0.9 should report the outro phase")
	_expect(
		float(late.get("ink_alpha", 1.0)) < float(early.get("ink_alpha", 0.0)),
		"the ink wash must fade during the outro"
	)
	_expect(float(late.get("ink_scale", 0.0)) > 1.0, "the wash must bleed outward as it dissolves")
	_expect(
		float(late.get("arc_scale", 1.0)) < float(early.get("arc_scale", 0.0)),
		"the arcs must contract as they leave"
	)
	_expect(
		float(late.get("cloud_drift", 0.0)) > float(early.get("cloud_drift", 0.0)),
		"drift clouds must scatter outward during the outro"
	)
	_expect(
		float(early.get("sweep_alpha", -1.0)) >= 0.0 and float(late.get("sweep_alpha", 1.0)) <= 0.001,
		"the gold sweep must not repeat after the hold"
	)
	var sweep_mid := TowerAscentFloorRevealPresentation.build_timeline_model(
		(TowerAscentFloorRevealPresentation.SWEEP_START + TowerAscentFloorRevealPresentation.SWEEP_END) * 0.5
	)
	_expect(float(sweep_mid.get("sweep_alpha", 0.0)) > 0.5, "the gold sweep must peak inside its window")


# ---- 3) 스킵 -> 전부 소멸 --------------------------------------------------
func _verify_skip_and_completion() -> void:
	var done := TowerAscentFloorRevealPresentation.build_timeline_model(1.0)
	_expect(str(done.get("phase", "")) == "done", "progress 1.0 should report the finished phase")
	for key: String in ["ink_alpha", "arc_alpha", "ray_alpha", "cloud_alpha", "sweep_alpha"]:
		_expect(
			float(done.get(key, 1.0)) <= 0.001,
			"skip / completion must leave %s at zero, got %.4f" % [key, float(done.get(key, 1.0))]
		)
	_expect(
		int(done.get("draw_calls", 1)) == 0,
		"a finished reveal must predict no motion draws, got %s" % done.get("draw_calls", "<none>")
	)


# ---- 4) 축소 LOD -----------------------------------------------------------
func _verify_reduced_lod_branch() -> void:
	var full := TowerAscentFloorRevealPresentation.build_timeline_model(0.4, false)
	var reduced := TowerAscentFloorRevealPresentation.build_timeline_model(0.4, true)
	for key: String in ["arc_alpha", "ray_alpha", "sweep_alpha"]:
		_expect(float(reduced.get(key, 1.0)) <= 0.001, "reduced LOD must drop %s" % key)
	# 먹 번짐과 구름 드리프트는 유지 (UI-004 축소 변형).
	_expect(
		is_equal_approx(float(reduced.get("ink_alpha", 0.0)), float(full.get("ink_alpha", -1.0))),
		"reduced LOD must keep the ink bleed reveal"
	)
	_expect(
		is_equal_approx(float(reduced.get("cloud_alpha", 0.0)), float(full.get("cloud_alpha", -1.0))),
		"reduced LOD must keep the cloud drift"
	)
	_expect(
		int(reduced.get("backdrop_draw_calls", 999)) < int(full.get("backdrop_draw_calls", 0)),
		"reduced LOD must drop the arc / ray draws from the backdrop budget"
	)


# ---- 6) 구름은 배치 D 자산 -------------------------------------------------
func _verify_cloud_asset_ownership() -> void:
	TowerAscentFloorRevealPresentation.prewarm_assets()
	var snapshot: Dictionary = TowerAscentFloorRevealPresentation.build_prewarm_snapshot()
	_expect(
		bool(snapshot.get("cloud_ready", false)),
		"the motion layer must pick up batch D's approved cloud art, got %s" % snapshot
	)
	_expect(
		int(snapshot.get("cloud_count", 0)) == TowerAscentFloorRevealPresentation.CLOUD_ASSET_KEYS.size(),
		"all three batch-D clouds must load"
	)
	# 자산 경로가 실제 D 디렉터리를 가리키는지 (절차 대역 폐기 확인).
	for key: String in TowerAscentFloorRevealPresentation.CLOUD_ASSET_KEYS:
		var path := "%s%s_imagegen_c01.png" % [
			TowerAscentFloorRevealPresentation.CLOUD_ASSET_ROOT, key
		]
		_expect(FileAccess.file_exists(path), "batch D cloud asset must exist: %s" % path)
	var model := TowerAscentFloorRevealPresentation.build_timeline_model(0.4)
	_expect(
		int(model.get("cloud_draw_calls", -1)) == TowerAscentFloorRevealPresentation.DRIFT_CLOUD_COUNT,
		"the cloud budget must follow the loaded batch-D art, got %s" % model.get("cloud_draw_calls", "<none>")
	)


# ---- 7 + 8) 프리웜 소유자 · 라이브 순서 · 예산 ------------------------------
func _verify_live_draw_order_and_budget() -> void:
	var chrome := FloorTitleChrome.new()
	chrome.prewarm_assets()
	var layout: Dictionary = chrome.build_layout(VIEW_RECT, TARGET_FLOOR)
	var anchors: Dictionary = TowerAscentFloorRevealPresentation.anchors_from_chrome_layout(layout)
	var visual := {"active": true, "target_floor": TARGET_FLOOR, "progress": 0.4}

	# 역방향 먼저: 프리웜 소유자를 부트 플랜에서 뺀 상태에서 라이브 드로우가
	# 정말 0 을 내는지 본다 (GRT-063). 이 레그가 없으면 아래 GREEN 이 공허하다.
	TowerAscentFloorRevealPresentation.reset_prewarm_for_test()
	var cold: Dictionary = await _run_probe(chrome, anchors, visual, 0.4, false)
	_expect(bool(cold.get("completed", false)), "the cold probe must traverse the live draw callback")
	_expect(
		(cold.get("backdrop_model", {}) as Dictionary).is_empty()
			and (cold.get("overlay_model", {}) as Dictionary).is_empty(),
		"a motion layer with no boot prewarm owner must issue no draws"
	)
	_expect(
		(cold.get("order", []) as Array).size() == 3,
		"the chrome must still draw even when the motion layer is cold, got %s" % str(cold.get("order", []))
	)

	TowerAscentFloorRevealPresentation.prewarm_assets()
	var warm: Dictionary = await _run_probe(chrome, anchors, visual, 0.4, false)
	_expect(bool(warm.get("completed", false)), "the warm probe must traverse the live draw callback")
	var order: Array = warm.get("order", [])
	_expect(
		order.size() == 3 and str(order[0]) == "backdrop" and str(order[1]) == "chrome" and str(order[2]) == "overlay",
		"draw order must be backdrop -> batch D chrome -> overlay, got %s" % str(order)
	)
	var backdrop: Dictionary = warm.get("backdrop_model", {})
	var overlay: Dictionary = warm.get("overlay_model", {})
	_expect(not backdrop.is_empty() and not overlay.is_empty(), "both motion layers must report a model")
	var backdrop_actual := int(backdrop.get("backdrop_draw_calls_actual", -1))
	var overlay_actual := int(overlay.get("overlay_draw_calls_actual", -1))
	_expect(backdrop_actual > 0, "the backdrop must issue draws at the hold phase, got %d" % backdrop_actual)
	_expect(overlay_actual > 0, "the overlay must issue draws at the hold phase, got %d" % overlay_actual)
	_expect(
		backdrop_actual == int(backdrop.get("backdrop_draw_calls", -2)),
		"predicted backdrop budget must match the live path (%d vs %d)" % [
			int(backdrop.get("backdrop_draw_calls", -2)), backdrop_actual
		]
	)
	_expect(
		overlay_actual == int(overlay.get("overlay_draw_calls", -2)),
		"predicted overlay budget must match the live path (%d vs %d)" % [
			int(overlay.get("overlay_draw_calls", -2)), overlay_actual
		]
	)
	_expect(
		backdrop_actual + overlay_actual <= MAX_DRAW_CALLS,
		"the motion layer must stay inside its %d draw-call budget, got %d" % [
			MAX_DRAW_CALLS, backdrop_actual + overlay_actual
		]
	)

	# 완료 프레임은 모션이 아무것도 내지 않는다 (크롬은 자체 계약대로).
	var finished: Dictionary = await _run_probe(chrome, anchors, visual, 1.0, false)
	var finished_backdrop: Dictionary = finished.get("backdrop_model", {})
	var finished_overlay: Dictionary = finished.get("overlay_model", {})
	_expect(
		int(finished_backdrop.get("backdrop_draw_calls_actual", -1)) == 0
			and int(finished_overlay.get("overlay_draw_calls_actual", -1)) == 0,
		"a finished reveal must issue no motion draws"
	)

	var snapshot: Dictionary = TowerAscentFloorRevealPresentation.build_prewarm_snapshot()
	# GRT-042: 프리웜이 전환 프레임을 먹지 않도록 베이크 비용에 상한을 건다.
	_expect(
		int(snapshot.get("bake_pixels", 1 << 30)) <= 130000,
		"the motion fragment bake should stay under 130k pixels, got %d" % int(snapshot.get("bake_pixels", -1))
	)
	_expect(
		int(snapshot.get("bake_usec", 1 << 30)) <= 250000,
		"the motion boot bake should stay under 250ms, got %d us" % int(snapshot.get("bake_usec", -1))
	)
	print("floor_reveal_presentation_smoke: bake_pixels=%d bake_usec=%d backdrop=%d overlay=%d clouds=%s" % [
		int(snapshot.get("bake_pixels", -1)),
		int(snapshot.get("bake_usec", -1)),
		backdrop_actual,
		overlay_actual,
		snapshot.get("cloud_ready", false),
	])


func _run_probe(
	chrome: Object,
	anchors: Dictionary,
	visual: Dictionary,
	progress: float,
	reduced_lod: bool
) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(760, 400)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var probe := PresentationProbeCanvas.new()
	probe.presentation = TowerAscentFloorRevealPresentation.new()
	probe.chrome = chrome
	probe.anchors = anchors
	probe.visual = visual.duplicate()
	probe.visual["progress"] = progress
	probe.progress = progress
	probe.reduced_lod = reduced_lod
	viewport.add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	# 노드를 들고 나가지 않는다. 프로브를 살려 두면 종료 시 고아 노드로 잡힌다.
	var snapshot := {
		"completed": probe.completed,
		"order": Array(probe.order),
		"backdrop_model": probe.backdrop_model.duplicate(true),
		"overlay_model": probe.overlay_model.duplicate(true),
	}
	probe.queue_free()
	viewport.queue_free()
	await process_frame
	return snapshot


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
