extends SceneTree

## 노드 경로 선택(ROUTE_AIM) 공 발사 장면의 접촉 큐 2종 씰 (2026-09-14, 사용자 제공 WAV).
## 1) 공이 노드에 닿아 도착 플래시가 시작되는 프레임에 tower_route_node_hit 이 정확히 1회.
## 2) 공이 불씨 픽업에 닿아 불씨 +1 이 확정되는 접촉에 tower_route_ember_pickup 이 정확히 1회
##    (재접촉 무음, 금화/무혼 접촉은 기존 별 소리만).
## 3) 실 GameAudio 플레이어·게인·버스·프리웜 투영, 부트 확정 오디오 경로 포함.
## 4) GRT-036: 편입 WAV 는 fmt+data 만 가진 44.1k/16bit 스테레오 정본 컨테이너.

const BattleEntryScriptPrewarm := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentRouteArrivalFlashState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_arrival_flash_state.gd"
)
const TowerAscentRoutePickupState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd"
)

const NODE_HIT_CUE := "tower_route_node_hit"
const EMBER_PICKUP_CUE := "tower_route_ember_pickup"
const NODE_HIT_PATH := "res://assets/sounds/tower_route_node_hit.wav"
const EMBER_PICKUP_PATH := "res://assets/sounds/tower_route_ember_pickup.wav"
const NODE_HIT_GAIN_DB := -1.0
const EMBER_PICKUP_GAIN_DB := -2.0
const ROUTE_FLIGHT_FRAME_LIMIT := 360
const EXPECTED_LEG_COUNT := 6

var _failures: Array[String] = []
var _leg_count := 0


class RouteContactAudio:
	extends RefCounted

	var update_calls := 0
	var node_hit_calls := 0
	var ember_pickup_calls := 0
	var starpoint_collect_calls := 0

	func update(_delta: float) -> void:
		update_calls += 1

	func play_tower_route_node_hit() -> void:
		node_hit_calls += 1

	func play_tower_route_ember_pickup() -> void:
		ember_pickup_calls += 1

	func play_starpoint_collect() -> void:
		starpoint_collect_calls += 1


class ClockOnlyAudio:
	extends RefCounted

	var update_calls := 0

	func update(_delta: float) -> void:
		update_calls += 1


class ContactRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if value is Object else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class PickupOwner:
	extends RefCounted

	var active_item_slots: Array = []
	var chance_gems_count := 0
	var chance_gems_max := 0
	var redraw_requests := 0

	func request_battle_redraw() -> void:
		redraw_requests += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_verify_canonical_wav_containers()
	await _verify_real_game_audio_players_and_prewarm()
	_verify_production_node_contact_plays_once()
	_verify_node_contact_without_cue_owner_stays_silent()
	_verify_ember_pickup_contact_plays_once()
	_verify_single_fire_owners_in_source()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	_expect(
		_leg_count == EXPECTED_LEG_COUNT,
		"all %d route contact audio legs must execute" % EXPECTED_LEG_COUNT
	)
	for failure: String in _failures:
		push_error("TOWER_ROUTE_CONTACT_AUDIO_RED " + failure)
	print("tower_route_ball_contact_audio_smoke: %s failures=%d legs=%d" % [
		"ok" if _failures.is_empty() else "FAILED", _failures.size(), _leg_count])
	quit(0 if _failures.is_empty() else 1)


func _verify_canonical_wav_containers() -> void:
	_leg_count += 1
	for spec: Array in [[NODE_HIT_PATH, 1.40, 1.52], [EMBER_PICKUP_PATH, 1.95, 2.05]]:
		var path := str(spec[0])
		var bytes := FileAccess.get_file_as_bytes(path)
		_expect(bytes.size() > 44, "route cue WAV must exist with samples: " + path)
		if bytes.size() <= 44:
			continue
		_expect(
			bytes.slice(0, 4).get_string_from_ascii() == "RIFF"
			and bytes.slice(8, 12).get_string_from_ascii() == "WAVE",
			"route cue must be a RIFF/WAVE container: " + path
		)
		_expect(
			bytes.decode_u32(4) == bytes.size() - 8,
			"GRT-036: RIFF size must equal file size - 8 (no over-declared container): " + path
		)
		var chunk_ids: Array[String] = []
		var offset := 12
		var fmt_ok := false
		var data_bytes := 0
		while offset + 8 <= bytes.size():
			var chunk_id := bytes.slice(offset, offset + 4).get_string_from_ascii()
			var chunk_size := bytes.decode_u32(offset + 4)
			chunk_ids.append(chunk_id)
			if chunk_id == "fmt ":
				var format_tag := bytes.decode_u16(offset + 8)
				var channels := bytes.decode_u16(offset + 10)
				var sample_rate := bytes.decode_u32(offset + 12)
				var bits := bytes.decode_u16(offset + 22)
				fmt_ok = format_tag == 1 and channels == 2 and sample_rate == 44100 and bits == 16
			elif chunk_id == "data":
				data_bytes = chunk_size
			offset += 8 + chunk_size + (chunk_size & 1)
		_expect(
			chunk_ids == ["fmt ", "data"] and offset == bytes.size(),
			"GRT-036: route cue must carry only fmt+data with no trailing metadata chunks: %s chunks=%s"
			% [path, chunk_ids]
		)
		_expect(fmt_ok, "route cue must be PCM 44100Hz stereo 16-bit: " + path)
		var seconds := float(data_bytes) / (44100.0 * 2.0 * 2.0)
		_expect(
			seconds >= float(spec[1]) and seconds <= float(spec[2]),
			"route cue length must stay inside the accepted window: %s seconds=%.3f" % [path, seconds]
		)


