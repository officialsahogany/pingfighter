extends SceneTree

## 무공 강화 성공 연출 효과음 씰 (2026-09-27).
## 사용자 지정: 강화를 누르는 순간 구매음(FireballPassByHeavy), 강화된 카드가 나타나는 순간 등장음(ESM quick
## match chime). 그 뒤 수치 증가분 띵(합성, G6·Bb6·C7·D7)은 그대로 둔다.
## 1) 생산 입력으로 강화를 사면 연출이 시작되는 그 호출에서 구매음이 정확히 1회, 카드 선택음은 0회.
## 2) 등장음은 연출 시계가 카드 교체(1.45 s, 성공 모델이 display_stage 를 "upgraded" 로 바꾸는 틱)를 처음 넘는
##    틱에서 정확히 1회. 그 전엔 무음.
## 3) 강화된 카드가 그리는 수치 증가분 수(렌더러 delta_emphasis_count)만큼 띵이 울리고, i 번째 띵은
##    2.12 + 0.12(i-1) 초를 처음 넘는 틱에서 한 번. 여러 줄은 한 음씩 오르고 최대 4, 성급이 그대로면 0.
## 4) 키로 건너뛰거나 화면이 리셋되면 구매음·등장음이 페이드로 멈추고 남은 등장음·띵은 울리지 않는다. 클릭은
##    연출을 못 끊고, 자연 종료(3.3 s)는 소리를 건드리지 않는다.
## 5) 실 GameAudio: 플레이어·경로·게인·SFX 버스·48k 스테레오·길이, 페이드 뒤 볼륨 복원, 페이드 중 재생,
##    step 0 프리웜과 부트 확정 오디오 경로. 생산 호출 경로로 실 플레이어가 울린다(GRT-048 인자 수).
## 6) GRT-036: fmt+data 만 가진 48k/16bit 스테레오 정본 컨테이너. 7) 등장음·띵 시각 상수 락스텝.

const UpgradeFixture := preload("res://tests/support/feedback13_upgrade_modal_production_fixture.gd")
const GameAudio := preload("res://scripts/audio/game_audio.gd")
const GameUiFeedbackAudio := preload("res://scripts/audio/game_ui_feedback_audio.gd")
const BattleEntryScriptPrewarm := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const UpgradeRenderer := preload("res://scripts/hud/runtime_perk_reward_upgrade_renderer.gd")
const UpgradeFxHost := preload("res://scripts/hud/tower_reward_upgrade_success_fx_host.gd")

const VIEW_SIZE := Vector2i(1400, 1050)
const TICK := 1.0 / 60.0
const PRESS_CUE := "tower_reward_upgrade_press"
const REVEAL_CUE := "tower_reward_upgrade_reveal"
const PRESS_PATH := "res://assets/sounds/tower_reward_upgrade_press.wav"
const REVEAL_PATH := "res://assets/sounds/tower_reward_upgrade_reveal.wav"
const PING_CUES: Array[String] = [
	"tower_reward_upgrade_delta_ping_1",
	"tower_reward_upgrade_delta_ping_2",
	"tower_reward_upgrade_delta_ping_3",
	"tower_reward_upgrade_delta_ping_4",
]
const PING_PATHS: Array[String] = [
	"res://assets/sounds/tower_reward_upgrade_delta_ping_1.wav",
	"res://assets/sounds/tower_reward_upgrade_delta_ping_2.wav",
	"res://assets/sounds/tower_reward_upgrade_delta_ping_3.wav",
	"res://assets/sounds/tower_reward_upgrade_delta_ping_4.wav",
]
const PRESS_GAIN_DB := -5.0
const REVEAL_GAIN_DB := -2.0
const PING_GAIN_DB := -6.0
const PRESS_SECONDS := 2.672
const REVEAL_SECONDS := 4.581
const PING_SECONDS := 1.10
const REVEAL_SEC := 1.45
const DELTA_START_SEC := 2.12
const DELTA_STEP_SEC := 0.12
const EXPECTED_LEG_COUNT := 7

var _failures: Array[String] = []
var _leg_count := 0
var _real_host: Node2D = null
var _real_audio: GameAudio = null


