extends SceneTree

## 모닥불 노드 점화 연출 효과음 씰 (2026-10-05).
## 사용자 "모닥불노드에서 처음에 모닥불 클릭했을때 3개로 불이 합쳐지는연출 + 모닥불에 불이 타오르는 연출 사운드".
## 1) GRT-036 정본 컨테이너: 두 WAV 모두 fmt+data 만, 48k/16bit 스테레오, 1.000 s·4.000 s.
## 2) 소리와 연출의 락스텝: 모임 0.72 s·피어남 0.36 s, 도깨비불 시작점·모이는 높이(합성기가 같은 값으로 소리를 몬다).
## 3) 실제 탑 흐름으로 도착한 모닥불에서 생산 입력으로 불을 붙이면 그 클릭에서 모임 소리 1회, 피어남은 아직 0.
##    머물기·불 밖 클릭·누름만·불 밖에서 떼기는 무음이고 불도 붙지 않는다.
## 4) 피어남 소리는 렌더러가 불꽃을 처음 그리는 틱(ignition_stage bloom, elapsed >= 0.72)에 정확히 1회.
##    대사·메뉴·결과·반복 틱과 두 번째 클릭은 다시 울리지 않고, 경로로 떠날 때 한 번 페이드한다.
## 5) 이어하기: 클릭이 남긴 저장(시계 0)에서 복원하면 복원 자체는 무음, 로딩 뒤 첫 진행 틱에 모임, 불꽃이
##    처음 그려지는 틱에 피어남이 다시 울린다. 타는 중·결과·불 붙이기 전 장면의 복원은 무음이다.
## 6) 노드를 도중에 닫으면 한 번 페이드하고 대기 중이던 피어남은 울리지 않는다. 불을 안 붙인 채 닫으면 정지도 없다.
## 7) 실 GameAudio: 플레이어·경로·이득·SFX 버스·48k 스테레오·길이, step 0 프리웜·부트 확정 경로·SFX 목록,
##    페이드 뒤 볼륨 복원, 그리고 탑 흐름 클릭이라는 생산 호출 경로로 실 플레이어가 울린다(GRT-048 인자 수).

const ActiveItemRuntime := preload("res://scripts/items/active_item_runtime.gd")
const BattleEntryScriptPrewarm := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const GameUiFeedbackAudio := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerAscentFlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const TowerAscentNodeArrivalTestFixture := preload("res://tests/tower_ascent_node_arrival_test_fixture.gd")
const TowerCampfirePresentationRenderer := preload("res://scripts/tower_ascent/tower_campfire_presentation_renderer.gd")
const TowerCampfirePresentationState := preload("res://scripts/tower_ascent/tower_campfire_presentation_state.gd")

const MERGE_CUE := "tower_campfire_wisp_merge"
const IGNITE_CUE := "tower_campfire_ignite"
const MERGE_PATH := "res://assets/sounds/tower_campfire_wisp_merge.wav"
const IGNITE_PATH := "res://assets/sounds/tower_campfire_ignite.wav"
const MERGE_GAIN_DB := -2.0
const IGNITE_GAIN_DB := -2.0
const MERGE_SECONDS := 1.0
const IGNITE_SECONDS := 4.0
const GATHER_SEC := 0.72
const BLOOM_SEC := 0.36
const TICK := 1.0 / 60.0
# Ticks after the click that first draw the flame at 60 Hz: 44 * (1/60) = 0.733 >= 0.72.
const BLOOM_TICK := 44
const FIRE_CENTER := Vector2(380.0, 318.0)
const DIALOGUE_POINT := Vector2(380.0, 600.0)
const EXPECTED_LEG_COUNT := 7

var _failures: Array[String] = []
var _leg_count := 0
var _initial_route_seed := 0
var _real_host: Node2D = null
var _real_audio: GameAudio = null


