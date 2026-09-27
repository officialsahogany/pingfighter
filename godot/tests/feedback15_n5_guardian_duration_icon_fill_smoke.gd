extends SceneTree

const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const Stage1PillarHudSceneDrawer := preload(
	"res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd"
)
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbSlotRenderer := preload(
	"res://scripts/hud/smasher_skill_orb_slot_renderer.gd"
)
const LingpetRuntimeSmoke := preload("res://tests/lingpet_egg_runtime_smoke.gd")

const SOUL_SUMMON_ART_ID := "soul_summon_art"
const PEER_SKILL_ID := "feedback15_n5_peer"
const POOL_MAX := 60.0
# bb0ec01505: a full rest recharge takes 100 seconds.
const RECOVERY_SECONDS_PER_FIFTEEN_PERCENT := 15.0
const EPSILON := 0.0001

var _failures: Array[String] = []


class FakeSkillConfig:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {
			"max_slots": 1,
			"equipped_skills": [SOUL_SUMMON_ART_ID],
			"skill_costs": {SOUL_SUMMON_ART_ID: 0.0},
			"skill_colors": {SOUL_SUMMON_ART_ID: Color(0.32, 0.86, 0.68)},
			"cooldown_seconds": {SOUL_SUMMON_ART_ID: 0.0},
		}


class FakePillarUiRenderer:
	extends RefCounted

	var draw_calls := 0
	var last_context: Dictionary = {}

	func draw(
		_canvas: CanvasItem,
		_game_offset: Vector2,
		_game_size: Vector2,
		_time_seconds: float,
		context: Dictionary
	) -> void:
		draw_calls += 1
		last_context = context.duplicate(true)


class FakeOrbHudState:
	extends RefCounted

	func get_gauge_spin_angle(_now_msec: int) -> float:
		return 0.0

	func get_dash_token_spin_angle(_now_msec: int) -> float:
		return 0.0


class FakeSocketRenderer:
	extends RefCounted

	var ready_glow_centers: Array[Vector2] = []

	func draw_socket(
		_canvas: CanvasItem,
		_center: Vector2,
		_icon_radius: float,
		_socket_overlap: float,
		_bg_color: Color,
		_border_color: Color
	) -> void:
		pass

	func draw_activation_flash(
		_canvas: CanvasItem,
		_center: Vector2,
		_icon_radius: float,
		_scale_factor: float,
		_progress: float,
		_skill_color: Color
	) -> void:
		pass

	func draw_ready_glow(
		_canvas: CanvasItem,
		center: Vector2,
		_radius: float,
		_time_seconds: float,
		_phase_offset: float,
		_color: Color,
		_static_hud_lod: bool = false
	) -> void:
		ready_glow_centers.append(center)


class FakeCooldownRenderer:
	extends RefCounted

	var calls: Array[Dictionary] = []

	func draw(
		_canvas: CanvasItem,
		center: Vector2,
		_radius: float,
		cooldown_ratio: float,
		_pillar_drawer: Variant,
		static_hud_lod: bool = false
	) -> void:
		calls.append({
			"center": center,
			"ratio": cooldown_ratio,
			"static_lod": static_hud_lod,
		})


class FakeSymbolRenderer:
	extends RefCounted

	func draw(
		_canvas: CanvasItem,
		_center: Vector2,
		_icon_radius: float,
		_skill_name: String,
		_color: Color,
		_is_active: bool
	) -> void:
		pass


class ProbeSlotRenderer:
	extends SmasherSkillOrbSlotRenderer

	var icon_calls: Array[Dictionary] = []

	func _draw_skill_icon_texture(
		_canvas: CanvasItem,
		_icon_texture: Texture2D,
		texture_rect: Rect2,
		modulate: Color,
		duration_fill_ratio: float,
		duration_fill_active: bool = false
	) -> void:
		icon_calls.append({
			"center": texture_rect.get_center(),
			"rect": texture_rect,
			"modulate": modulate,
			"fill_ratio": duration_fill_ratio,
			"fill_active": duration_fill_active,
		})


