extends RefCounted

# MF-ART may land later. This complete-set, cache-only skin keeps the existing
# Stage 2 sheets until every role is ready. No generated candidate is promoted.
const ROOT := "res://assets/sprites/tower/combat/monkey/"
# Body scale against the Stage 2 renderer's draw sizes (150..166px cells).
# 0.72 puts the monkey's ink height near 100px, between the player sprite and
# the Sanjeok club-striker (user: the full-size sheet read too large, 2026-09-14).
const BODY_DRAW_SCALE := 0.72
const PATHS := {
	"walk_left": ROOT + "monkey_boss_walk_left_16f_imagegen_v1.png",
	"walk_right": ROOT + "monkey_boss_walk_right_16f_imagegen_v1.png",
	"idle": ROOT + "monkey_boss_idle_8f_imagegen_v1.png",
	"attack": ROOT + "monkey_boss_attack_16f_imagegen_v1.png",
	"cast": ROOT + "monkey_boss_cast_16f_imagegen_v1.png",
	"victory": ROOT + "monkey_boss_victory_64f_imagegen_v1.png",
	"defeat": ROOT + "monkey_boss_defeat_64f_imagegen_v1.png",
}
# Declared per role from the current Stage 2 renderer, never from image size.
# The Stage 2 walk drawer reads a separate sheet per facing (MF-ART rev1 c0c801e37).
const GRIDS := {
	"walk_left": Vector3i(4, 4, 16), "walk_right": Vector3i(4, 4, 16), "idle": Vector3i(4, 2, 8),
	"attack": Vector3i(4, 4, 16), "cast": Vector3i(4, 4, 16),
	"victory": Vector3i(8, 8, 64), "defeat": Vector3i(8, 8, 64),
}
const ALIASES := {
	"boss_sprite_sheet": "monkey_walk_right_sheet",
	"boss_walk_left_sheet": "monkey_walk_left_sheet",
	"boss_walk_right_sheet": "monkey_walk_right_sheet",
	"boss_idle_sheet": "monkey_idle_sheet",
	"boss_attack_sheet": "monkey_attack_sheet",
	"boss_hit_sprite_sheet": "monkey_attack_sheet",
	"boss_quake_stomp_sheet": "monkey_cast_sheet",
	"boss_victory_sheet": "monkey_victory_sheet",
	"boss_defeat_sheet": "monkey_defeat_sheet",
}


static func texture_specs(include_results: bool) -> Array:
	var specs: Array = []
	for role: String in PATHS:
		if not include_results and role in ["victory", "defeat"]:
			continue
		# Missing optional art must not enqueue a failed threaded load/warning.
		if ResourceLoader.exists(PATHS[role]):
			specs.append({"keys": ["monkey_%s_sheet" % role], "path": PATHS[role], "optional": true})
	return specs


static func apply(context: Dictionary, textures: Dictionary, id: String) -> void:
	if id != "monkey_forest" or int(context.get("current_stage", 0)) != 2:
		return
	for role: String in ["walk_left", "walk_right", "idle", "attack", "cast"]:
		if not textures.get("monkey_%s_sheet" % role) is Texture2D:
			return
	for role: String in ["victory", "defeat"]:
		if bool(context.get("boss_%s_active" % role, false)) and not textures.get("monkey_%s_sheet" % role) is Texture2D:
			return
	for key: String in ALIASES:
		var texture: Variant = textures.get(ALIASES[key])
		if texture is Texture2D:
			context[key] = texture
	context["boss_sprite_identity"] = "monkey"
	# The Stage 2 renderer sizes every role for the 512px alligator-general
	# cells; the monkey is a small boss and reads too large at that contract.
	context["boss_sprite_draw_scale"] = BODY_DRAW_SCALE * clampf(float(context.get("boss_paddle_shrink_scale", 1.0)), 0.2, 1.0)
