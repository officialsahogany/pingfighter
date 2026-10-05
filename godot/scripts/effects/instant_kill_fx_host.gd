extends "res://scripts/core/battle_field_fx_host.gd"

# 즉살 연출 호스트(2026-10-05). 그림은 instant_kill_renderer.gd, 시계·기하는 instant_kill_state.gd, 이 노드는 겹·좌표·생명주기다.
#
# 겹(전역 z, 아래에서 위로):
#   1192 BackBufferCopy(사각형) + 가름 ColorRect(instant_kill_cut.gdshader): 보스 시각 중심 둘레만 화면을 읽어 보스 그림
#        자체를 일획의 선을 따라 어긋나게 하고 하얗게 질리게 한다. 위치·길이는 프레임버퍼 픽셀로 넘긴다(GRT-046),
#        영역은 트리 안 캔버스 좌표로 잡는다(GRT-044).
#   1196 게임 좌표 겹(position = game_offset + 셰이크, scale = render_scale) 안의 전장 크기 클립 Control(GRT-045) 아래
#        가산 빛(아래) → 먹(혼합) → 가산 불티(위). 가산은 셰이더 없는 CanvasItemMaterial(GRT-065).
#   1200 이름판(화면 좌표, 혼합: 먹 띠·붓글씨 즉살·세로 낙관): 확대 배율로 늘려 그리지 않고 화면 픽셀 크기로 래스터해
#        4K 에서도 글자가 선다.
#   1201 이름판 위 가산 빛.
#
# 생명주기: 상태 모듈(instant_kill_state)이 부트 프리웜에서 이 호스트를 만들고 노드 그래프를 짓고 전투 캔버스의 스크린
# 스코프에 붙인다(경화수월 반전은 받지 않고, 반전 중이면 게임 좌표 점만 직접 뒤집는다). 발동 중에는 필드 효과 그리기가
# 프레임마다 sync_state 로 상태와 배치를 넘기고, 호스트의 _process 가 상태(frame)를 읽어 그린다. 물리 갱신이 STALL_HIDE_MSEC
# 넘게 없으면(일시정지·모달) 숨겼다가 다시 흐르면 이어 그린다. 경계 tear_down(서브 리셋·라운드 재시작·리셋·취소, GRT-062)은
# 그 회차를 막아(_suppressed_serial) 남은 프레임이 다음 랠리에 되살아나지 않게 한다.

const Renderer := preload("res://scripts/effects/instant_kill_renderer.gd")
const CUT_SHADER_PATH := "res://shaders/playfield/instant_kill_cut.gdshader"
const CUT_SHADER: Shader = preload("res://shaders/playfield/instant_kill_cut.gdshader")

const HOST_NAME := "InstantKillFxHost"
const Z_INDEX := 1192
const OVERLAY_Z := 4
const TITLE_Z := 8
const TITLE_GLOW_Z := 9
const GAME_HEIGHT := 750.0
const DEFAULT_GAME_SIZE := Vector2(760.0, 750.0)
const STALL_HIDE_MSEC := 220
const PSO_WARM_FRAMES := 3
# 화면 읽기 사각형을 셰이더 영향 반지름보다 이만큼(캔버스 단위) 넓게 복사한다.
const CUT_COPY_MARGIN := 12.0
# 전장 가장자리 안쪽 사그라짐 폭(게임 좌표).
const CUT_FIELD_FEATHER := 10.0

static var _cut_material_template: ShaderMaterial = null
static var _add_material: CanvasItemMaterial = null
static var _assets_ready := false


# 재질을 든 실제 그리기 노드. 렌더러가 여기(self)에 명령을 낸다.
class FxLayer extends Node2D:
	const ROLE_GLOW := 0
	const ROLE_INK := 1
	const ROLE_SPARK := 2
	const ROLE_TITLE := 3
	const ROLE_TITLE_GLOW := 4

	var role := ROLE_INK
	var renderer: Object = null
	var frame := 0.0
	var start := Vector2.ZERO
	var end := Vector2.ZERO
	var pierce := Vector2.ZERO
	var dir := Vector2.UP
	var title_screen := Vector2.ZERO
	var render_scale := 1.0
	var field_width := 760.0
	var seed_value := 0
	var quality := 1.0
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
				last_drawn = int(renderer.draw_glow_layer(self, frame, start, end, pierce, quality))
			ROLE_INK:
				last_drawn = int(renderer.draw_ink_layer(self, frame, start, end, seed_value, quality))
			ROLE_SPARK:
				last_drawn = int(renderer.draw_spark_layer(self, frame, pierce, dir, seed_value, quality))
			ROLE_TITLE:
				last_drawn = int(renderer.draw_title_layer(self, frame, title_screen, render_scale, field_width, texts, seed_value, quality))
			ROLE_TITLE_GLOW:
				last_drawn = int(renderer.draw_title_glow_layer(self, frame, title_screen, render_scale, field_width, texts))