class FakeOwner:
	extends RefCounted

	var current_stage := 4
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

	func play_tower_campfire_wisp_merge() -> void:
		calls.append("merge")

	func play_tower_campfire_ignite() -> void:
		calls.append("ignite")

	func stop_tower_campfire_sounds() -> void:
		calls.append("stop")

	func count(name: String) -> int:
		return calls.count(name)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# Same arrival contract as the campfire node seal (legacy copy, vertical slice on).
	OS.set_environment("TOWER_ASCENT_EMBER_RULES", "0")
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_initial_route_seed = TowerAscentNodeArrivalTestFixture.find_initial_question_route_seed("rest")
	_verify_canonical_wav_containers()
	_verify_presentation_lockstep()
	_verify_production_click_merge_bloom_and_leave()
	_verify_resume_replays_only_a_replayed_ignition()
	_verify_mid_sequence_close_and_unlit_close()
	await _verify_real_game_audio_players_and_fade()
	await _verify_real_audio_through_production_caller()
	LanguageSettings.set_test_locale_override("")
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	if _real_host != null and is_instance_valid(_real_host):
		_real_host.free()
	_real_audio = null
	for _frame in range(8):
		await process_frame
	_expect(
		_leg_count == EXPECTED_LEG_COUNT,
		"all %d campfire ignition audio legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count]
	)
	for failure: String in _failures:
		push_error("TOWER_CAMPFIRE_IGNITION_AUDIO_RED " + failure)
	print("tower_campfire_ignition_audio_smoke: %s failures=%d legs=%d" % [
		"ok" if _failures.is_empty() else "FAILED", _failures.size(), _leg_count])
	quit(0 if _failures.is_empty() else 1)


func _verify_canonical_wav_containers() -> void:
	_leg_count += 1
	for spec: Array in [[MERGE_PATH, MERGE_SECONDS], [IGNITE_PATH, IGNITE_SECONDS]]:
		var path := str(spec[0])
		var bytes := FileAccess.get_file_as_bytes(path)
		_expect(bytes.size() > 44, "campfire cue WAV must exist with samples: " + path)
		if bytes.size() <= 44:
			continue
		_expect(
			bytes.slice(0, 4).get_string_from_ascii() == "RIFF"
			and bytes.slice(8, 12).get_string_from_ascii() == "WAVE",
			"campfire cue must be a RIFF/WAVE container: " + path
		)
		_expect(bytes.decode_u32(4) == bytes.size() - 8, "GRT-036: RIFF size must equal file size - 8: " + path)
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
		_expect(
			chunk_ids == ["fmt ", "data"] and offset == bytes.size(),
			"GRT-036: campfire cue must carry only fmt+data: %s chunks=%s" % [path, chunk_ids]
		)
		_expect(fmt_ok, "campfire cue must be PCM 48000Hz stereo 16-bit: " + path)
		var seconds := float(data_bytes) / (48000.0 * 2.0 * 2.0)
		_expect(
			absf(seconds - float(spec[1])) < 0.005,
			"campfire cue length must match the synthesizer: %s seconds=%.3f" % [path, seconds]
		)


func _verify_presentation_lockstep() -> void:
	_leg_count += 1
	# tools/synth_tower_campfire_ignition_sfx_20261005.py drives each wisp's pan, speed and the
	# gather swell from these values. Moving any of them means regenerating the two cues.
	_expect(
		is_equal_approx(TowerCampfirePresentationState.IGNITION_GATHER_SEC, GATHER_SEC)
		and is_equal_approx(TowerCampfirePresentationState.IGNITION_BLOOM_SEC, BLOOM_SEC),
		"the merge cue converges at the 0.72 s gather and the catch follows the 0.36 s bloom"
	)
	var starts: Dictionary = TowerCampfirePresentationRenderer.CAMPFIRE_WISP_STARTS
	_expect(
		starts.size() == 3
		and starts.get("wisp_cyan", Vector2.INF) == Vector2(220.0, 330.0)
		and starts.get("wisp_violet", Vector2.INF) == Vector2(545.0, 320.0)
		and starts.get("wisp_jade", Vector2.INF) == Vector2(380.0, 160.0),
		"the three wisps start where the merge cue pans them from (left cyan, right violet, top jade)"
	)
	_expect(
		is_equal_approx(TowerCampfirePresentationRenderer.CAMPFIRE_WISP_GATHER_HEIGHT_RATIO, 0.42)
		and TowerCampfirePresentationRenderer.CAMPFIRE_FLAME_DRAW_SIZE == Vector2(104.0, 104.0),
		"the wisps still meet 0.42 flame heights above the flame anchor"
	)
	_expect(
		GameUiFeedbackAudio.CUE_SPECS.has(MERGE_CUE) and GameUiFeedbackAudio.CUE_SPECS.has(IGNITE_CUE)
		and GameUiFeedbackAudio.CUE_IDS.has(MERGE_CUE) and GameUiFeedbackAudio.CUE_IDS.has(IGNITE_CUE),
		"both campfire cues are registered UI feedback cues"
	)


