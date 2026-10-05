extends "res://scripts/core/battle_field_fx_host.gd"

# 산왕호령 연출 호스트(2026-10-06). 그림은 lingpet_wild_roar_fx_recipe.gd, 발동 값은 스킬·탑 원숭이가 렌더러 정면
# (lingpet_wild_roar_renderer.gd)을 거쳐 넘기는 CastView, 이 노드는 겹·좌표·생명주기다.
#
# 겹(이 호스트 z 위에서, 아래에서 위로):
#   0  BackBufferCopy(사각형) + 충격파 ColorRect(lingpet_wild_roar_shockwave.gdshader): 머리 자리 둘레만 화면을 읽어 파면을
#      따라 장면 자체를 굴절시킨다. 위치·길이는 프레임버퍼 픽셀로 넘기고(GRT-046), 영역은 트리 안 캔버스 좌표로 전장과
#      겹치는 부분만 잡는다(GRT-044/045).
#   4  게임 좌표 겹(position = game_offset + 셰이크, scale = render_scale) 안의 전장 크기 클립 Control(GRT-045) 아래
#      가산 빛(아래) → 혼합 물질(바람결·잎·먼지) → 가산 티끌(위). 가산은 셰이더 없는 CanvasItemMaterial(GRT-065).
#
# 생명주기: 렌더러 정면이 프리웜에서 이 호스트를 만들고(그리기에서 만들지 않는다, GRT-063), 그리기 경로가 전투 캔버스의
# 스크린 스코프에 지연 부착한다(경화수월 반전은 받지 않고, 반전 중이면 게임 좌표 점만 직접 뒤집는다 — 즉살 호스트와 같다).
# 발동 중에는 그리기가 프레임마다 sync_cast 로 발동 값과 배치를 넘기고, 호스트의 _process 가 그 값으로 화면 프레임마다
# 그린다(물리 틱 사이는 마지막 갱신 뒤 흐른 시간만큼 한 틱 안에서 이어 그린다). 물리 갱신이 STALL_HIDE_MSEC 넘게 없으면
# (일시정지·모달) 숨겼다가 다시 흐르면 이어 그리고, 연출이 끝나면 스스로 내린다. 경계 tear_down(득점·서브·라운드 재시작·
# 리셋·취소, GRT-062)은 그 회차를 막아(_suppressed_serial) 남은 프레임이 다음 랠리에 되살아나지 않게 한다.

const Recipe := preload("res://scripts/lingpet/lingpet_wild_roar_fx_recipe.gd")
const SHOCKWAVE_SHADER_PATH := "res://shaders/playfield/lingpet_wild_roar_shockwave.gdshader"
const SHOCKWAVE_SHADER: Shader = preload("res://shaders/playfield/lingpet_wild_roar_shockwave.gdshader")

const HOST_NAME := "LingpetWildRoarFxHost"
const Z_INDEX := 12
const OVERLAY_Z := 4
const GAME_HEIGHT := 750.0
const DEFAULT_GAME_SIZE := Vector2(760.0, 750.0)
const STALL_HIDE_MSEC := 220
const PSO_WARM_FRAMES := 3
# 화면 읽기 사각형을 셰이더 영향 반지름보다 이만큼(캔버스 단위) 넓게 복사한다.
const COPY_MARGIN := 12.0
# 전장 가장자리 안쪽 일그러짐 사그라짐 폭(게임 좌표).
const FIELD_FEATHER := 10.0

static var _shockwave_material_template: ShaderMaterial = null
static var _add_material: CanvasItemMaterial = null
static var _assets_ready := false


# 재질을 든 실제 그리기 노드. 그림책(recipe)이 여기(self)에 명령을 낸다.
class FxLayer extends Node2D:
	const ROLE_GLOW := 0
	const ROLE_INK := 1
	const ROLE_SPARK := 2

	var role := ROLE_INK
	var recipe: Object = null
	var view: Object = null
	var last_drawn := 0
	var draw_count := 0

	func _draw() -> void:
		last_drawn = 0
		if recipe == null or view == null:
			return
		draw_count += 1
		match role:
			ROLE_GLOW:
				last_drawn = int(recipe.draw_glow_layer(self, view))
			ROLE_INK:
				last_drawn = int(recipe.draw_ink_layer(self, view))
			ROLE_SPARK:
				last_drawn = int(recipe.draw_spark_layer(self, view))