class RecordingAudio:
	extends RefCounted

	var calls: Array[String] = []
	var ping_ordinals: Array[int] = []

	func play_tower_reward_upgrade_press() -> void:
		calls.append("press")

	func play_tower_reward_upgrade_reveal() -> void:
		calls.append("reveal")

	func stop_tower_reward_upgrade_sounds() -> void:
		calls.append("stop")

	func play_tower_reward_upgrade_delta_ping(ordinal: int) -> void:
		calls.append("ping")
		ping_ordinals.append(ordinal)

	func play_ui_card_select() -> void:
		calls.append("card")

	func count(name: String) -> int:
		return calls.count(name)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_verify_canonical_wav_containers()
	_verify_presentation_timing_lockstep()
	await _verify_real_game_audio_players_and_fade()
	await _verify_production_purchase_press_reveal_and_pings()
	await _verify_multi_line_pings_cap_and_guards()
	await _verify_skip_click_and_reset()
	await _verify_real_audio_through_production_caller()
	if _real_host != null and is_instance_valid(_real_host):
		_real_host.free()
	_real_audio = null
	for _frame in range(8):
		await process_frame
	_expect(
		_leg_count == EXPECTED_LEG_COUNT,
		"all %d upgrade presentation audio legs must execute (ran %d)" % [EXPECTED_LEG_COUNT, _leg_count]
	)
	for failure: String in _failures:
		push_error("TOWER_REWARD_UPGRADE_FORGE_AUDIO_RED " + failure)
	print("tower_reward_upgrade_forge_audio_smoke: %s failures=%d legs=%d" % [
		"ok" if _failures.is_empty() else "FAILED", _failures.size(), _leg_count])
	quit(0 if _failures.is_empty() else 1)


func _verify_canonical_wav_containers() -> void:
	_leg_count += 1
	var specs: Array = [[PRESS_PATH, PRESS_SECONDS], [REVEAL_PATH, REVEAL_SECONDS]]
	for path: String in PING_PATHS:
		specs.append([path, PING_SECONDS])
	for spec: Array in specs:
		var path := str(spec[0])
		var bytes := FileAccess.get_file_as_bytes(path)
		_expect(bytes.size() > 44, "upgrade cue WAV must exist with samples: " + path)
		if bytes.size() <= 44:
			continue
		_expect(
			bytes.slice(0, 4).get_string_from_ascii() == "RIFF"
			and bytes.slice(8, 12).get_string_from_ascii() == "WAVE",
			"upgrade cue must be a RIFF/WAVE container: " + path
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
			"GRT-036: upgrade cue must carry only fmt+data (vendor metadata stripped): %s chunks=%s" % [path, chunk_ids]
		)
		_expect(fmt_ok, "upgrade cue must be PCM 48000Hz stereo 16-bit: " + path)
		var seconds := float(data_bytes) / (48000.0 * 2.0 * 2.0)
		_expect(
			absf(seconds - float(spec[1])) < 0.005,
			"upgrade cue length must match its intake length: %s seconds=%.3f" % [path, seconds]
		)


