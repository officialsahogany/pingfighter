extends RefCounted
const CutinPrewarm := preload("res://scripts/resources/battle_skill_cutin_prewarm.gd")

const TowerMonkeyCombatIdentity := preload("res://scripts/tower_ascent/tower_monkey_combat_identity.gd")

const FBootTrace := preload("res://scripts/core/stutter_f_boot_phase_diagnostics.gd")

const WarmupPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")
const BootScripts := preload("res://scripts/resources/boot_script_request_queue.gd")
const Stage2LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const LazyScripts := preload("res://scripts/characters/runtime_perk_lazy_script_registry.gd")
const EntryPlan := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const PillarHudLiveCachePrewarm := preload("res://scripts/hud/pillar_hud_live_cache_prewarm.gd")

const CharacterInfoLingpetPrewarmFilter := preload("res://scripts/hud/character_info_lingpet_prewarm_filter.gd")
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const PerkFusionSpellbreakerWardFxHost := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_ward_fx_host.gd"
)
const PerkFusionSpellbreakerWardTextureCache := preload(
	"res://scripts/characters/perk_fusion_spellbreaker_ward_texture_cache.gd"
)
const PerkFusionReverbFxHost := preload(
	"res://scripts/characters/perk_fusion_reverb_fx_host.gd"
)
const EmberPresentationTextureCache := preload(
	"res://scripts/hud/ember_presentation_texture_cache.gd"
)
const EmberRoundPresentation := preload("res://scripts/hud/ember_round_presentation.gd")
const EmberTopBarMapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const EmberTopBarInfoHint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")
const PerkFusionReverbTextureCache := preload(
	"res://scripts/characters/perk_fusion_reverb_texture_cache.gd"
)
const LingpetRailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const Fb24Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const Tray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")
const BossSkillEmblemCatalog := preload("res://scripts/stages/common/boss_skill_emblem_catalog.gd")
const GuardianSkillEmblemCatalog := preload("res://scripts/lingpet/guardian_skill_emblem_catalog.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)

const STAGE_RUNTIME_PREWARM_COMMON_STEP_COUNT := 13
const STAGE_RUNTIME_PREWARM_COMMON_LABELS := [
	"weather",
	"active_item",
	"mythic_runtime",
	"mythic_cinematic",
	"perk_overlay",
	"debug_menu_prewarm",
	"character_info_prewarm",
	"selected_character",
	"ball_update",
	"result_shell_deferred",
	"lingpet_runtime",
	"lingpet_rail_card",
	"tower_ascent_runtime",
]
const STAGE2_RUNTIME_PREWARM_LABELS := [
	"stage2_pillar_background",
	"stage2_pillar_scene",
	"stage2_playfield",
	"stage2_skill_hud",
	"stage2_monkey",
]
const STAGE4_RUNTIME_PREWARM_MODULE_KEYS := [
	"stage4_ponk_gauge_hud_renderer",
	"stage4_bird_event",
	"stage4_brazier_monk_event",
	"stage4_moon_event",
	"stage4_ponk_skill_state",
	"stage4_ponk_boss_skill_hud_renderer",
]
const STAGE5_RUNTIME_PREWARM_MODULE_KEYS := [
	"stage5_hongryun_actor_renderer",
	"stage5_hongryun_pillar_scene_drawer",
	"stage5_hongryun_boss_skill_hud_renderer",
]
# Stage 6 비주얼 셸 전체(액터 시트 7장 + 필러 씬 + 보스 스킬 카드 PNG). 이 목록이
# 비어 있던 동안 두 콜드 경로가 첫 전투 draw 프레임으로 떨어졌다:
# actors.lookup_renderer 43.5ms + actors.renderer_draw 51.7ms, 그리고
# stage6.pillar.tetriser_boss_hud 156.6ms(= draw.pillar_overlay.post_hud 157.2ms).
const STAGE6_RUNTIME_PREWARM_MODULE_KEYS := [
	"stage6_tetriser_actor_renderer",
	"stage6_tetriser_pillar_scene_drawer",
	"stage6_tetriser_boss_skill_hud_renderer",
]
# 8층(우두옥졸, 2026-09-25): 전에는 8층 전용 프리웜 스텝이 없어 보스 렌더러가 시트를 한 번도 읽지 않고
# 코드 대체 상자만 그렸다. 보스 시트·기둥 배경·기둥 장면·초식 카드를 로딩 중 한 스텝에 한 모듈씩 데운다.
const STAGE8_RUNTIME_PREWARM_MODULE_KEYS := [
	"stage8_minotaur_pillar_background",
	"stage8_minotaur_actor_renderer",
	"stage8_minotaur_pillar_scene_drawer",
	"stage8_minotaur_boss_skill_hud_renderer",
]
const CHARACTER_INFO_OVERLAY_MODULE_KEY := "character_info_overlay"
const BATTLE_RESOURCES_MODULE_KEY := "battle_resources"
const GAME_AUDIO_MODULE_KEY := "game_audio"
const STAGE_LANDING_INTRO_MODULE_KEY := "stage_landing_intro"
const STAGE_BALL_SPAWN_INTRO_MODULE_KEY := "stage_ball_spawn_intro"
const MYTHIC_ITEM_RUNTIME_MODULE_KEY := "mythic_item_runtime"
const LINGPET_ACQUIRE_CUTIN_OVERLAY_HOST_MODULE_KEY := "lingpet_acquire_cutin_overlay_host"
const MYTHIC_RUNTIME_PREWARM_DISPATCH_REVERSE_FIXTURE_ENV := "VENOM_MIST_DISABLE_BOOT_PREWARM_DISPATCH_FIXTURE"
const TOWER_ASCENT_FLOW_OWNER_MODULE_KEY := "tower_ascent_flow_owner"
const TOWER_START_CARD_STATE_MODULE_KEY := "tower_start_card_state"
const MODULE_PHASE_SLOW_LOG_USEC := 50_000
const SUBSTEP_TIME_BUDGET_USEC := 8000
const SUBSTEP_MAX_CALLS_PER_BATCH := 128
const BATTLE_PSO_PREWARMER_SCRIPT_PATH := WarmupPlan.BATTLE_PSO_PREWARMER_SCRIPT_PATH
const DEFERRED_RUNTIME_PREWARM_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_DISABLE_DEFERRED_RUNTIME_PREWARM_FIXTURE"
)
const OVERFLOW_ENTRY_REVERSE_FIXTURE_ENV := "STUTTER_F_REV4_OVERFLOW_ENTRY_REVERSE"
const STAGE_RUNTIME_TEXTURE_LOOKAHEAD_REQUEST_LIMIT := 8
const STAGE_RUNTIME_LOOKAHEAD_TEXTURE_EXTENSIONS := [
	"png", "jpg", "jpeg", "webp", "svg", "tres",
]
const STAGE_RUNTIME_LOOKAHEAD_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_REV1_DISABLE_STAGE_RESOURCE_LOOKAHEAD_FIXTURE"
)
const INTRO_PARALLEL_PREWARM_BUDGET_USEC := 1000
const INTRO_PARALLEL_PREWARM_REVERSE_FIXTURE_ENV := (
	"STUTTER_E_REV1_DISABLE_INTRO_PARALLEL_PREWARM_FIXTURE"
)
const STAGE_RUNTIME_LOOKAHEAD_COMMON_MODULE_KEYS := WarmupPlan.STAGE_RUNTIME_LOOKAHEAD_COMMON_MODULE_KEYS

const STAGE_RUNTIME_LOOKAHEAD_MODULE_KEYS_BY_STAGE := WarmupPlan.STAGE_RUNTIME_LOOKAHEAD_MODULE_KEYS_BY_STAGE

# Request-only reflection may cross step boundaries; these stateful operations
# may not. Their production order remains owned by _run_stage_runtime_prewarm_step:
# selected-character/runtime-node construction, owner-dependent tower offers,
# Stage 7 video activation, and frame-gated PSO draws.
const STAGE_RUNTIME_LOOKAHEAD_SEQUENCE_EXCEPTIONS := [
	"selected_character_runtime_nodes",
	"tower_offer_and_runtime_nodes",
	"stage7_prebattle_video_activation",
	"battle_pso_prewarmer_draws",
]

var battle_resources_prewarmed: bool = false
var battle_core_resources_prewarmed: bool = false
var battle_player_resources_prewarmed: bool = false
var battle_boss_resources_prewarmed: bool = false
var battle_smasher_skill_icons_prewarmed: bool = false
var battle_viper_skill_icons_prewarmed: bool = false
var battle_commando_skill_icons_prewarmed: bool = false
var battle_transition_texture_resources_prewarmed: bool = false
var battle_ball_spawn_intro_assets_prewarmed: bool = false
var battle_texture_resources_prewarmed: bool = false
var battle_resource_cache_finalized: bool = false
var battle_audio_setup_finished: bool = false
var battle_bgm_primed: bool = false
var battle_active_item_runtime_prewarmed: bool = false
var battle_mythic_item_runtime_prewarmed: bool = false
var battle_mythic_acquisition_cinematic_host_prewarmed: bool = false
var battle_selected_character_runtime_prewarmed: bool = false
var battle_selected_character_runtime_prewarmed_for := ""
var selected_character_runtime_prewarm_step_character := ""
var selected_character_runtime_prewarm_step_index := 0
var battle_pillar_background_prewarmed: bool = false
var battle_stage2_pillar_background_prewarmed: bool = false
var battle_stage2_playfield_resources_prewarmed: bool = false
var battle_stage3_pillar_background_prewarmed: bool = false
var battle_stage3_playfield_resources_prewarmed: bool = false
var battle_stage4_pillar_background_prewarmed: bool = false
var battle_stage4_playfield_resources_prewarmed: bool = false
var battle_stage5_pillar_background_prewarmed: bool = false
var battle_stage6_pillar_background_prewarmed: bool = false
var battle_runtime_perk_overlay_prewarmed: bool = false
var battle_runtime_perk_debug_prewarmed: bool = false
var battle_debug_menu_resources_prewarmed := false
var _debug_menu_module_index := 0
var battle_character_info_prewarmed: bool = false
var battle_character_info_lingpet_prewarmed_for_key := ""
var battle_character_info_lingpet_prewarm_pet_ids: Array[String] = []
var battle_lingpet_overflow_choice_assets_prewarmed := false
var battle_guardian_egg_cutin_assets_prewarmed := false
var battle_guardian_egg_cutin_prewarm_pet_ids: Array[String] = []
var battle_guardian_egg_cutin_prewarm_pet_index := 0
var _perk_overlay_node_prewarm_step := 0
var _perk_overlay_asset_caches_prewarmed := false
var battle_stage_clear_result_shell_prewarmed: bool = false
var battle_stage_clear_result_prewarmed: bool = false
var battle_stage_clear_result_prewarmed_for := ""
var stage_intro_resources_prewarmed: bool = false
var stage_intro_resources_prewarm_step_index: int = 0
var stage_intro_resources_prewarm_detail_label := ""
var stage_runtime_resources_prewarmed_for_key := ""
var stage_runtime_prewarm_step_key := ""
var stage_runtime_prewarm_step_index: int = 0
var _pillar_live_cache_prewarm: Object = PillarHudLiveCachePrewarm.new()
var stage_runtime_prewarm_detail_label: String = ""
var stage_runtime_tower_prewarm_step_index: int = 0
var required_module_script_wait_in_flight: bool = false
var required_module_instance_ready_by_key: Dictionary = {}
var registered_consumer_ref_counted_by_key: Dictionary = {}
var victory_highlight_frame_lane_prewarmed := false
var battle_pso_prewarmer_attached: bool = false
var battle_pso_prewarmer_stage_ids: Dictionary = {}


class ModuleGetterRegistryAdapter:
	extends RefCounted

	var module_getter: Callable = Callable()

	func _init(p_module_getter: Callable = Callable()) -> void:
		module_getter = p_module_getter

	func get_instance(key: String) -> Object:
		if not module_getter.is_valid():
			return null
		var value: Variant = module_getter.call(key)
		if value is Object:
			return value
		return null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Stage2LoadingCursor.cancel_all_and_wait()


func tear_down() -> void:
	Stage2LoadingCursor.cancel_all_and_wait()


static func is_deferred_runtime_prewarm_enabled() -> bool:
	return not OS.has_environment(DEFERRED_RUNTIME_PREWARM_REVERSE_FIXTURE_ENV)


static func is_intro_parallel_prewarm_enabled() -> bool:
	return not OS.has_environment(INTRO_PARALLEL_PREWARM_REVERSE_FIXTURE_ENV)


func prewarm_battle_resources(owner: Object, module_getter: Callable) -> void:
	if battle_resources_prewarmed:
		return
	while not prewarm_battle_texture_resources_step(owner, module_getter):
		pass
	while not prewarm_battle_audio_setup_step(owner, module_getter):
		pass
	prime_battle_bgm(owner, module_getter)
	while not finish_battle_resource_prewarm(owner, module_getter):
		pass


func prewarm_battle_core_resources(owner: Object, module_getter: Callable) -> void:
	if battle_core_resources_prewarmed:
		return
	battle_core_resources_prewarmed = true
	var resources: Object = _get_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("prewarm_core_textures"):
		resources.prewarm_core_textures(_build_resource_context(owner, module_getter))


func prewarm_battle_player_resources(owner: Object, module_getter: Callable) -> void:
	if battle_player_resources_prewarmed:
		return
	battle_player_resources_prewarmed = true
	var resources: Object = _get_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("prewarm_player_textures"):
		resources.prewarm_player_textures(_build_resource_context(owner, module_getter))


func prewarm_battle_boss_resources(owner: Object, module_getter: Callable) -> void:
	if battle_boss_resources_prewarmed:
		return
	battle_boss_resources_prewarmed = true
	var resources: Object = _get_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("prewarm_boss_textures"):
		resources.prewarm_boss_textures(_build_resource_context(owner, module_getter))


func prewarm_battle_smasher_skill_icons(owner: Object, module_getter: Callable) -> void:
	if battle_smasher_skill_icons_prewarmed:
		return
	battle_smasher_skill_icons_prewarmed = true
	if _get_selected_character_type(owner) != "smasher":
		return
	var resources: Object = _get_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("prewarm_smasher_skill_icons"):
		resources.prewarm_smasher_skill_icons()


func prewarm_battle_viper_skill_icons(owner: Object, module_getter: Callable) -> void:
	if battle_viper_skill_icons_prewarmed:
		return
	battle_viper_skill_icons_prewarmed = true
	if _get_selected_character_type(owner) != "viper":
		return
	var resources: Object = _get_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("prewarm_viper_skill_icons"):
		resources.prewarm_viper_skill_icons()


func prewarm_battle_commando_skill_icons(owner: Object, module_getter: Callable) -> void:
	if battle_commando_skill_icons_prewarmed:
		return
	battle_commando_skill_icons_prewarmed = true
	if _get_selected_character_type(owner) != "soldier":
		return
	var resources: Object = _get_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("prewarm_commando_skill_icons"):
		resources.prewarm_commando_skill_icons()


func finalize_battle_resource_cache(owner: Object, module_getter: Callable) -> void:
	if battle_resource_cache_finalized:
		return
	if battle_texture_resources_prewarmed:
		battle_resource_cache_finalized = true
		return
	battle_resource_cache_finalized = true
	var resources: Object = _get_module(module_getter, "battle_resources")
	if resources != null and resources.has_method("load_all"):
		var textures: Variant = resources.load_all(_build_boot_transition_texture_context(owner, module_getter))
		if textures is Dictionary:
			_sync_owner_battle_texture_cache(owner, textures)
	_mark_battle_texture_resources_prewarmed()


