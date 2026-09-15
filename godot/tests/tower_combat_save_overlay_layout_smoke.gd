extends SceneTree

# 저장 실패/대기 모달은 뷰포트 캔버스(2020x1246) 안의 플레이필드 변환
# (game_offset/render_scale) 위에 놓여야 한다. (0,0)·760x750 항등이면 캔버스
# 좌측 상단에 별도 화면처럼 뜬다(F5 지굴왕 → 라운드 종료 → 저장 실패 보고).

const Overlay := preload("res://scripts/tower_ascent/tower_combat_save_overlay.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")


class WidthOwner:
	extends Node2D
	var playfield_width := 760.0


class FakeGate:
	extends RefCounted
	signal wait_state_changed
	var wait_state := "idle"
	var polls := 0

	func poll_wait() -> void:
		polls += 1

	func detach_scene(_flush_pending: bool = false) -> void:
		pass

	func set_state(value: String) -> void:
		wait_state = value
		wait_state_changed.emit()


class FakeRegistry:
	extends RefCounted
	var layout: RefCounted = ViewLayout.new()
	var lookups := 0

	func get_instance(key: String) -> Object:
		lookups += 1
		return layout if key == "battle_view_layout" else null


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var owner := WidthOwner.new()
	owner.name = "main"
	root.add_child(owner)
	var registry := FakeRegistry.new()
	var gate := FakeGate.new()
	var overlay: Control = Overlay.prepare(owner, gate, registry)
	_expect(overlay != null and overlay.get_parent() == owner, "prepare should attach the overlay under the battle owner")
	gate.set_state("failed")
	var view_size: Vector2 = overlay.get_viewport_rect().size
	var layout: Dictionary = registry.layout.build_game_layout(view_size, 760.0, 750.0)
	var playfield_rect := Rect2(layout.game_offset, layout.game_size)
	_expect(view_size != Vector2(760.0, 750.0), "headless viewport must differ from the 760x750 canvas so the transform is observable (view=%s)" % [view_size])
	_expect(layout.game_offset != Vector2.ZERO or not is_equal_approx(float(layout.render_scale), 1.0), "playfield layout must be non-identity in this viewport (offset=%s scale=%s)" % [layout.game_offset, layout.render_scale])
	_expect(overlay.visible, "failed gate state should show the overlay")
	_expect(overlay.position.is_equal_approx(layout.game_offset), "overlay position should equal the playfield game_offset (got %s want %s)" % [overlay.position, layout.game_offset])
	_expect(overlay.scale.is_equal_approx(Vector2.ONE * float(layout.render_scale)), "overlay scale should equal the playfield render_scale (got %s want %s)" % [overlay.scale, layout.render_scale])
	_expect(overlay.get_global_rect().is_equal_approx(playfield_rect), "overlay global rect should coincide with the playfield rect (got %s want %s)" % [overlay.get_global_rect(), playfield_rect])
	_expect(playfield_rect.encloses(overlay.retry_button.get_global_rect()), "retry button should land inside the playfield rect")
	_expect(playfield_rect.encloses(overlay.continue_button.get_global_rect()), "continue button should land inside the playfield rect")
	_expect(playfield_rect.encloses(overlay.title_label.get_global_rect()), "title label should land inside the playfield rect")

	# 모달이 열린 동안 창/전체화면 전환으로 플레이필드가 움직여도 매 프레임 재동기.
	overlay.position = Vector2.ZERO
	overlay.scale = Vector2.ONE
	overlay._process(0.016)
	_expect(gate.polls == 1, "process tick should still poll the gate once")
	_expect(overlay.position.is_equal_approx(layout.game_offset) and overlay.scale.is_equal_approx(Vector2.ONE * float(layout.render_scale)), "per-frame sync should re-apply the playfield transform")

	# PW-1: width changes move the clip and child anchors together, then restore.
	var retry_x: float = overlay.retry_button.position.x
	for width in [1000.0, 760.0]:
		owner.playfield_width = width
		overlay._sync_layout()
		var sized_layout: Dictionary = registry.layout.build_game_layout(view_size, width, 750.0)
		_expect(overlay.size == Vector2(width, 750.0), "save modal clip follows current field width")
		_expect(overlay.get_global_rect().is_equal_approx(Rect2(sized_layout.game_offset, sized_layout.game_size)), "save modal covers full current playfield")
		_expect(is_equal_approx(overlay.retry_button.position.x, retry_x + (width - 760.0) * 0.5), "save modal buttons remain centered after width change")

	# 역방향: registry 없는 픽스처 경로는 항등 변환을 유지한다(기존 wait 픽스처 계약).
	var bare_owner := Node2D.new()
	bare_owner.name = "bare"
	root.add_child(bare_owner)
	var bare_gate := FakeGate.new()
	var bare_overlay: Control = Overlay.prepare(bare_owner, bare_gate)
	bare_gate.set_state("failed")
	_expect(bare_overlay.position == Vector2.ZERO and bare_overlay.scale == Vector2.ONE, "without a registry the overlay keeps the identity transform")

	# 재-prepare 는 같은 노드를 재사용하고 registry 를 이어받는다.
	var again: Control = Overlay.prepare(owner, gate, null)
	_expect(again == overlay and again.registry == registry, "re-prepare without a registry should keep the existing overlay and its registry")

	owner.queue_free()
	bare_owner.queue_free()
	print("tower_combat_save_overlay_layout_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	push_error(message)
	quit(1)