func _verify_real_game_audio_players_and_prewarm() -> void:
	_leg_count += 1
	var host := Node2D.new()
	root.add_child(host)
	var audio := GameAudio.new()
	var ready := false
	for _frame in range(600):
		if audio.setup_step(host):
			ready = true
			break
		await process_frame
	_expect(ready, "real GameAudio setup completes")
	var node_hit: AudioStreamPlayer = audio.game_ui_feedback_audio.get_player(NODE_HIT_CUE)
	var ember_pickup: AudioStreamPlayer = audio.game_ui_feedback_audio.get_player(EMBER_PICKUP_CUE)
	_expect(node_hit != null and node_hit.stream != null, "node hit cue has a loaded player")
	_expect(ember_pickup != null and ember_pickup.stream != null, "ember pickup cue has a loaded player")
	_expect(node_hit != ember_pickup, "the two route cues must own distinct players")
	if node_hit != null and node_hit.stream != null:
		_expect(node_hit.stream.resource_path == NODE_HIT_PATH, "node hit WAV is wired")
		_expect(node_hit.bus == "SFX" and is_equal_approx(node_hit.volume_db, NODE_HIT_GAIN_DB), "node hit SFX routing and gain")
		_expect(node_hit.stream is AudioStreamWAV and (node_hit.stream as AudioStreamWAV).mix_rate == 44100 and (node_hit.stream as AudioStreamWAV).stereo, "node hit imports as 44.1k stereo WAV")
		_expect(node_hit.stream.get_length() > 1.4 and node_hit.stream.get_length() < 1.52, "node hit stream length ~1.46s")
	if ember_pickup != null and ember_pickup.stream != null:
		_expect(ember_pickup.stream.resource_path == EMBER_PICKUP_PATH, "ember pickup WAV is wired")
		_expect(ember_pickup.bus == "SFX" and is_equal_approx(ember_pickup.volume_db, EMBER_PICKUP_GAIN_DB), "ember pickup SFX routing and gain")
		_expect(ember_pickup.stream is AudioStreamWAV and (ember_pickup.stream as AudioStreamWAV).mix_rate == 44100 and (ember_pickup.stream as AudioStreamWAV).stereo, "ember pickup imports as 44.1k stereo WAV")
		_expect(ember_pickup.stream.get_length() > 1.95 and ember_pickup.stream.get_length() < 2.05, "ember pickup stream length ~2.00s")
	if node_hit != null and ember_pickup != null and node_hit.stream != null and ember_pickup.stream != null:
		audio.play_tower_route_node_hit()
		_expect(node_hit.playing and not ember_pickup.playing, "node hit facade starts only its own player")
		audio.play_tower_route_ember_pickup()
		_expect(node_hit.playing and ember_pickup.playing, "ember pickup facade starts its player without stopping the node hit")
		_expect(is_equal_approx(node_hit.pitch_scale, 1.0) and is_equal_approx(ember_pickup.pitch_scale, 1.0), "route cues play at unit pitch")
		node_hit.stop()
		ember_pickup.stop()
	var prewarm_paths: Array[String] = audio.game_ui_feedback_audio.get_prewarm_stream_paths()
	_expect(prewarm_paths.has(NODE_HIT_PATH) and prewarm_paths.has(EMBER_PICKUP_PATH), "UI feedback step 0 prewarm projects both route cues")
	var sfx_players: Array = audio._get_sfx_players()
	_expect(sfx_players.has(node_hit) and sfx_players.has(ember_pickup), "global SFX list carries both route cue players")
	var boot_paths: Array[String] = BattleEntryScriptPrewarm.collect_audio_paths()
	_expect(boot_paths.has(NODE_HIT_PATH) and boot_paths.has(EMBER_PICKUP_PATH), "confirmed boot audio plan includes both route cues (budget 227)")
	node_hit = null
	ember_pickup = null
	audio = null
	host.free()
	for _frame in range(8):
		await process_frame


