extends Node2D

# Prewarms Vulkan/GPU pipeline state objects for the hot render paths so the
# first real-gameplay use of each shader+material combo does not stall at
# 30-300 ms while the driver compiles the PSO. Spawned as a hidden child of
# the battle scene during boot warmup, runs staged `_draw()` passes for a few
# frames, then self-destructs.
#
# Warmup scope:
#   - ImpactFlare (burst/glow/sparkle) - air strike + ball pulse paths
#   - ImpactShockwave (full ring) - air strike post-hit
#   - EnergyBall core/highlight/saturn-ring texture draw paths
#   - Viper hover sheet (left/right) - viper airborne pose
#   - Pillar HUD / overlay primitives, frame textures, orb liquid, and text
#   - Stage 1 playfield texture+primitive combos
#   - Stage 1 round-result player / Dalji pose texture-region uploads
#   - Skill cut-in sheets (power-smash / ghost-smash / phantom-kick) VRAM upload
#   - Stage 2 center playfield and falling-leaf polygon/line primitives
#   - Weather particles / warning panel primitives
#   - Timer-stack first-use script path plus common timer-bar primitives
#   - Plaza arrival/exit warp pillar shader, additive sprites, and particles
#   - Defeat chance-gem cyan shatter host shader, additive sprites, and particles
#   - Defeat continue color-restore screen-read shader and BackBufferCopy path
#   - Stage 4 Ponk illusion-ripple screen-read shader and BackBufferCopy path
#   - Stage 4 Ponk awaken-aura additive sprite shader and mote particles
#   - Angel Dice modal halo/ambient particles and post-confirm absorb particles
#   - Runtime perk HUD activation aura shader, light fragments, and burst particles
#   - Viper body-heat, Stage 3 mirror/Teddy/Poungui, and Tower reward flame shaders
#   - Stage 2 Arachne web line/arc/circle primitive combinations
#
# Deliberately out of scope:
#   - character_info / perk_debug overlay UI
#   - Stage-specific boss skill VFX not named in SHADER_PSO_COVERAGE

const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const EnergyBallTextureCache := preload("res://scripts/ball/energy_ball_texture_cache.gd")
const ImpactFlareTextureCache := preload("res://scripts/effects/impact_flare_texture_cache.gd")
const ImpactShockwaveTextureCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const HorizontalTimerGaugeStack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")
const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const ActiveItemTimerGaugeRenderer := preload(
	"res://scripts/items/active_item_timer_gauge_renderer.gd"
)
const ActiveItemThrowMolotovRenderer := preload("res://scripts/items/active_item_throw_molotov_renderer.gd")
const WeatherEventRenderer := preload("res://scripts/stages/common/weather_event_renderer.gd")
const Stage2PillarAssets := preload("res://scripts/stages/stage2/stage2_pillar_assets.gd")
const Stage3PillarBackground := preload("res://scripts/stages/stage3/stage3_pillar_background.gd")
const Stage7AkamuPillarBackground := preload("res://scripts/stages/stage7/stage7_akamu_pillar_background.gd")
const CutinPaths := preload("res://scripts/resources/battle_skill_cutin_paths.gd")
const BossHitFlashVisual := preload("res://scripts/status/boss_hit_flash_visual.gd")
const CharacterTopdownRimShader := preload("res://shaders/character_topdown_rim.gdshader")
const ViperWallLeapBodyHeatShader := preload("res://shaders/viper_wall_leap_body_heat.gdshader")
const Stage3AliceMirrorFieldShader := preload("res://shaders/stage3_alice_mirror_field.gdshader")
const Stage3AliceMirrorGlassShader := preload("res://shaders/stage3_alice_mirror_glass.gdshader")
const FireZoneFlameShader := preload("res://shaders/fire_zone_flame.gdshader")
const Stage5HongryunFlameShader := preload(
	"res://shaders/stage5_hongryun_flame.gdshader"
)
const TowerRewardUpgradeSuccessFxHost := preload(
	"res://scripts/hud/tower_reward_upgrade_success_fx_host.gd"
)
const TowerSpringJadeVeilShader := preload(
	"res://shaders/tower_spring_jade_veil.gdshader"
)
const TowerSpringSoulCurrentShader := preload(
	"res://shaders/tower_spring_soul_current.gdshader"
)
const TowerSpringParticleClipShader := preload("res://shaders/tower_spring_particle_clip.gdshader")
const TowerSpringPrayerBlessingShader := preload("res://shaders/tower_spring_prayer_blessing.gdshader")
const EmberVictoryLightShader := preload("res://shaders/ember_victory_light.gdshader")
const BossSoulDissolveShader := preload("res://shaders/boss_soul_dissolve.gdshader")
const BossSoulLightShader := preload("res://shaders/boss_soul_light.gdshader")
const PandoraPearlSweepShader := preload("res://shaders/pandora_pearl_sweep.gdshader")
const PlazaAssetLoader := preload("res://scripts/plaza/plaza_asset_loader.gd")
const PlazaMapWorldHost := preload("res://scripts/plaza/plaza_map_world_host.gd")

const VIPER_HOVER_LEFT_PATH := "res://assets/sprites/characters/viper/serin_rear_hover_left_p2p_v2_4x2_160.png"
const VIPER_HOVER_RIGHT_PATH := "res://assets/sprites/characters/viper/serin_rear_hover_right_p2p_v1_4x2_160.png"

# Park draws off-screen so the warmup never touches on-screen pixels even if
# the canvas item ignores its own near-zero modulate alpha.
const OFFSCREEN_POSITION := Vector2(-100000.0, -100000.0)

# Draw one warmup family per frame so the driver never has to compile every
# boot PSO candidate in a single visible transition frame. Keep two extra
# frames after the last draw to let the render server flush before freeing.
const WARMUP_DRAW_STEPS := 36
const POST_WARMUP_FLUSH_FRAMES := 2
const LIFETIME_FRAMES := WARMUP_DRAW_STEPS + POST_WARMUP_FLUSH_FRAMES
const HWANGYEOK_ONLY_NODE_NAME := "HwangyeokBuildingPsoPrewarmer"
const HWANGYEOK_LAYER_COUNT := 7 * 3
const HWANGYEOK_RENDER_TARGET_SIZE := Vector2i(512, 512)
const HWANGYEOK_RENDER_RECT := Rect2(16.0, 16.0, 480.0, 480.0)

const DashTokenBoostFxHost := preload("res://scripts/hud/dash_token_boost_fx_host.gd")
const CommonStarpointVisualHost := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const BossElectrocutionFieldHost := preload("res://scripts/effects/boss_electrocution_field_fx_host.gd")
const PlazaWarpPillarFxHost := preload("res://scripts/plaza/plaza_warp_pillar_fx_host.gd")
const DefeatGemShatterFxHost := preload("res://scripts/effects/defeat_gem_shatter_fx_host.gd")
const DefeatContinueColorRestoreFxHost := preload("res://scripts/effects/defeat_continue_color_restore_fx_host.gd")
const Stage4PonkIllusionRippleFxHost := preload("res://scripts/stages/stage4/stage4_ponk_illusion_ripple_fx_host.gd")
const Stage4PonkAwakenAuraFxHost := preload("res://scripts/stages/stage4/stage4_ponk_awaken_aura_fx_host.gd")
const Stage7AkamuAfterimageFxHost := preload(
	"res://scripts/stages/stage7/stage7_akamu_afterimage_fx_host.gd"
)
const AngelBlessingRollOverlayHost := preload("res://scripts/hud/angel_blessing_roll_overlay_host.gd")
const HudOrbDentFxHost := preload("res://scripts/effects/hud_orb_dent_fx_host.gd")
const RuntimePerkHudActivationFxHost := preload(
	"res://scripts/hud/runtime_perk_hud_activation_fx_host.gd"
)
const PerkFusionSpellbreakerWardFxHost := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_ward_fx_host.gd"
)
const PerkFusionReverbFxHost := preload(
	"res://scripts/characters/perk_fusion_reverb_fx_host.gd"
)
const Stage3TeddySkillFxHost := preload(
	"res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd"
)
const PillarOrbLiquidFxHost := preload(
	"res://scripts/hud/pillar_orb_liquid_fx_host.gd"
)
const CommandoFirearmHudRainbowFxHost := preload(
	"res://scripts/hud/commando_firearm_hud_rainbow_fx_host.gd"
)
const TowerAscentRouteCollisionFxRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd"
)
const TowerRouteCollisionFxHost := preload(
	"res://scripts/tower_ascent/tower_route_collision_fx_host.gd"
)
const FoulWhistleReversalFxHost := preload("res://scripts/items/foul_whistle_reversal_fx_host.gd")
const InstantKillFxHost := preload("res://scripts/effects/instant_kill_fx_host.gd")
const LingpetWildRoarFxHost := preload("res://scripts/lingpet/lingpet_wild_roar_fx_host.gd")
const Stage6TetriserBeamFxHost := preload(
	"res://scripts/stages/stage6/stage6_tetriser_beam_fx_host.gd"
)
const Stage6TetriserCrystalFxHost := preload(
	"res://scripts/stages/stage6/stage6_tetriser_crystal_fx_host.gd"
)

# Repository-wide seal: every canvas shader must name its real prewarm owner.
# battle_shader_pso_coverage_seal_smoke enumerates res://shaders and REDs when
# a new file is added without an explicit owner here.
const SHADER_PSO_COVERAGE := {
	"res://shaders/character_select_plate_stack.gdshader": "boot_flow.menu_shader_prewarmer",
	"res://shaders/main_menu_title_reveal.gdshader": "boot_flow.menu_shader_prewarmer",
	"res://shaders/angel_blessing_halo.gdshader": "battle_pso.step21_22",
	"res://shaders/boss_hit_flash.gdshader": "battle_pso.step34",
	"res://shaders/character_topdown_rim.gdshader": "battle_pso.step13",
	"res://shaders/hud/commando_firearm_hud_rainbow_border.gdshader": "battle_pso.step32",
	"res://shaders/hud/dash_token_boost_ring.gdshader": "battle_pso.step3",
	"res://shaders/hud/hud_orb_dent.gdshader": "battle_pso.step35",
	"res://shaders/hud/pillar_orb_liquid.gdshader": "battle_pso.step31",
	"res://shaders/mythic_arc_flow.gdshader": "battle_pso.step20_and_boot17",
	"res://shaders/mythic_writhe.gdshader": "battle_pso.step20_and_boot17",
	"res://shaders/perk_fusion_reverb_wave.gdshader": "battle_pso.step24",
	"res://shaders/perk_fusion_spellbreaker_ward.gdshader": "battle_pso.step24",
	"res://shaders/playfield/starpoint_drop.gdshader": "battle_pso.step10",
	"res://shaders/playfield/starpoint_soft_halo.gdshader": "battle_pso.step10",
	"res://shaders/playfield/tower_route_collision_fx.gdshader": "battle_pso.step33",
	"res://shaders/playfield/tower_route_magnet_orb.gdshader": "battle_pso.step33",
	"res://shaders/runtime_perk_hud_activation_aura.gdshader": "battle_pso.step24",
	"res://shaders/stage3_alice_mirror_field.gdshader": "battle_pso.step28",
	"res://shaders/stage3_alice_mirror_glass.gdshader": "battle_pso.step28",
	"res://shaders/stage3_poungui_spirit_glow.gdshader": "battle_pso.step26_stage3",
	"res://shaders/stage3_teddy_skill_fx.gdshader": "battle_pso.step26_stage3",
	"res://shaders/stage5_hongryun_flame.gdshader": "battle_pso.step26_stage5",
	"res://shaders/stage6_tetriser_beam.gdshader": "battle_pso.step27_stage6",
	"res://shaders/stage6_tetriser_crystal.gdshader": "battle_pso.step27_stage6",
	"res://shaders/stage7_akamu_afterimage.gdshader": "battle_pso.step23_stage7",
	"res://shaders/stage7_akamu_cloud_veil.gdshader": "battle_pso.step23_stage7",
	"res://shaders/stage7_akamu_hologram_glitch.gdshader": "battle_pso.step23_stage7",
	"res://shaders/tower_reward_upgrade_success_flame.gdshader": "battle_pso.step29",
	"res://shaders/tower_spring_jade_veil.gdshader": "battle_pso.step30",
	"res://shaders/tower_spring_soul_current.gdshader": "battle_pso.step30",
	"res://shaders/tower_spring_particle_clip.gdshader": "battle_pso.step30",
	"res://shaders/tower_spring_prayer_blessing.gdshader": "battle_pso.step30",
	"res://shaders/ember_victory_light.gdshader": "battle_pso.step30",
	"res://shaders/fire_zone_flame.gdshader": "battle_pso.step7",
	"res://shaders/boss_soul_dissolve.gdshader": "battle_pso.step30",
	"res://shaders/boss_soul_light.gdshader": "battle_pso.step30",
	"res://shaders/pandora_pearl_sweep.gdshader": "battle_pso.step30",
	"res://shaders/viper_wall_leap_body_heat.gdshader": "battle_pso.step25",
	"res://shaders/playfield/foul_whistle_reversal_grade.gdshader": "battle_pso.step35",
	"res://shaders/playfield/instant_kill_cut.gdshader": "battle_pso.step35",
	"res://shaders/playfield/lingpet_wild_roar_shockwave.gdshader": "battle_pso.step35",
}
const PROCEDURAL_PSO_COVERAGE := {
	"stage2_arachne_web_primitives": "battle_pso.step27_stage2",
}

