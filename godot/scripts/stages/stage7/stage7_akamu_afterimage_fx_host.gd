extends "res://scripts/core/battle_field_fx_host.gd"

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# Stage 7 아카무 잔상 / 홀로그램 / 초고속 FX 호스트 (배치 V3).
#
# 이전 상태: `stage7_akamu_playfield_renderer.gd` 가 세 채널을 전부 절차
# 프리미티브로 그렸다. 홀로그램 스캔라인 3줄 = `draw_line`, 대쉬 웨이크 3줄 =
# `draw_line`, 잔상 = 보스 프레임 반투명 복사, 분신 소멸 글리치 = `draw_line`.
# 셰이더 정석 소재를 선으로 그린 임시 계약이었다.
#
# 이 호스트가 그 세 채널을 가져간다.
#   1) 홀로그램 / 탈출 실루엣 — 글리치 찢김 + 색분리 + 채움 스캔 밴드 + 증발
#      절단선 + Tween 붕괴 섬광.
#   2) 초고속 잔상 / 대쉬 웨이크 — Line2D 리본 1개로 만든 **시간축 스트리크**
#      (반투명 원 복사가 아니다) + 웨이크 쿼드 + GPUParticles2D 불티.
#      2026-10-05: 금빛 가산 광원에서 은은한 어두운 보라 먹(MIX 몸통 셰이더)으로 바꿨다. 원본 trail 도
#      어두운 보라 고스트였다. 리본 점·웨이크·환영이 전부 보스 몸 그림 중심 한 줄에 서고, 먹이 몸통을
#      덮지 않게 웨이크 머리와 리본 머리를 몸 뒤로 물린다(호스트는 보스보다 위 z 다).
#   3) 분신 — 본체와 갈리는 접지 발광 + 상시 스캔이 걸린 글리치 몸통. 등장과
#      소멸이 같은 절단선 하나로 표현된다.
#
# 2026-09-25 묵선(환격전화): 위 1)~3)의 찢김·색분리·스캔 밴드·주사 띠·간섭 노이즈·플리커를 모두 끄고
# 먹 그림자 몸통 + 진홍 테 빛(묵선의 진홍 띠)으로 바꿨다. 셰이더는 그대로이고 유니폼만 바뀐다:
# 공통 묶음이 글리치 계열을 0 으로 싣고, 채널 묶음과 프레임 갱신은 더는 글리치 값을 올리지 않는다.
# 증발 절단선(진홍 경계)·림 발광·접지 발광·붕괴 섬광은 남는다.
#
# 합성 역할 분리(=셰이더 2장 근거, smasher_plasma_fx_host 선례와 동일):
#   실체 = MIX (`stage7_akamu_hologram_glitch.gdshader`)
#   빛   = ADD (`stage7_akamu_afterimage.gdshader`)
# `render_mode` 는 셰이더 단위 상수라 uniform 으로 전환할 수 없다. 채널별로
# 쪼개지 않았기 때문에 이 두 장이 아홉 개 드로 헬퍼를 전부 덮는다.
#
# 좌표 계약 (smasher_plasma_fx_host / stage_ball_spawn_intro_fx_host 선례)
#   호스트: position = game_offset(스크린), scale = render_scale
#   클립  : Control.clip_contents=true, size = 현재 정책 폭 x 높이(게임 단위)
#           ⚠ `clip_children` 마스크 방식은 ADD 스프라이트를 못 자른다. 금지.
#   자식  : 플레이필드 px 좌표 + shake_offset
#
# 셰이더 시드는 개체 id 같은 **안정 원점**에서만 뽑는다. 셰이크 위치를 시드로
# 쓰면 화면이 흔들릴 때 잔상 무늬가 같이 튄다.
#
# 드로 경로 무할당: 유니폼 묶음은 전부 `const` 딕셔너리다. 프레임마다 딕셔너리
# 리터럴을 만들지 않고, 값이 변하는 유니폼만 개별 setter 로 덮는다. 노드는
# 부트 프리웜에서 풀로 만들어 두고 재사용한다.
#
# 생명주기: `sync_state(state, false)` 또는 `tear_down()` 한 번이면 모든 자식
# 스프라이트/리본/파티클/Tween 이 내려간다. 득점·서브·라운드 재시작·리셋·취소
# 경로가 전부 이 한 질의를 지난다.

const VfxTextureCache := preload("res://scripts/stages/stage7/stage7_akamu_vfx_texture_cache.gd")

const HOST_NAME := "Stage7AkamuAfterimageFxHost"
const GLITCH_SHADER_PATH := "res://shaders/stage7_akamu_hologram_glitch.gdshader"
const LIGHT_SHADER_PATH := "res://shaders/stage7_akamu_afterimage.gdshader"

# 기본 캔버스 크기. 활성 sync_state에서 정책 폭을 받으며 80px 인셋은 없다.
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const GAME_SIZE := Vector2(WidthPolicy.DEFAULT_PLAYFIELD_WIDTH, WidthPolicy.PLAYFIELD_HEIGHT)
const Z_INDEX := 10

# 상태 소유자 상한과 락스텝. 초과분은 그리지 않는다(풀 고정).
const SUPERSPEED_GHOST_POOL := 5
const ESCAPE_GHOST_POOL := 5
const CLONE_POOL := 8
const TRAIL_RIBBON_MAX_POINTS := 30
const SPARK_AMOUNT := 10
const SPARK_FIXED_FPS := 30

const GHOST_SPRITE_SIZE := Vector2(128.0, 128.0)
const CLONE_VISUAL_CENTER_Y_OFFSET := 12.0
const ESCAPE_VISUAL_CENTER_Y_OFFSET := 12.0

const WAKE_LENGTH_PX := 210.0
const WAKE_HEIGHT_PX := 92.0
# 웨이크 머리는 몸 중심에서 이만큼 뒤에서 시작한다(돌진 시트의 뒤쪽 몸 끝은 몸 중심 뒤 27~60px).
const WAKE_HEAD_GAP_PX := 30.0
# 리본 머리 쪽(최신) 점 중 몸 중심 반경 안의 것은 잇지 않는다. 멈춰 있는 동안 몸 위에 쌓인 점이
# 몸통에 먹을 칠하지 않게 한다.
const TRAIL_HEAD_CLEARANCE_PX := 34.0
const TRAIL_RIBBON_WIDTH_PX := 54.0
const COLLAPSE_FLASH_SEC := 0.34
const COLLAPSE_FLASH_SIZE_PX := 300.0

