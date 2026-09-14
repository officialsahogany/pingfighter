extends RefCounted

## Owns UI cue metadata, step-0 prewarm/SFX projections, players, isolated pitch
## RNG and the Spring bed's private loop stream. GameAudio exposes semantic
## methods; the production input/presentation owners decide when they fire.

const UI_MOVE_SOUND_PATH := "res://assets/sounds/ui_move.wav"
const UI_CONFIRM_SOUND_PATH := "res://assets/sounds/ui_confirm.wav"
const UI_BACK_SOUND_PATH := "res://assets/sounds/ui_back.wav"
const UI_PERK_SELECT_SOUND_PATH := "res://assets/sounds/ui_perk_select.wav"
const CHARACTER_INFO_TOGGLE_SOUND_PATH := "res://assets/sounds/ui_character_info_toggle.wav"
const UI_MOVE_GAIN_DB := -9.0
const UI_CONFIRM_GAIN_DB := -7.0
const UI_BACK_GAIN_DB := -8.0
const UI_PERK_SELECT_GAIN_DB := 0.0
const CHARACTER_INFO_TOGGLE_GAIN_DB := 0.0

const SOUND_WORK1_IDS := ["ui_overtime_notice", "tower_spring_palm_touch", "tower_spring_chosik_learn", "ui_card_select", "ui_button_hover", "ui_button_click"]
const CUE_IDS := ["ui_move", "ui_confirm", "ui_back", "ui_perk_select", "character_info_toggle", "ui_overtime_notice", "tower_spring_palm_touch", "tower_spring_chosik_learn", "ui_card_select", "ui_button_hover", "ui_button_click", "tower_floor_reveal", "ember_panel_burn_out", "tower_route_node_hit", "tower_route_ember_pickup"]
const CUE_SPECS := {
	# 라운드 종료 전광판에서 진 쪽 불씨가 타들어 가는 순간의 단발(사용자 제공 FireballPassByWhoosh_SFXB_2.wav,
	# 2026-09-12 교체; 44.1k/16bit 로 정리해 편입, 최초 firequit.wav 는 폐기).
	"ember_panel_burn_out": {"player_name": "EmberPanelBurnOutSfx", "path": "res://assets/sounds/ember_panel_burn_out.wav", "gain_db": -5.0},
	# 노드 경로 선택(ROUTE_AIM) 공이 노드에 닿아 도착 플래시가 시작되는 프레임의 단발(사용자 제공
	# ESM MMO Game Magic Designed Holy Cast 04, 2026-09-14; 96k/24bit 원본을 44.1k/16bit fmt+data 로 정리해 편입).
	"tower_route_node_hit": {"player_name": "TowerRouteNodeHitSfx", "path": "res://assets/sounds/tower_route_node_hit.wav", "gain_db": -1.0},
	# 같은 장면에서 공이 불씨 픽업에 닿아 불씨 +1 이 확정되는 프레임의 단발(사용자 제공
	# ESM Victory Achievement FX 16, 2026-09-14; 44.1k/16bit PCM 은 그대로, 메타·트레일링 청크만 제거).
	"tower_route_ember_pickup": {"player_name": "TowerRouteEmberPickupSfx", "path": "res://assets/sounds/tower_route_ember_pickup.wav", "gain_db": -2.0},
	"ui_overtime_notice": {"player_name": "UiOvertimeNoticeSfx", "path": "res://assets/sounds/ui_overtime_notice.wav", "gain_db": -2.0},
	"tower_spring_palm_touch": {"player_name": "TowerSpringPalmTouchSfx", "path": "res://assets/sounds/tower_spring_palm_touch.wav", "gain_db": -6.0},
	"tower_spring_chosik_learn": {"player_name": "TowerSpringChosikLearnSfx", "path": "res://assets/sounds/tower_spring_chosik_learn.wav", "gain_db": -4.0},
	"ui_card_select": {"player_name": "UiCardSelectSfx", "path": "res://assets/sounds/ui_card_select.wav", "gain_db": -7.0},
	"ui_button_hover": {"player_name": "UiButtonHoverSfx", "path": "res://assets/sounds/ui_button_hover.wav", "gain_db": -14.0},
	"ui_button_click": {"player_name": "UiButtonClickSfx", "path": "res://assets/sounds/ui_button_click.wav", "gain_db": -9.0},
	# 노드 지도에서 새 층이 열려 층 소개 연출이 보이기 시작하는 프레임의 단발 앰비언트 스웰(ESM stealth dark air 04).
	"tower_floor_reveal": {"player_name": "TowerFloorRevealSfx", "path": "res://assets/sounds/tower_floor_reveal.wav", "gain_db": -6.0},
	"ui_move": {"player_name": "UiMoveSfx", "path": UI_MOVE_SOUND_PATH, "gain_db": UI_MOVE_GAIN_DB},
	"ui_confirm": {"player_name": "UiConfirmSfx", "path": UI_CONFIRM_SOUND_PATH, "gain_db": UI_CONFIRM_GAIN_DB},
	"ui_back": {"player_name": "UiBackSfx", "path": UI_BACK_SOUND_PATH, "gain_db": UI_BACK_GAIN_DB},
	"ui_perk_select": {"player_name": "UiPerkSelectSfx", "path": UI_PERK_SELECT_SOUND_PATH, "gain_db": UI_PERK_SELECT_GAIN_DB},
	"character_info_toggle": {"player_name": "CharacterInfoToggleSfx", "path": CHARACTER_INFO_TOGGLE_SOUND_PATH, "gain_db": CHARACTER_INFO_TOGGLE_GAIN_DB},
}

