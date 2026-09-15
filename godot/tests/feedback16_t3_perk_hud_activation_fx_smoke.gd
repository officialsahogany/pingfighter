extends SceneTree

# expect-zero-object-leaks
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattlePsoPrewarmer := preload("res://scripts/core/battle_pso_prewarmer.gd")
const BattleSceneFrameController := preload(
	"res://scripts/core/battle_scene_frame_controller.gd"
)
const BattleSceneOverlayFrameController := preload(
	"res://scripts/core/battle_scene_overlay_frame_controller.gd"
)
const BattleSceneShell := preload("res://scripts/core/battle_scene_shell.gd")
const RuntimePerkCatalog := preload(
	"res://scripts/characters/runtime_perk_catalog.gd"
)
const RuntimePerkHudActivationFxHost := preload(
	"res://scripts/hud/runtime_perk_hud_activation_fx_host.gd"
)
const RuntimePerkHudActivationState := preload(
	"res://scripts/characters/runtime_perk_hud_activation_state.gd"
)
const RuntimePerkHudStripRenderer := preload(
	"res://scripts/hud/runtime_perk_hud_strip_renderer.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")

const GAME_OFFSET := Vector2(140.0, 0.0)
const GAME_SIZE := Vector2(760.0, 750.0)

var _failures: Array[String] = []
var _frame_modules: Dictionary = {}
var _lifecycle_drawer: Object = null
var _lifecycle_registry: Object = null
var _suspend_callback_count := 0


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}
	var get_instance_count := 0
	var get_cached_count := 0

	func get_instance(key: String) -> Object:
		get_instance_count += 1
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		get_cached_count += 1
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null


class CountingStripRenderer:
	extends RefCounted

	const POINTER_OUTSIDE_VIEW := Vector2(-1000000.0, -1000000.0)

	var delegate: Object = RuntimePerkHudStripRenderer.new()
	var draw_calls := 0
	var entries_calls := 0
	var layout_calls := 0
	var resolver_calls := 0

	func has_visible_entries(levels: Dictionary, display_projection: Dictionary = {}) -> bool:
		return bool(delegate.has_visible_entries(levels, display_projection))

	func draw(
		_canvas: CanvasItem,
		_levels: Dictionary,
		_catalog: Object,
		_icon_renderer: Object,
		_game_offset: Vector2,
		_game_size: Vector2,
		_display_projection: Dictionary = {},
		_pointer_position: Vector2 = POINTER_OUTSIDE_VIEW
	) -> Variant:
		draw_calls += 1
		return {}

	func get_strip_entries_cached(
		levels: Dictionary,
		perk_catalog: Object,
		display_projection: Dictionary = {}
	) -> Array:
		entries_calls += 1
		return delegate.get_strip_entries_cached(levels, perk_catalog, display_projection)

	func get_strip_layout(
		entry_count: int,
		game_offset: Vector2,
		game_size: Vector2
	) -> Dictionary:
		layout_calls += 1
		return delegate.get_strip_layout(entry_count, game_offset, game_size)

	func resolve_activation_slot_index(perk_id: String, entries: Array) -> int:
		resolver_calls += 1
		return int(delegate.resolve_activation_slot_index(perk_id, entries))

	func get_strip_entry_rect(layout: Dictionary, entry_index: int) -> Rect2:
		return delegate.get_strip_entry_rect(layout, entry_index)


class FakeActiveItemRuntime:
	extends RefCounted

	var elixir_active := false

	func is_elixir_cinematic_active() -> bool:
		return elixir_active

	func is_debug_spawn_menu_open() -> bool:
		return false


class FakeTowerFlow:
	extends RefCounted

	var overlay_closing := false

	func is_active() -> bool:
		return false

	func get_phase_name() -> String:
		return ""

	func get_map_transition_visual_model() -> Dictionary:
		return {}

	func is_map_overlay_closing() -> bool:
		return overlay_closing


class FakeLingpetRuntime:
	extends RefCounted

	var acquire_active := true

	func is_acquire_cutin_active() -> bool:
		return acquire_active


class FakeLoadingDriver:
	extends RefCounted

	func is_stage_transition_loading_active() -> bool:
		return true

	func draw_stage_transition_loading(
		_canvas: CanvasItem,
		_owner: Object,
		_registry: Object,
		_module_getter: Callable,
		_view_size: Vector2
	) -> bool:
		return true


class FakeReadinessController:
	extends RefCounted

	func is_intro_or_warmup_blocking(
		_module_getter: Callable,
		_battle_initialized: bool,
		_stage_landing_intro_started: bool
	) -> bool:
		return false


