extends SceneTree

const ClubSmoke := preload("res://tests/tower_sanjeok_club_strike_smoke.gd")
const Bomb := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const EffectsDeps := preload("res://scripts/core/battle_update_effects_deps_builder.gd")
const Player := preload("res://scripts/characters/smasher_player_controller.gd")
const Movement := preload("res://scripts/characters/player_movement_state.gd")
const Hud := preload("res://scripts/tower_ascent/tower_sanjeok_skill_hud_renderer.gd")

var failures: Array[String] = []
var assertions := 0

class AudioProbe:
	extends RefCounted
	var throws := 0
	var throw_befores := 0
	var explosions := 0
	func update(_delta: float) -> void: pass
	func play_throw() -> void: throws += 1
	func play_throw_before() -> void: throw_befores += 1
	func play_sanjeok_bomb_explosion() -> void: explosions += 1

class Cleanse:
	extends RefCounted
	func is_immune() -> bool: return true

class ParryProbe:
	extends RefCounted
	var calls := 0
	func try_parry_perk_fusion_boss_skill(_id: String, _label: String, _position: Vector2) -> Dictionary:
		calls += 1
		return {"parried": true}

class Armor:
	extends RefCounted
	var calls := 0
	func try_consume_celestial_armor_immunity(_source: String, effect: String, deps: Dictionary) -> bool:
		calls += 1
		deps["context"]["special_gauge"] = 40.0
		return effect == "stun"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var registry := ClubSmoke.Registry.new()
	var status := Status.new()
	var motion := Movement.new()
	var audio := AudioProbe.new()
	registry.instances["status_effect_state"] = status
	registry.instances["player_movement_state"] = motion
	registry.instances["game_audio"] = audio
	registry.flow.encounter_id = "sanjeok"
	var builder := EffectsDeps.new()
	var deps := builder.build_deps(registry, 1, "smasher", "podo")
	if OS.get_environment("SANJEOK_BOMB_KNOCKBACK_REVERSE") == "1": deps.erase("movement_state")
	var effects := Effects.new()
	var state := registry.sanjeok
	var bomb := state.bomb_state
	var context := {"current_stage": 1, "stage1_boss_variant": "podo", "ball_active": true,
		"ball_pos": Vector2(380, 300), "ball_vel": Vector2(0, 20), "boss_pos": Vector2(330, 25),
		"player_pos": Vector2(330, 680), "player_paddle_size": Vector2(100, 40), "special_gauge": 100.0}
	if OS.get_environment("SANJEOK_BOMB_REVERSE") == "1": deps.erase("tower_sanjeok_combat_state")
	effects.update(19.0, context, deps)
	_expect(bomb.bombs.is_empty(), "no throw before twenty seconds")
	effects.update(1.0, context, deps)
	# 피드백28 B7: 준비동작(0.6초, 플레이어 폭화탄 예비동작과 같은 길이·같은 소리)이 먼저다.
	_expect(bomb.bombs.is_empty() and bomb.is_winding_up() and audio.throw_befores == 1 and audio.throws == 0, "twenty seconds starts the wind-up with the throw_before cue")
	effects.update(Bomb.WINDUP_FRAMES / 60.0, context, deps)
	_expect(bomb.bombs.size() == 1 and audio.throws == 1 and not bomb.is_winding_up(), "production effects route throws when the wind-up ends")
	if bomb.bombs.is_empty():
		_finish()
		return
	_expect(bomb.cooldown_remaining_frames == 1200.0 and bomb.age_frames == 0.0, "cooldown and fuse start at release")
	var start: Vector2 = bomb.bombs[0]["position"]
	var target: Vector2 = bomb.bombs[0]["target_position"]
	effects.update(0.5, context, deps)
	_expect(bomb.bombs[0]["position"].is_equal_approx(start.lerp(target, 0.5) + Vector2(0, -120)), "true parabolic midpoint above straight path")
	context["player_pos"] = Vector2(500, 680)
	effects.update(0.5, context, deps)
	_expect(bomb.bombs[0]["position"] == target, "lands after one second at fixed original target")
	context["player_pos"] = Vector2(330, 680)
	effects.update(119.0 / 60.0, context, deps)
	_expect(bomb.explosion_zones.is_empty() and not status.is_player_stun_active(), "no early explosion at 179 frames")
	effects.update(1.0 / 60.0, context, deps)
	_expect(bomb.bombs.is_empty() and bomb.explosion_zones.size() == 1 and audio.explosions == 1, "exactly one detonation at three seconds")
	_expect(is_equal_approx(bomb.explosion_zones[0]["radius"], 133.0), "seventy percent of baseline grenade radius")
	_expect(is_equal_approx(status.get_status("player", "stun").get("remaining_frames", 0.0), 72.0), "player receives full 1.2 second stun after status tick")
	_expect(motion.knockback_vel == 22.0 and motion.knockback_timer == 36.0 and is_equal_approx(motion.knockback_decay_per_frame, 0.85), "bomb hit uses the fire-event knockback baseline")
	var player := Player.new()
	var control_deps := {"status_effect_state": status, "movement_state": motion}
	var control_config := {"play_right": 760.0, "paddle_width": 100.0}
	var movement := player.update(1.0 / 60.0, 0, context["player_pos"], 15.0, control_config, control_deps)
	_expect(movement["player_speed"] == 0.0 and is_equal_approx(movement["player_pos"].x, context["player_pos"].x + 22.0), "production controller locks input while applying outward knockback")
	var pushed_pos: Vector2 = movement["player_pos"]
	for frame in range(35):
		movement = player.update(1.0 / 60.0, frame, pushed_pos, 0.0, control_config, control_deps)
		pushed_pos = movement["player_pos"]
	_expect(pushed_pos.x > 460.0 and pushed_pos.x < 490.0 and motion.knockback_timer == 0.0, "knockback decelerates and stops inside the stun window")
	effects.update(71.0 / 60.0, context, deps)
	_expect(status.is_player_stun_active() and audio.explosions == 1, "stun remains until last frame and never reapplies")
	effects.update(1.0 / 60.0, context, deps)
	_expect(not status.is_player_stun_active() and bomb.explosion_zones.is_empty(), "stun and explosion expire")
	movement = player.update(1.0 / 60.0, 0, context["player_pos"], 15.0, {"play_right": 760.0, "paddle_width": 100.0}, {"status_effect_state": status})
	_expect(movement["player_speed"] != 0.0, "player control unlocks after expiry")
	for distance in [133.0, 133.1]:
		state.reset()
		status.reset()
		motion.reset()
		bomb.cooldown_remaining_frames = 0.0
		context["player_pos"] = Vector2(330, 680)
		effects.update(1.0 / 60.0, context, deps)
		effects.update(Bomb.WINDUP_FRAMES / 60.0, context, deps)
		context["player_pos"].x += distance
		effects.update(3.0, context, deps)
		_expect(status.is_player_stun_active() == (distance <= 133.0), "inclusive radius edge vs outside: %s" % distance)
		_expect((motion.knockback_timer > 0.0) == (distance <= 133.0), "knockback uses the same inclusive radius: %s" % distance)
	for hz in [30, 60, 120]:
		state.reset()
		status.reset()
		bomb.cooldown_remaining_frames = 0.0
		context["player_pos"] = Vector2(330, 680)
		effects.update(1.0 / float(hz), context, deps)
		effects.update(Bomb.WINDUP_FRAMES / 60.0, context, deps)
		for frame in range(hz * 3 - 1): effects.update(1.0 / float(hz), context, deps)
		_expect(not bomb.bombs.is_empty() and not status.is_player_stun_active(), "fuse pre-boundary at %d Hz" % hz)
		effects.update(1.0 / float(hz), context, deps)
		_expect(bomb.bombs.is_empty() and status.is_player_stun_active(), "fuse boundary at %d Hz" % hz)
	state.reset()
	status.reset()
	bomb.cooldown_remaining_frames = 0.0
	context["active_item_boss_skill_cooldown_paused"] = true
	effects.update(1.0, context, deps)
	_expect(bomb.bombs.is_empty(), "cooldown pause blocks ready throw")
	context["active_item_boss_skill_cooldown_paused"] = false
	status.apply_status("boss", "stun", 120.0)
	effects.update(1.0, context, deps)
	_expect(bomb.bombs.is_empty(), "shared boss stun blocks throw through production deps")
	status.reset()
	state.charge_remaining_frames = 60.0
	effects.update(1.0, context, deps)
	_expect(bomb.bombs.is_empty(), "club charge and bomb throw cannot overlap")
	state.reset_round()
	effects.update(1.0 / 60.0, context, deps)
	effects.update(Bomb.WINDUP_FRAMES / 60.0, context, deps)
	context["active_item_boss_skill_cooldown_paused"] = true
	effects.update(3.0, context, deps)
	_expect(bomb.bombs.is_empty() and status.is_player_stun_active() and bomb.cooldown_remaining_frames == 1200.0, "thrown fuse continues while boss cooldown paused")
	context["active_item_boss_skill_cooldown_paused"] = false
	for gate in ["smasher_cleanse_state", "mythic_item_runtime"]:
		state.reset()
		status.reset()
		motion.reset()
		bomb.cooldown_remaining_frames = 0.0
		deps[gate] = Cleanse.new() if gate == "smasher_cleanse_state" else Armor.new()
		effects.update(1.0 / 60.0, context, deps)
		effects.update(Bomb.WINDUP_FRAMES / 60.0, context, deps)
		var result := effects.update(3.0, context, deps)
		_expect(not status.is_player_stun_active() and bomb.explosion_zones.size() == 1, "immunity blocks stun but keeps explosion: " + gate)
		_expect(motion.knockback_timer == 0.0, "same immunity also blocks knockback: " + gate)
		if gate == "mythic_item_runtime":
			_expect(deps[gate].calls == 1 and result["special_gauge"] == 40.0, "armor rolls once and effects result preserves gauge cost")
		deps.erase(gate)
	for boundary in ["serve", "stage", "reset"]:
		state.reset()
		bomb.cooldown_remaining_frames = 0.0
		effects.update(1.0 / 60.0, context, deps)
		if boundary == "reset": state.reset()
		else:
			var boundary_context := context.duplicate()
			if boundary == "serve": boundary_context["ball_active"] = false
			else: boundary_context["current_stage"] = 2
			effects.update(1.0 / 60.0, boundary_context, deps)
		_expect(bomb.bombs.is_empty() and bomb.explosion_zones.is_empty() and not bomb.is_winding_up(), "cleanup at " + boundary)
	state.reset()
	bomb.cooldown_remaining_frames = 0.0
	context["short_hitstop_active"] = true
	effects.update(1.0, context, deps)
	_expect(bomb.bombs.is_empty(), "short hitstop does not advance skill")
	context.erase("short_hitstop_active")
	var parry := ParryProbe.new()
	deps["runtime_perk_state"] = parry
	bomb.cooldown_remaining_frames = 0.0
	var throws_before: int = audio.throws
	effects.update(1.0 / 60.0, context, deps)
	effects.update(Bomb.WINDUP_FRAMES / 60.0, context, deps)
	_expect(parry.calls == 1 and bomb.bombs.is_empty() and bomb.cooldown_remaining_frames == 1200.0 and audio.throws == throws_before, "shared skill parry cancels throw and consumes cooldown once")
	deps.erase("runtime_perk_state")
	registry.flow.encounter_id = ""
	var podo_deps := builder.build_deps(registry, 1, "smasher", "podo")
	_expect(not podo_deps.has("tower_sanjeok_combat_state"), "same-stage cache disconnects bomb for Podo")
	var hud := Hud.new()
	hud.prewarm_assets()
	var entries: Array = state.get_hud_context()["sanjeok_boss_skill_hud_skills"]
	_expect(entries.size() == 2 and entries[1]["id"] == Bomb.SKILL_ID and entries[1]["cooldown_total"] == 20.0, "two dedicated Sanjeok cards")
	_expect(hud.call("_get_skillcard_texture", Bomb.SKILL_ID) != null and hud.call("_get_tooltip_info", entries[1])["description"].contains("1.2초"), "bomb card and Korean tooltip prewarmed")
	for entry in entries:
		var card_id := str(entry["id"])
		var texture: Texture2D = hud.call("_get_skillcard_texture", card_id)
		_expect(texture is CompressedTexture2D, "dedicated imported banner instead of sprite crop: " + card_id)
		if texture != null:
			_expect(texture.get_size() == Vector2(2172, 724), "3:1 card art has no square-icon distortion: " + card_id)
			_expect(texture.resource_path == Hud.CARD_TEXTURE_PATHS[card_id] and FileAccess.file_exists(texture.resource_path + ".import"), "dedicated card path and materialized sidecar: " + card_id)
	_expect(hud.call("_get_skillcard_texture", "patrol_guards") == null, "Podo card art remains disconnected")
	var saved_card: Texture2D = hud.get("_bomb_card")
	hud.set("_bomb_card", null)
	_expect(hud.call("_get_skillcard_texture", Bomb.SKILL_ID) == null, "missing cached art uses fallback without draw-time loading")
	hud.set("_bomb_card", saved_card)
	var real_audio := preload("res://scripts/audio/game_audio.gd").new()
	seed(20260914)
	var expected_random := randf()
	seed(20260914)
	real_audio.play_throw()
	real_audio.play_sanjeok_bomb_explosion()
	_expect(randf() == expected_random, "production throw and explosion audio do not advance gameplay RNG")
	var canvas := Node2D.new()
	root.add_child(canvas)
	var renderer := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_renderer.gd").new()
	renderer.prewarm_assets()
	renderer.prewarm_runtime_nodes(canvas)
	var host: Object = renderer.host
	_expect(host != null and host.is_inside_tree() and host.clip.clip_contents and host.clip.size == Vector2(760, 750), "registered playfield clip host created before draw")
	var draw_context := {"boss_sprite_identity": "sanjeok", "game_offset": Vector2(150, 30), "game_size": Vector2(760, 750),
		"sanjeok_bomb_explosions": [{"position": Vector2(380, 725), "radius": 133.0, "duration_frames": 25.0}]}
	renderer.draw(canvas, draw_context, Vector2.ZERO)
	_expect(host.visible and host.layer.explosions.size() == 1, "prewarmed host receives explosion")
	renderer.clear_transient_canvas_items()
	_expect(not host.visible and host.layer.explosions.is_empty(), "stage/cancel cleanup retires detached draw state")
	canvas.free()
	_verify_knockback_edges(bomb, context, deps, status, motion)
	_finish()


