extends SceneTree

const Paths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const Builder := preload("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")
const Dash := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const Gauge := preload("res://scripts/hud/pillar_gauge_orb_renderer.gd")
const GaugeFill := preload("res://scripts/hud/pillar_gauge_orb_fill_renderer.gd")
const TokenFill := preload("res://scripts/hud/pillar_dash_token_fill_renderer.gd")

var failures: Array[String] = []


class Drawer:
	extends RefCounted
	var glass_calls := 0
	var lod_calls := 0
	var liquid_ratios: Array[float] = []
	var liquid_tops: Array[Color] = []

	func draw_pillar_orb_glass(_canvas: CanvasItem, _center: Vector2, _radius: float, _rim: Color) -> void:
		glass_calls += 1

	func draw_pillar_orb_glass_lod(_canvas: CanvasItem, _center: Vector2, _radius: float, _rim: Color) -> void:
		lod_calls += 1

	func draw_pillar_liquid_fill(_canvas: CanvasItem, _center: Vector2, _radius: float, ratio: float, _t: float, top: Color, _bottom: Color, _wave: Color, _lod: float) -> void:
		liquid_ratios.append(ratio)
		liquid_tops.append(top)


class Probe:
	extends Node2D
	var owner_test: SceneTree
	var done := false

	func _draw() -> void:
		if done:
			return
		owner_test.verify_draw_routes(self)
		done = true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var probe := Probe.new()
	probe.owner_test = self
	root.add_child(probe)
	for frame in range(30):
		await process_frame
		if probe.done:
			break
	_expect(probe.done, "production draw probe must execute")
	probe.queue_free()
	await process_frame
	if failures.is_empty():
		print("painted_hud_style_smoke: ok")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func verify_draw_routes(canvas: CanvasItem) -> void:
	var atlas := load(Paths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH) as Texture2D
	var collar := load(Paths.GAUGE_ORB_FRAME_TEXTURE_PATH) as Texture2D
	_expect(atlas is CompressedTexture2D and collar is CompressedTexture2D, "painted production imports must materialize")
	var drawer := Drawer.new()
	var builder := Builder.new()
	var snapshot := {"tokens": 2, "max_tokens": 3, "charge_timer": 90.0, "recharge_frames": 300.0, "active": false}
	var input := {"dash_orb_state_atlas_texture": atlas, "dash_snapshot": snapshot, "boss_dash_snapshot": snapshot}
	var player: Dictionary = builder.build_dash_orb_context(input, drawer)
	var boss: Dictionary = builder.build_boss_dash_orb_context(input, drawer)
	_expect(player.get("painted_orb", false) and boss.get("painted_orb", false), "both production contexts select painted material")
	for context: Dictionary in [player, boss]:
		for key: String in ["tokens", "max_tokens", "charge_timer", "recharge_frames"]:
			_expect(context[key] == snapshot[key], "painted context preserves " + key)
	_expect(player["token_liquid_top"] != boss["token_liquid_top"], "player crimson and boss plum remain distinct")
	var dash := Dash.new()
	var gauge := Gauge.new()
	for static_lod: bool in [false, true]:
		player["pillar_hud_static_lod"] = static_lod
		dash._draw_part(canvas, Vector2(100, 100), 55.0, 0.0, 1.0, player, 2)
		gauge._draw_part(canvas, Vector2(100, 100), 55.0, 0.0, 1.0, {"pillar_drawer": drawer, "frame_texture": collar, "pillar_hud_static_lod": static_lod}, 3)
	_expect(drawer.glass_calls == 0 and drawer.lod_calls == 0, "painted normal and static HUDs must not overlay glossy glass")
	input["dash_orb_state_atlas_texture"] = null
	var fallback: Dictionary = builder.build_dash_orb_context(input, drawer)
	_expect(not fallback.get("painted_orb", false), "missing atlas restores legacy material")
	for static_lod: bool in [false, true]:
		fallback["pillar_hud_static_lod"] = static_lod
		dash._draw_part(canvas, Vector2(100, 100), 55.0, 0.0, 1.0, fallback, 2)
		gauge._draw_part(canvas, Vector2(100, 100), 55.0, 0.0, 1.0, {"pillar_drawer": drawer, "pillar_hud_static_lod": static_lod}, 3)
	_expect(drawer.glass_calls == 2 and drawer.lod_calls == 2, "reverse leg restores both legacy glass routes")
	var tokens := TokenFill.new()
	_expect(not tokens._should_draw_compact_full_single_token(player, 1.0, false), "painted full token avoids legacy highlight cache")
	_expect(tokens._should_draw_compact_full_single_token(fallback, 1.0, false), "legacy compact token remains available")
	for ratio: float in [0.25, 0.5, 1.0]:
		tokens._draw_single_dash_token(canvas, drawer, Vector2(100, 100), 55.0, 1 if ratio == 1.0 else 0, ratio, 0.0, player)
	_expect(drawer.liquid_ratios == [0.25, 0.5, 1.0], "painted token retains partial and full liquid routing")
	drawer.liquid_ratios.clear()
	var fill := GaugeFill.new()
	for ratio: float in [0.0, 0.25, 0.75, 1.0]:
		fill.draw(canvas, drawer, Vector2(100, 100), 55.0, 0.0, 1.0, ratio, {"frame_texture": collar})
	_expect(drawer.liquid_ratios == [0.0, 0.25, 0.75, 1.0], "painted gauge retains empty, charge, high and full routing")
	_expect(fill._get_fill_palette(1.0, true)["top"] != fill._get_fill_palette(0.75, true)["top"], "full gauge keeps its distinct gold signal")
	_expect("painted_orb" in Dash.GLASS_FIELDS, "retained glass invalidates material changes")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
