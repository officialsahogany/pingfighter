extends Node2D
const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

# 포웅귀(teddy_bear) 4종 스킬 FX 호스트 — 절차 텍스처 조각 + 셰이더 + GPUParticles2D + Tween.
#
# imagegen 아틀라스 없이 stage3_poungui_fx_texture_cache.gd가 프리웜에서 구운 조각을
# 두 셰이더 계열로 살린다: stage3_teddy_skill_fx(MIX 플러시 실체) /
# stage3_poungui_spirit_glow(ADD 정령광). 판정·타이밍은 stage3_teddy_bear_boss_state.gd가
# 소유하고 이 호스트는 컨텍스트만 읽는다(판정 상태 불변).
#
# 좌표: 호스트 = battle canvas의 detached 자식. position = game_offset, scale = render_scale,
# 자식은 760x750 플레이필드 좌표. GRT-045/046: PlayfieldClip(Control clip_contents) 구조
# 경계 + 모든 재질에 프레임버퍼 px 화면 클립 uniform을 함께 올린다.
# GRT-039: 이산 재배치 호스트이므로 물리 보간을 끈다.
# GRT-029 계열: heart_trail은 배열 끝(최신)부터 바인딩한다.

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ScreenClipCanvasMaterial := preload("res://scripts/effects/screen_clip_canvas_material.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const PounguiTextureCache := preload("res://scripts/stages/stage3/stage3_poungui_fx_texture_cache.gd")
const PLUSH_SHADER := preload("res://shaders/stage3_teddy_skill_fx.gdshader")
const SPIRIT_SHADER := preload("res://shaders/stage3_poungui_spirit_glow.gdshader")

const HOST_NAME := "Stage3TeddySkillFxHost"
const PLUSH_SHADER_PATH := "res://shaders/stage3_teddy_skill_fx.gdshader"
const SPIRIT_SHADER_PATH := "res://shaders/stage3_poungui_spirit_glow.gdshader"
const TEXTURE_PIECE_SOURCE := "procedural_baked_v2"
const GAME_SIZE := Vector2(Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH, Geometry.WidthPolicy.PLAYFIELD_HEIGHT)
const CLIP_FEATHER_PX := 10.0
const SKILL_IDS: Array[String] = ["cotton_throw", "cotton_bomb", "deadly_hug", "heart_beam"]

const COTTON_POOL_SIZE := 5
const BOMB_POOL_SIZE := 5
# 지뢰당 파편 4개 x 지뢰 5개: 렌더 풀이 상태 배열 전체를 덮는다.
const FRAGMENT_POOL_SIZE := 20
# heart_trail은 물리 프레임마다 append되어 ~17-20개가 살아 있다. 배열 끝(최신=가장 밝음)
# 부터 바인딩하고 풀을 20으로 잡아 머리를 자르지 않는다.
const HEART_TRAIL_POOL_SIZE := 20
const HEART_MOTE_POOL_SIZE := 12

# GPUParticles2D 예산. LOD 축소는 amount 재할당 대신 amount_ratio로 낮춘다.
const COTTON_WISP_AMOUNT := 6
const BOMB_SPARK_AMOUNT := 5
# 폭발 섬광/입자는 지뢰 수만큼 풀링한다: 같은 틱에 여러 지뢰가 터져도 각자 제 자리에서 터진다.
const BOMB_BURST_AMOUNT := 10
const HUG_RUSH_WISP_AMOUNT := 18
const HUG_ZONE_FLAME_AMOUNT := 22
const HUG_LANDING_AMOUNT := 12
const HEART_PETAL_AMOUNT := 14
const HEART_IMPACT_AMOUNT := 12
const LOD_REDUCED_AMOUNT_RATIO := 0.4
const FULL_PARTICLE_BUDGET := (
	COTTON_WISP_AMOUNT * COTTON_POOL_SIZE
	+ BOMB_SPARK_AMOUNT * BOMB_POOL_SIZE
	+ BOMB_BURST_AMOUNT * BOMB_POOL_SIZE
	+ HUG_RUSH_WISP_AMOUNT
	+ HUG_ZONE_FLAME_AMOUNT
	+ HUG_LANDING_AMOUNT
	+ HEART_PETAL_AMOUNT
	+ HEART_IMPACT_AMOUNT
)
# 시스템별 round(amount * 0.4)의 합: 5x2 + 5x2 + 5x4 + 7 + 9 + 5 + 6 + 5.
const REDUCED_PARTICLE_BUDGET := 72

const HUG_ZONE_WIDTH := 350.0
const HUG_ZONE_TOP := 600.0
const HUG_ZONE_CENTER := Vector2(GAME_SIZE.x * 0.5, 675.0)
const HUG_RUSH_X := GAME_SIZE.x * 0.5
const HUG_RUSH_START_Y := 65.0
const HUG_RUSH_END_Y := 630.0
const HUG_PAW_PARKED_X := 162.0
const BOMB_WARNING_REMAINING_SEC := 1.5
# 지뢰가 전부 사라진 뒤에도 소실 팝/폭발 섬광 트윈이 끝날 때까지 채널을 붙잡아 둔다.
const BOMB_EVENT_HOLD_SEC := 0.45

# 정령광(ADD) 유니폼 프리셋 — 조각은 공유하고 색/흐름만 바꾼다.
const SPIRIT_PRESETS := {
	"cotton_bloom": {
		"core_color": Color(1.0, 1.0, 1.0, 1.0),
		"hot_color": Color(1.0, 0.90, 0.94, 1.0),
		"edge_color": Color(1.0, 0.60, 0.78, 1.0),
		"distort_strength": 0.035,
		"rise": 0.2,
		"flow_speed": 1.6,
		"flow_scale": 12.0,
		"flow_gain": 0.35,
		"flicker_speed": 4.0,
		"flicker_amp": 0.08,
		"breath_amp": 0.12,
		"breath_speed": 2.0,
	},
	"knot_ember": {
		"core_color": Color(1.0, 0.60, 0.52, 1.0),
		"hot_color": Color(0.96, 0.26, 0.36, 1.0),
		"edge_color": Color(0.70, 0.05, 0.20, 1.0),
		"distort_strength": 0.028,
		"rise": 0.0,
		"flow_speed": 2.6,
		"flow_scale": 18.0,
		"flow_gain": 0.5,
		"flicker_speed": 7.0,
		"flicker_amp": 0.18,
		"breath_amp": 0.16,
		"breath_speed": 2.4,
	},
	"ghost_flame": {
		"core_color": Color(0.86, 1.0, 0.95, 1.0),
		"hot_color": Color(0.62, 1.0, 0.88, 1.0),
		"edge_color": Color(0.14, 0.78, 0.60, 1.0),
		"distort_strength": 0.07,
		"rise": 0.9,
		"flow_speed": 3.0,
		"flow_scale": 10.0,
		"flow_gain": 0.4,
		"flicker_speed": 8.0,
		"flicker_amp": 0.22,
		"breath_amp": 0.18,
		"breath_speed": 2.6,
	},
	"heart_light": {
		"core_color": Color(1.0, 1.0, 1.0, 1.0),
		"hot_color": Color(1.0, 0.72, 0.86, 1.0),
		"edge_color": Color(1.0, 0.20, 0.48, 1.0),
		"distort_strength": 0.03,
		"rise": 0.0,
		"flow_speed": 4.5,
		"flow_scale": 20.0,
		"flow_gain": 0.55,
		"flicker_speed": 9.0,
		"flicker_amp": 0.14,
		"breath_amp": 0.10,
		"breath_speed": 3.0,
	},
	# 순간 섬광(발사/착지/폭발/충격): 숨 없음, 빠른 깜빡임과 흐름. 색은 채널별 변형.
	"flash_cream": {
		"core_color": Color(1.0, 1.0, 1.0, 1.0),
		"hot_color": Color(1.0, 0.94, 0.92, 1.0),
		"edge_color": Color(1.0, 0.70, 0.82, 1.0),
		"distort_strength": 0.02,
		"rise": 0.0,
		"flow_speed": 5.0,
		"flow_scale": 14.0,
		"flow_gain": 0.6,
		"flicker_speed": 14.0,
		"flicker_amp": 0.2,
		"breath_amp": 0.0,
		"breath_speed": 1.0,
	},
	"flash_gold": {
		"core_color": Color(1.0, 1.0, 0.96, 1.0),
		"hot_color": Color(1.0, 0.86, 0.50, 1.0),
		"edge_color": Color(0.95, 0.22, 0.34, 1.0),
		"distort_strength": 0.02,
		"rise": 0.0,
		"flow_speed": 5.0,
		"flow_scale": 14.0,
		"flow_gain": 0.6,
		"flicker_speed": 14.0,
		"flicker_amp": 0.2,
		"breath_amp": 0.0,
		"breath_speed": 1.0,
	},
	"flash_mint": {
		"core_color": Color(1.0, 1.0, 1.0, 1.0),
		"hot_color": Color(0.78, 1.0, 0.92, 1.0),
		"edge_color": Color(0.16, 0.80, 0.62, 1.0),
		"distort_strength": 0.03,
		"rise": 0.0,
		"flow_speed": 5.0,
		"flow_scale": 14.0,
		"flow_gain": 0.6,
		"flicker_speed": 14.0,
		"flicker_amp": 0.2,
		"breath_amp": 0.0,
		"breath_speed": 1.0,
	},
	"flash_rose": {
		"core_color": Color(1.0, 1.0, 1.0, 1.0),
		"hot_color": Color(1.0, 0.80, 0.90, 1.0),
		"edge_color": Color(1.0, 0.24, 0.52, 1.0),
		"distort_strength": 0.02,
		"rise": 0.0,
		"flow_speed": 5.0,
		"flow_scale": 14.0,
		"flow_gain": 0.6,
		"flicker_speed": 14.0,
		"flicker_amp": 0.2,
		"breath_amp": 0.0,
		"breath_speed": 1.0,
	},
}

# 플러시(MIX) 유니폼 프리셋.
const PLUSH_PRESETS := {
	"cotton": {
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"shade_color": Color(0.86, 0.56, 0.66, 1.0),
		"rim_color": Color(1.0, 0.96, 0.92, 1.0),
		"wobble_strength": 0.022,
		"wobble_speed": 3.0,
		"rim_strength": 0.55,
		"shade_strength": 0.50,
		"pulse_amp": 0.05,
	},
	"bomb": {
		"tint": Color(1.0, 0.94, 0.95, 1.0),
		"shade_color": Color(0.72, 0.26, 0.42, 1.0),
		"rim_color": Color(1.0, 0.86, 0.80, 1.0),
		"wobble_strength": 0.018,
		"wobble_speed": 2.4,
		"rim_strength": 0.60,
		"shade_strength": 0.55,
		"pulse_amp": 0.06,
	},
	"paw": {
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"shade_color": Color(0.55, 0.18, 0.28, 1.0),
		"rim_color": Color(1.0, 0.70, 0.66, 1.0),
		"wobble_strength": 0.014,
		"wobble_speed": 2.0,
		"rim_strength": 0.45,
		"shade_strength": 0.60,
		"pulse_amp": 0.02,
	},
	"petal": {
		"tint": Color(1.0, 1.0, 1.0, 1.0),
		"shade_color": Color(0.90, 0.50, 0.66, 1.0),
		"rim_color": Color(1.0, 1.0, 1.0, 1.0),
		"wobble_strength": 0.03,
		"wobble_speed": 3.5,
		"rim_strength": 0.50,
		"shade_strength": 0.40,
		"pulse_amp": 0.0,
	},
}

const COLOR_ROSE := Color(1.0, 0.40, 0.64, 1.0)
const COLOR_GOLD := Color(1.0, 0.84, 0.44, 1.0)
const COLOR_MINT := Color(0.62, 1.0, 0.86, 1.0)
const COLOR_WARNING_GOLD := Color(1.0, 0.90, 0.62, 1.0)
const COLOR_FRAGMENT_ROSE := Color(1.0, 0.80, 0.88, 1.0)


class PlayfieldClip:
	extends Control

	func configure(enabled: bool, next_size: Vector2) -> void:
		size = next_size
		clip_contents = enabled


static var _spark_texture: Texture2D = null
static var _assets_prewarmed := false

var _clip: PlayfieldClip = null
var _cotton_channel: Node2D = null
var _bomb_channel: Node2D = null
var _hug_channel: Node2D = null
var _heart_channel: Node2D = null

# 재질 (채널별로 분리해 phase/envelope를 독립 제어)
var _plush_materials: Dictionary = {}
var _spirit_materials: Dictionary = {}
var _particle_add_material: ShaderMaterial = null
var _particle_mix_material: ShaderMaterial = null
var _all_clip_materials: Array[ShaderMaterial] = []

# 면운산화
var _cotton_bloom: Sprite2D = null
var _cotton_launch_flash: Sprite2D = null
var _cotton_puffs: Array[Sprite2D] = []
var _cotton_halos: Array[Sprite2D] = []
var _cotton_afterimages: Array = []
var _cotton_wisps: Array[GPUParticles2D] = []
var _cotton_pop: Array[float] = []
var _last_projectile_count := 0

# 면화폭뢰
var _bomb_windup_ring: Sprite2D = null
var _bomb_deploy_flash: Sprite2D = null
var _bomb_cores: Array[Sprite2D] = []
var _bomb_rings: Array[Sprite2D] = []
var _bomb_glows: Array[Sprite2D] = []
var _bomb_fragments: Array[Sprite2D] = []
var _bomb_sparks: Array[GPUParticles2D] = []
var _bomb_burst_flashes: Array[Sprite2D] = []
var _bomb_burst_particle_pool: Array[GPUParticles2D] = []
var _bomb_burst_cursor := 0
var _bomb_vanish_flashes: Array[Sprite2D] = []
var _bomb_vanish_cursor := 0
var _bomb_pop: Array[float] = []
# 상태가 내보내는 폭뢰 이벤트 serial. 마지막으로 소비한 값보다 큰 이벤트만 발화한다.
var _last_bomb_event_serial := 0
var _bomb_channel_hold_until := 0.0

# 사혼포옹
var _hug_rush_group: Node2D = null
var _hug_rush_glow: Sprite2D = null
var _hug_rush_flame: Sprite2D = null
var _hug_rush_flame_afterimages: Array[Sprite2D] = []
var _hug_rush_paws: Array[Sprite2D] = []
var _hug_rush_wisps: GPUParticles2D = null
var _hug_zone_group: Node2D = null
var _hug_zone_sigil: Sprite2D = null
var _hug_zone_floor_glow: Sprite2D = null
var _hug_zone_paws: Array[Sprite2D] = []
var _hug_zone_paw_flames: Array[Sprite2D] = []
var _hug_zone_flames: GPUParticles2D = null
var _hug_landing_flash: Sprite2D = null
var _hug_landing_particles: GPUParticles2D = null
var _hug_paw_reach := 0.0

# 심광충파
var _heart_halo: Sprite2D = null
var _heart_core: Sprite2D = null
var _heart_trail: Array[Sprite2D] = []
var _heart_motes: Array[Sprite2D] = []
var _heart_petals: GPUParticles2D = null
var _heart_muzzle_flash: Sprite2D = null
var _heart_impact_flash: Sprite2D = null
var _heart_impact_particles: GPUParticles2D = null
var _last_heart_present := false

var _channel_active := {
	"cotton_throw": false,
	"cotton_bomb": false,
	"deadly_hug": false,
	"heart_beam": false,
}
var _channel_tweens: Dictionary = {}
var _event_tweens: Array[Tween] = []
var _visible_piece_counts := {
	"cotton_throw": 0,
	"cotton_bomb": 0,
	"deadly_hug": 0,
	"heart_beam": 0,
}
var _active_skills: Array[String] = []
var _built := false
# 층 전환 로딩이 노드 파이프라인을 한 번에 지으면 Vulkan 130ms(10/05 계측)라, 단계 함수는 기반과
# 스킬 채널 4개를 호출마다 하나씩 짓는다. 동기 prewarm_node_pipeline()은 같은 단계를 한 번에 돈다.
var _build_stage := 0
var _lod_reduced := false
var _lod_reason := "none"
var _clock := 0.0
var _force_resource_fallback_for_tests := false
var _last_mote_count := 0
var _hug_phase := "none"
var _hug_zone_envelope := 1.0
var _clip_enabled := false
var _clip_min_px := Vector2(-100000.0, -100000.0)
var _clip_max_px := Vector2(100000.0, 100000.0)
var _clip_feather_px := 0.0
var _event_counters := {
	"cotton_launch": 0,
	"bomb_deploy": 0,
	"bomb_burst": 0,
	"bomb_vanish": 0,
	"hug_landing": 0,
	"hug_zone_enter": 0,
	"heart_launch": 0,
	"heart_impact": 0,
}


func _notification(what: int) -> void:
	if what != NOTIFICATION_ENTER_TREE:
		return
	for skill_id in _channel_active:
		if bool(_channel_active.get(skill_id, false)):
			_begin_channel_tween(str(skill_id), _get_channel_pop_node(str(skill_id)))


static func prewarm_assets() -> void:
	if _assets_prewarmed:
		return
	PounguiTextureCache.prewarm()
	ImpactFlareTextureCache.prewarm()
	ScreenClipCanvasMaterial.prewarm()
	_spark_texture = ImpactFlareTextureCache.get_sparkle_texture()
	_assets_prewarmed = (
		PLUSH_SHADER is Shader
		and SPIRIT_SHADER is Shader
		and PounguiTextureCache.get_piece_count() == PounguiTextureCache.PIECE_ROLES.size()
		and _spark_texture != null
	)


static func reset_static_for_test() -> void:
	_assets_prewarmed = false
	_spark_texture = null
	PounguiTextureCache.reset_for_test()


func prewarm_node_pipeline() -> void:
	prewarm_assets()
	_build_children()


# 로딩 스텝 사다리용: 한 호출에 한 단계를 짓고, 다 지었으면 true.
func prewarm_node_pipeline_step() -> bool:
	if _built:
		return true
	prewarm_assets()
	if not _assets_prewarmed:
		return true
	_build_children_step()
	return _built


func get_build_stage() -> int:
	return _build_stage


func sync_effect(context: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if not is_modular_route_ready():
		reset_host()
		return
	if str(context.get("stage_boss_variant", "")) != "teddy_bear":
		reset_host()
		return
	var game_offset := _as_vector2(context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var render_scale := maxf(0.001, float(context.get("render_scale", 1.0)))
	position = game_offset
	scale = Vector2.ONE * render_scale
	_clock = float(Time.get_ticks_msec()) * 0.001
	var field_size := Vector2(Geometry.width(context), Geometry.WidthPolicy.PLAYFIELD_HEIGHT)
	_clip.configure(true, field_size)
	_sync_screen_clip(game_offset, render_scale, field_size)
	_sync_lod(context)

	var cotton_projectiles := _as_array(context.get("stage3_teddy_cotton_projectiles", []))
	var cotton_windup := clampf(float(context.get("stage3_teddy_cotton_throw_windup_ratio", 0.0)), 0.0, 1.0)
	var bombs := _as_array(context.get("stage3_teddy_cotton_bombs", []))
	var fragments := _as_array(context.get("stage3_teddy_cotton_fragments", []))
	var bomb_windup := clampf(float(context.get("stage3_teddy_cotton_bomb_windup_ratio", 0.0)), 0.0, 1.0)
	var bomb_events := _as_array(context.get("stage3_teddy_cotton_bomb_events", []))
	var bomb_event_serial := int(context.get("stage3_teddy_cotton_bomb_event_serial", 0))
	if bomb_event_serial < _last_bomb_event_serial:
		# 상태 인스턴스가 교체되어 serial이 되감겼다: 새 이력을 처음부터 소비한다.
		_last_bomb_event_serial = 0
	var bomb_events_pending := bomb_event_serial > _last_bomb_event_serial
	var hug_rush := bool(context.get("stage3_teddy_hug_rush_active", false))
	var hug_ratio := clampf(float(context.get("stage3_teddy_hug_ratio", 0.0)), 0.0, 1.0)
	var heart_projectile_value: Variant = context.get("stage3_teddy_heart_projectile", {})
	var heart_projectile: Dictionary = (
		heart_projectile_value as Dictionary if heart_projectile_value is Dictionary else {}
	)
	var heart_trail := _as_array(context.get("stage3_teddy_heart_trail", []))
	var heart_motes := _as_array(context.get("stage3_teddy_heart_particles", []))

	var cotton_active := cotton_windup > 0.0 or not cotton_projectiles.is_empty()
	# 마지막 지뢰가 사라진 프레임에도 소실/폭발 이벤트를 소비하고 트윈이 끝날 때까지 채널을 유지한다.
	var bomb_active := (
		bomb_windup > 0.0
		or not bombs.is_empty()
		or not fragments.is_empty()
		or bomb_events_pending
		or _clock < _bomb_channel_hold_until
	)
	var hug_active := hug_rush or hug_ratio > 0.0
	var heart_active := (
		not heart_projectile.is_empty()
		or not heart_trail.is_empty()
		or not heart_motes.is_empty()
	)
	_set_channel_active("cotton_throw", _cotton_channel, cotton_active)
	_set_channel_active("cotton_bomb", _bomb_channel, bomb_active)
	_set_channel_active("deadly_hug", _hug_channel, hug_active)
	_set_channel_active("heart_beam", _heart_channel, heart_active)
	_sync_cotton_throw(context, shake_offset, cotton_windup, cotton_projectiles)
	_sync_cotton_bomb(context, shake_offset, bomb_windup, bombs, fragments, bomb_events, bomb_event_serial)
	_sync_deadly_hug(context, shake_offset, hug_rush, hug_ratio)
	_sync_heart_beam(context, shake_offset, heart_projectile, heart_trail, heart_motes)
	_active_skills.clear()
	for skill_id in SKILL_IDS:
		if bool(_channel_active.get(skill_id, false)):
			_active_skills.append(skill_id)
	visible = not _active_skills.is_empty()


func reset_host() -> void:
	visible = false
	_active_skills.clear()
	_hug_phase = "none"
	_hug_zone_envelope = 1.0
	_hug_paw_reach = 0.0
	_last_mote_count = 0
	_last_projectile_count = 0
	_last_heart_present = false
	_bomb_channel_hold_until = 0.0
	_bomb_vanish_cursor = 0
	_bomb_burst_cursor = 0
	for index in range(_cotton_pop.size()):
		_cotton_pop[index] = 1.0
	for index in range(_bomb_pop.size()):
		_bomb_pop[index] = 1.0
	for skill_id in SKILL_IDS:
		_channel_active[skill_id] = false
		_visible_piece_counts[skill_id] = 0
		var channel := _get_channel_node(skill_id)
		if channel != null:
			channel.visible = false
			channel.scale = Vector2.ONE
	if _hug_rush_group != null:
		_hug_rush_group.visible = false
		_hug_rush_group.scale = Vector2.ONE
	if _hug_zone_group != null:
		_hug_zone_group.visible = false
	for tween_value: Variant in _channel_tweens.values():
		if tween_value is Tween and (tween_value as Tween).is_valid():
			(tween_value as Tween).kill()
	_channel_tweens.clear()
	for tween in _event_tweens:
		if tween != null and tween.is_valid():
			tween.kill()
	_event_tweens.clear()
	for particles in _all_particles():
		particles.emitting = false
	for sprite in _all_sprites():
		sprite.visible = false


# GRT-062: 전투 종료/라운드 경계에서 BattleDetachedFxHostRegistry가 부른다.
# free_self=false는 활성 envelope·입자·트윈만 0으로 내리고 워밍된 노드는 보존한다.
func tear_down(free_self: bool = false) -> void:
	reset_host()
	if not free_self:
		return
	var parent := get_parent()
	if parent != null:
		parent.remove_child(self)
	queue_free()


func set_force_resource_fallback_for_tests(enabled: bool) -> void:
	_force_resource_fallback_for_tests = enabled
	if enabled:
		reset_host()


func is_modular_route_ready() -> bool:
	return (
		_assets_prewarmed
		and _built
		and PLUSH_SHADER is Shader
		and SPIRIT_SHADER is Shader
		and not _force_resource_fallback_for_tests
	)


func get_pipeline_status() -> Dictionary:
	var particle_amounts := {
		"cotton_throw": _sum_particle_amounts(_cotton_wisps, false),
		"cotton_bomb": (
			_sum_particle_amounts(_bomb_sparks, false)
			+ _sum_particle_amounts(_bomb_burst_particle_pool, false)
		),
		"deadly_hug": (
			(_hug_rush_wisps.amount if _hug_rush_wisps != null else 0)
			+ (_hug_zone_flames.amount if _hug_zone_flames != null else 0)
			+ (_hug_landing_particles.amount if _hug_landing_particles != null else 0)
		),
		"heart_beam": (
			(_heart_petals.amount if _heart_petals != null else 0)
			+ (_heart_impact_particles.amount if _heart_impact_particles != null else 0)
		),
	}
	var effective_total := 0
	for particles in _all_particles():
		effective_total += int(roundf(float(particles.amount) * particles.amount_ratio))
	return {
		"assets_prewarmed": _assets_prewarmed,
		"shader_ready": PLUSH_SHADER is Shader and SPIRIT_SHADER is Shader,
		"plush_shader_path": PLUSH_SHADER_PATH,
		"spirit_shader_path": SPIRIT_SHADER_PATH,
		"texture_piece_count": PounguiTextureCache.get_piece_count() + (1 if _spark_texture != null else 0),
		"texture_piece_roles": PounguiTextureCache.PIECE_ROLES.duplicate(),
		"texture_piece_source": TEXTURE_PIECE_SOURCE,
		"texture_baked_pixels": PounguiTextureCache.total_baked_pixels(),
		"children_built": _built,
		"active": not _active_skills.is_empty(),
		"visible": visible,
		"active_skills": _active_skills.duplicate(),
		"visible_piece_counts": _visible_piece_counts.duplicate(true),
		"particle_amounts": particle_amounts,
		"particle_amount_total": FULL_PARTICLE_BUDGET if _built else 0,
		"particle_amount_effective": effective_total,
		"particle_system_count": _all_particles().size(),
		"full_particle_budget": FULL_PARTICLE_BUDGET,
		"reduced_particle_budget": REDUCED_PARTICLE_BUDGET,
		"lod_reduced": _lod_reduced,
		"lod_reason": _lod_reason,
		"inside_tree": is_inside_tree(),
		"parent_name": str(get_parent().name) if get_parent() != null else "",
		"screen_origin": position,
		"render_scale": scale.x,
		"physics_interpolation_mode": physics_interpolation_mode,
		"playfield_clip_enabled": _clip != null and _clip.clip_contents,
		"playfield_clip_size": _clip.size if _clip != null else Vector2.ZERO,
		"screen_clip_enabled": _clip_enabled,
		"screen_clip_min_px": _clip_min_px,
		"screen_clip_max_px": _clip_max_px,
		"screen_clip_material_count": _all_clip_materials.size(),
		"hug_phase": _hug_phase,
		"hug_paw_reach": _hug_paw_reach,
		"bomb_event_serial": _last_bomb_event_serial,
		"event_counters": _event_counters.duplicate(true),
		"modular_route_ready": is_modular_route_ready(),
		"force_resource_fallback_for_tests": _force_resource_fallback_for_tests,
	}


# ---------------------------------------------------------------------------
# 빌드
# ---------------------------------------------------------------------------

func _build_children() -> void:
	if _built or not _assets_prewarmed:
		return
	while not _built:
		_build_children_step()


func _build_children_step() -> void:
	if _built or not _assets_prewarmed:
		return
	match _build_stage:
		0:
			_build_base()
		1:
			_build_cotton_throw()
		2:
			_build_cotton_bomb()
		3:
			_build_deadly_hug()
		_:
			_build_heart_beam()
			visible = false
			_built = true
	_build_stage += 1


func _build_base() -> void:
	name = HOST_NAME
	# 보스 FX 밴드(플라즈마 9 / 홍련 12~14 / 코만도 16)에 맞춘다. 배틀 셸은 CanvasLayer
	# 없는 단일 Node2D라 양수 z는 이미 즉시 드로우(보스·플레이어·공) 위다.
	z_index = 14
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_clip = PlayfieldClip.new()
	_clip.name = "PounguiPlayfieldClip"
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.position = Vector2.ZERO
	_clip.configure(true, GAME_SIZE)
	add_child(_clip)

	_particle_add_material = ScreenClipCanvasMaterial.build_material(true)
	_particle_mix_material = ScreenClipCanvasMaterial.build_material(false)
	_all_clip_materials.append(_particle_add_material)
	_all_clip_materials.append(_particle_mix_material)

	_cotton_channel = _new_channel("CottonThrowModularChannel")
	_bomb_channel = _new_channel("CottonBombModularChannel")
	_hug_channel = _new_channel("DeadlyHugModularChannel")
	_heart_channel = _new_channel("HeartBeamModularChannel")
	# 채널을 다 짓기 전에는 보이지 않는다.
	visible = false


func _build_cotton_throw() -> void:
	var plush := _new_plush_material("cotton_throw", "cotton")
	var spirit := _new_spirit_material("cotton_throw", "cotton_bloom")
	var flash := _new_spirit_material("cotton_throw_flash", "flash_cream")
	_cotton_bloom = _new_piece(_cotton_channel, "soft_glow", spirit, "CottonBloomGlow", -2)
	for index in range(COTTON_POOL_SIZE):
		_cotton_pop.append(1.0)
		_cotton_halos.append(_new_piece(_cotton_channel, "soft_glow", spirit, "CottonHalo%02d" % index, -1))
		# 잔상은 ADD 정령광으로 굽는다. 어두운 필드 위 반투명 MIX는 연기처럼 탁하게 읽힌다.
		var afterimages: Array[Sprite2D] = []
		for ghost_index in range(2):
			afterimages.append(_new_piece(
				_cotton_channel,
				"cotton_puff",
				spirit,
				"CottonAfterimage%02d_%d" % [index, ghost_index],
				0
			))
		_cotton_afterimages.append(afterimages)
		_cotton_puffs.append(_new_piece(_cotton_channel, "cotton_puff", plush, "CottonThrowPiece%02d" % index, 1))
		var wisps := _new_particles(
			_cotton_channel,
			"CottonThrowFiberParticles%02d" % index,
			COTTON_WISP_AMOUNT,
			PounguiTextureCache.get_texture("cotton_wisp"),
			_particle_add_material,
			_build_cotton_wisp_process_material()
		)
		wisps.lifetime = 0.55
		wisps.z_index = 2
		_cotton_wisps.append(wisps)
	_cotton_launch_flash = _new_piece(_cotton_channel, "soft_glow", flash, "CottonLaunchFlash", 3)


func _build_cotton_bomb() -> void:
	var plush := _new_plush_material("cotton_bomb", "bomb")
	var plush_fragment := _new_plush_material("cotton_bomb_fragment", "cotton")
	var spirit := _new_spirit_material("cotton_bomb", "knot_ember")
	var flash := _new_spirit_material("cotton_bomb_flash", "flash_gold")
	_bomb_windup_ring = _new_piece(_bomb_channel, "knot_ring", spirit, "CottonBombWindupRing", -2)
	for index in range(BOMB_POOL_SIZE):
		_bomb_pop.append(1.0)
		_bomb_glows.append(_new_piece(_bomb_channel, "soft_glow", spirit, "CottonBombGlow%02d" % index, -2))
		_bomb_rings.append(_new_piece(_bomb_channel, "knot_ring", spirit, "CottonBombKnotRing%02d" % index, -1))
		_bomb_cores.append(_new_piece(_bomb_channel, "bomb_core", plush, "CottonBombPiece%02d" % index, 0))
		var sparks := _new_particles(
			_bomb_channel,
			"CottonBombSparkParticles%02d" % index,
			BOMB_SPARK_AMOUNT,
			_spark_texture,
			_particle_add_material,
			_build_bomb_spark_process_material()
		)
		sparks.lifetime = 1.1
		sparks.z_index = 2
		_bomb_sparks.append(sparks)
	for index in range(FRAGMENT_POOL_SIZE):
		_bomb_fragments.append(_new_piece(_bomb_channel, "cotton_puff", plush_fragment, "CottonFragmentPiece%02d" % index, 1))
	_bomb_deploy_flash = _new_piece(_bomb_channel, "knot_ring", flash, "CottonBombDeployFlash", 3)
	for index in range(BOMB_POOL_SIZE):
		_bomb_vanish_flashes.append(_new_piece(_bomb_channel, "soft_glow", flash, "CottonBombVanishFlash%02d" % index, 3))
	for index in range(BOMB_POOL_SIZE):
		_bomb_burst_flashes.append(_new_piece(_bomb_channel, "knot_ring", flash, "CottonBombBurstFlash%02d" % index, 3))
		var burst := _new_particles(
			_bomb_channel,
			"CottonBombBurstParticles%02d" % index,
			BOMB_BURST_AMOUNT,
			_spark_texture,
			_particle_add_material,
			_build_burst_process_material(COLOR_GOLD)
		)
		burst.one_shot = true
		burst.explosiveness = 0.94
		burst.lifetime = 0.55
		burst.z_index = 4
		_bomb_burst_particle_pool.append(burst)


func _build_deadly_hug() -> void:
	var plush_rush := _new_plush_material("deadly_hug", "paw")
	var plush_zone := _new_plush_material("deadly_hug_zone_paw", "paw")
	var spirit_flame := _new_spirit_material("deadly_hug_flame", "ghost_flame")
	var spirit_zone_flame := _new_spirit_material("deadly_hug_zone_flame", "ghost_flame")
	var spirit_sigil := _new_spirit_material("deadly_hug_sigil", "knot_ember")
	var flash := _new_spirit_material("deadly_hug_flash", "flash_mint")
	_hug_rush_group = Node2D.new()
	_hug_rush_group.name = "DeadlyHugRushGroup"
	_hug_rush_group.visible = false
	_hug_channel.add_child(_hug_rush_group)
	_hug_rush_glow = _new_piece(_hug_rush_group, "soft_glow", spirit_flame, "DeadlyHugRushGlow", -3)
	for index in range(2):
		_hug_rush_flame_afterimages.append(
			_new_piece(_hug_rush_group, "ghost_flame", spirit_flame, "DeadlyHugRushFlameAfterimage%d" % index, -2)
		)
	_hug_rush_flame = _new_piece(_hug_rush_group, "ghost_flame", spirit_flame, "DeadlyHugRushFlame", -1)
	for index in range(2):
		_hug_rush_paws.append(_new_piece(_hug_rush_group, "plush_paw", plush_rush, "DeadlyHugRushPaw%d" % index, 0))
	_hug_rush_wisps = _new_particles(
		_hug_rush_group,
		"DeadlyHugRushSoulParticles",
		HUG_RUSH_WISP_AMOUNT,
		PounguiTextureCache.get_texture("cotton_wisp"),
		_particle_add_material,
		_build_hug_wisp_process_material(false)
	)
	_hug_rush_wisps.lifetime = 0.9
	_hug_rush_wisps.z_index = 1

	_hug_zone_group = Node2D.new()
	_hug_zone_group.name = "DeadlyHugZoneGroup"
	_hug_zone_group.visible = false
	_hug_channel.add_child(_hug_zone_group)
	_hug_zone_floor_glow = _new_piece(_hug_zone_group, "soft_glow", spirit_sigil, "DeadlyHugFloorGlow", -3)
	_hug_zone_sigil = _new_piece(_hug_zone_group, "floor_sigil", spirit_sigil, "DeadlyHugFloorSigil", -2)
	for index in range(2):
		_hug_zone_paw_flames.append(
			_new_piece(_hug_zone_group, "ghost_flame", spirit_zone_flame, "DeadlyHugZonePawFlame%d" % index, -1)
		)
	for index in range(2):
		_hug_zone_paws.append(_new_piece(_hug_zone_group, "plush_paw", plush_zone, "DeadlyHugArmPiece%02d" % index, 0))
	_hug_zone_flames = _new_particles(
		_hug_zone_group,
		"DeadlyHugZoneFlameParticles",
		HUG_ZONE_FLAME_AMOUNT,
		PounguiTextureCache.get_texture("ghost_flame"),
		_particle_add_material,
		_build_hug_wisp_process_material(true)
	)
	_hug_zone_flames.lifetime = 1.3
	_hug_zone_flames.z_index = 1
	_hug_landing_flash = _new_piece(_hug_zone_group, "knot_ring", flash, "DeadlyHugLandingFlash", 3)
	_hug_landing_particles = _new_particles(
		_hug_zone_group,
		"DeadlyHugLandingParticles",
		HUG_LANDING_AMOUNT,
		_spark_texture,
		_particle_add_material,
		_build_burst_process_material(COLOR_MINT)
	)
	_hug_landing_particles.one_shot = true
	_hug_landing_particles.explosiveness = 0.94
	_hug_landing_particles.lifetime = 0.6
	_hug_landing_particles.z_index = 4


func _build_heart_beam() -> void:
	var spirit := _new_spirit_material("heart_beam", "heart_light")
	var spirit_trail := _new_spirit_material("heart_beam_trail", "heart_light")
	var flash := _new_spirit_material("heart_beam_flash", "flash_rose")
	_heart_halo = _new_piece(_heart_channel, "soft_glow", spirit, "HeartBeamHalo", -2)
	for index in range(HEART_TRAIL_POOL_SIZE):
		_heart_trail.append(_new_piece(_heart_channel, "heart_core", spirit_trail, "HeartTrailPiece%02d" % index, -1))
	_heart_core = _new_piece(_heart_channel, "heart_core", spirit, "HeartBeamCorePiece", 0)
	for index in range(HEART_MOTE_POOL_SIZE):
		_heart_motes.append(_new_piece(_heart_channel, "petal", spirit_trail, "HeartMotePiece%02d" % index, 1))
	_heart_petals = _new_particles(
		_heart_channel,
		"HeartBeamPetalParticles",
		HEART_PETAL_AMOUNT,
		PounguiTextureCache.get_texture("petal"),
		_particle_add_material,
		_build_petal_process_material()
	)
	_heart_petals.lifetime = 1.2
	_heart_petals.z_index = 2
	_heart_muzzle_flash = _new_piece(_heart_channel, "soft_glow", flash, "HeartMuzzleFlash", 3)
	_heart_impact_flash = _new_piece(_heart_channel, "knot_ring", flash, "HeartImpactFlash", 3)
	_heart_impact_particles = _new_particles(
		_heart_channel,
		"HeartImpactBurstParticles",
		HEART_IMPACT_AMOUNT,
		_spark_texture,
		_particle_add_material,
		_build_burst_process_material(COLOR_ROSE)
	)
	_heart_impact_particles.one_shot = true
	_heart_impact_particles.explosiveness = 0.92
	_heart_impact_particles.lifetime = 0.5
	_heart_impact_particles.z_index = 4


# ---------------------------------------------------------------------------
# 프레임 동기: LOD / 클립
# ---------------------------------------------------------------------------

func _sync_lod(context: Dictionary) -> void:
	var reduced := bool(context.get("pillar_hud_static_lod", false))
	_lod_reason = "static_hud" if reduced else "normal"
	if not reduced and BattleRenderQuality.is_fps_cap_lod_active():
		reduced = true
		_lod_reason = "fps_cap"
	elif not reduced and BattleRenderQuality.is_high_refresh_lod_active():
		reduced = true
		_lod_reason = "high_refresh"
	var detail_scale := 0.48 if reduced else 1.0
	var ratio := LOD_REDUCED_AMOUNT_RATIO if reduced else 1.0
	if reduced != _lod_reduced:
		for material in _plush_materials.values():
			(material as ShaderMaterial).set_shader_parameter("detail_scale", detail_scale)
		for material in _spirit_materials.values():
			(material as ShaderMaterial).set_shader_parameter("detail_scale", detail_scale)
	for particles in _all_particles():
		if not is_equal_approx(particles.amount_ratio, ratio):
			particles.amount_ratio = ratio
	_lod_reduced = reduced


func _sync_screen_clip(game_offset: Vector2, render_scale: float, field_size: Vector2 = GAME_SIZE) -> void:
	var enabled := is_inside_tree()
	var to_framebuffer := _canvas_to_framebuffer_transform()
	var clip_min := to_framebuffer * game_offset
	var clip_max := to_framebuffer * (game_offset + field_size * render_scale)
	var fb_scale := to_framebuffer.get_scale()
	var feather := CLIP_FEATHER_PX * maxf(0.01, (fb_scale.x + fb_scale.y) * 0.5)
	if (
		enabled == _clip_enabled
		and clip_min.is_equal_approx(_clip_min_px)
		and clip_max.is_equal_approx(_clip_max_px)
		and is_equal_approx(feather, _clip_feather_px)
	):
		return
	_clip_enabled = enabled
	_clip_min_px = clip_min
	_clip_max_px = clip_max
	_clip_feather_px = feather
	for material in _all_clip_materials:
		ScreenClipCanvasMaterial.apply_clip(material, enabled, clip_min, clip_max, feather)


# 캔버스(호스트 position / game_offset 공간) → 프레임버퍼 px (GRT-046).
func _canvas_to_framebuffer_transform() -> Transform2D:
	if not is_inside_tree():
		return Transform2D.IDENTITY
	var viewport := get_viewport()
	if viewport == null:
		return Transform2D.IDENTITY
	var xform: Transform2D = viewport.get_final_transform() * get_canvas_transform()
	var xform_scale := xform.get_scale()
	if xform_scale.x <= 0.0001 or xform_scale.y <= 0.0001:
		return Transform2D.IDENTITY
	return xform


# ---------------------------------------------------------------------------
# 면운산화 (cotton_throw)
# ---------------------------------------------------------------------------

func _sync_cotton_throw(
	context: Dictionary,
	shake_offset: Vector2,
	windup: float,
	projectiles: Array
) -> void:
	if not bool(_channel_active["cotton_throw"]):
		_cotton_bloom.visible = false
		_hide_pool(_cotton_puffs)
		_hide_pool(_cotton_halos)
		for ghosts in _cotton_afterimages:
			_hide_pool(ghosts)
		for wisps in _cotton_wisps:
			wisps.emitting = false
		_last_projectile_count = 0
		_visible_piece_counts["cotton_throw"] = 0
		return
	var anchor := _boss_bottom_center(context) + shake_offset
	_cotton_channel.position = anchor
	# 화이트아웃(피격) 동안은 흰 화면 위에 실체/빛을 더 얹지 않는다(GRT-047 따름).
	var whiteout_gate := 1.0 - clampf(float(context.get("stage3_teddy_blackout_ratio", 0.0)), 0.0, 1.0)
	var plush := _plush_materials["cotton_throw"] as ShaderMaterial
	var spirit := _spirit_materials["cotton_throw"] as ShaderMaterial
	var flash := _spirit_materials["cotton_throw_flash"] as ShaderMaterial
	plush.set_shader_parameter("effect_phase", _clock)
	plush.set_shader_parameter("energy", 0.6 + 0.4 * (1.0 - windup))
	plush.set_shader_parameter("envelope", whiteout_gate)
	spirit.set_shader_parameter("elapsed", _clock)
	spirit.set_shader_parameter("envelope", whiteout_gate)
	flash.set_shader_parameter("elapsed", _clock)
	flash.set_shader_parameter("envelope", whiteout_gate)
	var visible_count := 0
	if projectiles.is_empty():
		# 준비: 솜뭉치 4개가 보스 발치로 모여들며 크림-분홍 빛이 피어난다.
		var charge := 1.0 - windup
		spirit.set_shader_parameter("intensity", 0.7 + charge * 0.9)
		_place(_cotton_bloom, Vector2(0.0, -6.0), 46.0 + charge * 96.0, 0.0, 0.35 + charge * 0.55)
		visible_count += 1
		for index in range(mini(4, COTTON_POOL_SIZE)):
			var angle := charge * TAU * 1.5 + float(index) * PI * 0.5
			var radius := 12.0 + windup * 34.0
			var puff := _cotton_puffs[index]
			_place(puff, Vector2.from_angle(angle) * radius, 26.0 + charge * 12.0, angle * 0.5, 1.0)
			_place(_cotton_halos[index], puff.position, 40.0 + charge * 20.0, 0.0, 0.28)
			visible_count += 2
		_hide_pool_tail(_cotton_puffs, 4)
		_hide_pool_tail(_cotton_halos, 4)
		for ghosts in _cotton_afterimages:
			_hide_pool(ghosts)
		for index in range(_cotton_wisps.size()):
			var wisps := _cotton_wisps[index]
			wisps.position = Vector2.ZERO
			wisps.emitting = index == 0
	else:
		_cotton_bloom.visible = false
		spirit.set_shader_parameter("intensity", 1.1)
		var shown := mini(projectiles.size(), COTTON_POOL_SIZE)
		if _last_projectile_count == 0:
			# 발사 순간: 크림 섬광이 터지고 솜뭉치가 튀어나오듯 팝한다.
			_fire_burst(_cotton_launch_flash, null, Vector2(0.0, -4.0), "cotton_launch", 60.0, 150.0, 0.24)
			for index in range(shown):
				_start_pop(_cotton_pop, index, 0.03 * float(index))
		for index in range(shown):
			var value: Variant = projectiles[index]
			if not (value is Dictionary):
				_cotton_puffs[index].visible = false
				_cotton_halos[index].visible = false
				_hide_pool(_cotton_afterimages[index])
				_cotton_wisps[index].emitting = false
				continue
			var projectile := value as Dictionary
			var size := maxf(4.0, float(projectile.get("size", 22.0)))
			var local := _as_vector2(projectile.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor
			var vel := _as_vector2(projectile.get("vel", Vector2.ZERO), Vector2.ZERO)
			var wobble := float(projectile.get("wobble", 0.0))
			var heading := vel.angle() if vel.length_squared() > 0.001 else PI * 0.5
			var pop := _cotton_pop[index]
			var puff := _cotton_puffs[index]
			_place(puff, local, size * 2.3 * pop, wobble * 0.22, 1.0)
			puff.scale = puff.scale * Vector2(1.0 + 0.10 * sin(wobble * 2.0), 1.0 - 0.06 * sin(wobble * 2.0))
			_place(_cotton_halos[index], local, size * 4.2 * pop, 0.0, 0.58 + 0.12 * sin(wobble * 3.0))
			visible_count += 2
			var ghosts: Array = _cotton_afterimages[index]
			var back := Vector2.from_angle(heading)
			for ghost_index in range(ghosts.size()):
				var ghost := ghosts[ghost_index] as Sprite2D
				if _lod_reduced:
					ghost.visible = false
					continue
				var lag := float(ghost_index + 1)
				_place(
					ghost,
					local - back * size * 0.95 * lag,
					size * (2.3 - 0.45 * lag) * pop,
					wobble * 0.22 - 0.25 * lag,
					0.36 - 0.16 * lag
				)
				visible_count += 1
			var wisps := _cotton_wisps[index]
			wisps.position = local
			var process_material := wisps.process_material as ParticleProcessMaterial
			if process_material != null:
				process_material.direction = Vector3(-back.x, -back.y, 0.0)
			wisps.emitting = whiteout_gate > 0.2
		_hide_pool_tail(_cotton_puffs, shown)
		_hide_pool_tail(_cotton_halos, shown)
		for index in range(shown, COTTON_POOL_SIZE):
			_hide_pool(_cotton_afterimages[index])
			_cotton_wisps[index].emitting = false
	_last_projectile_count = projectiles.size()
	_visible_piece_counts["cotton_throw"] = visible_count


# ---------------------------------------------------------------------------
# 면화폭뢰 (cotton_bomb)
# ---------------------------------------------------------------------------

func _sync_cotton_bomb(
	context: Dictionary,
	shake_offset: Vector2,
	windup: float,
	bombs: Array,
	fragments: Array,
	events: Array,
	event_serial: int
) -> void:
	if not bool(_channel_active["cotton_bomb"]):
		_bomb_windup_ring.visible = false
		_hide_pool(_bomb_cores)
		_hide_pool(_bomb_rings)
		_hide_pool(_bomb_glows)
		_hide_pool(_bomb_fragments)
		for sparks in _bomb_sparks:
			sparks.emitting = false
		_visible_piece_counts["cotton_bomb"] = 0
		return
	var anchor := _boss_bottom_center(context) + shake_offset
	_bomb_channel.position = anchor
	var plush := _plush_materials["cotton_bomb"] as ShaderMaterial
	var plush_fragment := _plush_materials["cotton_bomb_fragment"] as ShaderMaterial
	var spirit := _spirit_materials["cotton_bomb"] as ShaderMaterial
	var flash := _spirit_materials["cotton_bomb_flash"] as ShaderMaterial
	plush.set_shader_parameter("effect_phase", _clock)
	plush.set_shader_parameter("energy", 0.7 + 0.3 * (1.0 - windup))
	plush.set_shader_parameter("envelope", 1.0)
	plush_fragment.set_shader_parameter("effect_phase", _clock)
	plush_fragment.set_shader_parameter("energy", 1.0)
	plush_fragment.set_shader_parameter("envelope", 1.0)
	spirit.set_shader_parameter("elapsed", _clock)
	spirit.set_shader_parameter("envelope", 1.0)
	flash.set_shader_parameter("elapsed", _clock)
	var visible_count := 0
	var shown := 0
	if bombs.is_empty() and windup > 0.0:
		# 준비: 진홍 매듭 고리가 펼쳐지고 솜폭뢰 다섯이 바깥으로 소용돌이친다.
		var charge := 1.0 - windup
		spirit.set_shader_parameter("intensity", 0.8 + charge * 0.8)
		_place(_bomb_windup_ring, Vector2.ZERO, 44.0 + charge * 124.0, charge * 2.4, 0.25 + windup * 0.7)
		visible_count += 1
		for index in range(BOMB_POOL_SIZE):
			var angle := charge * TAU * 1.2 + float(index) * TAU / float(BOMB_POOL_SIZE)
			var radius := 16.0 + charge * 46.0
			var local := Vector2.from_angle(angle) * radius
			_place(_bomb_cores[index], local, 20.0 + charge * 18.0, angle * 0.6, 1.0)
			_place(_bomb_glows[index], local, 36.0 + charge * 24.0, 0.0, 0.30)
			_bomb_rings[index].visible = false
			visible_count += 2
			var sparks := _bomb_sparks[index]
			sparks.position = Vector2.ZERO
			sparks.scale = Vector2.ONE
			sparks.emitting = index == 0
	else:
		_bomb_windup_ring.visible = false
		spirit.set_shader_parameter("intensity", 1.0)
		shown = mini(bombs.size(), BOMB_POOL_SIZE)
		for index in range(shown):
			var value: Variant = bombs[index]
			if not (value is Dictionary):
				_bomb_cores[index].visible = false
				_bomb_rings[index].visible = false
				_bomb_glows[index].visible = false
				_bomb_sparks[index].emitting = false
				continue
			var bomb := value as Dictionary
			var size := maxf(5.0, float(bomb.get("size", 24.0)))
			var bomb_pos := _as_vector2(bomb.get("pos", Vector2.ZERO), Vector2.ZERO)
			var local := bomb_pos + shake_offset - anchor
			var pulse := float(bomb.get("pulse", 0.0))
			var wobble := float(bomb.get("wobble", 0.0))
			var remaining := float(bomb.get("remaining", 8.0))
			var warning := remaining < BOMB_WARNING_REMAINING_SEC
			# 비대칭 심장박동: 확 커지고 천천히 가라앉는다. 마지막 1.5초는 두 배 빠르게, 금빛으로.
			var beat := maxf(0.0, sin(pulse * (6.0 if warning else 3.0)))
			# 마지막 0.4초는 알파가 아니라 크기로 사라진다(반투명 MIX 실체는 검은 필드에서 탁해진다).
			var body_fade := clampf(remaining / 0.4, 0.35, 1.0)
			var pop := _bomb_pop[index] * body_fade
			_place(_bomb_cores[index], local, size * 2.3 * (1.0 + 0.10 * beat) * pop, sin(wobble) * 0.12, 1.0)
			_place(_bomb_rings[index], local, (size * 3.2 + beat * 6.0) * pop, pulse * 0.35, (0.34 + 0.30 * beat) * body_fade)
			_place(_bomb_glows[index], local, size * 5.2 * (1.0 + 0.18 * beat) * pop, 0.0, (0.48 + 0.34 * beat) * body_fade)
			if warning:
				_bomb_glows[index].modulate = Color(COLOR_WARNING_GOLD, _bomb_glows[index].modulate.a)
			visible_count += 3
			var sparks := _bomb_sparks[index]
			sparks.position = local
			sparks.scale = Vector2.ONE * (size / 24.0)
			sparks.emitting = true
		_hide_pool_tail(_bomb_cores, shown)
		_hide_pool_tail(_bomb_rings, shown)
		_hide_pool_tail(_bomb_glows, shown)
		for index in range(shown, BOMB_POOL_SIZE):
			_bomb_sparks[index].emitting = false
	var fragment_count := 0
	for index in range(mini(fragments.size(), FRAGMENT_POOL_SIZE)):
		var value: Variant = fragments[index]
		if not (value is Dictionary):
			continue
		var fragment := value as Dictionary
		var size := maxf(3.0, float(fragment.get("size", 10.0)))
		var fragment_pos := _as_vector2(fragment.get("pos", Vector2.ZERO), Vector2.ZERO)
		var sprite := _bomb_fragments[index]
		_place(sprite, fragment_pos + shake_offset - anchor, size * 2.1, float(fragment.get("wobble", 0.0)), 1.0)
		sprite.modulate = COLOR_FRAGMENT_ROSE
		fragment_count += 1
	_hide_pool_tail(_bomb_fragments, fragment_count)
	_consume_bomb_events(
		events,
		event_serial,
		anchor,
		shake_offset,
		shown,
		bombs.is_empty() and fragments.is_empty()
	)
	_visible_piece_counts["cotton_bomb"] = visible_count + fragment_count


# 상태가 내보낸 폭뢰 이벤트(deploy/explode/vanish)를 serial 증분으로만 소비한다.
# 파편 개수·렌더 풀·지뢰 위치 대조에 결합하지 않으므로 같은 틱의 다중 소실이나
# 프레임 건너뜀에도 이벤트를 잃거나 겹쳐 쏘지 않는다.
func _consume_bomb_events(
	events: Array,
	event_serial: int,
	anchor: Vector2,
	shake_offset: Vector2,
	shown: int,
	hold_needed: bool
) -> void:
	if event_serial < _last_bomb_event_serial:
		_last_bomb_event_serial = 0
	var fired := false
	for value in events:
		if not (value is Dictionary):
			continue
		var event := value as Dictionary
		var serial := int(event.get("serial", 0))
		if serial <= _last_bomb_event_serial:
			continue
		var local := _as_vector2(event.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor
		match str(event.get("kind", "")):
			"deploy":
				# 배치 순간: 보스 발치의 금빛 섬광 + 지뢰마다 살짝 늦게 튀어나오는 팝.
				_fire_burst(_bomb_deploy_flash, null, Vector2.ZERO, "bomb_deploy", 60.0, 180.0, 0.30)
				for index in range(shown):
					_start_pop(_bomb_pop, index, 0.045 * float(index))
			"explode":
				var burst_index := _bomb_burst_cursor % _bomb_burst_flashes.size()
				_bomb_burst_cursor += 1
				_fire_burst(
					_bomb_burst_flashes[burst_index],
					_bomb_burst_particle_pool[burst_index],
					local,
					"bomb_burst",
					34.0,
					150.0,
					0.36
				)
			"vanish":
				var flash := _bomb_vanish_flashes[_bomb_vanish_cursor % _bomb_vanish_flashes.size()]
				_bomb_vanish_cursor += 1
				_fire_burst(flash, null, local, "bomb_vanish", 50.0, 116.0, 0.20)
		_last_bomb_event_serial = serial
		fired = true
	_last_bomb_event_serial = maxi(_last_bomb_event_serial, event_serial)
	# 지뢰·파편이 하나도 남지 않은 이벤트(마지막 소실/폭발)만 채널을 붙잡는다. 배치처럼
	# 실체가 남는 이벤트는 채널이 어차피 살아 있으므로 다른 스킬 채널 판정을 오염시키지 않는다.
	if fired and hold_needed:
		_bomb_channel_hold_until = _clock + BOMB_EVENT_HOLD_SEC


# ---------------------------------------------------------------------------
# 사혼포옹 (deadly_hug)
# ---------------------------------------------------------------------------

func _sync_deadly_hug(
	context: Dictionary,
	shake_offset: Vector2,
	rush_active: bool,
	ratio: float
) -> void:
	if not bool(_channel_active["deadly_hug"]):
		_hug_rush_group.visible = false
		_hug_zone_group.visible = false
		_hug_rush_wisps.emitting = false
		_hug_zone_flames.emitting = false
		_hug_phase = "none"
		_hug_paw_reach = 0.0
		_visible_piece_counts["deadly_hug"] = 0
		return
	var plush_rush := _plush_materials["deadly_hug"] as ShaderMaterial
	var plush_zone := _plush_materials["deadly_hug_zone_paw"] as ShaderMaterial
	var spirit_flame := _spirit_materials["deadly_hug_flame"] as ShaderMaterial
	var spirit_zone_flame := _spirit_materials["deadly_hug_zone_flame"] as ShaderMaterial
	var spirit_sigil := _spirit_materials["deadly_hug_sigil"] as ShaderMaterial
	var flash := _spirit_materials["deadly_hug_flash"] as ShaderMaterial
	for material in [plush_rush, plush_zone]:
		material.set_shader_parameter("effect_phase", _clock)
	for material in [spirit_flame, spirit_zone_flame, spirit_sigil, flash]:
		material.set_shader_parameter("elapsed", _clock)
	_hug_channel.position = Vector2.ZERO
	var visible_count := 0
	var zone_envelope := 0.0
	if rush_active:
		# 돌진: 귀신 곰 실루엣이 민트 귀화를 휘날리며 내려온다. 도착지 바닥은 미리 밝혀 둔다.
		if _hug_phase != "rush":
			_hug_phase = "rush"
			_hug_paw_reach = 1.0
		_hug_rush_group.visible = true
		var rush_y := float(context.get("stage3_teddy_hug_rush_y", 0.0))
		var progress := clampf((rush_y - HUG_RUSH_START_Y) / (HUG_RUSH_END_Y - HUG_RUSH_START_Y), 0.0, 1.0)
		_hug_rush_group.position = Vector2(Geometry.width(context) * 0.5, rush_y) + shake_offset
		plush_rush.set_shader_parameter("energy", 1.0)
		plush_rush.set_shader_parameter("envelope", 1.0)
		spirit_flame.set_shader_parameter("intensity", 0.72)
		spirit_flame.set_shader_parameter("envelope", 1.0)
		var flutter := sin(_clock * 11.0) * 0.06
		_place(_hug_rush_glow, Vector2(0.0, -24.0), 150.0, 0.0, 0.16)
		_place_rect(_hug_rush_flame, Vector2(0.0, -62.0), Vector2(124.0, 184.0), flutter, 0.68)
		for index in range(_hug_rush_flame_afterimages.size()):
			var ghost := _hug_rush_flame_afterimages[index]
			if _lod_reduced:
				ghost.visible = false
				continue
			var lag := float(index + 1)
			_place_rect(
				ghost,
				Vector2(0.0, -62.0 - 44.0 * lag),
				Vector2(124.0 - 20.0 * lag, 184.0 - 22.0 * lag),
				-flutter * lag,
				0.26 - 0.11 * lag
			)
			visible_count += 1
		for index in range(_hug_rush_paws.size()):
			var side := -1.0 if index == 0 else 1.0
			var paw := _hug_rush_paws[index]
			_place(paw, Vector2(side * 56.0, 6.0), 96.0, PI - side * 0.36, 1.0)
			paw.scale = paw.scale * Vector2(1.0, 1.12)
			paw.flip_h = index == 1
			visible_count += 1
		visible_count += 2
		_hug_rush_wisps.position = Vector2(0.0, 8.0)
		_hug_rush_wisps.emitting = true
		zone_envelope = 0.12 + 0.45 * progress
		_hug_zone_flames.emitting = false
	else:
		# 영역: 바닥 인장 + 양쪽 봉제 발 + 솟아오르는 귀화. 활주불가 영역을 빛으로 알린다.
		if _hug_phase != "zone":
			var landed := _hug_phase == "rush"
			_hug_phase = "zone"
			_begin_zone_envelope()
			if landed:
				_fire_burst(_hug_landing_flash, _hug_landing_particles, Vector2(0.0, -10.0), "hug_landing", 80.0, 300.0, 0.34)
				_begin_paw_snap()
			else:
				_hug_paw_reach = 0.0
		_hug_rush_group.visible = false
		_hug_rush_wisps.emitting = false
		var fade_in := clampf((1.0 - ratio) / 0.08, 0.0, 1.0)
		var fade_out := clampf(ratio / 0.10, 0.0, 1.0)
		zone_envelope = fade_in * fade_out * _hug_zone_envelope
		_hug_zone_flames.position = Vector2(0.0, 68.0)
		_hug_zone_flames.emitting = zone_envelope > 0.05
	_hug_zone_group.visible = true
	_hug_zone_group.position = Geometry.hug_zone(Geometry.width(context)).get_center() + shake_offset
	# 봉제 발(MIX 실체)은 알파로 흐리지 않는다. 영역 단계에서만, 크기로 나타나고 사라진다.
	var paw_scale := clampf(zone_envelope, 0.0, 1.0) if _hug_phase == "zone" else 0.0
	plush_zone.set_shader_parameter("energy", 0.8 + 0.2 * zone_envelope)
	plush_zone.set_shader_parameter("envelope", 1.0)
	spirit_zone_flame.set_shader_parameter("intensity", 1.0)
	spirit_zone_flame.set_shader_parameter("envelope", zone_envelope)
	spirit_sigil.set_shader_parameter("intensity", 0.9 + 0.25 * sin(_clock * 2.2))
	spirit_sigil.set_shader_parameter("envelope", zone_envelope)
	# GRT-056: 바닥 인장은 쿼드를 돌리지 않고(회전 AABB가 바닥선 750을 뚫는다) UV만 돌린다.
	spirit_sigil.set_shader_parameter("uv_rotation", _clock * 0.35)
	_place_rect(_hug_zone_floor_glow, Vector2(0.0, 4.0), Vector2(Geometry.authored_x(380.0, Geometry.width(context)), 140.0), 0.0, 0.34)
	_place_rect(_hug_zone_sigil, Vector2(0.0, 6.0), Vector2(Geometry.hug_zone(Geometry.width(context)).size.x - 12.0, 132.0), 0.0, 0.9)
	visible_count += 2
	var squeeze := 0.5 + 0.5 * sin(_clock * 1.7)
	var breath := 1.0 + 0.05 * sin(_clock * 2.2)
	for index in range(2):
		var side := -1.0 if index == 0 else 1.0
		var hugging_x := Geometry.hug_zone(Geometry.width(context)).size.x * 0.5 - 20.0 - 18.0 * squeeze
		var paw_x := lerpf(hugging_x, Geometry.authored_x(HUG_PAW_PARKED_X, Geometry.width(context)), _hug_paw_reach)
		# 96px 발을 ±0.55rad 돌린 AABB 반높이 ≈ 65px → 중심 673이면 바닥 750 안쪽이다.
		var paw_pos := Vector2(side * paw_x, -2.0)
		var paw := _hug_zone_paws[index]
		_place(paw, paw_pos, 96.0 * breath * paw_scale, side * lerpf(0.55, 0.30, _hug_paw_reach), 1.0)
		paw.flip_h = index == 1
		paw.visible = paw_scale > 0.02
		var flame := _hug_zone_paw_flames[index]
		_place_rect(
			flame,
			paw_pos + Vector2(side * 6.0, -44.0),
			Vector2(92.0, 136.0),
			side * 0.12 + sin(_clock * 9.0 + float(index)) * 0.05,
			0.9
		)
		visible_count += 2
	_visible_piece_counts["deadly_hug"] = visible_count


# ---------------------------------------------------------------------------
# 심광충파 (heart_beam)
# ---------------------------------------------------------------------------

func _sync_heart_beam(
	context: Dictionary,
	shake_offset: Vector2,
	projectile: Dictionary,
	trail: Array,
	motes: Array
) -> void:
	if not bool(_channel_active["heart_beam"]):
		_heart_halo.visible = false
		_heart_core.visible = false
		_hide_pool(_heart_trail)
		_hide_pool(_heart_motes)
		_heart_petals.emitting = false
		_last_mote_count = 0
		_last_heart_present = false
		_visible_piece_counts["heart_beam"] = 0
		return
	var anchor := _boss_bottom_center(context) + shake_offset
	if not projectile.is_empty():
		anchor = _as_vector2(projectile.get("pos", anchor), anchor) + shake_offset
	elif not motes.is_empty():
		anchor = _centroid(motes) + shake_offset
	_heart_channel.position = anchor
	var spirit := _spirit_materials["heart_beam"] as ShaderMaterial
	var spirit_trail := _spirit_materials["heart_beam_trail"] as ShaderMaterial
	var flash := _spirit_materials["heart_beam_flash"] as ShaderMaterial
	spirit.set_shader_parameter("elapsed", _clock)
	spirit.set_shader_parameter("envelope", 1.0)
	spirit.set_shader_parameter("intensity", 1.25)
	spirit_trail.set_shader_parameter("elapsed", _clock)
	spirit_trail.set_shader_parameter("envelope", 1.0)
	spirit_trail.set_shader_parameter("intensity", 1.0)
	flash.set_shader_parameter("elapsed", _clock)
	var visible_count := 0
	var heart_present := not projectile.is_empty()
	if heart_present:
		if not _last_heart_present:
			_fire_burst(_heart_muzzle_flash, null, Vector2.ZERO, "heart_launch", 40.0, 110.0, 0.20)
		var size := maxf(5.0, float(projectile.get("size", 12.0)))
		var vel := _as_vector2(projectile.get("vel", Vector2.ZERO), Vector2.ZERO)
		var beat := 1.0 + 0.12 * sin(_clock * 9.0)
		var tilt := clampf(vel.x * 0.04, -0.3, 0.3)
		_place(_heart_halo, Vector2.ZERO, size * 9.0, 0.0, 0.45 + 0.10 * sin(_clock * 7.0))
		_place(_heart_core, Vector2.ZERO, size * 3.6 * beat, tilt, 1.0)
		visible_count += 2
		_heart_petals.position = Vector2.ZERO
		_heart_petals.emitting = true
	else:
		_heart_halo.visible = false
		_heart_core.visible = false
		_heart_petals.emitting = false
	_last_heart_present = heart_present
	# 꼬리는 배열 끝(최신, life≈1)부터 바인딩해 가장 밝은 머리가 잘리지 않게 한다.
	var trail_count := 0
	var trail_size := trail.size()
	for offset in range(mini(trail_size, HEART_TRAIL_POOL_SIZE)):
		var value: Variant = trail[trail_size - 1 - offset]
		if not (value is Dictionary):
			continue
		var entry := value as Dictionary
		var life := clampf(float(entry.get("life", 0.0)), 0.0, 1.0)
		var sprite := _heart_trail[trail_count]
		_place(
			sprite,
			_as_vector2(entry.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor,
			8.0 + life * 18.0,
			_clock * 2.0 + float(offset) * 0.7,
			life * 0.7
		)
		sprite.modulate = Color(1.0, 0.35 + 0.45 * life, 0.55 + 0.35 * life, life * 0.7)
		trail_count += 1
	_hide_pool_tail(_heart_trail, trail_count)
	var mote_count := 0
	for index in range(mini(motes.size(), HEART_MOTE_POOL_SIZE)):
		var value: Variant = motes[index]
		if not (value is Dictionary):
			continue
		var entry := value as Dictionary
		var life := clampf(float(entry.get("life", 0.0)), 0.0, 1.0)
		var size := maxf(2.0, float(entry.get("size", 4.0)))
		var sprite := _heart_motes[index]
		_place(
			sprite,
			_as_vector2(entry.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset - anchor,
			size * 2.8,
			float(index) * 1.3 + (1.0 - life) * 2.4,
			life
		)
		mote_count += 1
	_hide_pool_tail(_heart_motes, mote_count)
	if motes.size() > 0 and _last_mote_count == 0:
		_fire_burst(
			_heart_impact_flash,
			_heart_impact_particles,
			_centroid(motes) + shake_offset - anchor,
			"heart_impact",
			34.0,
			132.0,
			0.36
		)
	_last_mote_count = motes.size()
	_visible_piece_counts["heart_beam"] = visible_count + trail_count + mote_count


# ---------------------------------------------------------------------------
# 채널 활성/트윈
# ---------------------------------------------------------------------------

func _set_channel_active(skill_id: String, channel: Node2D, next_active: bool) -> void:
	var was_active := bool(_channel_active.get(skill_id, false))
	_channel_active[skill_id] = next_active
	channel.visible = next_active
	if next_active and not was_active:
		_begin_channel_tween(skill_id, _get_channel_pop_node(skill_id))
	elif not next_active:
		var pop_node := _get_channel_pop_node(skill_id)
		if pop_node != null:
			pop_node.scale = Vector2.ONE


func _begin_channel_tween(skill_id: String, channel: Node2D) -> void:
	if channel == null:
		return
	var prior_value: Variant = _channel_tweens.get(skill_id)
	if prior_value is Tween and (prior_value as Tween).is_valid():
		(prior_value as Tween).kill()
	channel.scale = Vector2.ONE * 0.76
	if not is_inside_tree():
		channel.scale = Vector2.ONE
		return
	var tween := create_tween()
	tween.tween_property(channel, "scale", Vector2.ONE * 1.08, 0.16).set_trans(
		Tween.TRANS_BACK
	).set_ease(Tween.EASE_OUT)
	tween.tween_property(channel, "scale", Vector2.ONE, 0.10).set_trans(
		Tween.TRANS_QUAD
	).set_ease(Tween.EASE_IN_OUT)
	_channel_tweens[skill_id] = tween


func _begin_zone_envelope() -> void:
	_event_counters["hug_zone_enter"] = int(_event_counters["hug_zone_enter"]) + 1
	_hug_zone_envelope = 1.0
	if not is_inside_tree():
		return
	_hug_zone_envelope = 0.0
	var tween := create_tween()
	tween.tween_method(_set_hug_zone_envelope, 0.0, 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_track_event_tween(tween)


func _set_hug_zone_envelope(value: float) -> void:
	_hug_zone_envelope = clampf(value, 0.0, 1.0)


# 착지: 넓게 벌려 두었던 발이 안으로 확 조여든다.
func _begin_paw_snap() -> void:
	_hug_paw_reach = 1.0
	if not is_inside_tree():
		_hug_paw_reach = 0.0
		return
	var tween := create_tween()
	tween.tween_method(_set_hug_paw_reach, 1.0, 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_track_event_tween(tween)


func _set_hug_paw_reach(value: float) -> void:
	_hug_paw_reach = clampf(value, -0.2, 1.0)


# 스폰 팝: 0.2 -> 1.15 -> 1.0 배율을 풀 슬롯에 쓴다(지연 스태거 가능).
func _start_pop(pool: Array[float], index: int, delay: float) -> void:
	if index < 0 or index >= pool.size():
		return
	if not is_inside_tree():
		pool[index] = 1.0
		return
	pool[index] = 0.2
	var tween := create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_method(
		func(value: float) -> void: pool[index] = value,
		0.2,
		1.15,
		0.16
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(
		func(value: float) -> void: pool[index] = value,
		1.15,
		1.0,
		0.08
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_track_event_tween(tween)


# 순간 섬광: 빛 조각이 확 펼쳐지며 사라지고(선택) 입자가 터진다.
func _fire_burst(
	flash: Sprite2D,
	particles: GPUParticles2D,
	local_pos: Vector2,
	counter_key: String,
	start_px: float,
	end_px: float,
	duration: float
) -> void:
	_event_counters[counter_key] = int(_event_counters.get(counter_key, 0)) + 1
	if particles != null:
		particles.position = local_pos
		particles.restart()
		particles.emitting = true
	if flash == null:
		return
	if not is_inside_tree():
		_place(flash, local_pos, (start_px + end_px) * 0.5, 0.0, 0.9)
		return
	_place(flash, local_pos, start_px, 0.0, 1.0)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_method(
		func(size: float) -> void: _set_px_size(flash, size),
		start_px,
		end_px,
		duration
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash, "modulate:a", 0.0, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(flash, "rotation", 0.9, duration)
	tween.chain().tween_callback(func() -> void: flash.visible = false)
	_track_event_tween(tween)


func _track_event_tween(tween: Tween) -> void:
	for index in range(_event_tweens.size() - 1, -1, -1):
		var existing := _event_tweens[index]
		if existing == null or not existing.is_valid():
			_event_tweens.remove_at(index)
	_event_tweens.append(tween)


# ---------------------------------------------------------------------------
# 노드/재질 팩토리
# ---------------------------------------------------------------------------

func _new_channel(channel_name: String) -> Node2D:
	var channel := Node2D.new()
	channel.name = channel_name
	channel.visible = false
	_clip.add_child(channel)
	return channel


func _new_plush_material(key: String, preset_name: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = PLUSH_SHADER
	_apply_uniforms(material, PLUSH_PRESETS.get(preset_name, {}))
	material.set_shader_parameter("effect_phase", 0.0)
	material.set_shader_parameter("energy", 1.0)
	material.set_shader_parameter("envelope", 1.0)
	material.set_shader_parameter("detail_scale", 1.0)
	_plush_materials[key] = material
	_all_clip_materials.append(material)
	return material


func _new_spirit_material(key: String, preset_name: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SPIRIT_SHADER
	_apply_uniforms(material, SPIRIT_PRESETS.get(preset_name, {}))
	material.set_shader_parameter("elapsed", 0.0)
	material.set_shader_parameter("intensity", 1.0)
	material.set_shader_parameter("envelope", 1.0)
	material.set_shader_parameter("detail_scale", 1.0)
	_spirit_materials[key] = material
	_all_clip_materials.append(material)
	return material


static func _apply_uniforms(material: ShaderMaterial, uniforms: Dictionary) -> void:
	for uniform_name in uniforms:
		material.set_shader_parameter(str(uniform_name), uniforms[uniform_name])


func _new_piece(parent: Node2D, role: String, material: ShaderMaterial, piece_name: String, z: int) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = piece_name
	sprite.texture = PounguiTextureCache.get_texture(role)
	sprite.material = material
	sprite.centered = true
	sprite.visible = false
	sprite.z_index = z
	parent.add_child(sprite)
	return sprite


func _new_particles(
	parent: Node2D,
	particle_name: String,
	amount: int,
	texture: Texture2D,
	canvas_material: ShaderMaterial,
	process_material: ParticleProcessMaterial
) -> GPUParticles2D:
	var particles := GPUParticles2D.new()
	particles.name = particle_name
	particles.amount = maxi(1, amount)
	particles.emitting = false
	particles.lifetime = 0.8
	particles.randomness = 0.6
	particles.fixed_fps = 30
	particles.local_coords = false
	particles.visibility_rect = Rect2(-260.0, -260.0, 520.0, 520.0)
	particles.texture = texture
	particles.material = canvas_material
	particles.process_material = process_material
	parent.add_child(particles)
	return particles


static func _build_cotton_wisp_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 55.0
	material.gravity = Vector3(0.0, -6.0, 0.0)
	material.initial_velocity_min = 18.0
	material.initial_velocity_max = 46.0
	material.damping_min = 8.0
	material.damping_max = 20.0
	material.angle_min = -180.0
	material.angle_max = 180.0
	material.angular_velocity_min = -90.0
	material.angular_velocity_max = 90.0
	material.scale_min = 0.45
	material.scale_max = 0.95
	material.scale_curve = _build_curve([Vector2(0.0, 0.3), Vector2(0.25, 1.0), Vector2(1.0, 0.0)])
	material.color_ramp = _build_ramp(
		[0.0, 0.2, 1.0],
		[Color(1.0, 0.94, 0.96, 0.0), Color(1.0, 0.92, 0.95, 0.9), Color(1.0, 0.70, 0.84, 0.0)]
	)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 9.0
	return material


static func _build_bomb_spark_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 180.0
	material.gravity = Vector3(0.0, -14.0, 0.0)
	material.initial_velocity_min = 4.0
	material.initial_velocity_max = 16.0
	material.tangential_accel_min = -18.0
	material.tangential_accel_max = 18.0
	material.damping_min = 2.0
	material.damping_max = 6.0
	material.scale_min = 0.06
	material.scale_max = 0.14
	material.scale_curve = _build_curve([Vector2(0.0, 0.0), Vector2(0.3, 1.0), Vector2(0.7, 0.8), Vector2(1.0, 0.0)])
	material.color_ramp = _build_ramp(
		[0.0, 0.3, 1.0],
		[Color(1.0, 0.92, 0.60, 0.0), Color(1.0, 0.86, 0.46, 1.0), Color(1.0, 0.36, 0.44, 0.0)]
	)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	material.emission_ring_axis = Vector3(0.0, 0.0, 1.0)
	material.emission_ring_radius = 30.0
	material.emission_ring_inner_radius = 16.0
	material.emission_ring_height = 0.0
	return material


static func _build_burst_process_material(tint: Color) -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, 0.0, 0.0)
	material.spread = 180.0
	material.gravity = Vector3(0.0, 40.0, 0.0)
	material.initial_velocity_min = 110.0
	material.initial_velocity_max = 260.0
	material.damping_min = 90.0
	material.damping_max = 180.0
	material.scale_min = 0.08
	material.scale_max = 0.18
	material.scale_curve = _build_curve([Vector2(0.0, 1.0), Vector2(0.6, 0.6), Vector2(1.0, 0.0)])
	material.color_ramp = _build_ramp(
		[0.0, 0.5, 1.0],
		[Color(1.0, 1.0, 1.0, 1.0), Color(tint.r, tint.g, tint.b, 0.9), Color(tint.r, tint.g, tint.b, 0.0)]
	)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	return material


static func _build_hug_wisp_process_material(zone: bool) -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, -1.0, 0.0)
	material.spread = 22.0 if zone else 40.0
	material.gravity = Vector3(0.0, -25.0 if zone else -30.0, 0.0)
	material.initial_velocity_min = 35.0 if zone else 30.0
	material.initial_velocity_max = 90.0 if zone else 80.0
	material.tangential_accel_min = -12.0
	material.tangential_accel_max = 12.0
	material.damping_min = 4.0
	material.damping_max = 12.0
	material.angle_min = -12.0
	material.angle_max = 12.0
	material.scale_min = 0.32 if zone else 0.4
	material.scale_max = 0.62 if zone else 0.8
	material.scale_curve = _build_curve([Vector2(0.0, 0.2), Vector2(0.3, 1.0), Vector2(1.0, 0.0)])
	material.color_ramp = _build_ramp(
		[0.0, 0.25, 1.0],
		[Color(1.0, 1.0, 1.0, 0.0), Color(0.70, 1.0, 0.90, 0.85), Color(0.14, 0.70, 0.56, 0.0)]
	)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	if zone:
		material.emission_box_extents = Vector3(HUG_ZONE_WIDTH * 0.5 - 20.0, 6.0, 1.0)
	else:
		material.emission_box_extents = Vector3(58.0, 10.0, 1.0)
	return material


static func _build_petal_process_material() -> ParticleProcessMaterial:
	var material := ParticleProcessMaterial.new()
	material.direction = Vector3(0.0, 1.0, 0.0)
	material.spread = 180.0
	material.gravity = Vector3(0.0, 42.0, 0.0)
	material.initial_velocity_min = 12.0
	material.initial_velocity_max = 44.0
	material.tangential_accel_min = -30.0
	material.tangential_accel_max = 30.0
	material.damping_min = 6.0
	material.damping_max = 16.0
	material.angle_min = -180.0
	material.angle_max = 180.0
	material.angular_velocity_min = -220.0
	material.angular_velocity_max = 220.0
	material.scale_min = 0.36
	material.scale_max = 0.64
	material.scale_curve = _build_curve([Vector2(0.0, 0.6), Vector2(0.2, 1.0), Vector2(1.0, 0.2)])
	material.color_ramp = _build_ramp(
		[0.0, 0.15, 0.8, 1.0],
		[Color(1.0, 1.0, 1.0, 0.0), Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.86, 0.92, 0.85), Color(1.0, 0.60, 0.78, 0.0)]
	)
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	material.emission_sphere_radius = 10.0
	return material


static func _build_curve(points: Array) -> CurveTexture:
	var curve := Curve.new()
	curve.min_value = 0.0
	curve.max_value = 1.0
	for point_value in points:
		curve.add_point(point_value as Vector2)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture


static func _build_ramp(offsets: Array, colors: Array) -> GradientTexture1D:
	var gradient := Gradient.new()
	var packed_offsets := PackedFloat32Array()
	var packed_colors := PackedColorArray()
	for offset_value in offsets:
		packed_offsets.append(float(offset_value))
	for color_value in colors:
		packed_colors.append(color_value as Color)
	gradient.offsets = packed_offsets
	gradient.colors = packed_colors
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	return texture


# ---------------------------------------------------------------------------
# 배치 헬퍼
# ---------------------------------------------------------------------------

func _place(sprite: Sprite2D, local_pos: Vector2, px_size: float, rotation_value: float, alpha: float) -> void:
	sprite.position = local_pos
	sprite.rotation = rotation_value
	_set_px_size(sprite, px_size)
	sprite.modulate = Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0))
	sprite.visible = true


func _place_rect(sprite: Sprite2D, local_pos: Vector2, px_size: Vector2, rotation_value: float, alpha: float) -> void:
	sprite.position = local_pos
	sprite.rotation = rotation_value
	var texture := sprite.texture
	if texture != null:
		sprite.scale = Vector2(
			px_size.x / maxf(1.0, float(texture.get_width())),
			px_size.y / maxf(1.0, float(texture.get_height()))
		)
	sprite.modulate = Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0))
	sprite.visible = true


func _set_px_size(sprite: Sprite2D, px_size: float) -> void:
	var texture := sprite.texture
	if texture == null:
		return
	var width := maxf(1.0, float(texture.get_width()))
	sprite.scale = Vector2.ONE * (px_size / width)


func _get_channel_node(skill_id: String) -> Node2D:
	match skill_id:
		"cotton_throw":
			return _cotton_channel
		"cotton_bomb":
			return _bomb_channel
		"deadly_hug":
			return _hug_channel
		"heart_beam":
			return _heart_channel
	return null


# 활성화 팝 대상. 사혼포옹 채널은 원점(0,0)에 두고 그룹을 절대 좌표로 배치하므로
# 채널을 스케일하면 영역이 밀린다 — 돌진 그룹만 팝한다.
func _get_channel_pop_node(skill_id: String) -> Node2D:
	if skill_id == "deadly_hug":
		return _hug_rush_group
	return _get_channel_node(skill_id)


func _hide_pool(pool: Array) -> void:
	for sprite_value in pool:
		if sprite_value is Sprite2D:
			(sprite_value as Sprite2D).visible = false


func _hide_pool_tail(pool: Array, visible_count: int) -> void:
	for index in range(clampi(visible_count, 0, pool.size()), pool.size()):
		var sprite_value: Variant = pool[index]
		if sprite_value is Sprite2D:
			(sprite_value as Sprite2D).visible = false


func _all_particles() -> Array[GPUParticles2D]:
	var result: Array[GPUParticles2D] = []
	result.append_array(_cotton_wisps)
	result.append_array(_bomb_sparks)
	result.append_array(_bomb_burst_particle_pool)
	for particles in [
		_hug_rush_wisps,
		_hug_zone_flames,
		_hug_landing_particles,
		_heart_petals,
		_heart_impact_particles,
	]:
		if particles != null:
			result.append(particles)
	return result


func _all_sprites() -> Array[Sprite2D]:
	var result: Array[Sprite2D] = []
	for single in [
		_cotton_bloom, _cotton_launch_flash, _bomb_windup_ring, _bomb_deploy_flash,
		_hug_rush_glow, _hug_rush_flame, _hug_zone_sigil, _hug_zone_floor_glow,
		_hug_landing_flash, _heart_halo, _heart_core, _heart_muzzle_flash, _heart_impact_flash,
	]:
		if single != null:
			result.append(single)
	result.append_array(_cotton_puffs)
	result.append_array(_cotton_halos)
	for ghosts in _cotton_afterimages:
		for ghost in ghosts:
			result.append(ghost as Sprite2D)
	result.append_array(_bomb_cores)
	result.append_array(_bomb_rings)
	result.append_array(_bomb_glows)
	result.append_array(_bomb_fragments)
	result.append_array(_bomb_burst_flashes)
	result.append_array(_bomb_vanish_flashes)
	result.append_array(_hug_rush_flame_afterimages)
	result.append_array(_hug_rush_paws)
	result.append_array(_hug_zone_paws)
	result.append_array(_hug_zone_paw_flames)
	result.append_array(_heart_trail)
	result.append_array(_heart_motes)
	return result


static func _sum_particle_amounts(pool: Array, effective: bool) -> int:
	var total := 0
	for particles_value in pool:
		if particles_value is GPUParticles2D:
			var particles := particles_value as GPUParticles2D
			total += (
				int(roundf(float(particles.amount) * particles.amount_ratio))
				if effective
				else particles.amount
			)
	return total


func _boss_bottom_center(context: Dictionary) -> Vector2:
	var boss_pos := _as_vector2(
		context.get("boss_draw_pos", context.get("boss_pos", Geometry.boss_origin(context))),
		Geometry.boss_origin(context)
	)
	var paddle_size := _as_vector2(
		context.get("boss_paddle_size", Vector2(100.0, 40.0)),
		Vector2(100.0, 40.0)
	)
	return boss_pos + Vector2(paddle_size.x * 0.5, paddle_size.y)


func _centroid(entries: Array) -> Vector2:
	var total := Vector2.ZERO
	var count := 0
	for value in entries:
		if value is Dictionary:
			total += _as_vector2((value as Dictionary).get("pos", Vector2.ZERO), Vector2.ZERO)
			count += 1
	return total / float(count) if count > 0 else Vector2.ZERO


func _as_array(value: Variant) -> Array:
	return value if value is Array else []


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
