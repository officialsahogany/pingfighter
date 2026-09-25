extends SceneTree

# 피드백28 C8(2026-09-17): 근두운비행 초식구슬에 '근두운활주' 카드를 3번째로 더한다(1 천뢰반격 2 뇌령주 3 근두운활주
# 4 운폭낙하). 비행 중 A A / D D 활주 = 이 카드: 기력 대신 활주 1칸 소모.
# 사용자 2026-09-25: 활주 토큰으로 쓰는 기술이라 쿨타임이 없다(예전 5초) — 활주 칸이 남아 있으면 곧바로 또 쓴다.
# HUD 준비 표시는 활주 칸을 본다. 전용 아이콘은 비트맵 레인 대기(근두운비행 구슬 임시 공유).
# 사용자 2026-09-25: 근두운비행 이륙(LAUNCH) 부유 동안은 카드 4장이 모두 잠기고 남은 이륙만큼 짧은 쿨 링이 돈다.
const Runtime := preload("res://scripts/characters/smasher_nimbus_skill_runtime.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Config := preload("res://scripts/characters/smasher_skill_config.gd")
const SkillState := preload("res://scripts/characters/smasher_skill_state.gd")
const Dash := preload("res://scripts/characters/smasher_dash_state.gd")
const IconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const Tooltip := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")

const CONTROLS := {"paddle_width": 155.0, "paddle_height": 50.0, "ball_active": true, "fps_scale": 1.0, "play_left": 0.0, "play_right": 1334.0,
	"paddle_max_speed": 6.0, "paddle_max_speed_multiplier": 1.0, "paddle_accel": 0.5, "paddle_turn_decel": 1.0, "paddle_decel": 0.3}

var _failures: Array[String] = []


class Registry extends RefCounted:
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key, null)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key, null)


class Flight extends RefCounted:
	var state: RefCounted = Nimbus.new()
	var runtime: RefCounted = Runtime.new()
	var registry := Registry.new()
	var config: RefCounted = Config.new()
	var skills: RefCounted = SkillState.new()
	var dash: RefCounted = Dash.new()
	var deps: Dictionary = {}
	var pos := Vector2(300.0, 688.0)
	var gauge := 500.0
	var now := 1000
	func _init() -> void:
		config.equipped_skills = ["nimbus_ride", "plasma", "warp_gate", "cleanse", "void_phantom"]
		registry.modules["smasher_nimbus_skill_runtime"] = runtime
		registry.modules["smasher_nimbus_ride_state"] = state
		dash.reset_full(2)
		deps = {"skill_config": config, "skill_state": skills, "smasher_nimbus_ride_state": state, "registry": registry, "dash_state": dash}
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
		now += 120
		step({"down_pressed": true})
		step({}, 60)
	func glide(key: String = "right_pressed") -> void:
		step({key: true})
		step({})
		now += 116
		step({key: true})
	func tokens() -> int:
		return int(dash.token_state.dash_tokens)
	func release() -> void:
		registry.modules.clear()
		deps.clear()


