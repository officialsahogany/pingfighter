extends RefCounted

const HudObstacleFeedback := preload("res://scripts/hud/hud_obstacle_feedback.gd")

const Stage1ActiveItemHudSceneDrawer := preload("res://scripts/stages/stage1/stage1_active_item_hud_scene_drawer.gd")
const Stage1TopMiniScoreboardSceneDrawer := preload("res://scripts/stages/stage1/stage1_top_mini_scoreboard_scene_drawer.gd")
const TopBarChrome := preload("res://scripts/hud/ember_top_bar_chrome.gd")
const EmberScoreDisplay := preload("res://scripts/hud/ember_score_display.gd")
const EmberRunHudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const LingpetRailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const PlazaSaveStore := preload("res://scripts/plaza/plaza_save_store.gd")
const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
const Fb24Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const BossCardSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const BossCardTray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")
const BossCardUiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const BossCardOrbLayout := preload("res://scripts/hud/smasher_skill_orb_layout.gd")
const ChosikSocketEffects := preload("res://scripts/characters/chosik_socket_effects.gd")
const SanjeokIdentity := preload("res://scripts/tower_ascent/tower_sanjeok_combat_identity.gd")
const VISION_STATE_KEYS := {
	CommonSkillCatalog.DALJI_VISION_CHAIN_TOP_ID: "dalji_vision_chosik_state",
	CommonSkillCatalog.GAKSITAL_VISION_FAN_THROW_ID: "gaksital_vision_chosik_state",
	CommonSkillCatalog.CHEONGRINGWI_VISION_DRAGON_TORRENT_ID: "cheongringwi_vision_chosik_state",
	CommonSkillCatalog.YEONMYO_VISION_BONGHONGWE_ID: "yeonmyo_vision_chosik_state",
	CommonSkillCatalog.MOLEWANG_VISION_TUNNEL_RAID_ID: "molewang_vision_chosik_state",
}

const BASE_PREWARM_MODULE_KEYS := [
	"ember_run_hud_projection",
	"scoreboard_renderer",
	"match_score_state",
	"scoreboard_state",
	"stage1_pillar_ui_renderer",
	"pillar_orb_drawer",
	"smasher_skill_orb_renderer",
	"smasher_combo_renderer",
	"horn_strawberry_skill_pillar_renderer",
	"odins_eye_skill_pillar_renderer",
	"baekrin_mount_skill_pillar_renderer",
	"pillar_status_orb_renderer",
	"active_item_hud_layout",
	"active_item_hud_renderer",
	"active_item_hud_state",
	"active_item_hud_visuals",
	"round_flow_state",
	"battle_feedback_state",
	"orb_hud_state",
	"boss_ai_state",
	"runtime_perk_state",
	"mythic_item_runtime",
	"lingpet_egg_runtime",
]

var active_item_drawer: Object = Stage1ActiveItemHudSceneDrawer.new()
var top_mini_scoreboard_drawer: Object = Stage1TopMiniScoreboardSceneDrawer.new()
var top_mini_cost := preload("res://scripts/hud/top_bar_frame_cost.gd").new()
const TOP_BAR_OUTPUT_FIELDS := ["top_bar_currency_rect", "top_bar_currency_context", "top_bar_currency_renderer", "top_bar_hud_rects", "top_bar_currency_inside"]
var _top_bar_prepare_key: Array = []
var _top_bar_prepared_fields: Dictionary = {}
var _top_bar_draw_canvas_id := 0
var _top_bar_draw_frame := -1
var _top_bar_draw_offset := Vector2.ZERO
var _top_bar_draw_size := Vector2.ZERO
var _top_bar_draw_fields: Dictionary = {}
var _top_bar_character_value: Variant = null
var _top_bar_character_type := "smasher"
var _top_bar_skill_config_key := "smasher_skill_config"
var _top_bar_left_plaque_visible := false
var _top_bar_boss_variant_value: Variant = null
var _top_bar_boss_renderer_key := ""
var _top_bar_boss_cooldown_key := ""
const GAKSI_ALIASES := ["gaksi", "gaksital", "talkwangdae", "talchum"]
const PODO_ALIASES := ["podo", "pododaejang", "podo_daejang"]
var character_runtime: Object = PlayerCharacterRuntime.new()
var _prewarm_step_index := 0
var _prewarm_character_type := ""
var _prewarm_stage1_boss_variant := ""
var _prewarm_finished_for := ""
var _prewarm_detail := "begin"
var _missing_boss_skill_hud_warning_keys: Dictionary = {}
var _plaza_gold_store: Object = PlazaSaveStore.new()
var _plaza_gold_cache_loaded := false
var _plaza_gold_cache_stage := -1
var _plaza_gold_cache_save_path := ""
var _plaza_gold_cache_value := 0
var _plaza_prewarm_cursor := LoadingCursor.new()
var _plaza_prewarm_store: RefCounted
# _draw_stage1_pillar_ui가 매 프레임 렌더러에 넘기는 ~40키 컨텍스트 재사용 버퍼.
# 키 집합은 고정이고 매 프레임 전 키를 다시 쓴다. 렌더러 체인
# (stage1_pillar_ui_renderer / stage1_pillar_ui_layout /
# stage1_pillar_status_orb_context_builder / commando_firearm_selector_renderer)
# 은 이 dict를 프레임 안에서 읽기만 하고 저장하지 않는 것을 확인했다.
# 새 소비자가 이 dict를 보관하거나 수정하면 안 된다.
var _pillar_ui_render_context: Dictionary = {}
# 초식 강화 입구(보상 화면)가 같은 프레임에 구슬 무리를 같은 자리에 다시 그리도록 남기는 기하.
var _pillar_ui_render_geometry := Rect2()
var _pillar_ui_render_frame := -1
# 초식 소켓 강화 아이콘 색표. 소켓 상태 revision 이 바뀔 때만 다시 만든다(매 프레임 할당 금지).
var _chosik_icon_tints: Dictionary = {}
var _chosik_icon_tints_revision := -2
var _chosik_icon_tints_character := ""
var _default_boss_dash_snapshot: Dictionary = {}
var _boss_card_ui_layout := BossCardUiLayout.new()
var _boss_card_orb_layout := BossCardOrbLayout.new()
var _boss_card_bounds_key: Array = []
var _boss_card_cluster_rect := Rect2()
var _boss_card_geometry_context: Dictionary = {}


func prewarm_assets(
	module_getter: Callable,
	selected_character_type: String = "smasher",
	stage1_boss_variant: String = "dalji"
) -> void:
	Fb24Sockets.prewarm()
	BossCardTray.prewarm()
	while not prewarm_assets_step(module_getter, selected_character_type, stage1_boss_variant):
		pass


func prewarm_assets_step(
	module_getter: Callable,
	selected_character_type: String = "smasher",
	stage1_boss_variant: String = "dalji",
	include_boss_assets: bool = true
) -> bool:
	var character_type: String = character_runtime.normalize(selected_character_type)
	var normalized_stage1_boss_variant: String = _normalize_stage1_boss_variant(stage1_boss_variant)
	var prewarm_key := "%s:%s:%s" % [character_type, normalized_stage1_boss_variant, include_boss_assets]
	if _prewarm_finished_for == prewarm_key:
		return true
	if _prewarm_character_type != character_type or _prewarm_stage1_boss_variant != normalized_stage1_boss_variant:
		_prewarm_character_type = character_type
		_prewarm_stage1_boss_variant = normalized_stage1_boss_variant
		_prewarm_step_index = 0

	var character_keys: Array = _get_character_prewarm_keys(character_type)
	var base_count := BASE_PREWARM_MODULE_KEYS.size()
	if _prewarm_step_index < base_count:
		_prewarm_detail = "module." + str(BASE_PREWARM_MODULE_KEYS[_prewarm_step_index])
		_get_module(module_getter, str(BASE_PREWARM_MODULE_KEYS[_prewarm_step_index]))
		_prewarm_step_index += 1
		return false

	var character_step := _prewarm_step_index - base_count
	if character_step < character_keys.size():
		_prewarm_detail = "module." + str(character_keys[character_step])
		_get_module(module_getter, str(character_keys[character_step]))
		_prewarm_step_index += 1
		return false

	var special_step := character_step - character_keys.size()
	_prewarm_detail = "special_%d" % special_step
	match special_step:
		0:
			# Later stages borrow common player/orb chrome. Their own stage HUD
			# owns boss cards; preparing Dalji cards here was an unrelated cold load.
			if not include_boss_assets:
				_prewarm_step_index += 1
				return false
			if normalized_stage1_boss_variant == "podo":
				var sanjeok_hud: Object = _get_module(module_getter, "tower_sanjeok_skill_hud_renderer")
				if sanjeok_hud != null and not sanjeok_hud.prewarm_assets_step():
					return false
			var cooldown_key: String = _get_stage1_boss_skill_cooldown_key(normalized_stage1_boss_variant)
			if cooldown_key != "":
				_get_module(module_getter, cooldown_key)
			var skill_hud_key: String = _get_stage1_boss_skill_hud_key(normalized_stage1_boss_variant)
			if skill_hud_key != "":
				var skill_hud: Object = _get_module(module_getter, skill_hud_key)
				if skill_hud != null and skill_hud.has_method("prewarm_assets_step"):
					if not bool(skill_hud.prewarm_assets_step()):
						return false
				elif skill_hud != null and skill_hud.has_method("prewarm_assets"):
					skill_hud.prewarm_assets()
		1:
			var status_orb_renderer: Object = _get_module(module_getter, "pillar_status_orb_renderer")
			if status_orb_renderer != null and status_orb_renderer.has_method("prewarm_caches_step"):
				if not bool(status_orb_renderer.prewarm_caches_step()):
					return false
			elif status_orb_renderer != null and status_orb_renderer.has_method("prewarm_caches"):
				status_orb_renderer.prewarm_caches()
		2:
			if character_type == "soldier":
				var firearm_selector: Object = _get_module(module_getter, "commando_firearm_selector_renderer")
				if firearm_selector != null and firearm_selector.has_method("prewarm_assets_step"):
					if not bool(firearm_selector.prewarm_assets_step()):
						return false
				elif firearm_selector != null and firearm_selector.has_method("prewarm_assets"):
					firearm_selector.prewarm_assets()
		3:
			if character_type == "soldier":
				_get_module(module_getter, "commando_weapon_controller")
		4:
			if character_type == "soldier":
				_get_module(module_getter, "commando_firearm_runtime")
		5:
			# 오브 글래스 정적 레이어 베이크 (pillar_orb_chrome_drawer 소유).
			var pillar_orb_drawer: Object = _get_module(module_getter, "pillar_orb_drawer")
			if pillar_orb_drawer != null and pillar_orb_drawer.has_method("prewarm_static_layers_step"):
				if not bool(pillar_orb_drawer.prewarm_static_layers_step()):
					return false
		6:
			if not include_boss_assets:
				if not _prewarm_plaza_gold_read_step():
					return false
			else:
				_refresh_plaza_gold_cache_from_module_getter(module_getter)
		_:
			_prewarm_finished_for = prewarm_key
			_prewarm_step_index = 0
			return true
	_prewarm_step_index += 1
	return false


