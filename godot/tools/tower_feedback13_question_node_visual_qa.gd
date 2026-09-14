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
const NODE_MODAL_SETTLE_SECONDS := 0.28
# GRT-047: whole-frame floors are measured from the corrected 2020x1246 Vulkan
# output and paired with a removed-bitmap counterproof. UI-006 intentionally
# replaces the brighter procedural dialogue frame with a darker, finer bitmap;
# its chrome is sealed independently by the fixed dialogue ROIs below.
# The sparse ROUTE_AIM canvas is additionally guarded by the icon ROI below,
# so lowering a dialogue-authored global count cannot bless a missing bitmap.
const PIXEL_THRESHOLDS_BY_STATE := {
	"question_map": {
		"sampled_non_dark": 2200,
		"sampled_gold": 300,
		"sampled_light_text": 150,
	},
	"question_map_missing_bitmap": {
		"sampled_non_dark": 2400,
		"sampled_gold": 430,
		"sampled_light_text": 150,
	},
	"dialogue_typing": {
		"sampled_non_dark": 64000,
		"sampled_gold": 820,
		"sampled_light_text": 1100,
	},
	"dialogue_missing_bitmap": {
		"sampled_non_dark": 63000,
		"sampled_gold": 780,
		"sampled_light_text": 2200,
	},
	"dialogue_revealed": {
		"sampled_non_dark": 64000,
		"sampled_gold": 820,
		"sampled_light_text": 1250,
	},
	"exchange_decision": {
		"sampled_non_dark": 77000,
		"sampled_gold": 800,
		"sampled_light_text": 25000,
	},
}
const BITMAP_REMOVAL_SAMPLE_DELTA_BY_STATE := {
	"question_map_missing_bitmap": 280,
	"dialogue_missing_bitmap": 15000,
}
const QUESTION_TARGET_ROI_SCALE := 0.8
const QUESTION_TARGET_REMOVAL_STRONG_DELTA_MIN := 1300
const DIALOGUE_NAMEPLATE_CHROME_ROI := Rect2i(256, 805, 499, 85)
const DIALOGUE_PANEL_TOP_CHROME_ROI := Rect2i(620, 890, 756, 20)
const DIALOGUE_ADVANCE_MARKER_ROI := Rect2i(1839, 1077, 27, 35)
const DIALOGUE_NAMEPLATE_GOLD_MIN := 800
# C01 rail ROI is 756px wide (v1: 1090px); Vulkan measures 2095 gold pixels.
const DIALOGUE_PANEL_TOP_GOLD_MIN := 1800
const DIALOGUE_TYPING_MARKER_GOLD_MAX := 8
# The approved 24px inset marker measures 85 gold pixels; typing measures 4.
const DIALOGUE_REVEALED_MARKER_GOLD_MIN := 60

var _failures: Array[String] = []
var _capture_hashes_by_lod: Dictionary = {}
var _capture_images_by_lod: Dictionary = {}
var _production_controller_calls := 0
var _production_drawer_captures := 0