var _frames_remaining: int = LIFETIME_FRAMES
var _warmup_step_index: int = 0
var _flush_frames_after_warmup: int = 0
var _texture_cache: Dictionary = {}
var _pillar_drawer: Object = PillarOrbDrawer.new()
var _status_orb_renderer: Object = PillarStatusOrbRenderer.new()
var _timer_stack: Object = HorizontalTimerGaugeStack.new()
var _weather_renderer: Object = WeatherEventRenderer.new()
var _weather_state: Object = PsoWeatherWarmupState.new()
var _boost_fx_host: Node = null
var _starpoint_fx_host: Node = null
var _plaza_warp_fx_host: Node = null
var _defeat_gem_shatter_fx_host: Node = null
var _defeat_color_restore_fx_host: Node = null
var _stage4_illusion_ripple_fx_host: Node = null
var _tower_reward_upgrade_success_fx_host: Node2D = null
var _stage4_awaken_aura_fx_host: Node = null
var _stage7_akamu_afterimage_fx_host: Node = null
var _hud_orb_dent_fx_host: Node = null
var _angel_blessing_fx_host: Node = null
var _runtime_perk_activation_fx_host: Node = null
var _perk_fusion_ward_fx_host: Control = null
var _perk_fusion_reverb_fx_host: Control = null
var _stage3_teddy_skill_fx_host: Node2D = null
var _pillar_orb_liquid_fx_host: Node2D = null
var _commando_firearm_rainbow_fx_host: Node2D = null
var _tower_route_collision_fx_renderer: Object = null
var _stage6_tetriser_beam_fx_host: Control = null
var _stage6_tetriser_crystal_fx_host: Control = null
var stage_id: int = 1
var _stage7_art_texture_draws_issued: int = 0
var _hwangyeok_only: bool = false
var _hwangyeok_render_viewport: SubViewport = null
var _hwangyeok_map_world_host: Control = null
var _hwangyeok_retained_draw_issued: bool = false
var _hwangyeok_drawn_layer_count: int = 0
var _hwangyeok_in_bounds_layer_count: int = 0
var _hwangyeok_post_draw_flush_count: int = 0

static var _hwangyeok_gpu_prewarm_complete: bool = false
static var _hwangyeok_gpu_prewarm_drawn_layer_count: int = 0
static var _hwangyeok_gpu_prewarm_post_draw_flush_count: int = 0
static var _hwangyeok_gpu_prewarm_in_bounds_layer_count: int = 0
static var _hwangyeok_gpu_prewarm_last_rejection_reason: String = "not_started"
static var _hwangyeok_gpu_prewarm_texture_instance_ids: Dictionary = {}


class PsoWeatherWarmupState:
	extends RefCounted

	var weather_type := "fire"

	func get_weather_context() -> Dictionary:
		return {
			"type": weather_type,
			"active": true,
			"warning_text": "WEATHER",
			"warning_timer_frames": 90.0,
			"end_text": "",
			"end_timer_frames": 0.0,
		}

	func get_render_particles() -> Array:
		return [
			{"kind": "rain", "x": 24.0, "y": 20.0, "life": 1.0, "max_life": 1.0, "length": 20.0, "color": Color(0.8, 0.95, 1.0, 1.0)},
			{"kind": "hail", "x": 52.0, "y": 28.0, "life": 0.8, "max_life": 1.0, "size": 7.0, "color": Color(0.8, 0.95, 1.0, 1.0)},
			{"kind": "hail_impact", "x": 82.0, "y": 34.0, "life": 0.7, "max_life": 1.0, "size": 5.0, "color": Color(0.8, 0.95, 1.0, 1.0)},
			{"kind": "hail_burst", "x": 112.0, "y": 30.0, "life": 0.7, "max_life": 1.0, "size": 9.0, "angle": 0.4, "color": Color(0.8, 0.95, 1.0, 1.0)},
			{"kind": "hail_shard", "x": 142.0, "y": 26.0, "life": 0.7, "max_life": 1.0, "size": 4.0, "angle": 0.8, "color": Color(0.8, 0.95, 1.0, 1.0)},
			{"kind": "fire", "x": 172.0, "y": 30.0, "life": 0.9, "max_life": 1.0, "size": 4.0, "color": Color(1.0, 0.45, 0.12, 1.0)},
			{"kind": "fire_explosion", "x": 204.0, "y": 32.0, "life": 0.8, "max_life": 1.0, "size": 6.0, "color": Color(1.0, 0.45, 0.12, 1.0)},
			{"kind": "fire_spark", "x": 236.0, "y": 26.0, "life": 0.8, "max_life": 1.0, "size": 3.0, "angle": 0.5, "length": 18.0, "color": Color(1.0, 0.75, 0.18, 1.0)},
			{"kind": "ice", "x": 268.0, "y": 30.0, "life": 0.8, "max_life": 1.0, "size": 5.0, "color": Color(0.8, 0.95, 1.0, 1.0)},
			{"kind": "sand", "x": 300.0, "y": 30.0, "life": 0.8, "max_life": 1.0, "size": 4.0, "color": Color(0.9, 0.72, 0.36, 1.0)},
			{"kind": "wind", "x": 332.0, "y": 30.0, "life": 0.8, "max_life": 1.0, "size": 3.0, "vx": 5.0, "color": Color(0.78, 0.96, 1.0, 1.0)},
		]

	func get_sand_visual_segments() -> Array:
		return [
			{"rect": Rect2(18.0, 52.0, 64.0, 9.0), "depth": 70.0},
			{"rect": Rect2(92.0, 54.0, 48.0, 7.0), "depth": 42.0},
		]

	func get_sand_wall_depth_arrays() -> Dictionary:
		# Deterministic ridge (no RNG) so the textured sand-wall polygon PSO/upload warms too.
		return {"bottom": [8.0, 16.0, 26.0, 34.0, 30.0, 22.0, 12.0, 5.0]}


