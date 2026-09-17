extends RefCounted

const Layout := preload("res://scripts/core/battle_view_layout.gd")


static func run(qa: SceneTree, main: Node2D, registry: Object) -> void:
	qa.call("_encounter_freeze", main)
	var state: Object = registry.get_cached_instance("tower_sanjeok_combat_state")
	var hud: Object = registry.get_instance("tower_sanjeok_skill_hud_renderer")
	var saved_club: Texture2D = hud.get("_club_card")
	var saved_bomb: Texture2D = hud.get("_bomb_card")
	if not saved_club is CompressedTexture2D or not saved_bomb is CompressedTexture2D:
		qa.call("_fail", "Sanjeok dedicated imported card art was not prewarmed")
		return
	var saved_club_cooldown: float = state.cooldown_remaining_frames
	var saved_bomb_cooldown: float = state.bomb_state.cooldown_remaining_frames
	state.cooldown_remaining_frames = 0.0
	state.bomb_state.cooldown_remaining_frames = 0.0
	for size in [Vector2i(1440, 900), Vector2i(2020, 1246)]:
		qa.root.size = size
		DisplayServer.window_set_size(size)
		hud.reset()
		var context := Layout.new().build_game_layout(Vector2(size), 760, 750)
		context.merge(state.get_hud_context(), true)
		var layout: Dictionary = hud.build_card_layout(context)
		var rects: Array = layout.get("rects", [])
		if rects.size() != 2:
			qa.call("_fail", "dedicated card layout missing")
			continue
		var suffix := "%dx%d" % [size.x, size.y]
		var with_art: Image = await qa.call("_encounter_capture", main, "sanjeok_skillcards_" + suffix + ".png", size)
		# Isolate one texture at a time in the real pillar. Rail placement can
		# interpolate after a resolution change, so do not guess the card's Y.
		var pillar_region := Rect2(Vector2.ZERO, Vector2(context["game_offset"].x, size.y * 0.65))
		var changed: Array[int] = []
		for cache_key in ["_club_card", "_bomb_card"]:
			var saved: Texture2D = hud.get(cache_key)
			hud.set(cache_key, null)
			var without_art: Image = await qa.call("_encounter_capture", main, "sanjeok_skillcards_reverse" + cache_key + "_" + suffix + ".png", size)
			hud.set(cache_key, saved)
			var restored: Image = await qa.call("_encounter_capture", main, "sanjeok_skillcards_restored_" + suffix + ".png", size)
			var pixels := int(qa.call("_count_changed_pixels", with_art, without_art, pillar_region, 0.08))
			var restored_pixels := int(qa.call("_count_changed_pixels", restored, without_art, pillar_region, 0.08))
			changed.append(pixels)
			if mini(pixels, restored_pixels) < int(Rect2(rects[0]).get_area() * 0.20): qa.call("_fail", "dedicated card pixels absent: %s %s" % [suffix, changed])
			with_art = restored
		print("sanjeok_skillcard_visual: size=%s cards=2 dedicated_art=1 missing_cache_reverse=1 changed=%s rects=%s" % [suffix, changed, rects])
	state.cooldown_remaining_frames = saved_club_cooldown
	state.bomb_state.cooldown_remaining_frames = saved_bomb_cooldown
	hud.reset()
