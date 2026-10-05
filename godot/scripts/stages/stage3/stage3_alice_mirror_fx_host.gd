extends Node2D
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
static var _identity_loading_cursor := LoadingCursor.new()
const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# 옥토선자 경화수월(鏡花水月) 절차 FX 호스트.
#
# 피드백22 CC 재설계(2026-09-04). 절차 베이크 조각(ImageTexture) + 전용 .gdshader
# + GPUParticles2D + Tween 만 쓴다. 비트맵은 새로 만들지 않는다 — 승인된 3피스
# identity 아틀라스는 FB13-V2/FB14-H2 계약대로 리소스 실패 폴백 전용으로 남는다.
#
# 정체성: 이 스킬은 플레이필드를 X 로 뒤집는다. 그래서 장(場) 자체가 거울 축
# x = 380 에 대해 좌우 대칭이고, 축 위에 은선 이음매가 서며, 참달/허달 한 쌍이
# 축을 사이에 두고 마주 본다("어느 쪽이 참인지 알겠느냐..?").
#
# 겹 (FX_LAYER_MANIFEST 참조)
#   스프라이트 4 : 수면 거울 장 / 코스틱 판 / 참달 / 허달
#   파티클  3 : 물결 고리(ADD) / 꽃잎(MIX) / 거울 파편 반짝(ADD)
#   셰이더  2 : stage3_alice_mirror_field / stage3_alice_mirror_glass
#   트윈    : 어택(envelope) + 이음매 폭발(entry_burst), 릴리즈는 owner ratio
#
# 좌표 계약(GRT-045): 호스트 = battle canvas 의 detached 자식이다. 즉시모드 겹은
# canvas.draw_set_transform 를 타지만 그 변환은 자식 노드에 걸리지 않는다. 그래서
# 호스트가 직접 플레이필드 변환(= game_offset / render_scale / X 미러)을 복제하고
# PlayfieldClip + 프래그먼트 클립(GRT-046)으로 필러 누출을 막는다.
#
# 발광 계약: 두 셰이더 모두 blend_add 이고 blend_add 는 dst + rgb * a 다. rgb 를
# alpha 로 프리멀티플라이하면 tone * a^2 이 되어 빛이 사라진다(이전 세대의 실제
# 결함: 최대 기여 2/255). rgb 는 프리멀티플라이하지 않는다.

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScreenClipCanvasMaterial := preload("res://scripts/effects/screen_clip_canvas_material.gd")
const MIRROR_FIELD_SHADER_PATH := "res://shaders/stage3_alice_mirror_field.gdshader"
const MIRROR_GLASS_SHADER_PATH := "res://shaders/stage3_alice_mirror_glass.gdshader"
const FORCE_SHADER_LOAD_FAILURE_ENV := "FEEDBACK14_H2_FORCE_SHADER_LOAD_FAILURE"

const HOST_NAME := "Stage3AliceMirrorFxHost"
const GAME_SIZE := Vector2(Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH, Geometry.WidthPolicy.PLAYFIELD_HEIGHT)
const CLIP_FEATHER_PX := 10.0
const TEXTURE_PIECE_SOURCE := "procedural_baked_cc"

const FULL_PARTICLE_AMOUNT := 34
const REDUCED_PARTICLE_AMOUNT := 14
const FULL_PETAL_AMOUNT := 24
const REDUCED_PETAL_AMOUNT := 10
const FULL_RIPPLE_AMOUNT := 14
const REDUCED_RIPPLE_AMOUNT := 6
const FULL_PARTICLE_BUDGET := (
	FULL_PARTICLE_AMOUNT + FULL_PETAL_AMOUNT + FULL_RIPPLE_AMOUNT
)
const REDUCED_PARTICLE_BUDGET := (
	REDUCED_PARTICLE_AMOUNT + REDUCED_PETAL_AMOUNT + REDUCED_RIPPLE_AMOUNT
)

const SHARD_GLINT_SIZE := 32
const PETAL_SIZE := 40
const RIPPLE_RING_SIZE := 80
const MOON_DISC_SIZE := 128
const CAUSTIC_VEIL_SIZE := 96
const BAKE_RNG_SEED := 0x0A11CE

const MIRROR_AXIS_X := GAME_SIZE.x * 0.5
const MOON_OFFSET_X := 182.0
const MOON_CENTER_Y := 392.0
const MOON_DRAW_SIZE := 196.0
const CAUSTIC_PANE_CENTER := Vector2(GAME_SIZE.x * 0.5, 452.0)
const CAUSTIC_PANE_SIZE := Vector2(768.0, 604.0)

const PREWARM_STEPS: Array[String] = [
	"shaders",
	"identity_atlas",
	"field_base",
	"petal",
	"ripple_ring",
	"moon_disc",
	"caustic_veil",
]

const FX_LAYER_MANIFEST: Array[Dictionary] = [
	{"id": "mirror_field", "kind": "sprite", "blend": "add", "shader": "field"},
	{"id": "caustic_pane", "kind": "sprite", "blend": "add", "shader": "glass"},
	{"id": "true_moon", "kind": "sprite", "blend": "add", "shader": "glass"},
	{"id": "false_moon", "kind": "sprite", "blend": "add", "shader": "glass"},
	{"id": "water_rings", "kind": "particles", "blend": "add", "shader": "screen_clip"},
	{"id": "mirror_petals", "kind": "particles", "blend": "mix", "shader": "screen_clip"},
	{"id": "shard_glints", "kind": "particles", "blend": "add", "shader": "screen_clip"},
]

const IDENTITY_ATLAS_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_alice_mirror_identity_3piece_imagegen_v1.png"
)
const IDENTITY_ATLAS_SIZE := Vector2i(2172, 724)
const IDENTITY_MANIFEST_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_alice_mirror_identity_3piece_imagegen_v1_manifest.json"
)
const IDENTITY_GRID := Vector2i(3, 1)
const IDENTITY_FRAME_COUNT := 3
const IDENTITY_CELL_SIZE := Vector2i(724, 724)
const IDENTITY_FRAME_ROLES := ["wave", "shard", "crack"]

