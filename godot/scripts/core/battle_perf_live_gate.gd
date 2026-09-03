extends Node

# Cross-scene BattlePerf acceptance session for the character-select -> Stage 1
# -> first-score route. The node is an autoload because the first two boundaries
# happen before the battle registry (and its BattlePerf logger) exists.
#
# Hot-path contract:
# - disabled: callers cache `is_active()` and pay one boolean branch;
# - enabled: frame deltas and top-label slots use preallocated Packed arrays;
# - dictionaries, sorting, strings, process inspection and JSON are built only
#   at activation/boundaries/finalization.

const LiveGateEvaluator := preload("res://scripts/core/battle_perf_live_gate_evaluator.gd")

const VERSION := 2
const FRAME_CAPACITY := 32_768
const TOP_FRAME_COUNT := 8
const ACTIVE_LABEL_COUNT := 3
const POPULATION_COUNT := 7
const NO_POPULATION := 255

const POP_IDLE := 0
const POP_SELECTION_TO_WARMUP := 1
const POP_WARMUP_TO_PLAYABLE := 2
const POP_PLAYABLE_TO_SCORE := 3
const POP_IDLE_OVERFLOW := 4
const POP_IDLE_INTERACTION := 5
const POP_BATTLE_FIRST_3S := 6
const IDLE_REQUIRED_USEC := 60_000_000

const POPULATION_NAMES := [
	"charselect_idle",
	"selection_to_warmup",
	"warmup_to_playable",
	"playable_to_first_score",
	"charselect_idle_overflow",
	"charselect_idle_interaction",
	"battle_first_3s",
]
const BOUNDARY_NAMES := [
	"charselect_idle_begin",
	"selection_confirm",
	"boot_warmup_finished",
	"battle_playable",
	"first_score",
]
const LABEL_PREFIXES := [
	"startup.",
	"process.intro.",
	"process.shell.",
	"physics.shell.",
	"physics.frame.",
	"physics.update_driver.",
	"physics.frame_flow.",
	"draw.",
]

const LIVE_GATE_ENV := "PINGFIGHTER_LIVE_GATE"
const LIVE_GATE_DISABLE_ENV := "PINGFIGHTER_LIVE_GATE_DISABLE"
const LIVE_GATE_FLAG_PATH := "res://live_gate.flag"
const PERF_LOG_FLAG_PATH := "res://battle_perf_log.flag"
const PERF_SAMPLES_FLAG_PATH := "res://battle_perf_samples.flag"
const DROP_BOUNDARY_FIXTURE_ENV := "STUTTER_L_DROP_BOUNDARY"
const BASELINE_PATH := "res://.tmp/live_gate_headless_baseline.json"
const PROCESS_PROBE_PATH := "res://tools/capture_live_gate_processes.ps1"
const PROCESS_PROBE_TIMEOUT_SEC := 2
const REPRESENTATIVE_ASSETS := [
	{
		"path": "res://assets/ui/character_live2d/smasher_female_bionic_white_chest_no_fins_smooth_menu_idle_loop49_autosprite_v8_realesrgan_animev3_hq1536_safe.png",
		"kind": "png",
	},
	{"path": "res://assets/bgm/character select.wav", "kind": "wav"},
	{"path": "res://assets/bgm/stage1_shamanic_bell_rite_bgm.ogg", "kind": "ogg"},
	{"path": "res://assets/sounds/stagestart_godot_short.wav", "kind": "wav"},
]

var _active := false
var _summary_emitted := false
var _debug_clock_enabled := false
var _debug_clock_usec: int = 0
var _frame_source := "production_process_delta"
var _drop_boundary_name := ""

var _frame_delta_usec := PackedInt32Array()
var _frame_population := PackedByteArray()
var _frame_first3 := PackedByteArray()
var _frame_count := 0
var _frame_overflow := false

var _open_frame := false
var _open_delta_usec := 0
var _open_population := NO_POPULATION
var _open_first3 := false
var _open_excluded_idle_transition := false
var _open_label_names := PackedStringArray()
var _open_label_usec := PackedInt32Array()
var _last_closed_frame_serial := 0
var _last_closed_frame_population := NO_POPULATION
var _last_closed_frame_delta_usec := 0
var _last_closed_frame_primary_label := ""
var _last_closed_frame_primary_work_usec := 0

var _top_delta_usec := PackedInt32Array()
var _top_label_0 := PackedStringArray()
var _top_label_1 := PackedStringArray()
var _top_label_2 := PackedStringArray()
var _top_label_usec_0 := PackedInt32Array()
var _top_label_usec_1 := PackedInt32Array()
var _top_label_usec_2 := PackedInt32Array()

var _current_population := NO_POPULATION
var _skip_next_idle_frame := false
var _next_delta_population := NO_POPULATION
var _battle_first3_elapsed_usec: int = 0
var _idle_measured_elapsed_usec: int = 0
var _idle_transition_excluded_usec: int = 0
var _idle_transition_excluded_labels: Array = []
var _idle_interaction_event_count := 0
var _idle_interaction_kinds: Dictionary = {}
var _idle_reentry_active := false
var _idle_reentry_event_count := 0

var _boundaries: Dictionary = {}
var _boundary_order := PackedStringArray()
var _collection_invalid_reasons: Array[String] = []
var _first_frame_samples: Dictionary = {}
var _environment: Dictionary = {}
var _environment_boot: Dictionary = {}
var _environment_first_boundary: Dictionary = {}
var _environment_summary: Dictionary = {}
var _headless_baseline: Dictionary = {}
var _last_snapshot: Dictionary = {}
var _debug_mode := false
var _summary_pending := false
var _summary_reason := ""
var _process_probe_worker: Thread = null
var _process_probe_phase := ""
var _process_probe_queue := PackedStringArray()


func _ready() -> void:
	if not _is_requested():
		return
	_begin_collection()
	_debug_mode = false
	_environment_boot = _capture_environment_base("boot", false)
	set_process(true)


func _exit_tree() -> void:
	if _active and not _summary_emitted:
		_finish_process_probe_for_exit()
		_finalize_summary("session_exit")


