extends Control

const PenguinLogoIntro := preload("res://scripts/core/penguin_logo_intro.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const CharacterSelectPrewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")
const LoadingCameoHost := preload("res://scripts/core/loading_cameo_host.gd")
const LoadingInkHazeHost := preload("res://scripts/core/loading_ink_haze_host.gd")
const MainMenuRevealEffect := preload("res://scripts/ui/main_menu_reveal_effect.gd")
const MenuShaderPrewarmer := preload("res://scripts/core/menu_shader_prewarmer.gd")
const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const MainMenuAudioController := preload(
	"res://scripts/audio/main_menu_audio_controller.gd"
)
const GamepadInput := preload("res://scripts/core/gamepad_input.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

const LOADING_PERCENT_RATE := 72.0
const LOADING_FINISH_PERCENT_RATE := 96.0
const MENU_INK_COVER_SECONDS := 0.40
const LOADING_INK_ALPHA := 0.65
const MAIN_MENU_SCENE_PATH := "res://scenes/main_menu.tscn"
const BGM_TOGGLE_KEY := KEY_B
const BGM_PRELOAD_LEAD_SECONDS := 5.0
const BGM_PRELOAD_MIN_PROGRESS := 0.05
const LOADING_FONT_PATHS := [
	"res://assets/fonts/NanumSquareB.ttf",
	"res://assets/fonts/PFStardust.ttf",
	"res://assets/fonts/NeoDunggeunmoPro.ttf",
]

@export var character_select_scene_path: String = "res://scenes/character_select.tscn"
@export var post_intro_scene_path: String = "res://scenes/main_menu.tscn"
@export var starting_stage: int = 1

var logo_intro: Object = PenguinLogoIntro.new()
var view_layout: Object = BattleViewLayout.new()
var character_select_prewarm: CharacterSelectPrewarm = CharacterSelectPrewarm.new()
var main_menu_audio_controller: MainMenuAudioController = MainMenuAudioController.new()
var transitioning: bool = false
var loading_character_select: bool = false
var loading_display_percent: int = 0
var loading_percent_accumulator: float = 0.0
var loading_target_progress: float = 0.0
var loading_elapsed: float = 0.0
var bgm_preload_started: bool = false
var loading_status_text: String = ""
var loading_font: Font = null
var loading_cameo_host: Node2D = null
var loading_ink_haze_host: Node2D = null
var loading_ink_haze_prewarm_cursor: int = 0
var loading_ink_haze_prewarm_finished := false
var loading_cameo_prewarm_finished := false
var loading_cover_elapsed := 0.0
var menu_change_pending := false
var menu_reveal_prewarmed := false
var prewarmed_menu_scene: PackedScene = null
var menu_shader_prewarmer: MenuShaderPrewarmer


func _get(property: StringName) -> Variant:
	if str(property) == "main_menu_bgm_muted":
		return main_menu_audio_controller.muted
	return null


func _ready() -> void:
	LoadingInkHazeHost.clear_menu_handoff()
	PerkConversionFlags.set_enabled(true)  # 패시브->퍽 전환 시스템 런타임 활성화 (앱 부팅 진입점)
	LanguageSettings.apply_saved_language()
	_configure_app_window()
	_restore_main_menu_bgm_muted()
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	_prepare_selection_state()
	if logo_intro != null and logo_intro.has_method("prewarm_assets"):
		logo_intro.prewarm_assets()
	_advance_loading_visual_prewarm()
	if logo_intro != null and logo_intro.has_method("begin") and bool(logo_intro.begin(self)):
		queue_redraw()
		return
	_begin_character_select_loading()


func _exit_tree() -> void:
	set_process(false)
	if logo_intro != null and logo_intro.has_method("cleanup"):
		logo_intro.cleanup()
	_release_loading_ink_haze_host()
	_release_loading_cameo_host()
	if character_select_prewarm != null:
		character_select_prewarm.cancel_and_drain_current_request()
	# SceneTree can tear down the outgoing boot scene while process-lifetime
	# resources (the adopted menu BGM player and loader caches) stay alive.
	# Release the short-lived RefCounted owners here instead of relying on the
	# engine's final ObjectDB shutdown order.
	logo_intro = null
	view_layout = null
	character_select_prewarm = null
	main_menu_audio_controller = null
	prewarmed_menu_scene = null
	menu_shader_prewarmer = null


func _process(delta: float) -> void:
	_advance_loading_visual_prewarm()
	if transitioning or menu_change_pending:
		return
	if loading_character_select:
		loading_elapsed += max(delta, 0.0)
		var loading_finished := true
		if character_select_prewarm != null and character_select_prewarm.has_method("update"):
			loading_finished = bool(character_select_prewarm.update())
		if loading_finished:
			loading_finished = _prewarm_menu_shaders_step()
		_refresh_loading_snapshot(loading_finished)
		_update_loading_display(delta, loading_finished)
		_consider_main_menu_bgm_preload(loading_finished)
		queue_redraw()
		if loading_finished and loading_display_percent >= 100:
			if post_intro_scene_path == MAIN_MENU_SCENE_PATH:
				if not menu_reveal_prewarmed:
					_prewarm_main_menu()
				loading_cover_elapsed += maxf(delta, 0.0)
				if loading_cover_elapsed >= MENU_INK_COVER_SECONDS and loading_ink_haze_prewarm_finished:
					_finish_menu_cover_after_draw()
			else:
				_go_to_character_select()
		return
	if logo_intro != null and logo_intro.has_method("is_active") and bool(logo_intro.is_active()):
		if logo_intro.has_method("update"):
			logo_intro.update(delta)
		queue_redraw()
		if logo_intro.has_method("is_active") and bool(logo_intro.is_active()):
			return
	_begin_character_select_loading()


func _gui_input(event: InputEvent) -> void:
	if _handle_fullscreen_toggle(event):
		accept_event()
		return
	if _handle_bgm_toggle(event):
		accept_event()
		return
	if transitioning:
		return
	if loading_character_select:
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed:
		_begin_character_select_loading()
		accept_event()
	elif GamepadInput.is_intro_skip_event(event):
		_begin_character_select_loading()
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
				_begin_character_select_loading()
				accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if _handle_fullscreen_toggle(event):
		return
	if _handle_bgm_toggle(event):
		return
	if transitioning:
		return
	if loading_character_select:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		_begin_character_select_loading()
		get_viewport().set_input_as_handled()
	elif GamepadInput.is_intro_skip_event(event):
		_begin_character_select_loading()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE:
				_begin_character_select_loading()
				get_viewport().set_input_as_handled()


func _handle_fullscreen_toggle(event: InputEvent) -> bool:
	if not _is_key_pressed(event, KEY_F11):
		return false
	if view_layout == null or not view_layout.has_method("toggle_fullscreen"):
		return false
	var window: Window = get_window()
	if window == null:
		return false
	view_layout.toggle_fullscreen(window)
	queue_redraw()
	get_viewport().set_input_as_handled()
	return true


func _handle_bgm_toggle(event: InputEvent) -> bool:
	if not _is_key_pressed(event, BGM_TOGGLE_KEY):
		return false
	_toggle_main_menu_bgm()
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
	return true


func _toggle_main_menu_bgm() -> bool:
	return main_menu_audio_controller.toggle_preloaded_bgm(get_tree())


func _is_key_pressed(event: InputEvent, keycode: int) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event: InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == keycode or key_event.physical_keycode == keycode


func _draw() -> void:
	var view_size := size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		view_size = get_viewport_rect().size
	if logo_intro != null and logo_intro.has_method("is_active") and bool(logo_intro.is_active()):
		if logo_intro.has_method("draw"):
			logo_intro.draw(self, view_size)
			return
	if loading_character_select:
		_draw_character_select_loading(view_size)
		return
	draw_rect(Rect2(Vector2.ZERO, view_size), Color.BLACK)


func _prepare_selection_state() -> void:
	var state := get_node_or_null("/root/GameSelectionState")
	if state != null and state.has_method("set_stage"):
		state.set_stage(starting_stage)


func _configure_app_window() -> void:
	var embedded := Engine.is_embedded_in_editor()
	var can_manage := false
	if view_layout != null and view_layout.has_method("_can_manage_os_window"):
		can_manage = view_layout._can_manage_os_window()
	if OS.get_environment("PINGFIGHTER_BOOT_WINDOW_DEBUG") == "1":
		print("[boot] embedded_in_editor=%s can_manage_window=%s window_mode=%s" % [
			str(embedded), str(can_manage),
			str(get_window().mode) if get_window() != null else "null",
		])
	if view_layout != null and view_layout.has_method("configure_window"):
		view_layout.configure_window(get_window())


func _begin_character_select_loading() -> void:
	if transitioning or loading_character_select:
		return
	_prepare_selection_state()
	loading_character_select = true
	loading_display_percent = 0
	loading_percent_accumulator = 0.0
	loading_target_progress = 0.0
	loading_elapsed = 0.0
	bgm_preload_started = false
	loading_status_text = ""
	_release_loading_ink_haze_host()
	_release_loading_cameo_host()
	_get_loading_font()
	_advance_loading_visual_prewarm()
	if logo_intro != null and logo_intro.has_method("cleanup"):
		logo_intro.cleanup()
	if character_select_prewarm != null and character_select_prewarm.has_method("begin"):
		character_select_prewarm.begin(character_select_scene_path)
	_refresh_loading_snapshot(false)
	queue_redraw()


func _go_to_character_select() -> void:
	if transitioning:
		return
	transitioning = true
	loading_character_select = false
	if post_intro_scene_path == MAIN_MENU_SCENE_PATH and is_instance_valid(loading_ink_haze_host):
		loading_ink_haze_host.publish_menu_handoff(loading_elapsed)
	else:
		LoadingInkHazeHost.clear_menu_handoff()
	_release_loading_ink_haze_host()
	_release_loading_cameo_host()
	var state := get_node_or_null("/root/GameSelectionState")
	if state != null:
		if state.has_method("set_stage"):
			state.set_stage(starting_stage)
		if state.has_method("request_skip_battle_logo_once"):
			state.request_skip_battle_logo_once()
	if logo_intro != null and logo_intro.has_method("cleanup"):
		logo_intro.cleanup()
	if post_intro_scene_path != "":
		var change_error := get_tree().change_scene_to_file(post_intro_scene_path)
		if change_error != OK:
			LoadingInkHazeHost.clear_menu_handoff()
			transitioning = false
			menu_change_pending = false
			loading_character_select = true
	elif character_select_scene_path != "":
		var loaded_scene: PackedScene = null
		if character_select_prewarm != null and character_select_prewarm.has_method("get_loaded_scene"):
			loaded_scene = character_select_prewarm.get_loaded_scene()
		if loaded_scene != null:
			get_tree().change_scene_to_packed(loaded_scene)
		else:
			get_tree().change_scene_to_file(character_select_scene_path)


func _prewarm_menu_shaders_step() -> bool:
	if menu_shader_prewarmer == null:
		menu_shader_prewarmer = MenuShaderPrewarmer.new()
		add_child(menu_shader_prewarmer)
	return menu_shader_prewarmer.is_complete()


func _prewarm_main_menu() -> void:
	MainMenuRevealEffect.prewarm_assets()
	# Keep the PackedScene strongly referenced through change_scene_to_file's
	# cache lookup. Parsing menu dependencies must happen under loading cover.
	prewarmed_menu_scene = load(MAIN_MENU_SCENE_PATH) as PackedScene
	menu_reveal_prewarmed = true


func _finish_menu_cover_after_draw() -> void:
	menu_change_pending = true
	# Publish the frame actually shown at full alpha, not an undrawn process tick.
	if DisplayServer.get_name() == "headless":
		var host := _ensure_loading_ink_haze_host()
		host.show_loading(size, loading_elapsed, false, true, 1.0, LoadingInkHazeHost.MENU_PREFER_LIVE_VIEWPORT)
		await get_tree().process_frame
	else:
		await RenderingServer.frame_post_draw
	if is_inside_tree():
		_go_to_character_select()


func _refresh_loading_snapshot(loading_finished: bool) -> void:
	loading_target_progress = 1.0 if loading_finished else 0.0
	if character_select_prewarm != null:
		if character_select_prewarm.has_method("get_status_text"):
			loading_status_text = str(character_select_prewarm.get_status_text())
		if character_select_prewarm.has_method("get_progress"):
			loading_target_progress = float(character_select_prewarm.get_progress())
	if loading_finished:
		loading_target_progress = 1.0
	loading_target_progress = clamp(loading_target_progress, 0.0, 1.0)


func _update_loading_display(delta: float, loading_finished: bool) -> void:
	var target_percent := int(floor(loading_target_progress * 100.0))
	if loading_finished:
		target_percent = 100
	else:
		target_percent = clamp(target_percent, 0, 99)
	target_percent = max(target_percent, loading_display_percent)
	if loading_display_percent >= target_percent:
		loading_percent_accumulator = 0.0
		return

	var rate := LOADING_FINISH_PERCENT_RATE if loading_finished else LOADING_PERCENT_RATE
	loading_percent_accumulator = min(2.0, loading_percent_accumulator + max(delta, 0.0) * rate)
	if loading_percent_accumulator >= 1.0:
		loading_percent_accumulator -= 1.0
		loading_display_percent = min(target_percent, loading_display_percent + 1)


func _draw_character_select_loading(view_size: Vector2) -> void:
	var font := _get_loading_font()
	var tick_seconds := Time.get_ticks_msec() / 1000.0
	LoadingCameoCatalog.draw_minimal_chrome(
		self,
		font,
		view_size,
		BattleLoadingTips.TIER_BASIC,
		"",
		tick_seconds,
		false
	)
	var ink_haze_host := _ensure_loading_ink_haze_host()
	if ink_haze_host != null:
		var cover_t := smoothstep(0.0, MENU_INK_COVER_SECONDS, loading_cover_elapsed)
		var ink_alpha := lerpf(LOADING_INK_ALPHA, 1.0, cover_t)
		ink_haze_host.show_loading(view_size, loading_elapsed, false, true, ink_alpha, LoadingInkHazeHost.MENU_PREFER_LIVE_VIEWPORT)
	var host := _ensure_loading_cameo_host()
	if host != null:
		host.show_loading(view_size, tick_seconds, _get_loading_font())


func _consider_main_menu_bgm_preload(loading_finished: bool) -> void:
	# Start the main-menu BGM partway through loading so it is already
	# playing when the menu opens. Trigger when either the prewarm has
	# already finished or the linear-extrapolated remaining time fits
	# inside the preload window.
	if bgm_preload_started:
		return
	var should_start: bool = false
	if loading_finished or loading_target_progress >= 1.0:
		should_start = true
	elif loading_target_progress >= BGM_PRELOAD_MIN_PROGRESS and loading_elapsed > 0.0:
		var estimated_total: float = loading_elapsed / loading_target_progress
		var remaining: float = estimated_total - loading_elapsed
		if remaining <= BGM_PRELOAD_LEAD_SECONDS:
			should_start = true
	if not should_start:
		return
	bgm_preload_started = true
	_preload_main_menu_bgm()


func _preload_main_menu_bgm() -> void:
	main_menu_audio_controller.start_preloaded_bgm(get_tree())


func _get_preloaded_main_menu_bgm_player() -> AudioStreamPlayer:
	return main_menu_audio_controller.get_preloaded_bgm_player(get_tree())


func _restore_main_menu_bgm_muted() -> void:
	main_menu_audio_controller.restore_muted(get_tree())


func _get_loading_font() -> Font:
	if loading_font != null:
		return loading_font
	for path_value in LOADING_FONT_PATHS:
		var path: String = str(path_value)
		var font := ProjectResourceLoader.load_font(path)
		if font != null:
			loading_font = font
			return loading_font
	loading_font = ThemeDB.fallback_font
	return loading_font


func _ensure_loading_cameo_host() -> Node2D:
	if loading_cameo_host != null and is_instance_valid(loading_cameo_host):
		return loading_cameo_host
	loading_cameo_host = LoadingCameoHost.new()
	add_child(loading_cameo_host)
	return loading_cameo_host


func _ensure_loading_ink_haze_host() -> Node2D:
	if loading_ink_haze_host != null and is_instance_valid(loading_ink_haze_host):
		return loading_ink_haze_host
	loading_ink_haze_host = LoadingInkHazeHost.new()
	add_child(loading_ink_haze_host)
	return loading_ink_haze_host


func _advance_loading_visual_prewarm() -> void:
	# The full-project headless check exits as soon as its load assertion is
	# complete. Do not leave ResourceLoader workers racing ObjectDB teardown in
	# that explicit test mode; normal boot/play never passes this argument.
	if CharacterSelectPrewarm.is_synchronous_headless_prewarm_requested(OS.get_cmdline_user_args()):
		if not loading_ink_haze_prewarm_finished:
			LoadingInkHazeHost.prewarm_assets(true)
			loading_ink_haze_prewarm_cursor = 1
			loading_ink_haze_prewarm_finished = true
		if not loading_cameo_prewarm_finished:
			LoadingCameoHost.prewarm_assets()
			loading_cameo_prewarm_finished = true
		return
	if not loading_ink_haze_prewarm_finished:
		var ink_result := LoadingInkHazeHost.prewarm_assets_threaded_step(
			loading_ink_haze_prewarm_cursor,
			true
		)
		loading_ink_haze_prewarm_cursor = int(ink_result.get("cursor", loading_ink_haze_prewarm_cursor))
		loading_ink_haze_prewarm_finished = bool(ink_result.get("done", false))
		if not loading_ink_haze_prewarm_finished:
			return
	if not loading_cameo_prewarm_finished:
		loading_cameo_prewarm_finished = LoadingCameoHost.prewarm_assets_threaded_step()


func _release_loading_cameo_host() -> void:
	if loading_cameo_host != null and is_instance_valid(loading_cameo_host):
		loading_cameo_host.tear_down()
		var parent := loading_cameo_host.get_parent()
		if parent != null:
			parent.remove_child(loading_cameo_host)
		loading_cameo_host.free()
	loading_cameo_host = null


func _release_loading_ink_haze_host() -> void:
	if loading_ink_haze_host != null and is_instance_valid(loading_ink_haze_host):
		loading_ink_haze_host.tear_down()
		var parent := loading_ink_haze_host.get_parent()
		if parent != null:
			parent.remove_child(loading_ink_haze_host)
		loading_ink_haze_host.free()
	loading_ink_haze_host = null


func _draw_centered_text(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := center + Vector2(-text_size.x * 0.5, text_size.y * 0.34)
	draw_string(font, baseline + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, color.a * 0.70))
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
