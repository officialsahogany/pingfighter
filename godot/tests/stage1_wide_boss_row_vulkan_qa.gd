extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

func _capture(label: String) -> Image:
	if label == "serve":
		var perks: Object = _module("runtime_perk_state")
		perks.set("runtime_skill_levels", {"sensor": 5, "dashgear": 5})
		perks.notify_runtime_perk_activated("sensor", "auto_dash_started")
		var drawer: Object = _module("battle_scene_drawer")
		_expect(drawer.get("hud_strip_renderer") == null, "product renderer stays absent with owned perks")
		_expect(drawer.get("_perk_hud_activation_fx_host") == null, "product activation host stays absent after boot")
		print("PW6_A_VULKAN owned_perks=2 strip_renderer=0 activation_host=0 boss_y=", _main.get("boss_pos").y)
	return await super._capture(label)