func _process(_delta: float) -> void:
	if not _active or _debug_mode:
		return
	_poll_process_probe()
	if _summary_pending and _process_probe_worker == null:
		if not _environment_summary.is_empty():
			_finalize_summary(_summary_reason)


func is_active() -> bool:
	return _active


func has_boundary(boundary_name: String) -> bool:
	return _boundaries.has(boundary_name)


func prepare_idle_measurement() -> bool:
	if not _active or _summary_emitted:
		return false
	if _debug_mode:
		return true
	_poll_process_probe()
	if _environment_first_boundary.is_empty():
		_request_environment_capture("first_boundary")
		return false
	return int(_environment_first_boundary.get("process_probe_exit", -1)) != -1


func note_idle_reentry() -> void:
	if not _active or _summary_emitted or _current_population != POP_IDLE:
		return
	if not _idle_reentry_active:
		_idle_reentry_event_count += 1
	_idle_reentry_active = true


func settle_idle_reentry() -> void:
	if not _idle_reentry_active:
		return
	_idle_reentry_active = false
	_next_delta_population = NO_POPULATION
	_skip_next_idle_frame = true


func note_idle_interaction(kind: String = "input") -> void:
	if not _active or _summary_emitted or _current_population != POP_IDLE:
		return
	if _next_delta_population != POP_IDLE_INTERACTION:
		_idle_interaction_event_count += 1
	_next_delta_population = POP_IDLE_INTERACTION
	var normalized_kind := kind.strip_edges()
	if normalized_kind == "":
		normalized_kind = "input"
	_idle_interaction_kinds[normalized_kind] = int(_idle_interaction_kinds.get(normalized_kind, 0)) + 1


func observe_process_frame_usec(delta_usec: int) -> void:
	if not _active or _summary_emitted or delta_usec <= 0:
		return
	if _debug_clock_enabled:
		_debug_clock_usec += delta_usec
	_close_open_frame()
	_open_frame = true
	_open_delta_usec = delta_usec
	_open_population = _current_population
	if _next_delta_population != NO_POPULATION:
		_open_population = _next_delta_population
		_next_delta_population = NO_POPULATION
	if _idle_reentry_active and _open_population == POP_IDLE:
		_open_population = POP_IDLE_INTERACTION
	_open_first3 = false
	_open_excluded_idle_transition = false
	_clear_open_labels()
	if _open_population == POP_IDLE and _skip_next_idle_frame:
		_open_population = NO_POPULATION
		_open_excluded_idle_transition = true
		_skip_next_idle_frame = false
	elif _open_population == POP_IDLE and _idle_measured_elapsed_usec >= IDLE_REQUIRED_USEC:
		_open_population = POP_IDLE_OVERFLOW
	elif _open_population == POP_PLAYABLE_TO_SCORE:
		_open_first3 = _battle_first3_elapsed_usec < 3_000_000


func observe_sample(label: String, elapsed_usec: int) -> void:
	if not _active or _summary_emitted or elapsed_usec <= 0:
		return
	if label == "process.shell.delta":
		observe_process_frame_usec(elapsed_usec)
		return
	_note_first_frame_sample(label, elapsed_usec)
	if not _open_frame or not _is_relevant_label(label):
		return
	_insert_open_label(label, elapsed_usec)


func mark_boundary(boundary_name: String) -> void:
	if not _active or _summary_emitted or not BOUNDARY_NAMES.has(boundary_name):
		return
	if boundary_name == _drop_boundary_name:
		return
	var now_usec: int = _now_usec()
	if _boundaries.has(boundary_name):
		var duplicate: Dictionary = _boundaries[boundary_name]
		duplicate["count"] = int(duplicate.get("count", 1)) + 1
		_boundaries[boundary_name] = duplicate
		return
	var expected_index: int = _boundary_order.size()
	var actual_index: int = BOUNDARY_NAMES.find(boundary_name)
	if actual_index != expected_index:
		_collection_invalid_reasons.append(
			"boundary_sequence:%s_at_%d_expected_%d" % [boundary_name, actual_index, expected_index]
		)
	_boundaries[boundary_name] = {
		"mono_usec": now_usec,
		"count": 1,
		"frame_count": _frame_count,
	}
	_boundary_order.append(boundary_name)
	var previous_population: int = _current_population
	match boundary_name:
		"charselect_idle_begin":
			_current_population = POP_IDLE
			_skip_next_idle_frame = true
		"selection_confirm":
			_current_population = POP_SELECTION_TO_WARMUP
			_next_delta_population = POP_SELECTION_TO_WARMUP
		"boot_warmup_finished":
			_carry_transition_frame(previous_population)
			_current_population = POP_WARMUP_TO_PLAYABLE
		"battle_playable":
			_carry_transition_frame(previous_population)
			_current_population = POP_PLAYABLE_TO_SCORE
			_battle_first3_elapsed_usec = 0
		"first_score":
			_current_population = NO_POPULATION
			if is_inside_tree():
				call_deferred("emit_summary", "first_score")


func _carry_transition_frame(previous_population: int) -> void:
	# A process delta reports the wall interval ending at the next _process.
	# Work that completed a boundary therefore belongs to the population before
	# that boundary. Preserve exactly one reported delta instead of leaking the
	# completion stall into the following population.
	if previous_population != NO_POPULATION and _next_delta_population == NO_POPULATION:
		_next_delta_population = previous_population


func emit_summary(reason: String = "manual") -> Dictionary:
	if _summary_emitted:
		return _last_snapshot
	if _debug_mode:
		return _finalize_summary(reason)
	if not _summary_pending:
		_summary_pending = true
		_summary_reason = reason
		_request_environment_capture("summary")
	_poll_process_probe()
	if _process_probe_worker == null and not _environment_summary.is_empty():
		return _finalize_summary(reason)
	return {"pending": true, "reason": reason}


