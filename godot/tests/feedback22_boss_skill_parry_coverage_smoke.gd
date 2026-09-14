extends SceneTree

const PododaejangCooldownState := preload(
	"res://scripts/stages/stage1/stage1_pododaejang_boss_skill_cooldown_state.gd"
)
const ArachneBossState := preload("res://scripts/stages/stage2/stage2_arachne_boss_state.gd")
const MolewangBossState := preload("res://scripts/stages/stage2/stage2_molewang_boss_state.gd")
const AliceBossState := preload("res://scripts/stages/stage3/stage3_alice_boss_state.gd")
const TeddyBossState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")
const TetriserTetrominoState := preload(
	"res://scripts/stages/stage6/stage6_tetriser_tetromino_state.gd"
)
const AkamuState := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const AkamuCloudState := preload("res://scripts/stages/stage7/stage7_akamu_cloud_state.gd")
const MinotaurState := preload("res://scripts/stages/stage8/stage8_minotaur_state.gd")

var failures: Array[String] = []


class FakeParryRuntime:
	extends RefCounted

	var active := false
	var calls: Array[Dictionary] = []

	func try_parry_perk_fusion_boss_skill(
		skill_id: String,
		skill_label: String,
		impact_pos: Vector2
	) -> Dictionary:
		calls.append({"id": skill_id, "label": skill_label, "pos": impact_pos})
		return {"parried": active}


func _init() -> void:
	_verify_pododaejang()
	_verify_arachne()
	_verify_molewang()
	_verify_alice()
	_verify_teddy()
	_verify_tetriser()
	_verify_akamu()
	_verify_minotaur_placeholder_exclusion()
	if failures.is_empty():
		print("feedback22_boss_skill_parry_coverage_smoke: ok")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _verify_pododaejang() -> void:
	_expect(PododaejangCooldownState.PARRY_ELIGIBLE_SKILL_IDS == ["arrest_rope"], "Pododaejang must gate only Arrest Rope")
	_expect(PododaejangCooldownState.PARRY_EXCLUDED_SKILL_IDS == ["patrol_guards"], "Pododaejang summon exclusion must stay explicit")
	var off_runtime := FakeParryRuntime.new()
	var off_state := PododaejangCooldownState.new()
	_prime_pododaejang_rope(off_state)
	_expect(off_state.consume_on_hit("arrest_rope", _stage1_context(), {"runtime_perk_state": off_runtime}), "Pododaejang gate OFF must preserve Arrest Rope activation")
	_expect(_last_call_id(off_runtime) == "arrest_rope", "Pododaejang production hit must reach the canonical parry id")
	_expect(_last_call_label(off_runtime) == "포승줄", "Pododaejang parry must reuse the canonical Korean label")
	var on_runtime := FakeParryRuntime.new()
	on_runtime.active = true
	var on_state := PododaejangCooldownState.new()
	_prime_pododaejang_rope(on_state)
	_expect(not on_state.consume_on_hit("arrest_rope", _stage1_context(), {"runtime_perk_state": on_runtime}), "Pododaejang gate ON must suppress Arrest Rope")
	_expect(not on_state.is_ready("arrest_rope"), "parried Arrest Rope must consume its ready use")


func _prime_pododaejang_rope(state: Object) -> void:
	var runtime: Dictionary = state.skill_runtime.get("arrest_rope", {})
	runtime["ready"] = true
	runtime["timer"] = PododaejangCooldownState.ARREST_ROPE_COOLDOWN_FRAMES
	state.skill_runtime["arrest_rope"] = runtime


func _verify_arachne() -> void:
	_expect(ArachneBossState.PARRY_ELIGIBLE_SKILL_IDS == ["web_rescue"], "Arachne must gate only Web Rescue")
	_expect(ArachneBossState.PARRY_EXCLUDED_SKILL_IDS == ["web_trap", "spider_rage"], "Arachne installation and persistent-rage exclusions must stay explicit")
	var off_runtime := FakeParryRuntime.new()
	var off_state := ArachneBossState.new()
	off_state.web_rescue_cooldown = 0.0
	var off_result: Dictionary = off_state.update(0.0, _arachne_context(), {"runtime_perk_state": off_runtime})
	_expect(bool(off_result.get("arachne_web_rescue_guarded", false)) and off_state.web_rescue_active, "Arachne gate OFF must preserve Web Rescue capture")
	_expect(_last_call_label(off_runtime) == "실공묶기", "Arachne parry must reuse the canonical Korean label")
	var on_runtime := FakeParryRuntime.new()
	on_runtime.active = true
	var on_state := ArachneBossState.new()
	on_state.web_rescue_cooldown = 0.0
	var on_result: Dictionary = on_state.update(0.0, _arachne_context(), {"runtime_perk_state": on_runtime})
	_expect(bool(on_result.get("arachne_web_rescue_parried", false)), "Arachne gate ON must report the production Web Rescue parry")
	_expect(not on_state.web_rescue_active and is_equal_approx(on_state.web_rescue_cooldown, ArachneBossState.WEB_RESCUE_COOLDOWN_SEC), "parried Web Rescue must consume cooldown without capture state")


