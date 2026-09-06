extends SceneTree

# 피드백23-E2 시각 QA 캡처 (배치 D 크롬 위 재구성).
#
# 생산과 같은 세 층을 같은 순서로 그린다:
#   backdrop(먹 번짐 · 금박 원호 · 십자 광선)
#   -> tower_floor_title_chrome_drawer.draw  (배치 D 명판 / 인장 / 구름 / 글자)
#   -> overlay(구름 드리프트 · 금박 하이라이트 스윕)
#
# 앵커는 D 의 build_layout(...)["batch_e_anchors"] 를 그대로 쓰므로 좌표가
# 라이브와 일치한다. 지도 오버레이 전체를 띄우지 않는 이유는 런 상태와 카메라
# 모델 전부가 필요해 캡처가 그 배선에 종속되기 때문이다.

const TowerAscentFloorRevealPresentation := preload(
	"res://scripts/tower_ascent/tower_ascent_floor_reveal_presentation.gd"
)
const FloorTitleChrome := preload("res://scripts/tower_ascent/tower_floor_title_chrome_drawer.gd")

const OUTPUT_DIR := "res://.tmp/feedback23_e_floor_title"
const CAPTURE_SIZE := Vector2i(2020, 1246)
const TARGET_FLOOR := 2
# 지도 종이 바탕 근사 — 실제 지도 위 대비를 보기 위한 캡처용 배경.
const PAPER := Color(0.886, 0.855, 0.780, 1.0)

var _failures: Array[String] = []
var _rows: Array[String] = []


class TitleProbe:
	extends Node2D

	var presentation: Object = null
	var chrome: Object = null
	var anchors: Dictionary = {}
	var visual: Dictionary = {}
	var progress := 0.5
	var reduced_lod := false
	var view_rect := Rect2()
	var backdrop_model: Dictionary = {}
	var overlay_model: Dictionary = {}
	var completed := false

	func _draw() -> void:
		if presentation != null and not anchors.is_empty():
			backdrop_model = presentation.draw_backdrop(self, anchors, progress, reduced_lod)
		if chrome != null:
			chrome.draw(self, view_rect, visual)
		if presentation != null and not anchors.is_empty():
			overlay_model = presentation.draw_overlay(self, anchors, progress, reduced_lod)
		completed = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	var snapshot: Dictionary = TowerAscentFloorRevealPresentation.prewarm_assets()
	_rows.append("[prewarm] %s" % snapshot)
	if not bool(snapshot.get("cloud_ready", false)):
		_failures.append("batch D cloud art must be available for the E2 capture")

	# 지시문 요구 4장. progress = 초 / 2.0.
	var beats := [
		{"name": "intro_0150ms", "progress": 0.15 / 2.0, "lod": false},
		{"name": "hold", "progress": 0.42, "lod": false},
		{"name": "outro_0300ms_before_end", "progress": (2.0 - 0.30) / 2.0, "lod": false},
		{"name": "reduced_lod_hold", "progress": 0.42, "lod": true},
	]
	for beat_variant in beats:
		var beat: Dictionary = beat_variant
		var image: Image = await _render_once(float(beat["progress"]), bool(beat["lod"]))
		_save(image, "floor_title_%s.png" % str(beat["name"]))

	# 큐에 쌓인 free 가 처리돼야 종료 시 RID 누수 보고가 나오지 않는다.
	for _settle: int in range(4):
		await process_frame
	for row in _rows:
		print(row)
	if _failures.is_empty():
		print("feedback23_e_floor_title_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _render_once(progress: float, reduced_lod: bool) -> Image:
	var viewport := SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var backdrop := ColorRect.new()
	backdrop.color = PAPER
	backdrop.size = Vector2(CAPTURE_SIZE)
	viewport.add_child(backdrop)

	var view_rect := Rect2(Vector2.ZERO, Vector2(CAPTURE_SIZE))
	var chrome := FloorTitleChrome.new()
	chrome.prewarm_assets()
	var layout: Dictionary = chrome.build_layout(view_rect, TARGET_FLOOR)
	var anchors: Dictionary = TowerAscentFloorRevealPresentation.anchors_from_chrome_layout(layout)
	if anchors.is_empty():
		_failures.append("batch D layout produced no anchors at progress %.3f" % progress)

	var probe := TitleProbe.new()
	probe.presentation = TowerAscentFloorRevealPresentation.new()
	probe.chrome = chrome
	probe.anchors = anchors
	probe.visual = {"active": true, "target_floor": TARGET_FLOOR, "progress": progress}
	probe.progress = progress
	probe.reduced_lod = reduced_lod
	probe.view_rect = view_rect
	viewport.add_child(probe)
	probe.queue_redraw()
	for _frame: int in range(4):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	if not probe.completed:
		_failures.append("floor-title probe did not traverse _draw at progress %.3f" % progress)
	_rows.append("[capture] progress=%.3f lod=%s backdrop=%s overlay=%s" % [
		progress,
		reduced_lod,
		probe.backdrop_model.get("backdrop_draw_calls_actual", "-"),
		probe.overlay_model.get("overlay_draw_calls_actual", "-"),
	])
	probe.queue_free()
	backdrop.queue_free()
	viewport.queue_free()
	await process_frame
	return image


func _save(image: Image, file_name: String) -> void:
	if image == null or image.is_empty():
		_failures.append("capture %s produced no image" % file_name)
		return
	var err := image.save_png(ProjectSettings.globalize_path("%s/%s" % [OUTPUT_DIR, file_name]))
	if err != OK:
		_failures.append("capture %s failed to save (%d)" % [file_name, err])
		return
	_rows.append("[saved] %s %dx%d" % [file_name, image.get_width(), image.get_height()])