func reset_prewarm_cache() -> void:
	_plaza_prewarm_cursor = LoadingCursor.new()
	_plaza_prewarm_store = null
	_prewarm_step_index = 0
	_prewarm_character_type = ""
	_prewarm_stage1_boss_variant = ""
	_prewarm_finished_for = ""


func get_prewarm_debug_label() -> String:
	return "%s.step_%d" % [_prewarm_detail, _prewarm_step_index]


func sync_plaza_gold_cache(context: Dictionary, registry: Object, allow_load: bool = true) -> void:
	var result_screen: Object = _get_result_screen_from_registry(registry, allow_load)
	if result_screen == null:
		return
	var stage_id: int = int(context.get("current_stage", _plaza_gold_cache_stage))
	_sync_plaza_gold_cache_from_result_screen(result_screen, stage_id, allow_load)


func draw(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	states: Dictionary,
	_view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float
) -> void:
	var perf_logger: Object = context.get("battle_perf_logger", null)
	# Opaque Tower/reward surfaces would cover this early band. Its only
	# submission belongs to battle_scene_drawer's ordered post-surface pass.
	if not EmberRunHudProjection.should_defer_top_bar(registry):
		draw_top_bar(canvas, context, registry, states, game_offset, game_size, time_seconds)
	else:
		var prepare_started := top_mini_cost.begin_frame(canvas, perf_logger)
		prepare_top_bar_currency(context, registry, game_offset, game_size)
		var board: Object = _get_cached_module(registry, "scoreboard_renderer")
		if board != null and board.has_method("prepare_top_bar_layout"):
			var stakes: Dictionary = context.duplicate()
			stakes["ember_mode"] = EmberScoreDisplay.cached_projection(registry) != null or EmberRunHudProjection.cached_projection(registry) != null
			board.prepare_top_bar_layout(game_offset, game_size, float(context.get("width", 760.0)), stakes,
				top_mini_scoreboard_drawer._should_show_top_mini_scoreboard(registry))
		top_mini_cost.finish_producer(prepare_started)
	var sample_start: int = _perf_begin(perf_logger)
	_draw_stage1_pillar_ui(canvas, context, registry, states, game_offset, game_size, time_seconds)
	_perf_end(perf_logger, "stage1.pillar.ui_total", sample_start)


func draw_top_bar(
	canvas: CanvasItem, context: Dictionary, registry: Object, states: Dictionary,
	game_offset: Vector2, game_size: Vector2, time_seconds: float, immediate: bool = false
) -> void:
	var started := top_mini_cost.begin_frame(canvas, context.get("battle_perf_logger", null))
	context["_top_mini_cost"] = top_mini_cost
	prepare_top_bar_currency(context, registry, game_offset, game_size)
	top_mini_scoreboard_drawer.draw(canvas, context, registry, states, game_offset, game_size, time_seconds, immediate)
	# Plaque and inside currency are emitted by the same mini draw.
	# Preserve the existing gold owner/context if that layout has no currency.
	if immediate and not context.has("top_bar_currency_context"):
		var scoreboard: Object = _get_cached_module(registry, "scoreboard_renderer")
		if scoreboard != null and scoreboard.is_top_mini_visible():
			_draw_gold_hud(canvas, context, registry, game_offset, game_size)
	# The later gold pass must consume the layout actually submitted above,
	# including when the shell supplies a separate LOD context dictionary.
	_top_bar_draw_canvas_id = canvas.get_instance_id()
	_top_bar_draw_frame = Engine.get_process_frames()
	_top_bar_draw_offset = game_offset
	_top_bar_draw_size = game_size
	_top_bar_draw_fields = _top_bar_prepared_fields if context.has("top_bar_hud_rects") else {}
	top_mini_cost.finish_producer(started)


func draw_active_item_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2,
	include_stage1_boss_skill_hud: bool = true
) -> void:
	var perf_logger: Object = context.get("battle_perf_logger", null)
	var time_seconds: float = float(Time.get_ticks_msec()) / 1000.0
	_sync_commando_firearm_panel_rect_for_boss_hud(context, registry, game_offset, game_size)
	_sync_boss_card_avoid_rect_for_boss_hud(context, registry, game_offset, game_size)
	var sample_start: int = _perf_begin(perf_logger)
	if not EmberRunHudProjection.should_defer_top_bar(registry):
		_draw_gold_hud(canvas, context, registry, game_offset, game_size)
	_perf_end(perf_logger, "stage1.pillar.gold_hud", sample_start)
	sample_start = _perf_begin(perf_logger)
	active_item_drawer.draw(canvas, context, registry, view_size, game_offset, game_size)
	_perf_end(perf_logger, "stage1.pillar.active_item_hud", sample_start)
	if include_stage1_boss_skill_hud and not bool(context.get("suppress_boss_skill_hud", false)):
		sample_start = _perf_begin(perf_logger)
		_draw_stage1_boss_skill_hud(canvas, context, registry, view_size, game_offset, game_size, time_seconds)
		_perf_end(perf_logger, "stage1.pillar.boss_skill_hud", sample_start)
	if BossCardSpec.is_wide(context):
		var ball_context := _get_cached_module(registry, "ball_update_context")
		var hits := _get_cached_module(registry, "hud_obstacle_hit_state")
		if ball_context != null and hits != null:
			HudObstacleFeedback.draw(canvas, game_offset, game_size.y / 750.0,
				ball_context.hud_obstacle_layout.get_cached_obstacles(), hits, int(time_seconds * 1000.0))


