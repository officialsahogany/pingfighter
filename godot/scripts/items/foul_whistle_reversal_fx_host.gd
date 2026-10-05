extends "res://scripts/core/battle_field_fx_host.gd"

# 반전결(foul_whistle) 발동 연출 호스트(2026-10-05). 그림은 foul_whistle_reversal_renderer.gd, 이 노드는 겹·좌표·생명주기다.
#
# 겹(전역 z, 아래에서 위로):
#   1196 BackBufferCopy(뷰포트) + 등급 ColorRect(foul_whistle_reversal_grade.gdshader): 화면 전체를 먹빛 수묵으로 가라앉히고
#        재시작 박자에 가운데부터 색을 되돌린다. 전투 화면(전장·HUD)을 통째로 읽는 화면 연출이다(패배 이어하기 흑백 복원과
#        같은 어휘). 위치·반경은 프레임버퍼 픽셀로 넘긴다(GRT-046), 크기는 트리 안 뷰포트 기준(GRT-044).
#   1200 게임 좌표 겹(position = game_offset + 셰이크, scale = render_scale) 안의 전장 크기 클립 Control(GRT-045) 아래
#        가산 빛(아래) → 먹(혼합) → 가산 빛(위). 가산은 셰이더 없는 CanvasItemMaterial(GRT-065).
#   1204 낙관·글자(화면 좌표, 혼합): 확대 배율로 늘려 그리지 않고 화면 픽셀 크기로 래스터해 4K 에서도 글자가 선다.
#   1205 낙관 위 가산 빛.
#
# 생명주기: 부트 프리웜(mythic_item_field_effect_renderer.prewarm_assets)이 텍스처를 굽고 노드 그래프까지 만든다. 그리기 경로는
# 만든 호스트를 공용 FX 레지스트리의 스크린 스코프에 붙이기만 한다(첫 발동 때 지연 부착, 경화수월 반전을 받지 않는다:
# 등급·낙관·글자는 화면 좌표이고, 반전 때 실점 자리만 직접 뒤집는다). 전투 진입마다 부트 컨트롤러가 호스트를 다시 확인한다. 발동 중에는 필드 효과 그리기가 프레임마다 sync_state 로 상태와
# 배치를 넘기고, 호스트의 _process 가 상태(animation_frame)를 읽어 그린다. 상태가 끝나거나(clear 포함) 회차가 바뀌면 내린다.
# 물리가 멈추면(일시정지·TAB·모달: 상태 갱신이 STALL_HIDE_MSEC 넘게 없음) 숨겼다가 다시 흐르면 이어 그린다 — 이 호스트는
# z 가 높아 즉시 드로우로 그리는 모달 위에 올라앉기 때문이다. 경계 tear_down(득점·서브 시작·라운드 재시작·리셋·취소, GRT-062)은
# 그 회차를 막아(_suppressed_serial) 남은 몇 프레임이 서브 뒤에 되살아나지 않게 한다.

const Renderer := preload("res://scripts/items/foul_whistle_reversal_renderer.gd")
const FoulWhistleState := preload("res://scripts/items/foul_whistle_state.gd")
const GRADE_SHADER_PATH := "res://shaders/playfield/foul_whistle_reversal_grade.gdshader"
const GRADE_SHADER: Shader = preload("res://shaders/playfield/foul_whistle_reversal_grade.gdshader")

const HOST_NAME := "FoulWhistleReversalFxHost"
const Z_INDEX := 1196
const OVERLAY_Z := 4
const SEAL_Z := 8
const SEAL_GLOW_Z := 9
const GAME_HEIGHT := 750.0
const DEFAULT_GAME_SIZE := Vector2(760.0, 750.0)
const STALL_HIDE_MSEC := 220
const PSO_WARM_FRAMES := 3
const RESTORE_FEATHER_GAME := 70.0
const SWIRL_RADIUS_GAME := 330.0

static var _grade_material_template: ShaderMaterial = null
static var _add_material: CanvasItemMaterial = null
static var _assets_ready := false


