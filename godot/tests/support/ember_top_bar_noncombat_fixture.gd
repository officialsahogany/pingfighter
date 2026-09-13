extends "res://tests/support/ember_top_bar_over_surface_fixture.gd"

const Loot := preload("res://scripts/core/victory_loot_phase_state.gd")
const Reward := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const RewardRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Runtime := preload("res://scripts/characters/runtime_perk_state.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Normal := preload("res://scripts/hud/scoreboard_top_mini_normal_renderer.gd")
const MapHint := preload("res://scripts/hud/ember_top_bar_map_hint.gd")
const InfoHint := preload("res://scripts/hud/ember_top_bar_info_hint.gd")

class NormalProbe:
	extends Normal
	var calls := 0
	func draw(canvas: Node2D, rect: Rect2, scale_factor: float, sparkle: float,
		intensity: float, player: int, boss: int, quality: float = 1.0,
		stakes: Dictionary = {}, textures: Dictionary = {}) -> void:
		calls += 1
		super.draw(canvas, rect, scale_factor, sparkle, intensity, player, boss, quality, stakes, textures)

class SurfaceMini:
	extends MiniProbe
	var last_player := 0
	var last_boss := 0
	var last_stakes: Dictionary = {}
	func draw(canvas: Node2D, offset: Vector2, size: Vector2, width: float,
		player: int, boss: int, deuce: bool, sparkle: float, duration: float,
		t: float, quality: float = 1.0, stakes: Dictionary = {}) -> void:
		last_player = player
		last_boss = boss
		last_stakes = stakes
		super.draw(canvas, offset, size, width, player, boss, deuce, sparkle, duration, t, quality, stakes)

class SurfacePillar:
	extends HudProbe
	var fallback_calls := 0
	func _draw_gold_hud(canvas: CanvasItem, context: Dictionary, registry: Object, offset: Vector2, size: Vector2) -> void:
		fallback_calls += 1
		super._draw_gold_hud(canvas, context, registry, offset, size)

class RewardProbe:
	extends RewardRenderer
	var title_bounds := Rect2()
	var balance_calls := 0
	var hide_title := false
	func _draw_title(canvas: CanvasItem, center: Vector2, t: float, scale_factor: float = 1.0, source: String = TITLE_TEXT) -> void:
		var font: Font = _get_font()
		var font_size := clampi(int(round(float(TITLE_FONT_SIZE) * scale_factor)), 34, 58)
		var text_size := _get_title_text_size(font, font_size, source)
		var size := Vector2(maxf(300.0, text_size.x + 128.0 * scale_factor), maxf(72.0, text_size.y + 34.0 * scale_factor))
		title_bounds = Rect2(center - size * 0.5, size)
		if not hide_title:
			super._draw_title(canvas, center, t, scale_factor, source)
	func _draw_tower_reward_balance_row(canvas: CanvasItem, row: Dictionary, alpha: float) -> void:
		balance_calls += 1
		super._draw_tower_reward_balance_row(canvas, row, alpha)

class RewardStateProbe:
	extends Reward
	var force_external_modal_active := false
	func is_external_modal_active() -> bool:
		return force_external_modal_active or super.is_external_modal_active()

class SurfaceCanvas:
	extends ScreenCanvas
	func _draw() -> void:
		fixture.normal.calls = 0
		fixture.pillar.fallback_calls = 0
		fixture.reward_renderer.balance_calls = 0
		super._draw()

var normal := NormalProbe.new()
var loot := Loot.new()
var reward := RewardStateProbe.new()
var reward_renderer := RewardProbe.new()
var runtime := Runtime.new()
var catalog := Catalog.new()
var graph_ready := false


func _init() -> void:
	super()
	mini = SurfaceMini.new()
	mini.normal_renderer = normal
	board.top_mini_renderer = mini
	trace.mini = mini
	pillar = SurfacePillar.new()
	stage_pillar.hud_scene_drawer = pillar
	flow.set("_active", false)
	graph_ready = flow.begin_vertical_slice(null, Callable(), {"run_id": "f2-surfaces", "map_seed": 83521})
	base.run.begin("f2-surfaces", {"gold": 1234, "muhon": 56})
	base.run.ember_max = 7
	base.run.ember_current = 4
	flow.set("_run_state", base.run)
	flow.set("_active_registry", base.registry)
	flow.set("_prepared", true)
	flow.set("_prepared_resolution_id", "f2-combat-clear")
	flow.get("_floor_reveal_state").cancel()
	flow.set("_new_run_map_intro_active", false)
	base.registry.entries.merge({"victory_loot_phase_state": loot,
		"runtime_perk_state": runtime, "runtime_perk_catalog": catalog,
		"runtime_perk_overlay_renderer": reward_renderer}, true)
	loot.set("_reward_pick_state", reward)
	reward.set("_registry", base.registry)
	reward.set("_flow_owner", flow)
	reward.set("_runtime_state", runtime)
	reward.set("_catalog", catalog)
	reward.set("_card_renderer", reward_renderer)
	reward.choices.assign([
		{"id": "ember_capacity", "name": "불씨 증대", "description": "최대 불씨와 현재 불씨를 늘립니다.", "reward_pick_kind": "ember_capacity", "reward_pick_cost": 2},
		{"id": "qa_bag", "name": "행낭 확장", "description": "행낭을 확장합니다.", "reward_pick_kind": "bag_expansion", "reward_pick_cost": 3},
	])
	reward.spent_flags.assign([false, false])
	reward.animation_time = 1.0
	reward.set("_perk_slot_status_dirty", false)


func prepare_visuals() -> void:
	MapHint.prewarm()
	InfoHint.prewarm()
	reward_renderer.prewarm_assets()
	flow._prewarm_noncombat_node_background("shop")
	while not flow.prewarm_entry_map_assets_step():
		pass


func set_surface(surface: String) -> void:
	loot.active = surface == "reward"
	reward.active = loot.active
	flow.set("_map_overlay_active", surface == "overlay")
	flow.set("_map_overlay_closing", false)
	flow.set("_retained_noncombat_background_kind", "shop" if surface == "route" else "")
	flow.set("_active", surface != "reward" and surface != "overlay")
	flow.set("_phase", flow.PHASE_COMBAT if surface in ["reward", "overlay"] else (
		flow.PHASE_MAP_TRANSITION if surface == "transition" else flow.PHASE_ROUTE_AIM))
	if surface in ["reward", "overlay"]:
		base.score.configure_ember_goal(4, 3)
		base.ember.begin_battle(base.run, base.score)
	else:
		base.score.reset()
		base.ember.reset()
	var fade: Object = flow.get("_transition_fade_state")
	fade.reset()
	if surface == "overlay":
		fade.begin_map_overlay_open()
		fade.update_map_overlay(1.0)
	elif surface == "transition":
		fade.begin_map_transition()
		fade.set_map_transition_progress_for_qa(0.5)


func surface_receipt() -> Dictionary:
	var row := trace.receipt()
	row["normal_calls"] = normal.calls
	row["gold_fallback_calls"] = pillar.fallback_calls
	row["balance_calls"] = reward_renderer.balance_calls
	row["player"] = mini.last_player
	row["boss"] = mini.last_boss
	row["ember_mode"] = bool(mini.last_stakes.get("ember_mode", false))
	row["map_hit"] = board.get_map_hint_hit_rect().has_area()
	row["info_hit"] = board.get_info_hint_hit_rect().has_area()
	return row


func close() -> void:
	reward.reset()
	flow._reset_runtime_state()
	var fx: Node = reward_renderer.get("_tower_reward_upgrade_success_fx_host")
	if is_instance_valid(fx) and fx.get_parent() == null:
		fx.free()
		reward_renderer.set("_tower_reward_upgrade_success_fx_host", null)
	base.registry.entries.clear()
	flow.set("_active_registry", null)
	super.close()
