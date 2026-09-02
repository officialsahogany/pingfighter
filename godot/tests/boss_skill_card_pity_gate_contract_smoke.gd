extends SceneTree

const Stage1DaljiCooldownState := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_cooldown_state.gd")
const Stage2CheongringwiState := preload("res://scripts/stages/stage2/stage2_boss_skill_state.gd")
const Stage3AliceState := preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd")
const Stage3TeddyBearState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")
const Stage7AkamuState := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Stage7AkamuCloneState := preload("res://scripts/stages/stage7/stage7_akamu_clone_state.gd")
const Stage7AkamuCloudState := preload("res://scripts/stages/stage7/stage7_akamu_cloud_state.gd")
const Stage7AkamuEscapeState := preload("res://scripts/stages/stage7/stage7_akamu_escape_state.gd")

const PITY_DISABLED_FIXTURE_ENV := "BOSS_SKILL_PITY_DISABLED_FIXTURE"
const SIMULATION_ATTEMPTS := 120000
const AKAMU_PITY_SPECS := [
	{"id": "escape", "chance": Stage7AkamuEscapeState.TRIGGER_CHANCE, "cost": Stage7AkamuEscapeState.GAUGE_COST, "activation_rng_calls": 0},
	{"id": "clone", "chance": Stage7AkamuCloneState.TRIGGER_CHANCE, "cost": Stage7AkamuCloneState.GAUGE_COST, "activation_rng_calls": 0},
	{"id": "cloud", "chance": Stage7AkamuCloudState.TRIGGER_CHANCE, "cost": Stage7AkamuCloudState.GAUGE_COST, "activation_rng_calls": 1},
]

var _failures: Array[String] = []
var _high_roll_seed := 0


class FakeBossStunState:
	extends RefCounted

	func get_status(target: String, status_id: String) -> Dictionary:
		if target == "boss" and status_id == "stun":
			return {"remaining_frames": 60.0}
		return {}