# 채널 팔레트. 허깨비(옛 홀로그램)·탈출 잔상·그림자 분신은 먹 그림자 몸통에 진홍 테 빛, 황금 분신은
# 금색이다(옛 시안 홀로그램·보랏빛 분신은 2026-09-25 에 걷었다). 극정호신 꼬리는 2026-10-05 에 금빛에서
# 은은한 어두운 보라 먹으로 바꿨다(사용자 "이펙트가 너무과함 은은한 어두운 보라색으로").
const HOLOGRAM_TINT := Color(0.36, 0.30, 0.34)
const HOLOGRAM_HOT := Color(0.96, 0.36, 0.26)
const ESCAPE_TINT := Color(0.38, 0.31, 0.34)
const ESCAPE_HOT := Color(0.96, 0.42, 0.30)
const SUPERSPEED_GHOST_TINT := Color(0.36, 0.22, 0.50)
const SUPERSPEED_GHOST_HOT := Color(0.58, 0.40, 0.82)
# 꼬리 먹 틴트. 흰 스트리크 조각에서 몸통 셰이더 색은 틴트 x 1.34 라 화면 먹색은 약 (0.24, 0.12, 0.34).
const SUPERSPEED_INK_TINT := Color(0.18, 0.09, 0.255)
const SUPERSPEED_INK_HOT := Color(0.46, 0.30, 0.66)
# 불티는 가산이라 밝은 보라 대신 옅은 보라 빛가루만 남긴다.
const SUPERSPEED_MOTE_COLOR := Color(0.46, 0.30, 0.68, 0.42)
const WAKE_INK_ALPHA := 0.42
const TRAIL_INK_ALPHA := 0.55
const SUPERSPEED_GHOST_ALPHA := 0.60
const SHADOW_CLONE_TINT := Color(0.34, 0.28, 0.33)
const SHADOW_CLONE_HOT := Color(0.94, 0.32, 0.24)
const SHADOW_CLONE_GLOW := Color(0.86, 0.26, 0.18)
const GOLDEN_CLONE_TINT := Color(1.0, 0.82, 0.32)
const GOLDEN_CLONE_HOT := Color(1.0, 0.96, 0.66)
const GOLDEN_CLONE_GLOW := Color(1.0, 0.74, 0.22)

# --- 채널별 정적 유니폼 묶음 (드로 경로 무할당) --------------------------------
# 먹 그림자 공통값: 찢김·색분리·스캔 밴드·주사 띠·간섭 노이즈·플리커 0. 채널 묶음은 이 값을 덮지 않는다.
const GLITCH_COMMON_PARAMS := {
	"cut_edge_width": 0.07,
	"tear_bands": 18.0,
	"glitch": 0.0,
	"chroma_local": 0.0,
	"scan_depth": 0.0,
	"sweep_gain": 0.0,
	"noise_depth": 0.0,
	"flicker": 0.0,
}
const SUPERSPEED_GHOST_PARAMS := {
	"rim_gain": 0.55,
	"source_color_mix": 0.08,
	"cut_low": 0.0,
}
# 꼬리 먹(웨이크 쿼드·리본): 흰 스트리크 조각의 알파를 그대로 먹 농도로 쓴다. 테 빛·원본색·절단선 없이
# 조각 전체(UV 0~1)를 읽는다. 몸통 셰이더의 주사 띠 알파 보정(+0.28)은 sweep_gain 과 따로 남아
# 먹을 가로지르는 띠로 보이므로, 시드 0·속도 0 으로 띠를 조각 위 끝(알파 0)에 세워 둔다.
const SUPERSPEED_INK_PARAMS := {
	"rim_gain": 0.0,
	"source_color_mix": 0.0,
	"cut_low": 0.0,
	"region_uv_min": Vector2.ZERO,
	"region_uv_size": Vector2.ONE,
	"seed": 0.0,
	"sweep_speed": 0.0,
}
const ESCAPE_GHOST_PARAMS := {
	"rim_gain": 1.25,
	"source_color_mix": 0.10,
}
const HOLOGRAM_BODY_PARAMS := {
	"rim_gain": 1.35,
	"source_color_mix": 0.0,
}
const CLONE_BODY_PARAMS := {
	"rim_gain": 1.60,
}
# 방사형 광원(접지 발광 / 헤일로 / 섬광)은 진행축 항을 끄고 저주파 맥동만 쓴다.
const RADIAL_LIGHT_PARAMS := {
	"flow_speed": 0.0,
	"striation_gain": 0.0,
	"head_bloom_gain": 0.32,
	"taper": 0.6,
	"head_bias": 0.5,
	"sparkle": 0.32,
	"pulse_speed": 3.6,
	"chroma_uv": 0.0,
}

static var _glitch_shader: Shader = null
static var _light_shader: Shader = null

var elapsed_sec := 0.0

var _field_size := GAME_SIZE
var _playfield_clip: Control = null
var _wake_streak: Sprite2D = null
var _wake_sparks: GPUParticles2D = null
var _trail_ribbon: Line2D = null
var _superspeed_ghosts: Array[Sprite2D] = []
var _escape_ghosts: Array[Sprite2D] = []
var _clone_bodies: Array[Sprite2D] = []
var _clone_glows: Array[Sprite2D] = []
var _hologram_body: Sprite2D = null
var _hologram_halo: Sprite2D = null
var _collapse_flash: Sprite2D = null
var _collapse_tween: Tween = null
var _hologram_was_active := false
var _children_built := false
var _trail_point_count := 0


static func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


# 부트 스텝 선두는 베이크 사다리다. 텍스처 조각이 전부 구워진 뒤에 셰이더를
# 올린다 — 핫패스 lazy init 금지(GRT-003)와 같은 이유로 호출당 1작업.
static func prewarm_assets_step() -> bool:
	if not VfxTextureCache.prewarm_step():
		return false
	if _glitch_shader == null:
		_glitch_shader = load(GLITCH_SHADER_PATH) as Shader
		return false
	if _light_shader == null:
		_light_shader = load(LIGHT_SHADER_PATH) as Shader
		return false
	return true


