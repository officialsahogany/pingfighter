extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleSkillCutinPaths := preload("res://scripts/resources/battle_skill_cutin_paths.gd")
const WritheEmber := preload("res://scripts/effects/writhe_ember_material.gd")
const DriveCutinFxHost := preload("res://scripts/hud/drive_cutin_fx_host.gd")
const SkillCutinDriveRenderer := preload("res://scripts/hud/skill_cutin_drive_renderer.gd")
const SkillCutinStandardRenderer := preload("res://scripts/hud/skill_cutin_standard_renderer.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")

const POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH := BattleSkillCutinPaths.SMASHER_POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH
const POWER_SMASHING_CUTIN_SHEET_PATH := POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH
const POWER_SMASHING_CUTIN_SHEET_PAGE_PATHS := BattleSkillCutinPaths.SMASHER_POWER_SMASHING_CUTIN_SHEET_PAGE_PATHS
const GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH := BattleSkillCutinPaths.SMASHER_GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH
const GHOST_SMASHING_CUTIN_SHEET_PATH := GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH
const GHOST_SMASHING_CUTIN_SHEET_PAGE_PATHS := BattleSkillCutinPaths.SMASHER_GHOST_SMASHING_CUTIN_SHEET_PAGE_PATHS
const VOID_PHANTOM_CUTIN_FALLBACK_SHEET_PATH := BattleSkillCutinPaths.SMASHER_VOID_PHANTOM_CUTIN_FALLBACK_SHEET_PATH
const VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS := BattleSkillCutinPaths.SMASHER_VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS
const PUNGUN_CHEONSEONMU_CUTIN_FALLBACK_SHEET_PATH := BattleSkillCutinPaths.SMASHER_PUNGUN_CHEONSEONMU_CUTIN_FALLBACK_SHEET_PATH
const PUNGUN_CHEONSEONMU_CUTIN_SHEET_PAGE_PATHS := BattleSkillCutinPaths.SMASHER_PUNGUN_CHEONSEONMU_CUTIN_SHEET_PAGE_PATHS
const MAGNUM_GRIP_CUTIN_PORTRAIT_PATH := "res://assets/ui/skill_cutin/smasher_magnum_grip_cutin_miryang_still_v1.png"
const HANRYEONGTAN_CUTIN_PORTRAIT_PATH := "res://assets/ui/skill_cutin/smasher_hanryeongtan_cutin_miryang_still_v1.png"
const SMASHER_OVERDRIVE_CUTIN_PORTRAIT_PATH := "res://assets/ui/skill_cutin/smasher_byeokryeok_yuseong_cutin_miryang_still_v1.png"
const VIPER_PHANTOM_KICK_CUTIN_SHEET_PATH := BattleSkillCutinPaths.VIPER_PHANTOM_KICK_CUTIN_SHEET_PATH
const VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS := BattleSkillCutinPaths.VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS
const CUTIN_FRAME_COUNT := 16
const CUTIN_AUTOSPRITE_COLUMNS := 3
const CUTIN_STANDARD_COLUMNS := 4
const FULL_SKILL_CUTIN_FILL := true
const FULL_SKILL_CUTIN_COVER := true
const SKILL_DRIVE := "drive"
const SKILL_POWER_SMASHING := "power_smashing"
const SKILL_GHOST_SHOT := "ghost_shot"
const SKILL_VOID_PHANTOM := "void_phantom"
const SKILL_SMASHER_WHEEL := "smasher_wheel"
const SKILL_SHIELD_KITING := "shield_kiting"
const SKILL_PHANTOM_KICK := "phantom_kick"

const POWER_SMASHING_COLOR := Color(0.52, 0.92, 1.0)
const GHOST_SMASHING_COLOR := Color(170.0 / 255.0, 80.0 / 255.0, 1.0)
const VOID_PHANTOM_COLOR := Color(0.72, 0.58, 1.0)
const PUNGUN_CHEONSEONMU_COLOR := Color(0.64, 0.88, 1.0)
const PHANTOM_KICK_COLOR := Color(0.84, 0.22, 1.0)
const WIPE_COLOR := Color(0.04, 0.20, 0.72, 0.90)
const GHOST_WIPE_COLOR := Color(82.0 / 255.0, 22.0 / 255.0, 128.0 / 255.0, 0.88)
const PUNGUN_WIPE_COLOR := Color(0.05, 0.25, 0.48, 0.90)
const PHANTOM_WIPE_COLOR := Color(0.17, 0.0, 0.28, 0.90)
const FLASH_COLOR := Color(0.76, 0.94, 1.0, 1.0)
const GHOST_FLASH_COLOR := Color(0.74, 0.58, 1.0, 1.0)
const PUNGUN_FLASH_COLOR := Color(0.84, 0.97, 1.0, 1.0)
const PHANTOM_FLASH_COLOR := Color(0.82, 0.48, 1.0, 1.0)
const CHARGE_CORE_COLOR := Color(0.92, 0.99, 1.0, 1.0)
const CHARGE_HOT_COLOR := Color(0.18, 0.72, 1.0, 1.0)
const THUNDER_GOLD_COLOR := Color(1.0, 0.84, 0.30, 1.0)
const GHOST_CHARGE_CORE_COLOR := Color(0.44, 0.10, 1.0, 1.0)
const GHOST_CHARGE_HOT_COLOR := Color(0.95, 0.48, 1.0, 1.0)
const PHANTOM_CHARGE_CORE_COLOR := Color(0.45, 0.03, 0.84, 1.0)
const PHANTOM_CHARGE_HOT_COLOR := Color(0.96, 0.38, 1.0, 1.0)

