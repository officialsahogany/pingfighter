extends SceneTree

const Art := preload("res://scripts/tower_ascent/tower_sanjeok_map_art.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const ActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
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
	_expect(actor.get("stage1_center_background_texture") == textures.get("sanjeok_map_floor_texture"), "production floor texture override")
	_expect((textures["sanjeok_map_floor_texture"] as Texture2D).get_size() == Vector2(760, 750), "complete 760x750 floor")
	var registry := Registry.new()
	_expect(Art.selected(source, registry), "production pillar identity selects the same map")
	for key: String in Art.PATHS:
		_expect(textures.get(key) is Texture2D, "prewarmed map layer " + key)
		_expect(FileAccess.file_exists(Art.PATHS[key] + ".import"), "exportable imported map layer " + key)
		var incomplete := textures.duplicate()
		incomplete.erase(key)
		var incomplete_source := source.duplicate()
		incomplete_source["textures"] = incomplete
		_expect(not bool(builder.build(incomplete_source, {}).get("sanjeok_map_active", false)), "partial floor set falls back atomically")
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
	var transparent := true
	for y in range(int(open.position.y), int(open.end.y), 15):
		for x in range(int(open.position.x), int(open.end.x), 15):
			if border.get_pixel(x, y).a > 0.01: transparent = false
	_expect(transparent, "measured border opening leaves gameplay unobscured")
	resources.call("_clear_boss_textures")
	for key: String in Art.PATHS:
		_expect(not textures.has(key), "stage exit clears encounter map alias")
	if failures.is_empty():
		print("tower_sanjeok_map_smoke: ok assertions=%d layers=3 floor=760x750 regular_reverse=2 missing_layers=3 cleanup=3" % assertions)
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)


func _expect(ok: bool, message: String) -> void:
	assertions += 1
	if not ok: failures.append(message)
