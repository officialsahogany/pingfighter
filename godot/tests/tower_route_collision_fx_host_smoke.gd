extends SceneTree

# 탑 경로 픽업 파열·도착 섬광 가산 합성 — 코덱스 리뷰 관찰(67b98d41e) 후속(2026-09-19).
# 즉시 드로우 캔버스의 material 교체는 명령별로 적용되지 않으므로(솟구침 P2 와 같은 결함) halo/piece 재질을 들고 있는
# 전용 호스트 레이어가 그린다. 계약: 렌더러는 캔버스 material 을 바꾸지 않고 halo/piece 를 분리 제공한다; 호스트는 지도
# 국면 스코프에 붙고, 두 레이어가 각 재질을 들며, ROUTE_AIM sync 에서만 살고, 모델이 없거나 다른 국면이면 내려간다;
# 경로 표현 렌더러는 호스트가 트리에 있으면 즉시 드로우 대신 호스트를 sync 하고 보상 문구만 즉시 드로우한다.
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd")
const Host := preload("res://scripts/tower_ascent/tower_route_collision_fx_host.gd")
const RoutePresentation := preload("res://scripts/tower_ascent/tower_route_presentation_renderer.gd")
const FlowRenderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const Registry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")

var _failures: Array[String] = []


class FakeFlow extends RefCounted:
	var pickup_models: Array = []
	var arrival_model: Dictionary = {}
	func get_route_pickup_feedback_draw_models() -> Array:
		return pickup_models
	func get_route_arrival_flash_visual_model() -> Dictionary:
		return arrival_model


class RecorderCanvas extends RefCounted:
	var draw_calls := 0
	var outline_circle_calls := 0
	func draw_circle(_c: Vector2, _r: float, _color: Color, filled: bool = true, _w: float = -1.0) -> void:
		draw_calls += 1
		if not filled:
			outline_circle_calls += 1
	func draw_polygon(_p: PackedVector2Array, _c: PackedColorArray) -> void:
		draw_calls += 1
	func draw_colored_polygon(_p: PackedVector2Array, _c: Color) -> void:
		draw_calls += 1
	func draw_line(_a: Vector2, _b: Vector2, _c: Color, _w: float = -1.0) -> void:
		draw_calls += 1
	func draw_rect(_r: Rect2, _c: Color, _f: bool = true, _w: float = -1.0) -> void:
		draw_calls += 1


func _pickup_models() -> Array:
	var models: Array = []
	for index in range(3):
		models.append({
			"id": index,
			"kind": "gold" if index % 2 == 0 else "muhon",
			"center": Vector2(200.0 + 120.0 * index, 300.0),
			"progress": 0.3,
			"alpha": 1.0,
			"flare_radius": 10.0,
			"fragments": [{"position": Vector2(210.0, 305.0), "size": 4.0, "rotation": 0.4, "shape_variant": index % 2}],
			"sparkles": [{"position": Vector2(190.0, 290.0), "size": 3.0, "twinkle_phase": 0.2}],
		})
	return models


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_renderer_contract()
	await _host_contract()
	await _presentation_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("tower_route_collision_fx_host_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _renderer_contract() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd")
	_expect(not source.contains("canvas.material =") and not source.contains("previous_material"), "the renderer never swaps a canvas material inside draw")
	for name in ["func draw_pickup_halo_layer(", "func draw_pickup_piece_layer(", "func draw_arrival_halo_layer(", "func draw_arrival_piece_layer(", "static func peek_halo_material(", "static func peek_piece_material("]:
		_expect(source.contains(name), "renderer exposes " + name)
	Renderer.prewarm_assets()
	_expect(Renderer.peek_halo_material() != null and Renderer.peek_piece_material() != null and Renderer.peek_halo_material() != Renderer.peek_piece_material(), "halo and piece materials are two distinct prewarmed materials")
	var renderer: Object = Renderer.new()
	var recorder := RecorderCanvas.new()
	var fragments: int = renderer.draw_pickup_events(recorder, _pickup_models())
	_expect(fragments == 3 and str(renderer.get_debug_snapshot().get("path", "")) == "fallback" and recorder.draw_calls > 0, "non-node canvases still take the fallback path (%d fragments)" % fragments)


