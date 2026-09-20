extends SceneTree

# 최종 승리 진달래 꽃잎 벽 실창(Vulkan) 캡처 (사용자 결정 2026-09-20).
# scoreboard_stage_clear_victory_visual_qa 와 같은 승리 상태·타이머 축을 쓰고,
# 꽃잎 진입(0.74)·채움(1.05)·유지(1.45 / 2.85) 네 장을 후보 폴더에 남긴다.

const ScoreboardOverlayRenderer := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const Petals := preload("res://scripts/hud/scoreboard_overlay_azalea_petal_renderer.gd")
const PlayerCharacterPortraitCatalog := preload(
	"res://scripts/characters/player_character_portrait_catalog.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://../docs/art_candidates/victory_azalea_petals_20260920/qa"
const CAPTURE_STEPS := [
	{"timer": 0.74, "file": "petals_0_74_entry.png"},
	{"timer": 1.05, "file": "petals_1_05_fill.png"},
	{"timer": 1.45, "file": "petals_1_45_hold.png"},
	{"timer": 2.85, "file": "petals_2_85_hold.png"},
]

var _step_index := 0
var _frames_since_step := 0
var _canvas: VictoryScoreboardCanvas = null


class VictoryScoreboardCanvas:
	extends Node2D

	var renderer: Object = ScoreboardOverlayRenderer.new()
	var state: Object = ScoreboardState.new()
	var portrait_texture: Texture2D = null
	var stage_texture: Texture2D = null

	func _ready() -> void:
		state.start(9, 7, true, "player", 7, true, 9)
		state.timer = float(CAPTURE_STEPS[0]["timer"])

	func _draw() -> void:
		if stage_texture != null:
			draw_texture_rect(stage_texture, Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), false)
		else:
			draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.16, 0.13, 0.10, 1.0))
		renderer.draw(
			self,
			state,
			760.0,
			750.0,
			7,
			ScoreboardState.SCOREBOARD_FADE_IN_DURATION,
			{
				"selected_character_type": "viper",
				"selected_character_name": "세린",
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
	call_deferred("_setup")


func _setup() -> void:
	# 1:1 픽셀 고정 — 프로젝트 논리 2020x1246 + canvas_items 스트레치가 760 창에서 0.376배로 축소 렌더한다.
	# _init 에서 바꾸면 엔진의 프로젝트 설정 적용에 덮이므로 지연 호출에서 적용한다 (feedback23_d1 캡처 도구와 동일).
	var root_window: Window = get_root()
	root_window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root_window.content_scale_size = Vector2i.ZERO
	root_window.size = VIEW_SIZE
	if not Petals.prewarm_assets():
		push_error("victory azalea petal prewarm failed")
		quit(1)
		return
	var status: Dictionary = Petals.get_asset_status()
	print("petal_atlas: source=%s cells=%d" % [str(status.get("source", "")), int(status.get("cells", 0))])
	var canvas := VictoryScoreboardCanvas.new()
	canvas.portrait_texture = ProjectResourceLoader.load_texture(PlayerCharacterPortraitCatalog.get_portrait_path("viper"))
	var stage_path := "res://assets/sprites/stage1/stage1_center_background_araul_flat_v2.png"
	if ProjectResourceLoader.texture_resource_exists(stage_path):
		canvas.stage_texture = ProjectResourceLoader.load_texture(stage_path)
	root_window.add_child(canvas)
	canvas.queue_redraw()
	_canvas = canvas


func _process(_delta: float) -> bool:
	if _canvas == null:
		return false
	_frames_since_step += 1
	if _frames_since_step < 4:
		_canvas.queue_redraw()
		return false
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		push_error("victory azalea petal visual QA could not capture the Vulkan viewport")
		quit(1)
		return true
	if image.get_size() != VIEW_SIZE:
		push_error("victory azalea petal visual QA framebuffer is %s, expected %s (stretch not disabled)" % [str(image.get_size()), str(VIEW_SIZE)])
		quit(1)
		return true
	# 배경 위생: 캔버스가 프레임 전체를 덮었는가 (Godot 기본 회색이 남으면 스트레치 공허 캡처).
	var gray_samples := 0
	var total_samples := 0
	for sample_y in range(20):
		for sample_x in range(20):
			var pixel: Color = image.get_pixel(int((float(sample_x) + 0.5) / 20.0 * float(VIEW_SIZE.x)), int((float(sample_y) + 0.5) / 20.0 * float(VIEW_SIZE.y)))
			total_samples += 1
			if absf(pixel.r - pixel.g) < 0.012 and absf(pixel.g - pixel.b) < 0.012 and absf(pixel.r - 0.29) < 0.03:
				gray_samples += 1
	if gray_samples * 50 > total_samples:
		push_error("victory azalea petal visual QA canvas did not cover the frame (default gray samples=%d/%d)" % [gray_samples, total_samples])
		quit(1)
		return true
	var capture_step: Dictionary = CAPTURE_STEPS[_step_index]
	var output_path := ProjectSettings.globalize_path(OUTPUT_DIR.path_join(str(capture_step["file"])))
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	if image.save_png(output_path) != OK:
		push_error("victory azalea petal visual QA could not save its capture")
		quit(1)
		return true
	print("capture: %s petals=%d" % [output_path, int(_canvas.renderer.petal_renderer.last_draw_count)])
	_step_index += 1
	if _step_index < CAPTURE_STEPS.size():
		_frames_since_step = 0
		_canvas.state.timer = float(CAPTURE_STEPS[_step_index]["timer"])
		_canvas.queue_redraw()
		return false
	print("scoreboard_victory_azalea_petals_visual_qa: captures=%d" % CAPTURE_STEPS.size())
	print("scoreboard_victory_azalea_petals_visual_qa: ok")
	quit(0)
	return true
