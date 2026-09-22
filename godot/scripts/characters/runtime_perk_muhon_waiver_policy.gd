extends RefCounted

# GRT-054: this is the one behavioral authority for Samjaegaemun's waiver rate.
# Player-facing copy and the converted-value inspection table derive from it.
const PERK_ID := "megingjord"
const WAIVER_CHANCE_PERCENT := 30.0
const ROLL_BUCKET_COUNT := 1000000
const POLICY_VERSION := "samjaegaemun_muhon_waiver_v1"

var _receipts_by_opportunity: Dictionary = {}
var _roll_count := 0


func resolve(
	owned: bool,
	map_seed: int,
	opportunity_id: String,
	base_cost: int
) -> Dictionary:
	var preview_receipt := preview(
		owned,
		map_seed,
		opportunity_id,
		opportunity_id,
		base_cost
	)
	return commit(map_seed, preview_receipt)


func preview(
	owned: bool,
	map_seed: int,
	opportunity_id: String,
	payment_id: String,
	base_cost: int
) -> Dictionary:
	var normalized_id := opportunity_id.strip_edges()
	var normalized_payment_id := payment_id.strip_edges()
	var normalized_cost := maxi(0, base_cost)
	if (
		not owned
		or normalized_id.is_empty()
		or normalized_payment_id.is_empty()
		or normalized_cost <= 0
	):
		return _build_receipt(
			normalized_id,
			normalized_payment_id,
			normalized_cost,
			normalized_cost,
			false,
			false,
			-1,
			0,
			false,
			false,
			""
		)
	var cache_key := "%d|%s" % [map_seed, normalized_id]
	var cached_value: Variant = _receipts_by_opportunity.get(cache_key, {})
	if cached_value is Dictionary and not (cached_value as Dictionary).is_empty():
		var cached_receipt := (cached_value as Dictionary).duplicate(true)
		var committed_payment_id := str(cached_receipt.get(
			"committed_payment_id",
			cached_receipt.get("payment_id", normalized_id)
		)).strip_edges()
		if committed_payment_id != normalized_payment_id:
			return _build_receipt(
				normalized_id,
				normalized_payment_id,
				normalized_cost,
				normalized_cost,
				true,
				false,
				int(cached_receipt.get("roll_bucket", -1)),
				0,
				true,
				false,
				committed_payment_id
			)
		cached_receipt["payment_id"] = normalized_payment_id
		cached_receipt["base_cost"] = normalized_cost
		cached_receipt["effective_cost"] = (
			0 if bool(cached_receipt.get("waived", false)) else normalized_cost
		)
		cached_receipt["opportunity_consumed"] = true
		cached_receipt["committed"] = true
		cached_receipt["committed_payment_id"] = committed_payment_id
		return cached_receipt
	# GRT-011: previewing is a deterministic calculation, not an authoritative
	# gameplay roll. The receipt is cached and counted only after its payment
	# transaction commits successfully.
	var opportunity_rng := RandomNumberGenerator.new()
	opportunity_rng.seed = int(
		("%s|%d|%s" % [POLICY_VERSION, map_seed, normalized_id]).hash()
	)
	var roll_bucket := opportunity_rng.randi_range(0, ROLL_BUCKET_COUNT - 1)
	var threshold_bucket := int(round(
		WAIVER_CHANCE_PERCENT * float(ROLL_BUCKET_COUNT) / 100.0
	))
	var waived := roll_bucket < threshold_bucket
	return _build_receipt(
		normalized_id,
		normalized_payment_id,
		normalized_cost,
		0 if waived else normalized_cost,
		true,
		waived,
		roll_bucket,
		0,
		false,
		false,
		""
	)


