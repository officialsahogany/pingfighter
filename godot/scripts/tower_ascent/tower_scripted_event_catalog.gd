extends RefCounted

const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")

const MODAL_KIND := "scripted_event"
const FINAL_PHASE_ID := "__final__"
const COMPLETE_PHASE_ID := "__complete__"

const REQUIRED_DESCRIPTOR_KEYS: Array[String] = [
	"id",
	"speaker_key",
	"title_key",
	"description_key",
	"background_kind",
	"intro_line_keys",
	"phases",
	"final_question_key",
	"final_options",
]
const OPTIONAL_DESCRIPTOR_KEYS: Array[String] = ["presentation", "context_line_keys"]
const REQUIRED_PHASE_KEYS: Array[String] = ["id", "question_key", "options"]
const OPTIONAL_PHASE_KEYS: Array[String] = ["context_line_kind"]
const REQUIRED_OPTION_KEYS: Array[String] = [
	"action_suffix",
	"label_key",
	"cost",
	"conditions",
	"reply_key",
	"fail_key",
	"next_phase",
	"effect",
]
const CONDITION_KEYS: Array[String] = ["open_all", "block_any"]
const CONDITION_TERM_KEYS: Array[String] = [
	"source",
	"key",
	"equals",
	"reason_key",
]
const CONDITION_SOURCES: Array[String] = ["context", "answers", "history"]
const EFFECT_KEYS: Array[String] = ["rewards", "record", "presentation", "combat", "items"]
const DIALOGUE_LINE_KEYS: Array[String] = [
	"text_key",
	"speaker_key",
	"style",
	"portrait_pose",
]
const DIALOGUE_LINE_STYLES: Array[String] = ["normal", "monologue"]
const PORTRAIT_POSES: Array[String] = ["neutral", "closed_sleeve", "sleeve_raised", "shadow", "angry", "laughing", "absent", "bananas"]
const PORTRAIT_KINDS: Array[String] = ["generic_npc", "sanjeok", "monkey"]
const PORTRAIT_POSES_BY_KIND := {
	"generic_npc": ["neutral", "closed_sleeve", "sleeve_raised", "shadow"],
	"sanjeok": ["neutral", "closed_sleeve", "sleeve_raised", "shadow"],
	"monkey": ["shadow", "neutral", "angry", "laughing", "absent", "bananas"],
}
const PRESENTATION_KEYS: Array[String] = [
	"portrait_kind",
	"portrait_pose",
	"backdrop_top",
	"backdrop_bottom",
	"backdrop_accent",
	"card_title_key",
	"card_description_key",
]
const EFFECT_PRESENTATION_KEYS: Array[String] = [
	"portrait_kind", "portrait_pose", "backdrop_top", "backdrop_bottom",
	"backdrop_accent", "card_title_key", "card_description_key", "currency_fx",
]

