extends RefCounted

# Character confirmation and saved-run entry share the same preparation and
# scene-commit owner. The caller keeps its existing visible loading gate alive.
const EntryScripts := preload("res://scripts/core/battle_entry_script_prewarm.gd")
const Transition := preload("res://scripts/resources/battle_transition_prewarm.gd")
const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")


static func start(character: String, stage: int, tree: SceneTree, scene_path: String = "res://scenes/main.tscn") -> void:
	if tree != null:
		if tree.current_scene != null:
			Transition.Scripts.seal_external_graph(tree.current_scene.get_script())
		# Character-select normally reserves this serial root in _ready, before
		# its confirm button starts the broad entry queue. Direct menu resume must
		# preserve that order or dependent scripts can compile concurrently.
		Transition.begin(tree, scene_path, character, stage)
	EntryScripts.start(character, stage, tree)


static func prepare(
	owner: Node, scene_path: String, character: String, stage: int,
	background_prewarm: RefCounted = null
) -> PackedScene:
	if owner == null or not owner.is_inside_tree() or scene_path.is_empty():
		return null
	var tree := owner.get_tree()
	if background_prewarm != null:
		background_prewarm.request_stop()
		while not background_prewarm.poll_stopped():
			await tree.process_frame
			if not is_instance_valid(owner) or not owner.is_inside_tree():
				return null
		start(character, stage, tree, scene_path)
	var transition := Transition.begin(tree, scene_path, character, stage)
	if transition == null:
		# Keep the existing explicit reverse fixture; production failures never
		# escape into a synchronous resume-only loader.
		if OS.has_environment(Transition.REVERSE_ENV):
			return load(scene_path) as PackedScene
		return null
	while not transition.is_ready(scene_path):
		await tree.process_frame
		if not is_instance_valid(owner) or not owner.is_inside_tree():
			return null
	return transition.get_scene(scene_path)


static func commit(tree: SceneTree, packed: PackedScene) -> int:
	if tree == null or packed == null:
		return ERR_INVALID_PARAMETER
	var total_started := Diagnostic.begin()
	var started := Diagnostic.begin()
	var next_scene := packed.instantiate()
	Diagnostic.finish(Diagnostic.Phase.INSTANTIATE, started)
	if next_scene == null:
		return ERR_CANT_CREATE
	started = Diagnostic.begin()
	var error := tree.change_scene_to_node(next_scene)
	if error != OK:
		next_scene.free()
	Diagnostic.finish(Diagnostic.Phase.COMMIT_SCENE, started)
	Diagnostic.finish(Diagnostic.Phase.MENU_CHANGE, total_started)
	return error