const MOON_ALPHA_CEILING := 0.52
const COLOR_JADE := Color(0.62, 0.98, 0.90, 1.0)
const COLOR_JADE_CORE := Color(0.80, 1.0, 0.94, 1.0)
const COLOR_VIOLET_CORE := Color(0.86, 0.80, 1.0, 1.0)
const COLOR_CYAN := Color(0.30, 0.88, 1.0, 1.0)
const COLOR_MOONLIGHT := Color(0.88, 1.0, 0.96, 1.0)
const COLOR_PETAL_BODY := Color(0.94, 0.72, 0.86, 1.0)
const COLOR_PETAL_RIM := Color(1.0, 0.94, 0.99, 1.0)
const COLOR_PETAL_VEIN := Color(0.68, 0.94, 0.90, 1.0)

static var _white_texture: Texture2D = null
static var _diamond_texture: Texture2D = null
static var _petal_texture: Texture2D = null
static var _ripple_ring_texture: Texture2D = null
static var _moon_disc_texture: Texture2D = null
static var _caustic_veil_texture: Texture2D = null
static var _identity_atlas_texture: Texture2D = null
static var _identity_piece_textures: Array[Texture2D] = []
static var _approved_identity_textures_promoted := false
static var _mirror_field_shader: Shader = null
static var _mirror_glass_shader: Shader = null
static var _shader_load_route := "not_started"
static var _glass_shader_load_route := "not_started"
static var _prewarm_step_index := 0
static var _prewarm_complete := false

var envelope := 0.0:
	set(value):
		envelope = clampf(value, 0.0, 1.0)
		_apply_envelope_uniforms()

var entry_burst := 0.0:
	set(value):
		entry_burst = clampf(value, 0.0, 1.0)
		_apply_envelope_uniforms()

var _clip: Control = null
var _field_sprite: Sprite2D = null
var _field_material: ShaderMaterial = null
var _caustic_pane: Sprite2D = null
var _caustic_material: ShaderMaterial = null
var _true_moon: Sprite2D = null
var _true_moon_material: ShaderMaterial = null
var _false_moon: Sprite2D = null
var _false_moon_material: ShaderMaterial = null
var _shimmer_particles: GPUParticles2D = null
var _petal_particles: GPUParticles2D = null
var _ripple_particles: GPUParticles2D = null
var _all_clip_materials: Array[ShaderMaterial] = []
var _envelope_tween: Tween = null
var _last_activation_serial := -1
var _active := false
var _built := false
var _lod_reason := "none"
var _lod_reduced := false
var _release_gain := 0.0
var _edge_burst := 0.0
var _effect_seconds := 0.0
var _mirrored_transform := false
var _clip_enabled := false
var _clip_min_px := Vector2.ZERO
var _clip_max_px := Vector2.ZERO
var _clip_feather_px := -1.0
var _force_modular_resource_failure_for_tests := false
var _force_legacy_center_transform_for_tests := false


static func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


# 조각 하나(또는 리소스 한 묶음)를 처리하고 아직 남았으면 false. 로딩 스텝 사다리용.
# GRT-003: 굽기는 이 사다리에서만 한다. 드로우/싱크 경로는 캐시 조회 전용이다.
static func prewarm_assets_step() -> bool:
	if _prewarm_complete:
		return true
	if _prewarm_step_index >= PREWARM_STEPS.size():
		_approved_identity_textures_promoted = (
			_identity_piece_textures.size() == IDENTITY_FRAME_COUNT
		)
		_prewarm_step_index = 0
		_prewarm_complete = true
		return true
	match PREWARM_STEPS[_prewarm_step_index]:
		"shaders":
			_load_shaders()
		"identity_atlas":
			if LoadingCursor.slicing_enabled() and OS.get_environment("FEEDBACK13_V2_BITMAP_ROUTE_REVERSE") != "1":
				if not _identity_loading_cursor.texture_step(IDENTITY_ATLAS_PATH, true):
					return false
			_load_identity_atlas(LoadingCursor.slicing_enabled())
		"field_base":
			_bake_field_base()
		"petal":
			_petal_texture = _bake_texture(_build_petal_image())
		"ripple_ring":
			_ripple_ring_texture = _bake_texture(_build_ripple_ring_image())
		"moon_disc":
			_moon_disc_texture = _bake_texture(_build_moon_disc_image())
		"caustic_veil":
			_caustic_veil_texture = _bake_texture(_build_caustic_veil_image())
	_prewarm_step_index += 1
	return false


static func is_assets_prewarmed() -> bool:
	return _prewarm_complete


func prewarm_node_pipeline() -> void:
	while not prewarm_node_pipeline_step():
		pass


func prewarm_node_pipeline_step() -> bool:
	if not prewarm_assets_step():
		return false
	_build_children()
	return true