func _finalize_summary(reason: String) -> Dictionary:
	if _summary_emitted:
		return _last_snapshot
	_close_open_frame()
	var populations: Dictionary = _build_population_snapshots()
	var effective_environment: Dictionary = (
		_environment.duplicate(true)
		if _debug_mode
		else _build_effective_environment()
	)
	if not _debug_mode:
		_headless_baseline = _load_headless_baseline(effective_environment)
	var invalid_reasons: Array = effective_environment.get("invalid_reasons", [])
	if not (invalid_reasons is Array):
		invalid_reasons = []
	for collection_reason: String in _collection_invalid_reasons:
		if not invalid_reasons.has(collection_reason):
			invalid_reasons.append(collection_reason)
	if _frame_overflow and not invalid_reasons.has("frame_capacity_exhausted"):
		invalid_reasons.append("frame_capacity_exhausted")
	effective_environment["invalid_reasons"] = invalid_reasons
	var decision: Dictionary = LiveGateEvaluator.evaluate(
		effective_environment,
		_headless_baseline,
		_boundaries,
		populations
	)
	_last_snapshot = {
		"version": VERSION,
		"verdict": str(decision.get("verdict", "invalid")),
		"reason": reason,
		"decision": decision,
		"boundaries": _build_boundary_snapshot(),
		"populations": populations,
		"collection": {"frame_source": _frame_source, "frame_count": _frame_count},
		"idle_transition_excluded": {
			"delta_ms": float(_idle_transition_excluded_usec) / 1000.0,
			"labels": _idle_transition_excluded_labels,
		},
		"idle_collection": _build_idle_collection_snapshot(populations),
		"first_frame_samples": _first_frame_samples,
		"environment": effective_environment,
		"headless_baseline": _headless_baseline,
	}
	_summary_emitted = true
	_summary_pending = false
	set_process(false)
	_print_human_table(_last_snapshot)
	print("__LIVE_GATE_JSON=", JSON.stringify(_last_snapshot))
	return _last_snapshot


func debug_begin(environment: Dictionary, headless_baseline: Dictionary) -> void:
	_begin_collection()
	_debug_mode = true
	_debug_clock_enabled = true
	_debug_clock_usec = 0
	_frame_source = "synthetic_fixture_delta"
	_environment = environment.duplicate(true)
	_headless_baseline = headless_baseline.duplicate(true)


func debug_begin_actual_frame_collection(
	environment: Dictionary,
	headless_baseline: Dictionary
) -> void:
	_begin_collection()
	_debug_mode = true
	_debug_clock_enabled = false
	_frame_source = "monotonic_process_frame"
	_environment = environment.duplicate(true)
	_headless_baseline = headless_baseline.duplicate(true)


func debug_set_drop_boundary(boundary_name: String) -> void:
	_drop_boundary_name = boundary_name


func debug_build_snapshot(reason: String = "debug") -> Dictionary:
	if _summary_emitted:
		return _last_snapshot
	_close_open_frame()
	var populations: Dictionary = _build_population_snapshots()
	var effective_environment: Dictionary = _environment.duplicate(true)
	var invalid_reasons: Array = effective_environment.get("invalid_reasons", [])
	if not (invalid_reasons is Array):
		invalid_reasons = []
	for collection_reason: String in _collection_invalid_reasons:
		if not invalid_reasons.has(collection_reason):
			invalid_reasons.append(collection_reason)
	effective_environment["invalid_reasons"] = invalid_reasons
	var decision: Dictionary = LiveGateEvaluator.evaluate(
		effective_environment,
		_headless_baseline,
		_boundaries,
		populations
	)
	return {
		"version": VERSION,
		"verdict": str(decision.get("verdict", "invalid")),
		"reason": reason,
		"decision": decision,
		"boundaries": _build_boundary_snapshot(),
		"populations": populations,
		"collection": {"frame_source": _frame_source, "frame_count": _frame_count},
		"idle_transition_excluded": {
			"delta_ms": float(_idle_transition_excluded_usec) / 1000.0,
			"labels": _idle_transition_excluded_labels,
		},
		"idle_collection": _build_idle_collection_snapshot(populations),
		"first_frame_samples": _first_frame_samples,
		"environment": effective_environment,
		"headless_baseline": _headless_baseline,
	}


# Probe-only E-4 attribution. Scalars are captured while the existing live gate
# closes a frame; callers allocate the dictionary outside the shipping hot path.
func get_last_closed_frame_work_snapshot() -> Dictionary:
	if _last_closed_frame_serial <= 0:
		return {}
	var population_name := ""
	if (
		_last_closed_frame_population >= 0
		and _last_closed_frame_population < POPULATION_NAMES.size()
	):
		population_name = str(POPULATION_NAMES[_last_closed_frame_population])
	return {
		"serial": _last_closed_frame_serial,
		"population": population_name,
		"delta_usec": _last_closed_frame_delta_usec,
		"primary_label": _last_closed_frame_primary_label,
		"primary_work_usec": _last_closed_frame_primary_work_usec,
	}


func debug_reset() -> void:
	_active = false
	_summary_emitted = false
	_last_snapshot.clear()
	_boundaries.clear()
	_boundary_order.clear()
	_collection_invalid_reasons.clear()
	_first_frame_samples.clear()
	_environment.clear()
	_environment_boot.clear()
	_environment_first_boundary.clear()
	_environment_summary.clear()
	_headless_baseline.clear()
	_debug_mode = false
	_frame_source = "production_process_delta"
	_summary_pending = false
	_summary_reason = ""
	_process_probe_queue.clear()


