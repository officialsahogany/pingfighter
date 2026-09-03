extends RefCounted

# Menu-idle background prewarm for battle entry loading.
#
# The battle entry loading screen is dominated by threaded texture waits
# (stage-clear result sheets, stage pillar backplates, core battle textures)
# that are worker-bound, so the loading screen cannot shrink them. All of
# those loads land in ProjectResourceLoader's process-lifetime static texture
# cache, and every boot prewarm step resolves a cached path as an instant
# cache hit. So while the player idles on the character select screen, walk
# the same path lists through the shared threaded prewarm slot ahead of time,
# targeting the same (character, stage) the battle startup will use
# (GameSelectionState.stage_id; debug/progress entries can start at stage 2+).
#
# Slot manners: live menu idle never starts an uncached texture request. A
# CompressedTexture2D worker can create its render-server texture before
# load_threaded_get(), so request-only still put the GPU upload on a visible
# character-select frame. Cached jobs may advance here; the first uncached job
# is handed to the confirmed exit-flash/battle-loading phase.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const StageClearResultAssetLoader := preload("res://scripts/ui/stage_clear_result_asset_loader.gd")
const Stage1PillarBackground := preload("res://scripts/stages/stage1/stage1_pillar_background.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const SkillCutinDriveRenderer := preload("res://scripts/hud/skill_cutin_drive_renderer.gd")
const MythicAcquisitionCinematicV2 := preload("res://scripts/items/mythic_item_acquisition_cinematic_v2.gd")
const LingpetRailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const StageLandingIntro := preload("res://scripts/core/stage_landing_intro.gd")
const HanMiryangPrologue := preload("res://scripts/stages/stage1/stage1_han_miryang_prologue_presentation.gd")
const BattleSceneIntroFrameController := preload("res://scripts/core/battle_scene_intro_frame_controller.gd")
const PenguinLogoIntro := preload("res://scripts/core/penguin_logo_intro.gd")
const BattleLoadingScreenRenderer := preload("res://scripts/core/battle_loading_screen_renderer.gd")

# Opt-in long bounds: menu idle prefers keeping a slow giant sheet threaded
# over a synchronous main-thread fallback hitching the menu. Do NOT copy these
# bounds to loading-screen callers (see AGENTS.md "Bounded threaded texture
# prewarm" -- the short default is correct there).
const ENTRY_PREWARM_MAX_MSEC := 30000
const ENTRY_PREWARM_MAX_POLLS := 4000
const ENTRY_PREWARM_MAX_JOB_ADVANCES_PER_UPDATE := 4
const CONFIRMED_LOADING_MAX_CONCURRENT_REQUESTS := 8
const CONFIRMED_LOADING_REQUEST_WINDOW_REVERSE_FIXTURE_ENV := "STUTTER_E_DISABLE_TEXTURE_REQUEST_WINDOW_FIXTURE"
const ENTRY_PREWARM_DEFAULT_STAGE := 1
const ENTRY_PREWARM_IDLE_THREAD_REQUESTS_ENABLED := false
# Result asset path dicts mix texture sheets with audio (stage 1 carries
# "dalji_click_voice" = an mp3), and ResourceLoader.exists' "Texture2D" hint
# does NOT reject imported audio — without this filter the mp3 wastes a
# threaded slot step and logs a decode ERROR every session.
const TEXTURE_PATH_EXTENSIONS := ["png", "jpg", "jpeg", "webp", "svg"]

var _jobs: Array = []
var _job_index: int = 0
var _built_for_character := ""
var _built_for_stage: int = 0
var _character_runtime: Object = PlayerCharacterRuntime.new()
var _battle_resources: Object = BattleResources.new()
var _allow_idle_thread_requests_for_tests := false
var _first_uncached_path := ""
var _first_uncached_source_bytes: int = -1
var _first_uncached_imported_bytes: int = -1
var _first_uncached_request_frame: int = -1
var _first_uncached_loaded_frame: int = -1
var _idle_deferred_first_uncached := false
# Compile and instantiate the three modules previously paid by main._ready
# while character-select itself is still being materialized behind its owner
# loading transition. The real battle registry still owns fresh instances; this
# retained prototype set moves their cold script/dependency initialization ahead
# of the confirm flash without crossing scene ownership boundaries.
var _first_draw_module_prototypes: Array[Object] = [
	BattleSceneIntroFrameController.new(),
	PenguinLogoIntro.new(),
	BattleLoadingScreenRenderer.new(),
]


func clear_runtime_state() -> void:
	_jobs.clear()
	_job_index = 0
	_built_for_character = ""
	_built_for_stage = 0
	_reset_diagnostics()
	_character_runtime = null
	_battle_resources = null


func is_finished() -> bool:
	return _built_for_character != "" and _job_index >= _jobs.size()


func is_idle_prewarm_settled() -> bool:
	# Live menu idle deliberately stops at the first uncached job. That is a
	# settled handoff state, not an unfinished idle task: the confirmed loading
	# phase owns the request without violating the no-idle-thread-request seal.
	return is_finished() or _idle_deferred_first_uncached


func get_job_count() -> int:
	return _jobs.size()


func get_job_index() -> int:
	return _job_index


func has_pending_loading_handoff() -> bool:
	return _built_for_character != "" and _job_index < _jobs.size()


func set_allow_idle_thread_requests_for_tests(enabled: bool) -> void:
	_allow_idle_thread_requests_for_tests = enabled


func get_diagnostic_snapshot() -> Dictionary:
	return {
		"job_count": _jobs.size(),
		"job_index": _job_index,
		"first_uncached_path": _first_uncached_path,
		"first_uncached_source_bytes": _first_uncached_source_bytes,
		"first_uncached_imported_bytes": _first_uncached_imported_bytes,
		"first_uncached_request_frame": _first_uncached_request_frame,
		"first_uncached_loaded_frame": _first_uncached_loaded_frame,
		"idle_deferred_first_uncached": _idle_deferred_first_uncached,
		"idle_thread_requests_enabled": (
			ENTRY_PREWARM_IDLE_THREAD_REQUESTS_ENABLED
			or _allow_idle_thread_requests_for_tests
		),
	}

func get_first_draw_module_prototype_count() -> int:
	return _first_draw_module_prototypes.size()


static func resolve_confirmed_loading_request_limit() -> int:
	if OS.has_environment(CONFIRMED_LOADING_REQUEST_WINDOW_REVERSE_FIXTURE_ENV):
		return 0
	return CONFIRMED_LOADING_MAX_CONCURRENT_REQUESTS


# Advances cached jobs only. The stage follows the real battle startup source
# (GameSelectionState.stage_id); an uncached job remains pending for the
# confirmed presentation/loading owner instead of entering the live idle
# render window.
func update(character_type: String, stage_id: int = ENTRY_PREWARM_DEFAULT_STAGE) -> bool:
	var normalized: String = _character_runtime.normalize(character_type)
	var normalized_stage: int = max(1, stage_id)
	if _built_for_character != normalized or _built_for_stage != normalized_stage:
		_build_jobs(normalized, normalized_stage)
	var advances := ENTRY_PREWARM_MAX_JOB_ADVANCES_PER_UPDATE
	while _job_index < _jobs.size() and advances > 0:
		var job_value: Variant = _jobs[_job_index]
		var job: Dictionary = job_value if job_value is Dictionary else {}
		var path := str(job.get("path", ""))
		if ProjectResourceLoader.get_cached_texture(path) != null:
			_job_index += 1
			advances -= 1
			continue
		_record_first_uncached(path)
		if not (
			ENTRY_PREWARM_IDLE_THREAD_REQUESTS_ENABLED
			or _allow_idle_thread_requests_for_tests
		):
			_idle_deferred_first_uncached = true
			return false
		if not _advance_current_job(job, false):
			return false
		advances -= 1
	return _job_index >= _jobs.size()


# Called only after the confirmation exit flash starts. It preserves the old
# loading-shortening behavior outside the visible idle window, and the battle
# loading owner can harvest the same shared request if the scene changes first.
func update_for_confirmed_loading(
	character_type: String,
	stage_id: int = ENTRY_PREWARM_DEFAULT_STAGE
) -> bool:
	var normalized: String = _character_runtime.normalize(character_type)
	var normalized_stage: int = max(1, stage_id)
	if _built_for_character != normalized or _built_for_stage != normalized_stage:
		_build_jobs(normalized, normalized_stage)
	_request_confirmed_loading_window()
	var advances := ENTRY_PREWARM_MAX_JOB_ADVANCES_PER_UPDATE
	while _job_index < _jobs.size() and advances > 0:
		var job_value: Variant = _jobs[_job_index]
		var job: Dictionary = job_value if job_value is Dictionary else {}
		_record_first_uncached(str(job.get("path", "")))
		if not _advance_current_job(job, true):
			return false
		advances -= 1
	return _job_index >= _jobs.size()


func _request_confirmed_loading_window() -> void:
	var request_limit := resolve_confirmed_loading_request_limit()
	if request_limit <= 0:
		return
	var request_index := _job_index
	while (
		request_index < _jobs.size()
		and ProjectResourceLoader.get_threaded_texture_batch_request_count()
		< request_limit
	):
		var job_value: Variant = _jobs[request_index]
		request_index += 1
		if not (job_value is Dictionary):
			continue
		var path := str((job_value as Dictionary).get("path", ""))
		if path != "":
			ProjectResourceLoader.request_texture_threaded_batch(path)


func _advance_current_job(job: Dictionary, collect_loaded_texture: bool) -> bool:
	var path := str(job.get("path", ""))
	_record_first_request_status(path)
	# Pass real warning templates: a harvested path that fails to decode
	# (engine "Failed to load image. Error 15") is otherwise anonymous.
	var result: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
		path,
		"Entry background prewarm: missing texture at %s",
		"Entry background prewarm: failed to load texture at %s",
		ENTRY_PREWARM_MAX_MSEC,
		ENTRY_PREWARM_MAX_POLLS,
		false,
		bool(job.get("prefer_imported", false)),
		false,
		collect_loaded_texture
	)
	if not bool(result.get("done", true)):
		if (
			path == _first_uncached_path
			and _first_uncached_request_frame < 0
			and ProjectResourceLoader.has_threaded_prewarm_in_flight()
		):
			_first_uncached_request_frame = Engine.get_process_frames()
		return false
	_job_index += 1
	return true