func _verify_production_node_contact_plays_once() -> void:
	_leg_count += 1
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	var audio := RouteContactAudio.new()
	var registry := ContactRegistry.new()
	registry.instances["game_audio"] = audio
	_expect(
		flow.begin_vertical_slice(
			null,
			Callable(),
			{"registry": registry, "run_id": "route-contact-node-hit", "map_seed": 83521}
		),
		"node contact fixture must enter the production ROUTE_AIM owner"
	)
	var targets: Array[Dictionary] = flow.get_route_aim_targets()
	_expect(not targets.is_empty(), "node contact fixture must expose a route target")
	if targets.is_empty():
		flow.call("_finish_vertical_slice")
		return
	_expect(audio.node_hit_calls == 0, "entering ROUTE_AIM must not play the node hit cue")
	flow.debug_launch_at_target(0)
	_expect(audio.node_hit_calls == 0, "launching the selector ball must not play the node hit cue")
	var flight_frames := 0
	var silent_in_flight := true
	for _frame in range(ROUTE_FLIGHT_FRAME_LIMIT):
		flow.update_selective(1.0 / 60.0)
		if flow.is_route_arrival_flash_active():
			break
		flight_frames += 1
		if audio.node_hit_calls != 0:
			silent_in_flight = false
	_expect(flow.is_route_arrival_flash_active(), "production target collision must begin the arrival flash")
	_expect(silent_in_flight and flight_frames > 0, "the cue must stay silent for every in-flight frame (frames=%d)" % flight_frames)
	_expect(audio.node_hit_calls == 1, "the arrival flash begin frame must play the node hit cue exactly once (calls=%d)" % audio.node_hit_calls)
	_expect(audio.ember_pickup_calls == 0 and audio.starpoint_collect_calls == 0, "node contact must not trigger pickup cues")
	flow.update_selective(0.4)
	_expect(flow.is_route_arrival_flash_active() and audio.node_hit_calls == 1, "flash ticks must not repeat the node hit cue")
	var flash_snapshot: Dictionary = flow.get_route_arrival_flash_debug_snapshot()
	var remaining := TowerAscentRouteArrivalFlashState.DURATION_SEC - float(flash_snapshot.get("elapsed_sec", 0.0))
	flow.update_selective(maxf(0.0, remaining) + 0.01)
	_expect(flow.get_phase_name() == "MAP_TRANSITION" and not flow.is_route_arrival_flash_active(), "flash completion must enter MAP_TRANSITION")
	_expect(audio.node_hit_calls == 1, "flash completion and transition must not repeat the node hit cue")
	flow.update_selective(1.0 / 60.0)
	_expect(audio.node_hit_calls == 1, "map transition frames must not repeat the node hit cue")
	flow.call("_finish_vertical_slice")
	_expect(audio.node_hit_calls == 1, "flow finish must not play the node hit cue")
	print("ROUTE_CONTACT_NODE_HIT flight_frames=%d calls=%d audio_ticks=%d" % [flight_frames, audio.node_hit_calls, audio.update_calls])


func _verify_node_contact_without_cue_owner_stays_silent() -> void:
	_leg_count += 1
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	var audio := ClockOnlyAudio.new()
	var registry := ContactRegistry.new()
	registry.instances["game_audio"] = audio
	_expect(
		flow.begin_vertical_slice(
			null,
			Callable(),
			{"registry": registry, "run_id": "route-contact-clock-only", "map_seed": 83521}
		),
		"clock-only fixture must enter ROUTE_AIM"
	)
	if flow.get_route_aim_targets().is_empty():
		_failures.append("clock-only fixture must expose a route target")
		flow.call("_finish_vertical_slice")
		return
	flow.debug_launch_at_target(0)
	for _frame in range(ROUTE_FLIGHT_FRAME_LIMIT):
		flow.update_selective(1.0 / 60.0)
		if flow.is_route_arrival_flash_active():
			break
	# An audio owner without the cue facade (older fixtures) must still reach the
	# flash through the has_method guard instead of raising a missing-method error.
	_expect(flow.is_route_arrival_flash_active(), "a cue-less audio owner must not block the arrival flash")
	_expect(audio.update_calls > 0, "route audio maintenance still ticks the cue-less owner")
	flow.call("_finish_vertical_slice")