static func run_hwangyeok_gpu_prewarm_step(owner: Object) -> bool:
	if is_hwangyeok_gpu_prewarm_complete():
		return true
	if owner == null or not (owner is Node) or not (owner as Node).is_inside_tree():
		_hwangyeok_gpu_prewarm_last_rejection_reason = "owner_not_in_tree"
		return false
	var owner_node := owner as Node
	var existing := owner_node.get_node_or_null(HWANGYEOK_ONLY_NODE_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_hwangyeok_gpu_prewarm_last_rejection_reason = "draw_in_progress"
		return false
	var prewarmer := new()
	prewarmer.name = HWANGYEOK_ONLY_NODE_NAME
	prewarmer.configure_hwangyeok_only()
	owner_node.add_child(prewarmer)
	_hwangyeok_gpu_prewarm_last_rejection_reason = "draw_in_progress"
	return false


static func is_hwangyeok_gpu_prewarm_complete() -> bool:
	if _hwangyeok_gpu_prewarm_complete and not _hwangyeok_sealed_texture_identities_match():
		_hwangyeok_gpu_prewarm_complete = false
		_hwangyeok_gpu_prewarm_last_rejection_reason = "sealed_texture_identity_drift"
	return _hwangyeok_gpu_prewarm_complete


static func get_hwangyeok_gpu_prewarm_status() -> Dictionary:
	var complete := is_hwangyeok_gpu_prewarm_complete()
	var identity_match := complete and _hwangyeok_sealed_texture_identities_match()
	return {
		"complete": complete,
		"drawn_layer_count": _hwangyeok_gpu_prewarm_drawn_layer_count,
		"expected_layer_count": HWANGYEOK_LAYER_COUNT,
		"post_draw_flush_count": _hwangyeok_gpu_prewarm_post_draw_flush_count,
		"required_post_draw_flush_count": POST_WARMUP_FLUSH_FRAMES,
		"render_target_size": Vector2(HWANGYEOK_RENDER_TARGET_SIZE),
		"in_bounds_layer_count": _hwangyeok_gpu_prewarm_in_bounds_layer_count,
		"sealed_texture_count": _hwangyeok_gpu_prewarm_texture_instance_ids.size(),
		"texture_identity_match": identity_match,
		"last_rejection_reason": _hwangyeok_gpu_prewarm_last_rejection_reason,
	}


static func reset_hwangyeok_gpu_prewarm_for_test() -> void:
	_hwangyeok_gpu_prewarm_complete = false
	_hwangyeok_gpu_prewarm_drawn_layer_count = 0
	_hwangyeok_gpu_prewarm_post_draw_flush_count = 0
	_hwangyeok_gpu_prewarm_in_bounds_layer_count = 0
	_hwangyeok_gpu_prewarm_last_rejection_reason = "not_started"
	_hwangyeok_gpu_prewarm_texture_instance_ids.clear()


static func _capture_hwangyeok_texture_instance_ids() -> Dictionary:
	var result: Dictionary = {}
	for path in PlazaAssetLoader.get_hwangyeok_building_prewarm_texture_paths():
		var texture := ProjectResourceLoader.get_cached_texture(path)
		if texture == null:
			return {}
		result[path] = texture.get_instance_id()
	return result


static func _hwangyeok_sealed_texture_identities_match() -> bool:
	var paths := PlazaAssetLoader.get_hwangyeok_building_prewarm_texture_paths()
	if paths.size() != HWANGYEOK_LAYER_COUNT or _hwangyeok_gpu_prewarm_texture_instance_ids.size() != paths.size():
		return false
	for path in paths:
		var texture := ProjectResourceLoader.get_cached_texture(path)
		if texture == null:
			return false
		if int(_hwangyeok_gpu_prewarm_texture_instance_ids.get(path, 0)) != texture.get_instance_id():
			return false
	return true


func configure_hwangyeok_only() -> void:
	if is_inside_tree():
		push_error("Hwangyeok-only PSO prewarm must be configured before attaching the node")
		return
	_hwangyeok_only = true
	# A failed cache contract must not linger for the full boot prewarmer span.
	# The stage-result owner can retry on a later frame after the cache advances.
	_frames_remaining = POST_WARMUP_FLUSH_FRAMES + 6


func get_hwangyeok_instance_status() -> Dictionary:
	return {
		"hwangyeok_only": _hwangyeok_only,
		"retained_draw_issued": _hwangyeok_retained_draw_issued,
		"drawn_layer_count": _hwangyeok_drawn_layer_count,
		"in_bounds_layer_count": _hwangyeok_in_bounds_layer_count,
		"post_draw_flush_count": _hwangyeok_post_draw_flush_count,
		"render_target_size": Vector2(_hwangyeok_render_viewport.size) if _hwangyeok_render_viewport != null else Vector2.ZERO,
		"map_world_host_attached": _hwangyeok_map_world_host != null and is_instance_valid(_hwangyeok_map_world_host),
	}


func get_hwangyeok_render_image_for_test() -> Image:
	if _hwangyeok_render_viewport == null or not is_instance_valid(_hwangyeok_render_viewport):
		return null
	return _hwangyeok_render_viewport.get_texture().get_image()


func _ready() -> void:
	# Stack the prewarmer below every gameplay layer and lock its position
	# off-screen. Alpha is kept slightly above zero so the driver cannot
	# early-out before issuing the draw call.
	z_index = -4096
	z_as_relative = false
	position = OFFSCREEN_POSITION
	modulate = Color(1.0, 1.0, 1.0, 0.01)
	if _hwangyeok_only:
		RenderingServer.frame_post_draw.connect(_on_hwangyeok_frame_post_draw)
		set_process(true)
		return
	# Attach a dedicated boost FX host as a child so its shader-material quads
	# can be issued off-screen during the dash orb prewarm pass. The host's own
	# Sprite2D slots inherit the prewarmer's offscreen modulate, so even if the
	# slot position math placed them on-screen the alpha would dim them to zero.
	# Make sure the static shader-resource / white-texture caches on both FX host
	# classes are populated before we instantiate the hosts themselves, so the
	# slot-pool build path doesn't race the texture cache.
	DashTokenBoostFxHost.prewarm_assets()
	CommonStarpointVisualHost.prewarm_assets()
	# Shared boss electrocution field: load the 3 VFX textures + writhe-ember
	# electric material at boot. The writhe-ember shader and additive GPUParticles
	# PSOs are already warmed by the inferno / EMP hosts, so a resource prewarm
	# (no extra offscreen draw pass) is enough to avoid a first-shock hitch.
	BossElectrocutionFieldHost.prewarm_assets()
	# Plaza arrival/exit can be the first visible moment after the result scene,
	# so its pillar shader/particle combo needs an actual offscreen draw pass
	# here rather than only a static texture/material cache warmup.
	PlazaWarpPillarFxHost.prewarm_assets()
	DefeatGemShatterFxHost.prewarm_assets()
	DefeatContinueColorRestoreFxHost.prewarm_assets()
	Stage4PonkIllusionRippleFxHost.prewarm_assets()
	Stage4PonkAwakenAuraFxHost.prewarm_assets()
	AngelBlessingRollOverlayHost.prewarm_assets()
	RuntimePerkHudActivationFxHost.prewarm_assets()
	_boost_fx_host = DashTokenBoostFxHost.new()
	_boost_fx_host.name = "BoostFxHost_pso"
	add_child(_boost_fx_host)
	# Common starpoint host: needs offscreen draws of normal-palette + detector
	# shimmer + gold-palette variants so each shader branch compiles before the
	# first balloon / rock / bird scoring frame.
	_starpoint_fx_host = CommonStarpointVisualHost.new()
	_starpoint_fx_host.name = "StarpointFxHost_pso"
	add_child(_starpoint_fx_host)
	_plaza_warp_fx_host = PlazaWarpPillarFxHost.new()
	_plaza_warp_fx_host.name = "PlazaWarpPillarFxHost_pso"
	add_child(_plaza_warp_fx_host)
	_defeat_gem_shatter_fx_host = DefeatGemShatterFxHost.new()
	_defeat_gem_shatter_fx_host.name = "DefeatGemShatterFxHost_pso"
	add_child(_defeat_gem_shatter_fx_host)
	_defeat_color_restore_fx_host = DefeatContinueColorRestoreFxHost.new()
	_defeat_color_restore_fx_host.name = "DefeatContinueColorRestoreFxHost_pso"
	add_child(_defeat_color_restore_fx_host)
	_stage4_illusion_ripple_fx_host = Stage4PonkIllusionRippleFxHost.new()
	_stage4_illusion_ripple_fx_host.name = "PonkIllusionRippleFxHost_pso"
	add_child(_stage4_illusion_ripple_fx_host)
	_stage4_awaken_aura_fx_host = Stage4PonkAwakenAuraFxHost.new()
	_stage4_awaken_aura_fx_host.name = "PonkAwakenAuraFxHost_pso"
	add_child(_stage4_awaken_aura_fx_host)
	# Stage 7 아카무 잔상/홀로그램/분신: MIX 글리치 몸통 + ADD 빛 두 셰이더와
	# Line2D 리본 / 파티클 PSO 를 첫 분신 소환 프레임 전에 컴파일해 둔다.
	# 조각 베이크는 스테이지 프리웜 사다리가 끝냈으면 no-op 이다.
	Stage7AkamuAfterimageFxHost.prewarm_assets()
	_stage7_akamu_afterimage_fx_host = Stage7AkamuAfterimageFxHost.new()
	_stage7_akamu_afterimage_fx_host.name = "Stage7AkamuAfterimageFxHost_pso"
	_stage7_akamu_afterimage_fx_host.attach_to_canvas(self)
	_stage7_akamu_afterimage_fx_host.prewarm_runtime_nodes()
	# HUD 큰 구슬 범퍼 눌림: 스크린 리드 젤리 셰이더 + 스플래시 파티클 PSO 를 첫 범퍼
	# 접촉 프레임 전에 컴파일해 둔다(Claude FX 레인, 2026-09-15).
	HudOrbDentFxHost.prewarm_assets()
	_hud_orb_dent_fx_host = HudOrbDentFxHost.new()
	_hud_orb_dent_fx_host.name = "HudOrbDentFxHost_pso"
	_hud_orb_dent_fx_host.attach_to_canvas(self)
	_hud_orb_dent_fx_host.prewarm_runtime_nodes()
	_angel_blessing_fx_host = AngelBlessingRollOverlayHost.new()
	_angel_blessing_fx_host.name = "AngelBlessingRollOverlayHost_pso"
	add_child(_angel_blessing_fx_host)
	_angel_blessing_fx_host.prepare()
	_prepare_runtime_perk_hud_activation_host()
	# 파법호신결 결계: ADD 셰이더 + 부적/파편 파티클 두 겹의 PSO 가 첫 방어
	# 프레임에서 컴파일되지 않도록 오프스크린 호스트로 미리 발행한다. 조각
	# 베이크는 부트 로딩 사다리가 이미 끝냈으면 no-op 이다.
	PerkFusionSpellbreakerWardFxHost.prewarm_assets()
	_perk_fusion_ward_fx_host = PerkFusionSpellbreakerWardFxHost.new()
	_perk_fusion_ward_fx_host.name = "PerkFusionSpellbreakerWardFxHost_pso"
	add_child(_perk_fusion_ward_fx_host)
	_perk_fusion_ward_fx_host.prewarm_node_pipeline()
	# 잔향: ADD 음파 셰이더 + 잔상 ADD 즉시모드 + 빛점/빛가루 파티클 두 겹의 PSO 를
	# 첫 초식 프레임 전에 발행한다. 조각 베이크는 부트 사다리가 끝냈으면 no-op.
	PerkFusionReverbFxHost.prewarm_assets()
	_perk_fusion_reverb_fx_host = PerkFusionReverbFxHost.new()
	_perk_fusion_reverb_fx_host.name = "PerkFusionReverbFxHost_pso"
	add_child(_perk_fusion_reverb_fx_host)
	_perk_fusion_reverb_fx_host.prewarm_node_pipeline()
	if stage_id == 3:
		_stage3_teddy_skill_fx_host = Stage3TeddySkillFxHost.new()
		_stage3_teddy_skill_fx_host.name = "Stage3TeddySkillFxHost_pso"
		add_child(_stage3_teddy_skill_fx_host)
		_stage3_teddy_skill_fx_host.prewarm_node_pipeline()
	# V0: 아래 세 셰이더는 res://shaders 하위 디렉터리에 있어 씰의 비재귀 열거
	# 밖이었고, 실제로도 PSO 발행 지점이 없었다. 리소스 프리웜(prewarm_assets)은
	# 셰이더 리소스와 텍스처만 확보할 뿐 드로우를 내지 않으므로 PSO 를 세우지
	# 못한다. 호스트를 여기서 만들어 두고 스텝 31~33 에서 실제로 발행한다.
	PillarOrbLiquidFxHost.prewarm_assets()
	_pillar_orb_liquid_fx_host = PillarOrbLiquidFxHost.new()
	_pillar_orb_liquid_fx_host.name = "PillarOrbLiquidFxHost_pso"
	add_child(_pillar_orb_liquid_fx_host)
	CommandoFirearmHudRainbowFxHost.prewarm_assets()
	_commando_firearm_rainbow_fx_host = CommandoFirearmHudRainbowFxHost.new()
	_commando_firearm_rainbow_fx_host.name = "CommandoFirearmHudRainbowFxHost_pso"
	add_child(_commando_firearm_rainbow_fx_host)
	# RefCounted 즉시모드 렌더러. `_init` 이 정적 텍스처/머티리얼 캐시를 채우고,
	# 이미 채워져 있으면 no-op 이다 (GRT-042: 무거운 콜드 생성이 아니다).
	_tower_route_collision_fx_renderer = TowerAscentRouteCollisionFxRenderer.new()
	if stage_id == 6:
		# 조각 베이크와 셰이더 로드를 먼저 끝내고 노드를 붙인다. 호스트 자신은
		# 프리웜 전에는 자식을 짓지 않는다.
		Stage6TetriserBeamFxHost.prewarm_assets()
		Stage6TetriserCrystalFxHost.prewarm_assets()
		_stage6_tetriser_beam_fx_host = Stage6TetriserBeamFxHost.new()
		_stage6_tetriser_beam_fx_host.name = "Stage6TetriserBeamFxHost_pso"
		add_child(_stage6_tetriser_beam_fx_host)
		_stage6_tetriser_crystal_fx_host = Stage6TetriserCrystalFxHost.new()
		_stage6_tetriser_crystal_fx_host.name = "Stage6TetriserCrystalFxHost_pso"
		add_child(_stage6_tetriser_crystal_fx_host)
	queue_redraw()


func _process(_delta: float) -> void:
	_frames_remaining -= 1
	if _hwangyeok_only:
		if not _hwangyeok_retained_draw_issued:
			_run_hwangyeok_retained_draw_step()
		if _frames_remaining <= 0:
			_hwangyeok_gpu_prewarm_last_rejection_reason = "draw_step_timed_out"
			queue_free()
		return
	if _warmup_step_index >= WARMUP_DRAW_STEPS:
		_flush_frames_after_warmup += 1
	if _frames_remaining <= 0 or _flush_frames_after_warmup >= POST_WARMUP_FLUSH_FRAMES:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	if _hwangyeok_only:
		return
	if _warmup_step_index >= WARMUP_DRAW_STEPS:
		return
	_prewarm_draw_step(_warmup_step_index)
	_warmup_step_index += 1


func _prewarm_draw_step(step_index: int) -> void:
	match step_index:
		0:
			_prewarm_impact_textures()
		1:
			_prewarm_energy_ball_textures()
		2:
			_prewarm_viper_hover_sheet()
		3:
			_prewarm_pillar_overlay_primitives()
		4:
			_prewarm_skill_icon_textures()
		5:
			_prewarm_timer_stack_primitives()
		6:
			_prewarm_weather_primitives()
		7:
			_prewarm_playfield_primitives()
		8:
			_prewarm_stage2_center_primitives()
		9:
			_prewarm_stage2_leaf_primitives()
		10:
			_prewarm_common_starpoint_drop_shader()
		11:
			_prewarm_stage2_pillar_background_textures()
		12:
			_prewarm_stage3_pillar_background_textures()
		13:
			_prewarm_character_topdown_rim_shader()
		14:
			_prewarm_stage1_result_pose_textures()
		15:
			_prewarm_skill_cutin_sheets()
		16:
			_prewarm_plaza_warp_pillar_shader_states()
		17:
			_prewarm_defeat_gem_shatter_shader_state()
		18:
			_prewarm_defeat_color_restore_shader_state()
		19:
			_prewarm_stage4_illusion_ripple_shader_state()
		20:
			_prewarm_stage4_awaken_aura_shader_state()
		21:
			_prewarm_angel_blessing_modal_shader_state()
		22:
			_prewarm_angel_blessing_absorb_shader_state()
		23:
			_prewarm_stage7_akamu_pillar_field_textures()
			_prewarm_stage7_akamu_afterimage_shader_states()
		24:
			_prewarm_runtime_perk_hud_activation_shader_state()
			_prewarm_perk_fusion_spellbreaker_ward_shader_state()
			_prewarm_perk_fusion_reverb_shader_state()
		25:
			_prewarm_viper_wall_leap_body_heat_shader()
		26:
			_prewarm_stage3_teddy_shader_states()
			# 스테이지 전용 보스 스킬 셰이더 스텝. 두 함수 모두 자기
			# stage_id 밖에서는 즉시 반환하므로 실제로 그리는 것은 한
			# 스테이지뿐이다. 새 스텝을 열지 않는 이유는 형제 배치가
			# WARMUP_DRAW_STEPS 를 리터럴로 핀하고 있어서다(GRT-035).
			_prewarm_stage5_hongryun_flame_shader()
		27:
			# 스테이지 게이트가 서로 배타적인 가족만 한 슬롯에 둔다. stage2 에서는
			# 거미줄만, stage6 에서는 테트리서 빔/크리스탈만 발행된다. 새 스텝
			# 인덱스를 만들지 않으므로 WARMUP_DRAW_STEPS 와 형제 씰의 절대
			# 길이(GRT-035)를 건드리지 않는다.
			_prewarm_stage2_arachne_web_primitives()
			_prewarm_stage6_tetriser_beam_crystal_shader_states()
		28:
			_prewarm_stage3_alice_mirror_field_shader()
		29:
			_prewarm_tower_reward_upgrade_success_flame_shader()
		30:
			_prewarm_tower_guardian_spring_ritual_shader_states()
		31:
			_prewarm_pillar_orb_liquid_shader_states()
		32:
			_prewarm_commando_firearm_rainbow_shader_state()
		33:
			_prewarm_tower_route_collision_fx_shader()
		34:
			_prewarm_boss_hit_flash_shader()
		35:
			_prewarm_hud_orb_dent_shader_state()
			_prewarm_foul_whistle_reversal_shader_state()
			_prewarm_instant_kill_shader_state()
			_prewarm_lingpet_wild_roar_shader_state()


func _prewarm_hud_orb_dent_shader_state() -> void:
	if _hud_orb_dent_fx_host == null or not is_instance_valid(_hud_orb_dent_fx_host):
		return
	if not _hud_orb_dent_fx_host.has_method("sync_state"):
		return
	# 눌림 + 링 파동 + 스플래시 분기를 한 번에 발행한다(오프스크린 부모 modulate 상속).
	_hud_orb_dent_fx_host.sync_state({
		"active": true,
		"view_size": Vector2(256.0, 160.0),
		"game_offset": Vector2.ZERO,
		"render_scale": 0.25,
		"orb_center_field": Vector2(147.0, 650.0),
		"orb_radius_field": 55.0,
		"obstacle_id": "player_gauge",
		"normal": Vector2(0.8, -0.6),
		"depth_field": 9.0,
		"max_depth_field": 12.0,
		"ripple_amp_field": 2.0,
		"ripple_phase": 1.0,
		"strength": 1.0,
		"ball_copy": {},
		"splash_serial": 1,
		"elapsed_sec": 0.5,
	}, true)


func _prewarm_runtime_perk_hud_activation_shader_state() -> void:
	if (
		_runtime_perk_activation_fx_host == null
		or not is_instance_valid(_runtime_perk_activation_fx_host)
	):
		return
	_runtime_perk_activation_fx_host.prewarm_pipeline_for_boot(
		Rect2(Vector2(24.0, 24.0), Vector2(52.0, 52.0))
	)


func _prepare_runtime_perk_hud_activation_host() -> void:
	if not preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd").PERK_HUD_STRIP_ENABLED:
		return
	_runtime_perk_activation_fx_host = RuntimePerkHudActivationFxHost.new()
	_runtime_perk_activation_fx_host.name = "RuntimePerkActivationFxHost_pso"
	add_child(_runtime_perk_activation_fx_host)
	_runtime_perk_activation_fx_host.prepare()


func _prewarm_perk_fusion_spellbreaker_ward_shader_state() -> void:
	if _perk_fusion_ward_fx_host == null or not is_instance_valid(_perk_fusion_ward_fx_host):
		return
	# 발동 프레임과 패링 프레임 두 상태를 모두 발행해야 파열 유니폼 분기까지
	# 컴파일된다. 오프스크린 부모의 modulate 0.01 을 물려받아 화면에 안 보인다.
	var warm_state := {
		"active": true,
		"screen_pos": Vector2(120.0, 120.0),
		"clip_position": Vector2.ZERO,
		"clip_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"ward_radius": 74.0,
		"elapsed_seconds": 0.35,
		"spin": 0.35,
		"intensity": 1.0,
		"activation_serial": 1,
		"parry_serial": 0,
		"static_lod": false,
	}
	_perk_fusion_ward_fx_host.sync_state(warm_state, true)
	warm_state["parry_serial"] = 1
	warm_state["elapsed_seconds"] = 0.52
	_perk_fusion_ward_fx_host.sync_state(warm_state, true)
	_perk_fusion_ward_fx_host.reset_host()


func _prewarm_perk_fusion_reverb_shader_state() -> void:
	if _perk_fusion_reverb_fx_host == null or not is_instance_valid(_perk_fusion_reverb_fx_host):
		return
	# 발동 프레임(플래시·버스트) 과 상시 프레임(잔상·음파) 두 상태를 발행해야
	# 잔상 ADD 쿼드와 파티클 두 겹, 셰이더 core_heat 분기까지 컴파일된다.
	var warm_echo := {
		"id": 1,
		"center": Vector2(112.0, 120.0),
		"size": Vector2(155.0, 50.0),
		"direction": Vector2.RIGHT,
		"age_sec": 0.12,
	}
	var warm_state := {
		"active": true,
		"screen_pos": Vector2(120.0, 120.0),
		"clip_position": Vector2.ZERO,
		"clip_size": Vector2(760.0, 750.0),
		"render_scale": 1.0,
		"shake_offset": Vector2.ZERO,
		"player_center": Vector2(120.0, 120.0),
		"player_size": Vector2(155.0, 50.0),
		"move_direction": Vector2.RIGHT,
		"move_ratio": 0.6,
		"phase_sec": 0.05,
		"flash_ratio": 0.9,
		"remaining_sec": 2.9,
		"intensity": 1.0,
		"trigger_serial": 1,
		"echoes": [warm_echo],
		"echo_lifetime_sec": 0.44,
		"static_lod": false,
	}
	_perk_fusion_reverb_fx_host.sync_state(warm_state, true)
	warm_state["flash_ratio"] = 0.0
	warm_state["phase_sec"] = 1.2
	warm_state["remaining_sec"] = 0.2
	_perk_fusion_reverb_fx_host.sync_state(warm_state, true)
	_perk_fusion_reverb_fx_host.reset_host()


func _prewarm_viper_wall_leap_body_heat_shader() -> void:
	var hover_left: Texture2D = _get_texture(VIPER_HOVER_LEFT_PATH)
	if hover_left == null:
		return
	var previous_material: Material = material
	var heat_material := ShaderMaterial.new()
	heat_material.shader = ViperWallLeapBodyHeatShader
	heat_material.set_shader_parameter("body_heat_ratio", 1.0)
	heat_material.set_shader_parameter("white_hot_start_ratio", 0.78)
	material = heat_material
	draw_texture_rect_region(
		hover_left,
		Rect2(Vector2(510.0, 0.0), Vector2(160.0, 160.0)),
		Rect2(Vector2.ZERO, Vector2(160.0, 160.0)),
		Color.WHITE,
		false,
		true
	)
	material = previous_material


func _prewarm_stage3_teddy_shader_states() -> void:
	if stage_id != 3 or _stage3_teddy_skill_fx_host == null:
		return
	if not is_instance_valid(_stage3_teddy_skill_fx_host):
		return
	_stage3_teddy_skill_fx_host.sync_effect({
		"stage_boss_variant": "teddy_bear",
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"stage3_teddy_cotton_throw_windup_ratio": 0.65,
		"stage3_teddy_cotton_projectiles": [],
	})


# 홍련(stage5) 전용 화염 셰이더. charge / trail / burst 세 호스트가 같은
# Shader 인스턴스를 공유하므로 여기서 한 번만 발행하면 세 단계의 PSO 가
# 전부 굽힌다. 프리셋은 유니폼 테이블일 뿐이라 재컴파일을 만들지 않는다.
func _prewarm_stage5_hongryun_flame_shader() -> void:
	if stage_id != 5:
		return
	var previous_material: Material = material
	var flame_material := ShaderMaterial.new()
	flame_material.shader = Stage5HongryunFlameShader
	flame_material.set_shader_parameter("elapsed", 1.0)
	flame_material.set_shader_parameter("intensity", 1.0)
	material = flame_material
	draw_rect(Rect2(Vector2(896.0, 0.0), Vector2(96.0, 96.0)), Color.WHITE)
	material = previous_material


func _prewarm_stage2_arachne_web_primitives() -> void:
	if stage_id != 2:
		return
	var center := Vector2(96.0, 96.0)
	var web_color := Color(0.92, 0.96, 1.0, 0.84)
	for ring_index in range(1, 4):
		draw_arc(center, 14.0 * ring_index, 0.0, TAU, 24, web_color, 2.0, true)
	for spoke_index in range(8):
		var direction := Vector2.RIGHT.rotated(TAU * float(spoke_index) / 8.0)
		draw_line(center, center + direction * 44.0, web_color, 2.0, true)
	draw_circle(center, 5.0, Color(0.78, 0.86, 0.94, 0.65))


func _prewarm_stage3_alice_mirror_field_shader() -> void:
	var previous_material: Material = material
	var mirror_material := ShaderMaterial.new()
	mirror_material.shader = Stage3AliceMirrorFieldShader
	mirror_material.set_shader_parameter("effect_phase", 17.0)
	mirror_material.set_shader_parameter("envelope", 1.0)
	mirror_material.set_shader_parameter("detail_scale", 1.0)
	material = mirror_material
	draw_rect(Rect2(Vector2(690.0, 0.0), Vector2(96.0, 96.0)), Color.WHITE)
	# 피드백22 CC: 경화수월은 유리 조각 셰이더도 같이 쓴다. 70초에 한 번 뜨는
	# 궁극기라 첫 발동에서 PSO 를 컴파일하면 그 프레임이 그대로 스톨이 된다.
	var glass_material := ShaderMaterial.new()
	glass_material.shader = Stage3AliceMirrorGlassShader
	glass_material.set_shader_parameter("elapsed", 1.0)
	glass_material.set_shader_parameter("envelope", 1.0)
	glass_material.set_shader_parameter("intensity", 1.0)
	glass_material.set_shader_parameter("detail_scale", 1.0)
	material = glass_material
	draw_rect(Rect2(Vector2(690.0, 96.0), Vector2(96.0, 96.0)), Color.WHITE)
	material = previous_material


# The upgrade-success card forge reads the screen (BackBufferCopy + screen
# texture), so its pipeline only compiles through a real host draw. Park one
# host under the offscreen prewarmer; it issues a single at-rest forge draw and
# stands down on its own (tower_reward_upgrade_success_fx_host.gd::warm_pipeline).
func _prewarm_tower_reward_upgrade_success_flame_shader() -> void:
	if _tower_reward_upgrade_success_fx_host == null or not is_instance_valid(_tower_reward_upgrade_success_fx_host):
		_tower_reward_upgrade_success_fx_host = TowerRewardUpgradeSuccessFxHost.new()
		_tower_reward_upgrade_success_fx_host.name = "TowerRewardUpgradeSuccessFxHost_pso"
		# The step runs inside _draw(), where the tree is locked for additions.
		call_deferred("add_child", _tower_reward_upgrade_success_fx_host)
	_tower_reward_upgrade_success_fx_host.call(
		"warm_pipeline",
		Rect2(Vector2(16.0, 16.0), Vector2(64.0, 76.0))
	)


# CF: 수호의 샘터 의식 FX 는 옥 장막 셰이더와 영혼 물살 셰이더를 함께 쓴다.
# 두 머티리얼 조합을 한 스텝에서 실제로 발행해 첫 의식 프레임이 드라이버
# 컴파일을 만나지 않게 한다.
func _prewarm_tower_guardian_spring_ritual_shader_states() -> void:
	var hover_left: Texture2D = _get_texture(VIPER_HOVER_LEFT_PATH)
	if hover_left == null:
		return
	var previous_material: Material = material
	var veil_material := ShaderMaterial.new()
	veil_material.shader = TowerSpringJadeVeilShader
	veil_material.set_shader_parameter("elapsed", 3.0)
	veil_material.set_shader_parameter("envelope", 1.0)
	veil_material.set_shader_parameter("surge", 1.0)
	veil_material.set_shader_parameter("core_clear_strength", 0.62)
	veil_material.set_shader_parameter("detail_scale", 1.0)
	material = veil_material
	draw_texture_rect_region(
		hover_left,
		Rect2(Vector2(900.0, 0.0), Vector2(96.0, 96.0)),
		Rect2(Vector2.ZERO, Vector2(96.0, 96.0)),
		Color.WHITE,
		false,
		true
	)
	var current_material := ShaderMaterial.new()
	current_material.shader = TowerSpringSoulCurrentShader
	current_material.set_shader_parameter("elapsed", 3.0)
	current_material.set_shader_parameter("envelope", 1.0)
	current_material.set_shader_parameter("intensity", 1.0)
	current_material.set_shader_parameter("head_bias", 0.5)
	material = current_material
	draw_texture_rect_region(
		hover_left,
		Rect2(Vector2(1000.0, 0.0), Vector2(96.0, 96.0)),
		Rect2(Vector2.ZERO, Vector2(96.0, 96.0)),
		Color.WHITE,
		false,
		true
	)
	for light_shader: Shader in [TowerSpringParticleClipShader, TowerSpringPrayerBlessingShader, EmberVictoryLightShader, BossSoulDissolveShader, BossSoulLightShader, PandoraPearlSweepShader]:
		var light_material := ShaderMaterial.new()
		light_material.shader = light_shader
		material = light_material
		draw_texture_rect_region(hover_left, Rect2(1100, 0, 96, 96), Rect2(0, 0, 96, 96), Color.WHITE, false, true)
	material = previous_material


func _run_hwangyeok_retained_draw_step() -> void:
	var cache_status := PlazaAssetLoader.get_building_prewarm_status(
		PlazaAssetLoader.HWANGYEOK_BUILDING_ASSET_SET_ID
	)
	if not bool(cache_status.get("complete", false)):
		_hwangyeok_gpu_prewarm_last_rejection_reason = "texture_cache_incomplete"
		return
	PlazaAssetLoader.invalidate_hwangyeok_building_specs_cache()
	var specs := PlazaAssetLoader.build_hwangyeok_building_specs(1, 1, true)
	if specs.size() != 7:
		_hwangyeok_gpu_prewarm_last_rejection_reason = "incomplete_building_roster"
		return
	if not _hwangyeok_specs_use_current_cached_textures(specs):
		_hwangyeok_gpu_prewarm_last_rejection_reason = "spec_texture_identity_mismatch"
		return
	var render_specs: Array[Dictionary] = []
	for source_spec in specs:
		var render_spec := source_spec.duplicate(true)
		# A SubViewport owns an independent canvas, so the main prewarmer's
		# -100000 transform cannot trigger canvas culling. Overlay the seven
		# authored sprites inside one bounded target: every unique 3-layer texture
		# is issued while the target stays invisible to the live window.
		render_spec["visual_rect"] = HWANGYEOK_RENDER_RECT
		render_specs.append(render_spec)
	if _hwangyeok_render_viewport == null:
		_hwangyeok_render_viewport = SubViewport.new()
		_hwangyeok_render_viewport.name = "HwangyeokRenderTarget_pso"
		_hwangyeok_render_viewport.size = HWANGYEOK_RENDER_TARGET_SIZE
		_hwangyeok_render_viewport.disable_3d = true
		_hwangyeok_render_viewport.transparent_bg = true
		_hwangyeok_render_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		_hwangyeok_render_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_hwangyeok_render_viewport)
	if _hwangyeok_map_world_host == null:
		_hwangyeok_map_world_host = PlazaMapWorldHost.new()
		_hwangyeok_map_world_host.name = "HwangyeokMapWorldHost_pso"
		_hwangyeok_render_viewport.add_child(_hwangyeok_map_world_host)
	var synced: bool = bool(_hwangyeok_map_world_host.sync_state({
		"render_size": Vector2(HWANGYEOK_RENDER_TARGET_SIZE),
		"game_size": Vector2(HWANGYEOK_RENDER_TARGET_SIZE),
		"render_scale": 1.0,
		"ticks_msec": 1000,
		"building_specs": render_specs,
		"camera_x": 0.0,
		"building_baseline_y": HWANGYEOK_RENDER_RECT.end.y,
		"draw_opaque_fill": false,
		"render_background": false,
	}, true))
	if not synced:
		_hwangyeok_gpu_prewarm_last_rejection_reason = "retained_host_sync_rejected"
		return
	var statuses: Array[Dictionary] = _hwangyeok_map_world_host.get_building_layer_statuses()
	if statuses.size() != 7:
		_hwangyeok_gpu_prewarm_last_rejection_reason = "retained_visual_count_mismatch"
		return
	var drawn_layer_count := 0
	var in_bounds_layer_count := 0
	var render_bounds := Rect2(Vector2.ZERO, Vector2(HWANGYEOK_RENDER_TARGET_SIZE))
	for status in statuses:
		if (
			not bool(status.get("base_visible", false))
			or not bool(status.get("sign_visible", false))
			or not bool(status.get("window_visible", false))
			or int(status.get("base_bound_blend_mode", -1)) != CanvasItemMaterial.BLEND_MODE_MIX
			or int(status.get("sign_bound_blend_mode", -1)) != CanvasItemMaterial.BLEND_MODE_ADD
			or int(status.get("window_bound_blend_mode", -1)) != CanvasItemMaterial.BLEND_MODE_ADD
		):
			_hwangyeok_gpu_prewarm_last_rejection_reason = "retained_layer_contract_mismatch"
			return
		drawn_layer_count += 3
		for rect_key in ["base_render_rect", "sign_render_rect", "window_render_rect"]:
			var layer_rect: Rect2 = status.get(rect_key, Rect2())
			if (
				layer_rect.size.x > 0.0
				and layer_rect.size.y > 0.0
				and render_bounds.encloses(layer_rect)
			):
				in_bounds_layer_count += 1
	_hwangyeok_drawn_layer_count = drawn_layer_count
	_hwangyeok_in_bounds_layer_count = in_bounds_layer_count
	_hwangyeok_retained_draw_issued = (
		drawn_layer_count == HWANGYEOK_LAYER_COUNT
		and in_bounds_layer_count == HWANGYEOK_LAYER_COUNT
	)
	_hwangyeok_gpu_prewarm_last_rejection_reason = (
		"awaiting_post_draw_flush" if _hwangyeok_retained_draw_issued else "retained_layer_count_mismatch"
	)


