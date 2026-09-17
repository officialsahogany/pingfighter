extends RefCounted

const Bomb := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const OUTPUT := "res://.godot/codex_captures/tower_scripted_event"
const SIZE := Vector2i(1440, 900)
# 실 전투는 전폭(1334) 필드다. 픽셀 판정 영역은 760 고정이 아니라 현재 playfield_width 로 사상한다(피드백28 B7 정정).
static var _field_width := float(WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)


static func run(qa: SceneTree, main: Node2D, registry: Object) -> void:
	qa.call("_encounter_freeze", main)
	_field_width = WidthPolicy.get_width(main)
	qa.root.size = SIZE
	DisplayServer.window_set_size(SIZE)
	# This probe changes resolution between scenarios, not during a live cast.
	registry.get_instance("tower_sanjeok_skill_hud_renderer").reset()
	var state: Object = registry.get_cached_instance("tower_sanjeok_combat_state")
	var status: Object = registry.get_cached_instance("status_effect_state")
	if state == null or status == null:
		qa.call("_fail", "bomb/status owners not prewarmed")
		return
	state.reset()
	status.reset()
	var bomb: Object = state.bomb_state
	var fx_host: Object = registry.get_instance("stage1_actor_renderer").sanjeok_bomb_renderer.host
	if fx_host == null or not fx_host.is_inside_tree() or not (fx_host.clip.size == Vector2(760, 750) or fx_host.clip.size == Vector2(_field_width, 750)):
		qa.call("_fail", "bomb clipping host was not attached during production prewarm")
		return
	if bomb.cooldown_remaining_frames != 1200.0:
		qa.call("_fail", "new encounter must start bomb cooldown at twenty seconds")
	var callbacks: Dictionary = registry.get_instance("battle_scene_update_driver").get("_callbacks").build_frame_callbacks(main, registry)
	main.set("ball_active", true)
	main.set("ball_pos", Vector2(600, 330))
	main.set("ball_vel", Vector2(0, 12))
	# The pose fixture puts Viper above her floor and the preceding club probe
	# can leave recoil. Settle through real movement before measuring stun.
	registry.get_instance("player_movement_state").reset()
	registry.get_instance("viper_jetpack_state").reset()
	main.set("player_speed", 0.0)
	callbacks["update_player_control"].call(1.0 / 60.0)
	bomb.cooldown_remaining_frames = 1.0
	callbacks["update_effects"].call(1.0 / 60.0)
	# 피드백28 B7: 준비동작(36f) — 실제 전투 화면에서 보스 손의 폭탄과 들어 올린 자세를 잡고, 준비가 끝나야 던진다.
	if not bomb.is_winding_up() or not bomb.bombs.is_empty():
		qa.call("_fail", "production effects did not start the bomb wind-up")
		return
	for windup_frame in range(int(Bomb.WINDUP_FRAMES * 0.5)):
		callbacks["update_effects"].call(1.0 / 60.0)
	var windup_draw: Dictionary = state.get_draw_context()
	if not bool(windup_draw.get("boss_hit_active", false)) or int(windup_draw.get("boss_hit_frame", -1)) != 0:
		qa.call("_fail", "wind-up must hold the raised boss pose (hit frame 0)")
	main.queue_redraw()
	await qa.process_frame
	var with_windup: Image = await qa.call("_encounter_capture", main, "sanjeok_bomb_windup.png", SIZE)
	if not fx_host.visible or not bool(fx_host.layer.windup.get("active", false)):
		qa.call("_fail", "wind-up must show the held bomb through the prewarmed host")
	# 역검사: 준비 상태를 잠시 지우면 손의 폭탄 픽셀이 사라져야 한다.
	var saved_windup: float = bomb.windup_remaining_frames
	bomb.windup_remaining_frames = 0.0
	var without_windup: Image = await qa.call("_encounter_capture", main, "sanjeok_bomb_windup_reverse.png", SIZE)
	bomb.windup_remaining_frames = saved_windup
	var windup_pixels := int(qa.call("_count_changed_pixels", with_windup, without_windup, _region(bomb.windup_hand_position, 34.0), 0.06))
	if windup_pixels < 100: qa.call("_fail", "wind-up held bomb pixels absent at the boss hand: %d" % windup_pixels)
	var windup_ticks := 0
	while bomb.bombs.is_empty() and windup_ticks < int(Bomb.WINDUP_FRAMES) + 2:
		callbacks["update_effects"].call(1.0 / 60.0)
		windup_ticks += 1
	if bomb.bombs.size() != 1:
		qa.call("_fail", "production effects did not throw bomb after the wind-up")
		return
	print("sanjeok_bomb_visual: windup=1 windup_frames=%d host_held_bomb=1 windup_pixels=%d throw_after_ticks=%d" % [int(Bomb.WINDUP_FRAMES), windup_pixels, windup_ticks])
	var start: Vector2 = bomb.bombs[0]["position"]
	var target: Vector2 = bomb.bombs[0]["target_position"]
	await qa.call("_encounter_capture", main, "sanjeok_bomb_throw.png", SIZE)
	var trace: Array[Dictionary] = []
	var projectile_pixels := 0
	var explosion_pixels := 0
	var clip_pixels := 0
	var clip_reverse_pixels := 0
	var player_at_blast := Vector2.ZERO
	var knockback_distance := 0.0
	var player_movement: Object = registry.get_instance("player_movement_state")
	for frame in range(1, 253):
		if frame > 180: callbacks["update_player_control"].call(1.0 / 60.0)
		callbacks["update_effects"].call(1.0 / 60.0)
		trace.append({"frame": frame, "age": bomb.age_frames, "position": str(bomb.bombs[0]["position"]) if not bomb.bombs.is_empty() else "",
			"explosions": bomb.explosion_zones.size(), "stun_frames": status.get_status("player", "stun").get("remaining_frames", 0.0),
			"player_pos": str(main.get("player_pos")), "knockback_velocity": player_movement.knockback_vel})
		if frame == 30:
			var midpoint: Vector2 = bomb.bombs[0]["position"]
			if not midpoint.is_equal_approx(start.lerp(target, 0.5) + Vector2(0, -120)):
				qa.call("_fail", "production bomb arc midpoint mismatch")
			var with_bomb: Image = await qa.call("_encounter_capture", main, "sanjeok_bomb_airborne.png", SIZE)
			var saved: Array = bomb.bombs
			bomb.bombs = []
			var without_bomb: Image = await qa.call("_encounter_capture", main, "sanjeok_bomb_airborne_reverse.png", SIZE)
			bomb.bombs = saved
			projectile_pixels = int(qa.call("_count_changed_pixels", with_bomb, without_bomb, _region(midpoint, 40.0), 0.06))
			if projectile_pixels < 100: qa.call("_fail", "production projectile pixels absent: %d" % projectile_pixels)
		if frame == 60:
			if bomb.bombs[0]["position"] != target: qa.call("_fail", "bomb did not land")
			await qa.call("_encounter_capture", main, "sanjeok_bomb_landed.png", SIZE)
		if frame == 179 and (status.is_player_stun_active() or not bomb.explosion_zones.is_empty()):
			qa.call("_fail", "bomb exploded early")
		if frame == 180:
			if not bomb.bombs.is_empty() or bomb.explosion_zones.size() != 1 or not is_equal_approx(status.get_status("player", "stun").get("remaining_frames", 0.0), 72.0):
				qa.call("_fail", "production three-second detonation / 1.2-second stun missing")
			var player_pos: Vector2 = main.get("player_pos")
			player_at_blast = player_pos
			var initial_knockback: float = player_movement.knockback_vel
			if not is_equal_approx(absf(initial_knockback), 22.0): qa.call("_fail", "production explosion did not apply fire-event knockback")
			main.set("player_speed", 12.0)
			callbacks["update_player_control"].call(1.0 / 60.0)
			print("sanjeok_bomb_visual: player_before=%s player_after=%s speed=%s" % [player_pos, main.get("player_pos"), main.get("player_speed")])
			var after_push: Vector2 = main.get("player_pos")
			if main.get("player_speed") != 0.0 or not is_equal_approx(after_push.x - player_pos.x, initial_knockback) or after_push.y != player_pos.y:
				qa.call("_fail", "actual controller must lock voluntary movement but apply bomb knockback")
		if frame == 182:
			var with_explosion: Image = await qa.call("_encounter_capture", main, "sanjeok_bomb_explosion.png", SIZE)
			var saved: Array = bomb.explosion_zones
			bomb.explosion_zones = []
			var without_explosion: Image = await qa.call("_encounter_capture", main, "sanjeok_bomb_explosion_reverse.png", SIZE)
			bomb.explosion_zones = saved
			explosion_pixels = int(qa.call("_count_changed_pixels", with_explosion, without_explosion, _region(target, 150.0), 0.06))
			if explosion_pixels < 1000: qa.call("_fail", "production explosion pixels absent: %d" % explosion_pixels)
			var layout := Layout.new().build_game_layout(Vector2(SIZE), _field_width, 750)
			var outside := Rect2(Vector2(layout["game_offset"]) + Vector2(220.0 * _field_width / 760.0, float(layout["game_size"].y) + 4.0), Vector2(350, 24))
			clip_pixels = int(qa.call("_count_changed_pixels", with_explosion, without_explosion, outside, 0.06))
			var saved_material: Material = fx_host.layer.material
			fx_host.clip.clip_contents = false
			fx_host.layer.material = null
			var unclipped: Image = await qa.call("_encounter_capture", main, "sanjeok_bomb_clip_reverse.png", SIZE)
			fx_host.clip.clip_contents = true
			fx_host.layer.material = saved_material
			clip_reverse_pixels = int(qa.call("_count_changed_pixels", unclipped, without_explosion, outside, 0.06))
			if clip_pixels > 30 or clip_reverse_pixels < 300:
				qa.call("_fail", "playfield clipping counterproof: outside=%d unclipped=%d" % [clip_pixels, clip_reverse_pixels])
		if frame == 210:
			await qa.call("_encounter_capture", main, "sanjeok_bomb_stun.png", SIZE)
		if frame == 216:
			var settled_pos: Vector2 = main.get("player_pos")
			knockback_distance = absf(settled_pos.x - player_at_blast.x)
			if knockback_distance < 100.0 or knockback_distance > 180.0 or player_movement.knockback_timer > 0.0 or not status.is_player_stun_active():
				qa.call("_fail", "knockback must settle while 1.2-second stun remains")
			await qa.call("_encounter_capture", main, "sanjeok_bomb_knockback_settled.png", SIZE)
		if frame == 251 and not status.is_player_stun_active(): qa.call("_fail", "bomb stun expired early")
		if frame == 252 and status.is_player_stun_active(): qa.call("_fail", "bomb stun exceeded 1.2 seconds")
		main.queue_redraw()
		await qa.process_frame
	var entries: Array = state.get_hud_context()["sanjeok_boss_skill_hud_skills"]
	if entries.size() != 2 or entries[1]["id"] != Bomb.SKILL_ID: qa.call("_fail", "two dedicated HUD skills missing")
	main.set("ball_active", false)
	callbacks["update_effects"].call(1.0 / 60.0)
	if not bomb.bombs.is_empty() or not bomb.explosion_zones.is_empty(): qa.call("_fail", "serve cleanup left bomb visuals")
	await qa.call("_encounter_capture", main, "sanjeok_bomb_cleanup.png", SIZE)
	if fx_host.visible or not fx_host.layer.bombs.is_empty() or not fx_host.layer.explosions.is_empty(): qa.call("_fail", "serve cleanup left detached bomb host visible")
	var file := FileAccess.open(OUTPUT.path_join("sanjeok_bomb_trace.json"), FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"projectile_pixels": projectile_pixels, "explosion_pixels": explosion_pixels, "clip_pixels": clip_pixels, "clip_reverse_pixels": clip_reverse_pixels, "knockback_distance": knockback_distance, "radius": Bomb.EXPLOSION_RADIUS, "frames": trace}, "  "))
		file.close()
	if qa.get("_failures").is_empty():
		print("sanjeok_bomb_visual: ok size=1440x900 production_effects=1 parabola=1 fuse=3 radius=133 stun=1.2 hud=2 pixels=1 cleanup=1")
		print("sanjeok_bomb_visual: projectile_pixels=%d explosion_pixels=%d" % [projectile_pixels, explosion_pixels])
		print("sanjeok_bomb_visual: clip=playfield prewarmed_host=1 outside_pixels=%d reverse_pixels=%d" % [clip_pixels, clip_reverse_pixels])
		print("sanjeok_bomb_visual: knockback=fire_event input_locked=1 settled_during_stun=1 distance=%f" % knockback_distance)


static func _region(center: Vector2, radius: float) -> Rect2:
	var layout := Layout.new().build_game_layout(Vector2(SIZE), _field_width, 750)
	var scale: Vector2 = Vector2(layout["game_size"]) / Vector2(_field_width, 750)
	return Rect2(Vector2(layout["game_offset"]) + (center - Vector2.ONE * radius) * scale, Vector2.ONE * radius * 2.0 * scale).intersection(Rect2(Vector2.ZERO, Vector2(SIZE)))