# --- Byeongnyeokta partial-screen still cut-in -----------------------------
# Reuses the prewarmed Mika power-smash sheet (one fixed frame as a still) and
# slides it in from the LEFT as a non-freezing, non-dimming hero portrait while
# the rally keeps playing. Tunables are grouped so the pose/size/placement can be
# retuned from one spot after an in-game look.
const DRIVE_TITLE_FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")
const DRIVE_TITLE_TEXT := "벽력타"
const DRIVE_COLOR := Color(0.30, 0.72, 1.0)
const DRIVE_ACCENT_HOT := Color(1.0, 0.78, 0.24)
# Dedicated AutoSprite strike pose (Mika, curved lightning energy), nukki'd to
# transparent. Replaces the reused power-smash sheet frame as the portrait.
const DRIVE_CHARACTER_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_byeokryeok_mika_v1.png"
const DRIVE_CUTIN_FX_HOST_NAME := "SmasherDriveCutinFxHost"
const DRIVE_PORTRAIT_HEIGHT_RATIO := 0.30    # upper-body pose draw height vs view height
const DRIVE_PORTRAIT_CENTER_X_RATIO := 0.075 # face anchor screen x (0..1) — keep the whole cut-in in the left corner
const DRIVE_PORTRAIT_CENTER_Y_RATIO := 0.135 # face anchor screen y (0..1)
const DRIVE_PORTRAIT_CHAR_CENTER := Vector2(0.30, 0.26)  # face anchor point within the upper-body texture
const DRIVE_VFX_CENTER_X_RATIO := 0.17       # backplate/arc center x (behind the character mass, NOT the far-left face)

# 3-piece modular VFX (light=ADD via writhe-ember shader). Backplate + arc are
# immediate-mode textured draws BEHIND the portrait (correct layering needs them
# in the same _draw pass before the portrait, so they cannot be child nodes); the
# writhe-ember shader is applied via the documented canvas.material set/restore
# pass (NOT draw_set_transform). The particle layer is a GPUParticles2D node
# (drive_cutin_fx_host.gd) rendered in front. Narrow blue-violet lightning with
# brief gold sparks keeps this cut-in below 천뢰격 in spectacle while retaining
# a sharp, readable impact.
const DRIVE_BACKPLATE_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_backplate.png"
const DRIVE_ARC_PATH := "res://assets/ui/skill_cutin/drive/drive_cutin_arc.png"
const DRIVE_TRIANGLE_TOP_LEFT := Vector2(0.000, -0.045)
const DRIVE_TRIANGLE_TOP_RIGHT := Vector2(0.360, -0.030)
const DRIVE_TRIANGLE_BOTTOM_LEFT := Vector2(0.000, 0.485)
const DRIVE_BACKPLATE_SIZE_RATIO := 0.34      # backplate square size vs view height
const DRIVE_BACKPLATE_CENTER_Y_RATIO := 0.15  # backplate center-y on screen
const DRIVE_ARC_SIZE_RATIO := 0.30            # arc square size vs view height
const DRIVE_ARC_CENTER_Y_RATIO := 0.14        # arc center-y on screen
const DRIVE_ARC_SPIN_SPEED := 0.55            # radians/sec slow spin
const DRIVE_WRITHE_PRESET := "drive_cutin"
const DRIVE_WRITHE_PRESET_ENRAGED := "drive_cutin_enraged"
const DRIVE_SLIDE_DISTANCE_RATIO := 0.55      # horizontal slide travel vs view width

