extends SceneTree

const Harness := preload("res://tests/support/stage1_wide_boss_guard_fixture.gd")
var _failed := false

func _init() -> void:
	var rows: Array = []
	for variant in ["yeonmyo", "teddy_bear", "alice"]:
		for width in [760.0, 1334.0]:
			var row := Harness.new().run(width, false, false, true, 0, 3, variant)
			rows.append(row)
			print("PW9_STAGE3_GUARD ", JSON.stringify(row))
			if width > 760.0 and absf(float(row.rate) - 0.84) > 0.050001:
				push_error("Stage 3 wide guard rate outside 84 +/- 5 percent: " + variant)
				_failed = true
			if row.timeouts != 0:
				_failed = true
	var directory := "res://.godot/pw9_stage3"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var file := FileAccess.open(directory + "/guard_metrics.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"seed": Harness.SAMPLE_SEED, "rallies": Harness.RALLIES, "cases": rows}, "\t"))
	if not _failed:
		print("stage3_wide_boss_guard_rate_smoke: ok")
	quit(1 if _failed else 0)
