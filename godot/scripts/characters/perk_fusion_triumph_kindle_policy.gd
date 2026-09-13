extends RefCounted

const BYPRODUCT_ID := "triumph_kindle"
const CHANCE_PERCENT := 50.0
const ROLL_BUCKET_COUNT := 1000000
const POLICY_VERSION := "triumph_kindle_v1"


# Pure opportunity calculation; the Tower transaction owns consumption/save.
# GRT-011: never advance the shared authoritative gameplay RNG.
static func resolve(owned: bool, map_seed: int, opportunity_id: String) -> Dictionary:
	var receipt := {
		"rolled": false, "succeeded": false, "roll_bucket": -1,
		"resolution_id": opportunity_id.strip_edges(), "byproduct_id": BYPRODUCT_ID,
		"chance_percent": CHANCE_PERCENT, "policy_version": POLICY_VERSION,
	}
	if not owned or opportunity_id.strip_edges().is_empty():
		return receipt
	var opportunity_rng := RandomNumberGenerator.new()
	opportunity_rng.seed = int(("%s|%d|%s" % [POLICY_VERSION, map_seed, receipt.resolution_id]).hash())
	var bucket := opportunity_rng.randi_range(0, ROLL_BUCKET_COUNT - 1)
	receipt.rolled = true
	receipt.roll_bucket = bucket
	receipt.succeeded = bucket < int(round(CHANCE_PERCENT * float(ROLL_BUCKET_COUNT) / 100.0))
	return receipt
