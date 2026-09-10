extends "res://scripts/ui/main_menu_scene.gd"

var fresh_entries := 0


func _start_character_select_entry_transition() -> void:
	fresh_entries += 1
