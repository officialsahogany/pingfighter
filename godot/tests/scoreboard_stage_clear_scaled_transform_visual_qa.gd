extends SceneTree

const ScoreboardOverlayRenderer := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const PlayerCharacterPortraitCatalog := preload(
	"res://scripts/characters/player_character_portrait_catalog.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(1200, 900)
const GAME_OFFSET := Vector2(120.0, 40.0)
const GAME_SCALE := Vector2(1.20, 1.05)
const GAME_SIZE := Vector2(760.0, 750.0)
const SENTINEL_RECT := Rect2(730.0, 720.0, 8.0, 8.0)
const SENTINEL_COLOR := Color(1.0, 0.0, 1.0, 1.0)
const CAPTURE_PATH := "res://.godot/codex_captures/scoreboard_stage_clear_scaled_transform.png"

var _frames_waited := 0
var _canvas: ScaledVictoryCanvas = null


class ScaledVictoryCanvas:
	extends Node2D

	var renderer: Object = ScoreboardOverlayRenderer.new()
	var state: Object = ScoreboardState.new()
	var portrait_texture: Texture2D = null

	func _ready() -> void:
		state.start(7, 5, true, "player", 7)
		state.timer = 1.45

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.055, 0.065, 0.085, 1.0))
		draw_set_transform(GAME_OFFSET, 0.0, GAME_SCALE)
		renderer.draw(
			self,
			state,
			GAME_SIZE.x,
			GAME_SIZE.y,
			7,
			ScoreboardState.SCOREBOARD_FADE_IN_DURATION,
			{
				"selected_character_type": "smasher",
				"selected_character_name": "한미량",
				"current_stage": 1,
				"stage1_boss_variant": "dalji",
				"textures": {"scoreboard_victory_portrait": portrait_texture},
				"player_pos": Vector2(302.5, 700.0),
				"player_paddle_size": Vector2(155.0, 50.0),
				"boss_pos": Vector2(330.0, 25.0),
				"boss_paddle_size": Vector2(100.0, 40.0),
			},
			null
		)
		# This draw must inherit the battle canvas transform. The old celebration
		# reset sent both this sentinel and the result scroll to screen-space origin.
		draw_rect(SENTINEL_RECT, SENTINEL_COLOR)


func _init() -> void:
	get_root().size = VIEW_SIZE
	_canvas = ScaledVictoryCanvas.new()
	_canvas.portrait_texture = ProjectResourceLoader.load_texture(
		PlayerCharacterPortraitCatalog.get_portrait_path("smasher")
	)
	get_root().add_child(_canvas)
	_canvas.queue_redraw()


func _process(_delta: float) -> bool:
	_frames_waited += 1
	if _frames_waited < 5:
		_canvas.queue_redraw()
		return false
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("scaled scoreboard transform QA could not capture the viewport")
		quit(1)
		return true
	if image.get_width() > VIEW_SIZE.x or image.get_height() > VIEW_SIZE.y:
		image = image.get_region(Rect2i(Vector2i.ZERO, VIEW_SIZE))
	var expected_point := Vector2i(
		int(roundf(GAME_OFFSET.x + SENTINEL_RECT.get_center().x * GAME_SCALE.x)),
		int(roundf(GAME_OFFSET.y + SENTINEL_RECT.get_center().y * GAME_SCALE.y))
	)
	var identity_point := Vector2i(
		int(roundf(SENTINEL_RECT.get_center().x)),
		int(roundf(SENTINEL_RECT.get_center().y))
	)
	var expected_color: Color = image.get_pixelv(expected_point)
	var identity_color: Color = image.get_pixelv(identity_point)
	if not _is_sentinel_color(expected_color):
		push_error("victory celebration cleared the caller's game-offset transform")
		quit(1)
		return true
	if _is_sentinel_color(identity_color):
		push_error("victory celebration moved subsequent draws to screen-space origin")
		quit(1)
		return true
	var output_path := ProjectSettings.globalize_path(CAPTURE_PATH)
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	if image.save_png(output_path) != OK:
		push_error("scaled scoreboard transform QA could not save its capture")
		quit(1)
		return true
	print("capture: %s" % output_path)
	print("scoreboard_stage_clear_scaled_transform_visual_qa: ok")
	quit(0)
	return true


func _is_sentinel_color(color: Color) -> bool:
	return color.r >= 0.92 and color.g <= 0.08 and color.b >= 0.92