func _draw_stage1_pillar_ui(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	states: Dictionary,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float
) -> void:
	var perf_logger: Object = context.get("battle_perf_logger", null)
	var renderer: Object = _get_cached_module(registry, "stage1_pillar_ui_renderer")
	if renderer == null:
		return
	var prep_start: int = _perf_begin(perf_logger)
	var textures: Dictionary = _get_dict(context.get("textures", {}))
	var character_type: String = character_runtime.normalize(context.get("selected_character_type", "smasher"))
	var skill_config_key: String = character_runtime.get_skill_config_key(character_type)
	var dash_state_key: String = character_runtime.get_dash_state_key(character_type)
	var combo_key: String = character_runtime.get_combo_state_key(character_type)
	var skill_state_key: String = character_runtime.get_skill_state_key(character_type)
	var skill_config: Object = _get_cached_module(registry, skill_config_key) if skill_config_key != "" else null
	var skill_config_snapshot: Dictionary = skill_config.get_snapshot() if skill_config != null else {}
	# 피드백26-2: 근두운비행 중(뒤집기 후반부터) 초식 슬롯은 카드 3장 스냅샷을 그린다. 실제 장착 스냅샷은 무변.
	var nimbus_skill_runtime: Object = _get_cached_module(registry, "smasher_nimbus_skill_runtime") if character_type == "smasher" else null
	var nimbus_cards_showing: bool = nimbus_skill_runtime != null and bool(nimbus_skill_runtime.is_hud_showing_cards(Time.get_ticks_msec()))
	if nimbus_cards_showing:
		skill_config_snapshot = nimbus_skill_runtime.build_hud_snapshot(skill_config_snapshot)
	var max_skill_slots: int = int(skill_config_snapshot.get("max_slots", 5))
	var skill_cluster_frame_key: String = character_runtime.get_skill_cluster_frame_texture_key(character_type, max_skill_slots, game_size.x / maxf(0.001, game_size.y / 750.0) > 760.0)
	var feedback: Object = _get_cached_module(registry, "battle_feedback_state")
	var orb_state: Object = states.get("orb_hud_state", null)
	var dash_state: Object = _get_cached_module(registry, dash_state_key)
	var dash_snapshot: Dictionary = dash_state.get_snapshot() if dash_state != null else {}
	var boss_ai_state: Object = _get_cached_module(registry, "boss_ai_state")
	var boss_dash_snapshot: Dictionary
	if boss_ai_state != null and boss_ai_state.has_method("get_dash_token_snapshot"):
		boss_dash_snapshot = boss_ai_state.get_dash_token_snapshot()
	else:
		# 폴백 기본값은 내용이 불변이므로 한 번만 만들어 재사용한다 (읽기 전용).
		if _default_boss_dash_snapshot.is_empty():
			_default_boss_dash_snapshot = _build_default_boss_dash_snapshot()
		boss_dash_snapshot = _default_boss_dash_snapshot
	var cleanse_status_active := false
	if _skill_snapshot_has_skill(skill_config_snapshot, "cleanse"):
		cleanse_status_active = _is_cleanse_status_active(registry)
	var now_msec: int = Time.get_ticks_msec()
	var pillar_drawer: Object = _get_cached_module(registry, "pillar_orb_drawer")
	var skill_orb_renderer: Object = _get_cached_module(registry, "smasher_skill_orb_renderer")
	var status_orb_renderer: Object = _get_cached_module(registry, "pillar_status_orb_renderer")
	var combo_renderer: Object = _get_cached_module(registry, "smasher_combo_renderer") if combo_key != "" else null
	var combo_state: Object = _get_cached_module(registry, combo_key) if combo_key != "" else null
	var skill_state: Object = _get_cached_module(registry, skill_state_key) if skill_state_key != "" else null
	var commando_firearm_selector_renderer: Object = _get_cached_module(registry, "commando_firearm_selector_renderer") if character_type == "soldier" else null
	var commando_weapon_controller: Object = _get_cached_module(registry, "commando_weapon_controller") if character_type == "soldier" else null
	var commando_firearm_runtime: Object = _get_cached_module(registry, "commando_firearm_runtime") if character_type == "soldier" else null
	var commando_firearm_context: Dictionary = {}
	if commando_firearm_runtime != null and commando_firearm_runtime.has_method("get_actor_draw_context"):
		commando_firearm_context = commando_firearm_runtime.get_actor_draw_context()
	var mythic_item_runtime: Object = _get_cached_module(registry, "mythic_item_runtime")
	var sensor_context: Dictionary = mythic_item_runtime.get_sensor_context() if mythic_item_runtime != null and mythic_item_runtime.has_method("get_sensor_context") else {}
	var horn_strawberry_context: Dictionary = mythic_item_runtime.get_horn_strawberry_context() if mythic_item_runtime != null and mythic_item_runtime.has_method("get_horn_strawberry_context") else {}
	var horn_strawberry_skill_pillar_renderer: Object = _get_cached_module(registry, "horn_strawberry_skill_pillar_renderer")
	var odins_eye_context: Dictionary = mythic_item_runtime.get_odins_eye_context() if mythic_item_runtime != null and mythic_item_runtime.has_method("get_odins_eye_context") else {}
	var odins_eye_skill_pillar_renderer: Object = _get_cached_module(registry, "odins_eye_skill_pillar_renderer")
	var lingpet_runtime: Object = _get_cached_module(registry, "lingpet_egg_runtime")
	var baekrin_mount_context: Dictionary = lingpet_runtime.get_baekrin_mount_context() if lingpet_runtime != null and lingpet_runtime.has_method("get_baekrin_mount_context") else {}
	var baekrin_mount_skill_pillar_renderer: Object = _get_cached_module(registry, "baekrin_mount_skill_pillar_renderer")
	var status_effect_state: Object = _get_cached_module(registry, "status_effect_state")
	_perf_end(perf_logger, "stage1.pillar.ui_prepare", prep_start)
	var renderer_start: int = _perf_begin(perf_logger)
	# 매 프레임 새 Dictionary 리터럴 대신 멤버 dict를 재사용한다 (할당 제거).
	# 키 집합은 고정이고 아래에서 전 키를 다시 쓰므로 이전 프레임 값이 남지 않는다.
	var ui_context: Dictionary = _pillar_ui_render_context
	ui_context["battle_perf_logger"] = perf_logger
	ui_context["height"] = float(context.get("height", 750.0))
	ui_context["selected_character_type"] = character_type
	ui_context["pillar_hud_static_lod"] = bool(context.get("pillar_hud_static_lod", false))
	ui_context["pillar_drawer"] = pillar_drawer
	ui_context["skill_orb_renderer"] = skill_orb_renderer
	ui_context["horn_strawberry_skill_pillar_renderer"] = horn_strawberry_skill_pillar_renderer
	ui_context["horn_strawberry_context"] = horn_strawberry_context
	ui_context["odins_eye_skill_pillar_renderer"] = odins_eye_skill_pillar_renderer
	ui_context["odins_eye_context"] = odins_eye_context
	ui_context["baekrin_mount_skill_pillar_renderer"] = baekrin_mount_skill_pillar_renderer
	ui_context["baekrin_mount_context"] = baekrin_mount_context
	ui_context["status_orb_renderer"] = status_orb_renderer
	ui_context["commando_firearm_selector_renderer"] = commando_firearm_selector_renderer
	ui_context["commando_weapon_controller"] = commando_weapon_controller
	ui_context["commando_firearm_slingshot_state"] = _get_dict(commando_firearm_context.get("commando_firearm_slingshot_state", context.get("commando_firearm_slingshot_state", {})))
	ui_context["commando_firearm_pistol_state"] = _get_dict(commando_firearm_context.get("commando_firearm_pistol_state", context.get("commando_firearm_pistol_state", {})))
	ui_context["commando_firearm_weapon_fire_sheet_state"] = _get_dict(commando_firearm_context.get("commando_firearm_weapon_fire_sheet_state", context.get("commando_firearm_weapon_fire_sheet_state", {})))
	ui_context["commando_firearm_suicide_drone_state"] = _get_dict(commando_firearm_context.get("commando_firearm_suicide_drone_state", context.get("commando_firearm_suicide_drone_state", {})))
	ui_context["combo_renderer"] = combo_renderer
	ui_context["combo_state"] = combo_state
	ui_context["cluster_frame_texture"] = _get_value(textures, skill_cluster_frame_key)
	ui_context["cluster_frame_slots"] = max_skill_slots
	ui_context["skill_orb_frame_texture"] = _get_value(textures, "skill_orb_frame_texture")
	ui_context["skill_icons"] = context.get("skill_icons", {})
	ui_context["skill_icon_tints"] = _get_chosik_socket_icon_tints(registry, character_type)
	ui_context["skill_state"] = skill_state
	ui_context["skill_config_snapshot"] = skill_config_snapshot
	ui_context["nimbus_ride"] = context.get("nimbus_ride", {})
	var vision_cooldown_ratios: Dictionary = {}
	var vision_ready_overrides: Dictionary = {}
	var duration_pool_fill_ratios: Dictionary = {}
	for vision_skill_id: String in VISION_STATE_KEYS:
		if not _skill_snapshot_has_skill(skill_config_snapshot, vision_skill_id):
			continue
		var vision_state: Object = _get_cached_module(registry, str(VISION_STATE_KEYS[vision_skill_id]))
		if vision_state != null:
			if vision_state.has_method("get_cooldown_ratio"):
				vision_cooldown_ratios[vision_skill_id] = float(vision_state.get_cooldown_ratio())
			if vision_state.has_method("is_ready"):
				vision_ready_overrides[vision_skill_id] = bool(vision_state.is_ready(float(context.get("special_gauge", 0.0)), true))
	if (
		_skill_snapshot_has_skill(skill_config_snapshot, CommonSkillCatalog.SOUL_SUMMON_ART_ID)
		and lingpet_runtime != null
		and lingpet_runtime.has_method("get_guardian_toggle_slot_state")
	):
		var soul_slot_state_value: Variant = lingpet_runtime.get_guardian_toggle_slot_state()
		if soul_slot_state_value is Dictionary:
			var soul_slot_state: Dictionary = soul_slot_state_value as Dictionary
			vision_cooldown_ratios[CommonSkillCatalog.SOUL_SUMMON_ART_ID] = clampf(
				float(soul_slot_state.get("cooldown_ratio", 0.0)),
				0.0,
				1.0
			)
			vision_ready_overrides[CommonSkillCatalog.SOUL_SUMMON_ART_ID] = bool(
				soul_slot_state.get("ready", false)
			)
			ui_context["duration_fill_active"] = (
				not bool(soul_slot_state.get("guardian_stowed", false))
				and float(soul_slot_state.get("duration_pool_ratio", 0.0)) > 0.0
			)
			duration_pool_fill_ratios[CommonSkillCatalog.SOUL_SUMMON_ART_ID] = clampf(
				float(soul_slot_state.get("duration_pool_ratio", 0.0)),
				0.0,
				1.0
			)
	# 벼리 화차 구슬(2026-10-06): 화차가 없고 남은 건설 기력을 지금 기력이 덮으면 밝힌다. 구슬 비용은 0 이고 발동은 건설 창이다.
	if _skill_snapshot_has_skill(skill_config_snapshot, "blacksmith_turret"):
		var blacksmith_turret_state: Object = _get_cached_module(registry, "blacksmith_turret_state")
		vision_ready_overrides["blacksmith_turret"] = (
			blacksmith_turret_state != null
			and blacksmith_turret_state.has_method("is_hud_ready")
			and bool(blacksmith_turret_state.is_hud_ready(float(context.get("special_gauge", 0.0))))
		)
	if nimbus_cards_showing:
		vision_cooldown_ratios.merge(nimbus_skill_runtime.get_hud_cooldown_ratios(now_msec), true)
		vision_ready_overrides.merge(nimbus_skill_runtime.get_hud_ready_overrides(now_msec, float(context.get("special_gauge", 0.0)), int(dash_snapshot.get("tokens", 0)) >= 1), true)
	ui_context["skill_cooldown_remaining_ratios"] = vision_cooldown_ratios
	ui_context["skill_ready_overrides"] = vision_ready_overrides
	ui_context["skill_duration_pool_fill_ratios"] = duration_pool_fill_ratios
	ui_context["cleanse_status_active"] = cleanse_status_active
	ui_context["special_gauge"] = float(context.get("special_gauge", 0.0))
	ui_context["gauge_max"] = float(context.get("gauge_max", 500.0))
	ui_context["gauge_flash_timer"] = feedback.get_gauge_flash_timer() if feedback != null else 0.0
	ui_context["gauge_flash_duration"] = feedback.get_gauge_flash_duration() if feedback != null else 0.45
	ui_context["gauge_frame_texture"] = _get_value(textures, "gauge_orb_frame_texture")
	ui_context["gauge_orb_ki_jade_ornament_texture"] = _get_value(textures, "gauge_orb_ki_jade_ornament_texture")
	ui_context["gauge_frame_spin_angle"] = orb_state.get_gauge_spin_angle(now_msec) if orb_state != null else 0.0
	ui_context["dash_snapshot"] = dash_snapshot
	ui_context["player_dash_blocked"] = (
		status_effect_state != null
		and status_effect_state.has_method("is_player_dash_blocked")
		and bool(status_effect_state.is_player_dash_blocked())
	)
	ui_context["dash_flash_timer"] = feedback.get_dash_flash_timer() if feedback != null else 0.0
	ui_context["dash_flash_duration"] = feedback.get_dash_flash_duration() if feedback != null else 0.55
	# 피드백29-1 보강: 방울 흔들림 시계(플래시와 별도, 1.0초).
	ui_context["dash_bell_wobble_timer"] = feedback.get_dash_bell_wobble_timer() if feedback != null and feedback.has_method("get_dash_bell_wobble_timer") else 0.0
	ui_context["dash_bell_wobble_duration"] = feedback.get_dash_bell_wobble_duration() if feedback != null and feedback.has_method("get_dash_bell_wobble_duration") else 1.0
	ui_context["dash_divider_anim_progress"] = feedback.get_dash_divider_anim_progress() if feedback != null else 1.0
	ui_context["dash_frame_texture"] = _get_value(textures, "dash_token_frame_texture")
	ui_context["dash_orb_state_atlas_texture"] = _get_value(textures, "dash_orb_state_atlas_texture")
	ui_context["dash_token_bell_cell_texture"] = _get_value(textures, "dash_token_bell_cell_texture")
	ui_context["dash_frame_spin_angle"] = orb_state.get_dash_token_spin_angle(now_msec) if orb_state != null else 0.0
	ui_context["sensor_context"] = sensor_context
	ui_context["lingpet_runtime"] = lingpet_runtime
	ui_context["boss_dash_visible"] = not bool(context.get("arena_mode_enabled", false))
	ui_context["boss_dash_snapshot"] = boss_dash_snapshot
	ui_context["boss_dash_frame_texture"] = null
	ui_context["boss_dash_frame_spin_angle"] = 0.0
	_pillar_ui_render_geometry = Rect2(game_offset, game_size)
	_pillar_ui_render_frame = Engine.get_process_frames()
	renderer.draw(canvas, game_offset, game_size, time_seconds, ui_context)
	_perf_end(perf_logger, "stage1.pillar.ui_renderer", renderer_start)