func _init() -> void:
	_verify_stowed_runtime_recovery_reaches_the_production_hud()
	_verify_slot_one_two_parity_and_bottom_up_geometry()
	_verify_active_fill_has_bright_base_without_ready_glow()
	_verify_source_owner_and_visible_not_live_contract()

	if _failures.is_empty():
		print("feedback15_n5_guardian_duration_icon_fill_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_stowed_runtime_recovery_reaches_the_production_hud() -> void:
	var fixture := _make_expired_runtime_fixture()
	var runtime: Object = fixture.get("runtime", null)
	var owner: Object = fixture.get("owner", null)
	var registry: Object = fixture.get("registry", null)

	_assert_runtime_hud_state(runtime, registry, 0.0, 1.0, false, "0 percent")
	runtime.update(RECOVERY_SECONDS_PER_FIFTEEN_PERCENT, owner, registry)
	_expect(runtime.is_guardian_stowed(), "15 percent recovery must stay stowed while the body is invisible")
	_assert_runtime_hud_state(runtime, registry, 0.15, 0.5, false, "15 percent")
	runtime.update(RECOVERY_SECONDS_PER_FIFTEEN_PERCENT, owner, registry)
	_expect(runtime.is_guardian_stowed(), "30 percent recovery must remain stowed until Ctrl resummons")
	_assert_runtime_hud_state(runtime, registry, 0.30, 0.0, true, "30 percent")
	_expect(
		runtime.try_toggle_guardian_stow(owner, registry),
		"Ctrl-equivalent toggle must accept the inclusive 30 percent state"
	)
	runtime.update(0.60, owner, registry)
	_expect(not runtime.is_guardian_stowed(), "30 percent toggle must complete the real resummon lifecycle")
	var summoned_context := _capture_production_soul_orb_context(runtime, registry)
	var summoned_fill_ratios := _get_dict(
		summoned_context.get("skill_duration_pool_fill_ratios", {})
	)
	_expect(
		summoned_fill_ratios.has(SOUL_SUMMON_ART_ID) and bool(summoned_context.get("duration_fill_active", false)),
		"B4 summoned guardian must retain the live duration fill with an active base"
	)
	_cleanup_runtime(runtime)


func _assert_runtime_hud_state(
	runtime: Object,
	registry: Object,
	expected_pool_ratio: float,
	expected_cooldown_ratio: float,
	expected_ready: bool,
	label: String
) -> void:
	var slot_state: Dictionary = runtime.get_guardian_toggle_slot_state()
	_expect(
		_is_close(float(slot_state.get("duration_pool_ratio", -1.0)), expected_pool_ratio),
		"%s toggle state must publish the actual full duration-pool ratio" % label
	)
	_expect(
		_is_close(float(slot_state.get("cooldown_ratio", -1.0)), expected_cooldown_ratio),
		"%s toggle state must preserve the separate 30 percent Ctrl cooldown ratio" % label
	)
	_expect(
		bool(slot_state.get("ready", not expected_ready)) == expected_ready,
		"%s ready state must use the inclusive 30 percent resummon gate" % label
	)
	_expect(bool(slot_state.get("guardian_stowed", false)), "%s fixture must stay stowed" % label)

	var context := _capture_production_soul_orb_context(runtime, registry)
	var fill_ratios := _get_dict(context.get("skill_duration_pool_fill_ratios", {}))
	var cooldown_ratios := _get_dict(context.get("skill_cooldown_remaining_ratios", {}))
	var ready_overrides := _get_dict(context.get("skill_ready_overrides", {}))
	_expect(fill_ratios.has(SOUL_SUMMON_ART_ID), "%s production HUD must carry the Soul pool-fill state" % label)
	_expect(
		_is_close(float(fill_ratios.get(SOUL_SUMMON_ART_ID, -1.0)), expected_pool_ratio),
		"%s production HUD fill must use the actual pool ratio" % label
	)
	_expect(
		_is_close(float(cooldown_ratios.get(SOUL_SUMMON_ART_ID, -1.0)), expected_cooldown_ratio),
		"%s production HUD must keep the generic ring's threshold-relative ratio" % label
	)
	_expect(
		bool(ready_overrides.get(SOUL_SUMMON_ART_ID, not expected_ready)) == expected_ready,
		"%s production HUD ready override must match the real Ctrl gate" % label
	)

	var rendered := _render_slot_context(context, [Vector2(80.0, 90.0)])
	var renderer: ProbeSlotRenderer = rendered.get("renderer", null) as ProbeSlotRenderer
	var socket: FakeSocketRenderer = rendered.get("socket", null) as FakeSocketRenderer
	var cooldown: FakeCooldownRenderer = rendered.get("cooldown", null) as FakeCooldownRenderer
	_expect(renderer.icon_calls.size() == 1, "%s Soul icon must reach the production texture branch once" % label)
	if renderer.icon_calls.size() == 1:
		var icon_call: Dictionary = renderer.icon_calls[0]
		_expect(
			_is_close(float(icon_call.get("fill_ratio", -1.0)), expected_pool_ratio),
			"%s Soul icon branch must receive the actual pool ratio" % label
		)
		var modulate: Color = icon_call.get("modulate", Color.WHITE)
		_expect(
			modulate.r < 0.6 and modulate.g < 0.6 and modulate.b < 0.6,
			"%s stowed Soul icon base must remain dim behind the rising bright fill" % label
		)
	if expected_cooldown_ratio > 0.0:
		_expect(cooldown.calls.size() == 1, "%s must still call the shared cooldown ring" % label)
		if cooldown.calls.size() == 1:
			_expect(
				_is_close(float(cooldown.calls[0].get("ratio", -1.0)), expected_cooldown_ratio),
				"%s shared cooldown ring must keep its original ratio meaning" % label
			)
	else:
		_expect(cooldown.calls.is_empty(), "%s ready state must stop the generic cooldown ring" % label)
	_expect(
		socket.ready_glow_centers.size() == (1 if expected_ready else 0),
		"%s must distinguish the inclusive threshold with the existing ready glow" % label
	)


func _verify_slot_one_two_parity_and_bottom_up_geometry() -> void:
	var slot_one_context := _build_slot_context([SOUL_SUMMON_ART_ID], 0.15, 0.5, false)
	var slot_one := _render_slot_context(slot_one_context, [Vector2(40.0, 50.0)])
	_assert_single_fill_call(slot_one, Vector2(40.0, 50.0), "slot 1")

	var slot_two_context := _build_slot_context(
		[PEER_SKILL_ID, SOUL_SUMMON_ART_ID],
		0.15,
		0.5,
		false
	)
	var slot_two := _render_slot_context(
		slot_two_context,
		[Vector2(40.0, 50.0), Vector2(90.0, 100.0)]
	)
	_assert_single_fill_call(slot_two, Vector2(90.0, 100.0), "slot 2")

	var geometry_renderer := SmasherSkillOrbSlotRenderer.new()
	var target_rect := Rect2(Vector2(10.0, 20.0), Vector2(48.0, 48.0))
	var texture_size := Vector2(96.0, 96.0)
	var fill_geometry: Dictionary = geometry_renderer.build_bottom_up_fill_rects(
		target_rect,
		texture_size,
		0.15
	)
	var destination: Rect2 = fill_geometry.get("destination", Rect2())
	var source: Rect2 = fill_geometry.get("source", Rect2())
	_expect(_is_close(destination.size.y, 7.2), "15 percent fill must occupy 15 percent of the icon height")
	_expect(_is_close(destination.end.y, target_rect.end.y), "destination fill must stay anchored to the icon bottom")
	_expect(_is_close(source.size.y, 14.4), "source slice must preserve the same 15 percent ratio")
	_expect(_is_close(source.end.y, texture_size.y), "source slice must stay anchored to the texture bottom")


func _assert_single_fill_call(rendered: Dictionary, expected_center: Vector2, label: String) -> void:
	var renderer: ProbeSlotRenderer = rendered.get("renderer", null) as ProbeSlotRenderer
	var cooldown: FakeCooldownRenderer = rendered.get("cooldown", null) as FakeCooldownRenderer
	_expect(renderer.icon_calls.size() == 1, "%s must render exactly one textured Soul fill" % label)
	if renderer.icon_calls.size() == 1:
		var call: Dictionary = renderer.icon_calls[0]
		var expected_texture_center := expected_center + Vector2(0.0, -1.0)
		_expect(
			(call.get("center", Vector2.ZERO) as Vector2).distance_to(expected_texture_center) <= EPSILON,
			"%s Soul fill must follow that slot and the existing icon Y nudge" % label
		)
		_expect(_is_close(float(call.get("fill_ratio", -1.0)), 0.15), "%s must preserve the same pool ratio" % label)
	_expect(cooldown.calls.size() == 1, "%s Soul state must use one shared generic cooldown ring" % label)
	if cooldown.calls.size() == 1:
		_expect(
			(cooldown.calls[0].get("center", Vector2.ZERO) as Vector2).distance_to(expected_center) <= EPSILON,
			"%s generic cooldown ring must follow the same slot center" % label
		)


func _verify_active_fill_has_bright_base_without_ready_glow() -> void:
	var context := _build_slot_context([SOUL_SUMMON_ART_ID], 0.6, 0.0, true)
	context["duration_fill_active"] = true
	var result := _render_slot_context(context, [Vector2(80.0, 90.0)])
	var renderer: ProbeSlotRenderer = result.renderer
	var socket: FakeSocketRenderer = result.socket
	_expect(renderer.icon_calls.size() == 1, "B4 active icon keeps a single texture branch")
	if renderer.icon_calls.size() == 1:
		_expect(renderer.icon_calls[0].modulate == Color.WHITE, "B4 active icon base is bright")
		_expect(bool(renderer.icon_calls[0].fill_active), "B4 active shadow reaches texture renderer")
		_expect(_is_close(float(renderer.icon_calls[0].fill_ratio), 0.6), "B4 active shadow uses remaining life")
	_expect(socket.ready_glow_centers.is_empty(), "B4 active icon never draws the stowed readiness glow")


func _verify_source_owner_and_visible_not_live_contract() -> void:
	var lifecycle_source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_guardian_duration_lifecycle_coordinator.gd"
	)
	var runtime_source := FileAccess.get_file_as_string(
		"res://scripts/lingpet/lingpet_egg_runtime.gd"
	)
	var scene_source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd"
	)
	var layout_source := FileAccess.get_file_as_string(
		"res://scripts/hud/stage1_pillar_ui_layout.gd"
	)
	var slot_source := FileAccess.get_file_as_string(
		"res://scripts/hud/smasher_skill_orb_slot_renderer.gd"
	)
	var slot_state_body := _extract_function_body(lifecycle_source, "func get_toggle_slot_state(")
	var companion_update_body := _extract_branch_body(
		runtime_source,
		"if _state == STATE_COMPANION:",
		"func "
	)
	_expect(
		slot_state_body.find("get_duration_pool_ratio") >= 0,
		"toggle-slot owner must publish the actual duration pool ratio"
	)
	_expect(
		companion_update_body.find("_advance_duration_pool") >= 0
			and companion_update_body.find("if guardian_summoned:") >= 0
			and companion_update_body.find("_advance_duration_pool") < companion_update_body.find("if guardian_summoned:"),
		"GRT-016: duration recovery must tick before the invisible-body guardian_summoned gate"
	)
	_expect(
		scene_source.find("skill_duration_pool_fill_ratios") >= 0
			and layout_source.find("skill_duration_pool_fill_ratios") >= 0,
		"shared stage HUD context must carry the duration fill through both scene and layout owners"
	)
	_expect(
		slot_source.find("draw_texture_rect_region") >= 0,
		"Soul icon fill must use a bottom-up texture region rather than replacing the generic ring"
	)
	_expect(
		slot_source.find("cooldown_renderer.draw(") >= 0,
		"the shared generic cooldown renderer must remain the terminal cooldown path"
	)