class CaptureRegistry:
	extends RefCounted

	# This is a focused ROUTE_AIM/fullscreen-modal surface, not a claim that the
	# live Stage 4 pillar/background/player/selector composition is present.
	# ROUTE_AIM intentionally has no fullscreen map-scroll art; live MainScene
	# evidence is owned by the companion Feedback13 question-node live QA.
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
	var dialogue_only := "--dialogue-only" in OS.get_cmdline_user_args()
	var fixture := TowerFeedback13QuestionNodeQaFixture.new()
	var setup_token: Dictionary = fixture.begin_contract()
	var output_absolute := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_absolute) != OK:
		_fail("could not create visual QA output directory")
	for spec_value in TowerFeedback13QuestionNodeQaFixture.CAPTURE_SPECS:
		if spec_value is Dictionary:
			if dialogue_only and not str(spec_value.get("state", "")).begins_with("dialogue_"):
				continue
			await _capture_spec(fixture, spec_value as Dictionary)
	fixture.end_contract(setup_token)
	_capture_images_by_lod.clear()
	if _failures.is_empty():
		if dialogue_only:
			if _production_drawer_captures != 5 or _production_controller_calls <= 0:
				push_error("NPC v2 focused Taiji route did not execute all five captures")
				quit(1)
				return
			print("npc_dialogue_v2_taiji_visual: captures=5 production_drawer=5 typing=2 revealed=2 fallback=1")
			print("tower_feedback13_question_node_visual_qa: ok")
			quit(0)
			return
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
		if str(bundle.get("flow", null).get_phase_name()) != "ROUTE_AIM":
			_fail("question capture left the dedicated production ROUTE_AIM canvas")
			return
	elif not bool(bundle.get("arrived", false)):
		_fail("production question route did not arrive for %s/%s" % [state_name, lod_name])
		return
	var flow: Object = bundle.get("flow", null)
	var owner: Object = bundle.get("owner", null)
	if not is_question_map:
		var arrival_fade_alpha := float(flow.get_fullscreen_fade_alpha())
		if not is_equal_approx(arrival_fade_alpha, 1.0):
			_fail(
				"fresh production node arrival did not begin at opaque fade for %s/%s: %.3f"
				% [state_name, lod_name, arrival_fade_alpha]
			)
			return
		# The live battle physics gate advances this same production owner every
		# frame. Settle through that runtime API before taking a stable-state
		# capture; the old harness captured 0.10/0.25 and 0.00/0.25 progress.
		flow.update_selective(NODE_MODAL_SETTLE_SECONDS, owner)
		if float(flow.get_fullscreen_fade_alpha()) > 0.001:
			_fail("production node-modal fade did not settle for %s/%s" % [state_name, lod_name])
			return
	match state_name:
		"question_map", "question_map_missing_bitmap":
			pass
		"dialogue_typing", "dialogue_missing_bitmap":
			pass
		"dialogue_revealed":
			var calls_before := int(bundle.get("production_controller_call_count", 0))
			var fade_before := float(flow.get_fullscreen_fade_alpha())
			fixture.send_pointer_pair(bundle, Vector2(380.0, 590.0))
			if int(bundle.get("production_controller_call_count", 0)) - calls_before != 2:
				_fail("production pointer pair was not routed exactly once per edge for %s" % lod_name)
				return
			if not is_equal_approx(float(flow.get_fullscreen_fade_alpha()), fade_before):
				_fail("dialogue reveal click restarted the production fullscreen fade for %s" % lod_name)
				return
		"exchange_decision":
			# BattleSceneDrawer -> flow.draw_fullscreen_surface ->
			# TowerAscentFlowRenderer._draw_taiji_elder_presentation owns this
			# decision branch; TowerRpgDialogueRenderer owns dialogue only.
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
	if not is_question_map and float(flow.get_fullscreen_fade_alpha()) > 0.001:
		_fail("stable presentation leaked a fullscreen fade for %s/%s" % [state_name, lod_name])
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
	var chrome_report: Dictionary = {}
	if state_name.begins_with("dialogue_"):
		chrome_report = _analyze_dialogue_chrome_pixels(image)
		_verify_dialogue_chrome_pixels(state_name, lod_name, chrome_report)
	var target_report: Dictionary = {}
	if is_question_map:
		target_report = _analyze_question_target_pixels(
			image,
			bundle.get("question_target", {})
		)
		_verify_question_target_pixels(state_name, lod_name, target_report)
	var thresholds: Dictionary = PIXEL_THRESHOLDS_BY_STATE.get(state_name, {})
	if not _pixels_meet_thresholds(pixel_report, thresholds):
		_fail(
			"rendered state missed its measured pixel gate for %s/%s: actual=%s thresholds=%s"
			% [state_name, lod_name, str(pixel_report), str(thresholds)]
		)
	var image_hash := hash(image.get_data())
	var lod_hashes: Dictionary = _capture_hashes_by_lod.get(lod_name, {})
	var lod_images: Dictionary = _capture_images_by_lod.get(lod_name, {})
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
	var changed_from_positive := -1
	var target_changed_from_positive := -1
	if not positive_state.is_empty() and lod_images.get(positive_state, null) is Image:
		changed_from_positive = _count_sampled_changed_pixels(
			lod_images.get(positive_state, null) as Image,
			image
		)
		var changed_min := int(BITMAP_REMOVAL_SAMPLE_DELTA_BY_STATE.get(state_name, 1))
		if changed_from_positive < changed_min:
			_fail(
				"removed bitmap pixel delta was too weak for %s: %d < %d"
				% [state_name, changed_from_positive, changed_min]
			)
		if state_name == "question_map_missing_bitmap":
			target_changed_from_positive = _count_question_target_changed_pixels(
				lod_images.get(positive_state, null) as Image,
				image,
				bundle.get("question_target", {})
			)
			if target_changed_from_positive < QUESTION_TARGET_REMOVAL_STRONG_DELTA_MIN:
				_fail(
					"removed question bitmap did not strongly change its production icon ROI: %d < %d"
					% [
						target_changed_from_positive,
						QUESTION_TARGET_REMOVAL_STRONG_DELTA_MIN,
					]
				)
	if lod_hashes.values().has(image_hash):
		_fail("distinct %s states produced duplicate pixels for %s" % [lod_name, state_name])
	lod_hashes[state_name] = image_hash
	_capture_hashes_by_lod[lod_name] = lod_hashes
	lod_images[state_name] = image
	_capture_images_by_lod[lod_name] = lod_images
	var file_name := "%s_%s_2020x1246.png" % [state_name, lod_name]
	var capture_path := "%s/%s" % [OUTPUT_DIR, file_name]
	if image.save_png(capture_path) != OK:
		_fail("could not save %s" % capture_path)
	else:
		print(
			"[Feedback13QuestionVisualCapture] file=%s max_fps=%d static=1 high_refresh=%d non_dark=%d gold=%d light_text=%d target_gold=%d target_light=%d target_ink=%d target_flat=%d chrome_panel_gold=%d chrome_nameplate_gold=%d chrome_marker_gold=%d changed_from_positive=%d target_changed_from_positive=%d"
			% [
				file_name,
				max_fps,
				1 if expect_high_refresh else 0,
				int(pixel_report.get("sampled_non_dark", 0)),
				int(pixel_report.get("sampled_gold", 0)),
				int(pixel_report.get("sampled_light_text", 0)),
				int(target_report.get("strong_gold", -1)),
				int(target_report.get("light", -1)),
				int(target_report.get("ink", -1)),
				int(target_report.get("flat_paper", -1)),
				int(chrome_report.get("panel_top_gold", -1)),
				int(chrome_report.get("nameplate_gold", -1)),
				int(chrome_report.get("marker_gold", -1)),
				changed_from_positive,
				target_changed_from_positive,
			]
		)
	var capture_registry: Object = canvas.registry
	if capture_registry != null:
		capture_registry.set("flow", null)
		capture_registry.set("view_layout", null)
	canvas.flow = null
	canvas.registry = null
	canvas.drawer = null
	viewport.queue_free()
	var cycle_registry: Object = bundle.get("registry", null)
	if cycle_registry != null:
		var instances_value: Variant = cycle_registry.get("instances")
		if instances_value is Dictionary:
			(instances_value as Dictionary).clear()
	bundle.clear()
	flow = null
	owner = null
	await process_frame


