extends "res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd"

const LoadingCursor := preload("res://scripts/resources/loading_prewarm_cursor.gd")
var _loading_cursor := LoadingCursor.new()

# Shared tray presentation only; the encounter supplies its own two skills.
const CARD_PATHS := {
	"monkey_banana_slice": "res://assets/sprites/lingpet/monkeyring_banana_slice_skillcard_imagegen_v1.png",
	"monkey_wild_roar": "res://assets/sprites/lingpet/monkeyring_wild_roar_skillcard_imagegen_v1.png",
}
var _monkey_cards: Dictionary = {}
var _prewarm_detail := "begin"
var _tray_prewarmed := false


func prewarm_assets_step() -> bool:
	if not _tray_prewarmed:
		_prewarm_detail = "tray"
		_tray_prewarmed = Tray.prewarm_step()
		return false
	for id: String in CARD_PATHS:
		if not _monkey_cards.has(id):
			var done := _loading_cursor.texture_step(CARD_PATHS[id])
			_prewarm_detail = "card." + _loading_cursor.detail
			if not done:
				return false
			_monkey_cards[id] = _loading_cursor.texture(CARD_PATHS[id])
			return false
	return true


func build_card_layout(context: Dictionary) -> Dictionary:
	var card_context := context.duplicate()
	card_context["stage1_pododaejang_boss_skill_hud_active"] = bool(context.get("monkey_boss_skill_hud_active", false))
	card_context["stage1_pododaejang_boss_skill_hud_skills"] = context.get("monkey_boss_skill_hud_skills", [])
	return super.build_card_layout(card_context)


func get_prewarm_debug_label() -> String:
	return _prewarm_detail


func draw(canvas: CanvasItem, context: Dictionary) -> void:
	if int(context.get("current_stage", 0)) != 2:
		return
	var card_context := context.duplicate()
	card_context["current_stage"] = 1
	super.draw(canvas, card_context)


func _get_skillcard_texture(skill_id: String) -> Texture2D:
	return _monkey_cards.get(skill_id) as Texture2D


func _get_tooltip_info(skill: Dictionary) -> Dictionary:
	match str(skill.get("id", "")):
		"monkey_banana_slice":
			return {"name": "파초미끄럼", "trigger": "시간 경과 시 발동", "cooldown_seconds": 18.0,
				"description": "바나나 1개를 던집니다. 밟으면 0.45초 동안 미끄러지며, 바나나는 착지 후 5초 동안 남습니다."}
		"monkey_wild_roar":
			return {"name": "산왕호령", "trigger": "공이 반경 180 안으로 접근하면 발동", "cooldown_seconds": 27.0,
				"description": "공을 되돌리며 공속이 2.6배가 됩니다. 플레이어가 방어하면 포효 전 속도로 돌아옵니다."}
	return super._get_tooltip_info(skill)
