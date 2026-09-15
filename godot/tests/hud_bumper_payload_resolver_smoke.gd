extends "res://tests/support/hud_bumper_test.gd"

func _init() -> void:
	for row in [["player_gauge", "boss"], ["player_dash", "boss"], ["boss_orb", "player"], ["skill_orb_0", "boss"]]:
		for hitter in ["player", "boss", ""]:
			var f := Fixture.new()
			f.drain()
			var result := f.resolve(row[0], hitter)
			var allowed: bool = hitter == row[1]
			expect(not result.applied.is_empty() == allowed, "%s/%s opponent rule" % [row[0], hitter])
			if row[0] == "player_gauge":
				expect(result.snapshot.has("special_gauge") == allowed, "gauge result owner boundary")
				expect(f.skill.cooldowns.is_empty() == allowed, "all cooldown reset")
			elif row[0] == "player_dash":
				expect((f.dash.token_state.dash_tokens == 2) == allowed, "player dash refill")
			elif row[0] == "boss_orb":
				expect((f.boss.boss_dash_tokens == 2) == allowed, "boss dash refill")
				expect(f.boss.boss_dash_charge_timer_frames == (0.0 if allowed else 123.0), "boss recharge timer")
			else:
				expect(f.skill.cooldowns.has("fireball") != allowed and f.skill.cooldowns.has("plasma"), "one skill only")
			print("PW3_PAYLOAD ", row[0], "/", hitter, " applied=", result.applied)
	var f := Fixture.new()
	for id in ["skill_orb_2", "skill_orb_99", "item_slot_0", "item_tray_cap_top", "boss_tray_cap_top"]:
		expect(f.resolve(id, "boss").applied.is_empty(), "empty/cap " + id)
	f.context.hud_locked_skill_slots = [0]
	expect(f.resolve("skill_orb_0", "boss").applied.is_empty(), "locked skill")
	f.context.erase("hud_locked_skill_slots")
	f.resolve("player_gauge", "boss", 1000)
	expect(f.resolve("player_gauge", "boss", 1499).applied.is_empty(), "499ms debounce")
	expect(not f.resolve("player_dash", "boss", 1499).applied.is_empty(), "independent obstacle debounce")
	expect(not f.resolve("player_gauge", "boss", 1500).applied.is_empty(), "500ms boundary")
	f.hits.reset()
	expect(f.hits.last_payload_msec.is_empty(), "reset clears debounce")

	# Actual runtime, slot controller, effect router and throw windup. No fake use_slot.
	for name in ["gauge_charge", "grenade"]:
		for hitter in ["player", "boss", ""]:
			var real := Fixture.new()
			real.owner.set("active_item_slots", [{}, real.item(name)])
			real.owner.set("special_gauge", 0.0)
			var result := real.resolve("item_slot_1", hitter)
			expect(result.applied.is_empty() and result.snapshot.is_empty(), name + "/" + hitter + " PW7 no item payload")
			expect(real.owner.get("active_item_slots") == [{}, real.item(name)], "PW7 inventory unchanged")
			if name == "gauge_charge":
				expect(float(real.owner.get("special_gauge")) == 0.0, "PW7 no instant gauge effect")
			else:
				expect(real.items.throw_controller.get_pending_throws().is_empty(), "PW7 no throw windup")
			expect(real.hits.last_payload_msec.is_empty(), "PW7 item does not debounce")
			print("PW7_ITEM ", name, "/", hitter, " applied=", result.applied)
			# The same real runtime remains usable through the ordinary item API.
			expect(real.items.use_slot(1, real.owner, real.registry), "manual item use remains available")
	var blocked := Fixture.new()
	blocked.round_state.waiting_for_serve = true
	blocked.owner.set("active_item_slots", [blocked.item("gauge_charge")])
	expect(blocked.resolve("item_slot_0", "boss").applied.is_empty(), "serve item face also has no payload")
	expect(blocked.hits.last_payload_msec.is_empty(), "item does not debounce")
	_test_character_and_form_owners()
	finish("hud_bumper_payload_resolver_smoke")

func _test_character_and_form_owners() -> void:
	for script in [preload("res://scripts/characters/smasher_skill_state.gd"), preload("res://scripts/characters/viper_skill_state.gd"),
		preload("res://scripts/characters/commando_skill_state.gd"), preload("res://scripts/characters/blacksmith_skill_state.gd")]:
		var state: Object = script.new()
		state.trigger_cooldown("a", 0, 30)
		state.trigger_cooldown("b", 0, 30)
		state.reset_slot_cooldown("a")
		expect(not state.cooldowns.has("a") and state.cooldowns.has("b"), "inherited per-skill API")
		state.reset_cooldowns()
		expect(state.cooldowns.is_empty(), "all-character cooldown API")
	var character := preload("res://scripts/characters/player_character_runtime.gd").new()
	for id in ["smasher", "viper", "soldier", "blacksmith", "optimus"]:
		expect(character.get_dash_state_key(id) == "smasher_dash_state", "common dash owner " + id)
	var f := Fixture.new()
	var nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd").new()
	nimbus.state = nimbus.Phase.FLY
	f.deps.smasher_nimbus_ride_state = nimbus
	f.skill.trigger_cooldown("plasma", 0, 30)
	expect(f.resolve("skill_orb_1", "boss").applied.is_empty() and f.skill.cooldowns.has("plasma"), "production Nimbus sealed slot")
	var mythic := preload("res://scripts/items/mythic_item_runtime.gd").new()
	mythic.horn_strawberry_horn_charge_state = preload("res://scripts/items/horn_strawberry_horn_charge_state.gd").new()
	mythic.horn_strawberry_field_state = preload("res://scripts/items/horn_strawberry_field_state.gd").new()
	mythic.horn_strawberry_eat_state = preload("res://scripts/items/horn_strawberry_eat_state.gd").new()
	mythic.horn_strawberry_bomb_state = preload("res://scripts/items/horn_strawberry_bomb_state.gd").new()
	mythic.odins_eye_dark_swamp_state = preload("res://scripts/items/odins_eye_dark_swamp_state.gd").new()
	f.deps.mythic_item_runtime = mythic
	f.context.hud_skill_form = "horn_strawberry"
	mythic.horn_strawberry_horn_charge_state.cooldown_sec = 20
	mythic.horn_strawberry_field_state.cooldown_sec = 10
	f.skill.trigger_cooldown("fireball", 0, 30)
	expect(f.resolve("skill_orb_0", "boss").applied == ["skill:horn_strawberry_horn_charge"], "visible Horn skill identity")
	expect(mythic.horn_strawberry_horn_charge_state.cooldown_sec == 0 and mythic.horn_strawberry_field_state.cooldown_sec == 10, "only Horn target reset")
	expect(f.skill.cooldowns.has("fireball"), "hidden normal slot unaffected")
	f.resolve("player_gauge", "boss")
	expect(mythic.horn_strawberry_field_state.cooldown_sec == 0, "gauge resets visible form cooldowns")
	f.hits.reset()
	f.context.hud_skill_form = "odins_eye"
	mythic.odins_eye_dark_swamp_state.cooldown_remaining_frames = 300
	expect(not f.resolve("skill_orb_0", "boss").applied.is_empty() and mythic.odins_eye_dark_swamp_state.cooldown_remaining_frames == 0, "Odin actual cooldown owner")
	f.hits.reset()
	f.context.hud_skill_form = "baekrin_mount"
	expect(f.resolve("skill_orb_0", "boss").applied.is_empty(), "Baekrin sealed sockets reflect only")
