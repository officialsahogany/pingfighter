extends RefCounted

const BinaryGuard := preload("res://scripts/tower_ascent/tower_ascent_run_save_binary_guard.gd")
const RunState := preload("res://scripts/tower_ascent/tower_ascent_run_state.gd")
const MapGenerator := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const PlazaCodec := preload("res://scripts/plaza/plaza_save_config_codec.gd")
const Settlement := preload("res://scripts/tower_ascent/tower_ascent_settlement_state.gd")
const Ending := preload("res://scripts/tower_ascent/tower_ascent_ending_state.gd")
const Gauntlet := preload("res://scripts/tower_ascent/tower_ascent_gauntlet_state.gd")
const EventNode := preload("res://scripts/tower_ascent/tower_ascent_scripted_event_node.gd")
const CombatCheckpoint := preload("res://scripts/tower_ascent/tower_combat_checkpoint.gd")

const DISK_FORMAT_VERSION := 1
const CODEC_VERSION := 1
const MAX_FILE_BYTES := 1500000
const MAX_TEXT_FIELD := 512
const SESSION_TYPES := {
	"character_id": TYPE_STRING, "runtime_character_id": TYPE_STRING,
	"character_name": TYPE_STRING, "league_mode": TYPE_STRING, "stage_id": TYPE_INT,
	"stage1_boss_variant": TYPE_STRING, "stage1_boss_variant_explicit": TYPE_BOOL,
	"stage_boss_variant": TYPE_STRING, "tower_map_seed": TYPE_INT,
	"tower_map_seed_available": TYPE_BOOL,
}
const META_TYPES := {
	"disk_format_version": TYPE_INT, "snapshot_schema_version": TYPE_INT,
	"codec_version": TYPE_INT, "engine_version": TYPE_STRING, "run_id": TYPE_STRING,
	"generation": TYPE_INT, "payload_sha256": TYPE_STRING, "saved_at_utc": TYPE_STRING,
	"kind": TYPE_STRING, "envelope_sha256": TYPE_STRING,
}
const SNAPSHOT_TYPES := {
	"schema_version": TYPE_INT, "run_id": TYPE_STRING, "map_graph": TYPE_DICTIONARY,
	"run_state": TYPE_DICTIONARY, "run_progress": TYPE_DICTIONARY,
	"map_generator_version": TYPE_STRING, "map_graph_storage": TYPE_STRING,
	"map_seed": TYPE_INT, "current_node_id": TYPE_STRING, "phase": TYPE_INT,
	"stable_boundary": TYPE_BOOL, "pending_rewards": TYPE_ARRAY,
	"route_source_node_id": TYPE_STRING, "route_target_ids": TYPE_ARRAY,
	"selected_target_id": TYPE_STRING, "selector_position": TYPE_VECTOR2,
	"selector_velocity": TYPE_VECTOR2, "selector_launched": TYPE_BOOL,
	"ending_state": TYPE_DICTIONARY, "settlement_state": TYPE_DICTIONARY,
	"gauntlet_state": TYPE_DICTIONARY, "scripted_event_state": TYPE_DICTIONARY,
	"scripted_event_history": TYPE_ARRAY, "run_defeat_count": TYPE_INT,
	"defeat_event_ids": TYPE_ARRAY,
}


static func engine_version() -> String:
	return str(Engine.get_version_info().get("string", ""))


static func select_session(selection: Dictionary) -> Dictionary:
	var session := {}
	for key: String in SESSION_TYPES:
		if not selection.has(key): return {}
		session[key] = selection[key]
	return session if _valid_session(session) else {}


