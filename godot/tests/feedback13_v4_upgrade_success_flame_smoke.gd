extends SceneTree

const UpgradeFixture := preload(
	"res://tests/support/feedback13_upgrade_modal_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const UpgradeFlameHost := preload("res://scripts/hud/tower_reward_upgrade_success_fx_host.gd")
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const FLAME_SHADER_PATH := (
	"res://shaders/tower_reward_upgrade_success_flame.gdshader"
)
const EXPECTED_FLAME_BLEND := "card_forge_screen_read"
const EXPECTED_FORGE_SOURCE := "procedural_card_forge_v1"
const BURST_PARTICLE_NODE_NAME := "UpgradeFlameBurstParticles"
const EMBER_PARTICLE_NODE_NAME := "CardForgeEmbers"
const MOTE_PARTICLE_NODE_NAME := "CardForgeMotes"
const BACK_BUFFER_NODE_NAME := "CardForgeBackBuffer"
const FORGE_RECT_NODE_NAME := "CardForgeRect"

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
		_verify_forge_pipeline_contract(
			fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
		)
		await _test_three_cut_production_seal(fixture)
		_test_exact_duration_and_no_retrigger(fixture)
		await _test_skip_through_production_input(fixture)
		_test_card_safe_light_contract(fixture)
		_verify_forge_host_nodes(fixture)
	fixture.dispose()
	_test_forge_timeline_contract()
	await _test_map_preview_hides_without_reset(viewport)
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print("feedback13_v4_card_forge_seal: layers=fuse/blaze/radiance/flash/reveal/aura swap_whiteout=full hold=rank_climb skip=key_only source=procedural_card_forge_v1")
		print("feedback13_v4_upgrade_success_flame_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _test_three_cut_production_seal(fixture: Object) -> void:
	_expect(
		fixture.open_upgrade_via_production_input(),
		"production BattleSceneInputController must open the upgrade modal"
	)
	var before_modal: Dictionary = fixture.get_modal()
	var before_layout: Dictionary = before_modal.get("layout", {}) as Dictionary
	var expected_transition_rect: Rect2 = before_layout.get(
		"transition_card_rect",
		Rect2()
	)
	var comparison_rects: Array = before_layout.get("card_rects", []) as Array
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	var reverse := OS.get_environment("FEEDBACK13_V4_REVERSE") == "1"
	var release_target := Vector2(-40.0, -40.0) if reverse else confirm_center
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(release_target, false)
	var success := _success_model(fixture)
	_expect(
		fixture.flow.upgrade_calls == 1
		and bool(success.get("active", false))
		and is_equal_approx(
			float(success.get("duration", 0.0)),
			TowerRewardPickState.UPGRADE_SUCCESS_DURATION_SEC
		),
		"production release must start exactly one full-length success presentation"
	)
	_expect(
		str(success.get("cut", "")) == "ignition"
		and (success.get("target_rect", Rect2()) as Rect2).has_area()
		and (success.get("target_rect", Rect2()) as Rect2).is_equal_approx(
			expected_transition_rect
		)
		and bool(success.get("cards_hidden", false))
		and str(success.get("display_stage", "")) == "current",
		"cut one must hide the comparison row and ignite around the centered current card"
	)
	var ignition_card: Dictionary = success.get("display_card", {}) as Dictionary
	_expect(
		int(success.get("source_level", 0)) == 2
		and int(success.get("target_level", 0)) == 3
		and int(ignition_card.get("base_level", 0)) == 2
		and int(ignition_card.get("display_level", 0)) == 2
		and str(ignition_card.get("role", "")) == "current"
		and bool(ignition_card.get("is_current_level", false)),
		"ignition must snapshot the pre-commit invested rank even with an item level bonus"
	)
	if comparison_rects.size() == 2:
		_expect(
			not expected_transition_rect.is_equal_approx(comparison_rects[0] as Rect2)
			and not expected_transition_rect.is_equal_approx(comparison_rects[1] as Rect2)
			and is_equal_approx(
				expected_transition_rect.get_center().x,
				(before_layout.get("card_band_rect", Rect2()) as Rect2).get_center().x
			),
			"success presentation must use its centered transition rect instead of either comparison slot"
		)
	_expect(
		str(success.get("texture_piece_source", "")) == EXPECTED_FORGE_SOURCE,
		"state builder must read the renderer-owned card forge source"
	)
	var judgment_before := _judgment_snapshot(fixture)
	Engine.max_fps = 48
	await _draw_and_expect_lod(fixture, "ignition", "fps_cap")
	_expect(
		_judgment_snapshot(fixture) == judgment_before,
		"ignition rendering must not mutate the production upgrade judgment"
	)
	_expect_forge_state(fixture, 0.0, "ignition start")
	fixture.reward_state.update(0.15)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	_expect_forge_state(fixture, 0.15, "fuse climbing the border")
	var fuse_status := _forge_status(fixture)
	var fuse_layers: Dictionary = fuse_status.get("envelopes", {}) as Dictionary
	_expect(
		float(fuse_layers.get("fuse", 0.0)) > 0.4
		and float(fuse_layers.get("fuse", 1.0)) < 0.8
		and float(fuse_layers.get("flash", 1.0)) == 0.0
		and (fuse_status.get("visible_piece_roles", []) as Array).has("fuse"),
		"at 0.15 s the fuse must be climbing the border with no whiteout yet"
	)
	fixture.reward_state.update(0.16)
	var wreath_success := _success_model(fixture)
	_expect(
		str(wreath_success.get("cut", "")) == "wreath"
		and str(wreath_success.get("display_stage", "")) == "current"
		and int((wreath_success.get("display_card", {}) as Dictionary).get(
			"base_level",
			0
		)) == 2,
		"cut two must sustain the wreath around the same centered current-card snapshot"
	)
	Engine.max_fps = 144
	judgment_before = _judgment_snapshot(fixture)
	await _draw_and_expect_lod(fixture, "wreath", "high_refresh")
	_expect(
		_judgment_snapshot(fixture) == judgment_before,
		"wreath rendering must not mutate the production upgrade judgment"
	)
	_expect_forge_state(fixture, 0.31, "blaze starting at 0.31 s")
	# Reduced LOD is the default path for most players: the forge keeps its whole
	# timeline there and only drops the fine flicker octave.
	Engine.max_fps = 48
	fixture.reward_state.update(0.28)
	await _draw_and_expect_lod(fixture, "wreath", "fps_cap")
	_expect_forge_state(fixture, 0.59, "blaze under static LOD")
	fixture.reward_state.update(0.03)
	await _draw_and_expect_lod(fixture, "wreath", "fps_cap")
	_expect_forge_state(fixture, 0.62, "blaze and radiance under static LOD")
	fixture.reward_state.update(0.26)
	var burst_success := _success_model(fixture)
	_expect(
		str(burst_success.get("cut", "")) == "burst"
		and str(burst_success.get("display_stage", "")) == "upgraded"
		and bool(burst_success.get("cards_hidden", false))
		and int((burst_success.get("display_card", {}) as Dictionary).get(
			"base_level",
			0
		)) == 3
		and int((burst_success.get("display_card", {}) as Dictionary).get(
			"display_level",
			0
		)) == 3,
		"cut three must replace the centered current snapshot with the upgraded card by the end"
	)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	_expect(
		str(status.get("cut", "")) == "burst",
		"production drawer must synchronize the burst cut to the modular host"
	)
	var swap_layers: Dictionary = status.get("envelopes", {}) as Dictionary
	_expect(
		float(swap_layers.get("flash", 0.0)) >= 0.99
		and float(swap_layers.get("fuse", 1.0)) == 0.0
		and float(swap_layers.get("blaze", 1.0)) == 0.0
		and (status.get("visible_piece_roles", []) as Array).has("flash"),
		"the tick that swaps in the upgraded card must be fully whited out, with the old card's fire gone"
	)
	_expect_forge_state(fixture, 0.88, "swap tick")
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 3
		and int(route_status.get("battle_scene_input_event_count", 0)) >= 4
		and str(route_status.get("success_fx_source", "")) == EXPECTED_FORGE_SOURCE
		and str(route_status.get("success_fx_parent_name", "")) == str(fixture.owner.name),
		"UI-004 must traverse production input and BattleSceneDrawer into the card forge host"
	)


func _test_exact_duration_and_no_retrigger(fixture: Object) -> void:
	var serial := int(_success_model(fixture).get("serial", -1))
	fixture.reward_state.call("_try_purchase_upgrade")
	_expect(
		fixture.flow.upgrade_calls == 1
		and int(_success_model(fixture).get("serial", -2)) == serial,
		"active success presentation must reject overlapping upgrade transactions"
	)
	var remaining := (
		TowerRewardPickState.UPGRADE_SUCCESS_DURATION_SEC
		- float(_success_model(fixture).get("elapsed", 0.0))
	)
	fixture.reward_state.update(remaining - 0.01)
	_expect(
		bool(_success_model(fixture).get("active", false)),
		"presentation must remain active 0.01 s before its end"
	)
	fixture.reward_state.update(0.02)
	_expect(
		_success_model(fixture).is_empty(),
		"presentation must finish immediately after its end"
	)


func _test_skip_through_production_input(fixture: Object) -> void:
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	_expect(
		fixture.flow.upgrade_calls == 2
		and bool(_success_model(fixture).get("active", false)),
		"a later non-overlapping production upgrade must start a fresh presentation"
	)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	_expect_forge_state(fixture, 0.0, "a fresh presentation restarts the forge from rest")
	var serial := int(_success_model(fixture).get("serial", -1))
	var card_center := (_success_model(fixture).get("target_rect", Rect2()) as Rect2).get_center()
	# Clicks and taps never cut the presentation short (players keep clicking
	# Upgrade); only a deliberate key press skips it.
	for pointer_target: Vector2 in [confirm_center, card_center]:
		fixture.route_mouse_button(pointer_target, true)
		fixture.route_mouse_button(pointer_target, false)
	_route_touch(fixture, card_center, true)
	_route_touch(fixture, card_center, false)
	var clicked := _success_model(fixture)
	_expect(
		bool(clicked.get("active", false))
		and int(clicked.get("serial", -2)) == serial
		and fixture.flow.upgrade_calls == 2,
		"mouse clicks and screen taps must neither skip nor retrigger the presentation"
	)
	await _test_upgraded_card_hold(fixture, card_center, serial)
	fixture.route_key(KEY_SPACE)
	_expect(
		_success_model(fixture).is_empty()
		and fixture.flow.upgrade_calls == 2,
		"BattleSceneInputController key input must skip without retriggering"
	)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	_expect(
		not bool(status.get("active", true))
		and not bool(status.get("visible", true)),
		"production drawer must hide the modular host after skip"
	)


# After the swap the upgraded card holds on screen: its rank line spells out the
# climb, the stat deltas rise in and a gold aura breathes round it. A click
# there still does not cut it short.
func _test_upgraded_card_hold(fixture: Object, card_center: Vector2, serial: int) -> void:
	var hold_elapsed := 1.45
	fixture.reward_state.update(hold_elapsed)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var held := _success_model(fixture)
	var held_card: Dictionary = held.get("display_card", {}) as Dictionary
	var from_level := int(held.get("display_level_from", -1))
	var to_level := int(held.get("display_level_to", -1))
	_expect(
		bool(held.get("active", false))
		and int(held.get("serial", -2)) == serial
		and str(held.get("display_stage", "")) == "upgraded"
		and to_level == from_level + 1
		and to_level == int(held_card.get("display_level", -2)),
		"the hold must show the upgraded card and publish the rank it climbed from and to"
	)
	var choice: Dictionary = held_card.get("choice", {}) as Dictionary
	var receipt: Dictionary = (
		fixture.renderer_proxy.renderer.get_last_tower_reward_upgrade_draw_receipt()
	)
	_expect(
		int(receipt.get("rank_transition_draw_count", 0)) == 1
		and str(receipt.get("rank_transition_from_text", ""))
		== LanguageSettings.format_mugong_rank(choice, from_level)
		and str(receipt.get("rank_transition_to_text", ""))
		== LanguageSettings.format_mugong_rank(choice, to_level)
		and float(receipt.get("rank_transition_alpha", 0.0)) >= 0.99
		and int(receipt.get("delta_emphasis_count", 0)) >= 1,
		"the held card must paint its rank climb in full and raise its stat deltas (got %s)" % str(receipt)
	)
	_expect_forge_state(fixture, hold_elapsed, "upgraded-card hold")
	var status := _forge_status(fixture)
	var layers: Dictionary = status.get("envelopes", {}) as Dictionary
	_expect(
		float(layers.get("aura", 0.0)) >= 0.99
		and float(layers.get("flash", 1.0)) == 0.0
		and bool(status.get("motes_emitting", false))
		and (status.get("visible_piece_roles", []) as Array).has("aura"),
		"the held card must rest in the gold aura with motes rising and no whiteout"
	)
	fixture.route_mouse_button(card_center, true)
	fixture.route_mouse_button(card_center, false)
	_expect(
		bool(_success_model(fixture).get("active", false))
		and fixture.flow.upgrade_calls == 2,
		"a click during the upgraded-card hold must not cut it short"
	)


func _test_card_safe_light_contract(fixture: Object) -> void:
	# The hanji card surface averages 216/255 luminance: additive light saturates
	# there and erases the painted face. The forge replaces the card's own pixels
	# (premultiplied alpha 1 inside the card) and adds light only on the board.
	var shader_source := FileAccess.get_file_as_string(FLAME_SHADER_PATH)
	_expect(
		shader_source.contains("render_mode unshaded, blend_premul_alpha;")
		and shader_source.contains("hint_screen_texture"),
		"the forge must transform the already-drawn card, compositing premultiplied"
	)
	_expect(
		not shader_source.contains("blend_add"),
		"the forge must not regress to additive blending over the card"
	)
	var status: Dictionary = (
		fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	)
	_expect(
		str(status.get("flame_blend", "")) == EXPECTED_FLAME_BLEND,
		"host must publish the card forge blend contract (got '%s')" % str(
			status.get("flame_blend", "")
		)
	)
	var host := _forge_host(fixture)
	if host == null:
		_expect(false, "production host must exist after the three-cut seal")
		return
	for node_name in [EMBER_PARTICLE_NODE_NAME, BURST_PARTICLE_NODE_NAME, MOTE_PARTICLE_NODE_NAME]:
		var particles := host.get_node_or_null(str(node_name)) as GPUParticles2D
		var particle_material: CanvasItemMaterial = null
		if particles != null:
			particle_material = particles.material as CanvasItemMaterial
		if particle_material == null:
			_expect(false, "%s must carry an explicit CanvasItemMaterial" % str(node_name))
			continue
		_expect(
			particle_material.blend_mode == CanvasItemMaterial.BLEND_MODE_MIX,
			"%s must composite over the card like the forge does" % str(node_name)
		)
		# Refutation leg: an additive regression is observable here, so the
		# assertion above is not vacuous.
		var shipped_blend_mode := particle_material.blend_mode
		particle_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_expect(
			particle_material.blend_mode != CanvasItemMaterial.BLEND_MODE_MIX,
			"blend assertion must be able to observe an additive regression"
		)
		particle_material.blend_mode = shipped_blend_mode


func _draw_and_expect_lod(
	fixture: Object,
	expected_cut: String,
	expected_reason: String
) -> void:
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var status: Dictionary = fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()
	_expect(
		bool(status.get("assets_prewarmed", false))
		and bool(status.get("shader_ready", false))
		and bool(status.get("children_built", false)),
		"production host must use its prewarmed forge shader and particle pipeline"
	)
	_expect(
		bool(status.get("inside_tree", false))
		and str(status.get("parent_name", "")) == str(fixture.owner.name),
		"modular host must be attached to the production drawer canvas"
	)
	_expect(
		str(status.get("cut", "")) == expected_cut
		and str(status.get("texture_piece_source", "")) == EXPECTED_FORGE_SOURCE
		and (status.get("visible_piece_roles", []) as Array).has("card_forge"),
		"%s cut must draw the card itself through the forge" % expected_cut
	)
	_expect(
		str(status.get("lod_reason", "")) == expected_reason
		and int(status.get("particle_amount", 0)) == UpgradeFlameHost.REDUCED_PARTICLE_AMOUNT
		and int(status.get("ember_amount", 0)) == UpgradeFlameHost.REDUCED_EMBER_AMOUNT
		and int(status.get("mote_amount", 0)) == UpgradeFlameHost.REDUCED_MOTE_AMOUNT,
		"forced static/high-refresh LOD must keep a reduced visible forge host"
	)
	var forge_material := _forge_material(fixture)
	_expect(
		forge_material != null
		and is_equal_approx(_uniform_float(forge_material, "detail"), 0.5),
		"reduced LOD must only drop the fine flicker octave (detail 0.5)"
	)


func _judgment_snapshot(fixture: Object) -> Dictionary:
	var success := _success_model(fixture)
	var display_card: Dictionary = success.get("display_card", {}) as Dictionary
	return {
		"upgrade_calls": fixture.flow.upgrade_calls,
		"balances": fixture.flow.balances.duplicate(true),
		"runtime_skill_levels": fixture.runtime_state.runtime_skill_levels.duplicate(true),
		"success_serial": int(success.get("serial", -1)),
		"success_elapsed": float(success.get("elapsed", -1.0)),
		"success_target_level": int(success.get("target_level", -1)),
		"success_target_rect": success.get("target_rect", Rect2()),
		"success_cards_hidden": bool(success.get("cards_hidden", false)),
		"success_display_stage": str(success.get("display_stage", "")),
		"success_display_base_level": int(display_card.get("base_level", -1)),
	}


func _verify_forge_pipeline_contract(status: Dictionary) -> void:
	_expect(
		bool(status.get("shader_ready", false))
		and str(status.get("flame_blend", "")) == EXPECTED_FLAME_BLEND
		and str(status.get("texture_piece_source", "")) == EXPECTED_FORGE_SOURCE,
		"the upgrade host must publish the card forge pipeline"
	)
	_expect(
		is_equal_approx(
			UpgradeFlameHost.SWAP_SEC,
			TowerRewardPickState.UPGRADE_SUCCESS_WREATH_END_SEC
		),
		"the forge whiteout must be keyed to the pick state's card swap instant"
	)


# Timeline design contract, sealed on the pure function the host feeds to the shader.
func _test_forge_timeline_contract() -> void:
	var start := UpgradeFlameHost.envelopes_for_elapsed(0.0)
	_expect(
		float(start["fuse"]) == 0.0
		and float(start["blaze"]) == 0.0
		and float(start["flash"]) == 0.0
		and is_equal_approx(float(start["lift_scale"]), 1.0)
		and (start["tremble_px"] as Vector2).is_zero_approx(),
		"the forge must start at rest so the purchase frame shows the card undisturbed"
	)
	var fuse_done := UpgradeFlameHost.envelopes_for_elapsed(
		TowerRewardPickState.UPGRADE_SUCCESS_IGNITION_END_SEC
	)
	_expect(
		float(fuse_done["fuse"]) >= 0.99 and float(fuse_done["blaze"]) < 0.2,
		"the fuse must close round the border by the end of the ignition cut, before the blaze builds"
	)
	var swap := UpgradeFlameHost.SWAP_SEC
	var tick_before := UpgradeFlameHost.envelopes_for_elapsed(swap - 1.0 / 72.0)
	var at_swap := UpgradeFlameHost.envelopes_for_elapsed(swap)
	_expect(
		float(tick_before["flash"]) >= 0.85,
		"the card must already be whiting out one 72 Hz tick before the swap"
	)
	_expect(
		float(at_swap["flash"]) >= 0.999
		and float(at_swap["fuse"]) == 0.0
		and float(at_swap["blaze"]) == 0.0
		and float(at_swap["charge"]) == 0.0,
		"the swap tick must be fully white with the old card's fire gone"
	)
	var last_tick := UpgradeFlameHost.envelopes_for_elapsed(
		TowerRewardPickState.UPGRADE_SUCCESS_DURATION_SEC - 1.0 / 72.0
	)
	_expect(
		float(last_tick["flash"]) == 0.0 and float(last_tick["reveal"]) >= 0.99,
		"the whiteout must clear and the reveal sheen finish before the presentation ends"
	)
	# Upgraded-card hold: on the pick state's clock, at least 1.1 s of the new card
	# after the swap, clean of the burn, with the aura and motes out by the end.
	# User 2026-10-05: the whole presentation runs 2 s.
	_expect(
		is_equal_approx(TowerRewardPickState.UPGRADE_SUCCESS_DURATION_SEC, 2.0),
		"the upgrade success presentation must run 2.0 s end to end"
	)
	_expect(
		is_equal_approx(
			UpgradeFlameHost.PRESENTATION_SEC,
			TowerRewardPickState.UPGRADE_SUCCESS_DURATION_SEC
		)
		and (
			TowerRewardPickState.UPGRADE_SUCCESS_DURATION_SEC
			- TowerRewardPickState.UPGRADE_SUCCESS_WREATH_END_SEC
		) >= 1.1,
		"the upgraded card must hold at least 1.1 s after the swap on the pick state's clock"
	)
	var hold_clean := true
	for hold_time in [1.15, 1.39, 1.64]:
		var hold := UpgradeFlameHost.envelopes_for_elapsed(float(hold_time))
		hold_clean = (
			hold_clean
			and float(hold["flash"]) == 0.0
			and float(hold["fuse"]) == 0.0
			and float(hold["blaze"]) == 0.0
			and float(hold["aura"]) >= 0.5
		)
	_expect(hold_clean, "the hold must show the new card in its aura with the burn and whiteout gone")
	_expect(
		float(last_tick["aura"]) == 0.0 and float(last_tick["mote_ratio"]) == 0.0,
		"the aura and motes must be out before the modal comes back"
	)
	var previous_blaze := -1.0
	var blaze_builds := true
	for sample_index in range(1, 58):
		var sample_time := float(sample_index) / 40.0
		var blaze := float(UpgradeFlameHost.envelopes_for_elapsed(sample_time)["blaze"])
		if sample_time < swap and blaze < previous_blaze - 1.0e-6:
			blaze_builds = false
		previous_blaze = blaze
	_expect(blaze_builds, "the blaze must build without dipping until the swap")


func _forge_status(fixture: Object) -> Dictionary:
	return fixture.renderer_proxy.get_tower_reward_upgrade_success_fx_status()


func _forge_host(fixture: Object) -> Node2D:
	var host_value: Variant = fixture.renderer_proxy.renderer.get(
		"_tower_reward_upgrade_success_fx_host"
	)
	return host_value as Node2D if host_value is Node2D else null


func _forge_material(fixture: Object) -> ShaderMaterial:
	var host := _forge_host(fixture)
	if host == null:
		return null
	var rect := host.get_node_or_null(FORGE_RECT_NODE_NAME) as ColorRect
	return rect.material as ShaderMaterial if rect != null else null


# A uniform the host never set reads back as null; report it as a mismatch
# instead of aborting the leg on a float(null) construction (GRT-040).
func _uniform_float(material: ShaderMaterial, key: String) -> float:
	var value: Variant = material.get_shader_parameter(key)
	return float(value) if value is float or value is int else -9.0


# The host publishes its layer strengths and feeds the same values to the real
# material: both must match the timeline function for the clock it was given.
func _expect_forge_state(fixture: Object, expected_elapsed: float, label: String) -> void:
	var status := _forge_status(fixture)
	var published: Dictionary = status.get("envelopes", {}) as Dictionary
	var expected := UpgradeFlameHost.envelopes_for_elapsed(expected_elapsed)
	var matches := is_equal_approx(float(status.get("elapsed", -1.0)), expected_elapsed)
	for key in ["fuse", "blaze", "radiance", "charge", "flash", "wave", "reveal", "afterglow", "aura", "lift_scale"]:
		matches = matches and absf(float(published.get(key, -9.0)) - float(expected[key])) < 1.0e-3
	_expect(
		matches,
		"%s: host must publish the forge timeline for %.2f s (got %s)" % [
			label,
			expected_elapsed,
			str(published),
		]
	)
	var forge_material := _forge_material(fixture)
	if forge_material == null:
		_expect(false, "%s: the forge rect must carry the forge material" % label)
		return
	var fed := is_equal_approx(
		_uniform_float(forge_material, "time_s"),
		float(status.get("elapsed", -2.0))
	)
	for key in ["fuse", "blaze", "radiance", "charge", "flash", "wave", "reveal", "afterglow", "aura"]:
		fed = fed and is_equal_approx(
			_uniform_float(forge_material, key),
			float(published.get(key, -9.0))
		)
	var card_rect := _success_model(fixture).get("target_rect", Rect2()) as Rect2
	var card_px: Variant = forge_material.get_shader_parameter("card_px")
	fed = (
		fed
		and card_rect.has_area()
		and card_px is Vector4
		and Vector4(
			card_rect.position.x,
			card_rect.position.y,
			card_rect.size.x,
			card_rect.size.y
		).is_equal_approx(card_px as Vector4)
	)
	_expect(fed, "%s: the real forge material must receive the published layers and the card rect" % label)


func _verify_forge_host_nodes(fixture: Object) -> void:
	var host := _forge_host(fixture)
	if host == null:
		_expect(false, "production host must exist after the presentation legs")
		return
	var back_buffer := host.get_node_or_null(BACK_BUFFER_NODE_NAME) as BackBufferCopy
	var forge_rect := host.get_node_or_null(FORGE_RECT_NODE_NAME) as ColorRect
	var embers := host.get_node_or_null(EMBER_PARTICLE_NODE_NAME) as GPUParticles2D
	var burst := host.get_node_or_null(BURST_PARTICLE_NODE_NAME) as GPUParticles2D
	var motes := host.get_node_or_null(MOTE_PARTICLE_NODE_NAME) as GPUParticles2D
	if back_buffer == null or forge_rect == null or embers == null or burst == null or motes == null:
		_expect(false, "host must own the back-buffer copy, the forge rect, the embers, the burst and the hold motes")
		return
	_expect(
		back_buffer.copy_mode == BackBufferCopy.COPY_MODE_VIEWPORT
		and back_buffer.get_index() < forge_rect.get_index()
		and forge_rect.get_index() < embers.get_index()
		and embers.get_index() < burst.get_index()
		and burst.get_index() < motes.get_index(),
		"the viewport copy must precede the forge rect, with the embers drawn over it"
	)
	var forge_material := forge_rect.material as ShaderMaterial
	_expect(
		forge_material != null
		and forge_material.shader != null
		and forge_material.shader.resource_path == FLAME_SHADER_PATH
		and forge_rect.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the forge rect must carry the card forge shader and never eat pointer input"
	)
	for particles: GPUParticles2D in [embers, burst, motes]:
		var process := particles.process_material as ParticleProcessMaterial
		_expect(
			process != null
			and process.emission_shape == ParticleProcessMaterial.EMISSION_SHAPE_DIRECTED_POINTS
			and process.emission_point_count == UpgradeFlameHost.EDGE_POINT_COUNT,
			"%s must leave the burning card edge along its outward normals" % particles.name
		)
	_expect(
		host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		and host.z_index == 100,
		"host must draw above the board without interpolating its placement (GRT-039)"
	)


func _test_map_preview_hides_without_reset(viewport: SubViewport) -> void:
	# M (or the map hint) during the presentation reaches the read-only map preview
	# before the reward pick sees the key, so it neither skips nor commits. The drawer
	# paints the fullscreen map over the board, but the FX host is a detached layer
	# above it: it hides while the preview is up and resumes the same frame after.
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var fixture := UpgradeFixture.new()
	if not fixture.build(viewport, Vector2(VIEW_SIZE)):
		_expect(false, "map-preview fixture must start")
		TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
		return
	_expect(
		fixture.open_upgrade_via_production_input(),
		"map-preview leg must open the upgrade modal through production input"
	)
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	fixture.reward_state.update(0.31)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var host := _forge_host(fixture)
	var before := _forge_status(fixture)
	var upgrade_calls := int(fixture.flow.upgrade_calls)
	var serial := int(_success_model(fixture).get("serial", -1))
	_expect(
		host != null
		and host.visible
		and bool(before.get("active", false))
		and str(before.get("cut", "")) == "wreath"
		and not bool(_success_model(fixture).get("fx_suppressed_by_map_preview", true)),
		"map-preview leg must start from a visible wreath with no preview reported"
	)
	fixture.route_key(KEY_M)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var covered := _forge_status(fixture)
	var covered_model := _success_model(fixture)
	_expect(
		int(fixture.flow.read_only_map_preview_open_calls) == 1
		and bool(covered_model.get("active", false))
		and int(covered_model.get("serial", -2)) == serial
		and int(fixture.flow.upgrade_calls) == upgrade_calls,
		"M during the presentation must open the read-only preview without skipping or committing it"
	)
	_expect(
		bool(covered_model.get("fx_suppressed_by_map_preview", false))
		and host != null
		and not host.visible
		and bool(covered.get("suppressed", false))
		and bool(covered.get("active", false)),
		"the FX host must hide under the map preview without resetting"
	)
	# The preview freezes the success clock (physics lane blocked), so no update here.
	fixture.flow.read_only_map_preview_visible = false
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var resumed := _forge_status(fixture)
	_expect(
		host != null
		and host.visible
		and not bool(resumed.get("suppressed", true))
		and is_equal_approx(float(resumed.get("elapsed", -1.0)), float(before.get("elapsed", -2.0)))
		and int(resumed.get("activation_tween_start_count", -1))
		== int(before.get("activation_tween_start_count", -2))
		and int(resumed.get("burst_restart_count", -1)) == int(before.get("burst_restart_count", -2)),
		"closing the preview must resume the same frame without replaying the activation pop"
	)
	fixture.reward_state.update(0.58)
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame
	var burst := _forge_status(fixture)
	_expect(
		str(burst.get("cut", "")) == "burst"
		and int(burst.get("burst_restart_count", -1))
		== int(before.get("burst_restart_count", -2)) + 1,
		"the burst must still fire exactly once after the preview closes"
	)
	fixture.dispose()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	await process_frame


# Production input route for a screen tap (the fixture only wraps mouse and keys).
func _route_touch(fixture: Object, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = position
	event.pressed = pressed
	fixture.input_controller.handle_unhandled_input(
		event,
		fixture.owner,
		fixture.registry,
		Callable(fixture.registry, "get_instance"),
		{}
	)


func _success_model(fixture: Object) -> Dictionary:
	var modal: Dictionary = fixture.get_modal()
	var success_value: Variant = modal.get("upgrade_success", {})
	return (
		(success_value as Dictionary).duplicate(true)
		if success_value is Dictionary
		else {}
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
