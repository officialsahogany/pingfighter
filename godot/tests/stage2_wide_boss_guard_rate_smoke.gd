extends SceneTree

const Harness := preload("res://tests/support/stage1_wide_boss_guard_fixture.gd")

func _init() -> void:
	var passed := true
	var rows: Array = []
	for variant: String in ["cheongringwi", "molewang", "arachne"]:
		var harness := Harness.new()
		harness.stage_id = 2
		harness.variant = variant
		for width: float in [760.0, 1334.0]:
			var row := harness.run(width)
			rows.append(row)
			print("PW9_STAGE2_GUARD ", JSON.stringify(row))
			if width > 760.0 and absf(row.rate - 0.84) > 0.050001:
				push_error("Stage 2 wide guard rate outside 84 +/- 5: " + variant)
				passed = false
			if row.timeouts != 0:
				passed = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/pw9_stage2"))
	var file := FileAccess.open("res://.godot/pw9_stage2/guard.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"seed": Harness.SAMPLE_SEED, "rallies_per_case": Harness.RALLIES, "cases": rows}, "\t"))
	file.close()
	if passed:
		print("stage2_wide_boss_guard_rate_smoke: ok")
	quit(0 if passed else 1)
