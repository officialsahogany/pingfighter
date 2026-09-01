extends SceneTree

const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")


func _init() -> void:
	var runtime := MythicItemRuntime.new()
	_expect(
		not runtime.has_method("on_new_perk_choice_batch")
		and not runtime.has_method("should_check_extra_pick")
		and not runtime.has_method("try_after_perk_choice")
		and not runtime.has_method("get_megingjord_extra_pick_chance"),
		"retired Megingjord extra-choice APIs must stay absent"
	)
	print("mythic_item_perk_choice_runtime_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