func _record_first_uncached(path: String) -> void:
	if path.is_empty() or not _first_uncached_path.is_empty():
		return
	_first_uncached_path = path
	if FileAccess.file_exists(path):
		_first_uncached_source_bytes = FileAccess.get_size(path)
	var import_config := ConfigFile.new()
	if import_config.load("%s.import" % path) != OK:
		return
	var imported_path := str(import_config.get_value("remap", "path", ""))
	if imported_path.is_empty():
		for remap_key in import_config.get_section_keys("remap"):
			if str(remap_key).begins_with("path."):
				imported_path = str(import_config.get_value("remap", remap_key, ""))
				if not imported_path.is_empty() and FileAccess.file_exists(imported_path):
					break
	if not imported_path.is_empty() and FileAccess.file_exists(imported_path):
		_first_uncached_imported_bytes = FileAccess.get_size(imported_path)


func _record_first_request_status(path: String) -> void:
	if (
		path != _first_uncached_path
		or _first_uncached_request_frame < 0
		or _first_uncached_loaded_frame >= 0
	):
		return
	var progress_values: Array = []
	if ResourceLoader.load_threaded_get_status(path, progress_values) == ResourceLoader.THREAD_LOAD_LOADED:
		_first_uncached_loaded_frame = Engine.get_process_frames()