func _make_expired_runtime_fixture() -> Dictionary:
	var owner := _make_runtime_owner()
	var registry := LingpetRuntimeSmoke.FakeRegistry.new()
	var runtime: Object = LingpetEggRuntime.new()
	registry.instances["lingpet_egg_runtime"] = runtime
	_expect(
		runtime.debug_grant_and_activate_pet("maribo", owner, false, "", "", registry),
		"fixture must activate a guardian"
	)
	runtime.set_duration_pool_for_tests(0.0, POOL_MAX)
	_expect(runtime.is_guardian_stowed(), "zero-duration fixture must be inactive and stowed")
	return {
		"owner": owner,
		"registry": registry,
		"runtime": runtime,
	}


func _capture_production_soul_orb_context(runtime: Object, registry: Object) -> Dictionary:
	var capture := FakePillarUiRenderer.new()
	registry.instances["stage1_pillar_ui_renderer"] = capture
	registry.instances["smasher_skill_config"] = FakeSkillConfig.new()
	registry.instances["lingpet_egg_runtime"] = runtime
	Stage1PillarHudSceneDrawer.new()._draw_stage1_pillar_ui(
		null,
		{
			"height": 750.0,
			"current_stage": 1,
			"selected_character_type": "smasher",
			"special_gauge": 100.0,
			"gauge_max": 500.0,
		},
		registry,
		{"orb_hud_state": FakeOrbHudState.new()},
		Vector2.ZERO,
		Vector2(760.0, 750.0),
		0.25
	)
	_expect(capture.draw_calls == 1, "production stage drawer must call the shared pillar UI renderer")
	return Stage1PillarUiLayout.new().build_skill_orb_context(capture.last_context, null)


