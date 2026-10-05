extends SceneTree

const MythicItemRuntime := preload("res://scripts/items/mythic_item_runtime.gd")


class FakeOwner:
	var equipment_slots: Dictionary = {}
	var passive_item_inventory: Array = []
	var passive_item_slots: Dictionary = {}
	var equipped_passive_items: Dictionary = {}
	var mythic_item_state: Dictionary = {}
	var foul_whistle_equipped := false
	var foul_whistle_active := false
	var foul_whistle_negate_chance_pct := 0.0
	var foul_whistle_negate_chance := 0.0
	var foul_whistle_effect_active := false
	var foul_whistle_pending_round_reset := false

	func queue_redraw() -> void:
		pass


class FakeAudio:
	var foul_whistle_count := 0

	func play_foul_whistle() -> void:
		foul_whistle_count += 1


func _init() -> void:
	var runtime := MythicItemRuntime.new()
	var owner := FakeOwner.new()
	var audio := FakeAudio.new()

	_expect(
		runtime.equip_item("foul_whistle", owner, null, {"negate_chance_pct": 100.0}, false),
		"Foul Whistle should equip"
	)
	_expect(owner.foul_whistle_equipped and owner.foul_whistle_active, "owner should expose Foul Whistle active state")
	_expect_close(owner.foul_whistle_negate_chance_pct, 100.0, "owner should sync Foul Whistle negate pct")
	_expect_close(owner.foul_whistle_negate_chance, 1.0, "owner should sync Foul Whistle negate chance")
	_expect(runtime.try_trigger_foul_whistle("round", audio), "100% Foul Whistle should trigger")
	_expect(audio.foul_whistle_count == 1, "Foul Whistle should play its dedicated sound")
	_expect(runtime.is_foul_whistle_effect_active(), "Foul Whistle should start its animation")
	_expect(runtime.foul_whistle_state.pending_round_reset, "Foul Whistle should mark a pending round reset")
	_expect(not runtime.consume_foul_whistle_reset_ready(), "reset should not be ready before the reset frame")

	runtime.foul_whistle_runtime.update_runtime(runtime, 70.0)
	_expect(runtime.consume_foul_whistle_reset_ready(), "reset should become consumable at the reset frame")
	# 2026-10-05: 소비는 리셋 신호만 끈다. 재시작 박자·여운(연출 꼬리)은 TOTAL_FRAMES 까지 이어 흐른다.
	_expect(runtime.is_foul_whistle_effect_active(), "consume keeps the presentation tail running")
	_expect(not runtime.foul_whistle_state.pending_round_reset, "consume should clear the pending round reset")
	_expect(not runtime.consume_foul_whistle_reset_ready(), "the round reset is consumed exactly once")
	runtime.foul_whistle_runtime.update_runtime(runtime, 30.0)
	_expect(not runtime.consume_foul_whistle_reset_ready(), "the tail never re-arms the round reset")
	_expect(runtime.is_foul_whistle_effect_active(), "the tail is still running before TOTAL_FRAMES")
	runtime.foul_whistle_runtime.update_runtime(runtime, 40.0)
	_expect(not runtime.is_foul_whistle_effect_active(), "the presentation ends at TOTAL_FRAMES")

	_expect(runtime.try_trigger_foul_whistle("score", audio), "Foul Whistle should trigger again after the presentation ends")
	runtime.foul_whistle_runtime.clear_runtime(runtime)
	_expect(not runtime.is_foul_whistle_effect_active(), "clear should stop the animation")
	_expect(not runtime.foul_whistle_state.pending_round_reset, "clear should remove pending round reset")

	print("mythic_item_foul_whistle_runtime_smoke: ok")
	quit(0)


func _expect_close(actual: float, expected: float, message: String) -> void:
	_expect(abs(actual - expected) <= 0.0001, "%s: got %.6f expected %.6f" % [message, actual, expected])


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
