extends SceneTree

const BattleRenderQuality := preload(
	"res://scripts/core/battle_render_quality.gd"
)
const BattleSceneDrawer := preload(
	"res://scripts/core/battle_scene_drawer.gd"
)
const BattleViewLayout := preload(
	"res://scripts/core/battle_view_layout.gd"
)
const TowerFeedback13QuestionNodeQaFixture := preload(
	"res://tests/tower_feedback13_question_node_qa_fixture.gd"
)

const GAME_SIZE := Vector2i(2020, 1246)
const OUTPUT_DIR := "res://.godot/codex_artifacts/feedback13_question_node"

var _failures: Array[String] = []
var _capture_hashes_by_lod: Dictionary = {}
var _production_controller_calls := 0
var _production_drawer_captures := 0


class CaptureRegistry:
	extends RefCounted

	var flow: Object
	var view_layout: Object = BattleViewLayout.new()

	func _init(flow_value: Object) -> void:
		flow = flow_value

	func get_instance(key: String) -> Variant:
		match key:
			"tower_ascent_flow_owner":
				return flow
			"battle_view_layout":
				return view_layout
		return null

	func get_cached_instance(key: String) -> Variant:
		return get_instance(key)


class FlowCaptureCanvas:
	extends Control

	var flow: Object
	var registry: Object
	var drawer: Object = BattleSceneDrawer.new()
	var draw_completed := false
	var current_stage := 4
	var stage_boss_variant := ""
	var stage3_alice_mirror_active := false
	var battle_textures: Dictionary = {}
	var selected_character_type := "smasher"

	func _init(bundle: Dictionary) -> void:
		flow = bundle.get("flow", null)
		registry = CaptureRegistry.new(flow)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_size(Vector2(GAME_SIZE))

	func _draw() -> void:
		draw_rect(
			Rect2(Vector2.ZERO, Vector2(GAME_SIZE)),
			Color("03070c"),
			true
		)
		drawer.draw(self, registry, {
			"width": 760.0,
			"height": 750.0,
			"pillar_width": 80.0,
			"view_size": Vector2(GAME_SIZE),
			"context_owner": self,
		})
		draw_completed = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var fixture := TowerFeedback13QuestionNodeQaFixture.new()
	var setup_token: Dictionary = fixture.begin_contract()
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_absolute) != OK:
		_fail("could not create visual QA output directory")
	for spec_value in TowerFeedback13QuestionNodeQaFixture.CAPTURE_SPECS:
		if spec_value is Dictionary:
			await _capture_spec(fixture, spec_value as Dictionary)
	fixture.end_contract(setup_token)
	if _failures.is_empty():
		print(
			"tower_feedback13_question_node_visual_qa: states=6 static_hud_lod=6 high_refresh_lod=4 production_controller_calls=%d production_drawer=%d question_bitmap_captures=2 taiji_bitmap_scene_captures=6 fallback_captures=2"
			% [_production_controller_calls, _production_drawer_captures]
		)
		print("tower_feedback13_question_node_visual_qa: captures=10")
		print("tower_feedback13_question_node_visual_qa: ok")
		print(ProjectSettings.globalize_path(OUTPUT_DIR))
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _capture_spec(fixture: Object, spec: Dictionary) -> void:
	var state_name := str(spec.get("state", ""))
	var lod_name := str(spec.get("lod", ""))
	var max_fps := int(spec.get("max_fps", 0))
	Engine.max_fps = max_fps
	BattleRenderQuality.reset_cache_for_test()
	var run_id := "feedback13-q3-capture-%s-%s" % [state_name, lod_name]
	var is_question_map := state_name.begins_with("question_map")
	var asset_mode := TowerFeedback13QuestionNodeQaFixture.ASSET_MODE_POSITIVE
	if state_name == "question_map_missing_bitmap":
		asset_mode = TowerFeedback13QuestionNodeQaFixture.ASSET_MODE_QUESTION_MISSING
	elif state_name == "dialogue_missing_bitmap":
		asset_mode = TowerFeedback13QuestionNodeQaFixture.ASSET_MODE_TAIJI_MISSING
	var bundle: Dictionary = (
		fixture.build_question_map_flow(run_id, asset_mode)
		if is_question_map
		else fixture.build_arrived_taiji_flow(run_id, asset_mode)
	)
	if is_question_map:
		if (
			not bool(bundle.get("began", false))
			or not bool(bundle.get("question_target_visible", false))
		):
			_fail("production question map did not expose its target for %s" % lod_name)
			return
	elif not bool(bundle.get("arrived", false)):
		_fail("production question route did not arrive for %s/%s" % [state_name, lod_name])
		return
	var flow: Object = bundle.get("flow", null)
	var owner: Object = bundle.get("owner", null)
	match state_name:
		"question_map", "question_map_missing_bitmap":
			pass
		"dialogue_typing", "dialogue_missing_bitmap":
			flow.update_selective(0.28, owner)
		"dialogue_revealed":
			flow.update_selective(0.10, owner)
			fixture.send_pointer_pair(bundle, Vector2(380.0, 590.0))
		"exchange_decision":
			if not fixture.advance_dialogue_to_decision(bundle):
				_fail("production dialogue did not reach exchange decision for %s" % lod_name)
				return
		_:
			_fail("unknown visual QA state %s" % state_name)
			return
	_production_controller_calls += int(bundle.get(
		"production_controller_call_count",
		0
	))
	var presentation: Dictionary = fixture.presentation(flow)
	var presentation_state := (
		"dialogue_typing" if state_name == "dialogue_missing_bitmap" else state_name
	)
	if not is_question_map and not _state_matches(presentation_state, presentation):
		_fail("prepared presentation does not match %s/%s" % [state_name, lod_name])
		return
	if not is_question_map:
		var background: Dictionary = flow.get_retained_noncombat_node_background_resolution()
		if state_name == "dialogue_missing_bitmap":
			if (
				str(background.get("source", "")) != "procedural"
				or str(background.get("reason", "")) != "procedural_fallback"
				or background.get("texture", null) != null
			):
				_fail("removed Taiji bitmap did not restore the production procedural fallback")
				return
		elif (
			str(background.get("source", "")) != "bitmap"
			or not (background.get("texture", null) is Texture2D)
		):
			_fail("approved Taiji scene bitmap was not production-ready for %s/%s" % [state_name, lod_name])
			return
	var render_context: Dictionary = flow.get_node_modal_render_context()
	var expect_high_refresh := lod_name == "high_refresh_lod"
	if (
		not bool(render_context.get("node_modal_static_hud_lod", false))
		or bool(render_context.get("node_modal_high_refresh_lod", false))
		!= expect_high_refresh
	):
		_fail("forced LOD context mismatch for %s/%s" % [state_name, lod_name])
		return
	var viewport := SubViewport.new()
	viewport.size = GAME_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.transparent_bg = false
	var canvas := FlowCaptureCanvas.new(bundle)
	get_root().add_child(viewport)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	if not canvas.draw_completed:
		_fail("production fullscreen drawer did not complete for %s/%s" % [state_name, lod_name])
		viewport.queue_free()
		await process_frame
		return
	_production_drawer_captures += 1
	_verify_production_draw_route(state_name, bundle)
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		_fail("empty visual QA image for %s/%s" % [state_name, lod_name])
		viewport.queue_free()
		await process_frame
		return
	var pixel_report := _analyze_pixels(image)
	if (
		int(pixel_report.get("sampled_non_dark", 0)) < 9000
		or int(pixel_report.get("sampled_gold", 0)) < 220
		or int(pixel_report.get("sampled_light_text", 0)) < 80
	):
		_fail(
			"rendered RPG dialogue lacks material detail for %s/%s: %s"
			% [state_name, lod_name, str(pixel_report)]
		)
	var image_hash := hash(image.get_data())
	var lod_hashes: Dictionary = _capture_hashes_by_lod.get(lod_name, {})
	var positive_state := ""
	if state_name == "question_map_missing_bitmap":
		positive_state = "question_map"
	elif state_name == "dialogue_missing_bitmap":
		positive_state = "dialogue_typing"
	if (
		not positive_state.is_empty()
		and int(lod_hashes.get(positive_state, image_hash)) == image_hash
	):
		_fail("removed bitmap did not change production pixels for %s" % state_name)
	if lod_hashes.values().has(image_hash):
		_fail("distinct %s states produced duplicate pixels for %s" % [lod_name, state_name])
	lod_hashes[state_name] = image_hash
	_capture_hashes_by_lod[lod_name] = lod_hashes
	var file_name := "%s_%s_2020x1246.png" % [state_name, lod_name]
	var capture_path := "%s/%s" % [OUTPUT_DIR, file_name]
	if image.save_png(capture_path) != OK:
		_fail("could not save %s" % capture_path)
	else:
		print(
			"[Feedback13QuestionVisualCapture] file=%s max_fps=%d static=1 high_refresh=%d non_dark=%d gold=%d light_text=%d"
			% [
				file_name,
				max_fps,
				1 if expect_high_refresh else 0,
				int(pixel_report.get("sampled_non_dark", 0)),
				int(pixel_report.get("sampled_gold", 0)),
				int(pixel_report.get("sampled_light_text", 0)),
			]
		)
	viewport.queue_free()
	await process_frame


