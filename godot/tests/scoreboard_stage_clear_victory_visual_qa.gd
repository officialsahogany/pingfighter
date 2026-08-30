extends SceneTree

const ScoreboardOverlayRenderer := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const PlayerCharacterPortraitCatalog := preload(
	"res://scripts/characters/player_character_portrait_catalog.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(760, 750)
const CAPTURE_STEPS := [
	{"timer": 0.28, "path": "res://.godot/codex_captures/scoreboard_stage_clear_unfurl.png"},
	{"timer": 0.41, "path": "res://.godot/codex_captures/scoreboard_stage_clear_portrait_punch.png"},
	{"timer": 0.50, "path": "res://.godot/codex_captures/scoreboard_stage_clear_stamp_punch.png"},
	{"timer": 0.74, "path": "res://.godot/codex_captures/scoreboard_stage_clear_bak_opening.png"},
	{"timer": 1.45, "path": "res://.godot/codex_captures/scoreboard_stage_clear_victory.png"},
	{"timer": 2.85, "path": "res://.godot/codex_captures/scoreboard_stage_clear_extended_hold.png"},
]

var _step_index := 0
var _frames_since_step := 0
var _canvas: VictoryScoreboardCanvas = null


class VictoryScoreboardCanvas:
	extends Node2D

	var renderer: Object = ScoreboardOverlayRenderer.new()
	var state: Object = ScoreboardState.new()
	var portrait_texture: Texture2D = null

	func _ready() -> void:
		state.start(9, 7, true, "player", 7, true, 9)
		state.timer = float(CAPTURE_STEPS[0]["timer"])

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.055, 0.075, 0.11, 1.0))
		for band_index in range(9):
			var band_y := float(band_index) * 84.0
			draw_rect(Rect2(0.0, band_y, 760.0, 42.0), Color(0.10, 0.16, 0.22, 1.0))
		renderer.draw(
			self,
			state,
			760.0,
			750.0,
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


func _init() -> void:
	get_root().size = VIEW_SIZE
	var portrait_path := PlayerCharacterPortraitCatalog.get_portrait_path("smasher")
	_canvas = VictoryScoreboardCanvas.new()
	_canvas.portrait_texture = ProjectResourceLoader.load_texture(portrait_path)
	get_root().add_child(_canvas)
	_canvas.queue_redraw()


func _process(_delta: float) -> bool:
	_frames_since_step += 1
	if _frames_since_step < 4:
		_canvas.queue_redraw()
		return false
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("scoreboard stage-clear visual QA could not capture the Vulkan viewport")
		quit(1)
		return true
	if image.get_width() > VIEW_SIZE.x or image.get_height() > VIEW_SIZE.y:
		image = image.get_region(Rect2i(Vector2i.ZERO, VIEW_SIZE))
	var capture_step: Dictionary = CAPTURE_STEPS[_step_index]
	var output_path := ProjectSettings.globalize_path(str(capture_step["path"]))
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	if image.save_png(output_path) != OK:
		push_error("scoreboard stage-clear visual QA could not save its capture")
		quit(1)
		return true
	print("capture: %s" % output_path)
	_step_index += 1
	if _step_index < CAPTURE_STEPS.size():
		_frames_since_step = 0
		_canvas.state.timer = float(CAPTURE_STEPS[_step_index]["timer"])
		_canvas.queue_redraw()
		return false
	print("scoreboard_stage_clear_victory_visual_qa: ok")
	quit(0)
	return true