func _verify_presentation_timing_lockstep() -> void:
	_leg_count += 1
	_expect(
		is_equal_approx(TowerRewardPickState.UPGRADE_SUCCESS_WREATH_END_SEC, REVEAL_SEC)
		and is_equal_approx(UpgradeFxHost.SWAP_SEC, REVEAL_SEC),
		"the reveal chime rings on the 1.45 s card swap the flash host and the pick state share"
	)
	var delta_landing := (
		UpgradeRenderer.TOWER_REWARD_UPGRADE_DELTA_REVEAL_START_SEC
		+ UpgradeRenderer.TOWER_REWARD_UPGRADE_DELTA_REVEAL_SEC
	)
	_expect(
		is_equal_approx(TowerRewardPickState.UPGRADE_SUCCESS_DELTA_PING_START_SEC, delta_landing)
		and is_equal_approx(delta_landing, DELTA_START_SEC),
		"the first delta ping rings when the renderer lands the first delta (%.3f)" % delta_landing
	)
	_expect(
		is_equal_approx(
			TowerRewardPickState.UPGRADE_SUCCESS_DELTA_PING_STEP_SEC,
			UpgradeRenderer.TOWER_REWARD_UPGRADE_DELTA_STAGGER_SEC
		)
		and is_equal_approx(UpgradeRenderer.TOWER_REWARD_UPGRADE_DELTA_STAGGER_SEC, DELTA_STEP_SEC),
		"each next delta ping follows the renderer's stagger"
	)
	_expect(
		TowerRewardPickState.UPGRADE_SUCCESS_DELTA_PING_MAX
		== GameUiFeedbackAudio.TOWER_REWARD_UPGRADE_DELTA_PING_CUES.size(),
		"the ping cap matches the ping cues that exist"
	)
	_expect(
		not GameUiFeedbackAudio.CUE_SPECS.has("tower_reward_upgrade_forge"),
		"the replaced synthesized forge cue is no longer registered"
	)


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
	var press: AudioStreamPlayer = ui.get_player(PRESS_CUE)
	var reveal: AudioStreamPlayer = ui.get_player(REVEAL_CUE)
	_expect_player(press, PRESS_PATH, PRESS_GAIN_DB, PRESS_SECONDS, "press")
	_expect_player(reveal, REVEAL_PATH, REVEAL_GAIN_DB, REVEAL_SECONDS, "reveal")
	_expect(press != reveal, "press and reveal own distinct players")
	var pings: Array[AudioStreamPlayer] = []
	for index in range(PING_CUES.size()):
		var ping: AudioStreamPlayer = ui.get_player(PING_CUES[index])
		_expect_player(ping, PING_PATHS[index], PING_GAIN_DB, PING_SECONDS, PING_CUES[index])
		_expect(ping != press and ping != reveal and not pings.has(ping), "every upgrade cue owns its own player")
		pings.append(ping)
	var prewarm_paths: Array[String] = ui.get_prewarm_stream_paths()
	var boot_paths: Array[String] = BattleEntryScriptPrewarm.collect_audio_paths()
	var sfx_players: Array = _real_audio._get_sfx_players()
	for path: String in [PRESS_PATH, REVEAL_PATH] + PING_PATHS:
		_expect(prewarm_paths.has(path), "UI feedback step 0 prewarm projects " + path)
		_expect(boot_paths.has(path), "confirmed boot audio plan includes " + path)
	for player: AudioStreamPlayer in [press, reveal] + pings:
		_expect(sfx_players.has(player), "global SFX list carries every upgrade cue player")
	if press == null or reveal == null or press.stream == null or reveal.stream == null or pings.has(null):
		return
	_real_audio.play_tower_reward_upgrade_press()
	_expect(press.playing and is_equal_approx(press.pitch_scale, 1.0), "press facade starts its player at unit pitch")
	_real_audio.play_tower_reward_upgrade_reveal()
	_expect(reveal.playing and press.playing, "reveal starts its own player without cutting the press")
	_real_audio.stop_tower_reward_upgrade_sounds()
	_expect(
		press.playing and reveal.playing
		and bool(ui.is_cue_fading(PRESS_CUE)) and bool(ui.is_cue_fading(REVEAL_CUE)),
		"stop fades both presentation cues instead of cutting them"
	)
	await create_timer(0.35).timeout
	_expect(not press.playing and not reveal.playing, "the fades end by stopping both players")
	_expect(
		is_equal_approx(press.volume_db, PRESS_GAIN_DB) and is_equal_approx(reveal.volume_db, REVEAL_GAIN_DB),
		"the fades restore each cue gain for its next play"
	)
	_real_audio.play_tower_reward_upgrade_press()
	_real_audio.stop_tower_reward_upgrade_sounds()
	_real_audio.play_tower_reward_upgrade_press()
	_expect(
		press.playing and not bool(ui.is_cue_fading(PRESS_CUE)) and is_equal_approx(press.volume_db, PRESS_GAIN_DB),
		"playing again during a fade cancels it at full gain"
	)
	press.stop()
	for ordinal in range(1, PING_CUES.size() + 1):
		_real_audio.play_tower_reward_upgrade_delta_ping(ordinal)
		_expect(pings[ordinal - 1].playing, "ping %d starts its own player" % ordinal)
	for ping: AudioStreamPlayer in pings:
		_expect(ping.playing, "a later ping must not cut an earlier one")
		ping.stop()
	_real_audio.play_tower_reward_upgrade_delta_ping(0)
	_real_audio.play_tower_reward_upgrade_delta_ping(PING_CUES.size() + 1)
	var stray := false
	for ping: AudioStreamPlayer in pings:
		stray = stray or ping.playing
	_expect(not stray, "out-of-range ping ordinals stay silent")