func _init() -> void:
	_find_high_roll_seed()
	_verify_converted_bosses_are_cooldown_only()
	_verify_akamu_declared_roster_and_caps()
	_verify_akamu_pity_contract()
	_verify_gate_absence_keeps_existing_payloads()
	_verify_akamu_balance_simulation()
	if _failures.is_empty():
		print("[BossSkillCooldownOnlyExclusion] BOSSES=2 SKILLS=7 GAUGE=false ACTIVATION_ROLL=false PRIORITY_SINGLE_CAST=true")
		print("[BossSkillPityGate] AKAMU=escape,clone,cloud ELIGIBLE_ONLY=true ROUND_PRESERVE=true FULL_RESET_CLEAR=true")
		print("[BossSkillPityGate] NEGATIVE_FIXTURE_ENV=%s" % PITY_DISABLED_FIXTURE_ENV)
		print("boss_skill_card_pity_gate_contract_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_converted_bosses_are_cooldown_only() -> void:
	var teddy := Stage3TeddyBearState.new()
	teddy.reset()
	for cooldown_name in ["cotton_throw_cooldown", "cotton_bomb_cooldown", "deadly_hug_cooldown", "heart_beam_cooldown"]:
		teddy.set(cooldown_name, 0.0)
	var teddy_cards := _card_map(teddy.get_hud_context())
	_expect(_only_ready(teddy_cards, "cotton_throw"), "Teddy cards must publish the production cotton-throw-first priority")
	_assert_cooldown_only_cards(teddy_cards, ["cotton_throw", "cotton_bomb", "deadly_hug", "heart_beam"])
	var teddy_hit: Dictionary = teddy.register_boss_hit(Vector2(4.0, 8.0), _teddy_context(), {})
	_expect(bool(teddy_hit.get("teddy_cotton_throw_triggered", false)), "Teddy zero-cooldown hit must activate without a probability gate")
	_expect(_activation_count(teddy_hit, "teddy_bear") == 1, "Teddy one hit must activate exactly one priority skill")
	_expect(is_equal_approx(teddy.cotton_throw_cooldown, Stage3TeddyBearState.COTTON_THROW_COOLDOWN_SEC), "Teddy activation must reload its cooldown")
	_expect(not teddy_hit.has("boss_special_gauge") and not teddy.get_snapshot().has("boss_special_gauge"), "Teddy results and snapshots must omit the retired gauge")

	var alice := Stage3AliceState.new()
	alice.reset()
	alice.mirror_cooldown = 0.0
	alice.size_shift_cooldown = 0.0
	alice.rabbit_cooldown = 0.0
	var alice_cards := _card_map(alice.get_hud_context())
	_expect(bool((alice_cards.get("mirror_world", {}) as Dictionary).get("ready", false)), "Alice mirror card must publish its automatic cooldown boundary")
	_expect(bool((alice_cards.get("size_shift", {}) as Dictionary).get("ready", false)), "Alice size-shift card must retain the independent boss-hit priority")
	_assert_cooldown_only_cards(alice_cards, ["mirror_world", "size_shift", "rabbit_projectile"])
	var alice_update: Dictionary = alice.update(0.0, _alice_context(), {})
	_expect(bool(alice_update.get("stage3_alice_mirror_active", false)), "Alice zero-cooldown update must activate without a probability gate")
	_expect(is_equal_approx(alice.mirror_cooldown, Stage3AliceState.MIRROR_COOLDOWN_SEC), "Alice activation must reload its cooldown")
	_expect(not alice_update.has("boss_special_gauge") and not alice.get_snapshot().has("boss_special_gauge"), "Alice results and snapshots must omit the retired gauge")


func _verify_akamu_declared_roster_and_caps() -> void:
	_expect(AKAMU_PITY_SPECS.size() == 3, "Akamu pity roster must contain escape, clone, and cloud")
	for spec_value in AKAMU_PITY_SPECS:
		var spec: Dictionary = spec_value
		var chance := float(spec.get("chance", 0.0))
		var failures_to_cap := _failures_to_reach_cap(chance)
		_expect(chance * float(failures_to_cap) < 1.0, "%s cap must not arrive early" % spec.get("id", ""))
		_expect(chance * float(failures_to_cap + 1) >= 1.0, "%s cap must derive from base probability" % spec.get("id", ""))
		print("[BossSkillPityCap] skill=%s base=%.2f failures_to_probability_one=%d max_eligible_rolls_to_activation=%d" % [spec.get("id", ""), chance, failures_to_cap, failures_to_cap + 1])


func _verify_akamu_pity_contract() -> void:
	for spec_value in AKAMU_PITY_SPECS:
		var spec: Dictionary = spec_value
		var owner := _new_akamu_owner(str(spec.get("id", "")))
		_verify_ineligible_akamu_attempts_do_not_count(owner, spec)
		owner = _new_akamu_owner(str(spec.get("id", "")))
		_verify_akamu_upper_bound(owner, spec)
		owner = _new_akamu_owner(str(spec.get("id", "")))
		owner.pity_failures = 2
		var forced_rng := RandomNumberGenerator.new()
		forced_rng.seed = 80421
		var expected_rng := RandomNumberGenerator.new()
		expected_rng.seed = 80421
		var forced_started := _attempt_akamu(owner, spec, forced_rng, true)
		_expect(forced_started and owner.pity_failures == 0, "Akamu %s forced activation must start and reset pity" % spec.get("id", ""))
		for _call in range(int(spec.get("activation_rng_calls", 0))):
			expected_rng.randi_range(int(Stage7AkamuCloudState.COOLDOWN_MIN_SEC * 1000.0), int(Stage7AkamuCloudState.COOLDOWN_MAX_SEC * 1000.0))
		_expect(int(forced_rng.state) == int(expected_rng.state), "Akamu %s forced activation must retain established RNG calls" % spec.get("id", ""))

	var aggregate := Stage7AkamuState.new()
	aggregate.reset()
	var escape_owner: Object = aggregate.get("_escape_state")
	var clone_owner: Object = aggregate.get("_clone_state")
	var cloud_owner: Object = aggregate.get("_cloud_state")
	escape_owner.pity_failures = 2
	clone_owner.pity_failures = 3
	cloud_owner.pity_failures = 4
	clone_owner.set_cooldown_remaining(3.25)
	cloud_owner.set_cooldown_remaining(7.5, 12.5)
	aggregate.reset_round()
	_expect(escape_owner.pity_failures == 2 and clone_owner.pity_failures == 3 and cloud_owner.pity_failures == 4, "Akamu pity counters must survive reset_round")
	_expect(is_equal_approx(float(clone_owner.cooldown_remaining_sec), 3.25) and is_equal_approx(float(cloud_owner.cooldown_remaining_sec), 7.5), "Akamu reset_round must preserve cooldown progress")
	aggregate.reset()
	_expect(escape_owner.pity_failures == 0 and clone_owner.pity_failures == 0 and cloud_owner.pity_failures == 0, "Akamu full reset must clear pity counters")


func _verify_ineligible_akamu_attempts_do_not_count(owner: Object, spec: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11603
	var rng_before := int(rng.state)
	_expect(not _attempt_akamu(owner, spec, rng, false, float(spec.get("cost", 0.0)) - 1.0), "Akamu gauge shortage must not activate")
	_expect(owner.pity_failures == 0 and int(rng.state) == rng_before, "Akamu gauge shortage must not count or consume RNG")
	owner = _new_akamu_owner(str(spec.get("id", "")))
	rng_before = int(rng.state)
	_expect(not _attempt_akamu(owner, spec, rng, false, float(spec.get("cost", 0.0)), true), "Akamu exclusion gate must not activate")
	_expect(owner.pity_failures == 0 and int(rng.state) == rng_before, "Akamu exclusion gate must not count or consume RNG")


func _verify_akamu_upper_bound(owner: Object, spec: Dictionary) -> void:
	var failures_to_cap := _failures_to_reach_cap(float(spec.get("chance", 0.0)))
	var fixture_disabled := OS.get_environment(PITY_DISABLED_FIXTURE_ENV) == "1"
	for attempt in range(failures_to_cap + 1):
		if fixture_disabled:
			owner.pity_failures = 0
		var rng := RandomNumberGenerator.new()
		rng.seed = _high_roll_seed
		var started := _attempt_akamu(owner, spec, rng)
		if attempt < failures_to_cap:
			_expect(not started, "Akamu %s must remain below its pity cap" % spec.get("id", ""))
		else:
			_expect(started, "Akamu %s must activate at its derived pity cap" % spec.get("id", ""))


func _new_akamu_owner(skill_id: String) -> Object:
	var owner: Object
	match skill_id:
		"escape": owner = Stage7AkamuEscapeState.new()
		"clone": owner = Stage7AkamuCloneState.new()
		"cloud": owner = Stage7AkamuCloudState.new()
	owner.reset_full()
	if owner.has_method("set_cooldown_remaining"):
		owner.set_cooldown_remaining(0.0)
	return owner


func _attempt_akamu(owner: Object, spec: Dictionary, rng: RandomNumberGenerator, force_roll: bool = false, boss_gauge: float = -1.0, blocked: bool = false) -> bool:
	var skill_id := str(spec.get("id", ""))
	var available_gauge := float(spec.get("cost", 0.0)) if boss_gauge < 0.0 else boss_gauge
	match skill_id:
		"escape":
			if force_roll:
				return not owner.try_start(_akamu_context(), {}, {"stun_active": true, "stun_remaining_sec": 1.0, "net_trapped": false}, true, available_gauge, blocked).is_empty()
			owner.clear_round_transients()
			return not owner.update_trigger(0.0, _akamu_context(), {"status_effect_state": FakeBossStunState.new()}, available_gauge, blocked, 0.0, rng).is_empty()
		"clone": return owner.try_start_cast(_akamu_context(), available_gauge, force_roll, force_roll, "pity_contract", force_roll, blocked, rng)
		"cloud": return not owner.try_start(_akamu_context(), available_gauge, force_roll, force_roll, force_roll, blocked, rng).is_empty()
	return false


func _verify_gate_absence_keeps_existing_payloads() -> void:
	var cards: Array = Stage1DaljiCooldownState.new().get_hud_context().get("stage1_dalji_boss_skill_hud_skills", [])
	var cheongringwi := Stage2CheongringwiState.new()
	cheongringwi.reset()
	cards.append_array(cheongringwi.get_hud_context(null, {}).get("stage2_boss_skill_hud_skills", []))
	for value in cards:
		var card: Dictionary = value if value is Dictionary else {}
		_expect(not card.has("activation_gauge_current") and not card.has("activation_gauge_cost"), "%s gate-free baseline must preserve its schema" % card.get("id", ""))
		_expect(float(card.get("progress", -1.0)) >= 0.0, "%s gate-free baseline must retain progress" % card.get("id", ""))


func _verify_akamu_balance_simulation() -> void:
	for spec_value in AKAMU_PITY_SPECS:
		var spec: Dictionary = spec_value
		var legacy := _simulate_akamu_attempts(spec, true)
		var revised := _simulate_akamu_attempts(spec, false)
		_expect(float(revised.get("mean", 0.0)) < float(legacy.get("mean", 0.0)), "Akamu %s pity must improve mean interval" % spec.get("id", ""))
		_expect(int(revised.get("p99", 0)) < int(legacy.get("p99", 0)), "Akamu %s pity must reduce p99" % spec.get("id", ""))
		_expect(int(revised.get("max", 0)) <= _failures_to_reach_cap(float(spec.get("chance", 0.0))) + 1, "Akamu %s pity must enforce its maximum" % spec.get("id", ""))


func _simulate_akamu_attempts(spec: Dictionary, erase_pity_each_attempt: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 731942 + str(spec.get("id", "")).hash()
	var pity_failures := 0
	var intervals: Array[int] = []
	var attempts_since_activation := 0
	for _attempt in range(SIMULATION_ATTEMPTS):
		if erase_pity_each_attempt:
			pity_failures = 0
		attempts_since_activation += 1
		var chance := minf(1.0, float(spec.get("chance", 0.0)) * (1.0 + float(pity_failures)))
		if rng.randf() > chance:
			pity_failures += 1
			continue
		intervals.append(attempts_since_activation)
		attempts_since_activation = 0
		pity_failures = 0
		if str(spec.get("id", "")) == "cloud":
			rng.randi_range(int(Stage7AkamuCloudState.COOLDOWN_MIN_SEC * 1000.0), int(Stage7AkamuCloudState.COOLDOWN_MAX_SEC * 1000.0))
	intervals.sort()
	var total := 0.0
	for interval in intervals:
		total += float(interval)
	return {"mean": total / maxf(1.0, float(intervals.size())), "p99": intervals[int(floor(float(intervals.size() - 1) * 0.99))] if not intervals.is_empty() else 0, "max": intervals[-1] if not intervals.is_empty() else 0}


func _find_high_roll_seed() -> void:
	for candidate in range(1, 100000):
		var probe := RandomNumberGenerator.new()
		probe.seed = candidate
		if probe.randf() > 0.999:
			_high_roll_seed = candidate
			return
	_expect(false, "fixture must find a deterministic high roll")


func _failures_to_reach_cap(base_chance: float) -> int:
	return maxi(0, int(ceil(1.0 / base_chance)) - 1)


func _card_map(hud: Dictionary) -> Dictionary:
	var result := {}
	for value in hud.get("stage3_boss_skill_hud_skills", []):
		if value is Dictionary:
			result[str(value.get("id", ""))] = value
	return result


func _only_ready(cards: Dictionary, expected_id: String) -> bool:
	for skill_id in cards:
		if bool((cards[skill_id] as Dictionary).get("ready", false)) != (skill_id == expected_id):
			return false
	return true


func _assert_cooldown_only_cards(cards: Dictionary, ids: Array) -> void:
	for skill_id in ids:
		var card: Dictionary = cards.get(skill_id, {})
		_expect(not card.has("activation_gauge") and not card.has("activation_gauge_max") and not card.has("activation_gauge_progress"), "%s must omit activation-gauge fields" % skill_id)


func _activation_count(result: Dictionary, boss_id: String) -> int:
	var keys := ["teddy_cotton_throw_triggered", "teddy_cotton_bomb_triggered", "teddy_deadly_hug_triggered", "teddy_heart_beam_triggered"] if boss_id == "teddy_bear" else ["alice_mirror_triggered", "alice_size_shift_triggered", "alice_rabbit_triggered"]
	var count := 0
	for key in keys:
		if bool(result.get(key, false)):
			count += 1
	return count


func _teddy_context() -> Dictionary:
	return {"current_stage": 3, "stage_boss_variant": "teddy_bear", "ball_pos": Vector2(380.0, 360.0), "boss_pos": Vector2(330.0, 25.0)}


func _alice_context() -> Dictionary:
	return {
		"current_stage": 3,
		"stage_boss_variant": "alice",
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 360.0),
		"boss_pos": Vector2(330.0, 25.0),
		"playfield_size": Vector2(760.0, 750.0),
	}


func _akamu_context() -> Dictionary:
	return {"current_stage": 7, "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 350.0), "ball_vel": Vector2(4.0, -8.0), "boss_pos": Vector2(320.0, 20.0), "boss_paddle_width": 120.0, "boss_hitbox_height": 40.0, "player_pos": Vector2(320.0, 680.0)}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
