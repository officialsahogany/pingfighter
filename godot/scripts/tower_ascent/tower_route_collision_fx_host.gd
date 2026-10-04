extends "res://scripts/core/battle_field_fx_host.gd"

# 탑 경로 픽업 파열·도착 섬광의 가산 합성 전용 호스트(코덱스 리뷰 관찰 67b98d41e → 2026-09-19).
# 즉시 드로우 캔버스에서 material 을 바꿔 그리던 방식은 명령별로 적용되지 않으므로(솟구침 P2 와 같은 결함; GRT 후보),
# halo/piece 재질을 각각 "들고 있는" 두 레이어가 렌더러의 draw_*_layer 를 호출해 그린다.
# 좌표 계약 = 경로 즉시 드로우와 같은 플레이필드 변환(position = game_offset, scale = render_scale; 경로 패스의 셰이크는 0).
# 클립 = 전장 크기 Control(GRT-045). z 10 = 플레이필드 즉시 드로우 위. 지도 국면 스코프에 붙는다(경로에서 떠야 하므로
# 이벤트 전투 복귀 suspend 가 부모를 숨기지 않는다; GRT-062 경계 tear_down 은 그대로 받는다). 경로 표현 렌더러가 프레임당
# 1회 sync 하고, ROUTE_AIM 밖 프레임(flow renderer draw)과 모델이 없는 프레임엔 내려간다. 드로우 경로 생성 없음: 노드
# 그래프는 prewarm_runtime_nodes(경로 진입 시 flow 가 호출) 가 만들고, 없으면 지연 부착 뒤 그 프레임만 즉시 드로우로 폴백.
# 오색 영기 구슬(무지개 자석 구체, 2026-10-05): 자석 모델은 세 레이어가 그린다 — 구슬 아래 가산 빛(magnet glow:
# 후광·터짐 고리·자석 기운·보너스 빛과 꼬리), 구슬 셰이더 재질을 든 구슬 몸(orb), 구슬 위 가산 별빛(magnet spark).
# 두 가산 빛 레이어는 셰이더 없는 가산 CanvasItemMaterial 이다(충돌 셰이더의 알파 이중 곱 GRT-065 를 피한다).
# 그리기 순서 = 클립 자식 순서: 충돌 halo → magnet glow → orb → 충돌 piece → magnet spark.

const Renderer := preload("res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd")

const HOST_NAME := "TowerRouteCollisionFxHost"
const Z_INDEX := 10
const GAME_SIZE := Vector2(760.0, 750.0)
# 전투 PSO 프리웜(step33)이 붙이는 예열 레이어가 그리는 프레임 수. 그 뒤 스스로 비운다.
const PSO_WARM_FRAMES := 3

var _playfield_clip: Control = null
var _halo_layer: FxLayer = null
var _magnet_glow_layer: FxLayer = null
var _orb_layer: FxLayer = null
var _piece_layer: FxLayer = null
var _magnet_spark_layer: FxLayer = null
var _children_built := false
var _game_size := GAME_SIZE


