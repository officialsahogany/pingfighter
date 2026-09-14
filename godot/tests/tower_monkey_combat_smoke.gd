extends SceneTree
# expect-zero-object-leaks

const Fixture := preload("res://tests/support/tower_monkey_combat_test_fixture.gd")
const Catalog := preload("res://scripts/tower_ascent/tower_event_encounter_catalog.gd")
const Identity := preload("res://scripts/tower_ascent/tower_monkey_combat_identity.gd")
const Art := preload("res://scripts/tower_ascent/tower_monkey_combat_art.gd")
const State := preload("res://scripts/tower_ascent/tower_monkey_combat_state.gd")
const Assets := preload("res://scripts/stages/stage2/stage2_pillar_assets.gd")
const Background := preload("res://scripts/stages/stage2/stage2_pillar_background.gd")
const Banana := preload("res://scripts/stages/stage2/stage2_monkey_banana_event.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Driver := preload("res://scripts/core/battle_scene_match_flow_driver.gd")
const BallDeps := preload("res://scripts/ball/ball_dependency_context.gd")
const EffectsDeps := preload("res://scripts/core/battle_update_effects_deps_builder.gd")
const DrawDeps := preload("res://scripts/core/battle_draw_scene_context.gd")
const Motion := preload("res://scripts/ball/ball_frame_motion_controller.gd")
const MotionEvents := preload("res://scripts/ball/ball_motion_event_processor.gd")
const Bounce := preload("res://scripts/ball/paddle_bounce_controller.gd")
const BounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const Physics := preload("res://scripts/ball/ball_physics.gd")
const RoundCleanup := preload("res://scripts/ball/ball_round_actor_cleanup.gd")
const SceneContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")

var _failures: Array[String] = []
var _requests: Array[Dictionary] = []
var _checks := 0


class EncounterFlow:
	extends RefCounted
	var id := ""
	func get_event_combat_encounter() -> Dictionary:
		return {"encounter_id": id} if not id.is_empty() else {}


class BarrierStepper:
	extends RefCounted
	var event := "none"
	func step(position: Vector2, _displacement: Vector2, _velocity: Vector2, _context: Dictionary) -> Dictionary:
		return {"event": event, "ball_pos": position}


class ParryRuntime:
	extends RefCounted
	var skills: Array[String] = []
	func try_parry_perk_fusion_boss_skill(skill_id: String, _label: String, _origin: Vector2) -> Dictionary:
		skills.append(skill_id)
		return {"parried": true}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_vertical_slice_enabled(true)
	Language.set_test_locale_override("ko")
	_verify_catalog_and_embers()
	_verify_node_connection()
	_verify_themes_and_art()
	_verify_routes_and_tree_suppression()
	_verify_banana()
	_verify_roar()
	_verify_cast_frames()
	_verify_parry()
	Language.set_test_locale_override("")
	Flags.debug_clear_vertical_slice_override()
	if _failures.is_empty():
		print("tower_monkey_combat_seal: descriptor_override=0 mf_a_registered=1 ember_seeded=3,4 arrival_once=1 restore_retry=1 themes=4 legacy_skills_removed=8 tree_suppressed=1 banana_count=1 windup=0.45 release_sheet_frame=11 frame_index=zero_based slip=0.45 roar_radius=180 roar_boost=1.5 production_restore=2 victory_once=1 checks=%d" % _checks)
		print("tower_monkey_combat_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures: push_error(failure)
		quit(1)


func _verify_catalog_and_embers() -> void:
	_expect(Catalog.validate_registry().accepted, "encounter registry validates")
	var encounter := Catalog.resolve("monkey_forest")
	_expect(encounter.get("stage") == 2 and encounter.get("variant") == "cheongringwi", "monkey retains Stage 2 cheongringwi physics identity")
	_expect(encounter.get("display_name") == "원숭이", "encounter Korean display name")
	_expect(encounter.get("boss_ember") == 3 and encounter.get("boss_ember_max") == 4, "catalog declares ember range")
	for invalid: Variant in [null, "4", 4.0, true, 2, 0, -1]:
		var bad := Catalog.ENCOUNTERS.monkey_forest.duplicate(true)
		bad["boss_ember_max"] = invalid
		_expect(not Catalog.validate_entry(bad).accepted, "bad maximum rejects: %s" % str(invalid))
	_expect(Catalog.resolve("sanjeok").get("boss_ember") == 3, "Sanjeok fixed ember unchanged")
	_expect(Fixture.Catalog.new().get_descriptor_ids().has("monkey_forest"), "MF-A descriptor is in the production registry")
	_expect(Fixture.catalog().validate_registry().accepted, "authored event registry is valid")
	var results: Dictionary = {}
	# Pinned input seeds exercise the public arrival owner. Expected distinct
	# outcomes are verified below, independently from the catalog RNG helper.
	for map_seed in [1, 2, 3, 4]:
		var node := Fixture.node()
		var node_id := "monkey-ember-arrival"
		node.begin_visit("monkey_forest", node_id, map_seed)
		var rolled := int(node.resolve_encounter("monkey_forest", node_id).get("boss_ember", 0))
		_expect(rolled in [3, 4], "seed %d rolls bounded ember" % map_seed)
		results[rolled] = true
		var arrival: Dictionary = node.export_state()
		for read in range(5):
			node.begin_visit("monkey_forest", node_id, map_seed + 999)
			node.build_actions(node_id)
			_expect(node.resolve_encounter("monkey_forest", node_id).get("boss_ember") == rolled, "arrival reads never reroll")
		_expect(node.export_state() == arrival, "display/arrival replay is read-only")
		var restored := Fixture.node()
		_expect(restored.restore_state(arrival), "visit with rolled ember restores")
		_expect(restored.resolve_encounter("monkey_forest", node_id).get("boss_ember") == rolled, "saved visit preserves roll")
		print("tower_monkey_ember_seed: map_seed=%d node=%s ember=%d" % [map_seed, node_id, rolled])
	_expect(results.has(3) and results.has(4), "fixed seeds cover both 3 and 4 ember")


func _verify_node_connection() -> void:
	var flow := Fixture.Flow.new()
	if not Fixture.begin(flow, _capture):
		_expect(false, "authored descriptor arrives through production pool and route owner")
		flow.call("_reset_runtime_state")
		return
	var origin: String = flow.get_current_node_id()
	var before: Dictionary = flow.export_snapshot()
	var result: Dictionary = flow.execute_node_action(Fixture.ACTION, "monkey-choice")
	_expect(result.get("accepted", false), "authored pet action resolves production monkey encounter")
	_expect(flow.get_event_combat_state().get("status") == "entry_pending", "reply precedes combat entry")
	Fixture.drain(flow)
	flow.update_selective(0.01)
	var encounter: Dictionary = flow.get_event_combat_encounter()
	_expect(encounter.get("encounter_id") == "monkey_forest" and encounter.get("boss_ember") in [3, 4], "event flow exposes persisted monkey roll")
	var registry := Fixture.Registry.new()
	var sink := Fixture.TransitionSink.new()
	registry.entries = {"tower_ascent_flow_owner": flow, "battle_scene_match_event_driver": sink}
	if not _requests.is_empty():
		Driver.new().call("_finish_tower_boss_route", _requests.back(), registry, Fixture.Owner.new(), Callable())
	_expect(sink.encounter.get("stage") == 2 and sink.encounter.get("variant") == "cheongringwi", "production match route reaches Stage 2 transition")
	var snapshot: Dictionary = flow.export_persistable_snapshot()
	var restored := Fixture.Flow.new()
	Fixture.install(restored)
	_expect(restored.restore_snapshot(snapshot, _capture), "combat flow restores with only descriptor override")
	var node: Object = restored.get("_scripted_event_node")
	_expect(node.record_combat_defeat(origin).accepted, "production defeat record")
	_expect(node.rearm_combat(origin, true), "production defeat retry rearms")
	_expect(node.get_combat_state(origin).status == "retry_ready", "defeat reaches retry_ready")
	var retry: Dictionary = node.request_combat(origin)
	_expect(retry.get("boss_ember") == encounter.get("boss_ember"), "retry retains original ember")
	_expect(retry.get("encounter_id") == "monkey_forest" and node.get_combat_state(origin).attempt == 2, "retry reenters same encounter")
	_expect(flow.prepare_vertical_slice_combat(null, {"node_reward_bundle": {"gold": 5}}), "production victory prepare accepted")
	_verify_pending_presentation_identity(flow, registry, restored)
	_expect(flow.begin_vertical_slice(null, _capture), "production victory return reaches complete_combat_victory")
	var winner: Object = flow.get("_scripted_event_node")
	_expect(winner.get_combat_state(origin).status == "resolved" and int(flow.get_run_state_snapshot().gold) == 35, "victory completes and grants reward once")
	_expect(flow.get_event_combat_presentation_encounter().is_empty() and Identity.encounter_id(registry) == "", "presentation read releases the monkey once the result resolves")
	_expect(winner.complete_combat_victory(origin, flow.get("_run_state"), {}).reason == "already_committed", "victory replay cannot grant again")
	for key: String in ["current_node_id", "active_phase_index", "route_history"]:
		_expect(flow.export_snapshot().get(key) == before.get(key), "event result preserves route: " + key)
	registry.entries.clear()
	restored.call("_reset_runtime_state")
	flow.call("_reset_runtime_state")


# Victory prepare moves the combat status off in_combat before the victory
# presentation (margin transform, soul ascension snapshot, loot) draws. The
# production scene context and the pillar/skill identity must still read the
# monkey there; the lifecycle read stays narrow for routing/resume (user
# report 2026-09-14: the soul ascension evaporated the alligator general).
func _verify_pending_presentation_identity(flow: Object, registry: Object, defeated: Object) -> void:
	_expect(flow.get_event_combat_state().get("status") == "victory_pending" and flow.get_event_combat_encounter().is_empty(), "lifecycle encounter read narrows at victory_pending")
	_expect(flow.get_event_combat_presentation_encounter().get("encounter_id") == "monkey_forest", "presentation encounter read keeps the monkey through victory_pending")
	_expect(Identity.encounter_id(registry) == "monkey_forest" and Identity.skill_variant(registry, 2, "cheongringwi") == "monkey", "pillar/skill identity keeps the monkey through victory_pending")
	var scene: Dictionary = SceneContext.new().build(Fixture.Owner.new(), Vector2.ZERO, registry)
	_expect(scene.get("event_encounter_id") == "monkey_forest" and scene.get("boss_display_name") == "원숭이", "production scene context (soul snapshot source) keeps the monkey skin identity through victory_pending")
	# The retry flow is back in_combat (attempt 2): its defeat pose keeps the monkey too.
	var defeated_node: Object = defeated.get("_scripted_event_node")
	var node_id: String = defeated.get_current_node_id()
	_expect(defeated.get_event_combat_encounter().get("encounter_id") == "monkey_forest" and defeated_node.record_combat_defeat(node_id).accepted, "defeat leg reaches defeat_pending from in_combat")
	_expect(defeated.get_event_combat_encounter().is_empty() and defeated.get_event_combat_presentation_encounter().get("encounter_id") == "monkey_forest", "presentation read keeps the monkey through defeat_pending")
	_expect(defeated_node.rearm_combat(node_id, true) and defeated.get_event_combat_presentation_encounter().is_empty(), "retry_ready releases the presentation identity")


func _verify_themes_and_art() -> void:
	var theme_id := Identity.theme_for_encounter("monkey_forest")
	_expect(theme_id == "jungle_legacy", "monkey selects legacy jungle")
	_expect(Identity.theme_for_encounter("") == "cheongringwi", "ordinary Stage 2 keeps default theme")
	var jungle: Dictionary = Assets.get_theme(theme_id)
	var ordinary: Dictionary = Assets.get_theme("cheongringwi")
	# User decision 2026-09-13/14: ordinary Stage 2 (alligator general, molewang,
	# arachne) uses the restored cyber-jungle map too, so both theme IDs share
	# the same art. The IDs stay distinct only as the update-lane gate below.
	for key: String in ["base_texture_path", "tree_texture_path", "game_frame_texture_path", "leaf_texture_path"]:
		_expect(jungle.has(key) and jungle.get(key) == ordinary.get(key), "shared restored jungle asset: " + key)
		_expect(str(jungle.get(key, "")).find("/stage2_cheongringwi_") < 0, "restored jungle art must not be the Cheongringwi set: " + key)
		_expect(ResourceLoader.exists(str(jungle.get(key, ""))), "prewarm source exists: " + key)
	_expect(jungle.get("game_frame_source_hole") is Rect2, "jungle declares measured frame hole")
	var background := Background.new()
	_expect(background.select_theme("jungle_legacy") and background.asset_state.theme_id == "jungle_legacy", "production pillar owner switches theme")
	_expect(not background.select_theme("jungle_legacy"), "same theme preserves prewarmed assets")
	background.quake_timer = 0.5
	background.update(0.1, Fixture.context())
	_expect(is_equal_approx(background.quake_timer, 0.5), "jungle suppresses pillar-owned quake coordinator")
	_expect(background.select_theme("cheongringwi") and background.asset_state.theme_id == "cheongringwi", "ordinary Stage 2 reverses theme")
	_expect(background.quake_timer == 0.0, "theme transition clears old quake state")
	var ordinary_update := Fixture.context()
	ordinary_update["event_combat_encounter_id"] = ""
	background.quake_timer = 0.5
	background.update(0.1, ordinary_update)
	_expect(background.quake_timer < 0.5, "ordinary Stage 2 still advances quake")
	var base := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var context := {"current_stage": 2, "boss_sprite_sheet": base}
	Art.apply(context, {}, "monkey_forest")
	_expect(context.get("boss_sprite_sheet") == base and not context.has("boss_sprite_identity"), "unlanded art preserves base without loading")
	var textures: Dictionary = {}
	for role: String in Art.PATHS: textures["monkey_%s_sheet" % role] = base
	Art.apply(context, textures, "monkey_forest")
	_expect(context.get("boss_sprite_identity") == "monkey", "complete cache uses monkey skin identity")
	for key: String in Art.ALIASES: _expect(context.get(key) == base, "declared renderer alias: " + key)
	var ordinary_context := {"current_stage": 2, "boss_sprite_sheet": base}
	Art.apply(ordinary_context, textures, "")
	_expect(not ordinary_context.has("boss_sprite_identity"), "ordinary Stage 2 never adopts monkey skin")


func _verify_routes_and_tree_suppression() -> void:
	var registry := Fixture.Registry.new()
	var flow := EncounterFlow.new()
	var state := State.new()
	registry.entries = {"tower_ascent_flow_owner": flow, "tower_monkey_combat_state": state}
	for key: String in Identity.LEGACY_SKILL_KEYS: registry.entries[key] = RefCounted.new()
	var ball_builder := BallDeps.new()
	var effects_builder := EffectsDeps.new()
	var draw_builder := DrawDeps.new()
	var context := Fixture.context()
	_expect(ball_builder.build_update_deps(registry, context).has("stage2_boss_skill_state"), "ordinary Stage 2 ball route remains")
	flow.id = "monkey_forest"
	for deps: Dictionary in [ball_builder.build_update_deps(registry, context), ball_builder.build_round_deps(registry, context), effects_builder.build_deps(registry, 2, "smasher", "dalji"), draw_builder.build_scene_deps(registry, null, null, context), ball_builder.build_update_deps(registry), ball_builder.build_round_deps(registry), draw_builder.build_scene_deps(registry, null, null)]:
		_expect(deps.get("tower_monkey_combat_state") == state, "production deps select monkey state")
		for key: String in Identity.LEGACY_SKILL_KEYS: _expect(not deps.has(key), "disconnect legacy skill: " + key)
	flow.id = ""
	_expect(not ball_builder.build_update_deps(registry, context).has("tower_monkey_combat_state"), "same-stage ball cache reverses")
	_expect(not effects_builder.build_deps(registry, 2, "smasher", "dalji").has("tower_monkey_combat_state"), "same-stage effects cache reverses")
	var tree := Banana.new()
	tree.force_spawn_monkey("left")
	tree.debug_spawn_landed_banana(Vector2(320, 700), true)
	tree.update(1.0 / 60.0, context, {})
	_expect(tree.active_monkeys.is_empty() and tree.bananas.is_empty() and not tree.player_slip_active, "monkey encounter suppresses and resets tree event")
	context["event_combat_encounter_id"] = ""
	tree.force_spawn_monkey("left")
	tree.update(1.0 / 60.0, context, {})
	_expect(not tree.active_monkeys.is_empty(), "ordinary Stage 2 tree event still updates")
	registry.entries.clear()


func _verify_banana() -> void:
	var state := State.new()
	var context := Fixture.context()
	state.banana_cooldown_remaining_frames = 1.0
	state.update(1.0, context)
	_expect(state.banana_preparing and is_equal_approx(state.banana_windup_remaining_frames, 27.0), "18 second cooldown arms 0.45 second windup")
	state.update(26.0, context)
	_expect(state.banana_field.bananas.is_empty(), "windup does not release early")
	_expect(state.get_draw_context().get("boss_hit_frame") == 10, "last held-banana frame is cell 10")
	state.update(1.0, context)
	_expect(state.banana_field.bananas.size() == 1, "Lv.1 releases exactly one banana")
	_expect(state.get_draw_context().get("boss_hit_frame") == 11, "banana spawns at first empty-hand cell 11")
	_expect(is_equal_approx(state.banana_cooldown_remaining_frames, 1080.0), "throw restarts 18 second cooldown")
	if state.banana_field.bananas.size() == 1:
		var banana: Dictionary = state.banana_field.bananas[0]
		var target: Vector2 = banana.get("target", Vector2.ZERO)
		_expect(target.y > 375.0, "enemy banana targets player half")
		context["player_pos"] = Vector2(0, 690)
		state.update(60.0, context)
		_expect(state.banana_field.bananas.size() == 1, "unstepped banana survives landing")
		context["player_pos"] = target - Vector2(77.5, 25)
		var slip: Dictionary = state.update(1.0, context)
		_expect(state.banana_field.player_slip_active and slip.has("player_pos"), "thrown banana reaches shared player-slip branch")
		_expect(is_equal_approx(state.banana_field.player_slip_duration, 0.45), "enemy slip uses Lv.1 duration")
		_expect(is_equal_approx(state.banana_field.player_slip_speed, 15.0), "enemy slip uses Lv.1 speed")
	RoundCleanup.new().reset_actor_round_state({"tower_monkey_combat_state": state})
	_expect(state.banana_field.bananas.is_empty() and not state.banana_field.player_slip_active and not state.banana_preparing, "production round cleanup clears bananas and slip")
	state.banana_cooldown_remaining_frames = 0.0
	state.update(1.0, context)
	state.update(27.0, context)
	context["player_pos"] = Vector2(0, 690)
	state.update(60.0, context)
	state.update(299.0, context)
	_expect(state.banana_field.bananas.size() == 1, "unstepped enemy banana survives just under five seconds")
	state.update(2.0, context)
	_expect(state.banana_field.bananas.is_empty(), "enemy banana expires after five landed seconds")
	state.reset_round()
	state.banana_cooldown_remaining_frames = 0.0
	context["active_item_boss_stun_active"] = true
	state.update(1.0, context)
	_expect(not state.banana_preparing, "stun blocks banana windup")
	context["active_item_boss_stun_active"] = false
	state.reset()
	_expect(state.banana_cooldown_remaining_frames == 1080.0 and state.roar_cooldown_remaining_frames == 1620.0, "match reset starts Lv.1 cooldowns")
	var hud: Dictionary = state.get_hud_context()
	var skills: Array = hud.get("monkey_boss_skill_hud_skills", [])
	_expect(skills.size() == 2, "dedicated two-card monkey HUD")
	if skills.size() == 2:
		_expect(skills[0].id == "monkey_banana_slice" and skills[1].id == "monkey_wild_roar", "two skill IDs retain order")
		_expect(skills[0].cooldown_total == 18.0 and skills[1].cooldown_total == 27.0, "HUD cooldowns match Lv.1")
	_expect(not hud.has("sanjeok_boss_skill_hud_skills"), "HUD keys are isolated from Sanjeok")


func _verify_cast_frames() -> void:
	var state := State.new()
	var context := Fixture.context()
	var attack_cells := {}
	state.banana_cooldown_remaining_frames = 0.0
	state.update(1.0, context)
	for tick in range(45):
		var frame := int(state.get_draw_context().get("boss_hit_frame", -1))
		attack_cells[frame] = true
		var count := state.banana_field.bananas.size()
		_expect(count == (0 if frame < 11 else 1), "attack cell %d must have %d projectile(s), got %d" % [frame, 0 if frame < 11 else 1, count])
		state.update(1.0, context)
	_expect(attack_cells.size() == 16 and attack_cells.has(15) and not attack_cells.has(-1), "banana attack visits every cell of the declared 16-frame role")
	state.reset()
	state.roar_cooldown_remaining_frames = 0.0
	context["ball_pos"] = Vector2(380, 224)
	state.update(1.0, context)
	var cast_cells := {}
	for tick in range(36):
		cast_cells[state.get_draw_context().monkey_roar_cast_frame] = true
		state.update(1.0, context)
	_expect(cast_cells.size() == 16 and cast_cells.has(15), "roar cast visits every cell of the declared 16-frame role")


func _verify_roar() -> void:
	var state := State.new()
	var context := Fixture.context()
	state.roar_cooldown_remaining_frames = 0.0
	context["ball_pos"] = Vector2(380, 226)
	_expect(not state.update(1.0, context).has("ball_vel") and state.get_ball_speed_cap() == 0.0, "181 radius does not roar")
	context["ball_pos"] = Vector2(380, 224)
	context["ball_vel"] = Vector2(0, 10)
	_expect(not state.update(1.0, context).has("ball_vel"), "receding ball does not roar")
	context["ball_vel"] = Vector2(0, -20)
	var shot: Dictionary = state.update(1.0, context)
	_expect(shot.get("ball_vel") == Vector2(0, 30), "inside radius reflects toward player at x1.5")
	_expect(state.roar_cooldown_remaining_frames == 1620.0 and state.roar_vfx_remaining_frames > 0.0, "roar has zero windup and starts 27 second cooldown")
	var deps := {"tower_monkey_combat_state": state, "paddle_bounce_state": BounceState.new(), "ball_physics": Physics.new()}
	var frame := context.duplicate(true)
	frame.merge(shot, true)
	Motion.new().apply_ball_speed_limits(frame, deps)
	_expect((frame.get("ball_vel") as Vector2).length() == 30.0, "production flight retains roar above ordinary cap")
	frame["ball_pos"] = Vector2(400, 650)
	var guarded: Dictionary = Bounce.new().bounce(330, 100, true, frame, deps)
	_expect(is_equal_approx((guarded.get("ball_vel", Vector2.ZERO) as Vector2).length(), 20.0) and state.get_ball_speed_cap() == 0.0, "production player bounce restores original speed")
	_expect(state.register_player_hit(Vector2(3, -4)) == Vector2(3, -4), "speed restore is single-use")
	for defense: String in State.DEFENSIVE_RETURNS:
		state.roar_cooldown_remaining_frames = 0.0
		state.update(1.0, context)
		var defense_scene := {"ball_vel": Vector2(0, -30), "ball_impact_boost": 1.0}
		state.restore_defensive_return("wall", defense_scene)
		_expect(state.get_ball_speed_cap() > 0.0, "ordinary wall preserves roar")
		state.restore_defensive_return(defense, defense_scene)
		_expect(defense_scene.ball_vel == Vector2(0, -20) and state.get_ball_speed_cap() == 0.0, "defensive item restores roar: " + defense)
	state.roar_cooldown_remaining_frames = 0.0
	state.update(1.0, context)
	var stepper := BarrierStepper.new()
	stepper.event = "holy_barrier"
	var barrier_scene := {"ball_pos": Vector2(380, 620), "ball_vel": Vector2(0, 30), "ball_impact_boost": 1.0}
	MotionEvents.new().step_motion(barrier_scene, 1.0, context, {"motion_stepper": stepper, "tower_monkey_combat_state": state}, {})
	_expect(barrier_scene.ball_vel == Vector2(0, -20) and state.get_ball_speed_cap() == 0.0, "production defensive-return dispatch restores roar")
	state.roar_cooldown_remaining_frames = 0.0
	context["active_item_boss_stun_active"] = true
	_expect(not state.update(1.0, context).has("ball_vel"), "stun blocks roar")
	RoundCleanup.new().reset_actor_round_state({"tower_monkey_combat_state": state})
	_expect(state.get_ball_speed_cap() == 0.0 and state.roar_vfx_remaining_frames == 0.0, "production round cleanup clears roar residual")


func _verify_parry() -> void:
	var state := State.new()
	var context := Fixture.context()
	var parry := ParryRuntime.new()
	var deps := {"runtime_perk_state": parry}
	state.banana_cooldown_remaining_frames = 0.0
	state.update(1.0, context, deps)
	state.update(27.0, context, deps)
	_expect(state.banana_field.bananas.is_empty(), "production parry gate cancels banana release")
	state.roar_cooldown_remaining_frames = 0.0
	context["ball_pos"] = Vector2(380, 200)
	var result: Dictionary = state.update(1.0, context, deps)
	_expect(not result.has("ball_vel") and state.get_ball_speed_cap() == 0.0, "production parry gate cancels roar")
	_expect(parry.skills == ["monkey_banana_slice", "monkey_wild_roar"], "both enemy skill IDs reach shared parry gate")
	_expect(state.roar_cooldown_remaining_frames == 1620.0, "parried roar still consumes cooldown")


func _capture(request: Dictionary) -> void:
	_requests.append(request.duplicate(true))


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition: _failures.append(label)
