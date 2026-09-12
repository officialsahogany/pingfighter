extends SceneTree
# expect-zero-object-leaks

const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Fixture := preload("res://tests/tower_event_encounter_test_fixture.gd")
const DrawContext := preload("res://scripts/core/battle_draw_context.gd")
const Header := preload("res://scripts/hud/scoreboard_overlay_header_renderer.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Localization := preload("res://scripts/tower_ascent/tower_event_encounter_localization.gd")
const Variants := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")

var _failures: Array[String] = []

class Registry:
	extends RefCounted
	var flow: Object
	func get_instance(_key: String) -> Object: return null
	func get_cached_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else null

class Owner:
	extends RefCounted
	var current_stage := 1
	var stage1_boss_variant := "podo"


func _initialize() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	Language.set_test_locale_override("ko")
	var flow := Flow.new()
	var registry := Registry.new()
	registry.flow = flow
	var owner := Owner.new()
	var builder := DrawContext.new()
	var header := Header.new()
	Fixture.install_declaration(flow, "sanjeok")
	_expect(Fixture.begin(flow, _capture, Fixture.Arrival.find_initial_question_route_seed("taiji_elder")), "event node arrival")
	var pending_context: Dictionary = builder.build_scene_context(owner, Vector2.ZERO, registry)
	_expect(pending_context.get("boss_display_name", "") == "", "event modal must not override combat name")
	_expect(pending_context.get("event_encounter_id", "") == "", "event modal must not select combat skin")
	flow.execute_node_action(Fixture.ACTION, "display-choice")
	Fixture.drain(flow)
	flow.update_selective(0.01)
	for locale in Language.SUPPORTED_LANGUAGES:
		Language.set_test_locale_override(locale)
		var context: Dictionary = builder.build_scene_context(owner, Vector2.ZERO, registry)
		var name := Localization.text(Localization.KEY_ENCOUNTER_SANJEOK)
		_expect(context.get("boss_display_name") == name and header.resolve_boss_name(context) == name, "production context/header localized name: %s" % locale)
		_expect(context.get("event_encounter_id", "") == "sanjeok", "combat skin uses stable identity independent of locale")
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	var restored := Flow.new()
	Fixture.install_declaration(restored, "sanjeok")
	_expect(restored.restore_snapshot(snapshot, _capture), "midcombat snapshot restore")
	registry.flow = restored
	Language.set_test_locale_override("ko")
	var restored_context: Dictionary = builder.build_scene_context(owner, Vector2.ZERO, registry)
	_expect(header.resolve_boss_name(restored_context) == "산적", "restored combat header identity")
	_expect(restored_context.get("event_encounter_id", "") == "sanjeok", "restored combat sprite identity")
	print("tower_event_encounter_display: production_context=battle_draw_playfield_scene_context active_name=%s locales=7 restored_name=%s" % [str(restored_context.get("boss_display_name")), header.resolve_boss_name(restored_context)])
	restored.call("_reset_runtime_state")
	for variant in ["dalji", "podo", "gaksi"]:
		owner.stage1_boss_variant = variant
		var regular: Dictionary = builder.build_scene_context(owner, Vector2.ZERO, registry)
		var expected := Language.translate_text(str(Variants.get_entry(1, variant).display_name))
		_expect(regular.get("boss_display_name", "") == "" and header.resolve_boss_name(regular) == expected, "ordinary boss name unchanged: %s" % variant)
		_expect(regular.get("event_encounter_id", "") == "", "ordinary boss clears encounter sprite identity")
		print("tower_event_encounter_reverse: variant=%s override_empty=%d name=%s" % [variant, int(regular.get("boss_display_name", "") == ""), header.resolve_boss_name(regular)])
	registry.flow = null
	_expect(builder.build_scene_context(owner, Vector2.ZERO, registry).get("boss_display_name", "") == "", "absent cached owner stays empty")
	flow.call("_reset_runtime_state")
	Flags.debug_clear_vertical_slice_override()
	Language.set_test_locale_override("")
	if _failures.is_empty():
		print("tower_event_encounter_display_name_seal: active_only=1 single_authority=1 locales=7 midcombat_restore=1 regular_boss_reverse=3")
		print("tower_event_encounter_display_name_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _capture(_encounter: Dictionary) -> void:
	pass


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