static func is_pipeline_ready() -> bool:
	return _glitch_shader != null and _light_shader != null and VfxTextureCache.is_ready()


static func build_pipeline_status() -> Dictionary:
	prewarm_assets()
	return {
		"stage7_akamu_afterimage_glitch_shader_ready": _glitch_shader != null,
		"stage7_akamu_afterimage_light_shader_ready": _light_shader != null,
		"stage7_akamu_afterimage_streak_texture_ready":
			VfxTextureCache.get_texture(VfxTextureCache.KEY_SPEED_STREAK) != null,
		"stage7_akamu_afterimage_soft_glow_texture_ready":
			VfxTextureCache.get_texture(VfxTextureCache.KEY_SOFT_GLOW) != null,
		"stage7_akamu_afterimage_superspeed_ghost_pool": SUPERSPEED_GHOST_POOL,
		"stage7_akamu_afterimage_escape_ghost_pool": ESCAPE_GHOST_POOL,
		"stage7_akamu_afterimage_clone_pool": CLONE_POOL,
		"stage7_akamu_afterimage_trail_ribbon_max_points": TRAIL_RIBBON_MAX_POINTS,
		"stage7_akamu_afterimage_z_index": Z_INDEX,
	}


static func debug_reset_static_cache() -> void:
	_glitch_shader = null
	_light_shader = null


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


# 렌더러가 프레임당 1회 호출한다. `active=false` 한 번이면 전 채널이 내려간다.
func sync_state(state: Dictionary, active: bool) -> void:
	_build_children()
	if not _children_built or not active or state.is_empty():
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
	var texture_value: Variant = state.get("ghost_texture", null)
	var ghost_texture: Texture2D = texture_value as Texture2D if texture_value is Texture2D else null
	var region_value: Variant = state.get("ghost_region", null)
	var ghost_region: Rect2 = region_value if region_value is Rect2 else Rect2()
	var has_ghost_frame: bool = ghost_texture != null \
		and ghost_region.size.x > 0.0 \
		and ghost_region.size.y > 0.0

	_sync_dash_wake(state, shake)
	_sync_trail_ribbon(state, shake)
	_sync_superspeed_ghosts(state, shake, ghost_texture, ghost_region, has_ghost_frame)
	_sync_escape_ghosts(state, shake, ghost_texture, ghost_region, has_ghost_frame)
	_sync_hologram(state, shake, ghost_texture, ghost_region, has_ghost_frame)
	_sync_clones(state, shake, ghost_texture, ghost_region, has_ghost_frame)


func set_active(enabled: bool) -> void:
	visible = enabled
	if enabled:
		# 공용 FX 베이스의 tear_down 이 process_mode 를 끈다. 재활성은 명시 복원이다.
		process_mode = Node.PROCESS_MODE_INHERIT
		return
	# 비활성 경로는 단일 질의다. 득점/서브/라운드 재시작/리셋/취소가 전부
	# 여기로 수렴하므로 잔상·분신·리본·불똥·Tween 이 남지 않는다.
	_hologram_was_active = false
	if _playfield_clip != null and is_instance_valid(_playfield_clip):
		_playfield_clip.visible = false
	_hide_sprite(_wake_streak)
	_hide_sprite(_hologram_body)
	_hide_sprite(_hologram_halo)
	_hide_sprite(_collapse_flash)
	for sprite in _superspeed_ghosts:
		_hide_sprite(sprite)
	for sprite in _escape_ghosts:
		_hide_sprite(sprite)
	for sprite in _clone_bodies:
		_hide_sprite(sprite)
	for sprite in _clone_glows:
		_hide_sprite(sprite)
	_hide_ribbon()
	if _wake_sparks != null and is_instance_valid(_wake_sparks):
		_wake_sparks.emitting = false
		_wake_sparks.visible = false
	_kill_collapse_tween()


func tear_down(free_self: bool = false) -> void:
	set_active(false)
	elapsed_sec = 0.0
	super.tear_down(free_self)


func get_debug_status() -> Dictionary:
	var visible_ghosts := _count_visible(_superspeed_ghosts)
	var visible_escape := _count_visible(_escape_ghosts)
	var visible_clones := _count_visible(_clone_bodies)
	var visible_clone_glows := _count_visible(_clone_glows)
	var ribbon_visible: bool = _trail_ribbon != null and _trail_ribbon.visible
	var wake_visible: bool = _wake_streak != null and _wake_streak.visible
	var hologram_visible: bool = _hologram_body != null and _hologram_body.visible
	var halo_visible: bool = _hologram_halo != null and _hologram_halo.visible
	var flash_visible: bool = _collapse_flash != null and _collapse_flash.visible
	var sparks_emitting: bool = _wake_sparks != null and _wake_sparks.emitting
	return {
		"active": visible,
		"z_index": z_index,
		"z_as_relative": z_as_relative,
		"children_built": _children_built,
		"playfield_size": _field_size,
		"pipeline_ready": is_pipeline_ready(),
		"playfield_clip_active": (
			_playfield_clip != null
			and is_instance_valid(_playfield_clip)
			and _playfield_clip.clip_contents
			and _playfield_clip.size.is_equal_approx(_field_size)
		),
		"layers_clipped_to_playfield": _all_layers_parented_to_clip(),
		"wake_streak_visible": wake_visible,
		"wake_sparks_emitting": sparks_emitting,
		"trail_ribbon_visible": ribbon_visible,
		"trail_ribbon_point_count": _trail_point_count,
		"superspeed_ghost_visible_count": visible_ghosts,
		"escape_ghost_visible_count": visible_escape,
		"clone_body_visible_count": visible_clones,
		"clone_glow_visible_count": visible_clone_glows,
		"hologram_body_visible": hologram_visible,
		"hologram_halo_visible": halo_visible,
		"collapse_flash_visible": flash_visible,
		"collapse_tween_running": _collapse_tween != null and _collapse_tween.is_valid(),
		# ★틱 관측 지렛대. `is_valid()` 는 Tween 이 살아 있는지만 알려 주고 그것이
		# **나아가는지**는 알려 주지 않는다. `create_tween()` 은 노드 바인드라
		# 이 호스트의 process_mode 가 꺼지면 경과가 멈춘다 — 그래서 이 값 하나가
		# "프로세스가 실제로 도는가"를 헤드리스에서 관측 가능하게 만든다.
		# 방출 플래그(`wake_sparks_emitting`)나 가시 노드 수는 process_mode 와
		# 무관하게 참이므로 그 축을 건드리지 못한다.
		# per-frame 비용 0: 기존 객체 조회 한 번, 디버그 표면에서만 읽는다.
		"collapse_tween_elapsed": (
			_collapse_tween.get_total_elapsed_time()
			if _collapse_tween != null and _collapse_tween.is_valid()
			else 0.0
		),
		# 라운드 종료 잔여 검사용 단일 수치. 0 이어야 한다.
		"residual_visual_count": (
			visible_ghosts
			+ visible_escape
			+ visible_clones
			+ visible_clone_glows
			+ (1 if ribbon_visible else 0)
			+ (1 if wake_visible else 0)
			+ (1 if hologram_visible else 0)
			+ (1 if halo_visible else 0)
			+ (1 if flash_visible else 0)
			+ (1 if sparks_emitting else 0)
		),
	}