# Consumers are pure descriptor entries. The runtime owner, modal allowlist,
# renderer dispatch, and snapshot fields never grow with this dictionary.
const DESCRIPTORS: Dictionary = {
	"monkey_forest": {
		"id": "monkey_forest",
		"speaker_key": "tower_ascent.node_modal.monkey_forest.title",
		"title_key": "tower_ascent.node_modal.monkey_forest.title",
		"description_key": "tower_ascent.node_modal.monkey_forest.description",
		"background_kind": "monkey_forest",
		"intro_line_keys": [
			{
				"text_key": "tower_ascent.node_modal.monkey_forest.intro_1",
				"speaker_key": "tower_ascent.node_modal.monkey_forest.unknown",
				"portrait_pose": "shadow"
			},
			{
				"text_key": "tower_ascent.node_modal.monkey_forest.intro_2",
				"style": "monologue",
				"portrait_pose": "shadow"
			},
			{
				"text_key": "tower_ascent.node_modal.monkey_forest.intro_3",
				"style": "monologue",
				"portrait_pose": "shadow"
			},
			{
				"text_key": "tower_ascent.node_modal.monkey_forest.intro_4",
				"speaker_key": "tower_ascent.node_modal.monkey_forest.title",
				"portrait_pose": "neutral"
			},
			{
				"text_key": "tower_ascent.node_modal.monkey_forest.intro_5",
				"style": "monologue",
				"portrait_pose": "neutral"
			}
		],
		"phases": [],
		"final_question_key": "tower_ascent.node_modal.status.ready",
		"final_options": [
			{
				"action_suffix": "pet",
				"label_key": "tower_ascent.node_modal.monkey_forest.pet",
				"cost": {},
				"conditions": {},
				"reply_key": [
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.pet_reply_1",
						"speaker_key": "tower_ascent.node_modal.monkey_forest.title",
						"portrait_pose": "angry"
					},
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.pet_reply_2",
						"style": "monologue",
						"portrait_pose": "angry"
					},
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.pet_reply_3",
						"style": "monologue",
						"portrait_pose": "angry"
					}
				],
				"fail_key": "tower_ascent.node_modal.status.disabled",
				"next_phase": "__complete__",
				"effect": {
					"combat": {
						"encounter_id": "monkey_forest",
						"victory_reply_key": [
							{
								"text_key": "tower_ascent.node_modal.monkey_forest.victory_1",
								"speaker_key": "tower_ascent.node_modal.monkey_forest.title",
								"portrait_pose": "neutral"
							},
							{
								"text_key": "tower_ascent.node_modal.monkey_forest.victory_2",
								"speaker_key": "tower_ascent.node_modal.monkey_forest.player",
								"portrait_pose": "neutral"
							},
							{
								"text_key": "tower_ascent.node_modal.monkey_forest.victory_3",
								"style": "monologue",
								"portrait_pose": "neutral"
							}
						],
						"defeat_reply_key": [
							{
								"text_key": "tower_ascent.node_modal.monkey_forest.defeat_1",
								"speaker_key": "tower_ascent.node_modal.monkey_forest.title",
								"portrait_pose": "angry"
							},
							{
								"text_key": "tower_ascent.node_modal.monkey_forest.defeat_2",
								"style": "monologue",
								"portrait_pose": "angry"
							}
						]
					}
				}
			},
			{
				"action_suffix": "dance",
				"label_key": "tower_ascent.node_modal.monkey_forest.dance",
				"cost": {},
				"conditions": {},
				"reply_key": [
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.dance_reply_1",
						"speaker_key": "tower_ascent.node_modal.monkey_forest.title",
						"portrait_pose": "laughing"
					},
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.dance_reply_2",
						"speaker_key": "tower_ascent.node_modal.monkey_forest.player",
						"portrait_pose": "laughing"
					},
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.dance_reply_3",
						"style": "monologue",
						"portrait_pose": "absent"
					},
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.dance_reply_4",
						"style": "monologue",
						"portrait_pose": "absent"
					},
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.dance_reply_5",
						"speaker_key": "tower_ascent.node_modal.monkey_forest.title",
						"portrait_pose": "bananas"
					},
					{
						"text_key": "tower_ascent.node_modal.monkey_forest.dance_reply_6",
						"style": "monologue",
						"portrait_pose": "bananas"
					}
				],
				"fail_key": "tower_ascent.node_modal.status.disabled",
				"next_phase": "__complete__",
				"effect": {
					"items": {
						"fill_active_slots": "banana"
					}
				}
			}
		],
		"presentation": {
			"portrait_kind": "monkey",
			"portrait_pose": "neutral",
			"backdrop_top": "#0b1a14",
			"backdrop_bottom": "#14251b",
			"backdrop_accent": "#8fa38a"
		}
	},
	"sanjeok": {
		"id": "sanjeok",
		"speaker_key": "tower_ascent.node_modal.sanjeok.title",
		"title_key": "tower_ascent.node_modal.sanjeok.title",
		"description_key": "tower_ascent.node_modal.sanjeok.description",
		"background_kind": "sanjeok",
		"intro_line_keys": [
			{"text_key": "tower_ascent.node_modal.sanjeok.intro_1", "speaker_key": "tower_ascent.node_modal.sanjeok.unknown", "portrait_pose": "shadow"},
			{"text_key": "tower_ascent.node_modal.sanjeok.intro_2", "style": "monologue"},
			{"text_key": "tower_ascent.node_modal.sanjeok.intro_3", "speaker_key": "tower_ascent.node_modal.sanjeok.title", "portrait_pose": "closed_sleeve"},
			{"text_key": "tower_ascent.node_modal.sanjeok.intro_4", "speaker_key": "tower_ascent.node_modal.sanjeok.title"},
		],
		"phases": [],
		# No authored question exists; reuse the existing system prompt.
		"final_question_key": "tower_ascent.node_modal.status.ready",
		"final_options": [
			{
				"action_suffix": "pay", "label_key": "tower_ascent.node_modal.sanjeok.pay",
				"cost": {"gold": 1000}, "conditions": {},
				"reply_key": [
					{"text_key": "tower_ascent.node_modal.sanjeok.pay_reply_1", "speaker_key": "tower_ascent.node_modal.sanjeok.title"},
					{"text_key": "tower_ascent.node_modal.sanjeok.pay_reply_2", "speaker_key": "tower_ascent.node_modal.sanjeok.title"},
					{"text_key": "tower_ascent.node_modal.sanjeok.pay_reply_3", "style": "monologue"},
				],
				"fail_key": "tower_ascent.node_modal.insufficient.gold",
				"next_phase": COMPLETE_PHASE_ID,
				"effect": {"presentation": {"currency_fx": {"kind": "spend"}}},
			},
			{
				"action_suffix": "fight", "label_key": "tower_ascent.node_modal.sanjeok.fight",
				"cost": {}, "conditions": {},
				"reply_key": {"text_key": "tower_ascent.node_modal.sanjeok.fight_reply", "speaker_key": "tower_ascent.node_modal.sanjeok.title", "portrait_pose": "sleeve_raised"},
				"fail_key": "tower_ascent.node_modal.status.disabled",
				"next_phase": COMPLETE_PHASE_ID,
				"effect": {"combat": {
					"encounter_id": "sanjeok",
					"victory_reply_key": {"text_key": "tower_ascent.node_modal.sanjeok.victory", "speaker_key": "tower_ascent.node_modal.sanjeok.title", "portrait_pose": "closed_sleeve"},
					"defeat_reply_key": {"text_key": "tower_ascent.node_modal.sanjeok.defeat", "speaker_key": "tower_ascent.node_modal.sanjeok.title", "portrait_pose": "closed_sleeve"},
				}},
			},
		],
		"presentation": {
			"portrait_kind": "sanjeok",
			"portrait_pose": "closed_sleeve",
			"backdrop_top": "#0b1a14", "backdrop_bottom": "#14251b", "backdrop_accent": "#8fa38a",
		},
	},
}