func _verify_molewang() -> void:
	_expect(MolewangBossState.PARRY_ELIGIBLE_SKILL_IDS == ["tunnel_raid", "spinning_claw"], "Molewang direct attacks must remain parry-eligible")
	_expect(MolewangBossState.PARRY_EXCLUDED_SKILL_IDS == ["friend_moles"], "Molewang persistent summon exclusion must stay explicit")
	_verify_molewang_skill("tunnel_raid", false)
	_verify_molewang_skill("tunnel_raid", true)
	_verify_molewang_skill("spinning_claw", false)
	_verify_molewang_skill("spinning_claw", true)


func _verify_molewang_skill(skill_id: String, parry_active: bool) -> void:
	var runtime := FakeParryRuntime.new()
	runtime.active = parry_active
	var state := MolewangBossState.new()
	state.tunnel_cooldown = 0.0 if skill_id == "tunnel_raid" else 99.0
	state.spinning_claw_cooldown = 0.0 if skill_id == "spinning_claw" else 99.0
	var deps := {"runtime_perk_state": runtime}
	# Tunnel Raid auto-starts from the production update owner; Spinning Claw
	# still belongs to the boss contact. Each parry seal drives its real owner.
	var result: Dictionary = (
		state.update(0.0, _molewang_context(), deps)
		if skill_id == "tunnel_raid"
		else state.register_boss_hit(Vector2(4.0, -8.0), _molewang_context(), deps)
	)
	_expect(_last_call_label(runtime) == ({"tunnel_raid": "땅굴파기", "spinning_claw": "할퀴기"}.get(skill_id, "")), "Molewang parry label must match the production card for %s" % skill_id)
	if parry_active:
		_expect(str(result.get("molewang_parried_skill_id", "")) == skill_id, "Molewang gate ON must suppress %s" % skill_id)
		_expect(not state.tunnel_active and state.spinning_claw_timer <= 0.0, "parried Molewang attack must leave no skill FX state")
		if skill_id == "tunnel_raid":
			_expect(is_equal_approx(state.tunnel_cooldown, MolewangBossState.TUNNEL_COOLDOWN_SEC), "parried auto Tunnel Raid must consume its 25-second reload instead of retrying next frame")
	else:
		var trigger_key := "molewang_tunnel_triggered" if skill_id == "tunnel_raid" else "molewang_spinning_claw_triggered"
		_expect(bool(result.get(trigger_key, false)), "Molewang gate OFF must preserve %s" % skill_id)


func _verify_alice() -> void:
	_expect(AliceBossState.PARRY_ELIGIBLE_SKILL_IDS == ["size_shift"], "Alice must gate only Size Shift")
	_expect(AliceBossState.PARRY_EXCLUDED_SKILL_IDS == ["mirror_world", "rabbit_projectile"], "Alice field and summon exclusions must stay explicit")
	for parry_active in [false, true]:
		var runtime := FakeParryRuntime.new()
		runtime.active = parry_active
		var state := AliceBossState.new()
		state.size_shift_cooldown = 0.0
		state.rabbit_cooldown = 99.0
		var result: Dictionary = state.register_boss_hit(Vector2.ZERO, _alice_context(), {"runtime_perk_state": runtime})
		_expect(_last_call_label(runtime) == "여의변화", "Alice parry must reuse the canonical Korean label")
		if parry_active:
			_expect(str(result.get("alice_parried_skill_id", "")) == "size_shift", "Alice gate ON must suppress Size Shift")
			_expect(not state.size_shift_active and is_equal_approx(state.size_shift_cooldown, AliceBossState.SIZE_SHIFT_COOLDOWN_SEC), "parried Size Shift must consume cooldown without changing ball size")
		else:
			_expect(bool(result.get("alice_size_shift_triggered", false)) and state.size_shift_active, "Alice gate OFF must preserve Size Shift")