func _build_slot_context(
	equipped_skills: Array,
	pool_ratio: float,
	cooldown_ratio: float,
	ready: bool
) -> Dictionary:
	var costs := {}
	var colors := {}
	var cooldown_seconds := {}
	for skill_id_value in equipped_skills:
		var skill_id := str(skill_id_value)
		costs[skill_id] = 0.0
		colors[skill_id] = Color(0.32, 0.86, 0.68)
		cooldown_seconds[skill_id] = 0.0
	return {
		"equipped_skills": equipped_skills,
		"special_gauge": 100.0,
		"skill_costs": costs,
		"skill_colors": colors,
		"skill_icons": {},
		"skill_state": null,
		"cooldown_seconds": cooldown_seconds,
		"skill_ready_overrides": {SOUL_SUMMON_ART_ID: ready},
		"skill_cooldown_remaining_ratios": {SOUL_SUMMON_ART_ID: cooldown_ratio},
		"skill_duration_pool_fill_ratios": {SOUL_SUMMON_ART_ID: pool_ratio},
		"socket_overlap": 1.0,
		"pillar_hud_static_lod": false,
	}


func _render_slot_context(context: Dictionary, positions: Array[Vector2]) -> Dictionary:
	var renderer := ProbeSlotRenderer.new()
	var socket := FakeSocketRenderer.new()
	var cooldown := FakeCooldownRenderer.new()
	renderer.socket_renderer = socket
	renderer.cooldown_renderer = cooldown
	renderer.symbol_renderer = FakeSymbolRenderer.new()
	var canvas := Node2D.new()
	renderer.draw(canvas, Vector2.ZERO, 24.0, positions, 0.25, 1.0, context)
	canvas.free()
	return {
		"renderer": renderer,
		"socket": socket,
		"cooldown": cooldown,
	}