# ---------------------------------------------------------------- channels

# 대쉬 웨이크: 원본의 draw_line 3줄을 진행축 먹 쿼드 + 보라 불티로 치환.
func _sync_dash_wake(state: Dictionary, shake: Vector2) -> void:
	var dash_direction: int = clampi(int(state.get("dash_direction", 0)), -1, 1)
	var superspeed_active: bool = bool(state.get("superspeed_active", false))
	var streak_texture := VfxTextureCache.get_texture(VfxTextureCache.KEY_SPEED_STREAK)
	if not superspeed_active or dash_direction == 0 or streak_texture == null:
		_hide_sprite(_wake_streak)
		_wake_sparks.emitting = false
		_wake_sparks.visible = false
		return
	var texture_size: Vector2 = streak_texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		_hide_sprite(_wake_streak)
		return
	# dash_center 는 방어막 중심 = 보스 몸 그림 중심이다.
	var center: Vector2 = _as_vector2(state.get("dash_center", _field_size * 0.5), _field_size * 0.5) + shake
	# 머리(u=1)가 보스 쪽, 꼬리가 진행 반대쪽. 진행이 -x 면 x 배율을 뒤집는다. 머리는 몸 뒤로 물린다.
	var head: Vector2 = center + Vector2(float(-dash_direction) * WAKE_HEAD_GAP_PX, 0.0)
	_wake_streak.texture = streak_texture
	_wake_streak.region_rect = Rect2(Vector2.ZERO, texture_size)
	_wake_streak.position = head + Vector2(float(-dash_direction) * WAKE_LENGTH_PX * 0.5, 0.0)
	_wake_streak.scale = Vector2(
		float(dash_direction) * WAKE_LENGTH_PX / texture_size.x,
		WAKE_HEIGHT_PX / texture_size.y
	)
	_wake_streak.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_wake_streak.visible = true
	_apply_ink_params(_wake_streak.material as ShaderMaterial, WAKE_INK_ALPHA)
	_wake_sparks.position = head
	_wake_sparks.visible = true
	_wake_sparks.emitting = true
	var process_material := _wake_sparks.process_material as ParticleProcessMaterial
	if process_material != null:
		process_material.direction = Vector3(float(-dash_direction), 0.0, 0.0)


# 초고속 잔상: 상태 소유자의 trail 점들을 **한 줄의 스트리크 리본**으로 잇는다.
# 원본은 같은 배열을 반투명 보스 복사 30장으로 그렸다. 시간축으로 흐려지는
# 스트리크가 되어야 한다는 게 이 채널의 요구다.
func _sync_trail_ribbon(state: Dictionary, shake: Vector2) -> void:
	var trail_value: Variant = state.get("trails", [])
	if not (trail_value is Array):
		_hide_ribbon()
		return
	var trails: Array = trail_value
	var first_index: int = maxi(0, trails.size() - TRAIL_RIBBON_MAX_POINTS)
	# 머리 쪽(최신) 점이 몸 중심 반경 안이면 잇지 않는다. 먹 리본이 몸통을 덮지 않게 한다.
	var end_index: int = trails.size()
	var body_value: Variant = state.get("dash_center", null)
	if body_value is Vector2:
		var body_center: Vector2 = body_value
		while end_index > first_index:
			var newest: Variant = trails[end_index - 1]
			if not (newest is Dictionary):
				break
			var newest_center: Vector2 = _as_vector2((newest as Dictionary).get("center", Vector2.ZERO), Vector2.ZERO)
			if newest_center.distance_to(body_center) >= TRAIL_HEAD_CLEARANCE_PX:
				break
			end_index -= 1
	var usable: int = end_index - first_index
	if usable < 2:
		_hide_ribbon()
		return
	# 배열은 오래된 것부터다. 그대로 꼬리 -> 머리 순서로 이어 붙이면 리본
	# UV.x 가 0(꼬리) -> 1(머리) 로 흘러 스트리크 조각의 진행축 계약과 맞는다.
	_resize_ribbon(usable)
	var newest_alpha := 0.0
	for slot in range(usable):
		var entry_value: Variant = trails[first_index + slot]
		if not (entry_value is Dictionary):
			continue
		var entry: Dictionary = entry_value
		_trail_ribbon.set_point_position(
			slot,
			_as_vector2(entry.get("center", Vector2.ZERO), Vector2.ZERO) + shake
		)
		newest_alpha = clampf(float(entry.get("alpha", 0.0)), 0.0, 1.0)
	if newest_alpha <= 0.004:
		_hide_ribbon()
		return
	_trail_ribbon.visible = true
	_trail_ribbon.modulate = Color(1.0, 1.0, 1.0, newest_alpha)
	_apply_ink_params(_trail_ribbon.material as ShaderMaterial, TRAIL_INK_ALPHA)