var _prewarmed: bool = false
var _cutin_sheet_textures: Dictionary = {}
var _cutin_sheet_grids: Dictionary = {}
var _drive_textures: Dictionary = {}
var _drive_writhe_material: ShaderMaterial = null
var _drive_writhe_material_enraged: ShaderMaterial = null
var _smasher_title_skill_config: Object = null
var _viper_title_skill_config: Object = null
var _asset_prewarm_step_character := ""
var _asset_prewarm_step_index := 0
var _asset_prewarm_steps: Array = []
var _asset_prewarmed_characters: Dictionary = {}


func prewarm_assets() -> void:
	prewarm_assets_for_character("")


func prewarm_assets_for_character(character_type: String = "") -> void:
	var normalized_character: String = character_type.strip_edges().to_lower()
	if _is_asset_prewarmed_for(normalized_character):
		return
	for step in _build_asset_prewarm_steps(normalized_character):
		_run_asset_prewarm_step_blocking(step)
	_mark_assets_prewarmed(normalized_character)


func prewarm_assets_for_character_step(character_type: String = "") -> bool:
	var normalized_character: String = character_type.strip_edges().to_lower()
	if _is_asset_prewarmed_for(normalized_character):
		return true
	if _asset_prewarm_step_character != normalized_character:
		_reset_asset_prewarm_step(normalized_character)
	var steps: Array = _asset_prewarm_steps
	if steps.is_empty() or _asset_prewarm_step_index >= steps.size():
		_mark_assets_prewarmed(normalized_character)
		return true
	var step: Dictionary = steps[_asset_prewarm_step_index]
	if not _run_asset_prewarm_step(step):
		return false
	_asset_prewarm_step_index += 1
	if _asset_prewarm_step_index >= steps.size():
		_mark_assets_prewarmed(normalized_character)
		return true
	return false


func prewarm_runtime_nodes(_owner: Object = null) -> void:
	var normalized_character: String = _get_owner_character_type(_owner)
	prewarm_assets_for_character(normalized_character)
	if not normalized_character.is_empty() and normalized_character != "smasher":
		return
	if not (_owner is Node):
		return
	var parent: Node = _owner as Node
	var existing: Node = parent.get_node_or_null(DRIVE_CUTIN_FX_HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		if existing.has_method("set_active"):
			existing.set_active(false)
		return
	var fx_host := DriveCutinFxHost.new()
	fx_host.name = DRIVE_CUTIN_FX_HOST_NAME
	fx_host.visible = false
	parent.add_child(fx_host)
	fx_host.set_active(false)


func _get_owner_character_type(owner: Object) -> String:
	if owner == null:
		return ""
	var selected: Variant = owner.get("selected_character_type")
	if selected == null:
		return ""
	return str(selected).strip_edges().to_lower()


func draw(canvas: CanvasItem, cutin_state: Object, view_size: Vector2) -> void:
	if canvas == null:
		return
	if cutin_state == null or not cutin_state.is_active():
		return

	var progress: float = cutin_state.get_progress()
	var phase: String = cutin_state.get_phase()
	var profile: Dictionary = _get_cutin_profile(_get_cutin_skill_name(cutin_state))
	SkillCutinStandardRenderer.draw(
		canvas,
		view_size,
		progress,
		phase,
		profile,
		Callable(self, "_get_cutin_sheet_texture"),
		Callable(self, "_get_sheet_grid"),
		Callable(self, "_get_profile_title"),
		Callable(self, "_fit_title_font_size")
	)


func _prewarm_cutin_sheet_texture(path: String, label: String) -> void:
	var texture: Texture2D = _load_cutin_sheet_texture(path, label)
	_cutin_sheet_textures[path] = texture
	_refresh_sheet_grid(path, texture)


func _prewarm_cutin_sheet_texture_threaded_step(path: String, label: String) -> bool:
	if _cutin_sheet_textures.has(path):
		return true
	var result: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
		path,
		"",
		"Failed to load %s cut-in sheet: %%s" % label,
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS,
		false,
		true
	)
	if not bool(result.get("done", false)):
		return false
	var texture: Texture2D = result.get("texture", null) as Texture2D
	_cutin_sheet_textures[path] = texture
	_refresh_sheet_grid(path, texture)
	return true


func _load_cutin_sheet_texture(path: String, label: String) -> Texture2D:
	if not ProjectResourceLoader.texture_resource_exists(path):
		return null
	return ProjectResourceLoader.load_imported_texture(
		path,
		"",
		"Failed to load %s cut-in sheet: %%s" % label
	)