func prewarm_battle_texture_resources_step(owner: Object, module_getter: Callable) -> bool:
	if battle_texture_resources_prewarmed:
		return true
	if not battle_transition_texture_resources_prewarmed:
		if not _require_threaded_module_instance_ready(module_getter, BATTLE_RESOURCES_MODULE_KEY):
			return false
		var resources: Object = _get_module(module_getter, BATTLE_RESOURCES_MODULE_KEY)
		if resources == null:
			battle_transition_texture_resources_prewarmed = true
		else:
			var context := _build_boot_transition_texture_context(owner, module_getter)
			var textures: Variant = {}
			if resources.has_method("prewarm_transition_textures_step"):
				if not bool(resources.prewarm_transition_textures_step(context)):
					return false
				if resources.has_method("get_resource_cache"):
					textures = resources.get_resource_cache()
				elif resources.has_method("load_all"):
					textures = resources.load_all(context)
			elif resources.has_method("load_all"):
				textures = resources.load_all(context)
			if textures is Dictionary:
				_sync_owner_battle_texture_cache(owner, textures)
			battle_transition_texture_resources_prewarmed = true
	if not battle_ball_spawn_intro_assets_prewarmed:
		if not _require_threaded_module_instance_ready(module_getter, STAGE_BALL_SPAWN_INTRO_MODULE_KEY):
			return false
		var ball_spawn_intro: Object = _get_module(module_getter, STAGE_BALL_SPAWN_INTRO_MODULE_KEY)
		if ball_spawn_intro != null and ball_spawn_intro.has_method("prewarm_assets_step"):
			if not bool(ball_spawn_intro.prewarm_assets_step()):
				return false
		elif ball_spawn_intro != null and ball_spawn_intro.has_method("prewarm_assets"):
			ball_spawn_intro.prewarm_assets()
		battle_ball_spawn_intro_assets_prewarmed = true
	_mark_battle_texture_resources_prewarmed()
	return true


func prewarm_battle_audio_setup_step(owner: Object, module_getter: Callable) -> bool:
	if battle_audio_setup_finished:
		return true
	if not _require_threaded_module_instance_ready(module_getter, GAME_AUDIO_MODULE_KEY):
		return false
	var audio: Object = _get_module(module_getter, GAME_AUDIO_MODULE_KEY)
	if audio == null:
		battle_audio_setup_finished = true
		return true
	if audio.has_method("setup_step"):
		battle_audio_setup_finished = bool(audio.setup_step(owner))
	elif audio.has_method("setup"):
		audio.setup(owner)
		battle_audio_setup_finished = true
	else:
		battle_audio_setup_finished = true
	return battle_audio_setup_finished


func prime_battle_bgm(owner: Object, module_getter: Callable) -> void:
	if battle_bgm_primed:
		return
	battle_bgm_primed = true
	var audio: Object = _get_module(module_getter, "game_audio")
	if audio != null and audio.has_method("prime_stage_bgm"):
		audio.prime_stage_bgm(_get_current_stage(owner))


func finish_battle_resource_prewarm(owner: Object, module_getter: Callable) -> bool:
	if battle_resources_prewarmed:
		return true
	if _get_current_stage(owner) == 1:
		if not prewarm_stage1_pillar_background_step(module_getter):
			return false
	battle_resources_prewarmed = true
	return true


func prewarm_stage1_pillar_background(module_getter: Callable) -> void:
	while not prewarm_stage1_pillar_background_step(module_getter):
		pass


func prewarm_stage1_pillar_background_step(module_getter: Callable) -> bool:
	if battle_pillar_background_prewarmed:
		return true
	if not _require_threaded_module_instance_ready(module_getter, "stage1_pillar_background"):
		return false
	var stage_background: Object = _get_module(module_getter, "stage1_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets_step"):
		if not bool(stage_background.prewarm_assets_step()):
			return false
	elif stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	battle_pillar_background_prewarmed = true
	return true


func prewarm_stage_intro_resources(owner: Object, module_getter: Callable) -> void:
	while not prewarm_stage_intro_resources_step(owner, module_getter):
		pass


func prewarm_stage_intro_resources_step(owner: Object, module_getter: Callable) -> bool:
	stage_intro_resources_prewarm_detail_label = ""
	if stage_intro_resources_prewarmed:
		return true
	match stage_intro_resources_prewarm_step_index:
		0:
			if not _require_threaded_module_instance_ready(module_getter, STAGE_LANDING_INTRO_MODULE_KEY):
				return false
			var current_stage: int = _get_current_stage(owner)
			var landing_intro: Object = _get_module(module_getter, STAGE_LANDING_INTRO_MODULE_KEY)
			stage_intro_resources_prewarm_detail_label = "landing"
			if landing_intro != null and landing_intro.has_method("get_prewarm_assets_debug_label"):
				stage_intro_resources_prewarm_detail_label += ".%s" % str(landing_intro.get_prewarm_assets_debug_label())
			if landing_intro != null and landing_intro.has_method("prewarm_assets_step"):
				if not bool(landing_intro.prewarm_assets_step(current_stage)):
					return false
			elif landing_intro != null and landing_intro.has_method("prewarm_assets"):
				landing_intro.prewarm_assets(current_stage)
		1:
			if not _require_threaded_module_instance_ready(module_getter, STAGE_BALL_SPAWN_INTRO_MODULE_KEY):
				return false
			var ball_spawn_intro: Object = _get_module(module_getter, STAGE_BALL_SPAWN_INTRO_MODULE_KEY)
			stage_intro_resources_prewarm_detail_label = "ball_spawn"
			if ball_spawn_intro != null and ball_spawn_intro.has_method("get_prewarm_debug_label"):
				stage_intro_resources_prewarm_detail_label += ".%s" % str(ball_spawn_intro.get_prewarm_debug_label())
			# Ball-spawn textures are owned by step 2. Keep this fallback for direct
			# callers that bypass the production boot sequence, but the normal step
			# 16 path only materializes retained nodes.
			if not battle_ball_spawn_intro_assets_prewarmed:
				if ball_spawn_intro != null and ball_spawn_intro.has_method("prewarm_assets_step"):
					if not bool(ball_spawn_intro.prewarm_assets_step()):
						return false
				elif ball_spawn_intro != null and ball_spawn_intro.has_method("prewarm_assets"):
					ball_spawn_intro.prewarm_assets()
				battle_ball_spawn_intro_assets_prewarmed = true
			if ball_spawn_intro != null and ball_spawn_intro.has_method("prewarm_runtime_nodes_step"):
				if not bool(ball_spawn_intro.prewarm_runtime_nodes_step(
					owner,
					ModuleGetterRegistryAdapter.new(module_getter)
				)):
					return false
			elif ball_spawn_intro != null and ball_spawn_intro.has_method("prewarm_runtime_nodes"):
				if not bool(ball_spawn_intro.prewarm_runtime_nodes(
					owner,
					ModuleGetterRegistryAdapter.new(module_getter)
				)):
					return false
		_:
			stage_intro_resources_prewarmed = true
			stage_intro_resources_prewarm_step_index = 0
			stage_intro_resources_prewarm_detail_label = "done"
			return true
	stage_intro_resources_prewarm_step_index += 1
	return false


func get_stage_intro_prewarm_debug_label() -> String:
	return stage_intro_resources_prewarm_detail_label


func prewarm_stage_runtime_resources(owner: Object, module_getter: Callable) -> void:
	while not prewarm_stage_runtime_resources_step(owner, module_getter, false):
		pass
	_attach_battle_pso_prewarmer(owner)


func invalidate_stage_runtime_resources() -> void:
	stage_runtime_resources_prewarmed_for_key = ""
	stage_runtime_prewarm_step_key = ""
	stage_runtime_prewarm_step_index = 0
	stage_runtime_prewarm_detail_label = ""
	battle_mythic_item_runtime_prewarmed = false
	battle_lingpet_overflow_choice_assets_prewarmed = false


func _prewarm_current_companion_runtime_step(owner: Object, module_getter: Callable) -> bool:
	if OS.get_environment("STUTTER_F4_LINGPET_TRANSITION_PREWARM_REVERSE") == "1":
		return true
	var runtime: Object = _get_module(module_getter, "lingpet_egg_runtime")
	if runtime == null or not runtime.has_method("prewarm_current_companion_runtime_step"):
		return true
	return bool(runtime.prewarm_current_companion_runtime_step(owner))


func get_stage_runtime_prewarm_debug_label(owner: Object) -> String:
	var current_stage: int = _get_current_stage(owner)
	var step_index := stage_runtime_prewarm_step_index
	var step_label := _get_stage_runtime_prewarm_step_label(owner, current_stage, step_index)
	var label := "%02d_%s" % [step_index, step_label]
	if step_label == "selected_character":
		var character_type := _get_selected_character_type(owner)
		label += ".%s" % _get_selected_character_runtime_prewarm_debug_label(character_type)
	if stage_runtime_prewarm_detail_label != "":
		label += ".%s" % stage_runtime_prewarm_detail_label
	return label


func is_waiting_on_required_module_script() -> bool:
	return required_module_script_wait_in_flight


func prewarm_stage_runtime_resources_step(owner: Object, module_getter: Callable, wait_for_frame_gated_pso: bool = true) -> bool:
	required_module_script_wait_in_flight = false
	if BootScripts.active:
		var dependencies_ready := true
		for key in EntryPlan.collect_registered_consumer_keys(_get_selected_character_type(owner), _get_current_stage(owner)):
			if not prewarm_registered_consumer_step(module_getter, str(key)):
				dependencies_ready = false
		if not dependencies_ready:
			return false
	var current_stage: int = _get_current_stage(owner)
	var prewarm_key := _get_stage_runtime_prewarm_key(owner, current_stage)
	# Frame capture owns match-scoped resources while this controller's stage
	# cache is stage-scoped. Reattach and revive that lane before consulting the
	# stage gate so a same-stage rematch cannot inherit an unavailable recorder.
	if not prewarm_victory_highlight_frame_lane_step(owner, module_getter):
		return false
	if stage_runtime_resources_prewarmed_for_key == prewarm_key:
		# Equipped skills can change on the same floor or between visits.
		if not _prewarm_equipped_skill_cutins_step(owner, module_getter):
			return false
		# Event themes may change while the physical stage remains 2. The first
		# visit keeps the normal staged plan; cached rematches revalidate here.
		if current_stage == 2 and not prewarm_stage2_pillar_background_step(module_getter):
			return false
		# The stage plan is cached, but detached presentation hosts are battle-scoped:
		# scene teardown/cancel can free one while this controller stays alive. Every
		# battle-entry caller must revalidate the host before accepting the stage gate.
		if not prewarm_mythic_item_runtime_resources(module_getter):
			return false
		# The companion/loadout can change without changing the stage cache key.
		# Revalidate its battle readiness even on a same-stage rematch.
		return _prewarm_current_companion_runtime_step(owner, module_getter)
	if stage_runtime_prewarm_step_key != prewarm_key:
		stage_runtime_prewarm_step_key = prewarm_key
		stage_runtime_prewarm_step_index = 0
		stage_runtime_prewarm_detail_label = ""
		stage_runtime_tower_prewarm_step_index = 0
	var total_steps := (
		STAGE_RUNTIME_PREWARM_COMMON_STEP_COUNT
		+ _get_stage_specific_runtime_prewarm_step_count(owner, current_stage)
		+ (1 if wait_for_frame_gated_pso else 0)
	)
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	_request_threaded_module_script(module_getter, CHARACTER_INFO_OVERLAY_MODULE_KEY)
	var prewarm_step_index := stage_runtime_prewarm_step_index
	var sample_start: int = _perf_begin(perf_logger)
	var step_complete := _run_stage_runtime_prewarm_step(owner, module_getter, current_stage, stage_runtime_prewarm_step_index, perf_logger)
	var step_label := _get_stage_runtime_prewarm_step_label(owner, current_stage, prewarm_step_index)
	_perf_end(
		perf_logger,
		"process.frame.stage_runtime_prewarm.step.%d.%s" % [prewarm_step_index, step_label],
		sample_start
	)
	if not step_complete:
		return false
	# A loadout can change after the selected-character phase. Keep the final
	# loading step pending until the current equipment is ready as well.
	if stage_runtime_prewarm_step_index + 1 >= total_steps and not _prewarm_equipped_skill_cutins_step(owner, module_getter):
		return false
	stage_runtime_prewarm_detail_label = ""
	stage_runtime_prewarm_step_index += 1
	if stage_runtime_prewarm_step_index >= total_steps:
		stage_runtime_resources_prewarmed_for_key = prewarm_key
		stage_runtime_prewarm_step_key = ""
		stage_runtime_prewarm_step_index = 0
		return true
	return false


func _run_stage_runtime_prewarm_step(
	owner: Object,
	module_getter: Callable,
	current_stage: int,
	step_index: int,
	perf_logger: Object = null
) -> bool:
	match step_index:
		0:
			var pillar_ui: Object = _get_module(module_getter, "stage1_pillar_ui_renderer")
			if owner is CanvasItem and pillar_ui != null:
				pillar_ui.prepare_retained_hud(owner)
			var scoreboard: Object = _get_module(module_getter, "scoreboard_renderer")
			if owner is CanvasItem and scoreboard != null and scoreboard.has_method("prepare_retained_hud"):
				scoreboard.prepare_retained_hud(owner)
			var weather_renderer: Object = _get_module(module_getter, "weather_event_renderer")
			if weather_renderer != null and weather_renderer.has_method("prewarm_assets_step"):
				return bool(weather_renderer.prewarm_assets_step())
			if weather_renderer != null and weather_renderer.has_method("prewarm_assets"):
				weather_renderer.prewarm_assets()
		1:
			return prewarm_active_item_runtime_resources_step(module_getter)
		2:
			if OS.has_environment(MYTHIC_RUNTIME_PREWARM_DISPATCH_REVERSE_FIXTURE_ENV):
				return true
			return prewarm_mythic_item_runtime_resources(module_getter)
		3:
			if not _require_threaded_module_instance_ready(module_getter, MYTHIC_ITEM_RUNTIME_MODULE_KEY):
				return false
			return prewarm_mythic_acquisition_cinematic_resources_step(owner, module_getter)
		4:
			return prewarm_runtime_perk_overlay_resources_step(owner, module_getter)
		5:
			return prewarm_debug_menu_resources_step(owner, module_getter)
		6:
			return prewarm_character_info_resources_step(
				owner,
				module_getter,
				perf_logger,
				"process.frame.stage_runtime_prewarm.step.%d.character_info_prewarm" % step_index
			)
		7:
			return prewarm_selected_character_runtime_resources_step(owner, module_getter)
		8:
			return prewarm_ball_update_runtime_resources_step(owner, module_getter)
		9:
			mark_stage_clear_result_shell_deferred()
		10:
			var lingpet_runtime: Object = _get_module(module_getter, "lingpet_egg_runtime")
			if lingpet_runtime != null and lingpet_runtime.has_method("prewarm_assets_step"):
				if not bool(lingpet_runtime.prewarm_assets_step()):
					stage_runtime_prewarm_detail_label = "lingpet"
					if lingpet_runtime.has_method("get_prewarm_assets_debug_label"):
						stage_runtime_prewarm_detail_label += ".%s" % str(lingpet_runtime.get_prewarm_assets_debug_label())
					return false
			elif lingpet_runtime != null and lingpet_runtime.has_method("prewarm_assets"):
				lingpet_runtime.prewarm_assets()
			# The current companion's optional click sheets and any invalidated
			# loadout cache used to be harvested from the first battle physics ticks.
			# Finish them while the transition/loading owner is still active.
			if not _prewarm_current_companion_runtime_step(owner, module_getter):
				stage_runtime_prewarm_detail_label = "lingpet.current_companion_runtime"
				return false
			if (
				not battle_guardian_egg_cutin_assets_prewarmed
				and not _require_threaded_module_instance_ready(
					module_getter,
					LINGPET_ACQUIRE_CUTIN_OVERLAY_HOST_MODULE_KEY
				)
			):
				stage_runtime_prewarm_detail_label = "lingpet.guardian_egg_cutin.instance"
				return false
			if not _prewarm_guardian_egg_cutin_assets_step(
				module_getter,
				perf_logger,
				"process.frame.stage_runtime_prewarm.step.%d.lingpet_runtime.guardian_egg_cutin" % step_index
			):
				stage_runtime_prewarm_detail_label = "lingpet.guardian_egg_cutin.%02d" % battle_guardian_egg_cutin_prewarm_pet_index
				return false
			if (
				(
					OS.get_environment(OVERFLOW_ENTRY_REVERSE_FIXTURE_ENV) != "1"
					or not is_deferred_runtime_prewarm_enabled()
				)
				and not _prewarm_lingpet_overflow_choice_assets_step(module_getter)
			):
				stage_runtime_prewarm_detail_label = "lingpet.overflow_choice_icons"
				return false
		11:
			# Lingpet rail card art (the hatched companion's skill card rides every
			# stage's boss skill rail, so warm it once here rather than lazy-loading
			# in any stage's HUD draw hot path).
			stage_runtime_prewarm_detail_label = "lingpet_rail_card"
			if not LingpetRailCard.prewarm_step():
				return false
			stage_runtime_prewarm_detail_label = "fb24_sockets"
			if not Fb24Sockets.prewarm_step():
				return false
			stage_runtime_prewarm_detail_label = "boss_card_tray"
			if not Tray.prewarm_step():
				return false
			stage_runtime_prewarm_detail_label = "boss_skill_emblems"
			BossSkillEmblemCatalog.prewarm_ids(BossSkillEmblemCatalog.get_stage_skill_ids(current_stage))
			if not BossSkillEmblemCatalog.prewarm_step():
				return false
			# Eggs and companion replacement can select any guardian during play.
			# Prepare all launch skills behind the common loading barrier.
			stage_runtime_prewarm_detail_label = "guardian_skill_emblems"
			GuardianSkillEmblemCatalog.prewarm_ids(GuardianSkillEmblemCatalog.get_symbol_ids())
			if not GuardianSkillEmblemCatalog.prewarm_step():
				return false
			stage_runtime_prewarm_detail_label = ""
			return true
		12:
			return prewarm_tower_ascent_runtime_step(owner, module_getter)
		_:
			var stage_step := step_index - STAGE_RUNTIME_PREWARM_COMMON_STEP_COUNT
			var stage_step_count := _get_stage_specific_runtime_prewarm_step_count(owner, current_stage)
			if stage_step < stage_step_count:
				return _run_stage_specific_runtime_prewarm_step(owner, module_getter, current_stage, stage_step)
			else:
				return _run_battle_pso_prewarmer_step(owner)
	return true