func _hwangyeok_specs_use_current_cached_textures(specs: Array[Dictionary]) -> bool:
	var bindings := [
		["base", "base_texture"],
		["sign_emissive", "sign_texture"],
		["window_glow_mask", "window_texture"],
	]
	for spec in specs:
		var manifest := PlazaAssetLoader.load_manifest(str(spec.get("manifest_path", "")))
		var layers_value: Variant = manifest.get("layers", {})
		if not (layers_value is Dictionary):
			return false
		var layers := layers_value as Dictionary
		for binding in bindings:
			var layer_value: Variant = layers.get(str(binding[0]), {})
			if not (layer_value is Dictionary):
				return false
			var path := str((layer_value as Dictionary).get("res_path", ""))
			var cached_texture := ProjectResourceLoader.get_cached_texture(path)
			var spec_texture_value: Variant = spec.get(str(binding[1]), null)
			if cached_texture == null or not (spec_texture_value is Texture2D):
				return false
			if (spec_texture_value as Texture2D).get_instance_id() != cached_texture.get_instance_id():
				return false
	return true


func _on_hwangyeok_frame_post_draw() -> void:
	if not _hwangyeok_only or not _hwangyeok_retained_draw_issued:
		return
	_hwangyeok_post_draw_flush_count += 1
	if _hwangyeok_post_draw_flush_count < POST_WARMUP_FLUSH_FRAMES:
		return
	_hwangyeok_gpu_prewarm_drawn_layer_count = _hwangyeok_drawn_layer_count
	_hwangyeok_gpu_prewarm_post_draw_flush_count = _hwangyeok_post_draw_flush_count
	_hwangyeok_gpu_prewarm_in_bounds_layer_count = _hwangyeok_in_bounds_layer_count
	_hwangyeok_gpu_prewarm_texture_instance_ids = _capture_hwangyeok_texture_instance_ids()
	_hwangyeok_gpu_prewarm_complete = (
		_hwangyeok_gpu_prewarm_drawn_layer_count == HWANGYEOK_LAYER_COUNT
		and _hwangyeok_gpu_prewarm_in_bounds_layer_count == HWANGYEOK_LAYER_COUNT
		and _hwangyeok_gpu_prewarm_post_draw_flush_count >= POST_WARMUP_FLUSH_FRAMES
		and _hwangyeok_gpu_prewarm_texture_instance_ids.size() == HWANGYEOK_LAYER_COUNT
		and _hwangyeok_sealed_texture_identities_match()
	)
	_hwangyeok_gpu_prewarm_last_rejection_reason = "" if _hwangyeok_gpu_prewarm_complete else "flush_contract_mismatch"
	queue_free()


