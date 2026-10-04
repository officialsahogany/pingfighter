extends SceneTree

const SmasherPowerSmashState := preload("res://scripts/characters/smasher_power_smash_state.gd")
const SmasherPowerSmashActivationController := preload("res://scripts/characters/smasher_power_smash_activation_controller.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const SkillCutinStandardRenderer := preload("res://scripts/hud/skill_cutin_standard_renderer.gd")
const PowerSmashCutinState := preload("res://scripts/characters/smasher_power_smash_cutin_state.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BallUpdateStaticConfig := preload("res://scripts/ball/ball_update_static_config.gd")

const CUTIN_FALLBACK_SHEET_PATH := "res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v2.png"
const CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_01.png",
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_02.png",
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_03.png",
	"res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3_page_04.png",
]
const GHOST_CUTIN_FALLBACK_SHEET_PATH := "res://assets/ui/skill_cutin/smasher_ghost_smashing_cutin_sheet.png"
const GHOST_CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_01.png",
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_02.png",
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_03.png",
	"res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2_page_04.png",
]
const VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS := [
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_01.png",
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_02.png",
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_03.png",
	"res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1_page_04.png",
]
const CUTIN_MANIFEST_PATH := "res://assets/ui/skill_cutin/smasher_cheolloegyeok_cutin_mika_v3.manifest.json"
const GHOST_CUTIN_MANIFEST_PATH := "res://assets/ui/skill_cutin/smasher_binghon_bigeok_cutin_miryang_v2.manifest.json"
const VOID_PHANTOM_CUTIN_MANIFEST_PATH := "res://assets/ui/skill_cutin/smasher_void_phantom_cutin_miryang_v1.manifest.json"
const VIPER_CUTIN_SHEET_PATH := "res://assets/ui/skill_cutin/viper_phantom_kick_cutin_sheet.png"
const FULL_SKILL_CUTIN_SFX_PATH := "res://assets/sounds/skill_cutin1.wav"
const CUTIN_VOICE_PATHS := [
	"res://assets/sounds/voice/mika_power_smashing_cutin_v1.mp3",
	"res://assets/sounds/voice/mika_power_smashing_cutin_v2.mp3",
	"res://assets/sounds/voice/mika_power_smashing_cutin_v3.mp3",
	"res://assets/sounds/voice/mika_power_smashing_cutin_v4.mp3",
]
const GHOST_CUTIN_VOICE_PATHS := [
	"res://assets/sounds/voice/mika_ghost_smashing_cutin_v1.mp3",
	"res://assets/sounds/voice/mika_ghost_smashing_cutin_v2.wav",
	"res://assets/sounds/voice/mika_ghost_smashing_cutin_v3.mp3",
	"res://assets/sounds/voice/mika_ghost_smashing_cutin_v4.wav",
]
const CUTIN_FALLBACK_SHEET_SIZE := 4096
const CUTIN_PAGE_SIZE := 5120
const FREEZE_DURATION := 1.65

var _failures: Array[String] = []


class FakePowerSmashInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {
			"action_pressed": true,
			"power_smash_direction": 0,
		}


class FakeActiveRoundState:
	extends RefCounted

	func is_waiting_for_serve() -> bool:
		return false


class FakePowerSmashAudio:
	extends RefCounted

	var full_skill_cutin_count := 0
	var legacy_power_smash_count := 0
	var cutin_voice_count := 0
	var ghost_cutin_voice_count := 0

	func play_full_skill_cutin() -> void:
		full_skill_cutin_count += 1

	func play_power_smash() -> void:
		legacy_power_smash_count += 1

	func play_power_smashing_cutin_voice() -> void:
		cutin_voice_count += 1

	func play_ghost_smashing_cutin_voice() -> void:
		ghost_cutin_voice_count += 1


class FallbackOnlyTextureGetter:
	extends RefCounted

	var fallback_path := ""
	var fallback_texture: Texture2D

	func get_texture(path: String) -> Texture2D:
		if path == fallback_path:
			return fallback_texture
		return null