# 재질을 든 실제 그리기 노드. 렌더러가 여기(self)에 명령을 낸다.
class FxLayer extends Node2D:
	const ROLE_GLOW := 0
	const ROLE_INK := 1
	const ROLE_SPARK := 2
	const ROLE_SEAL := 3
	const ROLE_SEAL_GLOW := 4

	var role := ROLE_INK
	var renderer: Object = null
	var frame := 0.0
	var origin := Vector2.ZERO
	var center := Vector2.ZERO
	var quality := 1.0
	var layout: Dictionary = {}
	var texts: Dictionary = {}
	var last_drawn := 0
	var draw_count := 0

	func _draw() -> void:
		last_drawn = 0
		if renderer == null:
			return
		draw_count += 1
		match role:
			ROLE_GLOW:
				last_drawn = int(renderer.draw_glow_layer(self, frame, origin, center, quality))
			ROLE_INK:
				last_drawn = int(renderer.draw_ink_layer(self, frame, origin, center, quality))
			ROLE_SPARK:
				last_drawn = int(renderer.draw_spark_layer(self, frame, origin, center, quality))
			ROLE_SEAL:
				last_drawn = int(renderer.draw_seal_layer(self, frame, layout, texts))
			ROLE_SEAL_GLOW:
				last_drawn = int(renderer.draw_seal_glow_layer(self, frame, layout))


var renderer: Object = Renderer.new()
var _back_buffer: BackBufferCopy = null
var _grade_rect: ColorRect = null
var _grade_material: ShaderMaterial = null
var _overlay: Node2D = null
var _clip: Control = null
var _glow_layer: FxLayer = null
var _ink_layer: FxLayer = null
var _spark_layer: FxLayer = null
var _seal_layer: FxLayer = null
var _seal_glow_layer: FxLayer = null
var _built := false
var _active := false
var _state_ref: WeakRef = null
var _serial := -1
var _suppressed_serial := -1
var _layout: Dictionary = {}
var _texts: Dictionary = {}
var _last_frame := -1.0
var _last_applied_process_frame := -1
var _stalled := false
var _warm_frames_left := 0
var _warm_state: RefCounted = null


static func prewarm_assets() -> void:
	if _assets_ready and Renderer.is_prewarmed():
		return
	Renderer.prewarm_textures()
	_get_grade_material_template()
	_get_add_material()
	_assets_ready = true


static func is_assets_ready() -> bool:
	return _assets_ready and Renderer.is_prewarmed()


static func _get_grade_material_template() -> ShaderMaterial:
	if _grade_material_template != null:
		return _grade_material_template
	_grade_material_template = ShaderMaterial.new()
	_grade_material_template.shader = GRADE_SHADER
	_grade_material_template.set_shader_parameter("wash_dark", Color(0.27, 0.26, 0.28))
	_grade_material_template.set_shader_parameter("center_px", Vector2.ZERO)
	_grade_material_template.set_shader_parameter("grade_amount", 0.0)
	_grade_material_template.set_shader_parameter("restore_radius_px", 0.0)
	_grade_material_template.set_shader_parameter("restore_feather_px", 96.0)
	_grade_material_template.set_shader_parameter("swirl", 0.0)
	_grade_material_template.set_shader_parameter("swirl_radius_px", 520.0)
	_grade_material_template.set_shader_parameter("vignette_radius_px", 900.0)
	_grade_material_template.set_shader_parameter("paper_color", Color(0.89, 0.86, 0.79))
	return _grade_material_template


static func _get_add_material() -> CanvasItemMaterial:
	if _add_material != null:
		return _add_material
	_add_material = CanvasItemMaterial.new()
	_add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _add_material


# 스크린 스코프(BattleFxRegistry.attach_screen_host): 전투 스코프처럼 정지·경계 정리는 받고 경화수월 반전은 받지 않는다.
func attach_to_canvas(canvas: Node, deferred: bool = false) -> void:
	BattleFxRegistry.attach_screen_host(self, canvas, deferred)


func _init() -> void:
	z_as_relative = false
	z_index = Z_INDEX
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false
	set_process(false)


func _ready() -> void:
	_build_children()
	if not _active and _warm_frames_left <= 0:
		set_active(false)
	set_physics_process(false)


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()
	set_active(false)


func has_runtime_nodes() -> bool:
	return _built


# 필드 효과 그리기 경로가 발동 중 프레임마다 부른다.
# layout: game_offset / render_scale / width / mirrored / shake_offset(게임 좌표) / quality.
func sync_state(state: Object, layout: Dictionary) -> void:
	if state == null or not bool(state.get("animation_active")):
		set_active(false)
		return
	var serial := int(state.get("serial"))
	if serial == _suppressed_serial:
		return
	if not _built:
		_build_children()
	_layout = layout.duplicate(false)
	if serial != _serial or not _active:
		_serial = serial
		_state_ref = weakref(state)
		_texts = Renderer.resolve_texts()
		_active = true
		_stalled = false
		process_mode = Node.PROCESS_MODE_INHERIT
		set_process(true)
		_last_applied_process_frame = -1
	_apply(state)