func _begin_collection() -> void:
	_active = true
	_summary_emitted = false
	_frame_source = "production_process_delta"
	_frame_count = 0
	_frame_overflow = false
	_open_frame = false
	_last_closed_frame_serial = 0
	_last_closed_frame_population = NO_POPULATION
	_last_closed_frame_delta_usec = 0
	_last_closed_frame_primary_label = ""
	_last_closed_frame_primary_work_usec = 0
	_current_population = NO_POPULATION
	_skip_next_idle_frame = false
	_next_delta_population = NO_POPULATION
	_battle_first3_elapsed_usec = 0
	_idle_measured_elapsed_usec = 0
	_idle_transition_excluded_usec = 0
	_idle_transition_excluded_labels.clear()
	_idle_interaction_event_count = 0
	_idle_interaction_kinds.clear()
	_idle_reentry_active = false
	_idle_reentry_event_count = 0
	_boundaries.clear()
	_boundary_order.clear()
	_collection_invalid_reasons.clear()
	_first_frame_samples.clear()
	_last_snapshot.clear()
	_environment_boot.clear()
	_environment_first_boundary.clear()
	_environment_summary.clear()
	_summary_pending = false
	_summary_reason = ""
	_process_probe_phase = ""
	_process_probe_queue.clear()
	_drop_boundary_name = OS.get_environment(DROP_BOUNDARY_FIXTURE_ENV).strip_edges()
	_frame_delta_usec.resize(FRAME_CAPACITY)
	_frame_population.resize(FRAME_CAPACITY)
	_frame_first3.resize(FRAME_CAPACITY)
	_open_label_names.resize(ACTIVE_LABEL_COUNT)
	_open_label_usec.resize(ACTIVE_LABEL_COUNT)
	var top_slot_count: int = POPULATION_COUNT * TOP_FRAME_COUNT
	_top_delta_usec.resize(top_slot_count)
	_top_label_0.resize(top_slot_count)
	_top_label_1.resize(top_slot_count)
	_top_label_2.resize(top_slot_count)
	_top_label_usec_0.resize(top_slot_count)
	_top_label_usec_1.resize(top_slot_count)
	_top_label_usec_2.resize(top_slot_count)
	for slot: int in range(top_slot_count):
		_top_delta_usec[slot] = 0
		_top_label_0[slot] = ""
		_top_label_1[slot] = ""
		_top_label_2[slot] = ""
		_top_label_usec_0[slot] = 0
		_top_label_usec_1[slot] = 0
		_top_label_usec_2[slot] = 0
	_clear_open_labels()


func _close_open_frame() -> void:
	if not _open_frame:
		return
	_last_closed_frame_serial += 1
	_last_closed_frame_population = _open_population
	_last_closed_frame_delta_usec = _open_delta_usec
	_last_closed_frame_primary_label = _open_label_names[0]
	_last_closed_frame_primary_work_usec = _open_label_usec[0]
	if _open_excluded_idle_transition:
		_idle_transition_excluded_usec = _open_delta_usec
		_idle_transition_excluded_labels = _build_open_labels()
	elif _open_population != NO_POPULATION:
		_record_frame(_open_population, _open_delta_usec, _open_first3)
	_open_frame = false


func _record_frame(population: int, delta_usec: int, first3: bool) -> void:
	if _frame_count >= FRAME_CAPACITY:
		_frame_overflow = true
		return
	if population == POP_IDLE:
		if _idle_measured_elapsed_usec >= IDLE_REQUIRED_USEC:
			population = POP_IDLE_OVERFLOW
		else:
			_idle_measured_elapsed_usec += delta_usec
	_frame_delta_usec[_frame_count] = delta_usec
	_frame_population[_frame_count] = population
	_frame_first3[_frame_count] = 1 if first3 else 0
	_frame_count += 1
	_insert_top_frame(population, delta_usec)
	if first3:
		_insert_top_frame(POP_BATTLE_FIRST_3S, delta_usec)
		_battle_first3_elapsed_usec += delta_usec


func _insert_top_frame(population: int, delta_usec: int) -> void:
	if population < 0 or population >= POPULATION_COUNT:
		return
	var base: int = population * TOP_FRAME_COUNT
	var insert_at := -1
	for index: int in range(TOP_FRAME_COUNT):
		if delta_usec > _top_delta_usec[base + index]:
			insert_at = index
			break
	if insert_at < 0:
		return
	for index: int in range(TOP_FRAME_COUNT - 1, insert_at, -1):
		_copy_top_slot(base + index - 1, base + index)
	var slot: int = base + insert_at
	_top_delta_usec[slot] = delta_usec
	_top_label_0[slot] = _open_label_names[0]
	_top_label_1[slot] = _open_label_names[1]
	_top_label_2[slot] = _open_label_names[2]
	_top_label_usec_0[slot] = _open_label_usec[0]
	_top_label_usec_1[slot] = _open_label_usec[1]
	_top_label_usec_2[slot] = _open_label_usec[2]


func _copy_top_slot(source: int, target: int) -> void:
	_top_delta_usec[target] = _top_delta_usec[source]
	_top_label_0[target] = _top_label_0[source]
	_top_label_1[target] = _top_label_1[source]
	_top_label_2[target] = _top_label_2[source]
	_top_label_usec_0[target] = _top_label_usec_0[source]
	_top_label_usec_1[target] = _top_label_usec_1[source]
	_top_label_usec_2[target] = _top_label_usec_2[source]


func _clear_open_labels() -> void:
	for index: int in range(ACTIVE_LABEL_COUNT):
		_open_label_names[index] = ""
		_open_label_usec[index] = 0


func _insert_open_label(label: String, elapsed_usec: int) -> void:
	var insert_at := -1
	for index: int in range(ACTIVE_LABEL_COUNT):
		if elapsed_usec > _open_label_usec[index]:
			insert_at = index
			break
	if insert_at < 0:
		return
	for index: int in range(ACTIVE_LABEL_COUNT - 1, insert_at, -1):
		_open_label_names[index] = _open_label_names[index - 1]
		_open_label_usec[index] = _open_label_usec[index - 1]
	_open_label_names[insert_at] = label
	_open_label_usec[insert_at] = elapsed_usec


func _is_relevant_label(label: String) -> bool:
	for prefix: String in LABEL_PREFIXES:
		if label.begins_with(prefix):
			return true
	return false


func _note_first_frame_sample(label: String, elapsed_usec: int) -> void:
	if not _boundaries.has("battle_playable"):
		return
	var key := ""
	if label == "process.shell.total":
		key = "first_process"
	elif label == "physics.shell.total":
		key = "first_physics"
	elif label == "draw.shell.total":
		key = "first_draw"
	if key == "" or _first_frame_samples.has(key):
		return
	_first_frame_samples[key] = {
		"label": label,
		"elapsed_ms": float(elapsed_usec) / 1000.0,
		"mono_usec": _now_usec(),
	}