class FakeGhostShotSkillConfig:
	extends RefCounted

	func is_skill_equipped(skill_name: String) -> bool:
		return skill_name == "ghost_shot"

	func get_skill_cost(skill_name: String) -> float:
		if skill_name == "ghost_shot":
			return 420.0
		return 300.0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_power_smashing_starts_cutin()
	_test_power_smashing_activation_plays_cutin_voice()
	_test_ghost_shot_starts_cutin()
	_test_ghost_shot_activation_starts_cutin_without_power_voice()
	_test_cutin_ends_after_duration()
	_test_cutin_progress_tracks_freeze()
	_test_cutin_phases()
	_test_reset_clears_cutin()
	_test_clear_effects_preserves_cutin()
	_test_cutin_host_draw_guards()
	_test_cutin_host_prewarms_sheet()
	_test_cutin_page_miss_uses_v2_fallback()
	_test_ghost_cutin_host_prewarms_sheet()
	_test_void_phantom_dedicated_cutin_delivery()
	_test_ghost_cutin_manifest_tracks_current_miryang_source()
	_test_cutin_manifests_track_delivery_policy()
	_test_cutin_manifest_tracks_runtime_clarity_tuning()
	_test_blocking_prewarm_uses_direct_loads()
	_test_cutin_sheets_use_vram_compression()
	_test_full_skill_cutin_sfx_loads()
	_test_cutin_voice_asset_loads()
	_test_ghost_cutin_voice_asset_loads()
	_test_power_smash_freeze_config_is_extended()
	_test_zero_freeze_duration_skips_cutin()

	ProjectResourceLoader.clear_caches()
	await _drain_frames(24)
	call_deferred("_finish")


func _finish() -> void:
	if _failures.is_empty():
		print("smasher_power_smash_cutin_smoke: ok")
		quit(0)
	else:
		for f in _failures:
			printerr("FAIL: %s" % f)
		quit(1)


func _drain_frames(frame_count: int) -> void:
	for i in frame_count:
		await process_frame


func _test_power_smashing_starts_cutin() -> void:
	var state := SmasherPowerSmashState.new()
	state.begin_activation(1, 0.5, 0, 48.0, false, 1000, FREEZE_DURATION)
	_expect(state.is_cutin_active(), "power_smashing should start cutin")
	_expect(state.get_cutin_progress() == 0.0, "cutin progress should start at 0")
	_expect(state.cutin_state.get_skill_name() == "power_smashing", "power_smashing cutin should keep power profile")


func _test_power_smashing_activation_plays_cutin_voice() -> void:
	var controller := SmasherPowerSmashActivationController.new()
	var state := SmasherPowerSmashState.new()
	var audio := FakePowerSmashAudio.new()
	var result: Dictionary = controller.try_activate(
		{
			"ball_active": true,
			"special_gauge": 500.0,
			"gauge_cost": 300.0,
			"text_duration_frames": 48.0,
			"perfect_cooldown_frames": 0.0,
			"global_cooldown_frames": 0.0,
			"combo_min_count": 2,
			"current_msec": 1000,
			"power_smash_freeze_duration": FREEZE_DURATION,
		},
		{
			"input_reader": FakePowerSmashInputReader.new(),
			"power_state": state,
			"round_state": FakeActiveRoundState.new(),
			"audio": audio,
		},
		{}
	)
	_expect(bool(result.get("activated", false)), "power_smashing activation should succeed")
	_expect(state.is_cutin_active(), "power_smashing activation should start cutin")
	_expect(audio.cutin_voice_count == 1, "power_smashing activation should play Mika cutin voice once")
	# Cut-in base branch: the semantic full-cut-in audio facade belongs to its own uncommitted lane.
	# Until it lands, activation keeps HEAD's base power smash SFX (restore the facade checks with it).
	_expect(audio.legacy_power_smash_count == 1, "power_smashing activation should still play base power smash SFX")


func _test_ghost_shot_starts_cutin() -> void:
	var state := SmasherPowerSmashState.new()
	state.begin_activation(1, 0.5, 0, 48.0, true, 1000, FREEZE_DURATION)
	_expect(state.is_cutin_active(), "ghost_shot should start cutin")
	_expect(state.cutin_state.get_skill_name() == "ghost_shot", "ghost_shot cutin should keep ghost profile")