func _verify_production_draw_route(state_name: String, bundle: Dictionary) -> void:
	var renderer: Object = bundle.get("renderer", null)
	if renderer == null:
		_fail("production flow renderer missing for %s" % state_name)
		return
	if state_name.begins_with("question_map"):
		var target: Dictionary = bundle.get("question_target", {})
		var icon: Dictionary = renderer.build_map_icon_presentation(target)
		if state_name == "question_map_missing_bitmap":
			var expected_fallback := str(target.get("label", ""))
			if (
				icon.get("icon_texture", null) != null
				or expected_fallback.is_empty()
				or str(icon.get("fallback_label", "")) != expected_fallback
			):
				_fail("removed question bitmap did not restore its localized production fallback")
		else:
			if (
				not (icon.get("icon_texture", null) is Texture2D)
				or not str(icon.get("fallback_label", "")).is_empty()
			):
				_fail("approved question bitmap did not resolve on the production route presentation")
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
	if state_name.begins_with("dialogue_"):
		var receipt: Dictionary = renderer.get_last_rpg_dialogue_draw_receipt()
		var expected_marker_count := 1 if state_name == "dialogue_revealed" else 0
		if (
			str(receipt.get("render_mode", "")) != "bitmap"
			or not bool(receipt.get("bundle_ready", false))
			or int(receipt.get("panel_bitmap_draw_count", 0)) != 3
			or int(receipt.get("nameplate_bitmap_draw_count", 0)) != 1
			or int(receipt.get("advance_marker_bitmap_draw_count", 0))
			!= expected_marker_count
			or int(receipt.get("procedural_chrome_draw_count", 0)) != 0
			or int(receipt.get("procedural_prompt_draw_count", 0)) != 0
		):
			_fail(
				"UI-006 production dialogue receipt mismatch for %s: %s"
				% [state_name, str(receipt)]
			)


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