func _refresh_sheet_grid(path: String, texture: Texture2D) -> void:
	# Accepted Serin manifest: four 4x4 pages, 16 frames per page. Do not infer
	# this asset's grid from its imported dimensions.
	if path in VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS:
		_cutin_sheet_grids[path] = Vector2i(4, 4)
		return
	var columns := CUTIN_AUTOSPRITE_COLUMNS
	var rows := 3
	if texture == null:
		_cutin_sheet_grids[path] = Vector2i(columns, rows)
		return
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		_cutin_sheet_grids[path] = Vector2i(columns, rows)
		return
	if texture_size.x >= texture_size.y * 1.7:
		columns = CUTIN_STANDARD_COLUMNS
		rows = int(ceil(float(CUTIN_FRAME_COUNT) / float(columns)))
	elif absf(texture_size.x - texture_size.y) <= maxf(texture_size.x, texture_size.y) * 0.05:
		columns = CUTIN_STANDARD_COLUMNS
		rows = CUTIN_STANDARD_COLUMNS
	else:
		columns = CUTIN_AUTOSPRITE_COLUMNS
		rows = int(ceil(float(CUTIN_FRAME_COUNT) / float(columns)))
	_cutin_sheet_grids[path] = Vector2i(columns, rows)


func _get_cutin_skill_name(cutin_state: Object) -> String:
	if cutin_state != null and cutin_state.has_method("get_skill_name"):
		return str(cutin_state.get_skill_name())
	return SKILL_POWER_SMASHING