func _test_ghost_shot_activation_starts_cutin_without_power_voice() -> void:
	var controller := SmasherPowerSmashActivationController.new()
	var state := SmasherPowerSmashState.new()
	var audio := FakePowerSmashAudio.new()
	var result: Dictionary = controller.try_activate(
		{
			"ball_active": true,
			"special_gauge": 500.0,
			"gauge_cost": 300.0,
			"text_duration_frames": 48.0,
			"perfect_cooldown_frames": 0.0,
			"global_cooldown_frames": 0.0,
			"combo_min_count": 2,
			"current_msec": 1000,
			"power_smash_freeze_duration": FREEZE_DURATION,
		},
		{
			"input_reader": FakePowerSmashInputReader.new(),
			"power_state": state,
			"round_state": FakeActiveRoundState.new(),
			"skill_config": FakeGhostShotSkillConfig.new(),
			"audio": audio,
		},
		{}
	)
	_expect(bool(result.get("activated", false)), "ghost_shot activation should succeed")
	_expect(str(result.get("activated_skill", "")) == "ghost_shot", "ghost_shot should keep priority over power_smashing")
	_expect(state.is_cutin_active(), "ghost_shot activation should start cutin")
	_expect(state.cutin_state.get_skill_name() == "ghost_shot", "ghost_shot activation should use ghost cutin profile")
	_expect(audio.cutin_voice_count == 0, "ghost_shot should not play the power_smashing voice line")
	_expect(audio.ghost_cutin_voice_count == 1, "ghost_shot activation should play the ghost-smashing voice line once")
	# Cut-in base branch: the semantic full-cut-in audio facade belongs to its own uncommitted lane.
	# Until it lands, activation keeps HEAD's base power smash SFX (restore the facade checks with it).
	_expect(audio.legacy_power_smash_count == 1, "ghost_shot activation should still play base power smash SFX")


func _test_cutin_ends_after_duration() -> void:
	var state := SmasherPowerSmashState.new()
	var freeze_dur := FREEZE_DURATION
	state.begin_activation(1, 0.5, 0, 48.0, false, 1000, freeze_dur)
	_expect(state.is_cutin_active(), "cutin should be active after begin")

	var cutin: Object = state.cutin_state
	var steps := 60
	var dt := freeze_dur / float(steps)
	for i in steps + 2:
		cutin.update(dt)
	_expect(not state.is_cutin_active(), "cutin should end after freeze duration elapsed")


func _test_cutin_progress_tracks_freeze() -> void:
	var cutin := PowerSmashCutinState.new()
	cutin.begin(1.0)
	cutin.update(0.5)
	var p := cutin.get_progress()
	_expect(absf(p - 0.5) < 0.01, "progress should be ~0.5 at half duration, got %f" % p)


func _test_cutin_phases() -> void:
	var cutin := PowerSmashCutinState.new()
	cutin.begin(1.0)
	_expect(cutin.get_phase() == "wipe", "phase at 0 should be wipe")

	cutin.update(0.15)
	_expect(cutin.get_phase() == "main", "phase at 0.15 should be main")

	cutin.update(0.60)
	_expect(cutin.get_phase() == "text", "phase at 0.75 should be text, got %s" % cutin.get_phase())

	cutin.update(0.10)
	_expect(cutin.get_phase() == "flash", "phase at 0.85 should be flash, got %s" % cutin.get_phase())

	cutin.update(0.20)
	_expect(cutin.get_phase() == "done", "phase at 1.05 should be done")


func _test_reset_clears_cutin() -> void:
	var state := SmasherPowerSmashState.new()
	state.begin_activation(1, 0.5, 0, 48.0, false, 1000, FREEZE_DURATION)
	_expect(state.is_cutin_active(), "cutin should be active before reset")
	state.reset()
	_expect(not state.is_cutin_active(), "cutin should be inactive after reset")


func _test_clear_effects_preserves_cutin() -> void:
	var state := SmasherPowerSmashState.new()
	state.begin_activation(1, 0.5, 0, 48.0, false, 1000, FREEZE_DURATION)
	state.clear_effects()
	_expect(state.is_cutin_active(), "cutin should survive clear_effects (only reset() clears it)")


func _test_cutin_host_draw_guards() -> void:
	var host := SkillCutinOverlayHost.new()
	var cutin := PowerSmashCutinState.new()
	host.draw(null, cutin, Vector2(760, 750))
	host.draw(null, null, Vector2(760, 750))