# Geometry-only counterpart of the Stage 1 HUD draw composition. Called on a
# layout key change during ball prewarm/update; it never draws or loads assets.
func build_hud_obstacle_card_rect(context: Dictionary, registry: Object) -> Rect2:
	return build_hud_obstacle_cards(context, registry).get("tray", Rect2())


# 2·5·6·7층 카드 레일 소유자(층 필러 드로어). 그 드로어가 그리기와 같은 hud_context 로 카드 rect 를
# 게시한다(표시 rect = 충돌 rect). 실플레이 7차(2026-09-16): 이 층들은 카드 rect 없이 기본 크기 트레이
# 캡만 남아 3장째부터 공이 지나갔다.
const STAGE_CARD_RAIL_DRAWER_KEYS := {
	2: "stage2_pillar_scene_drawer",
	5: "stage5_hongryun_pillar_scene_drawer",
	6: "stage6_tetriser_pillar_scene_drawer",
	7: "stage7_akamu_pillar_scene_drawer",
}


func build_hud_obstacle_cards(context: Dictionary, registry: Object) -> Dictionary:
	# Supported stages publish the same production layout/visible-rect contract.
	var stage := int(context.get("current_stage", 1))
	if registry == null:
		return {}
	if STAGE_CARD_RAIL_DRAWER_KEYS.has(stage):
		var stage_drawer := _get_cached_module(registry, str(STAGE_CARD_RAIL_DRAWER_KEYS[stage]))
		if stage_drawer != null and stage_drawer.has_method("build_hud_obstacle_cards"):
			return stage_drawer.build_hud_obstacle_cards(context, registry)
		return {}
	if stage not in [1, 3, 4]:
		return {}
	var variant := _normalize_stage1_boss_variant(context.get("stage1_boss_variant", "dalji"))
	var sanjeok := SanjeokIdentity.skill_variant(registry, 1, variant) == "sanjeok"
	var renderer_key := "tower_sanjeok_skill_hud_renderer" if sanjeok else _get_stage1_boss_skill_hud_key(variant)
	var state_key := "tower_sanjeok_combat_state" if sanjeok else _get_stage1_boss_skill_cooldown_key(variant)
	if stage == 3:
		renderer_key = "stage3_boss_skill_hud_renderer"
		state_key = "stage3_boss_skill_state"
	elif stage == 4:
		renderer_key = "stage4_ponk_boss_skill_hud_renderer"
		state_key = "stage4_ponk_skill_state"
	var renderer := _get_cached_module(registry, renderer_key)
	var cooldown := _get_cached_module(registry, state_key)
	if renderer == null or cooldown == null or not renderer.has_method("build_card_layout"):
		return {}
	var offset: Vector2 = context.game_offset
	var size: Vector2 = context.game_size
	_prepare_top_bar_currency(context, registry, offset, size)
	_sync_commando_firearm_panel_rect_for_boss_hud(context, registry, offset, size)
	_sync_boss_card_avoid_rect_for_boss_hud(context, registry, offset, size)
	var prefix := "sanjeok_boss_skill_hud" if sanjeok else renderer_key.trim_suffix("_renderer")
	if stage == 3:
		prefix = "stage3_boss_skill_hud"
	var card_context := context.duplicate()
	card_context.merge(cooldown.get_hud_context(null, context) if stage == 3 else cooldown.get_hud_context(), true)
	LingpetRailCard.append_entry(card_context, registry, prefix + "_skills", prefix + "_active")
	var layout: Dictionary = renderer.build_card_layout(card_context)
	var cards: Array[Dictionary] = []
	var entries: Array = layout.get("entries", [])
	var rects: Array = layout.get("rects", [])
	var displayed: Dictionary = renderer.get("hud_obstacle_rects")
	for index in range(mini(entries.size(), rects.size())):
		var id := str(entries[index].get("id", ""))
		cards.append({"skill_id": id, "cooldown_key": state_key, "rect": displayed.get(id, rects[index])})
	return {"tray": BossCardSpec.get_tray_rect(layout.get("stack_rect", Rect2()), card_context), "cards": cards}


func _draw_stage1_boss_skill_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float
) -> void:
	if int(context.get("current_stage", 1)) != 1:
		return
	var stage1_boss_variant: String = _normalize_stage1_boss_variant(context.get("stage1_boss_variant", "dalji"))
	if SanjeokIdentity.skill_variant(registry, 1, stage1_boss_variant) == "sanjeok":
		_draw_stage1_pododaejang_boss_skill_hud(canvas, context, registry, view_size, game_offset, game_size, time_seconds, true)
	elif stage1_boss_variant == "gaksi":
		_draw_stage1_gaksital_boss_skill_hud(canvas, context, registry, view_size, game_offset, game_size, time_seconds)
	elif stage1_boss_variant == "podo":
		_draw_stage1_pododaejang_boss_skill_hud(canvas, context, registry, view_size, game_offset, game_size, time_seconds)
	elif stage1_boss_variant == "dalji":
		_draw_stage1_dalji_boss_skill_hud(canvas, context, registry, view_size, game_offset, game_size, time_seconds)


func _draw_stage1_dalji_boss_skill_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float
) -> void:
	var renderer: Object = _get_cached_module(registry, "stage1_dalji_boss_skill_hud_renderer")
	if renderer == null or not renderer.has_method("draw"):
		_warn_missing_stage1_boss_skill_hud_module_once("stage1_dalji_boss_skill_hud_renderer")
		return
	var cooldown_state: Object = _get_cached_module(registry, "stage1_dalji_boss_skill_cooldown_state")
	if cooldown_state == null or not cooldown_state.has_method("get_hud_context"):
		_warn_missing_stage1_boss_skill_hud_module_once("stage1_dalji_boss_skill_cooldown_state")
		return
	var hud_context: Dictionary = context.duplicate()
	hud_context.merge(cooldown_state.get_hud_context(), true)
	hud_context["view_size"] = view_size
	hud_context["game_offset"] = game_offset
	hud_context["game_size"] = game_size
	hud_context["time_seconds"] = time_seconds
	var firearm_panel_state: Dictionary = _build_commando_firearm_panel_state_for_boss_hud(
		context,
		registry,
		game_offset,
		game_size
	)
	var firearm_panel_rect: Rect2 = _get_rect(firearm_panel_state.get("rect", Rect2()))
	if firearm_panel_rect.size.x > 0.0 and firearm_panel_rect.size.y > 0.0:
		hud_context["commando_firearm_panel_rect"] = firearm_panel_rect
	# The hatched lingpet casts on every stage, so its skill card rides every
	# stage's boss skill-card rail via the shared helper (gated on companion-active,
	# so egg / none states never expose it). append_entry also force-enables the
	# rail's active flag so the card shows even when no boss skill is live.
	LingpetRailCard.append_entry(hud_context, registry, "stage1_dalji_boss_skill_hud_skills", "stage1_dalji_boss_skill_hud_active")
	renderer.draw(canvas, hud_context)