# Issue the same texture draw calls the air-strike / paddle-hit feedback path
# uses so Vulkan compiles the textured-quad PSOs (with the additive blend
# behaviour the cache helpers route through `draw_texture_rect`).
func _prewarm_impact_textures() -> void:
	ImpactFlareTextureCache.draw_burst(self, Vector2.ZERO, 40.0, Color.WHITE, 0.5)
	ImpactFlareTextureCache.draw_glow(self, Vector2.ZERO, 30.0, Color.WHITE, 0.5)
	ImpactFlareTextureCache.draw_sparkle(self, Vector2.ZERO, 25.0, Color.WHITE, 0.5)
	ImpactShockwaveTextureCache.draw_full_ring(self, Vector2.ZERO, 30.0, Color.WHITE, 0.5)


func _prewarm_energy_ball_textures() -> void:
	var center := Vector2(96.0, 48.0)
	ImpactFlareTextureCache.draw_glow(self, center + Vector2(-48.0, 0.0), 30.0, Color(0.60, 0.90, 1.0, 1.0), 0.24)
	EnergyBallTextureCache.draw_core(self, center, 28.0, Color(0.76, 0.96, 1.0, 1.0), 0.72)
	EnergyBallTextureCache.draw_core(self, center + Vector2(72.0, 0.0), 18.0, Color.WHITE, 0.65)
	EnergyBallTextureCache.draw_highlight(self, center + Vector2(132.0, -8.0), 12.0, Color.WHITE, 0.55)
	EnergyBallTextureCache.draw_saturn_ring(
		self,
		center + Vector2(200.0, 0.0),
		34.0,
		deg_to_rad(18.0),
		0.90,
		Color(0.70, 0.92, 1.0, 1.0),
		0.34,
		false
	)
	EnergyBallTextureCache.draw_saturn_ring(
		self,
		center + Vector2(290.0, 0.0),
		38.0,
		deg_to_rad(-28.0),
		1.05,
		Color(0.94, 0.72, 1.0, 1.0),
		0.42,
		true
	)
	ImpactFlareTextureCache.draw_sparkle(self, center + Vector2(380.0, 0.0), 14.0, Color.WHITE, 0.40)


# Mirror the runtime hover-sheet draw: `draw_texture_rect_region` with the
# 160x160 chibi cell. The exact rect doesn't matter for PSO caching - only
# the (texture format, blend mode, vertex layout) triple does.
func _prewarm_viper_hover_sheet() -> void:
	var cell := Rect2(Vector2.ZERO, Vector2(160.0, 160.0))
	var hover_left: Texture2D = _get_texture(VIPER_HOVER_LEFT_PATH)
	if hover_left != null:
		draw_texture_rect_region(hover_left, cell, cell)
	var hover_right: Texture2D = _get_texture(VIPER_HOVER_RIGHT_PATH)
	if hover_right != null:
		draw_texture_rect_region(
			hover_right,
			Rect2(Vector2(170.0, 0.0), Vector2(160.0, 160.0)),
			cell
		)


func _prewarm_character_topdown_rim_shader() -> void:
	var hover_left: Texture2D = _get_texture(VIPER_HOVER_LEFT_PATH)
	if hover_left == null:
		return
	var previous_material: Material = material
	var rim_material := ShaderMaterial.new()
	rim_material.shader = CharacterTopdownRimShader
	rim_material.set_shader_parameter("rim_intensity", 0.65)
	rim_material.set_shader_parameter("rim_color", Color(0.85, 0.95, 1.0, 1.0))
	rim_material.set_shader_parameter("rim_offset_px", 2.0)
	rim_material.set_shader_parameter("sprite_pixel_size", Vector2(
		max(1.0, float(hover_left.get_width())),
		max(1.0, float(hover_left.get_height()))
	))
	material = rim_material
	draw_texture_rect_region(
		hover_left,
		Rect2(Vector2(340.0, 0.0), Vector2(160.0, 160.0)),
		Rect2(Vector2.ZERO, Vector2(160.0, 160.0)),
		Color.WHITE,
		false,
		true
	)
	material = previous_material


# Pillar overlay showed `draw.pillar_overlay.total max=134 ms` on the first
# frame and `avg=2.71 ms` after caching. The HUD reaches every primitive
# class - filled rect, outlined rect, filled circle, arc, polyline - so
# cover each so the HUD's first real-gameplay frame doesn't recompile them.
func _prewarm_pillar_overlay_primitives() -> void:
	_prewarm_pillar_hud_primitives()
	var gauge_frame := _get_texture(BattleResources.GAUGE_ORB_FRAME_TEXTURE_PATH)
	var gauge_ornament := _get_texture(BattleResources.GAUGE_ORB_KI_JADE_ORNAMENT_TEXTURE_PATH)
	var dash_frame := _get_texture(BattleResources.DASH_TOKEN_FRAME_TEXTURE_PATH)
	var dash_bell_cell := _get_texture(BattleResources.DASH_TOKEN_BELL_CELL_TEXTURE_PATH)
	var skill_frame := _get_texture(BattleResources.SKILL_ORB_FRAME_TEXTURE_PATH)
	for optional_path in [BattleResources.SMASHER_WIDE_SKILL_CLUSTER_FRAME_TEXTURE_PATH, BattleResources.VIPER_WIDE_SKILL_CLUSTER_FRAME_TEXTURE_PATH]:
		var optional_frame := _get_texture(optional_path)
		if optional_frame != null:
			draw_texture_rect(optional_frame, Rect2(70, 150, 170, 40), false)
	var skill_cluster_frame := _get_texture(BattleResources.VIPER_SKILL_CLUSTER_FRAME_TEXTURE_PATH)
	if skill_frame != null:
		draw_texture_rect(skill_frame, Rect2(0.0, 150.0, 60.0, 60.0), false, Color(1.0, 1.0, 1.0, 0.90))
	if skill_cluster_frame != null:
		draw_texture_rect(skill_cluster_frame, Rect2(70.0, 150.0, 170.0, 40.0), false, Color(1.0, 1.0, 1.0, 0.86))
	_status_orb_renderer.draw_gauge_orb(
		self,
		Vector2(60.0, 250.0),
		38.0,
		1.35,
		1.0,
		{
			"pillar_drawer": _pillar_drawer,
			"gauge_value": 500.0,
			"gauge_max": 500.0,
			"flash_timer": 0.35,
			"flash_duration": 0.55,
			"frame_texture": gauge_frame,
			"ornament_texture": gauge_ornament,
			"frame_spin_angle": 24.0,
		}
	)
	_status_orb_renderer.draw_dash_orb(
		self,
		Vector2(170.0, 250.0),
		38.0,
		1.65,
		1.0,
		{
			"pillar_drawer": _pillar_drawer,
			"tokens": 1,
			"max_tokens": 3,
			"charge_progress": 0.66,
			"charge_timer": 20.0,
			"recharge_frames": 60.0,
			"flash_timer": 0.42,
			"flash_duration": 0.55,
			"dash_divider_anim_progress": 1.0,
			"dash_recovering": true,
			"boost_charging_active": true,
			"frame_texture": dash_frame,
			"bell_cell_texture": dash_bell_cell,
			"frame_spin_angle": -32.0,
		}
	)
	_status_orb_renderer.draw_dash_orb(
		self,
		Vector2(280.0, 250.0),
		38.0,
		1.85,
		1.0,
		{
			"pillar_drawer": _pillar_drawer,
			"tokens": 1,
			"max_tokens": 1,
			"charge_progress": 1.0,
			"charge_timer": 0.0,
			"recharge_frames": 1.0,
			"flash_timer": 0.0,
			"flash_duration": 0.55,
			"dash_divider_anim_progress": 1.0,
			"compact_fallback_frame": true,
			"show_half_label": false,
			"bell_cell_texture": dash_bell_cell,
			"glass_rim_color": Color(0.86, 0.56, 1.0, 1.0),
			"orb_outer_glow_color": Color(0.62, 0.26, 1.0, 1.0),
			"orb_metal_dark": Color(0.10, 0.06, 0.16, 1.0),
			"orb_metal_mid": Color(0.30, 0.20, 0.44, 1.0),
			"orb_metal_light": Color(0.62, 0.46, 0.78, 1.0),
			"orb_gem_core": Color(0.58, 0.20, 0.88, 1.0),
			"orb_background_outer": Color(0.08, 0.04, 0.14, 1.0),
			"orb_background_inner": Color(0.22, 0.11, 0.34, 1.0),
			"token_liquid_top": Color(0.72, 0.34, 1.0, 1.0),
			"token_liquid_bottom": Color(0.20, 0.08, 0.34, 1.0),
			"token_wave_glow": Color(0.92, 0.76, 1.0, 1.0),
			"token_inner_glow": Color(0.88, 0.64, 1.0, 1.0),
			"idle_ring_color": Color(0.78, 0.42, 1.0, 1.0),
		}
	)
	_prewarm_dash_token_boost_shader_states(dash_frame)


# Exercise the three live boost FX host shader paths so the GPU compiles each
# variant of dash_token_boost_ring.gdshader before the first real dash boost
# event. Without this, the first frame that triggers a refund / sector / half
# ready overlay would block on PSO compile and show as a frame hitch.
func _prewarm_dash_token_boost_shader_states(dash_frame: Texture2D) -> void:
	if _boost_fx_host == null or not _boost_fx_host.has_method("begin_frame"):
		return
	_boost_fx_host.begin_frame()
	# State A: rainbow refund only - mimics "boost charging pending dash refund"
	# (player just earned a free dash, refund is queued but the next token slot
	# is not yet actively filling).
	_status_orb_renderer.draw_dash_orb(
		self,
		Vector2(400.0, 250.0),
		38.0,
		2.0,
		1.0,
		{
			"pillar_drawer": _pillar_drawer,
			"tokens": 3,
			"max_tokens": 3,
			"charge_progress": 0.0,
			"charge_timer": 0.0,
			"recharge_frames": 60.0,
			"boost_charging_pending_dash_refund": true,
			"boost_fx_host": _boost_fx_host,
			"frame_texture": dash_frame,
		}
	)
	# State B: sector boost actively charging a specific token slot. Combines
	# sector_intensity + rainbow_intensity inside the shader.
	_status_orb_renderer.draw_dash_orb(
		self,
		Vector2(490.0, 250.0),
		38.0,
		2.1,
		1.0,
		{
			"pillar_drawer": _pillar_drawer,
			"tokens": 1,
			"max_tokens": 3,
			"charge_progress": 0.66,
			"charge_timer": 20.0,
			"recharge_frames": 60.0,
			"boost_charging_active": true,
			"boost_charging_token_index": 1,
			"boost_fx_host": _boost_fx_host,
			"frame_texture": dash_frame,
		}
	)
	# State C: half-ready blink (empty tokens, no recovery, HALF label gating
	# the inner pulse glow). Exercises the half_ready_intensity path.
	_status_orb_renderer.draw_dash_orb(
		self,
		Vector2(580.0, 250.0),
		38.0,
		2.2,
		1.0,
		{
			"pillar_drawer": _pillar_drawer,
			"tokens": 0,
			"max_tokens": 3,
			"charge_progress": 0.0,
			"charge_timer": 0.0,
			"recharge_frames": 60.0,
			"dash_recovering": false,
			"dash_stun_timer": 0.0,
			"dash_available_timer": 0.0,
			"dash_active": false,
			"show_half_label": true,
			"boost_fx_host": _boost_fx_host,
			"frame_texture": dash_frame,
		}
	)
	# State D: plasma ball recovery (dash mid-use / dash recovering). Exercises
	# the plasma_ball_intensity path which replaces the legacy CPU recovery
	# sparks + chain arcs + seal block.
	_status_orb_renderer.draw_dash_orb(
		self,
		Vector2(670.0, 250.0),
		38.0,
		2.3,
		1.0,
		{
			"pillar_drawer": _pillar_drawer,
			"tokens": 0,
			"max_tokens": 1,
			"charge_progress": 0.4,
			"charge_timer": 36.0,
			"recharge_frames": 60.0,
			"dash_recovering": true,
			"dash_stun_timer": 0.0,
			"dash_available_timer": 0.0,
			"dash_active": false,
			"show_half_label": false,
			"boost_fx_host": _boost_fx_host,
			"frame_texture": dash_frame,
		}
	)
	_boost_fx_host.end_frame()


func _prewarm_skill_icon_textures() -> void:
	var icon_paths: Array = []
	icon_paths.append_array(BattleResources.SMASHER_SKILL_ICON_PATHS.values())
	icon_paths.append_array(BattleResources.VIPER_SKILL_ICON_PATHS.values())
	icon_paths.append_array(BattleResources.COMMANDO_SKILL_ICON_PATHS.values())
	for index in range(icon_paths.size()):
		var texture := _get_texture(str(icon_paths[index]))
		if texture == null:
			continue
		var col: int = index % 10
		var row: int = int(float(index) / 10.0)
		draw_texture_rect(
			texture,
			Rect2(16.0 + float(col) * 28.0, 430.0 + float(row) * 28.0, 24.0, 24.0),
			false,
			Color(1.0, 1.0, 1.0, 0.82)
		)


