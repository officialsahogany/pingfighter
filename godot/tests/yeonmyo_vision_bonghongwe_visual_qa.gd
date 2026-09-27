extends SceneTree

const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const SmasherSkillOrbSlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const YeonmyoVisionChosikRenderer := preload("res://scripts/characters/yeonmyo_vision_chosik_renderer.gd")
const YeonmyoVisionChosikState := preload("res://scripts/characters/yeonmyo_vision_chosik_state.gd")

const VIEW_SIZE := Vector2i(1100, 750)
const CAPTURE_PATH := "res://.tmp/yeonmyo_vision_bonghongwe_visual_qa.png"
const TRANSFORM_PROBE_OFFSET := Vector2(80.0, 40.0)
const TRANSFORM_PROBE_SCALE := Vector2(1.2, 1.2)
const TRANSFORM_SENTINEL_LOCAL_CENTER := Vector2(500.0, 500.0)
const TRANSFORM_SENTINEL_EXPECTED_PIXEL := Vector2i(680, 640)
const TRANSFORM_SENTINEL_UNTRANSFORMED_PIXEL := Vector2i(500, 500)
const TRANSFORM_SENTINEL_COLOR := Color(1.0, 0.02, 0.82, 1.0)
const FIELD_BG := Color(0.025, 0.018, 0.032)
const PANEL_BG := Color(0.020, 0.026, 0.045)
const WALL_CHEST_POS := Vector2(720.0, 330.0)
const WALL_SMOKE_PROBE := Vector2i(752, 300)
const WALL_LEAK_BAND := Rect2i(Vector2i(763, 250), Vector2i(16, 130))
# Isolated cloud for the GPU edge check: clear of every other sample and of the
# wall cloud, 2 seconds into the vent (radius ~79px).
const RAY_CHEST_POS := Vector2(430.0, 434.0)
const RAY_SMOKE_ELAPSED := 2.0
const RAY_DIRECTIONS := 32
const RAY_EDGE_OFFSET := 3.0
const RAY_VISIBLE_DELTA := 0.02
const RAY_OUTSIDE_MAX_DELTA := 0.008
const GRID_SPACING := 90.0


