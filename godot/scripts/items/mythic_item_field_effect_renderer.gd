extends RefCounted

const TimerGaugeStack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")

const AuraFieldRenderer := preload("res://scripts/items/mythic_item_aura_field_renderer.gd")
const ArmorFieldRenderer := preload("res://scripts/items/mythic_item_armor_field_renderer.gd")
const BattleDetachedFxHostRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")
const HermesFieldRenderer := preload("res://scripts/items/mythic_item_hermes_field_renderer.gd")
const HornStrawberryFieldRenderer := preload("res://scripts/items/mythic_item_horn_strawberry_field_renderer.gd")
const HornStrawberryTimerGaugeRenderer := preload("res://scripts/items/horn_strawberry_timer_gauge_renderer.gd")
const MomentumFieldRenderer := preload("res://scripts/items/mythic_item_momentum_field_renderer.gd")
const PoseidonFieldRenderer := preload("res://scripts/items/mythic_item_poseidon_field_renderer.gd")
const RagnarokFieldRenderer := preload("res://scripts/items/mythic_item_ragnarok_field_renderer.gd")
const YanguiHoechunFieldRenderer := preload("res://scripts/items/mythic_item_yangui_hoechun_field_renderer.gd")
const VenomMistFxHost := preload("res://scripts/items/mythic_item_venom_mist_fx_host.gd")
const FoulWhistleReversalFxHost := preload("res://scripts/items/foul_whistle_reversal_fx_host.gd")
const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")

const MAX_RENDERED_VENOM_MIST_PARTICLES := 40
const MAX_RENDERED_RAINBOW_FUR_GLOVE_PARTICLES := 20
const MAX_RENDERED_ADVERSITY_ARMOR_PARTICLES := 28
const MAX_RENDERED_SHRAPNEL_ARMOR_SHARDS := 10
const MAX_RENDERED_SHRAPNEL_ARMOR_TRAIL_POINTS := 2
const MAX_RENDERED_SHRAPNEL_ARMOR_DUST_PARTICLES := 32
const MAX_RENDERED_KNEE_PADS_PARTICLES := 16
const MAX_RENDERED_SOUL_BURST_WIND_TRAILS := 4
const MAX_RENDERED_SOUL_BURST_SHOCKWAVES := 3
const MAX_RENDERED_SOUL_BURST_PARTICLES := 16
const MAX_RENDERED_POSEIDON_WATER_TRAIL := 12
const MAX_RENDERED_POSEIDON_PARTICLES := 24
const MAX_RENDERED_POSEIDON_EXPLOSION_PARTICLES := 6
const MAX_RENDERED_HORN_STRAWBERRY_PROJECTILES := 6
const MAX_RENDERED_HORN_STRAWBERRY_BARRIERS := 3
const MAX_RENDERED_HORN_STRAWBERRY_TRAILS := 8
const MAX_RENDERED_HORN_STRAWBERRY_BOMBS := 18
const MAX_RENDERED_HORN_STRAWBERRY_EXPLOSIONS := 8
const MAX_RENDERED_HORN_STRAWBERRY_PAINT := 16
const MAX_RENDERED_RAGNAROK_SPARKS := 12
const RAGNAROK_IMPACT_RING_SEGMENTS := 24
const RAGNAROK_ELECTRIC_ELLIPSE_SEGMENTS := 16
const SHRAPNEL_ARMOR_FLASH_ARC_SEGMENTS := 12
const SHRAPNEL_ARMOR_BOSS_IMPACT_ARC_SEGMENTS := 18
const KNEE_PADS_RING_SEGMENTS := 44
const RAINBOW_FUR_GLOVE_RING_SEGMENTS := 44
const SOUL_BURST_ELLIPSE_SEGMENTS := 48
const MAX_POSEIDON_TRAIL_ARCS := 4
const POSEIDON_TRAIL_ARC_SEGMENTS := 8
const ADVERSITY_ARMOR_TIMER_BAR_SIZE := TimerGaugeStack.TIMER_BAR_SIZE
const ADVERSITY_ARMOR_TIMER_BAR_MARGIN := TimerGaugeStack.TIMER_BAR_MARGIN
const ADVERSITY_ARMOR_TIMER_STACK_SPACING := TimerGaugeStack.TIMER_STACK_SPACING
const ADVERSITY_ARMOR_TIMER_STACK_KEY := "adversity_armor"
const HORN_STRAWBERRY_TIMER_BAR_SIZE := TimerGaugeStack.TIMER_BAR_SIZE
const HORN_STRAWBERRY_TIMER_BAR_MARGIN := TimerGaugeStack.TIMER_BAR_MARGIN
const HORN_STRAWBERRY_TIMER_STACK_SPACING := TimerGaugeStack.TIMER_STACK_SPACING
const HORN_STRAWBERRY_TIMER_STACK_KEY := "horn_strawberry_mask"
const VENOM_MIST_FX_HOST_NAME := "MythicVenomMistFxHost"
const VENOM_MIST_PIPELINE_REVERSE_FIXTURE_ENV := "FEEDBACK19_CB_DISABLE_VENOM_MIST_PIPELINE_FIXTURE"

