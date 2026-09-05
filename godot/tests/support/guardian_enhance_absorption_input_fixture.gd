extends RefCounted

const Smoke := preload("res://tests/lingpet_egg_runtime_smoke.gd")
const InputController := preload("res://scripts/core/battle_scene_input_controller.gd")
const OverlayInput := preload("res://scripts/core/battle_scene_overlay_input_controller.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const Readiness := preload("res://scripts/core/battle_scene_readiness_controller.gd")
const IdlePump := preload("res://scripts/core/battle_lingpet_ungated_idle_coordinator.gd")


static func install_input(registry: Object) -> void:
	registry.instances["battle_scene_modal_gate_controller"] = ModalGate.new()
	registry.instances["battle_scene_overlay_input_controller"] = OverlayInput.new()
	registry.instances["battle_scene_readiness_controller"] = Readiness.new()


static func seed_batch(runtime: Object, count: int) -> int:
	# Fixed, observed gameplay seeds after the first award: 7 gives four, 1 five.
	# Count and reward assertions detect drift in the production RNG contract.
	var seed_value := 7 if count == 4 else 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	runtime.set_guardian_enhance_roll_rng_for_tests(rng)
	return seed_value


static func begin_item_absorption(runtime: Object, owner: Object, registry: Object) -> bool:
	install_input(registry)
	registry.instances["lingpet_acquire_cutin_overlay_host"] = Smoke.FakeCutinHost.new()
	owner.set("ai_mode", "champion")
	# The fixture grants egg access; incubation, ball contact, reveal, dismissal,
	# overflow and absorption all run through the existing production owners.
	if not runtime.deploy_egg_from_item(owner, registry, true):
		print("[FB22EC fixture] deploy rejected")
		return false
	var egg: Object = runtime.get("_item_egg_state")
	egg.set_required_hits(1)
	owner.set("ball_pos", egg.pos)
	owner.set("ball_active", true)
	owner.set("ball_vel", Vector2(0.0, 10.0))
	owner.set("ball_serve_origin", "boss")
	runtime.update(0.0, owner, registry)
	if not runtime.is_acquire_cutin_active():
		print("[FB22EC fixture] contact did not hatch: ", egg.get_snapshot())
		return false
	var pump := IdlePump.new()
	for _frame in range(600):
		pump.process_ungated(1.0 / 60.0, owner, registry, Callable(registry, "get_instance"))
		if runtime.is_acquire_cutin_awaiting_dismiss():
			runtime.begin_acquire_cutin_dismiss(registry)
		if not runtime.is_acquire_cutin_active():
			break
	runtime.update(0.0, owner, registry)
	if not runtime.is_overflow_choice_active():
		print("[FB22EC fixture] overflow missing: acquire=", runtime.is_acquire_cutin_active(), " snapshot=", runtime.get_overflow_choice_snapshot())
		return false
	return bool(runtime.commit_overflow_absorb(owner, registry))


static func send_key(keycode: Key, owner: Object, registry: Object) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	InputController.new().handle_unhandled_input(
		event, owner, registry, Callable(registry, "get_instance"),
		{"battle_initialized": true, "stage_landing_intro_started": true}
	)
