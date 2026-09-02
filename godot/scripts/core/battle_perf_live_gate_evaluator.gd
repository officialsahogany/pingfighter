extends RefCounted

# Pure statistics and verdict policy for the F5 live acceptance gate. Runtime
# collection stays in battle_perf_live_gate.gd; keeping the policy pure makes
# the four verdict branches deterministic and cheap to seal.

const REQUIRED_BOUNDARIES := [
	"charselect_idle_begin",
	"selection_confirm",
	"boot_warmup_finished",
	"battle_playable",
	"first_score",
]
const REQUIRED_POPULATIONS := [
	"charselect_idle",
	"selection_to_warmup",
	"warmup_to_playable",
	"playable_to_first_score",
	"battle_first_3s",
]

const IDLE_REQUIRED_MSEC := 60_000.0
const BATTLE_WINDOW_REQUIRED_MSEC := 3_000.0
const IDLE_P95_LIMIT_MSEC := 17.0
const LOADING_ABSOLUTE_LIMIT_MSEC := 40_000.0
const LOADING_H_MULTIPLIER := 1.5
const WARMUP_MAX_LIMIT_MSEC := 500.0
const WARMUP_OVER_250_LIMIT := 2
const BORDERLINE_RATIO := 0.10


static func build_metrics(values_usec: PackedInt32Array) -> Dictionary:
	var count: int = values_usec.size()
	if count <= 0:
		return {
			"status": "n/a",
			"n": 0,
			"total_ms": 0.0,
			"p50_ms": null,
			"p95_ms": null,
			"p99_ms": null,
			"max_ms": null,
			"over_50ms": 0,
			"over_100ms": 0,
			"over_250ms": 0,
			"over_500ms": 0,
			"over_1s": 0,
		}
	var sorted_values: PackedInt32Array = values_usec.duplicate()
	sorted_values.sort()
	var total_usec: int = 0
	var over_50: int = 0
	var over_100: int = 0
	var over_250: int = 0
	var over_500: int = 0
	var over_1000: int = 0
	for value_usec: int in values_usec:
		total_usec += value_usec
		if value_usec > 50_000:
			over_50 += 1
		if value_usec > 100_000:
			over_100 += 1
		if value_usec > 250_000:
			over_250 += 1
		if value_usec > 500_000:
			over_500 += 1
		if value_usec > 1_000_000:
			over_1000 += 1
	return {
		"status": "measured",
		"n": count,
		"total_ms": float(total_usec) / 1000.0,
		"p50_ms": _percentile_msec(sorted_values, 0.50),
		"p95_ms": _percentile_msec(sorted_values, 0.95),
		"p99_ms": _percentile_msec(sorted_values, 0.99),
		"max_ms": float(sorted_values[count - 1]) / 1000.0,
		"over_50ms": over_50,
		"over_100ms": over_100,
		"over_250ms": over_250,
		"over_500ms": over_500,
		"over_1s": over_1000,
	}