func draw_identity_background(canvas: CanvasItem, context: Dictionary) -> bool:
	if (
		canvas == null
		or not _approved_identity_textures_promoted
		or _identity_piece_textures.size() != IDENTITY_FRAME_COUNT
	):
		return false
	var width := maxf(1.0, float(context.get("width", Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))
	var height := maxf(1.0, float(context.get("height", 750.0)))
	var center := Vector2(width * 0.5, height * 0.5)
	var base_extent := minf(width, height)
	var static_lod := bool(context.get("pillar_hud_static_lod", false))
	if not static_lod:
		static_lod = (
			BattleRenderQuality.is_fps_cap_lod_active()
			or BattleRenderQuality.is_high_refresh_lod_active()
		)
	var alpha_scale := 0.88 if static_lod else 1.0
	var extents := [
		base_extent * 0.96,
		base_extent * 0.72,
		base_extent * 0.64,
	]
	var colors := [
		Color(0.76, 0.90, 1.0, 0.38 * alpha_scale),
		Color(0.84, 0.92, 1.0, 0.34 * alpha_scale),
		Color(0.88, 0.78, 1.0, 0.29 * alpha_scale),
	]
	for frame_index in range(IDENTITY_FRAME_COUNT):
		var extent: float = extents[frame_index]
		canvas.draw_texture_rect(
			_identity_piece_textures[frame_index],
			Rect2(center - Vector2.ONE * extent * 0.5, Vector2.ONE * extent),
			false,
			colors[frame_index]
		)
	return true


func sync_effect(context: Dictionary) -> void:
	prewarm_node_pipeline()
	if not is_modular_route_ready():
		reset_host()
		return
	var next_active := (
		str(context.get("stage_boss_variant", "")) == "alice"
		and bool(context.get("stage3_alice_mirror_active", false))
	)
	var width := maxf(1.0, float(context.get("width", Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))
	var height := maxf(1.0, float(context.get("height", 750.0)))
	var game_offset := _as_vector2(context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var render_scale := maxf(0.001, float(context.get("render_scale", 1.0)))
	_apply_playfield_transform(game_offset, render_scale, width, next_active)
	_sync_screen_clip(game_offset, render_scale, width, height)
	var clip_size := Vector2(width, height)
	if _clip != null and not _clip.size.is_equal_approx(clip_size):
		_clip.size = clip_size
	var phase := float(context.get("stage3_alice_mirror_phase", 0.0))
	_effect_seconds = phase * 0.0166667
	var ratio := clampf(float(context.get("stage3_alice_mirror_ratio", 0.0)), 0.0, 1.0)
	# 릴리즈는 owner 의 페이드 비율이 준다(앞 0.5초 상승 / 뒤 0.5초 하강).
	# 어택 트윈만 있던 이전 세대는 만료 프레임에 하드컷이었다.
	_release_gain = pow(ratio, 0.7)
	_edge_burst = pow(1.0 - ratio, 1.8)
	_sync_lod(context)
	_apply_phase_uniforms()
	_apply_envelope_uniforms()
	_sync_field_geometry(width, height)
	_sync_emitters(width, height)
	var activation_serial := int(context.get("stage3_alice_mirror_activation_serial", 0))
	if next_active and (not _active or activation_serial != _last_activation_serial):
		_last_activation_serial = activation_serial
		_begin_activation_tween()
		_restart_emitters()
	_active = next_active
	visible = next_active
	_set_emitting(next_active)
	if not next_active:
		# 게인을 먼저 0 으로 내린 뒤 envelope 를 써야 setter 한 번으로 모든
		# 재질 유니폼이 0 으로 내려간다.
		_release_gain = 0.0
		_edge_burst = 0.0
		entry_burst = 0.0
		envelope = 0.0


func reset_host() -> void:
	_active = false
	visible = false
	_last_activation_serial = -1
	if _envelope_tween != null and _envelope_tween.is_valid():
		_envelope_tween.kill()
	_envelope_tween = null
	_release_gain = 0.0
	_edge_burst = 0.0
	entry_burst = 0.0
	envelope = 0.0
	_set_emitting(false)


# GRT-062: 득점·서브 대기·라운드 재시작·리셋·취소·전투 종료 경계에서
# BattleDetachedFxHostRegistry 가 부른다. free_self=false 는 워밍된 노드를 남기고
# 활성 상태만 0 으로 내린다.
func tear_down(free_self: bool = false) -> void:
	reset_host()
	if not free_self:
		return
	var parent := get_parent()
	if parent != null:
		parent.remove_child(self)
	queue_free()


func set_force_modular_resource_failure_for_tests(enabled: bool) -> void:
	_force_modular_resource_failure_for_tests = enabled
	if enabled:
		reset_host()


func set_force_legacy_center_transform_for_tests(enabled: bool) -> void:
	_force_legacy_center_transform_for_tests = enabled


func is_modular_route_ready() -> bool:
	return (
		_prewarm_complete
		and _mirror_field_shader != null
		and _mirror_glass_shader != null
		and _built
		and _white_texture != null
		and _diamond_texture != null
		and _petal_texture != null
		and _ripple_ring_texture != null
		and _moon_disc_texture != null
		and _caustic_veil_texture != null
		and _field_material != null
		and _field_material.shader == _mirror_field_shader
		and _field_sprite != null
		and _field_sprite.texture == _white_texture
		and _caustic_pane != null
		and _true_moon != null
		and _false_moon != null
		and _shimmer_particles != null
		and _shimmer_particles.texture == _diamond_texture
		and _shimmer_particles.process_material is ParticleProcessMaterial
		and _petal_particles != null
		and _petal_particles.texture == _petal_texture
		and _ripple_particles != null
		and _ripple_particles.texture == _ripple_ring_texture
		and not _force_modular_resource_failure_for_tests
	)


func get_pipeline_status() -> Dictionary:
	return {
		"assets_prewarmed": _prewarm_complete,
		"prewarm_complete": _prewarm_complete,
		"prewarm_step_count": PREWARM_STEPS.size(),
		"shader_ready": _mirror_field_shader != null,
		"shader_path": MIRROR_FIELD_SHADER_PATH,
		"shader_load_route": _shader_load_route,
		"glass_shader_ready": _mirror_glass_shader != null,
		"glass_shader_path": MIRROR_GLASS_SHADER_PATH,
		"glass_shader_load_route": _glass_shader_load_route,
		"texture_piece_ready": _diamond_texture != null,
		# FB13-V2 가 고정한 키다. 이 값은 identity 비트맵 폴백의 출처를 말한다.
		# CC 의 절차 조각 출처는 procedural_piece_source 로 따로 낸다.
		"texture_piece_source": (
			"approved_imagegen_v1"
			if _approved_identity_textures_promoted
			else "identity_bitmap_unavailable"
		),
		"procedural_piece_source": TEXTURE_PIECE_SOURCE,
		"procedural_piece_count": _procedural_piece_count(),
		"procedural_baked_pixels": total_baked_pixels(),
		"identity_atlas_path": IDENTITY_ATLAS_PATH,
		"identity_manifest_path": IDENTITY_MANIFEST_PATH,
		"identity_atlas_size": IDENTITY_ATLAS_SIZE,
		"identity_grid": IDENTITY_GRID,
		"identity_cell_size": IDENTITY_CELL_SIZE,
		"identity_frame_count": IDENTITY_FRAME_COUNT,
		"identity_frame_roles": IDENTITY_FRAME_ROLES.duplicate(),
		"identity_bitmap_piece_count": _identity_piece_textures.size(),
		"identity_bitmap_runtime_role": "resource_load_failure_fallback",
		"children_built": _built,
		"active": _active,
		"visible": visible,
		"particle_amount": _shimmer_particles.amount if _shimmer_particles != null else 0,
		"particle_layer_count": _all_particles().size(),
		"sprite_layer_count": _all_sprites().size(),
		"particle_budget": _current_particle_budget(),
		"particle_budget_full": FULL_PARTICLE_BUDGET,
		"particle_budget_reduced": REDUCED_PARTICLE_BUDGET,
		"layer_manifest": FX_LAYER_MANIFEST.duplicate(true),
		"lod_reason": _lod_reason,
		"lod_reduced": _lod_reduced,
		"envelope": envelope,
		"release_gain": _release_gain,
		"edge_burst": _edge_burst,
		"effective_envelope": _effective_envelope(),
		"mirrored_transform": _mirrored_transform,
		"host_position": position,
		"host_scale": scale,
		"clip_enabled": _clip_enabled,
		"clip_min_px": _clip_min_px,
		"clip_max_px": _clip_max_px,
		"clip_contents": _clip.clip_contents if _clip != null else false,
		"modular_route_ready": is_modular_route_ready(),
		"force_modular_resource_failure_for_tests": (
			_force_modular_resource_failure_for_tests
		),
		"force_legacy_center_transform_for_tests": (
			_force_legacy_center_transform_for_tests
		),
		"approved_identity_textures_promoted": _approved_identity_textures_promoted,
	}


static func total_baked_pixels() -> int:
	return (
		16
		+ SHARD_GLINT_SIZE * SHARD_GLINT_SIZE
		+ PETAL_SIZE * PETAL_SIZE
		+ RIPPLE_RING_SIZE * RIPPLE_RING_SIZE
		+ MOON_DISC_SIZE * MOON_DISC_SIZE
		+ CAUSTIC_VEIL_SIZE * CAUSTIC_VEIL_SIZE
	)


static func reset_prewarm_for_tests() -> void:
	_identity_loading_cursor = LoadingCursor.new()
	_white_texture = null
	_diamond_texture = null
	_petal_texture = null
	_ripple_ring_texture = null
	_moon_disc_texture = null
	_caustic_veil_texture = null
	_identity_atlas_texture = null
	_identity_piece_textures.clear()
	_approved_identity_textures_promoted = false
	_mirror_field_shader = null
	_mirror_glass_shader = null
	_shader_load_route = "not_started"
	_glass_shader_load_route = "not_started"
	_prewarm_step_index = 0
	_prewarm_complete = false


# ---------------------------------------------------------------------------
# 프리웜 — 리소스
# ---------------------------------------------------------------------------

static func _load_shaders() -> void:
	_mirror_field_shader = null
	_mirror_glass_shader = null
	_shader_load_route = "missing_or_invalid"
	_glass_shader_load_route = "missing_or_invalid"
	if OS.get_environment(FORCE_SHADER_LOAD_FAILURE_ENV) == "1":
		_shader_load_route = "forced_failure_for_tests"
		_glass_shader_load_route = "forced_failure_for_tests"
		return
	if ResourceLoader.exists(MIRROR_FIELD_SHADER_PATH, "Shader"):
		var field_resource: Resource = ResourceLoader.load(
			MIRROR_FIELD_SHADER_PATH,
			"Shader"
		)
		if field_resource is Shader:
			_mirror_field_shader = field_resource as Shader
			_shader_load_route = "dynamic_resource"
	if ResourceLoader.exists(MIRROR_GLASS_SHADER_PATH, "Shader"):
		var glass_resource: Resource = ResourceLoader.load(
			MIRROR_GLASS_SHADER_PATH,
			"Shader"
		)
		if glass_resource is Shader:
			_mirror_glass_shader = glass_resource as Shader
			_glass_shader_load_route = "dynamic_resource"
	ScreenClipCanvasMaterial.prewarm()


static func _load_identity_atlas(from_cursor: bool = false) -> void:
	_identity_atlas_texture = null
	if OS.get_environment("FEEDBACK13_V2_BITMAP_ROUTE_REVERSE") != "1":
		if from_cursor:
			_identity_atlas_texture = _identity_loading_cursor.texture(IDENTITY_ATLAS_PATH)
		else:
			_identity_atlas_texture = ProjectResourceLoader.load_imported_texture(
				IDENTITY_ATLAS_PATH,
				"Missing approved Alice mirror identity atlas: %s",
				"Failed to load approved Alice mirror identity atlas: %s"
			)
	_identity_piece_textures.clear()
	if (
		_identity_atlas_texture != null
		and Vector2i(_identity_atlas_texture.get_size()) == IDENTITY_ATLAS_SIZE
	):
		for frame_index in range(IDENTITY_FRAME_COUNT):
			var piece := AtlasTexture.new()
			piece.atlas = _identity_atlas_texture
			piece.region = Rect2(
				Vector2(float(frame_index * IDENTITY_CELL_SIZE.x), 0.0),
				Vector2(IDENTITY_CELL_SIZE)
			)
			piece.filter_clip = true
			_identity_piece_textures.append(piece)
	_approved_identity_textures_promoted = (
		_identity_piece_textures.size() == IDENTITY_FRAME_COUNT
	)


# ---------------------------------------------------------------------------
# 프리웜 — 절차 조각 베이크
# ---------------------------------------------------------------------------

static func _bake_texture(image: Image) -> Texture2D:
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


static func _bake_field_base() -> void:
	var white_image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white_image.fill(Color.WHITE)
	_white_texture = ImageTexture.create_from_image(white_image)
	_diamond_texture = _bake_texture(_build_shard_glint_image())


# 거울 파편 반짝: 밝은 코어 + 십자 광선 + 마름모 감쇠. ADD 조각이므로 가운데가
# 찬 밝은 RGB 로 굽는다(GRT-047).
static func _build_shard_glint_image() -> Image:
	var image := Image.create(SHARD_GLINT_SIZE, SHARD_GLINT_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var half := float(SHARD_GLINT_SIZE) * 0.5
	for y in range(SHARD_GLINT_SIZE):
		for x in range(SHARD_GLINT_SIZE):
			var px := (float(x) + 0.5 - half) / half
			var py := (float(y) + 0.5 - half) / half
			var distance := sqrt(px * px + py * py)
			var core := exp(-pow(distance * 3.4, 2.0))
			var ray_h := exp(-pow(absf(py) * 12.0, 2.0)) * clampf(1.0 - absf(px), 0.0, 1.0)
			var ray_v := exp(-pow(absf(px) * 12.0, 2.0)) * clampf(1.0 - absf(py), 0.0, 1.0)
			var diamond := clampf(1.0 - (absf(px) + absf(py)), 0.0, 1.0)
			var alpha := clampf(
				core + (ray_h + ray_v) * 0.52 + pow(diamond, 2.2) * 0.34,
				0.0,
				1.0
			)
			alpha *= smoothstep(1.0, 0.80, distance)
			if alpha <= 0.002:
				continue
			var tint := COLOR_CYAN.lerp(COLOR_MOONLIGHT, clampf(core * 1.35, 0.0, 1.0))
			image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, alpha))
	return image


# 경화(鏡花) 꽃잎: MIX 조각이라 실체 색을 직접 굽는다. 몸통 + 밝은 림 + 옥빛 잎맥.
static func _build_petal_image() -> Image:
	var image := Image.create(PETAL_SIZE, PETAL_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var half := float(PETAL_SIZE) * 0.5
	for y in range(PETAL_SIZE):
		for x in range(PETAL_SIZE):
			var px := (float(x) + 0.5 - half) / half
			var py := (float(y) + 0.5 - half) / half
			var along := clampf((py + 1.0) * 0.5, 0.0, 1.0)
			var width_profile := 0.70 * sin(PI * pow(along, 0.68))
			if width_profile <= 0.004:
				continue
			var across := absf(px) / width_profile
			var alpha := clampf((1.0 - across) / 0.26, 0.0, 1.0)
			alpha *= smoothstep(1.0, 0.90, absf(py))
			if alpha <= 0.004:
				continue
			var rim := clampf((across - 0.52) / 0.48, 0.0, 1.0)
			var vein := exp(-pow(across * 5.6, 2.0)) * smoothstep(0.06, 0.62, along)
			var tint := COLOR_PETAL_BODY.lerp(COLOR_PETAL_RIM, rim * 0.72)
			tint = tint.lerp(COLOR_PETAL_VEIN, vein * 0.40)
			image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, alpha))
	return image


# 수월(水月) 물결 고리: 넓은 링 + 안쪽 보조 링. ADD.
static func _build_ripple_ring_image() -> Image:
	var image := Image.create(RIPPLE_RING_SIZE, RIPPLE_RING_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var half := float(RIPPLE_RING_SIZE) * 0.5
	for y in range(RIPPLE_RING_SIZE):
		for x in range(RIPPLE_RING_SIZE):
			var px := (float(x) + 0.5 - half) / half
			var py := (float(y) + 0.5 - half) / half
			var distance := sqrt(px * px + py * py)
			var outer := exp(-pow((distance - 0.74) * 7.4, 2.0))
			var inner := exp(-pow((distance - 0.46) * 11.0, 2.0)) * 0.34
			var alpha := clampf(outer + inner, 0.0, 1.0) * smoothstep(1.02, 0.84, distance)
			if alpha <= 0.003:
				continue
			var tint := COLOR_CYAN.lerp(COLOR_MOONLIGHT, clampf(outer, 0.0, 1.0) * 0.65)
			image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, alpha))
	return image


