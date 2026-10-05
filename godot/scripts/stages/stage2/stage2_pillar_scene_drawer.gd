extends RefCounted

const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const MonkeyIdentity := preload("res://scripts/tower_ascent/tower_monkey_combat_identity.gd")
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const Stage1PillarHudSceneDrawer := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
const LingpetRailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const BLOCKING_OVERLAY_LOD_METHODS := [
	"is_runtime_perk_choice_active",
	"is_runtime_perk_feedback_active",
	"is_character_debug_picker_open",
	"is_perk_debug_picker_open",
	"is_stage_debug_picker_open",
	"is_weather_debug_picker_open",
	"is_mythic_management_menu_open",
	"is_pandora_legacy_selection_active",
	"is_character_info_active",
	"is_pause_menu_active",
	"is_active_item_debug_spawn_menu_open",
]
# Stage 2 reuses the Stage 1 pillar HUD. Trim ornamental orb layers during
# the same 72 FPS-cap / Viper glide windows that trigger global render LOD.
const STAGE2_STATIC_HUD_LOD_SCALE := BattleRenderQuality.FPS_CAP_EFFECT_SCALE

var hud_scene_drawer: Object = Stage1PillarHudSceneDrawer.new()
var _prewarm_step_index := 0
var _prewarm_character_type := ""
var _prewarm_finished_for := ""
var _prewarm_detail := "begin"


func prewarm_assets(module_getter: Callable, selected_character_type: String = "smasher") -> void:
	while not prewarm_assets_step(module_getter, selected_character_type):
		pass


func prewarm_assets_step(module_getter: Callable, selected_character_type: String = "smasher") -> bool:
	var character_type := str(selected_character_type)
	if _prewarm_finished_for == character_type:
		return true
	if _prewarm_character_type != character_type:
		_prewarm_character_type = character_type
		_prewarm_step_index = 0
	match _prewarm_step_index:
		0:
			_prewarm_detail = "shared_hud"
			if hud_scene_drawer != null and hud_scene_drawer.has_method("prewarm_assets_step"):
				if not bool(hud_scene_drawer.prewarm_assets_step(module_getter, character_type, "dalji", not LoadingCursor.slicing_enabled())):
					_prewarm_detail += "." + str(hud_scene_drawer.get_prewarm_debug_label())
					return false
			elif hud_scene_drawer != null and hud_scene_drawer.has_method("prewarm_assets"):
				hud_scene_drawer.prewarm_assets(module_getter, character_type)
		1:
			_prewarm_detail = "monkey_cards"
			if not _module_script_ready(module_getter, "tower_monkey_skill_hud_renderer"):
				_prewarm_detail += ".script_wait"
				return false
			var renderer: Object = module_getter.call("tower_monkey_skill_hud_renderer")
			if renderer != null and not renderer.prewarm_assets_step():
				_prewarm_detail += "." + str(renderer.get_prewarm_debug_label())
				return false
		2:
			_prewarm_detail = "monkey_projectiles"
			if not _module_script_ready(module_getter, "tower_monkey_combat_state"):
				_prewarm_detail += ".script_wait"
				return false
			var combat: Object = module_getter.call("tower_monkey_combat_state")
			if combat != null:
				var done := bool(combat.prewarm_assets_step())
				if combat.has_method("get_prewarm_debug_label"):
					_prewarm_detail += "." + str(combat.get_prewarm_debug_label())
				if not done:
					return false
		_:
			_prewarm_finished_for = character_type
			_prewarm_step_index = 0
			return true
	_prewarm_step_index += 1
	return false


# 원숭이 모듈 둘은 다음 층 라운드 의존 목록(드라이버가 2층을 dalji 변형으로 묻는다)에 없어서,
# 여기서 처음 get_instance 하면 스크립트를 로딩 프레임에 동기로 읽고 컴파일했다(10/05 실플레이
# 2층 진입 446ms·1035ms, 새 프로세스 계측 HUD 렌더러 297~1374ms). 드라이버의 라운드 의존 단계와
# 같이 레지스트리의 스레드 스크립트 읽기를 먼저 요청하고, 준비될 때까지 막지 않고 기다린다.
# 준비 확인 API 가 없는 모듈 공급자(픽스처)는 예전처럼 바로 가져온다.
func _module_script_ready(module_getter: Callable, key: String) -> bool:
	var registry: Object = module_getter.get_object()
	if registry == null or not registry.has_method("is_threaded_script_ready"):
		return true
	if registry.has_method("request_threaded_script"):
		registry.request_threaded_script(key)
	return bool(registry.is_threaded_script_ready(key))