func _verify_knockback_edges(bomb: Object, context: Dictionary, deps: Dictionary, status: Object, motion: Object) -> void:
	var center := Vector2(380, 700)
	for side in [-1.0, 1.0]:
		status.reset()
		motion.reset()
		context["player_pos"] = Vector2(330 + side * 70.0, 680)
		bomb._explode(center, context, deps)
		_expect(motion.knockback_vel == side * 22.0, "radial hit pushes away from center: %s" % side)
		motion.set_posture_correction_pct(50.0)
		motion.clear_knockback()
		bomb._explode(center, context, deps)
		_expect(motion.knockback_vel == side * 11.0 and motion.knockback_timer == 18.0, "posture correction reduces knockback strength and duration")
		motion.set_posture_correction_pct(0.0)
		motion.clear_status_effects()
		_expect(motion.knockback_timer == 0.0, "knockback can be cleansed")
	for x in [0.0, 660.0]:
		motion.reset()
		context["player_pos"] = Vector2(x, 680)
		bomb._explode(Vector2(x + 50 + (10.0 if x == 0.0 else -10.0), 700), context, deps)
		var moved: Dictionary = motion.update_horizontal(1.0 / 60.0, context["player_pos"], 0.0, 0.0, 0.0, 760.0, 100.0)
		_expect(moved["player_pos"].x >= 0.0 and moved["player_pos"].x <= 660.0, "shared wall response keeps knocked player in court")
	preload("res://scripts/ball/ball_round_actor_cleanup.gd").new().reset_actor_round_state(deps)
	_expect(motion.knockback_timer == 0.0, "production round cleanup clears knockback")


func _expect(condition: bool, label: String) -> void:
	assertions += 1
	if not condition: failures.append(label)


func _finish() -> void:
	if failures.is_empty(): print("tower_sanjeok_bomb_smoke: ok assertions=%d cooldown=20 fuse=3 radius=133 stun=1.2 production_effects=1 player_control=1 negative_edges=1 knockback=fire_event" % assertions)
	else:
		for failure in failures: push_error(failure)
	quit(0 if failures.is_empty() else 1)