func _get_cutin_profile(skill_name: String) -> Dictionary:
	if skill_name == SKILL_SMASHER_WHEEL:
		return {
			"skill_name": SKILL_SMASHER_WHEEL,
			"title": "풍운천선무",
			"sheet_path": PUNGUN_CHEONSEONMU_CUTIN_FALLBACK_SHEET_PATH,
			"sheet_paths": PUNGUN_CHEONSEONMU_CUTIN_SHEET_PAGE_PATHS,
			"frame_count": 64,
			"frames_per_sheet": 16,
			"fallback_frame_count": 16,
			"title_color": PUNGUN_CHEONSEONMU_COLOR,
			"wipe_color": PUNGUN_WIPE_COLOR,
			"flash_color": PUNGUN_FLASH_COLOR,
			"charge_core_color": Color(0.94, 0.99, 1.0, 1.0),
			"charge_hot_color": Color(0.32, 0.82, 1.0, 1.0),
			"sheet_modulate": Color.WHITE,
			"speed_line_color": Color(0.72, 0.94, 1.0, 1.0),
			"ghost_wisps": false,
			"fullscreen_fill": FULL_SKILL_CUTIN_FILL,
			"fullscreen_cover": FULL_SKILL_CUTIN_COVER,
			"fullscreen_focus_y_start": 0.0,
			"fullscreen_focus_y_end": 0.5,
			"charge_points": [
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
				Vector2(0.303, 0.786), Vector2(0.303, 0.786),
			],
		}
	if skill_name == SKILL_VOID_PHANTOM:
		return {
			"skill_name": SKILL_VOID_PHANTOM,
			"title": "허공환영",
			# Dedicated Han Miryang art bakes the one-to-two phantom-orb split into
			# 64 monotonic Max frames. Keep the accepted ghost sheet only as a load
			# failure fallback; do not stack the old procedural split over the art.
			"sheet_path": VOID_PHANTOM_CUTIN_FALLBACK_SHEET_PATH,
			"sheet_paths": VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS,
			"frame_count": 64,
			"frames_per_sheet": 16,
			"fallback_frame_count": 16,
			"title_color": VOID_PHANTOM_COLOR,
			"wipe_color": Color(0.16, 0.035, 0.34, 0.92),
			"flash_color": Color(0.78, 0.62, 1.0, 1.0),
			"charge_core_color": Color(0.70, 0.50, 1.0, 1.0),
			"charge_hot_color": Color(0.30, 0.92, 1.0, 1.0),
			"sheet_modulate": Color(0.94, 0.92, 1.0, 1.0),
			"speed_line_color": Color(0.74, 0.56, 1.0, 1.0),
			"ghost_wisps": true,
			"void_phantom_split_orbs": false,
			"fullscreen_fill": FULL_SKILL_CUTIN_FILL,
			"fullscreen_cover": FULL_SKILL_CUTIN_COVER,
			"fullscreen_focus_y_start": 0.5,
			"fullscreen_focus_y_end": 0.5,
			"charge_points": [
				Vector2(0.632, 0.522),
				Vector2(0.641, 0.530),
				Vector2(0.644, 0.535),
				Vector2(0.647, 0.535),
				Vector2(0.649, 0.530),
				Vector2(0.645, 0.531),
				Vector2(0.646, 0.534),
				Vector2(0.650, 0.535),
				Vector2(0.667, 0.564),
				Vector2(0.690, 0.659),
				Vector2(0.723, 0.709),
				Vector2(0.722, 0.706),
				Vector2(0.724, 0.708),
				Vector2(0.711, 0.699),
				Vector2(0.706, 0.698),
				Vector2(0.697, 0.686),
			],
		}
	if skill_name == SKILL_GHOST_SHOT:
		return {
			"skill_name": SKILL_GHOST_SHOT,
			"title": "빙혼비격",
			"sheet_path": GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH,
			"sheet_paths": GHOST_SMASHING_CUTIN_SHEET_PAGE_PATHS,
			"frame_count": 64,
			"frames_per_sheet": 16,
			"fallback_frame_count": 16,
			"title_color": GHOST_SMASHING_COLOR,
			"wipe_color": GHOST_WIPE_COLOR,
			"flash_color": GHOST_FLASH_COLOR,
			"charge_core_color": GHOST_CHARGE_CORE_COLOR,
			"charge_hot_color": GHOST_CHARGE_HOT_COLOR,
			"sheet_modulate": Color.WHITE,
			"speed_line_color": Color(0.80, 0.64, 1.0, 1.0),
			"ghost_wisps": true,
			"fullscreen_fill": FULL_SKILL_CUTIN_FILL,
			"fullscreen_cover": FULL_SKILL_CUTIN_COVER,
			"fullscreen_focus_y_start": 0.5,
			"fullscreen_focus_y_end": 0.5,
			"charge_points": [
				Vector2(0.632, 0.522),
				Vector2(0.641, 0.530),
				Vector2(0.644, 0.535),
				Vector2(0.647, 0.535),
				Vector2(0.649, 0.530),
				Vector2(0.645, 0.531),
				Vector2(0.646, 0.534),
				Vector2(0.650, 0.535),
				Vector2(0.667, 0.564),
				Vector2(0.690, 0.659),
				Vector2(0.723, 0.709),
				Vector2(0.722, 0.706),
				Vector2(0.724, 0.708),
				Vector2(0.711, 0.699),
				Vector2(0.706, 0.698),
				Vector2(0.697, 0.686),
			],
		}
	if skill_name == SKILL_PHANTOM_KICK:
		return {
			"skill_name": SKILL_PHANTOM_KICK,
			"title": "연환무영각",
			"sheet_path": VIPER_PHANTOM_KICK_CUTIN_SHEET_PATH,
			"sheet_paths": VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS,
			"frame_count": 64,
			"frames_per_sheet": 16,
			"fallback_frame_count": 16,
			"title_color": PHANTOM_KICK_COLOR,
			"wipe_color": PHANTOM_WIPE_COLOR,
			"flash_color": PHANTOM_FLASH_COLOR,
			"charge_core_color": PHANTOM_CHARGE_CORE_COLOR,
			"charge_hot_color": PHANTOM_CHARGE_HOT_COLOR,
			"sheet_modulate": Color.WHITE,
			"speed_line_color": Color(0.86, 0.44, 1.0, 1.0),
			"ghost_wisps": false,
			"fullscreen_fill": FULL_SKILL_CUTIN_FILL,
			"fullscreen_cover": FULL_SKILL_CUTIN_COVER,
			"fullscreen_focus_y_start": 0.5,
			"fullscreen_focus_y_end": 0.5,
			"charge_points": [Vector2(0.78, 0.45)],
		}
	return {
		"skill_name": SKILL_POWER_SMASHING,
		"title": "천뢰격",
		"sheet_path": POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH,
		"sheet_paths": POWER_SMASHING_CUTIN_SHEET_PAGE_PATHS,
		"frame_count": 64,
		"frames_per_sheet": 16,
		"fallback_frame_count": 16,
		"title_color": POWER_SMASHING_COLOR,
		"wipe_color": WIPE_COLOR,
		"flash_color": FLASH_COLOR,
		"charge_core_color": CHARGE_CORE_COLOR,
		"charge_hot_color": CHARGE_HOT_COLOR,
		"sheet_modulate": Color.WHITE,
		"speed_line_color": Color(0.42, 0.90, 1.0, 1.0),
		"ghost_wisps": false,
		"thunder_bolts": true,
		"thunder_gold_color": THUNDER_GOLD_COLOR,
		"fullscreen_fill": FULL_SKILL_CUTIN_FILL,
		"fullscreen_cover": FULL_SKILL_CUTIN_COVER,
		"fullscreen_focus_y_start": 0.0,
		"fullscreen_focus_y_end": 0.46,
		"charge_points": [
			Vector2(0.27, 0.16),
			Vector2(0.25, 0.16),
			Vector2(0.25, 0.15),
			Vector2(0.25, 0.15),
			Vector2(0.25, 0.15),
			Vector2(0.30, 0.10),
			Vector2(0.38, 0.06),
			Vector2(0.42, 0.02),
			Vector2(0.38, 0.02),
			Vector2(0.34, 0.16),
			Vector2(0.74, 0.70),
			Vector2(0.68, 0.70),
			Vector2(0.65, 0.70),
			Vector2(0.64, 0.70),
			Vector2(0.68, 0.70),
			Vector2(0.65, 0.68),
		],
	}


