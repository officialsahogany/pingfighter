extends SceneTree

# ESC → 설정 → 게임 탭 씰 (사용자 2026-09-22): 투척류 아이템 조준 자동 / 수동 설정.
# 계약: (1) throw_aim_settings 저장소 = 기본 수동, 정규화, 순환, 초기화, 디스크 왕복.
# (2) 탭 순서·초점 수·키/패드/포인터 라우터가 게임 탭을 안다.
# (3) 오버레이가 알약 클릭·좌우·엔터·초기화로 저장소를 바꾸고 UI 소리를 낸다.
# (4) 7개 언어 모두 문구가 있고, 게임 탭 기하가 언어 탭·초기화 버튼과 겹치지 않으며 실제 _draw 를 통과한다.
# 저장소 파일은 씰 전후로 바이트 백업·복원한다(user:// 는 스모크 간 비격리).

const ThrowAimSettings := preload("res://scripts/core/throw_aim_settings.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const Overlay := preload("res://scripts/hud/pause_menu_overlay.gd")
const NavigationPolicy := preload("res://scripts/hud/pause_menu_options_navigation_policy.gd")
const InputRouter := preload("res://scripts/hud/pause_menu_input_command_router.gd")
const PointerRouter := preload("res://scripts/hud/pause_menu_pointer_command_router.gd")
const Layout := preload("res://scripts/hud/pause_menu_overlay_layout.gd")
const ContentCatalog := preload("res://scripts/hud/pause_menu_content_catalog.gd")
const GameSettingsController := preload("res://scripts/hud/pause_menu_game_settings_controller.gd")

const VIEW_SIZE := Vector2(900.0, 600.0)
const LOCALE_KEYS: Array[String] = [
	"settings.tab.game",
	"settings.desc.game_throw_aim",
	"settings.desc.game_back",
	"game.throw_aim",
	"game.throw_aim.auto",
	"game.throw_aim.manual",
	"game.throw_aim.note.auto",
	"game.throw_aim.note.manual",
]

var _failures: Array[String] = []
var _settings_backup: PackedByteArray = PackedByteArray()
var _settings_existed := false


class FakeAudio:
	extends RefCounted

	var ui_confirm_count := 0
	var ui_move_count := 0
	var ui_back_count := 0

	func play_ui_confirm() -> void:
		ui_confirm_count += 1

	func play_ui_move() -> void:
		ui_move_count += 1

	func play_ui_back() -> void:
		ui_back_count += 1


class FakeRegistry:
	extends RefCounted

	var audio := FakeAudio.new()

	func get_instance(key: String) -> Object:
		if key == "game_audio":
			return audio
		return null


class ProbeCanvas:
	extends Node2D

	var overlay: Object = null
	var snapshot: Dictionary = {}
	var draw_calls := 0

	func _draw() -> void:
		draw_calls += 1
		var panel: Rect2 = Layout.get_options_panel_rect(VIEW_SIZE)
		overlay._options_renderer.draw_window(self, overlay._get_ui_font(), panel, Vector2(-100.0, -100.0), snapshot)


func _init() -> void:
	_backup_settings_file()
	ThrowAimSettings.clear_cache_for_tests()
	_verify_settings_store()
	_verify_navigation_and_routers()
	_verify_overlay_commands()
	_verify_localization_and_geometry()
	_verify_game_tab_draws()


func _finish() -> void:
	_restore_settings_file()
	ThrowAimSettings.clear_cache_for_tests()
	if _failures.is_empty():
		print("pause_menu_game_tab_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _backup_settings_file() -> void:
	_settings_existed = FileAccess.file_exists(ThrowAimSettings.SETTINGS_PATH)
	if _settings_existed:
		_settings_backup = FileAccess.get_file_as_bytes(ThrowAimSettings.SETTINGS_PATH)
	# 씰은 빈 상태(파일 없음)에서 시작한다.
	if _settings_existed:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ThrowAimSettings.SETTINGS_PATH))


func _restore_settings_file() -> void:
	var absolute := ProjectSettings.globalize_path(ThrowAimSettings.SETTINGS_PATH)
	if _settings_existed:
		var file := FileAccess.open(ThrowAimSettings.SETTINGS_PATH, FileAccess.WRITE)
		if file != null:
			file.store_buffer(_settings_backup)
			file.close()
	elif FileAccess.file_exists(ThrowAimSettings.SETTINGS_PATH):
		DirAccess.remove_absolute(absolute)