class FakeBallSpeedDebugOverlay:
	extends RefCounted

	var draw_count := 0

	func is_active() -> bool:
		return true

	func draw(
		_canvas: CanvasItem,
		_owner: Object,
		_view_size: Vector2,
		_registry: Object
	) -> void:
		draw_count += 1


class FakeCutinState:
	extends RefCounted

	func is_active() -> bool:
		return true

	func get_progress() -> float:
		return 0.5


class FakeSkillCutinModule:
	extends RefCounted

	var cutin_state: Object = FakeCutinState.new()

	func is_cutin_active() -> bool:
		return true


class FakeDriveCutinModule:
	extends RefCounted

	var drive_cutin_state: Object = FakeCutinState.new()
	var cutin_state: Object = FakeCutinState.new()

	func is_cutin_active() -> bool:
		return false

	func is_drive_cutin_active() -> bool:
		return true

	func is_drive_cutin_enraged() -> bool:
		return false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_retained_host_pipeline_and_budget()
	await _verify_pso_step24_live_pipeline()
	await _verify_drawer_modal_idle_and_frame_lifecycle()
	await _verify_freed_host_rebuild_boundary()
	_verify_drawer_owned_host_cleanup()
	_verify_shell_suspend_is_cache_only()
	if _failures.is_empty():
		print("feedback16_t3_perk_hud_activation_fx_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_retained_host_pipeline_and_budget() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host := RuntimePerkHudActivationFxHost.new()
	host.prepare()
	canvas.add_child(host)
	var renderer := RuntimePerkHudStripRenderer.new()
	var catalog := RuntimePerkCatalog.new()
	var palette: Dictionary = RuntimePerkHudStripRenderer.get_activation_fx_palette()
	_expect(palette.size() == 6, "activation FX must expose exactly six catalog-family colors")
	var family_entries := renderer.build_strip_entries(
		{
			"dash_lightweight": 1,
			"item_luck": 1,
			"common_training": 1,
			"dash_spirit": 1,
			"megingjord": 1,
		},
		catalog
	)
	var family_by_id := {}
	for family_entry_value: Variant in family_entries:
		var family_entry: Dictionary = family_entry_value
		family_by_id[str(family_entry.get("id", ""))] = str(
			family_entry.get("activation_fx_family", "")
		)
	_expect(str(family_by_id.get("dash_lightweight", "")) == "mobility", "dash tree should use the mobility palette")
	_expect(str(family_by_id.get("item_luck", "")) == "acquisition", "item tree should use the acquisition palette")
	_expect(str(family_by_id.get("common_training", "")) == "training", "common tree should use the training palette")
	_expect(str(family_by_id.get("dash_spirit", "")) == "combat", "character tree should use the combat palette")
	_expect(str(family_by_id.get("megingjord", "")) == "mythic", "mythic tree should use the mythic palette")
	var fusion_entries := renderer.build_strip_entries(
		{},
		catalog,
		{
			"entries": [{
				"type": "fusion",
				"fusion_id": "fusion_item_pair",
				"fusion_revision": 1,
				"sources": ["item_caffeine", "item_recycle"],
			}],
		}
	)
	_expect(
		fusion_entries.size() == 1
		and str((fusion_entries[0] as Dictionary).get("activation_fx_family", "")) == "fusion_other",
		"fusion projection should use the fusion/other palette"
	)
	var visual_contract: Dictionary = RuntimePerkHudActivationFxHost.get_visual_contract()
	_expect(float(visual_contract.get("peak_scale", 2.0)) <= 1.04, "premium pulse peak must stay subtle")
	_expect(float(visual_contract.get("rim_diameter_ratio", 2.0)) <= 1.05, "gilded rim must hug the medallion silhouette")
	_expect(float(visual_contract.get("duration_seconds", 2.0)) <= 0.40, "activation tail must remain short")
	_expect(float(visual_contract.get("aura_peak_alpha", 2.0)) <= 0.32, "inner aura peak alpha must remain restrained")
	_expect(float(visual_contract.get("rim_peak_alpha", 2.0)) <= 0.48, "rim sweep peak alpha must remain restrained")
	_expect(int(visual_contract.get("full_particle_amount", 0)) == 10, "normal LOD should use ten restrained motes")
	_expect(int(visual_contract.get("reduced_particle_amount", 0)) == 4, "reduced LOD should retain four motes")
	# 22-9 강도 3단. DE-1 이 세운 위 상한은 세 단수 전부에서 살아 있어야 하고,
	# 그 아래에서 단수는 단조 증가해야 한다. 상한 유지와 강화 요구를 함께 못박는다.
	var tier_names: Array[String] = [
		RuntimePerkHudActivationFxHost.TIER_SOFT,
		RuntimePerkHudActivationFxHost.TIER_MEDIUM,
		RuntimePerkHudActivationFxHost.TIER_STRONG,
	]
	var previous_aura_ratio := 0.0
	var previous_halo_ratio := 0.0
	var previous_core_ratio := 0.0
	for tier_name: String in tier_names:
		var tier_contract: Dictionary = RuntimePerkHudActivationFxHost.get_visual_contract(
			tier_name
		)
		_expect(
			float(tier_contract.get("peak_scale", 2.0)) <= 1.04,
			"tier %s must respect the premium pulse ceiling" % tier_name
		)
		_expect(
			float(tier_contract.get("rim_diameter_ratio", 2.0)) <= 1.05,
			"tier %s must respect the gilded rim ceiling" % tier_name
		)
		_expect(
			float(tier_contract.get("duration_seconds", 2.0)) <= 0.40,
			"tier %s must respect the short activation tail ceiling" % tier_name
		)
		_expect(
			float(tier_contract.get("aura_peak_alpha", 2.0)) <= 0.32,
			"tier %s must respect the inner aura alpha ceiling" % tier_name
		)
		_expect(
			float(tier_contract.get("rim_peak_alpha", 2.0)) <= 0.48,
			"tier %s must respect the rim sweep alpha ceiling" % tier_name
		)
		_expect(
			int(tier_contract.get("full_particle_amount", 0)) == 10
			and int(tier_contract.get("reduced_particle_amount", 0)) == 4,
			"tier %s must keep the sealed mote counts" % tier_name
		)
		_expect(
			int(tier_contract.get("layer_count", 0)) == 6,
			"tier %s must keep all six activation layers" % tier_name
		)
		var aura_ratio := float(tier_contract.get("aura_diameter_ratio", 0.0))
		var halo_ratio := float(tier_contract.get("halo_diameter_ratio", 0.0))
		var core_ratio := float(tier_contract.get("core_diameter_ratio", 0.0))
		_expect(
			aura_ratio > previous_aura_ratio
			and halo_ratio > previous_halo_ratio
			and core_ratio > previous_core_ratio,
			"tier %s must read strictly stronger than the tier below it" % tier_name
		)
		previous_aura_ratio = aura_ratio
		previous_halo_ratio = halo_ratio
		previous_core_ratio = core_ratio
	# ★ aura_diameter_ratio 는 DE-1 이 1.72 -> 0.90 으로 잘라 "73.5% 감소"를 만든
	# 바로 그 축인데 지금까지 어떤 씰도 걸려 있지 않았다. 무봉인이면 다음에도
	# 조용히 되돌아간다. 단수별로 하한과 상한을 함께 못박는다.
	var expected_aura_ratios := {
		RuntimePerkHudActivationFxHost.TIER_SOFT: 1.15,
		RuntimePerkHudActivationFxHost.TIER_MEDIUM: 1.40,
		RuntimePerkHudActivationFxHost.TIER_STRONG: 1.72,
	}
	for tier_name: String in expected_aura_ratios:
		var pinned := float(expected_aura_ratios[tier_name])
		var actual := float(
			RuntimePerkHudActivationFxHost.get_visual_contract(tier_name).get(
				"aura_diameter_ratio", 0.0
			)
		)
		_expect(
			actual >= pinned and actual <= pinned,
			"tier %s aura footprint is pinned at %.3f, got %.3f" % [tier_name, pinned, actual]
		)
	# 22-9 는 FB20-18 의 극성 반전이다. 가장 약한 단수도 DE-1(2aaac06b0) 의
	# 점등 폭 0.90 을 넘어야 요구 방향이 유지된다.
	_expect(
		float(
			RuntimePerkHudActivationFxHost.get_visual_contract(
				RuntimePerkHudActivationFxHost.TIER_SOFT
			).get("aura_diameter_ratio", 0.0)
		) > 0.90,
		"even the softest tier must exceed the DE-1 aura footprint"
	)
	# 출하 기본값은 반드시 출하 가능한 단수여야 한다. de1_reference 는 QA 계측
	# 전용 비출하 프리셋이므로 기본값으로 새어 나오면 RED 다.
	_expect(
		RuntimePerkHudActivationFxHost.is_shipping_tier(
			RuntimePerkHudActivationFxHost.ACTIVE_INTENSITY_TIER
		),
		"the shipped intensity tier must come from the shipping table"
	)
	_expect(
		not RuntimePerkHudActivationFxHost.is_shipping_tier(
			RuntimePerkHudActivationFxHost.TIER_DE1_REFERENCE
		)
		and not bool(
			RuntimePerkHudActivationFxHost.get_visual_contract(
				RuntimePerkHudActivationFxHost.TIER_DE1_REFERENCE
			).get("shipping", true)
		),
		"the DE-1 measurement reference must stay a non-shipping QA fixture"
	)
	_expect(
		RuntimePerkHudActivationFxHost.get_shipping_tiers().size() == 3,
		"exactly three shipping intensity tiers should be offered for the user decision"
	)
	# ★ 22-9 판정 핀. 사용자가 3단 비교 캡처를 보고 2026-09-04 에 "중"을 골랐다.
	# (점등 면적 DE-1 3,418 / 약 3,962 / 중 5,787 / 강 9,483. 강은 중심 백색
	# 포화로 DE-1 이 확보한 계열 6색 구분이 링에만 남아 탈락했다.)
	# 약·강 표 항목은 재조정 재료로 남기되, 출하되는 단수는 여기서 닫는다.
	_expect(
		RuntimePerkHudActivationFxHost.ACTIVE_INTENSITY_TIER
		== RuntimePerkHudActivationFxHost.TIER_MEDIUM,
		"the 2026-09-04 user decision pinned the shipped activation tier to medium"
	)
	# 위 핀이 단수 이름을 닫고, 이 핀이 그 단수가 실제로 내보내는 점등 폭을 닫는다.
	# 표 안에서 값이 움직여도 출하 기본값은 1.40 에서 벗어날 수 없다.
	_expect(
		float(
			RuntimePerkHudActivationFxHost.get_visual_contract().get(
				"aura_diameter_ratio", 0.0
			)
		) == 1.40,
		"the shipped default aura footprint is pinned at 1.40 by the 2026-09-04 decision"
	)
	var entries := [
		{
			"id": "sensor",
			"color": Color(0.42, 0.82, 1.0),
			"activation_fx_family": "mobility",
			"activation_fx_color": palette.get("mobility", Color.WHITE),
		},
		{
			"id": "fusion_item_pair",
			"sources": ["item_caffeine", "item_recycle"],
			"color": Color(0.92, 0.72, 0.34),
			"activation_fx_family": "fusion_other",
			"activation_fx_color": palette.get("fusion_other", Color.WHITE),
		},
	]
	var layout: Dictionary = renderer.get_strip_layout(
		entries.size(),
		GAME_OFFSET,
		GAME_SIZE
	)
	_expect(bool(layout.get("visible", false)), "two-slot activation fixture must be visible")
	_expect(renderer.resolve_activation_slot_index("sensor", entries) == 0, "ordinary source should map to its own slot")
	_expect(renderer.resolve_activation_slot_index("item_caffeine", entries) == 1, "first fusion source should map to the projected cell")
	_expect(renderer.resolve_activation_slot_index("item_recycle", entries) == 1, "second fusion source should map to the same projected cell")

	var state := RuntimePerkHudActivationState.new()
	var raw_levels := {
		"sensor": 1,
		"item_caffeine": 1,
		"item_recycle": 1,
	}
	_expect(state.notify_activation("sensor", "auto_dash_started", raw_levels), "sensor fixture event should record")
	_expect(state.notify_activation("item_caffeine", "duration_extended", raw_levels), "fusion source fixture event should record")
	_expect(state.notify_activation("item_recycle", "slot_retained", raw_levels), "second fusion source fixture event should record")
	_expect(
		host.sync_from_snapshot(
			state.get_snapshot(),
			entries,
			layout,
			renderer,
			false,
			false
		),
		"ordinary and fusion activations should trigger the retained host"
	)
	var status: Dictionary = host.get_pipeline_status()
	_expect(bool(status.get("assets_prewarmed", false)), "aura, rim, and spark textures should be prewarmed")
	_expect(bool(status.get("shader_ready", false)), "activation shader should be retained")
	_expect(int(status.get("pool_size", 0)) == 6, "host should own a fixed six-slot pool")
	_expect(int(status.get("active_count", 0)) == 2, "two projected cells should be visible despite three source events")
	_expect(int(status.get("event_trigger_count", 0)) == 3, "both fusion sources should restart the same projected cell")
	_expect(int(status.get("particle_restart_count", 0)) == 3, "each actual event should restart its pooled particles")
	_expect(int(status.get("tween_start_count", 0)) == 3, "each actual event should start its pooled tween")
	_expect(int(status.get("last_particle_amount", 0)) == 10, "normal LOD should use the restrained particle pool")
	_expect(str(status.get("last_palette_family", "")) == "fusion_other", "latest fusion source should retain its family color")
	_expect(host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "screen HUD host must disable physics interpolation")
	var fusion_rect: Rect2 = renderer.get_strip_entry_rect(layout, 1)
	_expect(host._slot_roots[1].position.is_equal_approx(fusion_rect.get_center()), "fusion burst should originate at its projected slot center")

	host.suspend(state.get_snapshot())
	state.notify_activation("sensor", "auto_dash_started", raw_levels)
	seed(0x1630)
	var control_next := randi()
	seed(0x1630)
	host.sync_from_snapshot(state.get_snapshot(), entries, layout, renderer, true, false)
	var fx_next := randi()
	_expect(fx_next == control_next, "presentation burst must not advance authoritative global RNG")
	status = host.get_pipeline_status()
	_expect(int(status.get("active_count", 0)) == 1, "static LOD should stay visibly active")
	_expect(str(status.get("lod_reason", "")) == "fps_cap", "static LOD reason should be recorded")
	_expect(int(status.get("last_particle_amount", 0)) == 4, "static LOD should use the reduced particle pool")
	_expect(is_zero_approx(float(status.get("last_motion_scale", 1.0))), "static LOD should remove shader motion")
	_expect(str(status.get("last_palette_family", "")) == "mobility", "static LOD must preserve the catalog-family tint")

	state.notify_activation("sensor", "auto_dash_started", raw_levels)
	host.sync_from_snapshot(state.get_snapshot(), entries, layout, renderer, false, true)
	status = host.get_pipeline_status()
	_expect(str(status.get("lod_reason", "")) == "high_refresh", "high-refresh LOD should be explicit")
	_expect(int(status.get("last_particle_amount", 0)) == 4, "high-refresh LOD should remain visible but reduced")

	host.suspend(state.get_snapshot())
	var idle_before := host.get_pipeline_status()
	for _index in range(120):
		_expect(not host.needs_layout_sync(state.get_snapshot()), "steady no-event idle should take the cheap gate")
	var idle_after := host.get_pipeline_status()
	for counter_key in [
		"event_trigger_count",
		"particle_restart_count",
		"tween_start_count",
		"layout_sync_count",
		"redraw_request_count",
	]:
		_expect(
			int(idle_after.get(counter_key, -1)) == int(idle_before.get(counter_key, -2)),
			"idle frames must not change %s" % counter_key
		)
	_expect(int(idle_after.get("active_count", -1)) == 0, "idle should retain zero visible roots")

	var wait_msec := 1300 - Time.get_ticks_msec()
	if wait_msec > 0:
		await create_timer(float(wait_msec) / 1000.0).timeout
	var stale_state := RuntimePerkHudActivationState.new()
	stale_state.notify_activation("sensor", "auto_dash_started", {"sensor": 1}, {}, 1)
	var trigger_before_stale := int(host.get_pipeline_status().get("event_trigger_count", 0))
	host.sync_from_snapshot(stale_state.get_snapshot(), entries, layout, renderer, false, false)
	status = host.get_pipeline_status()
	_expect(int(status.get("event_trigger_count", 0)) == trigger_before_stale, "stale retained event must not replay")
	_expect(int(status.get("stale_event_skip_count", 0)) >= 1, "stale event should be consumed explicitly")

	var replacement_state := RuntimePerkHudActivationState.new()
	replacement_state.notify_activation("sensor", "auto_dash_started", {"sensor": 1})
	_expect(host.needs_layout_sync(replacement_state.get_snapshot()), "new state identity with colliding generation/serial should still sync")
	host.sync_from_snapshot(replacement_state.get_snapshot(), entries, layout, renderer, false, false)
	_expect(
		int(host.get_pipeline_status().get("event_trigger_count", 0)) == trigger_before_stale + 1,
		"new runtime state instance should trigger its serial one exactly once"
	)
	host.free()
	canvas.queue_free()
	await process_frame


func _verify_pso_step24_live_pipeline() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host := RuntimePerkHudActivationFxHost.new()
	host.prepare()
	canvas.add_child(host)
	var prewarmer := BattlePsoPrewarmer.new()
	# The focused harness injects the live retained host without entering the
	# broad prewarmer tree, whose unrelated LFS-backed families are baseline-RED
	# in this isolated worktree. Dispatch and helper remain the production ones.
	prewarmer._runtime_perk_activation_fx_host = host
	var before: Dictionary = host.get_pipeline_status()
	prewarmer._prewarm_draw_step(24)
	var after: Dictionary = host.get_pipeline_status()
	_expect(
		int(after.get("event_trigger_count", 0))
		== int(before.get("event_trigger_count", 0)) + 1,
		"actual PSO step 24 must trigger the live retained host"
	)
	_expect(
		int(after.get("particle_restart_count", 0))
		== int(before.get("particle_restart_count", 0)) + 1,
		"actual PSO step 24 must restart the live pooled particles"
	)
	_expect(
		int(after.get("tween_start_count", 0))
		== int(before.get("tween_start_count", 0)) + 1,
		"actual PSO step 24 must start the live retained tween"
	)
	prewarmer._runtime_perk_activation_fx_host = null
	prewarmer.free()
	host.free()
	canvas.queue_free()
	await process_frame


func _verify_drawer_modal_idle_and_frame_lifecycle() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var drawer := BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
	var counting_renderer := CountingStripRenderer.new()
	drawer.hud_strip_renderer = counting_renderer
	canvas.add_child(drawer._perk_hud_activation_fx_host)
	var perk_state := RuntimePerkState.new()
	perk_state.runtime_skill_levels = {"sensor": 1}
	var registry := FakeRegistry.new()
	var active_item := FakeActiveItemRuntime.new()
	var tower_flow := FakeTowerFlow.new()
	var catalog := RuntimePerkCatalog.new()
	registry.modules = {
		"runtime_perk_state": perk_state,
		"runtime_perk_catalog": catalog,
		"active_item_runtime": active_item,
		"tower_ascent_flow_owner": tower_flow,
	}
	var levels: Dictionary = perk_state.runtime_skill_levels
	var projection: Dictionary = perk_state.get_perk_fusion_display_projection()
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._draw_perk_hud_strip(
		canvas,
		registry,
		Vector2(GAME_OFFSET.x * 2.0 + GAME_SIZE.x, GAME_SIZE.y),
		{"game_offset": GAME_OFFSET, "game_size": GAME_SIZE}
	)
	_expect(counting_renderer.draw_calls == 1, "production perk-strip draw entry should run before retained FX sync")
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("active_count", 0)) == 1, "production drawer should display a fresh activation")

	drawer.suspend_runtime_perk_activation_fx(registry)
	var entries_before := counting_renderer.entries_calls
	var layout_before := counting_renderer.layout_calls
	var resolver_before := counting_renderer.resolver_calls
	var idle_status := drawer.get_perk_hud_activation_fx_status_for_test()
	for _index in range(120):
		drawer._update_perk_hud_activation_fx(
			canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
		)
	_expect(counting_renderer.entries_calls == entries_before, "drawer idle must not rebuild projected entries")
	_expect(counting_renderer.layout_calls == layout_before, "drawer idle must not rebuild strip layout")
	_expect(counting_renderer.resolver_calls == resolver_before, "drawer idle must not resolve any activation slot")
	_expect(
		int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1))
		== int(idle_status.get("event_trigger_count", -2)),
		"drawer idle must not restart retained FX"
	)

	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	active_item.elixir_active = true
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	var modal_status := drawer.get_perk_hud_activation_fx_status_for_test()
	_expect(int(modal_status.get("active_count", -1)) == 0, "elixir cinematic must hide absolute-z activation roots")
	_expect(
		int(modal_status.get("last_consumed_serial", 0))
		== int(perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)),
		"modal gate must consume hidden activation serials"
	)
	var modal_trigger_count := int(modal_status.get("event_trigger_count", 0))
	active_item.elixir_active = false
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(
		int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1)) == modal_trigger_count,
		"closing a modal must not replay its hidden activation"
	)

	var lingpet := FakeLingpetRuntime.new()
	registry.modules["lingpet_egg_runtime"] = lingpet
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	var lingpet_status := drawer.get_perk_hud_activation_fx_status_for_test()
	var lingpet_serial := int(
		perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)
	)
	_expect(int(lingpet_status.get("active_count", -1)) == 0, "Lingpet acquire cutin must hide absolute-z activation roots")
	_expect(int(lingpet_status.get("last_consumed_serial", 0)) == lingpet_serial, "canonical Lingpet modal must consume its hidden serial")
	var lingpet_trigger_count := int(lingpet_status.get("event_trigger_count", 0))
	lingpet.acquire_active = false
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(
		int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1))
		== lingpet_trigger_count,
		"closing the Lingpet cutin must not replay its consumed activation"
	)
	registry.modules.erase("lingpet_egg_runtime")

	tower_flow.overlay_closing = true
	var map_trigger_count := int(
		drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", 0)
	)
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	var map_status := drawer.get_perk_hud_activation_fx_status_for_test()
	var map_serial := int(
		perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)
	)
	_expect(int(map_status.get("active_count", -1)) == 0, "event raised while the tower map closes must remain hidden")
	_expect(int(map_status.get("last_consumed_serial", 0)) == map_serial, "closing tower map overlay must consume the newest serial")
	_expect(int(map_status.get("event_trigger_count", -1)) == map_trigger_count, "map-closing event must never trigger behind the overlay")
	tower_flow.overlay_closing = false
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(
		int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1))
		== map_trigger_count,
		"opening the map surface again must not replay its hidden activation"
	)

	_lifecycle_drawer = drawer
	_lifecycle_registry = registry
	_suspend_callback_count = 0
	# Mirror shell ownership through both retained-cache and module-getter lanes.
	# The readiness fallback keeps route counterproofs away from draw_rect so the
	# lifecycle assertions, rather than a fixture-only CanvasItem error, own RED.
	var loading_driver := FakeLoadingDriver.new()
	registry.modules["battle_scene_match_event_driver"] = loading_driver
	_frame_modules = {
		"battle_scene_match_event_driver": loading_driver,
		"battle_scene_readiness_controller": FakeReadinessController.new(),
	}
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("active_count", 0)) == 1, "loading cleanup fixture requires one active pre-return burst")
	var loading_serial := int(
		perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)
	)
	var frame_controller := BattleSceneFrameController.new()
	frame_controller.draw(
		canvas,
		canvas,
		registry,
		Callable(self, "_get_frame_module"),
		{"suspend_battle_scene_retained_hud": Callable(self, "_suspend_lifecycle_fixture")}
	)
	_expect(_suspend_callback_count == 1, "loading early return should invoke the retained-HUD cleanup seam")
	var loading_status := drawer.get_perk_hud_activation_fx_status_for_test()
	_expect(int(loading_status.get("active_count", -1)) == 0, "skipped battle draw should hide active roots")
	_expect(int(loading_status.get("last_consumed_serial", 0)) == loading_serial, "loading early return must consume the active serial")
	var early_trigger_count := int(loading_status.get("event_trigger_count", 0))
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1)) == early_trigger_count, "resume after skipped draw must not replay old serial")
	registry.modules.erase("battle_scene_match_event_driver")
	_frame_modules = {}

	var callbacks := {"suspend_battle_scene_retained_hud": Callable(self, "_suspend_lifecycle_fixture")}
	var fake_fx_host := Node2D.new()
	fake_fx_host.name = BattleSceneFrameController.DRIVE_CUTIN_FX_HOST_NAME
	canvas.add_child(fake_fx_host)
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("active_count", 0)) == 1, "skill cutin fixture requires one active burst")
	var skill_serial := int(
		perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)
	)
	registry.modules["smasher_power_smash_state"] = FakeSkillCutinModule.new()
	_frame_modules = {}
	frame_controller._draw_skill_cutin_if_active(
		canvas, registry, Callable(self, "_get_frame_module"), GAME_SIZE, callbacks, null
	)
	var skill_status := drawer.get_perk_hud_activation_fx_status_for_test()
	_expect(int(skill_status.get("active_count", -1)) == 0, "standard skill cutin should suspend z180 roots")
	_expect(int(skill_status.get("last_consumed_serial", 0)) == skill_serial, "standard skill cutin must consume the active serial")
	var skill_trigger_count := int(skill_status.get("event_trigger_count", 0))
	registry.modules.erase("smasher_power_smash_state")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1)) == skill_trigger_count, "skill cutin release must not replay its serial")

	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("active_count", 0)) == 1, "Drive cutin fixture requires one active burst")
	var drive_serial := int(
		perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)
	)
	registry.modules["smasher_power_smash_state"] = FakeDriveCutinModule.new()
	frame_controller._draw_drive_cutin_if_active(
		canvas, registry, Callable(self, "_get_frame_module"), GAME_SIZE, callbacks, null
	)
	var drive_status := drawer.get_perk_hud_activation_fx_status_for_test()
	_expect(int(drive_status.get("active_count", -1)) == 0, "Drive cutin should suspend z180 roots")
	_expect(int(drive_status.get("last_consumed_serial", 0)) == drive_serial, "Drive cutin must consume the active serial")
	var drive_trigger_count := int(drive_status.get("event_trigger_count", 0))
	registry.modules.erase("smasher_power_smash_state")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1)) == drive_trigger_count, "Drive cutin release must not replay its serial")

	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("active_count", 0)) == 1, "blocking overlay fixture requires one active burst")
	var overlay_serial := int(
		perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)
	)
	var overlay_controller := BattleSceneOverlayFrameController.new()
	var ball_speed_overlay := FakeBallSpeedDebugOverlay.new()
	registry.modules["ball_speed_debug_overlay"] = ball_speed_overlay
	_frame_modules = {
		"battle_scene_readiness_controller": FakeReadinessController.new(),
		"battle_scene_overlay_frame_controller": overlay_controller,
		"ball_speed_debug_overlay": ball_speed_overlay,
	}
	_expect(
		overlay_controller.has_blocking_activity(Callable(self, "_get_frame_module")),
		"production overlay controller must classify ball-speed debug as blocking"
	)
	var overlay_callback_before := _suspend_callback_count
	frame_controller.draw(canvas, canvas, registry, Callable(self, "_get_frame_module"), callbacks)
	var overlay_status := drawer.get_perk_hud_activation_fx_status_for_test()
	_expect(_suspend_callback_count == overlay_callback_before + 1, "blocking overlay draw must invoke retained-HUD cleanup")
	_expect(ball_speed_overlay.draw_count == 1, "actual ball-speed debug overlay should still draw after retained HUD cleanup")
	_expect(int(overlay_status.get("active_count", -1)) == 0, "ball-speed debug overlay must hide z180 roots")
	_expect(int(overlay_status.get("last_consumed_serial", 0)) == overlay_serial, "blocking overlay must consume the active serial")
	var overlay_trigger_count := int(overlay_status.get("event_trigger_count", 0))
	registry.modules.erase("ball_speed_debug_overlay")
	_frame_modules = {}
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("event_trigger_count", -1)) == overlay_trigger_count, "blocking overlay release must not replay its serial")
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	_expect(int(drawer.get_perk_hud_activation_fx_status_for_test().get("active_count", 0)) == 1, "fresh post-overlay activation should still display")

	_lifecycle_drawer = null
	_lifecycle_registry = null
	_frame_modules = {}
	frame_controller = null
	drawer = null
	canvas.queue_free()
	await process_frame


