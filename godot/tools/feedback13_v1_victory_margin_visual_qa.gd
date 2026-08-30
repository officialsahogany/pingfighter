extends SceneTree

const BattlePlayfieldOverlayDrawer := preload(
	"res://scripts/core/battle_playfield_overlay_drawer.gd"
)
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const VictoryMarginRenderer := preload(
	"res://scripts/hud/victory_margin_muhon_presentation_renderer.gd"
)
const VictoryMarginState := preload(
	"res://scripts/core/victory_margin_muhon_presentation_state.gd"
)

const VIEW_SIZE := Vector2i(1280, 720)
const OUTPUT_DIR := "res://.godot/codex_captures/feedback13_v1"
const CAPTURES := [
	{"name": "01_minus_fps_cap", "max_fps": 48, "elapsed": 1.15},
	{"name": "02_burn_fps_cap", "max_fps": 48, "elapsed": 2.05},
	{"name": "03_reward_fps_cap", "max_fps": 48, "elapsed": 4.10},
	{"name": "04_reward_high_refresh", "max_fps": 144, "elapsed": 4.10},
]


class FakeRegistry:
	extends RefCounted

	var modules: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = modules.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class QaScoreboardRenderer:
	extends RefCounted

	func draw_overlay(
		canvas: Node2D,
		_hud_state: Object,
		gameplay_width: float,
		gameplay_height: float,
		_win_goal: int,
		_fade_in_duration: float,
		_draw_context: Dictionary = {},
		_perf_logger: Object = null
	) -> void:
		canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(gameplay_width, gameplay_height)), Color("09101f"))
		for band in range(7):
			var inset := 34.0 + float(band) * 8.0
			canvas.draw_rect(
				Rect2(inset, 172.0 + float(band) * 3.0, gameplay_width - inset * 2.0, 406.0 - float(band) * 6.0),
				Color(0.36, 0.22, 0.08, 0.14 - float(band) * 0.012),
				false,
				2.0
			)


class ProductionOverlayPlayfieldHarness:
	extends RefCounted

	var overlay_drawer := BattlePlayfieldOverlayDrawer.new()

	func draw(
		canvas: CanvasItem,
		registry: Object,
		_shake_offset: Vector2,
		width: float,
		height: float,
		_pillar_width: float
	) -> void:
		overlay_drawer.draw_scoreboard_overlay(canvas, registry, width, height, {})


class CaptureCanvas:
	extends Node2D

	var drawer := BattleSceneDrawer.new()
	var registry: Object = null

	func _draw() -> void:
		drawer.draw(self, registry, {"view_size": Vector2(VIEW_SIZE)})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var output_path := ProjectSettings.globalize_path(OUTPUT_DIR)
	DirAccess.make_dir_recursive_absolute(output_path)
	var old_max_fps := int(Engine.max_fps)
	var state := VictoryMarginState.new()
	var renderer := VictoryMarginRenderer.new()
	var registry := FakeRegistry.new()
	registry.modules = {
		"battle_playfield_scene_drawer": ProductionOverlayPlayfieldHarness.new(),
		"battle_view_layout": BattleViewLayout.new(),
		"scoreboard_renderer": QaScoreboardRenderer.new(),
		"victory_margin_muhon_presentation_renderer": renderer,
		"victory_margin_muhon_presentation_state": state,
	}
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.registry = registry
	viewport.add_child(canvas)
	for spec in CAPTURES:
		Engine.max_fps = int(spec["max_fps"])
		state.reset()
		if not state.start(registry, 7, 3, 4, Callable()):
			push_error("failed to start capture presentation")
			Engine.max_fps = old_max_fps
			quit(1)
			return
		state.update(float(spec["elapsed"]))
		canvas.queue_redraw()
		await process_frame
		await process_frame
		var image := viewport.get_texture().get_image()
		var save_path := "%s/%s.png" % [output_path, str(spec["name"])]
		if image == null or image.is_empty() or image.save_png(save_path) != OK:
			push_error("failed to save %s" % save_path)
			Engine.max_fps = old_max_fps
			quit(1)
			return
		print("feedback13_v1_capture: %s lod=%s" % [save_path, renderer.get_last_lod_reason()])
	Engine.max_fps = old_max_fps
	viewport.queue_free()
	await process_frame
	print("feedback13_v1_victory_margin_visual_qa: ok")
	quit(0)
