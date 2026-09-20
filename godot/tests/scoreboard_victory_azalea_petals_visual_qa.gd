extends SceneTree

# 생산 ScoreboardState의 불씨 → 무혼 → 꽃잎 퇴장 → 후속 진입 순서.
# --azalea-motion 은 동일 상태/렌더러의 0–9초를 30fps로 캡처한다.

const ScoreboardOverlayRenderer := preload("res://scripts/hud/scoreboard_overlay_renderer.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const Petals := preload("res://scripts/hud/scoreboard_overlay_azalea_petal_renderer.gd")
const Score := preload("res://scripts/core/match_score_state.gd")
const EmberProjection := preload("res://scripts/core/ember_run_life_state.gd")
const VictoryFx := preload("res://scripts/hud/ember_victory_fx_host.gd")
const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const PlayerCharacterPortraitCatalog := preload(
	"res://scripts/characters/player_character_portrait_catalog.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const VIEW_SIZE := Vector2i(760, 750)
const OUTPUT_DIR := "res://../docs/art_candidates/victory_azalea_fan_20260920/qa/original_sway_v4"
const CAPTURE_STEPS := [
	{"timer": 2.80, "file": "01_ember_hold.png"},
	{"timer": 5.20, "file": "02_muhon_hold.png"},
	{"timer": 7.97, "file": "03_petals_exit.png"},
	{"timer": 8.70, "file": "04_replay_ready.png"},
]

var _motion_requested := false
var _motion_active := false
var _motion_frame := 0
var _step_index := 0
var _frames_since_step := 0
var _canvas: VictoryScoreboardCanvas = null
var _coverage_viewport: SubViewport = null
var _petal_canvas: PetalLayerCanvas = null
var _reference_viewport: SubViewport = null
var _reference_canvas: PetalLayerCanvas = null
var _first_hold_image: Image = null
var _parity_errors: Array[int] = []
var _reference_path := ""


# Transparent production petal layer: compare landed style and held-frame motion.
class PetalLayerCanvas:
	extends Node2D

	var renderer: Object = Petals.new()
	var motion_time := 2.8
	var original := false

	func _draw() -> void:
		var exclusion := Rect2(Vector2(261.0, 590.2), Vector2(238.0, 190.0))
		if original:
			renderer.draw(self, 760.0, 750.0, 0.0, 1.0, motion_time, exclusion)
		else:
			renderer.draw(self, 760.0, 750.0, 0.0, 1.0, 1.70, exclusion, motion_time)


class VictoryScoreboardCanvas:
	extends Node2D

	var renderer: Object = ScoreboardOverlayRenderer.new()
	var state: Object = ScoreboardState.new()
	var portrait_texture: Texture2D = null
	var stage_texture: Texture2D = null
	var digits_texture: Texture2D = null
	var reward_started := false
	var replay_ready := false
	var sequence_time := 0.0

	func _ready() -> void:
		state.prewarm_ember_victory_fx(16, self)
		state.sync_ember_victory_fx(self, Vector2.ZERO, Vector2(VIEW_SIZE))
		begin_sequence()
		seek_sequence(float(CAPTURE_STEPS[0]["timer"]))

	func begin_sequence() -> void:
		state.reset()
		state.start(7, 3, true, "player", 7)
		var score := Score.new()
		score.configure_ember_goal(7, 7)
		var ember := EmberProjection.new()
		ember.rules_active = true
		ember.player_current = 4
		ember.player_max = 7
		ember.boss_current = 0
		ember.boss_max = 7
		ember.last_event = {"kind": "round", "side": "boss", "from": 1, "to": 0}
		state.sync_score_rules(score, ember)
		reward_started = false
		replay_ready = false
		sequence_time = 0.0

	func seek_sequence(time: float) -> void:
		sequence_time = time
		if not reward_started:
			state.update_scoreboard(maxf(0.0, minf(time, 3.0) - state.get_timer()))
			if time >= 3.0:
				reward_started = state.start_ember_victory_transform(null,
					{"amount": 7, "record": {"boss_ember_total": 7}},
					func() -> void: replay_ready = true)
		if reward_started and not replay_ready:
			var duration := VictoryFx.total_duration(7)
			if not state.is_victory_petal_exit_active():
				state.update_victory_margin_transform(maxf(0.0, minf(time - 3.0, duration) - state.get_victory_margin_elapsed()), true)
			if state.is_victory_petal_exit_active():
				var exited: float = state.get_victory_petal_timer() - ScoreboardState.VictoryAzaleaTimeline.HOLD_TIME
				state.update_victory_margin_transform(maxf(0.0, time - 3.0 - duration - exited), true)
			state.finish_ember_victory_on_physics()
		queue_redraw()

	func _draw() -> void:
		if stage_texture != null:
			draw_texture_rect(stage_texture, Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), false)
		else:
			draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.16, 0.13, 0.10, 1.0))
		if not state.is_active():
			renderer.petal_renderer.last_draw_count = 0
			return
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
				"textures": {
					"scoreboard_victory_portrait": portrait_texture,
					"scoreboard_overlay_hwangyeok_digits_texture": digits_texture,
				},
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
	_motion_requested = "--azalea-motion" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--azalea-reference="):
			_reference_path = arg.trim_prefix("--azalea-reference=")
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
	Pieces.prewarm()
	var status: Dictionary = Petals.get_asset_status()
	print("petal_atlas: source=%s cells=%d" % [str(status.get("source", "")), int(status.get("cells", 0))])
	if str(status.get("source", "")) != "imagegen":
		push_error("visual QA requires the accepted imagegen atlas")
		quit(1)
		return
	var canvas := VictoryScoreboardCanvas.new()
	canvas.portrait_texture = ProjectResourceLoader.load_texture(PlayerCharacterPortraitCatalog.get_portrait_path("viper"))
	canvas.digits_texture = ProjectResourceLoader.load_texture("res://assets/ui/hud/scoreboard_overlay_hwangyeok_digits_v3.png")
	var stage_path := "res://assets/sprites/stage1/stage1_center_background_araul_flat_v2.png"
	if ProjectResourceLoader.texture_resource_exists(stage_path):
		canvas.stage_texture = ProjectResourceLoader.load_texture(stage_path)
	root_window.add_child(canvas)
	canvas.queue_redraw()
	_canvas = canvas
	_coverage_viewport = SubViewport.new()
	_coverage_viewport.size = VIEW_SIZE
	_coverage_viewport.transparent_bg = true
	_coverage_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	root_window.add_child(_coverage_viewport)
	_petal_canvas = PetalLayerCanvas.new()
	_petal_canvas.motion_time = _canvas.state.get_victory_petal_motion_time()
	_coverage_viewport.add_child(_petal_canvas)
	if not _reference_path.is_empty():
		var reference_script: Script = load(_reference_path)
		if reference_script == null or not reference_script.call("prewarm_assets"):
			push_error("landed reference renderer could not be prewarmed")
			quit(1)
			return
		_reference_viewport = SubViewport.new()
		_reference_viewport.size = VIEW_SIZE
		_reference_viewport.transparent_bg = true
		_reference_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		root_window.add_child(_reference_viewport)
		_reference_canvas = PetalLayerCanvas.new()
		_reference_canvas.renderer = reference_script.new()
		_reference_canvas.original = true
		_reference_canvas.motion_time = _petal_canvas.motion_time
		_reference_viewport.add_child(_reference_canvas)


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
	if _motion_active:
		var motion_dir := ProjectSettings.globalize_path(OUTPUT_DIR.path_join("motion"))
		DirAccess.make_dir_recursive_absolute(motion_dir)
		if image.save_png(motion_dir.path_join("frame_%03d.png" % _motion_frame)) != OK:
			push_error("motion frame could not be saved")
			quit(1)
			return true
		_motion_frame += 1
		if _motion_frame <= 270:
			_frames_since_step = 0
			_canvas.seek_sequence(float(_motion_frame) / 30.0)
			_canvas.queue_redraw()
			return false
		print("azalea_motion: frames=271 fps=30 duration=9 reward_end=%.2f exit_end=%.2f" % [3.0 + VictoryFx.total_duration(7), 3.0 + VictoryFx.total_duration(7) + ScoreboardState.VictoryAzaleaTimeline.EXIT_DURATION])
		print("scoreboard_victory_azalea_petals_visual_qa: ok")
		quit(0)
		return true
	var capture_step: Dictionary = CAPTURE_STEPS[_step_index]
	var output_path := ProjectSettings.globalize_path(OUTPUT_DIR.path_join(str(capture_step["file"])))
	DirAccess.make_dir_recursive_absolute(output_path.get_base_dir())
	if image.save_png(output_path) != OK:
		push_error("victory azalea petal visual QA could not save its capture")
		quit(1)
		return true
	print("capture: %s petals=%d" % [output_path, int(_canvas.renderer.petal_renderer.last_draw_count)])
	if _step_index < 2 and (_canvas.state.is_victory_petal_exit_active() or _canvas.renderer.petal_renderer.last_draw_count < 40 or _canvas.renderer.petal_renderer.last_draw_count > 100):
		push_error("both scoreboards must retain the original petal wall")
		quit(1)
		return true
	if _step_index == 2 and (not _canvas.state.is_victory_petal_exit_active() or _canvas.replay_ready):
		push_error("petal exit must follow Muhon and precede replay")
		quit(1)
		return true
	if _step_index == 3 and (not _canvas.replay_ready or _canvas.state.is_active()):
		push_error("continuation must open only after petal exit")
		quit(1)
		return true
	if _step_index < 2 and not _verify_hold_motion():
		quit(1)
		return true
	_step_index += 1
	if _step_index < CAPTURE_STEPS.size():
		_frames_since_step = 0
		_canvas.seek_sequence(float(CAPTURE_STEPS[_step_index]["timer"]))
		_petal_canvas.motion_time = _canvas.state.get_victory_petal_motion_time()
		_petal_canvas.queue_redraw()
		_coverage_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		if _reference_canvas != null:
			_reference_canvas.motion_time = _petal_canvas.motion_time
			_reference_canvas.queue_redraw()
			_reference_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		_canvas.queue_redraw()
		return false
	print("scoreboard_victory_azalea_petals_visual_qa: captures=%d" % CAPTURE_STEPS.size())
	if _motion_requested:
		_motion_active = true
		_motion_frame = 0
		_frames_since_step = 0
		_canvas.begin_sequence()
		_canvas.queue_redraw()
		return false
	print("scoreboard_victory_azalea_petals_visual_qa: ok")
	quit(0)
	return true