func set_active(next_active: bool) -> void:
	_active = next_active
	if next_active:
		process_mode = Node.PROCESS_MODE_INHERIT
		set_process(true)
		return
	visible = false
	set_process(false)
	_last_frame = -1.0
	_set_layers_renderer(null)
	if _grade_rect != null:
		_grade_rect.visible = false
	if _back_buffer != null:
		_back_buffer.visible = false


# 득점·서브 시작·라운드 재시작·리셋·취소 경계(GRT-062): 이 회차를 막고 내린다. 노드는 다음 발동에 다시 쓴다.
func tear_down(free_self: bool = false) -> void:
	if _serial >= 0:
		_suppressed_serial = _serial
	_warm_frames_left = 0
	_warm_state = null
	set_active(false)
	_state_ref = null
	super.tear_down(free_self)


func get_debug_status() -> Dictionary:
	var clip_ok: bool = (
		_clip != null
		and is_instance_valid(_clip)
		and _clip.clip_contents
		and _clip.size.is_equal_approx(_game_size())
	)
	return {
		"active": _active,
		"visible": visible,
		"stalled": _stalled,
		"serial": _serial,
		"suppressed_serial": _suppressed_serial,
		"frame": _last_frame,
		"z_index": z_index,
		"z_as_relative": z_as_relative,
		"built": _built,
		"grade_visible": _grade_rect != null and _grade_rect.visible,
		"grade_uses_screen_texture": _grade_material != null and _grade_material.shader == GRADE_SHADER,
		"back_buffer_viewport": _back_buffer != null and _back_buffer.copy_mode == BackBufferCopy.COPY_MODE_VIEWPORT,
		"grade_amount": _grade_float("grade_amount"),
		"grade_center_px": _as_vector2(_grade_material.get_shader_parameter("center_px")) if _grade_material != null else Vector2.ZERO,
		"grade_restore_radius_px": _grade_float("restore_radius_px"),
		"grade_swirl": _grade_float("swirl"),
		"grade_rect_size": _grade_rect.size if _grade_rect != null else Vector2.ZERO,
		"playfield_clip_active": clip_ok,
		"overlay_position": _overlay.position if _overlay != null else Vector2.ZERO,
		"overlay_scale": _overlay.scale.x if _overlay != null else 0.0,
		"add_layers": _glow_layer != null and _glow_layer.material == _get_add_material() and _spark_layer != null and _spark_layer.material == _get_add_material(),
		"glow_drawn": _glow_layer.last_drawn if _glow_layer != null else 0,
		"ink_drawn": _ink_layer.last_drawn if _ink_layer != null else 0,
		"spark_drawn": _spark_layer.last_drawn if _spark_layer != null else 0,
		"seal_drawn": _seal_layer.last_drawn if _seal_layer != null else 0,
		"texts": _texts.duplicate(),
	}


func _grade_float(parameter: String) -> float:
	if _grade_material == null:
		return 0.0
	var value: Variant = _grade_material.get_shader_parameter(parameter)
	return float(value) if value is float or value is int else 0.0


func get_layers() -> Array[FxLayer]:
	var layers: Array[FxLayer] = []
	for layer in [_glow_layer, _ink_layer, _spark_layer, _seal_layer, _seal_glow_layer]:
		if layer != null:
			layers.append(layer)
	return layers


func _process(_delta: float) -> void:
	if _warm_frames_left > 0:
		_step_pso_warm()
		return
	if not _active:
		set_process(false)
		return
	var state: Object = _state_ref.get_ref() if _state_ref != null else null
	if state == null or not bool(state.get("animation_active")) or int(state.get("serial")) != _serial:
		set_active(false)
		return
	_apply(state)


func _apply(state: Object) -> void:
	var process_frame := Engine.get_process_frames()
	if process_frame == _last_applied_process_frame:
		return
	_last_applied_process_frame = process_frame
	var since_update := Time.get_ticks_msec() - int(state.get("last_update_msec"))
	_stalled = since_update > STALL_HIDE_MSEC
	if _stalled:
		visible = false
		return
	visible = true
	_apply_frame(float(state.get("animation_frame")), state.get("origin"))


