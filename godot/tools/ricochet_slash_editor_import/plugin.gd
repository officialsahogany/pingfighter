@tool
extends EditorPlugin

const PATHS := [
	"res://assets/sprites/skills/viper_ricochet_slash_skill_orb_imagegen_v2.png",
	"res://assets/sprites/perks/viper_ricochet_slash_manual_icon_imagegen_v2.png",
]


func _enter_tree() -> void:
	_run.call_deferred()


func _run() -> void:
	if not is_inside_tree():
		return
	var editor := get_editor_interface()
	var filesystem := editor.get_resource_filesystem()
	while filesystem.is_scanning():
		await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.5).timeout
	var window := editor.get_base_control().get_window()
	if window == null:
		push_error("RS1 editor has no window")
		get_tree().quit(1)
		return
	window.show()
	window.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	print("RS1_EDITOR_FOCUS focused=%s display=%s" % [window.has_focus(), DisplayServer.get_name()])
	if not window.has_focus() or DisplayServer.get_name() == "headless":
		push_error("RS1 requires a focused non-headless editor")
		get_tree().quit(1)
		return
	filesystem.reimport_files(PackedStringArray(PATHS))
	for path in PATHS:
		var texture := ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		if texture == null or texture.get_size() != Vector2(256, 256):
			push_error("RS1 editor import failed: " + path)
			get_tree().quit(1)
			return
		print("RS1_EDITOR_TEXTURE path=%s size=%s" % [path, texture.get_size()])
	print("RS1_EDITOR_IMPORT_OK textures=2 focus_reimport=true")
	get_tree().quit(0)
