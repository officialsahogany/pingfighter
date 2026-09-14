@tool
extends EditorPlugin

const SHEETS := {
	"res://assets/sprites/smasher/hanmiryang_pixel_idle_v2_4x2_160.png": Vector2(640, 320),
	"res://assets/sprites/smasher/hanmiryang_pixel_left_v2_4x2_160.png": Vector2(640, 320),
	"res://assets/sprites/smasher/hanmiryang_pixel_right_v2_4x2_160.png": Vector2(640, 320),
	"res://assets/sprites/smasher/hanmiryang_pixel_attack_left_v3_4x4_160.png": Vector2(640, 640),
	"res://assets/sprites/smasher/hanmiryang_pixel_attack_right_v4_4x4_160.png": Vector2(640, 640),
}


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
		push_error("NR_ART1 editor has no window")
		get_tree().quit(1)
		return
	window.show()
	window.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	print("NR_ART1_EDITOR_FOCUS focused=%s display=%s" % [window.has_focus(), DisplayServer.get_name()])
	if not window.has_focus() or DisplayServer.get_name() == "headless":
		push_error("NR_ART1 requires a focused non-headless editor")
		get_tree().quit(1)
		return
	filesystem.reimport_files(PackedStringArray(SHEETS.keys()))
	for path in SHEETS:
		var texture := ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		if texture == null or texture.get_size() != SHEETS[path]:
			push_error("NR_ART1 editor import failed: " + path)
			get_tree().quit(1)
			return
		print("NR_ART1_EDITOR_TEXTURE path=%s size=%s" % [path, texture.get_size()])
	print("NR_ART1_EDITOR_IMPORT_OK textures=5 focus_reimport=true")
	get_tree().quit(0)
