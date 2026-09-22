extends "res://scripts/core/battle_field_fx_host.gd"

# 스테이지7 아카무 리고 "구름장막" 연막 FX 호스트.
#
# 이전 상태: `stage7_akamu_playfield_renderer._draw_cloud` 가 채운 타원 1개 +
# 나선 배치 채움 원 50~60개(레이어 3 + 스파클 8 + 부유 덩어리 4)를 매 프레임
# 쌓았다. 8초(확장 0.28 + 지속 5.0 + 소멸 3.0)간 506x644px 를 덮는 스킬인데
# 결과가 "원 무더기"로 읽혔다.
#
# 이 호스트가 본체를 셰이더 쿼드 한 장으로 가져간다. 겹은 줄이지 않았고
# 셰이더 안에서 여섯 겹으로 다시 쌓았다.
#   1) 도메인 워프 billow 밀도 — 스크롤이 아니라 말려 오르는 결
#   2) 가장자리 침식 — 매끈한 타원이 아니라 찢어진 자락
#   3) 확장 전선 — 전개 위상에서만 살아 있는 방사 프론트
#   4) 자기 그림자 — 밀도 기울기 유한차분으로 위에서 든 빛
#   5) 차크라 산란 — 중심 광원이 얇은 곳을 통과해 번진다
#   6) 부유 정기 — 결을 따라 떠다니는 고주파 알갱이
#
# 합성: MIX 한 장. 구름장막은 은신 스킬이라 반드시 가려야 한다. ADD 로 만들면
# 보스가 비쳐서 스킬이 무의미해진다. 그래서 V3(잔상/홀로그램)처럼 MIX/ADD 두
# 장으로 쪼갤 이유가 없다.
#
# 좌표 계약(V3 호스트와 동일):
#   호스트: position = game_offset(스크린), scale = render_scale
#   클립  : Control.clip_contents=true, size = GAME_SIZE
#   자식  : 플레이필드 px 좌표 + shake_offset
#
# 시드는 개체 안정 원점에서만 뽑는다. 셰이크 위치를 시드로 쓰면 화면이 흔들릴
# 때 연기 무늬가 같이 튄다.
#
# 생명주기: `sync_state(state, false)` 또는 `tear_down()` 한 번이면 쿼드가
# 내려간다. 득점·서브·라운드 재시작·리셋·취소가 전부 이 한 질의를 지난다.
#
# 폴백: 렌더러의 절차 드로우는 남는다. 구름장막은 보스를 가리는 게임플레이
# 계약이라 품질 게이트 아래에서 사라지면 연출 손실이 아니라 판정 불가가 된다.

const VEIL_SHADER_PATH := "res://shaders/stage7_akamu_cloud_veil.gdshader"
const VfxTextureCache := preload("res://scripts/stages/stage7/stage7_akamu_vfx_texture_cache.gd")

const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const GAME_SIZE := Vector2(WidthPolicy.DEFAULT_PLAYFIELD_WIDTH, WidthPolicy.PLAYFIELD_HEIGHT)
# 잔상 호스트(10)보다 아래. 연막은 배경 쪽에 깔리고 잔상/홀로그램이 그 위다.
const Z_INDEX := 8
# 셰이더가 자기 타원 마스크를 만든다. 쿼드는 넉넉히 잡아 자락이 잘리지 않게 한다.
const QUAD_MARGIN := 1.14

static var _veil_shader: Shader = null
static var _assets_ready: bool = false

var elapsed_sec := 0.0

var _field_size := GAME_SIZE
var _playfield_clip: Control = null
var _veil_sprite: Sprite2D = null
var _veil_material: ShaderMaterial = null
var _children_built: bool = false


static func prewarm_assets() -> void:
	if _assets_ready:
		return
	VfxTextureCache.prewarm()
	var loaded: Resource = load(VEIL_SHADER_PATH)
	_veil_shader = loaded as Shader
	_assets_ready = _veil_shader != null


static func is_pipeline_ready() -> bool:
	return _assets_ready and _veil_shader != null


static func build_pipeline_status() -> Dictionary:
	return {
		"cloud_veil_shader_ready": _veil_shader != null,
		"cloud_veil_assets_ready": _assets_ready,
	}


static func debug_reset_static_cache() -> void:
	_veil_shader = null
	_assets_ready = false


func _ready() -> void:
	z_as_relative = false
	z_index = Z_INDEX
	_build_children()
	set_active(false)


func prewarm_runtime_nodes() -> void:
	prewarm_assets()
	_build_children()
	set_active(false)


func has_runtime_nodes() -> bool:
	return _children_built


