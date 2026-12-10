extends RefCounted

const StandardRenderer := preload("res://scripts/hud/skill_cutin_standard_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const SHEET_PATH := "res://assets/ui/skill_cutin/biyeon_azure_vortex_cutin_v1.png"
const FALLBACK_PORTRAIT_PATH := "res://assets/sprites/stage4/biyeon/biyeon_portrait_autosprite_v1.png"
const GRID := Vector2i(1, 1)
const PROFILE := {
	"sheet_path": SHEET_PATH,
	"sheet_paths": [SHEET_PATH],
	"frame_count": 1,
	"frames_per_sheet": 1,
	"fallback_frame_count": 1,
	"fullscreen_fill": true,
	"fullscreen_cover": true,
	"fullscreen_focus_y_start": 0.14,
	"fullscreen_focus_y_end": 0.08,
	"charge_aura": false,
	"title": "청풍 회오리",
	"title_y_ratio": 0.92,
	"wipe_color": Color(0.04, 0.14, 0.15, 0.94),
	"flash_color": Color(0.68, 1.0, 0.90),
	"speed_line_color": Color(0.36, 0.92, 0.78),
	"title_color": Color(0.86, 1.0, 0.94),
}
const PROFILE_ENRAGED := {
	"sheet_path": SHEET_PATH,
	"sheet_paths": [SHEET_PATH],
	"frame_count": 1,
	"frames_per_sheet": 1,
	"fallback_frame_count": 1,
	"fullscreen_fill": true,
	"fullscreen_cover": true,
	"fullscreen_focus_y_start": 0.14,
	"fullscreen_focus_y_end": 0.08,
	"charge_aura": false,
	"title": "청풍 회오리",
	"title_y_ratio": 0.92,
	"wipe_color": Color(0.18, 0.03, 0.05, 0.95),
	"flash_color": Color(1.0, 0.56, 0.52),
	"speed_line_color": Color(0.96, 0.22, 0.24),
	"title_color": Color(1.0, 0.82, 0.80),
}

static var _textures: Dictionary = {}


func prewarm_assets_step() -> bool:
	if not _textures.has(SHEET_PATH):
		var result: Dictionary = ProjectResourceLoader.prewarm_texture_threaded_step(
			SHEET_PATH, "", "Failed to load Biyeon azure vortex cut-in: %s",
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_MSEC,
			ProjectResourceLoader.THREADED_TEXTURE_PREWARM_MAX_POLLS, false, true)
		if bool(result.get("done", false)):
			var tex: Texture2D = result.get("texture", null) as Texture2D
			if tex == null:
				tex = ProjectResourceLoader.load_texture(FALLBACK_PORTRAIT_PATH)
			_textures[SHEET_PATH] = tex
		return false
	return true


func draw(canvas: CanvasItem, state: Object, view_size: Vector2, enraged: bool = false) -> void:
	if canvas == null or state == null or not state.is_active():
		return
	if _textures.get(SHEET_PATH, null) == null:
		var tex: Texture2D = ProjectResourceLoader.load_texture(SHEET_PATH)
		if tex == null:
			tex = ProjectResourceLoader.load_texture(FALLBACK_PORTRAIT_PATH)
		_textures[SHEET_PATH] = tex
	StandardRenderer.draw(canvas, view_size, state.get_progress(), state.get_phase(),
		PROFILE_ENRAGED if enraged else PROFILE, _texture, _grid, _title, _fit_title)


func _texture(path: String) -> Texture2D:
	return _textures.get(path, null) as Texture2D


func _grid(_path: String) -> Vector2i:
	return GRID


func _title(_profile: Dictionary) -> String:
	return LanguageSettings.translate_text("청풍 회오리")


func _fit_title(font: Font, title: String, target_size: int, max_width: float) -> int:
	var size_px := maxi(12, target_size)
	while size_px > 12 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > max_width:
		size_px -= 1
	return size_px
