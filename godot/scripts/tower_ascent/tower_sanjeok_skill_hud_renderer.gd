extends "res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd"

# Reuse card layout/chrome only. Sanjeok owns its entries, artwork and tooltip;
# this renderer never reads or advances any Pododaejang skill state.
const SanjeokState := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const CARD_TEXTURE_PATHS := {
	SanjeokState.SKILL_ID: "res://assets/sprites/hud/sanjeok_club_strike_skillcard_imagegen_v1.png",
	SanjeokState.BombState.SKILL_ID: "res://assets/sprites/hud/sanjeok_powder_bomb_skillcard_imagegen_v1.png",
}
var _club_card: Texture2D
var _bomb_card: Texture2D


func prewarm_assets_step() -> bool:
	if not Tray.prewarm_step():
		return false
	if _club_card == null:
		_club_card = ProjectResourceLoader.load_imported_texture(CARD_TEXTURE_PATHS[SanjeokState.SKILL_ID])
		return false
	if _bomb_card == null:
		_bomb_card = ProjectResourceLoader.load_imported_texture(CARD_TEXTURE_PATHS[SanjeokState.BombState.SKILL_ID])
		if _bomb_card == null: return false
	return true


func build_card_layout(context: Dictionary) -> Dictionary:
	var card_context := context.duplicate()
	card_context["stage1_pododaejang_boss_skill_hud_active"] = bool(context.get("sanjeok_boss_skill_hud_active", false))
	card_context["stage1_pododaejang_boss_skill_hud_skills"] = context.get("sanjeok_boss_skill_hud_skills", [])
	return super.build_card_layout(card_context)


func _get_skillcard_texture(skill_id: String) -> Texture2D:
	if skill_id == SanjeokState.BombState.SKILL_ID: return _bomb_card
	return _club_card if skill_id == SanjeokState.SKILL_ID else null


func _get_tooltip_info(skill: Dictionary) -> Dictionary:
	if str(skill.get("id", "")) == SanjeokState.BombState.SKILL_ID:
		return {"name": SanjeokState.BombState.SKILL_NAME, "trigger": "쿨타임이 끝나면 자동 투척", "cooldown_seconds": 20.0,
			"description": "플레이어가 있던 위치로 화약탄을 포물선으로 던집니다. 투척 3초 뒤 폭화탄 기본 범위의 70%로 폭발하며, 범위 안의 플레이어를 밀쳐내고 1.2초 동안 기절시킵니다."}
	if str(skill.get("id", "")) == SanjeokState.SKILL_ID:
		return {"name": "방망이강타", "trigger": "보스 타격 시 발동", "cooldown_seconds": 30.0,
			"description": "공이 오기 전에 방망이를 들어 준비합니다. 타격 시 공과 산적이 0.7~2초(매번 무작위) 동안 멈춰 기를 모으며, 남은 시간은 산적 발밑 게이지로 보입니다. 게이지가 차면 방망이를 휘둘러 공을 수직으로 내려칩니다. 일반 타격보다 공속이 50% 증가하며, 플레이어가 방어하면 강타 전 속도로 돌아옵니다."}
	return super._get_tooltip_info(skill)
