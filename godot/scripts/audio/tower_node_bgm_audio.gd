extends RefCounted

## Owns the three Tower node-map BGM specs and their lazy player cache. Track
## selection and lifecycle timing belong to tower_node_bgm_controller.gd;
## playback, mute state, loop-safe stream duplication, and bus policy remain in
## GameAudio.

const CELESTIAL_BELL_SANCTUARY_ID := "tower_node_celestial_bell_sanctuary"
const ANCIENT_BELL_ASCENSION_ID := "tower_node_ancient_bell_ascension"
const ANCIENT_CHIME_ASCENSION_ID := "tower_node_ancient_chime_ascension"

const BGM_GAIN := 0.9
const BGM_IDS: Array[String] = [
	CELESTIAL_BELL_SANCTUARY_ID,
	ANCIENT_BELL_ASCENSION_ID,
	ANCIENT_CHIME_ASCENSION_ID,
]
const BGM_SPECS := {
	CELESTIAL_BELL_SANCTUARY_ID: {
		"player_name": "TowerNodeCelestialBellSanctuaryBgm",
		"path": "res://assets/bgm/tower_node_celestial_bell_sanctuary.ogg",
		"gain": BGM_GAIN,
	},
	ANCIENT_BELL_ASCENSION_ID: {
		"player_name": "TowerNodeAncientBellAscensionBgm",
		"path": "res://assets/bgm/tower_node_ancient_bell_ascension.ogg",
		"gain": BGM_GAIN,
	},
	ANCIENT_CHIME_ASCENSION_ID: {
		"player_name": "TowerNodeAncientChimeAscensionBgm",
		"path": "res://assets/bgm/tower_node_ancient_chime_ascension.ogg",
		"gain": BGM_GAIN,
	},
}

var _players: Dictionary = {}


func get_bgm_ids() -> Array[String]:
	return BGM_IDS.duplicate()


func get_spec(bgm_id: String) -> Dictionary:
	var value: Variant = BGM_SPECS.get(bgm_id, null)
	return value as Dictionary if value is Dictionary else {}


func create_and_cache_player(
	bgm_id: String,
	create_player: Callable
) -> AudioStreamPlayer:
	var spec := get_spec(bgm_id)
	if spec.is_empty() or not create_player.is_valid():
		return null
	var value: Variant = create_player.call(
		str(spec.get("player_name", "")),
		str(spec.get("path", "")),
		float(spec.get("gain", 1.0))
	)
	if value is AudioStreamPlayer:
		_players[bgm_id] = value
		return value as AudioStreamPlayer
	return null


func get_player(bgm_id: String) -> AudioStreamPlayer:
	var value: Variant = _players.get(bgm_id, null)
	return value as AudioStreamPlayer if value is AudioStreamPlayer else null


func get_players() -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for bgm_id: String in BGM_IDS:
		var player := get_player(bgm_id)
		if player != null:
			result.append(player)
	return result