func _verify_production_click_merge_bloom_and_leave() -> void:
	_leg_count += 1
	var context := _arrive_at_campfire("campfire-audio-click")
	var flow: Object = context.get("flow")
	var owner: Object = context.get("owner")
	var audio: RecordingAudio = context.get("audio")
	if flow == null:
		return
	_expect(_phase(flow) == "dormant" and audio.calls.is_empty(), "the arrived campfire waits unlit and silent")
	_motion(flow, FIRE_CENTER)
	_motion(flow, Vector2(120.0, 120.0))
	_click(flow, Vector2(120.0, 640.0))
	_press(flow, FIRE_CENTER)
	flow.update_selective(TICK, owner)
	_release(flow, Vector2(120.0, 120.0))
	for _tick in range(30):
		flow.update_selective(TICK, owner)
	_expect(
		_phase(flow) == "dormant" and audio.calls.is_empty(),
		"hover, an outside click, a bare press and a release off the fire stay unlit and silent (calls=%s)" % [audio.calls]
	)
	_click(flow, FIRE_CENTER)
	_expect(_phase(flow) == "intro", "the production click lights the campfire")
	_expect(
		audio.calls == ["merge"],
		"the lighting click plays the wisp merge exactly once and nothing else yet (calls=%s)" % [audio.calls]
	)
	var ignite_tick := -1
	var bloom_tick := -1
	var ignite_elapsed := -1.0
	for tick in range(1, 121):
		var before := audio.count("ignite")
		flow.update_selective(TICK, owner)
		var debug_state: Dictionary = flow.get_campfire_presentation_debug_state()
		if bloom_tick < 0 and str(debug_state.get("ignition_stage", "")) in ["bloom", "loop"]:
			bloom_tick = tick
		if audio.count("ignite") > before:
			ignite_tick = tick
			ignite_elapsed = float(debug_state.get("ignition_elapsed_sec", -1.0))
	_expect(bloom_tick == BLOOM_TICK, "the flame is first drawn on tick %d after the click (got %d)" % [BLOOM_TICK, bloom_tick])
	_expect(
		ignite_tick == bloom_tick and audio.count("ignite") == 1,
		"the catch plays once, on the very tick the flame is first drawn (ignite tick %d, bloom tick %d, calls=%s)"
		% [ignite_tick, bloom_tick, audio.calls]
	)
	_expect(
		ignite_elapsed >= GATHER_SEC and ignite_elapsed - TICK < GATHER_SEC,
		"the catch rings on the first tick past the 0.72 s gather (rang at %.4f)" % ignite_elapsed
	)
	_click(flow, FIRE_CENTER)
	for _step in range(16):
		if _phase(flow) == "menu":
			break
		flow.update_selective(0.5, owner)
		_click(flow, DIALOGUE_POINT)
	_expect(_phase(flow) == "menu", "the intro monologue still unlocks the campfire menu")
	var result: Dictionary = flow.execute_node_action("rest:rest", "campfire-audio-click:pick")
	_expect(bool(result.get("applied", false)), "one campfire choice still commits its result")
	for _tick in range(240):
		flow.update_selective(TICK, owner)
	_expect(
		audio.calls == ["merge", "ignite"],
		"dialogue, menu, choice, result and the flame loop never replay a cue (calls=%s)" % [audio.calls]
	)
	for _step in range(8):
		_click(flow, DIALOGUE_POINT)
		flow.update_selective(0.01, owner)
		if flow.get_phase_name() != "NODE_MODAL":
			break
	_expect(flow.get_phase_name() == "ROUTE_AIM", "the committed campfire still ends at route selection")
	_expect(
		audio.calls == ["merge", "ignite", "stop"],
		"leaving the campfire fades its cues exactly once (calls=%s)" % [audio.calls]
	)
	print("CAMPFIRE_IGNITION_AUDIO click calls=%s bloom_tick=%d ignite_tick=%d ignite_elapsed=%.4f" % [
		audio.calls, bloom_tick, ignite_tick, ignite_elapsed])


