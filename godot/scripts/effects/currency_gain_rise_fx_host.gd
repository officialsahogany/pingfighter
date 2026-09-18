extends "res://scripts/core/battle_field_fx_host.gd"

# 피드백29-13 코덱스 리뷰 P2(2026-09-18): 획득 솟구침(무혼·금화·불씨)의 가산 합성은 "재질을 유지하는 전용 CanvasItem" 이
# 그려야 적용된다. 같은 CanvasItem 의 material 을 _draw 안에서 바꿨다 되돌리는 방식은 명령 단위로 적용되지 않는다
# (마지막 재질로 전부 렌더된다 — Vulkan 대조에서 제품 vs 재질 해제 픽셀 차 0).
#
# 이 호스트는 줄기·잔별·머리 글린트(캐릭터 앞 겹)를 가산 재질을 "들고 있는" 자식 레이어(RiseLayer)에 그린다.
# 오오라는 플레이어 스프라이트 뒤에 있어야 하므로 즉시 드로우 캔버스의 lingpet_body_draw 훅 자리(일반 합성)에 남는다:
# 불투명 스테이지 배경이 같은 캔버스에 맨 먼저 그려지므로 별도 CanvasItem 은 스프라이트 뒤에 끼어들 수 없다(GRT-008).
#
# 좌표 계약(근두운 도약 호스트와 동일): host.position = game_offset, host.scale = render_scale, 클립 Control(전장 크기,
# clip_contents, GRT-045) 안의 레이어는 전장 px + shake 로 그린다. z 10 = 플레이필드 즉시 드로우(0) 위, 풍운천선무 구름
# 클립(11) 아래. 부착은 attach_to_canvas → BattleFxRegistry 지도 국면 스코프(MAP_PHASE_SCOPE_NAME)다: 라운드/서브/리셋/취소
# 경계의 tear_down_from_canvas 가 이 호스트도 내리지만(GRT-062), 탑 진입·이벤트 전투 복귀의 suspend 가 배틀 스코프를
# 숨겨도 이 호스트의 부모는 숨지 않는다 — ROUTE_AIM 픽업 솟구침은 지도 국면에서 떠야 한다(코덱스 리뷰 P2 67b98d41e,
# 2026-09-19; 불씨 비행 호스트와 같은 지도 국면 사정). 드로어는 살아 있는 이벤트가 없는 프레임에 set_active(false) 로
# 내리고, 상태의 clear() 도 숨긴다. 경화수월 좌우 반전(스테이지3 앨리스)은 부모 스코프가 건다(BattleFxRegistry.
# sync_playfield_mirror, 씬 드로어가 프레임당 1회) — 호스트는 unmirrored 스크린 배치만 한다(같은 리뷰 P2: 양수 배율만
# 적용해 반대편에 남았다 → 후속 2026-09-19: 스코프 반전으로 모든 스코프 부착 호스트를 한 번에 맞춘다). 물리 보간 OFF(GRT-039). 드로우 경로에서 new/load 없음: 재질은 prewarm_assets, 노드 그래프는
# prewarm_runtime_nodes(부트) 가 만든다(GRT-003/063). 게임플레이 RNG·판정·오디오 무접촉(표시 전용).

const ADDITIVE_SHADER: Shader = preload("res://shaders/playfield/tower_route_collision_fx.gdshader")

const HOST_NAME := "CurrencyGainRiseFxHost"
const GAME_SIZE := Vector2(760.0, 750.0)
const Z_INDEX := 10

static var _additive_material: ShaderMaterial = null
# 테스트 관측용: 재질 생성 횟수(드로우 경로 무생성 씰).
static var _material_build_count := 0

var _playfield_clip: Control = null
var _layer: RiseLayer = null
var _children_built := false
var _last_sync_usec := 0
var _game_size := GAME_SIZE
var _layout_mirrored := false


# 가산 재질을 가진 실제 그리기 노드. 상태의 draw() 가 여기(self)에 명령을 낸다 → 모든 명령이 이 노드의 재질로 렌더된다.
class RiseLayer extends Node2D:
	var state: Object = null
	var shake_offset := Vector2.ZERO
	var now_msec := 0
	var last_drawn := 0
	var draw_count := 0

	func _draw() -> void:
		last_drawn = 0
		if state == null or not is_instance_valid(state) or not state.has_method("draw"):
			return
		draw_count += 1
		# 줄기·잔별·글린트만(오오라는 캐릭터 뒤 훅 자리).
		last_drawn = int(state.draw(self, shake_offset, now_msec, false, true))


static func prewarm_assets() -> void:
	prewarm_material()


static func prewarm_assets_step() -> bool:
	prewarm_material()
	return true


