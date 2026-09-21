extends SceneTree

const Field := preload("res://scripts/stages/stage2/stage2_playfield_geometry.gd")
const Background := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Cheongringwi := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd")
const Mole := preload("res://scripts/stages/stage2/stage2_molewang_boss_state.gd")
const Arachne := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")
const WebHost := preload("res://scripts/stages/stage2/stage2_arachne_web_fx_host.gd")
const Monkey := preload("res://scripts/stages/stage2/stage2_monkey_banana_event.gd")
const Hud := preload("res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
# 2026-09-22 땅굴파기 바위 선행 착지(FLIGHT 0.40+px*0.0005 → 0.20+px*0.0002)로 760 페이로드의
# fall_timer/fall_total 이 바뀌어 재고정. 직전 핀 6df0e71a... 는 옛 상수 인플레이스 복원으로 재현 확인.
const MOBILE_SHA256 := "7a56eda7b56f3554b43a4b13df8482d8956cc5c900ff04c99c6d0b7d0fc2fe7d"
var failures: Array[String] = []

func _init() -> void:
	call_deferred("run")

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	var background := Background.new()
	for width: float in [1334.0, 760.0, 1334.0]:
		var context := _context(width)
		var skill := Cheongringwi.new()
		background.reset()
		skill.quake_cooldown = 0.0
		skill.update(1.0 / 60.0, context, {"stage_background": background})
		_check(background.rock_lifecycle_coordinator.field_width == width, "first skill tick publishes width")
		_check(not background.rocks.is_empty(), "production quake schedule spawns rocks")
		var layout: Dictionary = Layout.new().build_game_layout(Vector2(1920.0, 1080.0), width, 750.0)
		var hud_context: Dictionary = skill.get_hud_context(background, context)
		hud_context.merge({"view_size": Vector2(1920.0, 1080.0), "game_offset": layout.game_offset, "game_size": layout.game_size}, true)
		var cards: Dictionary = Hud.new().build_card_layout(hud_context)
		_check(cards.get("rects", []).size() == 3, "all cards survive zero-width letterbox")
		if width > 760.0:
			_check(Rect2(layout.game_offset, layout.game_size).encloses(cards.stack_rect), "wide cards are inside field")
		else:
			_check(cards.stack_rect.end.x < layout.game_offset.x, "mobile cards retain original letterbox placement")
		for rock: Dictionary in background.rocks:
			_check(rock.target_pos.x >= Field.x(50.0, context) - 1.0 and rock.target_pos.x <= Field.x(550.0, context), "quake width fractions")
		background.reset()
		background.update(0.0, context)
		background.rock_lifecycle_coordinator.spawn_crisis_rock_wall(8)
		var max_x := 0.0
		for rock: Dictionary in background.rocks:
			max_x = maxf(max_x, rock.target_pos.x)
			_check(rock.target_pos.y >= Field.boss_y(context) - 13.0 and rock.target_pos.y <= Field.boss_y(context) + 21.0, "crisis wall follows live boss row")
		if width > 760.0:
			_check(max_x > 760.0, "crisis wall occupies right extension")
		background.reset()
		var mole := Mole.new()
		mole._activate_tunnel(context, {"stage_background": background})
		_check(mole.tunnel_home_pos.y == Field.boss_y(context), "tunnel returns to owner row without boss_y duplicate")
		_check(mole.tunnel_emerge_pos.x > width * 0.75, "tunnel reaches right-side player with width-only bounds")
		_check(background.rocks.size() >= 4, "first tunnel tick spawns defensive rocks")
		mole.friend_moles_active = true
		mole._update_friend_moles(1.5, context, {})
		_check(mole.friend_moles.size() == 1 and mole.FRIEND_MOLE_RADIUS == 18.0, "friend mole count and radius unchanged")
		var arachne := Arachne.new()
		arachne._activate_web_trap(context, {})
		_check(arachne.web_trap_projectile.target.y >= Field.player_y(context) - 5.0 and arachne.web_trap_projectile.target.y <= Field.player_y(context) + 20.0, "web target follows player row")
		arachne._build_rage_targets(context)
		var zones: Dictionary = {}
		for target: float in arachne.rage_targets:
			zones[int(target / (width / 3.0))] = true
		_check(zones.size() == 3 and zones.has(2), "rage covers all three wide zones")
		_check(arachne.WEB_TRAP_RADIUS == 50.0, "web radius unchanged")
		arachne.web_rescue_cooldown = 0.0
		context.ball_pos = Vector2(width * 0.8, Field.boss_y(context) - 1.0)
		_check(arachne._can_activate_web_rescue(context), "rescue triggers at current boss row")
		context.ball_pos.y = Field.boss_y(context) + 1.0
		_check(not arachne._can_activate_web_rescue(context), "rescue rejects outside row")
		var monkey := Monkey.new()
		context.game_size = Vector2(width, 750.0) * 1.2
		monkey.sync_layout(context)
		_check(is_equal_approx(monkey.render_scale, 1.2), "banana viewport conversion uses live width")
		monkey._trigger_player_slip(Rect2(context.player_pos, Vector2(155.0, 50.0)), 1)
		var slip: Dictionary = monkey._build_player_slip_result(1.0 / 60.0, context, {})
		_check(slip.player_pos.x >= context.player_pos.x, "right extension slip does not teleport to legacy wall")
		var host := WebHost.new()
		root.add_child(host)
		host.prewarm_node_pipeline()
		host.sync_state({"width": width, "height": 750.0, "render_scale": 1.2, "game_offset": Vector2(13.0, 17.0)}, [{"pos": Vector2(width - 10.0, 688.0), "radius": 50.0}])
		var clip: Dictionary = host.get_debug_status()
		_check(clip.active_count == 1, "real web texture is resident")
		_check((clip.fragment_clip_max_px - clip.fragment_clip_min_px).is_equal_approx(Vector2(width, 750.0) * 1.2), "FX clip spans policy width")
		host.tear_down()
		_check(host.get_debug_status().active_count == 0, "web cleanup")
		host.queue_free()
		await process_frame
	var mobile := mobile_snapshot("res://scripts/stages/stage2/")
	var digest := JSON.stringify(mobile).sha256_text()
	print("PW9_STAGE2_MOBILE sha256=", digest)
	if OS.has_environment("PW9_STAGE2_COMPARE_BASELINE"):
		var baseline := mobile_snapshot("res://.godot/pw9_stage2/baseline/")
		var baseline_digest := JSON.stringify(baseline).sha256_text()
		print("PW9_STAGE2_BASELINE sha256=", baseline_digest)
		_check(digest == baseline_digest, "760 baseline payload and RNG equality")
	else:
		_check(digest == MOBILE_SHA256, "760 baseline payload and RNG seal")
	background = null
	for failure: String in failures:
		push_error(failure)
	if failures.is_empty():
		print("stage2_wide_geometry_smoke: ok")
	quit(0 if failures.is_empty() else 1)

func _context(width: float) -> Dictionary:
	return {"current_stage": 2, "width": width, "height": 750.0,
		"boss_pos": Vector2(width * 0.5 - 50.0, Field.Policy.get_boss_lane_y(width)),
		"player_pos": Vector2(width * 0.85 - 77.5, Field.Policy.get_player_lane_y(width)),
		"player_paddle_size": Vector2(155.0, 50.0), "ball_active": true,
		"ball_pos": Vector2(width * 0.75, 500.0), "ball_vel": Vector2(0.0, -9.0),
		"waiting_for_serve": false, "player_score": 0, "boss_score": 0}

func mobile_snapshot(prefix: String) -> Dictionary:
	var context := _context(760.0)
	var arachne: Object = load(prefix + "stage2_arachne_boss_state.gd").new()
	var webs: Array = []
	for index in range(8):
		arachne._activate_web_trap(context, {})
		webs.append(arachne.web_trap_projectile.duplicate(true))
	arachne._build_rage_targets()
	for index in range(3):
		arachne._spawn_rage_projectile(context, index, {})
	var mole: Object = load(prefix + "stage2_molewang_boss_state.gd").new()
	mole.friend_moles_active = true
	var moles: Array = []
	for index in range(8):
		mole._update_friend_moles(1.5, context, {})
		moles.append(mole.friend_moles.duplicate(true))
	var random := RandomNumberGenerator.new()
	random.seed = 20260916
	var quake: Object = load(prefix + "stage2_quake_rock_spawn_factory.gd").new()
	var payload: Object = load(prefix + "stage2_quake_rock_payload_factory.gd").new()
	var batch: Dictionary = quake.build_spawn_batch([], 8, 8, 1, random, null, payload, 0.5, -1.0)
	var wall: Object = load(prefix + "stage2_crisis_rock_wall_payload_factory.gd").new()
	var rocks: Array = []
	for index in range(8):
		rocks.append(wall.build_crisis_rock(index, index, 8, random, null, 12.0, 29.0, 46.0, 185.0, 0.5, 0.07, 0.42, -1.0, rocks))
	var tunnel: Object = load(prefix + "stage2_tunnel_burst_rock_payload_factory.gd").new()
	var tunnel_rocks: Array = []
	for index in range(5):
		tunnel_rocks.append(tunnel.build_tunnel_burst_rock(index, index, Vector2(380.0, 65.0), random, null, 12.0, 46.0, 0.5, 0.05, 5.0, tunnel_rocks))
	return {"webs": webs, "rage_targets": arachne.rage_targets, "rage_projectiles": arachne.rage_projectiles,
		"arachne_rng": str(arachne.rng.state), "moles": moles, "mole_rng": str(mole.rng.state),
		"quake": batch, "wall": rocks, "tunnel": tunnel_rocks, "rock_rng": str(random.state)}

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)
