extends RefCounted


var rocks: Array = []
var next_id := 1


func reset() -> void:
	rocks.clear()
	next_id = 1


func append_rock(rock: Dictionary) -> void:
	rocks.append(rock)


func append_rocks(entries: Array) -> void:
	rocks.append_array(entries)


func replace_at(index: int, rock: Dictionary) -> bool:
	if index < 0 or index >= rocks.size():
		return false
	rocks[index] = rock
	return true


func remove_at(index: int) -> Dictionary:
	if index < 0 or index >= rocks.size():
		return {}
	var rock: Dictionary = rocks[index]
	rocks.remove_at(index)
	return rock


func claim_next_id() -> int:
	var claimed_id := next_id
	next_id += 1
	return claimed_id


func get_snapshot() -> Array:
	return rocks.duplicate(true)


func update_visual_timers_at(index: int, delta: float) -> bool:
	if index < 0 or index >= rocks.size():
		return false
	var rock: Dictionary = rocks[index]
	update_visual_timers(rock, delta)
	rocks[index] = rock
	return true


func mark_water_target_by_id(rock_id: int, flash_value: float = 1.0) -> bool:
	return mark_water_target(rocks, rock_id, flash_value)


func clear_water_target_flash_at(index: int) -> bool:
	if index < 0 or index >= rocks.size():
		return false
	var rock: Dictionary = rocks[index]
	clear_water_target_flash(rock)
	rocks[index] = rock
	return true


static func update_visual_timers(rock: Dictionary, delta: float) -> void:
	rock["flash"] = max(0.0, float(rock.get("flash", 0.0)) - delta)
	rock["water_target_flash"] = max(0.0, float(rock.get("water_target_flash", 0.0)) - delta)
	rock["phase"] = float(rock.get("phase", 0.0)) + delta * 4.0


static func mark_water_target(rocks: Array, rock_id: int, flash_value: float = 1.0) -> bool:
	for index in range(rocks.size()):
		var rock: Dictionary = rocks[index]
		if int(rock.get("id", -1)) != rock_id:
			continue
		rock["water_target_flash"] = flash_value
		rocks[index] = rock
		return true
	return false


static func clear_water_target_flash(rock: Dictionary) -> void:
	rock["water_target_flash"] = 0.0
