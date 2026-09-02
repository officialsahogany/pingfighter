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

const VERSION := 1
const FRAME_CAPACITY := 32_768
const TOP_FRAME_COUNT := 8
const ACTIVE_LABEL_COUNT := 3
const POPULATION_COUNT := 5
const NO_POPULATION := 255

const POP_IDLE := 0
const POP_SELECTION_TO_WARMUP := 1
const POP_WARMUP_TO_PLAYABLE := 2
const POP_PLAYABLE_TO_SCORE := 3
const POP_BATTLE_FIRST_3S := 4

const POPULATION_NAMES := [
	"charselect_idle",
	"selection_to_warmup",
	"warmup_to_playable",
	"playable_to_first_score",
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

const PERF_LOG_ENV := "PINGFIGHTER_BATTLE_PERF_LOG"
const PERF_LOG_FLAG_PATH := "res://battle_perf_log.flag"
const PERF_SAMPLES_FLAG_PATH := "res://battle_perf_samples.flag"
const DROP_BOUNDARY_FIXTURE_ENV := "STUTTER_L_DROP_BOUNDARY"
const BASELINE_PATH := "res://.tmp/live_gate_headless_baseline.json"
const PROCESS_PROBE_PATH := "res://tools/capture_live_gate_processes.ps1"
const REPRESENTATIVE_ASSETS := [
	{
		"path": "res://assets/sprites/characters/smasher/smasher_subculture_idle_sheet.png",
		"kind": "png",
	},
	{"path": "res://assets/bgm/stage1bgm.mp3", "kind": "mp3"},
	{"path": "res://assets/sounds/stagestart_godot_short.wav", "kind": "wav"},
]

var _active := false
var _summary_emitted := false
var _debug_clock_enabled := false
var _debug_clock_usec: int = 0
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

var _top_delta_usec := PackedInt32Array()
var _top_label_0 := PackedStringArray()
var _top_label_1 := PackedStringArray()
var _top_label_2 := PackedStringArray()
var _top_label_usec_0 := PackedInt32Array()
var _top_label_usec_1 := PackedInt32Array()
var _top_label_usec_2 := PackedInt32Array()

var _current_population := NO_POPULATION
var _skip_next_idle_frame := false
var _battle_first3_elapsed_usec: int = 0
var _idle_transition_excluded_usec: int = 0
var _idle_transition_excluded_labels: Array = []

var _boundaries: Dictionary = {}
var _boundary_order := PackedStringArray()
var _collection_invalid_reasons: Array[String] = []
var _first_frame_samples: Dictionary = {}
var _environment: Dictionary = {}
var _headless_baseline: Dictionary = {}
var _last_snapshot: Dictionary = {}


func _ready() -> void:
	if not _is_requested():
		return
	_begin_collection()
	_environment = _capture_environment()
	_headless_baseline = _load_headless_baseline(_environment)


func _exit_tree() -> void:
	if _active and not _summary_emitted:
		emit_summary("session_exit")


func is_active() -> bool:
	return _active


func observe_process_frame_usec(delta_usec: int) -> void:
	if not _active or _summary_emitted or delta_usec <= 0:
		return
	if _debug_clock_enabled:
		_debug_clock_usec += delta_usec
	_close_open_frame()
	_open_frame = true
	_open_delta_usec = delta_usec
	_open_population = _current_population
	_open_first3 = false
	_open_excluded_idle_transition = false
	_clear_open_labels()
	if _current_population == POP_IDLE and _skip_next_idle_frame:
		_open_population = NO_POPULATION
		_open_excluded_idle_transition = true
		_skip_next_idle_frame = false
	elif _current_population == POP_PLAYABLE_TO_SCORE:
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
	match boundary_name:
		"charselect_idle_begin":
			_current_population = POP_IDLE
			_skip_next_idle_frame = true
		"selection_confirm":
			_current_population = POP_SELECTION_TO_WARMUP
		"boot_warmup_finished":
			_current_population = POP_WARMUP_TO_PLAYABLE
		"battle_playable":
			_current_population = POP_PLAYABLE_TO_SCORE
			_battle_first3_elapsed_usec = 0
			# The physics owner publishes this boundary inside the first playable
			# frame, after that frame's process delta was opened. Reassign it so
			# the first playable frame is not lost from the 3-second population.
			if _open_frame:
				_open_population = POP_PLAYABLE_TO_SCORE
				_open_first3 = true
		"first_score":
			if is_inside_tree():
				call_deferred("emit_summary", "first_score")


func emit_summary(reason: String = "manual") -> Dictionary:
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
		"idle_transition_excluded": {
			"delta_ms": float(_idle_transition_excluded_usec) / 1000.0,
			"labels": _idle_transition_excluded_labels,
		},
		"first_frame_samples": _first_frame_samples,
		"environment": effective_environment,
		"headless_baseline": _headless_baseline,
	}
	_summary_emitted = true
	_print_human_table(_last_snapshot)
	print("__LIVE_GATE_JSON=", JSON.stringify(_last_snapshot))
	return _last_snapshot