func get_prewarm_debug_label() -> String:
	return _prewarm_detail


func draw(canvas: CanvasItem, context: Dictionary, registry, states: Dictionary) -> void:
	if canvas == null or registry == null:
		return
	var perf_logger: Object = context.get("battle_perf_logger", null)
	var view_size: Vector2 = _get_vector2(context, "view_size", Vector2.ZERO)
	var game_offset: Vector2 = _get_vector2(context, "game_offset", Vector2.ZERO)
	var game_size: Vector2 = _get_vector2(context, "game_size", Vector2.ZERO)
	var width: float = float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
	var _height: float = float(context.get("height", 750.0))
	var time_seconds: float = float(Time.get_ticks_msec()) / 1000.0
	var quality_scale: float = BattleRenderQuality.effect_scale(context)

	var stage_background = states.get("stage_background", null)
	if stage_background == null:
		stage_background = registry.get_instance("stage2_pillar_background")
	var sample_start: int = _perf_begin(perf_logger)
	if stage_background != null and stage_background.has_method("draw"):
		stage_background.draw(canvas, view_size, game_offset, game_size, width, quality_scale)
	_perf_end(perf_logger, "stage2.pillar.background", sample_start)
	var monkey_event: Object = registry.get_instance("stage2_monkey_banana_event")
	sample_start = _perf_begin(perf_logger)
	if MonkeyIdentity.skill_variant(registry, 2, "cheongringwi") != "monkey" and monkey_event != null and monkey_event.has_method("draw_pillar"):
		monkey_event.draw_pillar(canvas, context)
	_perf_end(perf_logger, "stage2.pillar.monkey", sample_start)

	# Wide playfields draw the pillar HUD once, after the playfield, through
	# draw_pillar_hud_overlay. Drawing it here too doubles the HUD cost per frame.
	if bool(context.get("defer_pillar_hud_until_after_playfield", false)):
		return
	sample_start = _perf_begin(perf_logger)
	_draw_stage2_shared_pillar_hud(
		canvas,
		context,
		registry,
		states,
		view_size,
		game_offset,
		game_size,
		time_seconds,
		quality_scale
	)
	_perf_end(perf_logger, "stage2.pillar.hud", sample_start)


func draw_pillar_hud_overlay(canvas: CanvasItem, context: Dictionary, registry, states: Dictionary) -> void:
	if canvas == null or registry == null:
		return
	var view_size: Vector2 = _get_vector2(context, "view_size", Vector2.ZERO)
	var game_offset: Vector2 = _get_vector2(context, "game_offset", Vector2.ZERO)
	var game_size: Vector2 = _get_vector2(context, "game_size", Vector2.ZERO)
	var time_seconds: float = float(Time.get_ticks_msec()) / 1000.0
	_draw_stage2_shared_pillar_hud(
		canvas,
		context,
		registry,
		states,
		view_size,
		game_offset,
		game_size,
		time_seconds,
		BattleRenderQuality.effect_scale(context)
	)


func draw_pillar_background_overlay(canvas: CanvasItem, context: Dictionary, registry, states: Dictionary) -> void:
	if canvas == null or registry == null:
		return
	var perf_logger: Object = context.get("battle_perf_logger", null)
	var sample_start: int = _perf_begin(perf_logger)
	var view_size: Vector2 = _get_vector2(context, "view_size", Vector2.ZERO)
	var game_offset: Vector2 = _get_vector2(context, "game_offset", Vector2.ZERO)
	var game_size: Vector2 = _get_vector2(context, "game_size", Vector2.ZERO)
	var width: float = float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))
	var quality_scale: float = BattleRenderQuality.effect_scale(context)
	var stage_background = states.get("stage_background", null)
	if stage_background == null:
		stage_background = registry.get_instance("stage2_pillar_background")
	if stage_background != null and stage_background.has_method("draw_pillar_background_overlay"):
		stage_background.draw_pillar_background_overlay(canvas, view_size, game_offset, game_size, width, perf_logger, quality_scale)
	_perf_end(perf_logger, "stage2.pillar.background_overlay", sample_start)


