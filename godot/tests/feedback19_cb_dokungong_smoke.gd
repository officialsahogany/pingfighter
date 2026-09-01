extends SceneTree

# expect-zero-object-leaks

const BattleDetachedFxHostRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const MythicItemCatalog := preload("res://scripts/items/mythic_item_catalog.gd")
const MythicItemFieldEffectRenderer := preload("res://scripts/items/mythic_item_field_effect_renderer.gd")
const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")
const MythicItemVenomMistFxHost := preload("res://scripts/items/mythic_item_venom_mist_fx_host.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const ViperSkillNerveStrikeRuntime := preload("res://scripts/characters/viper_skill_nerve_strike_runtime.gd")

const ITEM_ID := "venom_mist_gauntlet"
const PLAYFIELD_SIZE := Vector2(760.0, 750.0)

var _failures: Array[String] = []
var _pipeline_reverse_red_assertions := 0
var _lod_reverse_red_assertions := 0


class FakeOwner:
	extends RefCounted

	var equipment_slots: Dictionary = {}
	var passive_item_inventory: Array = []
	var passive_item_slots: Dictionary = {}
	var equipped_passive_items: Dictionary = {}
	var mythic_item_state: Dictionary = {}
	var selected_character_type := "viper"
	var current_stage := 1
	var boss_pos := Vector2(330.0, 25.0)
	var boss_paddle_width := 100.0
	var boss_hitbox_height := 40.0

	func queue_redraw() -> void:
		pass


class FakeAudio:
	extends RefCounted

	func play_active_item() -> void:
		pass

	func play_item_get() -> void:
		pass


class FakeRegistry:
	extends RefCounted

	var runtime: Object
	var audio := FakeAudio.new()

	func _init(next_runtime: Object) -> void:
		runtime = next_runtime

	func get_instance(key: String) -> Object:
		match key:
			"mythic_item_runtime":
				return runtime
			"game_audio":
				return audio
		return null


class FakeViperAudioRouter:
	extends RefCounted

	func play_phantom_show_sound(_deps: Dictionary) -> void:
		pass


class FakeViperActionRouter:
	extends RefCounted

	func trigger_feedback(_deps: Dictionary, _duration: float, _strength: float) -> void:
		pass

	func award_skill_gold(_deps: Dictionary, _amount: int, _config: Dictionary) -> Dictionary:
		return {}


class FakeViperVisibility:
	extends RefCounted

	func get_mythic_item_runtime(deps: Dictionary) -> Object:
		return deps.get("mythic_item_runtime", null)


class FakeNerveRuntime:
	extends RefCounted

	var nerve_strike_freeze_active := false
	var nerve_strike_slash_center := Vector2(380.0, 84.0)
	var audio_router := FakeViperAudioRouter.new()
	var runtime_action_router := FakeViperActionRouter.new()
	var visibility_query := FakeViperVisibility.new()


class DrawHarness:
	extends Node2D

	var runtime: Object = null
	var draw_context := {
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
		"selected_character_type": "viper",
	}

	func _draw() -> void:
		if runtime != null:
			runtime.draw_field_effects(self, null, Vector2.ZERO, null, null, draw_context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var previous_conversion := PerkConversionFlags.is_enabled()
	PerkConversionFlags.debug_set_enabled(false)
	_verify_catalog_api_for_all_locales()
	await _verify_pipeline_disabled_fixture_red()
	await _verify_production_vfx_and_lifecycle()
	LanguageSettings.set_test_locale_override("")
	PerkConversionFlags.debug_set_enabled(previous_conversion)
	if _failures.is_empty():
		print("feedback19_cb_dokungong_smoke: perk_locales=7 item_locales=7 production_frames=4 cleanup_boundaries=6")
		print("feedback19_cb_dokungong_smoke: pipeline_reverse_red=%d lod_reverse_red=%d" % [_pipeline_reverse_red_assertions, _lod_reverse_red_assertions])
		print("feedback19_cb_dokungong_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_catalog_api_for_all_locales() -> void:
	var locale_tokens := {
		"ko": ["화랑비천각", "독영절맥"],
		"en": ["Hwarang Kick", "Nerve Strike"],
		"zh": ["花郎踢", "毒影截脉"],
		"ja": ["花郎キック", "毒影截脈"],
		"es": ["Patada Hwarang", "Corte del meridiano de sombra venenosa"],
		"pt_BR": ["Chute Hwarang", "Corte do meridiano da sombra venenosa"],
		"ru": ["Hwarang", "Рассечение меридианов ядовитой тенью"],
	}
	var perk_catalog := RuntimePerkCatalog.new()
	var item_catalog := MythicItemCatalog.new()
	for locale: String in locale_tokens.keys():
		LanguageSettings.set_test_locale_override(locale)
		var perk_data: Dictionary = perk_catalog.get_perk_data(ITEM_ID)
		var perk_detail := str(perk_data.get("detail", ""))
		var item_data: Dictionary = item_catalog.build_item_by_name(ITEM_ID)
		var item_detail := str(item_data.get("description", ""))
		var tokens: Array = locale_tokens[locale]
		_expect(not perk_data.is_empty(), "%s perk catalog API must return Dokungong" % locale)
		_expect(perk_detail.contains(str(tokens[0])), "%s Dokungong perk detail must name Hwarang Kick" % locale)
		_expect(perk_detail.contains(str(tokens[1])), "%s Dokungong perk detail must name Nerve Strike" % locale)
		_expect(not item_data.is_empty(), "%s item catalog API must return Venom Mist Gauntlet" % locale)
		_expect(item_detail.contains(str(tokens[0])), "%s Venom Mist Gauntlet description must name Hwarang Kick" % locale)
		_expect(item_detail.contains(str(tokens[1])), "%s Venom Mist Gauntlet description must name Nerve Strike" % locale)
		if locale == "ko":
			_expect(not perk_detail.contains("—") and not perk_detail.contains("…"), "Korean perk detail must keep the no-em-dash and '..' punctuation policy")
			_expect(not item_detail.contains("—") and not item_detail.contains("…"), "Korean item detail must keep the no-em-dash and '..' punctuation policy")
	LanguageSettings.set_test_locale_override("")


func _verify_pipeline_disabled_fixture_red() -> void:
	var env_key := MythicItemFieldEffectRenderer.VENOM_MIST_PIPELINE_REVERSE_FIXTURE_ENV
	var had_previous := OS.has_environment(env_key)
	var previous_value := OS.get_environment(env_key)
	OS.set_environment(env_key, "1")
	var runtime := MythicItemRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new(runtime)
	while not runtime.prewarm_initialization_step(false):
		pass
	runtime.debug_management_menu = null
	runtime.prewarm_assets()
	_expect(runtime.equip_item(ITEM_ID, owner, registry, {
		"mist_trigger_chance_pct": 100.0,
		"mist_duration_sec": 3.0,
	}, false), "pipeline reverse fixture must still equip Dokungong")
	runtime.try_spawn_venom_mist_at_boss(Vector2(380.0, 84.0), {"registry": registry}, true)
	var canvas := DrawHarness.new()
	canvas.name = "Feedback19DokungongPipelineReverseCanvas"
	canvas.runtime = runtime
	get_root().add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = runtime.get_venom_mist_fx_pipeline_status()
	var host_status: Dictionary = status.get("host", {})
	_pipeline_reverse_red_assertions = 0
	if not bool(status.get("host_prewarmed", false)):
		_pipeline_reverse_red_assertions += 1
	if not bool(status.get("host_attached", false)):
		_pipeline_reverse_red_assertions += 1
	if not bool(host_status.get("visible", false)):
		_pipeline_reverse_red_assertions += 1
	_expect(
		_pipeline_reverse_red_assertions == 3,
		"pipeline-disabled fixture must turn prewarm, attachment, and visibility contracts RED"
	)
	canvas.queue_free()
	await process_frame
	_restore_environment(env_key, had_previous, previous_value)


func _verify_production_vfx_and_lifecycle() -> void:
	var runtime := MythicItemRuntime.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new(runtime)
	while not runtime.prewarm_initialization_step(false):
		pass
	# Keep this isolated worktree focused on the production runtime prewarm call;
	# the optional F4 icon menu owns unrelated LFS-heavy assets.
	runtime.debug_management_menu = null
	runtime.prewarm_assets()
	var pipeline_before: Dictionary = runtime.get_venom_mist_fx_pipeline_status()
	_expect(bool(pipeline_before.get("host_prewarmed", false)), "boot prewarm must construct the detached Venom Mist host before draw")
	_expect(bool(pipeline_before.get("texture_fragments_ready", false)), "Venom Mist texture fragments must be prewarmed")
	_expect(bool(pipeline_before.get("mix_smoke_shader_ready", false)), "Venom Mist MIX smoke shader must be prewarmed")
	_expect(bool(pipeline_before.get("bright_mix_core_ready", false)), "Venom Mist must retain a bright filled MIX identity core")
	_expect(bool(pipeline_before.get("gpu_particles_ready", false)), "Venom Mist GPU particles must be prewarmed")
	_expect(float(pipeline_before.get("particle_lod_attenuation_threshold", 0.0)) > BattleRenderQuality.FPS_CAP_EFFECT_SCALE, "Venom Mist LOD attenuation threshold must lie inside the production quality range")
	_expect(str(pipeline_before.get("dark_body_blend", "")) == "mix", "dark smoke identity must not use ADD blending")
	_expect(str(pipeline_before.get("highlight_blend", "")) == "add", "only Venom Mist highlights should use ADD blending")
	_expect(str(pipeline_before.get("presentation_rng_domain", "")) == "gpu_particles", "presentation particles must use an RNG domain independent from gameplay")
	_expect(runtime.equip_item(ITEM_ID, owner, registry, {
		"mist_trigger_chance_pct": 100.0,
		"mist_duration_sec": 3.0,
	}, false), "Dokungong must equip before the production Nerve Strike trigger")
	var viper_runtime := FakeNerveRuntime.new()
	ViperSkillNerveStrikeRuntime._apply_dash_hit(
		viper_runtime,
		{},
		{},
		{"mythic_item_runtime": runtime, "registry": registry},
		{"hit_gold": 60}
	)
	_expect(runtime.is_venom_mist_field_active(), "the real Nerve Strike hit owner must start Venom Mist")
	_expect(runtime.venom_mist_center == viper_runtime.nerve_strike_slash_center, "Nerve Strike must hand its slash center to Venom Mist")
	var canvas := DrawHarness.new()
	canvas.name = "Feedback19DokungongCanvas"
	canvas.runtime = runtime
	get_root().add_child(canvas)
	var observed_alphas: Array[float] = []
	for _frame in range(4):
		runtime.venom_mist_runtime.update_runtime(runtime, owner, registry, 5.0)
		observed_alphas.append(runtime.venom_mist_runtime.get_alpha(runtime))
		canvas.queue_redraw()
		await process_frame
	_expect(observed_alphas[0] > 0.0 and observed_alphas[3] > observed_alphas[0], "production runtime must advance the mist fade across multiple frames")
	var active_status: Dictionary = runtime.get_venom_mist_fx_pipeline_status()
	var host_status: Dictionary = active_status.get("host", {})
	_expect(bool(active_status.get("host_attached", false)), "production draw must attach the prewarmed host")
	_expect(bool(host_status.get("inside_tree", false)) and bool(host_status.get("visible", false)), "attached Venom Mist host must become visible")
	_expect(bool(host_status.get("clip_enabled", false)), "Venom Mist host must enable its playfield clip")
	_expect(_as_vector2(host_status.get("clip_size"), Vector2.ZERO) == PLAYFIELD_SIZE, "Venom Mist clip must stay 760x750 game units")
	_expect(int(host_status.get("fragment_count", 0)) >= 3, "Venom Mist must compose several smoke texture fragments")
	_expect(bool(host_status.get("core_visible", false)), "bright filled core must remain visible under the dark smoke body")
	_expect(bool(host_status.get("boss_in_field", false)), "Venom Mist host must consume the boss-in-field payload")
	_expect(float(host_status.get("boss_emphasis", 0.0)) > 0.0, "boss inside Venom Mist must receive a visible acid-core emphasis cue")
	_verify_presentation_rng_isolation(runtime, registry)
	await _verify_production_lod_attenuation(runtime, canvas)
	for boundary: String in ["score", "serve", "round_restart", "reset"]:
		var cleaned: int = BattleDetachedFxHostRegistry.tear_down_from_canvas(canvas, false)
		_expect(cleaned >= 1, "%s cleanup must reach the registered Venom Mist host" % boundary)
		host_status = runtime.get_venom_mist_fx_pipeline_status().get("host", {})
		_expect(not bool(host_status.get("visible", true)) and not bool(host_status.get("particles_emitting", true)), "%s cleanup must hide the host and stop emission" % boundary)
		_runtime_restart_and_draw(runtime, registry, canvas)
		await process_frame
	runtime.venom_mist_timer_frames = 1.0
	runtime.venom_mist_runtime.update_runtime(runtime, owner, registry, 2.0)
	await process_frame
	host_status = runtime.get_venom_mist_fx_pipeline_status().get("host", {})
	_expect(not runtime.is_venom_mist_field_active(), "natural expiry must end Venom Mist gameplay state")
	_expect(not bool(host_status.get("visible", true)) and not bool(host_status.get("particles_emitting", true)), "natural expiry must tear down the detached host immediately")
	_expect(not runtime.has_visible_field_effects(), "natural expiry must not retain a legacy particle-only draw tail")
	_expect(not runtime.update_gate.has_non_ragnarok_transient_runtime_update_work(runtime), "natural expiry must not retain legacy particle-only update work")
	_verify_legacy_particle_simulation_removed()
	_runtime_restart_and_draw(runtime, registry, canvas)
	await process_frame
	runtime.clear_venom_mist_round_state()
	host_status = runtime.get_venom_mist_fx_pipeline_status().get("host", {})
	_expect(not runtime.is_venom_mist_field_active(), "round clear must remove Venom Mist gameplay state")
	_expect(not bool(host_status.get("visible", true)) and not bool(host_status.get("particles_emitting", true)), "round clear must tear down detached Venom Mist presentation")
	runtime.tear_down_venom_mist_fx(true)
	canvas.queue_free()
	await process_frame


func _runtime_restart_and_draw(runtime: Object, registry: Object, canvas: DrawHarness) -> void:
	runtime.venom_mist_runtime.start_field(runtime, Vector2(380.0, 84.0), registry)
	runtime.venom_mist_runtime.update_runtime(runtime, FakeOwner.new(), registry, 8.0)
	canvas.queue_redraw()


func _verify_presentation_rng_isolation(runtime: Object, registry: Object) -> void:
	seed(190419)
	var expected: float = randf()
	seed(190419)
	runtime.venom_mist_runtime.start_field(runtime, Vector2(380.0, 84.0), registry)
	var actual: float = randf()
	_expect(is_equal_approx(actual, expected), "Venom Mist GPU presentation start must not advance gameplay RNG")
	runtime.venom_mist_runtime.update_runtime(runtime, FakeOwner.new(), registry, 8.0)


func _verify_production_lod_attenuation(runtime: Object, canvas: DrawHarness) -> void:
	var original_max_fps := int(Engine.get("max_fps"))
	var full_status := await _capture_lod_status(runtime, canvas, 90)
	var static_status := await _capture_lod_status(runtime, canvas, 72)
	var high_refresh_status := await _capture_lod_status(runtime, canvas, 144)
	var full_amount := int(full_status.get("particle_effective_amount", 0))
	var full_alpha := float(full_status.get("particle_alpha_scale", 0.0))
	_expect(is_equal_approx(float(full_status.get("quality_scale", 0.0)), 1.0), "90 FPS production state must keep full Venom Mist quality")
	_expect(is_equal_approx(float(static_status.get("quality_scale", 0.0)), BattleRenderQuality.FPS_CAP_EFFECT_SCALE), "72 FPS static-filler production state must reach the shared quality scale")
	_expect(is_equal_approx(float(high_refresh_status.get("quality_scale", 0.0)), BattleRenderQuality.HIGH_REFRESH_EFFECT_SCALE), "144 FPS production state must reach high-refresh LOD")
	for entry: Dictionary in [static_status, high_refresh_status]:
		_expect(int(entry.get("particle_effective_amount", full_amount)) < full_amount, "production LOD must reduce Venom Mist particle count")
		_expect(float(entry.get("particle_alpha_scale", full_alpha)) < full_alpha, "production LOD must reduce Venom Mist particle alpha")
		_expect(bool(entry.get("core_visible", false)), "production LOD must retain the filled Venom Mist identity core")
	var env_key := MythicItemVenomMistFxHost.LOD_ATTENUATION_REVERSE_FIXTURE_ENV
	var had_previous := OS.has_environment(env_key)
	var previous_value := OS.get_environment(env_key)
	OS.set_environment(env_key, "1")
	var reverse_static := await _capture_lod_status(runtime, canvas, 72)
	var reverse_high_refresh := await _capture_lod_status(runtime, canvas, 144)
	_lod_reverse_red_assertions = 0
	for entry: Dictionary in [reverse_static, reverse_high_refresh]:
		if int(entry.get("particle_effective_amount", 0)) >= full_amount:
			_lod_reverse_red_assertions += 1
		if float(entry.get("particle_alpha_scale", 0.0)) >= full_alpha:
			_lod_reverse_red_assertions += 1
	_expect(_lod_reverse_red_assertions == 4, "LOD attenuation removal fixture must turn count and alpha contracts RED in both production LOD states")
	_restore_environment(env_key, had_previous, previous_value)
	Engine.set("max_fps", original_max_fps)
	BattleRenderQuality.reset_cache_for_test()
	canvas.queue_redraw()
	await process_frame


func _capture_lod_status(runtime: Object, canvas: DrawHarness, max_fps: int) -> Dictionary:
	Engine.set("max_fps", max_fps)
	BattleRenderQuality.reset_cache_for_test()
	canvas.queue_redraw()
	await process_frame
	await process_frame
	return runtime.get_venom_mist_fx_pipeline_status().get("host", {})


func _verify_legacy_particle_simulation_removed() -> void:
	var runtime_source := FileAccess.get_file_as_string("res://scripts/items/mythic_item_runtime.gd")
	var helper_source := FileAccess.get_file_as_string("res://scripts/items/mythic_item_venom_mist_runtime.gd")
	_expect(not runtime_source.contains("var venom_mist_particles"), "Mythic runtime must not retain the legacy Venom Mist particle array")
	_expect(not helper_source.contains("func build_particles("), "Venom Mist gameplay owner must not build invisible legacy particles")
	_expect(not helper_source.contains("func update_particles("), "Venom Mist gameplay owner must not simulate invisible legacy particles")


func _restore_environment(key: String, had_previous: bool, previous_value: String) -> void:
	if had_previous:
		OS.set_environment(key, previous_value)
	else:
		OS.unset_environment(key)


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value as Vector2 if value is Vector2 else fallback


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
