extends SceneTree

## 벼리 화차 1차(2026-10-06) 생산 경로 씰: 실제 BlacksmithPlayerController → BlacksmithTurretState 로
## 건설 HUD 열기(↓/S·우클릭 30프레임), HUD 입력 라우터(1·ESC·↓·좌우클릭), 청사진 망치질(초당 45, 70px,
## 220 완공), 화차 유도 미사일(300프레임, 보스 기절·넉백), 보스 공 받아내기(실제 공 스텝·처리기),
## 체력 3 파괴, 라운드 리셋 보존, ↓ 선입력 활주 락, 초식 슬롯 계약을 함께 본다.

const BlacksmithTurretState := preload("res://scripts/characters/blacksmith_turret_state.gd")
const BlacksmithTurretRenderer := preload("res://scripts/characters/blacksmith_turret_renderer.gd")
const BlacksmithThorShieldState := preload("res://scripts/characters/blacksmith_thor_shield_state.gd")
const BlacksmithPlayerController := preload("res://scripts/characters/blacksmith_player_controller.gd")
const BlacksmithSkillConfig := preload("res://scripts/characters/blacksmith_skill_config.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const PlayerMovementState := preload("res://scripts/characters/player_movement_state.gd")
const SmasherDashState := preload("res://scripts/characters/smasher_dash_state.gd")
const BuildMenuInputRouter := preload("res://scripts/core/battle_blacksmith_build_menu_input_router.gd")
const BallMotionStepper := preload("res://scripts/ball/ball_motion_stepper.gd")
const BallMotionEventProcessor := preload("res://scripts/ball/ball_motion_event_processor.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const DELTA_60 := 1.0 / 60.0
const DELTA_72 := 1.0 / 72.0
const PLAYER_POS := Vector2(222.5, 700.0)
const PADDLE := Vector2(155.0, 50.0)

var _failures: Array[String] = []


class InputReaderStub:
	var snapshot: Dictionary = {}

	func get_snapshot() -> Dictionary:
		return snapshot

	var suppressed := 0

	func suppress_primary_pointer_until_release() -> void:
		suppressed += 1


class AudioStub:
	var calls: Array[String] = []
	var construction_states: Array[int] = []

	func play_blacksmith_turret_blueprint() -> void:
		calls.append("blueprint")

	func play_blacksmith_turret_fire() -> void:
		calls.append("fire")

	func play_blacksmith_turret_complete() -> void:
		calls.append("complete")

	func play_blacksmith_turret_destroyed() -> void:
		calls.append("destroyed")

	func play_blacksmith_turret_self_hit() -> void:
		calls.append("self_hit")

	func play_paddle_hit(_source_x: float = 380.0) -> void:
		calls.append("paddle_hit")

	func sync_blacksmith_turret_construction(state: int) -> void:
		construction_states.append(state)

	func play_thor_shield_open() -> void:
		calls.append("shield_open")

	func play_thor_shield_close() -> void:
		calls.append("shield_close")

	func play_thor_shield_swing() -> void:
		calls.append("shield_swing")

	func play_thor_shield_block() -> void:
		calls.append("shield_block")

	func count(name: String) -> int:
		return calls.count(name)


class StatusStub:
	var applied: Array[Dictionary] = []

	func apply_status(target: String, status_id: String, duration_frames: float, data: Dictionary = {}, source: String = "") -> Dictionary:
		applied.append({"target": target, "status": status_id, "frames": duration_frames, "data": data.duplicate(true), "source": source})
		return {}


class ImpactStub:
	var particles := 0
	var explosions := 0

	func spawn_hit_particles(_pos: Vector2, _color: Color, _direction: Vector2 = Vector2.ZERO, _intensity: float = 0.0, _impact_speed: float = 0.0) -> void:
		particles += 1

	func create_energy_explosion(_pos: Vector2, _scale: float, _intensity: float) -> void:
		explosions += 1


class IntensityStub:
	var hits: Array[String] = []

	func register_hit(side: String) -> void:
		hits.append(side)


class FakeRegistry:
	var instances: Dictionary = {}

	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)


class CanvasRecorder:
	var meshes: Array[ArrayMesh] = []
	var mesh_textures: Array[Texture2D] = []
	var transforms: Array[Transform2D] = []
	var modulates: Array[Color] = []
	var rects := 0
	var textures := 0
	var regions: Array[Rect2] = []
	var styles := 0
	var strings: Array[String] = []

	func draw_mesh(mesh: Mesh, texture: Texture2D, transform: Transform2D = Transform2D(), modulate: Color = Color.WHITE) -> void:
		meshes.append(mesh as ArrayMesh)
		mesh_textures.append(texture)
		transforms.append(transform)
		modulates.append(modulate)

	func draw_texture_rect_region(_texture: Texture2D, _rect: Rect2, src_rect: Rect2, _modulate: Color = Color.WHITE, _transpose: bool = false, _clip_uv: bool = true) -> void:
		regions.append(src_rect)

	func count_texture(texture: Texture2D) -> int:
		var count := 0
		for drawn: Texture2D in mesh_textures:
			if drawn == texture:
				count += 1
		return count

	func draw_rect(_rect: Rect2, _color: Color, _filled: bool = true, _width: float = -1.0) -> void:
		rects += 1

	func draw_line(_a: Vector2, _b: Vector2, _color: Color, _width: float = -1.0) -> void:
		pass

	func draw_texture_rect(_texture: Texture2D, _rect: Rect2, _tile: bool, _modulate: Color = Color.WHITE) -> void:
		textures += 1

	func draw_style_box(_style: StyleBox, _rect: Rect2) -> void:
		styles += 1

	func draw_circle(_center: Vector2, _radius: float, _color: Color) -> void:
		pass

	func draw_arc(_center: Vector2, _radius: float, _start: float, _end: float, _points: int, _color: Color, _width: float = -1.0) -> void:
		pass

	func draw_string(_font: Font, _pos: Vector2, text: String, _align: int = 0, _width: float = -1.0, _size: int = 16, _color: Color = Color.WHITE) -> void:
		strings.append(text)

	func draw_string_outline(_font: Font, _pos: Vector2, _text: String, _align: int = 0, _width: float = -1.0, _size: int = 16, _outline: int = 1, _color: Color = Color.WHITE) -> void:
		pass


func _init() -> void:
	_verify_skill_slot_contract()
	_verify_hold_opens_build_menu()
	_verify_menu_router_keys_and_clicks()
	_verify_build_drains_gauge_and_completes()
	_verify_build_rate_is_frame_rate_independent()
	_verify_construction_loop_waits_without_live_ball()
	_verify_turret_fires_homing_missile_and_stuns_boss()
	_verify_ball_bounce_through_real_ball_step()
	_verify_turret_destroyed_after_three_ball_hits()
	_verify_round_reset_keeps_turret()
	_verify_down_first_lock_blocks_dash()
	_verify_open_menu_masks_shield_input()
	_verify_renderer_bakes_and_draws_meshes()
	_verify_production_wiring_sources()
	if _failures.is_empty():
		print("blacksmith_turret_build_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _rig() -> Dictionary:
	var reader := InputReaderStub.new()
	var turret: Object = BlacksmithTurretState.new()
	var shield: Object = BlacksmithThorShieldState.new()
	var dash_state: Object = SmasherDashState.new()
	dash_state.reset_full(1)
	var audio := AudioStub.new()
	var status := StatusStub.new()
	var impact := ImpactStub.new()
	return {
		"controller": BlacksmithPlayerController.new(),
		"reader": reader,
		"turret": turret,
		"shield": shield,
		"dash_state": dash_state,
		"audio": audio,
		"status": status,
		"impact": impact,
		"deps": {
			"input_reader": reader,
			"blacksmith_thor_shield_state": shield,
			"blacksmith_turret_state": turret,
			"movement_state": PlayerMovementState.new(),
			"dash_state": dash_state,
			"audio": audio,
			"status_effect_state": status,
			"impact_effects": impact,
		},
	}


func _config(gauge: float = 400.0) -> Dictionary:
	return {
		"paddle_width": PADDLE.x,
		"paddle_height": PADDLE.y,
		"play_left": 0.0,
		"play_right": 760.0,
		"width": 760.0,
		"height": 750.0,
		"paddle_speed": 6.0,
		"paddle_max_speed": 6.0,
		"paddle_accel": 1.2,
		"paddle_decel": 0.8,
		"paddle_turn_decel": 1.5,
		"special_gauge": gauge,
		"player_skill_input_locked": false,
		"boss_pos": Vector2(330.0, 60.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
	}


func _input(down: bool, right_click: bool = false, direction: int = 0, up: bool = false) -> Dictionary:
	return {
		"down_pressed": down,
		"mouse_right_pressed": right_click,
		"secondary_action_pressed": right_click,
		"left_pressed": direction < 0,
		"right_pressed": direction > 0,
		"direction": float(direction),
		"up_just_pressed": up,
		"action_pressed": false,
		"action_just_pressed": false,
		"blacksmith_swing_direction": 0,
	}


func _tick(rig: Dictionary, snapshot: Dictionary, pos: Vector2, config: Dictionary, delta: float = DELTA_60) -> Dictionary:
	var reader: InputReaderStub = rig["reader"]
	reader.snapshot = snapshot
	var controller: Object = rig["controller"]
	var result: Dictionary = controller.update(delta, 0, pos, 0.0, config, rig["deps"])
	if result.has("special_gauge"):
		config["special_gauge"] = float(result["special_gauge"])
	return result


func _verify_skill_slot_contract() -> void:
	# 사용자 2026-10-06 "건설도 초식슬롯( 5구슬)내에 넣어야지": 화차가 첫 칸에 기본 장착되고 공용 초식은 4칸.
	var config: Object = BlacksmithSkillConfig.new()
	_expect(config.get_equipped_skills() == ["blacksmith_turret"], "화차 should be equipped by default, got %s" % [config.get_equipped_skills()])
	var snapshot: Dictionary = config.get_snapshot()
	var data: Dictionary = snapshot.get("skill_data", {}).get("blacksmith_turret", {})
	_expect(str(data.get("korean", "")) == "화차", "The 화차 orb tooltip name should be 화차, got %s" % data.get("korean", ""))
	_expect(is_equal_approx(float(data.get("cost", 0.0)), 220.0), "The 화차 tooltip cost should be the 220 build gauge")
	_expect(is_equal_approx(float(snapshot.get("skill_costs", {}).get("blacksmith_turret", -1.0)), 0.0), "The 화차 orb cost must be 0 (its readiness comes from the turret state)")
	var commons: Array = CommonSkillCatalog.get_all_skill_ids()
	var equipped_commons := 0
	for skill_id: String in commons:
		if config.unlock_and_equip_skill(skill_id):
			equipped_commons += 1
	_expect(equipped_commons == 4, "Only 4 common chosik may join 화차 in the 5 slots, got %d" % equipped_commons)
	_expect(bool(config.is_shared_slot_full()), "5 slots (화차 + 4) should be full")
	var equipped: Array = config.get_equipped_skills()
	_expect(equipped.size() == 5 and str(equipped[0]) == "blacksmith_turret", "화차 should stay in the first slot, got %s" % [equipped])
	var candidates: Array = config.get_shared_slot_swap_candidates(str(commons[commons.size() - 1]))
	_expect(candidates.size() == 4 and not candidates.has("blacksmith_turret"), "Swap offers must never offer 화차, got %s" % [candidates])
	_expect(not bool(config.unequip_skill("blacksmith_turret")), "화차 must not be unequippable")
	config.reset_runtime_skills()
	_expect(config.get_equipped_skills() == ["blacksmith_turret"], "A run reset should leave 화차 equipped")
	# 화차 이전 저장(공용 초식만)을 그대로 되살려도 빈칸이 있으면 첫 칸에 다시 든다.
	var old_save: Array[String] = [str(commons[0])]
	config.set("equipped_skills", old_save)
	_expect(config.get_equipped_skills() == ["blacksmith_turret", str(commons[0])], "A pre-화차 save should regain 화차 in the first slot, got %s" % [config.get_equipped_skills()])


func _verify_hold_opens_build_menu() -> void:
	var rig := _rig()
	var turret: Object = rig["turret"]
	var config := _config()
	for frame in range(29):
		_tick(rig, _input(true), PLAYER_POS, config)
	_expect(not bool(turret.is_build_menu_open()), "The build HUD must stay closed before 30 held frames")
	_tick(rig, _input(true), PLAYER_POS, config)
	_expect(bool(turret.is_build_menu_open()), "Holding ↓/S 30 frames with nothing built should open the build HUD")
	# Right click is the blacksmith's construction ↓ too (original current_down_state).
	var rig_click := _rig()
	for frame in range(30):
		_tick(rig_click, _input(false, true), PLAYER_POS, config)
	_expect(bool((rig_click["turret"] as Object).is_build_menu_open()), "Holding right-click 30 frames should open the build HUD")
	# A release resets the count (reverse leg).
	var rig_release := _rig()
	for frame in range(20):
		_tick(rig_release, _input(true), PLAYER_POS, config)
	_tick(rig_release, _input(false), PLAYER_POS, config)
	for frame in range(20):
		_tick(rig_release, _input(true), PLAYER_POS, config)
	_expect(not bool((rig_release["turret"] as Object).is_build_menu_open()), "A release in between must restart the 30-frame count")
	# Nothing to build -> no HUD (blueprint pending).
	var rig_blueprint := _rig()
	var blueprint_turret: Object = rig_blueprint["turret"]
	_tick(rig_blueprint, _input(false), PLAYER_POS, config)
	blueprint_turret.place_blueprint()
	blueprint_turret.set("blueprint_rect", Rect2(Vector2(600.0, 719.0), Vector2(46.0, 26.0)))
	for frame in range(40):
		_tick(rig_blueprint, _input(true), PLAYER_POS, _config(0.0))
	_expect(not bool(blueprint_turret.is_build_menu_open()), "The HUD must not open while a blueprint is already pending")


func _verify_menu_router_keys_and_clicks() -> void:
	var router: Object = BuildMenuInputRouter.new()
	var identity := func(event: InputEvent) -> InputEvent: return event
	var rig := _rig()
	var turret: Object = rig["turret"]
	var audio: AudioStub = rig["audio"]
	var registry := FakeRegistry.new()
	registry.instances["blacksmith_turret_state"] = turret
	registry.instances["blacksmith_input_reader"] = rig["reader"]
	var config := _config()
	_tick(rig, _input(false), PLAYER_POS, config)
	# Closed HUD: the router passes every event through.
	_expect(not bool(router.handle_input(_key(KEY_1), null, registry, identity)), "A closed HUD must not consume key 1 (active items keep it)")
	turret.open_build_menu()
	_expect(bool(router.handle_input(_key(KEY_2), null, registry, identity)), "An open HUD should consume other key presses like the original event loop")
	_expect(bool(turret.is_build_menu_open()), "Key 2 has no 화차 option and must keep the HUD open")
	_expect(bool(router.handle_input(_key(KEY_1), null, registry, identity)), "Key 1 should be consumed by the open HUD")
	var snapshot: Dictionary = turret.get_snapshot()
	_expect(not bool(snapshot["menu_open"]) and bool(snapshot["blueprint_active"]), "Key 1 should close the HUD and place the 화차 blueprint")
	var blueprint: Rect2 = snapshot["blueprint_rect"]
	_expect(blueprint.size == Vector2(46.0, 26.0), "The blueprint should be the original 46x26, got %s" % blueprint.size)
	_expect(is_equal_approx(blueprint.get_center().x, PLAYER_POS.x + PADDLE.x * 0.5) and is_equal_approx(blueprint.end.y, 745.0), "The blueprint should sit under 벼리 with its bottom at HEIGHT-5, got %s" % blueprint)
	_expect(audio.count("blueprint") == 1, "Placing the blueprint should play the item-get cue once")
	for closer: Variant in [KEY_ESCAPE, KEY_DOWN, KEY_S]:
		var rig_close := _rig()
		var close_turret: Object = rig_close["turret"]
		var close_registry := FakeRegistry.new()
		close_registry.instances["blacksmith_turret_state"] = close_turret
		_tick(rig_close, _input(false), PLAYER_POS, config)
		close_turret.open_build_menu()
		var handled := bool(router.handle_escape(_key(closer), null, close_registry)) if closer == KEY_ESCAPE else bool(router.handle_input(_key(closer), null, close_registry, identity))
		_expect(handled and not bool(close_turret.is_build_menu_open()) and not bool(close_turret.get_snapshot()["blueprint_active"]), "Key %d should close the HUD without building" % int(closer))
	var rig_mouse := _rig()
	var mouse_turret: Object = rig_mouse["turret"]
	var mouse_registry := FakeRegistry.new()
	mouse_registry.instances["blacksmith_turret_state"] = mouse_turret
	mouse_registry.instances["blacksmith_input_reader"] = rig_mouse["reader"]
	_tick(rig_mouse, _input(false), PLAYER_POS, config)
	mouse_turret.open_build_menu()
	var icon: Rect2 = mouse_turret.get_menu_icon_rect()
	_expect(bool(router.handle_input(_click(MOUSE_BUTTON_LEFT, icon.position - Vector2(30.0, 30.0)), null, mouse_registry, identity)), "A left click off the icon is still consumed")
	_expect(bool(mouse_turret.is_build_menu_open()), "A left click off the 화차 icon must not build")
	_expect(bool(router.handle_input(_click(MOUSE_BUTTON_LEFT, icon.get_center()), null, mouse_registry, identity)), "A left click on the icon should be consumed")
	_expect(bool(mouse_turret.get_snapshot()["blueprint_active"]), "A left click on the 화차 icon should place the blueprint")
	_expect((rig_mouse["reader"] as InputReaderStub).suppressed >= 1, "The selecting click must be held off the swing/serve polling until release")
	mouse_turret.reset()
	_tick(rig_mouse, _input(false), PLAYER_POS, config)
	mouse_turret.open_build_menu()
	router.handle_input(_click(MOUSE_BUTTON_RIGHT, icon.get_center()), null, mouse_registry, identity)
	_expect(not bool(mouse_turret.is_build_menu_open()) and not bool(mouse_turret.get_snapshot()["blueprint_active"]), "A right click should close the HUD without building")


func _verify_build_drains_gauge_and_completes() -> void:
	var rig := _rig()
	var turret: Object = rig["turret"]
	var audio: AudioStub = rig["audio"]
	var config := _config(400.0)
	_tick(rig, _input(false), PLAYER_POS, config)
	turret.open_build_menu()
	turret.select_build_option("blacksmith_turret")
	for frame in range(60):
		_tick(rig, _input(true), PLAYER_POS, config)
	var snapshot: Dictionary = turret.get_snapshot()
	_expect(is_equal_approx(float(snapshot["build_progress"]), 45.0), "One second of hammering should add 45 progress, got %.2f" % float(snapshot["build_progress"]))
	_expect(is_equal_approx(float(config["special_gauge"]), 355.0), "One second of hammering should drain 45 gauge, left %.2f" % float(config["special_gauge"]))
	_expect(bool(snapshot["hammer_active"]), "Hammering beside the blueprint should run the hammer pose")
	var pose: Dictionary = turret.get_hammer_pose()
	_expect(bool(pose.get("active", false)) and int(pose.get("frame", -1)) >= 2 and int(pose.get("frame", -1)) <= 9, "The hammer pose should cycle the attack sheet raise/slam cells, got %s" % [pose])
	_expect(audio.construction_states.has(2), "Hammering should play the construction loop")
	# Release: no drain, hammer stops, the loop pauses (blueprint still pending).
	var gauge_before := float(config["special_gauge"])
	for frame in range(30):
		_tick(rig, _input(false), PLAYER_POS, config)
	_expect(is_equal_approx(float(config["special_gauge"]), gauge_before), "Releasing ↓ must stop the drain")
	_expect(not bool(turret.get_snapshot()["hammer_active"]), "Releasing ↓ must stop the hammer pose")
	_expect(audio.construction_states.back() == 1, "With the blueprint pending the construction loop should pause, got %d" % audio.construction_states.back())
	# Out of the 70px radius: no drain.
	var far := PLAYER_POS + Vector2(80.0, 0.0)
	for frame in range(30):
		_tick(rig, _input(true), far, config)
	_expect(is_equal_approx(float(config["special_gauge"]), gauge_before), "Holding ↓ 80px away must not build")
	# Complete at 220.
	var frames := 0
	while bool(turret.get_snapshot()["blueprint_active"]) and frames < 600:
		_tick(rig, _input(true), PLAYER_POS, config)
		frames += 1
	snapshot = turret.get_snapshot()
	_expect(bool(snapshot["turret_active"]) and not bool(snapshot["blueprint_active"]), "220 progress should complete the 화차")
	_expect(frames >= 230 and frames <= 236, "The remaining 175 progress should take about 233 frames, took %d" % frames)
	_expect(is_equal_approx(float(config["special_gauge"]), 400.0 - 220.0), "The full build should cost exactly 220 gauge, left %.2f" % float(config["special_gauge"]))
	# 원본처럼 완공 프레임에도 화차 갱신이 한 번 돌아 발사 타이머가 299 로 남는다.
	_expect(int(snapshot["turret_hp"]) == 3 and is_equal_approx(float(snapshot["fire_timer"]), 299.0), "A new 화차 starts with 3 HP and a 300-frame fire timer (299 after its own frame), got %.2f" % float(snapshot["fire_timer"]))
	var rect: Rect2 = snapshot["turret_rect"]
	_expect(rect.size == Vector2(44.0, 51.0) and is_equal_approx(rect.end.y, 745.0), "The 화차 should be 44x51 standing on the blueprint ground, got %s" % rect)
	_expect(audio.count("complete") == 1 and audio.construction_states.back() == 0, "Completion should stop the loop and play the complete cue")
	# Empty gauge: no progress (reverse leg of the drain).
	var rig_empty := _rig()
	var empty_turret: Object = rig_empty["turret"]
	var empty_config := _config(0.0)
	_tick(rig_empty, _input(false), PLAYER_POS, empty_config)
	empty_turret.place_blueprint()
	for frame in range(60):
		_tick(rig_empty, _input(true), PLAYER_POS, empty_config)
	_expect(is_equal_approx(float(empty_turret.get_snapshot()["build_progress"]), 0.0), "No gauge, no construction")


func _verify_build_rate_is_frame_rate_independent() -> void:
	# The live physics clock is 72Hz; the original rate is 45 gauge per second.
	var rig := _rig()
	var turret: Object = rig["turret"]
	var config := _config(400.0)
	_tick(rig, _input(false), PLAYER_POS, config, DELTA_72)
	turret.place_blueprint()
	for frame in range(72):
		_tick(rig, _input(true), PLAYER_POS, config, DELTA_72)
	var progress := float(turret.get_snapshot()["build_progress"])
	_expect(progress >= 44.0 and progress <= 45.0, "72 physics ticks (1 s) should add ~45 progress, got %.2f" % progress)
	# 30 frames of the original = 0.5 s = 36 ticks at 72Hz.
	var rig_menu := _rig()
	for frame in range(35):
		_tick(rig_menu, _input(true), PLAYER_POS, config, DELTA_72)
	_expect(not bool((rig_menu["turret"] as Object).is_build_menu_open()), "At 72Hz the HUD must not open before 0.5 s")
	_tick(rig_menu, _input(true), PLAYER_POS, config, DELTA_72)
	_expect(bool((rig_menu["turret"] as Object).is_build_menu_open()), "At 72Hz the HUD should open at 0.5 s (36 ticks)")


func _verify_construction_loop_waits_without_live_ball() -> void:
	# The effects pass stops every gameplay loop on each tick without a live ball
	# (battle_effects_update_controller._is_loop_audio_allowed). Re-playing the loop
	# from the control pass in that state would restart it every frame.
	var rig := _rig()
	var turret: Object = rig["turret"]
	var audio: AudioStub = rig["audio"]
	var config := _config(400.0)
	config["ball_active"] = false
	_tick(rig, _input(false), PLAYER_POS, config)
	turret.place_blueprint()
	for frame in range(20):
		_tick(rig, _input(true), PLAYER_POS, config)
	_expect(not audio.construction_states.has(2) and audio.construction_states.back() == 1, "Without a live ball the construction loop must wait paused, got %s" % [audio.construction_states.slice(-3)])
	_expect(float(turret.get_snapshot()["build_progress"]) > 0.0, "Fixture: hammering still builds without a live ball")
	config["ball_active"] = true
	_tick(rig, _input(true), PLAYER_POS, config)
	_expect(audio.construction_states.back() == 2, "With a live ball the hammering loop plays")


func _complete_turret_rig(center_x: float = 300.0) -> Dictionary:
	var rig := _rig()
	var turret: Object = rig["turret"]
	var config := _config(400.0)
	var pos := Vector2(center_x - PADDLE.x * 0.5, PLAYER_POS.y)
	_tick(rig, _input(false), pos, config)
	turret.place_blueprint()
	var frames := 0
	while not bool(turret.get_snapshot()["turret_active"]) and frames < 400:
		_tick(rig, _input(true), pos, config)
		frames += 1
	rig["config"] = config
	rig["pos"] = pos
	return rig


func _verify_turret_fires_homing_missile_and_stuns_boss() -> void:
	var rig := _complete_turret_rig(300.0)
	var turret: Object = rig["turret"]
	var audio: AudioStub = rig["audio"]
	var status: StatusStub = rig["status"]
	var config: Dictionary = rig["config"]
	var away := Vector2(560.0, PLAYER_POS.y)
	# 완공 프레임이 첫 프레임이므로 299 프레임 더 지나야 300 프레임째다.
	for frame in range(298):
		_tick(rig, _input(false), away, config)
	_expect(int(turret.get_snapshot()["missile_count"]) == 0 and audio.count("fire") == 0, "The 화차 must not fire before 300 frames")
	_tick(rig, _input(false), away, config)
	_expect(int(turret.get_snapshot()["missile_count"]) == 1 and audio.count("fire") == 1, "The 화차 should fire one missile at 300 frames")
	var frames := 0
	while status.applied.is_empty() and frames < 200:
		_tick(rig, _input(false), away, config)
		frames += 1
	_expect(status.applied.size() == 1, "The missile should reach the boss and stun it")
	if not status.applied.is_empty():
		var hit: Dictionary = status.applied[0]
		var data: Dictionary = hit["data"]
		_expect(hit["target"] == "boss" and hit["status"] == "stun" and is_equal_approx(float(hit["frames"]), 12.0), "The hit should be a 12-frame boss stun, got %s" % [hit])
		_expect(is_equal_approx(absf(float(data.get("knockback_vel", 0.0))), 200.0 / 6.0) and is_equal_approx(float(data.get("knockback_decay_per_frame", 0.0)), 0.85), "The stun should carry the original 33.3 px/frame knockback decaying 0.85x")
		# Turret at x=300 is left of the boss center (380): the missile arrives from the left, so it pushes right.
		_expect(float(data.get("knockback_vel", 0.0)) > 0.0, "A missile from the boss's left should knock it right, got %.2f" % float(data.get("knockback_vel", 0.0)))
		_expect(str(hit["source"]) == "blacksmith_turret", "The stun source should be blacksmith_turret")
	_expect(int(turret.get_snapshot()["missile_count"]) == 0, "The missile should be consumed by the boss hit")
	_expect(frames < 120, "The homing missile should reach the boss within 2 s, took %d frames" % frames)
	# The second shot comes 300 frames after the first.
	var fire_before := audio.count("fire")
	for frame in range(300 - frames - 2):
		_tick(rig, _input(false), away, config)
	_expect(audio.count("fire") == fire_before, "No second shot before 300 frames")
	for frame in range(3):
		_tick(rig, _input(false), away, config)
	_expect(audio.count("fire") == fire_before + 1, "The second shot should come 300 frames after the first")


func _turret_ball_context(turret: Object, last_hit_by: String) -> Dictionary:
	var context: Dictionary = {
		"ball_size": 28.6,
		"width": 760.0,
		"height": 750.0,
		"max_step_distance": 12.0,
		"player_pos": Vector2(560.0, 700.0),
		"player_paddle_size": PADDLE,
		"boss_pos": Vector2(330.0, 60.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
	}
	context.merge(turret.get_ball_collision_context(last_hit_by), true)
	return context


func _verify_ball_bounce_through_real_ball_step() -> void:
	var rig := _complete_turret_rig(300.0)
	var turret: Object = rig["turret"]
	var hit_rect: Rect2 = turret.get_ball_hit_rect()
	_expect(is_equal_approx(hit_rect.position.y, 694.0 - 52.0) and is_equal_approx(hit_rect.end.y, 745.0), "The ball hit box should reach 52px above the 화차 (head), got %s" % hit_rect)
	var stepper: Object = BallMotionStepper.new()
	var ball_vel := Vector2(2.0, 9.0)
	var result: Dictionary = stepper.step(Vector2(300.0, 625.0), ball_vel, ball_vel, _turret_ball_context(turret, "boss"))
	_expect(str(result.get("event", "")) == "blacksmith_turret", "A boss ball falling onto the 화차 should hit it, got %s" % [result.get("event", "")])
	var out_vel: Vector2 = result.get("ball_vel", Vector2.ZERO)
	_expect(is_equal_approx(out_vel.x, 1.2) and is_equal_approx(out_vel.y, -ball_vel.length()), "The bounce should be straight up at the ball speed with vx x0.6, got %s" % out_vel)
	var out_pos: Vector2 = result.get("ball_pos", Vector2.ZERO)
	_expect(out_pos.y + 14.3 <= hit_rect.position.y - 4.0 + 0.01, "The ball bottom should sit 4px above the hit box, got %.2f" % (out_pos.y + 14.3))
	var slow: Dictionary = stepper.step(Vector2(300.0, 630.0), Vector2(0.0, 3.0), Vector2(0.0, 3.0), _turret_ball_context(turret, "boss"))
	_expect(is_equal_approx((slow.get("ball_vel", Vector2.ZERO) as Vector2).y, -7.0), "A slow boss ball should leave at the original minimum speed 7")
	# Reverse legs: the player's own ball passes, and no turret means no hit.
	var own: Dictionary = stepper.step(Vector2(300.0, 625.0), ball_vel, ball_vel, _turret_ball_context(turret, "player"))
	_expect(str(own.get("event", "none")) != "blacksmith_turret", "A ball the player hit last must pass through the 화차")
	# Step-context owner fallback: an empty last hitter means the serving side.
	var processor: Object = BallMotionEventProcessor.new()
	var step_deps := {"blacksmith_turret_state": turret}
	var served: Dictionary = processor.call("_build_step_context", {"selected_character_type": "blacksmith", "last_hit_by": ""}, {"ball_serve_origin": "boss"}, step_deps)
	_expect(bool(served.get("blacksmith_turret_active", false)) and not bool(served.get("blacksmith_turret_ball_owned_by_player", true)), "A boss serve (empty last hitter) should be blocked by the 화차")
	var player_served: Dictionary = processor.call("_build_step_context", {"selected_character_type": "blacksmith", "last_hit_by": ""}, {"ball_serve_origin": "player"}, step_deps)
	_expect(bool(player_served.get("blacksmith_turret_ball_owned_by_player", false)), "The player's own serve must pass the 화차")
	var other: Dictionary = processor.call("_build_step_context", {"selected_character_type": "smasher", "last_hit_by": "boss"}, {}, step_deps)
	_expect(not other.has("blacksmith_turret_hit_rect"), "Other characters' balls must not see a 화차 hit box")


func _verify_turret_destroyed_after_three_ball_hits() -> void:
	var rig := _complete_turret_rig(300.0)
	var turret: Object = rig["turret"]
	var audio: AudioStub = rig["audio"]
	var processor: Object = BallMotionEventProcessor.new()
	var intensity := IntensityStub.new()
	var deps := {"blacksmith_turret_state": turret, "audio": audio, "impact_effects": rig["impact"], "ball_intensity": intensity}
	var stepper: Object = BallMotionStepper.new()
	for hit_index in range(3):
		var ball_vel := Vector2(-3.0, 8.0)
		var step_result: Dictionary = stepper.step(Vector2(310.0, 630.0), ball_vel, ball_vel, _turret_ball_context(turret, "boss"))
		var scene := {"ball_pos": Vector2(310.0, 630.0), "ball_vel": ball_vel}
		_expect(str(step_result.get("event", "")) == "blacksmith_turret", "Hit %d should reach the 화차" % (hit_index + 1))
		processor.call("_process_blacksmith_turret", step_result, scene, deps)
		_expect((scene["ball_vel"] as Vector2).y < 0.0, "The processor should send the ball back up")
		if hit_index < 2:
			_expect(int(turret.get_snapshot()["turret_hp"]) == 2 - hit_index, "Each boss ball should cost the 화차 1 HP")
	_expect(intensity.hits == ["player", "player", "player"], "Each block should make the player the last hitter, got %s" % [intensity.hits])
	_expect(audio.count("paddle_hit") == 3, "Each block should play the paddle hit sound")
	_expect(not bool(turret.get_snapshot()["turret_active"]) and audio.count("destroyed") == 1, "The third block should destroy the 화차 with its cue")
	_expect(turret.get_ball_collision_context("boss").is_empty(), "A destroyed 화차 must not block balls")
	# Once destroyed, the HUD can open again for a new build.
	var config: Dictionary = rig["config"]
	for frame in range(30):
		_tick(rig, _input(true), rig["pos"], config)
	_expect(bool(turret.is_build_menu_open()), "After destruction the build HUD should open again")


func _verify_round_reset_keeps_turret() -> void:
	var rig := _complete_turret_rig(300.0)
	var turret: Object = rig["turret"]
	var config: Dictionary = rig["config"]
	for frame in range(305):
		_tick(rig, _input(false), Vector2(560.0, 700.0), config)
	_expect(int(turret.get_snapshot()["missile_count"]) >= 1, "Fixture: a missile should be in flight before the round reset")
	turret.reset_round({})
	var snapshot: Dictionary = turret.get_snapshot()
	_expect(bool(snapshot["turret_active"]) and int(snapshot["turret_hp"]) == 3, "The 화차 should survive a point (round reset)")
	_expect(int(snapshot["missile_count"]) == 0 and not bool(snapshot["menu_open"]), "A round reset should clear missiles and the HUD")
	var rig_bp := _rig()
	var bp_turret: Object = rig_bp["turret"]
	var bp_config := _config(400.0)
	_tick(rig_bp, _input(false), PLAYER_POS, bp_config)
	bp_turret.place_blueprint()
	for frame in range(60):
		_tick(rig_bp, _input(true), PLAYER_POS, bp_config)
	bp_turret.reset_round({})
	_expect(bool(bp_turret.get_snapshot()["blueprint_active"]) and is_equal_approx(float(bp_turret.get_snapshot()["build_progress"]), 45.0), "A pending blueprint keeps its progress across a point")
	bp_turret.reset()
	_expect(not bool(bp_turret.get_snapshot()["blueprint_active"]) and not bool(turret.get_snapshot().get("menu_open", false)), "A match reset clears the blueprint")
	turret.reset()
	_expect(not bool(turret.get_snapshot()["turret_active"]), "A match reset clears the 화차")


func _verify_down_first_lock_blocks_dash() -> void:
	# Original ↓ 선입력 락: ↓ first, then a direction walks instead of dashing (so 벼리 can step to the blueprint).
	var rig := _rig()
	var dash_state: Object = rig["dash_state"]
	var config := _config(400.0)
	var pos := PLAYER_POS
	_tick(rig, _input(true), pos, config)
	var dashed := false
	for frame in range(20):
		var result := _tick(rig, _input(true, false, 1), pos, config)
		pos = result.get("player_pos", pos)
		dashed = dashed or bool(dash_state.is_active())
	_expect(not dashed, "↓ pressed before → must not dash")
	_expect(pos.x > PLAYER_POS.x + 10.0, "With the lock 벼리 should still walk right, moved %.1f" % (pos.x - PLAYER_POS.x))
	# Release ↓ unlocks; S + → together dashes at once (reverse leg, unchanged shared rule).
	_tick(rig, _input(false), pos, config)
	_tick(rig, _input(false), pos, config)
	_tick(rig, _input(true, false, 1), pos, config)
	_expect(bool(dash_state.is_active()), "S + → pressed together should still dash")


func _verify_open_menu_masks_shield_input() -> void:
	var rig := _rig()
	var turret: Object = rig["turret"]
	var shield: Object = rig["shield"]
	var config := _config(400.0)
	_tick(rig, _input(false), PLAYER_POS, config)
	turret.open_build_menu()
	_tick(rig, _input(false, false, 0, true), PLAYER_POS, config)
	_expect(not bool(shield.get("umbrella_open")), "↑ must not raise the Thor Shield while the build HUD is open")
	turret.close_build_menu()
	_tick(rig, _input(false, false, 0, true), PLAYER_POS, config)
	_expect(bool(shield.get("umbrella_open")), "Fixture reverse leg: ↑ raises the Thor Shield once the HUD is closed")
	# A raised shield blocks the HUD count (original).
	for frame in range(40):
		_tick(rig, _input(true), PLAYER_POS, config)
	_expect(not bool(turret.is_build_menu_open()), "The build HUD must not open under the raised Thor Shield")


func _verify_renderer_bakes_and_draws_meshes() -> void:
	var rig := _complete_turret_rig(300.0)
	var turret: Object = rig["turret"]
	_expect(BlacksmithTurretRenderer.is_prewarmed(), "Creating the state should load the celadon 화차 textures and bake the quads (boot prewarm)")
	for path: String in BlacksmithTurretRenderer.TEXTURE_PATHS:
		_expect(FileAccess.file_exists(path), "The celadon 화차 texture must ship: %s" % path)
	var cart_texture: Texture2D = BlacksmithTurretRenderer._cart_texture
	var launcher_texture: Texture2D = BlacksmithTurretRenderer._launcher_texture
	var assembled_texture: Texture2D = BlacksmithTurretRenderer._assembled_texture
	_expect(cart_texture != null and Vector2(cart_texture.get_size()) == BlacksmithTurretRenderer.CART_TEXTURE_PX, "The cart texture must match the baked layout size")
	_expect(launcher_texture != null and Vector2(launcher_texture.get_size()) == BlacksmithTurretRenderer.LAUNCHER_TEXTURE_PX, "The launcher texture must match the baked layout size")
	_expect(assembled_texture != null and Vector2(assembled_texture.get_size()) == BlacksmithTurretRenderer.ASSEMBLED_TEXTURE_PX, "The assembled texture must match the baked layout size")
	var clock_before := float(turret.get("_glow_clock"))
	_tick(rig, _input(false), PLAYER_POS, _config())
	_expect(float(turret.get("_glow_clock")) > clock_before, "The glaze/aura clock should advance on the player-control tick")
	# Outside the glaze sweep: launcher behind the cart, two textured quads.
	turret.set("_glow_clock", 100.0)
	var canvas := CanvasRecorder.new()
	turret.draw_ground(canvas, Vector2.ZERO)
	_expect(canvas.meshes.size() == 2 and canvas.mesh_textures[0] == launcher_texture and canvas.mesh_textures[1] == cart_texture, "Outside the glaze sweep the 화차 should draw the launcher then the cart, got %d quads" % canvas.meshes.size())
	for mesh: ArrayMesh in canvas.meshes:
		_expect(mesh != null and mesh.get_surface_count() == 1, "Each baked 화차 quad should hold one triangle surface")
	if canvas.transforms.size() >= 1:
		var angle := float(turret.get("display_angle"))
		var launcher_xform: Transform2D = canvas.transforms[0]
		var tip_axis := launcher_xform.basis_xform(Vector2(0.0, -1.0)).normalized()
		_expect(tip_axis.dot(Vector2(cos(angle), sin(angle))) > 0.999, "The launcher's arrow tips must point along the aim (toward the boss), dot %.3f" % tip_axis.dot(Vector2(cos(angle), sin(angle))))
		var turret_rect: Rect2 = turret.get("turret_rect")
		var pivot := BlacksmithTurretRenderer.get_head_pivot(turret_rect, angle, float(turret.get("recoil_offset")))
		_expect(launcher_xform.origin.distance_to(pivot) < 0.01, "The launcher should turn about the shared pivot that also spawns the missile")
		var cart_rect := BlacksmithTurretRenderer.get_cart_rect()
		_expect(pivot.y > turret_rect.end.y + cart_rect.position.y + 2.0, "The pivot must sit below the cart's rear-panel top so the bundle's foot stays hidden")
	# Glaze sweep: the cart sheen first, the launcher sheen 12 frames later, nothing between sweeps.
	turret.set("_glow_clock", 6.0)
	var sheen_cart := CanvasRecorder.new()
	turret.draw_ground(sheen_cart, Vector2.ZERO)
	_expect(sheen_cart.count_texture(BlacksmithTurretRenderer._cart_sheen_texture) == 1 and sheen_cart.count_texture(BlacksmithTurretRenderer._launcher_sheen_texture) == 0, "At the start of the sweep only the cart should glint")
	turret.set("_glow_clock", 20.0)
	var sheen_both := CanvasRecorder.new()
	turret.draw_ground(sheen_both, Vector2.ZERO)
	_expect(sheen_both.count_texture(BlacksmithTurretRenderer._cart_sheen_texture) == 1 and sheen_both.count_texture(BlacksmithTurretRenderer._launcher_sheen_texture) == 1, "12 frames into the sweep the launcher should glint too")
	# Hit flash re-draws both parts brightened; the muzzle flash adds three discs while the recoil runs.
	turret.set("_glow_clock", 100.0)
	turret.set("_hit_flash", 10.0)
	var flash_canvas := CanvasRecorder.new()
	turret.draw_ground(flash_canvas, Vector2.ZERO)
	_expect(flash_canvas.count_texture(cart_texture) == 2 and flash_canvas.count_texture(launcher_texture) == 2, "A hit should flash both 화차 parts")
	_expect(flash_canvas.modulates.size() == 4 and flash_canvas.modulates[3].r > 1.5, "The hit flash should brighten past white (modulate > 1)")
	turret.set("_hit_flash", 0.0)
	turret.set("recoil_timer", 6.0)
	var fire_canvas := CanvasRecorder.new()
	turret.draw_ground(fire_canvas, Vector2.ZERO)
	_expect(fire_canvas.textures == canvas.textures + 3, "A fresh shot should add the three muzzle-flash discs (%d -> %d)" % [canvas.textures, fire_canvas.textures])
	turret.set("recoil_timer", 0.0)
	# A flying missile draws the celadon 신기전 along its velocity.
	turret.call("_fire_missile")
	var missile_canvas := CanvasRecorder.new()
	turret.draw_overlay(missile_canvas, Vector2.ZERO)
	var missiles: Array = turret.get("missiles")
	_expect(missiles.size() >= 1 and missile_canvas.count_texture(BlacksmithTurretRenderer._arrow_texture) == missiles.size(), "Each missile should draw the celadon 신기전 arrow")
	var bp_rig := _rig()
	var bp_turret: Object = bp_rig["turret"]
	_tick(bp_rig, _input(false), PLAYER_POS, _config())
	bp_turret.place_blueprint()
	var bp_ground := CanvasRecorder.new()
	bp_turret.draw_ground(bp_ground, Vector2.ZERO)
	_expect(bp_ground.meshes.is_empty(), "The construction must not draw behind 벼리 (she stands on it while hammering)")
	var bp_canvas := CanvasRecorder.new()
	bp_turret.draw_overlay(bp_canvas, Vector2.ZERO)
	_expect(bp_canvas.meshes.size() == 1 and bp_canvas.mesh_textures[0] == assembled_texture and bp_canvas.rects >= 2, "The construction should draw the celadon ghost and the progress gauge (meshes %d rects %d)" % [bp_canvas.meshes.size(), bp_canvas.rects])
	_expect(bp_canvas.modulates.size() == 1 and bp_canvas.modulates[0].a < 0.5, "The construction ghost must stay see-through so 벼리 shows behind it")
	_expect(bp_canvas.regions.is_empty(), "Nothing is filled before the first hammer blow")
	bp_turret.set("build_progress", 110.0)
	var half_canvas := CanvasRecorder.new()
	bp_turret.draw_overlay(half_canvas, Vector2.ZERO)
	var art_height := BlacksmithTurretRenderer.ASSEMBLED_TEXTURE_PX.y
	_expect(half_canvas.regions.size() == 1 and absf(half_canvas.regions[0].size.y - art_height * 0.5) < 0.5 and absf(half_canvas.regions[0].end.y - art_height) < 0.5, "Half the build should fill the lower half of the 화차 art from the bottom")
	bp_turret.reset()
	_tick(bp_rig, _input(false), PLAYER_POS, _config())
	bp_turret.open_build_menu()
	var menu_canvas := CanvasRecorder.new()
	bp_turret.draw_overlay(menu_canvas, Vector2.ZERO)
	_expect(menu_canvas.styles >= 2 and menu_canvas.meshes.size() == 1 and menu_canvas.mesh_textures[0] == assembled_texture, "The open HUD should draw its panel, border and the celadon 화차 icon")
	_expect(menu_canvas.strings.has("화차"), "The HUD should label the icon 화차 (the original drew only the last label)")
	var icon: Rect2 = bp_turret.get_menu_icon_rect()
	_expect(icon.end.y < PLAYER_POS.y - 40.0, "The HUD should float above 벼리's head, icon bottom %.1f" % icon.end.y)


func _verify_production_wiring_sources() -> void:
	var catalog := FileAccess.get_file_as_string("res://scripts/resources/gameplay_actor_module_catalog.gd")
	_expect(catalog.find("\"blacksmith_turret_state\": {") >= 0, "The 화차 state must be a registered gameplay actor module")
	var deps_builder := FileAccess.get_file_as_string("res://scripts/core/battle_update_player_control_deps_builder.gd")
	_expect(deps_builder.find("\"blacksmith_turret_state\": _get_instance(registry, \"blacksmith_turret_state\") if is_blacksmith else null") >= 0, "Player-control deps must hand the 화차 state to 벼리's controller")
	var input_controller := FileAccess.get_file_as_string("res://scripts/core/battle_scene_input_controller.gd")
	var router_at := input_controller.find("_blacksmith_build_menu_input_router.handle_input(")
	var items_at := input_controller.find("if _handle_active_item_hud_input(event, owner, registry, module_getter, context):")
	_expect(router_at >= 0 and items_at > router_at, "The build HUD router must run before active-item number keys")
	var escape_at := input_controller.find("_blacksmith_build_menu_input_router.handle_escape(")
	var overlay_at := input_controller.find("if bool(overlay_input.handle_input(event, owner, registry, module_getter, context)):")
	_expect(escape_at >= 0 and overlay_at > escape_at, "ESC must close the build HUD before the pause overlay sees it")
	var warmup := FileAccess.get_file_as_string("res://scripts/core/battle_boot_warmup_plan.gd")
	_expect(warmup.find("keys.append(\"blacksmith_turret_state\")") >= 0, "벼리 boot warmup must create the 화차 state (mesh bake)")
	var cleanup := FileAccess.get_file_as_string("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
	_expect(cleanup.find("\"stop_blacksmith_turret_construction\"") >= 0, "The construction loop must be registered for score/serve/reset cleanup")
	var round_cleanup := FileAccess.get_file_as_string("res://scripts/ball/ball_round_cleanup.gd")
	_expect(round_cleanup.find("blacksmith_turret_state.reset_round(deps)") >= 0, "Round cleanup must fold the 화차 transients")
	var match_reset := FileAccess.get_file_as_string("res://scripts/core/match_reset_controller.gd")
	_expect(match_reset.find("\"blacksmith_turret_state\",") >= 0, "Match reset must clear the 화차")


func _key(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _click(button: MouseButton, pos: Vector2) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	event.position = pos
	return event


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