func _apply_frame(frame: float, origin_value: Variant) -> void:
	_last_frame = frame
	var width: float = maxf(1.0, float(_layout.get("width", DEFAULT_GAME_SIZE.x)))
	var render_scale: float = maxf(0.01, float(_layout.get("render_scale", 1.0)))
	var game_offset: Vector2 = _as_vector2(_layout.get("game_offset", Vector2.ZERO))
	var shake: Vector2 = _as_vector2(_layout.get("shake_offset", Vector2.ZERO))
	var quality: float = clampf(float(_layout.get("quality", 1.0)), 0.0, 1.0)
	var center := Vector2(width * 0.5, GAME_HEIGHT * 0.5)
	var origin := Vector2(width * 0.5, GAME_HEIGHT)
	if origin_value is Vector2 and Vector2(origin_value).x >= 0.0:
		origin = Vector2(clampf(Vector2(origin_value).x, 0.0, width), clampf(Vector2(origin_value).y, 0.0, GAME_HEIGHT))
	# 경화수월 좌우 반전: 실점 자리만 뒤집는다(소용돌이는 가운데 대칭, 글자는 뒤집지 않는다).
	if bool(_layout.get("mirrored", false)):
		origin.x = width - origin.x
	_overlay.position = game_offset + shake * render_scale
	_overlay.scale = Vector2(render_scale, render_scale)
	_clip.size = Vector2(width, GAME_HEIGHT)
	for layer in [_glow_layer, _ink_layer, _spark_layer]:
		var fx_layer: FxLayer = layer
		fx_layer.renderer = renderer
		fx_layer.frame = frame
		fx_layer.origin = origin
		fx_layer.center = center
		fx_layer.quality = quality
		fx_layer.queue_redraw()
	var center_screen := game_offset + (center + shake) * render_scale
	var seal_layout := {"center_screen": center_screen, "render_scale": render_scale}
	for layer in [_seal_layer, _seal_glow_layer]:
		var fx_layer: FxLayer = layer
		fx_layer.renderer = renderer
		fx_layer.frame = frame
		fx_layer.layout = seal_layout
		fx_layer.texts = _texts
		fx_layer.queue_redraw()
	_apply_grade(frame, center_screen, render_scale)


func _apply_grade(frame: float, center_screen: Vector2, render_scale: float) -> void:
	var amount := Renderer.grade_amount(frame)
	var grade_on := amount > 0.001
	_grade_rect.visible = grade_on
	_back_buffer.visible = grade_on
	if not grade_on:
		return
	var view_rect := get_viewport_rect() if is_inside_tree() else Rect2(Vector2.ZERO, DEFAULT_GAME_SIZE)
	_grade_rect.position = view_rect.position - global_position
	_grade_rect.size = view_rect.size
	var canvas_to_pixels := Transform2D.IDENTITY
	if is_inside_tree():
		canvas_to_pixels = get_viewport().get_final_transform() * get_canvas_transform()
	var pixel_scale: float = maxf(0.001, canvas_to_pixels.get_scale().x)
	var center_px: Vector2 = canvas_to_pixels * center_screen
	var corners := [
		canvas_to_pixels * view_rect.position,
		canvas_to_pixels * Vector2(view_rect.end.x, view_rect.position.y),
		canvas_to_pixels * view_rect.end,
		canvas_to_pixels * Vector2(view_rect.position.x, view_rect.end.y),
	]
	var reach := 0.0
	for corner_value in corners:
		reach = maxf(reach, center_px.distance_to(Vector2(corner_value)))
	var feather_px := RESTORE_FEATHER_GAME * render_scale * pixel_scale
	var restore := Renderer.restore_progress(frame)
	_grade_material.set_shader_parameter("center_px", center_px)
	_grade_material.set_shader_parameter("grade_amount", amount)
	_grade_material.set_shader_parameter("restore_radius_px", restore * (reach * 1.12 + feather_px))
	_grade_material.set_shader_parameter("restore_feather_px", feather_px)
	_grade_material.set_shader_parameter("swirl", Renderer.swirl_amount(frame))
	_grade_material.set_shader_parameter("swirl_radius_px", SWIRL_RADIUS_GAME * render_scale * pixel_scale)
	_grade_material.set_shader_parameter("vignette_radius_px", reach)


