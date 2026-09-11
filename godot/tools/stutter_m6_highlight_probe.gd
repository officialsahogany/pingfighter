extends RefCounted

const LABEL := "physics.score_event.victory_highlight_record"


static func run(probe: SceneTree, scene: Node, registry: Object, logger: Object, seconds: float) -> Dictionary:
	var recorder: Object = registry.get_instance("victory_highlight_recorder")
	var round_state: Object = registry.get_instance("round_flow_state")
	var score: Object = registry.get_instance("match_score_state")
	# Keep the same production label over the complete scoring window.
	logger.next_log_msec = Time.get_ticks_msec() + 300000
	logger.samples.erase(LABEL)
	var goals: Array[Dictionary] = []
	var previous_count := 0
	var previous_total := 0
	var previous_player := int(score.player_score)
	var player_goals := 0
	var max_pending := 0
	var left := false
	var right := false
	var deadline: int = Time.get_ticks_usec() + int(seconds * 1000000.0)
	while Time.get_ticks_usec() < deadline and player_goals < 4:
		if round_state.is_waiting_for_serve():
			await probe._pulse_key(KEY_SPACE)
		var ball: Vector2 = scene.get("ball_pos")
		var player: Vector2 = scene.get("player_pos")
		var want_left: bool = ball.x < player.x + 55.0
		var want_right: bool = ball.x > player.x + 100.0
		if want_left != left:
			_key(KEY_A, want_left)
			left = want_left
		if want_right != right:
			_key(KEY_D, want_right)
			right = want_right
		await RenderingServer.frame_post_draw
		var sample: Dictionary = logger.samples.get(LABEL, {})
		var count: int = int(sample.get("count", 0))
		if count > previous_count:
			var total: int = int(sample.get("total_usec", 0))
			var current_player := int(score.player_score)
			var player_goal: bool = current_player > previous_player
			if player_goal:
				player_goals += current_player - previous_player
			var pending: int = int(recorder.get_debug_snapshot().get("pending_promotions", 0))
			max_pending = maxi(max_pending, pending)
			goals.append({"events":count-previous_count,"record_usec":total-previous_total,
				"player_goal":player_goal,"player_score":current_player,"boss_score":int(score.boss_score),
				"pending_after_score":pending,"visual_count":int(recorder.get_debug_snapshot()["visual_count"])})
			previous_count = count
			previous_total = total
			previous_player = current_player
		if bool(scene.get("game_over")):
			break
	_key(KEY_A, false)
	_key(KEY_D, false)
	for frame in range(120):
		await probe.process_frame
		if int(recorder.get_debug_snapshot().get("pending_promotions", 0)) == 0:
			break
	var selected: Array = recorder.get_promoted_clips_for_tests()
	var sample_count := 0
	var event_count := 0
	for clip: Dictionary in selected:
		sample_count += clip["samples"].size()
		event_count += clip["events"].size()
	return {"label":LABEL,"goals":goals,"player_goals":player_goals,"max_pending":max_pending,
		"max_usec":int(logger.samples.get(LABEL, {}).get("max_usec", 0)),
		"clip_samples":sample_count,"clip_events":event_count,"fixture":"natural production ball scoring; A/D ball-following controller; space serve"}


static func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