func _verify_production_draw_route(state_name: String, bundle: Dictionary) -> void:
	var renderer: Object = bundle.get("renderer", null)
	if renderer == null:
		_fail("production flow renderer missing for %s" % state_name)
		return
	if state_name.begins_with("question_map"):
		var debug: Dictionary = renderer.get_map_icon_cache_debug_state()
		var bitmap_counts: Dictionary = debug.get("bitmap_draw_count_by_kind", {})
		var fallback_counts: Dictionary = debug.get("fallback_draw_count_by_kind", {})
		var target: Dictionary = bundle.get("question_target", {})
		var icon: Dictionary = renderer.build_map_icon_presentation(target)
		if state_name == "question_map_missing_bitmap":
			if (
				int(bitmap_counts.get("question", 0)) != 0
				or int(fallback_counts.get("question", 0)) <= 0
				or icon.get("icon_texture", null) != null
				or str(icon.get("fallback_label", "")) != "?"
			):
				_fail("removed question bitmap did not draw the exact production ? fallback")
		else:
			if (
				int(bitmap_counts.get("question", 0)) <= 0
				or int(fallback_counts.get("question", 0)) != 0
				or not (icon.get("icon_texture", null) is Texture2D)
				or not str(icon.get("fallback_label", "")).is_empty()
			):
				_fail("approved question bitmap was not drawn by the production map pass")
		return
	var background_debug: Dictionary = (
		renderer.get_noncombat_background_draw_debug_state()
	)
	var bitmap_counts: Dictionary = background_debug.get(
		"bitmap_draw_count_by_kind",
		{}
	)
	var procedural_counts: Dictionary = background_debug.get(
		"procedural_draw_count_by_kind",
		{}
	)
	if state_name == "dialogue_missing_bitmap":
		if (
			int(bitmap_counts.get("taiji_elder", 0)) != 0
			or int(procedural_counts.get("taiji_elder", 0)) <= 0
		):
			_fail("removed Taiji bitmap did not draw the production procedural fallback")
	elif (
		int(bitmap_counts.get("taiji_elder", 0)) <= 0
		or int(procedural_counts.get("taiji_elder", 0)) != 0
	):
		_fail("approved Taiji bitmap was not drawn by the production scene pass")


