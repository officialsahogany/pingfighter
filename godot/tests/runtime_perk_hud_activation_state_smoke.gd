extends SceneTree

const RuntimePerkHudActivationState := preload(
	"res://scripts/characters/runtime_perk_hud_activation_state.gd"
)
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")


func _init() -> void:
	var state := RuntimePerkHudActivationState.new()
	var raw_levels := {
		"sensor": 1,
		"ragnarok_hammer": 2,
		"item_recycle": 1,
	}

	_expect(
		not state.notify_activation("item_caffeine", "duration_extended", raw_levels, {}, 1000),
		"unowned perks must not enter the activation log"
	)
	_expect(int(state.get_snapshot().get("latest_serial", -1)) == 0, "rejected events must not consume a serial")

	var source_metadata := {"direction": -1.0, "nested": {"value": 3}}
	_expect(state.notify_activation("sensor", "auto_dash_started", raw_levels, source_metadata, 1000), "owned sensor event should record")
	_expect(state.notify_activation("ragnarok_hammer", "stun_shot_armed", raw_levels, {}, 1000), "same-frame Ragnarok event should record")
	_expect(state.notify_activation("item_recycle", "slot_retained", raw_levels, {}, 1000), "same-frame recycle event should record")
	source_metadata["nested"]["value"] = 99

	var snapshot: Dictionary = state.get_snapshot()
	var events: Array = snapshot.get("events", [])
	_expect(events.size() == 3, "all same-frame events must be preserved")
	_expect(str(events[0].get("perk_id", "")) == "sensor", "events should retain source perk identity")
	_expect(int(events[0].get("serial", 0)) == 1, "serials should start at one")
	_expect(int(events[2].get("serial", 0)) == 3, "serials should remain ordered")
	_expect(
		int(Dictionary(events[0].get("metadata", {})).get("nested", {}).get("value", 0)) == 3,
		"event metadata must be copied at the production hook boundary"
	)

	for index in range(RuntimePerkHudActivationState.MAX_RETAINED_EVENTS + 4):
		var perk_id := "bounded_%d" % index
		raw_levels[perk_id] = 1
		_expect(state.notify_activation(perk_id, "bounded", raw_levels, {}, 1100 + index), "owned bounded event should record")
	snapshot = state.get_snapshot()
	events = snapshot.get("events", [])
	_expect(events.size() == RuntimePerkHudActivationState.MAX_RETAINED_EVENTS, "activation log must stay bounded")
	_expect(int(snapshot.get("latest_serial", 0)) == 23, "latest serial should include every accepted event")
	_expect(int(events[0].get("serial", 0)) == 8, "bounded log should evict only the oldest events")

	var previous_generation := int(snapshot.get("generation", -1))
	state.reset()
	snapshot = state.get_snapshot()
	_expect(int(snapshot.get("generation", -1)) == previous_generation + 1, "reset should advance generation")
	_expect(int(snapshot.get("latest_serial", -1)) == 0, "reset should restart serials inside the new generation")
	_expect(Array(snapshot.get("events", [])).is_empty(), "reset should clear retained events")

	var runtime_state := RuntimePerkState.new()
	_expect(
		not runtime_state.notify_runtime_perk_activated("sensor", "auto_dash_started"),
		"runtime facade must reject effective/UI-only ownership"
	)
	runtime_state.runtime_skill_levels["sensor"] = 1
	_expect(
		runtime_state.notify_runtime_perk_activated("sensor", "auto_dash_started"),
		"runtime facade should accept a raw-owned activation"
	)
	_expect(
		Array(runtime_state.get_runtime_perk_hud_activation_snapshot().get("events", [])).size() == 1,
		"runtime facade should expose the cached activation snapshot"
	)
	runtime_state.reset()
	_expect(
		Array(runtime_state.get_runtime_perk_hud_activation_snapshot().get("events", [])).is_empty(),
		"runtime reset must clear HUD activations"
	)

	print("runtime_perk_hud_activation_state_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