func _test_cutin_host_prewarms_sheet() -> void:
	var host := SkillCutinOverlayHost.new()
	host.prewarm_assets()
	var fallback_texture := ProjectResourceLoader.get_cached_texture(CUTIN_FALLBACK_SHEET_PATH)
	_expect(fallback_texture != null, "power-smash v2 fallback should stay prewarmed")
	if fallback_texture != null:
		_expect(fallback_texture.get_width() == CUTIN_FALLBACK_SHEET_SIZE, "power-smash fallback width should stay 4096")
		_expect(fallback_texture.get_height() == CUTIN_FALLBACK_SHEET_SIZE, "power-smash fallback height should stay 4096")
	for page_path in CUTIN_SHEET_PAGE_PATHS:
		var page_texture := ProjectResourceLoader.get_cached_texture(str(page_path))
		_expect(page_texture != null, "power-smash Max64 page should prewarm: %s" % page_path)
		if page_texture != null:
			_expect(page_texture.get_width() == CUTIN_PAGE_SIZE, "power-smash Max64 page width should be 5120")
			_expect(page_texture.get_height() == CUTIN_PAGE_SIZE, "power-smash Max64 page height should be 5120")
			_expect(host._get_sheet_grid(str(page_path)) == Vector2i(4, 4), "power-smash Max64 page should use a 4x4 grid")
	var profile: Dictionary = host._get_cutin_profile("power_smashing")
	_expect(int(profile.get("frame_count", 0)) == 64, "power-smash profile should expose all 64 Max frames")
	_expect(profile.get("sheet_paths", []).size() == 4, "power-smash profile should expose four promoted pages")
	var start_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.11,
		profile,
		Callable(host, "_get_cutin_sheet_texture")
	)
	var swing_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.44,
		profile,
		Callable(host, "_get_cutin_sheet_texture")
	)
	var impact_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.78,
		profile,
		Callable(host, "_get_cutin_sheet_texture")
	)
	_expect(int(start_frame.get("page_index", -1)) == 0, "power-smash start should resolve from promoted page 1")
	_expect(int(swing_frame.get("page_index", -1)) == 1, "power-smash mid-swing should resolve from promoted page 2")
	_expect(int(impact_frame.get("page_index", -1)) == 3, "power-smash impact hold should resolve from promoted page 4")
	_expect(not bool(start_frame.get("used_fallback", true)), "available promoted pages should not use fallback")
	var sheet_modulate: Color = profile.get("sheet_modulate", Color.WHITE)
	_expect(sheet_modulate.r >= 0.95 and sheet_modulate.g >= 0.98, "power-smash cutin should preserve its neutral contrast")


func _test_cutin_page_miss_uses_v2_fallback() -> void:
	var host := SkillCutinOverlayHost.new()
	var profile: Dictionary = host._get_cutin_profile("power_smashing")
	var fallback_getter := FallbackOnlyTextureGetter.new()
	fallback_getter.fallback_path = CUTIN_FALLBACK_SHEET_PATH
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	fallback_getter.fallback_texture = ImageTexture.create_from_image(image)
	var resolved: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.78,
		profile,
		Callable(fallback_getter, "get_texture")
	)
	_expect(bool(resolved.get("used_fallback", false)), "missing Max64 page should deliberately use the retained v2 fallback")
	_expect(str(resolved.get("sheet_path", "")) == CUTIN_FALLBACK_SHEET_PATH, "fallback resolution should keep the accepted v2 path")
	var fallback_frame_index: int = int(resolved.get("frame_index", -1))
	_expect(fallback_frame_index >= 0 and fallback_frame_index < 16, "64-frame progress should map safely into the 16-frame v2 fallback")