func _verify_production_purchase_press_reveal_and_pings() -> void:
	_leg_count += 1
	var viewport := _make_viewport()
	var fixture := UpgradeFixture.new()
	var fixture_ready: bool = fixture.build(viewport, Vector2(VIEW_SIZE))
	_expect(fixture_ready, "production reward-pick fixture must start")
	if not fixture_ready:
		await _dispose(fixture, viewport)
		return
	var audio := RecordingAudio.new()
	fixture.registry.instances["game_audio"] = audio
	_expect(fixture.open_upgrade_via_production_input("common_swiftness"), "upgrade modal opens through production input")
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_motion(confirm_center)
	fixture.route_mouse_button(confirm_center, true)
	_expect(audio.count("press") == 0, "pressing confirm alone must not commit or play the press cue")
	fixture.route_mouse_button(confirm_center, false)
	_expect(
		fixture.flow.upgrade_calls == 1 and bool(_success_model(fixture).get("active", false)),
		"releasing confirm commits one upgrade and starts the presentation"
	)
	_expect(audio.count("press") == 1, "the committed upgrade plays the press cue exactly once (calls=%s)" % [audio.calls])
	_expect(audio.count("card") == 0, "the press cue replaces the card-select click on the upgrade purchase")
	_expect(audio.count("reveal") == 0 and audio.ping_ordinals.is_empty(), "the reveal and pings wait for their beats")
	var reveal_at := -1.0
	var ping_elapsed: Array[float] = []
	var drawn_deltas := -1
	var early := false
	var ticks := 0
	while bool(_success_model(fixture).get("active", false)) and ticks < 400:
		var reveals_before := audio.count("reveal")
		var rung_before := audio.ping_ordinals.size()
		fixture.reward_state.update(TICK)
		ticks += 1
		if not bool(fixture.reward_state.get("_upgrade_success_active")):
			break
		var elapsed := float(fixture.reward_state.get("_upgrade_success_elapsed"))
		if audio.count("reveal") > reveals_before:
			reveal_at = elapsed
		for _new_ping in range(audio.ping_ordinals.size() - rung_before):
			ping_elapsed.append(elapsed)
		if elapsed < REVEAL_SEC and audio.count("reveal") > 0:
			early = true
		if elapsed < DELTA_START_SEC and not audio.ping_ordinals.is_empty():
			early = true
		if drawn_deltas < 0 and elapsed >= 2.8:
			await _draw_production_host(fixture)
			var receipt: Dictionary = fixture.renderer_proxy.renderer.get_last_tower_reward_upgrade_draw_receipt()
			drawn_deltas = int(receipt.get("delta_emphasis_count", -1))
	_expect(not early, "neither the reveal nor a ping may ring before its beat")
	_expect(audio.count("reveal") == 1, "the upgraded card's reveal plays exactly once (calls=%s)" % [audio.calls])
	_expect(
		reveal_at >= REVEAL_SEC and reveal_at - TICK < REVEAL_SEC + 0.0001,
		"the reveal rings on the first tick past the 1.45 s swap (rang at %.3f)" % reveal_at
	)
	_expect(drawn_deltas >= 1, "the held card must draw at least one rising delta (drawn=%d)" % drawn_deltas)
	_expect(
		audio.ping_ordinals.size() == drawn_deltas,
		"one ping per delta the held card draws (pings=%d drawn=%d)" % [audio.ping_ordinals.size(), drawn_deltas]
	)
	for index in range(audio.ping_ordinals.size()):
		var due := DELTA_START_SEC + DELTA_STEP_SEC * float(index)
		_expect(audio.ping_ordinals[index] == index + 1, "pings climb in order (got %s)" % [audio.ping_ordinals])
		if index < ping_elapsed.size():
			_expect(
				ping_elapsed[index] >= due and ping_elapsed[index] - TICK < due + 0.0001,
				"ping %d rings on the first tick past %.2f s (rang at %.3f)" % [index + 1, due, ping_elapsed[index]]
			)
	_expect(not bool(_success_model(fixture).get("active", false)), "the presentation ends on its own")
	_expect(audio.count("stop") == 0, "the natural end leaves the reveal chime to ring out")
	_expect(audio.count("press") == 1, "the presentation ticks never replay the press cue")
	fixture.route_key(KEY_ESCAPE)
	_expect(fixture.get_modal().is_empty() and audio.count("stop") == 0, "closing after the presentation does not touch the cues")
	print("UPGRADE_PRESENTATION_AUDIO press=%d card=%d reveal=%d reveal_at=%.3f pings=%s drawn_deltas=%d rang_at=%s" % [
		audio.count("press"), audio.count("card"), audio.count("reveal"), reveal_at, audio.ping_ordinals,
		drawn_deltas, ping_elapsed])
	await _dispose(fixture, viewport)