func _verify_hold_motion() -> bool:
	var image: Image = _coverage_viewport.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("held petal layer capture is empty")
		return false
	image.convert(Image.FORMAT_RGBA8)
	var dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if image.save_png(dir.path_join("hold_%d_alpha.png" % _step_index)) != OK:
		return false
	var bytes := image.get_data()
	if _reference_viewport != null:
		var reference: Image = _reference_viewport.get_texture().get_image()
		reference.convert(Image.FORMAT_RGBA8)
		var reference_bytes := reference.get_data()
		var maximum := 0
		for index in range(bytes.size()):
			maximum = maxi(maximum, absi(int(bytes[index]) - int(reference_bytes[index])))
		_parity_errors.append(maximum)
		reference.save_png(dir.path_join("original_hold_%d_alpha.png" % _step_index))
		if maximum > 1:
			push_error("restored petals differ from the landed layout/colors/sizes: channel error=%d" % maximum)
			return false
	if _step_index == 0:
		_first_hold_image = image
		return true
	var first := _first_hold_image.get_data()
	var changed := 0
	for pixel in range(VIEW_SIZE.x * VIEW_SIZE.y):
		var offset := pixel * 4
		var difference := 0
		for channel in range(4):
			difference = maxi(difference, absi(int(first[offset + channel]) - int(bytes[offset + channel])))
		if difference > 2:
			changed += 1
	var changed_fraction: float = float(changed) / float(VIEW_SIZE.x * VIEW_SIZE.y)
	var report := FileAccess.open(dir.path_join("motion_validation.json"), FileAccess.WRITE)
	if report == null:
		return false
	report.store_string(JSON.stringify({
		"hold_times": [2.8, 5.2], "changed_pixel_fraction": changed_fraction,
		"required_changed_fraction": 0.01, "original_reference": _reference_path,
		"original_reference_max_channel_errors": _parity_errors,
		"source_renderer_blob": "49661da84d74d54ef90eb87f5b3299b1eb735e89",
	}, "\t") + "\n")
	report.close()
	print("azalea_hold_motion: changed_pixel_fraction=%.6f" % changed_fraction)
	if not _parity_errors.is_empty():
		print("azalea_original_parity: captures=2 max_channel_error=%d" % _parity_errors.max())
	if changed_fraction < 0.01:
		push_error("flowers are frozen while reward presentation is active")
		return false
	return true