func _verify_resume_replays_only_a_replayed_ignition() -> void:
	_leg_count += 1
	var context := _arrive_at_campfire("campfire-audio-resume")
	var flow: Object = context.get("flow")
	var owner: Object = context.get("owner")
	var audio: RecordingAudio = context.get("audio")
	if flow == null:
		return
	var dormant_snapshot: Dictionary = flow.export_persistable_snapshot()
	_click(flow, FIRE_CENTER)
	# The click's own autosave captures the ignition at elapsed 0.
	var lit_snapshot: Dictionary = flow.export_persistable_snapshot()
	_expect(
		is_zero_approx(float(lit_snapshot.get("campfire_presentation_state", {}).get("ignition_elapsed_sec", -1.0)))
		and str(lit_snapshot.get("campfire_presentation_state", {}).get("phase", "")) == "intro",
		"the lighting click's snapshot stores the ignition at its first frame"
	)
	for _tick in range(90):
		flow.update_selective(TICK, owner)
	_click(flow, DIALOGUE_POINT)
	flow.update_selective(0.5, owner)
	_click(flow, DIALOGUE_POINT)
	var burning_snapshot: Dictionary = flow.export_persistable_snapshot()
	_expect(
		float(burning_snapshot.get("campfire_presentation_state", {}).get("ignition_elapsed_sec", 0.0)) >= GATHER_SEC,
		"a later checkpoint stores an already burning flame"
	)

	var lit := _restore(lit_snapshot)
	var lit_flow: Object = lit.get("flow")
	var lit_audio: RecordingAudio = lit.get("audio")
	if lit_flow != null:
		var debug_state: Dictionary = lit_flow.get_campfire_presentation_debug_state()
		_expect(
			lit_audio.calls.is_empty()
			and bool(debug_state.get("merge_replay_pending", false))
			and bool(debug_state.get("ignite_cue_pending", false)),
			"restoring the lit-at-zero save is silent until the restored modal ticks (calls=%s)" % [lit_audio.calls]
		)
		lit_flow.update_selective(TICK, lit.get("owner"))
		_expect(lit_audio.calls == ["merge"], "the first restored tick replays the merge with the replayed gather (calls=%s)" % [lit_audio.calls])
		var ignite_tick := -1
		for tick in range(2, 121):
			var before := lit_audio.count("ignite")
			lit_flow.update_selective(TICK, lit.get("owner"))
			if lit_audio.count("ignite") > before:
				ignite_tick = tick
		_expect(
			ignite_tick == BLOOM_TICK and lit_audio.calls == ["merge", "ignite"],
			"the replayed flame catches once on its first drawn tick (tick %d, calls=%s)" % [ignite_tick, lit_audio.calls]
		)

	for case: Array in [["burning", burning_snapshot], ["dormant", dormant_snapshot]]:
		var restored := _restore(case[1])
		var restored_flow: Object = restored.get("flow")
		var restored_audio: RecordingAudio = restored.get("audio")
		if restored_flow == null:
			continue
		for _tick in range(120):
			restored_flow.update_selective(TICK, restored.get("owner"))
		_expect(
			restored_audio.calls.is_empty(),
			"restoring a %s campfire replays no ignition sound (calls=%s)" % [case[0], restored_audio.calls]
		)
		if case[0] == "dormant":
			_click(restored_flow, FIRE_CENTER)
			_expect(restored_audio.calls == ["merge"], "a restored unlit campfire still sounds when the player lights it")

	for _step in range(16):
		if _phase(flow) == "menu":
			break
		flow.update_selective(0.5, owner)
		_click(flow, DIALOGUE_POINT)
	_expect(bool(flow.execute_node_action("rest:rest", "campfire-audio-resume:pick").get("applied", false)), "the resume fixture commits a result")
	var result_snapshot: Dictionary = flow.export_persistable_snapshot()
	var result := _restore(result_snapshot)
	if result.get("flow") != null:
		for _tick in range(120):
			result.get("flow").update_selective(TICK, result.get("owner"))
		var result_audio: RecordingAudio = result.get("audio")
		_expect(result_audio.calls.is_empty(), "restoring a campfire result replays no ignition sound (calls=%s)" % [result_audio.calls])
	_expect(audio.calls == ["merge", "ignite"], "the original flow still played its own pair once (calls=%s)" % [audio.calls])


