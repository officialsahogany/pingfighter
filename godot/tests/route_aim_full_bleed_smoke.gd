extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Pickups := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_ascent_flow_renderer.gd")
const Drawer := preload("res://scripts/core/battle_scene_drawer.gd")
const InputController := preload("res://scripts/core/battle_scene_input_controller.gd")
const ServeTest := preload("res://tests/tower_ascent_route_serve_smoke.gd")
const WidthFixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")

class Owner extends WidthFixture.SelectionOwner:
	func get_viewport_rect() -> Rect2:
		return Rect2(0, 0, 1920, 1080)

class RouteFlow extends RefCounted:
	var phase := "ROUTE_AIM"
	var drawn_size := Vector2.ZERO
	func is_active() -> bool: return true
	func get_phase_name() -> String: return phase
	func draw(_canvas: CanvasItem, width: float, height: float) -> void:
		drawn_size = Vector2(width, height)

class Playfield extends RefCounted:
	var borders := 0
	var players := 0
	var balls := 0
	func draw_tower_route_playfield_border(_canvas: CanvasItem, _w: float, _h: float) -> void: borders += 1
	func draw_tower_route_player(_canvas: CanvasItem, _registry: Object, _offset: Vector2) -> void: players += 1
	func draw_tower_route_selector_ball(_canvas: CanvasItem, _registry: Object, _offset: Vector2, _w: float, _h: float) -> void: balls += 1

class HintCanvas extends ServeTest.FakeRouteAimCanvas:
	var centers: Array[float] = []
	var baselines: Array[float] = []
	func draw_string(_font: Font, pos: Vector2, _text: String, _alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, _size: int = 16, _color: Color = Color.WHITE) -> void:
		centers.append(pos.x + width * 0.5)
		baselines.append(pos.y)

var _failures: Array[String] = []

func _init() -> void:
	var owner := Owner.new()
	var registry := WidthFixture.Registry.new()
	var phase := RouteFlow.new()
	registry.modules["tower_ascent_flow_owner"] = phase
	owner.set("current_stage", 1)
	owner.set("playfield_width", 1334.0)
	_expect(Policy.sync_frame(owner, registry) == 1334.0, "stage1 victory to ROUTE_AIM has no width snap")
	phase.phase = "NODE_MODAL"
	_expect(Policy.sync_frame(owner, registry) == 1334.0, "node modal keeps the battle width (PW-11 D1, 2026-09-16)")
	phase.phase = "ROUTE_AIM"
	owner.set("current_stage", 2)
	_expect(Policy.sync_frame(owner, registry) == 1334.0, "stage2 ROUTE_AIM uses shared wide policy")
	var flow := Flow.new()
	var renderer := Renderer.new()
	var drawer := Drawer.new()
	var playfield := Playfield.new()
	registry.modules["battle_playfield_scene_drawer"] = playfield
	var canvas := Node2D.new()
	for width in [760.0, 1334.0]:
		var left: Vector2 = flow._route_target_aim_position(0, 2, width)
		var right: Vector2 = flow._route_target_aim_position(1, 2, width)
		var center: Vector2 = flow._route_target_aim_position(0, 1, width)
		_expect(absf(left.x - width * 220.0 / 760.0) < 0.05, "left target width fraction")
		_expect(absf(right.x - width * 540.0 / 760.0) < 0.05 and left.y == 165.0, "right target width fraction and fixed y")
		_expect(center == Vector2(width * 0.5, 165), "single target centered")
		var rect := Tuning.route_pickup_placement_rect(width)
		_expect(absf(rect.position.x - width * 70.0 / 760.0) < 0.05 and absf(rect.size.x - width * 620.0 / 760.0) < 0.05, "pickup placement width fractions")
		_expect(rect.position.y == 235.0 and rect.size.y == 310.0, "pickup y unchanged")
		_expect(Tuning.route_acquisition_target(width) == Vector2(width * 0.5, 690), "acquisition target centered")
		var pickups := Pickups.new()
		var roll := pickups.begin({"seed": 83521, "state": 83521}, [], pickups.build_active_candidates(null, null), null, width)
		_expect(bool(roll.accepted), "real pickup placement accepts width")
		for pickup: Dictionary in pickups.get_pickups():
			_expect(rect.has_point(pickup.position), "production pickup inside width rect")
		var hints := HintCanvas.new()
		renderer.debug_draw_route_aim(hints, ServeTest.FakeRouteAimFlow.new(), width, 750.0)
		_expect(hints.centers == [width * 0.5, width * 0.5], "both actually drawn hint lines centered")
		_expect(hints.baselines == ([64.0, 86.0] if width > 760.0 else [42.0, 64.0]), "wide hints clear the top bar; narrow baselines unchanged")
		playfield.borders = 0
		drawer._draw_tower_ascent_playfield_flow_only(canvas, registry, width, 750.0)
		_expect(playfield.borders == (0 if width > 760.0 else 1), "production composition border 0 wide / 1 narrow")
		_expect(phase.drawn_size == Vector2(width, 750), "drawer forwards physical dimensions to flow")
		owner.set("playfield_width", width)
		var input := InputController.new()._build_tower_input_layout(owner, registry.get_instance)
		var expected: Dictionary = registry.get_instance("battle_view_layout").build_game_layout(Vector2(1920, 1080), width, 750.0)
		_expect(input == expected, "input and rendered playfield use identical transform")
		print("PW5_GEOMETRY width=%s targets=%s pickups=%s borders=%d hints=%s" % [width, [left, right, center], rect, playfield.borders, hints.centers])
	_expect(Tuning.TEMP_ROUTE_TARGET_LEFT_X == 220.0 and Tuning.TEMP_ROUTE_TARGET_RIGHT_X == 540.0 and Tuning.TEMP_ROUTE_TARGET_CENTER_X == 380.0, "legacy target aliases exactly preserved")
	_expect(Tuning.TEMP_ROUTE_PICKUP_PLACEMENT_RECT == Rect2(70, 235, 620, 310), "legacy pickup alias exactly preserved")
	var narrow := Pickups.new()
	var explicit := Pickups.new()
	var candidates := narrow.build_active_candidates(null, null)
	_expect(narrow.begin({"seed": 420, "state": 420}, [], candidates) == explicit.begin({"seed": 420, "state": 420}, [], candidates, null, 760.0), "760 default/explicit pickups and RNG byte parity")
	var wide_panel: Rect2 = renderer._route_wind_panel_rect(Vector2(900, 650), 1334)
	var narrow_panel: Rect2 = renderer._route_wind_panel_rect(Vector2(900, 650), 760)
	_expect(wide_panel.position.x > 900 and narrow_panel.position.x < 900, "wind panel respects passed right edge")
	# Real entry must promote before target cache / pickup roll after a modal.
	Flags.debug_set_vertical_slice_enabled(true)
	owner.set("current_stage", 1)
	owner.set("playfield_width", 760.0)
	_expect(flow.begin_vertical_slice(null, Callable(), {"map_seed": 83521}), "real route flow starts")
	flow.set("_active_owner", owner)
	_expect(flow._enter_route_aim(), "real modal re-entry")
	_expect(Policy.get_width(owner) == 1334.0, "route entry promotes before first draw")
	for target: Dictionary in flow.get_route_aim_targets():
		_expect(target.position.x > 380.0, "real cached targets already use wide field")
	flow._finish_vertical_slice()
	Flags.debug_set_vertical_slice_enabled(false)
	canvas.free()
	registry.modules.clear()
	if _failures.is_empty():
		print("route_aim_full_bleed_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)

func _expect(value: bool, label: String) -> void:
	if not value: _failures.append(label)