var _aura_field_renderer: Object = AuraFieldRenderer.new()
var _armor_field_renderer: Object = ArmorFieldRenderer.new()
var _hermes_field_renderer: Object = HermesFieldRenderer.new()
var _horn_strawberry_field_renderer: Object = HornStrawberryFieldRenderer.new()
var _horn_strawberry_timer_renderer: Object = HornStrawberryTimerGaugeRenderer.new()
var _momentum_field_renderer: Object = MomentumFieldRenderer.new()
var _poseidon_field_renderer: Object = PoseidonFieldRenderer.new()
var _ragnarok_field_renderer: Object = RagnarokFieldRenderer.new()
var _yangui_hoechun_field_renderer: Object = YanguiHoechunFieldRenderer.new()
var _venom_mist_fx_host: Node = null
var _venom_mist_fx_canvas: Object = null
var _venom_mist_fx_add_pending := false
# 반전결 발동 연출 호스트(2026-10-05): 부트 프리웜이 텍스처·노드 그래프까지 만들고, 그리기 경로는 첫 발동 때 붙이기만 한다.
var _foul_whistle_fx_host: Node = null
var _foul_whistle_fx_canvas: Object = null
var _foul_whistle_fx_add_pending := false


func _notification(what: int) -> void:
	# Boot creates this host before it has a canvas. If the item never activates,
	# scene teardown cannot visit it; its retained owner must retire it instead.
	# PREDELETE cannot dispatch another method on this retiring RefCounted.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_venom_mist_fx_host):
		if _venom_mist_fx_host.get_parent() == null and not _venom_mist_fx_add_pending:
			_venom_mist_fx_host.free()
			_venom_mist_fx_host = null
	if what == NOTIFICATION_PREDELETE and is_instance_valid(_foul_whistle_fx_host):
		if _foul_whistle_fx_host.get_parent() == null and not _foul_whistle_fx_add_pending:
			_foul_whistle_fx_host.free()
			_foul_whistle_fx_host = null


func prewarm_assets() -> void:
	_prewarm_foul_whistle_fx_host()
	if OS.has_environment(VENOM_MIST_PIPELINE_REVERSE_FIXTURE_ENV):
		return
	VenomMistFxHost.prewarm_assets()
	if not _is_valid_venom_mist_fx_host():
		_venom_mist_fx_host = VenomMistFxHost.new()
		_venom_mist_fx_host.name = VENOM_MIST_FX_HOST_NAME
		_venom_mist_fx_host.prewarm_node_pipeline()
		_venom_mist_fx_host.visible = false


func get_venom_mist_pipeline_status() -> Dictionary:
	var status: Dictionary = VenomMistFxHost.build_pipeline_status()
	status["host_prewarmed"] = _is_valid_venom_mist_fx_host()
	status["host_attached"] = (
		_is_valid_venom_mist_fx_host()
		and _venom_mist_fx_host.is_inside_tree()
	)
	if _is_valid_venom_mist_fx_host() and _venom_mist_fx_host.has_method("get_debug_status"):
		status["host"] = _venom_mist_fx_host.get_debug_status()
	return status


func tear_down_venom_mist_fx(free_host: bool = false) -> void:
	if not _is_valid_venom_mist_fx_host():
		return
	if _venom_mist_fx_host.has_method("tear_down"):
		_venom_mist_fx_host.tear_down(free_host)
	else:
		_venom_mist_fx_host.visible = false
		if free_host:
			_venom_mist_fx_host.queue_free()
	if free_host:
		_venom_mist_fx_host = null
		_venom_mist_fx_canvas = null
		_venom_mist_fx_add_pending = false


func set_yangui_hoechun_field_renderer_for_test(renderer: Object) -> void:
	_yangui_hoechun_field_renderer = renderer


func get_yangui_hoechun_pipeline_status() -> Dictionary:
	if (
		_yangui_hoechun_field_renderer == null
		or not _yangui_hoechun_field_renderer.has_method("get_pipeline_status")
	):
		return {}
	var status_value: Variant = _yangui_hoechun_field_renderer.call("get_pipeline_status")
	if status_value is Dictionary:
		return status_value as Dictionary
	return {}


func tear_down_hermes_shoes_fx(free_host: bool = false) -> void:
	if _hermes_field_renderer != null and _hermes_field_renderer.has_method("tear_down_hermes_shoes_fx"):
		_hermes_field_renderer.tear_down_hermes_shoes_fx(free_host)


