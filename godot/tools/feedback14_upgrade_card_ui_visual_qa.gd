extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)
const TowerRewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)
const TowerTaijiElderPresentationState := preload(
	"res://scripts/tower_ascent/tower_taiji_elder_presentation_state.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback14_upgrade_card_ui"
const THREE_LEVEL_PERK_ID := "dash_acceleration"
const REAL_ICON_IDS: Array[String] = [
	"common_swiftness",
	"megingjord",
	"common_bulk_up",
	THREE_LEVEL_PERK_ID,
]
const STATIC_FPS := 48
const HIGH_REFRESH_FPS := 144


class NodeCardCaptureCanvas:
	extends Node2D

	var renderer: Object = null
	var icon_renderer: Object = null
	var jobs: Array[Dictionary] = []
	var receipts: Array[Dictionary] = []
	var title := ""

	func _draw() -> void:
		draw_rect(
			Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)),
			Color(8.0 / 255.0, 18.0 / 255.0, 27.0 / 255.0),
			true
		)
		draw_rect(
			Rect2(44.0, 44.0, VIEW_SIZE.x - 88.0, VIEW_SIZE.y - 88.0),
			Color(91.0 / 255.0, 126.0 / 255.0, 119.0 / 255.0, 0.28),
			false,
			2.0
		)
		draw_string(
			ThemeDB.fallback_font,
			Vector2(70.0, 92.0),
			title,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			28,
			Color(0.92, 0.84, 0.61)
		)
		receipts.clear()
		if renderer == null or icon_renderer == null:
			return
		for index in range(jobs.size()):
			var job := jobs[index]
			var receipt_value: Variant = renderer.call(
				"draw_tower_node_card",
				self,
				job.get("action", {}),
				job.get("rect", Rect2()),
				bool(job.get("selected", false)),
				icon_renderer,
				index % 3,
				null,
				job.get("visual_state", {})
			)
			receipts.append(
				(receipt_value as Dictionary).duplicate(true)
				if receipt_value is Dictionary
				else {}
			)


