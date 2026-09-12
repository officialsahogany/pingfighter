extends RefCounted

# Enabled only with BattlePerf. Event labels are built on invalidation, never on
# a cache hit. Fixed costs/counters are published once per HUD frame, including 0.
const PREFIX := "draw.pillar.retained."
const COST_FIELDS := ["key_compare", "snapshot", "layer_update", "canvas", "diagnostics"]
const COUNT_FIELDS := ["reuse_calls", "submit_calls", "queue_redraw_calls", "visibility_calls", "clear_calls", "suspend_calls", "static_redraw_frames"]
var enabled := false
var key_compare := 0
var snapshot := 0
var layer_update := 0
var canvas := 0
var diagnostics := 0
var clear_usec := 0
var suspend_usec := 0
var visibility_usec := 0
var reuse_calls := 0
var submit_calls := 0
var queue_redraw_calls := 0
var visibility_calls := 0
var clear_calls := 0
var suspend_calls := 0
var static_redraw_frames := 0
var events: Dictionary = {}


func reset() -> void:
	key_compare = 0
	snapshot = 0
	layer_update = 0
	canvas = 0
	diagnostics = 0
	clear_usec = 0
	suspend_usec = 0
	visibility_usec = 0
	reuse_calls = 0
	submit_calls = 0
	queue_redraw_calls = 0
	visibility_calls = 0
	clear_calls = 0
	suspend_calls = 0
	static_redraw_frames = 0
	events.clear()


func count_event(label: String, count: int = 1) -> void:
	if enabled:
		events[label] = int(events.get(label, 0)) + count


func key_change(label: String, fields: Array, before: Array, after: Array, had_key: bool, callback_changed: bool) -> void:
	if not enabled:
		return
	var started := Time.get_ticks_usec()
	if not had_key:
		count_event("rebuild." + label + ".initial")
	elif callback_changed:
		count_event("rebuild." + label + ".callback")
	else:
		count_event("rebuild." + label + ".key_changed")
		var index := 0
		while index < maxi(before.size(), after.size()):
			var field := str(fields[index]) if index < fields.size() else "key_%d" % index
			if field == "$pairs":
				while index + 1 < mini(before.size(), after.size()):
					if not _same(before[index], after[index]):
						count_event("key_changed." + label + ".field_set")
					elif not _same(before[index + 1], after[index + 1]):
						_diff("key_changed." + label + "." + str(after[index]), before[index + 1], after[index + 1], 0)
					index += 2
				if before.size() != after.size():
					count_event("key_changed." + label + ".field_set")
				break
			if index >= before.size() or index >= after.size():
				count_event("key_changed." + label + ".field_set")
			elif not _same(before[index], after[index]):
				_diff("key_changed." + label + "." + field, before[index], after[index], 0)
			index += 1
	diagnostics += Time.get_ticks_usec() - started


func _diff(label: String, before: Variant, after: Variant, depth: int) -> void:
	if _same(before, after):
		return
	if depth < 3 and before is Dictionary and after is Dictionary:
		for field: Variant in after:
			if before.has(field):
				if not _same(before[field], after[field]):
					_diff(label + "." + str(field), before[field], after[field], depth + 1)
			else:
				count_event(label + "." + str(field))
		for field: Variant in before:
			if not after.has(field):
				count_event(label + "." + str(field))
	else:
		count_event(label)


static func _same(before: Variant, after: Variant) -> bool:
	# Ordered pool slots can change producer/schema when the skill rail reorders.
	# GDScript rejects scalar bool/Object comparison; type changes are revisions.
	return typeof(before) == typeof(after) and before == after


func publish(logger: Object, submit_usec: int) -> void:
	if not enabled:
		return
	var attributed := 0
	for field in COST_FIELDS:
		var elapsed := int(get(field))
		attributed += elapsed
		logger.record_retained_value(PREFIX + "submit." + field, elapsed)
	# Producer includes context/key creation and preparation outside Layer methods.
	# The five children are disjoint; submit itself remains their inclusive parent.
	logger.record_retained_value(PREFIX + "submit.producer", maxi(0, submit_usec - attributed))
	logger.record_retained_value(PREFIX + "clear", clear_usec)
	logger.record_retained_value(PREFIX + "suspend", suspend_usec)
	# External visibility also runs before/after submit. This observation is
	# separate from the disjoint submit children; do not add it to shell totals.
	logger.record_retained_value(PREFIX + "visibility", visibility_usec)
	for field in COUNT_FIELDS:
		logger.record_counter_sample(PREFIX + field, int(get(field)))
	for label: String in events:
		logger.record_counter_sample(PREFIX + label, int(events[label]))


static func layer_label(slot: int) -> String:
	const FIXED := {0: "skill_underlay", 1: "gauge.glow", 2: "gauge.background", 3: "gauge.fill", 4: "gauge.glass", 5: "gauge.frame", 6: "gauge.flash", 7: "gauge.value", 8: "skill_empty", 9: "gauge.ornament", 67: "sensor.fill", 68: "sensor.chrome", 69: "sensor.feedback", 77: "firearm", 78: "combo", 79: "orb_fx", 80: "currency", 96: "active.glow", 97: "active.panel", 168: "active.cooldown_frame", 169: "active.flight", 255: "boss.tooltip"}
	if FIXED.has(slot):
		return FIXED[slot]
	if slot >= 60 and slot <= 76:
		var part := slot - (70 if slot >= 70 else 60)
		const PARTS := ["body", "fill", "glass", "feedback", "count", "half", "blocked"]
		return ("boss_dash." if slot >= 70 else "player_dash.") + str(PARTS[part])
	if slot >= 10 and slot < 58:
		const SKILL_PARTS := ["flash", "socket", "ready", "icon", "duration", "cooldown"]
		return "skill.%d.%s" % [floori(float(slot - 10) / 6.0), SKILL_PARTS[(slot - 10) % 6]]
	if slot >= 104 and slot < 168:
		const ACTIVE_PARTS := ["icon", "status", "chrome", "reserved"]
		return "active.%d.%s" % [floori(float(slot - 104) / 4.0), ACTIVE_PARTS[(slot - 104) % 4]]
	if slot >= 170 and slot < 255:
		return "boss.slot_%d" % slot
	return "layer_%03d" % slot