func _verify_mid_sequence_close_and_unlit_close() -> void:
	_leg_count += 1
	var context := _arrive_at_campfire("campfire-audio-close")
	var flow: Object = context.get("flow")
	var owner: Object = context.get("owner")
	var audio: RecordingAudio = context.get("audio")
	if flow == null:
		return
	_click(flow, FIRE_CENTER)
	for _tick in range(10):
		flow.update_selective(TICK, owner)
	var modal_state: Object = flow.get("_node_modal_state")
	modal_state.close()
	_expect(audio.calls == ["merge", "stop"], "closing mid-gather fades the merge once (calls=%s)" % [audio.calls])
	var debug_state: Dictionary = flow.get_campfire_presentation_debug_state()
	_expect(not bool(debug_state.get("ignite_cue_pending", true)), "the closed presentation drops its pending catch")
	for _tick in range(90):
		flow.update_selective(TICK, owner)
	modal_state.close()
	_expect(audio.calls == ["merge", "stop"], "no catch and no second stop after the node is gone (calls=%s)" % [audio.calls])

	var unlit := _arrive_at_campfire("campfire-audio-unlit")
	var unlit_flow: Object = unlit.get("flow")
	var unlit_audio: RecordingAudio = unlit.get("audio")
	if unlit_flow == null:
		return
	unlit_flow.get("_node_modal_state").close()
	_expect(unlit_audio.calls.is_empty(), "closing an unlit campfire sends no stop (calls=%s)" % [unlit_audio.calls])

	# Direct state: the catch predicate is the renderer's bloom predicate, and no audio is optional.
	var state := TowerCampfirePresentationState.new()
	var direct := RecordingAudio.new()
	state.configure(true, ["line"], "", [], direct)
	_expect(state.ignite() and direct.calls == ["merge"], "direct ignition plays the merge")
	# advance() clamps one step to 0.5 s, so reach the last gather instant in two steps.
	state.advance(0.5)
	state.advance(GATHER_SEC - 0.501)
	_expect(
		direct.calls == ["merge"] and str(state.get_debug_state().get("ignition_stage", "")) == "gather",
		"no catch while the wisps still gather"
	)
	state.advance(0.002)
	_expect(
		direct.calls == ["merge", "ignite"] and str(state.get_debug_state().get("ignition_stage", "")) == "bloom",
		"the catch rings on the same tick the stage turns to bloom"
	)
	_expect(not state.ignite(), "a lit campfire cannot be lit again")
	state.reset()
	state.reset()
	_expect(direct.calls == ["merge", "ignite", "stop"], "reset fades once and only once (calls=%s)" % [direct.calls])
	var silent := TowerCampfirePresentationState.new()
	silent.configure(true, ["line"])
	_expect(silent.ignite(), "a presentation without audio still lights")
	silent.advance(1.0)
	silent.reset()


func _verify_real_game_audio_players_and_fade() -> void:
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
	var merge: AudioStreamPlayer = ui.get_player(MERGE_CUE)
	var ignite: AudioStreamPlayer = ui.get_player(IGNITE_CUE)
	_expect_player(merge, MERGE_PATH, MERGE_GAIN_DB, MERGE_SECONDS, "wisp merge")
	_expect_player(ignite, IGNITE_PATH, IGNITE_GAIN_DB, IGNITE_SECONDS, "ignite")
	_expect(merge != null and merge != ignite, "merge and ignite own distinct players")
	var prewarm_paths: Array[String] = ui.get_prewarm_stream_paths()
	var boot_paths: Array[String] = BattleEntryScriptPrewarm.collect_audio_paths()
	var sfx_players: Array = _real_audio._get_sfx_players()
	for path: String in [MERGE_PATH, IGNITE_PATH]:
		_expect(prewarm_paths.has(path), "UI feedback step 0 prewarm projects " + path)
		_expect(boot_paths.has(path), "confirmed boot audio plan includes " + path)
	for player: AudioStreamPlayer in [merge, ignite]:
		_expect(sfx_players.has(player), "global SFX list carries every campfire cue player")
	if merge == null or ignite == null or merge.stream == null or ignite.stream == null:
		return
	_real_audio.play_tower_campfire_wisp_merge()
	_expect(merge.playing and is_equal_approx(merge.pitch_scale, 1.0), "merge facade starts its player at unit pitch")
	_real_audio.play_tower_campfire_ignite()
	_expect(ignite.playing and merge.playing, "the catch starts its own player without cutting the merge tail")
	_real_audio.stop_tower_campfire_sounds()
	_expect(
		merge.playing and ignite.playing
		and bool(ui.is_cue_fading(MERGE_CUE)) and bool(ui.is_cue_fading(IGNITE_CUE)),
		"stop fades both campfire cues instead of cutting them"
	)
	await create_timer(GameUiFeedbackAudio.TOWER_CAMPFIRE_FADE_OUT_SEC + 0.15).timeout
	_expect(not merge.playing and not ignite.playing, "the fades end by stopping both players")
	_expect(
		is_equal_approx(merge.volume_db, MERGE_GAIN_DB) and is_equal_approx(ignite.volume_db, IGNITE_GAIN_DB),
		"the fades restore each cue gain for its next play"
	)
	_real_audio.stop_tower_campfire_sounds()
	_expect(not merge.playing and not ignite.playing, "stopping silent campfire cues is a no-op")