var recipe: Object = Recipe.new()
# 그리기가 넘긴 값(반전 전)과 겹이 그리는 값(반전·틱 사이 시간 반영).
var _source_view: Object = Recipe.CastView.new()
var _draw_view: Object = Recipe.CastView.new()
var _back_buffer: BackBufferCopy = null
var _wave_rect: ColorRect = null
var _wave_material: ShaderMaterial = null
var _overlay: Node2D = null
var _clip: Control = null
var _glow_layer: FxLayer = null
var _ink_layer: FxLayer = null
var _spark_layer: FxLayer = null
var _built := false
var _active := false
var _serial := -1
var _suppressed_serial := -1
var _game_offset := Vector2.ZERO
var _render_scale := 1.0
var _shake := Vector2.ZERO
var _width := DEFAULT_GAME_SIZE.x
var _mirrored := false
var _last_elapsed := -1.0
var _last_applied_process_frame := -1
var _stalled := false
var _wave_on := false
var _warm_frames_left := 0
# QA 전용: 같은 프레임에서 켠/끈 쌍을 찍는다(실창 픽셀 판정).
var _frozen := false
var _wave_enabled_for_tests := true
var _layers_enabled_for_tests := true


static func prewarm_assets() -> void:
	if _assets_ready and Recipe.is_prewarmed():
		return
	Recipe.prewarm_textures()
	_get_shockwave_material_template()
	_get_add_material()
	_assets_ready = true


static func is_assets_ready() -> bool:
	return _assets_ready and Recipe.is_prewarmed()


static func _get_shockwave_material_template() -> ShaderMaterial:
	if _shockwave_material_template != null:
		return _shockwave_material_template
	_shockwave_material_template = ShaderMaterial.new()
	_shockwave_material_template.shader = SHOCKWAVE_SHADER
	_shockwave_material_template.set_shader_parameter("center_px", Vector2.ZERO)
	_shockwave_material_template.set_shader_parameter("forward", Vector2(0.0, -1.0))
	_shockwave_material_template.set_shader_parameter("ring0", Vector4(0.0, 1.0, 0.0, 0.0))
	_shockwave_material_template.set_shader_parameter("ring1", Vector4(0.0, 1.0, 0.0, 0.0))
	_shockwave_material_template.set_shader_parameter("ring_bias", Vector2(Recipe.WAVE_FORWARD_BIAS, Recipe.ECHO_FORWARD_BIAS))
	_shockwave_material_template.set_shader_parameter("crest_color", Color(1.0, 0.80, 0.48))
	_shockwave_material_template.set_shader_parameter("field_rect_px", Vector4(-1.0e6, -1.0e6, 1.0e6, 1.0e6))
	_shockwave_material_template.set_shader_parameter("field_feather_px", 12.0)
	return _shockwave_material_template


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
	name = HOST_NAME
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


func is_active() -> bool:
	return _active


# 그리기 경로(렌더러 정면)가 발동 중 프레임마다 부른다. 좌표는 전장 그리기 표면(PlayfieldDrawSurface)의 배치다.
func sync_cast(view: Object, game_offset: Vector2, render_scale: float, shake: Vector2, width: float, mirrored: bool) -> void:
	if view == null:
		set_active(false)
		return
	var serial := int(view.serial)
	if serial == _suppressed_serial:
		return
	if not _built:
		_build_children()
	_source_view.copy_from(view)
	_game_offset = game_offset
	_render_scale = maxf(0.01, render_scale)
	_shake = shake
	_width = maxf(1.0, width)
	_mirrored = mirrored
	if serial != _serial or not _active:
		_serial = serial
		_active = true
		_stalled = false
		process_mode = Node.PROCESS_MODE_INHERIT
		set_process(true)
	# 그리기가 넘긴 값이 가장 새 값이다: 이 프레임에 _process 가 직전 값으로 이미 판정했더라도(긴 프레임이면 정지로 오판해
	# 숨겼을 수 있다) 다시 적용한다. _process 는 그리기보다 먼저 돈다.
	_apply(true)


func set_active(next_active: bool) -> void:
	_active = next_active
	if next_active:
		process_mode = Node.PROCESS_MODE_INHERIT
		set_process(true)
		return
	visible = false
	set_process(false)
	_last_elapsed = -1.0
	_wave_on = false
	for layer in [_glow_layer, _ink_layer, _spark_layer]:
		if layer == null:
			continue
		var fx_layer: FxLayer = layer
		fx_layer.view = null
		fx_layer.queue_redraw()
	if _wave_rect != null:
		_wave_rect.visible = false
	if _back_buffer != null:
		_back_buffer.visible = false


