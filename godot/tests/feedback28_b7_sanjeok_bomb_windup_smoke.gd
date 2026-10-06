extends SceneTree

# 피드백28 B7(3)(2026-09-18): NPC 노드 산적 '화약탄 투척'은 플레이어 액티브 아이템 발동 준비동작처럼 준비동작을 가진다.
# 계약: 준비 길이 = 플레이어 폭화탄 예비동작(GRENADE_THROW_WINDUP_MSEC 600ms = 36f)·시작에 play_throw_before(플레이어와 같은 큐)·
# 던질 때 play_throw, 준비 중 보스는 들어 올린 자세(hit frame 0)로 멈추고 손에 폭탄(FX 호스트 held bomb)·표적 링 없음,
# 표적은 던지는 순간의 플레이어 위치, 경직·곤봉과 겹치면 취소(2초 재시도)·쿨다운 정지면 준비 정지, 서브/라운드/스테이지 정리에서 준비 해제,
# 준비 중에는 곤봉 강타가 막힌다. 준비 중 HUD 카드 status=casting. 큰 스텝(캐치업)에서는 남은 스텝만큼 준비를 진행한다.
const Bomb := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const Combat := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const PlayerGrenade := preload("res://scripts/items/active_item_throw_controller.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Movement := preload("res://scripts/characters/player_movement_state.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_renderer.gd")

var _failures: Array[String] = []


class AudioProbe:
	extends RefCounted
	var log: Array[String] = []
	func play_throw() -> void: log.append("throw")
	func play_throw_before() -> void: log.append("throw_before")
	func play_sanjeok_bomb_explosion() -> void: log.append("explosion")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_contract()
	_prepare_throw_cancel()
	_pose_and_hud()
	_host_held_bomb()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_b7_sanjeok_bomb_windup_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _context() -> Dictionary:
	return {"current_stage": 1, "ball_active": true, "width": 760.0, "height": 750.0, "boss_pos": Vector2(330.0, 25.0), "boss_paddle_width": 100.0,
		"player_pos": Vector2(330.0, 680.0), "player_paddle_size": Vector2(100.0, 40.0)}


func _deps(audio: Object) -> Dictionary:
	return {"audio": audio, "status_effect_state": Status.new(), "movement_state": Movement.new()}


func _contract() -> void:
	_expect(is_equal_approx(Bomb.WINDUP_FRAMES, float(PlayerGrenade.GRENADE_THROW_WINDUP_MSEC) * 0.06), "wind-up length equals the player's Pokhwatan wind-up (%.0f frames)" % Bomb.WINDUP_FRAMES)
	_expect(Bomb.WINDUP_FRAMES == 36.0 and Bomb.WINDUP_CANCEL_RETRY_FRAMES == 120.0, "600ms wind-up, 2s retry after a cancel")


func _prepare_throw_cancel() -> void:
	var audio := AudioProbe.new()
	var deps := _deps(audio)
	var bomb := Bomb.new()
	var context := _context()
	bomb.cooldown_remaining_frames = 0.0
	# 준비 시작: 던지지 않고 throw_before 큐, 손 위치는 보스 오른손.
	bomb.update(1.0, context, deps, false)
	_expect(bomb.is_winding_up() and bomb.bombs.is_empty() and audio.log == ["throw_before"], "ready frame starts the wind-up with the throw_before cue only (%s)" % [audio.log])
	_expect(bomb.windup_hand_position == Vector2(330.0 + 50.0, 25.0 + 20.0) + Bomb.RELEASE_HAND_OFFSET, "the release point is the drawn cocked fist (%s)" % bomb.windup_hand_position)
	_expect(bomb.cooldown_remaining_frames == 0.0, "cooldown is not consumed until the throw")
	# 준비를 시작한 프레임도 준비 시간에 든다(36 프레임 = 시작 프레임 + 35). 손은 보스를 따라간다.
	_expect(bomb.windup_remaining_frames == 35.0, "the ready frame counts as the first wind-up frame")
	context["boss_pos"] = Vector2(400.0, 25.0)
	bomb.update(34.0, context, deps, false)
	_expect(bomb.is_winding_up() and bomb.bombs.is_empty() and is_equal_approx(bomb.get_windup_progress(), 35.0 / 36.0) and is_equal_approx(bomb.windup_hand_position.x, 450.0 + Bomb.RELEASE_HAND_OFFSET.x), "wind-up holds through frame 35 and follows the boss")
	# 던지는 순간의 플레이어 위치가 표적.
	context["player_pos"] = Vector2(600.0, 680.0)
	bomb.update(1.0, context, deps, false)
	_expect(not bomb.is_winding_up() and bomb.bombs.size() == 1 and audio.log == ["throw_before", "throw"], "frame 36 throws with the throw cue (%s)" % [audio.log])
	_expect(bomb.bombs[0]["target_position"] == Vector2(650.0, 700.0) and bomb.bombs[0]["start_position"] == Vector2(450.0, 45.0) + Bomb.RELEASE_HAND_OFFSET, "target is the player centre at release, start is the current hand")
	_expect(bomb.cooldown_remaining_frames == Bomb.COOLDOWN_FRAMES and bomb.throw_remaining_frames == 24.0, "cooldown and throw animation start at release")
	# 취소: 준비 중 보스 경직.
	var stunned := Bomb.new()
	var stun_audio := AudioProbe.new()
	var stun_deps := _deps(stun_audio)
	stunned.cooldown_remaining_frames = 0.0
	var stun_context := _context()
	stunned.update(1.0, stun_context, stun_deps, false)
	stunned.update(10.0, stun_context, stun_deps, false)
	stun_context["active_item_boss_stun_active"] = true
	stunned.update(1.0, stun_context, stun_deps, false)
	_expect(not stunned.is_winding_up() and stunned.bombs.is_empty() and stunned.cooldown_remaining_frames == Bomb.WINDUP_CANCEL_RETRY_FRAMES and stun_audio.log == ["throw_before"], "boss stun during the wind-up cancels it and waits 2s (%s)" % [stun_audio.log])
	# 취소: 곤봉이 끼어들면.
	var club := Bomb.new()
	club.cooldown_remaining_frames = 0.0
	club.update(1.0, _context(), _deps(AudioProbe.new()), false)
	club.update(1.0, _context(), _deps(AudioProbe.new()), true)
	_expect(not club.is_winding_up() and club.bombs.is_empty() and club.cooldown_remaining_frames == Bomb.WINDUP_CANCEL_RETRY_FRAMES, "club busy during the wind-up cancels it")
	# 정지: 쿨다운 정지(시계류) 동안 준비는 멈춘다.
	var paused := Bomb.new()
	var paused_context := _context()
	paused.cooldown_remaining_frames = 0.0
	paused.update(1.0, paused_context, _deps(AudioProbe.new()), false)
	paused_context["active_item_boss_skill_cooldown_paused"] = true
	paused.update(100.0, paused_context, _deps(AudioProbe.new()), false)
	_expect(paused.is_winding_up() and paused.windup_remaining_frames == 35.0 and paused.bombs.is_empty(), "cooldown pause freezes the wind-up instead of cancelling")
	# 코덱스 리뷰 P2: 정지 중에도 손의 폭탄은 움직이는 보스를 따라간다.
	paused_context["boss_pos"] = Vector2(480.0, 25.0)
	paused.update(20.0, paused_context, _deps(AudioProbe.new()), false)
	_expect(paused.is_winding_up() and paused.windup_remaining_frames == 35.0 and paused.windup_hand_position == Vector2(480.0 + 50.0, 45.0) + Bomb.RELEASE_HAND_OFFSET, "paused wind-up still follows the boss hand (%s)" % paused.windup_hand_position)
	paused_context.erase("active_item_boss_skill_cooldown_paused")
	paused.update(35.0, paused_context, _deps(AudioProbe.new()), false)
	_expect(paused.bombs.size() == 1 and paused.bombs[0]["start_position"] == Vector2(530.0, 45.0) + Bomb.RELEASE_HAND_OFFSET, "the frozen wind-up resumes and throws from the followed hand")
	# 정리: 서브 대기·라운드·스테이지 이탈이 준비를 지운다.
	for boundary in ["serve", "stage", "reset"]:
		var cleanup := Bomb.new()
		cleanup.cooldown_remaining_frames = 0.0
		cleanup.update(1.0, _context(), _deps(AudioProbe.new()), false)
		var boundary_context := _context()
		if boundary == "serve": boundary_context["ball_active"] = false
		elif boundary == "stage": boundary_context["current_stage"] = 2
		if boundary == "reset": cleanup.reset_round()
		else: cleanup.update(1.0, boundary_context, _deps(AudioProbe.new()), false)
		_expect(not cleanup.is_winding_up() and cleanup.bombs.is_empty(), "cleanup clears the wind-up at " + boundary)
	# 큰 스텝: 쿨다운이 스텝 도중 0 이 되면 남은 스텝만큼 준비가 진행되고, 다 지나면 그 스텝에 던진다.
	var big := Bomb.new()
	big.cooldown_remaining_frames = 10.0
	big.update(10.0 + 36.0, _context(), _deps(AudioProbe.new()), false)
	_expect(big.bombs.size() == 1 and not big.is_winding_up(), "a catch-up step that covers the whole wind-up throws in that step")
	var partial := Bomb.new()
	partial.cooldown_remaining_frames = 10.0
	partial.update(10.0 + 6.0, _context(), _deps(AudioProbe.new()), false)
	_expect(partial.is_winding_up() and partial.windup_remaining_frames == 30.0, "leftover step advances the wind-up (30 frames left)")


func _pose_and_hud() -> void:
	var combat := Combat.new()
	var context := _context()
	context["stage1_boss_variant"] = "podo"
	var deps := _deps(AudioProbe.new())
	combat.bomb_state.cooldown_remaining_frames = 0.0
	combat.update(1.0, context, deps)
	var draw: Dictionary = combat.get_draw_context()
	_expect(bool(draw.get("boss_hit_active", false)) and int(draw.get("boss_hit_frame", -1)) == 0 and not bool(draw.get("boss_dash_active", true)), "wind-up holds the raised pose (hit frame 0)")
	_expect(bool(draw["sanjeok_bomb_windup"]["active"]) and draw["sanjeok_bombs"].is_empty(), "draw context publishes the held bomb without a target ring")
	var hud: Dictionary = combat.get_hud_context()
	_expect(str(hud["sanjeok_boss_skill_hud_skills"][1]["status"]) == "casting", "bomb card reads casting while winding up")
	_expect(combat._blocked(context), "the club is blocked during the wind-up")
	combat.update(36.0, context, deps)
	draw = combat.get_draw_context()
	_expect(int(draw.get("boss_hit_frame", -1)) == 1 and not bool(draw["sanjeok_bomb_windup"]["active"]), "the throw starts at hit frame 1 after the wind-up")
	combat.update(23.0, context, deps)
	_expect(int(combat.get_draw_context().get("boss_hit_frame", -1)) == 3, "the throw animation ends on hit frame 3")


func _host_held_bomb() -> void:
	var canvas := Node2D.new()
	root.add_child(canvas)
	var renderer := Renderer.new()
	renderer.prewarm_assets()
	renderer.prewarm_runtime_nodes(canvas)
	var host: Object = renderer.host
	var draw_context := {"boss_sprite_identity": "sanjeok", "game_offset": Vector2(150, 30), "game_size": Vector2(760, 750),
		"sanjeok_bombs": [], "sanjeok_bomb_explosions": [], "sanjeok_bomb_windup": {"active": true, "progress": 0.5, "position": Vector2(354.0, 55.0)}}
	renderer.draw(canvas, draw_context, Vector2.ZERO)
	_expect(host != null and host.visible and bool(host.layer.windup.get("active", false)), "the FX host shows while only the wind-up is active")
	draw_context["sanjeok_bomb_windup"] = {"active": false}
	renderer.draw(canvas, draw_context, Vector2.ZERO)
	_expect(not host.visible and host.layer.windup.is_empty(), "the host retires once the wind-up ends with nothing in flight")
	renderer.clear_transient_canvas_items()
	canvas.free()