func _sync_superspeed_ghosts(
	state: Dictionary,
	shake: Vector2,
	ghost_texture: Texture2D,
	ghost_region: Rect2,
	has_ghost_frame: bool
) -> void:
	var ghost_value: Variant = state.get("superspeed_ghosts", [])
	var slot := 0
	if has_ghost_frame and ghost_value is Array:
		for entry_value in (ghost_value as Array):
			if slot >= SUPERSPEED_GHOST_POOL:
				break
			if not (entry_value is Dictionary):
				continue
			var entry: Dictionary = entry_value
			if float(entry.get("delay_remaining_sec", 0.0)) > 0.0:
				continue
			var alpha: float = clampf(float(entry.get("alpha", 0.0)), 0.0, 1.0)
			if alpha <= 0.004:
				continue
			var visual_scale: float = clampf(float(entry.get("visual_scale", 1.0)), 0.2, 1.0)
			# 상태 소유자가 몸 그림 중심을 싣는다(탈출 잔상처럼 +12 를 더하지 않는다).
			var center: Vector2 = _as_vector2(entry.get("center", Vector2.ZERO), Vector2.ZERO) + shake
			var material := _apply_glitch_sprite(
				_superspeed_ghosts[slot],
				ghost_texture,
				ghost_region,
				center,
				GHOST_SPRITE_SIZE * visual_scale,
				alpha * SUPERSPEED_GHOST_ALPHA,
				# 시드는 고스트 index(안정 id)에서만 뽑는다. 위치/셰이크 금지.
				11.0 + float(int(entry.get("index", slot))) * 2.37,
				SUPERSPEED_GHOST_TINT,
				SUPERSPEED_GHOST_HOT
			)
			if material != null:
				_apply_params(material, SUPERSPEED_GHOST_PARAMS)
			slot += 1
	for hide_index in range(slot, SUPERSPEED_GHOST_POOL):
		_hide_sprite(_superspeed_ghosts[hide_index])


func _sync_escape_ghosts(
	state: Dictionary,
	shake: Vector2,
	ghost_texture: Texture2D,
	ghost_region: Rect2,
	has_ghost_frame: bool
) -> void:
	var ghost_value: Variant = state.get("escape_ghosts", [])
	var slot := 0
	if has_ghost_frame and ghost_value is Array:
		for entry_value in (ghost_value as Array):
			if slot >= ESCAPE_GHOST_POOL:
				break
			if not (entry_value is Dictionary):
				continue
			var entry: Dictionary = entry_value
			if str(entry.get("kind", "")) != "escape":
				continue
			var alpha: float = clampf(float(entry.get("alpha", 0.0)), 0.0, 1.0)
			if alpha <= 0.004:
				continue
			var visual_scale: float = clampf(float(entry.get("visual_scale", 1.0)), 0.2, 1.0)
			var center: Vector2 = _as_vector2(entry.get("center", Vector2.ZERO), Vector2.ZERO) \
				+ Vector2(0.0, ESCAPE_VISUAL_CENTER_Y_OFFSET) + shake
			var progress: float = clampf(float(entry.get("progress", 0.0)), 0.0, 1.0)
			var material := _apply_glitch_sprite(
				_escape_ghosts[slot],
				ghost_texture,
				ghost_region,
				center,
				GHOST_SPRITE_SIZE * visual_scale,
				alpha,
				23.0 + float(int(entry.get("index", slot))) * 3.11,
				ESCAPE_TINT,
				ESCAPE_HOT
			)
			if material != null:
				_apply_params(material, ESCAPE_GHOST_PARAMS)
				# 탈출 잔상은 후반부에 위에서부터 증발한다.
				material.set_shader_parameter("cut_low", clampf((progress - 0.62) / 0.38, 0.0, 1.0))
			slot += 1
	for hide_index in range(slot, ESCAPE_GHOST_POOL):
		_hide_sprite(_escape_ghosts[hide_index])


func _sync_hologram(
	state: Dictionary,
	shake: Vector2,
	ghost_texture: Texture2D,
	ghost_region: Rect2,
	has_ghost_frame: bool
) -> void:
	var hologram_value: Variant = state.get("hologram", {})
	var hologram: Dictionary = hologram_value if hologram_value is Dictionary else {}
	var alpha: float = clampf(float(hologram.get("alpha", 0.0)), 0.0, 1.0)
	var active: bool = has_ghost_frame \
		and not hologram.is_empty() \
		and bool(hologram.get("active", true)) \
		and alpha > 0.004
	if not active:
		if _hologram_was_active:
			# 허수아비가 사라진 프레임에 붕괴 섬광 한 번. Tween 은 호스트가
			# 소유하고 set_active(false)/tear_down 에서 반드시 죽인다.
			_trigger_collapse_flash(_hologram_body.position)
		_hologram_was_active = false
		_hide_sprite(_hologram_body)
		_hide_sprite(_hologram_halo)
		return
	_hologram_was_active = true
	var total_sec: float = maxf(0.001, float(hologram.get("total_sec", 0.4)))
	var remaining_sec: float = clampf(float(hologram.get("remaining_sec", total_sec)), 0.0, total_sec)
	var progress: float = 1.0 - remaining_sec / total_sec
	var visual_scale: float = clampf(float(hologram.get("visual_scale", 1.0)), 0.2, 1.0)
	var center: Vector2 = _as_vector2(hologram.get("center", Vector2.ZERO), Vector2.ZERO) \
		+ Vector2(0.0, ESCAPE_VISUAL_CENTER_Y_OFFSET) + shake
	var draw_size: Vector2 = GHOST_SPRITE_SIZE * visual_scale
	var material := _apply_glitch_sprite(
		_hologram_body,
		ghost_texture,
		ghost_region,
		center,
		draw_size,
		alpha,
		# 허수아비는 하나뿐이라 채널 상수 시드로 충분하다.
		5.50,
		HOLOGRAM_TINT,
		HOLOGRAM_HOT
	)
	if material != null:
		_apply_params(material, HOLOGRAM_BODY_PARAMS)
		# 붕괴: 후반 45% 구간에서 위 -> 아래로 증발한다.
		material.set_shader_parameter("cut_low", clampf((progress - 0.55) / 0.45, 0.0, 1.0))
	var halo_material := _apply_light_sprite(
		_hologram_halo,
		VfxTextureCache.get_texture(VfxTextureCache.KEY_SOFT_GLOW),
		center,
		Vector2(draw_size.x * 1.65, draw_size.y * 1.45),
		alpha * 0.72,
		5.50,
		HOLOGRAM_HOT,
		HOLOGRAM_TINT
	)
	if halo_material != null:
		_apply_params(halo_material, RADIAL_LIGHT_PARAMS)
		halo_material.set_shader_parameter("intensity", 0.55 + progress * 0.35)
		halo_material.set_shader_parameter("pulse_depth", 0.45)
		halo_material.set_shader_parameter("pulse_speed", 5.2)


