extends SceneTree

const Catalog := preload("res://scripts/lingpet/guardian_skill_emblem_catalog.gd")
const Manifest := preload("res://scripts/lingpet/guardian_skill_emblem_manifest.gd")
const PetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const BossManifest := preload("res://scripts/stages/common/boss_skill_emblem_manifest.gd")
const Controller := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const Rail := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const Tray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const PENDING := ["onimaru_headbutt"]
const REUSE := {"monkeyring_banana_slice": "monkey_banana_slice", "monkeyring_wild_roar": "monkey_wild_roar"}

var _failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_manifest.json"))
	var assets: Dictionary = data.get("assets", {})
	var launch_ids: Dictionary = {}
	for pet_id in PetCatalog.get_pet_ids(true):
		for skill in PetCatalog.get_active_skill_pool(pet_id):
			if str(skill.get("activation_model", "launch")) == "launch":
				launch_ids[str(skill["id"])] = true
	_expect(launch_ids.size() == 25, "production launch inventory is 25 (including disabled pets)")
	_expect(not launch_ids.has("baekrin_saddle"), "interaction permit excluded by production activation model")
	_expect(assets.size() == 25 and Catalog.get_symbol_ids().size() == 25, "25 serialized and catalog IDs")
	for key in launch_ids:
		_expect(Catalog.has_emblem(str(key)) and assets.has(key), "launch inventory coverage: " + str(key))
	for key in Catalog.get_symbol_ids():
		_expect(launch_ids.has(key), "no non-launch emblem: " + str(key))
	if not _failures.is_empty():
		_finish.call_deferred()
		return
	print("GUARDIAN_EMBLEM_INVENTORY launch=25 catalog=25 disabled_included=true permit_excluded=true")
	var png_count := 0
	for filename in DirAccess.get_files_at("res://assets/sprites/hud/guardian_skill_emblems"):
		if filename.ends_with(".png"):
			png_count += 1
	_expect(png_count == 24, "one plate plus 23 new symbols; two existing boss paths")
	_expect(Catalog.get_plate_inner_rect() == Rect2(34, 72, 124, 130), "plate window")
	_expect(Catalog.get_plate_ring_anchor() == Vector2(95, 228), "plate ring")
	var cold := Catalog.get_prewarm_debug_snapshot()
	_expect(Catalog.peek_plate() == null, "cold plate returns null")
	for key in launch_ids:
		_expect(Catalog.peek_emblem(str(key)) == null, "cold peek returns null: " + str(key))
		_expect(not ResourceLoader.has_cached(str(assets[key]["res_path"])), "cold resource cache: " + str(key))
	for index in range(128):
		var unknown := "unknown_%d" % index
		_expect(not Catalog.has_emblem(unknown), "unknown metadata")
		_expect(Catalog.peek_emblem(unknown) == null, "unknown cached-only miss")
		_expect(Catalog.get_symbol_alpha_rect(unknown) == Rect2(), "unknown rectangle")
	Catalog.prewarm_ids(["", "plate", "../missing", "baekrin_saddle"])
	_expect(Catalog.prewarm_step(), "invalid-only queue ready")
	_expect(Catalog.get_prewarm_debug_snapshot() == cold, "cold/unknown queries do zero loader work")
	var copied := Catalog.get_symbol_ids()
	copied.clear()
	_expect(Catalog.get_symbol_ids().size() == 25, "caller cannot mutate manifest IDs")

	# Only unrelated rail/socket/tray readiness is fixtured. Production dispatch,
	# boss prewarm and every guardian texture use their actual loading owners.
	var old_rail := Rail._prewarm_complete
	var old_owned: Texture2D = Sockets.owned
	var old_reward: Texture2D = Sockets.reward
	var old_tray: Texture2D = Tray._texture
	var fixture_image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	fixture_image.fill(Color.WHITE)
	var fixture := ImageTexture.create_from_image(fixture_image)
	Rail._prewarm_complete = true
	Sockets.owned = fixture
	Sockets.reward = fixture
	Tray._texture = fixture
	var controller := Controller.new()
	var complete := false
	var deadline := Time.get_ticks_msec() + 30000
	var calls := 0
	while not complete and Time.get_ticks_msec() < deadline:
		var before := int(Catalog.get_prewarm_debug_snapshot()["materializations"])
		complete = controller._run_stage_runtime_prewarm_step(null, Callable(), 1, 11)
		var after := int(Catalog.get_prewarm_debug_snapshot()["materializations"])
		_expect(after - before <= 1, "at most one guardian texture materialized per production call")
		calls += 1
		await process_frame
	_expect(complete and calls > 1, "production loading barrier waits for all 25 skills")
	var warm := Catalog.get_prewarm_debug_snapshot()
	_expect(int(warm["materializations"]) == 26, "plate and 25 symbols materialized once")
	_expect(int(warm["pending"]) == 0 and warm["failed_ids"].is_empty(), "all imported textures ready")
	_expect(controller._run_stage_runtime_prewarm_step(null, Callable(), 1, 11), "repeat production route ready")
	_expect(controller._run_stage_runtime_prewarm_step(null, Callable(), 8, 11), "reverse unsupported-stage route reuses guardian cache")
	Catalog.prewarm_ids(Catalog.get_symbol_ids())
	_expect(Catalog.prewarm_step(), "duplicate admission ready")
	var all_assets := assets.duplicate()
	all_assets["plate"] = data["plate"]
	var accepted := 0
	for key in all_assets:
		var entry: Dictionary = all_assets[key]
		var path := str(entry["res_path"])
		_expect(FileAccess.get_sha256(path) == str(entry["sha256"]), "source checksum: " + str(key))
		var source := Image.new()
		_expect(source.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK, "source PNG decode: " + str(key))
		var expected_size := Vector2i(192, 256) if key == "plate" else Vector2i(256, 256)
		_expect(source != null and source.get_size() == expected_size, "source dimensions: " + str(key))
		var bounds: Array = entry["alpha_bbox"]
		var rect := Rect2i(int(bounds[0]), int(bounds[1]), int(bounds[2]), int(bounds[3]))
		if source != null:
			_expect(source.get_used_rect() == rect, "real source alpha rectangle: " + str(key))
		if key == "plate":
			_expect(path == Manifest.PLATE_PATH and bool(entry["user_accepted"]), "accepted plate metadata")
		else:
			_expect(Manifest.SYMBOLS[key]["path"] == path, "serialized path: " + str(key))
			_expect(Catalog.get_symbol_alpha_rect(str(key)) == Rect2(rect), "serialized alpha rectangle: " + str(key))
			var user_accepted := bool(entry["user_accepted"])
			_expect(user_accepted == not PENDING.has(key), "GC acceptance boundary: " + str(key))
			_expect(Manifest.SYMBOLS[key]["user_accepted"] == user_accepted, "acceptance metadata parity: " + str(key))
			if user_accepted:
				accepted += 1
			if REUSE.has(key):
				_expect(path == BossManifest.SYMBOLS[REUSE[key]]["path"], "exact reused boss path: " + str(key))
			else:
				_expect(path.begins_with("res://assets/sprites/hud/guardian_skill_emblems/"), "owned guardian path")
		var config := ConfigFile.new()
		_expect(config.load(path + ".import") == OK, "import sidecar: " + str(key))
		_expect(config.get_value("params", "compress/mode", -1) == 0, "lossless import: " + str(key))
		_expect(config.get_value("params", "mipmaps/generate", false), "mipmap import: " + str(key))
		var texture := Catalog.peek_plate() if key == "plate" else Catalog.peek_emblem(str(key))
		_expect(texture is CanvasTexture, "prepared CanvasTexture: " + str(key))
		if texture is CanvasTexture:
			var canvas := texture as CanvasTexture
			_expect(canvas.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "private mip filter")
			_expect(canvas.diffuse_texture is CompressedTexture2D, "imported texture")
			_expect(texture.get_size() == Vector2(expected_size), "runtime dimensions")
			var imported := canvas.diffuse_texture.get_image()
			_expect(imported != null and imported.has_mipmaps(), "materialized mip chain: " + str(key))
			for _repeat in range(4):
				var again := Catalog.peek_plate() if key == "plate" else Catalog.peek_emblem(str(key))
				_expect(again == texture, "stable cache identity")
	_expect(accepted == 24, "24 accepted symbols; the GC horn revision remains pending")
	_expect(Catalog.get_prewarm_debug_snapshot() == warm, "warm peeks and repeats do zero loader work")
	print("GUARDIAN_EMBLEM_PREWARM calls=%d materializations=%d max_step_usec=%d accepted=%d pending_art=1" % [
		calls, int(warm["materializations"]), int(warm["max_step_usec"]), accepted])
	Rail._prewarm_complete = old_rail
	Sockets.owned = old_owned
	Sockets.reward = old_reward
	Tray._texture = old_tray
	controller = null
	fixture = null
	_finish.call_deferred()


func _finish() -> void:
	for _frame in range(4):
		Loader.clear_caches()
		await process_frame
	if _failures.is_empty():
		print("guardian_skill_emblem_catalog_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
