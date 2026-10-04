extends SceneTree

const Catalog := preload("res://scripts/stages/common/boss_skill_emblem_catalog.gd")
const Manifest := preload("res://scripts/stages/common/boss_skill_emblem_manifest.gd")
const Controller := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const Rail := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const Tray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")
const R2_V2 := [
	"fan_throw", "patrol_guards", "tear_shower", "curse_chest", "hongryun_inferno", "stage6_super", "stage7_clone",
	"fan_wind", "sanjeok_club_strike", "water_cannon", "web_rescue", "friend_moles", "monkey_wild_roar",
	"mirror_world", "size_shift", "rabbit_projectile", "biyeon_crosswind", "biyeon_leaf_blades", "ure_triple_thunder",
	"ure_drum_counter", "mukhyeon_mirror_gate", "mukhyeon_shard_rain", "mukhyeon_tempered_hit", "danhong_ash_mark",
	"danhong_samjae_burn", "stage6_tetro_drop", "stage6_wall", "stage7_superspeed",
]

var _failures: Array[String] = []


func _init() -> void:
	_run.call_deferred()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
		"res://assets/sprites/hud/boss_skill_emblems/boss_skill_emblem_manifest.json"
	))
	var assets: Dictionary = data.get("assets", {})
	_expect(assets.size() == 55 and Catalog.get_symbol_ids().size() == 54 and Manifest.SYMBOLS.size() == 54, "54 symbols and one plate")
	_expect(R2_V2.size() == 28, "R2 accepted v2 selection")
	var png_count := 0
	for filename in DirAccess.get_files_at("res://assets/sprites/hud/boss_skill_emblems"):
		if filename.ends_with(".png"):
			png_count += 1
	_expect(png_count == 55, "exactly 55 runtime PNGs; retired versions removed")
	_expect(Catalog.get_plate_inner_rect() == Rect2(34, 72, 124, 130), "inner rect")
	_expect(Catalog.get_plate_ring_anchor() == Vector2(95, 228), "ring anchor")
	_expect(Manifest.PLATE_PATH == str(assets["plate"]["res_path"]), "serialized plate path")
	for stage in range(1, 8):
		_expect(Catalog.get_stage_skill_ids(stage) == data["stage_ids"][str(stage)], "serialized stage IDs: %d" % stage)
	var snapshot := Catalog.get_prewarm_debug_snapshot()
	for key in Catalog.get_symbol_ids():
		_expect(Catalog.has_emblem(str(key)), "known metadata: " + str(key))
		_expect(Catalog.peek_emblem(str(key)) == null, "cold peek does not load: " + str(key))
		_expect(not ResourceLoader.has_cached(str(assets[key]["res_path"])), "cold engine cache: " + str(key))
	for i in range(128):
		_expect(not Catalog.has_emblem("unknown_%d" % i), "unknown metadata")
		_expect(Catalog.peek_emblem("unknown_%d" % i) == null, "unknown cache miss")
		_expect(Catalog.get_symbol_alpha_rect("unknown_%d" % i) == Rect2(), "unknown rectangle")
	Catalog.prewarm_ids(["", "plate", "../missing", "not_in_manifest"])
	_expect(Catalog.prewarm_step(), "unknown-only admission is immediately complete")
	_expect(Catalog.peek_plate() == null, "unknown IDs do not request plate")
	_expect(Catalog.get_prewarm_debug_snapshot() == snapshot, "queries and invalid admission perform zero loader work")
	var copied_ids := Catalog.get_stage_skill_ids(1)
	copied_ids.clear()
	_expect(Catalog.get_stage_skill_ids(1).size() == 8, "caller cannot mutate stage metadata")

	# Existing unrelated step-11 owners are ready fixtures. The actual production
	# dispatch and emblem loading barrier remain real; no helper-only signoff.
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
	var stage_union: Dictionary = {}
	var started := Time.get_ticks_usec()
	for stage in range(1, 8):
		var ids := Catalog.get_stage_skill_ids(stage)
		_expect(not ids.is_empty(), "selected stage metadata: %d" % stage)
		for key in ids:
			stage_union[key] = true
			_expect(Catalog.peek_emblem(str(key)) == null, "future stage stays cold: " + str(key))
		var completed := controller._run_stage_runtime_prewarm_step(null, Callable(), stage, 11)
		_expect(not completed, "production loading step holds while new stage is pending: %d" % stage)
		var deadline := Time.get_ticks_msec() + 30000
		while not completed and Time.get_ticks_msec() < deadline:
			await process_frame
			completed = controller._run_stage_runtime_prewarm_step(null, Callable(), stage, 11)
		_expect(completed, "stage emblem loading completed: %d" % stage)
		for key in ids:
			_expect(Catalog.peek_emblem(str(key)) is CanvasTexture, "production step prepared symbol: " + str(key))
	_expect(stage_union.size() == 54, "stage union covers all 54 IDs")
	var warm_snapshot := Catalog.get_prewarm_debug_snapshot()
	var cold_prewarm_usec := Time.get_ticks_usec() - started
	_expect(int(warm_snapshot["materializations"]) == 55, "exactly one materialization per texture")
	_expect(warm_snapshot["failed_ids"].is_empty(), "no texture load failures")
	_expect(controller._run_stage_runtime_prewarm_step(null, Callable(), 8, 11), "unsupported stage is a no-op")
	_expect(controller._run_stage_runtime_prewarm_step(null, Callable(), 1, 11), "repeat and reverse stage are ready")
	_expect(Catalog.get_prewarm_debug_snapshot() == warm_snapshot, "repeat/unsupported routes do no loader work")
	for key in assets:
		var entry: Dictionary = assets[key]
		var path := str(entry["res_path"])
		var version := "v2" if R2_V2.has(key) else "v1"
		_expect(path.ends_with("boss_skill_emblem_%s_imagegen_%s.png" % [str(key), version]), "R2 final version: " + str(key))
		_expect(FileAccess.get_sha256(path) == str(entry["sha256"]), "accepted PNG checksum: " + str(key))
		var import_config := ConfigFile.new()
		_expect(import_config.load(path + ".import") == OK, "import sidecar exists: " + str(key))
		_expect(import_config.get_value("params", "compress/mode", -1) == 0, "lossless import: " + str(key))
		_expect(import_config.get_value("params", "mipmaps/generate", false), "mipmaps enabled: " + str(key))
		var texture := Catalog.peek_plate() if key == "plate" else Catalog.peek_emblem(str(key))
		_expect(texture is CanvasTexture, "CanvasTexture result: " + str(key))
		if not texture is CanvasTexture:
			continue
		var canvas_texture := texture as CanvasTexture
		_expect(canvas_texture.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS, "private mip filter: " + str(key))
		_expect(canvas_texture.diffuse_texture is CompressedTexture2D, "imported diffuse: " + str(key))
		_expect(texture.get_size() == (Vector2(192, 256) if key == "plate" else Vector2(256, 256)), "runtime dimensions: " + str(key))
		var imported_image: Image = canvas_texture.diffuse_texture.get_image()
		_expect(imported_image != null and imported_image.has_mipmaps(), "materialized mip chain: " + str(key))
		if imported_image != null:
			print("EMBLEM_IMPORT_VERIFIED id=%s version=%s mipmaps=%d" % [str(key), version, imported_image.get_mipmap_count()])
		if key != "plate":
			_expect(Manifest.SYMBOLS[key]["path"] == path, "serialized symbol path: " + str(key))
			var bounds: Array = entry["alpha_bbox"]
			_expect(Catalog.get_symbol_alpha_rect(str(key)) == Rect2(bounds[0], bounds[1], bounds[2], bounds[3]), "serialized alpha rect: " + str(key))
		for _repeat in range(4):
			var again := Catalog.peek_plate() if key == "plate" else Catalog.peek_emblem(str(key))
			_expect(again == texture, "stable cache identity: " + str(key))
	_expect(Catalog.get_prewarm_debug_snapshot() == warm_snapshot, "all warm queries remain read-only")
	print("EMBLEM_COLD_PREWARM_USEC=%d MAX_STEP_USEC=%d MATERIALIZATIONS=%d" % [
		cold_prewarm_usec, int(warm_snapshot["max_step_usec"]), int(warm_snapshot["materializations"])])
	Rail._prewarm_complete = old_rail
	Sockets.owned = old_owned
	Sockets.reward = old_reward
	Tray._texture = old_tray
	controller = null
	fixture = null
	if _failures.is_empty():
		print("boss_skill_emblem_catalog_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)