static func evaluate(
	environment: Dictionary,
	headless_baseline: Dictionary,
	boundaries: Dictionary,
	populations: Dictionary
) -> Dictionary:
	var invalid_reasons: Array[String] = []
	var fail_reasons: Array[String] = []
	var borderline_reasons: Array[String] = []
	_append_strings(invalid_reasons, environment.get("invalid_reasons", []))
	if not bool(headless_baseline.get("valid", false)):
		invalid_reasons.append("headless_baseline_invalid")
	var headless_h_ms: float = _as_float(headless_baseline.get("h_ms", 0.0))
	if headless_h_ms <= 0.0:
		invalid_reasons.append("headless_baseline_h_missing")

	var previous_usec: int = -1
	for boundary_name: String in REQUIRED_BOUNDARIES:
		var boundary_value: Variant = boundaries.get(boundary_name, null)
		if not (boundary_value is Dictionary):
			invalid_reasons.append("missing_boundary:%s" % boundary_name)
			continue
		var boundary: Dictionary = boundary_value
		var mono_usec: int = int(boundary.get("mono_usec", -1))
		if mono_usec < 0:
			invalid_reasons.append("missing_boundary_time:%s" % boundary_name)
		elif previous_usec > mono_usec:
			invalid_reasons.append("boundary_order:%s" % boundary_name)
		previous_usec = maxi(previous_usec, mono_usec)
		if int(boundary.get("count", 0)) != 1:
			invalid_reasons.append("boundary_count:%s" % boundary_name)

	for population_name: String in REQUIRED_POPULATIONS:
		var metrics_value: Variant = populations.get(population_name, null)
		if not (metrics_value is Dictionary):
			invalid_reasons.append("missing_population:%s" % population_name)
			continue
		var metrics: Dictionary = metrics_value
		if str(metrics.get("status", "n/a")) != "measured" or int(metrics.get("n", 0)) <= 0:
			invalid_reasons.append("population_n_a:%s" % population_name)

	var idle_metrics: Dictionary = populations.get("charselect_idle", {})
	if float(idle_metrics.get("total_ms", 0.0)) < IDLE_REQUIRED_MSEC:
		invalid_reasons.append("charselect_idle_under_60s")
	var battle_window: Dictionary = populations.get("battle_first_3s", {})
	if float(battle_window.get("total_ms", 0.0)) < BATTLE_WINDOW_REQUIRED_MSEC:
		invalid_reasons.append("battle_window_under_3s")

	var loading_total_ms: float = _boundary_delta_msec(
		boundaries,
		"selection_confirm",
		"boot_warmup_finished"
	)
	if loading_total_ms < 0.0:
		invalid_reasons.append("loading_total_n_a")
	elif headless_h_ms > 0.0:
		_check_upper_float(
			"loading_vs_h",
			loading_total_ms,
			headless_h_ms * LOADING_H_MULTIPLIER,
			fail_reasons,
			borderline_reasons
		)
		_check_upper_float(
			"loading_absolute",
			loading_total_ms,
			LOADING_ABSOLUTE_LIMIT_MSEC,
			fail_reasons,
			borderline_reasons
		)

	if str(idle_metrics.get("status", "n/a")) == "measured":
		_check_upper_float(
			"charselect_idle_p95",
			float(idle_metrics.get("p95_ms", 0.0)),
			IDLE_P95_LIMIT_MSEC,
			fail_reasons,
			borderline_reasons
		)
		if int(idle_metrics.get("over_50ms", 0)) > 0:
			fail_reasons.append("charselect_idle_over_50ms")

	var warmup_metrics: Dictionary = populations.get("selection_to_warmup", {})
	if str(warmup_metrics.get("status", "n/a")) == "measured":
		_check_upper_float(
			"selection_to_warmup_max",
			float(warmup_metrics.get("max_ms", 0.0)),
			WARMUP_MAX_LIMIT_MSEC,
			fail_reasons,
			borderline_reasons
		)
		_check_upper_int(
			"selection_to_warmup_over_250ms",
			int(warmup_metrics.get("over_250ms", 0)),
			WARMUP_OVER_250_LIMIT,
			fail_reasons,
			borderline_reasons
		)
		if int(warmup_metrics.get("over_1s", 0)) > 0:
			fail_reasons.append("selection_to_warmup_over_1s")

	if int(battle_window.get("over_100ms", 0)) > 0:
		fail_reasons.append("battle_first_3s_over_100ms")

	var verdict := "pass"
	if not invalid_reasons.is_empty():
		verdict = "invalid"
	elif not fail_reasons.is_empty():
		verdict = "fail"
	elif not borderline_reasons.is_empty():
		verdict = "borderline"
	return {
		"verdict": verdict,
		"invalid_reasons": invalid_reasons,
		"fail_reasons": fail_reasons,
		"borderline_reasons": borderline_reasons,
		"loading_total_ms": loading_total_ms if loading_total_ms >= 0.0 else null,
		"loading_h_limit_ms": headless_h_ms * LOADING_H_MULTIPLIER if headless_h_ms > 0.0 else null,
		"loading_absolute_limit_ms": LOADING_ABSOLUTE_LIMIT_MSEC,
	}


static func _percentile_msec(sorted_values: PackedInt32Array, quantile: float) -> float:
	if sorted_values.is_empty():
		return 0.0
	var index: int = clampi(
		int(ceil(float(sorted_values.size() - 1) * clampf(quantile, 0.0, 1.0))),
		0,
		sorted_values.size() - 1
	)
	return float(sorted_values[index]) / 1000.0


static func _boundary_delta_msec(boundaries: Dictionary, start_name: String, end_name: String) -> float:
	var start_value: Variant = boundaries.get(start_name, null)
	var end_value: Variant = boundaries.get(end_name, null)
	if not (start_value is Dictionary) or not (end_value is Dictionary):
		return -1.0
	var start_usec: int = int((start_value as Dictionary).get("mono_usec", -1))
	var end_usec: int = int((end_value as Dictionary).get("mono_usec", -1))
	if start_usec < 0 or end_usec < start_usec:
		return -1.0
	return float(end_usec - start_usec) / 1000.0


static func _check_upper_float(
	name: String,
	value: float,
	limit: float,
	fail_reasons: Array[String],
	borderline_reasons: Array[String]
) -> void:
	if limit <= 0.0:
		return
	if value > limit * (1.0 + BORDERLINE_RATIO):
		fail_reasons.append(name)
	elif value >= limit * (1.0 - BORDERLINE_RATIO):
		borderline_reasons.append(name)


static func _check_upper_int(
	name: String,
	value: int,
	limit: int,
	fail_reasons: Array[String],
	borderline_reasons: Array[String]
) -> void:
	if value > int(floor(float(limit) * (1.0 + BORDERLINE_RATIO))):
		fail_reasons.append(name)
	elif value >= int(ceil(float(limit) * (1.0 - BORDERLINE_RATIO))):
		borderline_reasons.append(name)


static func _append_strings(target: Array[String], source_value: Variant) -> void:
	if not (source_value is Array):
		return
	for value: Variant in source_value:
		var text := str(value)
		if text != "" and not target.has(text):
			target.append(text)


static func _as_float(value: Variant) -> float:
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	return 0.0