var renderer: Object = Renderer.new()
var _back_buffer: BackBufferCopy = null
var _cut_rect: ColorRect = null
var _cut_material: ShaderMaterial = null
var _overlay: Node2D = null
var _clip: Control = null
var _glow_layer: FxLayer = null
var _ink_layer: FxLayer = null
var _spark_layer: FxLayer = null
var _title_layer: FxLayer = null
var _title_glow_layer: FxLayer = null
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
# 활성화 때 상태에서 한 번 읽어 두는 게임 좌표 기하(반전 전 원본).
var _geo_start := Vector2.ZERO
var _geo_end := Vector2.ZERO
var _geo_pierce := Vector2.ZERO
var _geo_dir := Vector2.UP
var _geo_boss_center := Vector2.ZERO
var _geo_title := Vector2.ZERO
var _geo_seed := 0


static func prewarm_assets() -> void:
	if _assets_ready and Renderer.is_prewarmed():
		return
	Renderer.prewarm_textures()
	_get_cut_material_template()
	_get_add_material()
	_assets_ready = true


static func is_assets_ready() -> bool:
	return _assets_ready and Renderer.is_prewarmed()


static func _get_cut_material_template() -> ShaderMaterial:
	if _cut_material_template != null:
		return _cut_material_template
	_cut_material_template = ShaderMaterial.new()
	_cut_material_template.shader = CUT_SHADER
	_cut_material_template.set_shader_parameter("center_px", Vector2.ZERO)
	_cut_material_template.set_shader_parameter("line_point_px", Vector2.ZERO)
	_cut_material_template.set_shader_parameter("line_dir", Vector2.UP)
	_cut_material_template.set_shader_parameter("radius_px", 200.0)
	_cut_material_template.set_shader_parameter("shift_px", 0.0)
	_cut_material_template.set_shader_parameter("gap_px", 0.0)
	_cut_material_template.set_shader_parameter("flash", 0.0)
	_cut_material_template.set_shader_parameter("seam", 0.0)
	_cut_material_template.set_shader_parameter("seam_width_px", 8.0)
	_cut_material_template.set_shader_parameter("field_rect_px", Vector4(-1.0e6, -1.0e6, 1.0e6, 1.0e6))
	_cut_material_template.set_shader_parameter("field_feather_px", 12.0)
	return _cut_material_template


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
	if state == null or not bool(state.get("active")):
		set_active(false)
		return
	var serial := int(state.get("serial"))
	if serial == _suppressed_serial:
		return
	if not _built:
		_build_children()
	_layout = layout
	if serial != _serial or not _active:
		_serial = serial
		_state_ref = weakref(state)
		_texts = Renderer.resolve_texts()
		_geo_start = _as_vector2(state.get("stroke_start"))
		_geo_end = _as_vector2(state.get("stroke_end"))
		_geo_pierce = _as_vector2(state.get("pierce"))
		_geo_dir = _as_vector2(state.get("dir"))
		_geo_boss_center = _as_vector2(state.get("boss_center"))
		_geo_title = _as_vector2(state.get("title_center"))
		_geo_seed = serial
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
	if _cut_rect != null:
		_cut_rect.visible = false
	if _back_buffer != null:
		_back_buffer.visible = false


