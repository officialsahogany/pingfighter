extends SceneTree

## 오색 영기 구슬 전용 효과음 씰 (사용자 2026-10-05 "전용 효과음만들어").
## 1) GRT-036 정본 컨테이너: fmt+data 만, 48k/16bit 스테레오, 2.400 s.
## 2) 소리와 연출의 락스텝: 합성기가 소리를 모는 시간 상수(터짐·붙잡힘·자력장·출발·첫 도착)가 끌림 상태와 같다.
## 3) 실제 탑 흐름: 공이 구슬을 지나가는 틱에 전용 큐 1회, 행운 동전 큐는 0. 도착·노드 적중·넘어가는 틱은 다시 울리지
##    않고, 구슬이 없는 경로는 무음이다.
## 4) 실 GameAudio: 플레이어·경로·이득·SFX 버스·48k 스테레오·길이, step 0 프리웜·부트 확정 경로·SFX 목록, 정면 호출.
## 5) 생산 호출 경로: 실 GameAudio 를 든 탑 흐름에서 공이 구슬을 지나가면 실 플레이어가 울린다(GRT-048 인자 수).

const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const BattleEntryScriptPrewarm := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const GameUiFeedbackAudio := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentRouteMagnetState := preload("res://scripts/tower_ascent/tower_ascent_route_magnet_state.gd")
const TowerAscentRoutePickupState := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")

const CUE := "tower_route_magnet_orb"
const CUE_PATH := "res://assets/sounds/tower_route_magnet_orb.wav"
const CUE_GAIN_DB := -2.0
const CUE_SECONDS := 2.4
const SYNTH_PATH := "res://../tools/synth_tower_route_magnet_orb_sfx_20261005.py"
const TICK := 1.0 / 60.0
const MAP_SEED := 475523
const EXPECTED_LEG_COUNT := 5

var _failures: Array[String] = []
var _leg_count := 0
var _real_host: Node2D = null
var _real_audio: GameAudio = null


class FakeOwner:
	extends RefCounted

	var current_stage := 1
	var active_item_slots: Array = []
	var runtime_perk_levels: Dictionary = {}
	var special_gauge := 0.0
	var special_gauge_max := 640.0
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Variant:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Variant:
		return instances.get(key, null)