# 달 원반: 옥빛 본체 + 바다 얼룩 + 바깥 헤일로. 얼룩은 전용 RNG 로만 굽는다
# (연출 난수가 권위 게임플레이 RNG 를 소비하지 않는다).
static func _build_moon_disc_image() -> Image:
	var image := Image.create(MOON_DISC_SIZE, MOON_DISC_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var rng := RandomNumberGenerator.new()
	rng.seed = BAKE_RNG_SEED
	var mare_count := 7
	var mare_centers := PackedVector2Array()
	var mare_radii := PackedFloat32Array()
	for _index in range(mare_count):
		var angle := rng.randf_range(-PI, PI)
		var reach := rng.randf_range(0.05, 0.34)
		mare_centers.append(Vector2(cos(angle), sin(angle)) * reach)
		mare_radii.append(rng.randf_range(0.09, 0.19))
	var half := float(MOON_DISC_SIZE) * 0.5
	for y in range(MOON_DISC_SIZE):
		for x in range(MOON_DISC_SIZE):
			var px := (float(x) + 0.5 - half) / half
			var py := (float(y) + 0.5 - half) / half
			var distance := sqrt(px * px + py * py)
			var body := smoothstep(0.60, 0.50, distance)
			var halo := exp(-pow((distance - 0.60) * 3.1, 2.0)) * 0.44
			var alpha := clampf(body * 0.96 + halo, 0.0, 1.0)
			if alpha <= 0.003:
				continue
			var mare := 0.0
			for mare_index in range(mare_count):
				var offset := Vector2(px, py) - mare_centers[mare_index]
				mare += exp(-pow(offset.length() / maxf(0.01, mare_radii[mare_index]), 2.0))
			mare = clampf(mare, 0.0, 1.0) * body
			var limb := clampf(1.0 - smoothstep(0.20, 0.58, distance), 0.0, 1.0)
			# 옥빛을 남긴다. 이전 값(0.82)은 본체를 거의 흰색으로 구워 유리
			# 셰이더의 코어 램프와 겹치면서 달이 무특징 백색 원반이 됐다.
			var tint := COLOR_JADE.lerp(COLOR_MOONLIGHT, limb * 0.40)
			tint = tint.lerp(COLOR_JADE.darkened(0.46), mare * 0.62)
			image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, alpha))
	return image