func _make_runtime_owner() -> Object:
	var owner := LingpetRuntimeSmoke.FakeOwner.new()
	owner.ai_mode = "champion"
	owner.lingpet_owned_pet_ids = ["maribo"]
	owner.owned_lingpet_ids = ["maribo"]
	owner.owned_ringpet_ids = ["maribo"]
	owner.lingpet_slots = ["maribo", "", ""]
	owner.ringpet_slots = owner.lingpet_slots.duplicate()
	owner.lingpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.ringpet_slot_pet_ids = owner.lingpet_slots.duplicate()
	owner.lingpet_active_slot_index = 0
	owner.ringpet_active_slot_index = 0
	return owner


func _cleanup_runtime(runtime: Object) -> void:
	if runtime != null and runtime.has_method("reset_for_tests"):
		runtime.reset_for_tests()


func _extract_function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var finish := source.find("\nfunc ", start + signature.length())
	if finish < 0:
		finish = source.length()
	return source.substr(start, finish - start)


func _extract_branch_body(source: String, start_token: String, finish_token: String) -> String:
	var start := source.find(start_token)
	if start < 0:
		return ""
	var finish := source.find("\n" + finish_token, start + start_token.length())
	if finish < 0:
		finish = source.length()
	return source.substr(start, finish - start)


func _get_dict(value: Variant) -> Dictionary:
	return value as Dictionary if value is Dictionary else {}


func _is_close(actual: float, expected: float) -> bool:
	return absf(actual - expected) <= EPSILON


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