func _get_profile_title(profile: Dictionary) -> String:
	var fallback_title: String = str(profile.get("title", "천뢰격"))
	return _get_localized_skill_title(str(profile.get("skill_name", "")), fallback_title)


func _get_localized_skill_title(skill_name: String, fallback_title: String) -> String:
	if skill_name.is_empty():
		return fallback_title
	var skill_config: Object = _get_title_skill_config(skill_name)
	if skill_config != null and skill_config.has_method("get_skill_data"):
		var skill_data: Dictionary = skill_config.get_skill_data(skill_name)
		var title: String = str(skill_data.get("korean", ""))
		if not title.is_empty():
			return title
	return fallback_title


func _get_title_skill_config(skill_name: String) -> Object:
	if skill_name == SKILL_PHANTOM_KICK:
		if _viper_title_skill_config == null:
			_viper_title_skill_config = ViperSkillConfig.new()
		return _viper_title_skill_config
	if _smasher_title_skill_config == null:
		_smasher_title_skill_config = SmasherSkillConfig.new()
	return _smasher_title_skill_config


func _fit_title_font_size(font: Font, text: String, target_size: int, max_width: float) -> int:
	var size_px: int = max(12, target_size)
	if font == null or max_width <= 1.0:
		return size_px
	while size_px > 12 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > max_width:
		size_px -= 1
	return size_px


func _get_cutin_sheet_texture(path: String) -> Texture2D:
	if not _cutin_sheet_textures.has(path):
		_prewarm_cutin_sheet_texture(path, "Smasher skill")
	var texture: Variant = _cutin_sheet_textures.get(path, null)
	if texture is Texture2D:
		return texture
	return null


func _get_sheet_grid(path: String) -> Vector2i:
	var grid: Variant = _cutin_sheet_grids.get(path, Vector2i(CUTIN_AUTOSPRITE_COLUMNS, 3))
	if grid is Vector2i:
		return grid
	return Vector2i(CUTIN_AUTOSPRITE_COLUMNS, 3)


# --- Drive partial-screen still cut-in --------------------------------------

func draw_drive_cutin(canvas: CanvasItem, drive_cutin_state: Object, view_size: Vector2) -> void:
	SkillCutinDriveRenderer.draw_drive_cutin(
		canvas,
		drive_cutin_state,
		view_size,
		Callable(self, "_get_drive_texture"),
		Callable(self, "_get_drive_writhe_material"),
		Callable(self, "_get_localized_skill_title"),
		Callable(self, "_fit_title_font_size")
	)


func draw_shield_kiting_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	shield_kiting_state: Object,
	view_size: Vector2
) -> void:
	var shield_symbol_drawer := Callable()
	if shield_kiting_state != null and shield_kiting_state.has_method("draw_cutin_symbol"):
		shield_symbol_drawer = Callable(shield_kiting_state, "draw_cutin_symbol")
	SkillCutinDriveRenderer.draw_shield_kiting_cutin(
		canvas,
		cutin_state,
		view_size,
		Callable(self, "_get_drive_texture"),
		Callable(self, "_get_drive_writhe_material"),
		Callable(self, "_get_localized_skill_title"),
		Callable(self, "_fit_title_font_size"),
		shield_symbol_drawer
	)


func draw_magnum_grip_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	view_size: Vector2
) -> void:
	SkillCutinDriveRenderer.draw_magnum_grip_cutin(
		canvas,
		cutin_state,
		view_size,
		Callable(self, "_get_drive_texture"),
		Callable(self, "_get_localized_skill_title"),
		Callable(self, "_fit_title_font_size")
	)


func draw_hanryeongtan_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	view_size: Vector2
) -> void:
	SkillCutinDriveRenderer.draw_hanryeongtan_cutin(
		canvas,
		cutin_state,
		view_size,
		Callable(self, "_get_drive_texture"),
		Callable(self, "_get_localized_skill_title"),
		Callable(self, "_fit_title_font_size")
	)


