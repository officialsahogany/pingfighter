extends SceneTree

const Harness := preload("res://tests/support/stage1_wide_boss_guard_fixture.gd")

func _init() -> void:
	var harness := Harness.new()
	var normal := harness.run(760.0)
	var wide := harness.run(1334.0)
	var normal_off := harness.run(760.0, true)
	var wide_off := harness.run(1334.0, true)
	for row in [normal, wide, normal_off, wide_off]:
		print("PW2_REV1_GUARD ", JSON.stringify(row))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/pw2_rev1"))
	var output := FileAccess.open("res://.godot/pw2_rev1/guard_metrics.json", FileAccess.WRITE)
	output.store_string(JSON.stringify({"seed": Harness.SAMPLE_SEED, "launch_speed": Harness.LAUNCH_SPEED, "angle_limit_degrees": Harness.ANGLE_LIMIT, "position_fraction_range": [0.1, 0.9], "cases": [normal, wide, normal_off, wide_off]}, "  "))
	var passed := true
	if absf(wide.rate - 0.84) > 0.030001:
		push_error("PW-6 wide guard rate must remain 84 percent +/- 3 percentage points")
		passed = false
	if wide.rate < normal.rate - 0.05:
		push_error("wide guard rate must stay within 5 percentage points")
		passed = false
	if wide_off.rate > normal_off.rate - 0.15:
		push_error("unscaled control must reproduce at least 15 percentage points of lost coverage")
		passed = false
	if wide.reversals > normal.reversals * 1.3:
		push_error("wide sign reversals must stay within 1.3 times legacy")
		passed = false
	for row in [normal, wide, normal_off, wide_off]:
		if row.timeouts != 0:
			push_error("every first approach must resolve")
			passed = false
	if passed:
		print("stage1_wide_boss_guard_rate_smoke: ok")
	quit(0 if passed else 1)