func _reset_diagnostics() -> void:
	_first_uncached_path = ""
	_first_uncached_source_bytes = -1
	_first_uncached_imported_bytes = -1
	_first_uncached_request_frame = -1
	_first_uncached_loaded_frame = -1
	_idle_deferred_first_uncached = false


func _build_jobs(character_type: String, stage_id: int) -> void:
	_built_for_character = character_type
	_built_for_stage = stage_id
	_jobs.clear()
	_job_index = 0
	_reset_diagnostics()
	var seen: Dictionary = {}
	# Boot-order priority: transition texture specs (boot step 02) -> stage
	# pillar background (step 10, stage 1 only) -> stage-clear result sheets
	# (step 18).
	if _battle_resources == null:
		_battle_resources = BattleResources.new()
	var transition_jobs: Array = _battle_resources.get_transition_texture_prewarm_jobs({
		"selected_character_type": character_type,
		"current_stage": stage_id,
		"include_result_sheets": false,
	})
	for transition_job_value in transition_jobs:
		_append_job(seen, transition_job_value)
	if stage_id == 1:
		for pillar_path in [
			Stage1PillarBackground.HANJI_TEXTURE_PATH,
			Stage1PillarBackground.TREE_SPRITE_TEXTURE_PATH,
			Stage1PillarBackground.CLOUD_SPRITE_TEXTURE_PATH,
			Stage1PillarBackground.BUTTERFLY_SHEET_TEXTURE_PATH,
		]:
			_append_job(seen, {"path": str(pillar_path), "prefer_imported": false})
	var result_paths: Dictionary = StageClearResultAssetLoader.get_result_asset_paths(
		character_type,
		stage_id
	)
	for result_path_value in result_paths.values():
		_append_job(seen, {"path": str(result_path_value), "prefer_imported": true})
	for extra_path in _get_stage_runtime_threaded_paths(character_type, stage_id):
		_append_job(seen, {"path": str(extra_path), "prefer_imported": true})