func draw_post_playfield_hud(canvas: CanvasItem, context: Dictionary, registry) -> void:
	if canvas == null or registry == null:
		return
	var perf_logger: Object = context.get("battle_perf_logger", null)
	var view_size: Vector2 = _get_vector2(context, "view_size", Vector2.ZERO)
	var game_offset: Vector2 = _get_vector2(context, "game_offset", Vector2.ZERO)
	var game_size: Vector2 = _get_vector2(context, "game_size", Vector2.ZERO)
	var sample_start: int = _perf_begin(perf_logger)
	hud_scene_drawer.draw_active_item_hud(canvas, context, registry, view_size, game_offset, game_size)
	_perf_end(perf_logger, "stage2.pillar.active_item_hud", sample_start)
	if bool(context.get("suppress_boss_skill_hud", false)):
		return
	sample_start = _perf_begin(perf_logger)
	_draw_stage2_boss_skill_hud(canvas, context, registry, view_size, game_offset, game_size)
	_perf_end(perf_logger, "stage2.pillar.boss_skill_hud", sample_start)


func _draw_stage2_boss_skill_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2
) -> void:
	var rail := _resolve_boss_skill_rail(registry)
	if rail.is_empty() or not rail.renderer.has_method("draw"):
		return
	var perf_logger: Object = context.get("battle_perf_logger", null)
	var sample_start: int = _perf_begin(perf_logger)
	var hud_context := _build_boss_skill_hud_context(rail, context, registry, view_size, game_offset, game_size)
	hud_context["battle_perf_logger"] = perf_logger
	_perf_end(perf_logger, "stage2.rail.context_build", sample_start)
	rail.renderer.draw(canvas, hud_context)


# 카드 레일 소유자(원숭이 이벤트면 원숭이 레일). 그리기와 충돌 게시가 같은 렌더러·상태를 쓴다.
func _resolve_boss_skill_rail(registry: Object) -> Dictionary:
	var monkey := MonkeyIdentity.skill_variant(registry, 2, "cheongringwi") == "monkey"
	var renderer: Object = registry.get_instance("tower_monkey_skill_hud_renderer" if monkey else "stage2_boss_skill_hud_renderer")
	if renderer == null:
		return {}
	var state_key := "tower_monkey_combat_state" if monkey else "stage2_boss_skill_state"
	var skill_state: Object = registry.get_instance(state_key)
	if skill_state == null or not skill_state.has_method("get_hud_context"):
		return {}
	return {"renderer": renderer, "state": skill_state, "state_key": state_key, "monkey": monkey}


func _build_boss_skill_hud_context(rail: Dictionary, context: Dictionary, registry: Object, view_size: Vector2, game_offset: Vector2, game_size: Vector2) -> Dictionary:
	var monkey: bool = rail.monkey
	var skill_state: Object = rail.state
	var stage_background: Object = registry.get_instance("stage2_pillar_background")
	var hud_context: Dictionary = _get_dictionary(skill_state.get_hud_context() if monkey else skill_state.get_hud_context(stage_background, context))
	hud_context["current_stage"] = int(context.get("current_stage", 2))
	hud_context["view_size"] = view_size
	hud_context["game_offset"] = game_offset
	hud_context["game_size"] = game_size
	if not monkey and WidthPolicy.is_full_bleed(float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))):
		hud_scene_drawer.prepare_top_bar_currency(context, registry, game_offset, game_size)
		hud_scene_drawer._sync_boss_card_avoid_rect_for_boss_hud(context, registry, game_offset, game_size)
		for key: String in ["boss_skill_card_avoid_rect", "boss_skill_card_top_limit", "top_bar_currency_rect"]:
			if context.has(key):
				hud_context[key] = context[key]
	var avoid_rect_value: Variant = context.get("commando_firearm_panel_rect", Rect2())
	if avoid_rect_value is Rect2:
		hud_context["commando_firearm_panel_rect"] = avoid_rect_value
	# Hatched lingpet rides this stage's boss skill rail too (companion persists across stages).
	LingpetRailCard.append_entry(hud_context, registry, "monkey_boss_skill_hud_skills" if monkey else "stage2_boss_skill_hud_skills", "monkey_boss_skill_hud_active" if monkey else "stage2_boss_skill_hud_active")
	return hud_context


