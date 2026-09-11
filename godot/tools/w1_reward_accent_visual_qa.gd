extends SceneTree

const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Builder := preload("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
const Loot := preload("res://scripts/core/victory_loot_phase_state.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const SIZE := Vector2i(2020, 1246)

class Factory:
	extends "res://tools/tower_reward_pick_visual_qa.gd"
	func _init() -> void:
		pass

class CaptureCanvas:
	extends Node2D
	var loot: Object
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.045, 0.055, 0.065))
		loot.draw_reward_pick(self, Vector2(SIZE))

var viewport: SubViewport
var output: String
var failed := false
var receipts: Array[Dictionary] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		push_error("W1 requires windowed Vulkan")
		quit(1)
		return
	Language.set_test_locale_override("ko")
	output = ProjectSettings.globalize_path("res://../docs/qa_evidence/w1_reward_accent_20260911")
	DirAccess.make_dir_recursive_absolute(output)
	viewport = SubViewport.new()
	viewport.size = SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var factory := Factory.new()
	var registry := Factory.CaptureRegistry.new()
	registry.instances["tower_ascent_unlock_store"] = Factory.CaptureUnlockStore.new()
	var generated: Array[Dictionary] = Builder.new()._build_mugong_choices(
		Catalog.new().get_all_perk_data(), Factory.CaptureOwner.new(), registry, {}
	)
	var choices := factory._build_general_choices()
	# The accepted leg takes the two scaling cards directly from the production
	# builder. The same state/loot/renderer route draws both captured legs.
	for index in range(2):
		var perk_id := str(choices[index].get("id", ""))
		for candidate in generated:
			if str(candidate.get("id", "")) == perk_id:
				choices[index] = factory._finalize_choice(candidate, "mugong", 2)
	var missing := choices.duplicate(true)
	for index in range(2):
		missing[index].erase("description")
	var before := await _capture(factory, missing, "w1_missing_description_2020x1246.png", false)
	var after := await _capture(factory, choices, "w1_production_accent_2020x1246.png", true)
	var changed := 0
	for y in range(375, 475):
		for x in range(280, 980):
			if before.get_pixel(x, y) != after.get_pixel(x, y):
				changed += 1
	_expect(changed > 100, "W1 numeric description region must change pixels")
	var receipt := {
		"renderer": RenderingServer.get_current_rendering_driver_name(),
		"size": [SIZE.x, SIZE.y], "changed_description_pixels": changed,
		"production_path": "_build_mugong_choices -> TowerRewardPickState -> VictoryLootPhaseState.draw_reward_pick -> draw_tower_reward_pick -> _ensure_card_desc_cache",
		"legs": receipts,
	}
	var file := FileAccess.open(output.path_join("visual_receipt.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipt, "\t") + "\n")
	file.close()
	factory.free()
	viewport.queue_free()
	await process_frame
	Language.set_test_locale_override("")
	Loader.clear_caches()
	if failed:
		quit(1)
		return
	print("w1_reward_accent_visual_qa: captures=2 size=2020x1246 driver=vulkan changed_description_pixels=%d" % changed)
	print("w1_reward_accent_visual_qa: ok")
	quit(0)

func _capture(factory: Object, choices: Array[Dictionary], filename: String, expect_accent: bool) -> Image:
	var fixture: Dictionary = factory._build_z16_capture_fixture(choices, {"megingjord": 1})
	var canvas := CaptureCanvas.new()
	canvas.loot = Loot.new()
	canvas.loot.active = true
	canvas.loot._reward_pick_state = fixture.reward_state
	fixture.renderer.set("_draw_time_override_msec", 10000)
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	_expect(image.get_size() == SIZE, "W1 capture resolution must be exact")
	_expect(image.save_png(output.path_join(filename)) == OK, "W1 capture must save")
	var cache: Array = fixture.renderer.get("_card_desc_cache")
	var rows: Array[Dictionary] = []
	_expect(cache.size() == choices.size(), "W1 production draw must build every description cache")
	for index in range(mini(2, cache.size())):
		var accent: Array = cache[index].get("accent_lines", [])
		_expect(not accent.is_empty() if expect_accent else accent.is_empty(), "W1 accent presence must match the input leg")
		rows.append({"id": choices[index].get("id"), "description": choices[index].get("description", ""), "accent_lines": accent, "body_lines": cache[index].get("body_lines", [])})
	if expect_accent and not rows.is_empty():
		_expect("몸집 크기 6% 증가" in " ".join(rows[0].accent_lines), "W1 actual reward draw must cache the complete iron body numeric effect")
	receipts.append({"capture": filename, "expect_accent": expect_accent, "cards": rows})
	canvas.loot.reset()
	canvas.queue_free()
	await process_frame
	return image

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