func _host_contract() -> void:
	var canvas := Node2D.new()
	canvas.name = "RouteCollisionSealCanvas"
	root.add_child(canvas)
	var presentation: Object = FlowRenderer.new()._route_presentation
	var host: Node = presentation.prewarm_route_collision_fx_host(canvas)
	_expect(host != null and host.is_inside_tree() and Registry.is_map_phase_scope(host.get_parent()) and Registry.find_host(canvas, Host.HOST_NAME) == host, "route entry prewarm attaches the host to the map-phase scope")
	if host == null:
		return
	var status: Dictionary = host.get_debug_status()
	_expect(bool(status.children_built) and bool(status.halo_material_ok) and bool(status.piece_material_ok) and bool(status.playfield_clip_ok) and bool(status.interpolation_off) and int(status.z_index) == Host.Z_INDEX and not bool(status.host_visible), "prewarmed host: clip + halo/piece material layers, z 10, interpolation off, hidden (%s)" % str(status))
	var renderer: Object = Renderer.new()
	host.sync(renderer, _pickup_models(), {"active": true, "position": Vector2(400.0, 300.0), "draw_radius": 30.0, "progress": 0.2, "strength": 1.0, "ray_rotation": 0.1, "particles": [{"position": Vector2(410.0, 300.0), "size": 3.0, "rotation": 0.0}]}, {"game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "width": 1334.0})
	_expect(host.visible and host.position == Vector2(40.0, 20.0) and host.scale == Vector2(1.5, 1.5) and host.process_mode == Node.PROCESS_MODE_INHERIT, "a live sync places the host on the route playfield transform and shows it")
	await process_frame
	await process_frame
	status = host.get_debug_status()
	_expect(int(status.halo_draw_count) >= 1 and int(status.piece_draw_count) >= 1 and int(status.halo_last_drawn) == 3 * 2 + 2 and int(status.piece_last_drawn) > 3 * 2, "both layers drew: halo = 2 glows per event + 2 arrival glows, piece = bursts/cores/glints/fragments/sparkles (%s)" % str(status))
	host.sync(renderer, [], {}, {"game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "width": 1334.0})
	_expect(not host.visible and not bool(host.get_debug_status().halo_has_renderer), "no live model lowers the host and drops the renderer reference")
	host.sync(renderer, _pickup_models(), {}, {"game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "width": 1334.0})
	_expect(host.visible, "a new pickup brings the host back")
	presentation.hide_route_collision_fx_host()
	_expect(not host.visible, "leaving ROUTE_AIM (flow renderer draw) lowers the host")
	host.sync(renderer, _pickup_models(), {}, {"game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "width": 1334.0})
	Registry.suspend_from_canvas(canvas)
	_expect(not host.visible, "event-combat suspend tears the host down")
	host.sync(renderer, _pickup_models(), {}, {"game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "width": 1334.0})
	_expect(host.visible and host.is_visible_in_tree(), "after the suspend the map-phase scope still shows a re-synced host on the route")
	Registry.resume_from_canvas(canvas)
	var flow_source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
	var draw_start := flow_source.find("func draw(canvas: CanvasItem, flow: Object")
	_expect(draw_start >= 0 and flow_source.find("_route_presentation.hide_route_collision_fx_host()", draw_start) > draw_start and flow_source.find("_route_presentation.hide_route_collision_fx_host()", draw_start) < flow_source.find("if phase_name == \"NODE_MODAL\":", draw_start), "flow renderer draw lowers the host on every non-ROUTE_AIM phase before dispatching")
	var progress_source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(progress_source.contains("_renderer.prewarm_route_collision_fx_host(_active_owner)"), "route entry prewarms the host outside the draw path")
	Registry.tear_down_from_canvas(canvas, true)
	canvas.queue_free()
	await process_frame


func _presentation_contract() -> void:
	var canvas := Node2D.new()
	canvas.name = "RouteCollisionPresentationCanvas"
	root.add_child(canvas)
	var presentation: Object = FlowRenderer.new()._route_presentation
	var flow := FakeFlow.new()
	flow.pickup_models = _pickup_models()
	_expect(not presentation._sync_route_collision_fx_host(canvas, flow, 1334.0), "without a prewarmed host the first frame falls back to the immediate draw (deferred attach)")
	await process_frame
	_expect(presentation._sync_route_collision_fx_host(canvas, flow, 1334.0), "once attached the presentation syncs the host instead of drawing")
	var host: Node = presentation.get_route_collision_fx_host()
	_expect(host != null and host.visible and host.is_inside_tree() and host.scale.x > 0.0, "synced host is live on the route")
	var recorder := RecorderCanvas.new()
	var fragments: int = presentation.debug_draw_route_pickup_feedback(recorder, flow)
	_expect(fragments == 3 and recorder.draw_calls > 0, "debug/recorder canvases keep the immediate path (%d fragments)" % fragments)
	var presentation_source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_route_presentation_renderer.gd")
	var aim_start := presentation_source.find("func _draw_route_aim(")
	_expect(aim_start >= 0 and presentation_source.find("if canvas is Node and _sync_route_collision_fx_host(canvas as Node, flow, width):", aim_start) > aim_start and presentation_source.find("_draw_route_pickup_reward_text(canvas, flow)", aim_start) > aim_start, "route aim syncs the host and keeps only the reward text on the immediate canvas")
	Registry.tear_down_from_canvas(canvas, true)
	canvas.queue_free()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