func _verify_multi_line_pings_cap_and_guards() -> void:
	_leg_count += 1
	var viewport := _make_viewport()
	var fixture := UpgradeFixture.new()
	var fixture_ready: bool = fixture.build(viewport, Vector2(VIEW_SIZE))
	_expect(fixture_ready, "multi-line fixture must start")
	if not fixture_ready:
		await _dispose(fixture, viewport)
		return
	var audio := RecordingAudio.new()
	fixture.registry.instances["game_audio"] = audio
	_expect(fixture.open_upgrade_via_production_input("common_swiftness"), "multi-line fixture opens the upgrade modal")
	var state: Object = fixture.reward_state
	var rect := Rect2(Vector2(420.0, 220.0), Vector2(260.0, 380.0))
	var before := {"display_level": 3}
	var three := {"display_level": 4, "stat_rows": _rows(3)}
	_expect(bool(state.call("_start_upgrade_success_presentation", rect, 2, 3, before, three)), "a presentation with three rising lines starts")
	_expect(audio.count("press") == 1, "starting the presentation plays the press cue once")
	_expect(
		not bool(state.call("_start_upgrade_success_presentation", rect, 2, 3, before, three)),
		"a second start while one runs is refused"
	)
	_expect(audio.count("press") == 1, "a refused start stays silent")
	var rang_at := _tick_through(state, audio)
	_expect(audio.count("reveal") == 1, "the direct presentation also reveals exactly once")
	_expect(audio.ping_ordinals == [1, 2, 3], "three rising lines ring pings 1, 2, 3 (got %s)" % [audio.ping_ordinals])
	for index in range(rang_at.size()):
		var due := DELTA_START_SEC + DELTA_STEP_SEC * float(index)
		_expect(
			rang_at[index] >= due and rang_at[index] - TICK < due + 0.0001,
			"line %d pings on its own landing tick (rang at %.3f, due %.2f)" % [index + 1, rang_at[index], due]
		)
	audio.ping_ordinals.clear()
	var six := {"display_level": 4, "stat_rows": _rows(6)}
	_expect(bool(state.call("_start_upgrade_success_presentation", rect, 2, 3, before, six)), "a six-line presentation starts")
	_tick_through(state, audio)
	_expect(audio.ping_ordinals == [1, 2, 3, 4], "pings cap at four notes (got %s)" % [audio.ping_ordinals])
	_expect(audio.count("reveal") == 2, "every presentation reveals its card once")
	audio.ping_ordinals.clear()
	var same_rank := {"display_level": 3, "stat_rows": _rows(2)}
	_expect(bool(state.call("_start_upgrade_success_presentation", rect, 2, 3, before, same_rank)), "a same-rank presentation starts")
	_tick_through(state, audio)
	_expect(audio.ping_ordinals.is_empty(), "lines do not rise (or ping) when the rank line does not climb")
	_expect(audio.count("reveal") == 3, "the card swap still reveals when the rank line does not climb")
	var press_before := audio.count("press")
	_expect(
		not bool(state.call("_start_upgrade_success_presentation", Rect2(), 2, 3, before, three)),
		"a presentation without a card rect cannot start"
	)
	_expect(audio.count("press") == press_before, "no press cue without a presentation")
	await _dispose(fixture, viewport)


func _verify_skip_click_and_reset() -> void:
	_leg_count += 1
	var viewport := _make_viewport()
	var fixture := UpgradeFixture.new()
	var fixture_ready: bool = fixture.build(viewport, Vector2(VIEW_SIZE))
	_expect(fixture_ready, "skip fixture must start")
	if not fixture_ready:
		await _dispose(fixture, viewport)
		return
	var audio := RecordingAudio.new()
	fixture.registry.instances["game_audio"] = audio
	_expect(fixture.open_upgrade_via_production_input("common_swiftness"), "skip fixture opens the upgrade modal")
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	_expect(audio.count("press") == 1, "first purchase plays the press cue")
	for _tick in range(60):
		fixture.reward_state.update(TICK)
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	_expect(
		bool(_success_model(fixture).get("active", false)) and audio.count("stop") == 0 and audio.count("press") == 1,
		"a click during the presentation is swallowed: no skip, no stop, no second purchase"
	)
	fixture.route_key(KEY_SPACE)
	_expect(not bool(_success_model(fixture).get("active", false)), "a key press skips the presentation")
	_expect(audio.count("stop") == 1, "the skip fades the presentation cues once")
	for _tick in range(240):
		fixture.reward_state.update(TICK)
	_expect(audio.count("reveal") == 0 and audio.ping_ordinals.is_empty(), "a presentation skipped before the swap never reveals or pings")
	confirm_center = fixture.get_action_center("confirm")
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	_expect(fixture.flow.upgrade_calls == 2 and audio.count("press") == 2, "the next purchase plays the press cue again")
	for _tick in range(100):
		fixture.reward_state.update(TICK)
	_expect(audio.count("reveal") == 1, "the second presentation reveals at its swap")
	fixture.reward_state.reset()
	_expect(audio.count("stop") == 2, "closing the reward screen mid-presentation fades the cues")
	_expect(audio.ping_ordinals.is_empty(), "the reset presentation rings no pings")
	print("UPGRADE_PRESENTATION_SKIP press=%d reveal=%d stop=%d pings=%s" % [
		audio.count("press"), audio.count("reveal"), audio.count("stop"), audio.ping_ordinals])
	await _dispose(fixture, viewport)


