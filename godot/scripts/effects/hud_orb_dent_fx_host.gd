extends "res://scripts/core/battle_field_fx_host.gd"

# HUD 큰 구슬 범퍼 눌림 FX 호스트 (Claude 절차 FX 레인, 2026-09-15).
#
# 공이 기력구슬·활주구슬·보스 오브에 "들어갔다 튕겨나가는" 8프레임 동안
# (hud_bumper_dwell_state 가 물리 소유), 이 호스트가 세 겹을 얹는다:
#   1. 젤리 눌림 : BackBufferCopy(RECT) 로 이미 그려진 구슬 픽셀을 읽어
#                  hud_orb_dent.gdshader 가 접촉점 주변을 안으로 눌러 넣는다.
#                  방출 뒤에는 잔진동(뒤울림)과 링 파동이 0.28초 감쇠한다.
#   2. 공 사본   : 실제 공은 와이드 모드에서 HUD 아래(뒤)에 그려져 구슬에 가려진다.
#                  드로어가 dwell 중 실제 공을 alpha 0 으로 숨기고 완성 컨텍스트를
#                  넘겨주면, 사본 자식이 눌린 구슬 위에 법선 방향으로 납작해진 공을
#                  BallRenderer.draw_current 로 그린다(노드 FX 제외, 표시 전용).
#   3. 스플래시  : 방출 프레임 one-shot 액체 방울(구슬 색) — GPUParticles2D 고정 시드.
#
# 좌표 계약: 호스트는 스크린(캔버스 px) 원점·배율 1 에 둔다. 구슬 중심/반경은
# 전장 단위 → game_offset + field × render_scale 로 sync 시 변환한다. 공 사본만
# 자식 안에서 플레이필드 변환(draw_set_transform)을 건다.
# z: HUD(셸 즉시 드로우, z 0)보다 위, 공 생성 인트로 필러 오버레이(950)보다 아래.
# GRT-003: 드로우 경로에서 리소스 생성 금지 — 재질/텍스처는 prewarm_assets 가 만든다.
# GRT-062: 라운드/서브/리셋/취소 = set_active(false) 한 질의로 파티클·재질을 쉰다.
# GRT-039: 이산 재배치 오버레이 호스트라 물리 보간을 끈다.

const DENT_SHADER := preload("res://shaders/hud/hud_orb_dent.gdshader")

const HOST_NAME := "HudOrbDentFxHost"
const Z_INDEX := 940
const QUAD_RADIUS_FACTOR := 1.45
const SPLASH_AMOUNT := 18
const SPLASH_LIFETIME_SEC := 0.46
const SPLASH_SPEED_MIN := 220.0
const SPLASH_SPEED_MAX := 520.0
const SPLASH_SPREAD_DEG := 42.0
const PARTICLE_SEED_BASE := 250915
const DROPLET_TEXTURE_SIZE := 16
const ACTIVE_SYNC_GRACE_MSEC := 200

const ORB_SPLASH_COLORS := {
	"player_gauge": Color(0.62, 0.86, 1.0, 1.0),
	"player_dash": Color(1.0, 0.62, 0.40, 1.0),
	"boss_orb": Color(0.86, 0.62, 1.0, 1.0),
	"skill_orb": Color(1.0, 0.92, 0.66, 1.0),
}

static var _material_template: ShaderMaterial = null
static var _droplet_texture: Texture2D = null
static var _splash_base_material: ParticleProcessMaterial = null
static var _prewarm_assets_done := false

var _back_buffer_copy: BackBufferCopy = null
var _dent_rect: ColorRect = null
var _material: ShaderMaterial = null
var _ball_copy: Node2D = null
var _splash: GPUParticles2D = null
var _last_active_sync_msec := 0
var _last_splash_serial := 0
var _ball_copy_state: Dictionary = {}


class BallCopyLayer extends Node2D:
	var state: Dictionary = {}

	func _draw() -> void:
		if state.is_empty() or not bool(state.get("active", false)):
			return
		var renderer: Object = state.get("ball_renderer", null)
		if renderer == null or not renderer.has_method("draw_current"):
			return
		var context: Dictionary = state.get("ball_context", {})
		if context.is_empty():
			return
		var render_scale: float = maxf(0.01, float(state.get("render_scale", 1.0)))
		draw_set_transform(state.get("game_offset", Vector2.ZERO), 0.0, Vector2(render_scale, render_scale))
		renderer.draw_current(self, state.get("draw_pos", Vector2.ZERO), context, null, false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func prewarm_assets() -> void:
	if _prewarm_assets_done:
		return
	_get_material_template()
	_get_droplet_texture()
	_get_splash_base_material()
	_prewarm_assets_done = true


static func prewarm_assets_step() -> bool:
	prewarm_assets()
	return true


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"hud_orb_dent_shader_ready": DENT_SHADER != null,
		"hud_orb_dent_material_ready": _material_template != null,
		"hud_orb_dent_droplet_ready": _droplet_texture != null,
		"hud_orb_dent_splash_material_ready": _splash_base_material != null,
		"hud_orb_dent_uses_screen_texture": true,
		"hud_orb_dent_uses_back_buffer_copy": true,
		"hud_orb_dent_z_index": Z_INDEX,
	}