func _verify_settings_store() -> void:
	_expect(ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "no settings file must default to manual (pointer) aim")
	_expect(ThrowAimSettings.is_manual_throw_aim(), "default mode reports manual")
	_expect(ThrowAimSettings.set_throw_aim_mode("auto") == ThrowAimSettings.THROW_AIM_MODE_AUTO, "set auto returns auto")
	_expect(not ThrowAimSettings.is_manual_throw_aim(), "auto mode reports not manual")
	ThrowAimSettings.clear_cache_for_tests()
	_expect(ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_AUTO, "auto mode must survive a disk round trip")
	_expect(ThrowAimSettings.normalize_throw_aim_mode(" AUTO ") == "auto", "normalize trims and lowercases")
	_expect(ThrowAimSettings.normalize_throw_aim_mode("garbage") == ThrowAimSettings.THROW_AIM_MODE_DEFAULT, "unknown mode falls back to the default")
	_expect(ThrowAimSettings.set_throw_aim_mode("garbage") == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "setting garbage stores the default")
	_expect(ThrowAimSettings.cycle_throw_aim_mode(1) == ThrowAimSettings.THROW_AIM_MODE_AUTO, "cycle from manual wraps to auto")
	_expect(ThrowAimSettings.cycle_throw_aim_mode(1) == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "cycle from auto goes to manual")
	_expect(ThrowAimSettings.cycle_throw_aim_mode(-1) == ThrowAimSettings.THROW_AIM_MODE_AUTO, "backward cycle from manual goes to auto")
	_expect(ThrowAimSettings.cycle_throw_aim_mode(0) == ThrowAimSettings.THROW_AIM_MODE_AUTO, "zero direction keeps the mode")
	_expect(ThrowAimSettings.reset_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "reset restores manual")
	var controller := GameSettingsController.new()
	_expect(controller.sync() == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "controller sync reads the store")
	_expect(controller.cycle(1) == ThrowAimSettings.THROW_AIM_MODE_AUTO and not controller.is_manual(), "controller cycle writes through")
	_expect(controller.get_mode_label() != "" and controller.get_mode_note() != "", "controller exposes a label and a note")
	_expect(controller.get_mode_label(ThrowAimSettings.THROW_AIM_MODE_AUTO) != controller.get_mode_label(ThrowAimSettings.THROW_AIM_MODE_MANUAL), "auto and manual labels differ")
	_expect(controller.reset() == ThrowAimSettings.THROW_AIM_MODE_MANUAL and ThrowAimSettings.is_manual_throw_aim(), "controller reset writes through")