var _players: Dictionary = {}
var _presentation_rng := RandomNumberGenerator.new()


func _init() -> void:
	_presentation_rng.randomize()


func setup(parent: Node, player_factory: Object) -> void:
	_presentation_rng.randomize()
	for cue_id: String in CUE_IDS:
		var spec: Dictionary = CUE_SPECS[cue_id]
		_players[cue_id] = player_factory.create(
			parent,
			str(spec.get("player_name", "")),
			str(spec.get("path", "")),
			float(spec.get("gain_db", 0.0))
		)
		var player := get_player(cue_id)
		if bool(spec.get("loop", false)) and player != null and player.stream is AudioStreamWAV:
			var stream := player.stream.duplicate() as AudioStreamWAV
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
			player.stream = stream


func play_cue(cue_id: String) -> void:
	var player := get_player(cue_id)
	if player == null or not is_instance_valid(player) or player.stream == null:
		return
	player.pitch_scale = _presentation_rng.randf_range(0.97, 1.03) if cue_id in ["ui_button_hover", "ui_button_click", "ui_card_select"] else 1.0
	player.play()
	if OS.get_environment("SOUND_WORK1_AUDIO_TRACE") == "1":
		print("[GameAudio] cue=%s frame=%d playing=%s" % [cue_id, Engine.get_process_frames(), player.playing])


func stop_cue(cue_id: String) -> void:
	var player := get_player(cue_id)
	if player != null and is_instance_valid(player):
		player.stop()


func get_cue_ids() -> Array[String]:
	return _copy_ids(CUE_IDS)


func get_spec(cue_id: String) -> Dictionary:
	var value: Variant = CUE_SPECS.get(cue_id, null)
	return value as Dictionary if value is Dictionary else {}


func get_player(cue_id: String) -> AudioStreamPlayer:
	var value: Variant = _players.get(cue_id, null)
	return value as AudioStreamPlayer if value is AudioStreamPlayer else null


func set_player(cue_id: String, player: AudioStreamPlayer) -> void:
	if CUE_SPECS.has(cue_id):
		_players[cue_id] = player


func get_sfx_bus_players() -> Array[AudioStreamPlayer]:
	var result: Array[AudioStreamPlayer] = []
	for cue_id: String in CUE_IDS:
		var player := get_player(cue_id)
		if player != null:
			result.append(player)
	return result


func get_prewarm_stream_paths() -> Array[String]:
	var result: Array[String] = []
	for cue_id: String in CUE_IDS:
		result.append(str(CUE_SPECS[cue_id].get("path", "")))
	return result


func _copy_ids(source: Array) -> Array[String]:
	var result: Array[String] = []
	for value: Variant in source:
		result.append(str(value))
	return result