var _fixture: Object = null
var _viewport: SubViewport = null
var _node_canvas: NodeCardCaptureCanvas = null
var _old_max_fps := 0
var _output_dir := ""
var _captures: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_old_max_fps = int(Engine.max_fps)
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("Feedback14 upgrade-card visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("Feedback14 upgrade-card visual QA requires Vulkan")
		return
	if RenderingServer.get_current_rendering_method() != "mobile":
		_fail("Feedback14 upgrade-card visual QA requires the mobile renderer")
		return
	LanguageSettings.set_test_locale_override("ko")
	_output_dir = ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		_fail("Feedback14 capture directory could not be created")
		return
	_viewport = SubViewport.new()
	_viewport.size = VIEW_SIZE
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(_viewport)
	_fixture = UpgradeFixture.new()
	if not _fixture.build(
		_viewport,
		Vector2(VIEW_SIZE),
		true,
		REAL_ICON_IDS
	):
		_fail("production fixture or focused real-icon prewarm failed")
		return
	_fixture.runtime_state.runtime_skill_levels[THREE_LEVEL_PERK_ID] = 2
	_fixture.reward_state.set("_perk_slot_status_dirty", true)
	if not _fixture.open_upgrade_via_production_input(THREE_LEVEL_PERK_ID):
		_fail("production input could not open the three-level upgrade modal")
		return

	Engine.max_fps = STATIC_FPS
	_fixture.route_mouse_motion(Vector2(20.0, 20.0))
	if not await _capture_upgrade(
		"01_default_off_static",
		"compare",
		"",
		"",
		"",
		"",
		"fps_cap"
	):
		_fail("default OFF capture or receipt failed")
		return
	_activate_upgrade_action("checkbox")
	if not await _capture_upgrade(
		"02_show_all_three_static",
		"show_all",
		"checkbox",
		"",
		"",
		"",
		"fps_cap"
	):
		_fail("show-all three-card capture or receipt failed")
		return
	_activate_upgrade_action("checkbox")
	var confirm_center: Vector2 = _fixture.get_action_center("confirm")
	_fixture.route_mouse_motion(confirm_center)
	if not await _capture_upgrade(
		"03_confirm_hover_static",
		"compare",
		"confirm",
		"",
		"",
		"",
		"fps_cap"
	):
		_fail("confirm hover capture failed")
		return
	Engine.max_fps = HIGH_REFRESH_FPS
	_fixture.route_mouse_button(confirm_center, true)
	if not await _capture_upgrade(
		"04_confirm_press_high_refresh",
		"compare",
		"confirm",
		"confirm",
		"",
		"",
		"high_refresh"
	):
		_fail("confirm press high-refresh capture failed")
		return
	_fixture.route_mouse_button(confirm_center, false)
	Engine.max_fps = STATIC_FPS
	_fixture.reward_state.update(0.25)
	if not await _capture_upgrade(
		"05_success_current_ignition_static",
		"transition_current",
		"",
		"",
		"ignition",
		"current",
		"fps_cap"
	):
		_fail("centered current-card ignition capture failed")
		return
	_fixture.reward_state.update(0.70)
	Engine.max_fps = HIGH_REFRESH_FPS
	if not await _capture_upgrade(
		"06_success_current_wreath_high_refresh",
		"transition_current",
		"",
		"",
		"wreath",
		"current",
		"high_refresh"
	):
		_fail("centered current-card wreath capture failed")
		return
	_fixture.reward_state.update(0.70)
	Engine.max_fps = STATIC_FPS
	if not await _capture_upgrade(
		"07_success_upgraded_burst_static",
		"transition_upgraded",
		"",
		"",
		"burst",
		"upgraded",
		"fps_cap"
	):
		_fail("upgraded-card burst capture failed")
		return
	# Run the clock out past the upgraded-card hold.
	var held_value: Variant = _fixture.get_modal().get("upgrade_success", {})
	var held_success: Dictionary = held_value if held_value is Dictionary else {}
	_fixture.reward_state.update(
		float(held_success.get("duration", 0.0)) - float(held_success.get("elapsed", 0.0)) + 0.01
	)
	if not await _capture_upgrade(
		"08_max_rank_centered_end_static",
		"max_rank",
		"",
		"",
		"",
		"",
		"fps_cap"
	):
		_fail("centered maximum-rank end capture failed")
		return
	if not await _capture_taiji_and_fallen_cards():
		_fail("Taiji/Fallen canonical reward-card captures failed")
		return

	var diff_default_show_all := _count_changed_sample_cells(
		_captures.get("01_default_off_static", null),
		_captures.get("02_show_all_three_static", null)
	)
	var diff_ignition_wreath := _count_changed_sample_cells(
		_captures.get("05_success_current_ignition_static", null),
		_captures.get("06_success_current_wreath_high_refresh", null)
	)
	var diff_wreath_burst := _count_changed_sample_cells(
		_captures.get("06_success_current_wreath_high_refresh", null),
		_captures.get("07_success_upgraded_burst_static", null)
	)
	var diff_taiji_fallen := _count_changed_sample_cells(
		_captures.get("09_taiji_canonical_pair_idle_static", null),
		_captures.get("10_fallen_monk_canonical_pair_hover_press_static", null)
	)
	if (
		diff_default_show_all < 100
		or diff_ignition_wreath < 40
		or diff_wreath_burst < 40
		or diff_taiji_fallen < 40
	):
		_fail("captured production states did not produce distinct pixels")
		return
	var route_status: Dictionary = _fixture.get_production_route_status()
	if (
		int(route_status.get("battle_scene_draw_count", 0)) < 8
		or int(route_status.get("battle_scene_input_event_count", 0)) < 8
		or not bool(route_status.get("real_icon_renderer", false))
		or not bool(route_status.get("reward_state_real_icon_renderer", false))
		or route_status.get("real_icon_prewarm_ids", []) != REAL_ICON_IDS
	):
		_fail("production drawer/input/real-icon route was not sealed")
		return

	_cleanup()
	await process_frame
	print("feedback14_upgrade_card_ui_visual_qa: captures=10")
	print("feedback14_upgrade_card_ui_visual_qa: production_drawer=true production_input=true")
	print("feedback14_upgrade_card_ui_visual_qa: upgrade_states=off/show_all/hover/press/ignition/wreath/upgraded/max")
	print("feedback14_upgrade_card_ui_visual_qa: node_cards=taiji_idle/fallen_hover_press canonical=2/2")
	print("feedback14_upgrade_card_ui_visual_qa: focused_real_icon_prewarm=common_swiftness,megingjord,common_bulk_up,dash_acceleration")
	print("feedback14_upgrade_card_ui_visual_qa: static_hud_captures=8 high_refresh_captures=2")
	print(
		"feedback14_upgrade_card_ui_visual_qa: renderer=%s device=%s"
		% [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_video_adapter_name(),
		]
	)
	print(
		"feedback14_upgrade_card_ui_visual_qa: changed_sample_cells=%d/%d/%d/%d"
		% [
			diff_default_show_all,
			diff_ignition_wreath,
			diff_wreath_burst,
			diff_taiji_fallen,
		]
	)
	print("feedback14_upgrade_card_ui_visual_qa: output_dir=%s" % _output_dir)
	print("feedback14_upgrade_card_ui_visual_qa: ok")
	quit(0)


func _capture_upgrade(
	name: String,
	expected_mode: String,
	expected_hover: String,
	expected_press: String,
	expected_cut: String,
	expected_stage: String,
	expected_lod: String
) -> bool:
	var modal: Dictionary = _fixture.get_modal()
	if (
		str(modal.get("hover_action", "")) != expected_hover
		or str(modal.get("pressed_action", "")) != expected_press
	):
		return false
	var success_value: Variant = modal.get("upgrade_success", {})
	var success: Dictionary = success_value if success_value is Dictionary else {}
	if expected_cut.is_empty():
		if bool(success.get("active", false)):
			return false
	else:
		if (
			str(success.get("cut", "")) != expected_cut
			or str(success.get("display_stage", "")) != expected_stage
			or not bool(success.get("cards_hidden", false))
		):
			return false
	_fixture.owner.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	var renderer: Object = _fixture.renderer_proxy.renderer
	var receipt: Dictionary = renderer.get_last_tower_reward_upgrade_draw_receipt()
	var debug_layout: Dictionary = modal.get("layout", {})
	print(
		(
			"feedback14_upgrade_card_ui_state: expected=%s actual=%s cards=%d "
			+ "columns=%d rows=%d receipt=%s"
		)
		% [
			expected_mode,
			str(receipt.get("mode", "")),
			(modal.get("cards", []) as Array).size(),
			int(debug_layout.get("columns", 0)),
			int(debug_layout.get("rows", 0)),
			str(receipt),
		]
	)
	if (
		str(receipt.get("mode", "")) != expected_mode
		or renderer.get_last_tower_reward_upgrade_lod_trace() != "reduced-visible"
		or renderer.get_last_tower_reward_upgrade_lod_reason() != expected_lod
		or int(receipt.get("current_highlight_count", 0)) != 1
	):
		return false
	match expected_mode:
		"compare":
			var layout: Dictionary = modal.get("layout", {})
			var rects: Array = layout.get("card_rects", [])
			if (
				int(receipt.get("normal_card_count", 0)) != 2
				or int(receipt.get("card_shell_count", 0)) != 2
				or not bool(receipt.get("baked_card_band_covered", false))
				or not bool(layout.get("canonical_reward_card_spec", false))
				or not (layout.get("arrow_rect", Rect2()) as Rect2).has_area()
				or not _all_rects_use_canonical_aspect(rects, 2)
			):
				return false
		"show_all":
			var layout: Dictionary = modal.get("layout", {})
			var cards: Array = modal.get("cards", [])
			var rects: Array = layout.get("card_rects", [])
			if (
				cards.size() != 3
				or rects.size() != 3
				or int(layout.get("columns", 0)) != 3
				or int(layout.get("rows", 0)) != 1
				or not _rects_are_one_row(rects)
				or not _all_rects_use_canonical_aspect(rects, 3)
				or int(receipt.get("card_shell_count", 0)) != 3
				or not bool(receipt.get("baked_card_band_covered", false))
			):
				return false
		"transition_current", "transition_upgraded":
			var target_rect: Rect2 = success.get("target_rect", Rect2())
			var success_layout: Dictionary = modal.get("layout", {})
			var band: Rect2 = success_layout.get("card_band_rect", Rect2())
			if (
				not target_rect.has_area()
				or not is_equal_approx(target_rect.get_center().x, band.get_center().x)
				or int(receipt.get("normal_card_count", -1)) != 0
				or int(receipt.get("transition_card_count", 0)) != 1
				or not bool(receipt.get("baked_card_band_covered", false))
			):
				return false
			var fx_status: Dictionary = (
				_fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
			)
			if (
				str(fx_status.get("cut", "")) != expected_cut
				or str(fx_status.get("lod_reason", "")) != expected_lod
				or not bool(fx_status.get("visible", false))
			):
				return false
		"max_rank":
			var layout: Dictionary = modal.get("layout", {})
			var rects: Array = layout.get("card_rects", [])
			var band: Rect2 = layout.get("card_band_rect", Rect2())
			if (
				bool(modal.get("has_next_level", true))
				or rects.size() != 1
				or not is_equal_approx((rects[0] as Rect2).get_center().x, band.get_center().x)
				or not _all_rects_use_canonical_aspect(rects, 1)
				or int(receipt.get("card_shell_count", 0)) != 1
				or not bool(receipt.get("baked_card_band_covered", false))
			):
				return false
	return _save_capture(name, "upgrade=%s lod=%s" % [expected_mode, expected_lod])


func _capture_taiji_and_fallen_cards() -> bool:
	_fixture.owner.visible = false
	_node_canvas = NodeCardCaptureCanvas.new()
	_node_canvas.renderer = _fixture.renderer_proxy.renderer
	_node_canvas.icon_renderer = _fixture.real_icon_renderer
	_viewport.add_child(_node_canvas)
	var source_choice := _build_choice(THREE_LEVEL_PERK_ID, 1, 2)
	var target_choice := _build_choice("megingjord", 0, 1)
	var taiji := TowerTaijiElderPresentationState.new()
	taiji.configure(
		true,
		{"source_card": source_choice, "target_card": target_choice},
		[],
		"exchange?",
		"accepted",
		"declined",
		"elder"
	)
	taiji.advance_dialogue()
	var taiji_model: Dictionary = taiji.build_visual_model([
		{"id": "taiji_elder:accept"},
		{"id": "taiji_elder:decline"},
	], Vector2(VIEW_SIZE))
	var taiji_source_rect: Rect2 = taiji_model.get("source_card_rect", Rect2())
	var taiji_target_rect: Rect2 = taiji_model.get("target_card_rect", Rect2())
	if (
		not bool(taiji_model.get("canonical_reward_card_spec", false))
		or not _is_valid_pair(taiji_source_rect, taiji_target_rect)
	):
		return false
	_node_canvas.title = "Taiji exchange - canonical reward-card pair (idle)"
	_node_canvas.jobs = [
		{
			"action": _node_card_action("taiji_elder:source", source_choice),
			"rect": taiji_source_rect,
			"visual_state": TowerAscentFlowRenderer.build_tower_node_card_visual_state(
				"taiji_elder",
				true,
				[],
				0,
				false,
				Color("d8c77f")
			),
		},
		{
			"action": _node_card_action("taiji_elder:target", target_choice),
			"rect": taiji_target_rect,
			"visual_state": TowerAscentFlowRenderer.build_tower_node_card_visual_state(
				"taiji_elder",
				true,
				[],
				1,
				false,
				Color("d8c77f")
			),
		},
	]
	if not await _capture_node_cards(
		"09_taiji_canonical_pair_idle_static",
		false
	):
		return false

	var fallen_actions: Array[Dictionary] = [
		_node_card_action("fallen_monk:acquire:source", source_choice),
		_node_card_action("fallen_monk:acquire:target", target_choice),
	]
	var fallen := TowerAscentNodeModalState.new()
	fallen.open(
		"feedback14-fallen-card-visual-qa",
		"fallen_monk",
		{"muhon": 30, "gold": 0},
		fallen_actions
	)
	var fallen_model: Dictionary = fallen.build_view_model(Vector2(VIEW_SIZE))
	var fallen_rects: Array = fallen_model.get("action_rects", [])
	if (
		not bool(fallen_model.get("canonical_reward_card_spec", false))
		or fallen_rects.size() < 2
		or not _is_valid_pair(fallen_rects[0] as Rect2, fallen_rects[1] as Rect2)
	):
		return false
	var fallen_target_center: Vector2 = (fallen_rects[1] as Rect2).get_center()
	if (
		not bool(fallen.update_hover_at_position(fallen_target_center, Vector2(VIEW_SIZE)))
		or not bool(fallen.begin_pointer_press(fallen_target_center, Vector2(VIEW_SIZE)))
	):
		return false
	# Let the production hover transition reach its visible target before taking
	# the pressed-state model; this is UI-001 evidence, not a fabricated blend.
	for _frame_index in range(8):
		await process_frame
	fallen_model = fallen.build_view_model(Vector2(VIEW_SIZE))
	var pointer_visuals: Array = fallen_model.get("interaction_visuals", [])
	var has_pointer_visuals := bool(fallen_model.get("has_pointer_visuals", false))
	if (
		int(fallen_model.get("hovered_index", -1)) != 1
		or int(fallen_model.get("pressed_index", -1)) != 1
		or pointer_visuals.size() < 2
		or float((pointer_visuals[1] as Dictionary).get("hover_blend", 0.0)) <= 0.0
		or not bool((pointer_visuals[1] as Dictionary).get("pressed", false))
	):
		return false
	_node_canvas.title = "Fallen Monk - canonical reward-card pair (target hover + press)"
	_node_canvas.jobs = [
		{
			"action": fallen_actions[0],
			"rect": fallen_rects[0],
			"visual_state": TowerAscentFlowRenderer.build_tower_node_card_visual_state(
				"fallen_monk",
				true,
				pointer_visuals,
				0,
				has_pointer_visuals,
				Color("d8c77f")
			),
		},
		{
			"action": fallen_actions[1],
			"rect": fallen_rects[1],
			"selected": true,
			"visual_state": TowerAscentFlowRenderer.build_tower_node_card_visual_state(
				"fallen_monk",
				true,
				pointer_visuals,
				1,
				has_pointer_visuals,
				Color("d8c77f")
			),
		},
	]
	return await _capture_node_cards(
		"10_fallen_monk_canonical_pair_hover_press_static",
		true
	)


func _capture_node_cards(name: String, expect_pointer: bool) -> bool:
	Engine.max_fps = STATIC_FPS
	_node_canvas.queue_redraw()
	for _frame_index in range(4):
		await process_frame
	if _node_canvas.receipts.size() != 2:
		return false
	for index in range(_node_canvas.receipts.size()):
		var receipt := _node_canvas.receipts[index]
		var medallion: Dictionary = receipt.get("medallion_geometry", {})
		var card_rect: Rect2 = _node_canvas.jobs[index].get("rect", Rect2())
		if (
			not bool(receipt.get("canonical_reward_card_spec", false))
			or float(medallion.get("icon_size", 0.0)) < card_rect.size.x * 0.30
		):
			return false
	if expect_pointer:
		var pointer_state: Dictionary = _node_canvas.jobs[1].get("visual_state", {})
		if (
			float(pointer_state.get("hover_blend", 0.0)) <= 0.0
			or not bool(pointer_state.get("pressed", false))
		):
			return false
	return _save_capture(
		name,
		"node_cards=canonical_pair pointer=%s lod=fps_cap" % str(expect_pointer)
	)


func _save_capture(name: String, detail: String) -> bool:
	var image: Image = _viewport.get_texture().get_image()
	var output_path := _output_dir.path_join("%s.png" % name)
	if (
		image == null
		or image.is_empty()
		or image.get_size() != VIEW_SIZE
		or image.save_png(output_path) != OK
	):
		return false
	_captures[name] = image
	print("feedback14_upgrade_card_ui_capture: %s %s" % [output_path, detail])
	return true


func _activate_upgrade_action(action: String) -> void:
	var center: Vector2 = _fixture.get_action_center(action)
	_fixture.route_mouse_motion(center)
	_fixture.route_mouse_button(center, true)
	_fixture.route_mouse_button(center, false)


func _build_choice(perk_id: String, current_level: int, next_level: int) -> Dictionary:
	var choice: Dictionary = _fixture.catalog.get_perk_data(perk_id).duplicate(true)
	choice["id"] = perk_id
	choice["current_level"] = current_level
	choice["next_level"] = next_level
	return choice


func _node_card_action(action_id: String, choice: Dictionary) -> Dictionary:
	return {
		"id": action_id,
		"label": str(choice.get("name", action_id)),
		"enabled": true,
		"cost_text": "",
		"payload": {"choice": choice.duplicate(true)},
	}


func _rects_are_one_row(rects: Array) -> bool:
	if rects.size() != 3:
		return false
	for index in range(rects.size()):
		if not (rects[index] is Rect2):
			return false
		var rect := rects[index] as Rect2
		if not rect.has_area():
			return false
		if index > 0:
			var previous := rects[index - 1] as Rect2
			if (
				not rect.size.is_equal_approx(previous.size)
				or not is_equal_approx(rect.position.y, previous.position.y)
				or rect.position.x <= previous.end.x
			):
				return false
	return true


func _is_valid_pair(left: Rect2, right: Rect2) -> bool:
	return (
		left.has_area()
		and right.has_area()
		and left.size.is_equal_approx(right.size)
		and is_equal_approx(
			left.size.x / left.size.y,
			TowerRewardCardSpec.CANONICAL_ASPECT
		)
		and is_equal_approx(left.position.y, right.position.y)
		and not left.intersects(right)
	)


func _all_rects_use_canonical_aspect(rects: Array, expected_count: int) -> bool:
	if rects.size() != expected_count:
		return false
	for rect_value: Variant in rects:
		if not (rect_value is Rect2):
			return false
		var rect := rect_value as Rect2
		if (
			not rect.has_area()
			or not is_equal_approx(
				rect.size.x / rect.size.y,
				TowerRewardCardSpec.CANONICAL_ASPECT
			)
		):
			return false
	return true


func _count_changed_sample_cells(first_value: Variant, second_value: Variant) -> int:
	if not (first_value is Image) or not (second_value is Image):
		return 0
	var first := first_value as Image
	var second := second_value as Image
	if first.get_size() != VIEW_SIZE or second.get_size() != VIEW_SIZE:
		return 0
	var changed := 0
	for y in range(0, VIEW_SIZE.y, 4):
		for x in range(0, VIEW_SIZE.x, 4):
			var a := first.get_pixel(x, y)
			var b := second.get_pixel(x, y)
			if (
				absf(a.r - b.r)
				+ absf(a.g - b.g)
				+ absf(a.b - b.b)
				+ absf(a.a - b.a)
				> 0.08
			):
				changed += 1
	return changed


func _cleanup() -> void:
	Engine.max_fps = _old_max_fps
	LanguageSettings.set_test_locale_override("")
	if _fixture != null:
		_fixture.dispose()
		_fixture = null
	if _node_canvas != null and is_instance_valid(_node_canvas):
		_node_canvas.queue_free()
		_node_canvas = null
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.queue_free()
		_viewport = null


func _fail(message: String) -> void:
	_cleanup()
	push_error(message)
	quit(1)