func _prewarm_plaza_warp_pillar_shader_states() -> void:
	if _plaza_warp_fx_host == null or not is_instance_valid(_plaza_warp_fx_host):
		return
	if not _plaza_warp_fx_host.has_method("sync_state"):
		return
	_plaza_warp_fx_host.sync_state(
		[
			{
				"screen_pos": Vector2(40.0, 40.0),
				"progress": 0.50,
				"phase": "arrive",
				"strength": 1.0,
			},
			{
				"screen_pos": Vector2(134.0, 40.0),
				"progress": 0.50,
				"phase": "exit",
				"strength": 0.66,
			},
		],
		true
	)


func _prewarm_defeat_gem_shatter_shader_state() -> void:
	if _defeat_gem_shatter_fx_host == null or not is_instance_valid(_defeat_gem_shatter_fx_host):
		return
	if not _defeat_gem_shatter_fx_host.has_method("sync_state"):
		return
	_defeat_gem_shatter_fx_host.sync_state({
		"view_size": Vector2(1280.0, 720.0),
		"gem_center": Vector2(120.0, 72.0),
		"progress": 0.42,
		"elapsed": 0.84,
		"quality_scale": 1.0,
	}, true)


func _prewarm_defeat_color_restore_shader_state() -> void:
	if _defeat_color_restore_fx_host == null or not is_instance_valid(_defeat_color_restore_fx_host):
		return
	if not _defeat_color_restore_fx_host.has_method("sync_state"):
		return
	_defeat_color_restore_fx_host.sync_state({
		"active": true,
		"view_size_px": Vector2(128.0, 72.0),
		"center_px": Vector2(64.0, 36.0),
		"restore_radius_px": 18.0,
		"feather_px": 8.0,
		"desaturate_amount": 1.0,
		"quality_scale": 1.0,
	}, true)


func _prewarm_stage4_illusion_ripple_shader_state() -> void:
	if _stage4_illusion_ripple_fx_host == null or not is_instance_valid(_stage4_illusion_ripple_fx_host):
		return
	if not _stage4_illusion_ripple_fx_host.has_method("sync_state"):
		return
	_stage4_illusion_ripple_fx_host.sync_state({
		"active": true,
		"view_size_px": Vector2(128.0, 72.0),
		"timer_frames": 120.0,
		"duration_total": 240.0,
		"elapsed_sec": 1.0,
		"intensity_px": 12.0,
		"wave_freq_a": 9.0,
		"wave_freq_b": 17.0,
		"wave_speed": 2.2,
	}, true)


func _prewarm_stage4_awaken_aura_shader_state() -> void:
	if _stage4_awaken_aura_fx_host == null or not is_instance_valid(_stage4_awaken_aura_fx_host):
		return
	if not _stage4_awaken_aura_fx_host.has_method("sync_state"):
		return
	_stage4_awaken_aura_fx_host.sync_state({
		"active": true,
		"intensity": 1.0,
		"boss_center": Vector2(64.0, 44.0),
		"elapsed": 1.25,
		"enraged": false,
		"game_offset": Vector2.ZERO,
		"render_scale": 0.5,
	}, true)


func _prewarm_angel_blessing_modal_shader_state() -> void:
	if _angel_blessing_fx_host == null or not is_instance_valid(_angel_blessing_fx_host):
		return
	if not _angel_blessing_fx_host.has_method("sync_state"):
		return
	_angel_blessing_fx_host.sync_state({
		"modal_active": true,
		"modal_elapsed": 1.25,
		"active_modal": {
			"roll_result": {
				"rolled": true,
				"active_stage": 1,
				"roll_face": 3,
				"active_buff_ids": ["paddle_size", "gauge_max", "move_speed"],
			},
		},
		"absorption": {"active": false},
	}, Vector2(380.0, 690.0), {
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
	})


func _prewarm_angel_blessing_absorb_shader_state() -> void:
	if _angel_blessing_fx_host == null or not is_instance_valid(_angel_blessing_fx_host):
		return
	if not _angel_blessing_fx_host.has_method("sync_state"):
		return
	_angel_blessing_fx_host.sync_state({
		"modal_active": false,
		"absorption": {
			"active": true,
			"elapsed": 0.85,
			"glow_duration": 0.35,
			"trajectories": [
				{
					"index": 0,
					"buff_id": "paddle_size",
					"delay": 0.0,
					"travel_duration": 1.8,
					"arrival_time": 1.8,
				},
				{
					"index": 1,
					"buff_id": "gauge_max",
					"delay": 0.25,
					"travel_duration": 1.8,
					"arrival_time": 2.05,
				},
			],
		},
	}, Vector2(380.0, 690.0), {
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
	})


func _prewarm_pillar_hud_primitives() -> void:
	draw_rect(Rect2(0.0, 0.0, 40.0, 3.0), Color(0.25, 0.95, 1.0, 0.88))
	draw_rect(Rect2(0.0, 10.0, 40.0, 3.0), Color(1.0, 0.22, 0.18, 0.92))
	draw_rect(Rect2(50.0, 0.0, 40.0, 40.0), Color(0.02, 0.05, 0.08, 0.58))
	draw_rect(Rect2(50.0, 0.0, 40.0, 40.0), Color(0.30, 0.78, 1.0, 0.90), false, 2.0)
	draw_circle(Vector2(100.0, 20.0), 12.0, Color(0.35, 1.0, 1.0, 0.70))
	draw_circle(Vector2(120.0, 20.0), 8.0, Color(1.0, 0.84, 0.30, 0.82))
	draw_arc(Vector2(150.0, 20.0), 14.0, 0.0, PI * 1.5, 32, Color(0.78, 0.55, 1.0, 0.8), 3.0)
	draw_polyline(
		PackedVector2Array([
			Vector2(170.0, 0.0),
			Vector2(190.0, 40.0),
			Vector2(210.0, 0.0),
		]),
		Color.WHITE,
		1.5
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(225.0, 2.0),
			Vector2(255.0, 18.0),
			Vector2(244.0, 48.0),
			Vector2(214.0, 42.0),
		]),
		Color(1.0, 0.95, 0.65, 0.48)
	)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, Vector2(224.0, 84.0), "500/500", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color.WHITE)
		draw_string(font, Vector2(224.0, 104.0), "HALF", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10, Color(0.72, 0.76, 1.0, 0.82))


func _prewarm_stage2_leaf_primitives() -> void:
	var maple_points := PackedVector2Array()
	var center := Vector2(320.0, 220.0)
	var size := 13.0
	for idx in range(10):
		var angle: float = float(idx) * TAU / 10.0
		var radius: float = size * (1.15 if idx % 2 == 0 else 0.52)
		maple_points.append(center + Vector2(cos(angle), sin(angle)) * radius)
	draw_colored_polygon(maple_points, Color(0.02, 0.06, 0.02, 0.18))
	for idx in range(maple_points.size()):
		maple_points[idx] = maple_points[idx] - Vector2(2.0, 2.0)
	draw_colored_polygon(maple_points, Color(0.24, 0.66, 0.24, 0.88))
	draw_line(center + Vector2(-9.0, 0.0), center + Vector2(11.0, 0.0), Color(0.42, 0.82, 0.32, 0.66), 1.0, true)


func _prewarm_stage2_pillar_background_textures() -> void:
	var base := _get_texture(Stage2PillarAssets.BASE_TEXTURE_PATH)
	if base != null:
		draw_texture_rect(base, Rect2(0.0, 1560.0, 220.0, 180.0), false, Color(1.0, 1.0, 1.0, 0.72))
	var tree := _get_texture(Stage2PillarAssets.TREE_TEXTURE_PATH)
	if tree != null:
		draw_texture_rect_region(
			tree,
			Rect2(240.0, 1560.0, 86.0, 270.0),
			Stage2PillarAssets.TREE_SOURCE_REGION_DATA.get("left", Rect2()),
			Color(1.0, 1.0, 1.0, 0.72),
			false,
			true
		)
		draw_texture_rect_region(
			tree,
			Rect2(340.0, 1560.0, 86.0, 270.0),
			Stage2PillarAssets.TREE_SOURCE_REGION_DATA.get("right", Rect2()),
			Color(1.0, 1.0, 1.0, 0.72),
			false,
			true
		)
	var game_frame := _get_texture(Stage2PillarAssets.GAME_FRAME_TEXTURE_PATH)
	if game_frame != null:
		draw_texture_rect(game_frame, Rect2(450.0, 1560.0, 240.0, 140.0), false, Color(1.0, 1.0, 1.0, 0.72))
	var leaf := _get_texture(Stage2PillarAssets.LEAF_TEXTURE_PATH)
	if leaf != null:
		draw_texture_rect_region(
			leaf,
			Rect2(710.0, 1560.0, 70.0, 70.0),
			Stage2PillarAssets.LEAF_SOURCE_REGION_DATA[0],
			Color(1.0, 1.0, 1.0, 0.72),
			false,
			true
		)
	var rock := _get_texture(Stage2PillarAssets.ROCK_TEXTURE_PATH)
	if rock != null:
		draw_texture_rect_region(
			rock,
			Rect2(790.0, 1560.0, 64.0, 64.0),
			Stage2PillarAssets.ROCK_SOURCE_REGION_DATA[0],
			Color(1.0, 1.0, 1.0, 0.72),
			false,
			true
		)
	var debris := _get_texture(Stage2PillarAssets.ROCK_DEBRIS_TEXTURE_PATH)
	if debris != null:
		draw_texture_rect_region(
			debris,
			Rect2(870.0, 1560.0, 48.0, 48.0),
			Stage2PillarAssets.ROCK_DEBRIS_SOURCE_REGION_DATA[0],
			Color(1.0, 1.0, 1.0, 0.72),
			false,
			true
		)


func _prewarm_stage3_pillar_background_textures() -> void:
	var base := _get_texture(Stage3PillarBackground.BASE_TEXTURE_PATH)
	if base != null:
		draw_texture_rect(base, Rect2(0.0, 1860.0, 220.0, 180.0), false, Color(1.0, 1.0, 1.0, 0.72))
	var ambient := _get_texture(Stage3PillarBackground.AMBIENT_TEXTURE_PATH)
	if ambient != null:
		var regions: Array = Stage3PillarBackground.AMBIENT_SOURCE_REGIONS
		for idx in range(mini(4, regions.size())):
			var source: Rect2 = regions[idx]
			draw_texture_rect_region(
				ambient,
				Rect2(240.0 + float(idx) * 78.0, 1860.0, 66.0, 66.0),
				source,
				Color(1.0, 1.0, 1.0, 0.72),
				false,
				true
			)
	var center_frame := _get_texture(Stage3PillarBackground.CENTER_FRAME_TEXTURE_PATH)
	if center_frame != null:
		var window: Rect2 = Stage3PillarBackground.CENTER_FRAME_WINDOW_RECT
		var source_size: Vector2 = center_frame.get_size()
		var source_right: float = window.position.x + window.size.x
		var source_bottom: float = window.position.y + window.size.y
		var pieces: Array = [
			Rect2(0.0, 0.0, source_size.x, window.position.y),
			Rect2(0.0, window.position.y, window.position.x, window.size.y),
			Rect2(source_right, window.position.y, source_size.x - source_right, window.size.y),
			Rect2(0.0, source_bottom, source_size.x, source_size.y - source_bottom),
		]
		for idx in range(pieces.size()):
			var source: Rect2 = pieces[idx]
			if source.size.x <= 0.0 or source.size.y <= 0.0:
				continue
			draw_texture_rect_region(
				center_frame,
				Rect2(560.0 + float(idx) * 88.0, 1860.0, 80.0, 70.0),
				source,
				Color(1.0, 1.0, 1.0, 0.72),
				false,
				true
			)


# Exercise both common-starpoint shader branches (normal scrap palette and the
# star-detector cyan shimmer) so the GPU compiles each variant of
# starpoint_drop.gdshader before the first balloon / rock / menhera / bird
# scoring frame. Without this, the first starpoint drop in-game would block on
# PSO compile and show as a one-frame visual stutter.
func _prewarm_common_starpoint_drop_shader() -> void:
	if _starpoint_fx_host == null or not _starpoint_fx_host.has_method("begin_frame"):
		return
	_starpoint_fx_host.begin_frame()
	# State A: normal pink-palette drop with iridescent body shimmer + cross
	# sparkle rays (Stage 1/2/3 default). Exercises both the
	# iridescent_shimmer_intensity and sparkle_ray_intensity shader branches
	# that the live wiring turns on.
	_starpoint_fx_host.sync_drop({
		"pos": Vector2(60.0, 360.0),
		"size": 12.0,
		"life": 255.0,
		"rotation": 0.42,
		"glow_intensity": 1.0,
		"star_detector_bonus": false,
		"elapsed": 1.0,
		"glow_color": Color(1.0, 0.45, 0.74, 1.0),
		"fill_color": Color(1.0, 0.42, 0.78, 1.0),
		"outline_color": Color(1.0, 1.0, 0.0, 1.0),
		"iridescent_shimmer_intensity": 1.0,
		"sparkle_ray_intensity": 1.0,
	})
	# State B: star-detector bonus drop with cyan shimmer rim.
	_starpoint_fx_host.sync_drop({
		"pos": Vector2(160.0, 360.0),
		"size": 12.0,
		"life": 255.0,
		"rotation": 1.27,
		"glow_intensity": 1.0,
		"star_detector_bonus": true,
		"elapsed": 1.4,
		"glow_color": Color(0.30, 0.92, 1.0, 1.0),
		"fill_color": Color(0.16, 0.82, 1.0, 1.0),
		"outline_color": Color(1.0, 1.0, 1.0, 1.0),
	})
	# State C: Stage 4 gold-palette drop (different rgb path in shader uniforms).
	_starpoint_fx_host.sync_drop({
		"pos": Vector2(260.0, 360.0),
		"size": 12.0,
		"life": 255.0,
		"rotation": 2.11,
		"glow_intensity": 1.0,
		"star_detector_bonus": false,
		"elapsed": 1.8,
		"glow_color": Color(1.0, 0.64, 0.16, 1.0),
		"fill_color": Color(1.0, 0.68, 0.05, 1.0),
		"outline_color": Color(1.0, 0.98, 0.52, 1.0),
	})
	_starpoint_fx_host.end_frame()