func _draw_stage1_gaksital_boss_skill_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float
) -> void:
	var renderer: Object = _get_cached_module(registry, "stage1_gaksital_boss_skill_hud_renderer")
	if renderer == null or not renderer.has_method("draw"):
		_warn_missing_stage1_boss_skill_hud_module_once("stage1_gaksital_boss_skill_hud_renderer")
		return
	var cooldown_state: Object = _get_cached_module(registry, "stage1_gaksital_boss_skill_cooldown_state")
	if cooldown_state == null or not cooldown_state.has_method("get_hud_context"):
		_warn_missing_stage1_boss_skill_hud_module_once("stage1_gaksital_boss_skill_cooldown_state")
		return
	var hud_context: Dictionary = context.duplicate()
	hud_context.merge(cooldown_state.get_hud_context(), true)
	hud_context["view_size"] = view_size
	hud_context["game_offset"] = game_offset
	hud_context["game_size"] = game_size
	hud_context["time_seconds"] = time_seconds
	var firearm_panel_state: Dictionary = _build_commando_firearm_panel_state_for_boss_hud(
		context,
		registry,
		game_offset,
		game_size
	)
	var firearm_panel_rect: Rect2 = _get_rect(firearm_panel_state.get("rect", Rect2()))
	if firearm_panel_rect.size.x > 0.0 and firearm_panel_rect.size.y > 0.0:
		hud_context["commando_firearm_panel_rect"] = firearm_panel_rect
	LingpetRailCard.append_entry(hud_context, registry, "stage1_gaksital_boss_skill_hud_skills", "stage1_gaksital_boss_skill_hud_active")
	renderer.draw(canvas, hud_context)


func _draw_stage1_pododaejang_boss_skill_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	view_size: Vector2,
	game_offset: Vector2,
	game_size: Vector2,
	time_seconds: float,
	sanjeok: bool = false
) -> void:
	var renderer_key := "tower_sanjeok_skill_hud_renderer" if sanjeok else "stage1_pododaejang_boss_skill_hud_renderer"
	var state_key := "tower_sanjeok_combat_state" if sanjeok else "stage1_pododaejang_boss_skill_cooldown_state"
	var prefix := "sanjeok" if sanjeok else "stage1_pododaejang"
	var renderer: Object = _get_cached_module(registry, renderer_key)
	if renderer == null or not renderer.has_method("draw"):
		_warn_missing_stage1_boss_skill_hud_module_once(renderer_key)
		return
	var cooldown_state: Object = _get_cached_module(registry, state_key)
	if cooldown_state == null or not cooldown_state.has_method("get_hud_context"):
		_warn_missing_stage1_boss_skill_hud_module_once(state_key)
		return
	var hud_context: Dictionary = context.duplicate()
	hud_context.merge(cooldown_state.get_hud_context(), true)
	hud_context["view_size"] = view_size
	hud_context["game_offset"] = game_offset
	hud_context["game_size"] = game_size
	hud_context["time_seconds"] = time_seconds
	var firearm_panel_state: Dictionary = _build_commando_firearm_panel_state_for_boss_hud(
		context,
		registry,
		game_offset,
		game_size
	)
	var firearm_panel_rect: Rect2 = _get_rect(firearm_panel_state.get("rect", Rect2()))
	if firearm_panel_rect.size.x > 0.0 and firearm_panel_rect.size.y > 0.0:
		hud_context["commando_firearm_panel_rect"] = firearm_panel_rect
	LingpetRailCard.append_entry(
		hud_context,
		registry,
		prefix + "_boss_skill_hud_skills",
		prefix + "_boss_skill_hud_active"
	)
	renderer.draw(canvas, hud_context)


func _warn_missing_stage1_boss_skill_hud_module_once(module_key: String) -> void:
	if _missing_boss_skill_hud_warning_keys.has(module_key):
		return
	_missing_boss_skill_hud_warning_keys[module_key] = true
	push_warning("[Stage1BossSkillHud] prewarmed module unavailable during draw: %s" % module_key)


func _draw_gold_hud(
	canvas: CanvasItem,
	context: Dictionary,
	registry: Object,
	game_offset: Vector2,
	game_size: Vector2
) -> void:
	# The top-mini producer owns plaque currency and NODE_MODAL inside currency.
	# Other fallback layouts retain their existing immediate owner.
	_prepare_top_bar_gold_pass(context, registry, game_offset, game_size, canvas)
	if context.has("top_bar_currency_context"):
		_sync_victory_hud_target(context, registry, game_offset, game_size, context.top_bar_currency_renderer, context.top_bar_currency_context)
		return
	var renderer: Object = _get_cached_module(registry, "stage1_pillar_ui_renderer")
	if renderer == null or not renderer.has_method("draw_gold_hud"):
		return
	var hud_context: Dictionary = {
		"height": float(context.get("height", 750.0)),
		"gold_hud_amount": _build_gold_hud_amount(context, registry),
		"top_bar_currency_inside": bool(context.get("top_bar_currency_inside", false)),
	}
	var perf_logger: Object = context.get("battle_perf_logger", null)
	if perf_logger != null and perf_logger.has_method("should_sample_detail") and bool(perf_logger.should_sample_detail()):
		hud_context["battle_perf_logger"] = perf_logger
	hud_context.merge(_build_tower_muhon_hud_context(registry), true)
	_sync_victory_hud_target(context, registry, game_offset, game_size, renderer, hud_context)
	renderer.draw_gold_hud(canvas, game_offset, game_size, hud_context)


func _sync_victory_hud_target(context: Dictionary, registry: Object, offset: Vector2, size: Vector2, renderer: Object, hud_context: Dictionary) -> void:
	if not bool(hud_context.get("tower_muhon_hud_target_active", true)):
		return
	var scoreboard := _get_cached_module(registry, "scoreboard_state")
	if scoreboard != null and scoreboard.has_method("sync_ember_victory_hud_target"):
		var lod := bool(context.get("pillar_hud_static_lod", false)) or preload("res://scripts/core/battle_render_quality.gd").is_high_refresh_lod_active()
		scoreboard.sync_ember_victory_hud_target(renderer, offset, size, hud_context, lod)


func _prepare_top_bar_gold_pass(context: Dictionary, registry: Object, game_offset: Vector2, game_size: Vector2, drawn_canvas: CanvasItem) -> void:
	var started := top_mini_cost.clock()
	if drawn_canvas != null and drawn_canvas.get_instance_id() == _top_bar_draw_canvas_id and Engine.get_process_frames() == _top_bar_draw_frame and game_offset == _top_bar_draw_offset and game_size == _top_bar_draw_size:
		_apply_top_bar_preparation(context, _top_bar_draw_fields)
		top_mini_cost.finish_section(0, started)
		return
	prepare_top_bar_currency(context, registry, game_offset, game_size)


func prepare_top_bar_currency(context: Dictionary, registry: Object, game_offset: Vector2, game_size: Vector2) -> void:
	var started := top_mini_cost.clock()
	_prepare_top_bar_currency(context, registry, game_offset, game_size)
	if context.has("top_bar_currency_context"):
		_sync_victory_hud_target(context, registry, game_offset, game_size, context.top_bar_currency_renderer, context.top_bar_currency_context)
	top_mini_cost.finish_section(0, started)