func _verify_real_audio_through_production_caller() -> void:
	_leg_count += 1
	if _real_audio == null:
		_failures.append("real GameAudio must exist for the caller-path leg")
		return
	var ui: Object = _real_audio.game_ui_feedback_audio
	var merge: AudioStreamPlayer = ui.get_player(MERGE_CUE)
	var ignite: AudioStreamPlayer = ui.get_player(IGNITE_CUE)
	if merge == null or ignite == null:
		_failures.append("real campfire players must exist for the caller-path leg")
		return
	merge.stop()
	ignite.stop()
	var context := _arrive_at_campfire("campfire-audio-real", _real_audio)
	var flow: Object = context.get("flow")
	var owner: Object = context.get("owner")
	if flow == null:
		return
	_click(flow, FIRE_CENTER)
	_expect(merge.playing and not ignite.playing, "the production click starts the real merge player only")
	for _tick in range(BLOOM_TICK - 1):
		flow.update_selective(TICK, owner)
	_expect(not ignite.playing, "the real catch waits for the flame")
	flow.update_selective(TICK, owner)
	_expect(ignite.playing, "the production bloom tick starts the real catch player (zero-argument facade)")
	flow.get("_node_modal_state").close()
	_expect(bool(ui.is_cue_fading(IGNITE_CUE)), "leaving the node fades the real catch player")
	await create_timer(GameUiFeedbackAudio.TOWER_CAMPFIRE_FADE_OUT_SEC + 0.15).timeout
	_expect(
		not merge.playing and not ignite.playing
		and is_equal_approx(merge.volume_db, MERGE_GAIN_DB) and is_equal_approx(ignite.volume_db, IGNITE_GAIN_DB),
		"the real campfire players stop and keep their gains"
	)


func _arrive_at_campfire(run_id: String, audio: Object = null) -> Dictionary:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = RuntimePerkState.new()
	registry.instances["active_item_runtime"] = ActiveItemRuntime.new()
	var recording: RecordingAudio = null
	if audio == null:
		recording = RecordingAudio.new()
		audio = recording
	registry.instances["game_audio"] = audio
	var flow := TowerAscentFlowOwner.new()
	var begun: bool = flow.begin_vertical_slice(owner, Callable(), {
		"run_id": run_id,
		"map_seed": _initial_route_seed,
		"node_modal_kind": "rest",
		"registry": registry,
	})
	_expect(begun, "campfire audio fixture %s enters through the real tower flow" % run_id)
	var arrived := begun and TowerAscentNodeArrivalTestFixture.advance_to_node_modal(flow, "question", owner, "rest")
	_expect(arrived, "campfire audio fixture %s arrives through the concealed question route" % run_id)
	if not arrived:
		return {"flow": null, "owner": owner, "audio": recording}
	return {"flow": flow, "owner": owner, "audio": recording, "registry": registry}


func _restore(snapshot: Dictionary) -> Dictionary:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	registry.instances["runtime_perk_state"] = RuntimePerkState.new()
	registry.instances["active_item_runtime"] = ActiveItemRuntime.new()
	var audio := RecordingAudio.new()
	registry.instances["game_audio"] = audio
	var flow := TowerAscentFlowOwner.new()
	var restored: bool = flow.restore_snapshot(snapshot, Callable(), owner, registry)
	_expect(restored and flow.get_phase_name() == "NODE_MODAL", "the campfire snapshot restores into its node modal")
	return {"flow": flow if restored else null, "owner": owner, "audio": audio}


func _phase(flow: Object) -> String:
	return str(flow.get_campfire_presentation_debug_state().get("phase", ""))


func _motion(flow: Object, position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	flow.handle_input(motion)


func _press(flow: Object, position: Vector2) -> void:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = position
	press.pressed = true
	flow.handle_input(press)


func _release(flow: Object, position: Vector2) -> void:
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.position = position
	release.pressed = false
	flow.handle_input(release)


func _click(flow: Object, position: Vector2) -> void:
	_press(flow, position)
	_release(flow, position)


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