func _pixels_meet_thresholds(report: Dictionary, thresholds: Dictionary) -> bool:
	for key_value in thresholds.keys():
		var key := str(key_value)
		if int(report.get(key, 0)) < int(thresholds.get(key, 0)):
			return false
	return true


func _analyze_dialogue_chrome_pixels(image: Image) -> Dictionary:
	return {
		"panel_top_gold": _count_gold_pixels(image, DIALOGUE_PANEL_TOP_CHROME_ROI),
		"nameplate_gold": _count_gold_pixels(image, DIALOGUE_NAMEPLATE_CHROME_ROI),
		"marker_gold": _count_gold_pixels(image, DIALOGUE_ADVANCE_MARKER_ROI),
	}


func _verify_dialogue_chrome_pixels(
	state_name: String,
	lod_name: String,
	report: Dictionary
) -> void:
	if int(report.get("panel_top_gold", 0)) < DIALOGUE_PANEL_TOP_GOLD_MIN:
		_fail("UI-006 panel chrome ROI missed for %s/%s: %s" % [state_name, lod_name, str(report)])
	if int(report.get("nameplate_gold", 0)) < DIALOGUE_NAMEPLATE_GOLD_MIN:
		_fail("UI-006 nameplate chrome ROI missed for %s/%s: %s" % [state_name, lod_name, str(report)])
	var marker_gold := int(report.get("marker_gold", 0))
	if state_name == "dialogue_revealed":
		if marker_gold < DIALOGUE_REVEALED_MARKER_GOLD_MIN:
			_fail("UI-006 revealed marker ROI missed for %s: %s" % [lod_name, str(report)])
	elif marker_gold > DIALOGUE_TYPING_MARKER_GOLD_MAX:
		_fail("UI-006 typing frame leaked its marker for %s/%s: %s" % [state_name, lod_name, str(report)])


func _count_gold_pixels(image: Image, rect: Rect2i) -> int:
	var bounds := rect.intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var result := 0
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var color := image.get_pixel(x, y)
			if color.r > 0.45 and color.g > 0.32 and color.b < 0.34:
				result += 1
	return result