func _prewarm_guardian_egg_cutin_assets_step(
	module_getter: Callable,
	perf_logger: Object = null,
	perf_label_prefix: String = ""
) -> bool:
	if battle_guardian_egg_cutin_assets_prewarmed:
		return true
	if battle_guardian_egg_cutin_prewarm_pet_ids.is_empty():
		battle_guardian_egg_cutin_prewarm_pet_ids = LingpetCatalog.get_pet_ids()
		if battle_guardian_egg_cutin_prewarm_pet_ids.is_empty():
			battle_guardian_egg_cutin_prewarm_pet_ids = ["maribo"]
	if battle_guardian_egg_cutin_prewarm_pet_index >= battle_guardian_egg_cutin_prewarm_pet_ids.size():
		battle_guardian_egg_cutin_prewarm_pet_ids.clear()
		battle_guardian_egg_cutin_prewarm_pet_index = 0
		battle_guardian_egg_cutin_assets_prewarmed = true
		return true
	var host: Object = _get_module(
		module_getter,
		LINGPET_ACQUIRE_CUTIN_OVERLAY_HOST_MODULE_KEY
	)
	if host == null or not host.has_method("prewarm_pet_assets_step"):
		battle_guardian_egg_cutin_assets_prewarmed = true
		return true
	if ProjectResourceLoader.is_boot_texture_batch_enabled() and host.has_method("request_boot_pet_asset_group"):
		host.request_boot_pet_asset_group(battle_guardian_egg_cutin_prewarm_pet_ids)
	var pet_id := str(
		battle_guardian_egg_cutin_prewarm_pet_ids[
			battle_guardian_egg_cutin_prewarm_pet_index
		]
	)
	# The hatch species is rolled at egg time, so loading visits every pet, but
	# only the host knows what it keeps for all of them at once. A host that
	# retains one acquisition family at a time would otherwise stream every
	# family here and evict all but the last; its boot entry stays light and the
	# hatch path streams the rolled pet. Hosts without one keep the full warm.
	var pet_ready := false
	if host.has_method("prewarm_boot_pet_assets_step"):
		pet_ready = bool(host.prewarm_boot_pet_assets_step(
			pet_id,
			perf_logger,
			perf_label_prefix
		))
	else:
		pet_ready = bool(host.prewarm_pet_assets_step(
			pet_id,
			false,
			perf_logger,
			perf_label_prefix
		))
	if not pet_ready:
		return false
	battle_guardian_egg_cutin_prewarm_pet_index += 1
	return false