var _descriptor_source: Dictionary = {}
var _descriptors: Dictionary = {}
var _descriptor_by_background_kind: Dictionary = {}


func _init(descriptor_override: Dictionary = {}) -> void:
	_descriptor_source = (
		descriptor_override.duplicate(true)
		if not descriptor_override.is_empty()
		else DESCRIPTORS.duplicate(true)
	)
	_rebuild_lookup_tables()


func _rebuild_lookup_tables() -> void:
	_descriptors.clear()
	_descriptor_by_background_kind.clear()
	for event_id_value: Variant in _descriptor_source.keys():
		var event_id := str(event_id_value)
		var descriptor_value: Variant = _descriptor_source[event_id_value]
		if not (descriptor_value is Dictionary):
			continue
		var descriptor := descriptor_value as Dictionary
		if str(descriptor.get("id", "")) != event_id:
			continue
		if not bool(validate_descriptor(descriptor).get("accepted", false)):
			continue
		var stored_descriptor := descriptor.duplicate(true)
		_descriptors[event_id] = stored_descriptor
		var background_kind := str(stored_descriptor.get("background_kind", "")).to_lower()
		if not _descriptor_by_background_kind.has(background_kind):
			_descriptor_by_background_kind[background_kind] = stored_descriptor


func get_descriptor(event_id: String) -> Dictionary:
	var normalized_id := event_id.strip_edges()
	if not _descriptors.has(normalized_id):
		return {}
	return (_descriptors[normalized_id] as Dictionary).duplicate(true)


