extends SceneTree

# 초식 툴팁 등장 봉인 (화면 전환 연출 조사 2026-09-23 §5-1).
#
#  1. 처음 뜰 때 0.14초 동안 8px 아래에서 떠오르며 나타난다(알파·위치, 노드 수준).
#  2. 호버가 이어지는 동안은 다시 떠오르지 않는다(정착 유지).
#  3. 숨긴 뒤 0.18초 안에 다시 뜨면(구슬 사이 훑기) 즉시 완전히 보인다 — 깜빡임 없음.
#     그보다 오래 숨었다 다시 뜨면 새로 떠오른다.
#  4. 닫힘은 즉시(호버 툴팁 정석). 숨길 때 알파·위치를 되돌려 다음 등장이 깨끗하게 시작한다.
#  5. 위치를 움직이므로 오버레이의 전역 물리 보간은 꺼져 있다(GRT-039).
#  6. 생산 드라이버(battle_scene_skill_tooltip_driver)의 인자 2개 호출이 그대로 등장 곡선을 탄다.

const Host := preload("res://scripts/hud/skill_orb_tooltip_overlay_host.gd")
const Driver := preload("res://scripts/core/battle_scene_skill_tooltip_driver.gd")

var _failures: Array[String] = []


class FakeRegistry:
	extends RefCounted
	var host: Object
	func get_instance(key: String) -> Object:
		if key == "skill_orb_tooltip_overlay_host":
			return host
		return null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var owner := Node2D.new()
	owner.name = "TooltipRevealOwner"
	root.add_child(owner)
	_curve_and_rearm(owner)
	await _driver_path(owner)
	owner.queue_free()
	await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("skill_orb_tooltip_reveal_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _curve_and_rearm(owner: Node) -> void:
	var host: Object = Host.new()
	host.queue_redraw(owner, null, 1000)
	var overlay: Node2D = owner.get_node_or_null("SkillOrbTooltipOverlay") as Node2D
	_expect(overlay != null and overlay.visible, "curve: the first hover shows the overlay")
	if overlay == null:
		return
	_expect(overlay.top_level and overlay.z_index == 1000, "curve: overlay keeps its top-level z 1000 contract")
	_expect(overlay.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF, "curve: physics interpolation is off for the moving overlay")
	_expect(overlay.modulate.a < 0.05 and overlay.position.y > 7.5, "curve: the first frame starts transparent and 8px low (a=%.2f y=%.1f)" % [overlay.modulate.a, overlay.position.y])
	host.queue_redraw(owner, null, 1070)
	_expect(overlay.modulate.a > 0.5 and overlay.modulate.a < 1.0, "curve: mid-reveal is partly visible (a=%.2f)" % overlay.modulate.a)
	_expect(overlay.position.y > 0.0 and overlay.position.y < 4.0, "curve: mid-reveal has mostly risen (y=%.1f)" % overlay.position.y)
	host.queue_redraw(owner, null, 1140)
	_expect(is_equal_approx(overlay.modulate.a, 1.0) and is_zero_approx(overlay.position.y), "curve: settled after 0.14s")
	host.queue_redraw(owner, null, 1600)
	_expect(is_equal_approx(overlay.modulate.a, 1.0), "curve: a continuing hover does not re-reveal")

	host.hide(1600)
	_expect(not overlay.visible, "close: hide is immediate")
	_expect(is_equal_approx(overlay.modulate.a, 1.0) and is_zero_approx(overlay.position.y), "close: hide resets alpha and position")
	host.queue_redraw(owner, null, 1700) # 0.1초 뒤 다른 구슬
	_expect(is_equal_approx(overlay.modulate.a, 1.0), "rearm: sweeping to the next orb within 0.18s shows it at once (no flicker)")
	host.hide(1700)
	host.queue_redraw(owner, null, 2400) # 0.7초 뒤 새 호버
	_expect(overlay.modulate.a < 0.05, "rearm: a fresh hover after a real pause reveals again")
	host.clear()


func _driver_path(owner: Node) -> void:
	var host: Object = Host.new()
	var registry := FakeRegistry.new()
	registry.host = host
	var driver: Object = Driver.new()
	driver.queue_tooltip_overlay_redraw(owner, registry)
	var just_shown: float = host.get_reveal_progress()
	_expect(just_shown < 0.5, "driver: the production two-argument call enters the reveal curve (progress %.2f)" % just_shown)
	await create_timer(0.25).timeout
	driver.queue_tooltip_overlay_redraw(owner, registry)
	_expect(is_equal_approx(float(host.get_reveal_progress()), 1.0), "driver: the reveal settles in real time")
	driver.hide_tooltip_overlay(registry)
	_expect(is_zero_approx(float(host.get_reveal_progress())), "driver: the production hide closes at once")
	host.clear()


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("skill_orb_tooltip_reveal_smoke: " + message)
