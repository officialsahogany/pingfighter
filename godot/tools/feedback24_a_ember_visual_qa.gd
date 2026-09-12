extends "res://tools/tower_reward_pick_visual_qa.gd"

const Fb24Offer := preload("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
const Fb24Fixtures := preload("res://tests/tower_reward_pick_v3_offer_smoke.gd")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		push_error("feedback24_a_ember_visual_qa requires windowed Vulkan")
		quit(1)
		return
	LanguageSettings.set_test_locale_override("ko")
	var registry := Fb24Fixtures.FakeRegistry.new()
	registry.instances = {
		"runtime_perk_state": Fb24Fixtures.FakeRuntimeState.new(),
		"runtime_perk_catalog": Fb24Fixtures.FakeCatalog.new(),
		"tower_ascent_unlock_store": Fb24Fixtures.FakeUnlockStore.new(),
		"smasher_skill_config": Fb24Fixtures.FakeSkillConfig.new(),
	}
	var context := {"node_resolution_id": "fb24-second-offer", "boss_slot_id": "floor_01_dalji",
		"floor": 1, "ember_card_available": true, "ember_card_purchases": 1}
	var offer := Fb24Offer.new().build_offer(context, Fb24Fixtures.FakeOwner.new(), registry, {"ember": 0.0})
	var choices: Array[Dictionary] = []
	var found := false
	for choice in offer.get("choices", []):
		choices.append(choice)
		if str(choice.get("reward_pick_kind", "")) == "ember_capacity":
			found = int(choice.get("reward_pick_cost", -1)) == 2 and str(choice.get("name", "")) == "승자의 여유"
	if not found:
		push_error("A2 production builder failed second-offer name/cost")
		quit(1)
		return
	var output_dir := ProjectSettings.globalize_path("res://.godot/codex_artifacts/fb24_a")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var ok := await _capture_offer("a2_second_offer_muhon_2.png", choices, 0, output_dir, false, {}, -1, -1)
	print("feedback24_a_ember_visual_qa: %s" % ("ok" if ok else "FAILED"))
	quit(0 if ok else 1)
