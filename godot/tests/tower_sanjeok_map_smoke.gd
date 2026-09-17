extends SceneTree

const Art := preload("res://scripts/tower_ascent/tower_sanjeok_map_art.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const ActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
var failures: Array[String] = []
var assertions := 0

class Flow:
	extends RefCounted
	var id := "sanjeok"
	func get_event_combat_encounter() -> Dictionary: return {"encounter_id": id}

class Registry:
	extends RefCounted
	var flow := Flow.new()
	func get_cached_instance(key: String) -> Object: return flow if key == "tower_ascent_flow_owner" else null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var resources := Resources.new()
	resources.call("_load_core_textures")
	resources.call("_load_stage_boss_textures", 1, false, "podo")
	var textures: Dictionary = resources.get("_resource_cache")
	var builder := ActorContext.new()
	var source := {"current_stage": 1, "stage1_boss_variant": "podo", "event_encounter_id": "sanjeok", "textures": textures}
	if OS.get_environment("SANJEOK_MAP_REVERSE") == "1": source["event_encounter_id"] = ""
	var actor := builder.build(source, {})
	_expect(bool(actor.get("sanjeok_map_active", false)), "production actor selects dedicated map")
	_expect(not textures.has("sanjeok_map_floor_texture"), "generated floor is no longer loaded")
	_expect(actor.get("stage1_center_background_texture") == textures.get("stage1_center_background_texture"), "direct floor leaves the ordinary Stage 1 texture intact for fallback")
	var registry := Registry.new()
	_expect(Art.selected(source, registry), "production pillar identity selects the same map")
	for key: String in Art.PATHS:
		_expect(textures.get(key) is Texture2D, "prewarmed map layer " + key)
		_expect(FileAccess.file_exists(Art.PATHS[key] + ".import"), "exportable imported map layer " + key)
		var incomplete := textures.duplicate()
		incomplete.erase(key)
		var incomplete_source := source.duplicate()
		incomplete_source["textures"] = incomplete
		_expect(not bool(builder.build(incomplete_source, {}).get("sanjeok_map_active", false)), "partial map set falls back atomically")
		_expect(not Art.selected(incomplete_source, registry), "partial pillar set falls back atomically")
	for id in ["", "unknown"]:
		source["event_encounter_id"] = id
		registry.flow.id = id
		var regular := builder.build(source, {})
		_expect(not bool(regular.get("sanjeok_map_active", false)), "ordinary/unknown encounter retains Stage 1")
		_expect(regular.get("stage1_center_background_texture") == textures["stage1_center_background_texture"], "original floor retained")
		_expect(not Art.selected(source, registry), "ordinary pillar retained")
	var border := (textures["sanjeok_map_border_texture"] as Texture2D).get_image()
	var open := Art.FRAME_WINDOW
	if OS.get_environment("SANJEOK_FRAME_GAP_REVERSE") == "1": open = Rect2(150, 150, 954, 954)
	var contact := true
	for y in range(int(open.position.y), int(open.end.y), 5):
		if border.get_pixel(int(open.position.x) - 1, y).a < 0.95 or border.get_pixel(int(open.end.x), y).a < 0.95: contact = false
	for x in range(int(open.position.x), int(open.end.x), 5):
		if border.get_pixel(x, int(open.position.y) - 1).a < 0.95 or border.get_pixel(x, int(open.end.y)).a < 0.95: contact = false
	_expect(contact, "opaque timber touches all four opening edges without transparent gutters")
	var view_layout := ViewLayout.new()
	for size in [Vector2(760, 750), Vector2(1440, 900), Vector2(2020, 1246), Vector2(2560, 1080)]:
		var layout := view_layout.build_game_layout(size, 760, 750)
		var game := Rect2(layout["game_offset"], layout["game_size"])
		for source_region: Rect2 in Art.FRAME_REGIONS:
			_expect(not source_region.intersects(Art.FRAME_WINDOW), "source corners cannot paint inside the aperture")
			_expect(not Art.frame_region_rect(game, source_region).intersects(game.grow(-0.01)), "frame is outside the complete 760x750 playfield at " + str(size))
	resources.call("_clear_boss_textures")
	for key: String in Art.PATHS:
		_expect(not textures.has(key), "stage exit clears encounter map alias")
	if failures.is_empty():
		print("tower_sanjeok_map_smoke: ok assertions=%d bitmap_layers=2 floor=direct_draw regular_reverse=2 missing_layers=2 cleanup=2 frame_contact=4 outside_only=4" % assertions)
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)


func _expect(ok: bool, message: String) -> void:
	assertions += 1
	if not ok: failures.append(message)