func prewarm_tower_ascent_muhon_collection(
	owner: Object,
	module_getter: Callable
) -> Dictionary:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return {"accepted": true, "reason": "feature_disabled"}
	var flow_owner: Object = _get_module(module_getter, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("prewarm_muhon_collection"):
		push_error("Tower ascent Muhon prewarm owner is unavailable")
		return {"accepted": false, "reason": "missing_flow_owner"}
	var value: Variant = flow_owner.call("prewarm_muhon_collection", owner)
	var result: Dictionary = value if value is Dictionary else {}
	if not bool(result.get("accepted", false)):
		push_error("Tower ascent Muhon prewarm failed")
	return result


func prewarm_lingpet_rail_cache_step() -> bool:
	return bool(LingpetRailCard.prewarm_step())


func get_lingpet_rail_cache_debug_label() -> String:
	return LingpetRailCard.get_prewarm_debug_label()


func prewarm_tower_ascent_runtime_step(
	owner: Object,
	module_getter: Callable,
	budget_usec: int = SUBSTEP_TIME_BUDGET_USEC
) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		stage_runtime_tower_prewarm_step_index = 0
		return true
	var deadline_usec := Time.get_ticks_usec() + maxi(budget_usec, 0)
	var calls_left := SUBSTEP_MAX_CALLS_PER_BATCH
	while calls_left > 0:
		calls_left -= 1
		match stage_runtime_tower_prewarm_step_index:
			0:
				stage_runtime_prewarm_detail_label = "instance.request_poll"
				if not _require_threaded_module_instance_ready(module_getter, TOWER_ASCENT_FLOW_OWNER_MODULE_KEY):
					return false
				var tower: Object = _get_module(module_getter, TOWER_ASCENT_FLOW_OWNER_MODULE_KEY)
				if tower != null and tower.has_method("prewarm_boot_renderer_assets_step"):
					stage_runtime_prewarm_detail_label = "renderer.assets_step"
					if not bool(tower.prewarm_boot_renderer_assets_step()):
						return false
			1:
				prewarm_tower_ascent_muhon_collection(owner, module_getter)
			2:
				if not _require_threaded_module_instance_ready(module_getter, TOWER_START_CARD_STATE_MODULE_KEY):
					return false
			3:
				if not prewarm_tower_start_card_offer(owner, module_getter):
					if Time.get_ticks_usec() >= deadline_usec:
						return false
					continue
			4:
				stage_runtime_prewarm_detail_label = "new_run_map.prepare"
				if not _prewarm_tower_new_run_map(owner, module_getter):
					return false
			_:
				stage_runtime_tower_prewarm_step_index = 0
				return true
		stage_runtime_tower_prewarm_step_index += 1
		if Time.get_ticks_usec() >= deadline_usec:
			return false
	return false


func _prewarm_tower_new_run_map(owner: Object, module_getter: Callable) -> bool:
	if owner == null or not owner.has_method("get_node_or_null"):
		return true
	var selection: Object = owner.get_node_or_null("/root/GameSelectionState")
	var resume_entry: Object = selection.get("tower_resume_entry") if selection != null else null
	if resume_entry != null:
		# Step 17 precedes bootstrap's runtime resets at step 19. Preserve the
		# saved graph here; its installation belongs to the same gate at step 20.
		return true
	if (
		selection == null or not selection.has_method("peek_tower_start_card_entry_request")
		or not bool(selection.peek_tower_start_card_entry_request())
	):
		return true
	var tower: Object = _get_module(module_getter, TOWER_ASCENT_FLOW_OWNER_MODULE_KEY)
	if tower == null or not tower.has_method("prepare_new_run_map_step"):
		return false
	# This runs under the boot loading host, before the entry token is consumed.
	# Graph, scroll art, node backgrounds and map BGM use the existing entry
	# preparation owner; the prologue-completion frame only activates the map.
	var registry: Object = owner.get("gameplay_modules")
	if not bool(tower.prepare_new_run_map_step(owner, {
		"registry": registry,
		"current_stage": _get_current_stage(owner),
	})):
		return false
	return bool(tower.prewarm_new_run_map_render_step(owner, registry))


func prewarm_tower_resume_after_bootstrap(owner: Object, module_getter: Callable) -> bool:
	if owner == null or not owner.has_method("get_node_or_null"): return true
	var selection: Object = owner.get_node_or_null("/root/GameSelectionState")
	var entry: Object = selection.get("tower_resume_entry") if selection != null else null
	if entry == null: return true
	var tower: Object = _get_module(module_getter, TOWER_ASCENT_FLOW_OWNER_MODULE_KEY)
	if not bool(entry.prepare_step(tower, owner, owner.get("gameplay_modules"))):
		return false
	if str(entry.get("state")) == "failed": return true
	# Restore happens after step 17. Revalidate actual equipment before the
	# bootstrap gate releases input, including combat/map resume images.
	return _prewarm_equipped_skill_cutins_step(owner, module_getter)


# Entry step 10 completes overflow art before input opens. Retain the existing
# deferred consumer for compatibility and the reverse fixture; normal battle
# and scoreboard calls now observe the already-complete owner.
func prewarm_deferred_runtime_resources_step(module_getter: Callable) -> bool:
	if not is_deferred_runtime_prewarm_enabled():
		return true
	return _prewarm_lingpet_overflow_choice_assets_step(module_getter)


func prewarm_intro_parallel_resources_step(
	owner: Object,
	module_getter: Callable,
	budget_usec: int = INTRO_PARALLEL_PREWARM_BUDGET_USEC
) -> bool:
	if not is_intro_parallel_prewarm_enabled():
		return false
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var deadline_usec := Time.get_ticks_usec() + maxi(0, budget_usec)
	while Time.get_ticks_usec() < deadline_usec:
		var sample_start := _perf_begin(perf_logger)
		ProjectResourceLoader.try_resolve_finished_threaded_prewarm(
			maxi(0, deadline_usec - Time.get_ticks_usec())
		)
		_perf_end(perf_logger, "process.intro.parallel_prewarm.harvest", sample_start)
		if has_stage_clear_result_resource_prewarm_work(owner):
			sample_start = _perf_begin(perf_logger)
			var result_done := prewarm_stage_clear_result_resources_step(module_getter, owner)
			_perf_end(perf_logger, "process.intro.parallel_prewarm.result", sample_start)
			if not result_done:
				return false
		sample_start = _perf_begin(perf_logger)
		var overflow_done := _prewarm_lingpet_overflow_choice_assets_step(module_getter)
		_perf_end(perf_logger, "process.intro.parallel_prewarm.overflow", sample_start)
		if overflow_done:
			return true
		if ProjectResourceLoader.has_threaded_prewarm_in_flight():
			return false
	return battle_lingpet_overflow_choice_assets_prewarmed


func mark_stage_clear_result_resources_intro_deferred() -> void:
	# Deliberately keep the work flag open: the intro lane below consumes it, and
	# the established scoreboard lane remains the last-resort fallback.
	pass


func request_stage_runtime_resource_lookahead(
	owner: Object,
	module_getter: Callable
) -> int:
	if OS.has_environment(STAGE_RUNTIME_LOOKAHEAD_REVERSE_FIXTURE_ENV):
		return 0
	var module_keys: Array = STAGE_RUNTIME_LOOKAHEAD_COMMON_MODULE_KEYS.duplicate()
	module_keys.append_array(
		STAGE_RUNTIME_LOOKAHEAD_MODULE_KEYS_BY_STAGE.get(_get_current_stage(owner), [])
	)
	var requested_before := ProjectResourceLoader.get_threaded_texture_batch_request_count()
	var seen_paths: Dictionary = {}
	for module_key_value in module_keys:
		if (
			ProjectResourceLoader.get_threaded_texture_batch_request_count()
			>= STAGE_RUNTIME_TEXTURE_LOOKAHEAD_REQUEST_LIMIT
		):
			break
		var module: Object = _peek_cached_module(module_getter, str(module_key_value))
		if module == null:
			continue
		var script := module.get_script() as Script
		if script == null:
			continue
		var candidate_paths: Array[String] = []
		_collect_texture_paths_from_constant(
			script.get_script_constant_map(),
			candidate_paths,
			seen_paths
		)
		for path in candidate_paths:
			if (
				ProjectResourceLoader.get_threaded_texture_batch_request_count()
				>= STAGE_RUNTIME_TEXTURE_LOOKAHEAD_REQUEST_LIMIT
			):
				break
			ProjectResourceLoader.request_texture_threaded_batch(path)
	return (
		ProjectResourceLoader.get_threaded_texture_batch_request_count()
		- requested_before
	)


func _collect_texture_paths_from_constant(
	value: Variant,
	paths: Array[String],
	seen_paths: Dictionary
) -> void:
	if value is String:
		var path := str(value)
		if (
			path.begins_with("res://")
			and STAGE_RUNTIME_LOOKAHEAD_TEXTURE_EXTENSIONS.has(path.get_extension().to_lower())
			and not seen_paths.has(path)
			and ProjectResourceLoader.can_thread_load_texture(path)
		):
			seen_paths[path] = true
			paths.append(path)
		return
	if value is Array:
		for child in value:
			_collect_texture_paths_from_constant(child, paths, seen_paths)
		return
	if value is Dictionary:
		for child in (value as Dictionary).values():
			_collect_texture_paths_from_constant(child, paths, seen_paths)


func _prewarm_lingpet_overflow_choice_assets_step(module_getter: Callable) -> bool:
	if battle_lingpet_overflow_choice_assets_prewarmed:
		return true
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var started := _perf_begin(perf_logger)
	var overflow_choice_host: Object = _get_module(
		module_getter,
		"lingpet_overflow_choice_overlay_host"
	)
	_perf_end(perf_logger, "process.intro.parallel_prewarm.overflow.lookup", started)
	if overflow_choice_host != null and overflow_choice_host.has_method("prewarm_assets_step"):
		var label := "process.intro.parallel_prewarm.overflow.assets"
		if overflow_choice_host.has_method("get_prewarm_debug_label"):
			label = "process.intro.parallel_prewarm.overflow." + str(overflow_choice_host.get_prewarm_debug_label())
		started = _perf_begin(perf_logger)
		var done := bool(overflow_choice_host.prewarm_assets_step())
		_perf_end(perf_logger, label, started)
		if not done:
			return false
	elif overflow_choice_host != null and overflow_choice_host.has_method("prewarm_assets"):
		overflow_choice_host.prewarm_assets()
	battle_lingpet_overflow_choice_assets_prewarmed = true
	return true


func prewarm_tower_start_card_offer(owner: Object, module_getter: Callable) -> bool:
	if not TowerAscentFeatureFlags.is_vertical_slice_enabled():
		return true
	if owner != null and owner.has_method("get_node_or_null"):
		var selection: Object = owner.get_node_or_null("/root/GameSelectionState")
		if selection != null and selection.get("tower_resume_entry") != null:
			return true
	var start_card: Object = _get_module(module_getter, "tower_start_card_state")
	if start_card == null:
		return true
	if start_card.has_method("prewarm_before_begin"):
		return bool(start_card.prewarm_before_begin(owner, ModuleGetterRegistryAdapter.new(module_getter)))
	if not start_card.has_method("prewarm_offer"):
		return true
	return bool(start_card.prewarm_offer(owner, ModuleGetterRegistryAdapter.new(module_getter)))


func _get_stage_specific_runtime_prewarm_step_count(_owner: Object, current_stage: int) -> int:
	match current_stage:
		1:
			return 7
		2:
			return STAGE2_RUNTIME_PREWARM_LABELS.size()
		3:
			return 3
		4:
			return 3 + STAGE4_RUNTIME_PREWARM_MODULE_KEYS.size()
		5:
			return 1 + STAGE5_RUNTIME_PREWARM_MODULE_KEYS.size()
		6:
			return 1 + STAGE6_RUNTIME_PREWARM_MODULE_KEYS.size()
		7:
			# 프리배틀 영상 스텝(0번, 최우선 — 스레드 VideoStream+숨은 호스트가
			# 다른 렌더 프리웜과 병행 진행되도록 가장 먼저 시작) + 렌더 4스텝.
			return 5
		8:
			return STAGE8_RUNTIME_PREWARM_MODULE_KEYS.size()
	return 0


func _get_stage_runtime_prewarm_step_label(owner: Object, current_stage: int, step_index: int) -> String:
	if step_index >= 0 and step_index < STAGE_RUNTIME_PREWARM_COMMON_LABELS.size():
		return str(STAGE_RUNTIME_PREWARM_COMMON_LABELS[step_index])
	var stage_step := step_index - STAGE_RUNTIME_PREWARM_COMMON_STEP_COUNT
	var stage_step_count := _get_stage_specific_runtime_prewarm_step_count(owner, current_stage)
	if stage_step >= stage_step_count:
		return "pso_prewarmer"
	match current_stage:
		1:
			return _get_stage1_runtime_prewarm_step_label(stage_step)
		2:
			if stage_step >= 0 and stage_step < STAGE2_RUNTIME_PREWARM_LABELS.size():
				return str(STAGE2_RUNTIME_PREWARM_LABELS[stage_step])
		3:
			return _get_stage3_runtime_prewarm_step_label(stage_step)
		4:
			return _get_stage4_runtime_prewarm_step_label(stage_step)
		5:
			return _get_stage5_runtime_prewarm_step_label(stage_step)
		6:
			return _get_stage6_runtime_prewarm_step_label(stage_step)
		7:
			return _get_stage7_runtime_prewarm_step_label(stage_step)
		8:
			if stage_step >= 0 and stage_step < STAGE8_RUNTIME_PREWARM_MODULE_KEYS.size():
				return str(STAGE8_RUNTIME_PREWARM_MODULE_KEYS[stage_step])
	return "stage%d_step%d" % [current_stage, stage_step]


func _get_stage1_runtime_prewarm_step_label(stage_step: int) -> String:
	match stage_step:
		0:
			return "stage1_han_miryang_prologue"
		1:
			return "stage1_pillar_background"
		2:
			return "stage1_pillar_scene"
		3:
			return "stage1_balloon"
		4:
			return "stage1_skill_hud"
		5:
			return "stage1_commando"
		6:
			return "stage1_actor_renderer"
	return "stage1_step%d" % stage_step


func _get_stage3_runtime_prewarm_step_label(stage_step: int) -> String:
	match stage_step:
		0:
			return "stage3_pillar_background"
		1:
			return "stage3_playfield"
		2:
			return "stage3_skill_hud"
	return "stage3_step%d" % stage_step


func _get_stage4_runtime_prewarm_step_label(stage_step: int) -> String:
	match stage_step:
		0:
			return "stage4_pillar_background"
		1:
			return "stage4_playfield"
		2:
			return "stage4_actor_runtime"
	var module_index := stage_step - 3
	if module_index >= 0 and module_index < STAGE4_RUNTIME_PREWARM_MODULE_KEYS.size():
		return str(STAGE4_RUNTIME_PREWARM_MODULE_KEYS[module_index])
	return "stage4_step%d" % stage_step


func _get_stage5_runtime_prewarm_step_label(stage_step: int) -> String:
	if stage_step == 0:
		return "stage5_pillar_background"
	var module_index := stage_step - 1
	if module_index >= 0 and module_index < STAGE5_RUNTIME_PREWARM_MODULE_KEYS.size():
		return str(STAGE5_RUNTIME_PREWARM_MODULE_KEYS[module_index])
	return "stage5_step%d" % stage_step


func _get_stage6_runtime_prewarm_step_label(stage_step: int) -> String:
	if stage_step == 0:
		return "stage6_pillar_background"
	var module_index := stage_step - 1
	if module_index >= 0 and module_index < STAGE6_RUNTIME_PREWARM_MODULE_KEYS.size():
		return str(STAGE6_RUNTIME_PREWARM_MODULE_KEYS[module_index])
	return "stage6_step%d" % stage_step


func _run_stage_specific_runtime_prewarm_step(
	owner: Object,
	module_getter: Callable,
	current_stage: int,
	stage_step: int
) -> bool:
	match current_stage:
		1:
			return _run_stage1_runtime_prewarm_step(owner, module_getter, stage_step)
		2:
			return _run_stage2_runtime_prewarm_step(owner, module_getter, stage_step)
		3:
			return _run_stage3_runtime_prewarm_step(module_getter, stage_step)
		4:
			return _run_stage4_runtime_prewarm_step(owner, module_getter, stage_step)
		5:
			return _run_stage5_runtime_prewarm_step(owner, module_getter, stage_step)
		6:
			return _run_stage6_runtime_prewarm_step(owner, module_getter, stage_step)
		7:
			return _run_stage7_runtime_prewarm_step(owner, module_getter, stage_step)
		8:
			return _run_stage8_runtime_prewarm_step(owner, module_getter, stage_step)
	return true


func _run_stage1_runtime_prewarm_step(owner: Object, module_getter: Callable, stage_step: int) -> bool:
	match stage_step:
		0:
			var prologue: Object = _get_module(module_getter, "stage1_han_miryang_prologue_presentation")
			if prologue != null and prologue.has_method("prewarm_stage_entry_step"):
				var complete := bool(prologue.prewarm_stage_entry_step(owner))
				if prologue.has_method("get_prewarm_debug_label"):
					stage_runtime_prewarm_detail_label = str(prologue.get_prewarm_debug_label())
				return complete
		1:
			return prewarm_stage1_pillar_background_step(module_getter)
		2:
			var pillar_scene_drawer: Object = _get_module(module_getter, "stage1_pillar_scene_drawer")
			if pillar_scene_drawer != null and pillar_scene_drawer.has_method("prewarm_assets_step"):
				return bool(pillar_scene_drawer.prewarm_assets_step(
					module_getter,
					_get_selected_character_type(owner),
					_get_stage1_boss_variant(owner)
				))
			if pillar_scene_drawer != null and pillar_scene_drawer.has_method("prewarm_assets"):
				pillar_scene_drawer.prewarm_assets(
					module_getter,
					_get_selected_character_type(owner),
					_get_stage1_boss_variant(owner)
				)
		3:
			var balloon_event: Object = _get_module(module_getter, "stage1_balloon_event")
			if balloon_event != null and balloon_event.has_method("prewarm_assets_step"):
				return bool(balloon_event.prewarm_assets_step())
			if balloon_event != null and balloon_event.has_method("prewarm_assets"):
				balloon_event.prewarm_assets()
		4:
			var skill_hud_key := _get_stage1_boss_skill_hud_key(_get_stage1_boss_variant(owner))
			if skill_hud_key == "":
				return true
			var skill_hud: Object = _get_module(module_getter, skill_hud_key)
			if skill_hud != null and skill_hud.has_method("prewarm_assets_step"):
				return bool(skill_hud.prewarm_assets_step())
			if skill_hud != null and skill_hud.has_method("prewarm_assets"):
				skill_hud.prewarm_assets()
		5:
			if _get_selected_character_type(owner) != "soldier":
				return true
			var firearm_selector: Object = _get_module(module_getter, "commando_firearm_selector_renderer")
			if firearm_selector != null and firearm_selector.has_method("prewarm_assets_step"):
				if not bool(firearm_selector.prewarm_assets_step()):
					return false
			elif firearm_selector != null and firearm_selector.has_method("prewarm_assets"):
				firearm_selector.prewarm_assets()
		6:
			var actor_renderer: Object = _get_module(module_getter, "stage1_actor_renderer")
			if actor_renderer != null and actor_renderer.has_method("prewarm_assets_step"):
				if not bool(actor_renderer.prewarm_assets_step()):
					return false
			elif actor_renderer != null and actor_renderer.has_method("prewarm_assets"):
				actor_renderer.prewarm_assets()
			if actor_renderer != null and actor_renderer.has_method("prewarm_runtime_nodes"):
				actor_renderer.prewarm_runtime_nodes(owner)
	return true


func _run_stage2_runtime_prewarm_step(owner: Object, module_getter: Callable, stage_step: int) -> bool:
	if stage_step >= 1 and stage_step <= 4:
		var batch_deadline := Time.get_ticks_usec() + 2000
		var keys := ["stage2_pillar_scene_drawer", "stage2_actor_renderer", "stage2_boss_skill_hud_renderer", "stage2_monkey_banana_event"]
		var logger: Object = _get_module(module_getter, "battle_perf_logger")
		var prefix := "process.frame.stage_runtime_prewarm.step.%d.%s" % [STAGE_RUNTIME_PREWARM_COMMON_STEP_COUNT + stage_step, STAGE2_RUNTIME_PREWARM_LABELS[stage_step]]
		if Stage2LoadingCursor.slicing_enabled():
			var script_started := _perf_begin(logger)
			var script_ready := _require_threaded_module_script_ready(module_getter, keys[stage_step - 1])
			stage_runtime_prewarm_detail_label = "script.request_poll"
			_perf_end(logger, prefix + ".script.request_poll", script_started)
			if not script_ready:
				return false
		var resolve_started := _perf_begin(logger)
		var module: Object = _get_module(module_getter, keys[stage_step - 1])
		_perf_end(logger, prefix + ".resolve", resolve_started)
		var previous_detail := ""
		# Drain cheap cursor advances inside one loading frame. A stable leaf
		# label means the worker/cursor is waiting; never spin on that request.
		# A 2 ms batch plus one small raster/upload atom leaves room below 8 ms.
		for _call_index in range(SUBSTEP_MAX_CALLS_PER_BATCH):
			var started := _perf_begin(logger)
			var done := true
			if stage_step == 1:
				done = _prewarm_pillar_scene_assets_step(module, module_getter, _get_selected_character_type(owner))
			elif stage_step == 2:
				done = prewarm_stage2_playfield_resources_step(module_getter)
			else:
				done = _prewarm_module_assets_step(module)
			stage_runtime_prewarm_detail_label = "assets"
			if module != null and module.has_method("get_prewarm_debug_label"):
				stage_runtime_prewarm_detail_label = str(module.get_prewarm_debug_label())
			_perf_end(logger, prefix + "." + stage_runtime_prewarm_detail_label, started)
			if done:
				return true
			# Unknown owners/fixtures expose no progress token: one call is the
			# only safe contract. Known Stage 2 cursors expose their leaf position.
			if module == null or not module.has_method("get_prewarm_debug_label"):
				return false
			if not Stage2LoadingCursor.slicing_enabled() or Time.get_ticks_usec() >= batch_deadline or stage_runtime_prewarm_detail_label == previous_detail:
				return false
			previous_detail = stage_runtime_prewarm_detail_label
		return false
	if stage_step == 0:
		return prewarm_stage2_pillar_background_step(module_getter)
	return true


func _run_stage3_runtime_prewarm_step(module_getter: Callable, stage_step: int) -> bool:
	match stage_step:
		0:
			return prewarm_stage3_pillar_background_step(module_getter)
		1:
			return prewarm_stage3_playfield_resources_step(module_getter)
		2:
			var skill_hud: Object = _get_module(module_getter, "stage3_boss_skill_hud_renderer")
			if skill_hud != null and skill_hud.has_method("prewarm_assets"):
				skill_hud.prewarm_assets()
	return true


func _run_stage4_runtime_prewarm_step(owner: Object, module_getter: Callable, stage_step: int) -> bool:
	if stage_step == 0:
		return prewarm_stage4_pillar_background_step(module_getter)
	if stage_step == 1:
		return prewarm_stage4_playfield_resources_step(module_getter)
	if stage_step == 2:
		return prewarm_stage4_actor_runtime_nodes_step(owner, module_getter)
	var module_index := stage_step - 3
	if module_index < 0 or module_index >= STAGE4_RUNTIME_PREWARM_MODULE_KEYS.size():
		return true
	var module: Object = _get_module(module_getter, STAGE4_RUNTIME_PREWARM_MODULE_KEYS[module_index])
	return _prewarm_module_assets_step(module)


func _run_stage5_runtime_prewarm_step(owner: Object, module_getter: Callable, stage_step: int) -> bool:
	match stage_step:
		0:
			return prewarm_stage5_pillar_background_step(module_getter)
		_:
			var module_index := stage_step - 1
			if module_index < 0 or module_index >= STAGE5_RUNTIME_PREWARM_MODULE_KEYS.size():
				return true
			var module_key := str(STAGE5_RUNTIME_PREWARM_MODULE_KEYS[module_index])
			var module: Object = _get_module(module_getter, STAGE5_RUNTIME_PREWARM_MODULE_KEYS[module_index])
			if module_key == "stage5_hongryun_pillar_scene_drawer":
				if not _prewarm_pillar_scene_assets_step(module, module_getter, _get_selected_character_type(owner)):
					return false
				return bool(_pillar_live_cache_prewarm.prewarm_step(owner, module_getter))
			return _prewarm_module_assets_step(module)


func _run_stage8_runtime_prewarm_step(owner: Object, module_getter: Callable, stage_step: int) -> bool:
	if stage_step < 0 or stage_step >= STAGE8_RUNTIME_PREWARM_MODULE_KEYS.size():
		return true
	var module_key := str(STAGE8_RUNTIME_PREWARM_MODULE_KEYS[stage_step])
	var module: Object = _get_module(module_getter, module_key)
	if module_key == "stage8_minotaur_pillar_scene_drawer":
		return _prewarm_pillar_scene_assets_step(module, module_getter, _get_selected_character_type(owner))
	return _prewarm_module_assets_step(module)


func _run_stage6_runtime_prewarm_step(owner: Object, module_getter: Callable, stage_step: int) -> bool:
	match stage_step:
		0:
			return prewarm_stage6_pillar_background_step(module_getter)
		_:
			var module_index := stage_step - 1
			if module_index < 0 or module_index >= STAGE6_RUNTIME_PREWARM_MODULE_KEYS.size():
				return true
			var module_key := str(STAGE6_RUNTIME_PREWARM_MODULE_KEYS[module_index])
			var module: Object = _get_module(module_getter, STAGE6_RUNTIME_PREWARM_MODULE_KEYS[module_index])
			if module_key == "stage6_tetriser_pillar_scene_drawer":
				return _prewarm_pillar_scene_assets_step(module, module_getter, _get_selected_character_type(owner))
			return _prewarm_module_assets_step(module)


const STAGE7_RUNTIME_PREWARM_STEP_LABELS := [
	"stage7_akamu_prebattle_video",
	"stage7_akamu_pillar_background",
	"stage7_akamu_actor_renderer",
	"stage7_akamu_pillar_scene",
	"stage7_akamu_skill_hud",
]


func _get_stage7_runtime_prewarm_step_label(stage_step: int) -> String:
	if stage_step >= 0 and stage_step < STAGE7_RUNTIME_PREWARM_STEP_LABELS.size():
		return str(STAGE7_RUNTIME_PREWARM_STEP_LABELS[stage_step])
	return "stage7_step%d" % stage_step


func _run_stage7_runtime_prewarm_step(owner: Object, module_getter: Callable, stage_step: int) -> bool:
	match stage_step:
		0:
			# 프리배틀 영상: 스레드 VideoStream 로드 + 숨은 호스트 생성.
			# 로드 실패는 presentation 내부에서 이번 엔트리 한정 degradation으로
			# 래치되므로(재시도 스톰 없음) 스텝 자체는 완료로 취급된다.
			var prebattle: Object = _get_module(module_getter, "stage7_akamu_prebattle_presentation")
			if prebattle == null or not prebattle.has_method("prewarm_stage_entry_step"):
				return true
			return bool(prebattle.prewarm_stage_entry_step(owner))
		1:
			return _prewarm_module_assets_step(_get_module(module_getter, "stage7_akamu_pillar_background"))
		2:
			return _prewarm_module_assets_step(_get_module(module_getter, "stage7_akamu_actor_renderer"))
		3:
			return _prewarm_pillar_scene_assets_step(
				_get_module(module_getter, "stage7_akamu_pillar_scene_drawer"),
				module_getter,
				_get_selected_character_type(owner)
			)
		4:
			return _prewarm_module_assets_step(_get_module(module_getter, "stage7_akamu_boss_skill_hud_renderer"))
	return true


# Attach a hidden offscreen Node2D once per stage so Vulkan / GPU
# compiles the textured-quad PSOs that the air-strike, hover sheet, and
# pillar HUD paths use before the first real-gameplay frame touches them.
# The prewarmer self-destructs after its staged draw passes, so attaching
# once per stage gives stage-specific pillar atlases a chance to issue their
# first texture draws during loading instead of the first visible battle frame.
func _attach_battle_pso_prewarmer(owner: Object) -> void:
	var stage_id: int = max(1, _get_current_stage(owner))
	if bool(battle_pso_prewarmer_stage_ids.get(stage_id, false)):
		return
	if owner == null or not (owner is Node) or not (owner as Node).is_inside_tree():
		return
	battle_pso_prewarmer_attached = true
	battle_pso_prewarmer_stage_ids[stage_id] = true
	var script_started := ProjectResourceLoader.LoadingDiagnostic.begin()
	var prewarmer_script: Variant = load(BATTLE_PSO_PREWARMER_SCRIPT_PATH)
	ProjectResourceLoader.LoadingDiagnostic.finish(5, script_started, false, 0, BATTLE_PSO_PREWARMER_SCRIPT_PATH)
	if not (prewarmer_script is Script):
		return
	var prewarmer: Node2D = prewarmer_script.new()
	prewarmer.stage_id = stage_id
	prewarmer.name = "BattlePsoPrewarmer"
	(owner as Node).add_child(prewarmer)


func _run_battle_pso_prewarmer_step(owner: Object) -> bool:
	if BootScripts.active:
		BootScripts.enqueue(BATTLE_PSO_PREWARMER_SCRIPT_PATH, false)
		if not BootScripts.is_ready(BATTLE_PSO_PREWARMER_SCRIPT_PATH, true):
			return false
	var stage_id: int = max(1, _get_current_stage(owner))
	if owner == null or not (owner is Node) or not (owner as Node).is_inside_tree():
		return true
	var owner_node := owner as Node
	var existing := owner_node.get_node_or_null("BattlePsoPrewarmer")
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		return false
	if bool(battle_pso_prewarmer_stage_ids.get(stage_id, false)):
		return true
	_attach_battle_pso_prewarmer(owner)
	existing = owner_node.get_node_or_null("BattlePsoPrewarmer")
	return existing == null or not is_instance_valid(existing) or existing.is_queued_for_deletion()


func prewarm_stage2_runtime_resources(module_getter: Callable) -> void:
	prewarm_stage2_pillar_background(module_getter)
	var pillar_scene_drawer: Object = _get_module(module_getter, "stage2_pillar_scene_drawer")
	while not _prewarm_pillar_scene_assets_step(pillar_scene_drawer, module_getter, "smasher"):
		pass
	prewarm_stage2_playfield_resources(module_getter)
	var skill_hud: Object = _get_module(module_getter, "stage2_boss_skill_hud_renderer")
	while not _prewarm_module_assets_step(skill_hud):
		pass
	var monkey_event: Object = _get_module(module_getter, "stage2_monkey_banana_event")
	while not _prewarm_module_assets_step(monkey_event):
		pass


func prewarm_stage2_pillar_background(module_getter: Callable) -> void:
	while not prewarm_stage2_pillar_background_step(module_getter):
		pass


func prewarm_stage2_pillar_background_step(module_getter: Callable) -> bool:
	var stage_background: Object = _get_module(module_getter, "stage2_pillar_background")
	if stage_background != null and stage_background.has_method("select_theme"):
		var flow := _peek_cached_module(module_getter, "tower_ascent_flow_owner")
		var encounter: Dictionary = flow.get_event_combat_encounter() if flow != null and flow.has_method("get_event_combat_encounter") else {}
		if bool(stage_background.select_theme(TowerMonkeyCombatIdentity.theme_for_encounter(str(encounter.get("encounter_id", ""))))):
			battle_stage2_pillar_background_prewarmed = false
	if battle_stage2_pillar_background_prewarmed:
		return true
	if stage_background != null and stage_background.has_method("prewarm_assets_step"):
		if not bool(stage_background.prewarm_assets_step()):
			return false
	elif stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	battle_stage2_pillar_background_prewarmed = true
	return true


func prewarm_stage2_playfield_resources(module_getter: Callable) -> void:
	while not prewarm_stage2_playfield_resources_step(module_getter):
		pass


func prewarm_stage2_playfield_resources_step(module_getter: Callable) -> bool:
	if battle_stage2_playfield_resources_prewarmed:
		return true
	var actor_renderer: Object = _get_module(module_getter, "stage2_actor_renderer")
	if actor_renderer != null:
		if actor_renderer.has_method("prewarm_assets_step"):
			if not bool(actor_renderer.prewarm_assets_step()):
				return false
		elif actor_renderer.has_method("prewarm_assets"):
			actor_renderer.prewarm_assets()
	battle_stage2_playfield_resources_prewarmed = true
	return true


func prewarm_stage3_runtime_resources(module_getter: Callable) -> void:
	prewarm_stage3_pillar_background(module_getter)
	prewarm_stage3_playfield_resources(module_getter)
	var skill_hud: Object = _get_module(module_getter, "stage3_boss_skill_hud_renderer")
	if skill_hud != null and skill_hud.has_method("prewarm_assets"):
		skill_hud.prewarm_assets()


func prewarm_stage3_pillar_background(module_getter: Callable) -> void:
	while not prewarm_stage3_pillar_background_step(module_getter):
		pass


func prewarm_stage3_pillar_background_step(module_getter: Callable) -> bool:
	if battle_stage3_pillar_background_prewarmed:
		return true
	var stage_background: Object = _get_module(module_getter, "stage3_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets_step"):
		if not bool(stage_background.prewarm_assets_step()):
			return false
	elif stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	battle_stage3_pillar_background_prewarmed = true
	return true


func prewarm_stage3_playfield_resources(module_getter: Callable) -> void:
	while not prewarm_stage3_playfield_resources_step(module_getter):
		pass


func prewarm_stage3_playfield_resources_step(module_getter: Callable) -> bool:
	if battle_stage3_playfield_resources_prewarmed:
		return true
	var actor_renderer: Object = _get_module(module_getter, "stage3_actor_renderer")
	if actor_renderer != null:
		if actor_renderer.has_method("prewarm_assets_step"):
			var done := bool(actor_renderer.prewarm_assets_step())
			if actor_renderer.has_method("get_prewarm_debug_label"):
				stage_runtime_prewarm_detail_label = str(actor_renderer.get_prewarm_debug_label())
			if not done:
				return false
		elif actor_renderer.has_method("prewarm_assets"):
			actor_renderer.prewarm_assets()
	battle_stage3_playfield_resources_prewarmed = true
	return true


func prewarm_stage4_runtime_resources(module_getter: Callable) -> void:
	prewarm_stage4_pillar_background(module_getter)
	prewarm_stage4_playfield_resources(module_getter)
	for key in [
		"stage4_ponk_gauge_hud_renderer",
		"stage4_bird_event",
		"stage4_brazier_monk_event",
		"stage4_moon_event",
		"stage4_ponk_skill_state",
		"stage4_ponk_boss_skill_hud_renderer",
	]:
		var module: Object = _get_module(module_getter, key)
		while not _prewarm_module_assets_step(module):
			pass


func prewarm_stage4_pillar_background(module_getter: Callable) -> void:
	while not prewarm_stage4_pillar_background_step(module_getter):
		pass


func prewarm_stage4_pillar_background_step(module_getter: Callable) -> bool:
	if battle_stage4_pillar_background_prewarmed:
		return true
	var stage_background: Object = _get_module(module_getter, "stage4_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets_step"):
		if not bool(stage_background.prewarm_assets_step()):
			return false
	elif stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	battle_stage4_pillar_background_prewarmed = true
	return true


func prewarm_stage5_pillar_background(module_getter: Callable) -> void:
	while not prewarm_stage5_pillar_background_step(module_getter):
		pass


func prewarm_stage5_pillar_background_step(module_getter: Callable) -> bool:
	if battle_stage5_pillar_background_prewarmed:
		return true
	var stage_background: Object = _get_module(module_getter, "stage5_hongryun_pillar_background")
	if not _prewarm_module_assets_step(stage_background):
		return false
	battle_stage5_pillar_background_prewarmed = true
	return true


func prewarm_stage6_pillar_background_step(module_getter: Callable) -> bool:
	if battle_stage6_pillar_background_prewarmed:
		return true
	var stage_background: Object = _get_module(module_getter, "stage6_tetriser_pillar_background")
	if not _prewarm_module_assets_step(stage_background):
		return false
	battle_stage6_pillar_background_prewarmed = true
	return true


func _prewarm_pillar_scene_assets_step(
	module: Object,
	module_getter: Callable,
	selected_character_type: String
) -> bool:
	if module == null:
		return true
	if module.has_method("prewarm_assets_step"):
		return bool(module.prewarm_assets_step(module_getter, selected_character_type))
	if module.has_method("prewarm_assets"):
		module.prewarm_assets(module_getter, selected_character_type)
	return true


func prewarm_stage4_playfield_resources(module_getter: Callable) -> void:
	while not prewarm_stage4_playfield_resources_step(module_getter):
		pass


func prewarm_stage4_playfield_resources_step(module_getter: Callable) -> bool:
	if battle_stage4_playfield_resources_prewarmed:
		return true
	var actor_renderer: Object = _get_module(module_getter, "stage4_actor_renderer")
	if not _prewarm_module_assets_step(actor_renderer):
		return false
	battle_stage4_playfield_resources_prewarmed = true
	return true


func prewarm_stage4_actor_runtime_nodes_step(owner: Object, module_getter: Callable) -> bool:
	var actor_renderer: Object = _get_module(module_getter, "stage4_actor_renderer")
	if actor_renderer == null:
		return true
	if actor_renderer.has_method("prewarm_runtime_nodes_step"):
		return bool(actor_renderer.prewarm_runtime_nodes_step(owner))
	if actor_renderer.has_method("prewarm_runtime_nodes"):
		actor_renderer.prewarm_runtime_nodes(owner)
	return true


func _prewarm_module_assets_step(module: Object) -> bool:
	if module == null:
		return true
	if module.has_method("prewarm_assets_step"):
		return bool(module.prewarm_assets_step())
	if module.has_method("prewarm_assets"):
		module.prewarm_assets()
	return true


func prewarm_active_item_runtime_resources(module_getter: Callable) -> void:
	while not prewarm_active_item_runtime_resources_step(module_getter):
		pass


func prewarm_active_item_runtime_resources_step(module_getter: Callable) -> bool:
	if battle_active_item_runtime_prewarmed:
		return true
	var active_item_runtime: Object = _get_module(module_getter, "active_item_runtime")
	var active_item_hud_visuals: Object = _get_module(module_getter, "active_item_hud_visuals")
	if active_item_runtime != null and active_item_runtime.has_method("prewarm_assets_step"):
		if not bool(active_item_runtime.prewarm_assets_step(active_item_hud_visuals)):
			if active_item_runtime.has_method("get_prewarm_assets_debug_label"):
				stage_runtime_prewarm_detail_label = str(active_item_runtime.get_prewarm_assets_debug_label())
			return false
	elif active_item_runtime != null and active_item_runtime.has_method("prewarm_assets"):
		active_item_runtime.prewarm_assets(active_item_hud_visuals)
	elif active_item_hud_visuals != null and active_item_hud_visuals.has_method("prewarm_catalog_icons_step"):
		if not bool(active_item_hud_visuals.prewarm_catalog_icons_step()):
			return false
	elif active_item_hud_visuals != null and active_item_hud_visuals.has_method("prewarm_catalog_icons"):
		active_item_hud_visuals.prewarm_catalog_icons()
	battle_active_item_runtime_prewarmed = true
	return true


func prewarm_mythic_item_runtime_resources(module_getter: Callable) -> bool:
	if not _require_threaded_module_instance_ready(module_getter, MYTHIC_ITEM_RUNTIME_MODULE_KEY):
		return false
	var mythic_item_runtime: Object = _get_module(module_getter, MYTHIC_ITEM_RUNTIME_MODULE_KEY)
	if mythic_item_runtime == null:
		battle_mythic_item_runtime_prewarmed = false
		return false
	var host_prewarmed := _is_venom_mist_host_prewarmed(mythic_item_runtime) and _is_foul_whistle_host_prewarmed(mythic_item_runtime)
	if battle_mythic_item_runtime_prewarmed and host_prewarmed:
		return true
	battle_mythic_item_runtime_prewarmed = false
	if not mythic_item_runtime.has_method("prewarm_assets"):
		return false
	mythic_item_runtime.prewarm_assets()
	if not _is_venom_mist_host_prewarmed(mythic_item_runtime) or not _is_foul_whistle_host_prewarmed(mythic_item_runtime):
		return false
	battle_mythic_item_runtime_prewarmed = true
	return true


# 반전결 발동 연출 호스트(2026-10-05): 스크린 스코프에 붙어 전투 캔버스와 함께 사라질 수 있다. 전투 진입마다 다시 확인해
# 없으면 신화 런타임 프리웜이 새로 만든다(그리기 경로는 만들지 않는다, GRT-063). 필드 렌더러가 없는 단위 대역은 막지 않는다.
func _is_foul_whistle_host_prewarmed(mythic_item_runtime: Object) -> bool:
	var renderer: Variant = mythic_item_runtime.get("field_effect_renderer") if mythic_item_runtime != null else null
	if not (renderer is Object) or not (renderer as Object).has_method("get_foul_whistle_pipeline_status"):
		return true
	var status: Variant = (renderer as Object).call("get_foul_whistle_pipeline_status")
	return status is Dictionary and bool((status as Dictionary).get("host_prewarmed", false))


func _is_venom_mist_host_prewarmed(mythic_item_runtime: Object) -> bool:
	if mythic_item_runtime == null or not mythic_item_runtime.has_method("get_venom_mist_fx_pipeline_status"):
		return false
	var status_value: Variant = mythic_item_runtime.get_venom_mist_fx_pipeline_status()
	return status_value is Dictionary and bool((status_value as Dictionary).get("host_prewarmed", false))


func prewarm_mythic_acquisition_cinematic_resources(owner: Object, module_getter: Callable) -> void:
	while not prewarm_mythic_acquisition_cinematic_resources_step(owner, module_getter):
		pass


func prewarm_mythic_acquisition_cinematic_resources_step(owner: Object, module_getter: Callable) -> bool:
	if not _require_threaded_module_instance_ready(module_getter, MYTHIC_ITEM_RUNTIME_MODULE_KEY):
		return false
	var mythic_item_runtime: Object = _get_module(module_getter, MYTHIC_ITEM_RUNTIME_MODULE_KEY)
	if mythic_item_runtime != null and mythic_item_runtime.has_method("prewarm_acquisition_cinematic_assets_step"):
		if not bool(mythic_item_runtime.prewarm_acquisition_cinematic_assets_step()):
			stage_runtime_prewarm_detail_label = "assets"
			return false
	elif mythic_item_runtime != null and mythic_item_runtime.has_method("prewarm_acquisition_cinematic_assets"):
		mythic_item_runtime.prewarm_acquisition_cinematic_assets()
	if not battle_mythic_acquisition_cinematic_host_prewarmed:
		# Step 17 owns the battle Node2D host as well as its static sheets. The
		# ball-spawn intro is visible and must only peek this retained runtime.
		if mythic_item_runtime != null and mythic_item_runtime.has_method("prewarm_acquisition_cinematic_step"):
			if not bool(mythic_item_runtime.prewarm_acquisition_cinematic_step(
				owner,
				ModuleGetterRegistryAdapter.new(module_getter)
			)):
				stage_runtime_prewarm_detail_label = "host"
				if mythic_item_runtime.has_method("get_acquisition_cinematic_prewarm_debug_label"):
					stage_runtime_prewarm_detail_label = str(
						mythic_item_runtime.get_acquisition_cinematic_prewarm_debug_label()
					)
				return false
		elif mythic_item_runtime != null and mythic_item_runtime.has_method("prewarm_acquisition_cinematic"):
			mythic_item_runtime.prewarm_acquisition_cinematic(
				owner,
				ModuleGetterRegistryAdapter.new(module_getter)
			)
		battle_mythic_acquisition_cinematic_host_prewarmed = true
	return true


func prewarm_selected_character_runtime_resources(owner: Object, module_getter: Callable) -> void:
	while not prewarm_selected_character_runtime_resources_step(owner, module_getter):
		pass


func prewarm_selected_character_runtime_resources_step(owner: Object, module_getter: Callable) -> bool:
	var character_type := _get_selected_character_type(owner)
	if battle_selected_character_runtime_prewarmed and battle_selected_character_runtime_prewarmed_for == character_type:
		return _prewarm_equipped_skill_cutins_step(owner, module_getter)
	if selected_character_runtime_prewarm_step_character != character_type:
		selected_character_runtime_prewarm_step_character = character_type
		selected_character_runtime_prewarm_step_index = 0
	var module_keys: Array[String] = _get_selected_character_runtime_module_keys(character_type)
	if module_keys.is_empty():
		_mark_selected_character_runtime_prewarmed(character_type)
		return true
	if selected_character_runtime_prewarm_step_index >= module_keys.size():
		_mark_selected_character_runtime_prewarmed(character_type)
		return true
	var module_key := module_keys[selected_character_runtime_prewarm_step_index]
	var module_index := selected_character_runtime_prewarm_step_index
	var module_label := "%02d_%s" % [module_index, module_key]
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var total_start: int = _perf_begin(perf_logger)
	var lookup_start: int = _perf_begin(perf_logger)
	var module: Object = _get_module(module_getter, module_key)
	_perf_end(
		perf_logger,
		"process.frame.stage_runtime_prewarm.selected_character.%s.lookup" % module_label,
		lookup_start
	)
	var assets_start: int = _perf_begin(perf_logger)
	var assets_complete := _prewarm_selected_character_module_assets_step(module, character_type, module_getter)
	_perf_end(
		perf_logger,
		"process.frame.stage_runtime_prewarm.selected_character.%s.assets" % module_label,
		assets_start
	)
	if not assets_complete:
		_perf_end(
			perf_logger,
			"process.frame.stage_runtime_prewarm.selected_character.%s.total" % module_label,
			total_start
		)
		return false
	var runtime_start: int = _perf_begin(perf_logger)
	var runtime_nodes_complete := _prewarm_selected_character_runtime_nodes_step(owner, module)
	_perf_end(
		perf_logger,
		"process.frame.stage_runtime_prewarm.selected_character.%s.runtime_nodes" % module_label,
		runtime_start
	)
	if not runtime_nodes_complete:
		_perf_end(
			perf_logger,
			"process.frame.stage_runtime_prewarm.selected_character.%s.total" % module_label,
			total_start
		)
		return false
	_perf_end(
		perf_logger,
		"process.frame.stage_runtime_prewarm.selected_character.%s.total" % module_label,
		total_start
	)
	selected_character_runtime_prewarm_step_index += 1
	if selected_character_runtime_prewarm_step_index >= module_keys.size():
		_mark_selected_character_runtime_prewarmed(character_type)
		return true
	return false


func _prewarm_equipped_skill_cutins_step(owner: Object, module_getter: Callable) -> bool:
	var character := _get_selected_character_type(owner)
	if character not in ["smasher", "viper"]: return true
	var host: Object = _get_module(module_getter, "skill_cutin_overlay_host")
	if host == null or not host.has_method("prewarm_assets_for_loadout_step"):
		return true
	return bool(host.prewarm_assets_for_loadout_step(character, CutinPrewarm.loading_equipped(character, module_getter)))


func _prewarm_selected_character_module_assets_step(module: Object, character_type: String, module_getter: Callable = Callable()) -> bool:
	if module == null:
		return true
	if module.has_method("prewarm_assets_for_loadout_step"):
		return bool(module.prewarm_assets_for_loadout_step(character_type, CutinPrewarm.loading_equipped(character_type, module_getter)))
	if module.has_method("prewarm_assets_for_character_step"):
		return bool(module.prewarm_assets_for_character_step(character_type))
	if module.has_method("prewarm_assets_for_character"):
		module.prewarm_assets_for_character(character_type)
		return true
	return _prewarm_module_assets_step(module)


func _prewarm_selected_character_runtime_nodes_step(owner: Object, module: Object) -> bool:
	if module == null:
		return true
	if module.has_method("prewarm_runtime_nodes_step"):
		return bool(module.prewarm_runtime_nodes_step(owner))
	if module.has_method("prewarm_runtime_nodes"):
		module.prewarm_runtime_nodes(owner)
	return true


func _get_selected_character_runtime_prewarm_debug_label(character_type: String) -> String:
	var debug_character := character_type
	if selected_character_runtime_prewarm_step_character != "":
		debug_character = selected_character_runtime_prewarm_step_character
	var module_keys: Array[String] = _get_selected_character_runtime_module_keys(debug_character)
	var module_index := selected_character_runtime_prewarm_step_index
	if module_index < 0:
		return "%s.unknown" % debug_character
	if module_index >= module_keys.size():
		return "%s.done" % debug_character
	return "%s.%02d_%s" % [debug_character, module_index, module_keys[module_index]]


func _mark_selected_character_runtime_prewarmed(character_type: String) -> void:
	battle_selected_character_runtime_prewarmed = true
	battle_selected_character_runtime_prewarmed_for = character_type
	selected_character_runtime_prewarm_step_character = ""
	selected_character_runtime_prewarm_step_index = 0


func _get_selected_character_runtime_module_keys(character_type: String) -> Array[String]:
	return WarmupPlan.get_selected_character_runtime_module_keys(character_type)

func prewarm_ball_update_runtime_resources_step(owner: Object, module_getter: Callable) -> bool:
	var ball_renderer: Object = _get_module(module_getter, "ball_renderer")
	if ball_renderer != null and ball_renderer.has_method("prewarm_assets_step"):
		if not bool(ball_renderer.prewarm_assets_step()):
			return false
	elif ball_renderer != null and ball_renderer.has_method("prewarm_assets"):
		ball_renderer.prewarm_assets()
	if ball_renderer != null and ball_renderer.has_method("prewarm_runtime_nodes_step"):
		if not bool(ball_renderer.prewarm_runtime_nodes_step(owner)):
			return false
	elif ball_renderer != null and ball_renderer.has_method("prewarm_runtime_nodes"):
		ball_renderer.prewarm_runtime_nodes(owner)
	var prewarm_driver: Object = _get_module(module_getter, "battle_scene_update_prewarm_driver")
	if prewarm_driver != null:
		var registry := ModuleGetterRegistryAdapter.new(module_getter)
		if prewarm_driver.has_method("prewarm_ball_update_step"):
			if not bool(prewarm_driver.prewarm_ball_update_step(owner, registry)):
				return false
		elif prewarm_driver.has_method("prewarm_ball_update"):
			prewarm_driver.prewarm_ball_update(owner, registry)
	return true


func prewarm_victory_highlight_frame_lane_step(owner: Object, module_getter: Callable) -> bool:
	var frame_capture: Object = _get_module(module_getter, "victory_highlight_frame_capture_state")
	var recorder: Object = _get_module(module_getter, "victory_highlight_recorder")
	if recorder != null and recorder.has_method("set_perf_logger"):
		recorder.set_perf_logger(_get_module(module_getter, "battle_perf_logger"))
	if recorder != null and recorder.has_method("set_frame_capture_state"):
		recorder.set_frame_capture_state(frame_capture)
	var frame_capture_available := (
		frame_capture != null
		and frame_capture.has_method("is_available")
		and bool(frame_capture.is_available())
	)
	if not frame_capture_available:
		victory_highlight_frame_lane_prewarmed = false
	if (
		not frame_capture_available
		and frame_capture != null
		and frame_capture.has_method("prewarm_step")
		and not bool(frame_capture.prewarm_step(owner))
	):
		return false
	frame_capture_available = (
		frame_capture != null
		and frame_capture.has_method("is_available")
		and bool(frame_capture.is_available())
	)
	var frame_renderer: Object = _get_module(module_getter, "victory_highlight_frame_renderer")
	if frame_capture_available and not victory_highlight_frame_lane_prewarmed and frame_renderer != null:
		if frame_renderer.has_method("configure_base_renderer"):
			frame_renderer.configure_base_renderer(_get_module(module_getter, "victory_highlight_renderer"))
		if frame_renderer.has_method("prewarm_assets"):
			frame_renderer.prewarm_assets()
		victory_highlight_frame_lane_prewarmed = true
	return true


func _prewarm_selected_character_runtime_resources_legacy(owner: Object, module_getter: Callable) -> void:
	if battle_selected_character_runtime_prewarmed:
		return
	battle_selected_character_runtime_prewarmed = true
	var module_keys: Array[String] = []
	match _get_selected_character_type(owner):
		"smasher":
			module_keys = [
				"smasher_warp_gate_state",
				"smasher_wheel_state",
				"smasher_overdrive_state",
				"smasher_void_phantom_state",
				"smasher_nimbus_launch_fx_presentation",
				"smasher_shield_kiting_state",
			]
		"soldier":
			module_keys = [
				"commando_supply_drop_state",
			]
		"viper":
			module_keys = [
				"viper_skill_runtime",
			]
	for key in module_keys:
		var module: Object = _get_module(module_getter, key)
		if module != null and module.has_method("prewarm_assets"):
			module.prewarm_assets()


func prewarm_runtime_perk_overlay_resources_step(owner: Object, module_getter: Callable) -> bool:
	if battle_runtime_perk_overlay_prewarmed:
		return true
	if not prewarm_runtime_perk_overlay_assets_step(module_getter):
		return false
	return _finish_runtime_perk_overlay_nodes(owner, module_getter)


func prewarm_runtime_perk_overlay_assets_step(module_getter: Callable) -> bool:
	if BootScripts.active:
		var scripts_ready := true
		for path in LazyScripts.PATHS.values():
			BootScripts.enqueue(path, false)
			if not BootScripts.is_ready(path, true):
				scripts_ready = false
		if not scripts_ready:
			return false
	if _perk_overlay_asset_caches_prewarmed:
		return true
	# 파법호신결 결계 마법진 절차 조각 베이크(부트 로딩 프레임 — draw 밖).
	# 스텝당 픽셀 예산이 걸린 행 밴드 사다리라 로딩 프레임을 통째로 잡지 않는다.
	# 사다리를 이 스텝의 선두에 두는 이유: 뒤에 두면 사다리가 도는 동안 아래의
	# 일회성 프리웜들이 매 프레임 다시 호출된다(첫 발동 프레임 베이크 금지는
	# GRT-003, 중복 호출 금지는 로딩 페이싱 예산).
	# 불씨 아이콘 조각 베이크(부트 로딩 프레임 — draw 밖, GRT-063 전투 쪽 소유자).
	# 같은 이유로 사다리를 이 스텝 선두에 둔다.
	if not EmberPresentationTextureCache.prewarm_step():
		stage_runtime_prewarm_detail_label = "ember_presentation_pieces"
		return false
	EmberRoundPresentation.prewarm_banner_chrome()
	# 상단 띠 "지도 M" 힌트 아이콘(GRT-063 전투 쪽 소유자, 256px 한 장 = 한 스텝).
	if not EmberTopBarMapHint.prewarm_step():
		stage_runtime_prewarm_detail_label = "top_bar_map_hint"
		return false
	# 상단 띠 "정보창 TAB" 힌트 실루엣 조각(128px 한 장, 절차 베이크).
	if not EmberTopBarInfoHint.prewarm_step():
		stage_runtime_prewarm_detail_label = "top_bar_info_hint"
		return false
	if not PerkFusionSpellbreakerWardTextureCache.prewarm_step():
		stage_runtime_prewarm_detail_label = "spellbreaker_ward_pieces"
		return false
	# 잔향 절차 조각 베이크 사다리(같은 이유로 선두에 둔다).
	if not PerkFusionReverbTextureCache.prewarm_step():
		stage_runtime_prewarm_detail_label = "reverb_pieces"
		return false
	var icon_renderer: Object = _get_module(module_getter, "runtime_perk_icon_renderer")
	if icon_renderer != null and icon_renderer.has_method("prewarm_assets_step"):
		if not bool(icon_renderer.prewarm_assets_step()):
			stage_runtime_prewarm_detail_label = "icon_renderer"
			if icon_renderer.has_method("get_prewarm_assets_debug_label"):
				stage_runtime_prewarm_detail_label += ".%s" % str(icon_renderer.get_prewarm_assets_debug_label())
			return false
	elif icon_renderer != null and icon_renderer.has_method("prewarm_assets"):
		icon_renderer.prewarm_assets()
	var overlay_renderer: Object = _get_module(module_getter, "runtime_perk_overlay_renderer")
	if overlay_renderer != null and overlay_renderer.has_method("prewarm_assets_step"):
		if not bool(overlay_renderer.prewarm_assets_step()):
			stage_runtime_prewarm_detail_label = "overlay"
			if overlay_renderer.has_method("get_prewarm_assets_debug_label"):
				stage_runtime_prewarm_detail_label += ".%s" % str(overlay_renderer.get_prewarm_assets_debug_label())
			return false
	elif overlay_renderer != null and overlay_renderer.has_method("prewarm_assets"):
		overlay_renderer.prewarm_assets()
	_perk_overlay_asset_caches_prewarmed = true
	return true


func _finish_runtime_perk_overlay_nodes(owner: Object, module_getter: Callable) -> bool:
	if not _prewarm_mystic_dice_active_item_input_step(module_getter):
		stage_runtime_prewarm_detail_label = "mystic_dice_active_item_input"
		return false
	# Each host keeps its production creation/binding path. Yield between hosts
	# so several independent shader/particle pipelines cannot share one frame.
	var diagnostic_started := ProjectResourceLoader.LoadingDiagnostic.begin()
	var complete := _finish_runtime_perk_overlay_node_step(owner, module_getter)
	ProjectResourceLoader.LoadingDiagnostic.finish(
		ProjectResourceLoader.LoadingDiagnostic.Phase.OVERLAY_NODE,
		diagnostic_started, false, 0, str(_perk_overlay_node_prewarm_step))
	if not complete:
		return false
	_perk_overlay_node_prewarm_step += 1
	if _perk_overlay_node_prewarm_step < 8:
		stage_runtime_prewarm_detail_label = "overlay_nodes.%d" % _perk_overlay_node_prewarm_step
		return false
	battle_runtime_perk_overlay_prewarmed = true
	return true


func _prewarm_mystic_dice_active_item_input_step(module_getter: Callable) -> bool:
	if OS.get_environment("STUTTER_F1_ITEM_PREWARM_REVERSE") == "1":
		return true
	var path: String = LazyScripts.MYSTIC_DICE_MODAL_INPUT_PATH
	if BootScripts.active:
		BootScripts.enqueue(path, false)
		if not BootScripts.is_ready(path, true):
			return false
	var runtime: Object = _get_module(module_getter, "runtime_perk_state")
	if runtime != null and runtime.has_method("prewarm_mystic_dice_active_item_input"):
		runtime.prewarm_mystic_dice_active_item_input()
	return true


func _finish_runtime_perk_overlay_node_step(owner: Object, module_getter: Callable) -> bool:
	match _perk_overlay_node_prewarm_step:
		0:
			return _finish_runtime_perk_overlay_icons_and_dice(owner, module_getter)
		1:
			_ensure_perk_fusion_spellbreaker_ward_fx_host(owner, _get_module(module_getter, "runtime_perk_state"))
		2:
			_ensure_perk_fusion_reverb_fx_host(owner, _get_module(module_getter, "runtime_perk_state"))
		3:
			var frame: Object = _get_module(module_getter, "battle_scene_overlay_frame_controller")
			if frame != null and frame.has_method("prewarm_angel_blessing_runtime_nodes"):
				return bool(frame.prewarm_angel_blessing_runtime_nodes(owner))
		4:
			var scoreboard: Object = _get_module(module_getter, "scoreboard_state")
			if owner is Node and scoreboard != null and scoreboard.has_method("prewarm_ember_victory_fx"):
				stage_runtime_prewarm_detail_label = "ember_victory_fx"
				return bool(scoreboard.prewarm_ember_victory_fx(16, owner as Node))
		5:
			var soul: Object = _get_module(module_getter, "boss_soul_ascension_state")
			if owner is Node and soul != null and soul.has_method("prewarm"):
				stage_runtime_prewarm_detail_label = "boss_soul_snapshot512_fx"
				return bool(soul.prewarm(owner as Node))
		6:
			var drawer: Object = _get_module(module_getter, "battle_scene_drawer")
			if owner is Node and drawer != null and drawer.has_method("prewarm_floor_ember_charge_fx"):
				stage_runtime_prewarm_detail_label = "floor_ember_charge_fx"
				return bool(drawer.prewarm_floor_ember_charge_fx(owner as Node))
		7:
			# 최종 승리 진달래 꽃잎 아틀라스 (부트 로딩 프레임 — draw 밖, GRT-063).
			var scoreboard_renderer: Object = _get_module(module_getter, "scoreboard_renderer")
			if scoreboard_renderer != null and scoreboard_renderer.has_method("prewarm_victory_petals"):
				stage_runtime_prewarm_detail_label = "victory_azalea_petals"
				return bool(scoreboard_renderer.prewarm_victory_petals())
	return true


func _finish_runtime_perk_overlay_icons_and_dice(owner: Object, module_getter: Callable) -> bool:
	var icon_renderer: Object = _get_module(module_getter, "runtime_perk_icon_renderer")
	# 융합 재료쌍 합성 텍스처 프리웜(부트 로딩 프레임 — draw 밖): 세이브
	# 복원으로 이미 융합을 보유한 매치가 첫 표시 프레임에서 합성 히치를
	# 겪지 않게 한다.
	if icon_renderer != null and icon_renderer.has_method("prewarm_fusion_pair_icons_for_state"):
		var pair_started := ProjectResourceLoader.LoadingDiagnostic.begin()
		icon_renderer.prewarm_fusion_pair_icons_for_state(_get_module(module_getter, "runtime_perk_state"))
		ProjectResourceLoader.LoadingDiagnostic.finish(32, pair_started, false, 0, "fusion_pair_icons")
	# 신비의 주사위 패들 오라 분리형 스크린 호스트: 상태는 바인딩된 호스트만
	# 반환하고 드로어는 조회 전용이라, 여기(부트 로딩 프레임 — draw 밖)서
	# 씬에 부착·바인딩하지 않으면 실게임에서 오라가 렌더되지 않는다.
	# 호스트는 배틀 씬의 자식으로 붙어 씬 해제와 함께 정리된다.
	_ensure_mystic_dice_paddle_fx_host(owner, _get_module(module_getter, "runtime_perk_state"))
	return true


# 주사위 패들 오라 호스트 보증: 유효 호스트가 이미 트리 안에 바인딩돼
# 있으면 no-op(중복 부착 금지), 아니면 생성→씬 부착→상태 바인딩. 씬 교체로
# 호스트가 해제된 뒤의 재부트에서는 새 호스트를 다시 붙인다.
func _ensure_mystic_dice_paddle_fx_host(owner: Object, runtime_perk_state: Object) -> void:
	if runtime_perk_state == null or not runtime_perk_state.has_method("bind_mystic_dice_paddle_fx_host"):
		return
	if not (owner is Node):
		return
	if runtime_perk_state.has_method("get_mystic_dice_paddle_fx_host"):
		var bound_host: Node = runtime_perk_state.get_mystic_dice_paddle_fx_host()
		if bound_host != null and is_instance_valid(bound_host) and bound_host.is_inside_tree():
			return
	var started := ProjectResourceLoader.LoadingDiagnostic.begin()
	var script: Script = load(LazyScripts.PATHS["mystic_dice_host"])
	ProjectResourceLoader.LoadingDiagnostic.finish(32, started, false, 0, "dice_script")
	started = ProjectResourceLoader.LoadingDiagnostic.begin()
	var host: Node = script.new()
	ProjectResourceLoader.LoadingDiagnostic.finish(32, started, false, 0, "dice_instance")
	started = ProjectResourceLoader.LoadingDiagnostic.begin()
	(owner as Node).add_child(host)
	ProjectResourceLoader.LoadingDiagnostic.finish(32, started, false, 0, "dice_attach")
	runtime_perk_state.bind_mystic_dice_paddle_fx_host(host)


# 결계 마법진 호스트 보증: 유효 호스트가 이미 트리 안에 바인딩돼 있으면
# no-op(중복 부착 금지), 아니면 생성 -> 씬 부착 -> 상태 바인딩 -> 노드 파이프라인
# 프리웜(셰이더 재질·파티클 자식). 씬 교체 후 재부트에서는 새 호스트를 다시 붙인다.
func _ensure_perk_fusion_spellbreaker_ward_fx_host(owner: Object, runtime_perk_state: Object) -> void:
	if (
		runtime_perk_state == null
		or not runtime_perk_state.has_method("bind_perk_fusion_spellbreaker_ward_fx_host")
	):
		return
	if not (owner is Node):
		return
	if runtime_perk_state.has_method("get_perk_fusion_spellbreaker_ward_fx_host"):
		var bound_host: Node = runtime_perk_state.get_perk_fusion_spellbreaker_ward_fx_host()
		if bound_host != null and is_instance_valid(bound_host) and bound_host.is_inside_tree():
			return
	var ward_host: Node = PerkFusionSpellbreakerWardFxHost.new()
	(owner as Node).add_child(ward_host)
	if ward_host.has_method("prewarm_node_pipeline"):
		ward_host.prewarm_node_pipeline()
	runtime_perk_state.bind_perk_fusion_spellbreaker_ward_fx_host(ward_host)


# 잔향 호스트 보증: 결계 호스트와 같은 계약. 유효 호스트가 이미 트리 안에
# 바인딩돼 있으면 no-op(중복 부착 금지), 아니면 생성 -> 씬 부착 -> 노드 파이프라인
# 프리웜 -> 상태 바인딩. 씬 교체 후 재부트에서는 새 호스트를 다시 붙인다.
func _ensure_perk_fusion_reverb_fx_host(owner: Object, runtime_perk_state: Object) -> void:
	if (
		runtime_perk_state == null
		or not runtime_perk_state.has_method("bind_perk_fusion_reverb_fx_host")
	):
		return
	if not (owner is Node):
		return
	if runtime_perk_state.has_method("get_perk_fusion_reverb_fx_host"):
		var bound_host: Node = runtime_perk_state.get_perk_fusion_reverb_fx_host()
		if bound_host != null and is_instance_valid(bound_host) and bound_host.is_inside_tree():
			return
	var reverb_host: Node = PerkFusionReverbFxHost.new()
	(owner as Node).add_child(reverb_host)
	if reverb_host.has_method("prewarm_node_pipeline"):
		reverb_host.prewarm_node_pipeline()
	runtime_perk_state.bind_perk_fusion_reverb_fx_host(reverb_host)


func prewarm_debug_menu_resources_step(owner: Object, module_getter: Callable) -> bool:
	if OS.get_environment(WarmupPlan.DEBUG_MENU_PREWARM_REVERSE_FIXTURE_ENV) == "1":
		return true
	if battle_debug_menu_resources_prewarmed:
		return true
	if _debug_menu_module_index < WarmupPlan.DEBUG_MENU_MODULE_KEYS.size():
		var key: String = WarmupPlan.DEBUG_MENU_MODULE_KEYS[_debug_menu_module_index]
		if not _require_threaded_module_instance_ready(module_getter, key):
			return false
		_debug_menu_module_index += 1
		return false
	if not prewarm_runtime_perk_debug_resources_step(owner, module_getter):
		return false
	var lingpet_picker: Object = _get_module(module_getter, "lingpet_debug_picker")
	if lingpet_picker != null and lingpet_picker.has_method("prewarm_assets_step"):
		if not bool(lingpet_picker.prewarm_assets_step()):
			return false
	battle_debug_menu_resources_prewarmed = true
	return true


func prewarm_runtime_perk_debug_resources(owner: Object, module_getter: Callable) -> void:
	while not prewarm_runtime_perk_debug_resources_step(owner, module_getter):
		pass


func prewarm_runtime_perk_debug_resources_step(owner: Object, module_getter: Callable) -> bool:
	if battle_runtime_perk_debug_prewarmed:
		return true
	var icon_renderer: Object = _get_module(module_getter, "runtime_perk_icon_renderer")
	var perk_debug_picker: Object = _get_module(module_getter, "runtime_perk_debug_picker")
	var catalog: Object = _get_module(module_getter, "runtime_perk_catalog")
	if perk_debug_picker != null and perk_debug_picker.has_method("prewarm_assets_step"):
		if not bool(perk_debug_picker.prewarm_assets_step(catalog, owner, icon_renderer)):
			return false
	elif perk_debug_picker != null and perk_debug_picker.has_method("prewarm_assets"):
		perk_debug_picker.prewarm_assets(catalog, owner, icon_renderer)
	elif icon_renderer != null and icon_renderer.has_method("prewarm_assets"):
		icon_renderer.prewarm_assets()
	battle_runtime_perk_debug_prewarmed = true
	return true


func mark_runtime_perk_debug_assets_deferred() -> void:
	battle_runtime_perk_debug_prewarmed = true


func prewarm_character_info_resources(owner: Object, module_getter: Callable) -> void:
	while not prewarm_character_info_resources_step(owner, module_getter):
		pass


func prewarm_character_info_resources_step(
	owner: Object,
	module_getter: Callable,
	perf_logger: Object = null,
	perf_label_prefix: String = "process.frame.character_info_prewarm"
) -> bool:
	if BootScripts.active:
		var skill_text_scripts_ready := true
		for key: String in WarmupPlan.CHARACTER_INFO_SKILL_TEXT_MODULE_KEYS:
			_request_threaded_module_script(module_getter, key)
			if not _is_threaded_module_script_ready(module_getter, key):
				skill_text_scripts_ready = false
		if not skill_text_scripts_ready:
			# The entry builder resolves nonselected character configs too. A
			# creating lookup here would bypass the queue and synchronously load.
			required_module_script_wait_in_flight = true
			return false
	var sample_start: int = _perf_begin(perf_logger)
	var script_sample_start: int = _perf_begin(perf_logger)
	_request_threaded_module_script(module_getter, CHARACTER_INFO_OVERLAY_MODULE_KEY)
	if not _is_threaded_module_script_ready(module_getter, CHARACTER_INFO_OVERLAY_MODULE_KEY):
		required_module_script_wait_in_flight = true
		_perf_end(perf_logger, "%s.resolve_module.script_load" % perf_label_prefix, script_sample_start)
		_perf_end(perf_logger, "%s.resolve_module_wait" % perf_label_prefix, sample_start)
		return false
	_perf_end(perf_logger, "%s.resolve_module.script_load" % perf_label_prefix, script_sample_start)
	var instantiate_sample_start: int = _perf_begin(perf_logger)
	var character_info: Object = _get_module(module_getter, CHARACTER_INFO_OVERLAY_MODULE_KEY)
	_perf_end(perf_logger, "%s.resolve_module.instantiate" % perf_label_prefix, instantiate_sample_start)
	_perf_end(perf_logger, "%s.resolve_module" % perf_label_prefix, sample_start)
	sample_start = _perf_begin(perf_logger)
	var registry_adapter := ModuleGetterRegistryAdapter.new(module_getter)
	var lingpet_prewarm_pet_ids := CharacterInfoLingpetPrewarmFilter.get_slot_prewarm_pet_ids(owner, registry_adapter, module_getter)
	var lingpet_prewarm_key := _build_lingpet_prewarm_key(lingpet_prewarm_pet_ids)
	battle_character_info_lingpet_prewarm_pet_ids = lingpet_prewarm_pet_ids
	_perf_end(perf_logger, "%s.lingpet_slot_scan.%d" % [perf_label_prefix, lingpet_prewarm_pet_ids.size()], sample_start)
	if battle_character_info_prewarmed:
		if battle_character_info_lingpet_prewarmed_for_key == lingpet_prewarm_key:
			return true
		if lingpet_prewarm_pet_ids.is_empty():
			battle_character_info_lingpet_prewarmed_for_key = lingpet_prewarm_key
			return true
		if character_info != null and character_info.has_method("prewarm_lingpet_panel_assets_step"):
			sample_start = _perf_begin(perf_logger)
			var panel_done := bool(character_info.prewarm_lingpet_panel_assets_step(
				lingpet_prewarm_pet_ids,
				perf_logger,
				"%s.lingpet_panel" % perf_label_prefix
			))
			_perf_end(perf_logger, "%s.lingpet_panel_step" % perf_label_prefix, sample_start)
			if not panel_done:
				return false
		battle_character_info_lingpet_prewarmed_for_key = lingpet_prewarm_key
		return true
	if character_info != null and character_info.has_method("prewarm_assets_step"):
		sample_start = _perf_begin(perf_logger)
		var character_info_trace_start := FBootTrace.begin()
		var character_info_phase := "unknown"
		if character_info_trace_start > 0 and character_info.has_method("get_prewarm_assets_debug_label"):
			character_info_phase = str(character_info.get_prewarm_assets_debug_label())
		var overlay_done := bool(character_info.prewarm_assets_step(
			owner,
			registry_adapter,
			module_getter,
			true,
			Vector2.ZERO,
			lingpet_prewarm_pet_ids,
			perf_logger,
			"%s.overlay" % perf_label_prefix
		))
		if character_info_trace_start > 0:
			FBootTrace.finish("boot.character_info." + character_info_phase, character_info_trace_start)
		_perf_end(perf_logger, "%s.overlay_step" % perf_label_prefix, sample_start)
		if not overlay_done:
			return false
	elif character_info != null and character_info.has_method("prewarm_assets"):
		sample_start = _perf_begin(perf_logger)
		character_info.prewarm_assets(owner, registry_adapter, module_getter, true, Vector2.ZERO, lingpet_prewarm_pet_ids)
		_perf_end(perf_logger, "%s.overlay_full" % perf_label_prefix, sample_start)
	battle_character_info_prewarmed = true
	battle_character_info_lingpet_prewarmed_for_key = lingpet_prewarm_key
	return true


func _build_lingpet_prewarm_key(pet_ids: Array[String]) -> String:
	return ",".join(pet_ids)


func prewarm_stage_clear_result_resources(module_getter: Callable, owner: Object = null) -> void:
	while not prewarm_stage_clear_result_resources_step(module_getter, owner):
		pass


func prewarm_stage_clear_result_shell_resources(module_getter: Callable) -> void:
	if battle_stage_clear_result_shell_prewarmed:
		return
	battle_stage_clear_result_shell_prewarmed = true
	var result_screen: Object = _get_module(module_getter, "stage_clear_result_screen")
	if result_screen != null and result_screen.has_method("prewarm_scene_shell"):
		result_screen.prewarm_scene_shell()


func prewarm_stage_clear_result_shell_resources_step(module_getter: Callable) -> bool:
	prewarm_stage_clear_result_shell_resources(module_getter)
	return true


func mark_stage_clear_result_shell_deferred() -> void:
	battle_stage_clear_result_shell_prewarmed = true


func has_stage_clear_result_resource_prewarm_work(owner: Object = null) -> bool:
	return (
		not battle_stage_clear_result_prewarmed
		or battle_stage_clear_result_prewarmed_for != _get_stage_clear_result_prewarm_key(owner)
	)


func prewarm_stage_clear_result_resources_step(module_getter: Callable, owner: Object = null) -> bool:
	var result_prewarm_key := _get_stage_clear_result_prewarm_key(owner)
	if battle_stage_clear_result_prewarmed and battle_stage_clear_result_prewarmed_for == result_prewarm_key:
		return true
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var sample_start: int = _perf_begin(perf_logger)
	var result_screen: Object = _get_module(module_getter, "stage_clear_result_screen")
	_perf_end(perf_logger, "process.frame.stage_transition_loading.step.6.result_screen.resolve", sample_start)
	if result_screen != null and result_screen.has_method("prewarm_assets_threaded_step"):
		var detail_label := "unknown"
		if result_screen.has_method("get_prewarm_assets_debug_label"):
			detail_label = str(result_screen.get_prewarm_assets_debug_label())
		sample_start = _perf_begin(perf_logger)
		var threaded_done := bool(result_screen.prewarm_assets_threaded_step(owner))
		_perf_end(perf_logger, "process.frame.stage_transition_loading.step.6.result_screen.threaded_step", sample_start)
		_perf_end(perf_logger, "process.frame.stage_transition_loading.step.6.result_screen." + detail_label, sample_start)
		if not threaded_done:
			if (
				result_screen.has_method("is_prewarm_script_in_flight")
				and bool(result_screen.is_prewarm_script_in_flight())
			):
				required_module_script_wait_in_flight = true
			return false
	elif result_screen != null and result_screen.has_method("prewarm_assets_step"):
		sample_start = _perf_begin(perf_logger)
		var assets_done := bool(result_screen.prewarm_assets_step(owner))
		_perf_end(perf_logger, "process.frame.stage_transition_loading.step.6.result_screen.assets_step", sample_start)
		if not assets_done:
			return false
	elif result_screen != null and result_screen.has_method("prewarm_assets"):
		sample_start = _perf_begin(perf_logger)
		result_screen.prewarm_assets(owner)
		_perf_end(perf_logger, "process.frame.stage_transition_loading.step.6.result_screen.full", sample_start)
	if not prewarm_round_result_textures_step(owner, module_getter):
		return false
	battle_stage_clear_result_prewarmed = true
	battle_stage_clear_result_prewarmed_for = result_prewarm_key
	return true


func prewarm_round_result_textures_step(owner: Object, module_getter: Callable) -> bool:
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var sample_start := _perf_begin(perf_logger)
	var resources: Object = _get_module(module_getter, "battle_resources")
	_perf_end(perf_logger, "process.frame.stage_transition_loading.step.6.battle_resources.resolve", sample_start)
	if resources != null and resources.has_method("prewarm_result_textures_before_first_score_step"):
		sample_start = _perf_begin(perf_logger)
		var textures_done := bool(resources.prewarm_result_textures_before_first_score_step(
			_get_selected_character_type(owner),
			_get_current_stage(owner),
			{"stage1_boss_variant": _get_stage1_boss_variant(owner)}
		))
		_perf_end(perf_logger, "process.frame.stage_transition_loading.step.6.result_textures", sample_start)
		if not textures_done:
			return false
	return true


func _sync_owner_battle_texture_cache(owner: Object, textures: Dictionary) -> void:
	if owner == null:
		return
	owner.set("battle_textures", textures)
	owner.set("smasher_skill_icon_textures", _get_dictionary(textures.get("smasher_skill_icon_textures", {})))
	owner.set("viper_skill_icon_textures", _get_dictionary(textures.get("viper_skill_icon_textures", {})))
	owner.set("commando_skill_icon_textures", _get_dictionary(textures.get("commando_skill_icon_textures", {})))


func _mark_battle_texture_resources_prewarmed() -> void:
	battle_core_resources_prewarmed = true
	battle_player_resources_prewarmed = true
	battle_boss_resources_prewarmed = true
	battle_smasher_skill_icons_prewarmed = true
	battle_viper_skill_icons_prewarmed = true
	battle_commando_skill_icons_prewarmed = true
	battle_texture_resources_prewarmed = true
	battle_resource_cache_finalized = true


func _get_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var trace_start := FBootTrace.begin()
	var module: Variant = module_getter.call(key)
	if trace_start > 0:
		FBootTrace.finish("boot.resource.lookup." + key, trace_start)
	if typeof(module) == TYPE_OBJECT and is_instance_valid(module):
		return module as Object
	return null


func _peek_cached_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var callable_owner: Object = module_getter.get_object()
	if (
		callable_owner != null
		and is_instance_valid(callable_owner)
		and callable_owner.has_method("_get_cached_module")
	):
		var cached: Variant = callable_owner.call("_get_cached_module", key)
		if typeof(cached) == TYPE_OBJECT and is_instance_valid(cached):
			return cached as Object
		return null
	# Narrow fixtures pass a registry callable without the shell cache API.
	return _get_module(module_getter, key)


func _request_threaded_module_script(module_getter: Callable, key: String) -> void:
	if not module_getter.is_valid():
		return
	var callable_owner: Object = module_getter.get_object()
	if callable_owner == null or not is_instance_valid(callable_owner):
		return
	if callable_owner.has_method("request_threaded_script"):
		callable_owner.call("request_threaded_script", key)


func _is_threaded_module_script_ready(module_getter: Callable, key: String) -> bool:
	if not module_getter.is_valid():
		return true
	var callable_owner: Object = module_getter.get_object()
	if callable_owner == null or not is_instance_valid(callable_owner):
		return true
	if callable_owner.has_method("is_threaded_script_ready"):
		return bool(callable_owner.call("is_threaded_script_ready", key))
	return true


func _require_threaded_module_script_ready(module_getter: Callable, key: String) -> bool:
	var request_started_usec := Time.get_ticks_usec()
	_request_threaded_module_script(module_getter, key)
	_log_slow_module_phase(key, "request", Time.get_ticks_usec() - request_started_usec)
	var poll_started_usec := Time.get_ticks_usec()
	var is_ready := _is_threaded_module_script_ready(module_getter, key)
	_log_slow_module_phase(key, "ready_poll", Time.get_ticks_usec() - poll_started_usec)
	required_module_script_wait_in_flight = not is_ready
	return is_ready


func prewarm_registered_consumer_step(module_getter: Callable, key: String) -> bool:
	if required_module_instance_ready_by_key.has(key):
		return true
	if not registered_consumer_ref_counted_by_key.has(key):
		if not _require_threaded_module_script_ready(module_getter, key):
			return false
		var spec: Dictionary = EntryPlan.Catalog.new().get_spec(key)
		var script_path := str(spec.get("path", ""))
		var script: Script = BootScripts.scripts.get(script_path) as Script
		if script == null:
			script = ResourceLoader.get_cached_ref(script_path) as Script
		if script == null:
			return false
		registered_consumer_ref_counted_by_key[key] = ClassDB.is_parent_class(script.get_instance_base_type(), "RefCounted")
	# Catalogs also register Control/Node scripts. Their scene owner must create
	# and attach them; the RefCounted worker/cache does not own detached Nodes.
	if not bool(registered_consumer_ref_counted_by_key[key]):
		required_module_instance_ready_by_key[key] = true
		return true
	return _require_threaded_module_instance_ready(module_getter, key)


func _require_threaded_module_instance_ready(module_getter: Callable, key: String) -> bool:
	if required_module_instance_ready_by_key.has(key):
		return true
	var callable_owner: Object = module_getter.get_object() if module_getter.is_valid() else null
	if (
		callable_owner == null
		or not is_instance_valid(callable_owner)
		or not callable_owner.has_method("request_threaded_script")
		or not callable_owner.has_method("is_threaded_script_ready")
	):
		# Direct unit fixtures already hold constructed module doubles. They have
		# no threaded compilation boundary to isolate, so preserve their original
		# per-call step contract instead of inventing an empty frame.
		required_module_instance_ready_by_key[key] = true
		return true
	if not _require_threaded_module_script_ready(module_getter, key):
		return false
	if (
		callable_owner.has_method("request_threaded_instance")
		and callable_owner.has_method("is_threaded_instance_ready")
	):
		var request_started_usec := Time.get_ticks_usec()
		var request_already_active := bool(callable_owner.call("request_threaded_instance", key))
		_log_slow_module_phase(key, "instance_request", Time.get_ticks_usec() - request_started_usec)
		if not request_already_active:
			required_module_script_wait_in_flight = true
			return false
		var poll_started_usec := Time.get_ticks_usec()
		var instance_ready := bool(callable_owner.call("is_threaded_instance_ready", key))
		_log_slow_module_phase(key, "instance_poll", Time.get_ticks_usec() - poll_started_usec)
		if not instance_ready:
			required_module_script_wait_in_flight = true
			return false
		required_module_instance_ready_by_key[key] = true
		return true
	var instance_started_usec := Time.get_ticks_usec()
	_get_module(module_getter, key)
	_log_slow_module_phase(key, "instance", Time.get_ticks_usec() - instance_started_usec)
	required_module_instance_ready_by_key[key] = true
	return true


func _log_slow_module_phase(key: String, phase: String, elapsed_usec: int) -> void:
	if elapsed_usec < MODULE_PHASE_SLOW_LOG_USEC:
		return
	print("[BootWarmup-Slice] module=%s phase=%s elapsed=%.2fms" % [
		key,
		phase,
		float(elapsed_usec) / 1000.0,
	])


func _get_current_stage(owner: Object) -> int:
	if owner == null:
		return 1
	return int(owner.get("current_stage"))


func _get_stage_runtime_prewarm_key(owner: Object, current_stage: int) -> String:
	var stage1_boss_variant := _get_stage1_boss_variant(owner) if current_stage == 1 else "default"
	return "%d:%s" % [current_stage, stage1_boss_variant]


func _get_selected_character_type(owner: Object) -> String:
	if owner == null:
		return "smasher"
	var value: String = str(owner.get("selected_character_type")).strip_edges().to_lower()
	if value == "soldier" or value == "commando":
		return "soldier"
	if value == "blacksmith" or value == "baltor" or value == "kohaku":
		return "blacksmith"
	if value == "optimus" or value == "io":
		return "optimus"
	if value == "viper":
		return "viper"
	return "smasher"


func _get_stage1_boss_variant(owner: Object) -> String:
	if owner == null:
		return "dalji"
	var variant: String = str(owner.get("stage1_boss_variant")).strip_edges().to_lower()
	if variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]:
		return "gaksi"
	if variant in ["podo", "pododaejang", "podo_daejang"]:
		return "podo"
	return "dalji"


