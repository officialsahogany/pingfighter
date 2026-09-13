extends SceneTree

const Store := preload("res://scripts/tower_ascent/tower_ascent_run_save_store.gd")
const Codec := preload("res://scripts/tower_ascent/tower_ascent_run_save_codec.gd")
const BinaryGuard := preload("res://scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd")
const Fixture := preload("res://tests/support/tower_ascent_run_save_fixture.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const Selection := preload("res://scripts/core/game_selection_state.gd")
const CoreCatalog := preload("res://scripts/resources/gameplay_core_module_catalog.gd")

var _checks := 0
var _failures: Array[String] = []
var _root := ""
var _serial := 0
var _snapshots := {}
var _fixture := Fixture.new()
var _reverse := ""
var _live_before := ""

class FaultStore:
	extends "res://scripts/tower_ascent/tower_ascent_run_save_store.gd"
	var stop_point := ""
	var fault_error := ERR_FILE_CANT_WRITE
	var corrupt_temporary := false
	var fail_rename := ""
	# Preserve aborted temp files as a crashed process would. Reader/retry must
	# tolerate both partial and completely written but uncommitted orphans.
	func _remove_temporary(_path: String) -> void:
		pass
	func _checkpoint(point: String, temporary: String) -> int:
		if corrupt_temporary and point == "before_verify":
			var file := FileAccess.open(temporary, FileAccess.WRITE)
			file.store_string("[meta]\n")
			file.close()
		return fault_error if point == stop_point else OK
	func _rename(source: String, destination: String) -> int:
		if fail_rename == "rotate" and source == save_path: return ERR_FILE_NO_PERMISSION
		if fail_rename == "promote" and destination == save_path: return ERR_FILE_ALREADY_IN_USE
		return super._rename(source, destination)


func _initialize() -> void:
	_reverse = OS.get_environment("S1_REVERSE")
	_root = OS.get_cache_dir().path_join("tower_s1_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_expect(DirAccess.make_dir_recursive_absolute(_root) == OK, "isolated directory created")
	_live_before = _digest(Store.SAVE_PATH)
	var sentinel := _root + "_outside_sentinel.cfg"
	_write(sentinel, "outside-test-sentinel".to_utf8_buffer())
	var unconfigured := Store.new()
	_expect(not _is_isolated(unconfigured), "NEG isolation catches omitted path injection before any I/O")
	if _reverse == "isolation":
		_expect(_is_isolated(unconfigured), "isolation guard intentionally missing set_save_path")
		_finish(sentinel)
		return
	Flags.debug_set_vertical_slice_enabled(true)
	_snapshots = _fixture.build(_root)
	for failure in _fixture.failures: _expect(false, failure)
	_expect(_snapshots.size() == 4, "three live boundaries plus one legacy settlement codec fixture")
	if _snapshots.size() == 4:
		_verify_roundtrip()
		_verify_types()
		_verify_objects()
		_verify_atomic()
		_verify_corruption()
		_verify_versions_and_semantics()
		_verify_tombstone()
		_verify_limits()
		_verify_session()
		if _reverse.is_empty(): _measure()
	_expect(_digest(Store.SAVE_PATH) == _live_before, "live user save sentinel unchanged")
	_finish(sentinel)


func _fresh(path: String = "", fault: bool = false) -> Object:
	_serial += 1
	var store: Object = FaultStore.new() if fault else Store.new()
	var selected := _root.path_join("save_%d.cfg" % _serial) if path.is_empty() else path
	_expect(store.set_save_path(selected), "set_save_path accepted")
	_expect(_is_isolated(store), "boot path assertion before store I/O")
	return store


func _is_isolated(store: Object) -> bool:
	var path := ProjectSettings.globalize_path(str(store.save_path)).replace("\\", "/").to_lower()
	return path != ProjectSettings.globalize_path(Store.SAVE_PATH).replace("\\", "/").to_lower() and path.begins_with(_root.replace("\\", "/").to_lower() + "/")


func _verify_roundtrip() -> void:
	var before := _failures.size()
	for phase: String in _snapshots:
		var original: Dictionary = _snapshots[phase]
		var store := _fresh()
		_expect(bool(store.save(_fixture.session(original), original).ok), phase + " write commits")
		var loaded: Dictionary = _fresh(store.save_path).load()
		_expect(bool(loaded.found), phase + " new owner reads disk")
		if not loaded.found: continue
		_expect(var_to_bytes(loaded.snapshot) == var_to_bytes(original), phase + " whole snapshot bytes identical")
		_expect(loaded.session == _fixture.session(original), phase + " same-file session")
		loaded.snapshot.run_id = "mutated-memory"
		_expect(str(_fresh(store.save_path).load().snapshot.run_id) == str(original.run_id), phase + " disk does not reuse returned Dictionary")
	_seal("three_boundaries_and_legacy", before, "disk_reopen=4 legacy_is_not_resume_authority=true memory_alias_rejected=true")


func _verify_types() -> void:
	var before := _failures.size()
	var original: Dictionary = _snapshots.NODE_MODAL.duplicate(true)
	var rows: Array[Dictionary] = [{"enraged_roll": 0.12345678901234567, "int64": 9223372036854775806}]
	original.codec_probe = {"rows": rows, "strings": PackedStringArray(["불씨", "끝"]), "vector": Vector2(123.25, -19.75)}
	var text := ConfigFile.new()
	text.set_value("run", "snapshot", original)
	var parsed := ConfigFile.new()
	_expect(parsed.parse(text.encode_to_text()) == OK, "text control parses")
	var text_roundtrip: Dictionary = parsed.get_value("run", "snapshot")
	_expect(var_to_bytes(text_roundtrip) != var_to_bytes(original), "NEG text ConfigFile loses float bits")
	var float_changes := _float_changes(original, text_roundtrip)
	_expect(not float_changes.is_empty(), "NEG ConfigFile changes actual production float bits")
	print("S1_FLOAT_NEGATIVE changed=%d first=%s" % [float_changes.size(), float_changes[0] if not float_changes.is_empty() else "none"])
	var json: Variant = JSON.parse_string(JSON.stringify(original))
	_expect(var_to_bytes(json) != var_to_bytes(original), "NEG JSON loses types/int64")
	_expect(not json.codec_probe.rows.is_typed() and not json.codec_probe.strings is PackedStringArray, "NEG JSON loses typed Array and PackedStringArray")
	_expect(not json.selector_position is Vector2 and typeof(json.codec_probe.rows[0].int64) != TYPE_INT, "NEG JSON loses Vector2 and int64 type")
	var store := _fresh()
	var to_save := original
	if _reverse == "text": to_save = text_roundtrip
	if _reverse == "json": to_save = json
	_expect(bool(store.save(_fixture.session(original), to_save).ok), "type payload commits")
	var loaded: Dictionary = _fresh(store.save_path).load()
	_expect(bool(loaded.found), "type payload reads")
	if loaded.found:
		_expect(var_to_bytes(loaded.snapshot) == var_to_bytes(original), "type payload whole-byte equality")
		_expect(loaded.snapshot.codec_probe.rows.is_typed() and loaded.snapshot.codec_probe.rows.get_typed_builtin() == TYPE_DICTIONARY, "Array[Dictionary] retained")
		_expect(loaded.snapshot.codec_probe.strings is PackedStringArray, "PackedStringArray retained")
		_expect(loaded.snapshot.selector_position is Vector2, "selector_position Vector2 retained")
		_expect(loaded.snapshot.codec_probe.rows[0].int64 == 9223372036854775806, "64-bit integer retained")
		_expect(var_to_bytes(loaded.snapshot.codec_probe.rows[0].enraged_roll) == var_to_bytes(original.codec_probe.rows[0].enraged_roll), "floating-point bits retained")
	_seal("type_fidelity", before, "text_equal=false json_equal=false binary_equal=true")


func _verify_objects() -> void:
	var before := _failures.size()
	var snapshot: Dictionary = _snapshots.NODE_MODAL.duplicate(true)
	# The unsafe control decodes ONLY this locally constructed harmless Resource.
	# No disk/externally supplied input is ever sent to the object-enabled API.
	var harmless := Resource.new()
	harmless.resource_name = "s1_harmless_local_control"
	snapshot.object_probe = harmless
	var malicious_wire := var_to_bytes_with_objects(snapshot)
	var path := _raw_envelope(snapshot, malicious_wire)
	var read: Dictionary = _fresh(path).load()
	_expect(not read.found, "Object-bearing disk payload rejected")
	var unsafe: Variant = bytes_to_var_with_objects(malicious_wire)
	var materialized := unsafe is Dictionary and unsafe.get("object_probe") is Resource
	_expect(materialized, "NEG unsafe local control materializes Resource")
	if _reverse == "objects": _expect(not materialized, "object-enabled reader intentionally violates contract")
	var plain_id := var_to_bytes(snapshot)
	_expect(not BinaryGuard.new().inspect(plain_id).ok, "Object-as-ID also rejected before decode")
	var typed_objects: Array[Resource] = []
	_expect(not BinaryGuard.new().inspect(var_to_bytes(typed_objects)).ok, "empty typed Object array rejected")
	_expect(not _fresh().save(_fixture.session(snapshot), snapshot).ok, "Object rejected on write")
	var config_object_path := _root.path_join("object_config.cfg")
	_write(config_object_path, '[meta]\nrun_id=Object(Resource,"resource_name":"bad")\n'.to_utf8_buffer())
	_expect(not _fresh(config_object_path).load().found, "ConfigFile object expression rejected before parser")
	_seal("object_refusal", before, "safe_disk_rejected=true unsafe_local_materialized=true")


func _verify_atomic() -> void:
	var before := _failures.size()
	var original: Dictionary = _snapshots.NODE_MODAL
	for point: String in ["during_write", "before_verify", "before_rotate", "before_promote", "corrupt_tmp", "rotate", "promote"]:
		var store := _fresh("", true)
		_expect(store.save(_fixture.session(original), original).ok, point + " seed gen1")
		_expect(store.save(_fixture.session(original), original).ok, point + " seed gen2")
		var latest: PackedByteArray = FileAccess.get_file_as_bytes(store.save_path)
		store.stop_point = point
		store.corrupt_temporary = point == "corrupt_tmp"
		store.fail_rename = point if point in ["rotate", "promote"] else ""
		var failure: Dictionary = store.save(_fixture.session(original), original)
		_expect(_has_orphan(str(store.save_path)), point + " abandoned temporary remains on disk")
		if _reverse == "generation": store.set("_generation", 3)
		_expect(not failure.ok and store.is_dirty() and store.get_generation() == 2, point + " failure keeps dirty and generation2")
		var survivor: Dictionary = _fresh(store.save_path).load()
		_expect(survivor.found and survivor.generation == 2, point + " latest complete generation survives")
		var current_bytes := FileAccess.get_file_as_bytes(store.save_path) if FileAccess.file_exists(store.save_path) else FileAccess.get_file_as_bytes(store.save_path + Store.BACKUP_SUFFIX)
		_expect(current_bytes == latest, point + " latest never overwritten by older backup")
		store.stop_point = ""
		store.corrupt_temporary = false
		store.fail_rename = ""
		_expect(store.retry().ok and store.get_generation() == 3 and not store.is_dirty(), point + " retry increments once")
		print("S1_ATOMIC point=%s failure_generation=%d survivor=%d retry=%d" % [point, failure.generation, survivor.get("generation", -1), store.get_generation()])
	# A new slot interrupted before its first commit must remain 'no save'.
	var first := _fresh("", true)
	first.stop_point = "during_write"
	_expect(not first.save(_fixture.session(original), original).ok and first.get_generation() == 0, "first interrupted write stays generation0")
	_expect(_has_orphan(str(first.save_path)), "partial first-generation orphan remains on disk")
	_expect(not _fresh(first.save_path).load().found, "uncommitted temp is never promoted by reader")
	_seal("atomic_generation", before, "fault_points=7 latest_survives=true retry_plus_one=true")


func _verify_corruption() -> void:
	var before := _failures.size()
	var original: Dictionary = _snapshots.NODE_MODAL
	for corruption: String in ["bom", "truncated", "syntax", "checksum", "missing_field", "backup_only", "both", "primary_only"]:
		var store := _fresh()
		_expect(store.save(_fixture.session(original), original).ok, "corruption gen1")
		_expect(store.save(_fixture.session(original), original).ok, "corruption gen2")
		var primary: PackedByteArray = FileAccess.get_file_as_bytes(store.save_path)
		var backup: PackedByteArray = FileAccess.get_file_as_bytes(store.save_path + Store.BACKUP_SUFFIX)
		match corruption:
			"bom": _write(store.save_path, PackedByteArray([0xEF, 0xBB, 0xBF]) + primary)
			"truncated": _write(store.save_path, primary.slice(0, primary.size() / 2))
			"syntax": _write(store.save_path, "[meta\ngeneration=2\n".to_utf8_buffer())
			"checksum": _mutate_config(store.save_path, "meta", "payload_sha256", "0".repeat(64), false)
			"missing_field": _write(store.save_path, "[meta]\ngeneration=2\n".to_utf8_buffer())
			"backup_only": _write(store.save_path + Store.BACKUP_SUFFIX, "broken".to_utf8_buffer())
			"both":
				_write(store.save_path, "broken".to_utf8_buffer())
				_write(store.save_path + Store.BACKUP_SUFFIX, "broken".to_utf8_buffer())
			"primary_only":
				_remove(store.save_path + Store.BACKUP_SUFFIX)
				_write(store.save_path, "broken".to_utf8_buffer())
		if _reverse == "backup" and corruption == "truncated": _remove(store.save_path + Store.BACKUP_SUFFIX)
		var loaded: Dictionary = _fresh(store.save_path).load()
		var expect_found := corruption not in ["both", "primary_only"]
		_expect(loaded.found == expect_found, corruption + " fallback outcome")
		if loaded.found:
			var expected_generation := 2 if corruption in ["bom", "backup_only"] else 1
			_expect(loaded.generation == expected_generation and var_to_bytes(loaded.snapshot) == var_to_bytes(original), corruption + " whole validated generation")
		if corruption == "truncated" and loaded.found:
			_expect(FileAccess.get_file_as_bytes(store.save_path + Store.BACKUP_SUFFIX) == backup, "corrupt primary never becomes backup")
		print("S1_CORRUPTION kind=%s found=%s generation=%d reason=%s" % [corruption, loaded.found, loaded.get("generation", -1), loaded.reason])
	# Exercise save() directly over corruption, before load() could quarantine it.
	var direct := _fresh()
	direct.save(_fixture.session(original), original)
	direct.save(_fixture.session(original), original)
	var valid_backup := FileAccess.get_file_as_bytes(direct.save_path + Store.BACKUP_SUFFIX)
	_write(direct.save_path, "corrupt".to_utf8_buffer())
	_expect(direct.save(_fixture.session(original), original).ok, "direct retry over corrupt primary")
	_expect(FileAccess.get_file_as_bytes(direct.save_path + Store.BACKUP_SUFFIX) == valid_backup, "direct save preserves validated backup")
	_seal("corruption_fallback", before, "cases=8 corrupt_backup_promotion=false")


func _verify_versions_and_semantics() -> void:
	var before := _failures.size()
	var original: Dictionary = _snapshots.NODE_MODAL
	var legacy_map := original.duplicate(true)
	legacy_map.map_generator_version = "tower_map_v19_question_event_pool"
	_expect(_fresh(_raw_envelope(legacy_map, var_to_bytes(legacy_map))).load().found, "Flow legacy generator allowlist admitted")
	var flow_source := FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_snapshot_progress.gd")
	var generator_start := flow_source.find('if str(snapshot.get("map_generator_version", "")) not in [')
	_expect(generator_start >= 0, "Flow generator allowlist located")
	var allowlist := flow_source.substr(generator_start, flow_source.find("]:", generator_start) - generator_start)
	_expect(allowlist.count('"tower_map_') == 1 and allowlist.contains('"tower_map_v19_question_event_pool"') and allowlist.contains("MAP_GENERATOR_VERSION"), "disk generator admission matches production restore allowlist")
	for schema in [12, 11, 10, 9, 8, 7, 13]:
		var snapshot := original.duplicate(true)
		snapshot.schema_version = schema
		var path := _raw_envelope(snapshot, var_to_bytes(snapshot))
		var loaded: Dictionary = _fresh(path).load()
		_expect(loaded.found == (schema in [8, 9, 10, 11, 12]), "schema policy %d" % schema)
		print("S1_VERSION schema=%d found=%s" % [schema, loaded.found])
	for field in ["disk_format_version", "codec_version", "engine_version", "snapshot_schema_version"]:
		var store := _fresh()
		store.save(_fixture.session(original), original)
		_mutate_config(store.save_path, "meta", field, "0.0.0.foreign" if field == "engine_version" else 999, true)
		_expect(not _fresh(store.save_path).load().found, field + " mismatch rejects")
	for defect in ["phase", "targets", "map_version", "session_mix", "node", "empty", "missing_phase"]:
		var snapshot := original.duplicate(true)
		match defect:
			"phase": snapshot.phase = 2
			"targets": snapshot.route_target_ids = []
			"map_version": snapshot.map_generator_version = "unknown_generator"
			"node": snapshot.current_node_id = "absent"
			"empty": snapshot = {"schema_version": 12, "run_id": "s1-run", "map_seed": original.map_seed}
			"missing_phase": snapshot.erase("phase")
		var path := _raw_envelope(snapshot, var_to_bytes(snapshot))
		if defect == "session_mix": _mutate_config(path, "session", "tower_map_seed", 777, true)
		_expect(not _fresh(path).load().found, "semantic defect rejects " + defect)
	_seal("versions_semantics", before, "schemas=8,9,10,11,12 reject=7,13 incompatible=4 semantic_negative=7")


func _verify_tombstone() -> void:
	var before := _failures.size()
	var original: Dictionary = _snapshots.NODE_MODAL
	var store := _fresh()
	store.save(_fixture.session(original), original)
	store.save(_fixture.session(original), original)
	var backup := FileAccess.get_file_as_bytes(store.save_path + Store.BACKUP_SUFFIX)
	var observer := _fresh(store.save_path)
	_expect(observer.load().found, "second owner sees live generation")
	_expect(not store.delete("wrong-run").ok, "delete wrong run rejected")
	var deleted: Dictionary = store.delete(str(original.run_id))
	_expect(deleted.ok and store.get_generation() == 3 and not store.is_dirty(), "tombstone commits generation3")
	if _reverse == "tombstone": _remove(store.save_path + Store.TOMBSTONE_SUFFIX)
	_expect(not store.load().found and not observer.load().found, "both memory owners observe deletion")
	_remove(store.save_path)
	_write(store.save_path + Store.BACKUP_SUFFIX, backup)
	_expect(not _fresh(store.save_path).load().found, "backup cannot resurrect after primary disappears")
	_expect(not store.save(_fixture.session(original), original).ok, "deleted run cannot be saved again")
	var next := original.duplicate(true)
	next.run_id = "s1-next-run"
	_expect(store.save(_fixture.session(next), next).ok and store.get_generation() == 4, "new run follows durable barrier")
	_expect(_fresh(store.save_path).load().snapshot.run_id == next.run_id, "new run reads")
	_write(store.save_path, "corrupt next run".to_utf8_buffer())
	_expect(not _fresh(store.save_path).load().found, "older discarded backup remains revoked after new-run corruption")
	var failure_store := _fresh("", true)
	failure_store.save(_fixture.session(original), original)
	failure_store.stop_point = "before_promote"
	_expect(not failure_store.delete(str(original.run_id)).ok and failure_store.is_dirty() and failure_store.get_generation() == 1, "failed tombstone not reported deleted")
	_expect(_fresh(failure_store.save_path).load().found, "failed first tombstone leaves live snapshot")
	failure_store.stop_point = ""
	_expect(failure_store.retry().ok and not _fresh(failure_store.save_path).load().found, "tombstone retry applies whole discard")
	_seal("tombstone", before, "primary_backup_memory_revoked=true failed_delete_retry=true")


func _verify_limits() -> void:
	var before := _failures.size()
	var nested: Variant = 1
	for _index in range(BinaryGuard.MAX_DEPTH + 2): nested = [nested]
	var snapshot: Dictionary = _snapshots.NODE_MODAL.duplicate(true)
	snapshot.deep = nested
	var guard := BinaryGuard.new().inspect(var_to_bytes(snapshot))
	_expect(not guard.ok, "wire depth rejected before decode")
	_expect(not _fresh(_raw_envelope(snapshot, var_to_bytes(snapshot))).load().found, "deep disk payload rejects")
	_expect(not _fresh().save(_fixture.session(snapshot), snapshot).ok, "deep write rejects before encoding")
	var huge := PackedByteArray()
	huge.resize(BinaryGuard.MAX_PAYLOAD_BYTES + 1)
	_expect(not BinaryGuard.new().inspect(huge).ok, "wire byte cap")
	var bad_count := PackedByteArray([28, 0, 0, 0, 255, 255, 255, 127])
	_expect(not BinaryGuard.new().inspect(bad_count).ok, "array allocation count rejected")
	var trailing := var_to_bytes({"a": 1}) + PackedByteArray([0, 0, 0, 0])
	_expect(not BinaryGuard.new().inspect(trailing).ok, "trailing binary rejected")
	_seal("limits", before, "bytes=1048576 depth=32 values=100000 before_decode=true")


func _verify_session() -> void:
	var before := _failures.size()
	var selection := Selection.new()
	_expect(CoreCatalog.MODULES.get("tower_ascent_run_save_store", {}).get("path") == "res://scripts/tower_ascent/tower_ascent_run_save_store.gd", "lazy catalog registration")
	for uid: String in ["uid://c1s1store26", "uid://c1s1codec26", "uid://c1s1binary26", "uid://c1s1seal26", "uid://c1s1fixture26"]:
		_expect(ResourceUID.id_to_text(ResourceUID.text_to_id(uid)) == uid, "canonical script UID " + uid)
	selection.debug_set_tower_map_seed(int(_snapshots.NODE_MODAL.map_seed))
	selection.skip_battle_logo_once = true
	selection.set("_character_prologue_entry_requested", true)
	selection.set("_tower_start_card_entry_requested", true)
	selection.set("_pending_online_match_request", {"role": "host"})
	selection.set("_online_match_skip_logo_armed", true)
	var chosen: Dictionary = selection.get_selection()
	chosen.skip_battle_logo_once = true
	# GameSelectionState.set_stage has a minimum, no fixed maximum. Disk I/O
	# must not introduce its own stage limit as future policy.
	var high_stage := chosen.duplicate(true)
	high_stage.stage_id = 12
	_expect(not Codec.select_session(high_stage).is_empty(), "selection owner stage range preserved")
	high_stage.stage_id = 0
	_expect(Codec.select_session(high_stage).is_empty(), "NEG stage zero rejects")
	var store := _fresh()
	_expect(store.save(chosen, _snapshots.NODE_MODAL).ok, "actual selection whitelist saves")
	var loaded: Dictionary = _fresh(store.save_path).load()
	_expect(loaded.found and loaded.session.size() == 10, "exact ten persisted session fields")
	if loaded.found:
		for field in ["online_match_pending", "skip_battle_logo_once", "_character_prologue_entry_requested", "_tower_start_card_entry_requested", "_pending_online_match_request", "_online_match_skip_logo_armed"]:
			_expect(not loaded.session.has(field), "consumed field excluded " + field)
	_expect(selection.skip_battle_logo_once and selection.peek_character_prologue_entry_request() and selection.peek_tower_start_card_entry_request() and selection.has_pending_online_match_request(), "store does not consume selection flags")
	selection.free()
	_seal("session", before, "whitelist=10 consumed_excluded=true owner_unchanged=true")


func _measure() -> void:
	var before := _failures.size()
	var early: Dictionary = _snapshots.NODE_MODAL
	var late := _fixture.late_snapshot(4)
	var stress := _fixture.late_snapshot(32)
	for failure in _fixture.failures: _expect(false, failure)
	for sample in [{"name": "early", "data": early}, {"name": "late_route", "data": late}, {"name": "late_history_stress", "data": stress}]:
		var snapshot: Dictionary = sample.data
		var store := _fresh()
		var times: Array[float] = []
		var result := {}
		for _iteration in range(7):
			var start := Time.get_ticks_usec()
			result = store.save(_fixture.session(snapshot), snapshot)
			times.append(float(Time.get_ticks_usec() - start) / 1000.0)
			_expect(result.ok, str(sample.name) + " measured real disk commit")
		times.sort()
		var wire := var_to_bytes(snapshot)
		var guard := BinaryGuard.new().inspect(wire)
		print("S1_MEASURE sample=%s payload_bytes=%d base64_bytes=%d file_bytes=%d depth=%d values=%d completed=%d routes=%d ember_history=%d n=7 min_ms=%.3f median_ms=%.3f max_ms=%.3f performance_accepted=false" % [sample.name, wire.size(), Marshalls.raw_to_base64(wire).length(), result.get("file_bytes", 0), guard.depth, guard.values, snapshot.completed_nodes.size(), snapshot.route_history.size(), snapshot.run_state.ember_history.size(), times[0], times[3], times[6]])
		if sample.name == "late_route":
			var example_path := OS.get_environment("S1_EXAMPLE_PATH")
			if not example_path.is_empty(): _write(example_path, FileAccess.get_file_as_bytes(store.save_path))
	_seal("measurement", before, "real_disk_commits=21 performance_accepted=false")


func _raw_envelope(snapshot: Dictionary, payload: PackedByteArray) -> String:
	var original: Dictionary = _snapshots.NODE_MODAL
	var encoded := Codec.new().encode(_fixture.session(original), original, 1)
	_expect(encoded.ok, "valid envelope fixture")
	var config := ConfigFile.new()
	config.parse(encoded.bytes.get_string_from_utf8())
	config.set_value("run", "payload", Marshalls.raw_to_base64(payload))
	config.set_value("meta", "snapshot_schema_version", int(snapshot.get("schema_version", 11)))
	config.set_value("meta", "run_id", str(snapshot.get("run_id", "s1-run")))
	config.set_value("meta", "payload_sha256", Codec.sha256(payload))
	_rehash(config)
	_serial += 1
	var path := _root.path_join("raw_%d.cfg" % _serial)
	_write(path, config.encode_to_text().to_utf8_buffer())
	return path


func _mutate_config(path: String, section: String, key: String, value: Variant, rehash: bool) -> void:
	var config := ConfigFile.new()
	_expect(config.load(path) == OK, "fixture ConfigFile reads")
	config.set_value(section, key, value)
	if rehash: _rehash(config)
	_write(path, config.encode_to_text().to_utf8_buffer())


func _rehash(config: ConfigFile) -> void:
	var meta := {}
	var session := {}
	for key in config.get_section_keys("meta"): meta[key] = config.get_value("meta", key)
	for key in config.get_section_keys("session"): session[key] = config.get_value("session", key)
	config.set_value("meta", "envelope_sha256", Codec.envelope_hash(meta, session))


func _write(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	_expect(file != null, "fixture file opens " + path.get_file())
	if file != null:
		file.store_buffer(bytes)
		file.flush()
		file.close()


func _remove(path: String) -> void:
	_expect(path.begins_with(_root), "fixture removal confined to own root")
	if FileAccess.file_exists(path): _expect(DirAccess.remove_absolute(path) == OK, "fixture file removed")


func _digest(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "absent"


func _has_orphan(path: String) -> bool:
	for filename in DirAccess.get_files_at(path.get_base_dir()):
		if filename.begins_with(path.get_file() + ".tmp."): return true
	return false


func _float_changes(original: Variant, recovered: Variant, path: String = "snapshot") -> Array[String]:
	var changed: Array[String] = []
	if typeof(original) == TYPE_FLOAT and typeof(recovered) == TYPE_FLOAT:
		if var_to_bytes(original) != var_to_bytes(recovered): changed.append(path)
	elif original is Dictionary and recovered is Dictionary:
		for key: Variant in original:
			if recovered.has(key): changed.append_array(_float_changes(original[key], recovered[key], path + "." + str(key)))
	elif original is Array and recovered is Array and original.size() == recovered.size():
		for index in range(original.size()): changed.append_array(_float_changes(original[index], recovered[index], "%s[%d]" % [path, index]))
	return changed


func _seal(name: String, before: int, details: String) -> void:
	print("S1_SEAL name=%s added_failures=%d %s" % [name, _failures.size() - before, details])


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if not condition: _failures.append(message)


func _finish(sentinel: String) -> void:
	_expect(FileAccess.get_file_as_string(sentinel) == "outside-test-sentinel", "outside test sentinel unchanged")
	_expect(_checks > (3 if _reverse == "isolation" else 100), "non-vacuous seal")
	Flags.debug_clear_vertical_slice_override()
	print("S1_SAVE_STORE checks=%d failures=%d failure_array=%s reverse=%s root=%s" % [_checks, _failures.size(), JSON.stringify(_failures), _reverse, _root])
	for failure in _failures: push_error(failure)
	if _failures.is_empty(): print("tower_ascent_run_save_store_smoke: ok")
	quit(0 if _failures.is_empty() else 1)