func _sync_clones(
	state: Dictionary,
	shake: Vector2,
	ghost_texture: Texture2D,
	ghost_region: Rect2,
	has_ghost_frame: bool
) -> void:
	var clone_value: Variant = state.get("clones", [])
	var glow_texture := VfxTextureCache.get_texture(VfxTextureCache.KEY_SOFT_GLOW)
	var slot := 0
	if has_ghost_frame and clone_value is Array:
		for entry_value in (clone_value as Array):
			if slot >= CLONE_POOL:
				break
			if not (entry_value is Dictionary):
				continue
			var entry: Dictionary = entry_value
			var alpha: float = clampf(float(entry.get("alpha", 0.0)), 0.0, 1.0)
			if alpha <= 0.004:
				continue
			var golden: bool = bool(entry.get("golden", false))
			var dying: bool = str(entry.get("phase", "active")) == "dying"
			var emerging: bool = str(entry.get("phase", "active")) == "emerging"
			var death_progress: float = clampf(float(entry.get("death_progress", 0.0)), 0.0, 1.0)
			var emerge_progress: float = clampf(float(entry.get("emerge_progress", 0.0)), 0.0, 1.0)
			var body_size: Vector2 = _as_vector2(
				entry.get("size", Vector2(110.0, 96.0)),
				Vector2(110.0, 96.0)
			)
			var center: Vector2 = _as_vector2(entry.get("center", Vector2.ZERO), Vector2.ZERO) \
				+ Vector2(0.0, CLONE_VISUAL_CENTER_Y_OFFSET) \
				+ Vector2(0.0, float(entry.get("hop_offset", 0.0))) \
				+ shake
			# 등장은 아래에서 차오르고, 소멸은 위에서 증발한다. 절단선 하나로
			# 둘 다 표현된다.
			var cut_low := 0.0
			if emerging:
				cut_low = clampf(1.0 - emerge_progress, 0.0, 1.0)
			elif dying:
				cut_low = death_progress
			# 시드는 분신 id(안정 원점). 위치/셰이크 금지.
			var stable_seed: float = 31.0 + float(int(entry.get("id", slot))) * 1.93
			var material := _apply_glitch_sprite(
				_clone_bodies[slot],
				ghost_texture,
				ghost_region,
				center,
				body_size,
				alpha,
				stable_seed,
				GOLDEN_CLONE_TINT if golden else SHADOW_CLONE_TINT,
				GOLDEN_CLONE_HOT if golden else SHADOW_CLONE_HOT
			)
			if material != null:
				_apply_params(material, CLONE_BODY_PARAMS)
				# 분신은 먹 그림자 몸통이라 원색 본체와 한눈에 갈린다. 원색을 18% 남겨 묵선의 진홍 띠가
				# 옅게 비친다. 소멸은 위에서부터 진홍 경계로 타들어 가는 절단선 하나로 보인다.
				material.set_shader_parameter("source_color_mix", 0.35 if golden else 0.18)
				material.set_shader_parameter("cut_low", cut_low)
			var glow_material := _apply_light_sprite(
				_clone_glows[slot],
				glow_texture,
				center + Vector2(0.0, body_size.y * 0.34),
				Vector2(body_size.x * 1.35, body_size.y * 0.78),
				alpha * (0.85 if golden else 0.62),
				stable_seed,
				GOLDEN_CLONE_GLOW if golden else SHADOW_CLONE_GLOW,
				GOLDEN_CLONE_HOT if golden else SHADOW_CLONE_HOT
			)
			if glow_material != null:
				_apply_params(glow_material, RADIAL_LIGHT_PARAMS)
				glow_material.set_shader_parameter("intensity", 0.70 if golden else 0.52)
				glow_material.set_shader_parameter("pulse_depth", 0.40)
			slot += 1
	for hide_index in range(slot, CLONE_POOL):
		_hide_sprite(_clone_bodies[hide_index])
		_hide_sprite(_clone_glows[hide_index])


# ----------------------------------------------------------------- helpers

func _apply_glitch_sprite(
	sprite: Sprite2D,
	texture: Texture2D,
	region: Rect2,
	center: Vector2,
	draw_size: Vector2,
	alpha: float,
	stable_seed: float,
	tint: Color,
	hot_color: Color
) -> ShaderMaterial:
	if sprite == null or not is_instance_valid(sprite) or texture == null:
		return null
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0 or region.size.x <= 0.0 or region.size.y <= 0.0:
		_hide_sprite(sprite)
		return null
	sprite.texture = texture
	sprite.region_rect = region
	sprite.position = center
	sprite.scale = Vector2(draw_size.x / region.size.x, draw_size.y / region.size.y)
	sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
	sprite.visible = true
	var material := sprite.material as ShaderMaterial
	if material == null:
		return null
	_apply_params(material, GLITCH_COMMON_PARAMS)
	material.set_shader_parameter("region_uv_min", region.position / texture_size)
	material.set_shader_parameter("region_uv_size", region.size / texture_size)
	material.set_shader_parameter("elapsed", elapsed_sec)
	material.set_shader_parameter("seed", stable_seed)
	material.set_shader_parameter("alpha_scale", alpha)
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("hot_color", hot_color)
	return material