# 재질을 든 실제 그리기 노드. 렌더러가 여기(self)에 명령을 낸다 → 모든 명령이 이 노드의 재질로 렌더된다.
class FxLayer extends Node2D:
	const ROLE_HALO := 0
	const ROLE_PIECE := 1
	const ROLE_ORB := 2
	const ROLE_MAGNET_GLOW := 3
	const ROLE_MAGNET_SPARK := 4

	var renderer: Object = null
	var pickup_models: Array = []
	var arrival_model: Dictionary = {}
	var magnet_model: Dictionary = {}
	var halo := false
	var role := ROLE_PIECE
	var draw_count := 0
	var last_drawn := 0
	var warm_frames_left := 0

	func _draw() -> void:
		last_drawn = 0
		if renderer == null or not is_instance_valid(renderer):
			return
		draw_count += 1
		if role == ROLE_HALO or role == ROLE_PIECE:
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
			return
		if magnet_model.is_empty() or not bool(magnet_model.get("active", false)):
			return
		match role:
			ROLE_MAGNET_GLOW:
				last_drawn += int(renderer.draw_magnet_halo_layer(self, magnet_model))
			ROLE_ORB:
				last_drawn += int(renderer.draw_magnet_orb_layer(self, magnet_model))
			ROLE_MAGNET_SPARK:
				last_drawn += int(renderer.draw_magnet_piece_layer(self, magnet_model))

	# PSO 예열 레이어만 쓴다: 남은 프레임이 다 되면 모델과 렌더러 참조를 비우고 다시 그려 명령을 지운다.
	func _process(_delta: float) -> void:
		if warm_frames_left <= 0:
			set_process(false)
			return
		warm_frames_left -= 1
		if warm_frames_left > 0:
			return
		renderer = null
		magnet_model = {}
		queue_redraw()
		set_process(false)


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
# magnet_model: 경로 픽업 상태가 소유한 오색 영기 구슬 모델(떠 있는 구슬·끌림). 비었거나 active 가 아니면 없는 것과 같다.
func sync(
	renderer: Object,
	pickup_models: Array,
	arrival_model: Dictionary,
	layout: Dictionary,
	magnet_model: Dictionary = {}
) -> void:
	if not _children_built:
		_build_children()
	var live: bool = (
		not pickup_models.is_empty()
		or (not arrival_model.is_empty() and bool(arrival_model.get("active", false)))
		or (not magnet_model.is_empty() and bool(magnet_model.get("active", false)))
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
	_sync_layer(_halo_layer, renderer, pickup_models, arrival_model, magnet_model)
	_sync_layer(_magnet_glow_layer, renderer, pickup_models, arrival_model, magnet_model)
	_sync_layer(_orb_layer, renderer, pickup_models, arrival_model, magnet_model)
	_sync_layer(_piece_layer, renderer, pickup_models, arrival_model, magnet_model)
	_sync_layer(_magnet_spark_layer, renderer, pickup_models, arrival_model, magnet_model)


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
	_sync_layer(_magnet_glow_layer, null, [], {})
	_sync_layer(_orb_layer, null, [], {})
	_sync_layer(_piece_layer, null, [], {})
	_sync_layer(_magnet_spark_layer, null, [], {})


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	super.tear_down(free_self)


func get_layers() -> Array[Node2D]:
	var layers: Array[Node2D] = []
	if _halo_layer != null:
		layers.append(_halo_layer)
	if _piece_layer != null:
		layers.append(_piece_layer)
	if _orb_layer != null:
		layers.append(_orb_layer)
	if _magnet_glow_layer != null:
		layers.append(_magnet_glow_layer)
	if _magnet_spark_layer != null:
		layers.append(_magnet_spark_layer)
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
	var orb_ok: bool = _orb_layer != null and is_instance_valid(_orb_layer)
	var glow_ok: bool = _magnet_glow_layer != null and is_instance_valid(_magnet_glow_layer)
	var spark_ok: bool = _magnet_spark_layer != null and is_instance_valid(_magnet_spark_layer)
	var light_material: CanvasItemMaterial = Renderer.peek_magnet_light_material()
	return {
		"orb_material_ok": orb_ok and Renderer.peek_orb_material() != null and _orb_layer.material == Renderer.peek_orb_material(),
		"orb_has_renderer": orb_ok and _orb_layer.renderer != null,
		"orb_last_drawn": _orb_layer.last_drawn if orb_ok else 0,
		"orb_draw_count": _orb_layer.draw_count if orb_ok else 0,
		"magnet_light_material_ok": (
			glow_ok and spark_ok and light_material != null
			and light_material.blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
			and _magnet_glow_layer.material == light_material
			and _magnet_spark_layer.material == light_material
		),
		"magnet_glow_last_drawn": _magnet_glow_layer.last_drawn if glow_ok else 0,
		"magnet_spark_last_drawn": _magnet_spark_layer.last_drawn if spark_ok else 0,
		"layer_order": _layer_order_names(),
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


func _sync_layer(
	layer: FxLayer,
	renderer: Object,
	pickup_models: Array,
	arrival_model: Dictionary,
	magnet_model: Dictionary = {}
) -> void:
	if layer == null or not is_instance_valid(layer):
		return
	layer.renderer = renderer
	layer.pickup_models = pickup_models
	layer.arrival_model = arrival_model
	layer.magnet_model = magnet_model
	if renderer != null:
		layer.queue_redraw()


func _build_children() -> void:
	if _children_built:
		return
	Renderer.prewarm_assets()
	var halo_material: ShaderMaterial = Renderer.peek_halo_material()
	var piece_material: ShaderMaterial = Renderer.peek_piece_material()
	var orb_material: ShaderMaterial = Renderer.peek_orb_material()
	var light_material: CanvasItemMaterial = Renderer.peek_magnet_light_material()
	if halo_material == null or piece_material == null or orb_material == null or light_material == null:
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
	# 그리기 순서 = 자식 순서: 충돌 후광 → 구슬 아래 가산 빛 → 구슬 몸(구슬 셰이더) → 충돌 파열 → 구슬 위 별빛.
	_halo_layer = _build_layer("RouteCollisionHaloLayer", halo_material, true, FxLayer.ROLE_HALO)
	_magnet_glow_layer = _build_layer("RouteMagnetGlowLayer", light_material, false, FxLayer.ROLE_MAGNET_GLOW)
	_orb_layer = _build_layer("RouteMagnetOrbLayer", orb_material, false, FxLayer.ROLE_ORB)
	_piece_layer = _build_layer("RouteCollisionPieceLayer", piece_material, false, FxLayer.ROLE_PIECE)
	_magnet_spark_layer = _build_layer("RouteMagnetSparkLayer", light_material, false, FxLayer.ROLE_MAGNET_SPARK)
	_children_built = true


func _build_layer(layer_name: String, material_value: Material, halo: bool, role: int) -> FxLayer:
	var layer := _new_layer(layer_name, material_value, halo, role)
	_playfield_clip.add_child(layer)
	return layer


static func _new_layer(layer_name: String, material_value: Material, halo: bool, role: int) -> FxLayer:
	var layer := FxLayer.new()
	layer.name = layer_name
	layer.halo = halo
	layer.role = role
	# 재질은 명령을 내는 노드가 들고 있어야 한다(자식은 use_parent_material 없이는 물려받지 않는다).
	layer.material = material_value
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	layer.z_index = 0
	layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	layer.set_process(false)
	return layer


func _layer_order_names() -> Array[String]:
	var names: Array[String] = []
	if _playfield_clip == null or not is_instance_valid(_playfield_clip):
		return names
	for child in _playfield_clip.get_children():
		names.append(str(child.name))
	return names


# 전투 PSO 프리웜(battle_pso_prewarmer step33)용: 구슬 셰이더 재질과 자석 가산 빛 재질을 실제로 든 레이어 두 장을
# 담은 노드를 돌려준다. 프리웨머가 자기 자식으로 붙이면 PSO_WARM_FRAMES 동안 구슬(평상·터짐)과 그 빛을 한 번씩 그리고
# 스스로 비운다 — 처음 구슬이 뜨는 경로 프레임에 셰이더 파이프라인 컴파일이 얹히지 않게.
static func build_pso_warm_node(renderer: Object) -> Node2D:
	Renderer.prewarm_assets()
	var node := Node2D.new()
	node.name = "TowerRouteMagnetPsoWarm"
	var warm_model := pso_warm_magnet_model()
	for spec in [
		["TowerRouteMagnetPsoWarmGlow", Renderer.peek_magnet_light_material(), false, FxLayer.ROLE_MAGNET_GLOW],
		["TowerRouteMagnetPsoWarmOrb", Renderer.peek_orb_material(), false, FxLayer.ROLE_ORB],
	]:
		var material_value: Material = spec[1]
		if material_value == null:
			continue
		var layer := _new_layer(str(spec[0]), material_value, bool(spec[2]), int(spec[3]))
		layer.renderer = renderer
		layer.magnet_model = warm_model
		layer.warm_frames_left = PSO_WARM_FRAMES
		layer.set_process(true)
		node.add_child(layer)
	return node


# 예열 모델: 떠 있는 구슬과 터지는 구슬을 한 장면에 둔다(두 셰이더 분기를 모두 발행).
static func pso_warm_magnet_model() -> Dictionary:
	return {
		"active": true,
		"orb_visible": true,
		"orb_position": Vector2(40.0, 40.0),
		"orb_radius": 12.0,
		"orb_hue": 0.2,
		"clock_sec": 1.5,
		"magnet_active": true,
		"elapsed_sec": 0.2,
		"burst_active": true,
		"burst_progress": 0.3,
		"burst_position": Vector2(100.0, 40.0),
		"burst_radius": 12.0,
		"field_strength": 0.0,
		"arrival_pulse": 0.0,
		"anchor": Vector2(160.0, 40.0),
		"flights": [],
		"flight_count": 0,
		"arrived_count": 0,
	}


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
