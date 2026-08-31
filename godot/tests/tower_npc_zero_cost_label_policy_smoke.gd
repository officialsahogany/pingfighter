extends SceneTree

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkOverlayRenderer := preload(
	"res://scripts/hud/runtime_perk_overlay_renderer.gd"
)
const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)
const TowerAscentNodeModalState := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_state.gd"
)

const NODE_KINDS: Array[String] = [
	"rest",
	"guardian_spring",
	"shop",
	"training",
	"fallen_monk",
	"taiji_elder",
]
const CARD_RECT := Rect2(0.0, 0.0, 432.0, 438.0)

var _failures: Array[String] = []


func _initialize() -> void:
	var zero_hidden_count := 0
	var paid_preserved_count := 0
	var status_preserved_count := 0
	var hover_target_only_count := 0
	for locale_value in LanguageSettings.SUPPORTED_LANGUAGES:
		var locale := str(locale_value)
		LanguageSettings.set_test_locale_override(locale)
		var free_text := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_FREE
		)
		var zero_gold_text := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_GOLD,
			{"amount": 0}
		)
		var zero_muhon_text := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_MUHON,
			{"amount": 0}
		)
		var paid_gold_text := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_GOLD,
			{"amount": 137}
		)
		var paid_muhon_text := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_COST_MUHON,
			{"amount": 241}
		)
		var sold_out_text := TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_SHOP_SOLD_OUT
		)
		for node_kind in NODE_KINDS:
			var raw_actions: Array[Dictionary] = [
				_build_action("free", free_text),
				_build_action("zero_gold", zero_gold_text, 0),
				_build_action("zero_muhon", zero_muhon_text),
				_build_action("paid_gold", paid_gold_text, 137),
				_build_action("paid_muhon", paid_muhon_text),
				_build_action("status", sold_out_text, 0),
			]
			var raw_snapshot := raw_actions.duplicate(true)
			var modal := TowerAscentNodeModalState.new()
			modal.open(
				"policy:%s:%s" % [locale, node_kind],
				node_kind,
				{"gold": 999, "muhon": 999},
				raw_actions
			)
			var actions: Array = modal.build_view_model().get("actions", [])
			for action_id in ["free", "zero_gold", "zero_muhon"]:
				_expect(
					str(_find_action(actions, action_id).get("cost_text", "")) == "",
					"%s %s must hide zero-cost display action %s"
					% [locale, node_kind, action_id]
				)
				zero_hidden_count += 1
			_expect(
				str(_find_action(actions, "paid_gold").get("cost_text", ""))
				== paid_gold_text,
				"%s %s must preserve the paid gold label" % [locale, node_kind]
			)
			_expect(
				str(_find_action(actions, "paid_muhon").get("cost_text", ""))
				== paid_muhon_text,
				"%s %s must preserve the paid muhon label" % [locale, node_kind]
			)
			paid_preserved_count += 2
			_expect(
				str(_find_action(actions, "status").get("cost_text", "")) == sold_out_text,
				"%s %s must preserve non-cost status copy even when cost_gold is zero"
				% [locale, node_kind]
			)
			status_preserved_count += 1
			_expect(
				raw_actions == raw_snapshot,
				"%s %s display normalization must not mutate gameplay action payloads"
				% [locale, node_kind]
			)

			var renderer := RuntimePerkOverlayRenderer.new()
			var free_hover := renderer.build_tower_node_hover_detail_layout(
				_find_action(actions, "free"),
				CARD_RECT
			)
			var free_hover_text := _rows_text(free_hover.get("rows", []))
			_expect(
				free_hover_text == "TARGET_TOKEN",
				"%s %s zero-cost hover must retain only the target without a dangling cost label; got %s"
				% [locale, node_kind, free_hover_text]
			)
			var paid_hover := renderer.build_tower_node_hover_detail_layout(
				_find_action(actions, "paid_gold"),
				CARD_RECT
			)
			var paid_hover_text := _rows_text(paid_hover.get("rows", []))
			_expect(
				paid_hover_text.contains("TARGET_TOKEN")
				and paid_hover_text.contains(paid_gold_text),
				"%s %s paid hover must retain both target and localized cost"
				% [locale, node_kind]
			)
			hover_target_only_count += 1

	LanguageSettings.set_test_locale_override("")
	if _failures.is_empty():
		print(
			"tower_npc_zero_cost_label_policy_seal: nodes=%d locales=%d zero_hidden=%d paid_preserved=%d status_preserved=%d hover_target_only=%d payload_unchanged=1"
			% [
				NODE_KINDS.size(),
				LanguageSettings.SUPPORTED_LANGUAGES.size(),
				zero_hidden_count,
				paid_preserved_count,
				status_preserved_count,
				hover_target_only_count,
			]
		)
		print("tower_npc_zero_cost_label_policy_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _build_action(action_id: String, cost_text: String, cost_gold: int = 0) -> Dictionary:
	return {
		"id": action_id,
		"label": action_id,
		"cost_text": cost_text,
		"cost_gold": cost_gold,
		"payload": {
			"presentation": {
				"target": "TARGET_TOKEN",
			},
		},
	}


func _find_action(actions: Array, action_id: String) -> Dictionary:
	for action_value in actions:
		if action_value is Dictionary:
			var action := action_value as Dictionary
			if str(action.get("id", "")) == action_id:
				return action
	return {}


func _rows_text(rows: Array) -> String:
	var text_rows: PackedStringArray = []
	for row in rows:
		text_rows.append(str(row))
	return "\n".join(text_rows)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
