extends SceneTree

# 피드백23-E1 시각 QA 캡처. 실제 pillar 렌더러를 CanvasItem `_draw` 로 관통시켜
# 활주(플레이어/보스)·기력 구슬을 채움 1 / 0.5 / 0, fast LOD, 출렁임 프레임으로
# 찍고 before/after 대조 한 장을 만든다.
#
# before 는 셰이더 호스트를 컨텍스트에서 빼서(= 기존 CPU 폴백 경로) 같은
# 렌더러로 찍는다. 창 반경 상수까지 옛 값으로 되돌리지는 않으므로, 이 대조는
# "액체 표현 before/after" 이고 창 확장은 표에 실측치로 따로 싣는다.

const PillarOrbLiquidFxHost := preload("res://scripts/hud/pillar_orb_liquid_fx_host.gd")
const PillarOrbLiquidRouteReceipt := preload("res://scripts/hud/pillar_orb_liquid_route_receipt.gd")
const PillarDashOrbRenderer := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const PillarGaugeOrbRenderer := preload("res://scripts/hud/pillar_gauge_orb_renderer.gd")
const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleCoreTexturePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")

const OUTPUT_DIR := "res://.tmp/feedback23_e_orb_liquid"
# 지시문 캡처 규격.
const CAPTURE_SIZE := Vector2i(2020, 1246)
const ORB_RADIUS := 210.0

var _failures: Array[String] = []
var _rows: Array[String] = []