func _state_matches(state_name: String, presentation: Dictionary) -> bool:
	var phase := str(presentation.get("phase", ""))
	var dialogue: Dictionary = presentation.get("rpg_dialogue", {})
	match state_name:
		"dialogue_typing":
			return (
				phase == "dialogue"
				and bool(dialogue.get("typing", false))
				and str(dialogue.get("visible_text", "")).length() > 0
			)
		"dialogue_revealed":
			return (
				phase == "dialogue"
				and not bool(dialogue.get("typing", true))
				and str(dialogue.get("visible_text", ""))
				== str(dialogue.get("full_text", ""))
			)
		"exchange_decision":
			return phase == "decision"
	return false


func _analyze_pixels(image: Image) -> Dictionary:
	var non_dark := 0
	var gold := 0
	var light_text := 0
	for y in range(0, image.get_height(), 4):
		for x in range(0, image.get_width(), 4):
			var color := image.get_pixel(x, y)
			if color.r + color.g + color.b > 0.30:
				non_dark += 1
			if color.r > 0.45 and color.g > 0.32 and color.b < 0.34:
				gold += 1
			if color.r > 0.72 and color.g > 0.70 and color.b > 0.58:
				light_text += 1
	return {
		"sampled_non_dark": non_dark,
		"sampled_gold": gold,
		"sampled_light_text": light_text,
	}


func _fail(message: String) -> void:
	if _failures.size() < 24 and not _failures.has(message):
		_failures.append(message)
