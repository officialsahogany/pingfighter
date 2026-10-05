extends RefCounted

const MODULES := {
	"game_audio": {
		"path": "res://scripts/audio/game_audio.gd",
		"label": "game audio",
	},
	"hud_orb_dent_presentation": {
		"path": "res://scripts/effects/hud_orb_dent_presentation.gd",
		"label": "HUD bumper orb dent presentation",
	},
	"hud_dash_pocket_alert_presentation": {
		"path": "res://scripts/effects/hud_dash_pocket_alert_presentation.gd",
		"label": "HUD dash orb wall-pocket alert presentation",
	},
	"currency_gain_rise_state": {
		"path": "res://scripts/effects/currency_gain_rise_state.gd",
		"label": "currency gain rise presentation (feedback28 D2)",
	},
	"score_concede_breach_state": {
		"path": "res://scripts/effects/score_concede_breach_state.gd",
		"label": "score concede goal-line breach presentation (W1)",
	},
	"instant_kill_state": {
		"path": "res://scripts/effects/instant_kill_state.gd",
		"label": "instant kill presentation (point-blank shield kiting / shadow step goal)",
	},
	"scoring_feel_runtime": {
		"path": "res://scripts/core/scoring_feel_runtime.gd",
		"label": "scoring feel experiment runtime (proposal B: stagger, sweet spot, momentum, score beat)",
	},
	"battle_feedback_state": {
		"path": "res://scripts/effects/battle_feedback_state.gd",
		"label": "battle feedback state",
	},
	"battle_effects_update_controller": {
		"path": "res://scripts/effects/battle_effects_update_controller.gd",
		"label": "battle effects update controller",
	},
	"impact_effects": {
		"path": "res://scripts/effects/impact_effects.gd",
		"label": "impact effects state",
	},
	"impact_effects_renderer": {
		"path": "res://scripts/effects/impact_effects_renderer.gd",
		"label": "impact effects renderer",
	},
	"impact_effect_payload_factory": {
		"path": "res://scripts/effects/impact_effect_payload_factory.gd",
		"label": "impact effect payload factory",
	},
}


func get_spec(key: String) -> Dictionary:
	if MODULES.has(key):
		return MODULES[key]
	return {}