func _test_ghost_cutin_host_prewarms_sheet() -> void:
	var host := SkillCutinOverlayHost.new()
	host.prewarm_assets()
	var profile: Dictionary = host._get_cutin_profile("ghost_shot")
	var cheolloegyeok_profile: Dictionary = host._get_cutin_profile("power_smashing")
	_expect(int(profile.get("frame_count", 0)) == 64, "Binghon Bigeok should expose all 64 Max frames")
	_expect(profile.get("sheet_paths", []).size() == 4, "Binghon Bigeok should expose four promoted pages")
	_expect(str(profile.get("sheet_path", "")) == GHOST_CUTIN_FALLBACK_SHEET_PATH, "Binghon Bigeok should retain the accepted 16-frame sheet only as fallback")
	_expect(bool(profile.get("fullscreen_fill", false)), "ghost cutin should fill the full viewport")
	_expect(bool(cheolloegyeok_profile.get("fullscreen_cover", false)), "Cheolloegyeok should define the full-skill cutin cover-size standard")
	_expect(bool(profile.get("fullscreen_cover", false)) == bool(cheolloegyeok_profile.get("fullscreen_cover", false)), "Binghon Bigeok should match the Cheolloegyeok full-skill cutin size")
	_expect(is_equal_approx(float(profile.get("fullscreen_focus_y_start", -1.0)), 0.5), "Binghon Bigeok should keep the standard-size art vertically centered at entry")
	_expect(is_equal_approx(float(profile.get("fullscreen_focus_y_end", -1.0)), 0.5), "Binghon Bigeok should keep the standard-size art vertically centered at release")
	for page_path_value in GHOST_CUTIN_SHEET_PAGE_PATHS:
		var page_path := str(page_path_value)
		var page_texture := ProjectResourceLoader.get_cached_texture(page_path)
		_expect(page_texture != null, "Binghon Bigeok Max64 page should prewarm: %s" % page_path)
		if page_texture != null:
			_expect(page_texture.get_width() == CUTIN_PAGE_SIZE, "Binghon Bigeok page width should be 5120")
			_expect(page_texture.get_height() == CUTIN_PAGE_SIZE, "Binghon Bigeok page height should be 5120")
			_expect(host._get_sheet_grid(page_path) == Vector2i(4, 4), "Binghon Bigeok page should use a 4x4 grid")
	var start_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.11, profile, Callable(host, "_get_cutin_sheet_texture")
	)
	var release_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.54, profile, Callable(host, "_get_cutin_sheet_texture")
	)
	var hold_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.78, profile, Callable(host, "_get_cutin_sheet_texture")
	)
	_expect(int(start_frame.get("page_index", -1)) == 0, "Binghon Bigeok channel should resolve page 1")
	_expect(int(release_frame.get("page_index", -1)) == 2, "Binghon Bigeok release should resolve page 3")
	_expect(int(hold_frame.get("page_index", -1)) == 3, "Binghon Bigeok hold should resolve page 4")
	_expect(not bool(hold_frame.get("used_fallback", true)), "available Binghon Bigeok pages should not use fallback")
	var fallback_getter := FallbackOnlyTextureGetter.new()
	fallback_getter.fallback_path = GHOST_CUTIN_FALLBACK_SHEET_PATH
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	fallback_getter.fallback_texture = ImageTexture.create_from_image(image)
	var fallback_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.78, profile, Callable(fallback_getter, "get_texture")
	)
	_expect(bool(fallback_frame.get("used_fallback", false)), "missing Binghon Bigeok pages should deliberately use the retained fallback")
	_expect(str(fallback_frame.get("sheet_path", "")) == GHOST_CUTIN_FALLBACK_SHEET_PATH, "Binghon Bigeok fallback should resolve the accepted legacy path")
	var fallback_frame_index := int(fallback_frame.get("frame_index", -1))
	_expect(fallback_frame_index >= 0 and fallback_frame_index < 16, "Binghon Bigeok fallback should map 64-frame progress into 16 frames")
	var charge_points: Array = profile.get("charge_points", [])
	_expect(charge_points.size() == 16, "Binghon Bigeok should retain the normalized possessed-orb tracking curve")


