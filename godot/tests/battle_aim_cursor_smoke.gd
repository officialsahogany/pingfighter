extends SceneTree

# 호란 전투 조준 커서 씰 (사용자 제안 2026-09-23).
# 1) 자산: Image 임포트·48px·핫스폿 픽셀이 붉고 불투명·모서리 투명.
# 2) 판정표: 호란 × 포인터 플랫폼 × 전투 진행 8칸 중 1칸만 켜짐.
# 3) 상태기계: 바뀔 때만 OS 에 반영(같은 판정 반복 = 재설치 0).
# 4) 생산 경로: BattleSceneFrameController.process_physics 의 게이트 결과가 커서를 켜고 끈다
#    (모달 = 끔, 닫힘 = 켬, 다른 캐릭터 = 끔, 전투 미초기화 = 끔).
# 5) 씬 퇴장: BattleSceneTeardownLifecycle.exit_tree 가 전역 커서를 되돌린다.

const BattleAimCursor := preload("res://scripts/core/battle_aim_cursor.gd")
const BattleSceneFrameController := preload("res://scripts/core/battle_scene_frame_controller.gd")
const BattleSceneModalGateController := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const BattleSceneTeardownLifecycle := preload("res://scripts/core/battle_scene_teardown_lifecycle.gd")

var _failures: Array[String] = []
var _battle_initialized := true


class FakeOwner:
	extends RefCounted

	var selected_character_type := "soldier"
	var active_item_slots: Array = []

	func queue_redraw() -> void:
		pass

	func get_viewport_rect() -> Rect2:
		return Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))


class FakeMythicRuntime:
	extends RefCounted

	var acquisition_active := false

	func is_acquisition_cinematic_active() -> bool:
		return acquisition_active


class FakeUpdateDriver:
	extends RefCounted

	var update_calls := 0

	func update(_owner: Object, _registry: Object, _delta: float) -> void:
		update_calls += 1


class FakeRegistry:
	extends RefCounted

	var modal_gate := BattleSceneModalGateController.new()
	var mythic_runtime := FakeMythicRuntime.new()
	var update_driver := FakeUpdateDriver.new()

	func get_instance(key: String) -> Object:
		match key:
			"battle_scene_modal_gate_controller":
				return modal_gate
			"mythic_item_runtime":
				return mythic_runtime
			"battle_scene_update_driver":
				return update_driver
		return null