# Path consts behind boot step 16 (landing intro) and step 17's threaded
# substeps (skill cut-in sheets, mythic acquisition cinematic, lingpet rail
# card). The stage pillar HUD scene drawer is intentionally absent: its
# prewarm is module-coupled cache building, not an enumerable path list.
func _get_stage_runtime_threaded_paths(character_type: String, stage_id: int) -> Array:
	var paths: Array = [
		str(StageLandingIntro.STAGE_BACKGROUND_PATHS.get(stage_id, "")),
		MythicAcquisitionCinematicV2.BACKPLATE_TEXTURE_PATH,
		MythicAcquisitionCinematicV2.SHARD_TEXTURE_PATH,
		MythicAcquisitionCinematicV2.ARC_TEXTURE_PATH,
		LingpetRailCard.TEXTURE_PATH,
	]
	# Mirror skill_cutin_overlay_host._build_asset_prewarm_steps: only smasher
	# and viper own cut-in sheets; other characters prewarm none.
	if character_type == PlayerCharacterRuntime.VIPER:
		paths.append(SkillCutinOverlayHost.VIPER_PHANTOM_KICK_CUTIN_SHEET_PATH)
	elif character_type == PlayerCharacterRuntime.SMASHER:
		paths.append(SkillCutinOverlayHost.POWER_SMASHING_CUTIN_SHEET_PATH)
		paths.append(SkillCutinOverlayHost.GHOST_SMASHING_CUTIN_SHEET_PATH)
		paths.append(SkillCutinOverlayHost.DRIVE_BACKPLATE_PATH)
		paths.append(SkillCutinOverlayHost.DRIVE_ARC_PATH)
		paths.append(SkillCutinOverlayHost.DRIVE_CHARACTER_PATH)
		paths.append(SkillCutinDriveRenderer.SHIELD_KITING_CHARACTER_PATH)
		if stage_id == 1:
			# 캐릭터 선택에서 한미량을 확정할 때마다 재생되므로 감상 이력과
			# 무관하게 시작 A 패밀리 세 장만 메뉴 유휴 시간에 선행
			# 프리웜한다. B/C/D는 48초 서막 재생 중 단계 스트리밍한다.
			paths.append_array(HanMiryangPrologue.get_texture_paths())
	return paths


func _append_job(seen: Dictionary, job_value: Variant) -> void:
	if not (job_value is Dictionary):
		return
	var job: Dictionary = job_value
	var path := str(job.get("path", ""))
	if path == "" or seen.has(path):
		return
	if not TEXTURE_PATH_EXTENSIONS.has(path.get_extension().to_lower()):
		return
	if not ResourceLoader.exists(path, "Texture2D"):
		return
	seen[path] = true
	_jobs.append({"path": path, "prefer_imported": bool(job.get("prefer_imported", false))})
