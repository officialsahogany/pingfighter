extends RefCounted

# Test-only descriptor using existing Taiji text. It is never a runtime event.
const Catalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const Text := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const EVENT_ID := "taiji_elder"
const ACTION_PREFIX := "scripted_event:taiji_elder:"
const INTRO_KEYS := [
	Text.KEY_TAIJI_ELDER_DIALOGUE_AGE, Text.KEY_TAIJI_ELDER_DIALOGUE_HEIR,
	Text.KEY_TAIJI_ELDER_DIALOGUE_EYES, Text.KEY_TAIJI_ELDER_DIALOGUE_TRUST,
	Text.KEY_TAIJI_ELDER_DIALOGUE_COST, Text.KEY_TAIJI_ELDER_DIALOGUE_REQUEST,
]


# Route the real pool's Taiji result into the shared event owner only in tests.
# Persist the real pool state so its production restore validation stays active.
class RoutedQuestionPool:
	extends "res://scripts/tower_ascent/tower_ascent_question_node_pool.gd"

	func resolve_node(node_id: String, owner: Object = null, registry: Object = null) -> Dictionary:
		return _as_scripted(super.resolve_node(node_id, owner, registry))

	func get_resolved_node(node_id: String) -> Dictionary:
		return _as_scripted(super.get_resolved_node(node_id))

	func _as_scripted(resolution: Dictionary) -> Dictionary:
		if str(resolution.get("event_id", "")) == "taiji_elder":
			resolution["modal_kind"] = "scripted_event"
		return resolution


static func descriptor() -> Dictionary:
	return {
		"id": EVENT_ID,
		"speaker_key": Text.KEY_TAIJI_ELDER_TITLE,
		"title_key": Text.KEY_TAIJI_ELDER_TITLE,
		"description_key": Text.KEY_TAIJI_ELDER_DESCRIPTION,
		"background_kind": "scripted_fixture_background",
		"intro_line_keys": INTRO_KEYS.duplicate(),
		"phases": [
			{"id": "q1", "question_key": Text.KEY_TAIJI_ELDER_QUESTION, "options": [
				_option("remain", "q2_remain"), _option("lost", "q2_lost", false),
			]},
			{"id": "q2_remain", "question_key": INTRO_KEYS[0], "options": [
				_option("afraid", "q3"), _option("calm", "q3", false),
			]},
			{"id": "q2_lost", "question_key": INTRO_KEYS[1], "options": [
				_option("afraid", "q3"), _option("calm", "q3", false),
			]},
			{"id": "q3", "question_key": Text.KEY_TAIJI_ELDER_QUESTION, "options": [
				_option("deep", Catalog.FINAL_PHASE_ID, true, {"presentation": {"portrait_pose": "sleeve_raised"}}),
				_option("spare", Catalog.FINAL_PHASE_ID, false, {"presentation": {"portrait_pose": "sleeve_raised"}}),
			]},
		],
		"final_question_key": Text.KEY_TAIJI_ELDER_QUESTION,
		"final_options": [
			_option("accept", Catalog.COMPLETE_PHASE_ID, true, {"record": {"fixture_choice": true}}),
			_option("decline", Catalog.COMPLETE_PHASE_ID, false, {"record": {"fixture_choice": false}}),
		],
		"presentation": {
			"portrait_kind": "generic_npc", "portrait_pose": "closed_sleeve",
			"backdrop_top": "090d14", "backdrop_bottom": "302426", "backdrop_accent": "c6a660",
			"card_title_key": Text.KEY_TAIJI_ELDER_TITLE,
			"card_description_key": Text.KEY_TAIJI_ELDER_DESCRIPTION,
		},
	}


static func _option(suffix: String, next_phase: String, accepted: bool = true, effect: Dictionary = {}) -> Dictionary:
	return {
		"action_suffix": suffix,
		"label_key": Text.KEY_TAIJI_ELDER_ACCEPT if accepted else Text.KEY_TAIJI_ELDER_DECLINE,
		"cost": {}, "conditions": {},
		"reply_key": Text.KEY_TAIJI_ELDER_RESULT_ACCEPT if accepted else Text.KEY_TAIJI_ELDER_RESULT_DECLINE,
		"fail_key": "tower_ascent.node_modal.status.disabled",
		"next_phase": next_phase, "effect": effect,
	}


static func catalog() -> Catalog:
	return Catalog.new({EVENT_ID: descriptor()})


static func node() -> EventNode:
	return EventNode.new(catalog())


static func install_pool(flow: Object) -> void:
	flow.set("_question_node_pool", RoutedQuestionPool.new())