func _apply_light_sprite(
	sprite: Sprite2D,
	texture: Texture2D,
	center: Vector2,
	draw_size: Vector2,
	alpha: float,
	stable_seed: float,
	core_color: Color,
	edge_color: Color
) -> ShaderMaterial:
	if sprite == null or not is_instance_valid(sprite) or texture == null:
		return null
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		_hide_sprite(sprite)
		return null
	sprite.texture = texture
	sprite.position = center
	sprite.scale = Vector2(draw_size.x / texture_size.x, draw_size.y / texture_size.y)
	sprite.modulate = Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0))
	sprite.visible = true
	var material := sprite.material as ShaderMaterial
	if material == null:
		return null
	material.set_shader_parameter("elapsed", elapsed_sec)
	material.set_shader_parameter("seed", stable_seed)
	material.set_shader_parameter("core_color", core_color)
	material.set_shader_parameter("edge_color", edge_color)
	return material


# const 딕셔너리 직접 순회 — keys() 배열을 만들지 않는다(드로 경로 무할당).
func _apply_params(material: ShaderMaterial, params: Dictionary) -> void:
	for key_value in params:
		material.set_shader_parameter(str(key_value), params[key_value])


# 극정호신 꼬리 먹(웨이크·리본). 몸통 셰이더 기본값(찢김·스캔·주사 띠·노이즈)은 공통 묶음이 끈다.
func _apply_ink_params(material: ShaderMaterial, alpha: float) -> void:
	if material == null:
		return
	_apply_params(material, GLITCH_COMMON_PARAMS)
	_apply_params(material, SUPERSPEED_INK_PARAMS)
	material.set_shader_parameter("elapsed", elapsed_sec)
	material.set_shader_parameter("alpha_scale", alpha)
	material.set_shader_parameter("tint", SUPERSPEED_INK_TINT)
	material.set_shader_parameter("hot_color", SUPERSPEED_INK_HOT)


func _trigger_collapse_flash(center: Vector2) -> void:
	var glow_texture := VfxTextureCache.get_texture(VfxTextureCache.KEY_SOFT_GLOW)
	if _collapse_flash == null or not is_instance_valid(_collapse_flash) or glow_texture == null:
		return
	if not is_inside_tree():
		return
	_kill_collapse_tween()
	var texture_size: Vector2 = glow_texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	_collapse_flash.texture = glow_texture
	_collapse_flash.position = center
	_collapse_flash.visible = true
	_collapse_flash.modulate = Color(1.0, 1.0, 1.0, 0.92)
	var start_scale := Vector2(
		COLLAPSE_FLASH_SIZE_PX * 0.45 / texture_size.x,
		COLLAPSE_FLASH_SIZE_PX * 0.45 / texture_size.y
	)
	var end_scale := Vector2(
		COLLAPSE_FLASH_SIZE_PX / texture_size.x,
		COLLAPSE_FLASH_SIZE_PX / texture_size.y
	)
	_collapse_flash.scale = start_scale
	var material := _collapse_flash.material as ShaderMaterial
	if material != null:
		_apply_params(material, RADIAL_LIGHT_PARAMS)
		material.set_shader_parameter("elapsed", elapsed_sec)
		material.set_shader_parameter("seed", 7.70)
		material.set_shader_parameter("intensity", 1.35)
		material.set_shader_parameter("pulse_depth", 0.0)
		material.set_shader_parameter("sparkle", 0.70)
		material.set_shader_parameter("core_color", HOLOGRAM_HOT)
		material.set_shader_parameter("edge_color", HOLOGRAM_TINT)
	_collapse_tween = create_tween()
	_collapse_tween.set_parallel(true)
	_collapse_tween.tween_property(_collapse_flash, "scale", end_scale, COLLAPSE_FLASH_SEC) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	_collapse_tween.tween_property(_collapse_flash, "modulate:a", 0.0, COLLAPSE_FLASH_SEC) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_collapse_tween.chain().tween_callback(_on_collapse_flash_finished)


func _on_collapse_flash_finished() -> void:
	_hide_sprite(_collapse_flash)
	_collapse_tween = null


func _kill_collapse_tween() -> void:
	if _collapse_tween != null:
		if _collapse_tween.is_valid():
			_collapse_tween.kill()
		_collapse_tween = null


func _hide_ribbon() -> void:
	if _trail_ribbon == null or not is_instance_valid(_trail_ribbon):
		return
	_trail_ribbon.visible = false
	if _trail_ribbon.get_point_count() > 0:
		_trail_ribbon.clear_points()
	_trail_point_count = 0


# 점 배열 통째 대입은 드로 경로 할당이다. 개수 변화분만 add/remove 하고 위치는
# set_point_position 으로 덮는다.
func _resize_ribbon(target_count: int) -> void:
	while _trail_ribbon.get_point_count() > target_count:
		_trail_ribbon.remove_point(_trail_ribbon.get_point_count() - 1)
	while _trail_ribbon.get_point_count() < target_count:
		_trail_ribbon.add_point(Vector2.ZERO)
	_trail_point_count = target_count


func _hide_sprite(sprite: Sprite2D) -> void:
	if sprite != null and is_instance_valid(sprite):
		sprite.visible = false


func _count_visible(sprites: Array[Sprite2D]) -> int:
	var total := 0
	for sprite in sprites:
		if sprite != null and is_instance_valid(sprite) and sprite.visible:
			total += 1
	return total


func _all_layers_parented_to_clip() -> bool:
	if _playfield_clip == null or not is_instance_valid(_playfield_clip):
		return false
	if not _children_built:
		return false
	for node in [_wake_streak, _wake_sparks, _trail_ribbon, _hologram_body, _hologram_halo, _collapse_flash]:
		if node == null or not is_instance_valid(node) or node.get_parent() != _playfield_clip:
			return false
	for pool in [_superspeed_ghosts, _escape_ghosts, _clone_bodies, _clone_glows]:
		for sprite in pool:
			if sprite == null or not is_instance_valid(sprite) or sprite.get_parent() != _playfield_clip:
				return false
	return true


# ------------------------------------------------------------ construction