func _verify_teddy() -> void:
	_expect(TeddyBossState.PARRY_ELIGIBLE_SKILL_IDS == ["cotton_throw", "deadly_hug", "heart_beam"], "Teddy direct attacks must remain parry-eligible")
	_expect(TeddyBossState.PARRY_EXCLUDED_SKILL_IDS == ["cotton_bomb"], "Teddy installed-bomb exclusion must stay explicit")
	for skill_id in TeddyBossState.PARRY_ELIGIBLE_SKILL_IDS:
		_verify_teddy_skill(skill_id, false)
		_verify_teddy_skill(skill_id, true)


func _verify_teddy_skill(skill_id: String, parry_active: bool) -> void:
	var runtime := FakeParryRuntime.new()
	runtime.active = parry_active
	var state := TeddyBossState.new()
	state.cotton_throw_cooldown = 0.0 if skill_id == "cotton_throw" else 99.0
	state.cotton_bomb_cooldown = 99.0
	state.deadly_hug_cooldown = 0.0 if skill_id == "deadly_hug" else 99.0
	state.heart_beam_cooldown = 0.0 if skill_id == "heart_beam" else 99.0
	var result: Dictionary = state.register_boss_hit(Vector2.ZERO, _teddy_context(), {"runtime_perk_state": runtime})
	_expect(_last_call_label(runtime) == ({"cotton_throw": "면운산화", "deadly_hug": "사혼포옹", "heart_beam": "심광충파"}.get(skill_id, "")), "Teddy parry label must match the production card for %s" % skill_id)
	if parry_active:
		_expect(str(result.get("teddy_parried_skill_id", "")) == skill_id, "Teddy gate ON must suppress %s" % skill_id)
		_expect(state.cotton_throw_windup <= 0.0 and not state.deadly_hug_rush_active and state.heart_projectile.is_empty(), "parried Teddy attack must leave no skill FX state")
	else:
		var trigger_key: String = str({
			"cotton_throw": "teddy_cotton_throw_triggered",
			"deadly_hug": "teddy_deadly_hug_triggered",
			"heart_beam": "teddy_heart_beam_triggered",
		}.get(skill_id, ""))
		_expect(bool(result.get(trigger_key, false)), "Teddy gate OFF must preserve %s" % skill_id)


func _verify_tetriser() -> void:
	_expect(TetriserTetrominoState.PARRY_ELIGIBLE_SKILL_IDS == ["stage6_tetro_drop"], "Tetriser must gate only falling tetromino attacks")
	_expect(TetriserTetrominoState.PARRY_EXCLUDED_SKILL_IDS == ["stage6_guard", "stage6_wall", "stage6_super"], "Tetriser structure and transformation exclusions must stay explicit")
	for parry_active in [false, true]:
		var runtime := FakeParryRuntime.new()
		runtime.active = parry_active
		var state := TetriserTetrominoState.new()
		state.debug_set_timer(0.0)
		var spend: float = state.update_scheduler(0.0, _stage6_context(), 100.0, false, {"runtime_perk_state": runtime})
		_expect(_last_call_label(runtime) == "낙하 테트로", "Tetriser parry must reuse the canonical Korean label")
		_expect(is_equal_approx(spend, TetriserTetrominoState.GAUGE_COST), "Tetriser activation must consume the same gauge with gate OFF or ON")
		_expect(state.get_count() == (0 if parry_active else 1), "Tetriser gate must suppress only the falling block spawn")