func draw_smasher_overdrive_cutin(
	canvas: CanvasItem,
	cutin_state: Object,
	view_size: Vector2
) -> void:
	SkillCutinDriveRenderer.draw_smasher_overdrive_cutin(
		canvas,
		cutin_state,
		view_size,
		Callable(self, "_get_drive_texture"),
		Callable(self, "_get_localized_skill_title"),
		Callable(self, "_fit_title_font_size")
	)


func compute_drive_slide_px(progress: float, view_width: float) -> float:
	# Single source of the horizontal slide so the immediate-mode pieces and the
	# particle node move together: enter from the left, hold at rest, exit left.
	return SkillCutinDriveRenderer.compute_drive_slide_px(progress, view_width)


func compute_shield_kiting_slide_px(progress: float, view_width: float) -> float:
	return SkillCutinDriveRenderer.compute_shield_kiting_slide_px(progress, view_width)


func compute_magnum_grip_slide_px(progress: float, view_width: float) -> float:
	return SkillCutinDriveRenderer.compute_magnum_grip_slide_px(progress, view_width)


func compute_hanryeongtan_slide_px(progress: float, view_width: float) -> float:
	return SkillCutinDriveRenderer.compute_hanryeongtan_slide_px(progress, view_width)


func compute_smasher_overdrive_slide_px(progress: float, view_width: float) -> float:
	return SkillCutinDriveRenderer.compute_smasher_overdrive_slide_px(progress, view_width)


func _drive_slide_ratio(progress: float) -> float:
	return SkillCutinDriveRenderer.drive_slide_ratio(progress)


func _drive_alpha(progress: float) -> float:
	return SkillCutinDriveRenderer.drive_alpha(progress)


func _drive_impact_punch(progress: float) -> float:
	return SkillCutinDriveRenderer.drive_impact_punch(progress)


func _drive_triangle_points(view_size: Vector2, slide_px: float) -> PackedVector2Array:
	return SkillCutinDriveRenderer.drive_triangle_points(view_size, slide_px)


func _expanded_drive_polygon(points: PackedVector2Array, amount: float) -> PackedVector2Array:
	return SkillCutinDriveRenderer.expanded_drive_polygon(points, amount)


func _should_draw_drive_edge_flames(from_point: Vector2, to_point: Vector2) -> bool:
	# The left screen wall is the triangle's solid hinge. Keep its seam, but do not
	# push flame offsets outward into the letterbox / outside-screen area.
	return SkillCutinDriveRenderer.should_draw_drive_edge_flames(from_point, to_point)


func _get_drive_texture(path: String) -> Texture2D:
	if _drive_textures.has(path):
		var cached: Variant = _drive_textures[path]
		if cached is Texture2D:
			return cached
	var texture: Texture2D = ProjectResourceLoader.load_texture(path, "", "Failed to load drive cut-in VFX texture: %s")
	_drive_textures[path] = texture
	return texture


func _prewarm_drive_texture_threaded_step(path: String) -> bool:
	if _drive_textures.has(path):
		return true
	var result: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
		path,
		"",
		"Failed to load drive cut-in VFX texture: %s",
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
		ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS,
		false,
		true
	)
	if not bool(result.get("done", false)):
		return false
	var texture: Texture2D = result.get("texture", null) as Texture2D
	_drive_textures[path] = texture
	return true


func _get_drive_writhe_material(enraged: bool) -> ShaderMaterial:
	if enraged:
		if _drive_writhe_material_enraged == null:
			_drive_writhe_material_enraged = WritheEmber.build_material(DRIVE_WRITHE_PRESET_ENRAGED)
		return _drive_writhe_material_enraged
	if _drive_writhe_material == null:
		_drive_writhe_material = WritheEmber.build_material(DRIVE_WRITHE_PRESET)
	return _drive_writhe_material


