extends SceneTree

# Committed baseline has five older common icons. Preserve them while adding the
# accepted sixth icon; do not require the unrelated uncommitted 35-icon migration.
const Paths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Slots := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const Perks := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const Common := preload("res://scripts/characters/common_skill_catalog.gd")
const CharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const Pso := preload("res://scripts/core/battle_pso_prewarmer.gd")
const ID := "molewang_vision_tunnel_raid"
const UNLOCK := "unlock_molewang_vision_tunnel_raid"
const ORB := "res://assets/sprites/skills/molewang_vision_tunnel_raid_skill_orb_watercolor_unified_v1.png"
const MANUAL := "res://assets/sprites/perks/molewang_vision_tunnel_raid_manual_icon_imagegen_v1.png"
const COMMON_IDS := ["soul_summon_art", "dalji_vision_chain_top", "gaksital_vision_fan_throw",
	"cheongringwi_vision_dragon_torrent", "yeonmyo_vision_bonghongwe", ID]
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var slots := Slots.new()
	var resources := Resources.new()
	var runtime := CharacterRuntime.new()
	_expect(Common.get_all_skill_ids() == COMMON_IDS, "common catalog has six entries in stable order")
	for id: String in COMMON_IDS:
		for paths: Dictionary in [Paths.SMASHER_SKILL_ICON_PATHS, Paths.VIPER_SKILL_ICON_PATHS, Paths.COMMANDO_SKILL_ICON_PATHS]:
			_expect(paths.has(id) and ResourceLoader.exists(str(paths.get(id, ""))), "mapped shared icon exists: " + id)
		_expect(slots._resolve_skill_icon_texture(id, {}) != null, "mapless shared fallback: " + id)
		_expect(Perks.SKILL_ICON_PATHS.has(id), "tooltip skill namespace: " + id)
		_expect(Perks.MANUAL_ICON_PATHS.has(Common.get_unlock_id_for_skill(id)), "manual namespace: " + id)
	for character: String in ["optimus", "blacksmith"]:
		_expect(runtime.get_skill_icon_texture_key(character) == "", "character uses mapless fallback: " + character)
		_expect(slots._resolve_skill_icon_texture(ID, {}) == Slots.MOLEWANG_VISION_TUNNEL_RAID_ICON, "accepted fallback: " + character)
	_expect(slots._resolve_skill_icon_texture("missing_skill", {}) == null, "unknown id retains procedural fallback")
	var marker := ImageTexture.create_from_image(Image.create(8, 8, false, Image.FORMAT_RGBA8))
	_expect(slots._resolve_skill_icon_texture(ID, {ID: marker}) == marker, "explicit map overrides shared fallback")
	_expect(slots._resolve_skill_icon_texture(ID, {ID: false}) == Slots.MOLEWANG_VISION_TUNNEL_RAID_ICON, "invalid mapped value retains shared fallback")
	_expect(ORB in Paths.PAINTERLY_ICON_PATHS, "imported loading policy owns the orb")
	_expect(Perks.SKILL_ICON_PATHS.get(ID) == ORB and Perks.MANUAL_ICON_PATHS.get(UNLOCK) == MANUAL, "approved pair paths")
	_expect(FileAccess.get_sha256(ORB) == "6c2588e4cddc3a9fac578aeff698c52955addc206ba64aa984a7c77ebc9ac8f2", "accepted v2 orb bytes")
	_expect(FileAccess.get_sha256(MANUAL) == "3a345c7d1db02a10bc5c70c24f2be875432663856330c81a8058c494b3e26e86", "accepted v2 manual bytes")
	var settings := ConfigFile.new()
	_expect(settings.load(ORB + ".import") == OK, "orb import exists")
	_expect(settings.get_value("params", "compress/mode", -1) == 2, "VRAM compression")
	_expect(settings.get_value("params", "process/size_limit", 0) == 256, "bounded GPU texture")
	for character: String in ["smasher", "viper", "soldier"]:
		var matched := 0
		for job: Dictionary in resources.get_transition_texture_prewarm_jobs({"selected_character_type": character, "current_stage": 1}):
			if str(job.get("path", "")) == ORB:
				matched += 1
				_expect(bool(job.get("prefer_imported", false)), "background prewarm preserves import: " + character)
		_expect(matched == 1, "one new orb prewarm job: " + character)
		_evict_orb_caches()
		resources = Resources.new()
		var paths: Dictionary = resources._get_selected_skill_icon_paths(character)
		var step := paths.keys().find(ID)
		var deadline := Time.get_ticks_msec() + 30000
		var done := false
		while not done and Time.get_ticks_msec() < deadline:
			done = resources._prewarm_selected_skill_icon_texture_step(character, step)
			if not done:
				await process_frame
		_expect(done, "cold staged prewarm completes: " + character)
		var cache: Dictionary = resources.get("_resource_cache")
		var map: Dictionary = cache.get(runtime.get_skill_icon_texture_key(character), {})
		_check_orb(map.get(ID) as Texture2D, "staged " + character)
	_evict_orb_caches()
	_check_orb(resources._load_texture_resource(ORB), "synchronous battle load")
	_evict_orb_caches()
	var pso := Pso.new()
	_expect(pso._get_texture(ORB) == null and Loader.get_cached_texture(ORB) == null, "cold PSO draw never performs a load")
	pso.free()
	var perks := Perks.new()
	var matched_jobs := 0
	for job: Dictionary in perks._build_prewarm_asset_jobs():
		if str(job.get("path", "")) in [ORB, MANUAL] or str(job.get("id", "")) in [ID, UNLOCK]:
			_expect(perks._run_prewarm_asset_job(job), "pair prewarm job completes")
			matched_jobs += 1
	_expect(matched_jobs == 3, "orb, book textures and equipped skill source are prewarmed")
	var source: Dictionary = perks._get_skill_icon_source(ID)
	_check_orb(source.get("texture") as Texture2D, "perk-first cold load")
	_expect(Loader.get_cached_texture(MANUAL) != null, "manual texture is warm before reward source resolution")
	var book: Dictionary = perks._get_icon_source(UNLOCK)
	var book_texture: Texture2D = book.get("texture") as Texture2D
	_expect(book_texture != null and book_texture.get_size() == Vector2(256, 256), "book source keeps its silhouette dimensions")
	_expect(book_texture == Loader.get_cached_texture(MANUAL), "book source is the prewarmed texture")
	_expect(book_texture != source.get("texture"), "unlock book cannot alias the equipped orb")
	_expect(perks._get_icon_source("missing_skill").is_empty(), "unknown perk remains absent")
	pso = Pso.new()
	_expect(pso._get_texture(ORB) == Loader.get_cached_texture(ORB), "warm PSO consumes shared imported orb cache")
	pso.free()
	Loader.clear_caches()
	Slots.MOLEWANG_VISION_TUNNEL_RAID_ICON.take_over_path(ORB)
	if failures.is_empty():
		print("molewang_vision_tunnel_raid_icon_smoke: ok common=6 molewang=v2 imported=256 cold_staged=3 fallback=2 namespaces=2 pso=cache_only")
	else:
		for failure: String in failures:
			push_error(failure)
	root.get_node("ApplicationQuitCoordinator").request_quit(0 if failures.is_empty() else 1)


func _evict_orb_caches() -> void:
	Loader.evict_cached_texture(ORB)
	# The HUD preload also occupies Godot's engine cache. Detach that identity
	# in this disposable process so a cold-first consumer cannot pass by reuse.
	if ResourceLoader.has_cached(ORB):
		var cached := ResourceLoader.load(ORB)
		cached.resource_path = ""
	_expect(not ResourceLoader.has_cached(ORB), "cold fixture removes the engine texture cache")


func _check_orb(texture: Texture2D, route: String) -> void:
	_expect(texture is CompressedTexture2D, route + " uses the imported resource")
	if texture != null:
		_expect(texture.get_size() == Vector2(256, 256), route + " keeps GPU dimensions bounded")
		_expect(texture.resource_path == ORB, route + " keeps approved resource identity")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