func get_descriptor_ids() -> Array[String]:
	var result: Array[String] = []
	for event_id_value: Variant in _descriptors.keys():
		var event_id := str(event_id_value)
		result.append(event_id)
	result.sort()
	return result


func get_descriptor_for_background(background_kind: String) -> Dictionary:
	var normalized_kind := background_kind.strip_edges().to_lower()
	if not _descriptor_by_background_kind.has(normalized_kind):
		return {}
	return (_descriptor_by_background_kind[normalized_kind] as Dictionary).duplicate(true)


func validate_registry() -> Dictionary:
	var errors: Array[String] = []
	for event_id_value: Variant in _descriptor_source.keys():
		var event_id := str(event_id_value)
		var descriptor_value: Variant = _descriptor_source[event_id_value]
		if not (descriptor_value is Dictionary):
			errors.append("descriptor_not_dictionary:%s" % event_id)
			continue
		var report := validate_descriptor(descriptor_value as Dictionary)
		for error_value: Variant in report.get("errors", []):
			errors.append("%s:%s" % [event_id, str(error_value)])
		if str((descriptor_value as Dictionary).get("id", "")) != event_id:
			errors.append("%s:registry_id_mismatch" % event_id)
	return {"accepted": errors.is_empty(), "errors": errors}


static func validate_descriptor(descriptor: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	var descriptor_presentation: Variant = descriptor.get("presentation", {})
	var portrait_kind := str(descriptor_presentation.get("portrait_kind", "generic_npc")) if descriptor_presentation is Dictionary else "generic_npc"
	_validate_exact_keys(
		descriptor,
		REQUIRED_DESCRIPTOR_KEYS,
		OPTIONAL_DESCRIPTOR_KEYS,
		"descriptor",
		errors
	)
	for key in ["id", "speaker_key", "title_key", "description_key", "background_kind"]:
		if str(descriptor.get(key, "")).strip_edges().is_empty():
			errors.append("descriptor_empty_%s" % key)
	var intro_value: Variant = descriptor.get("intro_line_keys", null)
	if not (intro_value is Array) or (intro_value as Array).is_empty():
		errors.append("descriptor_empty_intro")
	else:
		for line_index in range((intro_value as Array).size()):
			_validate_dialogue_line(
				(intro_value as Array)[line_index],
				"descriptor_intro:%d" % line_index,
				errors, portrait_kind
			)
	var phase_ids: Array[String] = []
	var phases_value: Variant = descriptor.get("phases", null)
	if not (phases_value is Array):
		errors.append("descriptor_phases_not_array")
	else:
		for phase_index in range((phases_value as Array).size()):
			var phase_value: Variant = (phases_value as Array)[phase_index]
			if not (phase_value is Dictionary):
				errors.append("phase_not_dictionary:%d" % phase_index)
				continue
			var phase := phase_value as Dictionary
			_validate_exact_keys(
				phase,
				REQUIRED_PHASE_KEYS,
				OPTIONAL_PHASE_KEYS,
				"phase:%d" % phase_index,
				errors
			)
			var phase_id := str(phase.get("id", "")).strip_edges()
			if phase_id.is_empty() or phase_id in [FINAL_PHASE_ID, COMPLETE_PHASE_ID]:
				errors.append("phase_invalid_id:%d" % phase_index)
			elif phase_ids.has(phase_id):
				errors.append("phase_duplicate_id:%s" % phase_id)
			else:
				phase_ids.append(phase_id)
			if str(phase.get("question_key", "")).strip_edges().is_empty():
				errors.append("phase_empty_question:%s" % phase_id)
			_validate_options(phase.get("options", null), "phase:%s" % phase_id, errors, portrait_kind)
	if str(descriptor.get("final_question_key", "")).strip_edges().is_empty():
		errors.append("descriptor_empty_final_question")
	_validate_options(descriptor.get("final_options", null), "final", errors, portrait_kind)
	_validate_next_phase_targets(descriptor, phase_ids, errors)
	var presentation_value: Variant = descriptor.get("presentation", {})
	if not (presentation_value is Dictionary):
		errors.append("descriptor_presentation_not_dictionary")
	else:
		_validate_allowed_keys(
			presentation_value as Dictionary,
			PRESENTATION_KEYS,
			"presentation",
			errors
		)
		_validate_portrait_pose(presentation_value as Dictionary, "presentation", errors)
	var context_keys_value: Variant = descriptor.get("context_line_keys", {})
	if descriptor.has("context_line_keys") and not (context_keys_value is Dictionary):
		errors.append("descriptor_context_line_keys_not_dictionary")
	elif descriptor.has("context_line_keys"):
		var context_keys := context_keys_value as Dictionary
		_validate_exact_keys(
			context_keys,
			["perk", "guardian", "none"],
			[],
			"context_line_keys",
			errors
		)
		for context_kind in ["perk", "guardian", "none"]:
			if context_keys.has(context_kind) and str(
				context_keys.get(context_kind, "")
			).strip_edges().is_empty():
				errors.append("context_line_keys_empty_%s" % context_kind)
	return {"accepted": errors.is_empty(), "errors": errors}


static func _validate_options(value: Variant, scope: String, errors: Array[String], portrait_kind: String = "generic_npc") -> void:
	if not (value is Array) or (value as Array).is_empty():
		errors.append("%s_empty_options" % scope)
		return
	var suffixes: Array[String] = []
	for option_index in range((value as Array).size()):
		var option_value: Variant = (value as Array)[option_index]
		if not (option_value is Dictionary):
			errors.append("%s_option_not_dictionary:%d" % [scope, option_index])
			continue
		var option := option_value as Dictionary
		_validate_exact_keys(
			option,
			REQUIRED_OPTION_KEYS,
			[],
			"%s_option:%d" % [scope, option_index],
			errors
		)
		var suffix := str(option.get("action_suffix", "")).strip_edges()
		if suffix.is_empty():
			errors.append("%s_empty_action_suffix:%d" % [scope, option_index])
		elif suffixes.has(suffix):
			errors.append("%s_duplicate_action_suffix:%s" % [scope, suffix])
		else:
			suffixes.append(suffix)
		for key in ["label_key", "next_phase"]:
			if str(option.get(key, "")).strip_edges().is_empty():
				errors.append("%s_empty_%s:%s" % [scope, key, suffix])
		_validate_response_lines(
			option.get("reply_key", null),
			"%s_reply:%s" % [scope, suffix],
			errors, portrait_kind
		)
		_validate_response_lines(
			option.get("fail_key", null),
			"%s_fail:%s" % [scope, suffix],
			errors, portrait_kind
		)
		for dictionary_key in ["cost", "conditions", "effect"]:
			if not (option.get(dictionary_key, null) is Dictionary):
				errors.append("%s_%s_not_dictionary:%s" % [scope, dictionary_key, suffix])
		_validate_conditions(option.get("conditions", {}), scope, suffix, errors)
		_validate_effect(option.get("effect", {}), scope, suffix, errors, portrait_kind)


static func _validate_conditions(
	value: Variant,
	scope: String,
	suffix: String,
	errors: Array[String]
) -> void:
	if not (value is Dictionary):
		return
	var conditions := value as Dictionary
	_validate_allowed_keys(conditions, CONDITION_KEYS, "%s_conditions:%s" % [scope, suffix], errors)
	for lane in CONDITION_KEYS:
		var terms_value: Variant = conditions.get(lane, [])
		if not (terms_value is Array):
			errors.append("%s_%s_not_array:%s" % [scope, lane, suffix])
			continue
		for term_index in range((terms_value as Array).size()):
			var term_value: Variant = (terms_value as Array)[term_index]
			if not (term_value is Dictionary):
				errors.append("%s_%s_term_not_dictionary:%d" % [scope, lane, term_index])
				continue
			var term := term_value as Dictionary
			_validate_exact_keys(
				term,
				CONDITION_TERM_KEYS,
				[],
				"%s_%s_term:%d" % [scope, lane, term_index],
				errors
			)
			if str(term.get("source", "")) not in CONDITION_SOURCES:
				errors.append("%s_%s_unknown_source:%d" % [scope, lane, term_index])
			if str(term.get("key", "")).strip_edges().is_empty():
				errors.append("%s_%s_empty_key:%d" % [scope, lane, term_index])
			if str(term.get("reason_key", "")).strip_edges().is_empty():
				errors.append("%s_%s_empty_reason:%d" % [scope, lane, term_index])


static func _validate_effect(
	value: Variant,
	scope: String,
	suffix: String,
	errors: Array[String],
	portrait_kind: String = "generic_npc"
) -> void:
	if not (value is Dictionary):
		return
	var effect := value as Dictionary
	_validate_allowed_keys(effect, EFFECT_KEYS, "%s_effect:%s" % [scope, suffix], errors)
	if effect.get("items", null) is Dictionary:
		var items := effect["items"] as Dictionary
		_validate_exact_keys(items, ["fill_active_slots"], [], "items", errors)
		if typeof(items.get("fill_active_slots", null)) != TYPE_STRING or str(items.get("fill_active_slots", "")) not in ActiveItemCatalog.CATALOG_ORDER:
			errors.append("%s_items_unknown_active_item:%s" % [scope, suffix])
	for key in effect.keys():
		if not (effect.get(key, null) is Dictionary):
			errors.append("%s_effect_%s_not_dictionary:%s" % [scope, str(key), suffix])
	if effect.get("combat", null) is Dictionary:
		var combat := effect["combat"] as Dictionary
		_validate_exact_keys(combat, ["encounter_id", "victory_reply_key", "defeat_reply_key"], [], "combat", errors)
		if not (combat.get("encounter_id") is String) or str(combat.get("encounter_id", "")).strip_edges().is_empty():
			errors.append("combat_empty_encounter_id:%s" % suffix)
		for outcome in ["victory", "defeat"]:
			_validate_response_lines(combat.get("%s_reply_key" % outcome), "combat_%s:%s" % [outcome, suffix], errors, portrait_kind)
	var presentation_value: Variant = effect.get("presentation", {})
	if presentation_value is Dictionary:
		var presentation := presentation_value as Dictionary
		_validate_allowed_keys(presentation, EFFECT_PRESENTATION_KEYS, "%s_presentation:%s" % [scope, suffix], errors)
		_validate_portrait_pose(presentation, "%s_presentation:%s" % [scope, suffix], errors, portrait_kind)
		if presentation.has("currency_fx"):
			var currency_value: Variant = presentation.get("currency_fx")
			if not (currency_value is Dictionary):
				errors.append("%s_currency_fx_not_dictionary:%s" % [scope, suffix])
			else:
				var currency_fx := currency_value as Dictionary
				_validate_exact_keys(currency_fx, ["kind"], [], "currency_fx", errors)
				if str(currency_fx.get("kind", "")) not in ["spend", "gain"]:
					errors.append("%s_currency_fx_unknown_kind:%s" % [scope, suffix])


static func _validate_next_phase_targets(
	descriptor: Dictionary,
	phase_ids: Array[String],
	errors: Array[String]
) -> void:
	var phases_value: Variant = descriptor.get("phases", [])
	if phases_value is Array:
		for phase_value: Variant in phases_value as Array:
			if not (phase_value is Dictionary):
				continue
			for option_value: Variant in (phase_value as Dictionary).get("options", []):
				if not (option_value is Dictionary):
					continue
				var next_phase := str((option_value as Dictionary).get("next_phase", ""))
				if next_phase != FINAL_PHASE_ID and not phase_ids.has(next_phase):
					errors.append("unknown_next_phase:%s" % next_phase)
	var final_value: Variant = descriptor.get("final_options", [])
	if final_value is Array:
		for option_value: Variant in final_value as Array:
			if (
				option_value is Dictionary
				and str((option_value as Dictionary).get("next_phase", "")) != COMPLETE_PHASE_ID
			):
				errors.append("final_option_must_complete")


static func _validate_response_lines(value: Variant, scope: String, errors: Array[String], portrait_kind: String = "generic_npc") -> void:
	if value is Array:
		if (value as Array).is_empty():
			errors.append("%s_empty_response" % scope)
		for index in range((value as Array).size()):
			_validate_dialogue_line(value[index], "%s:%d" % [scope, index], errors, portrait_kind)
		return
	_validate_dialogue_line(value, scope, errors, portrait_kind)


static func _validate_dialogue_line(
	value: Variant,
	scope: String,
	errors: Array[String],
	portrait_kind: String = "generic_npc"
) -> void:
	if typeof(value) == TYPE_STRING:
		if str(value).strip_edges().is_empty():
			errors.append("%s_empty_text_key" % scope)
		return
	if not (value is Dictionary):
		errors.append("%s_not_string_or_dictionary" % scope)
		return
	var line := value as Dictionary
	_validate_exact_keys(line, ["text_key"], ["speaker_key", "style", "portrait_pose"], scope, errors)
	if typeof(line.get("text_key", null)) != TYPE_STRING or str(
		line.get("text_key", "")
	).strip_edges().is_empty():
		errors.append("%s_empty_text_key" % scope)
	if line.has("speaker_key") and typeof(line.get("speaker_key", null)) != TYPE_STRING:
		errors.append("%s_speaker_key_not_string" % scope)
	if line.has("style"):
		var style_value: Variant = line.get("style", null)
		if typeof(style_value) != TYPE_STRING or str(style_value) not in DIALOGUE_LINE_STYLES:
			errors.append("%s_unknown_style" % scope)
	_validate_portrait_pose(line, scope, errors, portrait_kind)


static func is_scene_portrait_kind(kind: String) -> bool:
	return kind in PORTRAIT_KINDS and kind != "generic_npc"


static func _validate_portrait_pose(value: Dictionary, scope: String, errors: Array[String], inherited_kind: String = "generic_npc") -> void:
	if value.has("portrait_kind") and (
		typeof(value.get("portrait_kind", null)) != TYPE_STRING
		or str(value.get("portrait_kind", "")) not in PORTRAIT_KINDS
	):
		errors.append("%s_invalid_portrait_kind" % scope)
	if value.has("portrait_pose") and (
		typeof(value.get("portrait_pose", null)) != TYPE_STRING
		or str(value.get("portrait_pose", "")) not in PORTRAIT_POSES_BY_KIND.get(str(value.get("portrait_kind", inherited_kind)), [])
	):
		errors.append("%s_invalid_portrait_pose" % scope)


static func _validate_exact_keys(
	value: Dictionary,
	required: Array[String],
	optional: Array[String],
	scope: String,
	errors: Array[String]
) -> void:
	for key in required:
		if not value.has(key):
			errors.append("%s_missing_%s" % [scope, key])
	var allowed := required.duplicate()
	allowed.append_array(optional)
	_validate_allowed_keys(value, allowed, scope, errors)


static func _validate_allowed_keys(
	value: Dictionary,
	allowed: Array[String],
	scope: String,
	errors: Array[String]
) -> void:
	for key_value: Variant in value.keys():
		var key := str(key_value)
		if not allowed.has(key):
			errors.append("%s_unknown_%s" % [scope, key])