# 코스틱 베일: 넓고 흐린 방사 + 방사 줄무늬. 수면 판 스프라이트의 바탕.
static func _build_caustic_veil_image() -> Image:
	var image := Image.create(CAUSTIC_VEIL_SIZE, CAUSTIC_VEIL_SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var half := float(CAUSTIC_VEIL_SIZE) * 0.5
	for y in range(CAUSTIC_VEIL_SIZE):
		for x in range(CAUSTIC_VEIL_SIZE):
			var px := (float(x) + 0.5 - half) / half
			var py := (float(y) + 0.5 - half) / half
			var distance := sqrt(px * px + py * py)
			var base := exp(-pow(distance * 1.62, 2.0))
			var streak := 0.5 + 0.5 * sin(atan2(py, px) * 8.0)
			var alpha := clampf(base * (0.70 + 0.30 * streak), 0.0, 1.0)
			alpha *= smoothstep(1.0, 0.70, distance)
			if alpha <= 0.003:
				continue
			var tint := COLOR_CYAN.lerp(COLOR_MOONLIGHT, base * 0.55)
			image.set_pixel(x, y, Color(tint.r, tint.g, tint.b, alpha))
	return image


static func _procedural_piece_count() -> int:
	var count := 0
	for texture: Texture2D in [
		_white_texture,
		_diamond_texture,
		_petal_texture,
		_ripple_ring_texture,
		_moon_disc_texture,
		_caustic_veil_texture,
	]:
		if texture != null:
			count += 1
	return count


# ---------------------------------------------------------------------------
# 노드 구축
# ---------------------------------------------------------------------------

func _build_children() -> void:
	if _built:
		return
	if (
		not _prewarm_complete
		or _mirror_field_shader == null
		or _mirror_glass_shader == null
		or _white_texture == null
		or _diamond_texture == null
		or _petal_texture == null
		or _ripple_ring_texture == null
		or _moon_disc_texture == null
		or _caustic_veil_texture == null
	):
		return
	name = HOST_NAME
	_all_clip_materials.clear()
	_clip = Control.new()
	_clip.name = "PlayfieldClip"
	_clip.position = Vector2.ZERO
	_clip.size = GAME_SIZE
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_clip)

	_field_material = ShaderMaterial.new()
	_field_material.shader = _mirror_field_shader
	_field_material.set_shader_parameter("envelope", 0.0)
	_field_material.set_shader_parameter("intensity", 1.0)
	_field_material.set_shader_parameter("seam_gain", 1.0)
	_field_material.set_shader_parameter("entry_burst", 0.0)
	_field_material.set_shader_parameter("alpha_ceiling", 0.46)
	_all_clip_materials.append(_field_material)
	_field_sprite = Sprite2D.new()
	_field_sprite.name = "MirrorFieldShaderPiece"
	_field_sprite.texture = _white_texture
	_field_sprite.material = _field_material
	_field_sprite.centered = true
	_field_sprite.position = GAME_SIZE * 0.5
	_field_sprite.scale = GAME_SIZE / Vector2(
		float(_white_texture.get_width()),
		float(_white_texture.get_height())
	)
	_clip.add_child(_field_sprite)

	_caustic_material = _build_glass_material(0.62, 0.20, 0.34, 0.62, Color(0.26, 0.72, 0.96, 1.0))
	_caustic_pane = Sprite2D.new()
	_caustic_pane.name = "MirrorCausticPane"
	_caustic_pane.texture = _caustic_veil_texture
	_caustic_pane.material = _caustic_material
	_caustic_pane.centered = true
	_caustic_pane.position = CAUSTIC_PANE_CENTER
	_caustic_pane.scale = CAUSTIC_PANE_SIZE / float(CAUSTIC_VEIL_SIZE)
	_clip.add_child(_caustic_pane)

	var moon_scale := MOON_DRAW_SIZE / float(MOON_DISC_SIZE)
	_true_moon_material = _build_glass_material(0.60, 0.10, 0.38, 1.05, Color(0.34, 0.86, 0.94, 1.0))
	_true_moon_material.set_shader_parameter("alpha_ceiling", MOON_ALPHA_CEILING)
	_true_moon_material.set_shader_parameter("core_color", COLOR_JADE_CORE)
	_true_moon = Sprite2D.new()
	_true_moon.name = "MirrorTrueMoon"
	_true_moon.texture = _moon_disc_texture
	_true_moon.material = _true_moon_material
	_true_moon.centered = true
	_true_moon.position = Vector2(MIRROR_AXIS_X - MOON_OFFSET_X, MOON_CENTER_Y)
	_true_moon.scale = Vector2.ONE * moon_scale
	_clip.add_child(_true_moon)

	_false_moon_material = _build_glass_material(0.38, 0.62, 0.26, 0.74, Color(0.56, 0.40, 0.94, 1.0))
	_false_moon_material.set_shader_parameter("alpha_ceiling", MOON_ALPHA_CEILING * 0.78)
	_false_moon_material.set_shader_parameter("core_color", COLOR_VIOLET_CORE)
	_false_moon = Sprite2D.new()
	_false_moon.name = "MirrorFalseMoon"
	_false_moon.texture = _moon_disc_texture
	_false_moon.material = _false_moon_material
	_false_moon.centered = true
	_false_moon.position = Vector2(MIRROR_AXIS_X + MOON_OFFSET_X, MOON_CENTER_Y)
	_false_moon.scale = Vector2.ONE * moon_scale * 0.92
	_clip.add_child(_false_moon)

	_ripple_particles = _build_particles(
		"MirrorWaterRingParticles",
		_ripple_ring_texture,
		FULL_RIPPLE_AMOUNT,
		2.4,
		true
	)
	var ripple_material := ParticleProcessMaterial.new()
	ripple_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ripple_material.emission_box_extents = Vector3(320.0, 78.0, 1.0)
	ripple_material.direction = Vector3(0.0, -1.0, 0.0)
	ripple_material.spread = 12.0
	ripple_material.initial_velocity_min = 2.0
	ripple_material.initial_velocity_max = 9.0
	ripple_material.gravity = Vector3(0.0, -4.0, 0.0)
	ripple_material.scale_min = 0.34
	ripple_material.scale_max = 1.35
	ripple_material.color = Color(0.44, 0.92, 1.0, 0.52)
	# 물결은 태어나서 퍼지고 사라져야 한다. 곡선은 프리웜에서만 굽는다.
	ripple_material.scale_curve = _build_ramp_curve([
		Vector2(0.0, 0.16), Vector2(0.42, 0.68), Vector2(1.0, 1.0),
	])
	ripple_material.alpha_curve = _build_ramp_curve([
		Vector2(0.0, 0.0), Vector2(0.20, 1.0), Vector2(1.0, 0.0),
	])
	_ripple_particles.process_material = ripple_material
	_ripple_particles.position = Vector2(MIRROR_AXIS_X, 648.0)
	_clip.add_child(_ripple_particles)

	_petal_particles = _build_particles(
		"MirrorPetalParticles",
		_petal_texture,
		FULL_PETAL_AMOUNT,
		3.6,
		false
	)
	var petal_material := ParticleProcessMaterial.new()
	petal_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	petal_material.emission_box_extents = Vector3(348.0, 96.0, 1.0)
	petal_material.direction = Vector3(0.0, 1.0, 0.0)
	petal_material.spread = 42.0
	petal_material.initial_velocity_min = 16.0
	petal_material.initial_velocity_max = 46.0
	petal_material.gravity = Vector3(0.0, 22.0, 0.0)
	petal_material.angular_velocity_min = -68.0
	petal_material.angular_velocity_max = 68.0
	petal_material.scale_min = 0.90
	petal_material.scale_max = 1.95
	petal_material.color = Color(1.0, 0.94, 0.99, 0.86)
	petal_material.alpha_curve = _build_ramp_curve([
		Vector2(0.0, 0.0), Vector2(0.16, 1.0), Vector2(0.76, 1.0), Vector2(1.0, 0.0),
	])
	_petal_particles.process_material = petal_material
	_petal_particles.position = Vector2(MIRROR_AXIS_X, 96.0)
	_clip.add_child(_petal_particles)

	_shimmer_particles = _build_particles(
		"MirrorShimmerParticles",
		_diamond_texture,
		FULL_PARTICLE_AMOUNT,
		1.9,
		true
	)
	var shimmer_material := ParticleProcessMaterial.new()
	shimmer_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	shimmer_material.emission_box_extents = Vector3(148.0, 330.0, 1.0)
	shimmer_material.direction = Vector3(0.0, -1.0, 0.0)
	shimmer_material.spread = 180.0
	shimmer_material.initial_velocity_min = 4.0
	shimmer_material.initial_velocity_max = 22.0
	shimmer_material.gravity = Vector3(0.0, -6.0, 0.0)
	shimmer_material.scale_min = 0.22
	shimmer_material.scale_max = 0.86
	shimmer_material.color = Color(0.72, 0.98, 1.0, 0.72)
	shimmer_material.alpha_curve = _build_ramp_curve([
		Vector2(0.0, 0.0), Vector2(0.28, 1.0), Vector2(1.0, 0.0),
	])
	_shimmer_particles.process_material = shimmer_material
	_shimmer_particles.position = GAME_SIZE * 0.5
	_clip.add_child(_shimmer_particles)

	visible = false
	_built = true