# HUD 범퍼용 카드 rect 게시(실플레이 7차, 2026-09-16): 그리기와 같은 레이아웃이라 카드 1~5장 전부·
# 트레이 캡이 실제 트레이를 따른다. 마지막으로 그린 rect(hud_obstacle_rects)가 있으면 그것을 쓴다.
func build_hud_obstacle_cards(context: Dictionary, registry: Object) -> Dictionary:
	var rail := _resolve_boss_skill_rail(registry)
	if rail.is_empty() or not rail.renderer.has_method("build_card_layout"):
		return {}
	var game_offset := _context_vector2(context, "game_offset", Vector2.ZERO)
	var game_size := _context_vector2(context, "game_size", Vector2.ZERO)
	var view_size := _context_vector2(context, "view_size", game_offset * 2.0 + game_size)
	var hud_context := _build_boss_skill_hud_context(rail, context, registry, view_size, game_offset, game_size)
	return BossSkillCardHudSpec.build_obstacle_cards(rail.renderer, hud_context, str(rail.state_key))


func _context_vector2(context: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = context.get(key, fallback)
	return value if value is Vector2 else fallback


func _draw_stage2_shared_pillar_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	states: Dictionary,
	view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float,
	quality_scale: float
) -> void:
	var use_static_lod := _should_stage2_hud_static_lod(quality_scale)
	var had_stage2_lod := false
	var had_shared_lod := false
	var previous_stage2_lod: Variant = null
	var previous_shared_lod: Variant = null
	if use_static_lod:
		had_stage2_lod = context.has("stage2_pillar_hud_static_lod")
		had_shared_lod = context.has("pillar_hud_static_lod")
		previous_stage2_lod = context.get("stage2_pillar_hud_static_lod", null)
		previous_shared_lod = context.get("pillar_hud_static_lod", null)
		context["stage2_pillar_hud_static_lod"] = true
		context["pillar_hud_static_lod"] = true
	hud_scene_drawer.draw(
		canvas,
		context,
		registry,
		states,
		view_size,
		game_offset,
		game_size,
		time_seconds
	)
	if use_static_lod:
		if had_stage2_lod:
			context["stage2_pillar_hud_static_lod"] = previous_stage2_lod
		else:
			context.erase("stage2_pillar_hud_static_lod")
		if had_shared_lod:
			context["pillar_hud_static_lod"] = previous_shared_lod
		else:
			context.erase("pillar_hud_static_lod")


func _should_stage2_hud_static_lod(quality_scale: float) -> bool:
	return quality_scale <= STAGE2_STATIC_HUD_LOD_SCALE or BattleRenderQuality.is_high_refresh_lod_active()


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	var value: Variant = source.get(key, fallback)
	if value is Vector2:
		return value
	return fallback


func _get_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _is_scoreboard_overlay_active(states: Dictionary, registry: Object) -> bool:
	var result_screen: Object = _get_instance(registry, "stage_clear_result_screen")
	if result_screen != null and result_screen.has_method("is_active") and bool(result_screen.is_active()):
		return false
	var scoreboard_state: Object = states.get("scoreboard_state", null)
	if scoreboard_state == null and registry != null and registry.has_method("get_instance"):
		scoreboard_state = registry.get_instance("scoreboard_state")
	return scoreboard_state != null and scoreboard_state.has_method("is_active") and bool(scoreboard_state.is_active())


func _is_blocking_overlay_lod_active(registry: Object) -> bool:
	var modal_gate: Object = _get_instance(registry, "battle_scene_modal_gate_controller")
	if modal_gate == null:
		return false
	var module_getter := Callable(self, "_get_registry_module").bind(registry)
	for method_name in BLOCKING_OVERLAY_LOD_METHODS:
		if modal_gate.has_method(method_name) and bool(modal_gate.call(method_name, module_getter)):
			return true
	return false


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return _as_object(registry.get_instance(key))


func _get_cached_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	return _as_object(registry.get_cached_instance(key))


func _get_registry_module(key: String, registry: Object) -> Object:
	var cached: Object = _get_cached_instance(registry, key)
	if cached != null:
		return cached
	if registry != null and not registry.has_method("get_cached_instance") and registry.has_method("get_instance"):
		return _as_object(registry.get_instance(key))
	return null


func _as_object(value: Variant) -> Object:
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