func _prepare_top_bar_currency(context: Dictionary, registry: Object, game_offset: Vector2, game_size: Vector2) -> void:
	if TopBarChrome.texture() == null or (game_offset.y < 20.0 and not BossCardSpec.is_wide(context)):
		_clear_top_bar_preparation(context)
		return
	# The registry's cached-instance contract already rejects freed/non-object
	# entries. Check the interface once instead of rechecking it per binding.
	var cached_lookup := registry != null and registry.has_method("get_cached_instance")
	var score: Object = registry.get_cached_instance("match_score_state") if cached_lookup else _get_cached_module(registry, "match_score_state")
	if (not EmberScoreDisplay.is_ember_mode(score) and EmberRunHudProjection.cached_projection(registry) == null) or not top_mini_scoreboard_drawer._should_show_top_mini_scoreboard(registry):
		_clear_top_bar_preparation(context)
		return
	var renderer: Object = registry.get_cached_instance("stage1_pillar_ui_renderer") if cached_lookup else _get_cached_module(registry, "stage1_pillar_ui_renderer")
	if renderer == null:
		_clear_top_bar_preparation(context)
		return
	var character_value: Variant = context.get("selected_character_type", "smasher")
	if character_value != _top_bar_character_value:
		_top_bar_character_value = character_value
		_top_bar_character_type = character_runtime.normalize(character_value)
		_top_bar_skill_config_key = character_runtime.get_skill_config_key(_top_bar_character_type)
	var character_type := _top_bar_character_type
	var skill_config: Object = registry.get_cached_instance(_top_bar_skill_config_key) if cached_lookup else _get_cached_module(registry, _top_bar_skill_config_key)
	var max_slots: int = skill_config.get_max_skill_slots() if skill_config != null and skill_config.has_method("get_max_skill_slots") else 5
	var skill_orbs: Object = registry.get_cached_instance("smasher_skill_orb_renderer") if cached_lookup else _get_cached_module(registry, "smasher_skill_orb_renderer")
	var economy := _get_tower_run_economy(registry)
	var gold := maxi(0, int(economy.gold)) if not economy.is_empty() else _build_gold_hud_amount(context, registry)
	var muhon := _build_tower_muhon_hud_context(registry, economy, true)
	var left_rects := _top_bar_left_skill_rects(context, registry, game_offset, game_size)
	var node_modal := not _top_bar_left_plaque_visible and EmberRunHudProjection.should_defer_top_bar(registry)
	# Include actual boss-card/avoidance bounds, not cooldown values. Amounts
	# remain inputs because legacy currency bounds depend on formatted text width.
	var prepare_key: Array = [game_offset, game_size, renderer, skill_orbs, character_type, max_slots,
		context.get("width", 760.0), context.get("height", 750.0), context.get("view_size"),
		context.get("current_stage", 1), context.get("arena_mode_enabled", false), left_rects,
		gold, muhon.tower_muhon_hud_amount, muhon.tower_muhon_hud_visible, node_modal, ThemeDB.fallback_font]
	if prepare_key == _top_bar_prepare_key:
		_apply_top_bar_preparation(context, _top_bar_prepared_fields)
		if context.has("top_bar_currency_context"):
			context.top_bar_currency_context["tower_muhon_hud_pulse"] = muhon.get("tower_muhon_hud_pulse", 0.0)
			context.top_bar_currency_context["tower_muhon_hud_target_active"] = muhon.get("tower_muhon_hud_target_active", true)
		return
	_clear_top_bar_preparation(context)
	var hud_context: Dictionary = {"height": float(context.get("height", 750.0)),
		"gold_hud_amount": gold,
		"boss_dash_visible": not bool(context.get("arena_mode_enabled", false)),
		"top_left_hud_rects": context.get("top_left_hud_rects", []),
		"selected_character_type": character_type,
		# Cluster collision geometry only consumes slot count, never skill data,
		# cooldown maps or localized snapshots.
		"skill_config_snapshot": {"max_slots": max_slots},
		"view_size": context.get("view_size", game_offset * 2.0 + game_size),
		"current_stage": context.get("current_stage", 1),
		"skill_orb_renderer": skill_orbs}
	hud_context.merge(muhon, true)
	hud_context["top_left_hud_rects"] = left_rects
	var hud_rects: Dictionary = renderer.build_top_bar_hud_rects(game_offset, game_size, hud_context)
	context["top_bar_hud_rects"] = hud_rects
	var chrome: Dictionary = TopBarChrome.build_layout(game_offset, game_size, float(context.get("width", 760.0)), hud_rects)
	_top_bar_left_plaque_visible = bool(chrome.get("left_plaque_visible", false))
	context["top_bar_currency_inside"] = bool(chrome.get("left_plaque_blocked", false))
	if not bool(chrome.get("left_plaque_visible", false)):
		# Geometry may newly require the ordered inside currency layout.
		node_modal = EmberRunHudProjection.should_defer_top_bar(registry)
		prepare_key[15] = node_modal
		if node_modal:
			# battle_scene_drawer emits the same inside layout immediately after
			# the fullscreen modal, before its fade. Child z-order is not involved.
			hud_context["top_bar_currency_inside"] = true
			context["top_bar_currency_context"] = hud_context
			context["top_bar_currency_renderer"] = renderer
		_cache_top_bar_preparation(context, prepare_key)
		return
	hud_context["top_bar_currency_rect"] = chrome.currency_rect
	hud_context["top_bar_currency_divider_x"] = chrome.currency_divider_x
	context["top_bar_currency_rect"] = chrome.currency_rect
	context["top_bar_currency_context"] = hud_context
	context["top_bar_currency_renderer"] = renderer
	_cache_top_bar_preparation(context, prepare_key)


func _apply_top_bar_preparation(context: Dictionary, fields: Dictionary) -> void:
	# Erase only obsolete outputs; common plaque frames need one dictionary merge.
	if not fields.has("top_bar_currency_rect"):
		context.erase("top_bar_currency_rect")
	if not fields.has("top_bar_currency_context"):
		context.erase("top_bar_currency_context")
		context.erase("top_bar_currency_renderer")
	if fields.is_empty():
		context.erase("top_bar_hud_rects")
		context.erase("top_bar_currency_inside")
	context.merge(fields, true)


func _cache_top_bar_preparation(context: Dictionary, key: Array) -> void:
	_top_bar_prepare_key = key.duplicate(true)
	_top_bar_prepared_fields = {}
	for field: String in TOP_BAR_OUTPUT_FIELDS:
		if context.has(field):
			_top_bar_prepared_fields[field] = context[field]


func _clear_top_bar_preparation(context: Dictionary) -> void:
	for field: String in TOP_BAR_OUTPUT_FIELDS:
		context.erase(field)


func _top_bar_left_skill_rects(context: Dictionary, registry: Object, game_offset: Vector2, game_size: Vector2) -> Array:
	var rects: Array = context.get("top_left_hud_rects", [])
	if int(context.get("current_stage", 1)) != 1 or bool(context.get("suppress_boss_skill_hud", false)):
		return rects
	var variant_value: Variant = context.get("stage1_boss_variant", "dalji")
	if variant_value != _top_bar_boss_variant_value:
		_top_bar_boss_variant_value = variant_value
		var variant := _normalize_stage1_boss_variant(variant_value)
		_top_bar_boss_renderer_key = _get_stage1_boss_skill_hud_key(variant)
		_top_bar_boss_cooldown_key = _get_stage1_boss_skill_cooldown_key(variant)
	var renderer: Object = _get_cached_module(registry, _top_bar_boss_renderer_key)
	if renderer == null or not renderer.has_method("build_card_layout"):
		return rects
	var cooldown: Object = _get_cached_module(registry, _top_bar_boss_cooldown_key)
	if cooldown == null or not cooldown.has_method("get_hud_context"):
		return rects
	rects = rects.duplicate()
	var card_context: Dictionary = context.duplicate()
	card_context.merge(cooldown.get_hud_context(), true)
	card_context["view_size"] = context.get("view_size", game_offset * 2.0 + game_size)
	card_context["game_offset"] = game_offset
	card_context["game_size"] = game_size
	var prefix: String = _top_bar_boss_renderer_key.trim_suffix("_renderer")
	LingpetRailCard.append_entry(card_context, registry, prefix + "_skills", prefix + "_active")
	# Consume the same card-layout owner used by draw; never rederive its stack.
	rects.append_array(renderer.build_card_layout(card_context).get("rects", []))
	return rects


func build_commando_firearm_panel_state_for_boss_hud(
	context: Dictionary,
	registry: Object,
	game_offset: Vector2,
	game_size: Vector2
) -> Dictionary:
	return _build_commando_firearm_panel_state_for_boss_hud(context, registry, game_offset, game_size)


func _sync_boss_card_avoid_rect_for_boss_hud(
	context: Dictionary, registry: Object, game_offset: Vector2, game_size: Vector2
) -> void:
	var character_type: String = character_runtime.normalize(context.get("selected_character_type", "smasher"))
	var config := _get_cached_module(registry, character_runtime.get_skill_config_key(character_type))
	var snapshot: Dictionary = config.get_snapshot() if config != null else _get_dict(context.get("skill_config_snapshot", {}))
	var key: Array = [game_offset, game_size, context.get("height", 750.0), character_type, snapshot.get("max_slots", 5)]
	if key != _boss_card_bounds_key:
		_boss_card_bounds_key = key
		_boss_card_geometry_context["height"] = context.get("height", 750.0)
		_boss_card_geometry_context["selected_character_type"] = character_type
		_boss_card_geometry_context["skill_config_snapshot"] = snapshot
		var layout: Dictionary = _boss_card_ui_layout.build_layout(game_offset, game_size, _boss_card_geometry_context)
		var orbs: Dictionary = _boss_card_ui_layout.build_skill_orb_context(_boss_card_geometry_context, null, game_size)
		_boss_card_cluster_rect = _boss_card_orb_layout.get_cluster_bounds(layout.left_center, layout.orb_radius, layout.scale_factor, orbs)
	var panel := _get_rect(context.get("commando_firearm_panel_rect", Rect2()))
	context["boss_skill_orb_cluster_rect"] = _boss_card_cluster_rect
	context["boss_skill_card_avoid_rect"] = _boss_card_cluster_rect.merge(panel) if panel.has_area() else _boss_card_cluster_rect
	var hud_scale := game_size.y / 750.0
	var top_limit := game_offset.y + BossCardUiLayout.CURRENCY_BAND_BOTTOM_BASE * hud_scale
	var currency := _get_rect(context.get("top_bar_currency_rect", Rect2()))
	top_limit = maxf(top_limit, currency.end.y)
	# PW-6: owned perks remain in TAB; the combat card lane only clears the top bar.
	context["boss_skill_card_owned_strip_rect"] = Rect2()
	context["boss_skill_card_top_limit"] = top_limit if BossCardSpec.is_wide(context) else top_limit + maxf(8.0, 4.0 * hud_scale)


func _sync_commando_firearm_panel_rect_for_boss_hud(
	context: Dictionary,
	registry: Object,
	game_offset: Vector2,
	game_size: Vector2
) -> void:
	var firearm_panel_state: Dictionary = build_commando_firearm_panel_state_for_boss_hud(
		context,
		registry,
		game_offset,
		game_size
	)
	var firearm_panel_rect: Rect2 = _get_rect(firearm_panel_state.get("rect", Rect2()))
	if firearm_panel_rect.size.x > 0.0 and firearm_panel_rect.size.y > 0.0:
		context["commando_firearm_panel_rect"] = firearm_panel_rect
	else:
		context.erase("commando_firearm_panel_rect")


