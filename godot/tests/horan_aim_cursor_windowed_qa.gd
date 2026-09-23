extends SceneTree

# 호란 전투 조준 커서 실창 QA (2026-09-23).
# 실제 Windows 디스플레이 서버(헤드리스 아님)에서 1층 전투를 호란으로 부트하고, 물리를 멈추지 않은 채
# 생산 게이트(battle_physics_gate_coordinator.should_block)가 OS 커서를 켜고 끄는지 본다:
#   인트로 동안 화살표 → 전투 진입 시 조준경 → 일시정지 메뉴 = 화살표 → 닫으면 조준경 → 씬 퇴장 = 화살표.
# 하드웨어 커서는 프레임버퍼에 그려지지 않아 캡처로는 못 본다. 사용자 마우스를 옮기지 않기 위해
# 커서 비트맵 판독(GetCursorInfo)은 하지 않고, 설치 상태·설치 횟수·엔진 오류 0건으로 판정한다.
# Env: HORAN_AIM_CURSOR_QA_OUTPUT = 절대 출력 경로.

const BattleAimCursor := preload("res://scripts/core/battle_aim_cursor.gd")

var _output: String = OS.get_environment("HORAN_AIM_CURSOR_QA_OUTPUT")
var _report: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if _output.is_empty():
		_fail("HORAN_AIM_CURSOR_QA_OUTPUT is required")
		return
	DirAccess.make_dir_recursive_absolute(_output)
	_report["display_server"] = DisplayServer.get_name()
	if not BattleAimCursor.is_pointer_platform():
		_fail("windowed desktop run must count as a pointer platform (display=%s)" % DisplayServer.get_name())
		return
	get_root().size = Vector2i(760, 750)
	var selection := get_root().get_node("GameSelectionState")
	selection.set_character({"id": "soldier", "runtime_id": "soldier", "name": "호란"})
	selection.set_stage(1)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	if change_scene_to_file("res://scenes/main.tscn") != OK:
		_fail("main scene failed to open")
		return
	var battle: Node = null
	var saw_arrow_before_live := false
	var boot_deadline := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < boot_deadline:
		battle = current_scene
		if battle != null and battle.has_method("_is_battle_initialized") and battle._is_battle_initialized():
			break
		if not BattleAimCursor.is_installed():
			saw_arrow_before_live = true
		await process_frame
	if battle == null or not battle._is_battle_initialized():
		_fail("production boot did not finish")
		return
	_report["arrow_before_live"] = saw_arrow_before_live
	var registry: Object = battle.get("gameplay_modules")
	var live_deadline := Time.get_ticks_msec() + 90000
	var live_wait_start := Time.get_ticks_msec()
	while Time.get_ticks_msec() < live_deadline and not BattleAimCursor.is_installed():
		await physics_frame
	if not BattleAimCursor.is_installed():
		_fail("reticle never installed once Horan combat went live (90s)")
		return
	_report["live_after_msec"] = Time.get_ticks_msec() - live_wait_start
	_report["installs_after_live"] = BattleAimCursor.get_install_count()
	for _i in range(30):
		await physics_frame
	if BattleAimCursor.get_install_count() != int(_report["installs_after_live"]):
		_fail("live combat ticks must not reinstall the cursor (installs %d -> %d)" % [
			int(_report["installs_after_live"]), BattleAimCursor.get_install_count()
		])
		return
	var pause_menu: Object = registry.get_instance("pause_menu_overlay")
	if pause_menu == null or not pause_menu.has_method("open"):
		_fail("pause_menu_overlay missing")
		return
	pause_menu.open()
	for _i in range(4):
		await physics_frame
	if BattleAimCursor.is_installed():
		_fail("opening the pause menu must restore the arrow")
		return
	_report["pause_restores_arrow"] = true
	pause_menu.close()
	for _i in range(4):
		await physics_frame
	if not BattleAimCursor.is_installed():
		_fail("closing the pause menu must bring the reticle back")
		return
	_report["resume_reinstalls"] = true
	_report["installs_after_resume"] = BattleAimCursor.get_install_count()
	battle.queue_free()
	await process_frame
	await process_frame
	if BattleAimCursor.is_installed():
		_fail("leaving the battle scene must restore the process-global arrow")
		return
	_report["scene_exit_restores_arrow"] = true
	var file := FileAccess.open(_output.path_join("aim_cursor_report.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(_report, "\t"))
	file.close()
	print("HORAN_AIM_CURSOR %s" % JSON.stringify(_report))
	print("horan_aim_cursor_windowed_qa: ok")
	get_root().get_node("ApplicationQuitCoordinator").request_quit(0)


func _fail(message: String) -> void:
	push_error("horan_aim_cursor_windowed_qa: " + message)
	BattleAimCursor.release_static()
	quit(1)
