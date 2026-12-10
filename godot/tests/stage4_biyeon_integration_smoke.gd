extends SceneTree

const Catalog := preload("res://scripts/stages/common/stage_boss_variant_catalog.gd")
const Registry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const ModuleCatalog := preload("res://scripts/resources/gameplay_stage_module_catalog.gd")
const Effects := preload("res://scripts/effects/battle_effects_update_controller.gd")
const MapState := preload("res://scripts/stages/stage4/stage4_map_state.gd")
const Background := preload("res://scripts/stages/stage4/stage4_pillar_background.gd")
const PostHit := preload("res://scripts/ball/paddle_bounce_boss_post_hit_handler.gd")
const Assets := preload("res://scripts/stages/stage4/stage4_biyeon_assets.gd")
const Actor := preload("res://scripts/stages/stage4/stage4_biyeon_actor_renderer.gd")
const Hud := preload("res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd")
const FxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const Iconography := preload("res://scripts/tower_ascent/tower_ascent_map_iconography.gd")
const ResultConfig := preload("res://scripts/core/stage_clear_result_scene_config_builder.gd")
const ReplayActors := preload("res://scripts/core/victory_highlight_actor_resolver.gd")
var failures: Array[String] = []

class Owner:
	extends RefCounted
	var stage_boss_variant := "biyeon"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var registry := Registry.new()
	_check(registry.get_floor_slots(4).size() == 3, "floor 4 must offer Ponk, Biyeon and Ure")
	var encounter := registry.resolve_battle_encounter("floor_04_biyeon")
	_check(int(encounter.get("stage", 0)) == 4 and str(encounter.get("variant", "")) == "biyeon", "Tower must resolve Biyeon's production battle route")
	_check(Catalog.normalize_variant(4, "") == "ponk", "legacy stage 4 retains Ponk")
	_check(Catalog.normalize_variant(5, "biyeon") == "hongryun", "Biyeon cannot appear as a floor 5 boss")
	var spec := ModuleCatalog.new().get_spec("stage4_ponk_skill_state")
	var state: Object = (load(str(spec["path"])) as Script).new()
	_check(state.has_method("set_variant"), "registered stage 4 owner must dispatch variants")
	var context := {"current_stage": 4, "stage_boss_variant": "biyeon", "ball_active": true, "waiting_for_serve": false, "ball_pos": Vector2(380.0, 400.0), "ball_vel": Vector2(0.0, -10.0), "player_pos": Vector2(302.5, 690.0), "player_paddle_size": Vector2(155.0, 50.0)}
	var controller := Effects.new()
	var background := Background.new()
	var deps := {"stage4_ponk_skill_state": state, "stage4_map_state": MapState.new(), "stage_background": background}
	controller.update(0.0, context, deps)
	var start: float = state.biyeon.wind_cooldown
	controller.update(0.1, context, deps)
	_check(is_equal_approx(state.biyeon.wind_cooldown, start - 0.1), "effects -> pillar -> map must tick Biyeon exactly once")
	state.biyeon.wind_cooldown = 0.0
	controller.update(0.0, context, deps)
	_check(state.biyeon.wind_remaining == 4.0, "production controller must create wind warning")
	state.biyeon.wind_remaining = 0.0
	state.biyeon.cast_remaining = 0.0
	state.biyeon.vortex_cooldown = 0.0
	controller.update(0.0, context, deps)
	_check(state.is_full_skill_cutin_active(), "production controller must trigger Azure Vortex ultimate cut-in")
	state.cancel_full_skill_cutin()
	state.biyeon.vortex_slash_remaining = 0.0
	state.biyeon.veil_cooldown = 0.0
	controller.update(0.0, context, deps)
	_check(state.biyeon.veil_remaining > 0.0, "production controller must activate Wind Veil flight")
	controller.update(0.2, context, deps)
	var boss_move := {"boss_pos": Vector2(330.0, 25.0)}
	_check(state.apply_boss_motion_override(boss_move) and (boss_move["boss_pos"] as Vector2).y > 25.0, "Wind Veil must lift Biyeon vertically in production path")
	var hud: Dictionary = state.get_hud_context()
	_check(str(hud.get("stage4_ponk_boss_skill_hud_boss_name", "")) == "청풍검객 비연", "HUD identifies Biyeon")
	_check(not bool(hud.get("stage4_ponk_gauge_visible", true)), "Biyeon must not publish Ponk's gauge")
	var renderer := Actor.new()
	renderer.prewarm_assets()
	for key: String in Assets.KEYS:
		var texture := Assets.get_texture(key)
		_check(texture != null, "imported asset loads: " + key)
		if texture != null and key not in ["wind", "blade", "portrait"]:
			_check(texture.get_size() == Vector2(1536.0, 1024.0), "body grid is explicitly 4x2: " + key)
	for vkey: String in Assets.VFX_KEYS:
		_check(Assets.get_texture(vkey) != null, "imported 3-piece modular VFX asset loads: " + vkey)
	_check(Actor.select_pose({"boss_dash_active": true, "active_item_boss_stun_active": true}) == "stun", "stun overrides dash")
	_check(Actor.select_pose({"boss_defeat_active": true, "boss_hit_active": true}) == "defeat", "defeat overrides attack")
	var replay_slot := {}
	_check(ReplayActors._resolve_boss(context, replay_slot), "replay resolves Biyeon's body")
	_check(str((replay_slot["boss_texture"] as Texture2D).resource_path).contains("biyeon"), "replay retains Biyeon")
	_check(not bool(replay_slot["boss_flip"]), "replay preserves sword laterality")
	var hud_renderer := Hud.new()
	var cards: Array = hud["stage4_ponk_boss_skill_hud_skills"]
	_check(cards.size() == 3, "three skill cards")
	for skill: Dictionary in cards:
		# 전용 초식 카드 비트맵은 코덱스 비트맵 레인 대기(docs/stage4_variant_skillcard_codex_directive_2026_09_18.md).
		# 도착 전까지 HUD 는 색 게이지 폴백으로 그리므로 여기서는 폴백 계약(텍스처 없음 → 색 게이지)을 고정한다.
		_check(hud_renderer._get_skill_texture(str(skill["id"])) == null, "variant skill bitmap not yet promoted: fallback gauge contract")
		_check(not str(hud_renderer._get_tooltip_info(skill).get("trigger", "")).is_empty(), "skill tooltip includes trigger")
	var icon := Iconography.new().resolve_presentation("boss", "biyeon", "비연")
	_check(icon.get("icon_texture") != null, "Tower portrait loads")
	var config := ResultConfig.new().build_config(7, 0, 4, "smasher", {}, {}, Owner.new(), null)
	_check(str(config.get("stage_boss_variant", "")) == "biyeon", "result retains variant")
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	renderer.fx_host.attach_to_canvas(canvas, false)
	context.merge(state.get_actor_draw_context(), true)
	renderer.fx_host.sync_state(context, Vector2.ZERO)
	var fx_dbg: Dictionary = renderer.fx_host.get_debug_state()
	_check(renderer.fx_host.visible, "FX attaches through field scope")
	_check(bool(fx_dbg["clip_contents"]), "FX clips to playfield")
	_check(bool(fx_dbg.get("uses_writhe_ember_shader", false)), "FX reuses WritheEmberMaterial shader")
	FxRegistry.tear_down_from_canvas(canvas, false)
	var fx_after: Dictionary = renderer.fx_host.get_debug_state()
	_check(not renderer.fx_host.visible and bool(fx_after["state_empty"]) and not bool(fx_after.get("vortex_emitting", true)) and not bool(fx_after.get("veil_emitting", true)), "map/reset registry clears warmed modular VFX host and particles")
	state.reset_for_result()
	_check(state.biyeon.vortex_remaining == 0.0 and state.biyeon.veil_remaining == 0.0 and state.biyeon.wind_remaining == 0.0, "result cleans live skills")
	background.reset()
	canvas.queue_free()
	await process_frame
	if failures.is_empty():
		print("stage4_biyeon_integration_smoke: ok registry=production controller=production contact=production assets=imported fx_cleanup=production")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
