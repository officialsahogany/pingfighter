extends RefCounted

## Owns 벼리 화차 cue metadata, eager player-creation order, player cache, and
## SFX-bus projection. Playback (loop/pause, pitch) stays in GameAudio and event
## timing in blacksmith_turret_state. Sources are the original PingFighter cues:
## sounds/construction.wav, stage6beamcharge.wav (build complete), stage6bosshit.wav
## (turret destroyed) and defense_hit.wav (own missile hit). Blueprint placement,
## firing and the ball bounce reuse item_get / throw / paddle_hit.

const CUE_IDS := [
	"construction",
	"complete",
	"destroyed",
	"self_hit",
]
const CUE_SPECS := {
	"construction": {
		"player_name": "BlacksmithTurretConstructionSfx",
		"path": "res://assets/sounds/blacksmith_turret_construction.wav",
		"gain_db": -6.0,
	},
	"complete": {
		"player_name": "BlacksmithTurretCompleteSfx",
		"path": "res://assets/sounds/blacksmith_turret_complete.wav",
		"gain_db": -4.0,
	},
	"destroyed": {
		"player_name": "BlacksmithTurretDestroyedSfx",
		"path": "res://assets/sounds/blacksmith_turret_destroyed.wav",
		"gain_db": -3.0,
	},
	"self_hit": {
		"player_name": "BlacksmithTurretSelfHitSfx",
		"path": "res://assets/sounds/defense_hit.wav",
		"gain_db": -4.0,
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
	if CUE_SPECS.has(cue_id):
		_players[cue_id] = player


func get_players() -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for cue_id: String in CUE_IDS:
		var player := get_player(cue_id)
		if player != null:
			result.append(player)
	return result