func _init() -> void:
	_card_contract()
	_runtime_cooldown_and_ready()
	_flight_glide_casts_the_card()
	_flight_glide_back_to_back_without_cooldown()
	_flight_glide_needs_a_token()
	_launch_float_locks_cards_with_a_short_ring()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_nimbus_glide_card_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _card_contract() -> void:
	_expect(Runtime.CARD_ORDER == [Runtime.SOLAR_BOLT, Runtime.THUNDER_ORB, Runtime.GLIDE_DASH, Runtime.CLOUD_DROP], "근두운활주 is the third of four cards (%s)" % [Runtime.CARD_ORDER])
	var spec: Dictionary = Runtime.CARDS[Runtime.GLIDE_DASH]
	_expect(str(spec.korean) == "근두운활주" and str(spec.effect_type) == "nimbus_glide_dash", "card name / effect type (%s)" % [spec])
	_expect(Runtime.get_card_cost(Runtime.GLIDE_DASH) == 0.0 and Runtime.get_card_dash_token_cost(Runtime.GLIDE_DASH) == 1 and Runtime.get_card_cooldown(Runtime.GLIDE_DASH) == 0.0, "costs a dash token instead of gauge and has no cooldown")
	_expect(not bool(Runtime.CARDS[Runtime.GLIDE_DASH].get("show_cooldown", true)) and not str(Tooltip.CONTROL_ROWS[Runtime.GLIDE_DASH]).contains("쿨") and not str(Tooltip.CONTROL_ROWS["nimbus_ride"]).contains("쿨 5초"), "tooltips no longer advertise a glide cooldown")
	_expect(Runtime.get_card_dash_token_cost(Runtime.SOLAR_BOLT) == 0 and Runtime.get_card_dash_token_cost(Runtime.CLOUD_DROP) == 0, "other cards cost no dash token")
	_expect(Nimbus.CARD_GLIDE_DASH == Runtime.GLIDE_DASH, "ride state and runtime share the card id")
	var icon := str(IconPaths.SMASHER_SKILL_ICON_PATHS.get(Runtime.GLIDE_DASH, ""))
	_expect(icon.ends_with("_skill_orb.png") and ResourceLoader.exists(icon) and str(Runtime.HUD_ICON_PATHS.get(Runtime.GLIDE_DASH, "")) == icon, "glide card has a skill-orb icon in both maps (%s)" % icon)
	# 전용 아이콘(코덱스 승격 dc08ad572): 근두운비행 구슬 공유가 아니라 활주 전용 512² 구슬.
	_expect(icon == "res://assets/sprites/skills/accepted/feedback28/smasher_nimbus_glide_dash_skill_orb.png" and icon != str(IconPaths.SMASHER_SKILL_ICON_PATHS.get("nimbus_ride", "")), "glide card uses its dedicated orb, not the ride orb")
	var glide_texture: Texture2D = load(icon) as Texture2D
	_expect(glide_texture != null and Vector2i(glide_texture.get_width(), glide_texture.get_height()) == Vector2i(512, 512), "glide orb imports at 512x512")
	_expect(Tooltip.CONTROL_ROWS.has(Runtime.GLIDE_DASH), "tooltip control rows exist for the glide card")
	var snapshot: Dictionary = Runtime.new().build_hud_snapshot({"equipped_skills": ["nimbus_ride"], "max_slots": 5})
	_expect(snapshot.equipped_skills == Runtime.CARD_ORDER and str(snapshot.skill_data[Runtime.GLIDE_DASH].korean) == "근두운활주" and float(snapshot.cooldown_seconds[Runtime.GLIDE_DASH]) == 0.0, "card HUD snapshot carries the glide card in the third socket")


func _runtime_cooldown_and_ready() -> void:
	var runtime: RefCounted = Runtime.new()
	_expect(not runtime.can_cast(Runtime.GLIDE_DASH, 1000, 0.0), "not castable outside card mode")
	runtime.begin_card_mode(1000)
	_expect(runtime.can_cast(Runtime.GLIDE_DASH, 1000, 0.0), "castable in flight with zero gauge (dash token, not gauge)")
	_expect(bool(runtime.get_hud_ready_overrides(1000, 0.0, true)[Runtime.GLIDE_DASH]) and not bool(runtime.get_hud_ready_overrides(1000, 0.0, false)[Runtime.GLIDE_DASH]), "HUD ready follows the dash token")
	_expect(bool(runtime.get_hud_ready_overrides(1000, 500.0, false)[Runtime.SOLAR_BOLT]), "the dash-token flag only gates the glide card")
	var cost: float = runtime.request_cast(Runtime.GLIDE_DASH, 1000, Vector2(300.0, 500.0))
	_expect(cost == 0.0 and runtime.get_cast_count(Runtime.GLIDE_DASH) == 1 and runtime.get_pending_count() == 0, "casting the glide card is free of gauge, counted, and queues no effect")
	_expect(runtime.can_cast(Runtime.GLIDE_DASH, 1000, 0.0) and float(runtime.get_hud_cooldown_ratios(1000)[Runtime.GLIDE_DASH]) == 0.0, "no cooldown: castable again on the same frame and no ring")
	# 반례: 뇌령주는 여전히 자기 쿨(6초)을 돈다 — 쿨 0 은 활주 카드만의 결정이다.
	runtime.request_cast(Runtime.THUNDER_ORB, 1000, Vector2(300.0, 500.0))
	_expect(not runtime.can_cast(Runtime.THUNDER_ORB, 3000, 500.0) and float(runtime.get_hud_cooldown_ratios(3000)[Runtime.THUNDER_ORB]) > 0.5, "other cards keep their own cooldown")


func _flight_glide_casts_the_card() -> void:
	var flight := Flight.new()
	flight.launch()
	_expect(flight.state.state == Nimbus.Phase.FLY and flight.runtime.is_card_mode(), "precondition: flying in card mode")
	var before := flight.pos.x
	flight.glide()
	_expect(flight.state._glide_speed > 0.0 and flight.pos.x > before and flight.tokens() == 1, "D D in flight glides right and spends one dash token (tokens=%d)" % flight.tokens())
	_expect(flight.runtime.get_cast_count(Runtime.GLIDE_DASH) == 1 and flight.state.get_last_card_cast() == Runtime.GLIDE_DASH, "the glide is recorded as the 근두운활주 card cast")
	_expect(flight.runtime.can_cast(Runtime.GLIDE_DASH, flight.now, 0.0) and float(flight.runtime.get_hud_cooldown_ratios(flight.now)[Runtime.GLIDE_DASH]) == 0.0, "the card shows no cooldown ring after the glide")
	flight.release()


