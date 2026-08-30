extends SceneTree

const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const SmasherSkillOrbRenderer := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const SmasherSkillOrbSlotRenderer := preload(
	"res://scripts/hud/smasher_skill_orb_slot_renderer.gd"
)

const SOUL_ID := "soul_summon_art"
const PEER_ID := "feedback14_h4_cooldown_ring_peer"
const COOLDOWN_RATIO := 0.625

var _failures: Array[String] = []


class FakeSocketRenderer:
	extends RefCounted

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
		_center: Vector2,
		_radius: float,
		_time_seconds: float,
		_phase_offset: float,
		_color: Color,
		_static_hud_lod: bool = false
	) -> void:
		pass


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


class IconlessSlotRenderer:
	extends SmasherSkillOrbSlotRenderer

	func _resolve_skill_icon_texture(_skill_name: String, _skill_icons: Dictionary) -> Texture2D:
		return null


class CooldownRouteProbe:
	extends RefCounted

	var draw_calls := 0
	var centers: Array[Vector2] = []
	var radii: Array[float] = []
	var cooldown_ratios: Array[float] = []
	var static_lod_values: Array[bool] = []

	func draw(
		_canvas: CanvasItem,
		center: Vector2,
		radius: float,
		cooldown_ratio: float,
		_pillar_drawer: Variant,
		static_hud_lod: bool = false
	) -> void:
		draw_calls += 1
		centers.append(center)
		radii.append(radius)
		cooldown_ratios.append(cooldown_ratio)
		static_lod_values.append(static_hud_lod)


func _init() -> void:
	_verify_shared_ring_route(false)
	_verify_shared_ring_route(true)
	_verify_retired_style_surface_is_absent()

	if _failures.is_empty():
		print("feedback14_h4_soul_cooldown_ring_unification_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_shared_ring_route(inject_retired_style: bool) -> void:
	var retired_context_key := "skill_cooldown_" + "visual_styles"
	var retired_style_token := "filled_" + "recovery"
	var source_context := _build_source_context()
	if inject_retired_style:
		source_context[retired_context_key] = {SOUL_ID: retired_style_token}
	var orb_context: Dictionary = Stage1PillarUiLayout.new().build_skill_orb_context(
		source_context,
		null
	)
	var label := "retired-style negative" if inject_retired_style else "default"
	_expect(
		not orb_context.has(retired_context_key),
		"%s layout leg must not publish the retired per-skill style key" % label
	)

	var renderer := SmasherSkillOrbRenderer.new()
	var slot_renderer := IconlessSlotRenderer.new()
	var cooldown_probe := CooldownRouteProbe.new()
	slot_renderer.socket_renderer = FakeSocketRenderer.new()
	slot_renderer.symbol_renderer = FakeSymbolRenderer.new()
	slot_renderer.cooldown_renderer = cooldown_probe
	renderer.slot_renderer = slot_renderer
	var canvas := Node2D.new()
	renderer.draw_orbs(canvas, Vector2.ZERO, 55.0, 0.25, 1.0, orb_context)
	canvas.free()

	_expect(
		cooldown_probe.draw_calls == 2,
		"%s leg must route both Soul and peer slots to the shared cooldown renderer" % label
	)
	_expect(
		cooldown_probe.cooldown_ratios == [COOLDOWN_RATIO, COOLDOWN_RATIO],
		"%s leg must forward the same cooldown ratio to Soul and peer" % label
	)
	_expect(
		cooldown_probe.static_lod_values == [false, false],
		"%s leg must forward one common LOD mode to Soul and peer" % label
	)
	_expect(
		cooldown_probe.radii.size() == 2
			and is_equal_approx(cooldown_probe.radii[0], cooldown_probe.radii[1]),
		"%s leg must draw Soul and peer cooldowns at the same ring radius" % label
	)
	_expect(
		cooldown_probe.centers.size() == 2
			and not cooldown_probe.centers[0].is_equal_approx(cooldown_probe.centers[1]),
		"%s leg must exercise two distinct production slot positions" % label
	)


func _build_source_context() -> Dictionary:
	return {
		"selected_character_type": "smasher",
		"pillar_hud_static_lod": false,
		"special_gauge": 100.0,
		"skill_ready_overrides": {SOUL_ID: false, PEER_ID: false},
		"skill_cooldown_remaining_ratios": {
			SOUL_ID: COOLDOWN_RATIO,
			PEER_ID: COOLDOWN_RATIO,
		},
		"skill_config_snapshot": {
			"max_slots": 2,
			"equipped_skills": [SOUL_ID, PEER_ID],
			"skill_costs": {SOUL_ID: 0.0, PEER_ID: 0.0},
			"skill_colors": {
				SOUL_ID: Color(0.32, 0.86, 0.68),
				PEER_ID: Color(0.32, 0.86, 0.68),
			},
			"cooldown_seconds": {SOUL_ID: 0.0, PEER_ID: 0.0},
		},
	}


func _verify_retired_style_surface_is_absent() -> void:
	var retired_context_key := "skill_cooldown_" + "visual_styles"
	var retired_style_token := "filled_" + "recovery"
	var retired_draw_method := "draw_" + retired_style_token
	var scene_source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd"
	)
	var layout_source := FileAccess.get_file_as_string(
		"res://scripts/hud/stage1_pillar_ui_layout.gd"
	)
	var slot_source := FileAccess.get_file_as_string(
		"res://scripts/hud/smasher_skill_orb_slot_renderer.gd"
	)
	var cooldown_source := FileAccess.get_file_as_string(
		"res://scripts/hud/smasher_skill_orb_cooldown_renderer.gd"
	)
	for source: String in [scene_source, layout_source, slot_source]:
		_expect(
			source.find(retired_context_key) < 0,
			"production layout/slot supply chain must not retain the retired style key"
		)
	_expect(
		slot_source.find(retired_style_token) < 0
			and slot_source.find(retired_draw_method) < 0,
		"production slot routing must not retain the Soul-only cooldown branch"
	)
	_expect(
		cooldown_source.find(retired_style_token) < 0
			and cooldown_source.find("func %s(" % retired_draw_method) < 0,
		"cooldown renderer must not retain the dead Soul-only primitive"
	)
	_expect(
		slot_source.find("cooldown_renderer.draw(") >= 0,
		"production slot routing must terminate at the shared cooldown renderer"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
