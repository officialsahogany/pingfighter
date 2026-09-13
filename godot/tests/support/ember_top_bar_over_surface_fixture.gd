extends RefCounted

# Shared headless/Vulkan fixture: the complete production battle draw, pillar
# bridge, stage drawer, flow and opaque modal all execute on the same canvas.
const CurrencyFixture := preload("res://tests/support/ember_scoreboard_currency_fixture.gd")
const FlowOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const BattleDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const PillarPass := preload("res://scripts/core/battle_scene_pillar_draw_pass.gd")
const DrawContext := preload("res://scripts/core/battle_draw_context.gd")
const StagePillar := preload("res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd")
const PillarHud := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
const Board := preload("res://scripts/hud/scoreboard_renderer.gd")
const TopMini := preload("res://scripts/hud/scoreboard_top_mini_renderer.gd")
const Hud := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const RunProjection := preload("res://scripts/hud/ember_run_hud_projection.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Retained := preload("res://scripts/hud/pillar_hud_retained_host.gd")

class QaFlow:
	extends FlowOwner
	var omit_title := false
	func get_node_modal_view_model(view_size: Vector2 = Vector2(760, 750)) -> Dictionary:
		var model: Dictionary = super.get_node_modal_view_model(view_size)
		if omit_title:
			model["title"] = ""
		return model

class MiniProbe:
	extends TopMini
	var calls := 0
	func draw(canvas: Node2D, offset: Vector2, size: Vector2, width: float,
		player: int, boss: int, deuce: bool, sparkle: float, duration: float,
		t: float, quality: float = 1.0, stakes: Dictionary = {}) -> void:
		calls += 1
		super.draw(canvas, offset, size, width, player, boss, deuce, sparkle, duration, t, quality, stakes)

class BoardProbe:
	extends Board
	var overlay_calls := 0
	var tooltip_panels := 0
	func draw_top_bar_tooltip_overlay(canvas: Object) -> int:
		overlay_calls += 1
		var count := super.draw_top_bar_tooltip_overlay(canvas)
		if count > 0:
			tooltip_panels += 1
		return count

class CurrencyProbe:
	extends Hud
	var calls := 0
	func draw_gold_hud(canvas: CanvasItem, offset: Vector2, size: Vector2, context: Dictionary = {}) -> void:
		calls += 1
		super.draw_gold_hud(canvas, offset, size, context)

class Choices:
	extends RefCounted
	var active := false
	func is_reward_pick_active() -> bool:
		return active
	func is_choice_active() -> bool:
		return active

class HudProbe:
	extends PillarHud
	var restore_early_pass := false
	var last_context: Dictionary = {}
	func draw(canvas: CanvasItem, context: Dictionary, registry: Object, states: Dictionary,
		view_size: Vector2, offset: Vector2, size: Vector2, t: float) -> void:
		# Counterproof restores precisely the skipped early producer, leaving the
		# real production draw and late producer intact.
		if restore_early_pass and EmberRunHudProjection.is_node_modal(registry):
			draw_top_bar(canvas, context, registry, states, offset, size, t)
		super.draw(canvas, context, registry, states, view_size, offset, size, t)
	func prepare_top_bar_currency(context: Dictionary, registry: Object, offset: Vector2, size: Vector2) -> void:
		super.prepare_top_bar_currency(context, registry, offset, size)
		last_context = context

class BattleProbe:
	extends BattleDrawer
	var disable_late_pass := false
	func _draw_top_bar_over_screen_space_surface(canvas: CanvasItem, registry: Object,
		view_size: Vector2, layout: Dictionary) -> void:
		if not disable_late_pass:
			super._draw_top_bar_over_screen_space_surface(canvas, registry, view_size, layout)

class FrameTrace:
	extends RefCounted
	var mini: Object
	var board: Object
	var hud: Object
	var labels: Array[String] = []
	var pillar_calls := 0
	var before_surface_calls := 0
	var late_calls := 0
	var late_commands := 0
	var early_tooltip_calls := 0
	func reset() -> void:
		labels.clear()
		mini.calls = 0
		mini.last_top_bar_draw_count = 0
		board.overlay_calls = 0
		board.tooltip_panels = 0
		board.last_top_bar_tooltip_draw_count = 0
		hud.calls = 0
		pillar_calls = 0
		before_surface_calls = 0
		late_calls = 0
		late_commands = 0
		early_tooltip_calls = 0
	func begin_sample() -> int:
		return Time.get_ticks_usec()
	func should_sample_detail() -> bool:
		return false
	func record_retained_value(label: String, _usec: int) -> void:
		# F2 partitions publish at frame_post_draw, including the single parent
		# sample after early geometry plus the ordered late producer.
		labels.append(label)
	func record_counter_sample(_label: String, _value: float) -> void:
		pass
	func finish_sample(label: String, _started: int) -> void:
		labels.append(label)
		match label:
			"draw.scene.pillar_scene":
				pillar_calls = mini.calls
			"draw.scene.tower_fullscreen_map":
				before_surface_calls = mini.calls
				early_tooltip_calls = board.overlay_calls
			"draw.scene.top_bar_over_surface":
				late_calls = mini.calls - before_surface_calls
				late_commands = mini.last_top_bar_draw_count if late_calls > 0 else 0
	func receipt() -> Dictionary:
		return {"pillar_calls": pillar_calls, "late_calls": late_calls,
			"top_bar_commands": late_commands, "total_calls": mini.calls,
			"samples": labels.count("stage1.pillar.top_mini_scoreboard"),
			"early_tooltip_calls": early_tooltip_calls, "tooltip_calls": board.overlay_calls,
			"tooltip_panels": board.tooltip_panels, "tooltip_commands": board.last_top_bar_tooltip_draw_count,
			"currency_calls": hud.calls,
			"labels": labels.duplicate()}

class ScreenCanvas:
	extends Node2D
	var fixture: RefCounted
	var battle: Object = BattleDrawer.new()
	var view_size := Vector2(1920, 1080)
	var current_stage := 1
	func _draw() -> void:
		fixture.trace.reset()
		Retained.begin_scene_frame(self, Callable(fixture.base.registry, "get_instance"))
		battle.draw(self, fixture.base.registry, {"view_size": view_size})

var base := CurrencyFixture.new(4, 3, 7)
var flow := QaFlow.new()
var board := BoardProbe.new()
var mini := MiniProbe.new()
var hud := CurrencyProbe.new()
var pillar := HudProbe.new()
var stage_pillar := StagePillar.new()
var trace := FrameTrace.new()


func _init() -> void:
	base.score.reset()
	base.ember.reset()
	board.top_mini_renderer = mini
	board.debug_map_hint_pointer_override = Vector2(-1000, -1000)
	stage_pillar.hud_scene_drawer = pillar
	trace.mini = mini
	trace.board = board
	trace.hud = hud
	base.registry.entries.merge({"tower_ascent_flow_owner": flow, "scoreboard_renderer": board,
		"stage1_pillar_ui_renderer": hud, "ember_run_hud_projection": RunProjection.new(),
		"battle_draw_context": DrawContext.new(), "battle_scene_pillar_draw_pass": PillarPass.new(),
		"stage1_pillar_scene_drawer": stage_pillar, "battle_perf_logger": trace,
		"battle_view_layout": Layout.new()}, true)
	flow.set("_run_state", base.run)
	flow.set("_active", true)
	flow.set("_active_registry", base.registry)
	flow.set("_node_modal_render_prewarm_complete", true)


func open_modal(kind: String, fade: float = 1.0, node_id: String = "") -> void:
	base.run.ember_current = 4
	flow.set("_node_modal_kind", kind)
	flow.set("_retained_noncombat_background_kind", kind)
	flow.set("_current_node_id", "qa:" + kind if node_id.is_empty() else node_id)
	flow.set("_phase", flow.PHASE_NODE_MODAL)
	flow._open_node_modal()
	flow.set_node_modal_fade_progress_for_qa(fade)
	if kind == "rest":
		var modal: Object = flow.get("_node_modal_state")
		modal.ignite_campfire()
		for step in range(12):
			modal.advance_campfire_presentation(1.0)
			modal.advance_campfire_intro_dialogue()


func close() -> void:
	flow.set("_active_registry", null)
	base.registry.entries.erase("tower_ascent_flow_owner")
	flow.get("_node_modal_state").close()
