extends SceneTree

const BaekrinMountSkillPillarRenderer := preload("res://scripts/hud/baekrin_mount_skill_pillar_renderer.gd")
const Stage1PillarUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Stage1PillarUiRenderer := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const SmasherSkillOrbTooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const GameplayHudModuleCatalog := preload("res://scripts/resources/gameplay_hud_module_catalog.gd")

var _failures: Array[String] = []


class FakeSelector:
	extends RefCounted

	var build_calls := 0

	func build_panel_state(_center: Vector2, _scale: float, _context: Dictionary) -> Dictionary:
		build_calls += 1
		return {"rect": Rect2(0.0, 0.0, 100.0, 40.0)}


func _init() -> void:
	_verify_two_disabled_placeholder_slots()
	_verify_tooltip_ownership_and_restore_predicate()
	_verify_commando_panel_is_hidden()
	_verify_catalog_registration()
	if _failures.is_empty():
		print("baekrin_mount_skill_hud_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _build_context(renderer: Object, mounted: bool) -> Dictionary:
	var base_context: Dictionary = Stage1PillarUiLayout.new().build_skill_orb_context({
		"selected_character_type": "smasher",
		"skill_config_snapshot": {"max_slots": 5, "equipped_skills": ["drive"]},
	}, null)
	return renderer.build_skill_orb_context({"mounted": mounted}, 500.0, null, base_context)


func _verify_two_disabled_placeholder_slots() -> void:
	var renderer := BaekrinMountSkillPillarRenderer.new()
	_expect(not renderer.is_active({"mounted": false}), "dismounted state must restore the normal character HUD")
	_expect(renderer.is_active({"mounted": true}), "mounted state must activate the Baekrin HUD")
	var context := _build_context(renderer, true)
	var skills: Array = context.get("equipped_skills", [])
	_expect(int(context.get("max_slots", 0)) == 2 and skills == ["baekrin_mount_skill_1", "baekrin_mount_skill_2"], "mount HUD must expose exactly two Baekrin placeholder slots")
	var ready: Dictionary = context.get("skill_ready_overrides", {})
	_expect(not bool(ready.get("baekrin_mount_skill_1", true)) and not bool(ready.get("baekrin_mount_skill_2", true)), "both placeholder slots must stay unusable until their skills are implemented")
	var data: Dictionary = renderer.get_skill_data_map()
	_expect(str((data.get("baekrin_mount_skill_1", {}) as Dictionary).get("korean", "")).find("전용기술") >= 0, "placeholder tooltip must use player-facing Korean copy")
	_expect(str((data.get("baekrin_mount_skill_2", {}) as Dictionary).get("description", "")).find("추후") >= 0, "placeholder tooltip must state that the effect is deferred")


func _verify_tooltip_ownership_and_restore_predicate() -> void:
	var renderer := BaekrinMountSkillPillarRenderer.new()
	var context := _build_context(renderer, true)
	var center := Vector2(120.0, 600.0)
	var positions: Array[Vector2] = renderer.get_slot_positions(center, 55.0, 1.0, context)
	_expect(positions.size() == 2, "two mount slots must produce two hover positions")
	if positions.size() != 2:
		return
	var tooltip := SmasherSkillOrbTooltipRenderer.new()
	var hover_context := {
		"baekrin_mount_active": true,
		"baekrin_mount_skill_pillar_renderer": renderer,
		"skill_context": context,
		"mouse_pos": positions[1],
		"left_center": center,
		"orb_radius": 55.0,
		"scale_factor": 1.0,
		"skill_config_snapshot": {
			"equipped_skills": ["drive"],
			"skill_data": {"drive": {"name": "drive", "korean": "드라이브"}},
		},
	}
	var hovered: Dictionary = tooltip._find_hovered_skill(hover_context)
	_expect(str(hovered.get("name", "")) == "baekrin_mount_skill_2", "mounted hover must resolve the Baekrin slot instead of a ghost character skill")
	var miss := hover_context.duplicate(true)
	miss["mouse_pos"] = Vector2(-500.0, -500.0)
	_expect(tooltip._find_hovered_skill(miss).is_empty(), "mounted hover miss must not fall through to the hidden normal cluster")
	var by_name: Dictionary = tooltip._find_skill_by_name(hover_context, "baekrin_mount_skill_1")
	_expect(by_name.has("slot_rect"), "gamepad lookup must resolve Baekrin placeholder slot geometry")


func _verify_commando_panel_is_hidden() -> void:
	var renderer := BaekrinMountSkillPillarRenderer.new()
	var selector := FakeSelector.new()
	var state: Dictionary = Stage1PillarUiRenderer.new().build_commando_firearm_panel_state(
		Vector2.ZERO,
		Vector2(760.0, 750.0),
		{
			"commando_firearm_selector_renderer": selector,
			"baekrin_mount_skill_pillar_renderer": renderer,
			"baekrin_mount_context": {"mounted": true},
		}
	)
	_expect(state.is_empty() and selector.build_calls == 0, "Horan firearm panel must disappear while riding Baekrin")


func _verify_catalog_registration() -> void:
	var spec: Dictionary = GameplayHudModuleCatalog.new().get_spec("baekrin_mount_skill_pillar_renderer")
	_expect(str(spec.get("path", "")) == "res://scripts/hud/baekrin_mount_skill_pillar_renderer.gd", "mount HUD renderer must be registered in the production HUD catalog")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