func debug_begin(environment: Dictionary, headless_baseline: Dictionary) -> void:
	_begin_collection()
	_debug_clock_enabled = true
	_debug_clock_usec = 0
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
		"idle_transition_excluded": {
			"delta_ms": float(_idle_transition_excluded_usec) / 1000.0,
			"labels": _idle_transition_excluded_labels,
		},
		"first_frame_samples": _first_frame_samples,
		"environment": effective_environment,
		"headless_baseline": _headless_baseline,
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
	_headless_baseline.clear()


func _begin_collection() -> void:
	_active = true
	_summary_emitted = false
	_frame_count = 0
	_frame_overflow = false
	_open_frame = false
	_current_population = NO_POPULATION
	_skip_next_idle_frame = false
	_battle_first3_elapsed_usec = 0
	_idle_transition_excluded_usec = 0
	_idle_transition_excluded_labels.clear()
	_boundaries.clear()
	_boundary_order.clear()
	_collection_invalid_reasons.clear()
	_first_frame_samples.clear()
	_last_snapshot.clear()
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
		if population >= 0 and population < POP_BATTLE_FIRST_3S:
			values_by_population[population].append(_frame_delta_usec[index])
		if _frame_first3[index] == 1:
			values_by_population[POP_BATTLE_FIRST_3S].append(_frame_delta_usec[index])
	var result: Dictionary = {}
	for population: int in range(POPULATION_COUNT):
		var metrics: Dictionary = LiveGateEvaluator.build_metrics(values_by_population[population])
		metrics["top_frames"] = _build_top_frames(population)
		result[POPULATION_NAMES[population]] = metrics
	return result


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
	return FileAccess.file_exists(PERF_LOG_FLAG_PATH) or _env_enabled(PERF_LOG_ENV)


func _capture_environment() -> Dictionary:
	var display_name := DisplayServer.get_name()
	var rendering_driver := "unknown"
	if OS.has_method("get_current_rendering_driver_name"):
		rendering_driver = str(OS.call("get_current_rendering_driver_name"))
	var max_fps: int = int(Engine.get("max_fps"))
	var screen_index: int = DisplayServer.SCREEN_OF_MAIN_WINDOW
	var refresh_hz: float = DisplayServer.screen_get_refresh_rate(screen_index)
	var vsync_mode: int = int(DisplayServer.window_get_vsync_mode())
	var log_path: String = _resolve_log_path()
	var flags := {
		"battle_perf_log": FileAccess.file_exists(PERF_LOG_FLAG_PATH),
		"battle_perf_samples": FileAccess.file_exists(PERF_SAMPLES_FLAG_PATH),
	}
	var asset_checks: Array = []
	var assets_valid := true
	for asset_spec: Dictionary in REPRESENTATIVE_ASSETS:
		var check: Dictionary = _check_representative_asset(asset_spec)
		asset_checks.append(check)
		assets_valid = assets_valid and bool(check.get("valid", false))
	var process_probe: Dictionary = _capture_process_snapshot(log_path)
	var environment := {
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
		"representative_assets": asset_checks,
		"representative_assets_valid": assets_valid,
		"log_path": log_path,
		"project_path": ProjectSettings.globalize_path("res://"),
		"tip": str(process_probe.get("tip", "")),
		"editor_f5": bool(process_probe.get("editor_f5", false)),
		"contention_count": int(process_probe.get("contention_count", -1)),
		"godot_processes": process_probe.get("processes", []),
		"process_probe_exit": int(process_probe.get("exit_code", -1)),
		"invalid_reasons": [],
	}
	var invalid_reasons: Array = environment["invalid_reasons"]
	if bool(environment["headless"]):
		invalid_reasons.append("headless_not_live_f5")
	if rendering_driver.to_lower().find("vulkan") < 0:
		invalid_reasons.append("rendering_driver_not_vulkan")
	if max_fps != 72:
		invalid_reasons.append("fps_cap_not_72")
	if refresh_hz > 0.0 and refresh_hz < 72.0:
		invalid_reasons.append("refresh_under_72hz")
	if not bool(flags["battle_perf_log"]) or not bool(flags["battle_perf_samples"]):
		invalid_reasons.append("battle_perf_flags_missing")
	if not assets_valid:
		invalid_reasons.append("lfs_or_import_invalid")
	if int(process_probe.get("exit_code", -1)) != 0:
		invalid_reasons.append("godot_process_probe_failed")
	elif not bool(process_probe.get("editor_f5", false)):
		invalid_reasons.append("not_editor_f5_child")
	if int(process_probe.get("contention_count", -1)) != 0:
		invalid_reasons.append("companion_godot_contention")
	return environment


