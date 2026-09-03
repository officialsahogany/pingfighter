extends SceneTree

const MythicAcquisitionCinematic := preload(
	"res://scripts/items/mythic_item_acquisition_cinematic_v2.gd"
)
const MythicAcquisitionPresentationFactory := preload(
	"res://scripts/items/mythic_item_acquisition_presentation_factory.gd"
)
const MythicItemCatalog := preload("res://scripts/items/mythic_item_catalog.gd")
const MythicPerkGrantHelper := preload(
	"res://scripts/characters/mythic_perk_grant_helper.gd"
)
var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_peerless_reveal_has_no_flat_backing()
	await process_frame
	if _failures.is_empty():
		print("feedback17_ad_leftovers_smoke: ok AD1=1")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_peerless_reveal_has_no_flat_backing() -> void:
	var cinematic := MythicAcquisitionCinematic.new()
	root.add_child(cinematic)
	await process_frame
	var perk_item_data := MythicPerkGrantHelper.build_acquisition_cinematic_item_data(
		"odins_eye",
		null
	)
	_expect(
		not str(perk_item_data.get("reveal_description", "")).is_empty(),
		"the production peerless grant payload must enable reveal text"
	)
	cinematic.trigger(
		perk_item_data,
		Vector2(220.0, 330.0),
		Vector2(380.0, 725.0)
	)
	cinematic.update(1.21)
	cinematic.update(0.41)
	cinematic.update(0.51)
	cinematic.update(0.46)
	var name_label: Label = cinematic.get("_name_label") as Label
	var description_label: Label = cinematic.get("_description_label") as Label
	_expect(
		name_label != null and name_label.visible and not name_label.text.is_empty(),
		"peerless reveal must retain the lit name label after backing removal"
	)
	_expect(
		description_label != null
		and description_label.visible
		and not description_label.text.is_empty(),
		"peerless reveal must retain the description label after backing removal"
	)
	_expect(
		_count_descendants_of_type(cinematic, "ColorRect") == 0,
		"the production acquisition cinematic must not create a flat ColorRect backing"
	)

	var plain_item := MythicItemCatalog.new().build_item_by_name("heavenly_cape")
	cinematic.trigger(plain_item, Vector2(220.0, 330.0), Vector2(380.0, 725.0))
	_expect(
		not bool(cinematic.get_snapshot().get("text_reveal_enabled", true))
		and _count_descendants_of_type(cinematic, "ColorRect") == 0,
		"the sibling plain-mythic route must share the backing-free cinematic"
	)

	var factory_host := Node2D.new()
	root.add_child(factory_host)
	MythicAcquisitionPresentationFactory.build(
		factory_host,
		null,
		null,
		null,
		null
	)
	_expect(
		_count_descendants_of_type(factory_host, "ColorRect") == 0,
		"the sibling presentation factory must not recreate the removed flat backing"
	)
	factory_host.queue_free()
	cinematic.queue_free()



func _count_descendants_of_type(parent: Node, type_name: String) -> int:
	var count := 0
	for child in parent.get_children():
		if child.is_class(type_name):
			count += 1
		count += _count_descendants_of_type(child, type_name)
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
