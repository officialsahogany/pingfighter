extends SceneTree

const Harness := preload("res://tests/support/stage1_wide_boss_guard_fixture.gd")

func _init() -> void:
	var rows: Array = []
	var passed := true
	for width in [760.0, 1334.0]:
		for unscaled in [false, true]:
			var row := Harness.new().run(width, unscaled, false, true, 0, 7)
			rows.append(row)
			print("PW9_STAGE7_GUARD ", JSON.stringify(row))
			passed = passed and row.timeouts == 0
			if width == 1334.0 and not unscaled:
				passed = passed and absf(row.rate - 0.84) <= 0.050001
	var rope := Harness.new().run(1334.0, false, false, true, 1, 7)
	rope["ropes"] = true
	rows.append(rope)
	print("PW9_STAGE7_GUARD ", JSON.stringify(rope))
	passed = passed and rope.timeouts == 0 and absf(rope.rate - 0.84) <= 0.050001
	passed = passed and rows[2].rate - rows[3].rate >= 0.15
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.godot/pw9_stage7"))
	var file := FileAccess.open("res://.godot/pw9_stage7/guard.json", FileAccess.WRITE)
	file.store_string(JSON.stringify({"seed": Harness.SAMPLE_SEED, "variant": "akamu_rigo", "cases": rows}, "\t"))
	if passed:
		print("stage7_wide_boss_guard_rate_smoke: ok")
	else:
		push_error("Stage 7 guard rate must be 84 percent +/- 5 with no timeouts")
	quit(0 if passed else 1)