func encode(session: Dictionary, snapshot: Dictionary, generation: int, deleted_run_id: String = "") -> Dictionary:
	var tombstone := not deleted_run_id.is_empty()
	var payload := PackedByteArray()
	if not tombstone:
		if not _valid_session(session): return _error("session_fields")
		# Reject cycles/depth/objects before var_to_bytes (which otherwise erases objects to IDs).
		if not _safe_value(snapshot, 0, [0, 0]): return _error("snapshot_data_limits")
		snapshot = CombatCheckpoint.bind_generation(snapshot, generation)
		var semantic := validate_snapshot(snapshot, session)
		if not semantic.is_empty(): return _error(semantic)
		payload = var_to_bytes(snapshot)
		var guard := BinaryGuard.new().inspect(payload)
		if not guard.ok: return _error(str(guard.reason))
	var meta := {
		"disk_format_version": DISK_FORMAT_VERSION,
		"snapshot_schema_version": RunState.SNAPSHOT_SCHEMA_VERSION if tombstone else int(snapshot.schema_version),
		"codec_version": CODEC_VERSION, "engine_version": engine_version(),
		"run_id": deleted_run_id if tombstone else str(snapshot.run_id), "generation": generation,
		"payload_sha256": sha256(payload), "saved_at_utc": Time.get_datetime_string_from_system(true),
		"kind": "tombstone" if tombstone else "snapshot",
	}
	var stored_session := {} if tombstone else select_session(session)
	meta.envelope_sha256 = envelope_hash(meta, stored_session)
	var config := ConfigFile.new()
	for key: String in META_TYPES: config.set_value("meta", key, meta[key])
	for key: String in stored_session: config.set_value("session", key, stored_session[key])
	config.set_value("run", "payload", "" if payload.is_empty() else Marshalls.raw_to_base64(payload))
	var bytes := config.encode_to_text().to_utf8_buffer()
	if bytes.size() > MAX_FILE_BYTES: return _error("file_size")
	return {"ok": true, "bytes": bytes, "payload_bytes": payload.size()}