# 셰이더/텍스처가 준비되기 전에는 아무것도 만들지 않는다. 여기서 bake 를 돌리면
# 첫 가시 전투 프레임에 핫패스 lazy init 이 된다(GRT-003). 프로덕션 경로는 부트
# 프리웜(`prewarm_runtime_nodes`)이 미리 만들고, 그전까지 렌더러가 기존 벡터
# 프리미티브 폴백을 그린다.
func _build_children() -> void:
	if _children_built:
		return
	if not is_pipeline_ready():
		return
	_playfield_clip = Control.new()
	_playfield_clip.name = "AkamuAfterimagePlayfieldClip"
	_playfield_clip.position = Vector2.ZERO
	_playfield_clip.size = GAME_SIZE
	# GRT-045 / "스크린-공간 FX 호스트 플레이필드 클립 트랩": Control.clip_contents
	# 는 Node2D 자식도 rect 로 자른다. clip_children 마스크 방식은 ADD 블렌드
	# 스프라이트를 못 잘라서 금지다.
	_playfield_clip.clip_contents = true
	_playfield_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_playfield_clip)

	# 리본과 웨이크가 가장 아래, 고스트/분신 몸통이 그 위, 홀로그램/섬광이 위.
	_trail_ribbon = Line2D.new()
	_trail_ribbon.name = "AkamuSuperspeedTrailRibbon"
	_trail_ribbon.width = TRAIL_RIBBON_WIDTH_PX
	_trail_ribbon.texture = VfxTextureCache.get_texture(VfxTextureCache.KEY_SPEED_STREAK)
	_trail_ribbon.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	_trail_ribbon.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail_ribbon.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_ribbon.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_ribbon.width_curve = _build_trail_width_curve()
	# 꼬리 먹은 가리는 쪽(MIX)이다. 가산으로는 밝은 장지 위에서 어두운 보라가 나오지 않는다(GRT-047).
	_trail_ribbon.material = _build_glitch_material()
	_trail_ribbon.visible = false
	_trail_ribbon.z_index = 0
	_playfield_clip.add_child(_trail_ribbon)

	_wake_streak = _new_glitch_sprite("AkamuSuperspeedDashWake", 1)

	_wake_sparks = GPUParticles2D.new()
	_wake_sparks.name = "AkamuSuperspeedWakeSparks"
	_wake_sparks.amount = SPARK_AMOUNT
	_wake_sparks.lifetime = 0.50
	_wake_sparks.one_shot = false
	_wake_sparks.explosiveness = 0.0
	_wake_sparks.randomness = 0.85
	_wake_sparks.fixed_fps = SPARK_FIXED_FPS
	# 웨이크 불똥은 보스를 따라오지 않고 지나온 자리에 남아야 한다.
	_wake_sparks.local_coords = false
	_wake_sparks.visibility_rect = Rect2(-260.0, -180.0, 520.0, 360.0)
	_wake_sparks.texture = VfxTextureCache.get_texture(VfxTextureCache.KEY_SOFT_GLOW)
	# 불똥은 셰이더 유니폼을 프레임마다 갱신할 필요가 없다. 공용 ADD 재질로
	# 충분하고, 진행축 유니폼이 정지한 채 남는 사고를 피한다.
	_wake_sparks.material = _build_additive_material()
	_wake_sparks.process_material = _build_spark_process_material()
	_wake_sparks.emitting = false
	_wake_sparks.visible = false
	_wake_sparks.z_index = 2
	_playfield_clip.add_child(_wake_sparks)

	_superspeed_ghosts.clear()
	for index in range(SUPERSPEED_GHOST_POOL):
		_superspeed_ghosts.append(_new_glitch_sprite("AkamuSuperspeedGhost%d" % index, 3))
	_escape_ghosts.clear()
	for index in range(ESCAPE_GHOST_POOL):
		_escape_ghosts.append(_new_glitch_sprite("AkamuEscapeGhost%d" % index, 3))
	_clone_glows.clear()
	for index in range(CLONE_POOL):
		_clone_glows.append(_new_light_sprite("AkamuCloneGroundGlow%d" % index, 4))
	_clone_bodies.clear()
	for index in range(CLONE_POOL):
		_clone_bodies.append(_new_glitch_sprite("AkamuCloneBody%d" % index, 5))

	_hologram_halo = _new_light_sprite("AkamuHologramHalo", 6)
	_hologram_body = _new_glitch_sprite("AkamuHologramBody", 7)
	_collapse_flash = _new_light_sprite("AkamuHologramCollapseFlash", 8)
	_children_built = true


func _new_glitch_sprite(node_name: String, layer_z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = true
	sprite.region_enabled = true
	sprite.material = _build_glitch_material()
	sprite.visible = false
	sprite.z_index = layer_z
	_playfield_clip.add_child(sprite)
	return sprite


func _new_light_sprite(node_name: String, layer_z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = node_name
	sprite.centered = true
	sprite.texture = VfxTextureCache.get_texture(VfxTextureCache.KEY_SOFT_GLOW)
	sprite.material = _build_light_material()
	sprite.visible = false
	sprite.z_index = layer_z
	_playfield_clip.add_child(sprite)
	return sprite


func _build_glitch_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _glitch_shader
	return material


func _build_light_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _light_shader
	return material


static func _build_additive_material() -> CanvasItemMaterial:
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return material


# 꼬리(0)에서 머리(1)로 굵어지는 리본 폭. 텍스처의 진행축 프로파일과 겹쳐서
# 시간축 스트리크의 원근감을 만든다.
static func _build_trail_width_curve() -> Curve:
	var curve := Curve.new()
	curve.min_value = 0.0
	curve.max_value = 1.0
	curve.add_point(Vector2(0.0, 0.16))
	curve.add_point(Vector2(0.55, 0.52))
	curve.add_point(Vector2(1.0, 1.0))
	return curve


static func _build_spark_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(-1.0, 0.0, 0.0)
	material.spread = 18.0
	material.gravity = Vector3.ZERO
	material.initial_velocity_min = 60.0
	material.initial_velocity_max = 180.0
	material.damping_min = 160.0
	material.damping_max = 300.0
	material.scale_min = 0.03
	material.scale_max = 0.075
	material.color = SUPERSPEED_MOTE_COLOR
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(10.0, 22.0, 0.0)
	return material


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