func _build_population_snapshots() -> Dictionary:
	var values_by_population: Array[PackedInt32Array] = []
	for _population: int in range(POPULATION_COUNT):
		values_by_population.append(PackedInt32Array())
	for index: int in range(_frame_count):
		var population: int = int(_frame_population[index])
		if population >= 0 and population < POPULATION_COUNT and population != POP_BATTLE_FIRST_3S:
			values_by_population[population].append(_frame_delta_usec[index])
		if _frame_first3[index] == 1:
			values_by_population[POP_BATTLE_FIRST_3S].append(_frame_delta_usec[index])
	var result: Dictionary = {}
	for population: int in range(POPULATION_COUNT):
		var metrics: Dictionary = LiveGateEvaluator.build_metrics(values_by_population[population])
		metrics["top_frames"] = _build_top_frames(population)
		result[POPULATION_NAMES[population]] = metrics
	return result


func _build_idle_collection_snapshot(populations: Dictionary) -> Dictionary:
	var interaction: Dictionary = populations.get("charselect_idle_interaction", {})
	var overflow: Dictionary = populations.get("charselect_idle_overflow", {})
	return {
		"required_ms": float(IDLE_REQUIRED_USEC) / 1000.0,
		"measured_ms": float(_idle_measured_elapsed_usec) / 1000.0,
		"interaction_events": _idle_interaction_event_count,
		"interaction_frames": int(interaction.get("n", 0)),
		"interaction_kinds": _idle_interaction_kinds.duplicate(true),
		"reentry_events": _idle_reentry_event_count,
		"overflow_frames": int(overflow.get("n", 0)),
		"overflow_ms": float(overflow.get("total_ms", 0.0)),
	}


func _build_top_frames(population: int) -> Array:
	var rows: Array = []
	var base: int = population * TOP_FRAME_COUNT
	for index: int in range(TOP_FRAME_COUNT):
		var slot: int = base + index
		if _top_delta_usec[slot] <= 0:
			continue
		var labels: Array = []
		_append_top_label(labels, _top_label_0[slot], _top_label_usec_0[slot])
		_append_top_label(labels, _top_label_1[slot], _top_label_usec_1[slot])
		_append_top_label(labels, _top_label_2[slot], _top_label_usec_2[slot])
		rows.append({
			"rank": index + 1,
			"delta_ms": float(_top_delta_usec[slot]) / 1000.0,
			"labels": labels,
		})
	return rows


func _append_top_label(target: Array, label: String, elapsed_usec: int) -> void:
	if label == "" or elapsed_usec <= 0:
		return
	target.append({"label": label, "elapsed_ms": float(elapsed_usec) / 1000.0})


func _build_open_labels() -> Array:
	var result: Array = []
	for index: int in range(ACTIVE_LABEL_COUNT):
		_append_top_label(result, _open_label_names[index], _open_label_usec[index])
	return result


func _build_boundary_snapshot() -> Dictionary:
	var result: Dictionary = {}
	for boundary_name: String in BOUNDARY_NAMES:
		if _boundaries.has(boundary_name):
			result[boundary_name] = _boundaries[boundary_name]
		else:
			result[boundary_name] = {"status": "n/a", "count": 0, "mono_usec": null}
	result["order"] = Array(_boundary_order)
	return result


func _is_requested() -> bool:
	if _env_enabled(LIVE_GATE_DISABLE_ENV):
		return false
	return FileAccess.file_exists(LIVE_GATE_FLAG_PATH) or _env_enabled(LIVE_GATE_ENV)


func _capture_environment_base(phase: String, include_assets: bool) -> Dictionary:
	var display_name := DisplayServer.get_name()
	var rendering_driver := RenderingServer.get_current_rendering_driver_name()
	var max_fps: int = int(Engine.get("max_fps"))
	var screen_index: int = DisplayServer.SCREEN_OF_MAIN_WINDOW
	var refresh_hz: float = DisplayServer.screen_get_refresh_rate(screen_index)
	var vsync_mode: int = int(DisplayServer.window_get_vsync_mode())
	var log_path: String = _resolve_log_path()
	var flags := {
		"live_gate": FileAccess.file_exists(LIVE_GATE_FLAG_PATH) or _env_enabled(LIVE_GATE_ENV),
		"live_gate_flag": FileAccess.file_exists(LIVE_GATE_FLAG_PATH),
		"live_gate_env": _env_enabled(LIVE_GATE_ENV),
		"live_gate_disabled": _env_enabled(LIVE_GATE_DISABLE_ENV),
		"battle_perf_log": FileAccess.file_exists(PERF_LOG_FLAG_PATH),
		"battle_perf_samples": FileAccess.file_exists(PERF_SAMPLES_FLAG_PATH),
	}
	var asset_checks: Array = []
	var assets_valid := true
	if include_assets:
		for asset_spec: Dictionary in REPRESENTATIVE_ASSETS:
			var check: Dictionary = _check_representative_asset(asset_spec)
			asset_checks.append(check)
			assets_valid = assets_valid and bool(check.get("valid", false))
	var environment := {
		"phase": phase,
		"captured_mono_usec": Time.get_ticks_usec(),
		"headless": display_name.to_lower() == "headless",
		"display_server": display_name,
		"rendering_driver": rendering_driver,
		"fps_cap": max_fps,
		"fps_mode": _fps_mode_label(max_fps),
		"vsync_mode": vsync_mode,
		"vsync": _vsync_label(vsync_mode),
		"refresh_hz": refresh_hz,
		"physics_ticks": int(Engine.physics_ticks_per_second),
		"embedded_in_editor": Engine.is_embedded_in_editor(),
		"flags": flags,
		"representative_assets_checked": include_assets,
		"representative_assets": asset_checks,
		"representative_assets_valid": assets_valid,
		"log_path": log_path,
		"project_path": ProjectSettings.globalize_path("res://"),
		"tip": "",
		"editor_f5": false,
		"contention_count": -1,
		"godot_processes": [],
		"process_probe_exit": -1,
		"invalid_reasons": [],
	}
	return environment