func _verify_freed_host_rebuild_boundary() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var drawer := BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
	canvas.add_child(drawer._perk_hud_activation_fx_host)
	var perk_state := RuntimePerkState.new()
	perk_state.runtime_skill_levels = {"sensor": 1}
	var registry := FakeRegistry.new()
	registry.modules = {"runtime_perk_state": perk_state}
	var catalog := RuntimePerkCatalog.new()
	var levels: Dictionary = perk_state.runtime_skill_levels
	var projection: Dictionary = perk_state.get_perk_fusion_display_projection()
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	var old_snapshot: Dictionary = perk_state.get_runtime_perk_hud_activation_snapshot()
	var old_host: Object = drawer._perk_hud_activation_fx_host
	old_host.free()
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	perk_state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	await process_frame
	_expect(is_instance_valid(drawer._perk_hud_activation_fx_host), "freed canvas child should rebuild outside draw")
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	await process_frame
	drawer._update_perk_hud_activation_fx(
		canvas, registry, perk_state, levels, catalog, projection, GAME_OFFSET, GAME_SIZE
	)
	var rebuilt_status := drawer.get_perk_hud_activation_fx_status_for_test()
	_expect(int(rebuilt_status.get("event_trigger_count", 0)) == 1, "rebuild should suppress old serial and display the during-rebuild event once")
	_expect(
		int(rebuilt_status.get("last_consumed_serial", 0))
		== int(perk_state.get_runtime_perk_hud_activation_snapshot().get("latest_serial", -1)),
		"rebuilt host should consume through the fresh boundary serial"
	)
	_expect(int(old_snapshot.get("latest_serial", 0)) == 1, "freed-host seed fixture should capture only the old serial")
	drawer = null
	canvas.queue_free()
	await process_frame