func _build_glass_material(
	intensity: float,
	prism: float,
	sweep_gain: float,
	sweep_speed: float,
	edge_color: Color
) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _mirror_glass_shader
	material.set_shader_parameter("envelope", 0.0)
	material.set_shader_parameter("elapsed", 0.0)
	material.set_shader_parameter("intensity", intensity)
	material.set_shader_parameter("prism", prism)
	material.set_shader_parameter("sweep_gain", sweep_gain)
	material.set_shader_parameter("sweep_speed", sweep_speed)
	material.set_shader_parameter("edge_color", edge_color)
	material.set_shader_parameter("detail_scale", 1.0)
	_all_clip_materials.append(material)
	return material


func _build_ramp_curve(points: Array) -> CurveTexture:
	var curve := Curve.new()
	for point: Vector2 in points:
		curve.add_point(point)
	curve.bake()
	var curve_texture := CurveTexture.new()
	curve_texture.curve = curve
	return curve_texture


func _build_particles(
	particles_name: String,
	texture: Texture2D,
	amount: int,
	lifetime: float,
	additive: bool
) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = particles_name
	particles.amount = amount
	particles.lifetime = lifetime
	particles.randomness = 0.7
	particles.preprocess = 0.5
	particles.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	particles.texture = texture
	var clip_material := ScreenClipCanvasMaterial.build_material(additive)
	particles.material = clip_material
	_all_clip_materials.append(clip_material)
	return particles