func _prewarm_timer_stack_primitives() -> void:
	_timer_stack.begin_frame()
	_timer_stack.claim("pso_warmup_timer", true)
	_timer_stack.end_frame()
	var timer_rect := Rect2(0.0, 320.0, 160.0, 12.0)
	draw_rect(timer_rect.grow(2.0), Color(0.02, 0.04, 0.08, 0.72))
	draw_rect(timer_rect, Color(0.16, 0.32, 0.62, 0.88))
	draw_rect(Rect2(timer_rect.position, Vector2(timer_rect.size.x * 0.66, timer_rect.size.y)), Color(0.48, 0.86, 1.0, 0.96))
	draw_line(timer_rect.position + Vector2(0.0, 1.0), timer_rect.position + Vector2(timer_rect.size.x, 1.0), Color(1.0, 1.0, 1.0, 0.20), 1.0, true)
	draw_arc(timer_rect.get_center() + Vector2(timer_rect.size.x + 18.0, 0.0), 10.0, 0.0, TAU, 24, Color(0.56, 0.80, 1.0, 0.58), 2.0, true)
	var duration_frame := _get_texture(ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_PATH)
	if duration_frame != null:
		var duration_timer_rect := Rect2(
			timer_rect.position,
			ActiveItemTimerGaugeRenderer.LONG_BOOST_TIMER_BAR_SIZE
		)
		draw_rect(duration_timer_rect, ActiveItemTimerGaugeRenderer.DURATION_GAUGE_CHANNEL_BACKGROUND)
		draw_rect(
			Rect2(duration_timer_rect.position, Vector2(duration_timer_rect.size.x * 0.66, duration_timer_rect.size.y)),
			Color(0.48, 0.86, 1.0, 0.96)
		)
		var bar_destination: Rect2 = ActiveItemTimerGaugeRenderer.get_duration_gauge_bar_destination(
			duration_timer_rect
		)
		var collar_destination: Rect2 = ActiveItemTimerGaugeRenderer.get_duration_gauge_collar_destination(
			duration_timer_rect
		)
		draw_texture_rect_region(
			duration_frame,
			bar_destination,
			ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_BAR_SOURCE_RECT,
			Color.WHITE,
			false,
			true
		)
		draw_texture_rect_region(
			duration_frame,
			collar_destination,
			ActiveItemTimerGaugeRenderer.DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT,
			Color.WHITE,
			false,
			true
		)


func _prewarm_weather_primitives() -> void:
	_weather_renderer.prewarm_assets()
	for weather_type in ["fire", "ice", "rain", "hail", "sand", "breeze", "gust"]:
		_weather_state.weather_type = str(weather_type)
		_weather_renderer.draw(_weather_state, self, Vector2(0.0, 360.0))


func _prewarm_playfield_primitives() -> void:
	var background := _get_texture(BattleResources.STAGE1_CENTER_BACKGROUND_PATH)
	var border := _get_texture(BattleResources.STAGE1_CENTER_BORDER_PATH)
	var ball := _get_texture(BattleResources.PINGPONG_BALL_TEXTURE_PATH)
	var player_sheet := _get_texture(BattleResources.VIPER_PLAYER_WALK_RIGHT_SHEET_PATH)
	if background != null:
		draw_texture_rect(background, Rect2(0.0, 1120.0, 120.0, 118.0), false)
	if border != null:
		draw_texture_rect(border, Rect2(130.0, 1120.0, 120.0, 118.0), false)
	if ball != null:
		draw_texture_rect(ball, Rect2(260.0, 1120.0, 32.0, 32.0), false, Color(1.0, 1.0, 1.0, 0.92))
	if player_sheet != null:
		draw_texture_rect_region(
			player_sheet,
			Rect2(304.0, 1120.0, 80.0, 80.0),
			Rect2(0.0, 0.0, 160.0, 160.0),
			Color(0.72, 0.92, 1.0, 0.48),
			false,
			true
		)
	draw_rect(Rect2(0.0, 1250.0, 160.0, 100.0), Color(0.28, 0.26, 0.24, 1.0))
	draw_rect(Rect2(0.0, 1250.0, 160.0, 100.0), Color(0.92, 0.78, 0.34, 0.62), false, 2.0)
	draw_line(Vector2(0.0, 1300.0), Vector2(160.0, 1300.0), Color(0.92, 0.78, 0.34, 0.50), 3.0, true)
	draw_arc(Vector2(80.0, 1300.0), 28.0, 0.0, TAU, 48, Color(0.92, 0.78, 0.34, 0.54), 3.0, true)
	draw_circle(Vector2(80.0, 1300.0), 5.0, Color(1.0, 0.90, 0.46, 0.70))
	if ball != null:
		draw_polygon(
			PackedVector2Array([
				Vector2(190.0, 1250.0),
				Vector2(240.0, 1250.0),
				Vector2(240.0, 1300.0),
				Vector2(190.0, 1300.0),
			]),
			PackedColorArray([
				Color.WHITE,
				Color(0.78, 0.92, 1.0, 1.0),
				Color(0.55, 0.72, 1.0, 1.0),
				Color(0.88, 1.0, 1.0, 1.0),
			]),
			PackedVector2Array([
				Vector2(0.0, 0.0),
				Vector2(1.0, 0.0),
				Vector2(1.0, 1.0),
				Vector2(0.0, 1.0),
			]),
			ball
		)
	var ellipse_transform := Transform2D(Vector2(32.0, 0.0), Vector2(0.0, 9.0), Vector2(330.0, 1260.0))
	draw_mesh(
		ActiveItemThrowMolotovRenderer._get_filled_ellipse_mesh(),
		null,
		ellipse_transform,
		Color(1.0, 0.92, 0.20, 0.32)
	)
	# 화염 지대(열화병/화조뢰/용염토식) 불꽃 본체 셰이더. 첫 착탄 프레임에서
	# PSO 를 컴파일하면 그 프레임이 스톨이 된다. MIX 프리셋 유니폼은 호스트가
	# 소유하므로 여기서는 셰이더 기본값으로 쿼드 한 장만 그린다.
	var previous_material: Material = material
	var flame_material := ShaderMaterial.new()
	flame_material.shader = FireZoneFlameShader
	flame_material.set_shader_parameter("elapsed", 1.0)
	flame_material.set_shader_parameter("life", 1.0)
	material = flame_material
	draw_rect(Rect2(Vector2(400.0, 1250.0), Vector2(96.0, 64.0)), Color.WHITE)
	material = previous_material


func _prewarm_stage7_akamu_pillar_field_textures() -> void:
	_stage7_art_texture_draws_issued = 0
	var texture_paths: Array[String] = [
		Stage7AkamuPillarBackground.BASE_TEXTURE_PATH,
		Stage7AkamuPillarBackground.FIELD_TEXTURE_PATH,
		Stage7AkamuPillarBackground.MOTION_TEXTURE_PATH,
		Stage7AkamuPillarBackground.REACTIVE_TEXTURE_PATH,
	]
	for texture_index in range(texture_paths.size()):
		var texture := _get_texture(texture_paths[texture_index])
		if texture == null:
			continue
		draw_texture_rect(
			texture,
			Rect2(float(texture_index) * 96.0, 1860.0, 88.0, 88.0),
			false,
			Color(1.0, 1.0, 1.0, 0.72)
		)
		_stage7_art_texture_draws_issued += 1


# Stage 7 아카무 잔상 레인. 세 채널(홀로그램 몸통 MIX / 잔상 리본·웨이크 ADD /
# 분신 몸통 + 접지 발광)을 한 프레임에 오프스크린으로 발행해 두 셰이더와
# Line2D 리본, 파티클 PSO 를 전부 컴파일시킨다. 부모가 오프스크린이라 화면에
# 픽셀이 나가지 않는다.
func _prewarm_stage7_akamu_afterimage_shader_states() -> void:
	if stage_id != 7:
		return
	if (
		_stage7_akamu_afterimage_fx_host == null
		or not is_instance_valid(_stage7_akamu_afterimage_fx_host)
		or not _stage7_akamu_afterimage_fx_host.has_method("sync_state")
	):
		return
	var warm_texture := _get_texture(Stage7AkamuPillarBackground.BASE_TEXTURE_PATH)
	if warm_texture == null:
		return
	var warm_region := Rect2(
		Vector2.ZERO,
		Vector2(minf(96.0, warm_texture.get_width()), minf(96.0, warm_texture.get_height()))
	)
	if warm_region.size.x <= 0.0 or warm_region.size.y <= 0.0:
		return
	var ghost_entry := {
		"kind": "escape",
		"index": 0,
		"center": Vector2(320.0, 300.0),
		"size": Vector2(100.0, 40.0),
		"visual_scale": 0.6,
		"alpha": 0.7,
		"progress": 0.8,
		"delay_remaining_sec": 0.0,
	}
	_stage7_akamu_afterimage_fx_host.sync_state(
		{
			"game_offset": OFFSCREEN_POSITION,
			"render_scale": 1.0,
			"shake_offset": Vector2.ZERO,
			"elapsed_sec": 0.5,
			"ghost_texture": warm_texture,
			"ghost_region": warm_region,
			"superspeed_active": true,
			"dash_direction": 1,
			"dash_center": Vector2(380.0, 120.0),
			"trails": [
				{"center": Vector2(300.0, 120.0), "alpha": 0.7},
				{"center": Vector2(340.0, 120.0), "alpha": 0.7},
				{"center": Vector2(380.0, 120.0), "alpha": 0.7},
			],
			"superspeed_ghosts": [ghost_entry],
			"escape_ghosts": [ghost_entry],
			"hologram": {
				"active": true,
				"center": Vector2(400.0, 220.0),
				"size": Vector2(100.0, 40.0),
				"visual_scale": 0.6,
				"alpha": 0.7,
				"remaining_sec": 0.2,
				"total_sec": 0.8,
			},
			"clones": [
				{
					"id": 0,
					"center": Vector2(240.0, 420.0),
					"size": Vector2(110.0, 96.0),
					"alpha": 0.7,
					"phase": "dying",
					"death_progress": 0.4,
					"emerge_progress": 1.0,
					"golden": false,
					"hop_offset": 0.0,
				},
				{
					"id": 1,
					"center": Vector2(480.0, 420.0),
					"size": Vector2(110.0, 96.0),
					"alpha": 0.7,
					"phase": "emerging",
					"death_progress": 0.0,
					"emerge_progress": 0.5,
					"golden": true,
					"hop_offset": 0.0,
				},
			],
		},
		true
	)


func _prewarm_stage1_result_pose_textures() -> void:
	_prewarm_cached_texture_region(
		BattleResources.SMASHER_VICTORY_SHEET_PATH,
		Rect2(0.0, 0.0, 160.0, 160.0),
		Rect2(0.0, 2080.0, 160.0, 160.0)
	)
	_prewarm_cached_texture_region(
		BattleResources.SMASHER_DEFEAT_SHEET_PATH,
		Rect2(0.0, 0.0, 160.0, 160.0),
		Rect2(170.0, 2080.0, 160.0, 160.0)
	)
	_prewarm_cached_texture_region(
		BattleResources.VIPER_VICTORY_SHEET_PATH,
		Rect2(0.0, 0.0, 160.0, 160.0),
		Rect2(340.0, 2080.0, 160.0, 160.0)
	)
	_prewarm_cached_texture_region(
		BattleResources.VIPER_DEFEAT_SHEET_PATH,
		Rect2(0.0, 0.0, 160.0, 160.0),
		Rect2(510.0, 2080.0, 160.0, 160.0)
	)
	_prewarm_cached_texture_region(
		BattleResources.DALJI_BOSS_VICTORY_PATH,
		Rect2(0.0, 0.0, 384.0, 512.0),
		Rect2(0.0, 2250.0, 96.0, 112.0)
	)
	_prewarm_cached_texture_region(
		BattleResources.DALJI_BOSS_DEFEAT_PATH,
		Rect2(0.0, 0.0, 384.0, 512.0),
		Rect2(106.0, 2250.0, 96.0, 112.0)
	)


# Force the first textured-quad PSO compile + VRAM upload of the large skill
# cut-in sheets offscreen at boot, so the first real Power Smashing / Ghost
# Smashing / Phantom Kick freeze does not stall on the cut-in sheet's first
# draw_texture_rect_region. The selected-character cut-in host asset prewarm
# (stage-runtime common step 6) runs and fully completes BEFORE this final PSO
# step, so the sheets it cached are already in ProjectResourceLoader here; a
# sheet not prewarmed for the selected character returns null and is skipped
# (per-character scope flows naturally through the cache).
func _prewarm_skill_cutin_sheets() -> void:
	var paths: Array = []
	for skill: String in CutinPaths.SKILL_SHEET_PROFILES:
		for path in CutinPaths.get_skill_sheet_paths(skill):
			if ProjectResourceLoader.get_cached_texture(path) != null:
				paths.append(path)
	for index in range(paths.size()):
		var path := str(paths[index])
		var texture: Texture2D = _get_texture(path)
		if texture == null:
			continue
		var cell: Vector2 = texture.get_size() / 4.0
		if cell.x <= 1.0 or cell.y <= 1.0:
			continue
		_prewarm_cached_texture_region(
			path,
			Rect2(Vector2.ZERO, cell),
			Rect2(Vector2(float(index) * 44.0, 2450.0), Vector2(40.0, 40.0))
		)


func _prewarm_cached_texture_region(path: String, source_rect: Rect2, dest_rect: Rect2) -> void:
	var texture := _get_texture(path)
	if texture == null:
		return
	draw_texture_rect_region(
		texture,
		dest_rect,
		source_rect,
		Color(1.0, 1.0, 1.0, 0.82),
		false,
		true
	)