func _build_asset_prewarm_steps(normalized_character: String) -> Array:
	var steps: Array = []
	if normalized_character.is_empty() or normalized_character == "smasher":
		for page_index in POWER_SMASHING_CUTIN_SHEET_PAGE_PATHS.size():
			steps.append({
				"kind": "cutin_sheet",
				"path": POWER_SMASHING_CUTIN_SHEET_PAGE_PATHS[page_index],
				"label": "Smasher power-smashing page %d" % (page_index + 1),
			})
		steps.append({"kind": "cutin_sheet", "path": POWER_SMASHING_CUTIN_FALLBACK_SHEET_PATH, "label": "Smasher power-smashing fallback"})
		for page_index in GHOST_SMASHING_CUTIN_SHEET_PAGE_PATHS.size():
			steps.append({
				"kind": "cutin_sheet",
				"path": GHOST_SMASHING_CUTIN_SHEET_PAGE_PATHS[page_index],
				"label": "Smasher Binghon Bigeok page %d" % (page_index + 1),
			})
		steps.append({"kind": "cutin_sheet", "path": GHOST_SMASHING_CUTIN_FALLBACK_SHEET_PATH, "label": "Smasher Binghon Bigeok fallback"})
		for page_index in VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS.size():
			steps.append({
				"kind": "cutin_sheet",
				"path": VOID_PHANTOM_CUTIN_SHEET_PAGE_PATHS[page_index],
				"label": "Smasher Void Phantom page %d" % (page_index + 1),
			})
		for page_index in PUNGUN_CHEONSEONMU_CUTIN_SHEET_PAGE_PATHS.size():
			steps.append({
				"kind": "cutin_sheet",
				"path": PUNGUN_CHEONSEONMU_CUTIN_SHEET_PAGE_PATHS[page_index],
				"label": "Smasher Pungun Cheonseonmu page %d" % (page_index + 1),
			})
		steps.append({"kind": "cutin_sheet", "path": PUNGUN_CHEONSEONMU_CUTIN_FALLBACK_SHEET_PATH, "label": "Smasher Pungun Cheonseonmu fallback"})
	if normalized_character.is_empty() or normalized_character == "viper":
		for page_index in VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS.size():
			steps.append({
				"kind": "cutin_sheet",
				"path": VIPER_PHANTOM_KICK_CUTIN_SHEET_PAGE_PATHS[page_index],
				"label": "Serin phantom-kick page %d" % (page_index + 1),
			})
		steps.append({"kind": "cutin_sheet", "path": VIPER_PHANTOM_KICK_CUTIN_SHEET_PATH, "label": "Viper phantom-kick"})
	if normalized_character.is_empty() or normalized_character == "smasher":
		steps.append({"kind": "drive_texture", "path": DRIVE_BACKPLATE_PATH})
		steps.append({"kind": "drive_texture", "path": DRIVE_ARC_PATH})
		steps.append({"kind": "drive_texture", "path": DRIVE_CHARACTER_PATH})
		steps.append({"kind": "drive_texture", "path": SkillCutinDriveRenderer.SHIELD_KITING_CHARACTER_PATH})
		steps.append({"kind": "drive_texture", "path": MAGNUM_GRIP_CUTIN_PORTRAIT_PATH})
		steps.append({"kind": "drive_texture", "path": HANRYEONGTAN_CUTIN_PORTRAIT_PATH})
		steps.append({"kind": "drive_texture", "path": SMASHER_OVERDRIVE_CUTIN_PORTRAIT_PATH})
		steps.append({"kind": "drive_material", "enraged": false})
		steps.append({"kind": "drive_material", "enraged": true})
		steps.append({"kind": "drive_host_assets"})
	return steps


func _run_asset_prewarm_step(step: Dictionary) -> bool:
	var kind := str(step.get("kind", ""))
	match kind:
		"cutin_sheet":
			return _prewarm_cutin_sheet_texture_threaded_step(
				str(step.get("path", "")),
				str(step.get("label", "Skill"))
			)
		"drive_texture":
			return _prewarm_drive_texture_threaded_step(str(step.get("path", "")))
		"drive_material":
			_get_drive_writhe_material(bool(step.get("enraged", false)))
			return true
		"drive_host_assets":
			DriveCutinFxHost.prewarm_assets()
			return true
	return true


func _run_asset_prewarm_step_blocking(step: Dictionary) -> void:
	var kind := str(step.get("kind", ""))
	match kind:
		"cutin_sheet":
			_prewarm_cutin_sheet_texture(
				str(step.get("path", "")),
				str(step.get("label", "Skill"))
			)
		"drive_texture":
			_get_drive_texture(str(step.get("path", "")))
		"drive_material":
			_get_drive_writhe_material(bool(step.get("enraged", false)))
		"drive_host_assets":
			DriveCutinFxHost.prewarm_assets()


func _reset_asset_prewarm_step(normalized_character: String) -> void:
	_asset_prewarm_step_character = normalized_character
	_asset_prewarm_step_index = 0
	_asset_prewarm_steps = _build_asset_prewarm_steps(normalized_character)


func _mark_assets_prewarmed(normalized_character: String) -> void:
	_prewarmed = true
	_asset_prewarmed_characters[normalized_character] = true
	if normalized_character.is_empty():
		_asset_prewarmed_characters["smasher"] = true
		_asset_prewarmed_characters["viper"] = true
	_asset_prewarm_step_character = ""
	_asset_prewarm_step_index = 0
	_asset_prewarm_steps = []


func _is_asset_prewarmed_for(normalized_character: String) -> bool:
	return bool(_asset_prewarmed_characters.get(normalized_character, false))