func _get_stage1_boss_skill_hud_key(stage1_boss_variant: String) -> String:
	match _get_normalized_stage1_boss_variant(stage1_boss_variant):
		"gaksi":
			return "stage1_gaksital_boss_skill_hud_renderer"
		"podo":
			return "stage1_pododaejang_boss_skill_hud_renderer"
		"dalji":
			return "stage1_dalji_boss_skill_hud_renderer"
	return ""


func _get_normalized_stage1_boss_variant(value: String) -> String:
	var variant: String = value.strip_edges().to_lower()
	if variant in ["gaksi", "gaksital", "talkwangdae", "talchum"]:
		return "gaksi"
	if variant in ["podo", "pododaejang", "podo_daejang"]:
		return "podo"
	return "dalji"


func _get_result_victory_character_type(owner: Object) -> String:
	if _get_selected_character_type(owner) == "soldier":
		return "soldier"
	return "smasher"


func _get_stage_clear_result_prewarm_key(owner: Object) -> String:
	return "%s:%d" % [_get_result_victory_character_type(owner), _get_current_stage(owner)]


func _build_resource_context(owner: Object, module_getter: Callable = Callable()) -> Dictionary:
	var context := {
		"selected_character_type": _get_selected_character_type(owner),
		"current_stage": _get_current_stage(owner),
		"stage1_boss_variant": _get_stage1_boss_variant(owner),
		"include_result_sheets": true,
		"include_all_characters": false,
		"include_all_stages": false,
	}
	# The active Tower event encounter lets battle_resources leave encounter-only art (the Sanjeok
	# sheets) out of ordinary Pododaejang battles. Only the shell cache is read: a flow that is not
	# cached yet leaves the encounter unknown, and battle_resources then loads the art as before.
	var source: Object = module_getter.get_object() if module_getter.is_valid() else null
	if source != null and is_instance_valid(source) and source.has_method("_get_cached_module"):
		var flow: Variant = source.call("_get_cached_module", TOWER_ASCENT_FLOW_OWNER_MODULE_KEY)
		if typeof(flow) == TYPE_OBJECT and is_instance_valid(flow) and (flow as Object).has_method("get_event_combat_presentation_encounter"):
			var encounter: Variant = (flow as Object).call("get_event_combat_presentation_encounter")
			context["event_encounter_known"] = true
			context["event_encounter_id"] = str((encounter as Dictionary).get("encounter_id", "")) if encounter is Dictionary else ""
	# A fresh run's first battle is the floor-1 gate boss, never a scripted event combat. The flow
	# owner is first built after these boot steps, so this entry used to fall back to "unknown" and
	# load the Sanjeok event art (about 50 MiB) on every Pododaejang opening. The start-card request
	# names that entry: character select sets it, a resume consumes it, the start card consumes it
	# only after boot warmup.
	if not context.has("event_encounter_known") and _is_fresh_tower_run_entry(owner):
		context["event_encounter_known"] = true
		context["event_encounter_id"] = ""
	return context


func _is_fresh_tower_run_entry(owner: Object) -> bool:
	if owner == null or not is_instance_valid(owner) or not owner.has_method("get_node_or_null"):
		return false
	var selection: Object = owner.call("get_node_or_null", "/root/GameSelectionState")
	return (
		selection != null
		and selection.has_method("peek_tower_start_card_entry_request")
		and bool(selection.call("peek_tower_start_card_entry_request"))
	)


func _build_boot_transition_texture_context(owner: Object, module_getter: Callable = Callable()) -> Dictionary:
	var context := _build_resource_context(owner, module_getter)
	context["include_result_sheets"] = false
	return context