# 서브 리셋·라운드 재시작·리셋·취소 경계(GRT-062): 이 회차를 막고 내린다. 노드는 다음 발동에 다시 쓴다.
func tear_down(free_self: bool = false) -> void:
	if _serial >= 0:
		_suppressed_serial = _serial
	_warm_frames_left = 0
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
		"cut_visible": _cut_rect != null and _cut_rect.visible,
		"cut_uses_screen_texture": _cut_material != null and _cut_material.shader == CUT_SHADER,
		"back_buffer_rect": _back_buffer != null and _back_buffer.copy_mode == BackBufferCopy.COPY_MODE_RECT,
		"cut_shift_px": _cut_float("shift_px"),
		"cut_flash": _cut_float("flash"),
		"cut_radius_px": _cut_float("radius_px"),
		"cut_center_px": _as_vector2(_cut_material.get_shader_parameter("center_px")) if _cut_material != null else Vector2.ZERO,
		"cut_rect_position": _cut_rect.position if _cut_rect != null else Vector2.ZERO,
		"cut_rect_size": _cut_rect.size if _cut_rect != null else Vector2.ZERO,
		"cut_rect_global": Rect2(_cut_rect.global_position, _cut_rect.size) if _cut_rect != null and _cut_rect.is_inside_tree() else Rect2(),
		"playfield_clip_active": clip_ok,
		"overlay_position": _overlay.position if _overlay != null else Vector2.ZERO,
		"overlay_scale": _overlay.scale.x if _overlay != null else 0.0,
		"add_layers": _glow_layer != null and _glow_layer.material == _get_add_material() and _spark_layer != null and _spark_layer.material == _get_add_material(),
		"glow_drawn": _glow_layer.last_drawn if _glow_layer != null else 0,
		"ink_drawn": _ink_layer.last_drawn if _ink_layer != null else 0,
		"spark_drawn": _spark_layer.last_drawn if _spark_layer != null else 0,
		"title_drawn": _title_layer.last_drawn if _title_layer != null else 0,
		"title_screen": _title_layer.title_screen if _title_layer != null else Vector2.ZERO,
		"stroke_start": _ink_layer.start if _ink_layer != null else Vector2.ZERO,
		"stroke_end": _ink_layer.end if _ink_layer != null else Vector2.ZERO,
		"texts": _texts.duplicate(),
	}


func _cut_float(parameter: String) -> float:
	if _cut_material == null:
		return 0.0
	var value: Variant = _cut_material.get_shader_parameter(parameter)
	return float(value) if value is float or value is int else 0.0


func get_layers() -> Array[FxLayer]:
	var layers: Array[FxLayer] = []
	for layer in [_glow_layer, _ink_layer, _spark_layer, _title_layer, _title_glow_layer]:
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
	if state == null or not bool(state.get("active")) or int(state.get("serial")) != _serial:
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
	# 물리 틱 사이(고주사율 화면)는 마지막 갱신 뒤 흐른 시간만큼 한 틱 안에서 이어 그린다.
	var tick_frames: float = 60.0 / maxf(1.0, float(Engine.physics_ticks_per_second))
	var carry: float = clampf(float(maxi(0, since_update)) * 0.06, 0.0, tick_frames)
	_apply_frame(float(state.get("frame")) + carry)


func _apply_frame(frame: float) -> void:
	_last_frame = frame
	var width: float = maxf(1.0, float(_layout.get("width", DEFAULT_GAME_SIZE.x)))
	var render_scale: float = maxf(0.01, float(_layout.get("render_scale", 1.0)))
	var game_offset: Vector2 = _as_vector2(_layout.get("game_offset", Vector2.ZERO))
	var shake: Vector2 = _as_vector2(_layout.get("shake_offset", Vector2.ZERO))
	var quality: float = clampf(float(_layout.get("quality", 1.0)), 0.0, 1.0)
	var mirrored: bool = bool(_layout.get("mirrored", false))
	var start := _mirror_point(_geo_start, width, mirrored)
	var end := _mirror_point(_geo_end, width, mirrored)
	var pierce := _mirror_point(_geo_pierce, width, mirrored)
	var dir := Vector2(-_geo_dir.x, _geo_dir.y) if mirrored else _geo_dir
	var boss_center := _mirror_point(_geo_boss_center, width, mirrored)
	var title := _mirror_point(_geo_title, width, mirrored)
	_overlay.position = game_offset + shake * render_scale
	_overlay.scale = Vector2(render_scale, render_scale)
	_clip.size = Vector2(width, GAME_HEIGHT)
	for layer in [_glow_layer, _ink_layer, _spark_layer]:
		var fx_layer: FxLayer = layer
		fx_layer.renderer = renderer
		fx_layer.frame = frame
		fx_layer.start = start
		fx_layer.end = end
		fx_layer.pierce = pierce
		fx_layer.dir = dir
		fx_layer.seed_value = _geo_seed
		fx_layer.quality = quality
		fx_layer.queue_redraw()
	var title_screen := game_offset + (title + shake) * render_scale
	for layer in [_title_layer, _title_glow_layer]:
		var fx_layer: FxLayer = layer
		fx_layer.renderer = renderer
		fx_layer.frame = frame
		fx_layer.title_screen = title_screen
		fx_layer.render_scale = render_scale
		fx_layer.field_width = width
		fx_layer.texts = _texts
		fx_layer.seed_value = _geo_seed
		fx_layer.quality = quality
		fx_layer.queue_redraw()
	# 가름은 전장 안만 벤다(GRT-045): 보스가 맨 위에 서 있어도 위쪽 상단 전광판·띠 HUD 는 자르지 않는다.
	var field_screen := Rect2(game_offset, Vector2(width, GAME_HEIGHT) * render_scale)
	_apply_cut(frame, game_offset + (boss_center + shake) * render_scale, game_offset + (pierce + shake) * render_scale, dir, render_scale, field_screen)