class RecordingAudio:
	extends RefCounted

	var calls: Array[String] = []

	func play_tower_route_magnet_orb() -> void:
		calls.append("magnet_orb")

	func play_lucky_coin_spawn() -> void:
		calls.append("lucky_coin")

	func play_starpoint_collect() -> void:
		calls.append("collect")

	func play_tower_route_ember_pickup() -> void:
		calls.append("ember")

	func play_tower_route_node_hit() -> void:
		calls.append("node_hit")

	func count(name: String) -> int:
		return calls.count(name)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	_verify_canonical_wav_container()
	_verify_synth_presentation_lockstep()
	_verify_route_flow_plays_the_cue_once()
	await _verify_real_game_audio_player()
	await _verify_real_audio_through_production_caller()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _real_host != null and is_instance_valid(_real_host):
		_real_host.free()
	_real_audio = null
	for _frame in range(8):
		await process_frame
	_expect(_leg_count == EXPECTED_LEG_COUNT, "all %d magnet orb audio legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count])
	for failure: String in _failures:
		push_error("TOWER_ROUTE_MAGNET_ORB_AUDIO_RED " + failure)
	print("tower_route_magnet_orb_audio_smoke: %s failures=%d legs=%d" % [
		"ok" if _failures.is_empty() else "FAILED", _failures.size(), _leg_count])
	quit(0 if _failures.is_empty() else 1)


func _verify_canonical_wav_container() -> void:
	_leg_count += 1
	var bytes := FileAccess.get_file_as_bytes(CUE_PATH)
	_expect(bytes.size() > 44, "magnet orb cue WAV must exist with samples")
	if bytes.size() <= 44:
		return
	_expect(
		bytes.slice(0, 4).get_string_from_ascii() == "RIFF" and bytes.slice(8, 12).get_string_from_ascii() == "WAVE",
		"magnet orb cue must be a RIFF/WAVE container"
	)
	_expect(bytes.decode_u32(4) == bytes.size() - 8, "GRT-036: RIFF size must equal file size - 8")
	var chunk_ids: Array[String] = []
	var offset := 12
	var fmt_ok := false
	var data_bytes := 0
	while offset + 8 <= bytes.size():
		var chunk_id := bytes.slice(offset, offset + 4).get_string_from_ascii()
		var chunk_size := bytes.decode_u32(offset + 4)
		chunk_ids.append(chunk_id)
		if chunk_id == "fmt ":
			fmt_ok = (
				bytes.decode_u16(offset + 8) == 1
				and bytes.decode_u16(offset + 10) == 2
				and bytes.decode_u32(offset + 12) == 48000
				and bytes.decode_u16(offset + 22) == 16
			)
		elif chunk_id == "data":
			data_bytes = chunk_size
		offset += 8 + chunk_size + (chunk_size & 1)
	_expect(chunk_ids == ["fmt ", "data"] and offset == bytes.size(), "GRT-036: magnet orb cue must carry only fmt+data (chunks=%s)" % str(chunk_ids))
	_expect(fmt_ok, "magnet orb cue must be PCM 48000Hz stereo 16-bit")
	var seconds := float(data_bytes) / (48000.0 * 2.0 * 2.0)
	_expect(absf(seconds - CUE_SECONDS) < 0.005, "magnet orb cue length must match the synthesizer (%.3f s)" % seconds)


# 합성기는 끌림 상태의 시계로 소리를 몬다: 터짐 0.62 s, 붙잡힘 0.32 s·섬광 0.42 s, 자력장 0.40 s, 출발 0.30~0.75 s,
# 첫 도착 1.70 s. 상태 상수가 바뀌면 소리를 다시 굽고 이 씰을 함께 고친다.
func _verify_synth_presentation_lockstep() -> void:
	_leg_count += 1
	var source := FileAccess.get_file_as_string(SYNTH_PATH)
	_expect(not source.is_empty(), "the generator source must be readable next to the project: " + SYNTH_PATH)
	if source.is_empty():
		return
	for pair: Array in [
		["BURST_SEC = %.2f" % TowerAscentRouteMagnetState.BURST_SEC, "burst"],
		["CATCH_SEC = %.2f" % TowerAscentRouteMagnetState.CATCH_SEC, "catch"],
		["CATCH_FLASH_SEC = %.2f" % TowerAscentRouteMagnetState.CATCH_FLASH_SEC, "catch flash"],
		["FIELD_ATTACK_SEC = %.2f" % TowerAscentRouteMagnetState.FIELD_ATTACK_SEC, "field attack"],
		["DEPART_FIRST_SEC = %.2f" % TowerAscentRouteMagnetState.DEPART_FIRST_SEC, "first departure"],
		["DEPART_LAST_SEC = %.2f + %.2f" % [TowerAscentRouteMagnetState.DEPART_FIRST_SEC, TowerAscentRouteMagnetState.DEPART_SPREAD_SEC], "last departure"],
		["ARRIVE_FIRST_SEC = %.2f" % TowerAscentRouteMagnetState.ARRIVE_FIRST_SEC, "first arrival"],
		["DUR = %.1f" % CUE_SECONDS, "cue length"],
	]:
		_expect(source.contains(str(pair[0])), "the generator %s constant must match the magnet state (%s)" % [str(pair[1]), str(pair[0])])
	_expect(CUE_SECONDS > TowerAscentRouteMagnetState.ARRIVE_FIRST_SEC and CUE_SECONDS < TowerAscentRouteMagnetState.TOTAL_SEC, "the cue fades out between the first arrival and the end of the pull")


func _verify_route_flow_plays_the_cue_once() -> void:
	_leg_count += 1
	var silent := _begin_route("route-magnet-audio-none", 0.0)
	var silent_flow: Object = silent.get("flow")
	var silent_audio: RecordingAudio = silent.get("audio")
	if silent_flow != null:
		_expect(_count_kind(silent_flow.get_route_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB) == 0, "a zero chance places no orb")
		for _tick in range(120):
			silent_flow.update_selective(TICK)
		_expect(silent_audio.count("magnet_orb") == 0 and silent_audio.count("lucky_coin") == 0, "a route without the orb never plays the orb cue")
		silent_flow.call("_reset_runtime_state")
	var context := _begin_route("route-magnet-audio", 1.0)
	var flow: Object = context.get("flow")
	var audio: RecordingAudio = context.get("audio")
	if flow == null:
		return
	var orb := _first_kind(flow.get_route_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	_expect(not orb.is_empty(), "a forced chance places the orb on the real route")
	if orb.is_empty():
		flow.call("_reset_runtime_state")
		return
	flow.get("_route_serve_runtime").debug_serve_toward(orb.get("position", Vector2.ZERO))
	var steps := 0
	while not flow.is_route_magnet_active() and steps < 240:
		_expect(audio.count("magnet_orb") == 0, "the cue waits for the ball to reach the orb")
		flow.update_selective(TICK)
		steps += 1
	_expect(flow.is_route_magnet_active() and audio.count("magnet_orb") == 1, "the tick the ball passes the orb plays the orb cue once (%d ticks)" % steps)
	_expect(audio.count("lucky_coin") == 0, "the orb no longer borrows the lucky coin cue")
	flow.debug_launch_at_target(0)
	var ticks := 0
	while flow.get_phase_name() == "ROUTE_AIM" and ticks < int(8.0 / TICK):
		flow.update_selective(TICK)
		ticks += 1
	_expect(flow.get_phase_name() == "MAP_TRANSITION", "the relaunched ball resolves the route")
	_expect(audio.count("node_hit") == 1, "the node hit keeps its own cue")
	_expect(audio.count("magnet_orb") == 1, "arrivals, the node hit and the move-on flush never replay the orb cue")
	flow.call("_reset_runtime_state")


func _verify_real_game_audio_player() -> void:
	_leg_count += 1
	_real_host = Node2D.new()
	root.add_child(_real_host)
	_real_audio = GameAudio.new()
	var ready := false
	for _frame in range(600):
		if _real_audio.setup_step(_real_host):
			ready = true
			break
		await process_frame
	_expect(ready, "real GameAudio setup completes")
	var ui: Object = _real_audio.game_ui_feedback_audio
	var player: AudioStreamPlayer = ui.get_player(CUE)
	_expect_player(player, CUE_PATH, CUE_GAIN_DB, CUE_SECONDS, "magnet orb")
	_expect(GameUiFeedbackAudio.TOWER_ROUTE_MAGNET_ORB_CUE == CUE, "the facade constant names the registered cue")
	var prewarm_paths: Array[String] = ui.get_prewarm_stream_paths()
	var boot_paths: Array[String] = BattleEntryScriptPrewarm.collect_audio_paths()
	_expect(prewarm_paths.has(CUE_PATH), "UI feedback step 0 prewarm projects " + CUE_PATH)
	_expect(boot_paths.has(CUE_PATH), "confirmed boot audio plan includes " + CUE_PATH)
	_expect(_real_audio._get_sfx_players().has(player), "global SFX list carries the orb cue player")
	if player == null or player.stream == null:
		return
	_real_audio.play_tower_route_magnet_orb()
	_expect(player.playing and is_equal_approx(player.pitch_scale, 1.0), "the facade starts its player at unit pitch")
	player.stop()


func _verify_real_audio_through_production_caller() -> void:
	_leg_count += 1
	if _real_audio == null:
		_failures.append("real GameAudio must exist for the caller-path leg")
		return
	var player: AudioStreamPlayer = _real_audio.game_ui_feedback_audio.get_player(CUE)
	if player == null:
		_failures.append("real orb cue player must exist for the caller-path leg")
		return
	player.stop()
	var context := _begin_route("route-magnet-audio-real", 1.0, _real_audio)
	var flow: Object = context.get("flow")
	if flow == null:
		return
	var orb := _first_kind(flow.get_route_pickups(), TowerAscentRoutePickupState.KIND_MAGNET_ORB)
	if orb.is_empty():
		_failures.append("the real-audio route must place the orb")
		flow.call("_reset_runtime_state")
		return
	flow.get("_route_serve_runtime").debug_serve_toward(orb.get("position", Vector2.ZERO))
	var steps := 0
	while not flow.is_route_magnet_active() and steps < 240:
		_expect(not player.playing, "the real orb player stays silent before the contact")
		flow.update_selective(TICK)
		steps += 1
	_expect(flow.is_route_magnet_active() and player.playing, "the production contact starts the real orb player (zero-argument facade)")
	player.stop()
	flow.call("_reset_runtime_state")
	await process_frame


func _begin_route(run_id: String, chance: float, audio: Object = null) -> Dictionary:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	# The tower modal lifecycle requires the runtime perk owner whenever a battle owner is present (campfire seal fixture).
	registry.instances["runtime_perk_state"] = RuntimePerkState.new()
	registry.instances["active_item_runtime"] = ActiveItemRuntime.new()
	var recording: RecordingAudio = null
	if audio == null:
		recording = RecordingAudio.new()
		audio = recording
	registry.instances["game_audio"] = audio
	var flow := TowerAscentFlowOwner.new()
	flow.debug_set_route_magnet_orb_chance(chance)
	var begun: bool = flow.begin_vertical_slice(owner, Callable(), {
		"run_id": run_id,
		"map_seed": MAP_SEED,
		"registry": registry,
	})
	_expect(begun and flow.get_phase_name() == "ROUTE_AIM", "orb audio fixture %s enters ROUTE_AIM through the real tower flow" % run_id)
	if not begun:
		return {"flow": null, "audio": recording}
	return {"flow": flow, "audio": recording, "owner": owner, "registry": registry}


func _count_kind(pickups: Array[Dictionary], kind: String) -> int:
	var count := 0
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			count += 1
	return count


func _first_kind(pickups: Array[Dictionary], kind: String) -> Dictionary:
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			return pickup
	return {}


func _expect_player(
	player: AudioStreamPlayer,
	path: String,
	gain_db: float,
	seconds: float,
	label: String
) -> void:
	_expect(player != null and player.stream != null, label + " has a loaded player")
	if player == null or player.stream == null:
		return
	_expect(player.stream.resource_path == path, label + " plays its WAV")
	_expect(player.bus == "SFX" and is_equal_approx(player.volume_db, gain_db), label + " SFX routing and gain")
	var wav := player.stream as AudioStreamWAV
	_expect(wav != null and wav.mix_rate == 48000 and wav.stereo, label + " imports as a 48k stereo WAV")
	_expect(absf(player.stream.get_length() - seconds) < 0.02, label + " stream length ~%.2fs" % seconds)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