func _environment_invalid_reasons(environment: Dictionary) -> Array[String]:
	var invalid_reasons: Array[String] = []
	if bool(environment.get("headless", false)):
		invalid_reasons.append("headless_not_live_f5")
	if str(environment.get("rendering_driver", "unknown")).to_lower().find("vulkan") < 0:
		invalid_reasons.append("rendering_driver_not_vulkan")
	if int(environment.get("fps_cap", -1)) != 72:
		invalid_reasons.append("fps_cap_not_72")
	if str(environment.get("vsync", "unknown")) != "off":
		invalid_reasons.append("vsync_not_disabled")
	var refresh_hz: float = float(environment.get("refresh_hz", 0.0))
	if refresh_hz > 0.0 and refresh_hz < 72.0:
		invalid_reasons.append("refresh_under_72hz")
	var flags_value: Variant = environment.get("flags", {})
	var flags: Dictionary = flags_value if flags_value is Dictionary else {}
	if not bool(flags.get("live_gate", false)) or bool(flags.get("live_gate_disabled", false)):
		invalid_reasons.append("live_gate_flag_missing")
	if bool(environment.get("representative_assets_checked", false)):
		var asset_values: Variant = environment.get("representative_assets", [])
		if asset_values is Array:
			for check_value: Variant in asset_values:
				if not (check_value is Dictionary):
					continue
				var check: Dictionary = check_value
				var path := str(check.get("path", ""))
				if not bool(check.get("source_exists", false)):
					invalid_reasons.append("representative_asset_missing:%s" % path)
				elif bool(check.get("lfs_pointer", false)):
					invalid_reasons.append("lfs_pointer_not_materialized:%s" % path)
				elif not bool(check.get("header_valid", false)):
					invalid_reasons.append("representative_asset_header_invalid:%s" % path)
				elif not bool(check.get("import_sidecar_exists", false)):
					invalid_reasons.append("representative_asset_import_sidecar_missing:%s" % path)
				elif not bool(check.get("imported_exists", false)):
					invalid_reasons.append("representative_asset_import_missing:%s" % path)
	if int(environment.get("process_probe_exit", -1)) != 0:
		invalid_reasons.append("godot_process_probe_failed")
	elif not bool(environment.get("editor_f5", false)):
		invalid_reasons.append("not_editor_f5_child")
	if int(environment.get("contention_count", -1)) != 0:
		invalid_reasons.append("companion_godot_contention")
	return invalid_reasons


func _request_environment_capture(phase: String) -> void:
	var snapshot: Dictionary = _capture_environment_base(phase, true)
	_set_environment_phase(phase, snapshot)
	if not _process_probe_queue.has(phase) and phase != _process_probe_phase:
		_process_probe_queue.append(phase)
	_start_next_process_probe()


func _start_next_process_probe() -> void:
	if _process_probe_worker != null or _process_probe_queue.is_empty():
		return
	var phase := str(_process_probe_queue[0])
	_process_probe_queue.remove_at(0)
	var environment: Dictionary = _get_environment_phase(phase)
	var helper_path: String = ProjectSettings.globalize_path(PROCESS_PROBE_PATH)
	if not FileAccess.file_exists(PROCESS_PROBE_PATH):
		_store_process_probe_result(phase, {"exit_code": ERR_FILE_NOT_FOUND, "processes": []})
		_start_next_process_probe()
		return
	var arguments := PackedStringArray([
		"-NoProfile",
		"-NonInteractive",
		"-ExecutionPolicy",
		"Bypass",
		"-File",
		helper_path,
		"-ProjectPath",
		ProjectSettings.globalize_path("res://"),
		"-CurrentPid",
		str(OS.get_process_id()),
		"-LogPath",
		str(environment.get("log_path", "")),
		"-TimeoutSeconds",
		str(PROCESS_PROBE_TIMEOUT_SEC),
	])
	_process_probe_phase = phase
	_process_probe_worker = Thread.new()
	var start_error: int = _process_probe_worker.start(
		Callable(self, "_run_process_probe_worker").bind(arguments)
	)
	if start_error != OK:
		_process_probe_worker = null
		_process_probe_phase = ""
		_store_process_probe_result(phase, {"exit_code": start_error, "processes": []})
		_start_next_process_probe()


func _run_process_probe_worker(arguments: PackedStringArray) -> Dictionary:
	var output: Array = []
	var exit_code: int = OS.execute("powershell.exe", arguments, output, true, false)
	if exit_code != 0:
		return {"exit_code": exit_code, "processes": [], "raw": "\n".join(output)}
	var parsed: Variant = JSON.parse_string("\n".join(output).strip_edges())
	if not (parsed is Dictionary):
		return {"exit_code": ERR_PARSE_ERROR, "processes": [], "raw": "\n".join(output)}
	var result: Dictionary = parsed
	result["exit_code"] = exit_code
	return result


func _poll_process_probe() -> void:
	if _process_probe_worker == null or _process_probe_worker.is_alive():
		return
	var result_value: Variant = _process_probe_worker.wait_to_finish()
	var phase := _process_probe_phase
	_process_probe_worker = null
	_process_probe_phase = ""
	var result: Dictionary = result_value if result_value is Dictionary else {
		"exit_code": ERR_PARSE_ERROR,
		"processes": [],
	}
	_store_process_probe_result(phase, result)
	_start_next_process_probe()


func _finish_process_probe_for_exit() -> void:
	if _process_probe_worker != null:
		var result_value: Variant = _process_probe_worker.wait_to_finish()
		var result: Dictionary = result_value if result_value is Dictionary else {
			"exit_code": ERR_PARSE_ERROR,
			"processes": [],
		}
		_store_process_probe_result(_process_probe_phase, result)
		_process_probe_worker = null
		_process_probe_phase = ""
	for queued_phase: String in _process_probe_queue:
		_store_process_probe_result(queued_phase, {
			"exit_code": ERR_BUSY,
			"processes": [],
			"reason": "session_exit_before_probe",
		})
	_process_probe_queue.clear()


func _store_process_probe_result(phase: String, process_probe: Dictionary) -> void:
	var environment: Dictionary = _get_environment_phase(phase)
	if environment.is_empty():
		return
	environment["process_probe"] = process_probe.duplicate(true)
	environment["tip"] = str(process_probe.get("tip", ""))
	environment["editor_f5"] = bool(process_probe.get("editor_f5", false))
	environment["contention_count"] = int(process_probe.get("contention_count", -1))
	environment["godot_processes"] = process_probe.get("processes", [])
	environment["process_probe_exit"] = int(process_probe.get("exit_code", -1))
	environment["process_probe_completed_mono_usec"] = Time.get_ticks_usec()
	environment["invalid_reasons"] = _environment_invalid_reasons(environment)
	_set_environment_phase(phase, environment)


