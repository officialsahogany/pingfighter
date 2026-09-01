extends SceneTree

const StatusEffectState := preload("res://scripts/status/status_effect_state.gd")
const StatusEffectOverlayRenderer := preload("res://scripts/status/status_effect_overlay_renderer.gd")
const TeddyBearBossState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")
const Stage3VariantBossRenderer := preload("res://scripts/stages/stage3/stage3_variant_boss_renderer.gd")
const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarStatusOrbRenderer := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const Stage1PillarStatusOrbContextBuilder := preload("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const VIEW_SIZE := Vector2i(2020, 1246)
const GAME_OFFSET := Vector2(630.0, 248.0)
const GAME_SIZE := Vector2(760.0, 750.0)
const ORB_RADIUS := 55.0
const OUTPUT_DIR := "res://.godot/codex_captures/feedback19_cc_status_2020x1246"


class CaptureCanvas:
	extends Node2D
	var status_overlay: Object
	var status_renderer: Object
	var boss_renderer: Object
	var orb_context: Dictionary = {}
	var draw_context: Dictionary = {}
	var orb_center := Vector2.ZERO

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("0b1018"), true)
		draw_rect(Rect2(GAME_OFFSET, GAME_SIZE), Color("16232d"), true)
		draw_rect(Rect2(Vector2(GAME_OFFSET.x + GAME_SIZE.x, 0.0), Vector2(VIEW_SIZE.x - GAME_OFFSET.x - GAME_SIZE.x, VIEW_SIZE.y)), Color("090713"), true)
		draw_set_transform(GAME_OFFSET, 0.0, Vector2.ONE)
		for line_index in range(1, 6):
			var y := float(line_index) * 125.0
			draw_line(Vector2(0.0, y), Vector2(GAME_SIZE.x, y), Color(0.35, 0.47, 0.52, 0.08), 1.0)
		var player_pos := Vector2(302.5, 690.0)
		var player_size := Vector2(155.0, 50.0)
		boss_renderer.draw(self, draw_context, Vector2.ZERO)
		draw_rect(Rect2(player_pos, player_size), Color("315c62"), true)
		status_overlay.draw_player_status_overlays(self, draw_context, player_pos, player_size, Rect2(player_pos, player_size), Vector2.ZERO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		status_renderer.draw_dash_orb(self, orb_center, ORB_RADIUS, 0.75, 1.0, orb_context)


var _viewport: SubViewport
var _canvas: CaptureCanvas
var _status_state: Object
var _builder: Object
var _orb_drawer: Object
var _off_image: Image
var _ko_on_image: Image
var _en_on_image: Image
var _output_dir := OUTPUT_DIR


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback19 CC status visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback19 CC status visual QA requires Vulkan")
		return
	for argument in OS.get_cmdline_user_args():
		if str(argument).begins_with("--output-dir="):
			_output_dir = str(argument).substr("--output-dir=".length())
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output_dir)) != OK:
		_fail("could not create feedback19 CC capture directory")
		return
	_status_state = StatusEffectState.new()
	_builder = Stage1PillarStatusOrbContextBuilder.new()
	_orb_drawer = PillarOrbDrawer.new()
	var status_renderer := PillarStatusOrbRenderer.new()
	status_renderer.prewarm_caches([ORB_RADIUS])
	var layout: Dictionary = Stage1PillarUiLayout.new().build_layout(GAME_OFFSET, GAME_SIZE, {"height": 750.0})
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_canvas = CaptureCanvas.new()
	_canvas.status_overlay = StatusEffectOverlayRenderer.new()
	_canvas.status_renderer = status_renderer
	_canvas.boss_renderer = Stage3VariantBossRenderer.new()
	_canvas.orb_center = layout.get("right_center", Vector2.ZERO)
	_viewport.add_child(_canvas)

	_set_capture_state(false, "ko")
	_off_image = await _capture("01_dash_available_home_boss")
	if _off_image == null:
		return
	_activate_deadly_hug_status()
	if not _status_state.is_player_dash_blocked():
		_fail("production Deadly Hug did not apply the shared dash-block status")
		return
	# Show the new entry within the same production strip ordering used by the
	# existing player status family.
	_status_state.apply_status("player", "stun", 120.0, {}, "qa_stun")
	_status_state.apply_status("player", "confusion", 150.0, {}, "qa_confusion")
	_status_state.apply_status("player", "slow", 180.0, {"multiplier": 0.55}, "qa_slow")
	_set_capture_state(true, "ko")
	_ko_on_image = await _capture("02_deadly_hug_dash_blocked_ko_home_boss")
	if _ko_on_image == null:
		return
	_set_capture_state(true, "en")
	_en_on_image = await _capture("03_deadly_hug_dash_blocked_en_home_boss")
	if _en_on_image == null:
		return

	var entries: Array = _canvas.status_overlay.build_player_status_indicator_entries(_canvas.draw_context)
	var ids: Array = []
	for entry_value: Variant in entries:
		var entry: Dictionary = entry_value
		ids.append(str(entry.get("id", "")))
	if ids != ["stun", "confusion", "slow", "dash_block"]:
		_fail("screen-top production strip did not include the ordered dash-block entry: %s" % [ids])
		return
	var labels: Array = []
	for entry_value: Variant in entries:
		labels.append(str((entry_value as Dictionary).get("label", "")))
	if labels != ["Stun", "Confusion", "Slow", "Glide Disabled"]:
		_fail("English production strip did not use the localization API: %s" % [labels])
		return
	var strip_rect: Rect2 = _canvas.status_overlay.player_status_indicator_strip_renderer.get_strip_rect(entries.size())
	var boss_home_band := Rect2(0.0, 25.0, 760.0, 48.0)
	if strip_rect.intersects(boss_home_band):
		_fail("UI-009 status strip overlaps the occupied boss home band: strip=%s boss=%s" % [strip_rect, boss_home_band])
		return
	var off_luma := _average_circle_luminance(_off_image, _canvas.orb_center, 48.0)
	var on_luma := _average_circle_luminance(_ko_on_image, _canvas.orb_center, 48.0)
	var luma_ratio := on_luma / maxf(0.0001, off_luma)
	if luma_ratio > 0.62:
		_fail("blocked dash orb is not materially darker: off=%.4f on=%.4f ratio=%.3f" % [off_luma, on_luma, luma_ratio])
		return
	print("[Feedback19CCStatusVisualQA] route=TeddyBearBossState.update->StatusEffectState->Stage3VariantBossRenderer/StatusEffectOverlayRenderer/PillarStatusOrbRenderer renderer=vulkan resolution=%dx%d" % [VIEW_SIZE.x, VIEW_SIZE.y])
	print("[Feedback19CCStatusVisualQA] indicator_ids=%s remaining_frames=%.1f" % [ids, float(_canvas.draw_context.get("status_player_dash_block_remaining_frames", 0.0))])
	print("[Feedback19CCStatusVisualQA] locales=ko/en labels_en=%s strip_rect=%s boss_home_band=%s overlap=false" % [labels, strip_rect, boss_home_band])
	print("[Feedback19CCStatusVisualQA] dash_orb_off_luma=%.4f dash_orb_on_luma=%.4f ratio=%.3f static_hud_lod=true" % [off_luma, on_luma, luma_ratio])
	print("[Feedback19CCStatusVisualQA] off=%s" % ProjectSettings.globalize_path(_output_dir.path_join("01_dash_available_home_boss.png")))
	print("[Feedback19CCStatusVisualQA] on_ko=%s" % ProjectSettings.globalize_path(_output_dir.path_join("02_deadly_hug_dash_blocked_ko_home_boss.png")))
	print("[Feedback19CCStatusVisualQA] on_en=%s" % ProjectSettings.globalize_path(_output_dir.path_join("03_deadly_hug_dash_blocked_en_home_boss.png")))
	LanguageSettings.set_test_locale_override("")
	print("feedback19_cc_status_visual_qa: ok")
	quit(0)