func decode(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > MAX_FILE_BYTES: return _error("file_size")
	if bytes.size() >= 3 and bytes.slice(0, 3) == PackedByteArray([0xEF, 0xBB, 0xBF]):
		bytes = bytes.slice(3) # GRT-001: strip BOM before parsing.
	var text := bytes.get_string_from_utf8()
	if text.to_utf8_buffer() != bytes: return _error("invalid_utf8")
	# ConfigFile accepts Object(...) expressions. Admit only primitive literals BEFORE parse.
	if PlazaCodec.has_obvious_config_parse_break(text) or not _primitive_config(text):
		return _error("config_syntax")
	var config := ConfigFile.new()
	if config.parse(text) != OK: return _error("config_parse")
	var meta := _section(config, "meta")
	var session := _section(config, "session")
	if not _fields_match(meta, META_TYPES, true): return _error("meta_fields")
	if meta.disk_format_version != DISK_FORMAT_VERSION: return _error("disk_version")
	if meta.codec_version != CODEC_VERSION: return _error("codec_version")
	if meta.engine_version != engine_version(): return _error("engine_version")
	if meta.generation <= 0 or not _identity(meta.run_id): return _error("meta_identity")
	if meta.kind not in ["snapshot", "tombstone"]: return _error("kind")
	if RunState.snapshot_restore_policy({"schema_version": meta.snapshot_schema_version}) != RunState.SNAPSHOT_POLICY_CURRENT:
		return _error("snapshot_version")
	if meta.kind == "snapshot" and not _valid_session(session): return _error("session_fields")
	if meta.kind == "tombstone" and not session.is_empty(): return _error("tombstone_session")
	if meta.envelope_sha256 != envelope_hash(meta, session): return _error("envelope_checksum")
	var encoded: Variant = config.get_value("run", "payload", null)
	if typeof(encoded) != TYPE_STRING: return _error("payload_field")
	if encoded.length() % 4 != 0: return _error("base64_length")
	if encoded.length() > ((BinaryGuard.MAX_PAYLOAD_BYTES + 2) / 3) * 4: return _error("payload_size")
	var payload := PackedByteArray() if encoded.is_empty() else Marshalls.base64_to_raw(encoded)
	if ("" if payload.is_empty() else Marshalls.raw_to_base64(payload)) != encoded: return _error("base64")
	if meta.payload_sha256 != sha256(payload): return _error("payload_checksum")
	if meta.kind == "tombstone":
		if not payload.is_empty(): return _error("tombstone_payload")
		return {"ok": true, "meta": meta, "session": {}, "snapshot": {}}
	var guard := BinaryGuard.new().inspect(payload)
	if not guard.ok: return _error(str(guard.reason))
	var snapshot: Variant = bytes_to_var(payload)
	if not snapshot is Dictionary or not _safe_value(snapshot, 0, [0, 0]): return _error("snapshot_type")
	# Reject incomplete/noncanonical decoding, including typed-container coercion.
	if var_to_bytes(snapshot) != payload: return _error("payload_not_lossless")
	if snapshot.get("run_id") != meta.run_id or snapshot.get("schema_version") != meta.snapshot_schema_version:
		return _error("payload_meta_mismatch")
	var semantic := validate_snapshot(snapshot, session)
	if not semantic.is_empty(): return _error(semantic)
	var combat_error := CombatCheckpoint.validate(snapshot, int(meta.generation))
	if not combat_error.is_empty(): return _error(combat_error)
	return {"ok": true, "meta": meta, "session": session, "snapshot": snapshot,
		"payload_bytes": payload.size(), "depth": guard.depth}


static func sha256(bytes: PackedByteArray) -> String:
	var hashing := HashingContext.new()
	hashing.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty(): hashing.update(bytes)
	return hashing.finish().hex_encode()


static func envelope_hash(meta: Dictionary, session: Dictionary) -> String:
	var fields: Array = []
	for key: String in META_TYPES:
		if key != "envelope_sha256": fields.append(meta.get(key))
	for key: String in SESSION_TYPES: fields.append(session.get(key))
	return sha256(var_to_bytes(fields))


static func validate_snapshot(snapshot: Dictionary, session: Dictionary, combat_live: bool = false) -> String:
	if not combat_live:
		var combat_error := CombatCheckpoint.validate(snapshot)
		if not combat_error.is_empty(): return combat_error
		if snapshot.has("combat_checkpoint"):
			var live_error := validate_snapshot(snapshot.combat_checkpoint.live_snapshot, session, true)
			if not live_error.is_empty(): return "combat_live_" + live_error
	if not _fields_match(snapshot, SNAPSHOT_TYPES): return "snapshot_required_fields"
	if RunState.snapshot_restore_policy(snapshot) != RunState.SNAPSHOT_POLICY_CURRENT: return "snapshot_version"
	if not RunState.is_valid_guest_guardian(snapshot.get("guest_guardian", {"pet_id": "", "status": ""})): return "guest_guardian"
	if not _identity(snapshot.run_id) or (not snapshot.stable_boundary and not combat_live) or not snapshot.pending_rewards.is_empty(): return "unstable_snapshot"
	# S11 keeps legacy settlement payloads decodable for menu tombstoning. Flow's
	# export/restore allowlist is narrower; decoding is not resume authorization.
	if snapshot.map_graph_storage != "full_graph" or snapshot.map_generator_version not in [MapGenerator.GENERATOR_VERSION, "tower_map_v19_question_event_pool"]:
		return "map_version"
	if snapshot.phase not in [0, 1, 3, 4, 5, 6, 7]: return "phase"
	if session.tower_map_seed_available and session.tower_map_seed != snapshot.map_seed: return "session_seed_mismatch"
	var phases: Variant = snapshot.map_graph.get("phases")
	var active: Variant = snapshot.run_progress.get("active_phase_index")
	if not phases is Array or phases.size() != 2 or typeof(active) != TYPE_INT or active not in [0, 1]: return "graph_phases"
	for graph: Variant in phases:
		if not graph is Dictionary or not graph.get("nodes") is Array or not graph.get("edges") is Array: return "graph_shape"
		if graph.nodes.size() < 4 or graph.edges.size() < 3: return "graph_shape"
		var ids := {}
		for node: Variant in graph.nodes:
			if not node is Dictionary or not _identity(node.get("id")) or ids.has(node.id): return "graph_node"
			ids[node.id] = true
		for edge: Variant in graph.edges:
			if not edge is Dictionary or not ids.has(edge.get("from")) or not ids.has(edge.get("to")): return "graph_edge"
	var nodes := {}
	for node: Dictionary in phases[active].nodes: nodes[node.id] = true
	if not nodes.has(snapshot.current_node_id) or not nodes.has(snapshot.route_source_node_id):
		if not _is_true_route_bridge(snapshot, phases, active, nodes): return "graph_cursor"
	var targets: Array = snapshot.route_target_ids
	if targets.size() > 2 or (snapshot.phase in [0, 1, 3, 7] and targets.is_empty()): return "route_targets"
	var seen := {}
	for target: Variant in targets:
		if typeof(target) != TYPE_STRING or not nodes.has(target) or seen.has(target): return "route_target_identity"
		seen[target] = true
	if snapshot.run_defeat_count < 0 or snapshot.run_defeat_count != snapshot.defeat_event_ids.size(): return "defeat_history"
	if not snapshot.selector_position.is_finite() or not snapshot.selector_velocity.is_finite(): return "selector_finite"
	var ending := Ending.new()
	if not _optional_types(snapshot.ending_state, {"selected_choice_index": TYPE_INT, "clear_floor": TYPE_INT}): return "ending_types"
	if not ending.restore_state(snapshot.ending_state): return "ending_state"
	if snapshot.phase == 4 and not ending.is_teaser_pending(): return "teaser_state"
	if snapshot.phase == 5 and not ending.export_state().get("choice_required", false): return "choice_state"
	if snapshot.phase == 6:
		var settlement := Settlement.new()
		if not _fields_match(snapshot.settlement_state, {"floor": TYPE_INT, "active": TYPE_BOOL, "dismissed": TYPE_BOOL, "assembly_order": TYPE_ARRAY}): return "settlement_types"
		if not settlement.restore_state(snapshot.settlement_state) or not settlement.is_active(): return "settlement_state"
	if snapshot.phase == 7:
		var gauntlet := Gauntlet.new()
		if not _fields_match(snapshot.gauntlet_state, {"encounter_index": TYPE_INT, "defeat_count": TYPE_INT, "sequence": TYPE_ARRAY}): return "gauntlet_types"
		if not gauntlet.restore_state(snapshot.gauntlet_state) or not gauntlet.is_transition_pending(): return "gauntlet_state"
	if snapshot.phase == 0 and not combat_live:
		var event_node := EventNode.new()
		# Descriptor reconstruction belongs to Flow, not disk I/O. Validate the
		# owner's combat record contract without assuming a catalog size or
		# dropping descriptors unknown to this codec instance.
		var visits: Variant = snapshot.scripted_event_state.get("visits")
		if snapshot.scripted_event_state.get("version") != EventNode.STATE_VERSION or not visits is Array: return "event_state"
		var unresolved := false
		var visit_ids := {}
		for visit: Variant in visits:
			if not visit is Dictionary or not _identity(visit.get("node_id")) or visit_ids.has(visit.node_id): return "event_visit"
			visit_ids[visit.node_id] = true
			if visit.has("combat"):
				if not event_node.call("_valid_combat_state", visit): return "event_combat_state"
				if visit.node_id == snapshot.current_node_id and visit.combat.status != "resolved": unresolved = true
		if not unresolved: return "event_combat_state"
	return ""


static func _is_true_route_bridge(snapshot: Dictionary, phases: Array, active: int, nodes: Dictionary) -> bool:
	# Production _enter_true_route_transition keeps the floor-9 source while
	# installing phase 1 and the floor-10 target. Admit only that exact bridge.
	if active != 1 or snapshot.phase != 3 or not snapshot.ending_state.get("route_unlocked", false): return false
	if snapshot.current_node_id != snapshot.route_source_node_id: return false
	if snapshot.route_target_ids != [snapshot.selected_target_id] or not nodes.has(snapshot.selected_target_id): return false
	var source_floor := 0
	var target_floor := 0
	for node: Dictionary in phases[0].nodes:
		if node.id == snapshot.current_node_id: source_floor = int(node.get("floor", 0))
	for node: Dictionary in phases[1].nodes:
		if node.id == snapshot.selected_target_id: target_floor = int(node.get("floor", 0))
	return source_floor == 9 and target_floor == 10


static func _valid_session(session: Dictionary) -> bool:
	if not _fields_match(session, SESSION_TYPES, true): return false
	for key: String in SESSION_TYPES:
		if SESSION_TYPES[key] == TYPE_STRING and session[key].length() > MAX_TEXT_FIELD: return false
	return _identity(session.character_id) and _identity(session.runtime_character_id) and not session.character_name.is_empty() and session.stage_id >= 1 and session.league_mode in ["junior", "champion", "limit", "mythic"]


static func _fields_match(value: Dictionary, fields: Dictionary, exact: bool = false) -> bool:
	if exact and value.size() != fields.size(): return false
	for key: String in fields:
		if not value.has(key) or typeof(value[key]) != fields[key]: return false
	return true


static func _optional_types(value: Dictionary, fields: Dictionary) -> bool:
	for key: String in fields:
		if value.has(key) and typeof(value[key]) != fields[key]: return false
	return true


static func _identity(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.strip_edges().is_empty() and value.length() <= MAX_TEXT_FIELD


static func _safe_value(value: Variant, depth: int, budget: Array) -> bool:
	budget[0] += 1
	budget[1] += 8
	if depth > BinaryGuard.MAX_DEPTH or budget[0] > BinaryGuard.MAX_VALUES: return false
	if typeof(value) not in BinaryGuard.DATA_TYPES: return false
	if value is float and not is_finite(value): return false
	if value is Color and not (is_finite(value.r) and is_finite(value.g) and is_finite(value.b) and is_finite(value.a)): return false
	if value is String or value is StringName: budget[1] += str(value).to_utf8_buffer().size()
	if value is PackedStringArray:
		for entry in value:
			budget[0] += 1
			budget[1] += entry.to_utf8_buffer().size() + 4
	elif typeof(value) in [TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY]:
		budget[1] += value.size() * (1 if value is PackedByteArray else 8)
	if budget[1] > BinaryGuard.MAX_PAYLOAD_BYTES or budget[0] > BinaryGuard.MAX_VALUES: return false
	if value is Array:
		if value.get_typed_builtin() == TYPE_OBJECT: return false
		for entry: Variant in value:
			if not _safe_value(entry, depth + 1, budget): return false
	if value is Dictionary:
		if value.get_typed_key_builtin() == TYPE_OBJECT or value.get_typed_value_builtin() == TYPE_OBJECT: return false
		for key: Variant in value:
			if not _safe_value(key, depth + 1, budget) or not _safe_value(value[key], depth + 1, budget): return false
	return true


static func _section(config: ConfigFile, section: String) -> Dictionary:
	var result := {}
	if config.has_section(section):
		for key in config.get_section_keys(section): result[key] = config.get_value(section, key)
	return result


static func _primitive_config(text: String) -> bool:
	var literal := RegEx.new()
	literal.compile('^("([^"\\\\]|\\\\.)*"|-?[0-9]+|true|false)$')
	var base64_literal := RegEx.new()
	base64_literal.compile('^"[A-Za-z0-9+/]*={0,2}"$')
	var section := ""
	var seen := {}
	for raw_line in text.split("\n"):
		var line := raw_line.strip_edges()
		if line.is_empty() or line.begins_with(";"): continue
		if line in ["[meta]", "[session]", "[run]"]:
			section = line.trim_prefix("[").trim_suffix("]")
			if seen.has(section): return false
			seen[section] = true
			continue
		var split := line.find("=")
		if section.is_empty() or split <= 0: return false
		var key := line.left(split).strip_edges()
		var value := line.substr(split + 1).strip_edges()
		if section == "meta" and not META_TYPES.has(key): return false
		if section == "session" and not SESSION_TYPES.has(key): return false
		if section == "run" and key != "payload": return false
		if seen.has(section + "/" + key): return false
		if section == "run":
			if base64_literal.search(value) == null: return false
		elif value.length() > MAX_TEXT_FIELD * 6 + 2 or literal.search(value) == null:
			return false
		seen[section + "/" + key] = true
	return true


static func _error(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}
