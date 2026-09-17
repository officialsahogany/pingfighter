extends RefCounted

# The encounter keeps stage=1/variant=podo for gameplay. Only its cached
# actor textures change; ordinary Pododaejang never consumes this skin.
const ROOT := "res://assets/sprites/tower/combat/sanjeok/"
const PATHS := {
	"walk": ROOT + "sanjeok_boss_walk_16f_autosprite_v1.png",
	"idle": ROOT + "sanjeok_boss_idle_8f_autosprite_v1.png",
	"attack": ROOT + "sanjeok_boss_attack_8f_autosprite_v1.png",
	"dash": ROOT + "sanjeok_boss_dash_8f_autosprite_v1.png",
	"stun": ROOT + "sanjeok_boss_stun_8f_autosprite_v1.png",
	"victory": ROOT + "sanjeok_boss_victory_8f_autosprite_v1.png",
	"defeat": ROOT + "sanjeok_boss_defeat_8f_autosprite_v1.png",
}
const ALIASES := {
	"boss_sprite_sheet": "sanjeok_walk_sheet",
	"boss_walk_left_sheet": "sanjeok_walk_sheet",
	"boss_walk_right_sheet": "sanjeok_walk_sheet",
	"boss_idle_sheet": "sanjeok_idle_sheet",
	"boss_attack_sheet": "sanjeok_attack_sheet",
	"boss_hit_sprite_sheet": "sanjeok_attack_sheet",
	"boss_dash_sheet": "sanjeok_dash_sheet",
	"boss_stun_sheet": "sanjeok_stun_sheet",
	"boss_victory_sheet": "sanjeok_victory_sheet",
	"boss_defeat_sheet": "sanjeok_defeat_sheet",
}
const DRAW_SIZE := Vector2(152.0, 152.0)
const CHARGE_TEXTURES := {
	# 착지 정정(2026-09-17): *_alpha.png 는 .gitignore 중간 산출물이라 추적본 v2(512²)를 쓴다. 렌더러는 고정 rect 라 크기 무관.
	"sanjeok_charge_glow": "res://assets/sprites/effects/daeseong_yeongdan/daeseong_glow_backplate_imagegen_v2.png",
	"sanjeok_charge_mote": "res://assets/sprites/hud/angel_dice_mote_imagegen_v1.png",
}


static func texture_specs(include_results: bool) -> Array:
	var specs: Array = []
	for state: String in PATHS:
		if not include_results and state in ["victory", "defeat"]:
			continue
		specs.append(texture_spec(state))
	for key: String in CHARGE_TEXTURES:
		specs.append({"keys": [key], "path": CHARGE_TEXTURES[key], "optional": false})
	return specs


static func texture_spec(state: String) -> Dictionary:
	return {"keys": ["sanjeok_%s_sheet" % state], "path": PATHS[state], "optional": false}


static func apply(context: Dictionary, textures: Dictionary, encounter_id: String, shrink_scale: float = 1.0) -> void:
	if encounter_id != "sanjeok" or int(context.get("current_stage", 0)) != 1 or str(context.get("stage1_boss_variant", "")) != "podo":
		return
	# No I/O or source-image work here. Stage entry/result prewarm owns loading.
	if not textures.get("sanjeok_walk_sheet") is Texture2D:
		return
	for key: String in ALIASES:
		var texture: Variant = textures.get(ALIASES[key])
		if texture is Texture2D:
			context[key] = texture
	context["boss_sprite_identity"] = "sanjeok"
	for key: String in CHARGE_TEXTURES:
		context[key] = textures.get(key)
	var shrink := clampf(shrink_scale, 0.2, 1.0)
	context["boss_sprite_draw_size"] = DRAW_SIZE * shrink
	context["boss_visual_center_y_offset"] = 30.0
