extends SceneTree

const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)
const UpgradeLayout := preload(
	"res://scripts/tower_ascent/tower_reward_pick_upgrade_layout.gd"
)
const RewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const CHROME_MANIFEST_PATH := (
	"res://assets/ui/runtime_perk/"
	+ "tower_reward_upgrade_chrome_imagegen_v1_manifest.json"
)

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var fixture := UpgradeFixture.new()
	_expect(
		fixture.build(viewport, Vector2(VIEW_SIZE)),
		"production reward-pick fixture must start"
	)
	if fixture.reward_state != null:
		_test_production_hover_press_release(fixture)
		await _test_production_drawer_lod(fixture)
		_test_read_only_and_effective_level_invariants(fixture)
		var route_status: Dictionary = fixture.get_production_route_status()
		_expect(
			int(route_status.get("battle_scene_draw_count", 0)) > 0
			and int(route_status.get("battle_scene_input_event_count", 0)) > 0
			and str(route_status.get("renderer_last_draw_source", ""))
			== "approved_imagegen_v1",
			"UI-004 must traverse production input, BattleSceneDrawer, and approved renderer"
		)
	fixture.dispose()
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print("feedback13_v3_upgrade_chrome_seal: source=approved_imagegen_v1 static_hud=1 high_refresh=1")
		print("feedback13_v3_upgrade_modal_interaction_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _test_production_hover_press_release(fixture: Object) -> void:
	_expect(
		fixture.open_upgrade_via_production_input(),
		"production BattleSceneInputController must open the owned-Mugong modal"
	)
	var modal: Dictionary = fixture.get_modal()
	var cards: Array = modal.get("cards", [])
	_expect(
		int(modal.get("base_level", -1)) == 2
		and int(modal.get("effective_level", -1)) == 2
		and cards.size() == 2,
		"reward upgrade comparison must keep raw rank 2 despite effective bonuses"
	)
	if cards.size() == 2:
		_expect(
			not str((cards[1] as Dictionary).get("previous_description", "")).is_empty(),
			"future card must retain its production delta source"
		)
	_expect(
		str(modal.get("chrome_asset_status", "")) == "approved_imagegen_v1"
		and bool(modal.get("approved_chrome_promoted", false)),
		"approved imagegen chrome must reach the production upgrade model"
	)
	var chrome_status: Dictionary = (
		fixture.renderer_proxy.get_tower_reward_upgrade_chrome_status()
	)
	var source_image := Image.new()
	var chrome_path := str(chrome_status.get("path", ""))
	_expect(
		bool(chrome_status.get("approved_chrome_promoted", false))
		and str(chrome_status.get("source", "")) == "approved_imagegen_v1"
		and str(chrome_status.get("approved_draw_policy", ""))
		== "bitmap_chrome_plus_live_content_only"
		and chrome_path == (
			"res://assets/ui/runtime_perk/"
			+ "tower_reward_upgrade_chrome_imagegen_v1.png"
		)
		and source_image.load(chrome_path) == OK
		and source_image.get_size() == Vector2i(1536, 1024),
		"approved upgrade chrome source must be loaded and retain its 1536x1024 contract"
	)
	_expect(
		str(modal.get("chrome_asset_status", "")) == str(chrome_status.get("source", ""))
		and bool(modal.get("approved_chrome_promoted", false))
		== bool(chrome_status.get("approved_chrome_promoted", false)),
		"TowerRewardPickState must derive chrome readiness from the production renderer"
	)
	_expect(
		_verify_imported_texture_contract(chrome_path),
		"approved upgrade chrome must have a materialized high-quality VRAM import"
	)
	_expect(
		_verify_anchor_manifest(modal),
		"approved chrome must use the source-anchor uniform-fit/content-only contract"
	)
	var back_arrow_center: Vector2 = fixture.get_action_center("back_arrow")
	fixture.route_mouse_motion(back_arrow_center)
	_expect(
		str(fixture.get_modal().get("hover_action", "")) == "back_arrow",
		"production input hover must reach the painted Back arrow"
	)
	fixture.route_mouse_motion(Vector2(20.0, 20.0))
	_expect(
		str(fixture.get_modal().get("hover_action", "x")) == "",
		"production input hover-out must clear the Back-arrow highlight"
	)
	fixture.route_mouse_button(back_arrow_center, true)
	_expect(
		str(fixture.get_modal().get("pressed_action", "")) == "back_arrow",
		"production input press must arm the painted Back arrow"
	)
	fixture.route_mouse_button(Vector2(20.0, 20.0), false)
	_expect(
		not fixture.get_modal().is_empty()
		and str(fixture.get_modal().get("pressed_action", "x")) == "",
		"Back-arrow release outside must cancel without closing the modal"
	)
	var checkbox_center: Vector2 = fixture.get_action_center("checkbox")
	fixture.route_mouse_motion(checkbox_center)
	_expect(
		str(fixture.get_modal().get("hover_action", "")) == "checkbox",
		"production input hover must reach the painted all-level checkbox"
	)
	fixture.route_mouse_motion(Vector2(20.0, 20.0))
	_expect(
		str(fixture.get_modal().get("hover_action", "x")) == "",
		"production input hover-out must clear the checkbox highlight"
	)
	fixture.route_mouse_button(checkbox_center, true)
	_expect(
		str(fixture.get_modal().get("pressed_action", "")) == "checkbox",
		"production input press must arm the painted all-level checkbox"
	)
	fixture.route_mouse_button(Vector2(20.0, 20.0), false)
	_expect(
		not bool(fixture.get_modal().get("show_all_levels", true))
		and str(fixture.get_modal().get("pressed_action", "x")) == "",
		"checkbox release outside must cancel without changing its value"
	)
	fixture.route_mouse_button(checkbox_center, true)
	fixture.route_mouse_button(checkbox_center, false)
	modal = fixture.get_modal()
	_expect(
		bool(modal.get("show_all_levels", false)),
		"checkbox release on the same production hit surface must enable all levels"
	)
	var all_level_cards: Array = modal.get("cards", []) as Array
	var all_level_layout: Dictionary = modal.get("layout", {}) as Dictionary
	var all_level_rects: Array = all_level_layout.get("card_rects", []) as Array
	var current_level_count := 0
	for card_value: Variant in all_level_cards:
		if card_value is Dictionary and bool((card_value as Dictionary).get(
			"is_current_level",
			false
		)):
			current_level_count += 1
	_expect(
		all_level_cards.size() == 5
		and all_level_rects.size() == 5
		and int(all_level_layout.get("columns", 0)) == 3
		and int(all_level_layout.get("rows", 0)) == 2
		and current_level_count == 1
		and bool((all_level_cards[1] as Dictionary).get("is_current_level", false)),
		"show-all must expose every rank in a three-column canonical grid and highlight base rank two"
	)
	if all_level_rects.size() >= 3:
		var level_one_rect := all_level_rects[0] as Rect2
		var level_two_rect := all_level_rects[1] as Rect2
		var level_three_rect := all_level_rects[2] as Rect2
		_expect(
			level_one_rect.position.x < level_two_rect.position.x
			and level_two_rect.position.x < level_three_rect.position.x
			and is_equal_approx(level_one_rect.position.y, level_two_rect.position.y)
			and is_equal_approx(level_two_rect.position.y, level_three_rect.position.y),
			"show-all ranks one through three must read left-to-right on the first row"
		)
	checkbox_center = fixture.get_action_center("checkbox")
	fixture.route_mouse_button(checkbox_center, true)
	fixture.route_mouse_button(checkbox_center, false)
	_expect(
		not bool(fixture.get_modal().get("show_all_levels", true)),
		"second checkbox release must restore the two-card comparison"
	)
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	var reverse := OS.get_environment("FEEDBACK13_V3_REVERSE") == "1"
	var hover_target := Vector2(-40.0, -40.0) if reverse else confirm_center
	fixture.route_mouse_motion(hover_target)
	modal = fixture.get_modal()
	_expect(
		str(modal.get("hover_action", "")) == "confirm",
		"production input hover must reach the painted Upgrade button"
	)
	fixture.route_mouse_motion(Vector2(20.0, 20.0))
	_expect(
		str(fixture.get_modal().get("hover_action", "x")) == "",
		"production input hover-out must clear the Upgrade highlight"
	)
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	_expect(
		str(fixture.get_modal().get("pressed_action", "")) == "confirm",
		"production input press must arm the painted Upgrade button"
	)
	fixture.route_mouse_button(confirm_center, false)
	_expect(
		fixture.flow.upgrade_calls == 1
		and int(fixture.runtime_state.runtime_skill_levels.get("common_swiftness", 0)) == 3,
		"release on the same production hit surface must commit exactly one upgrade"
	)
	# The success presentation swallows clicks (only a key skips it); run its
	# clock out before driving the modal buttons again.
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	var success: Dictionary = success_value if success_value is Dictionary else {}
	_expect(
		bool(success.get("active", false)),
		"the committed upgrade must start its success presentation"
	)
	fixture.reward_state.update(
		float(success.get("duration", 0.0)) - float(success.get("elapsed", 0.0)) + 0.01
	)
	var next_confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_button(next_confirm_center, true)
	fixture.route_mouse_button(Vector2(20.0, 20.0), false)
	_expect(
		fixture.flow.upgrade_calls == 1
		and str(fixture.get_modal().get("pressed_action", "x")) == "",
		"release outside must cancel the armed Upgrade action without a transaction"
	)
	var back_center: Vector2 = fixture.get_action_center("back")
	fixture.route_mouse_motion(back_center)
	_expect(
		str(fixture.get_modal().get("hover_action", "")) == "back",
		"production input hover must reach the painted Back button"
	)
	fixture.route_mouse_button(back_center, true)
	_expect(
		str(fixture.get_modal().get("pressed_action", "")) == "back",
		"production input press must arm the painted Back button"
	)
	fixture.route_mouse_button(back_center, false)
	_expect(
		fixture.get_modal().is_empty(),
		"Back release must close the modal through the production controller"
	)


func _test_production_drawer_lod(fixture: Object) -> void:
	_expect(
		fixture.open_upgrade_via_production_input(),
		"LOD fixture must reopen through the production input controller"
	)
	Engine.max_fps = 48
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	_expect(
		fixture.renderer_proxy.renderer.get_last_tower_reward_upgrade_lod_trace()
		== "reduced-visible",
		"static HUD/FPS-cap LOD must retain a reduced visible upgrade modal"
	)
	_expect(
		fixture.renderer_proxy.renderer.get_last_tower_reward_upgrade_lod_reason()
		== "fps_cap",
		"static HUD/FPS-cap production draw must identify its forced LOD"
	)
	_expect(
		str(fixture.renderer_proxy.get_tower_reward_upgrade_chrome_status().get(
			"last_draw_source",
			""
		)) == "approved_imagegen_v1",
		"static HUD/FPS-cap production draw must retain the approved bitmap chrome"
	)
	Engine.max_fps = 144
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	_expect(
		fixture.renderer_proxy.renderer.get_last_tower_reward_upgrade_lod_trace()
		== "reduced-visible",
		"high-refresh LOD must retain a reduced visible upgrade modal"
	)
	_expect(
		fixture.renderer_proxy.renderer.get_last_tower_reward_upgrade_lod_reason()
		== "high_refresh",
		"high-refresh production draw must identify its forced LOD"
	)
	_expect(
		str(fixture.renderer_proxy.get_tower_reward_upgrade_chrome_status().get(
			"last_draw_source",
			""
		)) == "approved_imagegen_v1",
		"high-refresh production draw must retain the approved bitmap chrome"
	)


func _test_read_only_and_effective_level_invariants(fixture: Object) -> void:
	var back_center: Vector2 = fixture.get_action_center("back")
	fixture.route_mouse_button(back_center, true)
	fixture.route_mouse_button(back_center, false)
	fixture.runtime_state.runtime_skill_levels["common_swiftness"] = 5
	_expect(
		fixture.open_upgrade_via_production_input(),
		"maximum-rank status cell must remain inspectable through production input"
	)
	var modal: Dictionary = fixture.get_modal()
	_expect(
		not bool(modal.get("has_next_level", true))
		and not bool(modal.get("confirm_enabled", true))
		and (modal.get("cards", []) as Array).size() == 1,
		"R7 maximum-rank modal must remain a one-card read-only inspection"
	)
	var read_only_layout_value: Variant = modal.get("layout", {})
	var read_only_layout: Dictionary = (
		read_only_layout_value as Dictionary
		if read_only_layout_value is Dictionary
		else {}
	)
	_expect(
		str(read_only_layout.get("layout_source", "")) == "approved_imagegen_v1",
		"maximum-rank inspection must retain the approved source-space layout"
	)
	var max_rects: Array = read_only_layout.get("card_rects", []) as Array
	var max_band: Rect2 = read_only_layout.get("card_band_rect", Rect2())
	var transition_rect: Rect2 = read_only_layout.get(
		"transition_card_rect",
		Rect2()
	)
	_expect(
		max_rects.size() == 1
		and (max_rects[0] as Rect2).is_equal_approx(transition_rect)
		and is_equal_approx(
			(max_rects[0] as Rect2).get_center().x,
			max_band.get_center().x
		)
		and not (read_only_layout.get("arrow_rect", Rect2()) as Rect2).has_area()
		and bool(read_only_layout.get("cover_baked_card_band", false))
		and bool(read_only_layout.get("draw_card_shells", false)),
		"maximum rank must cover the baked pair and center one live canonical card without an arrow"
	)


func _verify_imported_texture_contract(source_path: String) -> bool:
	var import_config := ConfigFile.new()
	if import_config.load("%s.import" % source_path) != OK:
		return false
	if str(import_config.get_value("remap", "importer", "")) != "texture":
		return false
	if str(import_config.get_value("remap", "type", "")) != "CompressedTexture2D":
		return false
	if str(import_config.get_value("deps", "source_file", "")) != source_path:
		return false
	if int(import_config.get_value("params", "compress/mode", -1)) != 2:
		return false
	if not bool(import_config.get_value("params", "compress/high_quality", false)):
		return false
	if bool(import_config.get_value("params", "mipmaps/generate", true)):
		return false
	if bool(import_config.get_value("params", "process/fix_alpha_border", true)):
		return false
	if int(import_config.get_value("params", "process/size_limit", -1)) != 0:
		return false
	var destinations_value: Variant = import_config.get_value("deps", "dest_files", [])
	if not (destinations_value is Array) or (destinations_value as Array).is_empty():
		return false
	var destinations := destinations_value as Array
	var destination_paths: Array[String] = []
	for destination_value: Variant in destinations:
		var destination := str(destination_value)
		if (
			destination.is_empty()
			or not destination.ends_with(".ctex")
			or not FileAccess.file_exists(destination)
		):
			return false
		destination_paths.append(destination)
	var remap_paths: Array[String] = []
	for key_value: Variant in import_config.get_section_keys("remap"):
		var key := str(key_value)
		if key == "path" or key.begins_with("path."):
			var remap_path := str(import_config.get_value("remap", key, ""))
			if not remap_path.is_empty():
				remap_paths.append(remap_path)
	if remap_paths.is_empty():
		return false
	for remap_path in remap_paths:
		if remap_path not in destination_paths or not FileAccess.file_exists(remap_path):
			return false
	return true


func _verify_anchor_manifest(modal: Dictionary) -> bool:
	if not FileAccess.file_exists(CHROME_MANIFEST_PATH):
		return false
	var manifest_value: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(CHROME_MANIFEST_PATH)
	)
	if not (manifest_value is Dictionary):
		return false
	var manifest := manifest_value as Dictionary
	var anchors_value: Variant = manifest.get("anchors", {})
	if not (anchors_value is Dictionary):
		return false
	var anchors := anchors_value as Dictionary
	var expected_source_rects := {
		"panel": UpgradeLayout.APPROVED_CHROME_PANEL_RECT,
		"back_arrow": UpgradeLayout.APPROVED_CHROME_BACK_ARROW_RECT,
		"left_card": UpgradeLayout.APPROVED_CHROME_LEFT_CARD_RECT,
		"right_card": UpgradeLayout.APPROVED_CHROME_RIGHT_CARD_RECT,
		"left_card_interior": UpgradeLayout.APPROVED_CHROME_LEFT_CARD_INTERIOR,
		"right_card_interior": UpgradeLayout.APPROVED_CHROME_RIGHT_CARD_INTERIOR,
		"upgrade_arrow": UpgradeLayout.APPROVED_CHROME_ARROW_RECT,
		"checkbox": UpgradeLayout.APPROVED_CHROME_CHECKBOX_RECT,
		"back_button": UpgradeLayout.APPROVED_CHROME_BACK_BUTTON_RECT,
		"confirm_button": UpgradeLayout.APPROVED_CHROME_CONFIRM_BUTTON_RECT,
	}
	for anchor_key_value: Variant in expected_source_rects:
		var anchor_key := str(anchor_key_value)
		var expected_rect_value: Variant = expected_source_rects[anchor_key]
		if (
			not (expected_rect_value is Rect2)
			or not _manifest_rect_matches(
				anchors,
				anchor_key,
				expected_rect_value as Rect2
			)
		):
			return false
	var runtime_value: Variant = manifest.get("runtime_contract", {})
	var import_value: Variant = manifest.get("import_policy", {})
	if not (runtime_value is Dictionary and import_value is Dictionary):
		return false
	var runtime := runtime_value as Dictionary
	var import_policy := import_value as Dictionary
	var source_size_value: Variant = manifest.get("source_size", [])
	var draw_policy_value: Variant = manifest.get("approved_path_draw_policy", {})
	if not (draw_policy_value is Dictionary):
		return false
	var draw_policy := draw_policy_value as Dictionary
	if (
		str(manifest.get("placement", "")) != "uniform_aspect_fit"
		or not (source_size_value is Array)
		or (source_size_value as Array) != [1536.0, 1024.0]
		or str(draw_policy.get("bitmap_chrome", "")) != "single_source"
		or str(draw_policy.get("procedural_shells", ""))
		!= "canonical_live_all_modes"
		or str(draw_policy.get("baked_card_band", ""))
		!= "covered_all_modes"
		or draw_policy.get("live_layers", [])
		!= ["card_shell", "icon", "copy", "upgrade_arrow", "checkmark", "hover", "press"]
		or not str(runtime.get("prewarm_owner", "")).contains(
			"runtime_perk_overlay_renderer.gd"
		)
		or str(runtime.get("blend", "")).is_empty()
		or str(runtime.get("fallback_source", "")).is_empty()
		or int(import_policy.get("compress_mode", -1)) != 2
		or not bool(import_policy.get("compress_high_quality", false))
		or bool(import_policy.get("fix_alpha_border", true))
		or bool(import_policy.get("mipmaps_generate", true))
		or int(import_policy.get("size_limit", -1)) != 0
		or str(import_policy.get("load_route", ""))
		!= "ProjectResourceLoader.load_imported_texture"
	):
		return false
	var layout_value: Variant = modal.get("layout", {})
	if not (layout_value is Dictionary):
		return false
	var layout := layout_value as Dictionary
	if (
		str(layout.get("layout_source", "")) != "approved_imagegen_v1"
		or not bool(layout.get("content_only_chrome", false))
	):
		return false
	var chrome_rect_value: Variant = layout.get("chrome_rect", Rect2())
	if not (chrome_rect_value is Rect2):
		return false
	var chrome_rect := chrome_rect_value as Rect2
	if not chrome_rect.has_area():
		return false
	var source_size: Vector2 = UpgradeLayout.APPROVED_CHROME_SOURCE_SIZE
	var scale_x := chrome_rect.size.x / source_size.x
	var scale_y := chrome_rect.size.y / source_size.y
	if not is_equal_approx(scale_x, scale_y):
		return false
	var scale := scale_x
	var origin := chrome_rect.position
	var generated_layout_rects := {
		"panel": layout.get("panel_rect", Rect2()),
		"back_arrow": layout.get("back_arrow_rect", Rect2()),
		"upgrade_arrow": layout.get("arrow_rect", Rect2()),
		"checkbox": layout.get("checkbox_rect", Rect2()),
		"back_button": layout.get("back_button_rect", Rect2()),
		"confirm_button": layout.get("confirm_button_rect", Rect2()),
	}
	for anchor_key_value: Variant in generated_layout_rects:
		var anchor_key := str(anchor_key_value)
		var generated_rect_value: Variant = generated_layout_rects[anchor_key]
		var source_rect_value: Variant = expected_source_rects[anchor_key]
		if (
			not (generated_rect_value is Rect2)
			or not (source_rect_value is Rect2)
			or not (generated_rect_value as Rect2).is_equal_approx(
				_transform_source_rect(source_rect_value as Rect2, origin, scale)
			)
		):
			return false
	var card_rects_value: Variant = layout.get("card_rects", [])
	if not (card_rects_value is Array) or (card_rects_value as Array).size() != 2:
		return false
	var card_rects := card_rects_value as Array
	if (
		not (card_rects[0] is Rect2)
		or not (card_rects[1] is Rect2)
		or not is_equal_approx(
			(card_rects[0] as Rect2).size.x / (card_rects[0] as Rect2).size.y,
			RewardCardSpec.CANONICAL_ASPECT
		)
		or not (card_rects[0] as Rect2).size.is_equal_approx(
			(card_rects[1] as Rect2).size
		)
		or not bool(layout.get("cover_baked_card_band", false))
		or not bool(layout.get("draw_card_shells", false))
	):
		return false
	var show_all_layout: Dictionary = UpgradeLayout.new().build_layout(
		Vector2(VIEW_SIZE),
		3,
		true,
		true,
		true
	)
	var canonical_rects_value: Variant = show_all_layout.get("card_rects", [])
	if (
		not (canonical_rects_value is Array)
		or (canonical_rects_value as Array).size() != 3
		or int(show_all_layout.get("columns", 0)) != 3
		or int(show_all_layout.get("rows", 0)) != 1
		or not bool(show_all_layout.get("canonical_reward_card_spec", false))
		or not bool(show_all_layout.get("cover_baked_card_band", false))
		or not bool(show_all_layout.get("draw_card_shells", false))
	):
		return false
	var canonical_rects := canonical_rects_value as Array
	for rect_value: Variant in canonical_rects:
		if not (rect_value is Rect2):
			return false
		var rect := rect_value as Rect2
		if not is_equal_approx(
			rect.size.x / rect.size.y,
			RewardCardSpec.CANONICAL_ASPECT
		):
			return false
	var first := canonical_rects[0] as Rect2
	var second := canonical_rects[1] as Rect2
	var third := canonical_rects[2] as Rect2
	return (
		first.position.x < second.position.x
		and second.position.x < third.position.x
		and is_equal_approx(first.position.y, second.position.y)
		and is_equal_approx(second.position.y, third.position.y)
	)


func _manifest_rect_matches(
	anchors: Dictionary,
	anchor_key: String,
	expected: Rect2
) -> bool:
	var values_value: Variant = anchors.get(anchor_key, [])
	if not (values_value is Array) or (values_value as Array).size() != 4:
		return false
	var values := values_value as Array
	var actual := Rect2(
		float(values[0]),
		float(values[1]),
		float(values[2]),
		float(values[3])
	)
	return actual.is_equal_approx(expected)


func _transform_source_rect(source_rect: Rect2, origin: Vector2, scale: float) -> Rect2:
	return Rect2(origin + source_rect.position * scale, source_rect.size * scale)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
