extends RefCounted

const State := preload("res://scripts/items/pandora_legacy_selection_state.gd")
const Renderer := preload("res://scripts/items/mythic_item_pandora_selection_renderer.gd")
const Pandora := preload("res://scripts/items/mythic_item_pandora_legacy_runtime.gd")
const CHOICES := [
	{"name": "wall", "pandora_source": "active", "icon_path": "res://assets/sprites/items/wall_icon_hq_v1.png"},
	{"name": "test_passive", "korean_name": "폭화탄", "pandora_source": "passive", "icon_path": "res://assets/sprites/items/pokhwatan_icon_imagegen_v1.png"},
	{"name": "test_mythic", "korean_name": "도깨비보따리", "pandora_source": "mythic", "icon_path": "res://assets/sprites/items/pandora_box_icon_hq_v1.png"},
]

class Grant:
	var calls := 0
	var selected := ""
	func grant_selected_item(item: Dictionary, _runtime: Object, _owner: Object, _registry: Object, _catalog: Object) -> bool:
		calls += 1
		selected = str(item.name)
		return true

class Audio:
	var calls := 0
	func play_pickup_audio(_runtime: Object, _registry: Object) -> void:
		calls += 1

class Runtime:
	var pandora_legacy_selection_state := State.new()
	var pandora_legacy_selection_renderer := Renderer.new()
	var pandora_legacy_icon_texture_cache: Dictionary = {}
	var pandora_legacy_grant_router := Grant.new()
	var audio_router := Audio.new()
	var catalog: Object
	var equipped := false
	var owned := false
	var converted_level := 0
	func is_equipped(item: String) -> bool:
		return equipped and item == "pandora_legacy"
	func get_converted_perk_effect_level(perk_id: String) -> int:
		return converted_level if perk_id == "pandora_legacy" else 0
	func _sync_owner(_owner: Object, _registry: Object) -> void:
		pass

class Surface extends Node2D:
	var runtime: Object
	var pandora: Object
	var view := Vector2(760, 750)
	var background: Texture2D
	func _draw() -> void:
		if background != null:
			draw_texture_rect(background, Rect2(Vector2.ZERO, view), false)
		pandora.draw_selection(runtime, self, view)
	func request_battle_redraw() -> void:
		queue_redraw()

var runtime := Runtime.new()
var pandora: Object = Pandora.new()

func start(owner: Object = null) -> bool:
	return pandora.start_selection(runtime, CHOICES, owner)

func key(code: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	return event