func _verify_navigation_and_routers() -> void:
	_expect(NavigationPolicy.get_tabs().has(NavigationPolicy.TAB_GAME), "game tab must be in the settings tab cycle")
	_expect(NavigationPolicy.get_feedback_count("options:game", 0) == NavigationPolicy.GAME_FOCUS_COUNT, "game feedback scope exposes the throw-aim row and back")
	var router := InputRouter.new()
	var device := NavigationPolicy.DEVICE_KEYBOARD_MOUSE
	_expect_command(router.route_key(_key(KEY_DOWN), true, NavigationPolicy.TAB_GAME, 0, device), InputRouter.COMMAND_MOVE_OPTIONS_FOCUS, "game down")
	_expect_direction(router.route_key(_key(KEY_RIGHT), true, NavigationPolicy.TAB_GAME, 0, device), InputRouter.COMMAND_ADJUST_GAME, 1, "game right on the throw-aim row")
	_expect_direction(router.route_key(_key(KEY_LEFT), true, NavigationPolicy.TAB_GAME, 0, device), InputRouter.COMMAND_ADJUST_GAME, -1, "game left on the throw-aim row")
	_expect_command(router.route_key(_key(KEY_RIGHT), true, NavigationPolicy.TAB_GAME, NavigationPolicy.GAME_BACK_FOCUS, device), InputRouter.COMMAND_NONE, "game right on back does nothing")
	_expect_command(router.route_key(_key(KEY_ENTER), true, NavigationPolicy.TAB_GAME, 0, device), InputRouter.COMMAND_ACTIVATE_GAME, "game confirm")
	_expect_command(router.route_key(_key(KEY_TAB), true, NavigationPolicy.TAB_GAME, 0, device), InputRouter.COMMAND_SWITCH_TAB, "tab key still switches tabs on the game tab")
	_expect_direction(router.route_gamepad(_joy(JOY_BUTTON_DPAD_RIGHT), true, NavigationPolicy.TAB_GAME, 0, device), InputRouter.COMMAND_ADJUST_GAME, 1, "game gamepad right")
	_expect_command(router.route_gamepad(_joy(JOY_BUTTON_A), true, NavigationPolicy.TAB_GAME, 1, device), InputRouter.COMMAND_ACTIVATE_GAME, "game gamepad confirm")
	var pointer := PointerRouter.new()
	var panel: Rect2 = Layout.get_options_panel_rect(VIEW_SIZE)
	var tab_command: Dictionary = pointer.route_options_click(Layout.get_game_tab_rect(panel).get_center(), NavigationPolicy.TAB_SOUND, device, VIEW_SIZE)
	_expect_command(tab_command, PointerRouter.COMMAND_SELECT_TAB, "game tab click")
	_expect(str(tab_command.get("tab", "")) == NavigationPolicy.TAB_GAME, "game tab click carries the game tab")
	var auto_command: Dictionary = pointer.route_options_click(Layout.get_game_throw_aim_auto_rect(panel).get_center(), NavigationPolicy.TAB_GAME, device, VIEW_SIZE)
	_expect_command(auto_command, PointerRouter.COMMAND_SET_THROW_AIM_MODE, "auto pill click")
	_expect(str(auto_command.get("mode", "")) == ThrowAimSettings.THROW_AIM_MODE_AUTO and int(auto_command.get("focus", -1)) == 0, "auto pill click carries mode and focus")
	var manual_command: Dictionary = pointer.route_options_click(Layout.get_game_throw_aim_manual_rect(panel).get_center(), NavigationPolicy.TAB_GAME, device, VIEW_SIZE)
	_expect(str(manual_command.get("mode", "")) == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "manual pill click carries manual")
	_expect_command(pointer.route_options_click(Layout.get_game_back_button_rect(panel).get_center(), NavigationPolicy.TAB_GAME, device, VIEW_SIZE), InputRouter.COMMAND_CLOSE_OPTIONS, "game back click")
	_expect_command(pointer.route_options_click(panel.position + Vector2(40.0, 400.0), NavigationPolicy.TAB_GAME, device, VIEW_SIZE), InputRouter.COMMAND_NONE, "empty game area click does nothing")
	_expect(ContentCatalog.get_focused_option_description(NavigationPolicy.TAB_GAME, 0, device) != "", "throw-aim row has a readout description")
	_expect(ContentCatalog.get_focused_option_description(NavigationPolicy.TAB_GAME, 1, device) != "", "game back row has a readout description")


func _verify_overlay_commands() -> void:
	ThrowAimSettings.set_throw_aim_mode(ThrowAimSettings.THROW_AIM_MODE_MANUAL)
	var overlay: Object = Overlay.new()
	var registry := FakeRegistry.new()
	var panel: Rect2 = overlay._get_options_panel_rect(VIEW_SIZE)
	_expect(overlay._select_options_tab(Overlay.OPTIONS_TAB_GAME, null, registry), "selecting the game tab reports a change")
	_expect(overlay.options_tab == Overlay.OPTIONS_TAB_GAME and overlay.options_focus == 0, "game tab selected with focus on the throw-aim row")
	_expect(overlay.throw_aim_mode == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "tab selection syncs the stored mode")
	var confirm_before: int = registry.audio.ui_confirm_count
	overlay._handle_options_click(overlay._get_game_throw_aim_auto_rect(panel).get_center(), null, registry, VIEW_SIZE)
	_expect(overlay.throw_aim_mode == ThrowAimSettings.THROW_AIM_MODE_AUTO and ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_AUTO, "auto pill click stores auto")
	_expect(registry.audio.ui_confirm_count == confirm_before + 1, "auto pill click plays one confirm cue")
	overlay._handle_options_click(overlay._get_game_throw_aim_manual_rect(panel).get_center(), null, registry, VIEW_SIZE)
	_expect(ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "manual pill click stores manual")
	var move_before: int = registry.audio.ui_move_count
	overlay._handle_options_key_input(_key(KEY_RIGHT), null, registry)
	_expect(ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_AUTO, "right arrow on the throw-aim row cycles to auto")
	_expect(registry.audio.ui_move_count == move_before + 1, "keyboard cycle plays a move cue")
	overlay._handle_options_key_input(_key(KEY_ENTER), null, registry)
	_expect(ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "enter on the throw-aim row cycles back to manual")
	overlay._handle_options_key_input(_key(KEY_DOWN), null, registry)
	_expect(overlay.options_focus == NavigationPolicy.GAME_BACK_FOCUS, "down arrow moves to the back row")
	overlay._handle_options_key_input(_key(KEY_RIGHT), null, registry)
	_expect(ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "right arrow on the back row does not change the mode")
	ThrowAimSettings.set_throw_aim_mode(ThrowAimSettings.THROW_AIM_MODE_AUTO)
	overlay._sync_game_settings()
	overlay._reset_current_tab_to_defaults(null, registry)
	_expect(ThrowAimSettings.get_throw_aim_mode() == ThrowAimSettings.THROW_AIM_MODE_MANUAL and overlay.throw_aim_mode == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "game tab reset restores manual")
	var snapshot: Dictionary = overlay._build_options_render_snapshot(registry)
	_expect(str(snapshot.get("game_tab_label", "")) != "" and str(snapshot.get("throw_aim_label", "")) != "", "snapshot carries the game tab and row labels")
	_expect(str(snapshot.get("throw_aim_mode", "")) == ThrowAimSettings.THROW_AIM_MODE_MANUAL, "snapshot carries the live mode")
	_expect(str(snapshot.get("throw_aim_auto_label", "")) != str(snapshot.get("throw_aim_manual_label", "")), "snapshot carries distinct pill labels")
	_expect(str(snapshot.get("throw_aim_note", "")) != "", "snapshot carries the mode note")
	_expect(overlay._get_focused_option_description(Overlay.OPTIONS_TAB_GAME, 0) != "", "overlay readout for the throw-aim row")