func _build_commando_firearm_panel_state_for_boss_hud(
	context: Dictionary,
	registry: Object,
	game_offset: Vector2,
	game_size: Vector2
) -> Dictionary:
	if registry == null:
		return {}
	var character_type: String = character_runtime.normalize(context.get("selected_character_type", "smasher"))
	if character_type != "soldier":
		return {}
	var pillar_renderer: Object = _get_cached_module(registry, "stage1_pillar_ui_renderer")
	if pillar_renderer == null or not pillar_renderer.has_method("build_commando_firearm_panel_state"):
		return {}
	var selector_renderer: Object = _get_cached_module(registry, "commando_firearm_selector_renderer")
	var weapon_controller: Object = _get_cached_module(registry, "commando_weapon_controller")
	if selector_renderer == null or weapon_controller == null:
		return {}
	var skill_config_key: String = character_runtime.get_skill_config_key(character_type)
	var skill_config: Object = _get_cached_module(registry, skill_config_key) if skill_config_key != "" else null
	var skill_config_snapshot: Dictionary = skill_config.get_snapshot() if skill_config != null and skill_config.has_method("get_snapshot") else {}
	var commando_firearm_runtime: Object = _get_cached_module(registry, "commando_firearm_runtime")
	var commando_firearm_context: Dictionary = {}
	if commando_firearm_runtime != null and commando_firearm_runtime.has_method("get_actor_draw_context"):
		commando_firearm_context = commando_firearm_runtime.get_actor_draw_context()
	return pillar_renderer.build_commando_firearm_panel_state(game_offset, game_size, {
		"height": float(context.get("height", 750.0)),
		"selected_character_type": character_type,
		"pillar_drawer": _get_cached_module(registry, "pillar_orb_drawer"),
		"skill_orb_renderer": _get_cached_module(registry, "smasher_skill_orb_renderer"),
		"horn_strawberry_skill_pillar_renderer": _get_cached_module(registry, "horn_strawberry_skill_pillar_renderer"),
		"horn_strawberry_context": _get_horn_strawberry_context(registry),
		"odins_eye_skill_pillar_renderer": _get_cached_module(registry, "odins_eye_skill_pillar_renderer"),
		"odins_eye_context": _get_odins_eye_context(registry),
		"baekrin_mount_skill_pillar_renderer": _get_cached_module(registry, "baekrin_mount_skill_pillar_renderer"),
		"baekrin_mount_context": _get_baekrin_mount_context(registry),
		"commando_firearm_selector_renderer": selector_renderer,
		"commando_weapon_controller": weapon_controller,
		"commando_firearm_slingshot_state": _get_dict(commando_firearm_context.get("commando_firearm_slingshot_state", context.get("commando_firearm_slingshot_state", {}))),
		"commando_firearm_pistol_state": _get_dict(commando_firearm_context.get("commando_firearm_pistol_state", context.get("commando_firearm_pistol_state", {}))),
		"commando_firearm_weapon_fire_sheet_state": _get_dict(commando_firearm_context.get("commando_firearm_weapon_fire_sheet_state", context.get("commando_firearm_weapon_fire_sheet_state", {}))),
		"commando_firearm_suicide_drone_state": _get_dict(commando_firearm_context.get("commando_firearm_suicide_drone_state", context.get("commando_firearm_suicide_drone_state", {}))),
		"skill_config_snapshot": skill_config_snapshot,
	})


func _get_value(source: Dictionary, key: String) -> Variant:
	return source.get(key, null)


