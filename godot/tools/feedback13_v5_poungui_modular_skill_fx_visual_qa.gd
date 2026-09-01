extends SceneTree

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const PounguiFixture := preload(
	"res://tests/support/feedback13_poungui_fx_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback13_v5"
const SPECS := [
	{"name": "01_cotton_throw_static_lod", "skill": "cotton_throw", "max_fps": 48, "lod": "fps_cap"},
	{"name": "02_cotton_bomb_high_refresh", "skill": "cotton_bomb", "max_fps": 144, "lod": "high_refresh"},
	{"name": "03_deadly_hug_static_lod", "skill": "deadly_hug", "max_fps": 48, "lod": "fps_cap"},
	{"name": "04_heart_beam_high_refresh", "skill": "heart_beam", "max_fps": 144, "lod": "high_refresh"},
	# 2026-09-02 절차 조각 재구축: 돌진 뒤 영역 단계와 발사 뒤 비행 단계도 캡처한다.
	{"name": "05_deadly_hug_zone_static_lod", "skill": "deadly_hug", "max_fps": 48, "lod": "fps_cap", "steps": 40},
	{"name": "06_cotton_throw_flight_high_refresh", "skill": "cotton_throw", "max_fps": 144, "lod": "high_refresh", "steps": 30},
]


class CaptureCanvas:
	extends Node2D

	var fixture: Object = null
	var context: Dictionary = {}
	var surface: Dictionary = {}
	var ball_active := true

	func _draw() -> void:
		fixture.draw_production(self, context)
		var game_offset: Vector2 = surface.get("game_offset", Vector2.ZERO)
		var game_size: Vector2 = surface.get("game_size", Vector2(760.0, 750.0))
		draw_rect(Rect2(game_offset, game_size), Color(0.86, 0.62, 0.30, 0.72), false, 3.0)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("feedback13 V5 visual QA requires a real window", 0)
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("feedback13 V5 visual QA requires Vulkan", 0)
		return
	var old_max_fps := int(Engine.max_fps)
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("feedback13 V5 capture directory could not be created", old_max_fps)
		return
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var fixture := PounguiFixture.new()
	fixture.build()
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.fixture = fixture
	canvas.surface = layout.duplicate(true)
	canvas.context = fixture.build_inactive_context(layout)
	viewport.add_child(canvas)
	Engine.max_fps = 48
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var control_image: Image = viewport.get_texture().get_image()
	if control_image == null or control_image.is_empty():
		_fail("feedback13 V5 control capture was empty", old_max_fps)
		return
	for spec_value: Variant in SPECS:
		var spec := spec_value as Dictionary
		var skill_id := str(spec.get("skill", ""))
		canvas.context = fixture.build_skill_context(skill_id, layout, int(spec.get("steps", -1)))
		var judgment_before: Dictionary = fixture.get_judgment_snapshot()
		fixture.set_force_resource_fallback_for_tests(false)
		Engine.max_fps = int(spec.get("max_fps", 48))
		# 프로덕션은 물리 틱마다 redraw한다. 호스트의 트윈·시계가 캡처에 반영되도록 매 프레임 sync한다.
		for _frame_index in range(18):
			canvas.queue_redraw()
			await process_frame
		var status: Dictionary = fixture.get_fx_status()
		var active_skills: Array = status.get("active_skills", [])
		if (
			active_skills != [skill_id]
			or str(status.get("lod_reason", "")) != str(spec.get("lod", ""))
			or str(status.get("render_route", "")) != "approved_modular_host"
			or int(status.get("legacy_skill_layer_invocation_total", -1)) != 0
			or not bool(status.get("inside_tree", false))
			or str(status.get("texture_piece_source", "")) != "procedural_baked_v2"
			or int(status.get("texture_piece_count", 0)) != 11
			or not bool(status.get("playfield_clip_enabled", false))
			or not bool(status.get("screen_clip_enabled", false))
			or fixture.get_judgment_snapshot() != judgment_before
		):
			_fail("feedback13 V5 production seal failed for %s" % skill_id, old_max_fps)
			return
		var image: Image = viewport.get_texture().get_image()
		var output_path := output_dir.path_join("%s.png" % str(spec.get("name", skill_id)))
		var difference := _image_difference(control_image, image)
		print("feedback13_v5_pixel_delta: skill=%s delta=%.6f" % [
			skill_id,
			difference,
		])
		if (
			image == null
			or image.is_empty()
			or image.get_size() != VIEW_SIZE
			or difference < 0.00015
			or image.save_png(output_path) != OK
		):
			_fail("feedback13 V5 capture failed for %s" % skill_id, old_max_fps)
			return
		print("feedback13_v5_capture: %s skill=%s lod=%s" % [
			output_path,
			skill_id,
			spec.get("lod", ""),
		])
		fixture.set_force_legacy_overlap_for_tests(true)
		for _frame_index in range(4):
			canvas.queue_redraw()
			await process_frame
		var overlap_status: Dictionary = fixture.get_fx_status()
		var overlap_invocations: Dictionary = overlap_status.get(
			"legacy_skill_layer_invocations",
			{}
		)
		if (
			str(overlap_status.get("render_route", "")) != "approved_modular_host"
			or int(overlap_status.get("legacy_skill_layer_invocation_total", 0)) != 1
			or int(overlap_invocations.get(skill_id, 0)) != 1
			or not bool(overlap_status.get("active", false))
			or not bool(overlap_status.get("visible", false))
			or not bool(overlap_status.get("modular_route_ready", false))
			or not bool(overlap_status.get("force_legacy_overlap_for_tests", false))
			or fixture.get_judgment_snapshot() != judgment_before
		):
			_fail("feedback14 H1 pre-fix overlap seal failed for %s" % skill_id, old_max_fps)
			return
		var overlap_image: Image = viewport.get_texture().get_image()
		var overlap_path := output_dir.path_join(
			"%s_pre_fix_overlap_reference.png" % str(spec.get("name", skill_id))
		)
		var overlap_control_delta := _image_difference(control_image, overlap_image)
		var route_delta := _image_difference(image, overlap_image)
		print("feedback14_h1_pixel_delta: skill=%s control=%.6f route=%.6f" % [
			skill_id,
			overlap_control_delta,
			route_delta,
		])
		if (
			overlap_image == null
			or overlap_image.is_empty()
			or overlap_image.get_size() != VIEW_SIZE
			or overlap_control_delta < 0.00015
			or route_delta < 0.00005
			or overlap_image.save_png(overlap_path) != OK
		):
			_fail("feedback14 H1 overlap capture failed for %s" % skill_id, old_max_fps)
			return
		print("feedback14_h1_overlap_capture: %s skill=%s" % [
			overlap_path,
			skill_id,
		])
		fixture.set_force_legacy_overlap_for_tests(false)
		canvas.context = fixture.build_inactive_context(layout)
		canvas.queue_redraw()
		await process_frame
	var route_status: Dictionary = fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < SPECS.size()
		or int(route_status.get("scene_context_build_count", 0)) < SPECS.size()
		or int(route_status.get("actor_context_build_count", 0)) < SPECS.size()
		or int(route_status.get("stage_router_actor_lookup_count", 0)) < SPECS.size()
	):
		_fail("feedback13 V5 UI-004 production route counters were not traversed", old_max_fps)
		return
	fixture.reset_renderer()
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	var static_captures := 0
	var high_refresh_captures := 0
	for spec_value: Variant in SPECS:
		if int((spec_value as Dictionary).get("max_fps", 48)) >= 120:
			high_refresh_captures += 2
		else:
			static_captures += 2
	print("feedback13_v5_poungui_modular_skill_fx_visual_qa: captures=%d" % (SPECS.size() * 2))
	print("feedback13_v5_poungui_modular_skill_fx_visual_qa: production_drawer=true production_controller=true")
	print("feedback13_v5_poungui_modular_skill_fx_visual_qa: judgment_mutation=false")
	print("feedback13_v5_poungui_modular_skill_fx_visual_qa: texture_piece_source=procedural_baked_v2")
	print("feedback14_h1_poungui_visual_qa: healthy_legacy_calls=0 pre_fix_overlap_calls=%d" % SPECS.size())
	print("feedback14_h1_poungui_visual_qa: pre_fix_overlap_modular_host_visible=true")
	print("feedback13_v5_poungui_modular_skill_fx_visual_qa: static_hud_captures=%d high_refresh_captures=%d" % [
		static_captures,
		high_refresh_captures,
	])
	print("feedback13_v5_poungui_modular_skill_fx_visual_qa: ok")
	quit(0)


func _image_difference(a: Image, b: Image) -> float:
	var total := 0.0
	var samples := 0
	for y in range(0, VIEW_SIZE.y, 6):
		for x in range(0, VIEW_SIZE.x, 6):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			samples += 3
	return total / maxf(1.0, float(samples))


func _fail(message: String, old_max_fps: int) -> void:
	Engine.max_fps = old_max_fps
	push_error(message)
	quit(1)