func _activate_deadly_hug_status() -> void:
	var teddy := TeddyBearBossState.new()
	var context := {
		"current_stage": 3,
		"stage_boss_variant": "teddy_bear",
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(118.0, 48.0),
		"boss_hitbox_height": 48.0,
		"player_pos": Vector2(302.5, 690.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(380.0, 400.0),
		"ball_vel": Vector2(0.0, -8.0),
		"ball_size": 32.0,
		"ball_active": true,
	}
	var deps := {"status_effect_state": _status_state}
	teddy._activate_deadly_hug(context, deps)
	for _step in range(40):
		teddy.update(0.05, context, deps)
		if _status_state.is_player_dash_blocked():
			return


func _set_capture_state(blocked: bool, locale: String) -> void:
	LanguageSettings.set_test_locale_override(locale)
	var draw_context := {
		"current_stage": 3,
		"stage_boss_variant": "teddy_bear",
		"boss_pos": Vector2(321.0, 25.0),
		"boss_draw_pos": Vector2(321.0, 25.0),
		"boss_paddle_size": Vector2(118.0, 48.0),
		"boss_hitbox_height": 48.0,
	}
	if blocked:
		draw_context.merge(_status_state.get_actor_draw_context(), true)
	_canvas.draw_context = draw_context
	_canvas.orb_context = _builder.build_dash_orb_context({
		"pillar_hud_static_lod": true,
		"player_dash_blocked": blocked and _status_state.is_player_dash_blocked(),
		"dash_snapshot": {
			"tokens": 1,
			"max_tokens": 2,
			"charge_progress": 1.0,
		},
	}, _orb_drawer)


func _capture(label: String) -> Image:
	_canvas.queue_redraw()
	for _frame in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
		_fail("%s did not produce a 2020x1246 framebuffer" % label)
		return null
	var path := _output_dir.path_join("%s.png" % label)
	if image.save_png(path) != OK:
		_fail("could not save %s" % path)
		return null
	var crop := image.get_region(Rect2i(Vector2i(_canvas.orb_center) - Vector2i(90, 90), Vector2i(180, 180)))
	if crop.save_png(_output_dir.path_join("%s_orb_closeup.png" % label)) != OK:
		_fail("could not save %s orb close-up" % label)
		return null
	return image


func _average_circle_luminance(image: Image, center: Vector2, radius: float) -> float:
	var total := 0.0
	var count := 0
	var center_i := Vector2i(center.round())
	var radius_i := int(ceil(radius))
	for y in range(center_i.y - radius_i, center_i.y + radius_i + 1):
		for x in range(center_i.x - radius_i, center_i.x + radius_i + 1):
			if Vector2(float(x - center_i.x), float(y - center_i.y)).length_squared() > radius * radius:
				continue
			var color := image.get_pixel(x, y)
			total += color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722
			count += 1
	return total / maxf(1.0, float(count))


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