func _apply_cut(frame: float, center_screen: Vector2, pierce_screen: Vector2, dir: Vector2, render_scale: float, field_screen: Rect2) -> void:
	var amount := Renderer.cut_amount(frame)
	var flash := Renderer.cut_flash(frame)
	var seam := Renderer.seam_strength(frame)
	var cut_on := amount > 0.001 or flash > 0.001 or seam > 0.01
	_cut_rect.visible = cut_on
	_back_buffer.visible = cut_on
	if not cut_on:
		return
	var radius_canvas := Renderer.CUT_RADIUS * render_scale
	var region := Rect2(center_screen - Vector2.ONE * radius_canvas, Vector2.ONE * radius_canvas * 2.0).intersection(field_screen)
	if region.size.x < 1.0 or region.size.y < 1.0:
		_cut_rect.visible = false
		_back_buffer.visible = false
		return
	var local_origin := global_position if is_inside_tree() else Vector2.ZERO
	_cut_rect.position = region.position - local_origin
	_cut_rect.size = region.size
	_back_buffer.rect = Rect2(region.position - local_origin - Vector2.ONE * CUT_COPY_MARGIN, region.size + Vector2.ONE * CUT_COPY_MARGIN * 2.0)
	var canvas_to_pixels := Transform2D.IDENTITY
	if is_inside_tree():
		canvas_to_pixels = get_viewport().get_final_transform() * get_canvas_transform()
	var pixel_scale: float = maxf(0.001, canvas_to_pixels.get_scale().x)
	var px_per_game: float = render_scale * pixel_scale
	_cut_material.set_shader_parameter("center_px", canvas_to_pixels * center_screen)
	_cut_material.set_shader_parameter("line_point_px", canvas_to_pixels * pierce_screen)
	_cut_material.set_shader_parameter("line_dir", dir)
	_cut_material.set_shader_parameter("radius_px", radius_canvas * pixel_scale)
	_cut_material.set_shader_parameter("shift_px", Renderer.CUT_SHIFT * px_per_game * amount)
	_cut_material.set_shader_parameter("gap_px", Renderer.CUT_GAP * px_per_game * amount)
	_cut_material.set_shader_parameter("flash", flash)
	_cut_material.set_shader_parameter("seam", seam * Renderer.fade(frame))
	_cut_material.set_shader_parameter("seam_width_px", Renderer.CUT_SEAM_WIDTH * px_per_game)
	# 어긋난 쪽이 전장 밖(상단 HUD) 화소를 끌어오지 않게 읽기 자리도 전장 안으로 묶는다(프레임버퍼 픽셀, GRT-046).
	var field_px_a: Vector2 = canvas_to_pixels * field_screen.position
	var field_px_b: Vector2 = canvas_to_pixels * field_screen.end
	_cut_material.set_shader_parameter("field_rect_px", Vector4(
		minf(field_px_a.x, field_px_b.x), minf(field_px_a.y, field_px_b.y), maxf(field_px_a.x, field_px_b.x), maxf(field_px_a.y, field_px_b.y)))
	_cut_material.set_shader_parameter("field_feather_px", CUT_FIELD_FEATHER * px_per_game)