func draw_field_effects(
	runtime: Object,
	canvas: CanvasItem,
	shake_offset: Vector2,
	ragnarok_impact_effect_duration: float,
	_ragnarok_electric_stun_intensity: float,
	perf_logger: Object = null,
	timer_stack: Object = null,
	constants: Dictionary = {},
	draw_context: Dictionary = {}
) -> void:
	if canvas == null or runtime == null:
		return
	var impact_elapsed: float = runtime.ragnarok_runtime.get_impact_elapsed(runtime)
	var impact_active: bool = impact_elapsed < ragnarok_impact_effect_duration
	var stun_active: bool = runtime.ragnarok_boss_stun_timer_frames > 0.0
	var poseidon_visible: bool = runtime.poseidon_capture_active or runtime.poseidon_vortex_active or not runtime.poseidon_particles.is_empty() or not runtime.poseidon_water_trail.is_empty() or runtime.poseidon_explosion_active
	var knee_pads_visible: bool = runtime.knee_pads_flash_timer_frames > 0.0 or not runtime.knee_pads_particles.is_empty()
	var soul_burst_visible: bool = runtime.soul_burst_effect_timer_frames > 0.0 or not runtime.soul_burst_particles.is_empty() or not runtime.soul_burst_shockwaves.is_empty() or not runtime.soul_burst_wind_trails.is_empty()
	var foul_whistle_visible: bool = runtime.foul_whistle_state.animation_active
	var revival_visible: bool = runtime.revival_state.is_effect_active()
	var sensor_visible: bool = runtime.sensor_auto_dash_effect_timer_frames > 0.0
	var venom_mist_visible: bool = runtime.venom_mist_field_active
	var rainbow_glove_visible: bool = runtime.rainbow_fur_glove_aura_timer_frames > 0.0 or not runtime.rainbow_fur_glove_particles.is_empty()
	var adversity_armor_visible: bool = runtime.adversity_armor_runtime.is_effect_active(runtime)
	var shrapnel_armor_visible: bool = runtime.shrapnel_armor_runtime.is_effect_active(runtime)
	var celestial_armor_visible: bool = runtime.celestial_armor_state.is_wave_active()
	var yangui_hoechun_visible: bool = runtime.yangui_hoechun_runtime.has_visible_effects()
	var hermes_visible: bool = runtime.hermes_shoes_state.is_visible(runtime.is_hermes_shoes_active())
	var baal_visible: bool = runtime.baal_boots_effect_state.is_visible(
		runtime.baal_boots_weather_state.cinematic_active,
		runtime.baal_boots_weather_state.round_effect_active
	)
	var horn_strawberry_transformed: bool = runtime.is_horn_strawberry_transformed()
	var horn_strawberry_effect_visible: bool = runtime.horn_strawberry_mask_runtime.has_visible_effects(runtime)
	var horn_strawberry_context: Dictionary = {}
	if horn_strawberry_transformed or horn_strawberry_effect_visible:
		horn_strawberry_context = runtime.get_horn_strawberry_context()
	if not horn_strawberry_context.is_empty():
		horn_strawberry_effect_visible = horn_strawberry_effect_visible or _horn_strawberry_field_renderer.is_transform_visible(horn_strawberry_context)
	var horn_strawberry_visible: bool = (
		horn_strawberry_transformed
		or horn_strawberry_effect_visible
	)
	var acquisition_visible: bool = runtime.acquisition_cinematic != null and runtime.acquisition_cinematic.is_active()
	if not impact_active and not stun_active and runtime.ragnarok_sparks.is_empty() and not poseidon_visible and not knee_pads_visible and not soul_burst_visible and not foul_whistle_visible and not revival_visible and not sensor_visible and not venom_mist_visible and not rainbow_glove_visible and not adversity_armor_visible and not shrapnel_armor_visible and not celestial_armor_visible and not yangui_hoechun_visible and not hermes_visible and not baal_visible and not horn_strawberry_visible and not acquisition_visible:
		return
	_record_visible_counters(perf_logger, {
		"ragnarok_impact": impact_active,
		"ragnarok_stun": stun_active,
		"ragnarok_sparks": not runtime.ragnarok_sparks.is_empty(),
		"poseidon": poseidon_visible,
		"knee_pads": knee_pads_visible,
		"soul_burst": soul_burst_visible,
		"foul_whistle": foul_whistle_visible,
		"revival": revival_visible,
		"sensor": sensor_visible,
		"venom_mist": venom_mist_visible,
		"rainbow_fur_glove": rainbow_glove_visible,
		"adversity_armor": adversity_armor_visible,
		"shrapnel_armor": shrapnel_armor_visible,
		"celestial_armor": celestial_armor_visible,
		"yangui_hoechun": yangui_hoechun_visible,
		"hermes_shoes": hermes_visible,
		"baal_boots": baal_visible,
		"horn_strawberry_effect": horn_strawberry_effect_visible,
		"horn_strawberry_timer": horn_strawberry_transformed,
		"acquisition_cinematic": acquisition_visible,
	})
	var detail_perf_logger: Object = perf_logger if _should_record_field_detail(perf_logger) else null
	var field_size: Vector2 = Vector2(float(draw_context.get("width", _as_vector2(constants.get("field_size", Vector2(760.0, 750.0)), Vector2(760.0, 750.0)).x)), 750.0)
	if yangui_hoechun_visible:
		var yangui_sample_start: int = _perf_begin(detail_perf_logger)
		_yangui_hoechun_field_renderer.draw_effect(
			canvas,
			shake_offset,
			runtime.yangui_hoechun_runtime.get_draw_context()
		)
		_perf_end(detail_perf_logger, "mythic.yangui_hoechun", yangui_sample_start)
	if horn_strawberry_effect_visible:
		var horn_sample_start: int = _perf_begin(detail_perf_logger)
		if horn_strawberry_context.is_empty():
			horn_strawberry_context = runtime.get_horn_strawberry_context()
		_horn_strawberry_field_renderer.draw_horn_strawberry_effects(
			canvas,
			shake_offset,
			horn_strawberry_context,
			runtime.get_horn_strawberry_eat_context() if _state_has_visible_effects(runtime.horn_strawberry_eat_state) else {},
			runtime.get_horn_strawberry_field_context() if _state_has_visible_effects(runtime.horn_strawberry_field_state) else {},
			runtime.get_horn_strawberry_horn_charge_context() if _state_has_visible_effects(runtime.horn_strawberry_horn_charge_state) else {},
			runtime.get_horn_strawberry_bomb_context() if _state_has_visible_effects(runtime.horn_strawberry_bomb_state) else {},
			{
				"projectiles": MAX_RENDERED_HORN_STRAWBERRY_PROJECTILES,
				"barriers": MAX_RENDERED_HORN_STRAWBERRY_BARRIERS,
				"trails": MAX_RENDERED_HORN_STRAWBERRY_TRAILS,
				"bombs": MAX_RENDERED_HORN_STRAWBERRY_BOMBS,
				"explosions": MAX_RENDERED_HORN_STRAWBERRY_EXPLOSIONS,
				"paint": MAX_RENDERED_HORN_STRAWBERRY_PAINT,
			},
			draw_context
		)
		_perf_end(detail_perf_logger, "mythic.horn_strawberry", horn_sample_start)
	if baal_visible:
		var baal_sample_start: int = _perf_begin(detail_perf_logger)
		runtime.baal_boots_effect_renderer.draw(
			canvas,
			shake_offset,
			runtime.baal_boots_weather_state,
			runtime.baal_boots_effect_state,
			field_size,
			runtime.baal_boots_runtime.get_weather_color(runtime.baal_boots_weather_state.get_draw_weather_type()),
			WideFloor.grade_band_field_px(draw_context, field_size.x)
		)
		_perf_end(detail_perf_logger, "mythic.baal_boots", baal_sample_start)
	if hermes_visible:
		var hermes_sample_start: int = _perf_begin(detail_perf_logger)
		_hermes_field_renderer.field_width = field_size.x
		_hermes_field_renderer.draw_hermes_shoes_effect(
			canvas,
			shake_offset,
			runtime.hermes_shoes_state,
			runtime.is_hermes_shoes_active(),
			float(constants.get("hermes_trail_life_frames", 24.0)),
			float(constants.get("hermes_move_trail_threshold", 2.0))
		)
		_perf_end(detail_perf_logger, "mythic.hermes_shoes", hermes_sample_start)
	if venom_mist_visible:
		var venom_sample_start: int = _perf_begin(detail_perf_logger)
		_draw_venom_mist_effect(
			runtime,
			canvas,
			shake_offset,
			float(constants.get("venom_mist_radius", 120.0)),
			draw_context
		)
		_perf_end(detail_perf_logger, "mythic.venom_mist", venom_sample_start)
	if rainbow_glove_visible:
		var rainbow_sample_start: int = _perf_begin(detail_perf_logger)
		_aura_field_renderer.draw_rainbow_fur_glove_effect(
			canvas,
			shake_offset,
			runtime.rainbow_fur_glove_aura_center,
			runtime.rainbow_fur_glove_aura_life_frames,
			runtime.rainbow_fur_glove_aura_timer_frames,
			runtime.rainbow_fur_glove_aura_phase,
			runtime.rainbow_fur_glove_particles,
			_as_array(constants.get("rainbow_fur_glove_colors", [])),
			MAX_RENDERED_RAINBOW_FUR_GLOVE_PARTICLES,
			RAINBOW_FUR_GLOVE_RING_SEGMENTS
		)
		_perf_end(detail_perf_logger, "mythic.rainbow_fur_glove", rainbow_sample_start)
	if adversity_armor_visible:
		var adversity_sample_start: int = _perf_begin(detail_perf_logger)
		_armor_field_renderer.draw_adversity_armor_effect(
			canvas,
			shake_offset,
			runtime.get_adversity_armor_context(),
			runtime.adversity_armor_aura_particles,
			runtime.adversity_armor_barrier_particles,
			timer_stack,
			MAX_RENDERED_ADVERSITY_ARMOR_PARTICLES,
			ADVERSITY_ARMOR_TIMER_BAR_SIZE,
			ADVERSITY_ARMOR_TIMER_BAR_MARGIN,
			ADVERSITY_ARMOR_TIMER_STACK_SPACING,
			ADVERSITY_ARMOR_TIMER_STACK_KEY
		)
		_perf_end(detail_perf_logger, "mythic.adversity_armor", adversity_sample_start)
	if shrapnel_armor_visible:
		var shrapnel_sample_start: int = _perf_begin(detail_perf_logger)
		_armor_field_renderer.draw_shrapnel_armor_effect(
			canvas,
			shake_offset,
			runtime.shrapnel_armor_flash_timer_frames,
			runtime.shrapnel_armor_flash_center,
			runtime.shrapnel_armor_shards,
			runtime.shrapnel_armor_dust_particles,
			runtime.shrapnel_armor_boss_impact_timer_frames,
			runtime.shrapnel_armor_boss_impact_center,
			float(constants.get("shrapnel_armor_flash_frames", 8.0)),
			float(constants.get("shrapnel_armor_shard_life_frames", 120.0)),
			float(constants.get("shrapnel_armor_boss_impact_frames", 15.0)),
			MAX_RENDERED_SHRAPNEL_ARMOR_SHARDS,
			MAX_RENDERED_SHRAPNEL_ARMOR_TRAIL_POINTS,
			MAX_RENDERED_SHRAPNEL_ARMOR_DUST_PARTICLES,
			SHRAPNEL_ARMOR_FLASH_ARC_SEGMENTS,
			SHRAPNEL_ARMOR_BOSS_IMPACT_ARC_SEGMENTS
		)
		_perf_end(detail_perf_logger, "mythic.shrapnel_armor", shrapnel_sample_start)
	if celestial_armor_visible:
		var celestial_sample_start: int = _perf_begin(detail_perf_logger)
		_aura_field_renderer.draw_celestial_armor_effect(
			canvas,
			shake_offset,
			runtime.celestial_armor_state,
			float(constants.get("celestial_wave_radius_max", 110.0)),
			int(constants.get("celestial_shard_count", 10)),
			int(constants.get("celestial_arc_segments", 18))
		)
		_perf_end(detail_perf_logger, "mythic.celestial_armor", celestial_sample_start)
	if poseidon_visible:
		var poseidon_sample_start: int = _perf_begin(detail_perf_logger)
		_poseidon_field_renderer.draw_poseidon_effects(
			canvas,
			shake_offset,
			runtime.poseidon_water_trail,
			runtime.poseidon_particles,
			runtime.poseidon_explosion_active,
			runtime.poseidon_player_center,
			runtime.poseidon_explosion_timer,
			runtime.poseidon_explosion_particles,
			float(constants.get("poseidon_explosion_flash_duration", 0.4)),
			MAX_RENDERED_POSEIDON_WATER_TRAIL,
			MAX_RENDERED_POSEIDON_PARTICLES,
			MAX_RENDERED_POSEIDON_EXPLOSION_PARTICLES,
			MAX_POSEIDON_TRAIL_ARCS,
			POSEIDON_TRAIL_ARC_SEGMENTS
		)
		_perf_end(detail_perf_logger, "mythic.poseidon", poseidon_sample_start)
	if knee_pads_visible:
		var knee_sample_start: int = _perf_begin(detail_perf_logger)
		_momentum_field_renderer.draw_knee_pads_effects(
			canvas,
			shake_offset,
			runtime.knee_pads_flash_center,
			runtime.knee_pads_flash_timer_frames,
			runtime.knee_pads_particles,
			float(constants.get("knee_pads_flash_duration_frames", 30.0)),
			MAX_RENDERED_KNEE_PADS_PARTICLES,
			KNEE_PADS_RING_SEGMENTS
		)
		_perf_end(detail_perf_logger, "mythic.knee_pads", knee_sample_start)
	if soul_burst_visible:
		var soul_sample_start: int = _perf_begin(detail_perf_logger)
		_momentum_field_renderer.draw_soul_burst_effects(
			canvas,
			shake_offset,
			runtime.soul_burst_center,
			runtime.soul_burst_direction,
			runtime.soul_burst_wind_trails,
			runtime.soul_burst_shockwaves,
			runtime.soul_burst_particles,
			float(constants.get("soul_burst_particle_alpha_cutoff", 0.02)),
			MAX_RENDERED_SOUL_BURST_WIND_TRAILS,
			MAX_RENDERED_SOUL_BURST_SHOCKWAVES,
			MAX_RENDERED_SOUL_BURST_PARTICLES,
			SOUL_BURST_ELLIPSE_SEGMENTS
		)
		_perf_end(detail_perf_logger, "mythic.soul_burst", soul_sample_start)
	if foul_whistle_visible:
		var foul_sample_start: int = _perf_begin(detail_perf_logger)
		_sync_foul_whistle_reversal(runtime, canvas, shake_offset, field_size, draw_context)
		_perf_end(detail_perf_logger, "mythic.foul_whistle", foul_sample_start)
	if revival_visible:
		var revival_sample_start: int = _perf_begin(detail_perf_logger)
		runtime.revival_runtime.draw_effect(runtime, canvas, shake_offset, field_size)
		_perf_end(detail_perf_logger, "mythic.revival", revival_sample_start)
	if sensor_visible:
		var sensor_sample_start: int = _perf_begin(detail_perf_logger)
		runtime.support_effect_renderer.draw_sensor_auto_dash_effect(
			canvas,
			shake_offset,
			runtime.sensor_auto_dash_effect_timer_frames,
			runtime.sensor_auto_dash_center,
			runtime.sensor_last_dash_direction,
			float(constants.get("sensor_auto_dash_effect_frames", 34.0))
		)
		_perf_end(detail_perf_logger, "mythic.sensor", sensor_sample_start)
	var center: Vector2 = runtime.ragnarok_impact_center + shake_offset
	if impact_active:
		var impact_sample_start: int = _perf_begin(detail_perf_logger)
		_ragnarok_field_renderer.draw_ragnarok_impact_rings(
			canvas,
			center,
			impact_elapsed,
			ragnarok_impact_effect_duration,
			RAGNAROK_IMPACT_RING_SEGMENTS
		)
		_perf_end(detail_perf_logger, "mythic.ragnarok_impact", impact_sample_start)
	# Ragnarok's on-boss electric arcs are now drawn by the shared, source-agnostic
	# BossElectrocutionFieldHost (driven from the boss actor renderer via the
	# `ragnarok_hammer_electric_stun_active` flag), so the "감전" symptom matches
	# every other electric stun. Only the ragnarok-specific impact rings + sparks
	# stay here; `draw_ragnarok_electric_stun_overlay` (and the now-unused
	# `_ragnarok_electric_stun_intensity` arg) are intentionally retired but kept
	# as an immediate-draw fallback reference in the field renderer.
	if not runtime.ragnarok_sparks.is_empty():
		var sparks_sample_start: int = _perf_begin(detail_perf_logger)
		_ragnarok_field_renderer.draw_ragnarok_sparks(
			canvas,
			center,
			runtime.ragnarok_sparks,
			MAX_RENDERED_RAGNAROK_SPARKS,
			float(constants.get("ragnarok_particle_alpha_cutoff", 0.02))
		)
		_perf_end(detail_perf_logger, "mythic.ragnarok_sparks", sparks_sample_start)
	if horn_strawberry_transformed:
		var horn_timer_sample_start: int = _perf_begin(detail_perf_logger)
		if horn_strawberry_context.is_empty():
			horn_strawberry_context = runtime.get_horn_strawberry_context()
		_horn_strawberry_timer_renderer.draw_transform_timer_gauge(
			canvas,
			timer_stack,
			horn_strawberry_context,
			HORN_STRAWBERRY_TIMER_BAR_SIZE,
			HORN_STRAWBERRY_TIMER_BAR_MARGIN,
			HORN_STRAWBERRY_TIMER_STACK_SPACING,
			HORN_STRAWBERRY_TIMER_STACK_KEY
		)
		_perf_end(detail_perf_logger, "mythic.horn_strawberry_timer", horn_timer_sample_start)
	if acquisition_visible:
		if runtime.acquisition_cinematic != null:
			var acquisition_sample_start: int = _perf_begin(detail_perf_logger)
			runtime.acquisition_cinematic.draw(canvas, shake_offset)
			_perf_end(detail_perf_logger, "mythic.acquisition_cinematic", acquisition_sample_start)


