extends RefCounted

const BYPRODUCT_ID := "dual_catalyst"
const MUHON_COST_REDUCTION_PER_OWNED := 1


static func get_reduction(owned_byproduct_ids: Array) -> int:
	return MUHON_COST_REDUCTION_PER_OWNED if owned_byproduct_ids.has(BYPRODUCT_ID) else 0


static func apply(base_cost: int, owned_byproduct_ids: Array) -> int:
	return maxi(0, base_cost - get_reduction(owned_byproduct_ids))