# 사용자 2026-09-25: 쿨이 없으므로 활주 칸이 남아 있으면 곧바로 반대로 또 활주한다(칸이 유일한 제한).
func _flight_glide_back_to_back_without_cooldown() -> void:
	var flight := Flight.new()
	flight.launch()
	flight.glide()
	flight.step({}, 3)
	var tokens_before := flight.tokens()
	flight.glide("left_pressed")
	_expect(tokens_before == 1 and flight.state._glide_speed > 0.0 and flight.state._glide_dir == -1.0 and flight.tokens() == 0 and flight.runtime.get_cast_count(Runtime.GLIDE_DASH) == 2, "an immediate A A glides left again and spends the second token (tokens=%d casts=%d)" % [flight.tokens(), flight.runtime.get_cast_count(Runtime.GLIDE_DASH)])
	flight.step({}, 40)
	flight.state._glide_speed = 0.0
	var x_before := flight.pos.x
	flight.glide()
	_expect(flight.state._glide_speed == 0.0 and is_equal_approx(flight.pos.x, x_before) and flight.runtime.get_cast_count(Runtime.GLIDE_DASH) == 2, "with both tokens spent a third D D does nothing (tokens=%d)" % flight.tokens())
	flight.release()


# 사용자 2026-09-25: 이륙 부유(LAUNCH 0.8초) 동안 카드 4장 모두 잠기고, 남은 이륙 비율만큼 링이 돌다 비행(FLY)에서 풀린다.
# 준비 표시(get_hud_ready_overrides)와 실제 발동(can_cast·좌클릭)이 같은 술어를 본다.
func _launch_float_locks_cards_with_a_short_ring() -> void:
	var flight := Flight.new()
	flight.step({"down_pressed": true})
	flight.step({})
	flight.now += 120
	flight.step({"down_pressed": true})
	var first: Dictionary = flight.runtime.get_hud_cooldown_ratios(flight.now)
	var ready_first: Dictionary = flight.runtime.get_hud_ready_overrides(flight.now, 500.0, true)
	var all_ringing := true
	var none_ready := true
	for card in Runtime.CARD_ORDER:
		all_ringing = all_ringing and float(first[card]) > 0.9
		none_ready = none_ready and not bool(ready_first[card]) and not flight.runtime.can_cast(card, flight.now, 500.0)
	_expect(flight.state.state == Nimbus.Phase.LAUNCH and all_ringing and none_ready, "LAUNCH frame: every card rings near full and none is ready (%s)" % [first])
	flight.step({"mouse_left_just_pressed": true, "mouse_left_pressed": true})
	_expect(flight.runtime.get_cast_count(Runtime.SOLAR_BOLT) == 0, "a click during the launch float casts nothing")
	flight.step({}, 20)
	var mid: Dictionary = flight.runtime.get_hud_cooldown_ratios(flight.now)
	_expect(flight.state.state == Nimbus.Phase.LAUNCH and float(mid[Runtime.GLIDE_DASH]) < float(first[Runtime.GLIDE_DASH]) and float(mid[Runtime.GLIDE_DASH]) > 0.0
		and is_equal_approx(float(mid[Runtime.GLIDE_DASH]), 1.0 - flight.state.launch_t), "the ring winds down with the remaining launch (%.3f, launch_t=%.3f)" % [float(mid[Runtime.GLIDE_DASH]), flight.state.launch_t])
	flight.step({}, 40)
	var after: Dictionary = flight.runtime.get_hud_cooldown_ratios(flight.now)
	var ready_after: Dictionary = flight.runtime.get_hud_ready_overrides(flight.now, 500.0, true)
	var all_clear := true
	for card in Runtime.CARD_ORDER:
		all_clear = all_clear and float(after[card]) == 0.0 and bool(ready_after[card])
	_expect(flight.state.state == Nimbus.Phase.FLY and all_clear, "FLY: rings are gone and every card is ready (%s)" % [after])
	flight.step({"mouse_left_just_pressed": true, "mouse_left_pressed": true})
	_expect(flight.runtime.get_cast_count(Runtime.SOLAR_BOLT) == 1, "the same click casts once the float ends")
	flight.release()


func _flight_glide_needs_a_token() -> void:
	var flight := Flight.new()
	flight.dash.reset_full(1)
	flight.dash.token_state.dash_tokens = 0
	flight.launch()
	flight.glide()
	_expect(flight.state._glide_speed == 0.0 and flight.runtime.get_cast_count(Runtime.GLIDE_DASH) == 0 and flight.runtime.can_cast(Runtime.GLIDE_DASH, flight.now, 0.0), "without a dash token nothing is cast and the card stays off cooldown")
	flight.release()