# 렌더러가 프레임당 1회 호출한다. active=false 한 번이면 전부 내려간다.
func sync_state(state: Dictionary, active: bool) -> void:
	_build_children()
	if not _children_built or not active or state.is_empty():
		set_active(false)
		return
	var alpha: float = clampf(float(state.get("alpha", 0.0)), 0.0, 1.0)
	var size_px: Vector2 = _as_vector2(state.get("ellipse_size", Vector2.ZERO), Vector2.ZERO)
	if alpha <= 0.002 or size_px.x <= 40.0:
		set_active(false)
		return

	var render_scale: float = maxf(0.01, float(state.get("render_scale", 1.0)))
	position = _as_vector2(state.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	scale = Vector2(render_scale, render_scale)
	_field_size = Vector2(float(state.get("width", GAME_SIZE.x)), float(state.get("height", GAME_SIZE.y)))
	_playfield_clip.size = _field_size
	# 활성 경로는 set_active 하나로 모은다. 공용 베이스의 tear_down 이 끈
	# process_mode 복원이 여기서만 일어난다.
	set_active(true)
	_playfield_clip.visible = true
	elapsed_sec = float(state.get("elapsed_sec", elapsed_sec))

	var shake: Vector2 = _as_vector2(state.get("shake_offset", Vector2.ZERO), Vector2.ZERO)
	var center: Vector2 = _as_vector2(state.get("ellipse_center", _field_size * 0.5), _field_size * 0.5)
	var radius_px: Vector2 = size_px * 0.5
	var quad_px: Vector2 = radius_px * 2.0 * QUAD_MARGIN
	var expanding: bool = bool(state.get("expanding", false))

	_veil_sprite.position = center + shake
	var tex: Texture2D = _veil_sprite.texture
	var tex_size: Vector2 = tex.get_size() if tex != null else Vector2(64.0, 64.0)
	_veil_sprite.scale = Vector2(
		quad_px.x / maxf(1.0, tex_size.x),
		quad_px.y / maxf(1.0, tex_size.y)
	)
	_veil_sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
	_veil_sprite.visible = true

	# 값이 변하는 유니폼만 개별 setter 로 덮는다. 드로 경로 무할당 계약.
	_veil_material.set_shader_parameter("elapsed", elapsed_sec)
	_veil_material.set_shader_parameter("radius_px", radius_px)
	_veil_material.set_shader_parameter(
		"expand", clampf(float(state.get("eased_expand", 1.0)), 0.0, 1.0)
	)
	_veil_material.set_shader_parameter("sustain", 0.0 if expanding else 1.0)
	# 지면선을 쿼드 정규화 좌표로 환산한다. 쿼드 반높이는 radius*QUAD_MARGIN 이라
	# 그 기준으로 나눠야 셰이더의 -1..1 공간과 맞는다. 착지 y 가 없으면 1.0
	# (쿼드 바닥 = 지면)으로 두어 기존 동작을 유지한다.
	var quad_half_h: float = maxf(1.0, radius_px.y * QUAD_MARGIN)
	var ground_y: float = float(state.get("ground_y", center.y + quad_half_h))
	_veil_material.set_shader_parameter(
		"ground_v", clampf((ground_y - center.y) / quad_half_h, -1.5, 1.5)
	)
	# 셰이더가 쿼드 여유를 알아야 자락이 쿼드 안에서 0 에 닿는다. 안 넘기면
	# 좌우가 하드 컷으로 잘린다.
	_veil_material.set_shader_parameter("quad_margin", QUAD_MARGIN)


func set_active(enabled: bool) -> void:
	visible = enabled
	if enabled:
		# 공용 FX 베이스의 tear_down 이 process_mode 를 끈다. 재활성은 명시 복원이다.
		process_mode = Node.PROCESS_MODE_INHERIT
		return
	if _playfield_clip != null and is_instance_valid(_playfield_clip):
		_playfield_clip.visible = false
	if _veil_sprite != null and is_instance_valid(_veil_sprite):
		_veil_sprite.visible = false


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	super.tear_down(free_self)


# 실창 QA 전용. 개체 시드는 인스턴스 id 에서 나와 실행마다 달라지므로, 픽셀 판정을
# 결정적으로 만들려는 QA 가 캡처 직전에 고정한다. 생산 경로는 부르지 않는다.
func debug_set_seed(value: float) -> void:
	if _veil_material != null:
		_veil_material.set_shader_parameter("seed", value)


func get_debug_status() -> Dictionary:
	var clip_ok: bool = (
		_playfield_clip != null
		and is_instance_valid(_playfield_clip)
		and _playfield_clip.clip_contents
		and _playfield_clip.size.is_equal_approx(_field_size)
	)
	var veil_visible: bool = (
		_veil_sprite != null and is_instance_valid(_veil_sprite) and _veil_sprite.visible
	)
	return {
		"children_built": _children_built,
		"playfield_size": _field_size,
		"host_visible": visible,
		"playfield_clip_ok": clip_ok,
		"veil_visible": veil_visible,
		"veil_parented_to_clip": (
			_veil_sprite != null
			and is_instance_valid(_veil_sprite)
			and _veil_sprite.get_parent() == _playfield_clip
		),
		"residual_visual_count": 1 if (veil_visible and not visible) else 0,
		"elapsed_sec": elapsed_sec,
	}


func _build_children() -> void:
	if _children_built:
		return
	if not is_pipeline_ready():
		return
	_playfield_clip = Control.new()
	_playfield_clip.name = "AkamuCloudVeilPlayfieldClip"
	_playfield_clip.position = Vector2.ZERO
	_playfield_clip.size = GAME_SIZE
	# GRT-045: Control.clip_contents 는 Node2D 자식도 rect 로 자른다.
	# clip_children 마스크 방식은 금지(블렌드 스프라이트를 못 자른다).
	_playfield_clip.clip_contents = true
	_playfield_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_playfield_clip)

	_veil_material = ShaderMaterial.new()
	_veil_material.shader = _veil_shader
	# 시드는 인스턴스 고유·프레임 불변. 셰이크와 무관해야 한다.
	_veil_material.set_shader_parameter("seed", float(get_instance_id() % 977) * 0.0131)

	# GRT-038: 배율이 걸리는 셰이더 스프라이트는 TextureRect 가 아니라 Sprite2D.
	_veil_sprite = Sprite2D.new()
	_veil_sprite.name = "AkamuCloudVeilQuad"
	_veil_sprite.texture = VfxTextureCache.get_texture(VfxTextureCache.KEY_FLAT_DISC)
	_veil_sprite.material = _veil_material
	_veil_sprite.centered = true
	_veil_sprite.visible = false
	_playfield_clip.add_child(_veil_sprite)

	_children_built = true


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