class OrbProbe:
	extends Node2D

	var dash_renderer: Object = null
	var gauge_renderer: Object = null
	var liquid_host: Node = null
	var entries: Array = []
	var completed := false

	func _draw() -> void:
		if liquid_host != null and liquid_host.has_method("begin_frame"):
			liquid_host.begin_frame()
		for entry_variant in entries:
			var entry: Dictionary = entry_variant
			var center: Vector2 = entry.get("center", Vector2.ZERO)
			var radius: float = float(entry.get("radius", 210.0))
			var context: Dictionary = entry.get("context", {})
			var t: float = float(entry.get("t", 1.0))
			if str(entry.get("kind", "dash")) == "gauge":
				gauge_renderer.draw(self, center, radius, t, radius / 55.0, context)
			else:
				dash_renderer.draw(self, center, radius, t, radius / 55.0, context)
		if liquid_host != null and liquid_host.has_method("end_frame"):
			liquid_host.end_frame()
		completed = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	PillarOrbLiquidFxHost.prewarm_assets()

	# 1) 채움 3단 x (플레이어 활주 / 보스 활주 / 기력)
	await _capture_fill_matrix("shader", true, 1.0)
	# 2) 같은 배치를 CPU 폴백 경로로 (before)
	await _capture_fill_matrix("cpu", false, 1.0)
	# 3) fast LOD (BattleRenderQuality 가 실제로 보고하는 티어)
	await _capture_fill_matrix("fastlod", true, 0.58)
	# 4) 출렁임 프레임: 채움이 뚝 떨어진 직후
	await _capture_slosh()

	# 큐에 쌓인 free 가 실제로 처리돼야 종료 시 RID 누수 보고가 나오지 않는다.
	for _settle: int in range(4):
		await process_frame
	for row in _rows:
		print(row)
	if _failures.is_empty():
		print("feedback23_e_orb_liquid_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _capture_fill_matrix(tag: String, with_shader: bool, hud_lod_scale: float) -> void:
	for fill_ratio: float in [1.0, 0.5, 0.0]:
		var image: Image = await _render_once(
			_build_entries(fill_ratio, hud_lod_scale),
			with_shader,
			1.0
		)
		var name := "orb_%s_fill%02d.png" % [tag, int(round(fill_ratio * 100.0))]
		_save(image, name)


func _capture_slosh() -> void:
	# 점화는 _render_once 안에서 한다 (prime_fill). 여기서 별도 호스트를 만들어
	# 동기 해제하려던 초판은 "Attempted to free a locked object" 를 냈다.
	var image: Image = await _render_once(_build_entries(0.45, 1.0), true, 0.06, 1.0)
	_save(image, "orb_slosh_frame.png")


func _build_entries(fill_ratio: float, hud_lod_scale: float) -> Array:
	var atlas: Texture2D = ProjectResourceLoader.load_imported_texture(
		BattleCoreTexturePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH,
		"Missing dash-orb state atlas at %s",
		"Failed to load dash-orb state atlas at %s"
	)
	var frame: Texture2D = ProjectResourceLoader.load_imported_texture(
		BattleCoreTexturePaths.DASH_TOKEN_FRAME_TEXTURE_PATH,
		"Missing dash token frame at %s",
		"Failed to load dash token frame at %s"
	)
	var drawer := PillarOrbDrawer.new()
	var columns := [
		Vector2(CAPTURE_SIZE.x * 0.20, CAPTURE_SIZE.y * 0.5),
		Vector2(CAPTURE_SIZE.x * 0.50, CAPTURE_SIZE.y * 0.5),
		Vector2(CAPTURE_SIZE.x * 0.80, CAPTURE_SIZE.y * 0.5),
	]
	return [
		{
			"kind": "dash",
			"center": columns[0],
			"radius": ORB_RADIUS,
			"t": 1.0,
			"context": _dash_context(drawer, atlas, 0, fill_ratio, hud_lod_scale, "player_dash"),
		},
		{
			"kind": "dash",
			"center": columns[1],
			"radius": ORB_RADIUS,
			"t": 1.0,
			"context": _dash_context(drawer, atlas, 1, fill_ratio, hud_lod_scale, "boss_dash"),
		},
		{
			"kind": "gauge",
			"center": columns[2],
			"radius": ORB_RADIUS,
			"t": 1.0,
			"context": {
				"pillar_drawer": drawer,
				"frame_width_base": 10.0,
				"gauge_value": 500.0 * fill_ratio,
				"gauge_max": 500.0,
				"frame_texture": frame,
				"hud_lod_scale": hud_lod_scale,
			},
		},
	]


func _dash_context(
	drawer: Object,
	atlas: Texture2D,
	row: int,
	fill_ratio: float,
	hud_lod_scale: float,
	slot_key: String
) -> Dictionary:
	return {
		"pillar_drawer": drawer,
		"frame_width_base": 10.0,
		# 아틀라스 열이 채움에 따라 바뀌지 않도록 tokens 를 고정하고 충전
		# 진행도로만 채움을 만든다 (씰과 같은 규약).
		"tokens": 0,
		"max_tokens": 1,
		"charge_progress": fill_ratio,
		"state_atlas_texture": atlas,
		"state_atlas_row": row,
		"orb_liquid_slot_key": slot_key,
		"hud_lod_scale": hud_lod_scale,
		"show_count_text": true,
		"show_half_label": false,
		"dash_active": true,
	}


func _render_once(
	entries: Array,
	with_shader: bool,
	t: float,
	prime_fill: float = -1.0
) -> Image:
	var viewport := SubViewport.new()
	viewport.size = CAPTURE_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	# HUD 필러의 어두운 바탕을 흉내 내 발광이 실제처럼 읽히게 한다.
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.055, 0.040, 0.062, 1.0)
	backdrop.size = Vector2(CAPTURE_SIZE)
	viewport.add_child(backdrop)

	var host: Node2D = null
	if with_shader:
		host = PillarOrbLiquidFxHost.new()
		viewport.add_child(host)
	var probe := OrbProbe.new()
	probe.dash_renderer = PillarDashOrbRenderer.new()
	probe.gauge_renderer = PillarGaugeOrbRenderer.new()
	probe.liquid_host = host
	probe.entries = entries
	for entry_variant in entries:
		var entry: Dictionary = entry_variant
		var context: Dictionary = entry.get("context", {})
		context["orb_liquid_fx_host"] = host
	viewport.add_child(probe)

	if prime_fill >= 0.0 and host != null:
		# 출렁임 점화: 직전 프레임을 가득 찬 상태로 기록해 둔다.
		var palette := {
			"top": Color(0.98, 0.46, 0.36, 1.0),
			"bottom": Color(0.42, 0.10, 0.12, 1.0),
			"glow": Color(1.0, 0.78, 0.70, 1.0),
		}
		host.begin_frame()
		var _p: bool = host.sync_slot("player_dash", Vector2.ZERO, ORB_RADIUS, 1.0, 0.0, palette, 1.0)
		var _q: bool = host.sync_slot("boss_dash", Vector2.ZERO, ORB_RADIUS, 1.0, 0.0, palette, 1.0)
		host.end_frame()

	probe.queue_redraw()
	for _frame: int in range(8):
		await process_frame
	var image: Image = viewport.get_texture().get_image()
	_rows.append("[capture] shader=%s completed=%s route_player=%s route_gauge=%s" % [
		with_shader,
		probe.completed,
		PillarOrbLiquidRouteReceipt.get_route("player_dash"),
		PillarOrbLiquidRouteReceipt.get_route("ki_gauge"),
	])
	probe.queue_free()
	if host != null:
		host.tear_down()
	backdrop.queue_free()
	viewport.queue_free()
	await process_frame
	return image


func _save(image: Image, file_name: String) -> void:
	if image == null or image.is_empty():
		_failures.append("capture %s produced no image" % file_name)
		return
	var path := "%s/%s" % [OUTPUT_DIR, file_name]
	var err := image.save_png(ProjectSettings.globalize_path(path))
	if err != OK:
		_failures.append("capture %s failed to save (%d)" % [file_name, err])
		return
	_rows.append("[saved] %s %dx%d" % [file_name, image.get_width(), image.get_height()])
