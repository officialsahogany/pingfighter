extends "res://scripts/core/battle_field_fx_host.gd"

# 탑 경로 픽업 파열·도착 섬광의 가산 합성 전용 호스트(코덱스 리뷰 관찰 67b98d41e → 2026-09-19).
# 즉시 드로우 캔버스에서 material 을 바꿔 그리던 방식은 명령별로 적용되지 않으므로(솟구침 P2 와 같은 결함; GRT 후보),
# halo/piece 재질을 각각 "들고 있는" 두 레이어가 렌더러의 draw_*_layer 를 호출해 그린다.
# 좌표 계약 = 경로 즉시 드로우와 같은 플레이필드 변환(position = game_offset, scale = render_scale; 경로 패스의 셰이크는 0).
# 클립 = 전장 크기 Control(GRT-045). z 10 = 플레이필드 즉시 드로우 위. 지도 국면 스코프에 붙는다(경로에서 떠야 하므로
# 이벤트 전투 복귀 suspend 가 부모를 숨기지 않는다; GRT-062 경계 tear_down 은 그대로 받는다). 경로 표현 렌더러가 프레임당
# 1회 sync 하고, ROUTE_AIM 밖 프레임(flow renderer draw)과 모델이 없는 프레임엔 내려간다. 드로우 경로 생성 없음: 노드
# 그래프는 prewarm_runtime_nodes(경로 진입 시 flow 가 호출) 가 만들고, 없으면 지연 부착 뒤 그 프레임만 즉시 드로우로 폴백.

const Renderer := preload("res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd")

const HOST_NAME := "TowerRouteCollisionFxHost"
const Z_INDEX := 10
const GAME_SIZE := Vector2(760.0, 750.0)

var _playfield_clip: Control = null
var _halo_layer: FxLayer = null
var _piece_layer: FxLayer = null
var _children_built := false
var _game_size := GAME_SIZE


# 재질을 든 실제 그리기 노드. 렌더러가 여기(self)에 명령을 낸다 → 모든 명령이 이 노드의 재질로 렌더된다.
class FxLayer extends Node2D:
	var renderer: Object = null
	var pickup_models: Array = []
	var arrival_model: Dictionary = {}
	var halo := false
	var draw_count := 0
	var last_drawn := 0

	func _draw() -> void:
		last_drawn = 0
		if renderer == null or not is_instance_valid(renderer):
			return
		draw_count += 1
		if not pickup_models.is_empty():
			last_drawn += int(
				renderer.draw_pickup_halo_layer(self, pickup_models)
				if halo
				else renderer.draw_pickup_piece_layer(self, pickup_models)
			)
		if not arrival_model.is_empty() and bool(arrival_model.get("active", false)):
			last_drawn += int(
				renderer.draw_arrival_halo_layer(self, arrival_model)
				if halo
				else renderer.draw_arrival_piece_layer(self, arrival_model)
			)


# 지도 국면 스코프에 붙는다(헤더 참조).
func attach_to_canvas(canvas: Node, deferred: bool = false) -> void:
	BattleFxRegistry.attach_map_phase_host(self, canvas, deferred)


func _ready() -> void:
	z_as_relative = false
	z_index = Z_INDEX
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_children()
	set_process(false)
	set_physics_process(false)
	set_active(false)


func prewarm_runtime_nodes() -> void:
	Renderer.prewarm_assets()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_children()
	set_active(false)


func has_runtime_nodes() -> bool:
	return _children_built