func _verify_drawer_owned_host_cleanup() -> void:
	var unattached_drawer: Object = BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
	var unattached_host: Object = unattached_drawer._perk_hud_activation_fx_host
	unattached_drawer = null
	_expect(
		not is_instance_valid(unattached_host),
		"drawer PREDELETE must free its prepared host even before canvas attachment"
	)

	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var attached_drawer: Object = BattleSceneDrawer.new(true) # Enabled renderer fixture; product gate is off.
	var attached_host: Object = attached_drawer._perk_hud_activation_fx_host
	canvas.add_child(attached_host)
	attached_drawer = null
	_expect(
		not is_instance_valid(attached_host),
		"drawer PREDELETE must free its attached retained host before canvas teardown"
	)
	canvas.free()


func _verify_shell_suspend_is_cache_only() -> void:
	var shell := BattleSceneShell.new()
	var registry := FakeRegistry.new()
	shell.gameplay_modules = registry
	shell._suspend_battle_scene_retained_hud()
	_expect(registry.get_instance_count == 0, "early-return cleanup must not materialize BattleSceneDrawer")
	_expect(registry.get_cached_count == 1, "early-return cleanup should perform one cache-only lookup")
	shell.free()


func _get_frame_module(key: String) -> Object:
	var value: Variant = _frame_modules.get(key, null)
	return value as Object if typeof(value) == TYPE_OBJECT else null


func _suspend_lifecycle_fixture() -> void:
	_suspend_callback_count += 1
	if _lifecycle_drawer != null:
		_lifecycle_drawer.suspend_runtime_perk_activation_fx(_lifecycle_registry)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