# ---------------------------------------------------------------------------
# 프레임 동기화
# ---------------------------------------------------------------------------

# 즉시모드 겹과 같은 플레이필드 변환(BattleSceneDrawer._resolve_playfield_transform)
# 을 노드 변환으로 복제한다. 경화수월이 켜져 있는 동안 플레이필드는 X 로 뒤집히므로
# 호스트도 같은 미러 변환을 써야 게임 좌표가 일치한다.
func _apply_playfield_transform(
	game_offset: Vector2,
	render_scale: float,
	width: float,
	mirrored: bool
) -> void:
	_mirrored_transform = mirrored
	if _force_legacy_center_transform_for_tests:
		# FB22-CC 이전 세대 재현 전용(역방향 RED). 플레이필드 변환을 무시하고
		# 캔버스 좌표 한가운데에 호스트를 놓던 결함 경로다. 조각이 옛 위치
		# (캔버스 0,0~760,750)에 그대로 서도록 클립 오프셋까지 되돌리고 클립을 끈다.
		_mirrored_transform = false
		position = Vector2(width * 0.5, GAME_SIZE.y * 0.5)
		scale = Vector2.ONE
		if _clip != null:
			_clip.position = -GAME_SIZE * 0.5
			_clip.clip_contents = false
		return
	if _clip != null and not _clip.clip_contents:
		_clip.position = Vector2.ZERO
		_clip.clip_contents = true
	var origin := game_offset
	var next_scale := Vector2(render_scale, render_scale)
	if mirrored:
		origin.x += width * render_scale
		next_scale.x = -render_scale
	if not position.is_equal_approx(origin):
		position = origin
	if not scale.is_equal_approx(next_scale):
		scale = next_scale


func _sync_screen_clip(
	game_offset: Vector2,
	render_scale: float,
	width: float,
	height: float
) -> void:
	var enabled := is_inside_tree() and not _force_legacy_center_transform_for_tests
	var to_framebuffer := _canvas_to_framebuffer_transform()
	var clip_min := to_framebuffer * game_offset
	var clip_max := to_framebuffer * (game_offset + Vector2(width, height) * render_scale)
	var ordered_min := Vector2(minf(clip_min.x, clip_max.x), minf(clip_min.y, clip_max.y))
	var ordered_max := Vector2(maxf(clip_min.x, clip_max.x), maxf(clip_min.y, clip_max.y))
	var fb_scale := to_framebuffer.get_scale()
	var feather := CLIP_FEATHER_PX * maxf(0.01, (absf(fb_scale.x) + absf(fb_scale.y)) * 0.5)
	if (
		enabled == _clip_enabled
		and ordered_min.is_equal_approx(_clip_min_px)
		and ordered_max.is_equal_approx(_clip_max_px)
		and is_equal_approx(feather, _clip_feather_px)
	):
		return
	_clip_enabled = enabled
	_clip_min_px = ordered_min
	_clip_max_px = ordered_max
	_clip_feather_px = feather
	# 필드/유리 셰이더도 같은 4개 유니폼 이름을 선언하므로 공용 헬퍼 하나로
	# 전부 밀어 넣는다(파티클 클립 재질 포함).
	for material in _all_clip_materials:
		ScreenClipCanvasMaterial.apply_clip(material, enabled, ordered_min, ordered_max, feather)


# 캔버스(호스트 position / game_offset 공간) → 프레임버퍼 px (GRT-046).
func _canvas_to_framebuffer_transform() -> Transform2D:
	if not is_inside_tree():
		return Transform2D.IDENTITY
	var viewport := get_viewport()
	if viewport == null:
		return Transform2D.IDENTITY
	var xform: Transform2D = viewport.get_final_transform() * get_canvas_transform()
	var xform_scale := xform.get_scale()
	if absf(xform_scale.x) <= 0.0001 or absf(xform_scale.y) <= 0.0001:
		return Transform2D.IDENTITY
	return xform