# 득점·서브 시작·라운드 재시작·리셋·취소 경계(GRT-062): 이 회차를 막고 내린다. 노드는 다음 발동에 다시 쓴다.
func tear_down(free_self: bool = false) -> void:
	if _serial >= 0:
		_suppressed_serial = _serial
	_warm_frames_left = 0
	_frozen = false
	set_active(false)
	super.tear_down(free_self)


func get_debug_status() -> Dictionary:
	var clip_ok: bool = (
		_clip != null
		and is_instance_valid(_clip)
		and _clip.clip_contents
		and _clip.size.is_equal_approx(Vector2(_width, GAME_HEIGHT))
	)
	return {
		"active": _active,
		"visible": visible,
		"stalled": _stalled,
		"frozen": _frozen,
		"serial": _serial,
		"suppressed_serial": _suppressed_serial,
		"elapsed": snappedf(_last_elapsed, 0.001),
		"z_index": z_index,
		"built": _built,
		"mirrored": _mirrored,
		"wave_visible": _wave_rect != null and _wave_rect.visible,
		"back_buffer_rect": _back_buffer != null and _back_buffer.copy_mode == BackBufferCopy.COPY_MODE_RECT,
		"wave_uses_screen_shader": _wave_material != null and _wave_material.shader == SHOCKWAVE_SHADER,
		"wave_center_px": _shader_vector2("center_px"),
		"wave_ring0": _shader_vector4("ring0"),
		"wave_ring1": _shader_vector4("ring1"),
		"wave_field_rect_px": _shader_vector4("field_rect_px"),
		"wave_rect": Rect2(_wave_rect.position, _wave_rect.size) if _wave_rect != null else Rect2(),
		"playfield_clip_active": clip_ok,
		"overlay_position": _overlay.position if _overlay != null else Vector2.ZERO,
		"overlay_scale": _overlay.scale.x if _overlay != null else 0.0,
		"add_layers": _glow_layer != null and _glow_layer.material == _get_add_material() and _spark_layer != null and _spark_layer.material == _get_add_material() and _ink_layer != null and _ink_layer.material == null,
		"glow_drawn": _glow_layer.last_drawn if _glow_layer != null else 0,
		"ink_drawn": _ink_layer.last_drawn if _ink_layer != null else 0,
		"spark_drawn": _spark_layer.last_drawn if _spark_layer != null else 0,
	}


func get_layers() -> Array[FxLayer]:
	var layers: Array[FxLayer] = []
	for layer in [_glow_layer, _ink_layer, _spark_layer]:
		if layer != null:
			layers.append(layer)
	return layers


func get_draw_view() -> Object:
	return _draw_view


# QA 전용: 물리를 멈춘 같은 프레임을 고정해 켠/끈 쌍을 찍는다(고정 중에는 정지 숨김·종료 판정도 하지 않는다).
func set_frozen_for_tests(frozen: bool) -> void:
	_frozen = frozen
	if not frozen:
		_last_applied_process_frame = -1


func set_layers_visible_for_tests(wave: bool, layers: bool) -> void:
	_wave_enabled_for_tests = wave
	_layers_enabled_for_tests = layers
	if _wave_rect != null:
		_wave_rect.visible = _wave_on and wave
	if _back_buffer != null:
		_back_buffer.visible = _wave_on and wave
	for layer in [_glow_layer, _ink_layer, _spark_layer]:
		if layer != null:
			(layer as FxLayer).visible = layers


func _process(_delta: float) -> void:
	if _warm_frames_left > 0:
		_step_pso_warm()
		return
	if not _active:
		set_process(false)
		return
	_apply()


func _apply(force: bool = false) -> void:
	var process_frame := Engine.get_process_frames()
	if not force and process_frame == _last_applied_process_frame:
		return
	_last_applied_process_frame = process_frame
	if _frozen:
		return
	var since_update := Time.get_ticks_msec() - int(_source_view.last_update_msec)
	_stalled = since_update > STALL_HIDE_MSEC
	if _stalled:
		visible = false
		return
	# 물리 틱 사이(고주사율 화면)는 마지막 갱신 뒤 흐른 시간만큼 한 틱 안에서 이어 그린다.
	var tick := 1.0 / maxf(1.0, float(Engine.physics_ticks_per_second))
	var carry := clampf(float(maxi(0, since_update)) / 1000.0, 0.0, tick)
	_draw_view.copy_from(_source_view, _width if _mirrored else 0.0)
	_draw_view.elapsed = float(_source_view.elapsed) + carry
	if not Recipe.is_visible_at(_draw_view):
		set_active(false)
		return
	visible = true
	_apply_frame()


