extends SceneTree

const AUDIO_PATHS := [
	"res://assets/sounds/ui_overtime_notice.wav",
	"res://assets/sounds/tower_spring_palm_touch.wav",
	"res://assets/sounds/tower_spring_chosik_learn.wav",
	"res://assets/sounds/ui_card_select.wav",
	"res://assets/sounds/ui_button_hover.wav",
	"res://assets/sounds/ui_button_click.wav",
	"res://assets/sounds/skill_cutin1.wav",
	"res://assets/sounds/power_smash.wav",
	"res://assets/sounds/ember_panel_burn_out.wav",
	"res://assets/sounds/tower_route_node_hit.wav",
	"res://assets/sounds/tower_route_ember_pickup.wav",
	"res://assets/sounds/tower_reward_upgrade_press.wav",
	"res://assets/sounds/tower_reward_upgrade_reveal.wav",
	"res://assets/sounds/tower_reward_upgrade_delta_ping_1.wav",
	"res://assets/sounds/tower_reward_upgrade_delta_ping_2.wav",
	"res://assets/sounds/tower_reward_upgrade_delta_ping_3.wav",
	"res://assets/sounds/tower_reward_upgrade_delta_ping_4.wav",
	"res://assets/sounds/tower_campfire_wisp_merge.wav",
	"res://assets/sounds/tower_campfire_ignite.wav",
	"res://assets/sounds/tower_route_magnet_orb.wav",
]

var _failures: Array[String] = []


func _init() -> void:
	var seen_uids: Dictionary = {}
	var streams: Array[AudioStream] = []
	for path in AUDIO_PATHS:
		var metadata := ConfigFile.new()
		_expect(metadata.load(path + ".import") == OK, "audio import metadata must load: %s" % path)
		var uid_text := str(metadata.get_value("remap", "uid", ""))
		var uid := ResourceUID.text_to_id(uid_text)
		_expect(uid != ResourceUID.INVALID_ID, "audio import must have a valid UID: %s" % path)
		_expect(not seen_uids.has(uid), "audio import UIDs must be distinct: %s" % uid_text)
		seen_uids[uid] = path
		var resolved_uid := ResourceLoader.get_resource_uid(path)
		_expect(resolved_uid == uid, "loader must resolve the sidecar UID: %s expected=%s actual=%s" % [path, uid_text, ResourceUID.id_to_text(resolved_uid)])
		var stream := load(path) as AudioStream
		_expect(stream != null, "both real audio assets must load: %s" % path)
		if stream != null:
			_expect(stream.resource_path == path, "audio must retain its own resource identity: %s" % path)
			_expect(stream.get_length() > 0.0, "audio must contain playable samples: %s" % path)
			streams.append(stream)
	_expect(streams.size() == AUDIO_PATHS.size(), "all audio pairs must load")
	for index in range(streams.size()):
		for other in range(index):
			_expect(streams[index] != streams[other], "audio paths must load distinct streams")
	streams.clear()
	if _failures.is_empty():
		print("audio_import_uid_pair_smoke: distinct_uids=%d loaded_streams=%d" % [AUDIO_PATHS.size(), AUDIO_PATHS.size()])
		print("audio_import_uid_pair_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