func _set_environment_phase(phase: String, snapshot: Dictionary) -> void:
	if phase == "first_boundary":
		_environment_first_boundary = snapshot
	elif phase == "summary":
		_environment_summary = snapshot


func _get_environment_phase(phase: String) -> Dictionary:
	if phase == "first_boundary":
		return _environment_first_boundary
	if phase == "summary":
		return _environment_summary
	return {}


func _build_effective_environment() -> Dictionary:
	var effective: Dictionary = (
		_environment_summary.duplicate(true)
		if not _environment_summary.is_empty()
		else _environment_first_boundary.duplicate(true)
	)
	var invalid_reasons: Array[String] = []
	if _environment_first_boundary.is_empty():
		invalid_reasons.append("environment_first_boundary_missing")
	else:
		_append_unique_strings(invalid_reasons, _environment_first_boundary.get("invalid_reasons", []))
	if _environment_summary.is_empty():
		invalid_reasons.append("environment_summary_missing")
	else:
		_append_unique_strings(invalid_reasons, _environment_summary.get("invalid_reasons", []))
	var first_tip := str(_environment_first_boundary.get("tip", ""))
	var summary_tip := str(_environment_summary.get("tip", ""))
	if first_tip != "" and summary_tip != "" and first_tip != summary_tip:
		invalid_reasons.append("tip_changed_during_measurement")
	var process_union: Array = []
	var process_by_pid: Dictionary = {}
	var contention_pids: Dictionary = {}
	for phase_environment: Dictionary in [_environment_first_boundary, _environment_summary]:
		var rows_value: Variant = phase_environment.get("godot_processes", [])
		if not (rows_value is Array):
			continue
		for row_value: Variant in rows_value:
			if not (row_value is Dictionary):
				continue
			var row: Dictionary = row_value
			var pid := int(row.get("pid", -1))
			if pid < 0:
				continue
			if not process_by_pid.has(pid):
				process_by_pid[pid] = true
				process_union.append(row.duplicate(true))
			if not bool(row.get("session", false)) and str(row.get("role", "")) != "editor":
				contention_pids[pid] = true
	if not contention_pids.is_empty():
		if not invalid_reasons.has("companion_godot_contention"):
			invalid_reasons.append("companion_godot_contention")
	effective["contention_count"] = contention_pids.size()
	effective["godot_processes"] = process_union
	effective["invalid_reasons"] = invalid_reasons
	effective["boot"] = _environment_boot.duplicate(true)
	effective["first_boundary"] = _environment_first_boundary.duplicate(true)
	effective["summary"] = _environment_summary.duplicate(true)
	return effective


func debug_capture_environment_now() -> Dictionary:
	var environment := _capture_environment_base("debug", true)
	var helper_path: String = ProjectSettings.globalize_path(PROCESS_PROBE_PATH)
	if not FileAccess.file_exists(PROCESS_PROBE_PATH):
		environment["process_probe_exit"] = ERR_FILE_NOT_FOUND
		environment["invalid_reasons"] = _environment_invalid_reasons(environment)
		return environment
	var arguments := PackedStringArray([
		"-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
		"-File", helper_path,
		"-ProjectPath", ProjectSettings.globalize_path("res://"),
		"-CurrentPid", str(OS.get_process_id()),
		"-LogPath", str(environment.get("log_path", "")),
		"-TimeoutSeconds", str(PROCESS_PROBE_TIMEOUT_SEC),
	])
	var process_probe: Dictionary = _run_process_probe_worker(arguments)
	environment["tip"] = str(process_probe.get("tip", ""))
	environment["editor_f5"] = bool(process_probe.get("editor_f5", false))
	environment["contention_count"] = int(process_probe.get("contention_count", -1))
	environment["godot_processes"] = process_probe.get("processes", [])
	environment["process_probe_exit"] = int(process_probe.get("exit_code", -1))
	environment["invalid_reasons"] = _environment_invalid_reasons(environment)
	return environment


func debug_environment_invalid_reasons(environment: Dictionary) -> Array[String]:
	return _environment_invalid_reasons(environment)


func _append_unique_strings(target: Array[String], source_value: Variant) -> void:
	if not (source_value is Array):
		return
	for value: Variant in source_value:
		var text := str(value)
		if text != "" and not target.has(text):
			target.append(text)


func _check_representative_asset(spec: Dictionary) -> Dictionary:
	var path := str(spec.get("path", ""))
	var kind := str(spec.get("kind", ""))
	var source_exists := FileAccess.file_exists(path)
	var header_valid := false
	var header_hex := ""
	if source_exists:
		var source := FileAccess.open(path, FileAccess.READ)
		if source != null:
			var header: PackedByteArray = source.get_buffer(16)
			source.close()
			header_hex = header.hex_encode()
			header_valid = _header_matches(kind, header)
	var import_path := "%s.import" % path
	var import_exists := FileAccess.file_exists(import_path)
	var imported_path := ""
	var imported_exists := false
	if import_exists:
		var import_config := ConfigFile.new()
		if import_config.load(import_path) == OK:
			imported_path = str(import_config.get_value("remap", "path", ""))
			if imported_path == "":
				for remap_key: String in import_config.get_section_keys("remap"):
					if remap_key.begins_with("path."):
						var candidate := str(import_config.get_value("remap", remap_key, ""))
						if FileAccess.file_exists(candidate):
							imported_path = candidate
							break
			imported_exists = imported_path != "" and FileAccess.file_exists(imported_path)
	return {
		"path": path,
		"kind": kind,
		"source_exists": source_exists,
		"header_hex": header_hex,
		"header_valid": header_valid,
		"lfs_pointer": header_hex.begins_with("76657273696f6e2068747470733a2f2f"),
		"import_sidecar_exists": import_exists,
		"imported_path": imported_path,
		"imported_exists": imported_exists,
		"valid": source_exists and header_valid and import_exists and imported_exists,
	}