func _get_dict(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


func _get_rect(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()


func _get_horn_strawberry_context(registry: Object) -> Dictionary:
	var mythic_item_runtime: Object = _get_cached_module(registry, "mythic_item_runtime")
	if mythic_item_runtime != null and mythic_item_runtime.has_method("get_horn_strawberry_context"):
		var value: Variant = mythic_item_runtime.get_horn_strawberry_context()
		if value is Dictionary:
			return value
	return {}


func _get_odins_eye_context(registry: Object) -> Dictionary:
	var mythic_item_runtime: Object = _get_cached_module(registry, "mythic_item_runtime")
	if mythic_item_runtime != null and mythic_item_runtime.has_method("get_odins_eye_context"):
		var value: Variant = mythic_item_runtime.get_odins_eye_context()
		if value is Dictionary:
			return value
	return {}


func _get_baekrin_mount_context(registry: Object) -> Dictionary:
	var lingpet_runtime: Object = _get_cached_module(registry, "lingpet_egg_runtime")
	if lingpet_runtime != null and lingpet_runtime.has_method("get_baekrin_mount_context"):
		var value: Variant = lingpet_runtime.get_baekrin_mount_context()
		if value is Dictionary:
			return value
	return {}


func _build_gold_hud_amount(context: Dictionary, registry: Object) -> int:
	var tower_economy := _get_tower_run_economy(registry)
	if not tower_economy.is_empty():
		return maxi(0, int(tower_economy.get("gold", 0)))
	return maxi(0, _get_cached_plaza_gold(context, registry) + _get_runtime_gold(context, registry))


func _build_tower_muhon_hud_context(registry: Object, economy: Dictionary = {}, economy_supplied: bool = false) -> Dictionary:
	if not economy_supplied:
		economy = _get_tower_run_economy(registry)
	if economy.is_empty():
		return {
			"tower_muhon_hud_visible": false,
			"tower_muhon_hud_amount": 0,
		}
	var amount := maxi(0, int(economy.get("muhon", 0)))
	var pulse := 0.0
	var scoreboard: Object = _get_cached_module(registry, "scoreboard_state")
	if scoreboard != null and scoreboard.has_method("peek_top_bar_muhon"):
		return scoreboard.peek_top_bar_muhon(amount)
	if scoreboard != null and scoreboard.has_method("get_ember_victory_display_amount"):
		amount = int(scoreboard.get_ember_victory_display_amount(amount))
		pulse = float(scoreboard.get_ember_victory_hud_pulse())
	return {"tower_muhon_hud_visible": true, "tower_muhon_hud_amount": amount, "tower_muhon_hud_pulse": pulse}


func _get_tower_run_economy(registry: Object) -> Dictionary:
	# GRT-042: the draw path may inspect an already-warmed tower owner, but it
	# must never create the owner just to display a currency counter.
	var flow_owner: Object = _get_cached_module(registry, "tower_ascent_flow_owner")
	if flow_owner != null and flow_owner.has_method("peek_hud_currencies"):
		return flow_owner.peek_hud_currencies()
	if flow_owner == null or not flow_owner.has_method("get_run_id"):
		return {}
	if flow_owner.has_method("get_ember_run_state"):
		var run: Object = flow_owner.get_ember_run_state()
		if run != null and run.has_method("peek_hud_currencies") and run.has_method("has_started"):
			return run.peek_hud_currencies() if run.has_started() else {}
	if str(flow_owner.get_run_id()).strip_edges().is_empty():
		return {}
	if not flow_owner.has_method("get_run_state_snapshot"):
		return {}
	return _get_dict(flow_owner.get_run_state_snapshot())


func _get_cached_plaza_gold(context: Dictionary, registry: Object) -> int:
	var stage_id: int = int(context.get("current_stage", 1))
	var result_screen: Object = _get_result_screen_from_registry(registry, false)
	if result_screen != null:
		_sync_plaza_gold_cache_from_result_screen(result_screen, stage_id, false)
	if _plaza_gold_cache_loaded:
		_plaza_gold_cache_stage = stage_id
	return _plaza_gold_cache_value


func _refresh_plaza_gold_cache_from_module_getter(_module_getter: Callable) -> void:
	# 프리웜은 결과화면 모듈을 콜드 생성하지 않는다 — 그 첫 인스턴스화가 전환
	# 프레임 1237ms 스톨의 정체였다(2026-07-24 [PrewarmColdInstantiate] 진단으로
	# 확정, fps=2). 광장 골드 캐시는 경량 PlazaSaveStore(기본 경로)에서 직접
	# 데운다. 결과화면의 get_plaza_save_summary()도 동일 PlazaSaveStore 클래스·
	# 동일 기본 경로(SAVE_PATH)에 위임할 뿐이라 프로덕션에서 값이 정확히 같다
	# (커스텀 경로는 set_plaza_save_path_for_test 테스트 전용). 결과화면은
	# 스테이지 클리어 시점(실제 필요 시)에 자연 생성된다. draw 경로는 이미
	# allow_lazy_create=false 피크라 결과화면을 강제 생성하지 않는다.
	# (Hot-Path Lazy Init Trap: 프리웜에서 무거운 모듈 강제 생성 금지 → 직접읽기.)
	# 드로어 자체 스토어의 현재 경로를 쓴다(프로덕션=기본 SAVE_PATH, 테스트는
	# set_plaza_gold_store_save_path_for_test로 오버라이드해 실 세이브 미오염).
	var plaza_save_path: String = PlazaSaveStore.SAVE_PATH
	if _plaza_gold_store != null:
		plaza_save_path = str(_plaza_gold_store.save_path)
	_reload_plaza_gold_cache(plaza_save_path, _plaza_gold_cache_stage)


func _prewarm_plaza_gold_read_step() -> bool:
	# Stage 2 owns a separate common-HUD drawer. Its first disk read must not
	# block the loading frame, and borrowing the previous stage's gold could be
	# stale after a reward. Load a detached store, then publish the same summary.
	if _plaza_prewarm_store == null:
		_plaza_prewarm_store = PlazaSaveStore.new()
		_plaza_prewarm_store.set_save_path(str(_plaza_gold_store.save_path))
	if not _plaza_prewarm_cursor.read_step("plaza_gold", _plaza_prewarm_store, Callable(_plaza_prewarm_store, "load")):
		return false
	var summary: Dictionary = _plaza_prewarm_store.get_summary()
	_plaza_gold_store = _plaza_prewarm_store
	_apply_plaza_gold_cache_summary(summary, _plaza_gold_cache_stage)
	return true


# 테스트 전용: 프리웜 골드 캐시가 읽는 광장 세이브 경로를 임시 파일로
# 지정해 실 유저 세이브(user://plaza_save.cfg)를 오염시키지 않게 한다.
func set_plaza_gold_store_save_path_for_test(path: String) -> void:
	if _plaza_gold_store == null:
		_plaza_gold_store = PlazaSaveStore.new()
	if _plaza_gold_store.has_method("set_save_path"):
		_plaza_gold_store.set_save_path(path)


func _sync_plaza_gold_cache_from_result_screen(result_screen: Object, stage_id: int, allow_load: bool) -> bool:
	var summary: Dictionary = {}
	if result_screen.has_method("get_cached_plaza_save_summary"):
		summary = _get_dict(result_screen.get_cached_plaza_save_summary())
	if allow_load and result_screen.has_method("get_plaza_save_summary"):
		summary = _get_dict(result_screen.get_plaza_save_summary())
		var save_path: String = str(summary.get("save_path", _plaza_gold_cache_save_path)).strip_edges()
		if save_path != "":
			_reload_plaza_gold_cache(save_path, stage_id)
			return true
	return _apply_plaza_gold_cache_summary(summary, stage_id)


func _apply_plaza_gold_cache_summary(summary: Dictionary, stage_id: int) -> bool:
	if summary.is_empty() or not summary.has("plaza_gold"):
		return false
	_plaza_gold_cache_loaded = true
	_plaza_gold_cache_stage = stage_id
	_plaza_gold_cache_save_path = str(summary.get("save_path", "")).strip_edges()
	_plaza_gold_cache_value = maxi(0, int(summary.get("plaza_gold", 0)))
	return true


func _reload_plaza_gold_cache(save_path: String, stage_id: int) -> void:
	_plaza_gold_cache_loaded = true
	_plaza_gold_cache_stage = stage_id
	_plaza_gold_cache_save_path = save_path
	_plaza_gold_cache_value = 0
	if _plaza_gold_store == null:
		_plaza_gold_store = PlazaSaveStore.new()
	if save_path != "" and _plaza_gold_store.has_method("set_save_path"):
		_plaza_gold_store.set_save_path(save_path)
	if _plaza_gold_store.has_method("load"):
		_plaza_gold_store.load()
	if _plaza_gold_store.has_method("get_summary"):
		var summary: Dictionary = _get_dict(_plaza_gold_store.get_summary())
		_plaza_gold_cache_value = maxi(0, int(summary.get("plaza_gold", 0)))


func _get_result_screen_from_registry(registry: Object, allow_lazy_create: bool) -> Object:
	if registry == null:
		return null
	if not allow_lazy_create:
		return _get_cached_module(registry, "stage_clear_result_screen")
	if registry.has_method("get_instance"):
		var instance: Variant = registry.get_instance("stage_clear_result_screen")
		if typeof(instance) == TYPE_OBJECT and is_instance_valid(instance):
			return instance as Object
	return _get_cached_module(registry, "stage_clear_result_screen")


func _get_runtime_gold(context: Dictionary, registry: Object) -> int:
	if context.has("runtime_perk_gold"):
		return maxi(0, int(context.get("runtime_perk_gold", 0)))
	var runtime_gold := 0
	var runtime_perk_state: Object = _get_cached_module(registry, "runtime_perk_state")
	if runtime_perk_state != null and runtime_perk_state.has_method("get_snapshot"):
		var snapshot: Dictionary = _get_dict(runtime_perk_state.get_snapshot())
		runtime_gold = maxi(0, int(snapshot.get("gold_from_perks", 0)))
	return runtime_gold


func _skill_snapshot_has_skill(skill_config_snapshot: Dictionary, skill_id: String) -> bool:
	var equipped: Variant = skill_config_snapshot.get("equipped_skills", [])
	if not (equipped is Array):
		return false
	return (equipped as Array).has(skill_id)


func _is_cleanse_status_active(registry: Object) -> bool:
	if registry == null:
		return false
	var cleanse_state: Object = _get_cached_module(registry, "smasher_cleanse_state")
	if cleanse_state == null or not cleanse_state.has_method("has_status_effect"):
		return false
	return bool(cleanse_state.has_status_effect({
		"movement_state": _get_cached_module(registry, "player_movement_state"),
		"active_item_runtime": _get_cached_module(registry, "active_item_runtime"),
	}))


func _build_default_boss_dash_snapshot() -> Dictionary:
	return {
		"tokens": 1,
		"max_tokens": 1,
		"charge_timer": 0.0,
		"recharge_frames": 1.0,
		"charge_progress": 1.0,
		"available_timer": 1.0,
		"active": false,
		"recovering": false,
		"stun_timer": 0.0,
	}


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _get_character_prewarm_keys(character_type: String) -> Array:
	var keys: Array = []
	var skill_config_key: String = character_runtime.get_skill_config_key(character_type)
	var dash_state_key: String = character_runtime.get_dash_state_key(character_type)
	var combo_key: String = character_runtime.get_combo_state_key(character_type)
	var skill_state_key: String = character_runtime.get_skill_state_key(character_type)
	for character_key in [skill_config_key, dash_state_key, combo_key, skill_state_key]:
		if character_key != "" and not keys.has(character_key):
			keys.append(character_key)
	if combo_key != "":
		keys.append("smasher_combo_renderer")
	return keys


func _prewarm_modules(module_getter: Callable, keys: Array) -> void:
	for key_value in keys:
		_get_module(module_getter, str(key_value))


func _normalize_stage1_boss_variant(value: Variant) -> String:
	var variant: String = str(value)
	if variant == "dalji" or variant == "gaksi" or variant == "podo":
		return variant
	variant = variant.strip_edges().to_lower()
	if variant in GAKSI_ALIASES:
		return "gaksi"
	if variant in PODO_ALIASES:
		return "podo"
	return "dalji"


func _get_stage1_boss_skill_cooldown_key(stage1_boss_variant: String) -> String:
	match _normalize_stage1_boss_variant(stage1_boss_variant):
		"gaksi":
			return "stage1_gaksital_boss_skill_cooldown_state"
		"podo":
			return "stage1_pododaejang_boss_skill_cooldown_state"
		"dalji":
			return "stage1_dalji_boss_skill_cooldown_state"
	return ""


func _get_stage1_boss_skill_hud_key(stage1_boss_variant: String) -> String:
	match _normalize_stage1_boss_variant(stage1_boss_variant):
		"gaksi":
			return "stage1_gaksital_boss_skill_hud_renderer"
		"podo":
			return "stage1_pododaejang_boss_skill_hud_renderer"
		"dalji":
			return "stage1_dalji_boss_skill_hud_renderer"
	return ""


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	# 진단(2026-07-24, 로딩 히치 조사): 이 헬퍼는 프리웜 전용 콜드
	# 인스턴스화 경로다(draw는 _get_cached_module 사용). stage1_pillar_scene
	# 프리웜 단일 스텝 1242ms의 정체가 어느 모듈의 첫 로드/컴파일인지 라벨이
	# 안 찍혀 미상이므로, 임계 초과 시 모듈 키와 함께 1회 경고한다. 실제 콜드
	# 스톨에서만 발화하는 비동작 계측(스텝당 1콜이라 오버헤드 무시).
	var cold_start: int = Time.get_ticks_usec()
	var value: Variant = module_getter.call(key)
	var cold_ms: float = float(Time.get_ticks_usec() - cold_start) / 1000.0
	if cold_ms >= 60.0:
		push_warning("[PrewarmColdInstantiate] stage1_pillar_hud module '%s' first-fetch %.1fms" % [key, cold_ms])
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _get_chosik_socket_icon_tints(registry: Object, character_type: String) -> Dictionary:
	var state: Object = ChosikSocketEffects.get_state(_get_cached_module(registry, "runtime_perk_state"))
	var revision: int = int(state.get_revision()) if state != null else -1
	if revision == _chosik_icon_tints_revision and character_type == _chosik_icon_tints_character:
		return _chosik_icon_tints
	_chosik_icon_tints = ChosikSocketEffects.build_icon_tints(state, character_type)
	_chosik_icon_tints_revision = revision
	_chosik_icon_tints_character = character_type
	return _chosik_icon_tints


# 보상 화면 위에 초식구슬 무리만 다시 그린다(초식 강화 입구). 같은 프레임 기둥 HUD 가 채운 문맥을
# 읽기만 한다. 문맥이 비어 있으면(기둥 HUD 가 이번 프레임에 안 그렸으면) 그리지 않는다.
func draw_skill_orb_cluster_over_surface(canvas: CanvasItem, registry: Object) -> Dictionary:
	if (
		canvas == null
		or _pillar_ui_render_context.is_empty()
		or _pillar_ui_render_frame != Engine.get_process_frames()
	):
		return {}
	var renderer: Object = _get_cached_module(registry, "stage1_pillar_ui_renderer")
	if renderer == null or not renderer.has_method("draw_skill_orb_cluster_only"):
		return {}
	return renderer.draw_skill_orb_cluster_only(
		canvas,
		_pillar_ui_render_geometry.position,
		_pillar_ui_render_geometry.size,
		float(Time.get_ticks_msec()) / 1000.0,
		_pillar_ui_render_context
	)


func _get_cached_module(registry: Object, key: String) -> Object:
	if registry == null:
		return null
	if registry.has_method("get_cached_instance"):
		var cached: Variant = registry.get_cached_instance(key)
		if typeof(cached) == TYPE_OBJECT and is_instance_valid(cached):
			return cached as Object
		return null
	if registry.has_method("get_instance"):
		return registry.get_instance(key)
	return null