func _analyze_question_target_pixels(image: Image, target: Dictionary) -> Dictionary:
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(GAME_SIZE),
		760.0,
		750.0
	)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale := float(layout.get("render_scale", 1.0))
	var target_position_value: Variant = target.get("position", Vector2.ZERO)
	var target_position := (
		target_position_value as Vector2
		if target_position_value is Vector2
		else Vector2.ZERO
	)
	var center := game_offset + target_position * render_scale
	var draw_radius := float(target.get("draw_radius", 30.0))
	var radius := draw_radius * QUESTION_TARGET_ROI_SCALE * render_scale
	var radius_squared := radius * radius
	var min_x := maxi(0, int(floor(center.x - radius)))
	var max_x := mini(image.get_width() - 1, int(ceil(center.x + radius)))
	var min_y := maxi(0, int(floor(center.y - radius)))
	var max_y := mini(image.get_height() - 1, int(ceil(center.y + radius)))
	var total := 0
	var strong_gold := 0
	var light := 0
	var ink := 0
	var flat_paper := 0
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			if Vector2(float(x), float(y)).distance_squared_to(center) > radius_squared:
				continue
			total += 1
			var color := image.get_pixel(x, y)
			if color.r > 0.55 and color.g > 0.38 and color.b < 0.30:
				strong_gold += 1
			if color.r > 0.72 and color.g > 0.70 and color.b > 0.58:
				light += 1
			if color.r + color.g + color.b < 0.55:
				ink += 1
			if color.r > 0.70 and color.g > 0.60 and color.b > 0.42:
				flat_paper += 1
	return {
		"total": total,
		"strong_gold": strong_gold,
		"light": light,
		"ink": ink,
		"flat_paper": flat_paper,
	}


func _verify_question_target_pixels(
	state_name: String,
	lod_name: String,
	report: Dictionary
) -> void:
	if state_name == "question_map_missing_bitmap":
		if (
			int(report.get("strong_gold", 0)) > 2
			or int(report.get("light", 0)) > 8
			or int(report.get("ink", 0)) > 8
			or int(report.get("flat_paper", 0)) < 3400
		):
			_fail(
				"removed question bitmap retained its production icon ROI for %s: %s"
				% [lod_name, str(report)]
			)
		return
	if (
		int(report.get("strong_gold", 0)) < 12
		or int(report.get("light", 0)) < 650
		or int(report.get("ink", 0)) < 400
		or int(report.get("flat_paper", 0)) > 2700
	):
		_fail(
			"approved question bitmap lost its production icon ROI for %s: %s"
			% [lod_name, str(report)]
		)


func _count_sampled_changed_pixels(first: Image, second: Image) -> int:
	if first.get_size() != second.get_size():
		return 0
	var changed := 0
	for y in range(0, first.get_height(), 4):
		for x in range(0, first.get_width(), 4):
			var before := first.get_pixel(x, y)
			var after := second.get_pixel(x, y)
			if (
				absf(before.r - after.r)
				+ absf(before.g - after.g)
				+ absf(before.b - after.b)
				> 0.45
			):
				changed += 1
	return changed


func _count_question_target_changed_pixels(
	first: Image,
	second: Image,
	target: Dictionary
) -> int:
	if first.get_size() != second.get_size():
		return 0
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(GAME_SIZE),
		760.0,
		750.0
	)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var target_position: Vector2 = target.get("position", Vector2.ZERO)
	var render_scale := float(layout.get("render_scale", 1.0))
	var center := game_offset + target_position * render_scale
	var radius := (
		float(target.get("draw_radius", 30.0))
		* QUESTION_TARGET_ROI_SCALE
		* render_scale
	)
	var radius_squared := radius * radius
	var min_x := maxi(0, int(floor(center.x - radius)))
	var max_x := mini(first.get_width() - 1, int(ceil(center.x + radius)))
	var min_y := maxi(0, int(floor(center.y - radius)))
	var max_y := mini(first.get_height() - 1, int(ceil(center.y + radius)))
	var changed := 0
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			if Vector2(float(x), float(y)).distance_squared_to(center) > radius_squared:
				continue
			var before := first.get_pixel(x, y)
			var after := second.get_pixel(x, y)
			if (
				absf(before.r - after.r)
				+ absf(before.g - after.g)
				+ absf(before.b - after.b)
				> 0.45
			):
				changed += 1
	return changed


func _fail(message: String) -> void:
	if _failures.size() < 24 and not _failures.has(message):
		_failures.append(message)