func _ready() -> void:
	z_as_relative = false
	z_index = Z_INDEX
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_ensure_children()
	if _last_active_sync_msec <= 0:
		set_active(false)


func prewarm_runtime_nodes() -> void:
	prewarm_assets()
	_ensure_children()
	set_active(false)


# state 키:
#   active(bool), view_size(Vector2 캔버스 px), game_offset(Vector2), render_scale(float),
#   orb_center_field(Vector2), orb_radius_field(float), obstacle_id(String),
#   normal(Vector2, 구슬 중심→접촉점), depth_field(float, 음수=뒤울림),
#   ripple_amp_field(float), ripple_phase(float), strength(float),
#   ball_copy(Dictionary: active, draw_pos(전장 단위), ball_context, ball_renderer),
#   splash_serial(int, 0 이면 없음), elapsed_sec(float)
func sync_state(state: Dictionary, enabled: bool) -> void:
	_ensure_children()
	var view_size: Vector2 = _as_vector2(state.get("view_size", Vector2.ZERO), Vector2.ZERO)
	var active_state := enabled and bool(state.get("active", false)) and view_size.x > 1.0 and view_size.y > 1.0
	if not active_state:
		set_active(false)
		return
	_last_active_sync_msec = Time.get_ticks_msec()
	process_mode = Node.PROCESS_MODE_INHERIT
	set_process(true)
	visible = true
	var game_offset: Vector2 = _as_vector2(state.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var render_scale: float = maxf(0.01, float(state.get("render_scale", 1.0)))
	var center_px: Vector2 = game_offset + _as_vector2(state.get("orb_center_field", Vector2.ZERO), Vector2.ZERO) * render_scale
	var radius_px: float = maxf(1.0, float(state.get("orb_radius_field", 55.0)) * render_scale)
	var normal: Vector2 = _as_vector2(state.get("normal", Vector2.UP), Vector2.UP)
	if normal.length_squared() < 0.0001:
		normal = Vector2.UP
	normal = normal.normalized()
	var depth_px: float = float(state.get("depth_field", 0.0)) * render_scale
	var quad_half := radius_px * QUAD_RADIUS_FACTOR
	var quad_rect := Rect2(center_px - Vector2(quad_half, quad_half), Vector2(quad_half, quad_half) * 2.0)
	_back_buffer_copy.visible = true
	# 제품 스트레치(canvas_items/expand)에서는 COPY_MODE_RECT 의 rect 가 프레임버퍼 복사
	# 영역과 어긋나 쿼드가 검은 사각형으로 찍힌다(실플레이 2026-09-15, 스트레치 QA 재현).
	# 스테이지4 파문·패배 색복원 호스트와 같이 전체 뷰포트 복사를 쓴다(눌림 프레임에만 활성).
	_back_buffer_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_dent_rect.visible = true
	_dent_rect.position = quad_rect.position
	_dent_rect.size = quad_rect.size
	_material.set_shader_parameter("view_size_px", view_size)
	_material.set_shader_parameter("orb_center_px", center_px)
	_material.set_shader_parameter("orb_radius_px", radius_px)
	_material.set_shader_parameter("contact_dir", normal)
	_material.set_shader_parameter("depth_px", depth_px)
	_material.set_shader_parameter("max_depth_px", maxf(1.0, float(state.get("max_depth_field", 12.0)) * render_scale))
	_material.set_shader_parameter("ripple_amp_px", maxf(0.0, float(state.get("ripple_amp_field", 0.0)) * render_scale))
	_material.set_shader_parameter("ripple_phase", float(state.get("ripple_phase", 0.0)))
	_material.set_shader_parameter("strength", clampf(float(state.get("strength", 1.0)), 0.0, 1.0))
	# 공 사본
	var ball_copy: Dictionary = state.get("ball_copy", {}) if state.get("ball_copy", {}) is Dictionary else {}
	_ball_copy_state = {
		"active": bool(ball_copy.get("active", false)),
		"draw_pos": _as_vector2(ball_copy.get("draw_pos", Vector2.ZERO), Vector2.ZERO),
		"ball_context": ball_copy.get("ball_context", {}),
		"ball_renderer": ball_copy.get("ball_renderer", null),
		"game_offset": game_offset,
		"render_scale": render_scale,
	}
	_ball_copy.state = _ball_copy_state
	_ball_copy.visible = bool(_ball_copy_state.get("active", false))
	_ball_copy.queue_redraw()
	# 스플래시: 방출 시리얼이 새로 오면 one-shot.
	var splash_serial := int(state.get("splash_serial", 0))
	if splash_serial > 0 and splash_serial != _last_splash_serial:
		_last_splash_serial = splash_serial
		_emit_splash(center_px + normal * radius_px, normal, str(state.get("obstacle_id", "")), splash_serial, render_scale * clampf(float(state.get("splash_scale", 1.0)), 0.3, 1.0))


func set_active(enabled: bool) -> void:
	visible = enabled
	if _back_buffer_copy != null and is_instance_valid(_back_buffer_copy):
		_back_buffer_copy.visible = enabled
	if _dent_rect != null and is_instance_valid(_dent_rect):
		_dent_rect.visible = enabled
	if _ball_copy != null and is_instance_valid(_ball_copy):
		_ball_copy.visible = false
		_ball_copy.state = {}
	if not enabled:
		set_process(false)
		if _splash != null and is_instance_valid(_splash):
			_splash.emitting = false
		_ball_copy_state = {}


# HUD 스크린 공간 호스트: 경화수월 반전이 배틀 스코프를 뒤집어도 HUD 구슬은 제자리다 → 스크린 스코프에 붙는다
# (suspend 는 배틀 스코프와 같이 받는다).
func attach_to_canvas(canvas: Node, deferred: bool = false) -> void:
	BattleFxRegistry.attach_screen_host(self, canvas, deferred)


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	_last_active_sync_msec = 0
	_last_splash_serial = 0
	if _material != null:
		_material.set_shader_parameter("depth_px", 0.0)
		_material.set_shader_parameter("ripple_amp_px", 0.0)
	super.tear_down(free_self)


func get_debug_status() -> Dictionary:
	return {
		"active": visible,
		"z_index": z_index,
		"has_back_buffer_copy": _back_buffer_copy != null and is_instance_valid(_back_buffer_copy),
		"copy_mode": _back_buffer_copy.copy_mode if _back_buffer_copy != null else -1,
		"copy_rect": _back_buffer_copy.rect if _back_buffer_copy != null else Rect2(),
		"dent_rect": Rect2(_dent_rect.position, _dent_rect.size) if _dent_rect != null else Rect2(),
		"depth_px": float(_material.get_shader_parameter("depth_px")) if _material != null else 0.0,
		"orb_center_px": _material.get_shader_parameter("orb_center_px") if _material != null else Vector2.ZERO,
		"orb_radius_px": float(_material.get_shader_parameter("orb_radius_px")) if _material != null else 0.0,
		"contact_dir": _material.get_shader_parameter("contact_dir") if _material != null else Vector2.ZERO,
		"ripple_amp_px": float(_material.get_shader_parameter("ripple_amp_px")) if _material != null else 0.0,
		"ball_copy_active": bool(_ball_copy_state.get("active", false)),
		"ball_copy_draw_pos": _ball_copy_state.get("draw_pos", Vector2.ZERO),
		"last_splash_serial": _last_splash_serial,
		"splash_emitting": _splash.emitting if _splash != null else false,
	}


func force_timeout_for_tests() -> void:
	_last_active_sync_msec = Time.get_ticks_msec() - ACTIVE_SYNC_GRACE_MSEC - 1
	_process(0.0)


func _process(_delta: float) -> void:
	if not visible:
		set_process(false)
		return
	# 동기화가 끊기면(소유자가 사라짐) 스스로 닫는다 — 잔상 방지.
	if Time.get_ticks_msec() - _last_active_sync_msec > ACTIVE_SYNC_GRACE_MSEC:
		set_active(false)


func _emit_splash(origin_px: Vector2, normal: Vector2, obstacle_id: String, serial: int, render_scale: float) -> void:
	if _splash == null or not is_instance_valid(_splash):
		return
	var material := _splash.process_material as ParticleProcessMaterial
	if material == null:
		return
	material.direction = Vector3(normal.x, normal.y, 0.0)
	material.initial_velocity_min = SPLASH_SPEED_MIN * render_scale
	material.initial_velocity_max = SPLASH_SPEED_MAX * render_scale
	material.gravity = Vector3(0.0, 640.0 * render_scale, 0.0)
	material.scale_min = 0.55 * render_scale
	material.scale_max = 1.15 * render_scale
	var color_key := "skill_orb" if obstacle_id.begins_with("skill_orb_") else obstacle_id
	material.color = ORB_SPLASH_COLORS.get(color_key, Color(0.9, 0.9, 1.0, 1.0))
	_splash.position = origin_px
	_splash.seed = PARTICLE_SEED_BASE + serial
	_splash.emitting = false
	_splash.restart()
	_splash.emitting = true


func _ensure_children() -> void:
	if _back_buffer_copy == null or not is_instance_valid(_back_buffer_copy):
		_back_buffer_copy = BackBufferCopy.new()
		_back_buffer_copy.name = "BackBufferCopy"
		_back_buffer_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		add_child(_back_buffer_copy)
	if _dent_rect == null or not is_instance_valid(_dent_rect):
		_dent_rect = ColorRect.new()
		_dent_rect.name = "HudOrbDentRect"
		_dent_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dent_rect.color = Color.WHITE
		add_child(_dent_rect)
	if _material == null:
		_material = _get_material_template().duplicate() as ShaderMaterial
		_dent_rect.material = _material
	if _ball_copy == null or not is_instance_valid(_ball_copy):
		_ball_copy = BallCopyLayer.new()
		_ball_copy.name = "HudOrbDentBallCopy"
		_ball_copy.visible = false
		add_child(_ball_copy)
	if _splash == null or not is_instance_valid(_splash):
		_splash = GPUParticles2D.new()
		_splash.name = "HudOrbDentSplash"
		_splash.one_shot = true
		_splash.explosiveness = 1.0
		_splash.amount = SPLASH_AMOUNT
		_splash.lifetime = SPLASH_LIFETIME_SEC
		_splash.local_coords = false
		_splash.use_fixed_seed = true
		_splash.seed = PARTICLE_SEED_BASE
		_splash.emitting = false
		_splash.texture = _get_droplet_texture()
		_splash.process_material = _get_splash_base_material().duplicate() as ParticleProcessMaterial
		add_child(_splash)


static func _get_material_template() -> ShaderMaterial:
	if _material_template != null:
		return _material_template
	_material_template = ShaderMaterial.new()
	_material_template.shader = DENT_SHADER
	_material_template.set_shader_parameter("view_size_px", Vector2(2020.0, 1246.0))
	_material_template.set_shader_parameter("depth_px", 0.0)
	_material_template.set_shader_parameter("ripple_amp_px", 0.0)
	_material_template.set_shader_parameter("strength", 1.0)
	return _material_template


static func _get_droplet_texture() -> Texture2D:
	if _droplet_texture != null:
		return _droplet_texture
	var size := DROPLET_TEXTURE_SIZE
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size - 1, size - 1) * 0.5
	for y in range(size):
		for x in range(size):
			var dist := Vector2(x, y).distance_to(center) / (float(size) * 0.5)
			# 가운데 밝은 코어 + 부드러운 가장자리(방울). 스트레이트 알파(GRT-065: ADD 아님).
			var alpha := clampf(1.0 - smoothstep(0.55, 1.0, dist), 0.0, 1.0)
			var core := clampf(1.0 - smoothstep(0.0, 0.45, dist), 0.0, 1.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha * (0.72 + 0.28 * core)))
	_droplet_texture = ImageTexture.create_from_image(image)
	return _droplet_texture


static func _get_splash_base_material() -> ParticleProcessMaterial:
	if _splash_base_material != null:
		return _splash_base_material
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = SPLASH_SPREAD_DEG
	material.initial_velocity_min = SPLASH_SPEED_MIN
	material.initial_velocity_max = SPLASH_SPEED_MAX
	material.gravity = Vector3(0.0, 640.0, 0.0)
	material.damping_min = 40.0
	material.damping_max = 120.0
	material.scale_min = 0.55
	material.scale_max = 1.15
	var alpha_curve := Curve.new()
	alpha_curve.add_point(Vector2(0.0, 1.0))
	alpha_curve.add_point(Vector2(0.6, 0.9))
	alpha_curve.add_point(Vector2(1.0, 0.0))
	var alpha_texture := CurveTexture.new()
	alpha_texture.curve = alpha_curve
	material.alpha_curve = alpha_texture
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 1.0))
	scale_curve.add_point(Vector2(1.0, 0.35))
	var scale_texture := CurveTexture.new()
	scale_texture.curve = scale_curve
	material.scale_curve = scale_texture
	_splash_base_material = material
	return _splash_base_material


static func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