func _verify_localization_and_geometry() -> void:
	for locale in [LanguageSettings.LANGUAGE_KOREAN, LanguageSettings.LANGUAGE_ENGLISH, LanguageSettings.LANGUAGE_CHINESE, LanguageSettings.LANGUAGE_JAPANESE, LanguageSettings.LANGUAGE_SPANISH, LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL, LanguageSettings.LANGUAGE_RUSSIAN]:
		var table: Dictionary = LanguageSettingsData.TEXT.get(locale, {})
		for key in LOCALE_KEYS:
			_expect(table.has(key) and str(table[key]) != "", "%s must localize %s" % [locale, key])
	var korean: Dictionary = LanguageSettingsData.TEXT.get(LanguageSettings.LANGUAGE_KOREAN, {})
	_expect(str(korean.get("settings.tab.game", "")) == "게임", "Korean game tab label")
	_expect(str(korean.get("game.throw_aim.auto", "")) == "자동 조준" and str(korean.get("game.throw_aim.manual", "")) == "수동 조준", "Korean pill labels")
	var overlay: Object = Overlay.new()
	var panel: Rect2 = overlay._get_options_panel_rect(VIEW_SIZE)
	var game_tab: Rect2 = overlay._get_game_tab_rect(panel)
	_expect(not game_tab.intersects(overlay._get_language_tab_rect(panel)), "game tab must not overlap the language tab")
	_expect(not game_tab.intersects(overlay._get_reset_button_rect(panel)), "game tab must not overlap the reset button")
	_expect(not overlay._get_game_throw_aim_auto_rect(panel).intersects(overlay._get_game_throw_aim_manual_rect(panel)), "auto and manual pills must not overlap")
	var content_rect := Rect2(panel.position + Vector2(28.0, 84.0), Vector2(panel.size.x - 56.0, panel.size.y - 166.0))
	for rect in [overlay._get_game_throw_aim_auto_rect(panel), overlay._get_game_throw_aim_manual_rect(panel), overlay._get_game_note_rect(panel)]:
		_expect(content_rect.encloses(rect), "game tab row %s must sit inside the content card" % str(rect))


func _verify_game_tab_draws() -> void:
	var overlay: Object = Overlay.new()
	var registry := FakeRegistry.new()
	overlay._select_options_tab(Overlay.OPTIONS_TAB_GAME, null, registry)
	var probe := ProbeCanvas.new()
	probe.overlay = overlay
	probe.snapshot = overlay._build_options_render_snapshot(registry)
	root.add_child(probe)
	probe.queue_redraw()
	Callable(self, "_finish_after_probe").bind(probe).call_deferred()


func _finish_after_probe(probe: Node2D) -> void:
	var frames := 0
	while probe.draw_calls == 0 and frames < 30:
		await process_frame
		frames += 1
	_expect(probe.draw_calls > 0, "game tab must survive a real options window _draw pass (tab icon + pills + note + back)")
	probe.queue_free()
	await process_frame
	_finish()


func _key(keycode: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	return event


func _joy(button: int) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event


func _expect_command(command: Dictionary, expected: StringName, label: String) -> void:
	_expect(StringName(command.get("command", &"")) == expected, "%s should route to %s (got %s)" % [label, expected, str(command.get("command", ""))])


func _expect_direction(command: Dictionary, expected: StringName, direction: int, label: String) -> void:
	_expect_command(command, expected, label)
	_expect(int(command.get("direction", 0)) == direction, "%s should carry direction %d" % [label, direction])


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
