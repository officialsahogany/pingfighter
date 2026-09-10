extends RefCounted

## Owns the shared combat BGM catalog, its ordered 23-track pool, the stage 8+
## 4-track pool, and the lazy player cache. Selection and playback state remain
## in StageBgmPlaybackController.

const STAGE1_BGM_PATH := "res://assets/bgm/stage1_shamanic_bell_rite_bgm.ogg"
const STAGE1_BGM_REVERSE_WAV_PATH := "res://assets/bgm/stage1_shamanic_bell_rite_bgm.wav"
const STAGE1_BGM_STREAMING_REVERSE_FIXTURE_ENV := "STUTTER_E_DISABLE_STAGE1_OGG_FIXTURE"
const STAGE1_BGM_GAIN := 0.8
const DEFAULT_BATTLE_BGM_GAIN := 0.8
const ALLOW_IMMEDIATE_REPEAT := true

const BATTLE_BGM_NAMES := [
	"stage1",
	"battle_cheonggye_drums_v1",
	"battle_cheonggye_drums_v2",
	"battle_gut_fire",
	"battle_gut_pulse",
	"battle_gwangju_drum_spiral",
	"battle_gyeonggi_drum_frenzy_v1",
	"battle_gyeonggi_drum_frenzy_v2",
	"battle_mudang_fire_ring",
	"battle_mudang_pulse",
	"battle_gutpan_drumbeat_v1",
	"battle_gutpan_drumbeat_v2",
	"battle_gutpan_drumbeat_v3",
	"battle_gutpan_drumbeat_v5",
	"battle_gutpan_drumbeat_v6",
	"battle_gutpan_drumbeat_v7",
	"battle_gutpan_wave",
	"battle_dalgut_whirlwind",
	"battle_moonlight_chaser",
	"battle_fleeing_shadow",
	"battle_mudang_drum_rotation",
	"battle_drumbeat_rampage",
	"battle_drum_charge",
]

# Stage 8 and above swap the shared 23-track pool for a dedicated late-floor
# set. Battle-node entry draws one member of this list instead.
const DEEP_STAGE_MIN := 8
const DEEP_STAGE_BGM_NAMES := [
	"battle_deep_joseon_dalbuk_mv2",
	"battle_deep_jongso_buk_dapdap",
	"battle_deep_jongsori_gyeongro",
	"battle_deep_muyong_rhythm",
]