func _as_array(value: Variant) -> Array:
	if value is Array:
		return value
	return []


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _draw_venom_mist_effect(
	runtime: Object,
	canvas: CanvasItem,
	shake_offset: Vector2,
	radius: float,
	draw_context: Dictionary
) -> void:
	var host := _get_or_attach_venom_mist_fx_host(canvas)
	if host == null or not host.has_method("sync_state"):
		return
	var game_offset := _as_vector2(draw_context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var render_scale: float = maxf(0.001, float(draw_context.get("render_scale", 1.0)))
	var playfield_center: Vector2 = runtime.venom_mist_center + shake_offset
	var state := {
		"screen_center": game_offset + playfield_center * render_scale,
		"field_size": Vector2(float(draw_context.get("width", 760.0)), 750.0),
		"game_offset": game_offset,
		"render_scale": render_scale,
		"radius": radius,
		"alpha": runtime.venom_mist_runtime.get_alpha(runtime),
		"boss_in_field": runtime.venom_mist_boss_in_field,
		"quality_scale": BattleRenderQuality.effect_scale(draw_context),
	}
	host.sync_state(state, runtime.venom_mist_field_active)


func _get_or_attach_venom_mist_fx_host(canvas: CanvasItem) -> Node:
	if not (canvas is Node):
		return null
	var parent := canvas as Node
	if (
		_is_valid_venom_mist_fx_host()
		and _venom_mist_fx_canvas == canvas
		and _venom_mist_fx_host.get_parent() == parent
	):
		_venom_mist_fx_add_pending = false
		BattleDetachedFxHostRegistry.register_target(
			_venom_mist_fx_host,
			parent,
			BattleDetachedFxHostRegistry.GROUP_CORE_BATTLE_PRESENTATION
		)
		return _venom_mist_fx_host if _venom_mist_fx_host.is_inside_tree() else null
	var existing: Node = parent.get_node_or_null(VENOM_MIST_FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		if (
			_is_valid_venom_mist_fx_host()
			and _venom_mist_fx_host != existing
			and _venom_mist_fx_host.get_parent() == null
		):
			_venom_mist_fx_host.free()
		_venom_mist_fx_host = existing
		_venom_mist_fx_canvas = canvas
		_venom_mist_fx_add_pending = false
		BattleDetachedFxHostRegistry.register_target(
			existing,
			parent,
			BattleDetachedFxHostRegistry.GROUP_CORE_BATTLE_PRESENTATION
		)
		return existing if existing.is_inside_tree() else null
	# Draw is never allowed to allocate this pipeline. Boot prewarm owns the
	# complete detached host; the draw path only attaches that ready instance.
	if not _is_valid_venom_mist_fx_host() or _venom_mist_fx_add_pending:
		return null
	_venom_mist_fx_canvas = canvas
	_venom_mist_fx_add_pending = true
	BattleDetachedFxHostRegistry.register_target(
		_venom_mist_fx_host,
		parent,
		BattleDetachedFxHostRegistry.GROUP_CORE_BATTLE_PRESENTATION
	)
	parent.call_deferred("add_child", _venom_mist_fx_host)
	return null


func _is_valid_venom_mist_fx_host() -> bool:
	return (
		_venom_mist_fx_host != null
		and is_instance_valid(_venom_mist_fx_host)
		and not _venom_mist_fx_host.is_queued_for_deletion()
	)


# 반전결 발동 연출: 부트 프리웜이 텍스처를 굽고 노드 그래프까지 만든다(그리기 경로는 생성·굽기 금지, GRT-003/063).
func _prewarm_foul_whistle_fx_host() -> void:
	FoulWhistleReversalFxHost.prewarm_assets()
	if _is_valid_foul_whistle_fx_host():
		return
	# 앞 호스트가 전투 캔버스와 함께 사라졌으면 붙임 상태도 새로 시작한다.
	_foul_whistle_fx_canvas = null
	_foul_whistle_fx_add_pending = false
	_foul_whistle_fx_host = FoulWhistleReversalFxHost.new()
	_foul_whistle_fx_host.name = FoulWhistleReversalFxHost.HOST_NAME
	_foul_whistle_fx_host.prewarm_node_pipeline()


func get_foul_whistle_pipeline_status() -> Dictionary:
	var status := {
		"assets_ready": FoulWhistleReversalFxHost.is_assets_ready(),
		"host_prewarmed": _is_valid_foul_whistle_fx_host(),
		"host_attached": _is_valid_foul_whistle_fx_host() and _foul_whistle_fx_host.is_inside_tree(),
		"host_add_pending": _foul_whistle_fx_add_pending,
	}
	if _is_valid_foul_whistle_fx_host() and _foul_whistle_fx_host.has_method("get_debug_status"):
		status["host"] = _foul_whistle_fx_host.get_debug_status()
	return status


func get_foul_whistle_fx_host() -> Node:
	return _foul_whistle_fx_host if _is_valid_foul_whistle_fx_host() else null


# 발동 중 프레임마다: 상태와 배치(전장 오프셋·배율·폭·반전·셰이크·품질)를 넘긴다. 그림과 숨김은 호스트가 상태로 정한다.
func _sync_foul_whistle_reversal(
	runtime: Object,
	canvas: CanvasItem,
	shake_offset: Vector2,
	field_size: Vector2,
	draw_context: Dictionary
) -> void:
	var host := _get_or_attach_foul_whistle_fx_host(canvas)
	if host == null or not host.has_method("sync_state"):
		return
	host.sync_state(runtime.foul_whistle_state, {
		"game_offset": _as_vector2(draw_context.get("game_offset", Vector2.ZERO), Vector2.ZERO),
		"render_scale": maxf(0.001, float(draw_context.get("render_scale", 1.0))),
		"width": field_size.x,
		"mirrored": BattleSceneOwnerReader.is_alice_mirror_context(draw_context),
		"shake_offset": shake_offset,
		"quality": BattleRenderQuality.effect_scale(draw_context),
	})


# 그리기 경로는 부트가 만든 호스트를 레지스트리 스크린 스코프에 붙이기만 한다(생성 금지, GRT-063). 붙는 것은 지연이라
# 첫 프레임은 null 이고, 아직 안 붙었으면(스코프가 새로 생긴 캔버스 등) 다시 붙인다(레지스트리 등록은 중복되지 않는다).
func _get_or_attach_foul_whistle_fx_host(canvas: CanvasItem) -> Node:
	if not (canvas is Node) or not _is_valid_foul_whistle_fx_host():
		return null
	var parent := canvas as Node
	if (
		_foul_whistle_fx_canvas == canvas
		and _foul_whistle_fx_host.is_inside_tree()
		and BattleDetachedFxHostRegistry.is_host_on_canvas(_foul_whistle_fx_host, parent)
	):
		_foul_whistle_fx_add_pending = false
		return _foul_whistle_fx_host
	_foul_whistle_fx_canvas = canvas
	_foul_whistle_fx_add_pending = true
	_foul_whistle_fx_host.attach_to_canvas(parent, true)
	return null


func _is_valid_foul_whistle_fx_host() -> bool:
	return (
		_foul_whistle_fx_host != null
		and is_instance_valid(_foul_whistle_fx_host)
		and not _foul_whistle_fx_host.is_queued_for_deletion()
	)


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _should_record_field_detail(perf_logger: Object) -> bool:
	if perf_logger == null:
		return false
	if perf_logger.has_method("is_enabled") and not bool(perf_logger.is_enabled()):
		return false
	return perf_logger.has_method("begin_sample") and perf_logger.has_method("finish_sample")


func _should_sample_detail(perf_logger: Object, label: String) -> bool:
	if perf_logger == null or not perf_logger.has_method("should_sample_detail"):
		return false
	return bool(perf_logger.should_sample_detail(label))


func _record_visible_counters(perf_logger: Object, visibility: Dictionary) -> void:
	if perf_logger == null or not perf_logger.has_method("record_counter_sample"):
		return
	if perf_logger.has_method("is_enabled") and not bool(perf_logger.is_enabled()):
		return
	for key_value in visibility.keys():
		if bool(visibility.get(key_value, false)):
			perf_logger.record_counter_sample("mythic.visible.%s" % str(key_value), 1.0)


func _state_has_visible_effects(state: Object) -> bool:
	return state != null and state.has_method("has_visible_effects") and bool(state.has_visible_effects())


func _recent_start(source: Array, render_limit: int) -> int:
	if render_limit < 0:
		return 0
	return max(0, source.size() - max(0, render_limit))


func get_render_budget_status() -> Dictionary:
	return {
		"venom_mist_particle_render_limit": MAX_RENDERED_VENOM_MIST_PARTICLES,
		"rainbow_fur_glove_particle_render_limit": MAX_RENDERED_RAINBOW_FUR_GLOVE_PARTICLES,
		"shrapnel_armor_shard_render_limit": MAX_RENDERED_SHRAPNEL_ARMOR_SHARDS,
		"shrapnel_armor_trail_render_limit": MAX_RENDERED_SHRAPNEL_ARMOR_TRAIL_POINTS,
		"shrapnel_armor_dust_render_limit": MAX_RENDERED_SHRAPNEL_ARMOR_DUST_PARTICLES,
		"knee_pads_particle_render_limit": MAX_RENDERED_KNEE_PADS_PARTICLES,
		"soul_burst_wind_trail_render_limit": MAX_RENDERED_SOUL_BURST_WIND_TRAILS,
		"soul_burst_shockwave_render_limit": MAX_RENDERED_SOUL_BURST_SHOCKWAVES,
		"soul_burst_particle_render_limit": MAX_RENDERED_SOUL_BURST_PARTICLES,
		"poseidon_water_trail_render_limit": MAX_RENDERED_POSEIDON_WATER_TRAIL,
		"poseidon_particle_render_limit": MAX_RENDERED_POSEIDON_PARTICLES,
		"poseidon_explosion_particle_render_limit": MAX_RENDERED_POSEIDON_EXPLOSION_PARTICLES,
		"ragnarok_spark_render_limit": MAX_RENDERED_RAGNAROK_SPARKS,
		"poseidon_trail_arc_render_limit": MAX_POSEIDON_TRAIL_ARCS,
	}
