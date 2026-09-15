extends SceneTree

const Harness := preload("res://tests/support/stage1_wide_boss_guard_fixture.gd")

func _init() -> void:
	var failed := false
	var rows: Array = []
	for variant in ["ponk"]:
		for width in [760.0, 1334.0]:
			var row := Harness.new().run(width, false, false, true, 0, 4, variant)
			rows.append(row)
			print("PW9_STAGE4_GUARD ", JSON.stringify(row))
			if width > 760.0 and absf(float(row.rate) - 0.84) > 0.050001:
				push_error("Stage 4 guard outside 84 +/- 5 percent: " + variant)
				failed = true
			failed = failed or row.timeouts != 0
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/pw9_stage4"))
	var file := FileAccess.open("res://.godot/pw9_stage4/guard_metrics.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"seed": Harness.SAMPLE_SEED, "rallies": Harness.RALLIES, "cases": rows}, "\t"))
	if not failed:
		print("stage4_wide_boss_guard_rate_smoke: ok")
	quit(1 if failed else 0)
