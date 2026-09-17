extends SceneTree

const Catalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const Registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const ModuleCatalog := preload("res://scripts/resources/gameplay_stage_module_catalog.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const Assets := preload("res://scripts/stages/stage5/stage5_mukhyeon_assets.gd")
const Actor := preload("res://scripts/stages/stage5/stage5_mukhyeon_actor_renderer.gd")
const Hud := preload("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
const FxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const Iconography := preload("res://scripts/tower_ascent/tower_ascent_map_iconography.gd")
const ResultConfig := preload("res://scripts/core/stage_clear_result_scene_config_builder.gd")
const ReplayActors := preload("res://scripts/core/victory_highlight_actor_resolver.gd")
var failures: Array[String] = []

class Owner:
	extends RefCounted
	var stage_boss_variant := "mukhyeon"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var registry := Registry.new()
	_check(registry.get_floor_slots(5).size() == 3, "floor 5 must offer Hongryun, Danhong and Mukhyeon")
	var encounter := registry.resolve_battle_encounter("floor_05_mukhyeon")
	_check(int(encounter.get("stage", 0)) == 5 and str(encounter.get("variant", "")) == "mukhyeon", "Tower route must resolve the real Mukhyeon identity")
	_check(Catalog.normalize_variant(5, "") == "hongryun", "legacy stage-5 entry must retain Hongryun")
	_check(Catalog.normalize_variant(3, "mukhyeon") == "yeonmyo", "Mukhyeon cannot leak into another floor")
	var spec := ModuleCatalog.new().get_spec("stage5_hongryun_state")
	var state: Object = (load(str(spec["path"])) as Script).new()
	_check(state.has_method("set_variant"), "production registry key must instantiate the stage-5 facade")
	var context := {"current_stage": 5, "stage_boss_variant": "mukhyeon", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 400.0), "ball_vel": Vector2(0.0, -10.0), "player_pos": Vector2(302.5, 690.0), "player_paddle_size": Vector2(155.0, 50.0)}
	var controller := Effects.new()
	var deps := {"stage5_hongryun_state": state}
	controller.update(0.0, context, deps)
	var start: float = state.mukhyeon.portal_cooldown
	controller.update(0.1, context, deps)
	_check(is_equal_approx(state.mukhyeon.portal_cooldown, start - 0.1), "real effects controller must tick Mukhyeon exactly once")
	_check(state.dragon_orb_count == 0, "Mukhyeon must never accumulate Hongryun dragon orbs")
	state.mukhyeon.portal_cooldown = 0.0
	controller.update(0.0, context, deps)
	_check(state.mukhyeon.portal_warning == 1.0, "production controller must start mirror warning")
	var hud: Dictionary = state.get_hud_context(null, context)
	_check(str(hud.get("stage5_boss_skill_hud_boss_name", "")) == "흑경술사 묵현", "HUD must identify Mukhyeon")
	_check((hud.get("stage5_boss_skill_hud_skills", []) as Array).size() == 3, "all three skill cards must be published")
	var renderer := Actor.new()
	renderer.prewarm_assets()
	for key: String in Assets.KEYS:
		var texture := Assets.get_texture(key)
		_check(texture != null, "imported asset must load: " + key)
		if texture != null and key in ["idle", "walk_left", "walk_right", "attack", "dash", "victory", "defeat", "stun", "cast"]:
			_check(texture.get_size() == Vector2(1536.0, 1024.0), "body atlas must use its explicit 4x2 contract: " + key)
	_check(Actor.select_pose({"boss_dash_active": true, "active_item_boss_stun_active": true}) == "stun", "stun must override dash")
	_check(Actor.select_pose({"boss_defeat_active": true, "boss_hit_active": true}) == "defeat", "result pose must override hit pose")
	var replay_slot := {}
	context["boss_is_walking"] = true
	_check(ReplayActors._resolve_boss(context, replay_slot), "replay must resolve Mukhyeon's own texture")
	_check(str((replay_slot["boss_texture"] as Texture2D).resource_path).contains("mukhyeon"), "replay must not substitute Hongryun")
	_check(not bool(replay_slot["boss_flip"]), "replay must preserve hand mirror laterality")
	var hud_renderer := Hud.new()
	hud.merge({"view_size": Vector2(1280.0, 720.0), "game_offset": Vector2(275.2, 0.0), "game_size": Vector2(729.6, 720.0)}, true)
	_check((hud_renderer.build_card_layout(hud).get("entries", []) as Array).size() == 3, "pillar layout must retain all Mukhyeon cards")
	for skill: Dictionary in hud["stage5_boss_skill_hud_skills"]:
		_check(hud_renderer._get_skill_texture(str(skill["id"])) != null, "skill icon must use its prewarmed bitmap")
		_check(not hud_renderer._get_tooltip_info(skill).is_empty(), "skill tooltip must provide name, trigger and counterplay")
	var icon := Iconography.new().resolve_presentation("boss", "mukhyeon", "묵현")
	_check(icon.get("icon_texture") != null, "Tower map must show Mukhyeon's own portrait")
	var config := ResultConfig.new().build_config(7, 0, 5, "smasher", {}, {}, Owner.new(), null)
	_check(str(config.get("stage_boss_variant", "")) == "mukhyeon", "result configuration must preserve boss identity")
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	renderer.fx_host.attach_to_canvas(canvas, false)
	context.merge(state.get_actor_draw_context(), true)
	renderer.fx_host.sync_state(context, Vector2.ZERO)
	_check(renderer.fx_host.visible, "bitmap FX must attach through the production field scope")
	_check(bool(renderer.fx_host.get_debug_state()["clip_contents"]), "bitmap FX must have a clipping host")
	FxRegistry.tear_down_from_canvas(canvas, false)
	_check(not renderer.fx_host.visible and bool(renderer.fx_host.get_debug_state()["state_empty"]), "map transition must retire all Mukhyeon FX")
	state.reset_for_result()
	_check(state.mukhyeon.shards.is_empty() and state.mukhyeon.portal_remaining == 0.0, "result cleanup must retire skill state")
	canvas.queue_free()
	await process_frame
	if failures.is_empty():
		print("stage5_mukhyeon_integration_smoke: ok registry=production controller=production assets=imported fx_cleanup=production")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