func _init() -> void:
	_verify_asset_contract()
	_verify_truth_table()
	_verify_headless_is_not_pointer_platform()
	BattleAimCursor.set_pointer_platform_override_for_test(1)
	_verify_state_machine_changes_only()
	_verify_frame_controller_gate_drives_cursor()
	_verify_teardown_releases_global_cursor()
	BattleAimCursor.set_pointer_platform_override_for_test(0)
	_verify_no_pointer_platform_never_installs()
	BattleAimCursor.set_pointer_platform_override_for_test(-1)
	BattleAimCursor.release_static()

	if _failures.is_empty():
		print("battle_aim_cursor_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_asset_contract() -> void:
	var import_text := FileAccess.get_file_as_string(BattleAimCursor.RETICLE_IMAGE_PATH + ".import")
	_expect(
		import_text.contains("importer=\"image\""),
		"reticle must import as Image (Texture2D would GPU-read back on every install)"
	)
	var loaded: Variant = load(BattleAimCursor.RETICLE_IMAGE_PATH)
	_expect(loaded is Image, "reticle path should load as Image, got %s" % type_string(typeof(loaded)))
	var image: Image = BattleAimCursor.RETICLE_IMAGE
	_expect(image != null, "RETICLE_IMAGE preload should not be null")
	if image == null:
		return
	_expect(image.get_size() == Vector2i(48, 48), "reticle should be 48x48, got %s" % str(image.get_size()))
	var hotspot := Vector2i(BattleAimCursor.CURSOR_HOTSPOT)
	_expect(hotspot == Vector2i(24, 24), "hotspot should be the reticle center (24,24)")
	_expect(
		Rect2i(Vector2i.ZERO, image.get_size()).has_point(hotspot),
		"hotspot must sit inside the cursor image"
	)
	var work := image.duplicate() as Image
	if work.is_compressed():
		work.decompress()
	var center := work.get_pixelv(hotspot)
	_expect(center.a > 0.95, "hotspot pixel should be opaque (aim point visible), alpha=%.3f" % center.a)
	_expect(
		center.r > center.g + 0.35 and center.r > center.b + 0.35,
		"hotspot pixel should be the red aim dot, got %s" % str(center)
	)
	for corner in [Vector2i(0, 0), Vector2i(47, 0), Vector2i(0, 47), Vector2i(47, 47)]:
		_expect(work.get_pixelv(corner).a < 0.02, "corner %s should be transparent" % str(corner))
	var red_pixels := 0
	for y in range(work.get_height()):
		for x in range(work.get_width()):
			var c := work.get_pixel(x, y)
			if c.a > 0.9 and c.r > 0.7 and c.g < 0.4 and c.b < 0.4:
				red_pixels += 1
	_expect(red_pixels >= 150, "reticle should read as a red crosshair (red px=%d)" % red_pixels)


func _verify_truth_table() -> void:
	for commando in [false, true]:
		for platform in [false, true]:
			for live in [false, true]:
				var expected: bool = commando and platform and live
				_expect(
					BattleAimCursor.should_show(commando, platform, live) == expected,
					"should_show(%s,%s,%s) should be %s" % [commando, platform, live, expected]
				)


func _verify_headless_is_not_pointer_platform() -> void:
	BattleAimCursor.set_pointer_platform_override_for_test(-1)
	_expect(
		not BattleAimCursor.is_pointer_platform(),
		"headless display server must not count as a pointer platform"
	)
	var owner := FakeOwner.new()
	var cursor: Object = BattleAimCursor.new()
	var before := BattleAimCursor.get_install_count()
	cursor.reconcile(owner, true)
	_expect(not BattleAimCursor.is_installed(), "headless run must never install the OS reticle")
	_expect(BattleAimCursor.get_install_count() == before, "headless run must not call set_custom_mouse_cursor")


func _verify_state_machine_changes_only() -> void:
	BattleAimCursor.release_static()
	var owner := FakeOwner.new()
	var cursor: Object = BattleAimCursor.new()
	var base := BattleAimCursor.get_install_count()
	cursor.reconcile(owner, true)
	_expect(BattleAimCursor.is_installed(), "Horan in live combat should install the reticle")
	_expect(BattleAimCursor.get_install_count() == base + 1, "first live tick should install exactly once")
	for _i in range(5):
		cursor.reconcile(owner, true)
	_expect(BattleAimCursor.get_install_count() == base + 1, "repeated live ticks must not reinstall the cursor")
	cursor.reconcile(owner, false)
	_expect(not BattleAimCursor.is_installed(), "blocked tick should restore the arrow")
	cursor.reconcile(owner, true)
	_expect(BattleAimCursor.get_install_count() == base + 2, "returning to combat should reinstall once")
	owner.selected_character_type = "smasher"
	cursor.reconcile(owner, true)
	_expect(not BattleAimCursor.is_installed(), "non-Horan characters keep the arrow")
	owner.selected_character_type = "commando"
	cursor.reconcile(owner, true)
	_expect(BattleAimCursor.is_installed(), "commando alias should normalize to Horan")
	BattleAimCursor.release_static()
	_expect(not BattleAimCursor.is_installed(), "release_static should restore the arrow")
	BattleAimCursor.release_static()
	_expect(not BattleAimCursor.is_installed(), "release_static should be idempotent")


func _verify_frame_controller_gate_drives_cursor() -> void:
	BattleAimCursor.release_static()
	var controller: Object = BattleSceneFrameController.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var callbacks := {
		"is_battle_initialized": Callable(self, "_is_battle_initialized"),
		"is_stage_landing_intro_started": Callable(self, "_return_true"),
	}
	var getter := Callable(registry, "get_instance")
	_battle_initialized = true

	controller.process_physics(1.0 / 60.0, owner, registry, getter, callbacks)
	_expect(registry.update_driver.update_calls == 1, "fixture should reach the live update path")
	_expect(BattleAimCursor.is_installed(), "live physics tick should install the Horan reticle")

	registry.mythic_runtime.acquisition_active = true
	controller.process_physics(1.0 / 60.0, owner, registry, getter, callbacks)
	_expect(registry.update_driver.update_calls == 1, "modal tick should be gate-blocked")
	_expect(not BattleAimCursor.is_installed(), "blocking modal should restore the arrow for menu clicks")

	registry.mythic_runtime.acquisition_active = false
	controller.process_physics(1.0 / 60.0, owner, registry, getter, callbacks)
	_expect(BattleAimCursor.is_installed(), "closing the modal should bring the reticle back")

	_battle_initialized = false
	controller.process_physics(1.0 / 60.0, owner, registry, getter, callbacks)
	_expect(not BattleAimCursor.is_installed(), "uninitialized battle (intro gate) should keep the arrow")
	_battle_initialized = true

	owner.selected_character_type = "viper"
	controller.process_physics(1.0 / 60.0, owner, registry, getter, callbacks)
	_expect(registry.update_driver.update_calls == 3, "viper tick should still run the live update path")
	_expect(not BattleAimCursor.is_installed(), "other characters in live combat keep the arrow")
	owner.selected_character_type = "soldier"
	controller.process_physics(1.0 / 60.0, owner, registry, getter, callbacks)
	_expect(BattleAimCursor.is_installed(), "Horan live tick should reinstall after the viper leg")


func _verify_teardown_releases_global_cursor() -> void:
	_expect(BattleAimCursor.is_installed(), "teardown leg needs an installed reticle to be non-vacuous")
	BattleSceneTeardownLifecycle.new().exit_tree(null, null, Callable(), {})
	_expect(not BattleAimCursor.is_installed(), "battle scene exit must restore the process-global arrow")


func _verify_no_pointer_platform_never_installs() -> void:
	BattleAimCursor.release_static()
	var owner := FakeOwner.new()
	var cursor: Object = BattleAimCursor.new()
	var before := BattleAimCursor.get_install_count()
	cursor.reconcile(owner, true)
	_expect(not BattleAimCursor.is_installed(), "mobile/headless platform must never install the reticle")
	_expect(BattleAimCursor.get_install_count() == before, "no-pointer platform must not touch the OS cursor")


func _is_battle_initialized() -> bool:
	return _battle_initialized


func _return_true() -> bool:
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