func _set_layers_renderer(next_renderer: Object) -> void:
	for layer in [_glow_layer, _ink_layer, _spark_layer, _title_layer, _title_glow_layer]:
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
	_back_buffer.name = "InstantKillBackBuffer"
	_back_buffer.copy_mode = BackBufferCopy.COPY_MODE_RECT
	_back_buffer.rect = Rect2(Vector2.ZERO, Vector2(240.0, 240.0))
	_back_buffer.visible = false
	add_child(_back_buffer)
	_cut_rect = ColorRect.new()
	_cut_rect.name = "InstantKillCutRect"
	_cut_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cut_rect.color = Color.WHITE
	_cut_material = _get_cut_material_template().duplicate() as ShaderMaterial
	_cut_rect.material = _cut_material
	_cut_rect.visible = false
	add_child(_cut_rect)
	_overlay = Node2D.new()
	_overlay.name = "InstantKillOverlay"
	_overlay.z_index = OVERLAY_Z
	add_child(_overlay)
	_clip = Control.new()
	_clip.name = "InstantKillPlayfieldClip"
	_clip.position = Vector2.ZERO
	_clip.size = DEFAULT_GAME_SIZE
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_clip)
	_glow_layer = _make_layer("InstantKillGlow", FxLayer.ROLE_GLOW, true)
	_ink_layer = _make_layer("InstantKillInk", FxLayer.ROLE_INK, false)
	_spark_layer = _make_layer("InstantKillSpark", FxLayer.ROLE_SPARK, true)
	_clip.add_child(_glow_layer)
	_clip.add_child(_ink_layer)
	_clip.add_child(_spark_layer)
	_title_layer = _make_layer("InstantKillTitle", FxLayer.ROLE_TITLE, false)
	_title_layer.z_index = TITLE_Z
	add_child(_title_layer)
	_title_glow_layer = _make_layer("InstantKillTitleGlow", FxLayer.ROLE_TITLE_GLOW, true)
	_title_glow_layer.z_index = TITLE_GLOW_Z
	add_child(_title_glow_layer)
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


# 전투 PSO 프리웜(battle_pso_prewarmer step35)이 붙이는 예열 노드로 쓴다: 일획·이름판 두 박자를 번갈아 그려 모든 겹
# (화면 읽기 가름 포함)의 파이프라인과 붓 글꼴 글리프를 데운 뒤 스스로 내려간다. 부모(프리웜 캔버스)의 modulate 0.01 을
# 물려받아 보이지 않는다.
func begin_pso_warm() -> void:
	_build_children()
	_warm_frames_left = PSO_WARM_FRAMES
	_layout = {
		"width": DEFAULT_GAME_SIZE.x,
		"render_scale": 1.0,
		"game_offset": Vector2.ZERO,
		"shake_offset": Vector2.ZERO,
		"quality": 1.0,
	}
	var geometry: Dictionary = Renderer.build_geometry(
		Vector2(380.0, 170.0), Vector2(1.5, -14.0), Rect2(330.0, 20.0, 100.0, 40.0), Vector2(380.0, 65.0), DEFAULT_GAME_SIZE.x
	)
	_geo_start = _as_vector2(geometry.get("start"))
	_geo_end = _as_vector2(geometry.get("end"))
	_geo_pierce = _as_vector2(geometry.get("pierce"))
	_geo_dir = _as_vector2(geometry.get("dir"))
	_geo_boss_center = _as_vector2(geometry.get("boss_center"))
	_geo_title = _as_vector2(geometry.get("title_center"))
	_geo_seed = 1
	_texts = Renderer.resolve_texts()
	visible = true
	set_process(true)


func _step_pso_warm() -> void:
	if is_inside_tree():
		_layout["render_scale"] = maxf(0.25, get_viewport_rect().size.y / GAME_HEIGHT)
	var frame := 2.0 if _warm_frames_left % 2 == 1 else Renderer.SEAL_STAMP + 1.0
	visible = true
	_apply_frame(frame)
	_warm_frames_left -= 1
	if _warm_frames_left <= 0:
		tear_down(true)


static func _mirror_point(point: Vector2, width: float, mirrored: bool) -> Vector2:
	return Vector2(width - point.x, point.y) if mirrored else point


static func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value)
	return Vector2.ZERO
