extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const TowerNoncombatPanel := preload("res://scripts/tower_ascent/tower_noncombat_panel_presentation.gd")
const PerkHudStrip := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")

const BattleContextReader := preload("res://scripts/core/battle_context_reader.gd")
const VictoryHighlightPillarTrace := preload("res://scripts/core/victory_highlight_pillar_trace.gd")
const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const PlayerCharacterRuntime := preload(
	"res://scripts/characters/player_character_runtime.gd"
)
const TowerAscentScreenSpaceSurfacePolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_screen_space_surface_policy.gd"
)
const CharacterInfoOverlayPerkPresenter := preload(
	"res://scripts/hud/character_info_overlay_perk_presenter.gd"
)
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const EmberRunHudProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const BattleSceneModalGateController := preload(
	"res://scripts/core/battle_scene_modal_gate_controller.gd"
)
const RuntimePerkHudActivationFxHost := preload(
	"res://scripts/hud/runtime_perk_hud_activation_fx_host.gd"
)
const RuntimePerkActivationNotifier := preload(
	"res://scripts/characters/runtime_perk_activation_notifier.gd"
)
const FloorEmberChargeFxHost := preload(
	"res://scripts/tower_ascent/tower_floor_ember_charge_fx_host.gd"
)

const BACKGROUND_COLOR := Color(0.02, 0.02, 0.05)
const TOWER_PLAYFIELD_ONLY_NONCOMBAT_PHASES := [
	"ROUTE_AIM",
	"ENDING_CHOICE",
	"RUN_SETTLEMENT",
	"FAKE_ENDING_TEASER",
	"GAUNTLET_TRANSITION",
]

var _arity_cache: Dictionary = {}
# 좌측 레터박스 퍽 스트립 렌더러(드로어 소유 — 엔트리 캐시는 렌더러 내부
# 소유, 투영 cache_signature/리비전 키로 무효화).
var hud_strip_renderer: Object = null
var _perk_hud_strip_enabled := false
var _perk_hud_activation_fx_host: Node2D = null
var _perk_hud_activation_modal_gate: Object = BattleSceneModalGateController.new()
var _perk_hud_activation_fx_host_rebuild_pending := false
var _perk_hud_activation_fx_host_rebuild_seed_snapshot: Dictionary = {}
# 층 전환 불씨 비행 호스트(피드백25 E1). 부트 프리웜이 만들어 붙이고 드로어가 소유한다.
var _floor_ember_charge_fx_host: Node2D = null


func _init(perk_hud_strip_enabled: bool = PerkHudStrip.PERK_HUD_STRIP_ENABLED) -> void:
	# The service catalog constructs the drawer during boot. Build the fixed six-
	# slot pool only for the explicit enabled renderer fixture (PW-6 product is off).
	_perk_hud_strip_enabled = perk_hud_strip_enabled
	if not _perk_hud_strip_enabled:
		return
	hud_strip_renderer = PerkHudStrip.new()
	_perk_hud_activation_fx_host = RuntimePerkHudActivationFxHost.new()
	_perk_hud_activation_fx_host.prepare()


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	_perk_hud_activation_fx_host_rebuild_pending = false
	_perk_hud_activation_fx_host_rebuild_seed_snapshot = {}
	if is_instance_valid(_perk_hud_activation_fx_host):
		# The drawer owns this Node whether it is still unattached or has already
		# become a canvas child. RefCounted destruction must release it explicitly.
		_perk_hud_activation_fx_host.free()
	_perk_hud_activation_fx_host = null
	if is_instance_valid(_floor_ember_charge_fx_host):
		_floor_ember_charge_fx_host.tear_down()
		if _floor_ember_charge_fx_host.get_parent() != null:
			_floor_ember_charge_fx_host.get_parent().remove_child(_floor_ember_charge_fx_host)
		_floor_ember_charge_fx_host.free()
	_floor_ember_charge_fx_host = null