func _test_void_phantom_dedicated_cutin_delivery() -> void:
	var host := SkillCutinOverlayHost.new()
	host.prewarm_assets()
	var profile: Dictionary = host._get_cutin_profile("void_phantom")
	var cheolloegyeok_profile: Dictionary = host._get_cutin_profile("power_smashing")
	_expect(int(profile.get("frame_count", 0)) == 64, "Void Phantom should expose all 64 dedicated Max frames")
	_expect(profile.get("sheet_paths", []).size() == 4, "Void Phantom should expose four dedicated pages")
	_expect(str(profile.get("sheet_path", "")) == GHOST_CUTIN_FALLBACK_SHEET_PATH, "Void Phantom should retain the ghost sheet only as fallback")
	_expect(not bool(profile.get("void_phantom_split_orbs", true)), "dedicated two-orb art should disable the duplicate procedural split")
	_expect(bool(profile.get("fullscreen_cover", false)) == bool(cheolloegyeok_profile.get("fullscreen_cover", false)), "Void Phantom should match the Cheolloegyeok full-skill cutin size")
	_expect(is_equal_approx(float(profile.get("fullscreen_focus_y_start", -1.0)), 0.5), "Void Phantom should keep the standard-size art vertically centered at entry")
	_expect(is_equal_approx(float(profile.get("fullscreen_focus_y_end", -1.0)), 0.5), "Void Phantom should keep the standard-size art vertically centered at release")
	for page_path_value in VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS:
		var page_path := str(page_path_value)
		var page_texture := ProjectResourceLoader.get_cached_texture(page_path)
		_expect(page_texture != null, "Void Phantom dedicated page should prewarm: %s" % page_path)
		if page_texture != null:
			_expect(page_texture.get_width() == CUTIN_PAGE_SIZE, "Void Phantom page width should be 5120")
			_expect(page_texture.get_height() == CUTIN_PAGE_SIZE, "Void Phantom page height should be 5120")
			_expect(host._get_sheet_grid(page_path) == Vector2i(4, 4), "Void Phantom page should use a 4x4 grid")
	var start_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.11, profile, Callable(host, "_get_cutin_sheet_texture")
	)
	var split_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.54, profile, Callable(host, "_get_cutin_sheet_texture")
	)
	var hold_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.78, profile, Callable(host, "_get_cutin_sheet_texture")
	)
	_expect(int(start_frame.get("page_index", -1)) == 0, "Void Phantom windup should resolve page 1")
	_expect(int(split_frame.get("page_index", -1)) == 2, "Void Phantom split should resolve page 3")
	_expect(int(hold_frame.get("page_index", -1)) == 3, "Void Phantom hold should resolve page 4")
	_expect(not bool(hold_frame.get("used_fallback", true)), "available Void Phantom pages should not use fallback")
	var fallback_getter := FallbackOnlyTextureGetter.new()
	fallback_getter.fallback_path = GHOST_CUTIN_FALLBACK_SHEET_PATH
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	fallback_getter.fallback_texture = ImageTexture.create_from_image(image)
	var fallback_frame: Dictionary = SkillCutinStandardRenderer._resolve_cutin_sheet_frame(
		0.78, profile, Callable(fallback_getter, "get_texture")
	)
	_expect(bool(fallback_frame.get("used_fallback", false)), "missing Void Phantom pages should deliberately use the retained ghost fallback")
	_expect(str(fallback_frame.get("sheet_path", "")) == GHOST_CUTIN_FALLBACK_SHEET_PATH, "Void Phantom fallback should resolve the accepted ghost path")
	var fallback_frame_index := int(fallback_frame.get("frame_index", -1))
	_expect(fallback_frame_index >= 0 and fallback_frame_index < 16, "Void Phantom fallback should map 64-frame progress into 16 frames")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(VOID_PHANTOM_CUTIN_MANIFEST_PATH))
	_expect(parsed is Dictionary, "Void Phantom dedicated manifest should parse")
	if parsed is Dictionary:
		var manifest: Dictionary = parsed
		var source: Dictionary = manifest.get("source_autosprite", {})
		var runtime: Dictionary = manifest.get("runtime", {})
		var realesrgan: Dictionary = manifest.get("postprocess", {}).get("realesrgan", {})
		var qa: Dictionary = manifest.get("qa", {})
		_expect(str(source.get("spritesheet_id", "")) == "cmtn7f8n60001sxbam3nlt41t", "Void Phantom manifest should pin its exact AutoSprite result")
		_expect(str(source.get("video_tier", "")) == "max", "Void Phantom dedicated art should come from AutoSprite Max")
		_expect(int(runtime.get("frame_count", 0)) == 64, "Void Phantom manifest should ship 64 frames")
		_expect(str(realesrgan.get("model", "")) == "realesr-animevideov3", "Void Phantom should record the animation Real-ESRGAN model")
		_expect(int(realesrgan.get("scale", 0)) == 2, "Void Phantom should record a real x2 upscale")
		_expect(float(qa.get("hard_perimeter_alpha_max", -1.0)) == 0.0, "Void Phantom should pass the transparent perimeter gate")
		_expect((qa.get("late_frames_closer_to_start_than_final", []) as Array).is_empty(), "Void Phantom should not reverse or recombine late")


func _test_ghost_cutin_manifest_tracks_current_miryang_source() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GHOST_CUTIN_MANIFEST_PATH))
	_expect(parsed is Dictionary, "ghost cutin manifest should parse")
	if not parsed is Dictionary:
		return
	var manifest: Dictionary = parsed
	_expect(str(manifest.get("skill_id", "")) == "ghost_shot", "ghost cutin manifest should preserve the compatibility skill id")
	var source: Dictionary = manifest.get("source_autosprite", {})
	_expect(str(source.get("character_id", "")) == "cmry9jdt7000o121gvxo35gur", "ghost cutin should use the current Han Miryang AutoSprite anchor")
	_expect(str(source.get("spritesheet_id", "")) == "cmtn92jjt000a1433nm2910i6", "Binghon Bigeok manifest should pin its exact AutoSprite result")
	_expect(str(source.get("video_tier", "")) == "max", "Binghon Bigeok should come from AutoSprite Max")
	_expect(int(manifest.get("runtime", {}).get("frame_count", 0)) == 64, "Binghon Bigeok should ship all 64 frames")
	var identity: Dictionary = manifest.get("identity_lock", {})
	_expect(bool(identity.get("legacy_cyber_design_excluded", false)), "ghost cutin manifest should exclude the former cyber Mika design")
	var qa: Dictionary = manifest.get("qa", {})
	_expect(float(qa.get("hard_perimeter_alpha_max", -1.0)) == 0.0, "Binghon Bigeok should pass the transparent perimeter gate")
	_expect((qa.get("late_frames_closer_to_start_than_final", []) as Array).is_empty(), "Binghon Bigeok should not reverse late")
	_expect(str(qa.get("runtime_visual_qa", {}).get("renderer", "")).contains("production Ghost Shot activation path"), "Binghon Bigeok should record production-path Vulkan QA")