class VisionProbe:
	extends Node2D
	var effect_renderer: Object = YeonmyoVisionChosikRenderer.new()
	var orb_renderer: Object = SmasherSkillOrbSlotRenderer.new()
	var tooltip_renderer: Object = SmasherSkillOrbTooltipRenderer.new()
	var perk_icon_renderer: Object = RuntimePerkIconRenderer.new()
	var draw_completed := false
	var manual_draw_completed := false

	func _init() -> void:
		# The battle shell draws the playfield with a NEAREST filter; match it so
		# the capture shows what a magnified smoke puff really looks like in play.
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func _open_snapshot(chest_pos: Vector2, smoke_elapsed: float) -> Dictionary:
		# Real state owns the growing radius, alpha and field clip published to
		# the renderer; the QA never hand-writes those values.
		var state: Object = YeonmyoVisionChosikState.new()
		state.phase = "open"
		state.chest_opened = true
		state.chest_pos = chest_pos
		state.landing_elapsed = YeonmyoVisionChosikState.LANDING_SETTLE_SEC
		state.smoke_elapsed = smoke_elapsed
		state.visual_time = smoke_elapsed
		return state.get_snapshot()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.025, 0.018, 0.032), true)
		draw_rect(Rect2(Vector2(760.0, 0.0), Vector2(340.0, 750.0)), Color(0.020, 0.026, 0.045), true)
		draw_line(Vector2(760.0, 0.0), Vector2(760.0, 750.0), Color(0.72, 0.40, 0.84, 0.36), 2.0)
		for y in range(90, 750, 90):
			draw_line(Vector2(0.0, float(y)), Vector2(760.0, float(y)), Color(0.62, 0.34, 0.72, 0.08), 1.0)

		var manual_rect := Rect2(Vector2(22.0, 24.0), Vector2(150.0, 150.0))
		draw_rect(manual_rect.grow(4.0), Color(0.64, 0.32, 0.78, 0.18), true)
		draw_rect(manual_rect, Color(0.04, 0.02, 0.07, 0.96), true)
		manual_draw_completed = perk_icon_renderer.draw_icon(
			self,
			CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_UNLOCK_ID,
			manual_rect.grow(-8.0),
			1.0,
			true
		)

		# Production geometry: boss in its lane (y=25), chest 70px in front of the
		# boss center it targeted, smoke 3.5s into its 7-second vent.
		var boss_rect := Rect2(Vector2(452.0, 25.0), Vector2(100.0, 40.0))
		draw_rect(boss_rect, Color(0.20, 0.12, 0.25), true)
		draw_rect(boss_rect, Color(0.84, 0.62, 0.92), false, 3.0)
		effect_renderer.draw(self, _open_snapshot(Vector2(380.0, 115.0), 3.5), Vector2.ZERO)
		draw_string(ThemeDB.fallback_font, Vector2(236.0, 262.0), "지나가면 열림 · 연기 속에서만 혼란", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(0.93, 0.78, 0.98))
		# Wall-side cloud: must stop at the playfield edge (x=760), never leaking
		# into the pillar / tooltip panel on the right.
		effect_renderer.draw(self, _open_snapshot(WALL_CHEST_POS, 5.0), Vector2.ZERO)
		effect_renderer.draw(self, _open_snapshot(RAY_CHEST_POS, RAY_SMOKE_ELAPSED), Vector2.ZERO)

		# A detached moving shadow plus vertical height/rotation should read as a
		# thrown heavy prop. There is deliberately no player-to-chest tether.
		effect_renderer.draw(self, {
			"phase": "throw",
			"chest_pos": Vector2(250.0, 430.0),
			"throw_ground_pos": Vector2(250.0, 545.0),
			"throw_height": 115.0,
			"throw_rotation": 2.35,
			"throw_scale": 1.09,
		}, Vector2.ZERO)
		draw_rect(Rect2(Vector2(290.0, 650.0), Vector2(150.0, 48.0)), Color(0.18, 0.12, 0.24), true)
		draw_rect(Rect2(Vector2(290.0, 650.0), Vector2(150.0, 48.0)), Color(0.80, 0.58, 0.88), false, 3.0)

		var orb_positions: Array[Vector2] = [Vector2(700.0, 690.0)]
		orb_renderer.draw(self, Vector2(700.0, 690.0), 31.0, orb_positions, 1.2, 1.0, {
			"equipped_skills": [CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID],
			"special_gauge": 260.0,
			"skill_costs": {CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID: 200.0},
			"skill_colors": {CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID: CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_COLOR},
			"skill_icons": {},
			"cooldown_seconds": {CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID: 35.0},
			"skill_cooldown_remaining_ratios": {CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID: 0.0},
			"skill_ready_overrides": {CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID: true},
			"pillar_hud_static_lod": true,
		})
		tooltip_renderer._draw_tooltip(self, {
			"scale_factor": 1.0,
			"view_size": Vector2(VIEW_SIZE),
			"game_offset": Vector2(780.0, 0.0),
			"mouse_pos": Vector2(950.0, 375.0),
			"selected_character_type": "smasher",
			"special_gauge": 260.0,
			"skill_cooldown_remaining_ratios": {CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID: 0.28},
		}, CommonSkillCatalog.get_skill_data(CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID))

		# Pixel regression probe for the production nesting contract. The sentinel
		# is deliberately drawn after the renderer while a parent transform is
		# active. A renderer-side identity reset moves it to (500, 500).
		draw_set_transform(TRANSFORM_PROBE_OFFSET, 0.0, TRANSFORM_PROBE_SCALE)
		effect_renderer.draw(self, {
			"phase": "closed",
			"chest_pos": Vector2(440.0, 470.0),
			"landing_elapsed": 0.34,
			"landing_settle_duration": 0.34,
		}, Vector2.ZERO)
		draw_rect(
			Rect2(TRANSFORM_SENTINEL_LOCAL_CENTER - Vector2(5.0, 5.0), Vector2(10.0, 10.0)),
			TRANSFORM_SENTINEL_COLOR,
			true
		)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_completed = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.tmp"))
	if DisplayServer.get_name().to_lower().contains("headless"):
		print("yeonmyo_vision_bonghongwe_visual_qa: screenshot skipped under headless display server")
		print("yeonmyo_vision_bonghongwe_visual_qa: ok")
		quit(0)
		return
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	root.add_child(viewport)
	var probe := VisionProbe.new()
	viewport.add_child(probe)
	probe.queue_redraw()
	for _frame_index in range(5):
		await process_frame
	await RenderingServer.frame_post_draw
	if not probe.draw_completed or not probe.manual_draw_completed:
		push_error("Yeonmyo Vision production render did not complete")
		quit(1)
		return
	var image: Image = viewport.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Yeonmyo Vision visual QA capture failed")
		quit(1)
		return
	if not _is_transform_sentinel(image.get_pixelv(TRANSFORM_SENTINEL_EXPECTED_PIXEL)):
		push_error("Yeonmyo Vision renderer replaced the parent playfield transform")
		quit(1)
		return
	if _is_transform_sentinel(image.get_pixelv(TRANSFORM_SENTINEL_UNTRANSFORMED_PIXEL)):
		push_error("Yeonmyo Vision transform sentinel leaked into untransformed coordinates")
		quit(1)
		return
	var wall_smoke_delta := _color_delta(image.get_pixelv(WALL_SMOKE_PROBE), FIELD_BG)
	if wall_smoke_delta < 0.04:
		push_error("Yeonmyo Vision wall-side smoke is not visible inside the field (delta=%.3f)" % wall_smoke_delta)
		quit(1)
		return
	var leaked := 0
	for y in range(WALL_LEAK_BAND.position.y, WALL_LEAK_BAND.end.y, 3):
		for x in range(WALL_LEAK_BAND.position.x, WALL_LEAK_BAND.end.x):
			if _color_delta(image.get_pixel(x, y), PANEL_BG) > 0.02:
				leaked += 1
	if leaked > 0:
		push_error("Yeonmyo Vision smoke leaked past the playfield edge (%d pixels)" % leaked)
		quit(1)
		return
	print("yeonmyo_vision_bonghongwe_visual_qa: wall smoke delta=%.3f leaked=%d" % [wall_smoke_delta, leaked])
	if not _verify_gpu_edge_matches_contact(image):
		quit(1)
		return
	if image.save_png(CAPTURE_PATH) != OK:
		push_error("Yeonmyo Vision visual QA capture failed")
		quit(1)
		return
	print("yeonmyo_vision_bonghongwe_visual_qa: ok")
	print(ProjectSettings.globalize_path(CAPTURE_PATH))
	quit(0)