func _apply_frame() -> void:
	_last_elapsed = float(_draw_view.elapsed)
	var shake_canvas := _shake * _render_scale
	_overlay.position = _game_offset + shake_canvas
	_overlay.scale = Vector2(_render_scale, _render_scale)
	_clip.size = Vector2(_width, GAME_HEIGHT)
	for layer in [_glow_layer, _ink_layer, _spark_layer]:
		var fx_layer: FxLayer = layer
		fx_layer.recipe = recipe
		fx_layer.view = _draw_view
		fx_layer.visible = _layers_enabled_for_tests
		fx_layer.queue_redraw()
	# 일그러짐은 전장 안만 건다(GRT-045): 위아래 띠 HUD·좌우 기둥은 읽지도 쓰지도 않는다.
	var field_screen := Rect2(_game_offset + shake_canvas, Vector2(_width, GAME_HEIGHT) * _render_scale)
	var head: Vector2 = _draw_view.origin + _draw_view.head_offset
	_apply_shockwave(_game_offset + (head + _shake) * _render_scale, field_screen)


func _apply_shockwave(center_screen: Vector2, field_screen: Rect2) -> void:
	var elapsed: float = _draw_view.elapsed
	_wave_on = Recipe.is_shockwave_active(elapsed)
	var shown := _wave_on and _wave_enabled_for_tests
	_wave_rect.visible = shown
	_back_buffer.visible = shown
	if not _wave_on:
		return
	var extent: float = Recipe.shockwave_extent(float(_draw_view.radius)) * _render_scale
	var region := Rect2(center_screen - Vector2.ONE * extent, Vector2.ONE * extent * 2.0).intersection(field_screen)
	if region.size.x < 1.0 or region.size.y < 1.0:
		_wave_on = false
		_wave_rect.visible = false
		_back_buffer.visible = false
		return
	var local_origin := global_position if is_inside_tree() else Vector2.ZERO
	_wave_rect.position = region.position - local_origin
	_wave_rect.size = region.size
	_back_buffer.rect = Rect2(region.position - local_origin - Vector2.ONE * COPY_MARGIN, region.size + Vector2.ONE * COPY_MARGIN * 2.0)
	var canvas_to_pixels := Transform2D.IDENTITY
	if is_inside_tree():
		canvas_to_pixels = get_viewport().get_final_transform() * get_canvas_transform()
	var pixel_scale: float = maxf(0.001, canvas_to_pixels.get_scale().x)
	var px_per_game: float = _render_scale * pixel_scale
	var radius: float = _draw_view.radius
	var wave := Recipe.wave_strength(elapsed)
	var echo := Recipe.echo_strength(elapsed)
	_wave_material.set_shader_parameter("center_px", canvas_to_pixels * center_screen)
	_wave_material.set_shader_parameter("forward", Recipe._forward(_draw_view))
	_wave_material.set_shader_parameter("ring0", Vector4(
		Recipe.wave_radius(elapsed, radius) * px_per_game,
		Recipe.wave_half_width(elapsed) * px_per_game,
		Recipe.WAVE_AMP * px_per_game * wave,
		Recipe.WAVE_LIGHT * wave
	))
	_wave_material.set_shader_parameter("ring1", Vector4(
		maxf(0.0, Recipe.echo_radius(elapsed, radius)) * px_per_game,
		Recipe.echo_half_width(elapsed) * px_per_game,
		Recipe.ECHO_AMP * px_per_game * echo,
		Recipe.ECHO_LIGHT * echo
	))
	# 밀린 쪽이 전장 밖(띠 HUD·기둥) 화소를 끌어오지 않게 읽기 자리도 전장 안으로 묶는다(프레임버퍼 픽셀, GRT-046).
	var field_px_a: Vector2 = canvas_to_pixels * field_screen.position
	var field_px_b: Vector2 = canvas_to_pixels * field_screen.end
	_wave_material.set_shader_parameter("field_rect_px", Vector4(
		minf(field_px_a.x, field_px_b.x), minf(field_px_a.y, field_px_b.y), maxf(field_px_a.x, field_px_b.x), maxf(field_px_a.y, field_px_b.y)))
	_wave_material.set_shader_parameter("field_feather_px", FIELD_FEATHER * px_per_game)


