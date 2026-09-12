extends "res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd"

# Reuse card layout/chrome only. Sanjeok owns its entries, artwork and tooltip;
# this renderer never reads or advances any Pododaejang skill state.
const SanjeokArt := preload("res://scripts/tower_ascent/tower_sanjeok_combat_art.gd")
const SanjeokState := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
var _club_card: AtlasTexture


func prewarm_assets_step() -> bool:
	if not Tray.prewarm_step():
		return false
	if _club_card == null:
		var sheet := ProjectResourceLoader.load_texture(SanjeokArt.PATHS["attack"])
		if sheet == null: return false
		_club_card = AtlasTexture.new()
		_club_card.atlas = sheet
		_club_card.region = Rect2(256, 256, 256, 256)
	return true


func build_card_layout(context: Dictionary) -> Dictionary:
	var card_context := context.duplicate()
	card_context["stage1_pododaejang_boss_skill_hud_active"] = bool(context.get("sanjeok_boss_skill_hud_active", false))
	card_context["stage1_pododaejang_boss_skill_hud_skills"] = context.get("sanjeok_boss_skill_hud_skills", [])
	return super.build_card_layout(card_context)


func _get_skillcard_texture(skill_id: String) -> Texture2D:
	return _club_card if skill_id == SanjeokState.SKILL_ID else null


func _get_tooltip_info(skill: Dictionary) -> Dictionary:
	if str(skill.get("id", "")) == SanjeokState.SKILL_ID:
		return {"name": "방망이강타", "trigger": "보스 타격 시 발동", "cooldown_seconds": 30.0,
			"description": "공이 오기 전에 방망이를 들어 준비합니다. 타격한 공을 수직으로 내려치며 공속이 50% 증가합니다. 플레이어가 방어하면 강타 전 속도로 돌아옵니다."}
	return super._get_tooltip_info(skill)
