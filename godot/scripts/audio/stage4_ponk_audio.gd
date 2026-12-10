extends RefCounted

## Owns Stage 4 Ponk cue metadata, eager setup order, ordered prewarm
## projection, and player cache. Magnetic loop mutation remains with GameAudio.

const CUE_IDS := ["moon_shoot", "fragment_shoot", "temple_hit", "birdkill", "magnetic", "meditation", "meditation_after", "illusion", "biyeon_wind_curve", "biyeon_azure_vortex", "biyeon_vortex_toss", "biyeon_wind_veil", "ure_triple_thunder_cast", "ure_triple_thunder_strike", "ure_resonance_cast", "ure_resonance_blink", "ure_domain_deploy", "ure_domain_pulse"]
const CUE_SPECS := {
	"moon_shoot": {
		"player_name": "Stage4MoonShootSfx",
		"path": "res://assets/sounds/stage4moonshoot.wav",
		"gain_db": -4.0,
	},
	"fragment_shoot": {
		"player_name": "Stage4FragmentShootSfx",
		"path": "res://assets/sounds/stage4moonshoot2.wav",
		"gain_db": -5.0,
	},
	"temple_hit": {
		"player_name": "Stage4TempleHitSfx",
		"path": "res://assets/sounds/stage4hitting.wav",
		"gain_db": -5.0,
	},
	"birdkill": {
		"player_name": "Stage4BirdkillSfx",
		"path": "res://assets/sounds/birdkill.wav",
		"gain_db": -5.0,
	},
	"magnetic": {
		"player_name": "Stage4MagneticSfx",
		"path": "res://assets/sounds/magnetic.wav",
		"gain_db": -7.0,
	},
	"meditation": {
		"player_name": "Stage4MeditationSfx",
		"path": "res://assets/sounds/ponkmeditation.wav",
		"gain_db": -5.0,
	},
	"meditation_after": {
		"player_name": "Stage4MeditationAfterSfx",
		"path": "res://assets/sounds/meditationafter.wav",
		"gain_db": -5.0,
	},
	"illusion": {
		"player_name": "Stage4IllusionSfx",
		"path": "res://assets/sounds/ponkillusion.wav",
		"gain_db": -6.0,
	},
	"biyeon_wind_curve": {
		"player_name": "Stage4BiyeonWindCurveSfx",
		"path": "res://assets/sounds/stage4_biyeon_wind_curve_v1.wav",
		"gain_db": -3.5,
	},
	"biyeon_azure_vortex": {
		"player_name": "Stage4BiyeonAzureVortexSfx",
		"path": "res://assets/sounds/stage4_biyeon_azure_vortex_v1.wav",
		"gain_db": -4.5,
	},
	"biyeon_vortex_toss": {
		"player_name": "Stage4BiyeonVortexTossSfx",
		"path": "res://assets/sounds/stage4_biyeon_vortex_toss_v1.wav",
		"gain_db": -3.5,
	},
	"biyeon_wind_veil": {
		"player_name": "Stage4BiyeonWindVeilSfx",
		"path": "res://assets/sounds/stage4_biyeon_wind_veil_v1.wav",
		"gain_db": -3.0,
	},
	"ure_triple_thunder_cast": {
		"player_name": "Stage4UreTripleThunderCastSfx",
		"path": "res://assets/sounds/stage4_ure_triple_thunder_cast_v1.wav",
		"gain_db": -3.5,
	},
	"ure_triple_thunder_strike": {
		"player_name": "Stage4UreTripleThunderStrikeSfx",
		"path": "res://assets/sounds/stage4_ure_triple_thunder_strike_v1.wav",
		"gain_db": -2.5,
	},
	"ure_resonance_cast": {
		"player_name": "Stage4UreResonanceCastSfx",
		"path": "res://assets/sounds/stage4_ure_resonance_cast_v1.wav",
		"gain_db": -5.0,
	},
	"ure_resonance_blink": {
		"player_name": "Stage4UreResonanceBlinkSfx",
		"path": "res://assets/sounds/stage4_ure_resonance_blink_v1.wav",
		"gain_db": -4.0,
	},
	"ure_domain_deploy": {
		"player_name": "Stage4UreDomainDeploySfx",
		"path": "res://assets/sounds/stage4_ure_domain_deploy_v1.wav",
		"gain_db": -3.0,
	},
	"ure_domain_pulse": {
		"player_name": "Stage4UreDomainPulseSfx",
		"path": "res://assets/sounds/stage4_ure_domain_pulse_v1.wav",
		"gain_db": -2.5,
	},
}

var _players: Dictionary = {}


func setup(parent: Node, player_factory: Object) -> void:
	for cue_id: String in CUE_IDS:
		var spec: Dictionary = CUE_SPECS[cue_id]
		_players[cue_id] = player_factory.create(
			parent,
			str(spec.get("player_name", "")),
			str(spec.get("path", "")),
			float(spec.get("gain_db", 0.0))
		)


func get_cue_ids() -> Array[String]:
	var result: Array[String] = []
	for cue_id: String in CUE_IDS:
		result.append(cue_id)
	return result


func get_spec(cue_id: String) -> Dictionary:
	var value: Variant = CUE_SPECS.get(cue_id, null)
	return value as Dictionary if value is Dictionary else {}


func get_player(cue_id: String) -> AudioStreamPlayer:
	var value: Variant = _players.get(cue_id, null)
	return value as AudioStreamPlayer if value is AudioStreamPlayer else null


func set_player(cue_id: String, player: AudioStreamPlayer) -> void:
	if not CUE_SPECS.has(cue_id):
		return
	_players[cue_id] = player


func get_players() -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for cue_id: String in CUE_IDS:
		var player: AudioStreamPlayer = get_player(cue_id)
		if player != null:
			result.append(player)
	return result


func get_prewarm_stream_paths() -> Array[String]:
	var result: Array[String] = []
	for cue_id: String in CUE_IDS:
		result.append(str(CUE_SPECS[cue_id].get("path", "")))
	return result
