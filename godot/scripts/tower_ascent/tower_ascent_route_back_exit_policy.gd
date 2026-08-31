extends RefCounted

const DEFAULT_GAMEPLAY_SEED := 140913


static func select_from_gameplay_state(
	gameplay_rng_state: Dictionary,
	target_ids: Array[String]
) -> Dictionary:
	var candidates: Array[String] = []
	for target_id in target_ids:
		if not target_id.is_empty() and not candidates.has(target_id):
			candidates.append(target_id)
	if candidates.is_empty():
		return {
			"accepted": false,
			"reason": "missing_route_target",
			"gameplay_rng_state": gameplay_rng_state.duplicate(true),
			"rng_consumed": 0,
		}
	if candidates.size() == 1:
		return {
			"accepted": true,
			"reason": "single_route_target",
			"target_id": candidates[0],
			"gameplay_rng_state": gameplay_rng_state.duplicate(true),
			"rng_consumed": 0,
		}

	var seed_value := int(gameplay_rng_state.get("seed", DEFAULT_GAMEPLAY_SEED))
	if seed_value == 0:
		seed_value = DEFAULT_GAMEPLAY_SEED
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var state_value := int(gameplay_rng_state.get("state", seed_value))
	if state_value != 0:
		rng.state = state_value
	var selected_index := rng.randi_range(0, candidates.size() - 1)
	return {
		"accepted": true,
		"reason": "authoritative_random_route_target",
		"target_id": candidates[selected_index],
		"selected_index": selected_index,
		"gameplay_rng_state": {
			"seed": int(rng.seed),
			"state": int(rng.state),
		},
		"rng_consumed": 1,
	}