func _set_layers_renderer(next_renderer: Object) -> void:
	for layer in [_glow_layer, _ink_layer, _spark_layer, _seal_layer, _seal_glow_layer]:
		if layer == null:
			continue
		var fx_layer: FxLayer = layer
		fx_layer.renderer = next_renderer
		fx_layer.queue_redraw()


func _build_children() -> void:
	if _built:
		return
	prewarm_assets()
	_back_buffer = BackBufferCopy.new()
	_back_buffer.name = "FoulWhistleBackBuffer"
	_back_buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_back_buffer.visible = false
	add_child(_back_buffer)
	_grade_rect = ColorRect.new()
	_grade_rect.name = "FoulWhistleGradeRect"
	_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade_rect.color = Color.WHITE
	_grade_material = _get_grade_material_template().duplicate() as ShaderMaterial
	_grade_rect.material = _grade_material
	_grade_rect.visible = false
	add_child(_grade_rect)
	_overlay = Node2D.new()
	_overlay.name = "FoulWhistleOverlay"
	_overlay.z_index = OVERLAY_Z
	add_child(_overlay)
	_clip = Control.new()
	_clip.name = "FoulWhistlePlayfieldClip"
	_clip.position = Vector2.ZERO
	_clip.size = DEFAULT_GAME_SIZE
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_clip)
	_glow_layer = _make_layer("FoulWhistleGlow", FxLayer.ROLE_GLOW, true)
	_ink_layer = _make_layer("FoulWhistleInk", FxLayer.ROLE_INK, false)
	_spark_layer = _make_layer("FoulWhistleSpark", FxLayer.ROLE_SPARK, true)
	_clip.add_child(_glow_layer)
	_clip.add_child(_ink_layer)
	_clip.add_child(_spark_layer)
	_seal_layer = _make_layer("FoulWhistleSeal", FxLayer.ROLE_SEAL, false)
	_seal_layer.z_index = SEAL_Z
	add_child(_seal_layer)
	_seal_glow_layer = _make_layer("FoulWhistleSealGlow", FxLayer.ROLE_SEAL_GLOW, true)
	_seal_glow_layer.z_index = SEAL_GLOW_Z
	add_child(_seal_glow_layer)
	_built = true


func _make_layer(layer_name: String, role: int, additive: bool) -> FxLayer:
	var layer := FxLayer.new()
	layer.name = layer_name
	layer.role = role
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if additive:
		layer.material = _get_add_material()
	return layer


func _game_size() -> Vector2:
	return Vector2(maxf(1.0, float(_layout.get("width", DEFAULT_GAME_SIZE.x))), GAME_HEIGHT)


# 전투 PSO 프리웜(battle_pso_prewarmer step35)이 붙이는 예열 노드로 쓴다: 되감기·재시작 두 박자를 번갈아 그려 모든 겹
# (화면 읽기 등급 포함)의 파이프라인과 붓 글꼴 글리프를 데운 뒤 스스로 내려간다. 부모(프리웜 캔버스)의 modulate 0.01 을
# 물려받아 보이지 않는다.
func begin_pso_warm() -> void:
	_build_children()
	var state := FoulWhistleState.new()
	state.start("round", Vector2(380.0, 750.0))
	_warm_state = state
	_warm_frames_left = PSO_WARM_FRAMES
	var viewport_height := 750.0
	_layout = {
		"width": DEFAULT_GAME_SIZE.x,
		"render_scale": 1.0,
		"game_offset": Vector2.ZERO,
		"shake_offset": Vector2.ZERO,
		"quality": 1.0,
		"viewport_height": viewport_height,
	}
	_texts = Renderer.resolve_texts()
	visible = true
	set_process(true)


func _step_pso_warm() -> void:
	if is_inside_tree():
		_layout["render_scale"] = maxf(0.25, get_viewport_rect().size.y / GAME_HEIGHT)
	var frame := 40.0 if _warm_frames_left % 2 == 1 else Renderer.FRAME_RESET + 4.0
	visible = true
	_apply_frame(frame, Vector2(380.0, 750.0))
	_grade_material.set_shader_parameter("grade_amount", 0.0)
	_warm_frames_left -= 1
	if _warm_frames_left <= 0:
		tear_down(true)


static func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value)
	return Vector2.ZERO
