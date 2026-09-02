extends SceneTree

const PillarLiquidDrawer := preload("res://scripts/hud/pillar_liquid_drawer.gd")
const PillarOrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const PillarDashTokenFillRenderer := preload(
	"res://scripts/hud/pillar_dash_token_fill_renderer.gd"
)
const PillarGaugeOrbFillRenderer := preload(
	"res://scripts/hud/pillar_gauge_orb_fill_renderer.gd"
)

const RADII := [12.0, 20.0, 32.0]
const FILL_STEP_COUNT := 200
const TIME_STEP_COUNT := 200
const FILL_STEP := 0.005
const TIME_STEP := 0.05
const FAST_LOD_QUALITY := 0.58
const CENTER := Vector2(48.0, 48.0)

var _failed := false
var _force_unsafe_geometry := false


class FastLiquidDrawProbe:
	extends Node2D

	var pillar_drawer: Object = null
	var dash_fill_renderer: Object = null
	var gauge_fill_renderer: Object = null

	func _draw() -> void:
		dash_fill_renderer.draw_tokens(
			self,
			pillar_drawer,
			Vector2(48.0, 48.0),
			20.0,
			1,
			0,
			0.08,
			3.45,
			1.0,
			1.0,
			-PI * 0.5,
			TAU,
			{"hud_lod_scale": FAST_LOD_QUALITY}
		)
		gauge_fill_renderer.draw(
			self,
			pillar_drawer,
			Vector2(112.0, 48.0),
			25.0,
			3.45,
			1.0,
			0.55,
			{
				"hud_lod_scale": FAST_LOD_QUALITY,
				"pillar_hud_static_lod": true,
			}
		)


func _init() -> void:
	_force_unsafe_geometry = "--force-unsafe-fast-lod-liquid" in OS.get_cmdline_user_args()
	get_root().size = Vector2i(160, 96)
	call_deferred("_run")


func _run() -> void:
	var drawer := PillarLiquidDrawer.new()
	var enforce_arc_clearance := not _force_unsafe_geometry
	if _force_unsafe_geometry:
		print(
			"pillar_liquid_fast_lod_polygon_smoke: "
			+ "forced unsafe geometry should make the triangulation sweep RED"
		)

	var started_msec := Time.get_ticks_msec()
	var sweep := _run_full_sweep(drawer, enforce_arc_clearance)
	var elapsed_msec := Time.get_ticks_msec() - started_msec
	var sweep_failures := int(sweep.get("failures", -1))
	_expect(
		sweep_failures == 0,
		"fast-LOD polygon sweep must have zero triangulation failures; failures=%d first=%s"
		% [sweep_failures, str(sweep.get("first_failure", {}))]
	)

	if not _force_unsafe_geometry:
		var counterproof := _find_low_fill_counterproof(drawer)
		_expect(
			not counterproof.is_empty(),
			"disabling the arc-clearance guard must reproduce a low-fill triangulation failure"
		)
		if not counterproof.is_empty():
			print(
				"pillar_liquid_fast_lod_polygon_smoke: counterproof_failure=%s"
				% str(counterproof)
			)
		await _exercise_production_draw_path(drawer)

	print(
		"pillar_liquid_fast_lod_polygon_smoke: "
		+ "sweep_cases=%d triangulation_failures=%d elapsed_msec=%d"
		% [int(sweep.get("cases", 0)), sweep_failures, elapsed_msec]
	)
	_finish()


func _run_full_sweep(drawer: Object, enforce_arc_clearance: bool) -> Dictionary:
	var case_count := 0
	var failure_count := 0
	var first_failure := {}
	for radius_value in RADII:
		var radius := float(radius_value)
		for fill_step in range(FILL_STEP_COUNT + 1):
			var fill_ratio: float = float(fill_step) * FILL_STEP
			for time_step in range(TIME_STEP_COUNT + 1):
				var t: float = float(time_step) * TIME_STEP
				case_count += 1
				var points: PackedVector2Array = drawer._build_fast_lod_liquid_points(
					CENTER,
					radius,
					fill_ratio,
					t,
					enforce_arc_clearance
				)
				var expects_no_fast_fill: bool = (
					fill_ratio <= 0.0
					or bool(drawer._is_stable_full_fill_ratio(fill_ratio))
				)
				if points.is_empty():
					if not expects_no_fast_fill:
						failure_count += 1
						if first_failure.is_empty():
							first_failure = {
								"radius": radius,
								"fill_ratio": fill_ratio,
								"t": t,
								"reason": "empty_geometry",
							}
					continue
				if Geometry2D.triangulate_polygon(points).is_empty():
					failure_count += 1
					if first_failure.is_empty():
						first_failure = {
							"radius": radius,
							"fill_ratio": fill_ratio,
							"t": t,
							"reason": "triangulation_failed",
						}
	return {
		"cases": case_count,
		"failures": failure_count,
		"first_failure": first_failure,
	}


func _find_low_fill_counterproof(drawer: Object) -> Dictionary:
	for radius_value in RADII:
		var radius := float(radius_value)
		for fill_step in range(1, 41):
			var fill_ratio: float = float(fill_step) * FILL_STEP
			for time_step in range(TIME_STEP_COUNT + 1):
				var t: float = float(time_step) * TIME_STEP
				var points: PackedVector2Array = drawer._build_fast_lod_liquid_points(
					CENTER,
					radius,
					fill_ratio,
					t,
					false
				)
				if points.is_empty() or Geometry2D.triangulate_polygon(points).is_empty():
					return {
						"radius": radius,
						"fill_ratio": fill_ratio,
						"t": t,
					}
	return {}


func _exercise_production_draw_path(drawer: Object) -> void:
	var probe := FastLiquidDrawProbe.new()
	probe.pillar_drawer = PillarOrbDrawer.new()
	probe.pillar_drawer.liquid_drawer = drawer
	probe.dash_fill_renderer = PillarDashTokenFillRenderer.new()
	probe.gauge_fill_renderer = PillarGaugeOrbFillRenderer.new()
	get_root().add_child(probe)
	for _frame in range(4):
		await process_frame
	probe.queue_free()
	await process_frame
	print(
		"pillar_liquid_fast_lod_polygon_smoke: "
		+ "production_draws=dash_low_fill_0.08,gauge_normal_fill_0.55 lod=0.58"
	)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error(message)


func _finish() -> void:
	if _failed:
		quit(1)
		return
	print("pillar_liquid_fast_lod_polygon_smoke: ok")
	quit(0)
