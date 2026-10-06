extends RefCounted

# The encounter keeps stage=1/variant=podo for gameplay. Only its cached
# actor textures change; ordinary Pododaejang never consumes this skin.
# 2026-10-06 boss standard: the club bandit is the scowling bearded painted
# chibi, drawn pose by pose by TowerSanjeokHighframeRenderer from these
# high-frame sheets (docs/sprites/tower_sanjeok.md). The Stage 1 boss renderer
# hands him to that renderer while boss_sprite_identity is "sanjeok".
const ROOT := "res://assets/sprites/tower/combat/sanjeok/"
# Prewarm and asset-status order.
const POSE_KEYS := [
	"idle", "walk", "hit", "club_ready", "club_charge", "club_swing", "bomb_throw",
	"dash_left", "dash_right", "turn", "stun", "victory", "victory_loop", "defeat",
	"defeat_slump", "defeat_loop",
]
const PATHS := {
	"idle": ROOT + "sanjeok_idle_chibi_hf_v1_5x7.png",
	"walk": ROOT + "sanjeok_walk_chibi_hf_v1_4x6.png",
	"hit": ROOT + "sanjeok_hit_chibi_hf_v1_4x5.png",
	"club_ready": ROOT + "sanjeok_club_ready_chibi_hf_v1_3x4.png",
	"club_charge": ROOT + "sanjeok_club_charge_chibi_hf_v1_5x8.png",
	"club_swing": ROOT + "sanjeok_club_swing_chibi_hf_v1_4x5.png",
	"bomb_throw": ROOT + "sanjeok_bomb_throw_chibi_hf_v1_4x6.png",
	"dash_left": ROOT + "sanjeok_dash_left_chibi_hf_v1_4x5.png",
	"dash_right": ROOT + "sanjeok_dash_right_chibi_hf_v1_5x7.png",
	"turn": ROOT + "sanjeok_turn_chibi_hf_v1_3x5.png",
	"stun": ROOT + "sanjeok_stun_chibi_hf_v1_5x8.png",
	"victory": ROOT + "sanjeok_victory_chibi_hf_v1_5x7.png",
	"victory_loop": ROOT + "sanjeok_victory_loop_chibi_hf_v1_5x9.png",
	"defeat": ROOT + "sanjeok_defeat_chibi_hf_v1_5x8.png",
	"defeat_slump": ROOT + "sanjeok_defeat_slump_chibi_hf_v1_4x6.png",
	"defeat_loop": ROOT + "sanjeok_defeat_loop_chibi_hf_v1_6x6.png",
}
# The victory replay keeps his walk on its declared grid (victory_highlight_actor_resolver);
# no other shared boss_* slot carries a high-frame sheet, so no generic reader can cut one on
# the Pododaejang 3x3 / 4x4 contract.
const ALIASES := {
	"boss_sprite_sheet": "sanjeok_walk_sheet",
	"boss_walk_left_sheet": "sanjeok_walk_sheet",
	"boss_walk_right_sheet": "sanjeok_walk_sheet",
}
# The body rect the shared overlays, the club gauge and the replay scale from; the high-frame
# cells hang from the feet line 0.348 x this height below its centre.
const DRAW_SIZE := Vector2(152.0, 152.0)
const CHARGE_TEXTURES := {
	# 착지 정정(2026-09-17): *_alpha.png 는 .gitignore 중간 산출물이라 추적본 v2(512²)를 쓴다. 렌더러는 고정 rect 라 크기 무관.
	"sanjeok_charge_glow": "res://assets/sprites/effects/daeseong_yeongdan/daeseong_glow_backplate_imagegen_v2.png",
	"sanjeok_charge_mote": "res://assets/sprites/hud/angel_dice_mote_imagegen_v1.png",
}


# Every high-frame sheet loads at stage entry, the result reactions too: the renderer plays them
# in battle (include_results only decided the old result-only sheets). Imported BPTC first: the
# loader cache is shared by path and the renderer only looks it up, so a raw PNG decode would
# leave uncompressed sheets (about 4x the VRAM).
static func texture_specs(_include_results: bool) -> Array:
	var specs: Array = []
	for state: String in POSE_KEYS:
		specs.append(texture_spec(state))
	for key: String in CHARGE_TEXTURES:
		specs.append({"keys": [key], "path": CHARGE_TEXTURES[key], "optional": false})
	return specs


# battle_resources leaves this art out of the Pododaejang specs when the entry owner knows the
# active event encounter and it is not the Sanjeok one (ordinary floor-1 Pododaejang battles).
static func excludes_sanjeok(marker: Dictionary) -> bool:
	return bool(marker.get("event_encounter_known", false)) and str(marker.get("event_encounter_id", "")) != "sanjeok"


static func texture_spec(state: String) -> Dictionary:
	return {"keys": ["sanjeok_%s_sheet" % state], "path": PATHS[state], "optional": false, "prefer_imported": true}


static func apply(context: Dictionary, textures: Dictionary, encounter_id: String, shrink_scale: float = 1.0) -> void:
	if encounter_id != "sanjeok" or int(context.get("current_stage", 0)) != 1 or str(context.get("stage1_boss_variant", "")) != "podo":
		return
	# No I/O or source-image work here. Stage entry/result prewarm owns loading.
	if not textures.get("sanjeok_idle_sheet") is Texture2D:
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