func commit(map_seed: int, preview_receipt: Dictionary) -> Dictionary:
	var receipt := preview_receipt.duplicate(true)
	if (
		not bool(receipt.get("eligible", false))
		or bool(receipt.get("opportunity_consumed", false))
		or bool(receipt.get("committed", false))
	):
		return receipt
	var opportunity_id := str(receipt.get("opportunity_id", "")).strip_edges()
	var payment_id := str(receipt.get("payment_id", "")).strip_edges()
	if opportunity_id.is_empty() or payment_id.is_empty():
		return receipt
	var cache_key := "%d|%s" % [map_seed, opportunity_id]
	var cached_value: Variant = _receipts_by_opportunity.get(cache_key, {})
	if cached_value is Dictionary and not (cached_value as Dictionary).is_empty():
		return preview(
			true,
			map_seed,
			opportunity_id,
			payment_id,
			int(receipt.get("base_cost", 0))
		)
	receipt["roll_count"] = 1
	receipt["opportunity_consumed"] = true
	receipt["committed"] = true
	receipt["committed_payment_id"] = payment_id
	_roll_count += 1
	_receipts_by_opportunity[cache_key] = receipt.duplicate(true)
	return receipt


func reset() -> void:
	_receipts_by_opportunity.clear()
	_roll_count = 0


func get_debug_snapshot() -> Dictionary:
	return {
		"roll_count": _roll_count,
		"cached_opportunity_count": _receipts_by_opportunity.size(),
		"receipts": _receipts_by_opportunity.duplicate(true),
	}


func build_save_snapshot() -> Dictionary:
	return {
		"version": 2,
		"receipts_by_opportunity": _receipts_by_opportunity.duplicate(true),
		"roll_count": _roll_count,
	}


func apply_save_snapshot(snapshot: Dictionary) -> bool:
	reset()
	if snapshot.is_empty():
		return true
	var receipts_value: Variant = snapshot.get("receipts_by_opportunity", {})
	if not (receipts_value is Dictionary):
		return false
	for key_value: Variant in (receipts_value as Dictionary).keys():
		var receipt_value: Variant = (receipts_value as Dictionary).get(key_value, {})
		if not (receipt_value is Dictionary):
			return false
		var receipt: Dictionary = (receipt_value as Dictionary).duplicate(true)
		if (
			str(receipt.get("policy_version", "")) != POLICY_VERSION
			or str(receipt.get("opportunity_id", "")).is_empty()
			or not bool(receipt.get("eligible", false))
		):
			return false
		var opportunity_id := str(receipt.get("opportunity_id", ""))
		var committed_payment_id := str(receipt.get(
			"committed_payment_id",
			receipt.get("payment_id", opportunity_id)
		)).strip_edges()
		if committed_payment_id.is_empty():
			return false
		receipt["payment_id"] = committed_payment_id
		receipt["opportunity_consumed"] = true
		receipt["committed"] = true
		receipt["committed_payment_id"] = committed_payment_id
		_receipts_by_opportunity[str(key_value)] = receipt
	_roll_count = maxi(0, int(snapshot.get(
		"roll_count",
		_receipts_by_opportunity.size()
	)))
	return true


static func chance_percent_text() -> String:
	return "%d%%" % int(round(WAIVER_CHANCE_PERCENT))


func _build_receipt(
	opportunity_id: String,
	payment_id: String,
	base_cost: int,
	effective_cost: int,
	eligible: bool,
	waived: bool,
	roll_bucket: int,
	roll_count: int,
	opportunity_consumed: bool,
	committed: bool,
	committed_payment_id: String
) -> Dictionary:
	return {
		"perk_id": PERK_ID,
		"opportunity_id": opportunity_id,
		"payment_id": payment_id,
		"base_cost": base_cost,
		"effective_cost": effective_cost,
		"eligible": eligible,
		"waived": waived,
		"roll_bucket": roll_bucket,
		"roll_count": roll_count,
		"opportunity_consumed": opportunity_consumed,
		"committed": committed,
		"committed_payment_id": committed_payment_id,
		"chance_percent": WAIVER_CHANCE_PERCENT,
		"policy_version": POLICY_VERSION,
	}
