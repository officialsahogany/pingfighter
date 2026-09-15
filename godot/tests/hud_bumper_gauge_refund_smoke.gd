extends "res://tests/support/hud_bumper_test.gd"

func _init() -> void:
	var f := Fixture.new()
	f.drain()
	f.intensity.register_hit("boss")
	f.owner.set("ball_pos", Vector2(227, 650))
	f.owner.set("ball_vel", Vector2(-20, 0))
	f.driver.update_ball(f.owner, f.registry, 1.0 / 60)
	expect(f.stepper.last_result.get("obstacle_id") == "player_gauge", "actual driver contacts gauge")
	var maximum := float(f.owner.get("special_gauge_max"))
	expect(float(f.owner.get("special_gauge")) == maximum, "frame end gauge max survives snapshot")
	expect(f.skill.cooldowns.is_empty(), "frame end all skills ready")
	f.driver.update_ball(f.owner, f.registry, 1.0 / 60)
	expect(float(f.owner.get("special_gauge")) == maximum, "next frame no gauge refund")
	print("PW3_GAUGE frame_end/next=", f.owner.get("special_gauge"), "/", maximum)

	# PW-7: item faces reflect without consuming an item or mutating the gauge.
	var item := Fixture.new()
	item.intensity.register_hit("boss")
	item.owner.set("active_item_slots", [item.item("gauge_charge")])
	item.owner.set("special_gauge", 10.0)
	item.refresh()
	var rect: Rect2
	for obstacle in item.context.hud_obstacles:
		if obstacle.id == "item_slot_0":
			rect = obstacle.rect
	item.owner.set("ball_pos", Vector2(rect.position.x - 22, rect.get_center().y))
	item.owner.set("ball_vel", Vector2(20, 0))
	item.driver.update_ball(item.owner, item.registry, 1.0 / 60)
	expect(item.stepper.last_result.get("obstacle_id") == "item_slot_0", "actual frame hits item face")
	expect(item.owner.get("active_item_slots") == [item.item("gauge_charge")], "frame item retained")
	expect(float(item.owner.get("special_gauge")) == 10.0, "item contact leaves frame gauge unchanged")
	expect(float(item.owner.get("ball_vel").x) < 0.0, "item face still reflects")
	finish("hud_bumper_gauge_refund_smoke")
