extends RefCounted

const QuestionPool := preload("res://scripts/tower_ascent/tower_ascent_question_node_pool.gd")
const MapGenerator := preload("res://scripts/tower_ascent/tower_ascent_map_generator.gd")
const Localization := preload("res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd")
const EventCatalog := preload("res://scripts/tower_ascent/tower_scripted_event_catalog.gd")


func build_rows(expanded: bool, events: Dictionary = QuestionPool.EVENT_REGISTRY,
		graph_kinds: Array = MapGenerator.GENERATED_NONCOMBAT_NODE_KINDS) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for kind in ["shop", "guardian_spring"]:
		if graph_kinds.has(kind):
			rows.append(_node_row(kind))
	rows.append({"kind": "question", "group": true,
		"display_name": ("▼ " if expanded else "▶ ") + "물음표 노드"})
	if expanded:
		for event_id in events:
			var spec: Dictionary = events[event_id]
			var kind := str(spec.get("modal_kind", ""))
			var label := Localization.node_title(kind)
			if kind == "scripted_event":
				var descriptor: Dictionary = EventCatalog.new().get_descriptor(str(event_id))
				label = Localization.text(str(descriptor.get("title_key", event_id)))
			rows.append({"kind": kind, "event_id": str(event_id), "display_name": "    " + label})
	rows.append({"kind": "other", "group": true, "display_name": "기타"})
	for kind in graph_kinds:
		if str(kind) not in ["shop", "guardian_spring", "question"]:
			rows.append(_node_row(str(kind)))
	return rows


func _node_row(kind: String) -> Dictionary:
	return {"kind": kind, "display_name": Localization.node_title(kind)}
