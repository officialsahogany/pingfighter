extends SceneTree

const Art := preload("res://scripts/tower_ascent/tower_sanjeok_combat_art.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const ActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const Renderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var resources := Resources.new()
	resources.call("_load_stage_boss_textures", 1, true, "podo")
	var textures: Dictionary = resources.get("_resource_cache")
	var builder := ActorContext.new()
	var renderer := Renderer.new()
	var source := {"current_stage": 1, "stage1_boss_variant": "podo", "event_encounter_id": "sanjeok", "textures": textures}
	if OS.get_environment("SANJEOK_ART_REVERSE") == "1":
		source["event_encounter_id"] = ""
	var actor: Dictionary = builder.build(source, {})
	_expect(actor.get("boss_sprite_identity", "") == "sanjeok", "production actor context must select encounter art")
	for alias: String in Art.ALIASES:
		_expect(actor.get(alias) == textures.get(Art.ALIASES[alias]), "production alias: %s" % alias)
	for key: String in Art.CHARGE_TEXTURES:
		_expect(textures.get(key) is Texture2D and actor.get(key) == textures.get(key), "charge bitmap prewarm and actor projection: " + key)
	for state: String in Art.PATHS:
		var texture: Texture2D = textures.get("sanjeok_%s_sheet" % state)
		var expected := Vector2(1024, 1024) if state == "walk" else Vector2(768, 768)
		_expect(texture != null and texture.get_size() == expected, "asset dimensions: %s" % state)
		_expect(FileAccess.file_exists(Art.PATHS[state] + ".import"), "export import sibling: %s" % state)
	_expect(actor.get("boss_hit_sprite_sheet") != actor.get("boss_stun_sheet"), "attack must not alias stun")
	var flags := {"walk": "boss_is_walking", "attack": "boss_hit_active", "dash": "boss_dash_active", "stun": "active_item_boss_stun_active", "victory": "boss_victory_active", "defeat": "boss_defeat_active"}
	for state: String in Art.PATHS:
		var probe: Dictionary = actor.duplicate()
		for flag: String in flags.values():
			probe[flag] = false
		if flags.has(state): probe[flags[state]] = true
		var selected: Dictionary = renderer.call("_select_sheet", probe)
		_expect(selected.get("texture") == textures.get("sanjeok_%s_sheet" % state), "production renderer state: %s" % state)
		_expect(int(selected.get("frame_count", 0)) == (16 if state == "walk" else 8), "grid count: %s" % state)
	for id in ["", "unknown"]:
		source["event_encounter_id"] = id
		var normal: Dictionary = builder.build(source, {})
		_expect(normal.get("boss_sprite_sheet") == textures.get("boss_sprite_sheet"), "ordinary/unknown encounter preserves Pododaejang")
		_expect(normal.get("boss_sprite_identity", "") == "", "ordinary encounter has no skin")
	source["event_encounter_id"] = "sanjeok"
	source["boss_paddle_shrink_scale"] = 0.5
	_expect(builder.build(source, {}).get("boss_sprite_draw_size") == Art.DRAW_SIZE * 0.5, "visual shrink remains composed")
	var result_specs: Array = resources.call("_get_result_texture_specs", "viper", 1, {"stage1_boss_variant": "podo"})
	for state in ["victory", "defeat"]:
		var found := false
		for spec: Dictionary in result_specs:
			if spec.get("path") == Art.PATHS[state]: found = true
		_expect(found, "result prewarm: %s" % state)
	resources.call("_clear_boss_textures")
	for key: String in Art.CHARGE_TEXTURES:
		_expect(not textures.has(key), "stage exit clears charge bitmap alias: " + key)
	if failures.is_empty():
		print("tower_sanjeok_combat_art_smoke: ok states=7 aliases=10 regular_reverse=2 shrink=1 result_prewarm=2")
		quit(0)
	else:
		for failure in failures: push_error(failure)
		quit(1)


func _expect(ok: bool, message: String) -> void:
	if not ok: failures.append(message)