func _verify_real_audio_through_production_caller() -> void:
	_leg_count += 1
	if _real_audio == null:
		_failures.append("real GameAudio must exist for the caller-path leg")
		return
	var ui: Object = _real_audio.game_ui_feedback_audio
	var press: AudioStreamPlayer = ui.get_player(PRESS_CUE)
	var reveal: AudioStreamPlayer = ui.get_player(REVEAL_CUE)
	var first_ping: AudioStreamPlayer = ui.get_player(PING_CUES[0])
	if press == null or reveal == null or first_ping == null:
		_failures.append("real upgrade players must exist for the caller-path leg")
		return
	press.stop()
	reveal.stop()
	first_ping.stop()
	var viewport := _make_viewport()
	var fixture := UpgradeFixture.new()
	var fixture_ready: bool = fixture.build(viewport, Vector2(VIEW_SIZE))
	_expect(fixture_ready, "caller-path fixture must start")
	if not fixture_ready:
		await _dispose(fixture, viewport)
		return
	fixture.registry.instances["game_audio"] = _real_audio
	_expect(fixture.open_upgrade_via_production_input("common_swiftness"), "caller-path fixture opens the upgrade modal")
	var confirm_center: Vector2 = fixture.get_action_center("confirm")
	fixture.route_mouse_button(confirm_center, true)
	fixture.route_mouse_button(confirm_center, false)
	_expect(press.playing and not reveal.playing, "the production purchase starts the real press player only")
	var ticks := 0
	while not first_ping.playing and ticks < 200 and bool(fixture.reward_state.get("_upgrade_success_active")):
		fixture.reward_state.update(TICK)
		ticks += 1
	_expect(reveal.playing, "the production swap starts the real reveal player")
	_expect(first_ping.playing, "the production presentation rings the real first ping (one int argument)")
	fixture.route_key(KEY_SPACE)
	_expect(bool(ui.is_cue_fading(REVEAL_CUE)), "the production skip fades the real reveal player")
	await create_timer(0.35).timeout
	_expect(
		not press.playing and not reveal.playing
		and is_equal_approx(press.volume_db, PRESS_GAIN_DB) and is_equal_approx(reveal.volume_db, REVEAL_GAIN_DB),
		"the real presentation players stop and keep their gains"
	)
	first_ping.stop()
	await _dispose(fixture, viewport)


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


func _rows(count: int) -> Array:
	var rows: Array = []
	for index in range(count):
		rows.append({"text": "line %d" % index, "delta": "(+%d%%)" % (index + 1)})
	return rows


# Runs one presentation to its natural end; returns the elapsed time at each ping.
func _tick_through(state: Object, audio: RecordingAudio) -> Array[float]:
	var rang_at: Array[float] = []
	var ticks := 0
	while bool(state.get("_upgrade_success_active")) and ticks < 400:
		var rung_before := audio.ping_ordinals.size()
		state.call("update", TICK)
		ticks += 1
		var elapsed := float(state.get("_upgrade_success_elapsed"))
		for _new_ping in range(audio.ping_ordinals.size() - rung_before):
			rang_at.append(elapsed)
	return rang_at


func _make_viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	return viewport


func _dispose(fixture: Object, viewport: SubViewport) -> void:
	fixture.dispose()
	viewport.queue_free()
	await process_frame
	await process_frame


func _draw_production_host(fixture: Object) -> void:
	fixture.owner.queue_redraw()
	await process_frame
	await process_frame


func _success_model(fixture: Object) -> Dictionary:
	var success_value: Variant = fixture.get_modal().get("upgrade_success", {})
	return (success_value as Dictionary).duplicate(true) if success_value is Dictionary else {}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