func draw(canvas: CanvasItem, registry: Object, config: Dictionary = {}) -> void:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var total_start: int = _perf_begin(perf_logger)
	var sample_start: int = _perf_begin(perf_logger)
	var surface: Dictionary = _build_draw_surface(canvas, registry, config)
	_perf_end(perf_logger, "draw.scene.surface", sample_start)
	if surface.is_empty():
		_perf_end(perf_logger, "draw.scene.total", total_start)
		return
	var view_size: Vector2 = _get_vector2(surface, "view_size", Vector2.ZERO)
	var layout: Dictionary = surface.get("layout", {})
	var soul_state: Object = _get_cached_instance(registry, "boss_soul_ascension_state")
	if soul_state != null:
		soul_state.sync_layout(_get_vector2(layout, "game_offset", Vector2.ZERO), _get_vector2(layout, "game_size", Vector2(760, 750)))
	var loot_state: Object = _get_instance(registry, "victory_loot_phase_state")
	var reward_pick_external_modal_active := (
		loot_state != null
		and loot_state.has_method("is_reward_pick_external_modal_active")
		and bool(loot_state.is_reward_pick_external_modal_active())
	)
	VictoryHighlightPillarTrace.trace_draw_pass("battle_scene", canvas, registry, view_size, layout)
	sample_start = _perf_begin(perf_logger)
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), BACKGROUND_COLOR)
	_perf_end(perf_logger, "draw.scene.background", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_pillar_scene(canvas, registry, view_size, layout)
	_perf_end(perf_logger, "draw.scene.pillar_scene", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_tower_noncombat_node_background(canvas, registry, view_size)
	_perf_end(perf_logger, "draw.scene.tower_noncombat_background", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_transformed_playfield_scene(canvas, registry, surface)
	_perf_end(perf_logger, "draw.scene.playfield", sample_start)
	if float(surface.get("width", 760.0)) > PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH:
		if PlayfieldWidthPolicy.is_full_bleed(float(surface.get("width", 760.0))):
			var edge_decor := _get_cached_instance(registry, "stage1_pillar_background")
			if edge_decor != null:
				edge_decor.draw_edge_decor_overlay(canvas, view_size, layout.game_offset, layout.game_size)
		_draw_pillar_hud_scene(canvas, registry, view_size, layout, _get_context_owner(canvas, surface))
	sample_start = _perf_begin(perf_logger)
	# 보스 스킬카드 호버 툴팁은 자리를 유지한 채 퍽 스트립 다음에 그린다(스트립이 덮지 않게).
	BossSkillCardHudSpec.begin_tooltip_deferral()
	_draw_post_playfield_pillar_hud(canvas, registry, view_size, layout)
	_perf_end(perf_logger, "draw.scene.post_pillar_hud", sample_start)
	sample_start = _perf_begin(perf_logger)
	var perk_hud_hover: Variant = _draw_perk_hud_strip(canvas, registry, view_size, layout)
	BossSkillCardHudSpec.flush_deferred_tooltip(canvas)
	_perf_end(perf_logger, "draw.scene.perk_hud_strip", sample_start)
	sample_start = _perf_begin(perf_logger)
	if not reward_pick_external_modal_active:
		_draw_hud_overlays(canvas, registry, view_size, layout)
		_draw_perk_hud_strip_tooltip(canvas, registry, view_size, perk_hud_hover)
		if not EmberRunHudProjection.should_defer_top_bar(registry):
			_draw_top_bar_currency_tooltip(canvas, registry)
	_perf_end(perf_logger, "draw.scene.hud_overlays", sample_start)
	sample_start = _perf_begin(perf_logger)
	preload("res://scripts/core/meta_screen_perf.gd").enter(perf_logger, "draw.reward_pick")
	_draw_tower_reward_pick(canvas, registry, view_size)
	_draw_tower_reward_chosik_orbs(canvas, registry, _get_context_owner(canvas, surface))
	preload("res://scripts/core/meta_screen_perf.gd").leave()
	_perf_end(perf_logger, "draw.scene.tower_reward_pick", sample_start)
	if reward_pick_external_modal_active:
		sample_start = _perf_begin(perf_logger)
		preload("res://scripts/core/meta_screen_perf.gd").enter(perf_logger, "draw.reward_external")
		_draw_hud_overlays(canvas, registry, view_size, layout)
		preload("res://scripts/core/meta_screen_perf.gd").leave()
		_perf_end(perf_logger, "draw.scene.reward_external_modal", sample_start)
	sample_start = _perf_begin(perf_logger)
	preload("res://scripts/core/meta_screen_perf.gd").enter(perf_logger, "draw.tower_map")
	_draw_tower_ascent_fullscreen_map(canvas, registry, view_size)
	preload("res://scripts/core/meta_screen_perf.gd").leave()
	_perf_end(perf_logger, "draw.scene.tower_fullscreen_map", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_tower_modal_mythic_activation(canvas, registry, view_size)
	_perf_end(perf_logger, "draw.scene.tower_modal_mythic_activation", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_top_bar_over_screen_space_surface(canvas, registry, view_size, layout)
	_sync_floor_ember_charge_fx(registry, view_size)
	if EmberRunHudProjection.should_defer_top_bar(registry):
		_draw_top_bar_currency_tooltip(canvas, registry)
	_perf_end(perf_logger, "draw.scene.top_bar_over_surface", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_tower_ascent_fullscreen_fade(canvas, registry, view_size)
	_perf_end(perf_logger, "draw.scene.tower_fullscreen_fade", sample_start)
	_perf_end(perf_logger, "draw.scene.total", total_start)


# 좌측 레터박스 퍽 스트립: 게이트는 levels OR 표시 투영 엔트리 — 일반 퍽
# 레벨이 비어도 신비의 주사위 전용 투영이 스트립을 열 수 있어야 하므로
# 레벨-공백 조기 반환을 두지 않는다.
func _draw_perk_hud_strip(canvas: CanvasItem, registry: Object, view_size: Vector2, layout: Dictionary) -> Variant:
	if not _perk_hud_strip_enabled:
		return null
	if hud_strip_renderer == null or not hud_strip_renderer.has_method("draw"):
		return null
	var perk_state: Object = _get_instance(registry, "runtime_perk_state")
	var levels: Dictionary = {}
	var display_projection: Dictionary = {}
	if perk_state != null:
		var levels_value: Variant = perk_state.get("runtime_skill_levels")
		if levels_value is Dictionary:
			levels = levels_value
		if perk_state.has_method("get_perk_fusion_display_projection"):
			display_projection = perk_state.get_perk_fusion_display_projection()
	if not bool(hud_strip_renderer.has_visible_entries(levels, display_projection)):
		_suspend_perk_hud_activation_fx(perk_state)
		return null
	var perk_catalog: Object = _get_instance(registry, "runtime_perk_catalog")
	var perk_icon_renderer: Object = _get_instance(registry, "runtime_perk_icon_renderer")
	var game_offset: Vector2 = _get_vector2(layout, "game_offset", Vector2.ZERO)
	var game_size: Vector2 = _get_vector2(layout, "game_size", view_size)
	var pointer_position: Vector2 = hud_strip_renderer.POINTER_OUTSIDE_VIEW
	var viewport := canvas.get_viewport() if canvas != null else null
	if viewport != null:
		pointer_position = viewport.get_mouse_position()
	var hover_receipt: Variant = hud_strip_renderer.draw(
		canvas,
		levels,
		perk_catalog,
		perk_icon_renderer,
		game_offset,
		game_size,
		display_projection,
		pointer_position
	)
	_emit_deferred_perk_hud_activations(registry, perk_state)
	_update_perk_hud_activation_fx(
		canvas,
		registry,
		perk_state,
		levels,
		perk_catalog,
		display_projection,
		game_offset,
		game_size
	)
	if hover_receipt is Dictionary:
		(hover_receipt as Dictionary)["levels"] = levels
		(hover_receipt as Dictionary)["perk_catalog"] = perk_catalog
		(hover_receipt as Dictionary)["perk_state"] = perk_state
		(hover_receipt as Dictionary)["pointer_position"] = pointer_position
	return hover_receipt


func _emit_deferred_perk_hud_activations(registry: Object, perk_state: Object) -> void:
	if (
		perk_state == null
		or not perk_state.has_method("has_runtime_perk_hud_deferred_activations")
		or not bool(perk_state.has_runtime_perk_hud_deferred_activations())
		or not perk_state.has_method("take_runtime_perk_hud_deferred_activations")
	):
		return
	if _is_perk_hud_activation_fx_blocked(registry, perk_state):
		return
	var activations_value: Variant = perk_state.take_runtime_perk_hud_deferred_activations()
	if not (activations_value is Array):
		return
	for activation_value: Variant in activations_value:
		if not (activation_value is Dictionary):
			continue
		var activation: Dictionary = activation_value
		var metadata_value: Variant = activation.get("metadata", {})
		var metadata: Dictionary = metadata_value if metadata_value is Dictionary else {}
		RuntimePerkActivationNotifier.notify_runtime_state(
			perk_state,
			str(activation.get("perk_id", "")),
			str(activation.get("event_kind", "")),
			metadata
		)


func _update_perk_hud_activation_fx(
	canvas: CanvasItem,
	registry: Object,
	perk_state: Object,
	levels: Dictionary,
	perk_catalog: Object,
	display_projection: Dictionary,
	game_offset: Vector2,
	game_size: Vector2
) -> void:
	var activation_snapshot := _get_perk_hud_activation_snapshot(perk_state)
	if not _perk_hud_strip_enabled:
		return
	if (
		_perk_hud_activation_fx_host == null
		or not is_instance_valid(_perk_hud_activation_fx_host)
	):
		_request_perk_hud_activation_fx_host_rebuild(activation_snapshot)
		return
	if not _perk_hud_activation_fx_host_rebuild_seed_snapshot.is_empty():
		var seed_snapshot := _perk_hud_activation_fx_host_rebuild_seed_snapshot
		_perk_hud_activation_fx_host_rebuild_seed_snapshot = {}
		_perk_hud_activation_fx_host.suspend(seed_snapshot)
	if not bool(_perk_hud_activation_fx_host.needs_layout_sync(activation_snapshot)):
		return
	if _is_perk_hud_activation_fx_blocked(registry, perk_state):
		_perk_hud_activation_fx_host.suspend(activation_snapshot)
		return
	_sync_perk_hud_activation_fx(
		canvas,
		activation_snapshot,
		levels,
		perk_catalog,
		display_projection,
		game_offset,
		game_size
	)


func _sync_perk_hud_activation_fx(
	canvas: CanvasItem,
	snapshot: Dictionary,
	levels: Dictionary,
	perk_catalog: Object,
	display_projection: Dictionary,
	game_offset: Vector2,
	game_size: Vector2
) -> void:
	if (
		_perk_hud_activation_fx_host == null
		or not is_instance_valid(_perk_hud_activation_fx_host)
	):
		_request_perk_hud_activation_fx_host_rebuild(snapshot)
		return
	var entries: Array = hud_strip_renderer.get_strip_entries_cached(
		levels,
		perk_catalog,
		display_projection
	)
	var strip_layout: Dictionary = hud_strip_renderer.get_strip_layout(
		entries.size(),
		game_offset,
		game_size
	)
	if entries.is_empty() or not bool(strip_layout.get("visible", false)):
		_perk_hud_activation_fx_host.suspend(snapshot)
		return
	_perk_hud_activation_fx_host.request_attach(canvas)
	_perk_hud_activation_fx_host.sync_from_snapshot(
		snapshot,
		entries,
		strip_layout,
		hud_strip_renderer,
		BattleRenderQuality.is_fps_cap_lod_active(),
		BattleRenderQuality.is_high_refresh_lod_active()
	)


func _suspend_perk_hud_activation_fx(perk_state: Object) -> void:
	if (
		_perk_hud_activation_fx_host == null
		or not is_instance_valid(_perk_hud_activation_fx_host)
	):
		return
	_perk_hud_activation_fx_host.suspend(_get_perk_hud_activation_snapshot(perk_state))


func _request_perk_hud_activation_fx_host_rebuild(seed_snapshot: Dictionary = {}) -> void:
	if not _perk_hud_strip_enabled:
		return
	if _perk_hud_activation_fx_host_rebuild_seed_snapshot.is_empty():
		_perk_hud_activation_fx_host_rebuild_seed_snapshot = seed_snapshot
	if _perk_hud_activation_fx_host_rebuild_pending:
		return
	_perk_hud_activation_fx_host_rebuild_pending = true
	Callable(self, "_rebuild_perk_hud_activation_fx_host").call_deferred()


func _rebuild_perk_hud_activation_fx_host() -> void:
	_perk_hud_activation_fx_host_rebuild_pending = false
	if not _perk_hud_strip_enabled:
		return
	if (
		_perk_hud_activation_fx_host != null
		and is_instance_valid(_perk_hud_activation_fx_host)
	):
		return
	_perk_hud_activation_fx_host = RuntimePerkHudActivationFxHost.new()
	_perk_hud_activation_fx_host.prepare()


func _is_perk_hud_activation_fx_blocked(registry: Object, perk_state: Object) -> bool:
	if (
		_perk_hud_activation_modal_gate != null
		and _perk_hud_activation_modal_gate.should_block_battle_physics(
			Callable(self, "_get_cached_instance_for_modal_gate").bind(registry)
		)
	):
		return true
	var scoreboard_state: Object = _get_cached_instance(registry, "scoreboard_state")
	if _object_bool_method(scoreboard_state, "is_active"):
		return true
	var round_state: Object = _get_cached_instance(registry, "round_flow_state")
	if _object_bool_method(round_state, "is_waiting_for_serve"):
		return true
	for module_key in ["pause_menu_overlay", "character_info_overlay"]:
		if _object_bool_method(_get_cached_instance(registry, module_key), "is_active"):
			return true
	if perk_state != null:
		for method_name in [
			"is_choice_active",
			"is_perk_fusion_modal_active",
			"is_unlock_showcase_active",
			"is_angel_blessing_modal_active",
		]:
			if _object_bool_method(perk_state, method_name):
				return true
	var loot_state: Object = _get_cached_instance(registry, "victory_loot_phase_state")
	if _object_bool_method(loot_state, "is_reward_pick_active"):
		return true
	return _is_tower_fullscreen_surface_active(registry)


func _is_tower_fullscreen_surface_active(registry: Object) -> bool:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("get_phase_name"):
		return false
	if (
		flow_owner.has_method("is_map_overlay_closing")
		and bool(flow_owner.is_map_overlay_closing())
	):
		return true
	var phase_name := str(flow_owner.get_phase_name())
	var transition_visual_model: Dictionary = (
		flow_owner.get_map_transition_visual_model()
		if flow_owner.has_method("get_map_transition_visual_model")
		else {}
	)
	return TowerAscentScreenSpaceSurfacePolicy.uses_screen_space_flow_phase(
		phase_name,
		transition_visual_model
	)


func _get_cached_instance_for_modal_gate(key: String, registry: Object) -> Object:
	return _get_cached_instance(registry, key)


func _object_bool_method(target: Object, method_name: String) -> bool:
	return (
		target != null
		and is_instance_valid(target)
		and target.has_method(method_name)
		and bool(target.call(method_name))
	)


func _get_perk_hud_activation_snapshot(perk_state: Object) -> Dictionary:
	if (
		perk_state != null
		and perk_state.has_method("get_runtime_perk_hud_activation_snapshot")
	):
		var snapshot_value: Variant = perk_state.get_runtime_perk_hud_activation_snapshot()
		if snapshot_value is Dictionary:
			return snapshot_value
	return {}


# 22-9 강도 3단 비교 캡처용. 생산 기본값은 호스트의 ACTIVE_INTENSITY_TIER 이고
# 이 경로는 QA 하네스에서만 호출한다.
func set_perk_hud_activation_fx_intensity_tier_for_test(tier: String) -> void:
	if (
		_perk_hud_activation_fx_host == null
		or not is_instance_valid(_perk_hud_activation_fx_host)
	):
		return
	_perk_hud_activation_fx_host.set_intensity_tier(tier)


func get_perk_hud_activation_fx_status_for_test() -> Dictionary:
	if (
		_perk_hud_activation_fx_host == null
		or not is_instance_valid(_perk_hud_activation_fx_host)
	):
		return {}
	return _perk_hud_activation_fx_host.get_pipeline_status()


func suspend_runtime_perk_activation_fx(registry: Object) -> void:
	var perk_state: Object = _get_cached_instance(registry, "runtime_perk_state")
	_suspend_perk_hud_activation_fx(perk_state)
	# 층 전환 불씨 비행(E1)의 무대는 탑 MAP_TRANSITION 자체인데, 그 국면이 프론트모스트 오버레이로 잡혀
	# 이 suspend 가 매 프레임 온다. 무대 안에서 닫으면 같은 프레임의 sync 가 시작한 비행(실플레이 미표시 사고
	# 2026-09-14)이나 스킵 뒤 모델이 꺼진 채 호스트가 마쳐야 하는 마지막 헤일로(리뷰 P2)가 그리기 전에 사라진다.
	# 무대 안 수명은 호스트의 sync/자기 종료가 맡고, 무대(충전 또는 그 국면)를 떠난 뒤에만 여기서 닫는다.
	if (
		is_instance_valid(_floor_ember_charge_fx_host)
		and _floor_ember_charge_fx_host.playing
		and not _is_floor_ember_charge_stage_active(registry)
	):
		_floor_ember_charge_fx_host.tear_down()


# 층 전환 불씨 비행(피드백25 E1): 부트 단계가 호스트를 만들고 배틀 캔버스 직속 자식으로 붙인다.
# 첫 호출은 풀 생성 + 오프스크린 워밍 드로우, 다음 호출이 true 로 닫는다(E3 선례).
func prewarm_floor_ember_charge_fx(canvas: Node) -> bool:
	if not is_instance_valid(_floor_ember_charge_fx_host):
		_floor_ember_charge_fx_host = FloorEmberChargeFxHost.new()
	if canvas is Node and _floor_ember_charge_fx_host.get_parent() == null:
		_floor_ember_charge_fx_host.attach(canvas)
	return bool(_floor_ember_charge_fx_host.prewarm())


func get_floor_ember_charge_fx_host() -> Node2D:
	return _floor_ember_charge_fx_host if is_instance_valid(_floor_ember_charge_fx_host) else null


# 살아 있는 B 충전 모델, 또는 그 무대인 탑 MAP_TRANSITION 국면(스킵 뒤 모델은 꺼져도 국면은 이어진다).
func _is_floor_ember_charge_stage_active(registry: Object) -> bool:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("get_floor_ember_charge_visual_model"):
		return false
	if bool(flow_owner.get_floor_ember_charge_visual_model().get("active", false)):
		return true
	return (
		flow_owner.has_method("is_active") and bool(flow_owner.is_active())
		and flow_owner.has_method("get_phase_name") and str(flow_owner.get_phase_name()) == "MAP_TRANSITION"
	)


# B 의 시각 모델만 읽어 호스트에 넘긴다(그리기 소유만). 후행 띠 패스 뒤 = 띠 위. 모델이 없거나
# count 0 이면 호스트가 스스로 닫히므로 매 프레임 비용은 캐시 조회 + 딕셔너리 읽기뿐이다.
func _sync_floor_ember_charge_fx(registry: Object, view_size: Vector2) -> void:
	var host := _floor_ember_charge_fx_host
	if host == null or not is_instance_valid(host):
		return
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	if flow_owner == null or not flow_owner.has_method("get_floor_ember_charge_visual_model"):
		if host.playing:
			host.tear_down()
		return
	host.sync(
		flow_owner.get_floor_ember_charge_visual_model(), Rect2(Vector2.ZERO, view_size),
		BattleRenderQuality.is_fps_cap_lod_active() or BattleRenderQuality.is_high_refresh_lod_active()
	)


func _draw_perk_hud_strip_tooltip(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2,
	hover_receipt: Variant
) -> void:
	if not _perk_hud_strip_enabled:
		return
	if not (hover_receipt is Dictionary):
		return
	var receipt: Dictionary = hover_receipt
	var perk_state: Object = receipt.get("perk_state", null)
	var perk_catalog: Object = receipt.get("perk_catalog", null)
	if perk_state == null or perk_catalog == null:
		return
	# Snapshot and canonical presented-entry construction are deliberately lazy:
	# the strip rect hit above must succeed before either large structure exists.
	var runtime_snapshot: Variant = null
	if perk_state.has_method("get_snapshot"):
		runtime_snapshot = perk_state.get_snapshot()
	var presented_entries: Array = CharacterInfoOverlayPerkPresenter.build_acquired_perks(
		receipt.get("levels", {}) as Dictionary,
		perk_catalog,
		perk_state,
		runtime_snapshot
	)
	var tooltip_model: Dictionary = hud_strip_renderer.build_hover_tooltip_model(
		receipt,
		presented_entries
	)
	if tooltip_model.is_empty():
		return
	var info_overlay: Object = _get_cached_instance(registry, "character_info_overlay")
	if info_overlay == null:
		info_overlay = _get_instance(registry, "character_info_overlay")
	if info_overlay == null or not info_overlay.has_method("_draw_tooltip"):
		return
	var perk_icon_renderer: Object = _get_instance(registry, "runtime_perk_icon_renderer")
	info_overlay._draw_tooltip(
		canvas,
		tooltip_model,
		receipt.get("pointer_position", Vector2.ZERO) as Vector2,
		view_size,
		ThemeDB.fallback_font,
		perk_icon_renderer
	)


# 상단 띠 금화·무혼·불씨 툴팁. 호버 판정과 히트 사각은 필러 단계의 draw_top_mini 가 남기고, 판은 여기
# HUD 오버레이 단계에서 그린다 — 필러 단계에서 그리면 뒤에 오는 플레이필드가 띠 아래로 내려온 판을
# 덮는다(코덱스 리뷰 9/12, 퍽 스트립 툴팁과 같은 자리). 렌더러는 캐시 조회만(GRT-003).
func _draw_top_bar_currency_tooltip(canvas: CanvasItem, registry: Object) -> void:
	var scoreboard: Object = _get_cached_instance(registry, "scoreboard_renderer")
	if scoreboard == null or not scoreboard.has_method("draw_top_bar_tooltip_overlay"):
		return
	scoreboard.draw_top_bar_tooltip_overlay(canvas)


func draw_playfield_underlay(canvas: CanvasItem, registry: Object, config: Dictionary = {}) -> void:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var total_start: int = _perf_begin(perf_logger)
	var sample_start: int = _perf_begin(perf_logger)
	var surface: Dictionary = _build_draw_surface(canvas, registry, config)
	_perf_end(perf_logger, "draw.scene_underlay.surface", sample_start)
	if surface.is_empty():
		_perf_end(perf_logger, "draw.scene_underlay.total", total_start)
		return
	var view_size: Vector2 = _get_vector2(surface, "view_size", Vector2.ZERO)
	sample_start = _perf_begin(perf_logger)
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), BACKGROUND_COLOR)
	_perf_end(perf_logger, "draw.scene_underlay.background", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_tower_noncombat_node_background(canvas, registry, view_size)
	_perf_end(perf_logger, "draw.scene_underlay.tower_noncombat_background", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_transformed_playfield_scene(canvas, registry, surface)
	_perf_end(perf_logger, "draw.scene_underlay.playfield", sample_start)
	_perf_end(perf_logger, "draw.scene_underlay.total", total_start)


func draw_pillar_overlay(canvas: CanvasItem, registry: Object, config: Dictionary = {}) -> void:
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var total_start: int = _perf_begin(perf_logger)
	var sample_start: int = _perf_begin(perf_logger)
	var surface: Dictionary = _build_draw_surface(canvas, registry, config)
	_perf_end(perf_logger, "draw.pillar_overlay.surface", sample_start)
	if surface.is_empty():
		_perf_end(perf_logger, "draw.pillar_overlay.total", total_start)
		return
	var view_size: Vector2 = _get_vector2(surface, "view_size", Vector2.ZERO)
	var layout: Dictionary = surface.get("layout", {})
	var context_owner: Object = _get_context_owner(canvas, surface)
	VictoryHighlightPillarTrace.trace_draw_pass("pillar_overlay", canvas, registry, view_size, layout)
	if not bool(config.get("skip_background", false)):
		sample_start = _perf_begin(perf_logger)
		_draw_pillar_background_overlay(canvas, registry, view_size, layout, context_owner)
		_perf_end(perf_logger, "draw.pillar_overlay.background", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_pillar_hud_scene(canvas, registry, view_size, layout, context_owner)
	_perf_end(perf_logger, "draw.pillar_overlay.hud", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_post_playfield_pillar_hud(canvas, registry, view_size, layout, context_owner)
	_perf_end(perf_logger, "draw.pillar_overlay.post_hud", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_hud_overlays(canvas, registry, view_size, layout)
	_draw_top_bar_currency_tooltip(canvas, registry)
	_perf_end(perf_logger, "draw.pillar_overlay.hud_overlays", sample_start)
	_perf_end(perf_logger, "draw.pillar_overlay.total", total_start)


func _draw_transformed_playfield_scene(canvas: CanvasItem, registry: Object, surface: Dictionary) -> void:
	var width: float = float(surface.get("width", 760.0))
	var height: float = float(surface.get("height", 750.0))
	var pillar_width: float = float(surface.get("pillar_width", 80.0))
	var transform_state: Dictionary = _resolve_playfield_transform(surface)
	# 노드 FX 스코프도 같은 플레이필드 변환(경화수월 반전)을 받는다 — 축 = 전장 중심(origin 은 셰이크 포함).
	BattleFxRegistry.sync_playfield_mirror(
		canvas,
		bool(transform_state.get("mirrored", false)),
		_get_vector2(transform_state, "origin", Vector2.ZERO).x
		- width * absf(_get_vector2(transform_state, "scale", Vector2.ONE).x) * 0.5
	)
	# 풀블리드 세로 레터박스 띠 두께(전장 단위): 탑 비전투 패널 덮개가 띠까지 덮는 데 쓴다(PW-11).
	transform_state["letterbox_band"] = TowerNoncombatPanel.WideFloor.grade_band_field_px(surface, width)
	canvas.draw_set_transform(
		_get_vector2(transform_state, "origin", Vector2.ZERO),
		0.0,
		_get_vector2(transform_state, "scale", Vector2.ONE)
	)
	if _should_draw_tower_battle_playfield(registry):
		# 스테이지 2 원본 파리티 = **통합 카메라**. 실전 루프
		# (`pingfighter.py:191379~191458`)는 셰이크가 있으면 SCREEN 을 temp
		# surface 로 바꿔 그리는데, 스테이지 2 는 `stage2_unified_camera` 로
		# `screen_shake_offset_x/y` 를 **일시적으로 0 으로 만든 뒤**(:191386)
		# `draw_field()` + `draw_objects()` 를 돌린다. 즉 temp 위에서는 배경도
		# 액터도 오프셋이 없다. 마지막에 오프셋을 되돌리고
		# `SCREEN.blit(temp_surface, (shake_x, shake_y))`(:191458) 로 배경·액터를
		# 포함한 **월드 전체를 한 번** 민다. 원본 주석 그대로 "월드 전체를 한 번에
		# 흔들어야 지면이 들썩이는 느낌이 산다".
		#
		# 그래서 셰이크는 이 변환 하나가 소유하고 여기에는 ZERO 를 넘긴다.
		# ⚠ 액터에 -shake(3a369fbea) 나 +shake(801343eb5) 를 실어 배경과
		# 갈라놓으면 둘 다 원본이 아니다. 전자는 지면이 셰이크를 소비하지 않는
		# 스테이지 2 에서 실제로 움직이는 것을 지우고, 후자는 지면을 고정해
		# 지맥진동의 들썩임을 없앤다.
		_draw_playfield_scene(
			canvas,
			registry,
			Vector2.ZERO,
			width,
			height,
			pillar_width
		)
	else:
		# Tower route aim owns a deliberately small same-scene composition. The
		# full stage pass also owns the previous boss, balloons/obstacles, combat
		# FX, arena art, and the live ball, so restore only the named route slices.
		_draw_tower_ascent_playfield_flow_only(canvas, registry, width, height, transform_state)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_stage_post_playfield_presentation(canvas, registry, surface)


func _should_draw_tower_battle_playfield(registry: Object) -> bool:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	if (
		flow_owner != null
		and flow_owner.has_method("is_active")
		and bool(flow_owner.is_active())
		and flow_owner.has_method("get_phase_name")
		and str(flow_owner.get_phase_name()) == "ROUTE_AIM"
	):
		return false
	return (
		flow_owner == null
		or not flow_owner.has_method(
			"has_renderable_retained_noncombat_node_background"
		)
		or not bool(flow_owner.has_renderable_retained_noncombat_node_background())
	)


func _draw_tower_ascent_playfield_flow_only(
	canvas: CanvasItem,
	registry: Object,
	width: float = 760.0,
	height: float = 750.0,
	transform_state: Dictionary = {}
) -> void:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	if (
		flow_owner == null
		or not flow_owner.has_method("is_active")
		or not bool(flow_owner.is_active())
		or not flow_owner.has_method("draw")
	):
		return
	var phase_name := (
		str(flow_owner.get_phase_name())
		if flow_owner.has_method("get_phase_name")
		else ""
	)
	var transition_visual_model: Dictionary = (
		flow_owner.get_map_transition_visual_model()
		if flow_owner.has_method("get_map_transition_visual_model")
		else {}
	)
	if TowerAscentScreenSpaceSurfacePolicy.uses_playfield_flow_phase(
		phase_name,
		transition_visual_model
	):
		if phase_name == "ROUTE_AIM":
			var playfield_drawer: Object = _get_cached_instance(
				registry,
				"battle_playfield_scene_drawer"
			)
			if playfield_drawer != null:
				if not PlayfieldWidthPolicy.is_full_bleed(width) and playfield_drawer.has_method("draw_tower_route_playfield_border"):
					playfield_drawer.draw_tower_route_playfield_border(
						canvas,
						width,
						height
					)
				if playfield_drawer.has_method("draw_tower_route_player"):
					playfield_drawer.draw_tower_route_player(
						canvas,
						registry,
						Vector2.ZERO
					)
			if (
				playfield_drawer != null
				and playfield_drawer.has_method("draw_tower_route_selector_ball")
			):
				playfield_drawer.draw_tower_route_selector_ball(
					canvas,
					registry,
					Vector2.ZERO,
					width,
					height
				)
		# PW-11: 탑 비전투 패널의 띠 덮개·760 저작 패널 중앙 정렬(전투 플레이필드 전체 패스의
		# battle_playfield_scene_drawer._draw_tower_ascent_flow 와 같은 헬퍼).
		var centered := TowerNoncombatPanel.begin(canvas, phase_name, width, height, transform_state)
		if _method_accepts_argument_count(flow_owner, "draw", 3):
			flow_owner.draw(canvas, width, height)
		else:
			flow_owner.draw(canvas)
		TowerNoncombatPanel.end(canvas, centered, transform_state)


func _resolve_playfield_transform(surface: Dictionary) -> Dictionary:
	var width: float = float(surface.get("width", 760.0))
	var render_scale: float = float(surface.get("render_scale", 1.0))
	var game_offset: Vector2 = _get_vector2(surface, "game_offset", Vector2.ZERO)
	# 통합 카메라: 이 변환 하나가 배경·액터·공·이펙트를 함께 민다
	# (원본 `SCREEN.blit(temp_surface, (shake_x, shake_y))`, pingfighter.py:191458).
	# 여기서 셰이크를 빼고 액터에만 실으면 지면이 고정돼 지맥진동이 죽는다.
	var shake_offset: Vector2 = _get_vector2(surface, "shake_offset", Vector2.ZERO)
	var origin := game_offset + shake_offset * render_scale
	var scale_value := Vector2(render_scale, render_scale)
	var context_owner: Object = _get_context_owner(null, surface)
	# 노드 FX 호스트(node_fx_layout.mirrored)와 같은 판정을 쓴다.
	var mirror_active := BattleSceneOwnerReader.is_alice_mirror_active(context_owner)
	if mirror_active:
		origin.x += width * render_scale
		scale_value.x = -render_scale
	return {"origin": origin, "scale": scale_value, "mirrored": mirror_active}


func _build_draw_surface(canvas: CanvasItem, registry: Object, config: Dictionary = {}) -> Dictionary:
	if canvas == null or registry == null:
		return {}
	# 폭·높이는 항상 owner 폭 정책에서 시작하고, 호출자 config 는 그 위에 덮는다.
	# 공 생성 인트로의 필러 오버레이 호스트처럼 width 없는 config({"skip_background": true})
	# 를 넘기면 예전엔 760 으로 떨어져 와이드 전장 위에 760 배치 HUD 가 한 벌 더 그려졌다
	# (실플레이 2026-09-15, HUD 이중 표시).
	var scene_config: Dictionary = _build_scene_config(registry, _get_context_owner(canvas, config))
	for key in config:
		scene_config[key] = config[key]
	var width: float = float(scene_config.get("width", 760.0))
	var height: float = float(scene_config.get("height", 750.0))
	var pillar_width: float = float(scene_config.get("pillar_width", 80.0))
	var feedback: Object = _get_instance(registry, "battle_feedback_state")
	var view_size: Vector2 = _get_vector2(scene_config, "view_size", Vector2.ZERO)
	if view_size == Vector2.ZERO:
		view_size = canvas.get_viewport_rect().size
	var layout: Dictionary = _build_layout(registry, view_size, width, height)
	var render_scale: float = float(layout.get("render_scale", 1.0))
	var game_offset: Vector2 = _get_vector2(layout, "game_offset", Vector2.ZERO)
	return {
		"width": width,
		"height": height,
		"pillar_width": pillar_width,
		"view_size": view_size,
		"layout": layout,
		"render_scale": render_scale,
		"game_offset": game_offset,
		"shake_offset": _get_shake_offset(feedback),
		"context_owner": config.get("context_owner", canvas),
	}


func _draw_pillar_scene(canvas: CanvasItem, registry: Object, view_size: Vector2, layout: Dictionary) -> void:
	var pillar_draw_pass: Object = _get_instance(registry, "battle_scene_pillar_draw_pass")
	if pillar_draw_pass == null:
		return
	pillar_draw_pass.draw(canvas, registry, view_size, layout)


func _draw_tower_noncombat_node_background(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2
) -> void:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	if (
		flow_owner == null
		or not flow_owner.has_method("draw_retained_noncombat_node_background")
	):
		return
	flow_owner.draw_retained_noncombat_node_background(
		canvas,
		Rect2(Vector2.ZERO, view_size)
	)


func _draw_pillar_hud_scene(canvas: CanvasItem, registry: Object, view_size: Vector2, layout: Dictionary, context_owner: Object = null) -> void:
	var pillar_draw_pass: Object = _get_instance(registry, "battle_scene_pillar_draw_pass")
	if pillar_draw_pass == null or not pillar_draw_pass.has_method("draw_hud_overlay"):
		return
	pillar_draw_pass.draw_hud_overlay(canvas, registry, view_size, layout, context_owner)


func _draw_pillar_background_overlay(canvas: CanvasItem, registry: Object, view_size: Vector2, layout: Dictionary, context_owner: Object = null) -> void:
	var pillar_draw_pass: Object = _get_instance(registry, "battle_scene_pillar_draw_pass")
	if pillar_draw_pass == null or not pillar_draw_pass.has_method("draw_background_overlay"):
		return
	pillar_draw_pass.draw_background_overlay(canvas, registry, view_size, layout, context_owner)


func _draw_playfield_scene(
	canvas: CanvasItem,
	registry: Object,
	shake_offset: Vector2,
	width: float,
	height: float,
	pillar_width: float
) -> void:
	var playfield_drawer: Object = _get_instance(registry, "battle_playfield_scene_drawer")
	if playfield_drawer == null:
		return
	playfield_drawer.draw(
		canvas,
		registry,
		shake_offset,
		width,
		height,
		pillar_width
	)


func _draw_stage_post_playfield_presentation(
	canvas: CanvasItem,
	registry: Object,
	surface: Dictionary
) -> void:
	var context_owner: Object = _get_context_owner(canvas, surface)
	if (
		int(BattleSceneOwnerReader.get_value(context_owner, "current_stage", 1)) != 3
		or str(BattleSceneOwnerReader.get_value(context_owner, "stage_boss_variant", "")) != "alice"
		or not bool(BattleSceneOwnerReader.get_value(
			context_owner,
			"stage3_alice_mirror_active",
			false
		))
	):
		return
	var playfield_drawer: Object = _get_instance(registry, "battle_playfield_scene_drawer")
	if playfield_drawer != null and playfield_drawer.has_method("draw_stage_post_playfield"):
		playfield_drawer.draw_stage_post_playfield(canvas, registry, surface)


func _draw_hud_overlays(canvas: CanvasItem, registry: Object, _view_size: Vector2, _layout: Dictionary) -> void:
	var tower_flow_owner: Object = _get_cached_instance(
		registry,
		"tower_ascent_flow_owner"
	)
	if (
		tower_flow_owner != null
		and tower_flow_owner.has_method("has_pending_guardian_spring_chosik_swap")
		and bool(tower_flow_owner.call("has_pending_guardian_spring_chosik_swap"))
	):
		# The detached Spring host draws this modal after the fullscreen Tower
		# map. Do not spend a second full overlay pass underneath that map.
		return
	var perf_logger: Object = _get_instance(registry, "battle_perf_logger")
	var perk_renderer: Object = _get_instance(registry, "runtime_perk_overlay_renderer")
	if perk_renderer == null or not perk_renderer.has_method("draw"):
		return
	var perk_state: Object = _get_instance(registry, "runtime_perk_state")
	# 탑 모달(보상 카드·노드 모달)이 열려 있으면 삼재개문 발동 연출은 아래 전용 패스가 모달 위에
	# 그린다. 여기서도 넘기면 같은 프레임에 모달 밑으로 한 번 더 그려지므로 그때는 넘기지 않는다.
	var mythic_item_runtime: Object = (
		null
		if _tower_modal_owns_mythic_activation(registry)
		else _get_instance(registry, "mythic_item_runtime")
	)
	if (
		_method_accepts_argument_count(perk_renderer, "has_visible_effects", 2)
		and not bool(perk_renderer.has_visible_effects(perk_state, mythic_item_runtime))
	):
		return
	var perk_catalog: Object = _get_instance(registry, "runtime_perk_catalog")
	var perk_icon_renderer: Object = _get_instance(registry, "runtime_perk_icon_renderer")
	if _method_accepts_argument_count(perk_renderer, "draw", 7):
		perk_renderer.draw(canvas, perk_state, perk_catalog, _view_size, perk_icon_renderer, mythic_item_runtime, perf_logger)
	else:
		perk_renderer.draw(canvas, perk_state, perk_catalog, _view_size, perk_icon_renderer, mythic_item_runtime)


func _draw_tower_ascent_fullscreen_map(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2
) -> void:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	var phase_name := (
		str(flow_owner.get_phase_name())
		if flow_owner != null and flow_owner.has_method("get_phase_name")
		else ""
	)
	var overlay_closing := (
		flow_owner != null
		and flow_owner.has_method("is_map_overlay_closing")
		and bool(flow_owner.is_map_overlay_closing())
	)
	var transition_visual_model: Dictionary = (
		flow_owner.get_map_transition_visual_model()
		if flow_owner != null and flow_owner.has_method("get_map_transition_visual_model")
		else {}
	)
	if (
		flow_owner == null
		or (
			not overlay_closing
			and not TowerAscentScreenSpaceSurfacePolicy.uses_screen_space_flow_phase(
				phase_name,
				transition_visual_model
			)
		)
		or not flow_owner.has_method("draw_fullscreen_surface")
	):
		return
	var walker_model := _build_tower_map_walker_model(canvas)
	var scoreboard: Object = _get_cached_instance(registry, "scoreboard_renderer")
	if scoreboard != null and scoreboard.has_method("get_top_bar_layout"):
		var board_rect: Rect2 = scoreboard.get_top_bar_layout().get("board_rect", Rect2())
		if board_rect.has_area():
			walker_model["top_bar_reserved_bottom"] = board_rect.end.y
	if _method_accepts_argument_count(flow_owner, "draw_fullscreen_surface", 3):
		flow_owner.draw_fullscreen_surface(
			canvas,
			Rect2(Vector2.ZERO, view_size),
			walker_model
		)
	else:
		flow_owner.draw_fullscreen_surface(canvas, Rect2(Vector2.ZERO, view_size))


func _draw_tower_ascent_fullscreen_fade(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2
) -> void:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	if (
		flow_owner == null
		or not flow_owner.has_method("draw_fullscreen_fade")
		or not flow_owner.has_method("is_active")
		or not bool(flow_owner.is_active())
	):
		return
	flow_owner.draw_fullscreen_fade(canvas, Rect2(Vector2.ZERO, view_size))


func _build_tower_map_walker_model(canvas: CanvasItem) -> Dictionary:
	var textures_value: Variant = BattleSceneOwnerReader.get_value(canvas, "battle_textures", {})
	if not (textures_value is Dictionary):
		return {}
	var textures := textures_value as Dictionary
	var character_runtime := PlayerCharacterRuntime.new()
	var character_type := character_runtime.normalize(
		BattleSceneOwnerReader.get_value(canvas, "selected_character_type", PlayerCharacterRuntime.SMASHER)
	)
	var left_key := "player_walk_left_texture"
	var right_key := "player_walk_right_texture"
	match character_type:
		PlayerCharacterRuntime.COMMANDO:
			# 호란 회화 걷기(사용자 2026-09-25 "노드지도에서 걸어다닐때 링피아 시트임"): 옛 기본 그립 걷기 시트는
			# 은퇴한 옛 캐릭터(흰 머리·베레모)를 그린다. 전투 걷기와 같은 뒷모습 조준 걷기(가운데 띠)를 쓴다.
			left_key = "commando_player_aim_walk_left_center_sheet"
			right_key = "commando_player_aim_walk_right_center_sheet"
		PlayerCharacterRuntime.VIPER:
			left_key = "viper_player_walk_left_sheet"
			right_key = "viper_player_walk_right_sheet"
		PlayerCharacterRuntime.OPTIMUS:
			left_key = "optimus_player_walk_left_sheet"
			right_key = "optimus_player_walk_right_sheet"
		PlayerCharacterRuntime.BLACKSMITH:
			left_key = "blacksmith_player_walk_left_sheet"
			right_key = "blacksmith_player_walk_right_sheet"
	return {
		"left_texture": textures.get(left_key, null),
		"right_texture": textures.get(right_key, null),
		"grid_cols": 4,
		"grid_rows": 2,
		"frame_count": 8,
		"character_type": character_type,
	}


# 삼재개문 발동 연출(mythic 활성 효과)의 탑 모달 위 전용 패스. 퍽 오버레이 패스는 보상 카드와
# 탑 지도/노드 모달보다 먼저 그려져 그 밑에 깔리므로, 탑 모달이 열려 있는 동안은 여기서 한 번만
# 그린다(오버레이 패스에는 그때 mythic 런타임을 넘기지 않는다). 상단 띠·페이드는 그대로 위에 남는다.
func _tower_modal_owns_mythic_activation(registry: Object) -> bool:
	var loot_state: Object = _get_cached_instance(registry, "victory_loot_phase_state")
	if _object_bool_method(loot_state, "is_reward_pick_active"):
		return true
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	return _object_bool_method(flow_owner, "is_active")


func _draw_tower_modal_mythic_activation(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2
) -> void:
	if not _tower_modal_owns_mythic_activation(registry):
		return
	# GRT-003: 드로우 경로에서 콜드 생성하지 않는다. 캐시에 없으면 활성일 수도 없다.
	var mythic_item_runtime: Object = _get_cached_instance(registry, "mythic_item_runtime")
	if (
		mythic_item_runtime == null
		or not mythic_item_runtime.has_method("draw_activation_effect")
		or not _object_bool_method(mythic_item_runtime, "is_activation_effect_active")
	):
		return
	mythic_item_runtime.draw_activation_effect(canvas, view_size)


func _draw_tower_reward_pick(
	canvas: CanvasItem,
	registry: Object,
	view_size: Vector2
) -> void:
	var loot_state: Object = _get_instance(registry, "victory_loot_phase_state")
	if (
		loot_state == null
		or not loot_state.has_method("is_reward_pick_active")
		or not bool(loot_state.is_reward_pick_active())
		or not loot_state.has_method("draw_reward_pick")
	):
		return
	loot_state.draw_reward_pick(canvas, view_size)


# 초식 강화 입구(docs/chosik_socket_upgrade_design.md §3.3). 보상 화면 어둠막이 덮은 왼쪽 아래
# 초식구슬 무리를 이번 프레임 기둥 HUD 가 그린 문맥 그대로 한 번 더 그리고, 그 앞뒤로 강화 표시를
# 얹는다. 보상 화면이 게시판 상태일 때만(강화 모달·외부 모달·지도 미리보기 중에는 그리지 않음).
func _draw_tower_reward_chosik_orbs(canvas: CanvasItem, registry: Object, context_owner: Object) -> void:
	var loot_state: Object = _get_instance(registry, "victory_loot_phase_state")
	if (
		loot_state == null
		or not loot_state.has_method("is_reward_pick_chosik_entry_visible")
		or not bool(loot_state.is_reward_pick_chosik_entry_visible())
	):
		return
	var current_stage := int(BattleSceneOwnerReader.get_value(context_owner, "current_stage", 1))
	var pillar_scene_drawer: Object = _get_stage_instance(registry, current_stage, "pillar_scene_drawer", "stage1_pillar_scene_drawer")
	var hud_scene_drawer: Object = pillar_scene_drawer.get("hud_scene_drawer") if pillar_scene_drawer != null else null
	if hud_scene_drawer == null or not hud_scene_drawer.has_method("draw_skill_orb_cluster_over_surface"):
		return
	loot_state.draw_reward_pick_chosik_orb_layer(canvas, "under")
	var cluster: Dictionary = hud_scene_drawer.draw_skill_orb_cluster_over_surface(canvas, registry)
	if cluster.is_empty():
		return
	loot_state.draw_reward_pick_chosik_orb_layer(canvas, "over", cluster)


# Opaque Tower/reward surfaces precede this immediate pass; the fullscreen
# transition fade follows it. ROUTE_AIM shares the same single submission owner.
func _draw_top_bar_over_screen_space_surface(canvas: CanvasItem, registry: Object, view_size: Vector2, layout: Dictionary) -> void:
	if not EmberRunHudProjection.should_defer_top_bar(registry):
		return
	var draw_context_builder: Object = _get_instance(registry, "battle_draw_context")
	if draw_context_builder == null:
		return
	var context: Dictionary = draw_context_builder.build_pillar_scene_context(
		canvas, view_size, layout, preload("res://scripts/hud/scoreboard_state.gd").TOP_MINI_SCORE_SPARKLE_DURATION
	)
	_append_viper_lod_context(context, registry)
	context["battle_perf_logger"] = _get_instance(registry, "battle_perf_logger")
	context["suppress_boss_skill_hud"] = _should_suppress_tower_boss_skill_hud(registry)
	var current_stage: int = int(context.get("current_stage", 1))
	var pillar_scene_drawer: Object = _get_stage_instance(registry, current_stage, "pillar_scene_drawer", "stage1_pillar_scene_drawer")
	if pillar_scene_drawer == null:
		return
	# Every stage owns this shared HUD producer; use the routed stage's instance,
	# currency projection and geometry, without creating another renderer in draw.
	var hud_scene_drawer: Object = pillar_scene_drawer.get("hud_scene_drawer")
	if hud_scene_drawer == null:
		return
	var states: Dictionary = draw_context_builder.build_pillar_scene_states(registry, current_stage)
	var bar_layout: Dictionary = resolve_over_surface_top_bar_layout(registry, view_size, layout, context, current_stage)
	hud_scene_drawer.draw_top_bar(
		canvas, context, registry, states,
		_get_vector2(bar_layout, "game_offset", Vector2.ZERO), _get_vector2(bar_layout, "game_size", view_size),
		float(Time.get_ticks_msec()) / 1000.0, true
	)
	var loot: Object = _get_cached_instance(registry, "victory_loot_phase_state")
	if loot != null and loot.has_method("draw_top_bar_absorption") and not _is_tower_fullscreen_surface_active(registry) \
		and not (loot.has_method("is_reward_pick_external_modal_active") and bool(loot.is_reward_pick_external_modal_active())):
		loot.draw_top_bar_absorption(canvas)


# 스크린 스페이스 표면(NPC 대화·보상·경로 등) 위 상단 띠의 기하. 띠는 국면 폭(NODE_MODAL 등은 760)이 아니라
# 이 층의 데스크톱 전장 폭(풀블리드)에 앵커된다: 전투와 같은 자리·같은 전폭(실플레이 7차, 2026-09-16: 760 기하로
# 그려져 오른쪽 끝이 비었다). 풀블리드가 아닌 층/모바일(760)은 국면 layout 그대로. context 의 width/game_offset/
# game_size 도 띠 기하에 맞춰 덮어쓴다(재화·힌트 히트 사각이 같은 기하를 쓰도록).
func resolve_over_surface_top_bar_layout(registry: Object, view_size: Vector2, layout: Dictionary, context: Dictionary, current_stage: int) -> Dictionary:
	var bar_width := PlayfieldWidthPolicy.width_for_stage(current_stage)
	if not PlayfieldWidthPolicy.is_full_bleed(bar_width) or PlayfieldWidthPolicy.is_full_bleed(float(context.get("width", 760.0))):
		return layout
	var bar_layout: Dictionary = _build_layout(registry, view_size, bar_width, float(context.get("height", 750.0)))
	context["width"] = bar_width
	context["game_offset"] = _get_vector2(bar_layout, "game_offset", Vector2.ZERO)
	context["game_size"] = _get_vector2(bar_layout, "game_size", view_size)
	return bar_layout


func _draw_post_playfield_pillar_hud(canvas: CanvasItem, registry: Object, view_size: Vector2, layout: Dictionary, context_owner: Object = null) -> void:
	var draw_context_builder: Object = _get_instance(registry, "battle_draw_context")
	var context: Dictionary = {}
	var context_source: Object = context_owner if context_owner != null else canvas
	if draw_context_builder != null and draw_context_builder.has_method("build_pillar_scene_context"):
		context = draw_context_builder.build_pillar_scene_context(context_source, view_size, layout, 0.0)
	_append_viper_lod_context(context, registry)
	context["battle_perf_logger"] = _get_instance(registry, "battle_perf_logger")
	context["suppress_boss_skill_hud"] = _should_suppress_tower_boss_skill_hud(registry)
	var current_stage: int = int(context.get("current_stage", 1))
	var pillar_scene_drawer: Object = _get_stage_instance(registry, current_stage, "pillar_scene_drawer", "stage1_pillar_scene_drawer")
	if (
		draw_context_builder == null
		or pillar_scene_drawer == null
		or not pillar_scene_drawer.has_method("draw_post_playfield_hud")
	):
		return
	pillar_scene_drawer.draw_post_playfield_hud(
		canvas,
		context,
		registry
	)


func _should_suppress_tower_boss_skill_hud(registry: Object) -> bool:
	var flow_owner: Object = _get_cached_instance(registry, "tower_ascent_flow_owner")
	var phase_name := (
		str(flow_owner.get_phase_name())
		if flow_owner != null and flow_owner.has_method("get_phase_name")
		else ""
	)
	return (
		flow_owner != null
		and flow_owner.has_method("is_active")
		and bool(flow_owner.is_active())
		and (
			phase_name in TOWER_PLAYFIELD_ONLY_NONCOMBAT_PHASES
			or TowerAscentScreenSpaceSurfacePolicy.uses_screen_space_flow_phase(
				phase_name
			)
		)
	)


func _build_layout(registry: Object, view_size: Vector2, width: float, height: float) -> Dictionary:
	var layout_module: Object = _get_instance(registry, "battle_view_layout")
	if layout_module != null:
		return layout_module.build_game_layout(view_size, width, height)
	return {
		"game_size": Vector2(width, height),
		"game_offset": Vector2.ZERO,
		"render_scale": 1.0,
	}


func _get_context_owner(canvas: CanvasItem, surface: Dictionary) -> Object:
	var owner: Variant = surface.get("context_owner", canvas)
	if typeof(owner) == TYPE_OBJECT and owner != null and is_instance_valid(owner):
		return owner as Object
	return canvas


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


func _get_cached_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	return registry.get_cached_instance(key)


func _append_viper_lod_context(context: Dictionary, registry: Object) -> void:
	var jetpack_state: Object = _get_instance(registry, "viper_jetpack_state")
	if jetpack_state == null:
		return
	if "active" in jetpack_state:
		context["viper_jetpack_active"] = bool(jetpack_state.active)
	if jetpack_state.has_method("is_airborne"):
		context["viper_jetpack_airborne"] = bool(jetpack_state.is_airborne(0.1))
	if "air_strike_flash_timer" in jetpack_state:
		context["viper_air_strike_flash_timer"] = float(jetpack_state.air_strike_flash_timer)


func _method_accepts_argument_count(target: Object, method_name: String, arg_count: int) -> bool:
	if target == null:
		return false
	var instance_id: int = target.get_instance_id()
	var by_instance: Variant = _arity_cache.get(instance_id)
	if by_instance is Dictionary:
		var by_method: Variant = (by_instance as Dictionary).get(method_name)
		if by_method is Dictionary:
			var cached: Variant = (by_method as Dictionary).get(arg_count)
			if cached != null:
				return bool(cached)
	var result: bool = false
	for method_info in target.get_method_list():
		if not (method_info is Dictionary):
			continue
		if str(method_info.get("name", "")) != method_name:
			continue
		var args_count: int = 0
		var args_value: Variant = method_info.get("args", [])
		if args_value is Array:
			args_count = args_value.size()
		var default_count: int = 0
		var default_value: Variant = method_info.get("default_args", [])
		if default_value is Array:
			default_count = default_value.size()
		var min_args_count: int = max(0, args_count - default_count)
		result = arg_count >= min_args_count and arg_count <= args_count
		break
	var instance_cache: Dictionary = _arity_cache.get(instance_id, {})
	var method_cache: Dictionary = instance_cache.get(method_name, {})
	method_cache[arg_count] = result
	instance_cache[method_name] = method_cache
	_arity_cache[instance_id] = instance_cache
	return result


func _get_stage_instance(registry: Object, current_stage: int, role: String, fallback_key: String) -> Object:
	var router: Object = _get_instance(registry, "stage_runtime_router")
	if router != null and router.has_method("get_instance"):
		var routed: Object = router.get_instance(registry, current_stage, role)
		if routed != null:
			return routed
	return _get_instance(registry, fallback_key)


func _build_scene_config(registry: Object, owner: Object = null) -> Dictionary:
	var config: Object = _get_instance(registry, "battle_scene_config")
	if config != null and config.has_method("build_draw_context"):
		return config.build_draw_context(owner)
	return {
		"width": 760.0,
		"height": 750.0,
		"pillar_width": 80.0,
	}


func _get_shake_offset(feedback: Object) -> Vector2:
	if feedback != null and feedback.has_method("get_shake_offset"):
		var offset: Variant = feedback.get_shake_offset()
		if offset is Vector2:
			return offset
	return Vector2.ZERO


func _get_vector2(source: Dictionary, key: String, fallback: Vector2) -> Vector2:
	return BattleContextReader.get_vector2(source, key, fallback)


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