func _sync_lod(context: Dictionary) -> void:
	var static_lod := bool(context.get("pillar_hud_static_lod", false))
	_lod_reason = "static_hud" if static_lod else "none"
	if not static_lod and BattleRenderQuality.is_fps_cap_lod_active():
		static_lod = true
		_lod_reason = "fps_cap"
	elif not static_lod and BattleRenderQuality.is_high_refresh_lod_active():
		static_lod = true
		_lod_reason = "high_refresh"
	_lod_reduced = static_lod
	var detail := 0.46 if static_lod else 1.0
	_field_material.set_shader_parameter("detail_scale", detail)
	for material in _glass_materials():
		material.set_shader_parameter("detail_scale", detail)
	# GRT-003: GPUParticles2D.amount 대입은 매번 입자 버퍼를 재할당한다.
	# 값이 바뀔 때만 쓴다(이전 세대는 활성 프레임마다 재할당했다).
	_set_particle_amount(
		_shimmer_particles,
		REDUCED_PARTICLE_AMOUNT if static_lod else FULL_PARTICLE_AMOUNT
	)
	_set_particle_amount(
		_petal_particles,
		REDUCED_PETAL_AMOUNT if static_lod else FULL_PETAL_AMOUNT
	)
	_set_particle_amount(
		_ripple_particles,
		REDUCED_RIPPLE_AMOUNT if static_lod else FULL_RIPPLE_AMOUNT
	)


func _apply_phase_uniforms() -> void:
	_field_material.set_shader_parameter("effect_phase", _effect_seconds * 60.0)
	for material in _glass_materials():
		material.set_shader_parameter("elapsed", _effect_seconds)


func _apply_envelope_uniforms() -> void:
	if _field_material == null:
		return
	var effective := _effective_envelope()
	var burst := maxf(entry_burst, _edge_burst)
	_field_material.set_shader_parameter("envelope", effective)
	_field_material.set_shader_parameter("entry_burst", burst)
	_field_material.set_shader_parameter("seam_gain", 1.0 + burst * 0.85)
	for material in _glass_materials():
		material.set_shader_parameter("envelope", effective)
	if _false_moon_material != null:
		# 허달은 이음매 폭발에서 더 크게 갈라진다 — "어느 쪽이 참인가".
		_false_moon_material.set_shader_parameter("prism", 0.62 + burst * 0.36)


func _effective_envelope() -> float:
	return clampf(envelope * _release_gain, 0.0, 1.0)


# Reposition prewarmed nodes only; moon sizes and shader/texture caches stay fixed.
func _sync_field_geometry(width: float, height: float) -> void:
	_field_sprite.position = Vector2(width, height) * 0.5
	_field_sprite.scale = Vector2(width, height) / _white_texture.get_size()
	_caustic_pane.position = Vector2(width * 0.5, CAUSTIC_PANE_CENTER.y)
	_caustic_pane.scale = Vector2(Geometry.authored_x(CAUSTIC_PANE_SIZE.x, width), CAUSTIC_PANE_SIZE.y) / float(CAUSTIC_VEIL_SIZE)
	_true_moon.position.x = Geometry.authored_x(MIRROR_AXIS_X - MOON_OFFSET_X, width)
	_false_moon.position.x = Geometry.authored_x(MIRROR_AXIS_X + MOON_OFFSET_X, width)


func _sync_emitters(width: float, height: float) -> void:
	var axis_x := width * 0.5
	_set_emission_extents(_shimmer_particles, Vector3(width * 0.20, height * 0.44, 1.0))
	_set_emission_extents(_petal_particles, Vector3(width * 0.46, height * 0.13, 1.0))
	_set_emission_extents(_ripple_particles, Vector3(width * 0.42, height * 0.10, 1.0))
	_set_particle_position(_shimmer_particles, Vector2(axis_x, height * 0.5))
	_set_particle_position(_petal_particles, Vector2(axis_x, height * 0.13))
	_set_particle_position(_ripple_particles, Vector2(axis_x, height * 0.86))


func _set_emission_extents(particles: GPUParticles2D, extents: Vector3) -> void:
	if particles == null:
		return
	var material := particles.process_material as ParticleProcessMaterial
	if material == null or material.emission_box_extents.is_equal_approx(extents):
		return
	material.emission_box_extents = extents


func _set_particle_position(particles: GPUParticles2D, next_position: Vector2) -> void:
	if particles == null or particles.position.is_equal_approx(next_position):
		return
	particles.position = next_position


func _set_particle_amount(particles: GPUParticles2D, amount: int) -> void:
	if particles == null or particles.amount == amount:
		return
	particles.amount = amount


func _set_emitting(emitting: bool) -> void:
	for particles in _all_particles():
		if particles.emitting != emitting:
			particles.emitting = emitting


func _restart_emitters() -> void:
	for particles in _all_particles():
		particles.restart()


func _current_particle_budget() -> int:
	var budget := 0
	for particles in _all_particles():
		budget += particles.amount
	return budget


func _all_particles() -> Array[GPUParticles2D]:
	var particles: Array[GPUParticles2D] = []
	for candidate: GPUParticles2D in [_ripple_particles, _petal_particles, _shimmer_particles]:
		if candidate != null:
			particles.append(candidate)
	return particles


func _all_sprites() -> Array[Sprite2D]:
	var sprites: Array[Sprite2D] = []
	for candidate: Sprite2D in [_field_sprite, _caustic_pane, _true_moon, _false_moon]:
		if candidate != null:
			sprites.append(candidate)
	return sprites


func _glass_materials() -> Array[ShaderMaterial]:
	var materials: Array[ShaderMaterial] = []
	for candidate: ShaderMaterial in [
		_caustic_material,
		_true_moon_material,
		_false_moon_material,
	]:
		if candidate != null:
			materials.append(candidate)
	return materials


func _begin_activation_tween() -> void:
	if _envelope_tween != null and _envelope_tween.is_valid():
		_envelope_tween.kill()
	_envelope_tween = null
	if not is_inside_tree():
		envelope = 1.0
		entry_burst = 0.0
		return
	envelope = 0.0
	entry_burst = 1.0
	_envelope_tween = create_tween()
	_envelope_tween.set_parallel(true)
	_envelope_tween.tween_property(self, "envelope", 1.0, 0.30).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_OUT)
	_envelope_tween.tween_property(self, "entry_burst", 0.0, 0.62).set_trans(
		Tween.TRANS_CUBIC
	).set_ease(Tween.EASE_OUT)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