func _verify_akamu() -> void:
	_expect(AkamuState.PARRY_ELIGIBLE_SKILL_IDS == ["stage7_shuriken", "stage7_cloud"], "Akamu direct skills must remain parry-eligible")
	_expect(AkamuState.PARRY_EXCLUDED_SKILL_IDS == ["stage7_clone", "stage7_superspeed"], "Akamu summon and transformation exclusions must stay explicit")
	for parry_active in [false, true]:
		var runtime := FakeParryRuntime.new()
		runtime.active = parry_active
		var shuriken_state := AkamuState.new()
		shuriken_state.boss_special_gauge = 100.0
		shuriken_state.debug_set_shuriken_cooldown_remaining(0.0, 8.0)
		shuriken_state.call("_update_shuriken_scheduler", 0.0, _stage7_context(), {"runtime_perk_state": runtime})
		var shuriken_snapshot: Dictionary = shuriken_state.debug_get_shuriken_snapshot()
		_expect(_last_call_label(runtime) == "표창", "Akamu Shuriken parry must reuse the production card label")
		_expect(is_equal_approx(shuriken_state.boss_special_gauge, 70.0), "Akamu Shuriken must consume gauge with gate OFF or ON")
		_expect(bool(shuriken_snapshot.get("casting", false)) != parry_active, "Akamu gate must suppress only Shuriken cast state")
		if parry_active:
			_expect(float(shuriken_snapshot.get("cooldown_remaining_sec", 0.0)) > 0.0, "parried Shuriken must arm cooldown")

		var cloud_runtime := FakeParryRuntime.new()
		cloud_runtime.active = parry_active
		var cloud_state := AkamuState.new()
		cloud_state.boss_special_gauge = 200.0
		cloud_state.debug_set_cloud_cooldown_remaining(0.0, 8.0)
		var cloud_started: bool = cloud_state.call("_try_start_cloud", _stage7_context(), {"runtime_perk_state": cloud_runtime}, true, false, "feedback22", true)
		var cloud_snapshot: Dictionary = cloud_state.debug_get_cloud_snapshot()
		_expect(_last_call_label(cloud_runtime) == "구름장막", "Akamu Cloud Veil parry must reuse the canonical Korean label")
		_expect(is_equal_approx(cloud_state.boss_special_gauge, 200.0 - AkamuCloudState.GAUGE_COST), "Akamu Cloud Veil must consume gauge with gate OFF or ON")
		_expect(cloud_started != parry_active, "Akamu gate must suppress only Cloud Veil active state")
		_expect(bool(cloud_snapshot.get("dash_active", false)) != parry_active, "parried Cloud Veil must leave no dash FX state")


func _verify_minotaur_placeholder_exclusion() -> void:
	_expect(MinotaurState.PARRY_ELIGIBLE_SKILL_IDS.is_empty(), "Minotaur must not invent a parryable activation before its skill exists")
	_expect(MinotaurState.PARRY_EXCLUDED_SKILL_IDS == ["stage8_earthquake"], "Minotaur Earthquake placeholder exclusion must stay explicit")
	var runtime := FakeParryRuntime.new()
	runtime.active = true
	var state := MinotaurState.new()
	state.boss_special_gauge = MinotaurState.EARTHQUAKE_GAUGE_COST
	_expect(not bool(state.call("_try_start_earthquake", {"current_stage": 8}, {"runtime_perk_state": runtime})), "Minotaur placeholder must remain inert")
	_expect(runtime.calls.is_empty(), "excluded Minotaur placeholder must never reach the parry gate")


func _stage1_context() -> Dictionary:
	return {"current_stage": 1, "stage1_boss_variant": "podo", "boss_pos": Vector2(330.0, 25.0)}


func _arachne_context() -> Dictionary:
	return {
		"current_stage": 2,
		"stage_boss_variant": "arachne",
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 10.0),
		"ball_vel": Vector2(0.0, -5.0),
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 130.0,
		"boss_hitbox_height": 52.0,
	}


func _molewang_context() -> Dictionary:
	return {
		"current_stage": 2,
		"stage_boss_variant": "molewang",
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 80.0),
		"ball_size": 28.6,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
	}


func _alice_context() -> Dictionary:
	return {
		"current_stage": 3,
		"stage_boss_variant": "alice",
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 400.0),
		"ball_size": 28.6,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
	}


func _teddy_context() -> Dictionary:
	var context := _alice_context()
	context["stage_boss_variant"] = "teddy_bear"
	context["player_pos"] = Vector2(302.5, 680.0)
	context["player_paddle_size"] = Vector2(155.0, 50.0)
	return context


func _stage6_context() -> Dictionary:
	return {
		"current_stage": 6,
		"ball_active": true,
		"waiting_for_serve": false,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
	}


func _stage7_context() -> Dictionary:
	return {
		"current_stage": 7,
		"ball_active": true,
		"waiting_for_serve": false,
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_paddle_width": 100.0,
		"boss_hitbox_height": 40.0,
		"player_pos": Vector2(302.5, 680.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"ball_pos": Vector2(380.0, 400.0),
		"ball_vel": Vector2(5.0, -8.0),
	}


func _last_call_id(runtime: FakeParryRuntime) -> String:
	return "" if runtime.calls.is_empty() else str(runtime.calls.back().get("id", ""))


func _last_call_label(runtime: FakeParryRuntime) -> String:
	return "" if runtime.calls.is_empty() else str(runtime.calls.back().get("label", ""))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