func _prewarm_stage2_center_primitives() -> void:
	var cx := 420.0
	var cy := 1480.0
	var ring_rect := Rect2(cx - 108.0, cy - 76.0, 216.0, 152.0)
	var inner_rect := ring_rect.grow(-18.0)
	var head_rect := Rect2(cx - 96.0, cy - 66.0, 192.0, 132.0)
	var face_rect := Rect2(cx - 74.0, cy - 53.0, 148.0, 88.0)
	var snout_rect := Rect2(cx - 67.0, cy + 13.0, 134.0, 52.0)
	draw_line(Vector2(cx - 190.0, cy), Vector2(cx + 190.0, cy), Color(0.04, 0.65, 0.33, 0.92), 5.0, true)
	draw_colored_polygon(_ellipse_points(ring_rect, 8), Color(0.05, 0.12, 0.12, 0.98))
	draw_colored_polygon(_ellipse_points(inner_rect, 8), Color(0.05, 0.09, 0.10, 0.98))
	draw_colored_polygon(_ellipse_points(head_rect, 8), Color(0.15, 0.38, 0.16, 0.98))
	draw_colored_polygon(_ellipse_points(face_rect, 8), Color(0.28, 0.60, 0.25, 0.98))
	draw_colored_polygon(_ellipse_points(snout_rect, 8), Color(0.20, 0.50, 0.18, 0.98))
	draw_polyline(_closed_points(_ellipse_points(ring_rect, 16)), Color(0.08, 0.80, 0.42, 0.92), 3.0, true)
	for spot_x in [-24.0, 0.0, 24.0]:
		draw_circle(Vector2(cx + spot_x, cy - 28.0), 3.0, Color(0.16, 0.38, 0.18, 0.98))
	for eye_x in [cx - 29.0, cx + 29.0]:
		draw_circle(Vector2(eye_x, cy - 18.0), 6.0, Color(0.86, 0.82, 0.07, 0.98))
		draw_circle(Vector2(eye_x, cy - 18.0), 3.0, Color(0.03, 0.10, 0.07, 0.98))
	for idx in range(6):
		var x: float = cx - 47.5 + float(idx) * 19.0
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(x, cy + 48.0),
				Vector2(x + 9.0, cy + 48.0),
				Vector2(x + 4.5, cy + 35.0),
			]),
			Color(0.96, 0.97, 0.91, 0.98)
		)


func _get_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var texture: Texture2D = null
	# The boot resource warmup already populates ProjectResourceLoader.
	# Do not synchronously decode or import textures here: this node exists
	# only to issue draw calls for resources that are ready to draw.
	var cached_texture: Texture2D = ProjectResourceLoader.get_cached_texture(path)
	if cached_texture != null:
		texture = cached_texture
	_texture_cache[path] = texture
	return texture


func _ellipse_points(rect: Rect2, segments: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	var center: Vector2 = rect.get_center()
	var radius: Vector2 = rect.size * 0.5
	for idx in range(maxi(8, segments)):
		var angle: float = TAU * float(idx) / float(maxi(8, segments))
		points.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return points


func _closed_points(points: PackedVector2Array) -> PackedVector2Array:
	var closed := PackedVector2Array(points)
	if points.size() > 0:
		closed.append(points[0])
	return closed


# V0-31: 필러 구슬 액체는 호스트의 오프스크린 SubViewport 안에서 그려지고,
# 렌더러가 그 칸을 원래 자리에 블릿한다. 그래서 셰이더 리소스 프리웜만으로는
# PSO 가 서지 않고 첫 HUD 프레임이 드라이버 컴파일을 만난다. 여기서 슬롯을
# 실제로 발행한다. 뷰포트가 UPDATE_ALWAYS 라 다음 렌더 프레임에 컴파일된다.
#
# 슬롯 키는 라이브 키("player" / "boss" / "ki")와 겹치지 않게 둔다. 겹치면
# 프리웜 기록이 PillarOrbLiquidRouteReceipt 의 라이브 폴백 사유를 덮어써서
# 폴백이 조용히 기본이 되는 공허 GREEN(GRT-040)을 만든다.
func _prewarm_pillar_orb_liquid_shader_states() -> void:
	if _pillar_orb_liquid_fx_host == null or not is_instance_valid(_pillar_orb_liquid_fx_host):
		return
	# GRT-048: 훅 이름만 보고 부르지 않는다. 실제로 부르는 메서드를 전부 건다.
	if (
		not _pillar_orb_liquid_fx_host.has_method("begin_frame")
		or not _pillar_orb_liquid_fx_host.has_method("sync_slot")
		or not _pillar_orb_liquid_fx_host.has_method("end_frame")
	):
		return
	_pillar_orb_liquid_fx_host.begin_frame()
	_pillar_orb_liquid_fx_host.sync_slot(
		"pso_prewarm_full",
		Vector2(60.0, 250.0),
		38.0,
		1.0,
		0.6,
		{
			"top": Color(0.98, 0.46, 0.36, 1.0),
			"bottom": Color(0.42, 0.10, 0.12, 1.0),
			"glow": Color(1.0, 0.78, 0.70, 1.0),
		},
		1.0
	)
	_pillar_orb_liquid_fx_host.sync_slot(
		"pso_prewarm_partial",
		Vector2(170.0, 250.0),
		38.0,
		0.42,
		1.2,
		{
			"top": Color(0.72, 0.34, 1.0, 1.0),
			"bottom": Color(0.20, 0.08, 0.34, 1.0),
			"glow": Color(0.92, 0.76, 1.0, 1.0),
		},
		0.0
	)
	_pillar_orb_liquid_fx_host.end_frame()


# V0-32: 커맨도 화기 HUD 무지개 테두리는 화기 획득 프레임에 처음 켜진다. 그
# 프레임에서 ADD 셰이더 쿼드와 코너 스파크 GPUParticles2D 를 동시에 컴파일하면
# 획득 연출이 그대로 끊긴다. 오프스크린에서 한 번 발행해 둔다.
# `end_frame()` 은 이번 프레임에 sync 가 있었으면 슬롯을 그대로 두므로, 남은
# 프리웜 프레임 동안 쿼드가 화면 밖 alpha 0.01 로 계속 발행된다.
func _prewarm_commando_firearm_rainbow_shader_state() -> void:
	if (
		_commando_firearm_rainbow_fx_host == null
		or not is_instance_valid(_commando_firearm_rainbow_fx_host)
	):
		return
	if (
		not _commando_firearm_rainbow_fx_host.has_method("begin_frame")
		or not _commando_firearm_rainbow_fx_host.has_method("sync_panel")
		or not _commando_firearm_rainbow_fx_host.has_method("end_frame")
	):
		return
	_commando_firearm_rainbow_fx_host.begin_frame()
	_commando_firearm_rainbow_fx_host.sync_panel(
		Rect2(Vector2(24.0, 320.0), Vector2(168.0, 46.0)),
		0.92,
		"pso_prewarm",
		0.75
	)
	_commando_firearm_rainbow_fx_host.end_frame()


# V0-33: 탑 경로 픽업 / 도착 섬광은 tower_route_collision_fx.gdshader 를 halo /
# piece 두 머티리얼로 쓴다. 렌더러 `_init` 의 prewarm_assets 는 텍스처와
# 머티리얼만 만들 뿐 드로우를 내지 않아 PSO 가 서지 않는다. 여기서 두 머티리얼
# 경로를 모두 발행한다. 렌더러가 `canvas.material` 을 직접 복원하므로
# step29(타워 보상 화염)와 같은 즉시모드 패턴이다.
func _prewarm_tower_route_collision_fx_shader() -> void:
	if _tower_route_collision_fx_renderer == null:
		return
	if (
		not _tower_route_collision_fx_renderer.has_method("draw_pickup_events")
		or not _tower_route_collision_fx_renderer.has_method("draw_arrival_flash")
	):
		return
	_tower_route_collision_fx_renderer.draw_pickup_events(self, [
		{
			"id": 1,
			"kind": "gold",
			"center": Vector2(60.0, 430.0),
			"progress": 0.35,
			"alpha": 1.0,
			"flare_radius": 9.0,
		},
		{
			"id": 2,
			"kind": "muhon",
			"center": Vector2(150.0, 430.0),
			"progress": 0.55,
			"alpha": 1.0,
			"flare_radius": 9.0,
		},
	])
	_tower_route_collision_fx_renderer.draw_arrival_flash(self, {
		"active": true,
		"position": Vector2(250.0, 430.0),
		"draw_radius": 30.0,
		"progress": 0.40,
		"strength": 1.0,
		"radius_scale": 1.0,
		"enraged": false,
		"particles": [
			{"position": Vector2(268.0, 418.0), "size": 4.0, "rotation": 0.6},
		],
	})
	# 오색 영기 구슬(2026-10-05): 구슬 셰이더 재질과 경로 가산 재질을 실제로 든 예열 레이어를 자식으로 붙인다(이 스텝은
	# _draw 안이라 트리 추가는 지연). 레이어는 PSO_WARM_FRAMES 동안 떠 있는 구슬·터지는 구슬을 그린 뒤 스스로 비운다.
	if _tower_route_magnet_pso_warm == null or not is_instance_valid(_tower_route_magnet_pso_warm):
		_tower_route_magnet_pso_warm = TowerRouteCollisionFxHost.build_pso_warm_node(_tower_route_collision_fx_renderer)
		call_deferred("add_child", _tower_route_magnet_pso_warm)


var _tower_route_magnet_pso_warm: Node2D = null


# 반전결 발동 연출(2026-10-05): 화면 읽기 등급 셰이더·가산·혼합 겹·붓 글꼴을 실제로 든 예열 호스트를 자식으로 붙인다
# (이 스텝은 _draw 안이라 트리 추가는 지연). 호스트는 PSO_WARM_FRAMES 동안 되감기·재시작 박자를 그린 뒤 스스로 내려간다.
# 텍스처는 신화 런타임 부트 프리웜이 이미 구웠다(prewarm_assets 는 멱등).
func _prewarm_foul_whistle_reversal_shader_state() -> void:
	if _foul_whistle_reversal_pso_warm != null and is_instance_valid(_foul_whistle_reversal_pso_warm):
		return
	var warm: Node2D = FoulWhistleReversalFxHost.new()
	warm.name = "FoulWhistleReversalFxHost_pso"
	warm.begin_pso_warm()
	_foul_whistle_reversal_pso_warm = warm
	warm.attach_to_canvas(self, true)


var _foul_whistle_reversal_pso_warm: Node2D = null


# 배치 V2 — stage6 테트리서 초인 광선 / 크리스탈 실드 셰이더 PSO.
# 새 프리웜 함수는 파일 끝에 추가한다(기존 함수 사이에 끼우지 않는다).
func _prewarm_stage6_tetriser_beam_crystal_shader_states() -> void:
	if stage_id != 6:
		return
	if _stage6_tetriser_beam_fx_host != null and is_instance_valid(_stage6_tetriser_beam_fx_host):
		_stage6_tetriser_beam_fx_host.prewarm_pipeline_for_boot()
	if _stage6_tetriser_crystal_fx_host != null and is_instance_valid(_stage6_tetriser_crystal_fx_host):
		_stage6_tetriser_crystal_fx_host.prewarm_pipeline_for_boot()
## 보스 피격 바디 플래시 셰이더 PSO. 실전에서 이 머티리얼은 보스 시트를 그리는
## immediate draw 명령 사이에 끼워 넣어지므로, 프리웜도 같은 형태의
## texture_rect_region 한 장으로 굽는다. PSO 는 텍스처가 아니라 셰이더 x 블렌드
## 조합에 걸리므로 워밍 텍스처는 아무 시트나 상관없다. 전기 스턴 합성 분기도
## 같은 셰이더 하나이므로 stun_blend=1 로 한 번만 구우면 된다.
func _prewarm_boss_hit_flash_shader() -> void:
	var warm_texture: Texture2D = _get_texture(VIPER_HOVER_LEFT_PATH)
	if warm_texture == null:
		return
	BossHitFlashVisual.prewarm()
	var flash_material: ShaderMaterial = BossHitFlashVisual.get_shader_material()
	if flash_material == null:
		return
	flash_material.set_shader_parameter("flash_strength", 1.0)
	flash_material.set_shader_parameter("flash_tint", BossHitFlashVisual.TINT_POWER)
	flash_material.set_shader_parameter("stun_blend", 1.0)
	var previous_material: Material = material
	material = flash_material
	draw_texture_rect_region(
		warm_texture,
		Rect2(Vector2(680.0, 0.0), Vector2(160.0, 160.0)),
		Rect2(Vector2.ZERO, Vector2(160.0, 160.0)),
		Color.WHITE,
		false,
		true
	)
	material = previous_material
	flash_material.set_shader_parameter("flash_strength", 0.0)
	flash_material.set_shader_parameter("stun_blend", 0.0)


# 즉살 연출(2026-10-05): 화면 읽기 가름 셰이더·가산·혼합 겹·붓 글꼴을 실제로 든 예열 호스트를 자식으로 붙인다
# (이 스텝은 _draw 안이라 트리 추가는 지연). 호스트는 PSO_WARM_FRAMES 동안 일획·낙관 박자를 그린 뒤 스스로 내려간다.
# 텍스처는 반전결 연출과 같은 것(멱등 프리웜)이다.
func _prewarm_instant_kill_shader_state() -> void:
	if _instant_kill_pso_warm != null and is_instance_valid(_instant_kill_pso_warm):
		return
	var warm: Node2D = InstantKillFxHost.new()
	warm.name = "InstantKillFxHost_pso"
	warm.begin_pso_warm()
	_instant_kill_pso_warm = warm
	warm.attach_to_canvas(self, true)


var _instant_kill_pso_warm: Node2D = null


# 산왕호령 연출(2026-10-06): 화면 읽기 충격파 셰이더·가산·혼합 겹을 실제로 든 예열 호스트를 자식으로 붙인다(이 스텝은
# _draw 안이라 트리 추가는 지연). 호스트는 PSO_WARM_FRAMES 동안 첫 파면·메아리 박자를 그린 뒤 스스로 내려간다.
# 텍스처는 prewarm_assets 가 굽는다(멱등, 수호령 스킬 프리웜이 이미 구웠으면 그대로 쓴다).
func _prewarm_lingpet_wild_roar_shader_state() -> void:
	if _lingpet_wild_roar_pso_warm != null and is_instance_valid(_lingpet_wild_roar_pso_warm):
		return
	var warm: Node2D = LingpetWildRoarFxHost.new()
	warm.name = "LingpetWildRoarFxHost_pso"
	warm.begin_pso_warm()
	_lingpet_wild_roar_pso_warm = warm
	warm.attach_to_canvas(self, true)


var _lingpet_wild_roar_pso_warm: Node2D = null
