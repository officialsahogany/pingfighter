extends SceneTree

# 근두운비행 초식 3장(피드백26-2, 2026-09-16, 사용자 설계):
# 비행 중 기존 초식은 전부 봉인되고 슬롯이 동전처럼 뒤집혀 천뢰반격(좌클릭 2회, 기력 80, 쿨 3초)·뇌령주(우클릭, 기력
# 120, 쿨 6초)·운폭낙하(S 2탭, 기력 0, 비행 종료) 3장이 열린다. 천뢰반격 = 공 위치에 즉시 낙뢰(궤도 조건 없음),
# 뇌령주 = 한미량 위치에서 위로 직선. 발사는 이펙트 경로(update_effects)에서 실제 벼락여우 런타임으로 실행된다.
# 단위(런타임)·조작 경로(nimbus 상태 실제 update_input)·봉인(입력 스냅샷·공 접촉 라우터)·HUD(카드 스냅샷·뒤집기·아이콘)
# 로 판정한다.

const Runtime := preload("res://scripts/characters/smasher_nimbus_skill_runtime.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Config := preload("res://scripts/characters/smasher_skill_config.gd")
const SkillState := preload("res://scripts/characters/smasher_skill_state.gd")
const Router := preload("res://scripts/ball/paddle_bounce_skill_router.gd")
const SlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const IconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const Locale := preload("res://scripts/core/language_settings.gd")
const ActorCatalog := preload("res://scripts/resources/gameplay_actor_module_catalog.gd")
const EffectsDeps := preload("res://scripts/core/battle_update_effects_character_deps_builder.gd")
const EffectsController := preload("res://scripts/effects/battle_effects_update_controller.gd")
const VoidPhantom := preload("res://scripts/characters/smasher_void_phantom_state.gd")
const RoundCleanup := preload("res://scripts/ball/ball_round_cleanup.gd")
const BallDeps := preload("res://scripts/ball/ball_dependency_context.gd")
const MatchPlayerSkillDeps := preload("res://scripts/core/battle_update_match_player_skill_deps_builder.gd")
const BootPlan := preload("res://scripts/core/battle_boot_warmup_plan.gd")

const CONTROLS := {"paddle_width": 155.0, "paddle_height": 50.0, "ball_active": true, "fps_scale": 1.0, "play_left": 0.0, "play_right": 1334.0,
	"paddle_max_speed": 6.0, "paddle_max_speed_multiplier": 1.0, "paddle_accel": 0.5, "paddle_turn_decel": 1.0, "paddle_decel": 0.3}

var _failures: Array[String] = []


class Registry extends RefCounted:
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


class Owner extends RefCounted:
	var values: Dictionary = {"ball_active": true, "ball_pos": Vector2(600.0, 420.0), "ball_vel": Vector2(3.0, 9.0), "ball_size": 28.6,
		"boss_pos": Vector2(617.0, 49.0), "boss_paddle_width": 100.0, "boss_hitbox_height": 40.0, "player_pos": Vector2(300.0, 688.0),
		"player_paddle_width": 155.0, "player_paddle_height": 50.0, "playfield_width": 1334.0, "player_collision_cooldown": 0.0, "skip_ball_motion_step": false}
	func _get(key: StringName) -> Variant:
		return values.get(str(key), null)
	func _set(key: StringName, value: Variant) -> bool:
		values[str(key)] = value
		return true


class Flight extends RefCounted:
	var state: RefCounted = Nimbus.new()
	var runtime: RefCounted = Runtime.new()
	var registry := Registry.new()
	var config: RefCounted = Config.new()
	var skills: RefCounted = SkillState.new()
	var deps: Dictionary = {}
	var pos := Vector2(300.0, 688.0)
	var gauge := 500.0
	var now := 1000
	func _init() -> void:
		config.equipped_skills = ["nimbus_ride", "plasma", "warp_gate", "cleanse", "void_phantom"]
		registry.modules["smasher_nimbus_skill_runtime"] = runtime
		registry.modules["smasher_nimbus_ride_state"] = state
		deps = {"skill_config": config, "skill_state": skills, "smasher_nimbus_ride_state": state, "registry": registry}
	func step(input: Dictionary = {}, frames: int = 1) -> Dictionary:
		var result: Dictionary = {}
		for frame in range(frames):
			now += 17
			result = state.update_input(input, now, gauge, pos, CONTROLS, deps)
			pos = result["player_pos"]
			gauge = result["special_gauge"]
			state.finalize_position(now, pos)
		return result
	func launch() -> void:
		step({"down_pressed": true})
		step({})
		now += 120  # 피드백28 A3: 더블탭 창 180ms 안(17+120+17=154)
		step({"down_pressed": true})
		step({}, 60)
	# 벼락여우 스킬이 launch 컨텍스트의 registry 를 붙들므로(registry.modules → runtime → skill → registry 순환)
	# 레그 끝에서 순환을 끊는다(스모크 fake registry 강참조 누수 규칙).
	func release() -> void:
		registry.modules.clear()
		deps.clear()


func _init() -> void:
	_runtime_contract()
	_flight_input_contract()
	_sealing_contract()
	_hud_contract()
	_card_copy_localized()
	_registration_contract()
	_production_effects_path()
	_void_phantom_sealed()
	_cleanup_paths()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("fb26_nimbus_skill_cards_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _runtime_contract() -> void:
	_expect(Runtime.CARD_ORDER == [Runtime.SOLAR_BOLT, Runtime.THUNDER_ORB, Runtime.GLIDE_DASH, Runtime.CLOUD_DROP], "four cards in the user's order (feedback28 C8: 근두운활주 third)")
	_expect(Runtime.get_card_cost(Runtime.SOLAR_BOLT) == 80.0 and Runtime.get_card_cooldown(Runtime.SOLAR_BOLT) == 3.0, "천뢰반격 costs 80 with a 3s cooldown")
	_expect(Runtime.get_card_cost(Runtime.THUNDER_ORB) == 120.0 and Runtime.get_card_cooldown(Runtime.THUNDER_ORB) == 6.0, "뇌령주 costs 120 with a 6s cooldown")
	_expect(Runtime.get_card_cost(Runtime.CLOUD_DROP) == 0.0, "운폭낙하 costs nothing")
	_expect(Runtime.SOLAR_BOLT_LEVEL == 1 and Runtime.THUNDER_ORB_LEVEL == 3, "천뢰반격 = 벼락여우 1성, 뇌령주 = 3성")
	# 뇌령주 속도 배율: 바닥 발사(수호령 기준 거리) = 1, 근두운 고도(y 350) = 짧은 오르막 비율, 하한 0.35.
	_expect(is_equal_approx(Runtime.thunder_orb_speed_scale(700.0, null), 1.0), "ground launch keeps the guardian speed")
	var high_scale := Runtime.thunder_orb_speed_scale(350.0, null)
	_expect(high_scale < 0.5 and high_scale >= Runtime.THUNDER_ORB_MIN_SPEED_SCALE, "cloud-altitude launch slows the orb to keep the decel curve (%.2f)" % high_scale)
	_expect(is_equal_approx(Runtime.thunder_orb_speed_scale(100.0, null), Runtime.THUNDER_ORB_MIN_SPEED_SCALE), "speed scale floors at the minimum")
	var runtime: RefCounted = Runtime.new()
	_expect(not runtime.can_cast(Runtime.SOLAR_BOLT, 1000, 500.0), "cards are unavailable outside card mode")
	runtime.begin_card_mode(1000)
	_expect(runtime.can_cast(Runtime.SOLAR_BOLT, 1000, 80.0) and not runtime.can_cast(Runtime.SOLAR_BOLT, 1000, 79.0), "천뢰반격 needs 80 energy")
	_expect(runtime.can_cast(Runtime.CLOUD_DROP, 1000, 0.0), "운폭낙하 is always castable in flight")
	var cost: float = float(runtime.request_cast(Runtime.SOLAR_BOLT, 1000, Vector2(377.5, 500.0)))
	_expect(cost == 80.0 and runtime.get_pending_count() == 1, "request queues one solar bolt and returns its cost")
	_expect(not runtime.can_cast(Runtime.SOLAR_BOLT, 2000, 500.0) and runtime.can_cast(Runtime.SOLAR_BOLT, 4001, 500.0), "천뢰반격 cooldown is 3 seconds (%.2f)" % runtime.get_cooldown_ratio(Runtime.SOLAR_BOLT, 2000))
	_expect(runtime.request_cast(Runtime.THUNDER_ORB, 1000, Vector2(377.5, 500.0)) == 120.0 and runtime.get_pending_count() == 2, "request queues the thunder orb too")
	_expect(runtime.needs_effect_update(), "pending casts wake the effects path")
	# 이펙트 경로: 실제 벼락여우 런타임이 낙뢰(공 반사)와 뇌구(발사체)를 만든다. 공은 위로 되받아쳐진다.
	var owner := Owner.new()
	var registry := Registry.new()
	runtime.update_effects(1.0, {"owner": owner, "registry": registry})
	_expect(runtime.get_pending_count() == 0, "effects tick flushes the pending casts")
	_expect(int(runtime.solar_bolt.get_strike_count_for_tests()) == 1, "solar bolt struck the ball once (%d)" % int(runtime.solar_bolt.get_strike_count_for_tests()))
	_expect(int(runtime.solar_bolt.get_scheduled_refires_for_tests()) == 0, "1-star solar bolt schedules no refire")
	_expect(runtime.get_launch_feedback_count("lumion_solar_bolt") == 1 and runtime.get_launch_feedback_count("lumion_thunder_orb") == 1, "launch feedback (sound) fires immediately for both casts")
	# 뇌구는 근두운 고도에서 느리게 출발해 감속 곡선을 보존: 첫 틱 속도가 수호령 발사(바닥)보다 느리다.
	var cloud_speed := absf(float(runtime.thunder_orb.get_snapshot().get("thunder_orb_projectile_speed", 0.0)))
	var ground_orb: RefCounted = Runtime.new()
	ground_orb.begin_card_mode(1000)
	ground_orb.request_cast(Runtime.THUNDER_ORB, 1000, Vector2(377.5, 700.0))
	ground_orb.update_effects(1.0, {"owner": Owner.new(), "registry": Registry.new()})
	var ground_speed := absf(float(ground_orb.thunder_orb.get_snapshot().get("thunder_orb_projectile_speed", 0.0)))
	_expect(cloud_speed > 0.0 and ground_speed > cloud_speed, "cloud launch is slower than a ground launch (%.0f < %.0f)" % [cloud_speed, ground_speed])
	ground_orb.reset()
	var ball_vel: Vector2 = owner.values.ball_vel
	_expect(ball_vel.y < 0.0 and is_equal_approx(ball_vel.length(), Vector2(3.0, 9.0).length()), "the ball is reflected upward at its own speed (%s)" % str(ball_vel))
	_expect(bool(runtime.thunder_orb.is_projectile_active()), "thunder orb projectile is flying")
	var snapshot: Dictionary = runtime.thunder_orb.get_snapshot()
	_expect(bool(runtime.thunder_orb.has_visible_effects()) and bool(runtime.has_visible_effects()), "runtime reports visible effects to the drawer")
	for frame in range(30):
		runtime.update_effects(1.0, {"owner": owner, "registry": registry})
	_expect(bool(runtime.thunder_orb.is_active()) or bool(runtime.thunder_orb.has_visible_effects()), "thunder orb keeps flying across effect ticks")
	runtime.reset()
	_expect(not runtime.is_card_mode() and not runtime.needs_effect_update(), "reset closes card mode and clears the skills")
	print("FB26_NIMBUS_CARDS runtime strike=", runtime.solar_bolt.get_strike_count_for_tests(), " orb_phase=", snapshot.get("phase", ""))


func _flight_input_contract() -> void:
	var flight := Flight.new()
	_expect(not flight.runtime.is_card_mode(), "ground: no card mode")
	flight.launch()
	_expect(flight.state.is_flying() and flight.runtime.is_card_mode(), "S double tap launches and opens card mode (phase %s)" % str(flight.state.state))
	var before := flight.gauge
	# 좌클릭 1회 = 천뢰반격, 기력 80 (사용자 결정 2026-09-16: 2연타 폐기).
	flight.step({"mouse_left_just_pressed": true, "mouse_left_pressed": true})
	_expect(is_equal_approx(before - flight.gauge, 80.0) and flight.runtime.get_cast_count(Runtime.SOLAR_BOLT) == 1, "a single left click casts 천뢰반격 for 80 energy (Δ%.1f)" % (before - flight.gauge))
	_expect(is_equal_approx(before, 350.0), "nimbus launch costs 150 (500 → %.0f)" % before)
	_expect(flight.runtime.get_pending_count() == 1, "the cast is queued for the effects path")
	# 쿨다운(3초) 안의 재클릭은 발동하지 않는다.
	flight.now += 400
	before = flight.gauge
	flight.step({"mouse_left_just_pressed": true, "mouse_left_pressed": true})
	flight.step({}, 25)
	_expect(is_equal_approx(flight.gauge, before) and flight.runtime.get_cast_count(Runtime.SOLAR_BOLT) == 1, "a click inside the cooldown never casts")
	# 홀드(pressed 만, just_pressed 없음)는 발동하지 않는다.
	flight.step({"mouse_left_pressed": true}, 5)
	_expect(flight.runtime.get_cast_count(Runtime.SOLAR_BOLT) == 1, "holding the button is not a click")
	# 우클릭 = 뇌령주 120, 쿨 6초 동안 재발동 없음.
	before = flight.gauge
	flight.step({"secondary_action_just_pressed": true, "secondary_action_pressed": true})
	_expect(is_equal_approx(before - flight.gauge, 120.0) and flight.runtime.get_cast_count(Runtime.THUNDER_ORB) == 1, "right click casts 뇌령주 for 120 energy (Δ%.1f)" % (before - flight.gauge))
	flight.step({})
	before = flight.gauge
	flight.step({"secondary_action_just_pressed": true, "secondary_action_pressed": true})
	_expect(is_equal_approx(flight.gauge, before) and flight.runtime.get_cast_count(Runtime.THUNDER_ORB) == 1, "뇌령주 respects its 6s cooldown")
	_expect(flight.state.is_flying(), "casting keeps the flight going")
	# 운폭낙하: S 2탭 → 즉시 착지, 구름장막(파동), 비행 종료, 카드 모드 종료, 기력 0.
	before = flight.gauge
	flight.step({"down_pressed": true})
	flight.step({})
	flight.now += 120  # 피드백28 A3: 180ms 창 안
	var landed: Dictionary = flight.step({"down_pressed": true})
	_expect(bool(landed.get("mystic_landed", false)) and flight.state.state == Nimbus.Phase.IDLE, "S double tap in flight = 운폭낙하 (instant landing)")
	_expect(is_equal_approx(flight.gauge, before) and flight.runtime.get_cast_count(Runtime.CLOUD_DROP) == 1, "운폭낙하 costs nothing and is counted")
	_expect(not flight.runtime.is_card_mode(), "landing closes card mode")
	_expect(flight.state.get_ball_collision_context().has("warp_gate_afterimage_rects"), "구름장막 wave rect is published for one reflection")
	# 지상에서는 클릭이 카드가 아니다.
	before = flight.gauge
	flight.step({"mouse_left_just_pressed": true, "mouse_left_pressed": true})
	flight.step({"mouse_left_just_pressed": true, "mouse_left_pressed": true})
	flight.step({"secondary_action_just_pressed": true})
	_expect(is_equal_approx(flight.gauge, before) and flight.runtime.get_cast_count(Runtime.SOLAR_BOLT) == 1 and flight.runtime.get_cast_count(Runtime.THUNDER_ORB) == 1, "ground clicks do not cast cards")
	_expect(is_equal_approx(flight.gauge, 150.0), "gauge after launch 150 + bolt 80 + orb 120 = 150 left (%.0f)" % flight.gauge)
	print("FB26_NIMBUS_CARDS flight solar=", flight.runtime.get_cast_count(Runtime.SOLAR_BOLT), " orb=", flight.runtime.get_cast_count(Runtime.THUNDER_ORB), " drop=", flight.runtime.get_cast_count(Runtime.CLOUD_DROP), " gauge=", flight.gauge)
	flight.release()


func _sealing_contract() -> void:
	var flight := Flight.new()
	_expect(not flight.state.is_sealing_skill("cleanse") and not flight.state.is_sealing_skill("plasma"), "ground: nothing sealed")
	var raw := {"left_pressed": true, "down_pressed": true, "up_pressed": true, "mouse_left_pressed": true, "mouse_left_just_pressed": true,
		"action_pressed": true, "secondary_action_pressed": true, "secondary_action_just_pressed": true, "mouse_right_pressed": true, "power_smash_direction": 1}
	var sealed: Dictionary = Nimbus.seal_skill_inputs(raw)
	# 방향/상승키도 초식 스냅샷에서 지운다(풍운천선무 A→W→D 등 키 순서 초식); 이동·고도는 컨트롤러가 원본을 읽는다.
	_expect(not bool(sealed.left_pressed) and not bool(sealed.down_pressed) and not bool(sealed.up_pressed) and is_zero_approx(float(sealed.direction)), "sealing clears direction and altitude keys for skill states")
	_expect(not bool(sealed.mouse_left_pressed) and not bool(sealed.action_pressed) and not bool(sealed.secondary_action_pressed) and not bool(sealed.mouse_right_pressed) and int(sealed.power_smash_direction) == 0, "sealing clears every skill trigger")
	_expect(bool(raw.mouse_left_pressed), "sealing never mutates the raw snapshot")
	flight.launch()
	for name in ["plasma", "warp_gate", "cleanse", "smasher_wheel", "drive", "power_smashing"]:
		_expect(flight.state.is_sealing_skill(name), "in flight every legacy skill is sealed (%s)" % name)
	var router := Router.new()
	_expect(router._is_player_skill_input_locked({"smasher_nimbus_ride_state": flight.state}), "ball-contact skills are locked while airborne")
	flight.state.force_land()
	_expect(not router._is_player_skill_input_locked({"smasher_nimbus_ride_state": flight.state}), "ball-contact skills unlock after landing")
	flight.release()


func _hud_contract() -> void:
	var flight := Flight.new()
	var base: Dictionary = flight.config.get_snapshot()
	var runtime: RefCounted = flight.runtime
	_expect(Runtime.resolve_hud_snapshot(flight.registry, base, 1000) == base, "ground HUD keeps the equipped snapshot")
	runtime.begin_card_mode(1000)
	_expect(not runtime.is_hud_showing_cards(1000) and not runtime.is_hud_showing_cards(1000 + Runtime.FLIP_MSEC / 2 - 1), "first half of the flip still shows the old face")
	_expect(runtime.is_hud_showing_cards(1000 + Runtime.FLIP_MSEC / 2) and runtime.is_hud_showing_cards(5000), "second half of the flip and after show the cards")
	_expect(runtime.get_flip_progress(1000) == 0.0 and runtime.get_flip_progress(1000 + Runtime.FLIP_MSEC) < 0.0, "flip progress runs 0..1 then stops")
	var cards: Dictionary = Runtime.resolve_hud_snapshot(flight.registry, base, 5000)
	_expect(cards.equipped_skills == Runtime.CARD_ORDER and int(cards.max_slots) == int(base.max_slots), "card snapshot lists the four cards in the same sockets")
	for card in Runtime.CARD_ORDER:
		_expect(cards.skill_costs.has(card) and cards.skill_colors.has(card) and cards.cooldown_seconds.has(card) and cards.skill_data.has(card), "card snapshot carries cost/color/cooldown/data for %s" % card)
	_expect(str(cards.skill_data[Runtime.SOLAR_BOLT].korean) == "천뢰반격" and str(cards.skill_data[Runtime.THUNDER_ORB].korean) == "뇌령주" and str(cards.skill_data[Runtime.GLIDE_DASH].korean) == "근두운활주" and str(cards.skill_data[Runtime.CLOUD_DROP].korean) == "운폭낙하", "card names")
	_expect(base.equipped_skills[0] == "nimbus_ride" and not base.has("nimbus_card_mode"), "the equipped snapshot itself is untouched")
	var ready: Dictionary = runtime.get_hud_ready_overrides(5000, 100.0)
	_expect(bool(ready[Runtime.SOLAR_BOLT]) and not bool(ready[Runtime.THUNDER_ORB]) and bool(ready[Runtime.CLOUD_DROP]), "ready overrides follow energy (100: bolt yes, orb no, drop yes)")
	runtime.request_cast(Runtime.SOLAR_BOLT, 5000, Vector2.ZERO)
	_expect(is_equal_approx(float(runtime.get_hud_cooldown_ratios(6500)[Runtime.SOLAR_BOLT]), 0.5), "cooldown ratio halfway through the 3s cooldown")
	runtime.end_card_mode(9000)
	_expect(runtime.is_hud_showing_cards(9000) and not runtime.is_hud_showing_cards(9000 + Runtime.FLIP_MSEC / 2), "landing flip shows cards first, then the equipped face")
	# 뒤집기 폭 비율: 시작/끝 1, 반환점에서 최소.
	_expect(is_equal_approx(SlotRenderer.flip_width_ratio({"nimbus_ride": {"card_flip_progress": 0.0}}), 1.0), "flip width 1 at the start")
	_expect(is_equal_approx(SlotRenderer.flip_width_ratio({"nimbus_ride": {"card_flip_progress": 0.5}}), SlotRenderer.FLIP_MIN_WIDTH_RATIO), "flip width collapses at the turn")
	_expect(is_equal_approx(SlotRenderer.flip_width_ratio({"nimbus_ride": {"card_flip_progress": -1.0}}), 1.0) and is_equal_approx(SlotRenderer.flip_width_ratio({}), 1.0), "no flip = full width")
	var rect := SlotRenderer.flip_rect(Rect2(10, 10, 40, 40), 0.5)
	_expect(is_equal_approx(rect.size.x, 20.0) and rect.get_center() == Vector2(30, 30), "flip rect narrows around its centre")
	for card in Runtime.CARD_ORDER:
		_expect(IconPaths.SMASHER_SKILL_ICON_PATHS.has(card) and ResourceLoader.exists(str(IconPaths.SMASHER_SKILL_ICON_PATHS[card])), "skill icon path exists for %s" % card)
		_expect(Tooltip.CONTROL_ROWS.has(card), "tooltip control rows exist for %s" % card)
		# 실플레이 9차: 카드 아이콘은 초식구슬 가족(원형 알파, 네 모서리 투명). 벼락여우 카드 아트(정사각 불투명) 직접 사용 금지.
		var icon_path := str(IconPaths.SMASHER_SKILL_ICON_PATHS[card])
		_expect(icon_path.begins_with("res://assets/sprites/skills/") and icon_path.ends_with("_skill_orb.png"), "%s icon is a skill orb bitmap (%s)" % [card, icon_path])
		_expect(str(Runtime.HUD_ICON_PATHS.get(card, "")) == icon_path, "runtime HUD icon path matches the icon map for %s" % card)
		var texture: Texture2D = load(icon_path)
		var image: Image = texture.get_image() if texture != null else null
		if image == null:
			_expect(false, "%s icon loads as an image" % card)
			continue
		var w := image.get_width()
		var h := image.get_height()
		var corners_clear := true
		for corner in [Vector2i(2, 2), Vector2i(w - 3, 2), Vector2i(2, h - 3), Vector2i(w - 3, h - 3)]:
			if image.get_pixelv(corner).a > 0.02:
				corners_clear = false
		var centre_opaque: bool = image.get_pixel(w / 2, h / 2).a > 0.9
		_expect(corners_clear and centre_opaque and w == h, "%s icon is round: corners clear=%s centre opaque=%s %dx%d" % [card, corners_clear, centre_opaque, w, h])
	flight.release()


func _registration_contract() -> void:
	_expect(ActorCatalog.MODULES.has("smasher_nimbus_skill_runtime"), "runtime is a catalogued actor module")
	var source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_warmup_plan.gd")
	_expect(source.find("\"smasher_nimbus_skill_runtime\"") >= 0, "runtime is in the smasher boot warmup plan")
	var effects := FileAccess.get_file_as_string("res://scripts/effects/battle_effects_update_controller.gd")
	_expect(effects.find("smasher_nimbus_skill_runtime") >= 0, "effects controller ticks the runtime")
	var drawer := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_scene_drawer.gd")
	_expect(drawer.find("_draw_smasher_nimbus_skills") >= 0, "playfield drawer draws the runtime")


# 코덱스 리뷰(f00dd0674) 1: 실플레이 이펙트 경로 = battle_update_effects_character_deps_builder 가 만든 deps 로
# battle_effects_update_controller 가 돈다. 그 deps 에 런타임이 있어야 pending 이 실제 발사된다.
func _production_effects_path() -> void:
	var flight := Flight.new()
	var owner := Owner.new()
	flight.registry.modules["smasher_nimbus_skill_runtime"] = flight.runtime
	var deps: Dictionary = EffectsDeps.new().build_deps(flight.registry, "smasher")
	_expect(deps.get("smasher_nimbus_skill_runtime", null) == flight.runtime, "effects deps builder carries the nimbus skill runtime")
	var legacy: Dictionary = EffectsDeps.new().build_deps(flight.registry, "")
	_expect(legacy.get("smasher_nimbus_skill_runtime", null) == flight.runtime, "legacy effects deps also carry the runtime")
	flight.launch()
	flight.step({"mouse_left_just_pressed": true, "mouse_left_pressed": true})
	flight.step({"secondary_action_just_pressed": true, "secondary_action_pressed": true})
	_expect(flight.runtime.get_pending_count() == 2, "two casts are queued before the effects tick")
	var controller := EffectsController.new()
	var context := {"owner": owner, "registry": flight.registry, "current_stage": 1, "selected_character_type": "smasher", "ball_active": true, "ball_pos": Vector2(600.0, 420.0), "ball_vel": Vector2(3.0, 9.0), "width": 1334.0, "height": 750.0, "current_msec": flight.now}
	for tick in range(60):
		controller.update(1.0 / 60.0, context, deps)
	_expect(flight.runtime.get_pending_count() == 0, "production effects controller flushes the casts (pending %d)" % flight.runtime.get_pending_count())
	_expect(int(flight.runtime.solar_bolt.get_strike_count_for_tests()) >= 1, "production effects controller fired the solar bolt (3-star refire may add strikes; strikes %d)" % int(flight.runtime.solar_bolt.get_strike_count_for_tests()))
	_expect(bool(flight.runtime.thunder_orb.is_active()) or bool(flight.runtime.thunder_orb.has_visible_effects()), "production effects controller launched the thunder orb")
	print("FB26_NIMBUS_CARDS effects_path strikes=", flight.runtime.solar_bolt.get_strike_count_for_tests(), " orb=", flight.runtime.thunder_orb.is_active())
	flight.release()


# 코덱스 리뷰(f00dd0674) 2: 허공환영은 자체 잠금 검사를 쓴다 → 비행 중 봉인.
func _void_phantom_sealed() -> void:
	var flight := Flight.new()
	var phantom := VoidPhantom.new()
	_expect(not phantom._is_player_skill_input_locked({}, {"smasher_nimbus_ride_state": flight.state}), "void phantom is free on the ground")
	flight.launch()
	_expect(phantom._is_player_skill_input_locked({}, {"smasher_nimbus_ride_state": flight.state}), "void phantom is sealed while airborne")
	flight.release()


# 코덱스 리뷰(f00dd0674) 3: 라운드/매치 초기화가 발사체·대기 요청을 지운다(공 라운드 deps·매치 플레이어 초식 deps 모두 런타임 포함).
func _cleanup_paths() -> void:
	var flight := Flight.new()
	var owner := Owner.new()
	flight.launch()
	flight.step({"secondary_action_just_pressed": true, "secondary_action_pressed": true})
	flight.runtime.update_effects(1.0, {"owner": owner, "registry": flight.registry})
	flight.step({"secondary_action_just_pressed": true, "secondary_action_pressed": true})
	flight.now += 7000
	flight.step({"secondary_action_just_pressed": true, "secondary_action_pressed": true})
	_expect(bool(flight.runtime.thunder_orb.is_active()) and flight.runtime.get_pending_count() == 1, "fixture: one orb flying and one cast pending")
	var round_deps: Dictionary = BallDeps.new().build_round_deps(flight.registry, {"selected_character_type": "smasher", "current_stage": 1})
	_expect(round_deps.get("smasher_nimbus_skill_runtime", null) == flight.runtime, "ball round deps carry the runtime")
	RoundCleanup.new().reset_power_and_drive(round_deps, false)
	_expect(not bool(flight.runtime.thunder_orb.is_active()) and flight.runtime.get_pending_count() == 0 and not flight.state.is_airborne(), "round cleanup lands, clears the orb and the pending cast")
	var match_deps: Dictionary = MatchPlayerSkillDeps.new().build_deps(flight.registry, "smasher")
	_expect(match_deps.get("smasher_nimbus_skill_runtime", null) == flight.runtime, "match player-skill deps carry the runtime")
	var source := FileAccess.get_file_as_string("res://scripts/core/match_reset_controller.gd")
	_expect(source.find("\"smasher_nimbus_skill_runtime\"") >= 0, "match reset resets the runtime")
	flight.launch()
	flight.step({"secondary_action_just_pressed": true, "secondary_action_pressed": true})
	flight.runtime.reset()
	_expect(not flight.runtime.is_card_mode() and flight.runtime.get_pending_count() == 0 and not flight.runtime.needs_effect_update(), "match reset (runtime.reset) clears card mode and pending casts")
	flight.release()


# 리뷰 P2(2026-09-26): 비행 중 카드 표면(이름·설명·조작 행·연출 힌트)이 비한국어 설정에서 한국어로 새면 안 된다.
# 실제 HUD 경로(build_hud_snapshot → 툴팁 지표·_build_control_rows → 그릴 때 translate_text)를 언어마다 지나며
# 한글 0, 설명이 5줄 예산 안에 통째로 보이는지, 제목·조작 행·연출 힌트가 상자 폭 안에 드는지 잰다. 반례: 한국어는 원문 그대로.
func _card_copy_localized() -> void:
	var tooltip := Tooltip.new()
	var font: Font = ThemeDB.fallback_font
	var inner_width: float = Tooltip.TOOLTIP_WIDTH - Tooltip.PADDING * 2.0
	var row_width_max: float = inner_width - 16.0
	var shrunk_titles: Array[String] = []
	for language in Locale.SUPPORTED_LANGUAGES:
		Locale.set_test_locale_override(language)
		var cards: Dictionary = Runtime.new().build_hud_snapshot({"equipped_skills": ["nimbus_ride"], "max_slots": 5})
		for card in Runtime.CARD_ORDER:
			var data: Dictionary = cards.skill_data[card]
			var spec: Dictionary = Runtime.CARDS[card]
			var shown: Array[String] = [str(data.korean), str(data.description)]
			var rows: Array = tooltip._build_control_rows(card, "smasher", str(data.get("motion_hint", "")), font, 12, row_width_max)
			for row in rows:
				for token in row:
					if not (str(token[0]) in ["key", "mouse_left", "mouse_right"]):
						shown.append(Locale.translate_text(str(token[1])))
				var width := _control_row_width(row, font)
				_expect(width <= row_width_max, "%s control row fits the box in %s (%.1f > %.1f): %s" % [card, language, width, row_width_max, row])
			var leaked: Array[String] = []
			for text in shown:
				if _has_hangul(text):
					leaked.append(text)
			if language == "ko":
				_expect(str(data.korean) == str(spec.korean) and str(data.description) == str(spec.description) and not leaked.is_empty(), "ko shows the source copy for %s" % card)
			else:
				_expect(leaked.is_empty(), "%s card copy has no Korean left in %s: %s" % [card, language, leaked])
			var metrics: Dictionary = tooltip._build_tooltip_metrics({"selected_character_type": "smasher", "scale_factor": 1.0}, data)
			var visible: Array = metrics.get("desc_lines", [])
			_expect("".join(visible) == str(data.description).replace("\n", ""), "%s description fits the 5-line budget untruncated in %s (%d lines)" % [card, language, visible.size()])
			# 제목은 오른쪽 "초식" 표지와 겹치지 않는다(렌더러가 넘칠 때만 글자를 줄인다). 한국어는 기존 16 그대로.
			var label_width: float = font.get_string_size(Locale.translate_text("초식"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x
			var title_room: float = inner_width - label_width - Tooltip.TITLE_LABEL_GAP
			var title_size: int = Tooltip.fit_title_font_size(font, str(data.korean), 16, title_room, Tooltip.TITLE_MIN_FONT_SIZE)
			if title_size < 16:
				shrunk_titles.append("%s/%s=%d" % [language, card, title_size])
			_expect(font.get_string_size(str(data.korean), HORIZONTAL_ALIGNMENT_LEFT, -1.0, title_size).x <= title_room and (language != "ko" or title_size == 16), "%s title clears the header label in %s (size %d)" % [card, language, title_size])
	Locale.set_test_locale_override("")
	# 반례 근거: es 천뢰반격 "Contraataque del trueno celestial" 은 16 으로는 표지와 겹친다 → 줄임이 실제로 일어나야 한다.
	_expect(shrunk_titles.has("es/%s=%d" % [Runtime.SOLAR_BOLT, _fitted_size_for("es", Runtime.SOLAR_BOLT)]) and _fitted_size_for("es", Runtime.SOLAR_BOLT) < 16, "long translated titles are actually shrunk (%s)" % [shrunk_titles])


func _fitted_size_for(language: String, card: String) -> int:
	Locale.set_test_locale_override(language)
	var font: Font = ThemeDB.fallback_font
	var title := Locale.translate_text(str(Runtime.CARDS[card].korean))
	var room: float = Tooltip.TOOLTIP_WIDTH - Tooltip.PADDING * 2.0 - font.get_string_size(Locale.translate_text("초식"), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x - Tooltip.TITLE_LABEL_GAP
	var size: int = Tooltip.fit_title_font_size(font, title, 16, room, Tooltip.TITLE_MIN_FONT_SIZE)
	Locale.set_test_locale_override("")
	return size


# _draw_control_rows 와 같은 폭 규칙: 키캡 max(20, 글자+14)+4, 마우스 22, 글자 조각은 번역문+6(마지막 간격 제외).
func _control_row_width(row: Array, font: Font) -> float:
	var width := 0.0
	var last_gap := 0.0
	for token in row:
		var token_type := str(token[0])
		if token_type == "key":
			width += maxf(20.0, font.get_string_size(str(token[1]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 10).x + 14.0) + 4.0
			last_gap = 4.0
		elif token_type in ["mouse_left", "mouse_right"]:
			width += 22.0
			last_gap = 4.0
		else:
			width += font.get_string_size(Locale.translate_text(str(token[1])), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x + 6.0
			last_gap = 6.0
	return width - last_gap


func _has_hangul(text: String) -> bool:
	for index in range(text.length()):
		var code := text.unicode_at(index)
		if code >= 0xAC00 and code <= 0xD7A3:
			return true
	return false


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