func _test_cutin_manifests_track_delivery_policy() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUTIN_MANIFEST_PATH))
	_expect(parsed is Dictionary, "power-smash clarity manifest should parse")
	if parsed is Dictionary:
		var manifest: Dictionary = parsed
		var runtime: Dictionary = manifest.get("runtime", {})
		_expect(int(runtime.get("frame_count", 0)) == 64, "power-smash v3 should ship all 64 Max frames")
		var cell_size: Array = runtime.get("cell_size", [])
		_expect(cell_size.size() == 2 and int(cell_size[0]) == 1280 and int(cell_size[1]) == 1280, "power-smash v3 should ship 1280px runtime cells")
		var pages: Array = manifest.get("pages", [])
		_expect(pages.size() == 4, "power-smash v3 should record four 4x4 runtime pages")
		var postprocess: Dictionary = manifest.get("postprocess", {})
		var upscale: Dictionary = postprocess.get("realesrgan", {})
		_expect(str(upscale.get("model", "")) == "realesr-animevideov3", "power-smash v3 should record the animated Real-ESRGAN model")
		_expect(int(upscale.get("scale", 0)) == 2, "power-smash v3 should record a real x2 upscale")

	parsed = JSON.parse_string(FileAccess.get_file_as_string(GHOST_CUTIN_MANIFEST_PATH))
	_expect(parsed is Dictionary, "ghost cutin upscale manifest should parse")
	if parsed is Dictionary:
		var ghost_manifest: Dictionary = parsed
		var ghost_runtime: Dictionary = ghost_manifest.get("runtime", {})
		_expect(int(ghost_runtime.get("frame_count", 0)) == 64, "Binghon Bigeok should ship all 64 Max frames")
		_expect((ghost_manifest.get("pages", []) as Array).size() == 4, "Binghon Bigeok should record four 4x4 runtime pages")
		var ghost_postprocess: Dictionary = ghost_manifest.get("postprocess", {})
		var ghost_upscale: Dictionary = ghost_postprocess.get("realesrgan", {})
		_expect(str(ghost_upscale.get("model", "")) == "realesr-animevideov3", "Binghon Bigeok should record the animation upscale model")
		_expect(int(ghost_upscale.get("scale", 0)) == 2, "Binghon Bigeok should record a real x2 upscale")


func _test_cutin_manifest_tracks_runtime_clarity_tuning() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CUTIN_MANIFEST_PATH))
	_expect(parsed is Dictionary, "power-smash cutin manifest should parse for clarity tuning")
	if not parsed is Dictionary:
		return
	var manifest: Dictionary = parsed
	var source: Dictionary = manifest.get("source_autosprite", {})
	_expect(str(source.get("video_tier", "")) == "max", "power-smash v3 should come from AutoSprite Max")
	var raw_sheet: Dictionary = source.get("raw_sheet", {})
	_expect(int(raw_sheet.get("frame_count", 0)) == 64, "power-smash v3 should retain all 64 monotonic AutoSprite frames")
	_expect(int(raw_sheet.get("cell_size", [0])[0]) == 640, "power-smash manifest should record the native 640px Max source")
	var qa: Dictionary = manifest.get("qa", {})
	_expect(float(qa.get("hard_perimeter_alpha_max", -1.0)) == 0.0, "power-smash v3 should pass the transparent perimeter gate")
	_expect((qa.get("late_frames_closer_to_start_than_final", []) as Array).is_empty(), "power-smash v3 should not contain a late reverse branch")
	_expect(float(qa.get("sharpness_ratio_v3_over_v2", 0.0)) > 1.0, "power-smash v3 should be sharper than v2 at the 1280 runtime size")
	var runtime_capture_qa: Dictionary = qa.get("runtime_visual_qa", {})
	_expect(str(runtime_capture_qa.get("renderer", "")).contains("Vulkan"), "power-smash clarity QA should record the real Vulkan renderer")


func _test_blocking_prewarm_uses_direct_loads() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/hud/skill_cutin_overlay_host.gd")
	_expect(
		source.find("while not prewarm_assets_for_character_step") == -1,
		"blocking cut-in prewarm should not spin the staged threaded prewarm step"
	)
	_expect(
		source.find("_run_asset_prewarm_step_blocking") >= 0,
		"blocking cut-in prewarm should keep a direct-load prewarm path"
	)