func _header_matches(kind: String, header: PackedByteArray) -> bool:
	if kind == "png":
		return header.size() >= 8 and header.slice(0, 8) == PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10])
	if kind == "wav":
		return header.size() >= 12 and header.slice(0, 4).get_string_from_ascii() == "RIFF" and header.slice(8, 12).get_string_from_ascii() == "WAVE"
	if kind == "ogg":
		return header.size() >= 4 and header.slice(0, 4).get_string_from_ascii() == "OggS"
	if kind == "mp3":
		if header.size() >= 3 and header.slice(0, 3).get_string_from_ascii() == "ID3":
			return true
		return header.size() >= 2 and header[0] == 0xFF and (header[1] & 0xE0) == 0xE0
	return false


func _load_headless_baseline(environment: Dictionary, baseline_path: String = BASELINE_PATH) -> Dictionary:
	if not FileAccess.file_exists(baseline_path):
		return {"valid": false, "status": "n/a", "reason": "baseline_file_missing", "h_ms": null}
	var file := FileAccess.open(baseline_path, FileAccess.READ)
	if file == null:
		return {"valid": false, "status": "n/a", "reason": "baseline_open_failed", "h_ms": null}
	var parser := JSON.new()
	var parse_error: int = parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		return {"valid": false, "status": "n/a", "reason": "baseline_parse_failed", "h_ms": null}
	var parsed: Variant = parser.data
	if not (parsed is Dictionary):
		return {"valid": false, "status": "n/a", "reason": "baseline_parse_failed", "h_ms": null}
	var baseline: Dictionary = parsed
	var valid := bool(baseline.get("valid", false))
	var current_tip := str(environment.get("tip", ""))
	var baseline_tip := str(baseline.get("tip", ""))
	if current_tip == "" or baseline_tip == "" or current_tip != baseline_tip:
		valid = false
		baseline["reason"] = "baseline_tip_mismatch"
	if not (baseline.get("runs_ms", []) is Array) or (baseline.get("runs_ms", []) as Array).size() != 2:
		valid = false
		baseline["reason"] = "baseline_requires_two_runs"
	baseline["valid"] = valid
	return baseline


func debug_load_headless_baseline(environment: Dictionary, baseline_path: String) -> Dictionary:
	return _load_headless_baseline(environment, baseline_path)


func _resolve_log_path() -> String:
	var arguments: PackedStringArray = OS.get_cmdline_args()
	for index: int in range(arguments.size()):
		var argument := str(arguments[index])
		if argument == "--log-file" and index + 1 < arguments.size():
			return str(arguments[index + 1])
		if argument.begins_with("--log-file="):
			return argument.trim_prefix("--log-file=")
	return ProjectSettings.globalize_path("user://logs/godot.log")


func _fps_mode_label(max_fps: int) -> String:
	if max_fps == 60:
		return "Stable_60_FPS"
	if max_fps == 72:
		return "72_FPS"
	if max_fps <= 0:
		return "uncapped"
	return "%d_FPS" % max_fps


func _vsync_label(mode: int) -> String:
	if mode == DisplayServer.VSYNC_DISABLED:
		return "off"
	if mode == DisplayServer.VSYNC_ADAPTIVE:
		return "adaptive"
	if mode == DisplayServer.VSYNC_MAILBOX:
		return "mailbox"
	return "on"


func _env_enabled(name: String) -> bool:
	var value := OS.get_environment(name).strip_edges().to_lower()
	return value != "" and value != "0" and value != "false" and value != "off" and value != "no"


func _now_usec() -> int:
	return _debug_clock_usec if _debug_clock_enabled else Time.get_ticks_usec()


func _print_human_table(snapshot: Dictionary) -> void:
	var populations: Dictionary = snapshot.get("populations", {})
	var environment: Dictionary = snapshot.get("environment", {})
	var baseline: Dictionary = snapshot.get("headless_baseline", {})
	var decision: Dictionary = snapshot.get("decision", {})
	print("[LiveGate 01/10] verdict=%s reason=%s" % [snapshot.get("verdict", "invalid"), snapshot.get("reason", "")])
	print("[LiveGate 02/10] boundaries=%s" % [",".join(_boundary_order)])
	print("[LiveGate 03/10] measured=cap:%s mode:%s vsync:%s refresh:%.1fHz driver:%s boot_cap:%s" % [environment.get("fps_cap", -1), environment.get("fps_mode", "unknown"), environment.get("vsync", "unknown"), environment.get("refresh_hz", 0.0), environment.get("rendering_driver", "unknown"), (environment.get("boot", {}) as Dictionary).get("fps_cap", -1)])
	print("[LiveGate 04/10] prerequisites=flags:%s assets:%s editor_f5:%s contention_union:%s snapshots:first+summary log:%s" % [environment.get("flags", {}), environment.get("representative_assets_valid", false), environment.get("editor_f5", false), environment.get("contention_count", -1), environment.get("log_path", "")])
	print("[LiveGate 05/10] headless_H=%sms runs=%s valid=%s tip=%s" % [baseline.get("h_ms", "n/a"), baseline.get("runs_ms", []), baseline.get("valid", false), baseline.get("tip", "")])
	_print_population_line(6, "charselect_idle", populations.get("charselect_idle", {}))
	_print_population_line(7, "selection_to_warmup", populations.get("selection_to_warmup", {}))
	_print_population_line(8, "warmup_to_playable", populations.get("warmup_to_playable", {}))
	_print_population_line(9, "battle_first_3s", populations.get("battle_first_3s", {}))
	print("[LiveGate 10/10] loading=%sms limit_H=%sms invalid=%s fail=%s borderline=%s" % [decision.get("loading_total_ms", "n/a"), decision.get("loading_h_limit_ms", "n/a"), decision.get("invalid_reasons", []), decision.get("fail_reasons", []), decision.get("borderline_reasons", [])])


func _print_population_line(row: int, name: String, metrics: Dictionary) -> void:
	print("[LiveGate %02d/10] %s n=%s total=%sms p50=%s p95=%s p99=%s max=%s >50=%s >100=%s >250=%s >500=%s >1s=%s" % [row, name, metrics.get("n", 0), metrics.get("total_ms", 0.0), metrics.get("p50_ms", "n/a"), metrics.get("p95_ms", "n/a"), metrics.get("p99_ms", "n/a"), metrics.get("max_ms", "n/a"), metrics.get("over_50ms", 0), metrics.get("over_100ms", 0), metrics.get("over_250ms", 0), metrics.get("over_500ms", 0), metrics.get("over_1s", 0)])