# Real GPU pixels (Vulkan, LINEAR CanvasTexture under a NEAREST canvas): just
# inside the contact circle the smoke must be visible, just outside it the field
# must be untouched, in every direction.
func _verify_gpu_edge_matches_contact(image: Image) -> bool:
	var state: Object = YeonmyoVisionChosikState.new()
	state.phase = "open"
	state.chest_pos = RAY_CHEST_POS
	state.smoke_elapsed = RAY_SMOKE_ELAPSED
	var center: Vector2 = state.get_smoke_center()
	var radius: float = state.get_smoke_radius()
	var hidden := 0
	var spilled := 0
	var checked := 0
	for index in range(RAY_DIRECTIONS):
		var direction := Vector2.from_angle(TAU * float(index) / float(RAY_DIRECTIONS))
		var inside := center + direction * (radius - RAY_EDGE_OFFSET)
		var outside := center + direction * (radius + RAY_EDGE_OFFSET)
		if _near_grid_line(inside.y) or _near_grid_line(outside.y):
			continue
		checked += 1
		if _color_delta(image.get_pixel(roundi(inside.x), roundi(inside.y)), FIELD_BG) < RAY_VISIBLE_DELTA:
			hidden += 1
		if _color_delta(image.get_pixel(roundi(outside.x), roundi(outside.y)), FIELD_BG) > RAY_OUTSIDE_MAX_DELTA:
			spilled += 1
	print("yeonmyo_vision_bonghongwe_visual_qa: gpu edge r=%.1f checked=%d hidden=%d spilled=%d" % [radius, checked, hidden, spilled])
	if checked < RAY_DIRECTIONS / 2 or hidden > 0 or spilled > 0:
		push_error("Yeonmyo Vision drawn smoke edge does not match the contact circle (checked=%d hidden=%d spilled=%d)" % [checked, hidden, spilled])
		return false
	return true


func _near_grid_line(y: float) -> bool:
	var phase := fposmod(y, GRID_SPACING)
	return phase < 3.0 or phase > GRID_SPACING - 3.0


func _color_delta(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


func _is_transform_sentinel(color: Color) -> bool:
	return color.r > 0.85 and color.g < 0.20 and color.b > 0.65 and color.a > 0.90