func _capture_process_snapshot(log_path: String) -> Dictionary:
	var helper_path: String = ProjectSettings.globalize_path(PROCESS_PROBE_PATH)
	if not FileAccess.file_exists(PROCESS_PROBE_PATH):
		return {"exit_code": ERR_FILE_NOT_FOUND, "processes": []}
	var output: Array = []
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
		log_path,
	])
	var exit_code: int = OS.execute("powershell.exe", arguments, output, true, false)
	if exit_code != 0:
		return {"exit_code": exit_code, "processes": [], "raw": "\n".join(output)}
	var parsed: Variant = JSON.parse_string("\n".join(output).strip_edges())
	if not (parsed is Dictionary):
		return {"exit_code": ERR_PARSE_ERROR, "processes": [], "raw": "\n".join(output)}
	var result: Dictionary = parsed
	result["exit_code"] = exit_code
	return result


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
	if kind == "mp3":
		if header.size() >= 3 and header.slice(0, 3).get_string_from_ascii() == "ID3":
			return true
		return header.size() >= 2 and header[0] == 0xFF and (header[1] & 0xE0) == 0xE0
	return false


func _load_headless_baseline(environment: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(BASELINE_PATH):
		return {"valid": false, "status": "n/a", "reason": "baseline_file_missing", "h_ms": null}
	var file := FileAccess.open(BASELINE_PATH, FileAccess.READ)
	if file == null:
		return {"valid": false, "status": "n/a", "reason": "baseline_open_failed", "h_ms": null}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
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
	print("[LiveGate 03/10] display=cap:%s mode:%s vsync:%s refresh:%.1fHz driver:%s" % [environment.get("fps_cap", -1), environment.get("fps_mode", "unknown"), environment.get("vsync", "unknown"), environment.get("refresh_hz", 0.0), environment.get("rendering_driver", "unknown")])
	print("[LiveGate 04/10] prerequisites=flags:%s lfs_import:%s editor_f5:%s contention:%s log:%s" % [environment.get("flags", {}), environment.get("representative_assets_valid", false), environment.get("editor_f5", false), environment.get("contention_count", -1), environment.get("log_path", "")])
	print("[LiveGate 05/10] headless_H=%sms runs=%s valid=%s tip=%s" % [baseline.get("h_ms", "n/a"), baseline.get("runs_ms", []), baseline.get("valid", false), baseline.get("tip", "")])
	_print_population_line(6, "charselect_idle", populations.get("charselect_idle", {}))
	_print_population_line(7, "selection_to_warmup", populations.get("selection_to_warmup", {}))
	_print_population_line(8, "warmup_to_playable", populations.get("warmup_to_playable", {}))
	_print_population_line(9, "battle_first_3s", populations.get("battle_first_3s", {}))
	print("[LiveGate 10/10] loading=%sms limit_H=%sms invalid=%s fail=%s borderline=%s" % [decision.get("loading_total_ms", "n/a"), decision.get("loading_h_limit_ms", "n/a"), decision.get("invalid_reasons", []), decision.get("fail_reasons", []), decision.get("borderline_reasons", [])])


func _print_population_line(row: int, name: String, metrics: Dictionary) -> void:
	print("[LiveGate %02d/10] %s n=%s total=%sms p50=%s p95=%s p99=%s max=%s >50=%s >100=%s >250=%s >500=%s >1s=%s" % [row, name, metrics.get("n", 0), metrics.get("total_ms", 0.0), metrics.get("p50_ms", "n/a"), metrics.get("p95_ms", "n/a"), metrics.get("p99_ms", "n/a"), metrics.get("max_ms", "n/a"), metrics.get("over_50ms", 0), metrics.get("over_100ms", 0), metrics.get("over_250ms", 0), metrics.get("over_500ms", 0), metrics.get("over_1s", 0)])
