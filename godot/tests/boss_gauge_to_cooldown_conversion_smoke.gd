extends SceneTree

const Stage2ArachneState := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")
const Stage2BossVariantState := preload("res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd")
const Stage2MolewangState := preload("res://scripts/stages/stage2/stage2_molewang_boss_state.gd")
const Stage3AliceState := preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd")
const Stage3BossVariantState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const Stage3TeddyState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")

const EPSILON := 0.0001
const EXPECTED_SKILL_COUNT := 12

var _failures: Array[String] = []
var _activation_count := 0
var _reload_count := 0
var _round_preserve_count := 0
var _hud_cooldown_only_count := 0


func _init() -> void:
	_verify_positive_cooldown_contracts()
	_verify_molewang()
	_verify_arachne()
	_verify_teddy()
	_verify_alice()
	_verify_priority_and_router_compatibility()
	_expect(_activation_count == EXPECTED_SKILL_COUNT, "all 12 converted skills must activate through production entry points")
	_expect(_reload_count == EXPECTED_SKILL_COUNT, "all 12 converted skills must reload their cooldown")
	_expect(_round_preserve_count == EXPECTED_SKILL_COUNT, "all 12 converted skills must preserve cooldown progress across reset_round")
	_expect(_hud_cooldown_only_count == EXPECTED_SKILL_COUNT, "all 12 converted skill cards must be cooldown-only")
	if _failures.is_empty():
		print("[BossGaugeCooldownConversion] BOSSES=4 SKILLS=12 ZERO_GAUGE_ACTIVATIONS=12 RELOADS=12 ROUND_PRESERVE=12 HUD_COOLDOWN_ONLY=12 PRIORITY=true SNAPSHOT_MIGRATION=ignore_legacy_gauge")
		print("boss_gauge_to_cooldown_conversion_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_positive_cooldown_contracts() -> void:
	# Acceptance values deliberately pin FB23-C; the behavioral legs below use
	# owner constants so an old 60 -> 15 hug cannot pass by changing both sides.
	var teddy_tuning := [
		[Stage3TeddyState.COTTON_THROW_COOLDOWN_SEC, Stage3TeddyState.COTTON_THROW_INITIAL_COOLDOWN_SEC, 25.0, 12.0],
		[Stage3TeddyState.COTTON_BOMB_COOLDOWN_SEC, Stage3TeddyState.COTTON_BOMB_INITIAL_COOLDOWN_SEC, 18.0, 9.0],
		[Stage3TeddyState.DEADLY_HUG_COOLDOWN_SEC, Stage3TeddyState.DEADLY_HUG_INITIAL_COOLDOWN_SEC, 60.0, 15.0],
		[Stage3TeddyState.HEART_BEAM_COOLDOWN_SEC, Stage3TeddyState.HEART_BEAM_INITIAL_COOLDOWN_SEC, 15.0, 9.0],
	]
	for tuning in teddy_tuning:
		_expect(is_equal_approx(float(tuning[0]), float(tuning[2])), "FB23-C Teddy repeat cooldown must match accepted tuning: %s" % str(tuning))
		_expect(is_equal_approx(float(tuning[1]), float(tuning[3])), "FB23-C Teddy initial wait must preserve first encounter pacing")
	var pairs := [
		[Stage2MolewangState.TUNNEL_COOLDOWN_SEC, Stage2MolewangState.TUNNEL_INITIAL_COOLDOWN_SEC, "molewang/tunnel_raid"],
		[Stage2MolewangState.SPINNING_CLAW_COOLDOWN_SEC, Stage2MolewangState.SPINNING_CLAW_INITIAL_COOLDOWN_SEC, "molewang/spinning_claw"],
		[Stage2ArachneState.WEB_TRAP_COOLDOWN_SEC, Stage2ArachneState.WEB_TRAP_INITIAL_COOLDOWN_SEC, "arachne/web_trap"],
		[Stage2ArachneState.WEB_RESCUE_COOLDOWN_SEC, Stage2ArachneState.WEB_RESCUE_INITIAL_COOLDOWN_SEC, "arachne/web_rescue"],
		[Stage2ArachneState.RAGE_COOLDOWN_SEC, Stage2ArachneState.RAGE_INITIAL_COOLDOWN_SEC, "arachne/spider_rage"],
		[Stage3TeddyState.COTTON_THROW_COOLDOWN_SEC, Stage3TeddyState.COTTON_THROW_INITIAL_COOLDOWN_SEC, "teddy/cotton_throw"],
		[Stage3TeddyState.COTTON_BOMB_COOLDOWN_SEC, Stage3TeddyState.COTTON_BOMB_INITIAL_COOLDOWN_SEC, "teddy/cotton_bomb"],
		[Stage3TeddyState.DEADLY_HUG_COOLDOWN_SEC, Stage3TeddyState.DEADLY_HUG_INITIAL_COOLDOWN_SEC, "teddy/deadly_hug"],
		[Stage3TeddyState.HEART_BEAM_COOLDOWN_SEC, Stage3TeddyState.HEART_BEAM_INITIAL_COOLDOWN_SEC, "teddy/heart_beam"],
		[Stage3AliceState.MIRROR_COOLDOWN_SEC, Stage3AliceState.MIRROR_INITIAL_COOLDOWN_SEC, "alice/mirror_world"],
		[Stage3AliceState.SIZE_SHIFT_COOLDOWN_SEC, Stage3AliceState.SIZE_SHIFT_INITIAL_COOLDOWN_SEC, "alice/size_shift"],
		[Stage3AliceState.RABBIT_COOLDOWN_SEC, Stage3AliceState.RABBIT_INITIAL_COOLDOWN_SEC, "alice/rabbit_projectile"],
	]
	for pair in pairs:
		_expect(float(pair[0]) > 0.0 and float(pair[1]) > 0.0, "%s must declare positive total and initial cooldowns" % pair[2])
		_expect(float(pair[1]) <= float(pair[0]), "%s initial cooldown must not exceed total" % pair[2])


func _verify_molewang() -> void:
	var context := _stage2_context("molewang")
	var tunnel := Stage2MolewangState.new()
	tunnel.reset()
	tunnel.tunnel_cooldown = 0.0
	tunnel.spinning_claw_cooldown = 999.0
	_assert_card_ready(tunnel.get_hud_context(null, context), "tunnel_raid")
	# Tunnel Raid is an instant card: the production update owner starts it.
	var tunnel_result: Dictionary = tunnel.update(0.0, context, {})
	_record_activation(bool(tunnel_result.get("molewang_tunnel_triggered", false)) and tunnel.tunnel_active, "Molewang Tunnel Raid")
	_record_reload(tunnel.tunnel_cooldown, Stage2MolewangState.TUNNEL_COOLDOWN_SEC, "Molewang Tunnel Raid")
	_record_round_preserve(tunnel, "tunnel_cooldown", Stage2MolewangState.TUNNEL_COOLDOWN_SEC, "Molewang Tunnel Raid")
	_assert_snapshot_omits_gauge(tunnel.get_pressure_snapshot(context), "Molewang")

	var claw := Stage2MolewangState.new()
	claw.reset()
	claw.tunnel_cooldown = 999.0
	claw.spinning_claw_cooldown = 0.0
	_assert_card_ready(claw.get_hud_context(null, context), "spinning_claw")
	var claw_result: Dictionary = claw.register_boss_hit(Vector2(4.0, 8.0), context, {})
	_record_activation(bool(claw_result.get("molewang_spinning_claw_triggered", false)), "Molewang Spinning Claw")
	_record_reload(claw.spinning_claw_cooldown, Stage2MolewangState.SPINNING_CLAW_COOLDOWN_SEC, "Molewang Spinning Claw")
	_record_round_preserve(claw, "spinning_claw_cooldown", Stage2MolewangState.SPINNING_CLAW_COOLDOWN_SEC, "Molewang Spinning Claw")
	_expect(not claw_result.has("boss_special_gauge") and not claw_result.has("stage2_boss_gauge_gain"), "Molewang hit result must omit legacy gauge fields")


func _verify_arachne() -> void:
	var context := _stage2_context("arachne")
	var trap := Stage2ArachneState.new()
	trap.reset()
	trap.web_trap_cooldown = 0.0
	trap.web_rescue_cooldown = 999.0
	_assert_card_ready(trap.get_hud_context(null, context), "web_trap")
	var trap_result: Dictionary = trap.register_boss_hit(Vector2(4.0, 8.0), context, {})
	_record_activation(bool(trap_result.get("arachne_web_trap_triggered", false)), "Arachne Web Trap")
	_record_reload(trap.web_trap_cooldown, Stage2ArachneState.WEB_TRAP_COOLDOWN_SEC, "Arachne Web Trap")
	_record_round_preserve(trap, "web_trap_cooldown", Stage2ArachneState.WEB_TRAP_COOLDOWN_SEC, "Arachne Web Trap")
	_assert_snapshot_omits_gauge(trap.get_pressure_snapshot(context), "Arachne")

	var rescue := Stage2ArachneState.new()
	rescue.reset()
	rescue.web_trap_cooldown = 999.0
	rescue.web_rescue_cooldown = 0.0
	context["ball_pos"] = Vector2(380.0, 0.0)
	context["ball_vel"] = Vector2(0.0, -8.0)
	_assert_card_ready(rescue.get_hud_context(null, context), "web_rescue")
	var rescue_result: Dictionary = rescue.update(0.0, context, {})
	_record_activation(bool(rescue_result.get("skip_ball_motion_step", false)) and rescue.web_rescue_active, "Arachne Web Rescue")
	_record_reload(rescue.web_rescue_cooldown, Stage2ArachneState.WEB_RESCUE_COOLDOWN_SEC, "Arachne Web Rescue")
	_record_round_preserve(rescue, "web_rescue_cooldown", Stage2ArachneState.WEB_RESCUE_COOLDOWN_SEC, "Arachne Web Rescue")

	var rage := Stage2ArachneState.new()
	rage.reset()
	rage.handle_score_event("player", {"player_score": 4}, {})
	rage.reset_round()
	var rage_card := _find_card(rage.get_hud_context(null, context), "spider_rage")
	_record_activation(rage.rage_active, "Arachne Spider Rage")
	_record_reload(rage.rage_cooldown, Stage2ArachneState.RAGE_COOLDOWN_SEC, "Arachne Spider Rage")
	_record_round_preserve(rage, "rage_cooldown", Stage2ArachneState.RAGE_COOLDOWN_SEC, "Arachne Spider Rage")
	_record_locked_cooldown_card(rage_card, "spider_rage")


func _verify_teddy() -> void:
	var specs := [
		["cotton_throw", "cotton_throw_cooldown", Stage3TeddyState.COTTON_THROW_COOLDOWN_SEC, "teddy_cotton_throw_triggered"],
		["cotton_bomb", "cotton_bomb_cooldown", Stage3TeddyState.COTTON_BOMB_COOLDOWN_SEC, "teddy_cotton_bomb_triggered"],
		["deadly_hug", "deadly_hug_cooldown", Stage3TeddyState.DEADLY_HUG_COOLDOWN_SEC, "teddy_deadly_hug_triggered"],
		["heart_beam", "heart_beam_cooldown", Stage3TeddyState.HEART_BEAM_COOLDOWN_SEC, "teddy_heart_beam_triggered"],
	]
	for spec in specs:
		var state := Stage3TeddyState.new()
		state.reset()
		for cooldown_name in ["cotton_throw_cooldown", "cotton_bomb_cooldown", "deadly_hug_cooldown", "heart_beam_cooldown"]:
			state.set(cooldown_name, 999.0)
		state.set(str(spec[1]), 0.0)
		_assert_card_ready(state.get_hud_context(), str(spec[0]))
		var result: Dictionary = state.register_boss_hit(Vector2(4.0, 8.0), _stage3_context("teddy_bear"), {})
		_record_activation(bool(result.get(str(spec[3]), false)), "Teddy %s" % spec[0])
		_record_reload(float(state.get(str(spec[1]))), float(spec[2]), "Teddy %s" % spec[0])
		_record_round_preserve(state, str(spec[1]), float(spec[2]), "Teddy %s" % spec[0])
		_assert_snapshot_omits_gauge(state.get_snapshot(), "Teddy")


func _verify_alice() -> void:
	var specs := [
		["mirror_world", "mirror_cooldown", Stage3AliceState.MIRROR_COOLDOWN_SEC, "alice_mirror_triggered"],
		["size_shift", "size_shift_cooldown", Stage3AliceState.SIZE_SHIFT_COOLDOWN_SEC, "alice_size_shift_triggered"],
		["rabbit_projectile", "rabbit_cooldown", Stage3AliceState.RABBIT_COOLDOWN_SEC, "alice_rabbit_triggered"],
	]
	for spec in specs:
		var state := Stage3AliceState.new()
		state.reset()
		state.mirror_cooldown = 999.0
		state.size_shift_cooldown = 999.0
		state.rabbit_cooldown = 999.0
		state.set(str(spec[1]), 0.0)
		_assert_card_ready(state.get_hud_context(), str(spec[0]))
		if str(spec[0]) == "mirror_world":
			var update_result: Dictionary = state.update(0.0, _stage3_context("alice"), {})
			_record_activation(bool(update_result.get("stage3_alice_mirror_active", false)), "Alice %s" % spec[0])
		else:
			var result: Dictionary = state.register_boss_hit(Vector2(4.0, 8.0), _stage3_context("alice"), {})
			_record_activation(bool(result.get(str(spec[3]), false)), "Alice %s" % spec[0])
		_record_reload(float(state.get(str(spec[1]))), float(spec[2]), "Alice %s" % spec[0])
		_record_round_preserve(state, str(spec[1]), float(spec[2]), "Alice %s" % spec[0])
		_assert_snapshot_omits_gauge(state.get_snapshot(), "Alice")


func _verify_priority_and_router_compatibility() -> void:
	var teddy := Stage3TeddyState.new()
	teddy.reset()
	for cooldown_name in ["cotton_throw_cooldown", "cotton_bomb_cooldown", "deadly_hug_cooldown", "heart_beam_cooldown"]:
		teddy.set(cooldown_name, 0.0)
	var teddy_result: Dictionary = teddy.register_boss_hit(Vector2.ZERO, _stage3_context("teddy_bear"), {})
	_expect(_trigger_count(teddy_result, ["teddy_cotton_throw_triggered", "teddy_cotton_bomb_triggered", "teddy_deadly_hug_triggered", "teddy_heart_beam_triggered"]) == 1 and bool(teddy_result.get("teddy_cotton_throw_triggered", false)), "Teddy simultaneous-ready priority must be cotton_throw > cotton_bomb > deadly_hug > heart_beam")

	var alice := Stage3AliceState.new()
	alice.reset()
	alice.mirror_cooldown = 0.0
	alice.size_shift_cooldown = 0.0
	alice.rabbit_cooldown = 0.0
	var alice_update: Dictionary = alice.update(0.0, _stage3_context("alice"), {})
	_expect(bool(alice_update.get("stage3_alice_mirror_active", false)), "Alice simultaneous-ready update must auto-activate mirror world")
	var alice_hit_only := Stage3AliceState.new()
	alice_hit_only.mirror_cooldown = 999.0
	alice_hit_only.size_shift_cooldown = 0.0
	alice_hit_only.rabbit_cooldown = 0.0
	var alice_result: Dictionary = alice_hit_only.register_boss_hit(Vector2.ZERO, _stage3_context("alice"), {})
	_expect(_trigger_count(alice_result, ["alice_mirror_triggered", "alice_size_shift_triggered", "alice_rabbit_triggered"]) == 1 and bool(alice_result.get("alice_size_shift_triggered", false)), "Alice hit-only priority must remain size_shift > rabbit_projectile")

	var arachne := Stage2ArachneState.new()
	var arachne_context := _stage2_context("arachne")
	arachne_context["ball_pos"] = Vector2(380.0, 0.0)
	arachne_context["ball_vel"] = Vector2(0.0, -8.0)
	arachne.rage_triggered = true
	arachne.rage_cooldown = 0.0
	arachne.web_rescue_cooldown = 0.0
	var arachne_result: Dictionary = arachne.update(0.0, arachne_context, {})
	_expect(bool(arachne_result.get("arachne_spider_rage_triggered", false)) and arachne.rage_active and not arachne.web_rescue_active, "Arachne simultaneous-ready priority must start Spider Rage without also starting Web Rescue")

	var stage2_router := Stage2BossVariantState.new()
	stage2_router.update(0.0, _stage2_context("molewang"), {})
	_expect(is_zero_approx(stage2_router.get_boss_special_gauge()) and is_zero_approx(stage2_router.get_boss_gauge_max()) and is_zero_approx(stage2_router.get_boss_gauge_progress()), "Stage 2 converted variants must report zero through legacy gauge compatibility getters")
	var stage3_router := Stage3BossVariantState.new()
	stage3_router.update(0.0, _stage3_context("alice"), {})
	_expect(is_zero_approx(stage3_router.get_boss_gauge_progress()), "Stage 3 converted variants must report zero through the legacy gauge compatibility getter")


func _assert_card_ready(hud: Dictionary, skill_id: String) -> void:
	var cards: Array = hud.get("stage2_boss_skill_hud_skills", hud.get("stage3_boss_skill_hud_skills", []))
	var card := {}
	for value in cards:
		if value is Dictionary and str(value.get("id", "")) == skill_id:
			card = value
			break
	_expect(not card.is_empty(), "%s HUD card must exist" % skill_id)
	_expect(bool(card.get("ready", false)) and str(card.get("status", "")) == "ready" and is_equal_approx(float(card.get("progress", -1.0)), 1.0), "%s HUD card must publish its actual ready predicate" % skill_id)
	_expect(not card.has("activation_gauge") and not card.has("activation_gauge_max") and not card.has("activation_gauge_progress") and not card.has("activation_gauge_cost"), "%s HUD card must omit retired activation-gauge fields" % skill_id)
	_hud_cooldown_only_count += 1


func _find_card(hud: Dictionary, skill_id: String) -> Dictionary:
	var cards: Array = hud.get("stage2_boss_skill_hud_skills", hud.get("stage3_boss_skill_hud_skills", []))
	for value in cards:
		if value is Dictionary and str(value.get("id", "")) == skill_id:
			return value
	return {}


func _record_locked_cooldown_card(card: Dictionary, skill_id: String) -> void:
	_expect(not card.is_empty(), "%s HUD card must exist" % skill_id)
	_expect(str(card.get("cooldown_contract", "")) == "time" and float(card.get("cooldown_total", 0.0)) > 0.0, "%s must publish a positive cooldown-only rail while cast-active" % skill_id)
	_expect(bool(card.get("active", false)) and not bool(card.get("ready", true)) and str(card.get("status", "")) == "casting", "%s active cast must publish casting without a second ready trigger" % skill_id)
	_expect(not card.has("activation_gauge") and not card.has("activation_gauge_max") and not card.has("activation_gauge_progress") and not card.has("activation_gauge_cost"), "%s HUD card must omit retired activation-gauge fields" % skill_id)
	_hud_cooldown_only_count += 1


func _record_activation(triggered: bool, label: String) -> void:
	_expect(triggered, "%s must activate at zero cooldown without gauge or chance" % label)
	if triggered:
		_activation_count += 1


func _record_reload(actual: float, expected: float, label: String) -> void:
	_expect(is_equal_approx(actual, expected), "%s must reload %.2f seconds after cast" % [label, expected])
	if is_equal_approx(actual, expected):
		_reload_count += 1


func _record_round_preserve(state: Object, cooldown_name: String, total: float, label: String) -> void:
	var remaining := total * 0.5
	state.set(cooldown_name, remaining)
	state.reset_round()
	var preserved := is_equal_approx(float(state.get(cooldown_name)), remaining)
	_expect(preserved, "%s reset_round must preserve cooldown progress" % label)
	if preserved:
		_round_preserve_count += 1


func _assert_snapshot_omits_gauge(snapshot: Dictionary, label: String) -> void:
	_expect(not snapshot.has("boss_special_gauge") and not snapshot.has("boss_special_gauge_max"), "%s snapshots must omit legacy gauge keys so old saved keys are ignored" % label)


func _trigger_count(result: Dictionary, keys: Array) -> int:
	var count := 0
	for key in keys:
		if bool(result.get(key, false)):
			count += 1
	return count


func _stage2_context(variant_id: String) -> Dictionary:
	return {"current_stage": 2, "stage_boss_variant": variant_id, "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 360.0), "ball_vel": Vector2(4.0, -8.0), "boss_pos": Vector2(330.0, 25.0), "boss_paddle_width": 120.0, "boss_hitbox_height": 48.0, "player_pos": Vector2(302.5, 680.0), "player_paddle_size": Vector2(155.0, 50.0), "ball_size": 28.6, "dash_snapshot": {"active": false}}


func _stage3_context(variant_id: String) -> Dictionary:
	return {"current_stage": 3, "stage_boss_variant": variant_id, "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 360.0), "ball_vel": Vector2(4.0, -8.0), "boss_pos": Vector2(330.0, 25.0), "boss_paddle_width": 120.0, "boss_hitbox_height": 48.0, "player_pos": Vector2(302.5, 680.0), "player_paddle_size": Vector2(155.0, 50.0), "ball_size": 28.6, "playfield_size": Vector2(760.0, 750.0)}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