# 경로 픽업 광원과 같은 가산 셰이더. 한 번만 만들고 모든 호스트 레이어가 공유한다.
# 줄기는 텍스처 없는 쿼드라 마스크가 1 이다 → white_core 를 크게 주면 종류 색이 흰빛으로 날아간다(황토 배경 위 가산은
# 이미 밝다). 색 정체성(무혼 보라·금화 노랑·불씨 파랑)을 지키려고 흰 심은 아주 낮게, 에너지는 1.0.
static func prewarm_material() -> ShaderMaterial:
	if _additive_material == null:
		_material_build_count += 1
		var material := ShaderMaterial.new()
		material.shader = ADDITIVE_SHADER
		material.set_shader_parameter("energy_gain", 1.0)
		material.set_shader_parameter("alpha_power", 0.85)
		material.set_shader_parameter("white_core", 0.06)
		_additive_material = material
	return _additive_material


static func peek_material() -> ShaderMaterial:
	return _additive_material


static func is_pipeline_ready() -> bool:
	return _additive_material != null


static func get_material_build_count_for_tests() -> int:
	return _material_build_count


static func reset_static_cache_for_test() -> void:
	_additive_material = null
	_material_build_count = 0


# 지도 국면 스코프에 붙는다(헤더 참조). 상태의 프리웜/드로우 경로가 모두 이 진입점을 쓴다.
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
	prewarm_assets()
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_build_children()
	set_active(false)


func has_runtime_nodes() -> bool:
	return _children_built


func get_layer() -> Node2D:
	return _layer


# 드로어가 프레임당 1회 호출한다. active=false 한 번이면 전부 내려간다(상태 참조도 끊는다).
# layout: game_offset / render_scale / game_size(스크린 px) — effects drawer 의 node_fx_layout.
func sync(state: Object, layout: Dictionary, shake_offset: Vector2, now_msec: int, active: bool) -> void:
	var started: int = Time.get_ticks_usec()
	if not _children_built:
		_build_children()
	if not active or not _children_built or state == null:
		set_active(false)
		_last_sync_usec = Time.get_ticks_usec() - started
		return
	set_active(true)
	var render_scale: float = maxf(0.01, float(layout.get("render_scale", 1.0)))
	_game_size = _as_vector2(layout.get("game_size", GAME_SIZE * render_scale), GAME_SIZE * render_scale) / render_scale
	_playfield_clip.size = _game_size
	_layout_mirrored = bool(layout.get("mirrored", false))
	# 경화수월 반전은 부모 스코프(BattleFxRegistry.sync_playfield_mirror)가 건다 — 여기서는 unmirrored 배치만.
	position = _as_vector2(layout.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	scale = Vector2(render_scale, render_scale)
	_layer.state = state
	_layer.shake_offset = shake_offset
	_layer.now_msec = now_msec
	_layer.queue_redraw()
	_last_sync_usec = Time.get_ticks_usec() - started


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
	if _layer != null and is_instance_valid(_layer):
		_layer.state = null


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	super.tear_down(free_self)


func get_debug_status() -> Dictionary:
	var clip_ok: bool = (
		_playfield_clip != null
		and is_instance_valid(_playfield_clip)
		and _playfield_clip.clip_contents
		and _playfield_clip.size.is_equal_approx(_game_size)
	)
	var layer_ok: bool = _layer != null and is_instance_valid(_layer)
	return {
		"children_built": _children_built,
		"host_visible": visible,
		"playfield_clip_ok": clip_ok,
		"z_index": z_index,
		"layer_parented_to_clip": layer_ok and _layer.get_parent() == _playfield_clip,
		"layer_material_additive": layer_ok and _additive_material != null and _layer.material == _additive_material,
		"layer_has_state": layer_ok and _layer.state != null,
		"layer_last_drawn": _layer.last_drawn if layer_ok else 0,
		"layer_draw_count": _layer.draw_count if layer_ok else 0,
		"interpolation_off": (
			physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
			and layer_ok and _layer.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		),
		"material_build_count": _material_build_count,
		"last_sync_usec": _last_sync_usec,
		"layout_mirrored": _layout_mirrored,
		"mirrored": is_inside_tree() and get_global_transform().x.x < 0.0,
		"map_phase_scope": get_parent() != null and BattleFxRegistry.is_map_phase_scope(get_parent()),
	}


func _build_children() -> void:
	if _children_built:
		return
	prewarm_assets()
	if _additive_material == null:
		return
	_playfield_clip = Control.new()
	_playfield_clip.name = "CurrencyGainRisePlayfieldClip"
	_playfield_clip.position = Vector2.ZERO
	_playfield_clip.size = GAME_SIZE
	# GRT-045: Control.clip_contents 는 Node2D 자식도 rect 로 자른다.
	_playfield_clip.clip_contents = true
	_playfield_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_playfield_clip.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_playfield_clip)

	_layer = RiseLayer.new()
	_layer.name = "CurrencyGainRiseLayer"
	# 재질은 명령을 내는 노드가 들고 있어야 한다(자식은 use_parent_material 없이는 물려받지 않는다).
	_layer.material = _additive_material
	_layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_layer.z_index = 0
	_layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_playfield_clip.add_child(_layer)
	_children_built = true


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