func _test_cutin_sheets_use_vram_compression() -> void:
	var sheet_paths: Array = [CUTIN_FALLBACK_SHEET_PATH, GHOST_CUTIN_FALLBACK_SHEET_PATH, VIPER_CUTIN_SHEET_PATH]
	sheet_paths.append_array(CUTIN_SHEET_PAGE_PATHS)
	sheet_paths.append_array(GHOST_CUTIN_SHEET_PAGE_PATHS)
	sheet_paths.append_array(VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS)
	for sheet_path_value in sheet_paths:
		var sheet_path := str(sheet_path_value)
		var import_config := ConfigFile.new()
		var import_path := "%s.import" % sheet_path
		_expect(import_config.load(import_path) == OK, "cut-in sheet should have an import sidecar: %s" % import_path)
		var metadata_value: Variant = import_config.get_value("remap", "metadata", {})
		var vram_texture := false
		if metadata_value is Dictionary:
			vram_texture = bool((metadata_value as Dictionary).get("vram_texture", false))
		_expect(vram_texture, "cut-in sheet should be marked as a VRAM texture: %s" % sheet_path)
		_expect(
			int(import_config.get_value("params", "compress/mode", -1)) == 2,
			"cut-in sheet should import as VRAM Compressed: %s" % sheet_path
		)
		_expect(
			bool(import_config.get_value("params", "compress/high_quality", false)),
			"cut-in sheet should use high-quality BPTC/ASTC VRAM compression: %s" % sheet_path
		)
		if (
			sheet_path == CUTIN_FALLBACK_SHEET_PATH
			or CUTIN_SHEET_PAGE_PATHS.has(sheet_path)
			or GHOST_CUTIN_SHEET_PAGE_PATHS.has(sheet_path)
			or VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS.has(sheet_path)
		):
			_expect(
				int(import_config.get_value("params", "process/size_limit", -1)) == 0,
				"power-smash fallback and promoted pages should not be downscaled again at import"
			)
		elif sheet_path == GHOST_CUTIN_FALLBACK_SHEET_PATH:
			_expect(
				int(import_config.get_value("params", "process/size_limit", 0)) == 4096,
				"8192 ghost cut-in source should retain the 4096 runtime import cap"
			)


func _test_cutin_voice_asset_loads() -> void:
	for voice_path in CUTIN_VOICE_PATHS:
		var stream: AudioStream = ProjectResourceLoader.load_audio_stream(str(voice_path))
		_expect(stream != null, "Mika power-smashing cutin voice should load: %s" % voice_path)
		if stream != null:
			_expect(stream.get_length() > 0.0, "Mika power-smashing cutin voice should have duration: %s" % voice_path)
			_expect(stream.get_length() <= FREEZE_DURATION + 0.05, "Mika power-smashing cutin voice should finish within cutin freeze: %s" % voice_path)


func _test_full_skill_cutin_sfx_loads() -> void:
	var stream: AudioStream = ProjectResourceLoader.load_audio_stream(FULL_SKILL_CUTIN_SFX_PATH)
	_expect(stream != null, "shared full-skill cut-in SFX should load from skill_cutin1.wav")
	if stream != null:
		_expect(stream.get_length() > 0.0, "shared full-skill cut-in SFX should have duration")


func _test_ghost_cutin_voice_asset_loads() -> void:
	for voice_path in GHOST_CUTIN_VOICE_PATHS:
		var stream: AudioStream = ProjectResourceLoader.load_audio_stream(str(voice_path))
		_expect(stream != null, "Mika ghost-smashing cutin voice should load: %s" % voice_path)
		if stream != null:
			_expect(stream.get_length() > 0.0, "Mika ghost-smashing cutin voice should have duration: %s" % voice_path)
			# Ghost lines may intentionally tail past the 1.65s freeze. Bound them
			# loosely so a wrong/oversized asset is still caught.
			_expect(stream.get_length() <= 2.5, "Mika ghost-smashing cutin voice should stay under 2.5s: %s" % voice_path)


func _test_power_smash_freeze_config_is_extended() -> void:
	var config := BallUpdateStaticConfig.new().build_update_config()
	var freeze_duration: float = float(config.get("power_smash_freeze_duration", 0.0))
	_expect(absf(freeze_duration - FREEZE_DURATION) < 0.001, "power smash freeze should be 1.65 seconds")


func _test_zero_freeze_duration_skips_cutin() -> void:
	var state := SmasherPowerSmashState.new()
	state.begin_activation(1, 0.5, 0, 48.0, false, 1000, 0.0)
	_expect(not state.is_cutin_active(), "zero freeze duration should skip cutin")


func _expect(condition: bool, message: String = "") -> void:
	if not condition:
		_failures.append(message if message != "" else "assertion failed")