func _verify_ember_pickup_contact_plays_once() -> void:
	_leg_count += 1
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	var flow := TowerAscentFlowOwner.new()
	var owner := PickupOwner.new()
	var registry := ContactRegistry.new()
	var audio := RouteContactAudio.new()
	registry.instances["game_audio"] = audio
	_expect(
		flow.ensure_run_started(owner, {"run_id": "route-contact-ember", "run_state": {"gold": 10, "muhon": 20}}),
		"ember fixture run must start"
	)
	flow.set("_active_owner", owner)
	flow.set("_active_registry", registry)
	var run_state: Object = flow.get("_run_state")
	run_state.ember_current = 3
	var ember_before: int = run_state.get_ember()
	_expect(ember_before < run_state.get_ember_max(), "ember fixture must have room for a pickup")
	var state: Object = flow.get("_route_pickup_state")
	var candidates: Array[Dictionary] = [{"name": "gauge_charge", "type": "active", "chance": 1.0}]
	var no_targets: Array[Dictionary] = []
	var ember_id := ""
	var gold_id := ""
	for seed_value in range(1, 400):
		var roll: Dictionary = state.begin({"seed": seed_value, "state": seed_value}, no_targets, candidates, run_state)
		if not bool(roll.get("accepted", false)):
			continue
		ember_id = ""
		gold_id = ""
		for pickup in state.get_pickups():
			match str(pickup.get("kind", "")):
				TowerAscentRoutePickupState.KIND_EMBER:
					ember_id = str(pickup.get("id", ""))
				TowerAscentRoutePickupState.KIND_GOLD:
					if gold_id.is_empty():
						gold_id = str(pickup.get("id", ""))
		if not ember_id.is_empty() and not gold_id.is_empty():
			break
	_expect(not ember_id.is_empty() and not gold_id.is_empty(), "ember fixture must roll one ember and one gold pickup")
	if ember_id.is_empty() or gold_id.is_empty():
		flow.call("_finish_vertical_slice")
		return
	flow.call("_collect_route_pickup_contacts", [ember_id])
	_expect(run_state.get_ember() == ember_before + 1, "ember contact must credit +1 ember immediately")
	_expect(audio.ember_pickup_calls == 1, "the consumed ember contact must play the ember pickup cue exactly once (calls=%d)" % audio.ember_pickup_calls)
	_expect(audio.starpoint_collect_calls == 0 and audio.node_hit_calls == 0, "ember contact must not play the currency or node cues")
	flow.call("_collect_route_pickup_contacts", [ember_id])
	_expect(run_state.get_ember() == ember_before + 1 and audio.ember_pickup_calls == 1, "a replayed consumed ember contact must stay silent and credit nothing")
	flow.call("_collect_route_pickup_contacts", [gold_id])
	_expect(audio.starpoint_collect_calls == 1 and audio.ember_pickup_calls == 1, "gold contact keeps the currency cue and never the ember cue")
	flow.call("_collect_route_pickup_contacts", ["route_pickup_ember_99"])
	_expect(audio.ember_pickup_calls == 1, "an unknown pickup id must not play the ember cue")
	flow.call("_finish_vertical_slice")
	print("ROUTE_CONTACT_EMBER ember=%d->%d cue_calls=%d currency_calls=%d" % [ember_before, run_state.get_ember(), audio.ember_pickup_calls, audio.starpoint_collect_calls])


func _verify_single_fire_owners_in_source() -> void:
	_leg_count += 1
	var source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(not source.is_empty(), "route flow source must load")
	_expect(source.count("_play_route_node_hit_sound()
") == 1, "the node hit cue must have exactly one fire site")
	_expect(source.count("_play_route_ember_pickup_sound()
") == 1, "the ember pickup cue must have exactly one fire site")
	var flash_begin := source.find("func _begin_route_target_arrival_flash(")
	var flash_fire := source.find("_play_route_node_hit_sound()
")
	var flash_end := source.find("\nfunc ", flash_begin + 1)
	_expect(flash_begin >= 0 and flash_fire > flash_begin and flash_fire < flash_end, "the node hit cue must fire inside the accepted arrival flash begin")
	var contact_begin := source.find("func _collect_route_pickup_contacts(")
	var contact_fire := source.find("_play_route_ember_pickup_sound()
")
	var contact_end := source.find("\nfunc ", contact_begin + 1)
	_expect(contact_begin >= 0 and contact_fire > contact_begin and contact_fire < contact_end, "the ember pickup cue must fire inside the pickup contact owner")
	var audio_source := FileAccess.get_file_as_string("res://scripts/audio/game_audio.gd")
	_expect(
		audio_source.find('game_ui_feedback_audio.play_cue("%s")' % NODE_HIT_CUE) >= 0
		and audio_source.find('game_ui_feedback_audio.play_cue("%s")' % EMBER_PICKUP_CUE) >= 0,
		"GameAudio facades must route both route cues through the UI feedback owner"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