# General audio setup only restores shared mute state. The battle-loading path
# selects and materializes exactly one pool member later.
const SETUP_STEP_COUNT := 1
const BGM_SPECS := {
	"stage1": {"player_name": "Stage1Bgm", "path": STAGE1_BGM_PATH, "gain": STAGE1_BGM_GAIN},
	"battle_cheonggye_drums_v1": {"player_name": "BattleCheonggyeDrumsV1Bgm", "path": "res://assets/bgm/battle_cheonggye_drums_v1.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_cheonggye_drums_v2": {"player_name": "BattleCheonggyeDrumsV2Bgm", "path": "res://assets/bgm/battle_cheonggye_drums_v2.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gut_fire": {"player_name": "BattleGutFireBgm", "path": "res://assets/bgm/battle_gut_fire.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gut_pulse": {"player_name": "BattleGutPulseBgm", "path": "res://assets/bgm/battle_gut_pulse.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gwangju_drum_spiral": {"player_name": "BattleGwangjuDrumSpiralBgm", "path": "res://assets/bgm/battle_gwangju_drum_spiral.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gyeonggi_drum_frenzy_v1": {"player_name": "BattleGyeonggiDrumFrenzyV1Bgm", "path": "res://assets/bgm/battle_gyeonggi_drum_frenzy_v1.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gyeonggi_drum_frenzy_v2": {"player_name": "BattleGyeonggiDrumFrenzyV2Bgm", "path": "res://assets/bgm/battle_gyeonggi_drum_frenzy_v2.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_mudang_fire_ring": {"player_name": "BattleMudangFireRingBgm", "path": "res://assets/bgm/battle_mudang_fire_ring.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_mudang_pulse": {"player_name": "BattleMudangPulseBgm", "path": "res://assets/bgm/battle_mudang_pulse.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gutpan_drumbeat_v1": {"player_name": "BattleGutpanDrumbeatV1Bgm", "path": "res://assets/bgm/battle_gutpan_drumbeat_v1.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	# Source "굿판의 북소리 (1)" is the only strong quiet outlier in the set.
	"battle_gutpan_drumbeat_v2": {"player_name": "BattleGutpanDrumbeatV2Bgm", "path": "res://assets/bgm/battle_gutpan_drumbeat_v2.ogg", "gain": 1.0},
	"battle_gutpan_drumbeat_v3": {"player_name": "BattleGutpanDrumbeatV3Bgm", "path": "res://assets/bgm/battle_gutpan_drumbeat_v3.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gutpan_drumbeat_v5": {"player_name": "BattleGutpanDrumbeatV5Bgm", "path": "res://assets/bgm/battle_gutpan_drumbeat_v5.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gutpan_drumbeat_v6": {"player_name": "BattleGutpanDrumbeatV6Bgm", "path": "res://assets/bgm/battle_gutpan_drumbeat_v6.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gutpan_drumbeat_v7": {"player_name": "BattleGutpanDrumbeatV7Bgm", "path": "res://assets/bgm/battle_gutpan_drumbeat_v7.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_gutpan_wave": {"player_name": "BattleGutpanWaveBgm", "path": "res://assets/bgm/battle_gutpan_wave.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_dalgut_whirlwind": {"player_name": "BattleDalgutWhirlwindBgm", "path": "res://assets/bgm/battle_dalgut_whirlwind.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	# Source "달빛 추격자" is the only strong loud outlier in the set.
	"battle_moonlight_chaser": {"player_name": "BattleMoonlightChaserBgm", "path": "res://assets/bgm/battle_moonlight_chaser.ogg", "gain": 0.6},
	"battle_fleeing_shadow": {"player_name": "BattleFleeingShadowBgm", "path": "res://assets/bgm/battle_fleeing_shadow.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	# Source "무당북 회전" is a secondary quiet outlier with safe peak headroom.
	"battle_mudang_drum_rotation": {"player_name": "BattleMudangDrumRotationBgm", "path": "res://assets/bgm/battle_mudang_drum_rotation.ogg", "gain": 0.95},
	"battle_drumbeat_rampage": {"player_name": "BattleDrumbeatRampageBgm", "path": "res://assets/bgm/battle_drumbeat_rampage.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_drum_charge": {"player_name": "BattleDrumChargeBgm", "path": "res://assets/bgm/battle_drum_charge.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	# Stage 8+ set. Measured mean volume: mv2 -17.6, dapdap -16.3, gyeongro -18.4,
	# rhythm -18.4 dB against the -15.6~-17.0 dB band the 0.8 pool sits in.
	"battle_deep_joseon_dalbuk_mv2": {"player_name": "BattleDeepJoseonDalbukMv2Bgm", "path": "res://assets/bgm/battle_deep_joseon_dalbuk_mv2.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	"battle_deep_jongso_buk_dapdap": {"player_name": "BattleDeepJongsoBukDapdapBgm", "path": "res://assets/bgm/battle_deep_jongso_buk_dapdap.ogg", "gain": DEFAULT_BATTLE_BGM_GAIN},
	# Quiet outliers with safe peak headroom (-2.9 dB / -4.4 dB).
	"battle_deep_jongsori_gyeongro": {"player_name": "BattleDeepJongsoriGyeongroBgm", "path": "res://assets/bgm/battle_deep_jongsori_gyeongro.ogg", "gain": 0.9},
	"battle_deep_muyong_rhythm": {"player_name": "BattleDeepMuyongRhythmBgm", "path": "res://assets/bgm/battle_deep_muyong_rhythm.ogg", "gain": 0.9},
}

var _players: Dictionary = {}


func get_bgm_ids() -> Array[String]:
	# Full catalog: the shared pool followed by the stage 8+ set.
	var ids := _copy_ids(BATTLE_BGM_NAMES)
	ids.append_array(_copy_ids(DEEP_STAGE_BGM_NAMES))
	return ids


func get_stage_pool(stage: int) -> Array[String]:
	if stage < 1:
		return []
	if stage >= DEEP_STAGE_MIN:
		return _copy_ids(DEEP_STAGE_BGM_NAMES)
	return _copy_ids(BATTLE_BGM_NAMES)


func get_spec(bgm_id: String) -> Dictionary:
	var value: Variant = BGM_SPECS.get(bgm_id, null)
	if not (value is Dictionary):
		return {}
	var spec: Dictionary = value
	if bgm_id == "stage1" and OS.has_environment(STAGE1_BGM_STREAMING_REVERSE_FIXTURE_ENV):
		spec = spec.duplicate()
		spec["path"] = STAGE1_BGM_REVERSE_WAV_PATH
	return spec


func get_stream_path(bgm_id: String) -> String:
	return str(get_spec(bgm_id).get("path", ""))


func get_required_stream_paths(should_include: Callable) -> Array[String]:
	var paths: Array[String] = []
	for bgm_id: String in get_bgm_ids():
		if should_include.is_valid() and not bool(should_include.call(bgm_id)):
			continue
		paths.append(get_stream_path(bgm_id))
	return paths


func create_and_cache_player(bgm_id: String, create_player: Callable) -> AudioStreamPlayer:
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


func set_player(bgm_id: String, player: AudioStreamPlayer) -> void:
	if BGM_SPECS.has(bgm_id):
		_players[bgm_id] = player


func get_players() -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for bgm_id: String in get_bgm_ids():
		var player := get_player(bgm_id)
		if player != null:
			result.append(player)
	return result


func _copy_ids(source: Array) -> Array[String]:
	var result: Array[String] = []
	for value: Variant in source:
		result.append(str(value))
	return result
