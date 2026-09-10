extends TextureRect

signal reveal_finished

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const REVEAL_SHADER := preload("res://shaders/main_menu_title_reveal.gdshader")
const BACKGROUND_PATH := "res://assets/ui/main_menu/lingpia_main_menu_bg_no_logo.png"
const TITLE_PATH := "res://assets/ui/main_menu/main_menu_hwangyeokjeon_title_lockup_a.png"
const FRAME_PATH := "res://assets/ui/main_menu/main_menu_hwangyeokjeon_gold_frame_layer.png"
const DURATION_SEC := 1.25
const MAX_VISUAL_STEP_SEC := 1.0 / 30.0

var elapsed := 0.0
var animation_done := false
var reveal_material: ShaderMaterial


static func prewarm_assets() -> void:
	for path in [BACKGROUND_PATH, TITLE_PATH, FRAME_PATH]:
		Loader.load_texture(path)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Boot prewarms these resources. Direct menu reentry has no animated intro
	# and uses the same scene-entry fallback as Background.
	texture = Loader.load_texture(TITLE_PATH)
	reveal_material = ShaderMaterial.new()
	reveal_material.shader = REVEAL_SHADER
	reveal_material.set_shader_parameter("title_texture", texture)
	reveal_material.set_shader_parameter("plate_texture", Loader.load_texture(BACKGROUND_PATH))
	reveal_material.set_shader_parameter("frame_texture", Loader.load_texture(FRAME_PATH))
	material = reveal_material
	set_process(false)


func begin_reveal() -> void:
	elapsed = 0.0
	animation_done = false
	reveal_material.set_shader_parameter("reveal_progress", 0.0)
	set_process(true)


func _process(delta: float) -> void:
	if animation_done:
		return
	# A scene/prewarm stall must not jump over the visible alpha growth.
	elapsed = minf(DURATION_SEC, elapsed + clampf(delta, 0.0, MAX_VISUAL_STEP_SEC))
	reveal_material.set_shader_parameter("reveal_progress", elapsed / DURATION_SEC)
	if elapsed >= DURATION_SEC:
		finish_reveal()


func finish_reveal() -> void:
	if animation_done:
		return
	elapsed = DURATION_SEC
	animation_done = true
	reveal_material.set_shader_parameter("reveal_progress", 1.0)
	set_process(false)
	reveal_finished.emit()


func _exit_tree() -> void:
	set_process(false)
	material = null
	reveal_material = null
	texture = null