# 프레임당 1회. 살아 있는 모델이 없으면 내려간다(렌더러 참조도 끊는다).
# layout: game_offset / render_scale / width — 경로 표현 렌더러가 battle_view_layout 으로 만든다.
func sync(renderer: Object, pickup_models: Array, arrival_model: Dictionary, layout: Dictionary) -> void:
	if not _children_built:
		_build_children()
	var live: bool = (
		not pickup_models.is_empty()
		or (not arrival_model.is_empty() and bool(arrival_model.get("active", false)))
	)
	if not live or not _children_built or renderer == null:
		set_active(false)
		return
	set_active(true)
	var render_scale: float = maxf(0.01, float(layout.get("render_scale", 1.0)))
	_game_size = Vector2(float(layout.get("width", GAME_SIZE.x)), GAME_SIZE.y)
	_playfield_clip.size = _game_size
	position = _as_vector2(layout.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	scale = Vector2(render_scale, render_scale)
	_sync_layer(_halo_layer, renderer, pickup_models, arrival_model)
	_sync_layer(_piece_layer, renderer, pickup_models, arrival_model)


func set_active(enabled: bool) -> void:
	visible = enabled
	if enabled:
		# 공용 FX 베이스의 tear_down 이 process_mode 를 끈다. 재활성은 명시 복원이다.
		process_mode = Node.PROCESS_MODE_INHERIT
		if _playfield_clip != null and is_instance_valid(_playfield_clip):
			_playfield_clip.visible = true
		return
	if _playfield_clip != null and is_instance_valid(_playfield_clip):
		_playfield_clip.visible = false
	_sync_layer(_halo_layer, null, [], {})
	_sync_layer(_piece_layer, null, [], {})


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	super.tear_down(free_self)


func get_layers() -> Array[Node2D]:
	var layers: Array[Node2D] = []
	if _halo_layer != null:
		layers.append(_halo_layer)
	if _piece_layer != null:
		layers.append(_piece_layer)
	return layers


func get_debug_status() -> Dictionary:
	var clip_ok: bool = (
		_playfield_clip != null
		and is_instance_valid(_playfield_clip)
		and _playfield_clip.clip_contents
		and _playfield_clip.size.is_equal_approx(_game_size)
	)
	var halo_ok: bool = _halo_layer != null and is_instance_valid(_halo_layer)
	var piece_ok: bool = _piece_layer != null and is_instance_valid(_piece_layer)
	return {
		"children_built": _children_built,
		"host_visible": visible,
		"playfield_clip_ok": clip_ok,
		"z_index": z_index,
		"halo_material_ok": halo_ok and Renderer.peek_halo_material() != null and _halo_layer.material == Renderer.peek_halo_material(),
		"piece_material_ok": piece_ok and Renderer.peek_piece_material() != null and _piece_layer.material == Renderer.peek_piece_material(),
		"halo_has_renderer": halo_ok and _halo_layer.renderer != null,
		"piece_has_renderer": piece_ok and _piece_layer.renderer != null,
		"halo_last_drawn": _halo_layer.last_drawn if halo_ok else 0,
		"piece_last_drawn": _piece_layer.last_drawn if piece_ok else 0,
		"halo_draw_count": _halo_layer.draw_count if halo_ok else 0,
		"piece_draw_count": _piece_layer.draw_count if piece_ok else 0,
		"interpolation_off": physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"map_phase_scope": get_parent() != null and BattleFxRegistry.is_map_phase_scope(get_parent()),
	}


func _sync_layer(layer: FxLayer, renderer: Object, pickup_models: Array, arrival_model: Dictionary) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	layer.renderer = renderer
	layer.pickup_models = pickup_models
	layer.arrival_model = arrival_model
	if renderer != null:
		layer.queue_redraw()


func _build_children() -> void:
	if _children_built:
		return
	Renderer.prewarm_assets()
	var halo_material: ShaderMaterial = Renderer.peek_halo_material()
	var piece_material: ShaderMaterial = Renderer.peek_piece_material()
	if halo_material == null or piece_material == null:
		return
	_playfield_clip = Control.new()
	_playfield_clip.name = "RouteCollisionPlayfieldClip"
	_playfield_clip.position = Vector2.ZERO
	_playfield_clip.size = GAME_SIZE
	# GRT-045: Control.clip_contents 는 Node2D 자식도 rect 로 자른다.
	_playfield_clip.clip_contents = true
	_playfield_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_playfield_clip.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_playfield_clip)
	_halo_layer = _build_layer("RouteCollisionHaloLayer", halo_material, true)
	_piece_layer = _build_layer("RouteCollisionPieceLayer", piece_material, false)
	_children_built = true


func _build_layer(layer_name: String, material_value: ShaderMaterial, halo: bool) -> FxLayer:
	var layer := FxLayer.new()
	layer.name = layer_name
	layer.halo = halo
	# 재질은 명령을 내는 노드가 들고 있어야 한다(자식은 use_parent_material 없이는 물려받지 않는다).
	layer.material = material_value
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.z_index = 0
	layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_playfield_clip.add_child(layer)
	return layer


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