func _build_children() -> void:
	if _built:
		return
	prewarm_assets()
	_back_buffer = BackBufferCopy.new()
	_back_buffer.name = "WildRoarBackBuffer"
	_back_buffer.copy_mode = BackBufferCopy.COPY_MODE_RECT
	_back_buffer.rect = Rect2(Vector2.ZERO, Vector2(240.0, 240.0))
	_back_buffer.visible = false
	add_child(_back_buffer)
	_wave_rect = ColorRect.new()
	_wave_rect.name = "WildRoarShockwaveRect"
	_wave_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wave_rect.color = Color.WHITE
	_wave_material = _get_shockwave_material_template().duplicate() as ShaderMaterial
	_wave_rect.material = _wave_material
	_wave_rect.visible = false
	add_child(_wave_rect)
	_overlay = Node2D.new()
	_overlay.name = "WildRoarOverlay"
	_overlay.z_index = OVERLAY_Z
	add_child(_overlay)
	_clip = Control.new()
	_clip.name = "WildRoarPlayfieldClip"
	_clip.position = Vector2.ZERO
	_clip.size = DEFAULT_GAME_SIZE
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_clip)
	_glow_layer = _make_layer("WildRoarGlow", FxLayer.ROLE_GLOW, true)
	_ink_layer = _make_layer("WildRoarInk", FxLayer.ROLE_INK, false)
	_spark_layer = _make_layer("WildRoarSpark", FxLayer.ROLE_SPARK, true)
	_clip.add_child(_glow_layer)
	_clip.add_child(_ink_layer)
	_clip.add_child(_spark_layer)
	_built = true


func _make_layer(layer_name: String, role: int, additive: bool) -> FxLayer:
	var layer := FxLayer.new()
	layer.name = layer_name
	layer.role = role
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if additive:
		layer.material = _get_add_material()
	return layer


func _shader_vector2(parameter: String) -> Vector2:
	if _wave_material == null:
		return Vector2.ZERO
	var value: Variant = _wave_material.get_shader_parameter(parameter)
	return value if value is Vector2 else Vector2.ZERO


func _shader_vector4(parameter: String) -> Vector4:
	if _wave_material == null:
		return Vector4.ZERO
	var value: Variant = _wave_material.get_shader_parameter(parameter)
	return value if value is Vector4 else Vector4.ZERO


# 전투 PSO 프리웜(battle_pso_prewarmer step35)이 붙이는 예열 노드로 쓴다: 첫 파면·메아리 두 박자를 번갈아 그려 모든 겹
# (화면 읽기 충격파 포함)의 파이프라인을 데운 뒤 스스로 내려간다. 부모(프리웜 캔버스)의 modulate 0.01 을 물려받아 보이지
# 않는다.
func begin_pso_warm() -> void:
	_build_children()
	_warm_frames_left = PSO_WARM_FRAMES
	var view: Object = _source_view
	view.serial = 0
	view.seed_value = 7
	view.duration = 1.8
	view.origin = Vector2(380.0, 690.0)
	view.radius = 180.0
	view.reflected = true
	view.ball_pos = Vector2(420.0, 560.0)
	view.reflect_dir = Vector2(0.3, -0.95)
	view.trail_points = PackedVector2Array([Vector2(420.0, 560.0), Vector2(430.0, 520.0), Vector2(440.0, 480.0)])
	view.trail_times = PackedFloat32Array([0.0, 0.0, 0.0])
	_game_offset = Vector2.ZERO
	_render_scale = 1.0
	_shake = Vector2.ZERO
	_width = DEFAULT_GAME_SIZE.x
	_mirrored = false
	visible = true
	set_process(true)


func _step_pso_warm() -> void:
	if is_inside_tree():
		_render_scale = maxf(0.25, get_viewport_rect().size.y / GAME_HEIGHT)
	var elapsed := 0.12 if _warm_frames_left % 2 == 1 else Recipe.ECHO_START + 0.08
	var view: Object = _source_view
	view.elapsed = elapsed
	view.trail_times = PackedFloat32Array([elapsed - 0.04, elapsed - 0.02, elapsed])
	view.last_update_msec = Time.get_ticks_msec()
	_draw_view.copy_from(_source_view)
	visible = true
	_apply_frame()
	_warm_frames_left -= 1
	if _warm_frames_left <= 0:
		tear_down(true)
