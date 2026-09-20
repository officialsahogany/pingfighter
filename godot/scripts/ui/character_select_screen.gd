@tool
extends Control

signal character_confirmed(character_id: String, runtime_character_id: String)
signal back_requested

const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const BattleSceneEntryTransition := preload("res://scripts/core/battle_scene_entry_transition.gd")
const BattleTransitionPrewarm := preload("res://scripts/resources/battle_transition_prewarm.gd")
const CharacterSelectLayout := preload("res://scripts/ui/character_select_layout.gd")
const CharacterSelectConfirmIntroState := preload(
	"res://scripts/ui/character_select_confirm_intro_state.gd"
)
const CharacterSelectAudioController := preload(
	"res://scripts/audio/character_select_audio_controller.gd"
)
const CharacterSelectSkillPreviewResolver := preload(
	"res://scripts/ui/character_select_skill_preview_resolver.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ConfirmFlashOverlay := preload("res://scripts/ui/character_select_confirm_flash_overlay.gd")
const MotionConfigBuilder := preload("res://scripts/ui/character_select_motion_config_builder.gd")
const GamepadInput := preload("res://scripts/core/gamepad_input.gd")
const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const LeagueSettings := preload("res://scripts/core/league_settings.gd")
const BattleEntryBackgroundPrewarm := preload("res://scripts/ui/battle_entry_background_prewarm.gd")
const PremiumPanelFrame := preload("res://scripts/hud/premium_panel_frame.gd")
const CharacterSelectPreviewVfxHost := preload("res://scripts/ui/character_select_preview_vfx_host.gd")
const CharacterSelectLive2DTouchCursor := preload(
	"res://scripts/ui/character_select_live2d_touch_cursor.gd"
)
const CharacterLive2DFrameTiming := preload(
	"res://scripts/ui/character_live2d_frame_timing.gd"
)
const CharacterLive2DOuterHazeDraw := preload(
	"res://scripts/ui/character_live2d_outer_haze_draw.gd"
)
const TowerAscentFeatureFlags := preload(
	"res://scripts/tower_ascent/tower_ascent_feature_flags.gd"
)
const HwangyeokUnifiedButtonDrawer := preload("res://scripts/ui/hwangyeok_unified_button_drawer.gd")

const BGM_TOGGLE_KEY := KEY_B
const FULL_BODY_LIVE2D_RENA_FLOOR_Y_RATIO := 0.902
const LOCKED_CHARACTER_FEEDBACK_DURATION := 1.4
const DEFAULT_LEAGUE_MODE := "junior"
const LEAGUE_BUTTONS := [
	{"mode": "junior"},
	{"mode": "champion"},
	{"mode": "limit"},
	{"mode": "mythic"},
]
const CHARACTER_SELECT_SIGNATURE_SKILL_COUNT := 3
const FULL_BODY_RAIL_DOKKAEBI_WISP_COUNT := 2
const FULL_BODY_INFO_SECTION_FONT_SIZE := 17
const FULL_BODY_INFO_LABEL_FONT_SIZE := 14
const FULL_BODY_INFO_VALUE_FONT_SIZE := 17
const FULL_BODY_ART_MIN_HEIGHT := 120.0

# 환격전 Phase 1: selection chrome owns a restrained ink / bronze /
# dokkaebi-fire palette. Character data colors stay untouched because they
# are shared by gameplay and other screens.
const CHROME_BG_BASE := Color(0.008, 0.010, 0.009, 1.0)
const CHROME_BG_UPPER := Color(0.015, 0.018, 0.016, 0.94)
const CHROME_BG_LOWER := Color(0.007, 0.008, 0.007, 0.97)
const CHROME_HAIRLINE := Color(0.72, 0.60, 0.34, 0.22)
const CHROME_PANEL_FILL := Color(0.020, 0.021, 0.018, 0.94)
const CHROME_PANEL_BORDER := Color(0.56, 0.42, 0.22, 0.46)
const CHROME_MICROTEXT := Color(0.67, 0.59, 0.42, 0.28)
const CHROME_ACCENT := Color(0.24, 0.54, 0.48, 1.0)
const CHROME_GLOW := Color(0.61, 0.82, 0.72, 1.0)
const CHROME_GOLD := Color(0.72, 0.60, 0.34, 1.0)
const LEAGUE_CHROME_COLORS := {
	"junior": Color(0.25, 0.48, 0.37, 1.0),
	"champion": Color(0.46, 0.24, 0.38, 1.0),
	"limit": Color(0.64, 0.25, 0.17, 1.0),
	"mythic": Color(0.67, 0.52, 0.24, 1.0),
}
const LEAGUE_BRUSH_MARK_DURATION := 0.52
const LEAGUE_BRUSH_MARK_LEFT_STROKE_SHARE := 0.52
const LEAGUE_BRUSH_MARK_SEAL_UV := Vector2(0.218, 0.525)
const LEAGUE_BRUSH_MARK_RADIUS_RATIO := 0.42
const LEAGUE_BRUSH_MARK_COLOR := Color(0.94, 0.10, 0.055, 0.99)
const LEAGUE_BRUSH_MARK_SHADOW := Color(0.17, 0.012, 0.008, 0.92)
const LEAGUE_BRUSH_MARK_FLECK := Color(0.29, 0.02, 0.01, 0.34)
const LEAGUE_BRUSH_MARK_LEFT_PATH := [
	Vector2(-0.70, -1.18),
	Vector2(-0.61, -0.84),
	Vector2(-0.34, -0.36),
	Vector2(0.0, 0.02),
]
const LEAGUE_BRUSH_MARK_RIGHT_PATH := [
	Vector2(0.0, 0.02),
	Vector2(0.30, -0.36),
	Vector2(0.61, -0.86),
	Vector2(0.92, -1.45),
]
const CHROME_DIAG_CUT := 16.0
const HWANGYEOKJEON_CHROME_BASE := "res://assets/ui/character_select_chrome/hwangyeokjeon/"
const HWANGYEOKJEON_CHROME_PATHS := {
	"scroll_frame": HWANGYEOKJEON_CHROME_BASE + "scroll_frame_9p.png",
	"roster_idle": HWANGYEOKJEON_CHROME_BASE + "roster_card_idle_9p.png",
	"roster_selected": HWANGYEOKJEON_CHROME_BASE + "roster_card_selected_9p.png",
	"hanji_band": HWANGYEOKJEON_CHROME_BASE + "hanji_name_band_9p.png",
	"league_junior": HWANGYEOKJEON_CHROME_BASE + "league_swash_junior.png",
	"league_champion": HWANGYEOKJEON_CHROME_BASE + "league_swash_champion.png",
	"league_limit": HWANGYEOKJEON_CHROME_BASE + "league_swash_limit.png",
	"league_mythic": HWANGYEOKJEON_CHROME_BASE + "league_swash_mythic.png",
	"skill_socket": HWANGYEOKJEON_CHROME_BASE + "skill_socket.png",
	"select_button": HWANGYEOKJEON_CHROME_BASE + "select_button_9p.png",
	"ground_array": HWANGYEOKJEON_CHROME_BASE + "ground_array.png",
	"overhang_crown": HWANGYEOKJEON_CHROME_BASE + "overhang_gwimyeon_crown.png",
	"overhang_talisman_left": HWANGYEOKJEON_CHROME_BASE + "overhang_talisman_left.png",
	"overhang_talisman_right": HWANGYEOKJEON_CHROME_BASE + "overhang_talisman_right.png",
	"overhang_tassel_short": HWANGYEOKJEON_CHROME_BASE + "overhang_tassel_short.png",
	"overhang_tassel_long": HWANGYEOKJEON_CHROME_BASE + "overhang_tassel_long.png",
	"overhang_soul_lantern": HWANGYEOKJEON_CHROME_BASE + "overhang_soul_lantern.png",
}
const SCROLL_FRAME_SLICE := Vector4(138.0, 154.0, 138.0, 154.0)
const ROSTER_CARD_SLICE := Vector4(164.0, 92.0, 88.0, 92.0)
const HANJI_BAND_SLICE := Vector4(156.0, 76.0, 156.0, 76.0)
const SELECT_BUTTON_SLICE := Vector4(98.0, 68.0, 98.0, 68.0)
const SCROLL_OVERHANG_HEADER_RESERVE := 156.0
# The painted scroll frame keeps a wide carved rail on both sides. Text must
# clear those source-art margins instead of hugging the panel's logical rect.
# 피드백30-5(2026-09-19): 난이도·대표 초식·신장·체중·소속의 첫 글자가 두루마리 테두리의 금선(원본 x≈40~52)에
# 겹쳤다 → 왼쪽 안쪽 여백 42→56.
const SCROLL_CONTENT_INSET_LEFT := 56.0
const SCROLL_CONTENT_INSET_RIGHT := 42.0

@export var battle_scene_path: String = "res://scenes/main.tscn"
@export_file("*.tscn") var main_menu_scene_path: String = "res://scenes/main_menu.tscn"
@export var auto_start_battle: bool = true

var characters: Array = []
var visible_indices: Array = []
var portrait_textures: Dictionary = {}
var selected_index: int = 0
var hovered_index: int = -1
var hovered_skill_index: int = -1
var _skill_tooltip_draw_rect := Rect2()
var _full_body_art_rect := Rect2()
var _full_body_info_rows_drawn := 0
var hover_lifts: Array = []
var hover_scales: Array = []
var card_rects: Dictionary = {}
var skill_icon_rects: Dictionary = {}
var skill_icon_textures: Dictionary = {}
var skill_config_instances: Dictionary = {}
var full_body_live2d_textures: Dictionary = {}
var full_body_live2d_page_records: Dictionary = {}
var last_full_body_live2d_outer_haze_pass_count: int = 0
var full_body_live2d_still_textures: Dictionary = {}
var hwangyeokjeon_chrome_textures: Dictionary = {}
var confirm_rect := Rect2()
var back_rect := Rect2()
var junior_rect := Rect2()
var champion_rect := Rect2()
var limit_rect := Rect2()
var mythic_rect := Rect2()
var language_rect := Rect2()
var preview_rect_cache := Rect2()
var animation_time: float = 0.0
var preview: Control = null
var selected_league_mode: String = DEFAULT_LEAGUE_MODE
var _league_brush_mark_mode: String = DEFAULT_LEAGUE_MODE
var _league_brush_mark_elapsed: float = LEAGUE_BRUSH_MARK_DURATION
# Diagonal-cut panel outlines are cached per rect so _draw does not rebuild
# point arrays every frame; the cache resets when the view size changes.
var _diag_panel_point_cache: Dictionary = {}
var _diag_panel_cache_view_size := Vector2.ZERO
# Roster cards use a softer large-radius box than the shared PremiumPanelFrame
# kinds — one mutable instance, reconfigured per draw (same pattern).
var _roster_card_box: StyleBoxFlat = null
# Rail holo-stage intensity envelope anchor (Tween-equivalent on the shared
# animation clock — re-arms on every roster switch).
var _rail_stage_switch_at: float = -10.0

var _audio_controller: CharacterSelectAudioController = CharacterSelectAudioController.new()
var _confirm_intro_state: CharacterSelectConfirmIntroState = CharacterSelectConfirmIntroState.new()
var confirm_intro_exit_flash_overlay: Control = null
var gamepad_menu_horizontal_latch: int = 0
var gamepad_menu_vertical_latch: int = 0
var locked_character_feedback_timer: float = 0.0
var entry_background_prewarm: Object = BattleEntryBackgroundPrewarm.new()
var _battle_scene_transition_started := false
var _battle_perf_live_gate: Object = null
var _battle_perf_live_gate_active := false
var _live_gate_idle_boundary_emitted := false
# Slice H: the backdrop VFX host is adopted out of the LivePreview clip and
# runs fullscreen as this screen's own negative-z child.
var _backdrop_host: Control = null
var _live2d_touch_cursor := CharacterSelectLive2DTouchCursor.new()
# 피드백30-6: 뒤로 / LANGUAGE 는 환격전 규격 버튼(9-patch, idle/hover/pressed)으로 그린다.
var _unified_button_drawer: RefCounted = HwangyeokUnifiedButtonDrawer.new()


func _get(property: StringName) -> Variant:
	match str(property):
		"character_select_bgm_player":
			return _audio_controller.bgm_player
		"character_select_bgm_loop_enabled":
			return _audio_controller.bgm_loop_enabled
		"character_select_bgm_muted":
			return _audio_controller.bgm_muted
		"difficulty_select_sfx_player":
			return _audio_controller.difficulty_select_player
		"click_motion_voice_player":
			return _audio_controller.click_voice_player
		"click_motion_voice_pending":
			return _audio_controller.click_voice_pending
		"click_motion_voice_delay_remaining":
			return _audio_controller.click_voice_delay_remaining
		"confirm_intro_voice_player":
			return _audio_controller.confirm_voice_player
		"confirm_intro_voice_pending":
			return _audio_controller.confirm_voice_pending
		"confirm_intro_voice_delay_remaining":
			return _audio_controller.confirm_voice_delay_remaining
	return null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)
	_battle_perf_live_gate = get_node_or_null("/root/BattlePerfLiveGate")
	_battle_perf_live_gate_active = (
		_battle_perf_live_gate != null
		and _battle_perf_live_gate.has_method("is_active")
		and bool(_battle_perf_live_gate.is_active())
	)
	_arm_live_gate_idle_reentry_if_needed()
	_ensure_cache_dictionaries()
	characters = LanguageSettings.localize_character_list(CharacterSelectData.get_characters())
	_refresh_visible_indices()
	_load_selection_state()
	if not Engine.is_editor_hint():
		# The menu's instantiated preload graph is complete before its art loads.
		BattleTransitionPrewarm.Scripts.seal_external_graph(get_script())
		BattleTransitionPrewarm.begin(get_tree(), battle_scene_path, _selected_character_runtime_type(), _selected_entry_stage_id())
	_prepare_hover_state()
	_load_hwangyeokjeon_chrome_assets()
	_load_portraits()
	_restore_character_select_bgm_muted()
	preview = get_node_or_null("LivePreview")
	if preview != null:
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var one_shot_callback := Callable(self, "_on_preview_one_shot_finished")
		if preview.has_signal("one_shot_finished") and not preview.is_connected("one_shot_finished", one_shot_callback):
			preview.connect("one_shot_finished", one_shot_callback)
		var one_shot_started_callback := Callable(self, "_on_preview_one_shot_started")
		if preview.has_signal("one_shot_started") and not preview.is_connected("one_shot_started", one_shot_started_callback):
			preview.connect("one_shot_started", one_shot_started_callback)
		var one_shot_failed_callback := Callable(self, "_on_preview_one_shot_load_failed")
		if preview.has_signal("one_shot_load_failed") and not preview.is_connected("one_shot_load_failed", one_shot_failed_callback):
			preview.connect("one_shot_load_failed", one_shot_failed_callback)
		_adopt_backdrop_host()
	_live2d_touch_cursor.setup(self)
	_setup_audio_players()
	_setup_confirm_flash_overlay()
	_sync_preview()
	_update_preview_layout()
	queue_redraw()

func _exit_tree() -> void:
	set_process(false)
	_battle_perf_live_gate = null
	_battle_perf_live_gate_active = false
	_live2d_touch_cursor.teardown(self)
	_audio_controller.teardown(Callable(self, "_on_character_select_bgm_finished"))
	if confirm_intro_exit_flash_overlay != null:
		var flash_finished_callback := Callable(self, "_on_confirm_intro_exit_flash_finished")
		if confirm_intro_exit_flash_overlay.has_signal("finished") and confirm_intro_exit_flash_overlay.is_connected("finished", flash_finished_callback):
			confirm_intro_exit_flash_overlay.disconnect("finished", flash_finished_callback)
		if confirm_intro_exit_flash_overlay.has_method("cancel"):
			confirm_intro_exit_flash_overlay.call("cancel")
		confirm_intro_exit_flash_overlay = null
	if preview != null:
		var one_shot_callback := Callable(self, "_on_preview_one_shot_finished")
		if preview.has_signal("one_shot_finished") and preview.is_connected("one_shot_finished", one_shot_callback):
			preview.disconnect("one_shot_finished", one_shot_callback)
		var one_shot_started_callback := Callable(self, "_on_preview_one_shot_started")
		if preview.has_signal("one_shot_started") and preview.is_connected("one_shot_started", one_shot_started_callback):
			preview.disconnect("one_shot_started", one_shot_started_callback)
		var one_shot_failed_callback := Callable(self, "_on_preview_one_shot_load_failed")
		if preview.has_signal("one_shot_load_failed") and preview.is_connected("one_shot_load_failed", one_shot_failed_callback):
			preview.disconnect("one_shot_load_failed", one_shot_failed_callback)
		if preview.has_method("clear_runtime_state"):
			preview.call("clear_runtime_state")
	preview = null
	characters.clear()
	visible_indices.clear()
	hover_lifts.clear()
	hover_scales.clear()
	portrait_textures.clear()
	skill_icon_textures.clear()
	full_body_live2d_textures.clear()
	full_body_live2d_page_records.clear()
	full_body_live2d_still_textures.clear()
	hwangyeokjeon_chrome_textures.clear()
	card_rects.clear()
	skill_icon_rects.clear()
	skill_config_instances.clear()
	_confirm_intro_state.reset()
	if entry_background_prewarm != null and entry_background_prewarm.has_method("clear_runtime_state"):
		entry_background_prewarm.clear_runtime_state()
	entry_background_prewarm = null


func _process(delta: float) -> void:
	if _battle_perf_live_gate_active:
		_battle_perf_live_gate.observe_process_frame_usec(int(delta * 1000000.0))
	animation_time += delta
	_advance_league_brush_mark(delta)
	if locked_character_feedback_timer > 0.0:
		locked_character_feedback_timer = maxf(0.0, locked_character_feedback_timer - delta)
	_update_hover_from_mouse(get_local_mouse_position())
	_update_hover_animation(delta)
	_update_preview_layout()
	_update_live2d_touch_cursor(get_local_mouse_position())
	_update_click_motion_voice(delta)
	_update_confirm_intro(delta)
	_update_entry_background_prewarm()
	_mark_live_gate_idle_boundary_if_ready()
	queue_redraw()


# Menu idle only advances already-cached entry jobs. The first uncached request
# is started after the confirmation exit flash begins, so CompressedTexture2D
# render-server upload cannot hitch a visible idle frame.


func _update_entry_background_prewarm() -> void:
	if Engine.is_editor_hint():
		return
	if selected_index >= 0 and selected_index < characters.size() and bool(characters[selected_index].get("preview_only", false)):
		return
	if _confirm_intro_state.active:
		if (
			_confirm_intro_state.exit_flash_started
			and entry_background_prewarm != null
			and entry_background_prewarm.has_method("update_for_confirmed_loading")
		):
			entry_background_prewarm.update_for_confirmed_loading(
				_selected_character_runtime_type(),
				_selected_entry_stage_id()
			)
		return
	if entry_background_prewarm == null or not entry_background_prewarm.has_method("update"):
		return
	entry_background_prewarm.update(_selected_character_runtime_type(), _selected_entry_stage_id())


# Mirrors battle_scene_selection_startup_lifecycle.apply_selection_state: the
# battle boot's entry stage comes from GameSelectionState.stage_id, so the
# background prewarm must target the same stage or it warms the wrong assets.


func _selected_entry_stage_id() -> int:
	var state: Node = get_node_or_null("/root/GameSelectionState")
	if state != null and state.has_method("get_selection"):
		var selection: Dictionary = state.get_selection()
		return max(1, int(selection.get("stage_id", 1)))
	return 1


func _selected_character_runtime_type() -> String:
	if selected_index >= 0 and selected_index < characters.size():
		var character_value: Variant = characters[selected_index]
		if character_value is Dictionary:
			var character: Dictionary = character_value
			var runtime_id := str(character.get("runtime_id", ""))
			if runtime_id != "":
				return runtime_id
			var character_id := str(character.get("id", ""))
			if character_id != "":
				return character_id
	return "smasher"


func _gui_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _battle_scene_transition_started:
		return
	if event is InputEventMouseMotion:
		_update_hover_from_mouse(event.position)
		_update_live2d_touch_cursor(event.position)
		return
	if not (event is InputEventMouseButton):
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	var pos := mouse_event.position
	if _confirm_intro_state.active:
		accept_event()
		return
	language_rect = _language_button_rect(_resolved_view_size())
	if language_rect.has_point(pos):
		_note_live_gate_idle_interaction("language")
		_cycle_language()
		accept_event()
		return
	if confirm_rect.has_point(pos):
		_confirm_selection()
		accept_event()
		return
	if junior_rect.has_point(pos):
		_note_live_gate_idle_interaction("league")
		_select_league_mode("junior")
		accept_event()
		return
	if champion_rect.has_point(pos):
		_note_live_gate_idle_interaction("league")
		_select_league_mode("champion")
		accept_event()
		return
	if limit_rect.has_point(pos):
		_note_live_gate_idle_interaction("league")
		_select_league_mode("limit")
		accept_event()
		return
	if mythic_rect.has_point(pos):
		_note_live_gate_idle_interaction("league")
		_select_league_mode("mythic")
		accept_event()
		return
	if back_rect.has_point(pos):
		_note_live_gate_idle_interaction("back")
		_go_back()
		accept_event()
		return
	if preview_rect_cache.has_point(pos) and selected_index >= 0 and selected_index < characters.size():
		# A reaction owns its complete round trip. Re-entry would capture the
		# active reaction as the restore source and lose the original idle.
		if preview != null and (
			(preview.has_method("is_one_shot_playing") and bool(preview.call("is_one_shot_playing")))
			or (preview.has_method("is_one_shot_loading") and bool(preview.call("is_one_shot_loading")))
			or (preview.has_method("is_one_shot_returning") and bool(preview.call("is_one_shot_returning")))
		):
			accept_event()
			return
		_note_live_gate_idle_interaction("preview_one_shot")
		var selected_character: Dictionary = characters[selected_index]
		if _is_preview_chest_click(selected_character, pos):
			_play_preview_chest_click_motion(selected_character)
		else:
			_play_preview_click_motion(selected_character)
		accept_event()
		return
	for idx in card_rects.keys():
		var card_rect: Rect2 = card_rects[idx]
		if card_rect.has_point(pos):
			_note_live_gate_idle_interaction("card")
			_select_index(int(idx))
			if mouse_event.double_click:
				_confirm_selection()
			accept_event()
			return


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _battle_scene_transition_started:
		return
	if _handle_bgm_toggle_input(event):
		return
	if GamepadInput.is_gamepad_event(event):
		_handle_gamepad_unhandled_input(event)
		return
	if not (event is InputEventKey):
		return
	var key_event := event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if _confirm_intro_state.active:
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	match key_event.keycode:
		KEY_LEFT, KEY_A, KEY_UP, KEY_W:
			_note_live_gate_idle_interaction("card")
			_move_selection(-1)
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S:
			_note_live_gate_idle_interaction("card")
			_move_selection(1)
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		KEY_TAB:
			_note_live_gate_idle_interaction("league")
			_cycle_league_mode(-1 if key_event.shift_pressed else 1)
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			_confirm_selection()
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			_note_live_gate_idle_interaction("back")
			_go_back()
			if is_inside_tree() and get_viewport() != null:
				get_viewport().set_input_as_handled()


func _handle_gamepad_unhandled_input(event: InputEvent) -> void:
	if GamepadInput.should_suppress_right_stick_event(event):
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if _confirm_intro_state.active:
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	var horizontal_direction: int = GamepadInput.get_menu_horizontal_event(event)
	var vertical_direction: int = GamepadInput.get_menu_vertical_event(event)
	var navigation_direction := _get_gamepad_character_navigation_direction(
		event,
		horizontal_direction,
		vertical_direction
	)
	if navigation_direction != 0:
		_note_live_gate_idle_interaction("card")
		_move_selection(navigation_direction)
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	var league_direction: int = GamepadInput.get_tab_direction_event(event)
	if league_direction != 0:
		_note_live_gate_idle_interaction("league")
		_cycle_league_mode(league_direction)
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if GamepadInput.is_confirm_event(event):
		_confirm_selection()
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if GamepadInput.is_cancel_event(event):
		_note_live_gate_idle_interaction("back")
		_go_back()
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()


func _get_gamepad_character_navigation_direction(
	event: InputEvent,
	horizontal_direction: int,
	vertical_direction: int
) -> int:
	if event is InputEventJoypadMotion:
		return _consume_gamepad_axis_navigation(event as InputEventJoypadMotion, horizontal_direction, vertical_direction)
	if horizontal_direction != 0:
		return horizontal_direction
	return vertical_direction


func _consume_gamepad_axis_navigation(
	motion_event: InputEventJoypadMotion,
	horizontal_direction: int,
	vertical_direction: int
) -> int:
	if motion_event.axis == JOY_AXIS_LEFT_X:
		return _consume_gamepad_axis_latch(motion_event.axis_value, horizontal_direction, true)
	if motion_event.axis == JOY_AXIS_LEFT_Y:
		return _consume_gamepad_axis_latch(motion_event.axis_value, vertical_direction, false)
	if horizontal_direction != 0:
		return horizontal_direction
	return vertical_direction


func _consume_gamepad_axis_latch(axis_value: float, direction: int, horizontal: bool) -> int:
	if absf(axis_value) <= GamepadInput.MENU_AXIS_RELEASE_THRESHOLD:
		if horizontal:
			gamepad_menu_horizontal_latch = 0
		else:
			gamepad_menu_vertical_latch = 0
		return 0
	if direction == 0:
		return 0
	var current_latch := gamepad_menu_horizontal_latch if horizontal else gamepad_menu_vertical_latch
	if current_latch == direction:
		return 0
	if horizontal:
		gamepad_menu_horizontal_latch = direction
	else:
		gamepad_menu_vertical_latch = direction
	return direction


func _draw() -> void:
	_ensure_cache_dictionaries()
	var view_size := _resolved_view_size()
	var preview_rect_value := _preview_rect(view_size)
	_draw_background(view_size, _backdrop_fullscreen_active())
	_draw_header(view_size)
	var card_column := _card_column_rect(view_size)
	var info_rect := _info_panel_rect(view_size, preview_rect_value)
	_draw_card_column(card_column)
	_draw_preview_frame(preview_rect_value)
	_draw_info_panel(info_rect)
	_draw_full_body_rail(view_size)
	_draw_action_bar(view_size)
	_draw_skill_hover_tooltip(view_size)


func _resolved_view_size() -> Vector2:
	if size.x > 1.0 and size.y > 1.0:
		return size
	if is_inside_tree() and get_viewport() != null:
		return get_viewport_rect().size
	return Vector2(1920.0, 1080.0)


func _backdrop_fullscreen_active() -> bool:
	# Slice H: the adopted fullscreen VFX host renders at negative canvas z
	# (behind this control's own _draw). While it is live the screen must NOT
	# paint any opaque background — a full fill would bury the entire backdrop
	# (§3-1 variant of the hole-punch trap, now fullscreen-shaped).
	return preview != null and preview.has_method("is_backdrop_host_active") and bool(preview.call("is_backdrop_host_active"))


func _refresh_visible_indices() -> void:
	visible_indices.clear()
	for i in range(characters.size()):
		var character_value: Variant = characters[i]
		if character_value is Dictionary:
			visible_indices.append(i)
	if visible_indices.is_empty():
		selected_index = -1
		return
	if not visible_indices.has(selected_index) or not _is_character_unlocked(characters[selected_index]):
		selected_index = _first_unlocked_visible_index()


func _load_selection_state() -> void:
	var state: Node = get_node_or_null("/root/GameSelectionState")
	if state == null or not state.has_method("get_selection"):
		return
	var selection: Dictionary = state.get_selection()
	selected_league_mode = _resolve_entry_league_mode(state, selection)
	_settle_league_brush_mark(selected_league_mode)
	var desired_id := str(selection.get("character_id", ""))
	var desired_runtime_id := str(selection.get("runtime_character_id", ""))
	for i in range(characters.size()):
		var character: Dictionary = characters[i]
		if str(character.get("id", "")) == desired_id and _is_character_unlocked(character):
			selected_index = i
			return
	for i in range(characters.size()):
		var character: Dictionary = characters[i]
		if str(character.get("runtime_id", "")) == desired_runtime_id and _is_character_unlocked(character):
			selected_index = i
			return


func _first_unlocked_visible_index() -> int:
	for visible_index in visible_indices:
		var index := int(visible_index)
		if index < 0 or index >= characters.size():
			continue
		var character_value: Variant = characters[index]
		if character_value is Dictionary:
			var character: Dictionary = character_value
			if _is_character_unlocked(character):
				return index
	return int(visible_indices[0]) if not visible_indices.is_empty() else -1


func _is_character_unlocked(character: Dictionary) -> bool:
	return bool(character.get("unlocked", false))


func _prepare_hover_state() -> void:
	hover_lifts.resize(characters.size())
	hover_scales.resize(characters.size())
	for i in range(characters.size()):
		hover_lifts[i] = 0.0
		hover_scales[i] = 1.0


func _load_portraits() -> void:
	_ensure_cache_dictionaries()
	portrait_textures.clear()
	full_body_live2d_textures.clear()
	full_body_live2d_page_records.clear()
	full_body_live2d_still_textures.clear()
	for i in range(characters.size()):
		var character: Dictionary = characters[i]
		var path := str(character.get("portrait_path", ""))
		if path != "":
			var texture := _load_character_select_texture(
				path,
				"Missing character-select portrait: %s",
				"Failed to load character-select portrait: %s"
			)
			if texture != null:
				portrait_textures[i] = texture
		var loaded_icons: Array = []
		var icon_paths_value: Variant = character.get("skill_icon_paths", [])
		if icon_paths_value is Array:
			for icon_path_value in icon_paths_value:
				var icon_path := str(icon_path_value)
				if icon_path == "":
					continue
				var icon_texture := _load_character_select_texture(icon_path)
				if icon_texture != null:
					loaded_icons.append(icon_texture)
		skill_icon_textures[i] = loaded_icons
		var full_body_pages_value: Variant = character.get("full_body_live2d_pages", [])
		if full_body_pages_value is Array and not (full_body_pages_value as Array).is_empty():
			var loaded_full_body_pages: Array = []
			var full_body_pages_valid := true
			for page_value in full_body_pages_value:
				if not (page_value is Dictionary):
					full_body_pages_valid = false
					break
				var page: Dictionary = page_value
				var page_path := str(page.get("path", ""))
				if page_path == "":
					full_body_pages_valid = false
					break
				var page_texture := _load_character_select_texture(page_path)
				if page_texture == null:
					full_body_pages_valid = false
					break
				var page_cols: int = max(1, int(page.get("cols", 1)))
				var page_rows: int = max(1, int(page.get("rows", 1)))
				loaded_full_body_pages.append({
					"texture": page_texture,
					"cols": page_cols,
					"rows": page_rows,
					"count": clamp(int(page.get("count", page_cols * page_rows)), 1, page_cols * page_rows),
				})
			if full_body_pages_valid and not loaded_full_body_pages.is_empty():
				full_body_live2d_page_records[i] = loaded_full_body_pages
		var full_body_sheet_path := str(character.get("full_body_live2d_sheet_path", ""))
		if full_body_sheet_path != "":
			var full_body_sheet_texture := _load_character_select_texture(full_body_sheet_path)
			if full_body_sheet_texture != null:
				full_body_live2d_textures[i] = full_body_sheet_texture
		var full_body_still_path := str(character.get("full_body_live2d_path", ""))
		if full_body_still_path != "":
			var full_body_still_texture := _load_character_select_texture(full_body_still_path)
			if full_body_still_texture != null:
				full_body_live2d_still_textures[i] = full_body_still_texture


func _load_hwangyeokjeon_chrome_assets() -> void:
	# Phase 2 PNGs are decoded once during screen setup. No resource or Image
	# work is allowed in the per-frame draw path.
	hwangyeokjeon_chrome_textures.clear()
	if _unified_button_drawer.has_method("prewarm_assets"):
		_unified_button_drawer.prewarm_assets()
	for key_value in HWANGYEOKJEON_CHROME_PATHS:
		var key := str(key_value)
		var path := str(HWANGYEOKJEON_CHROME_PATHS[key])
		var texture := ProjectResourceLoader.load_texture(
			path,
			"Missing Hwangyeokjeon character-select chrome: %s",
			"Failed to load Hwangyeokjeon character-select chrome: %s"
		)
		if texture != null:
			hwangyeokjeon_chrome_textures[key] = texture


func _load_character_select_texture(
	path: String,
	missing_warning: String = "",
	failed_warning: String = ""
) -> Texture2D:
	var cached_texture := ProjectResourceLoader.get_cached_texture(path)
	if cached_texture != null:
		return cached_texture
	# Character-select art is import-policy controlled (VRAM-compressed for the
	# large sheets). On a cold boot miss, never decode multi-megapixel PNG source
	# files synchronously; use the validated imported artifact first.
	return ProjectResourceLoader.load_imported_texture(path, missing_warning, failed_warning)


func _setup_audio_players() -> void:
	_audio_controller.setup(self, Callable(self, "_on_character_select_bgm_finished"))


func _setup_confirm_flash_overlay() -> void:
	confirm_intro_exit_flash_overlay = ConfirmFlashOverlay.new()
	confirm_intro_exit_flash_overlay.name = "ConfirmIntroExitFlash"
	confirm_intro_exit_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	confirm_intro_exit_flash_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirm_intro_exit_flash_overlay.z_index = 1000
	add_child(confirm_intro_exit_flash_overlay)
	var callback := Callable(self, "_on_confirm_intro_exit_flash_finished")
	if confirm_intro_exit_flash_overlay.has_signal("finished") and not confirm_intro_exit_flash_overlay.is_connected("finished", callback):
		confirm_intro_exit_flash_overlay.connect("finished", callback)


func _ensure_cache_dictionaries() -> void:
	if portrait_textures == null:
		portrait_textures = {}
	if card_rects == null:
		card_rects = {}
	if skill_icon_rects == null:
		skill_icon_rects = {}
	if skill_icon_textures == null:
		skill_icon_textures = {}
	if skill_config_instances == null:
		skill_config_instances = {}
	if full_body_live2d_textures == null:
		full_body_live2d_textures = {}
	if full_body_live2d_page_records == null:
		full_body_live2d_page_records = {}
	if full_body_live2d_still_textures == null:
		full_body_live2d_still_textures = {}
	if hwangyeokjeon_chrome_textures == null:
		hwangyeokjeon_chrome_textures = {}


func _on_character_select_bgm_finished() -> void:
	_audio_controller.on_bgm_finished(is_inside_tree())


func _handle_bgm_toggle_input(event: InputEvent) -> bool:
	if not _is_key_pressed(event, BGM_TOGGLE_KEY):
		return false
	_note_live_gate_idle_interaction("bgm_toggle")
	_toggle_character_select_bgm()
	if is_inside_tree() and get_viewport() != null:
		get_viewport().set_input_as_handled()
	return true


func _toggle_character_select_bgm() -> bool:
	return _audio_controller.toggle_bgm(get_tree())


func _restore_character_select_bgm_muted() -> void:
	_audio_controller.restore_bgm_muted(get_tree())


func _is_key_pressed(event: InputEvent, keycode: int) -> bool:
	if not (event is InputEventKey):
		return false
	var key_event: InputEventKey = event
	if not key_event.pressed or key_event.echo:
		return false
	return key_event.keycode == keycode or key_event.physical_keycode == keycode


func _update_hover_from_mouse(pos: Vector2) -> void:
	hovered_index = -1
	hovered_skill_index = -1
	for icon_idx in skill_icon_rects.keys():
		var skill_rect: Rect2 = skill_icon_rects[icon_idx]
		if skill_rect.has_point(pos):
			hovered_skill_index = int(icon_idx)
			break
	for idx in card_rects.keys():
		var card_rect: Rect2 = card_rects[idx]
		if card_rect.has_point(pos):
			hovered_index = int(idx)
			return


func _update_hover_animation(delta: float) -> void:
	var t: float = min(1.0, delta * 12.0)
	for i in range(characters.size()):
		var target_lift := 0.0
		var target_scale := 1.0
		if i == selected_index:
			target_lift += 14.0
			target_scale = 1.035
		if i == hovered_index:
			target_lift += 10.0
			target_scale = max(target_scale, 1.045)
		hover_lifts[i] = lerp(float(hover_lifts[i]), target_lift, t)
		hover_scales[i] = lerp(float(hover_scales[i]), target_scale, t)
	if preview != null and preview.has_method("set_interaction_state"):
		var preview_hover := 1.0 if preview_rect_cache.has_point(get_local_mouse_position()) else 0.0
		preview.set_interaction_state(preview_hover, 0.0, preview_hover > 0.0)


func _update_live2d_touch_cursor(screen_position: Vector2) -> void:
	var selected_character: Dictionary = {}
	if selected_index >= 0 and selected_index < characters.size():
		var selected_value: Variant = characters[selected_index]
		if selected_value is Dictionary:
			selected_character = selected_value
	_live2d_touch_cursor.update(
		self,
		preview,
		selected_character,
		screen_position,
		preview_rect_cache,
		_confirm_intro_state.active
	)


func _move_selection(delta: int) -> void:
	if visible_indices.is_empty():
		return
	var current_pos := visible_indices.find(selected_index)
	if current_pos < 0:
		current_pos = 0
	var next_pos := (current_pos + delta + visible_indices.size()) % visible_indices.size()
	_select_index(int(visible_indices[next_pos]))


func _select_index(index: int) -> void:
	if index < 0 or index >= characters.size() or index == selected_index:
		return
	selected_index = index
	hovered_skill_index = -1
	skill_icon_rects.clear()
	_rail_stage_switch_at = animation_time
	locked_character_feedback_timer = 0.0
	_stop_click_motion_voice()
	_sync_preview()
	queue_redraw()


func _sync_preview() -> void:
	if preview == null or selected_index < 0 or selected_index >= characters.size():
		return
	var texture: Texture2D = portrait_textures.get(selected_index, null)
	if preview.has_method("set_character"):
		preview.set_character(characters[selected_index], texture)


func _adopt_backdrop_host() -> void:
	# Slice H: pull the VFX host out of the LivePreview clip so the themed
	# backdrop can cover the whole screen. As this screen's own child at
	# negative z it still renders under every screen _draw (cards, buttons)
	# while the LivePreview child (character) stays on top.
	if preview == null:
		return
	preview.set("vfx_host_external_layout", true)
	preview.set("preview_card_frame_enabled", false)
	var host_value: Variant = preview.get("preview_vfx_host")
	var host := host_value as Control
	if host == null or not is_instance_valid(host):
		return
	if host.get_parent() == self:
		_backdrop_host = host
		return
	if host.get_parent() != null:
		host.get_parent().remove_child(host)
	add_child(host)
	move_child(host, 0)
	host.z_index = -20
	_backdrop_host = host
	_layout_backdrop_host()


func _layout_backdrop_host() -> void:
	if _backdrop_host == null or not is_instance_valid(_backdrop_host):
		return
	var view_size := _resolved_view_size()
	_backdrop_host.position = Vector2.ZERO
	_backdrop_host.size = view_size
	if _backdrop_host.has_method("set_stage_rect"):
		_backdrop_host.call("set_stage_rect", _preview_rect(view_size))


func _switch_reveal_progress() -> float:
	return CharacterSelectLayout.switch_reveal_progress(animation_time, _rail_stage_switch_at)


func _update_preview_layout() -> void:
	if preview == null:
		return
	var view_size := _resolved_view_size()
	var rect := _preview_rect(view_size)
	preview_rect_cache = rect
	# 피드백30-10: 주인공 교체 뒤 0.55초 동안 주인공(이름표 포함)이 아래에서 떠오르며 드러난다. 히트 사각은 그대로.
	var reveal := _switch_reveal_progress()
	preview.position = rect.position + Vector2(0.0, CharacterSelectLayout.SWITCH_REVEAL_RISE_PX * (1.0 - reveal))
	preview.modulate = Color(1.0, 1.0, 1.0, reveal)
	preview.size = rect.size
	# The rail's AFFILIATION microstat row owns the affiliation line while the
	# rail is visible; the nameplate falls back to it otherwise (D7 개정).
	preview.set("nameplate_show_affiliation", not _full_body_rail_rect(view_size).has_area())
	preview.set("nameplate_show_description", view_size.x >= 980.0)
	_layout_backdrop_host()


func _confirm_selection() -> void:
	if Engine.is_editor_hint() or _confirm_intro_state.active or _battle_scene_transition_started:
		return
	if selected_index < 0 or selected_index >= characters.size():
		return
	var character: Dictionary = characters[selected_index]
	if bool(character.get("preview_only", false)):
		# Preview-only entries support portrait interactions, never battle handoff.
		_show_locked_character_feedback()
		return
	if not _is_character_unlocked(character):
		_note_live_gate_idle_interaction("locked_confirm")
		_show_locked_character_feedback()
		return
	_mark_live_gate_boundary("selection_confirm")
	_store_selection(character)
	character_confirmed.emit(str(character.get("id", "")), str(character.get("runtime_id", "")))
	if auto_start_battle and battle_scene_path != "":
		# Give the visible confirm sheet its request before cold script compilers
		# fill the worker window. Both requests still belong to this confirm frame.
		var intro_started := _try_begin_confirm_intro(character, battle_scene_path)
		BattleSceneEntryTransition.start(_selected_character_runtime_type(), _selected_entry_stage_id(), get_tree(), battle_scene_path)
		if intro_started:
			return
		_change_to_battle_scene(battle_scene_path)


func _mark_live_gate_idle_boundary_if_ready() -> void:
	if (
		not _battle_perf_live_gate_active
		or _live_gate_idle_boundary_emitted
		or entry_background_prewarm == null
		or not entry_background_prewarm.has_method("is_idle_prewarm_settled")
		or not bool(entry_background_prewarm.is_idle_prewarm_settled())
	):
		return
	if (
		_battle_perf_live_gate.has_method("has_boundary")
		and bool(_battle_perf_live_gate.has_boundary("charselect_idle_begin"))
	):
		if _battle_perf_live_gate.has_method("settle_idle_reentry"):
			_battle_perf_live_gate.settle_idle_reentry()
		_live_gate_idle_boundary_emitted = true
		return
	if (
		_battle_perf_live_gate.has_method("prepare_idle_measurement")
		and not bool(_battle_perf_live_gate.prepare_idle_measurement())
	):
		return
	_live_gate_idle_boundary_emitted = true
	_mark_live_gate_boundary("charselect_idle_begin")


func _arm_live_gate_idle_reentry_if_needed() -> void:
	if (
		_battle_perf_live_gate_active
		and _battle_perf_live_gate != null
		and _battle_perf_live_gate.has_method("has_boundary")
		and bool(_battle_perf_live_gate.has_boundary("charselect_idle_begin"))
		and _battle_perf_live_gate.has_method("note_idle_reentry")
	):
		_battle_perf_live_gate.note_idle_reentry()


func _mark_live_gate_boundary(boundary_name: String) -> void:
	if (
		_battle_perf_live_gate_active
		and _battle_perf_live_gate != null
		and _battle_perf_live_gate.has_method("mark_boundary")
	):
		if (
			_battle_perf_live_gate.has_method("has_boundary")
			and bool(_battle_perf_live_gate.has_boundary(boundary_name))
		):
			return
		_battle_perf_live_gate.mark_boundary(boundary_name)


func _note_live_gate_idle_interaction(kind: String) -> void:
	if (
		_battle_perf_live_gate_active
		and _battle_perf_live_gate != null
		and _battle_perf_live_gate.has_method("note_idle_interaction")
	):
		_battle_perf_live_gate.note_idle_interaction(kind)


func debug_set_battle_perf_live_gate(live_gate: Object) -> void:
	_battle_perf_live_gate = live_gate
	_battle_perf_live_gate_active = live_gate != null and live_gate.has_method("mark_boundary")
	_arm_live_gate_idle_reentry_if_needed()


func _show_locked_character_feedback() -> void:
	locked_character_feedback_timer = LOCKED_CHARACTER_FEEDBACK_DURATION
	queue_redraw()


func _go_back() -> void:
	if _confirm_intro_state.active:
		return
	back_requested.emit()
	if main_menu_scene_path != "":
		call_deferred("_change_to_main_menu")


func _change_to_main_menu() -> void:
	if main_menu_scene_path == "" or not is_inside_tree() or get_tree() == null:
		return
	get_tree().change_scene_to_file(main_menu_scene_path)


func _store_selection(character: Dictionary) -> void:
	var state: Node = get_node_or_null("/root/GameSelectionState") if is_inside_tree() else null
	if state != null and state.has_method("set_character"):
		state.set_character(character)
	if state != null and state.has_method("request_character_prologue_entry"):
		state.request_character_prologue_entry()
	if (
		TowerAscentFeatureFlags.is_vertical_slice_enabled()
		and state != null
		and state.has_method("request_tower_start_card_entry")
	):
		state.request_tower_start_card_entry()
	if state != null and state.has_method("set_league_mode"):
		state.set_league_mode(selected_league_mode)


func _resolve_entry_league_mode(state: Object, selection: Dictionary) -> String:
	# 이 세션에서 아직 난이도를 고른 적이 없으면(게임을 막 켠 첫 진입) 마지막으로
	# 저장된 난이도를 복원해 세션 상태에도 올린다. 세션 중 정해진 값(직접 선택·부스
	# 리셋·온라인 강제·둑탑 이어하기 복원)은 그대로 이어받는다.
	if (
		state.has_method("has_session_league_choice")
		and not bool(state.has_session_league_choice())
	):
		var saved_mode: String = LeagueSettings.get_league_mode()
		if state.has_method("set_league_mode"):
			state.set_league_mode(saved_mode)
		return saved_mode
	return _normalize_league_mode(str(selection.get("league_mode", DEFAULT_LEAGUE_MODE)))


func _select_league_mode(mode: String) -> void:
	selected_league_mode = _normalize_league_mode(mode)
	_audio_controller.play_difficulty_select()
	_restart_league_brush_mark(selected_league_mode)
	var state: Node = get_node_or_null("/root/GameSelectionState") if is_inside_tree() else null
	if state != null and state.has_method("set_league_mode"):
		state.set_league_mode(selected_league_mode)
	if is_inside_tree():
		# 라이브 화면에서 직접 고른 난이도만 마지막 설정으로 저장한다(게임을 껐다
		# 켜도 유지). 트리 밖 인스턴스(구조 스모크)는 실 user:// 설정을 건드리지 않는다.
		LeagueSettings.set_league_mode(selected_league_mode)
	queue_redraw()


func _cycle_league_mode(direction: int) -> void:
	var modes: Array[String] = []
	for button_value in LEAGUE_BUTTONS:
		if button_value is Dictionary:
			modes.append(str((button_value as Dictionary).get("mode", "")))
	if modes.is_empty():
		return
	var current_index: int = maxi(0, modes.find(selected_league_mode))
	_select_league_mode(modes[wrapi(current_index + direction, 0, modes.size())])


func _cycle_language() -> void:
	var options := LanguageSettings.get_language_options()
	if options.is_empty():
		return
	var current_language := LanguageSettings.get_language()
	var current_index := options.find(current_language)
	var next_index := 0
	if current_index >= 0:
		next_index = (current_index + 1) % options.size()
	_apply_language(str(options[next_index]))


func _apply_language(language: String) -> void:
	var selected_character_id := ""
	var selected_runtime_id := ""
	if selected_index >= 0 and selected_index < characters.size():
		var current_value: Variant = characters[selected_index]
		if current_value is Dictionary:
			var current_character: Dictionary = current_value
			selected_character_id = str(current_character.get("id", ""))
			selected_runtime_id = str(current_character.get("runtime_id", ""))
	LanguageSettings.set_language(language)
	characters = LanguageSettings.localize_character_list(CharacterSelectData.get_characters())
	_refresh_visible_indices()
	var restored_index := _find_character_index(selected_character_id, selected_runtime_id)
	if restored_index >= 0:
		selected_index = restored_index
	_prepare_hover_state()
	hovered_index = -1
	hovered_skill_index = -1
	skill_icon_rects.clear()
	_sync_preview()
	queue_redraw()


func _find_character_index(character_id: String, runtime_character_id: String) -> int:
	for i in range(characters.size()):
		var character_value: Variant = characters[i]
		if not (character_value is Dictionary):
			continue
		var character: Dictionary = character_value
		if character_id != "" and str(character.get("id", "")) == character_id:
			return i
		if runtime_character_id != "" and str(character.get("runtime_id", "")) == runtime_character_id:
			return i
	return -1


func _normalize_league_mode(mode: String) -> String:
	return BattleSceneConfig.normalize_league_mode(mode)


func _try_begin_confirm_intro(character: Dictionary, next_scene_path: String) -> bool:
	if preview == null or not preview.has_method("play_fullframe_one_shot"):
		return false
	var config := MotionConfigBuilder.build_confirm_intro_config(character)
	if config.is_empty():
		return false
	config["request_context"] = "confirm_intro"
	if not bool(preview.call("play_fullframe_one_shot", config)):
		return false
	_confirm_intro_state.begin(character, next_scene_path)
	if not preview.has_method("is_one_shot_loading") or not bool(preview.call("is_one_shot_loading")):
		_start_confirm_intro_presentation()
	queue_redraw()
	return true


func _play_preview_click_motion(character: Dictionary) -> void:
	if preview == null or not preview.has_method("play_fullframe_one_shot"):
		return
	var config := _build_preview_click_motion_config(character)
	if config.is_empty():
		return
	config["request_context"] = "preview_click"
	if not bool(preview.call("play_fullframe_one_shot", config)):
		return
	if preview.has_method("set_interaction_state"):
		preview.set_interaction_state(1.0, 1.0, true)
	if not preview.has_method("is_one_shot_loading") or not bool(preview.call("is_one_shot_loading")):
		_prepare_click_motion_voice(character)


func _is_preview_chest_click(character: Dictionary, screen_position: Vector2) -> bool:
	if _build_preview_chest_click_motion_config(character).is_empty():
		return false
	if preview == null or not preview.has_method("is_point_in_live2d_region"):
		return false
	var hit_value: Variant = character.get("chest_click_hit_rect", Rect2())
	if not (hit_value is Rect2):
		return false
	var hit_rect: Rect2 = hit_value
	if not hit_rect.has_area():
		return false
	return bool(preview.call(
		"is_point_in_live2d_region",
		screen_position - preview.position,
		hit_rect
	))


func _play_preview_chest_click_motion(character: Dictionary) -> void:
	if preview == null or not preview.has_method("play_fullframe_one_shot"):
		return
	var config := _build_preview_chest_click_motion_config(character)
	if config.is_empty():
		_play_preview_click_motion(character)
		return
	if preview.has_method("set_interaction_state"):
		preview.set_interaction_state(1.0, 1.0, true)
	if not bool(preview.call("play_fullframe_one_shot", config)):
		_play_preview_click_motion(character)
		return
	_prepare_chest_click_motion_voice(character)


func _build_preview_click_motion_config(character: Dictionary) -> Dictionary:
	return MotionConfigBuilder.build_preview_click_motion_config(character)


func _build_preview_chest_click_motion_config(character: Dictionary) -> Dictionary:
	return MotionConfigBuilder.build_preview_chest_click_motion_config(character)


func _request_confirm_intro_finish() -> void:
	match _confirm_intro_state.request_finish():
		CharacterSelectConfirmIntroState.ACTION_START_FLASH:
			_start_confirm_intro_exit_flash()
		CharacterSelectConfirmIntroState.ACTION_FINISH:
			_finish_confirm_intro()


func _update_confirm_intro(delta: float) -> void:
	if not _confirm_intro_state.active:
		return
	var action := _confirm_intro_state.advance(delta)
	_update_confirm_intro_voice(delta)
	if action == CharacterSelectConfirmIntroState.ACTION_START_FLASH:
		_start_confirm_intro_exit_flash()


func _start_confirm_intro_exit_flash() -> void:
	if confirm_intro_exit_flash_overlay == null:
		_finish_confirm_intro()
		return
	_confirm_intro_state.mark_flash_started()
	confirm_intro_exit_flash_overlay.size = _resolved_view_size()
	confirm_intro_exit_flash_overlay.call(
		"play",
		_confirm_intro_state.build_flash_payload(preview_rect_cache)
	)


func _finish_confirm_intro() -> void:
	var next_scene_path := _confirm_intro_state.finish()
	_stop_confirm_intro_voice()
	if confirm_intro_exit_flash_overlay != null and confirm_intro_exit_flash_overlay.has_method("cancel"):
		confirm_intro_exit_flash_overlay.call("cancel")
	if next_scene_path != "":
		_change_to_battle_scene(next_scene_path)


func _on_preview_one_shot_finished() -> void:
	if _confirm_intro_state.active:
		_request_confirm_intro_finish()


func _on_preview_one_shot_started(context: String) -> void:
	match context:
		"confirm_intro":
			if _confirm_intro_state.active:
				_start_confirm_intro_presentation()
		"preview_click":
			if selected_index >= 0 and selected_index < characters.size():
				_prepare_click_motion_voice(characters[selected_index])


func _on_preview_one_shot_load_failed(context: String) -> void:
	match context:
		"confirm_intro":
			# The selection itself is already committed. Do not strand the input
			# lock when optional presentation art fails; continue to battle.
			if _confirm_intro_state.active:
				_finish_confirm_intro()
		"preview_click":
			_stop_click_motion_voice()


func _start_confirm_intro_presentation() -> void:
	if not _confirm_intro_state.active:
		return
	if preview != null and preview.has_method("play_confirm_vfx"):
		preview.call("play_confirm_vfx", {
			"character_id": str(_confirm_intro_state.character.get("id", "")),
			"amount": 1.0,
		})
	_prepare_confirm_intro_voice(_confirm_intro_state.character)


func _on_confirm_intro_exit_flash_finished() -> void:
	if _confirm_intro_state.active:
		_finish_confirm_intro()


func _change_to_battle_scene(scene_path: String) -> void:
	if scene_path == "" or not is_inside_tree() or get_tree() == null or _battle_scene_transition_started:
		return
	_battle_scene_transition_started = true
	var tree := get_tree()
	var packed: PackedScene = await BattleSceneEntryTransition.prepare(
		self, scene_path, _selected_character_runtime_type(), _selected_entry_stage_id())
	if not is_inside_tree(): return
	if packed == null:
		_battle_scene_transition_started = false
		return
	_audio_controller.play_battle_entry(tree)
	if BattleSceneEntryTransition.commit(tree, packed) != OK:
		_battle_scene_transition_started = false


func _prepare_click_motion_voice(character: Dictionary) -> void:
	_audio_controller.prepare_click_voice(character)


func _prepare_chest_click_motion_voice(character: Dictionary) -> void:
	_audio_controller.stop_click_voice()
	var path := str(character.get("chest_click_motion_voice_path", ""))
	if path == "":
		return
	var voice_character := character.duplicate()
	voice_character["click_motion_voice_path"] = path
	voice_character["confirm_intro_voice_path"] = ""
	voice_character["click_motion_voice_delay"] = float(character.get("chest_click_motion_voice_delay", 0.0))
	voice_character["click_motion_voice_volume_db"] = float(character.get("chest_click_motion_voice_volume_db", -6.0))
	_audio_controller.prepare_click_voice(voice_character)


func _update_click_motion_voice(delta: float) -> void:
	_audio_controller.update_click_voice(delta)


func _stop_click_motion_voice() -> void:
	_audio_controller.stop_click_voice()


func _prepare_confirm_intro_voice(character: Dictionary) -> void:
	_audio_controller.prepare_confirm_voice(character)


func _update_confirm_intro_voice(delta: float) -> void:
	_audio_controller.update_confirm_voice(delta)


func _stop_confirm_intro_voice() -> void:
	_audio_controller.stop_confirm_voice()


func _draw_background(view_size: Vector2, backdrop_fullscreen: bool = false) -> void:
	if backdrop_fullscreen:
		# Slice H: the fullscreen backdrop host IS the background. Only
		# translucent ambience may draw here. The selection-only dokkaebi tint
		# avoids reintroducing the old per-character neon conflict.
		var accent := _chrome_accent()
		draw_rect(Rect2(Vector2.ZERO, view_size), Color(accent.r, accent.g, accent.b, 0.05))
	else:
		draw_rect(Rect2(Vector2.ZERO, view_size), CHROME_BG_BASE)
		var upper_h: float = view_size.y * 0.39
		draw_rect(Rect2(0.0, 0.0, view_size.x, upper_h), CHROME_BG_UPPER)
		draw_rect(Rect2(0.0, upper_h, view_size.x, view_size.y - upper_h), CHROME_BG_LOWER)
		draw_line(Vector2(0.0, upper_h), Vector2(view_size.x, upper_h), CHROME_HAIRLINE, 1.0)


func _diag_panel_geometry(rect: Rect2, cut: float) -> Dictionary:
	var view_size := _resolved_view_size()
	if _diag_panel_cache_view_size != view_size:
		_diag_panel_point_cache.clear()
		_diag_panel_cache_view_size = view_size
	var key := "%.2f_%.2f_%.2f_%.2f_%.2f" % [rect.position.x, rect.position.y, rect.size.x, rect.size.y, cut]
	var cached: Variant = _diag_panel_point_cache.get(key)
	if cached is Dictionary:
		return cached
	if _diag_panel_point_cache.size() >= 64:
		_diag_panel_point_cache.clear()
	var corner: float = clampf(cut, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	# Convex hexagon: top-left and bottom-right corners get the diagonal cut.
	var fill_points := PackedVector2Array([
		rect.position + Vector2(corner, 0.0),
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.end.x, rect.end.y - corner),
		Vector2(rect.end.x - corner, rect.end.y),
		Vector2(rect.position.x, rect.end.y),
		Vector2(rect.position.x, rect.position.y + corner),
	])
	var outline_points := fill_points.duplicate()
	outline_points.append(fill_points[0])
	var geometry := {
		"fill": fill_points,
		"outline": outline_points,
	}
	_diag_panel_point_cache[key] = geometry
	return geometry


func _draw_diag_panel(rect: Rect2, cut: float, fill: Color, border: Color, border_width: float) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var geometry := _diag_panel_geometry(rect, cut)
	var fill_points: PackedVector2Array = geometry.get("fill", PackedVector2Array())
	var outline_points: PackedVector2Array = geometry.get("outline", PackedVector2Array())
	if fill.a > 0.0 and fill_points.size() >= 3:
		draw_colored_polygon(fill_points, fill)
	if border.a > 0.0 and border_width > 0.0 and outline_points.size() >= 2:
		draw_polyline(outline_points, border, border_width)


func _draw_header(view_size: Vector2) -> void:
	var font := ThemeDB.fallback_font
	var column := _card_column_rect(view_size)
	var desktop := view_size.x >= 980.0
	var title_pos := Vector2(column.position.x + 12.0, 54.0)
	if not desktop:
		title_pos = Vector2(CharacterSelectLayout.COMPACT_HEADER_TITLE_LEFT, 36.0)
	var title_size := 36 if desktop else 28
	draw_rect(Rect2(title_pos + Vector2(-12.0, 5.0), Vector2(3.0, float(title_size) + 5.0)), Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.82))
	# 코덱스 재리뷰 P3(2026-09-19): compact 제목 폭은 레이아웃 소유(LANGUAGE 버튼이 제목 최소 폭을 예약한다).
	var title_width := column.size.x - 24.0 if desktop else CharacterSelectLayout.compact_header_title_width(view_size)
	# 피드백30-8: "캐릭터 선택" → "주인공 선택".
	_draw_text_left_fitted(font, LanguageSettings.translate_text("주인공 선택"), title_pos, title_width, title_size, 30 if desktop else 24, Color(1.0, 1.0, 1.0, 0.98))
	var subtitle := "SELECT YOUR HERO"
	var subtitle_pos := title_pos + Vector2(0.0, float(title_size) + 8.0)
	_draw_text_left(font, subtitle, subtitle_pos, 13, Color(0.67, 0.62, 0.50, 0.78))
	if desktop:
		var subtitle_size := font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13)
		var rule_y := subtitle_pos.y + 7.0
		var rule_start := subtitle_pos.x + subtitle_size.x + 14.0
		if rule_start < view_size.x * 0.42:
			draw_line(Vector2(rule_start, rule_y), Vector2(view_size.x * 0.42, rule_y), Color(CHROME_HAIRLINE.r, CHROME_HAIRLINE.g, CHROME_HAIRLINE.b, 0.14), 1.0)


func _draw_card_column(rect: Rect2) -> void:
	# v2 G1: no container box — roster cards float on the background like the
	# rest of the unified card language. Mobile keeps a subtle strip.
	if _resolved_view_size().x < 980.0:
		draw_rect(rect, Color(0.014, 0.015, 0.019, 0.42))
		draw_rect(rect, Color(CHROME_PANEL_BORDER.r, CHROME_PANEL_BORDER.g, CHROME_PANEL_BORDER.b, 0.14), false, 1.0)
	card_rects = _layout_cards(_resolved_view_size())
	for idx in visible_indices:
		_draw_character_card(int(idx), card_rects.get(int(idx), Rect2()))
	language_rect = _language_button_rect(_resolved_view_size())
	_draw_language_button(language_rect)


func _draw_character_card(index: int, rect: Rect2) -> void:
	if rect.size.x <= 1.0 or index < 0 or index >= characters.size():
		return
	var character: Dictionary = characters[index]
	var accent := _chrome_accent()
	var glow := _chrome_glow()
	var selected := index == selected_index
	var hovered := index == hovered_index
	var unlocked := _is_character_unlocked(character)
	var font := ThemeDB.fallback_font
	if rect.size.x > rect.size.y * 1.5:
		_draw_character_card_horizontal(index, rect, character, accent, glow, selected, hovered, unlocked, font)
		return
	var frame_texture := _chrome_texture("roster_selected" if selected else "roster_idle")
	if frame_texture != null:
		# The painted plaque keeps wide transparent margins, so a flat halo rect
		# behind it shows through as a hard-edged box. Selection/hover state is
		# carried by the frame art plus a silhouette-safe modulate lift instead.
		var frame_modulate := Color.WHITE
		if hovered and not selected:
			frame_modulate = Color(1.06, 1.06, 1.04, 1.0)
		if not unlocked:
			frame_modulate = Color(0.62, 0.62, 0.60, 0.72)
		_draw_nine_patch_texture(frame_texture, rect, ROSTER_CARD_SLICE, frame_modulate)
	else:
		# Untextured fallback only: its opaque fill covers the halo rect.
		if selected or hovered:
			draw_rect(rect.grow(8.0), Color(glow.r, glow.g, glow.b, 0.14 if selected else 0.07))
		draw_rect(rect, Color(0.008, 0.009, 0.007, 0.98))
	var image_rect := rect.grow(-6.0)
	var texture: Texture2D = portrait_textures.get(index, null)
	if texture != null:
		var source_rect := _character_card_face_source_rect(texture, image_rect, character)
		draw_texture_rect_region(texture, image_rect, source_rect, Color(1.0, 1.0, 1.0, 0.96 if unlocked else 0.36))
	else:
		draw_rect(image_rect, Color(accent.r, accent.g, accent.b, 0.22 if unlocked else 0.08))
	if not unlocked:
		_draw_locked_card_overlay(image_rect, accent)
	var name_band := Rect2(rect.position.x, rect.end.y - 34.0, rect.size.x, 34.0)
	draw_rect(name_band, Color(0.0, 0.0, 0.0, 0.74))
	draw_line(name_band.position, Vector2(name_band.end.x, name_band.position.y), Color(CHROME_HAIRLINE.r, CHROME_HAIRLINE.g, CHROME_HAIRLINE.b, 0.30), 1.0)
	if selected:
		draw_rect(Rect2(name_band.position + Vector2(6.0, 12.0), Vector2(3.0, 10.0)), Color(accent.r, accent.g, accent.b, 0.95))
	var character_name := str(character.get("character_name", character.get("name", "")))
	_draw_text_center_fitted(font, character_name, Vector2(rect.get_center().x, rect.end.y - 17.0), rect.size.x - 14.0, 18, 15, Color.WHITE if unlocked else Color(0.78, 0.82, 0.88, 0.90))
	_draw_roster_seal(rect, index, accent, selected, unlocked)


func _draw_character_card_horizontal(index: int, rect: Rect2, character: Dictionary, accent: Color, glow: Color, selected: bool, hovered: bool, unlocked: bool, font: Font) -> void:
	# Phase 2: painted ink/bronze frame replaces the rounded glass card. The
	# portrait and copy remain runtime layers so localization and roster data
	# stay independent from the art.
	var frame_key := "roster_selected" if selected else "roster_idle"
	var frame_texture := _chrome_texture(frame_key)
	if frame_texture != null:
		# No flat selection halo here — the plaque art is transparent well inside
		# `rect`, so a grow() rect renders as a visible box around the card.
		var frame_modulate := Color(1.06, 1.06, 1.04, 1.0) if hovered and not selected else Color.WHITE
		if not unlocked:
			frame_modulate = Color(0.62, 0.62, 0.60, 0.72)
		_draw_nine_patch_texture(frame_texture, rect.grow(2.0), ROSTER_CARD_SLICE, frame_modulate)
	else:
		if selected:
			draw_rect(rect.grow(6.0), Color(glow.r, glow.g, glow.b, 0.10))
		draw_style_box(_get_roster_card_box(Color(0.026, 0.027, 0.023, 0.95), CHROME_PANEL_BORDER, 1), rect)
	# Portrait = the cutout PNG itself blending onto the card fill — no crop
	# box, no divider hairline; the silhouette IS the boundary.
	var portrait_rect := Rect2(rect.position + Vector2(4.0, 3.0), Vector2(rect.size.x * 0.56, rect.size.y - 6.0))
	var thumb_side: float = portrait_rect.size.y
	var glow_center := portrait_rect.position + Vector2(portrait_rect.size.x * 0.40, portrait_rect.size.y * 0.48)
	draw_circle(glow_center, rect.size.y * 0.44, Color(accent.r, accent.g, accent.b, 0.10 if unlocked else 0.04))
	draw_circle(glow_center, rect.size.y * 0.26, Color(accent.r, accent.g, accent.b, 0.08 if unlocked else 0.03))
	var texture: Texture2D = portrait_textures.get(index, null)
	if texture != null:
		var source_rect := _character_card_face_source_rect(texture, portrait_rect, character)
		draw_texture_rect_region(texture, portrait_rect, source_rect, Color(1.0, 1.0, 1.0, 0.96 if unlocked else 0.34))
	else:
		draw_circle(glow_center, rect.size.y * 0.30, Color(accent.r, accent.g, accent.b, 0.20 if unlocked else 0.07))
	var text_left: float = rect.position.x + rect.size.x * 0.50
	var character_name := str(character.get("character_name", character.get("name", "")))
	_draw_text_left_fitted(font, character_name, Vector2(text_left, rect.get_center().y - 28.0), rect.end.x - text_left - 8.0, 22, 18, Color.WHITE if unlocked else Color(0.76, 0.80, 0.86, 0.88))
	var role_text := str(character.get("role", ""))
	if role_text.strip_edges() != "":
		var glyph_center := Vector2(text_left + 5.0, rect.get_center().y + 16.0)
		_draw_jade_knot_marker(glyph_center, accent, 0.85 if unlocked else 0.40)
		# The selection arrow sits at center.y±6 — no vertical overlap with the
		# tag row, so only a small right margin is reserved (not an arrow zone).
		var tag_spec := _role_tag_draw_spec(role_text, rect.end.x - 8.0 - (text_left + 14.0))
		_draw_text_left(font, str(tag_spec.get("text", role_text)), Vector2(text_left + 14.0, rect.get_center().y + 8.0), int(tag_spec.get("font_size", 10)), Color(0.68, 0.63, 0.52, 0.85 if unlocked else 0.55))
	if not unlocked:
		var badge_rect := Rect2(rect.position + Vector2(10.0, 10.0), Vector2(minf(70.0, thumb_side + 4.0), 18.0))
		_draw_seal_badge(badge_rect, LanguageSettings.translate_text("해금 필요"), "", true)
	_draw_roster_seal(rect, index, accent, selected, unlocked)
	if selected:
		var arrow_x: float = rect.end.x - 16.0
		var arrow := PackedVector2Array([
			Vector2(arrow_x, rect.get_center().y - 6.0),
			Vector2(arrow_x + 7.0, rect.get_center().y),
			Vector2(arrow_x, rect.get_center().y + 6.0),
		])
		draw_colored_polygon(arrow, Color(accent.r, accent.g, accent.b, 0.95))


func _get_roster_card_box(fill: Color, border: Color, border_width: int) -> StyleBoxFlat:
	if _roster_card_box == null:
		_roster_card_box = StyleBoxFlat.new()
		_roster_card_box.anti_aliasing = true
		_roster_card_box.corner_detail = 8
		_roster_card_box.set_corner_radius_all(16)
		_roster_card_box.shadow_size = 10
		_roster_card_box.shadow_color = Color(0.0, 0.0, 0.0, 0.36)
		_roster_card_box.shadow_offset = Vector2(0.0, 4.0)
	_roster_card_box.bg_color = fill
	_roster_card_box.border_color = border
	_roster_card_box.set_border_width_all(border_width)
	return _roster_card_box


func _role_tag_draw_spec(role_text: String, max_width: float) -> Dictionary:
	# Localized role names vary widely in width (Codex G1 review memo) —
	# Prefer 12px, preserving the previous 9px floor before ellipsizing.
	var font := ThemeDB.fallback_font
	var trimmed := role_text.strip_edges()
	for candidate_size_value in [12, 11, 10, 9]:
		var candidate_size := int(candidate_size_value)
		if font.get_string_size(trimmed, HORIZONTAL_ALIGNMENT_LEFT, -1.0, candidate_size).x <= max_width:
			return {"text": trimmed, "font_size": candidate_size}
	var clipped := trimmed
	while clipped.length() > 1 and font.get_string_size(clipped + "…", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9).x > max_width:
		clipped = clipped.substr(0, clipped.length() - 1)
	return {"text": clipped + "…", "font_size": 9}


func _draw_locked_card_overlay(image_rect: Rect2, _accent: Color) -> void:
	draw_rect(image_rect, Color(0.0, 0.0, 0.0, 0.46))
	var badge_width: float = min(92.0, max(64.0, image_rect.size.x - 24.0))
	var badge_rect := Rect2(image_rect.position + Vector2(12.0, 12.0), Vector2(badge_width, 25.0))
	_draw_seal_badge(badge_rect, LanguageSettings.translate_text("해금 필요"), "", true)


func _draw_preview_frame(rect: Rect2) -> void:
	if selected_index < 0 or selected_index >= characters.size():
		return
	var character: Dictionary = characters[selected_index]
	var accent := _chrome_accent()
	# v2 G2: name_latin watermark behind the character — the screen draws
	# UNDER the LivePreview child, so this lands over the themed backdrop and
	# behind the hero art. Outline-only chrome: no translucent fill may cover
	# the backdrop hole area (§3-1 hole-punch trap).
	var latin_name := str(character.get("name_latin", "")).strip_edges()
	if latin_name != "" and rect.size.x >= 640.0:
		var watermark_font := ThemeDB.fallback_font
		var watermark_size := 118
		# Reference-style oblique slant via a shear matrix. draw_set_transform
		# trap note (§ godot_runtime_traps): the identity-reset failure mode
		# requires a parent transform set earlier on the same canvas — this
		# screen's _draw sets NO other transform (sealed by the backdrop
		# smoke's source grep), so the default Transform2D() restore IS the
		# exact prior state.
		var watermark_origin := rect.position + Vector2(64.0, 40.0 + float(watermark_size))
		draw_set_transform_matrix(Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), watermark_origin))
		draw_string(watermark_font, Vector2.ZERO, latin_name, HORIZONTAL_ALIGNMENT_LEFT, -1.0, watermark_size, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.028))
		draw_set_transform_matrix(Transform2D())
	# Slice H: frameless hero — the fullscreen backdrop makes the frame border
	# read as a picture frame; only a short grounding accent bar remains.
	draw_rect(Rect2(rect.position.x + 26.0, rect.end.y + 3.0, 64.0, 2.0), Color(accent.r, accent.g, accent.b, 0.85))


func _draw_full_body_rail(view_size: Vector2) -> void:
	# D7 개정 + Slice H (정보 응집): the right rail hosts the info header
	# (difficulty / three signature skills — or the locked hint) above
	# the full-body Live2D panel, matching the reference right column.
	if selected_index < 0 or selected_index >= characters.size():
		return
	var rail := _full_body_rail_rect(view_size)
	if not rail.has_area():
		if _resolved_view_size().x >= 980.0:
			skill_icon_rects.clear()
		return
	var character: Dictionary = characters[selected_index]
	var accent := _chrome_accent()
	var glow := _chrome_glow()
	var unlocked := _is_character_unlocked(character)
	var scroll_texture := _chrome_texture("scroll_frame")
	if scroll_texture != null:
		_draw_nine_patch_texture(scroll_texture, rail.grow(5.0), SCROLL_FRAME_SLICE)
	else:
		PremiumPanelFrame.draw_panel(self, rail, PremiumPanelFrame.KIND_SECTION, CHROME_PANEL_FILL, CHROME_PANEL_BORDER, 1.0)
	var inner := rail.grow(-8.0)
	var font := ThemeDB.fallback_font
	var header_height := 0.0
	if bool(character.get("preview_only", false)):
		skill_icon_rects.clear()
		_draw_text_left(font, LanguageSettings.translate_text("준비중"), inner.position + Vector2(SCROLL_CONTENT_INSET_LEFT, SCROLL_OVERHANG_HEADER_RESERVE + 26.0), 18, Color(0.78, 0.73, 0.62, 0.92))
		header_height = SCROLL_OVERHANG_HEADER_RESERVE + 70.0
	elif unlocked:
		var header_left: float = inner.position.x + SCROLL_CONTENT_INSET_LEFT
		var header_right: float = inner.end.x - SCROLL_CONTENT_INSET_RIGHT
		var header_width: float = maxf(1.0, header_right - header_left)
		_draw_difficulty(Vector2(header_left, inner.position.y + SCROLL_OVERHANG_HEADER_RESERVE + 10.0), int(character.get("difficulty_stars", 1)), accent)
		# Labeled sections (reference rhythm): icons without their labels read
		# as floating decorations.
		_draw_text_left(font, LanguageSettings.translate_text("대표 스킬"), Vector2(header_left, inner.position.y + SCROLL_OVERHANG_HEADER_RESERVE + 38.0), 14, Color(0.72, 0.67, 0.55, 0.90))
		var icon_row_y: float = inner.position.y + SCROLL_OVERHANG_HEADER_RESERVE + 60.0
		_draw_skill_icons(Rect2(Vector2(header_left, icon_row_y), Vector2(header_width, 82.0)), selected_index, character, accent, glow)
		header_height = SCROLL_OVERHANG_HEADER_RESERVE + 60.0 + 82.0 + 14.0
	else:
		skill_icon_rects.clear()
		_draw_locked_info_status(Rect2(inner.position + Vector2(6.0, SCROLL_OVERHANG_HEADER_RESERVE + 10.0), Vector2(inner.size.x - 12.0, 76.0)), character, accent)
		header_height = SCROLL_OVERHANG_HEADER_RESERVE + 96.0
	# The confirm CTA lives inside the rail bottom on desktop (reference
	# right-column composition) — reserve its band.
	var panel_rect := Rect2(
		inner.position + Vector2(0.0, header_height),
		Vector2(inner.size.x, inner.size.y - header_height - CharacterSelectLayout.RAIL_CTA_FOOTER_RESERVE)
	)
	_draw_full_body_live2d_panel(panel_rect, selected_index, character, accent)
	_draw_scroll_overhang(rail)


func _draw_info_panel(rect: Rect2) -> void:
	if selected_index < 0 or selected_index >= characters.size():
		return
	if rect.size.y < 48.0:
		# Yielded panel (narrow+short stacked layout) — draw nothing and drop
		# the skill icon hitboxes so hover/tooltip cannot fire on ghost rects.
		skill_icon_rects.clear()
		return
	var character: Dictionary = characters[selected_index]
	var accent := _chrome_accent()
	var glow := _chrome_glow()
	var font := ThemeDB.fallback_font
	var band_texture := _chrome_texture("hanji_band")
	if band_texture != null:
		_draw_nine_patch_texture(band_texture, rect, HANJI_BAND_SLICE)
	else:
		_draw_diag_panel(rect, CHROME_DIAG_CUT, CHROME_PANEL_FILL, CHROME_PANEL_BORDER, 1.2)
		draw_rect(rect.grow(-6.0), Color(1.0, 1.0, 1.0, 0.05), false, 1.0)
		_draw_jangseok_corners(rect.grow(3.0), glow, 0.56, 26.0)
	var layout := _build_info_panel_layout(rect, character, font)
	var character_class_name := str(character.get("class_name", character.get("name", "")))
	var character_name := str(character.get("character_name", character.get("name", "")))
	var unlocked := _is_character_unlocked(character)
	# Row budget: blocks that would overflow the panel rect are dropped
	# top-down instead of bleeding over the action bar / card column below.
	var blocks := _info_panel_visible_blocks(rect, layout, unlocked)
	_draw_text_line_block(font, _layout_string_lines(layout, "role_lines"), layout.get("role_top_left", rect.position), 17, Color(accent.r, accent.g, accent.b, 0.94), 22.0)
	if bool(blocks.get("name", false)):
		_draw_text_left(font, character_name, layout.get("name_top_left", rect.position), int(layout.get("name_font_size", 31)), Color.WHITE)
		_draw_badge(layout.get("badge_top_left", rect.position), character_class_name, accent)
	if bool(blocks.get("tagline", false)):
		_draw_text_line_block(font, _layout_string_lines(layout, "tagline_lines"), layout.get("tagline_top_left", rect.position), 20, Color(0.88, 0.92, 0.97, 0.98), 26.0)
	if bool(blocks.get("description", false)):
		_draw_text_line_block(font, _layout_string_lines(layout, "description_lines"), layout.get("description_top_left", rect.position), 17, Color(0.78, 0.75, 0.67, 0.96), 25.0)
	if bool(blocks.get("difficulty", false)) and not bool(character.get("preview_only", false)):
		_draw_difficulty(layout.get("difficulty_top_left", rect.position), int(character.get("difficulty_stars", 1)), accent)
	if bool(character.get("preview_only", false)):
		skill_icon_rects.clear()
	elif unlocked:
		if bool(blocks.get("skills", false)):
			_draw_text_left(font, LanguageSettings.translate_text("대표 스킬"), layout.get("skills_label_top_left", rect.position), 15, Color(0.78, 0.73, 0.62, 0.92))
			_draw_skill_icons(layout.get("skill_rect", Rect2()), selected_index, character, accent, glow)
		else:
			skill_icon_rects.clear()
	else:
		skill_icon_rects.clear()
		if bool(blocks.get("locked", false)):
			_draw_locked_info_status(layout.get("locked_status_rect", Rect2()), character, accent)
	_draw_full_body_live2d_panel(layout.get("full_body_rect", Rect2()), selected_index, character, accent)


func _info_panel_visible_blocks(rect: Rect2, layout: Dictionary, unlocked: bool) -> Dictionary:
	return CharacterSelectLayout.info_panel_visible_blocks(rect, layout, unlocked)


func _build_info_panel_layout(rect: Rect2, character: Dictionary, font: Font) -> Dictionary:
	return CharacterSelectLayout.build_info_panel_layout(rect, character, font)


func _layout_string_lines(layout: Dictionary, key: String) -> Array[String]:
	return CharacterSelectLayout.layout_string_lines(layout, key)


func _draw_locked_info_status(rect: Rect2, character: Dictionary, _accent: Color) -> void:
	var hint := str(character.get("unlock_hint", "해금 후 플레이 가능"))
	_draw_seal_badge(
		rect,
		LanguageSettings.translate_text("해금 필요"),
		LanguageSettings.translate_text(hint),
		false
	)


func _draw_seal_badge(rect: Rect2, title: String, hint: String, compact: bool) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var font := ThemeDB.fallback_font
	var cinnabar := Color(0.64, 0.19, 0.12, 0.94)
	draw_rect(rect, Color(0.025, 0.021, 0.016, 0.86))
	draw_line(rect.position + Vector2(0.0, 1.0), Vector2(rect.end.x, rect.position.y + 1.0), Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.48), 1.0)
	draw_line(Vector2(rect.position.x, rect.end.y - 1.0), rect.end - Vector2(0.0, 1.0), Color(cinnabar.r, cinnabar.g, cinnabar.b, 0.44), 1.0)
	var seal_radius := minf(rect.size.y * (0.31 if compact else 0.29), 18.0)
	var seal_center := Vector2(rect.position.x + seal_radius + (5.0 if compact else 10.0), rect.get_center().y)
	draw_circle(seal_center, seal_radius + 2.0, Color(0.02, 0.01, 0.008, 0.92))
	draw_circle(seal_center, seal_radius, cinnabar)
	draw_arc(seal_center, seal_radius * 0.68, 0.0, TAU, 20, Color(0.94, 0.74, 0.48, 0.76), 1.0)
	var seal_half := seal_radius * 0.32
	draw_rect(Rect2(seal_center - Vector2.ONE * seal_half, Vector2.ONE * seal_half * 2.0), Color(0.96, 0.76, 0.52, 0.72), false, 1.0)
	draw_line(seal_center + Vector2(-seal_half, 0.0), seal_center + Vector2(seal_half, 0.0), Color(0.96, 0.76, 0.52, 0.70), 1.0)
	var text_left := seal_center.x + seal_radius + (5.0 if compact else 12.0)
	if compact:
		var title_size := 10 if rect.size.y < 22.0 else 12
		_draw_text_left_fitted(font, title, Vector2(text_left, rect.get_center().y - float(title_size) * 0.62), rect.end.x - text_left - 4.0, title_size, 8 if rect.size.y < 22.0 else 10, Color(0.92, 0.82, 0.62, 0.96))
		return
	_draw_text_left_fitted(font, title, Vector2(text_left, rect.position.y + 10.0), rect.end.x - text_left - 8.0, 17, 14, Color(0.94, 0.82, 0.58, 0.98))
	if hint.strip_edges() != "":
		_draw_text_left_fitted(font, hint, Vector2(text_left, rect.position.y + 38.0), rect.end.x - text_left - 8.0, 13, 11, Color(0.76, 0.72, 0.63, 0.90))


func _draw_stats(origin: Vector2, max_width: float, character: Dictionary) -> void:
	var stats_value: Variant = character.get("stats", {})
	if not (stats_value is Dictionary):
		return
	var stats: Dictionary = stats_value
	if stats.is_empty():
		return
	var font := ThemeDB.fallback_font
	var keys := stats.keys()
	var col_count: int = min(3, keys.size())
	var col_w: float = max_width / float(max(1, col_count))
	for i in range(col_count):
		var key := str(keys[i])
		var value := int(stats.get(key, 0))
		var x := origin.x + float(i) * col_w
		_draw_text_left(font, key, Vector2(x, origin.y), 13, Color(0.82, 0.86, 0.90, 0.88))
		var track := Rect2(x, origin.y + 22.0, col_w - 24.0, 8.0)
		draw_rect(track, Color(0.0, 0.0, 0.0, 0.45))
		draw_rect(Rect2(track.position, Vector2(track.size.x * clamp(float(value) / 8.0, 0.0, 1.0), track.size.y)), Color(1.0, 0.76, 0.26, 0.90))
		draw_rect(track, Color(1.0, 1.0, 1.0, 0.18), false, 1.0)


func _action_bar_layout(view_size: Vector2) -> Dictionary:
	return CharacterSelectLayout.action_bar_layout(view_size, LEAGUE_BUTTONS)


func _build_league_button_layout(
	start_x: float,
	row_y: float,
	button_width: float,
	button_height: float,
	gap: float
) -> Dictionary:
	return CharacterSelectLayout.build_league_button_layout(
		LEAGUE_BUTTONS,
		start_x,
		row_y,
		button_width,
		button_height,
		gap
	)


func _draw_action_bar(view_size: Vector2) -> void:
	var character: Dictionary = characters[selected_index] if selected_index >= 0 and selected_index < characters.size() else {}
	var accent := _chrome_accent()
	var glow := _chrome_glow()
	var bar_layout := _action_bar_layout(view_size)
	back_rect = bar_layout.get("back", Rect2())
	junior_rect = bar_layout.get("junior", Rect2())
	champion_rect = bar_layout.get("champion", Rect2())
	limit_rect = bar_layout.get("limit", Rect2())
	mythic_rect = bar_layout.get("mythic", Rect2())
	confirm_rect = bar_layout.get("confirm", Rect2())
	_draw_unified_secondary_button(back_rect, LanguageSettings.translate_text("뒤로"))
	_draw_league_button(junior_rect, LanguageSettings.translate_text("수련"), "junior", LEAGUE_CHROME_COLORS["junior"])
	_draw_league_button(champion_rect, LanguageSettings.translate_text("격전"), "champion", LEAGUE_CHROME_COLORS["champion"])
	_draw_league_button(limit_rect, LanguageSettings.translate_text("극한"), "limit", LEAGUE_CHROME_COLORS["limit"])
	_draw_league_button(mythic_rect, LanguageSettings.translate_text("초월"), "mythic", LEAGUE_CHROME_COLORS["mythic"])
	var select_name := str(character.get("character_name", character.get("name", "")))
	if bool(character.get("preview_only", false)):
		_draw_button(confirm_rect, LanguageSettings.translate_text("준비중"), Color(0.62, 0.66, 0.74, 0.82), Color(0.055, 0.060, 0.072, 0.94), true)
		return
	if not character.is_empty() and not _is_character_unlocked(character):
		var locked_label := "아직 해금되지 않음" if locked_character_feedback_timer > 0.0 else "해금 필요"
		_draw_button(confirm_rect, LanguageSettings.translate_text(locked_label), Color(0.62, 0.66, 0.74, 0.82), Color(0.055, 0.060, 0.072, 0.94), true)
		return
	_draw_button(confirm_rect, LanguageSettings.format_select_label(select_name), glow, Color(accent.r * 0.20, accent.g * 0.24, accent.b * 0.24, 0.94), true)


func _draw_texture_cover(texture: Texture2D, target: Rect2, texture_modulate: Color = Color.WHITE) -> void:
	var texture_size := texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0 or target.size.x <= 1.0 or target.size.y <= 1.0:
		return
	var source := Rect2(Vector2.ZERO, texture_size)
	var texture_aspect: float = texture_size.x / max(1.0, texture_size.y)
	var target_aspect: float = target.size.x / max(1.0, target.size.y)
	if texture_aspect > target_aspect:
		source.size.x = texture_size.y * target_aspect
		source.position.x = (texture_size.x - source.size.x) * 0.5
	else:
		source.size.y = texture_size.x / max(0.01, target_aspect)
		source.position.y = (texture_size.y - source.size.y) * 0.5
	draw_texture_rect_region(texture, target, source, texture_modulate)


func _draw_badge(top_left: Vector2, label: String, accent: Color) -> void:
	# 피드백30-7: 직업 패(옻칠 판 + 청동 테 + 주사 낙관) — 라이브 프리뷰 이름표와 같은 기하.
	CharacterSelectLayout.draw_class_plaque(self, top_left, label, accent, ThemeDB.fallback_font, 13, _switch_reveal_progress())


func _badge_size(font: Font, label: String, font_size: int) -> Vector2:
	return CharacterSelectLayout.badge_size(font, label, font_size)


func _draw_difficulty(top_left: Vector2, stars: int, accent: Color) -> void:
	var font := ThemeDB.fallback_font
	var label := LanguageSettings.translate_text("난이도")
	_draw_text_left(font, label, top_left, 15, Color(0.82, 0.88, 0.94, 0.90))
	var star_x := top_left.x + font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x + 14.0
	for star_index in range(3):
		var filled: bool = star_index < int(clamp(stars, 0, 3))
		var star_color := Color(accent.r, accent.g, accent.b, 0.96) if filled else Color(0.50, 0.58, 0.66, 0.55)
		_draw_text_left(font, "★", Vector2(star_x + float(star_index) * 21.0, top_left.y - 1.0), 18, star_color)


func _draw_skill_icons(rect: Rect2, character_index: int, character: Dictionary, accent: Color, glow: Color) -> void:
	_ensure_cache_dictionaries()
	var icons_value: Variant = skill_icon_textures.get(character_index, [])
	var icons: Array = icons_value if icons_value is Array else []
	var skill_ids := _get_character_skill_preview_ids(character)
	var icon_rects := _signature_skill_icon_rects(rect, CHARACTER_SELECT_SIGNATURE_SKILL_COUNT)
	skill_icon_rects.clear()
	for icon_index in range(icon_rects.size()):
		var icon_rect: Rect2 = icon_rects[icon_index]
		var has_skill_data := icon_index < skill_ids.size() and str(skill_ids[icon_index]).strip_edges() != ""
		if has_skill_data:
			skill_icon_rects[icon_index] = icon_rect
		var hovered := has_skill_data and icon_index == hovered_skill_index
		draw_rect(icon_rect.grow(5.0 if hovered else 4.0), Color(glow.r, glow.g, glow.b, 0.22 if hovered else 0.12))
		var socket_texture := _chrome_texture("skill_socket")
		if socket_texture != null:
			draw_texture_rect(socket_texture, icon_rect.grow(5.0), false, Color(1.08, 1.05, 0.96, 1.0) if hovered else Color.WHITE)
		else:
			draw_rect(icon_rect, Color(0.014, 0.015, 0.012, 0.95))
		if icon_index < icons.size() and icons[icon_index] is Texture2D:
			_draw_texture_cover(icons[icon_index], icon_rect.grow(-7.0), Color.WHITE)
		else:
			draw_circle(icon_rect.get_center(), 14.0, Color(accent.r, accent.g, accent.b, 0.22))
			draw_circle(icon_rect.get_center(), 6.0, Color(accent.r, accent.g, accent.b, 0.75))
		if socket_texture == null:
			draw_rect(icon_rect, Color(accent.r, accent.g, accent.b, 0.96 if hovered else 0.86), false, 2.0 if hovered else 1.0)


func _draw_skill_hover_tooltip(view_size: Vector2) -> void:
	_skill_tooltip_draw_rect = Rect2()
	if hovered_skill_index < 0:
		return
	if selected_index < 0 or selected_index >= characters.size():
		return
	if not skill_icon_rects.has(hovered_skill_index):
		return
	var character: Dictionary = characters[selected_index]
	var skill_data: Dictionary = _get_skill_preview_data(character, hovered_skill_index)
	if skill_data.is_empty():
		return
	var anchor_rect: Rect2 = skill_icon_rects[hovered_skill_index]
	var accent := _chrome_accent()
	var skill_color := _skill_data_color(skill_data, accent)
	var font := ThemeDB.fallback_font
	var width: float = min(342.0, max(268.0, view_size.x - 48.0))
	if view_size.x < 980.0:
		width = min(326.0, max(236.0, view_size.x - 48.0))
	var text_width: float = width - 24.0
	var title := str(skill_data.get("korean", skill_data.get("name", ""))).strip_edges()
	var meta := _format_skill_meta(skill_data)
	var use_text := str(skill_data.get("how_to_use", "")).strip_edges()
	var description := str(skill_data.get("description", "")).strip_edges()
	var title_lines: Array[String] = _get_wrapped_text_lines(font, title, text_width, 20, 2)
	var meta_lines: Array[String] = _get_wrapped_text_lines(font, meta, text_width, 14, 1)
	var use_lines: Array[String] = _get_wrapped_text_lines(font, use_text, text_width, 14, 2)
	var desc_lines: Array[String] = _get_wrapped_text_lines(font, description, text_width, 15, 5)
	var height := 22.0 + float(title_lines.size()) * 25.0
	if not meta_lines.is_empty():
		height += float(meta_lines.size()) * 19.0 + 2.0
	if not use_lines.is_empty():
		height += float(use_lines.size()) * 19.0 + 4.0
	if not desc_lines.is_empty():
		height += 13.0 + float(desc_lines.size()) * 22.0
	height += 10.0
	var pos := Vector2(anchor_rect.end.x + 14.0, anchor_rect.position.y - 12.0)
	if pos.x + width > view_size.x - 18.0:
		pos.x = anchor_rect.position.x - width - 14.0
	pos.x = clamp(pos.x, 18.0, max(18.0, view_size.x - width - 18.0))
	pos.y = clamp(pos.y, 18.0, max(18.0, view_size.y - height - 18.0))
	var tooltip_rect := Rect2(pos, Vector2(width, height))
	_skill_tooltip_draw_rect = tooltip_rect
	draw_rect(tooltip_rect.grow(7.0), Color(skill_color.r, skill_color.g, skill_color.b, 0.10))
	draw_rect(tooltip_rect, Color(0.010, 0.012, 0.009, 0.97))
	draw_rect(tooltip_rect, Color(skill_color.r, skill_color.g, skill_color.b, 0.86), false, 1.5)
	draw_rect(tooltip_rect.grow(-5.0), Color(1.0, 1.0, 1.0, 0.07), false, 1.0)
	var y: float = tooltip_rect.position.y + 12.0
	y = _draw_text_line_block(font, title_lines, Vector2(tooltip_rect.position.x + 12.0, y), 20, Color.WHITE, 25.0)
	if not meta_lines.is_empty():
		y += 2.0
		y = _draw_text_line_block(font, meta_lines, Vector2(tooltip_rect.position.x + 12.0, y), 14, Color(skill_color.r, skill_color.g, skill_color.b, 0.94), 19.0)
	if not use_lines.is_empty():
		y += 4.0
		y = _draw_text_line_block(font, use_lines, Vector2(tooltip_rect.position.x + 12.0, y), 14, Color(0.83, 0.91, 1.0, 0.92), 19.0)
	if not desc_lines.is_empty():
		y += 7.0
		draw_line(Vector2(tooltip_rect.position.x + 12.0, y), Vector2(tooltip_rect.end.x - 12.0, y), Color(skill_color.r, skill_color.g, skill_color.b, 0.26), 1.0)
		y += 6.0
		_draw_text_line_block(font, desc_lines, Vector2(tooltip_rect.position.x + 12.0, y), 15, Color(0.84, 0.89, 0.95, 0.96), 22.0)


func _get_skill_preview_data(character: Dictionary, icon_index: int) -> Dictionary:
	return CharacterSelectSkillPreviewResolver.get_preview_data(
		character,
		icon_index,
		skill_config_instances
	)


func _get_character_skill_preview_ids(character: Dictionary) -> Array[String]:
	return CharacterSelectSkillPreviewResolver.get_character_skill_preview_ids(character)


func _infer_skill_id_from_icon_path(path: String, character: Dictionary) -> String:
	return CharacterSelectSkillPreviewResolver.infer_skill_id_from_icon_path(path, character)


func _get_skill_config_for_character(character: Dictionary) -> Object:
	return CharacterSelectSkillPreviewResolver.get_skill_config_for_character(
		character,
		skill_config_instances
	)


func _skill_data_color(skill_data: Dictionary, fallback: Color) -> Color:
	return CharacterSelectSkillPreviewResolver.skill_data_color(skill_data, fallback)


func _format_skill_meta(skill_data: Dictionary) -> String:
	return CharacterSelectSkillPreviewResolver.format_skill_meta(skill_data)


func _format_number(value: float) -> String:
	return CharacterSelectSkillPreviewResolver.format_number(value)


func _get_wrapped_text_lines(font: Font, source_text: String, max_width: float, font_size: int, max_lines: int) -> Array[String]:
	return CharacterSelectLayout.wrapped_text_lines(
		font,
		source_text,
		max_width,
		font_size,
		max_lines
	)


func _draw_text_line_block(font: Font, lines: Array[String], top_left: Vector2, font_size: int, color: Color, line_step: float) -> float:
	var y := top_left.y
	for line in lines:
		_draw_text_left(font, line, Vector2(top_left.x, y), font_size, color)
		y += line_step
	return y


func _draw_full_body_live2d_panel(rect: Rect2, character_index: int, character: Dictionary, accent: Color) -> void:
	_full_body_art_rect = Rect2()
	_full_body_info_rows_drawn = 0
	_ensure_cache_dictionaries()
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	# Section labels + lore rows + status strip draw BEFORE the texture
	# branches below (they early-return), and the art rect shrinks to reserve
	# every band — appending after the branches never renders for characters
	# WITH art.
	var font := ThemeDB.fallback_font
	# 피드백30-2: 전신 Live2D 구획 라벨과 밑줄을 없앴다 — 그림 카드가 그만큼 위로 올라온다.
	var label_band := 4.0
	var content_left: float = rect.position.x + SCROLL_CONTENT_INSET_LEFT
	var content_right: float = rect.end.x - SCROLL_CONTENT_INSET_RIGHT

	# Character-record section is measured first (two-column rows with a stacked
	# fallback for long localized affiliations) so the art card can size to
	# the true remaining space.
	var rows := _full_body_microstat_rows(character)
	var label_width := 72.0
	for row_value in rows:
		label_width = maxf(label_width, font.get_string_size(LanguageSettings.translate_text(str(row_value.get("label", ""))), HORIZONTAL_ALIGNMENT_LEFT, -1.0, FULL_BODY_INFO_LABEL_FONT_SIZE).x + 16.0)
	var value_left: float = content_left + label_width
	var value_column_width: float = content_right - value_left
	var row_specs: Array = []
	var rows_band := 0.0
	if not rows.is_empty():
		rows_band = 38.0
		for row_value in rows:
			var row: Dictionary = row_value
			var value_text := str(row.get("value", ""))
			var value_font_size := CharacterSelectLayout.fitted_font_size(font, value_text, value_column_width, FULL_BODY_INFO_VALUE_FONT_SIZE, 12)
			var single_line: bool = font.get_string_size(value_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, value_font_size).x <= value_column_width
			var row_height := 32.0 if single_line else 52.0
			if not single_line:
				value_font_size = CharacterSelectLayout.fitted_font_size(font, value_text, content_right - content_left, FULL_BODY_INFO_VALUE_FONT_SIZE, 12)
			row_specs.append({"row": row, "single": single_line, "height": row_height, "value_font_size": value_font_size})
			rows_band += row_height
	# 피드백30-4: 엽전 다섯 개(시트 위상)와 "상태" 옥구슬 토글 띠를 없앴다 — 정보 구획만 남는다.
	var strip_band := 6.0
	# GRT-021: yield the entire information section if its enlarged rows would
	# consume the minimum art budget. Never silently drop only the last row.
	if rect.size.y - label_band - 4.0 - strip_band - rows_band - 10.0 < FULL_BODY_ART_MIN_HEIGHT:
		row_specs.clear()
		rows_band = 0.0
	var art_card := Rect2(
		rect.position + Vector2(4.0, label_band + 4.0),
		Vector2(rect.size.x - 8.0, rect.size.y - label_band - 4.0 - strip_band - rows_band - 10.0)
	)
	if art_card.size.y < FULL_BODY_ART_MIN_HEIGHT:
		return
	_full_body_art_rect = art_card
	_full_body_info_rows_drawn = row_specs.size()

	if not row_specs.is_empty():
		var info_top: float = rect.end.y - rows_band
		_draw_section_label(Vector2(content_left, info_top), LanguageSettings.translate_text("정보"), accent, FULL_BODY_INFO_SECTION_FONT_SIZE)
		draw_line(Vector2(content_left, info_top + 24.0), Vector2(content_right, info_top + 24.0), Color(CHROME_HAIRLINE.r, CHROME_HAIRLINE.g, CHROME_HAIRLINE.b, 0.26), 1.0)
		var row_y: float = info_top + 32.0
		for spec_value in row_specs:
			var spec: Dictionary = spec_value
			var row: Dictionary = spec.get("row", {})
			_draw_text_left(font, LanguageSettings.translate_text(str(row.get("label", ""))), Vector2(content_left, row_y), FULL_BODY_INFO_LABEL_FONT_SIZE, Color(0.74, 0.63, 0.42, 0.88))
			var value_font_size := int(spec.get("value_font_size", FULL_BODY_INFO_VALUE_FONT_SIZE))
			if bool(spec.get("single", true)):
				_draw_text_left_fitted(font, str(row.get("value", "")), Vector2(value_left, row_y - 1.0), value_column_width, value_font_size, 12, Color(0.92, 0.88, 0.78, 0.98))
			else:
				_draw_text_left_fitted(font, str(row.get("value", "")), Vector2(content_left, row_y + 22.0), content_right - content_left, value_font_size, 12, Color(0.92, 0.88, 0.78, 0.98))
			row_y += float(spec.get("height", 20.0))

	var sheet_texture: Texture2D = full_body_live2d_textures.get(character_index, null)
	var page_records_value: Variant = full_body_live2d_page_records.get(character_index, [])
	var has_paged_sheet := page_records_value is Array and not (page_records_value as Array).is_empty()

	# Art sub-card: holo-stage layering via painted 3-piece stills (절차 도형
	# 제거 교훈) — neutral-luminance pieces tinted by the character accent,
	# breathing on the shared clock, switch-envelope on roster change.
	draw_style_box(_get_roster_card_box(Color(0.028, 0.030, 0.025, 0.94), Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.26), 1), art_card)
	var envelope: float = clampf((animation_time - _rail_stage_switch_at) / 0.45, 0.0, 1.0)
	envelope = envelope * envelope * (3.0 - 2.0 * envelope)
	# Ambient atmosphere wash (reference parity: the card interior reads as a
	# lit chamber, not near-black) — bottom-lit vertical gradient.
	var wash := art_card.grow(-3.0)
	draw_polygon(
		PackedVector2Array([wash.position, Vector2(wash.end.x, wash.position.y), wash.end, Vector2(wash.position.x, wash.end.y)]),
		PackedColorArray([
			Color(accent.r, accent.g, accent.b, 0.030 * envelope),
			Color(accent.r, accent.g, accent.b, 0.030 * envelope),
			Color(accent.r, accent.g, accent.b, 0.105 * envelope),
			Color(accent.r, accent.g, accent.b, 0.105 * envelope),
		])
	)
	_draw_ground_array(art_card, envelope)
	_draw_rail_dokkaebi_wisp_pass(art_card, envelope, false)
	# Sparse plum-blossom petals rise from the cloud and spiral around the
	# character. The depth split keeps half behind the art and only a restrained
	# half in front, so the petals never become face-covering particle clutter.
	_draw_rail_blossom_pass(art_card, envelope, false)
	_draw_jangseok_corners(art_card.grow(-7.0), accent, 0.50, 14.0)
	for deco in [
		Vector2(art_card.position.x + 18.0, art_card.position.y + 22.0),
		Vector2(art_card.end.x - 20.0, art_card.position.y + 46.0),
		Vector2(art_card.position.x + 24.0, art_card.end.y - 40.0),
	]:
		var deco_center: Vector2 = deco
		_draw_jade_knot_marker(deco_center, accent, 0.22)
	var inner_rect := art_card.grow(-8.0)
	# 피드백30-10: 주인공 교체 직후 그림이 떠오르며 드러난다(알파 = 드러남 진행도).
	var reveal := _switch_reveal_progress()
	var reveal_modulate := Color(1.0, 1.0, 1.0, reveal)
	if has_paged_sheet:
		_draw_full_body_live2d_pages(page_records_value as Array, inner_rect, character, reveal_modulate)
	elif sheet_texture != null:
		_draw_full_body_live2d_sheet(sheet_texture, inner_rect, character, reveal_modulate)
	else:
		var still_texture: Texture2D = full_body_live2d_still_textures.get(character_index, null)
		if still_texture != null:
			_draw_texture_contain(still_texture, inner_rect, reveal_modulate)
		else:
			_draw_text_center(font, LanguageSettings.translate_text("준비중"), inner_rect.get_center(), 13, Color(0.72, 0.78, 0.86, 0.86))
	# Front half of the blossom spiral, kept lighter than the rear pass.
	_draw_rail_dokkaebi_wisp_pass(art_card, envelope, true)
	_draw_rail_blossom_pass(art_card, envelope, true)


func _draw_rail_dokkaebi_wisp_pass(art_card: Rect2, envelope: float, front: bool) -> void:
	if envelope <= 0.01:
		return
	var center_x: float = art_card.get_center().x
	for wisp_index in range(FULL_BODY_RAIL_DOKKAEBI_WISP_COUNT):
		var wisp_seed := float(wisp_index)
		var wisp_front := false
		if wisp_front != front:
			continue
		var side: float = -1.0 if wisp_index % 2 == 0 else 1.0
		var orbit: float = animation_time * (0.25 + wisp_seed * 0.045) + wisp_seed * 2.37
		var base_y_ratio: float = 0.48 if wisp_index == 0 else 0.34
		var wisp_pos := Vector2(
			center_x + side * art_card.size.x * 0.40 + sin(orbit) * art_card.size.x * 0.035,
			art_card.position.y + art_card.size.y * base_y_ratio + sin(orbit * 0.73) * art_card.size.y * 0.055
		)
		var pulse: float = 0.88 + sin(animation_time * 1.35 + wisp_seed * 1.8) * 0.12
		var alpha: float = (0.72 if wisp_index == 0 else 0.62) * pulse * envelope
		if front:
			alpha *= 0.86
		var wisp_size: float = art_card.size.x * (0.064 if wisp_index == 0 else 0.057)
		_draw_rail_dokkaebi_wisp(wisp_pos, wisp_size, sin(orbit) * 0.20, alpha)


func _draw_rail_dokkaebi_wisp(center: Vector2, size: float, rotation: float, alpha: float) -> void:
	# Layered circles form a droplet-like blue flame without requiring a new
	# texture or an animated polygon. The small white core keeps it readable at
	# the narrow right-rail scale.
	draw_set_transform(center, rotation, Vector2(size * 0.86, size * 1.15))
	draw_circle(Vector2(0.0, 0.10), 0.70, Color(0.04, 0.64, 0.94, alpha * 0.18))
	var blue := Color(0.08, 0.78, 1.0, alpha)
	draw_circle(Vector2(0.0, 0.18), 0.43, blue)
	draw_circle(Vector2(-0.08, -0.10), 0.34, Color(0.08, 0.72, 1.0, alpha * 0.90))
	draw_circle(Vector2(0.11, -0.43), 0.27, Color(0.12, 0.66, 1.0, alpha * 0.76))
	draw_circle(Vector2(-0.10, -0.76), 0.21, Color(0.18, 0.60, 1.0, alpha * 0.62))
	draw_circle(Vector2(0.13, -1.04), 0.16, Color(0.16, 0.52, 1.0, alpha * 0.48))
	draw_circle(Vector2(-0.01, -1.30), 0.09, Color(0.22, 0.48, 1.0, alpha * 0.32))
	# Two side tongues break the silhouette away from a round bubble.
	draw_circle(Vector2(-0.34, -0.30), 0.16, Color(0.10, 0.70, 1.0, alpha * 0.66))
	draw_circle(Vector2(-0.46, -0.52), 0.10, Color(0.14, 0.58, 1.0, alpha * 0.42))
	draw_circle(Vector2(0.35, -0.43), 0.14, Color(0.10, 0.68, 1.0, alpha * 0.58))
	draw_circle(Vector2(0.45, -0.65), 0.08, Color(0.18, 0.54, 1.0, alpha * 0.36))
	draw_circle(Vector2(-0.04, 0.14), 0.13, Color(0.84, 1.0, 1.0, alpha * 0.92))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_rail_blossom_pass(art_card: Rect2, envelope: float, front: bool) -> void:
	if envelope <= 0.01:
		return
	var center_x: float = art_card.get_center().x
	var bottom_y: float = art_card.end.y - art_card.size.y * 0.06
	var top_y: float = art_card.position.y + art_card.size.y * 0.10
	var travel: float = bottom_y - top_y
	for petal_index in range(14):
		var petal_seed := float(petal_index)
		var speed: float = 0.070 + _rail_blossom_hash(petal_seed, 1.7) * 0.040
		var phase: float = fposmod(animation_time * speed + _rail_blossom_hash(petal_seed, 4.3), 1.0)
		# Keep the spiral outside the body core. It narrows near the cloud and
		# hair, then opens around the robe without crossing the face center.
		var profile: float = sin(phase * PI)
		var radius: float = art_card.size.x * (0.19 + 0.17 * profile)
		var wrap_theta: float = phase * TAU * (1.05 + _rail_blossom_hash(petal_seed, 2.9) * 0.55) + _rail_blossom_hash(petal_seed, 7.1) * TAU
		var depth: float = cos(wrap_theta)
		if (depth >= 0.0) != front:
			continue
		var flutter: float = sin(animation_time * (0.9 + _rail_blossom_hash(petal_seed, 8.2) * 0.7) + petal_seed * 1.73)
		var petal_pos := Vector2(
			center_x + sin(wrap_theta) * radius + flutter * 2.4,
			bottom_y - travel * phase + sin(wrap_theta * 1.7) * 3.0
		)
		var fade: float = sin(phase * PI)
		var alpha: float = fade * (0.38 + 0.22 * absf(depth)) * envelope
		if front:
			alpha *= 0.72
		var petal_size: float = 2.2 + _rail_blossom_hash(petal_seed, 5.5) * 2.1 + absf(depth) * 0.45
		var pink_mix: float = _rail_blossom_hash(petal_seed, 6.4)
		var petal_color := Color(1.0, 0.96, 0.94, alpha).lerp(Color(1.0, 0.66, 0.73, alpha), pink_mix * 0.72)
		var rotation: float = wrap_theta + flutter * 0.55 + phase * TAU * (0.45 + _rail_blossom_hash(petal_seed, 9.6) * 0.65)
		_draw_rail_plum_petal(petal_pos, petal_size, rotation, petal_color)


func _draw_rail_plum_petal(center: Vector2, size: float, rotation: float, color: Color) -> void:
	# Three opaque ovals form a small heart-shaped plum petal. Transforming a
	# fixed primitive avoids animated polygon triangulation failures.
	draw_set_transform(center, rotation, Vector2(size * 0.68, size))
	draw_circle(Vector2(-0.24, -0.16), 0.72, color)
	draw_circle(Vector2(0.24, -0.16), 0.72, color)
	var base_color := color.darkened(0.10)
	base_color.a = color.a
	draw_circle(Vector2(0.0, 0.38), 0.48, base_color)
	var vein_color := Color(1.0, 0.82, 0.78, color.a * 0.62)
	draw_line(Vector2(0.0, 0.54), Vector2(0.0, -0.42), vein_color, 0.14)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _rail_blossom_hash(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)


func _draw_section_label(top_left: Vector2, text: String, accent: Color, font_size: int = 12) -> void:
	var glyph_center := top_left + Vector2(5.0, 7.0)
	_draw_yeopjeon_phase_marker(glyph_center, true, accent, 1.08)
	_draw_text_left(ThemeDB.fallback_font, text, top_left + Vector2(17.0, 1.0), font_size, Color(0.80, 0.69, 0.46, 0.96))


func _draw_yeopjeon_phase_marker(center: Vector2, active: bool, accent: Color, scale: float = 1.0) -> void:
	var radius := (4.2 if active else 3.6) * scale
	var alpha := 0.92 if active else 0.38
	var metal := CHROME_GOLD.lerp(accent, 0.32 if active else 0.08)
	metal.a = alpha
	draw_circle(center, radius + 1.1, Color(0.012, 0.011, 0.008, 0.88))
	draw_arc(center, radius, 0.0, TAU, 18, metal, 1.3)
	draw_arc(center, radius * 0.64, 0.0, TAU, 16, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, alpha * 0.62), 1.0)
	var hole_half := maxf(0.9, radius * 0.25)
	draw_rect(Rect2(center - Vector2.ONE * hole_half, Vector2.ONE * hole_half * 2.0), Color(0.008, 0.009, 0.007, 0.96))
	if active:
		draw_circle(center + Vector2(radius * 0.72, -radius * 0.72), 1.25 * scale, Color(accent.r, accent.g, accent.b, 0.92))


func _full_body_microstat_rows(character: Dictionary) -> Array[Dictionary]:
	return CharacterSelectLayout.full_body_microstat_rows(character)


func _draw_full_body_live2d_sheet(texture: Texture2D, target: Rect2, character: Dictionary, texture_modulate: Color = Color.WHITE) -> void:
	var cols: int = max(1, int(character.get("full_body_live2d_cols", 1)))
	var rows: int = max(1, int(character.get("full_body_live2d_rows", 1)))
	var frame_count: int = clamp(int(character.get("full_body_live2d_count", cols * rows)), 1, cols * rows)
	var frame_index := _full_body_live2d_frame_index(character, frame_count)
	_draw_full_body_live2d_frame(texture, frame_index, cols, rows, target, character, texture_modulate)


func _draw_full_body_live2d_pages(pages: Array, target: Rect2, character: Dictionary, texture_modulate: Color = Color.WHITE) -> void:
	var frame_count: int = max(1, int(character.get("full_body_live2d_count", 1)))
	var remaining_frame := _full_body_live2d_frame_index(character, frame_count)
	for page_value in pages:
		if not (page_value is Dictionary):
			continue
		var page: Dictionary = page_value
		var cols: int = max(1, int(page.get("cols", 1)))
		var rows: int = max(1, int(page.get("rows", 1)))
		var page_count: int = clamp(int(page.get("count", cols * rows)), 1, cols * rows)
		if remaining_frame >= page_count:
			remaining_frame -= page_count
			continue
		var texture: Texture2D = page.get("texture", null)
		if texture != null:
			_draw_full_body_live2d_frame(texture, remaining_frame, cols, rows, target, character, texture_modulate)
		return


func _full_body_live2d_frame_index(character: Dictionary, frame_count: int) -> int:
	var interval := maxf(0.016, float(character.get("full_body_live2d_interval", 0.033)))
	return CharacterLive2DFrameTiming.get_frame_index(
		animation_time,
		frame_count,
		interval,
		character.get("full_body_live2d_timing_phases", [])
	)


func _draw_full_body_live2d_frame(
	texture: Texture2D,
	frame_index: int,
	cols: int,
	rows: int,
	target: Rect2,
	character: Dictionary,
	texture_modulate: Color = Color.WHITE
) -> void:
	var texture_size := texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return
	var col: int = frame_index % cols
	var row: int = int(floor(float(frame_index) / float(cols)))
	var cell_size := Vector2(texture_size.x / float(cols), texture_size.y / float(rows))
	var source_rect := Rect2(Vector2(float(col) * cell_size.x, float(row) * cell_size.y), cell_size)
	var trim_value: Variant = character.get("full_body_live2d_trim_rect", Rect2())
	if trim_value is Rect2:
		var trim_rect: Rect2 = trim_value
		if trim_rect.size.x > 1.0 and trim_rect.size.y > 1.0:
			source_rect = Rect2(source_rect.position + trim_rect.position, trim_rect.size)
	var fit_rect := _build_full_body_live2d_fit_rect(source_rect.size, target, character)
	last_full_body_live2d_outer_haze_pass_count = CharacterLive2DOuterHazeDraw.draw_texture_region(
		self,
		texture,
		fit_rect,
		source_rect,
		character,
		texture_modulate,
		_full_body_outer_haze_phase(character)
	)


func _full_body_outer_haze_phase(character: Dictionary) -> float:
	var period: float = maxf(0.25, float(character.get("live2d_outer_haze_orbit_period_seconds", 2.037)))
	return fmod(animation_time, period) / period * TAU


func _build_full_body_live2d_fit_rect(source_size: Vector2, target: Rect2, character: Dictionary) -> Rect2:
	var fit_rect := _fit_region_rect(source_size, target)
	var stage_scale: float = max(0.40, float(character.get("full_body_live2d_stage_scale", 1.0)))
	fit_rect = _scale_rect(fit_rect, stage_scale)
	var stage_x_scale: float = max(0.40, float(character.get("full_body_live2d_stage_x_scale", 1.0)))
	var stage_y_scale: float = max(0.40, float(character.get("full_body_live2d_stage_y_scale", 1.0)))
	if abs(stage_x_scale - 1.0) > 0.001 or abs(stage_y_scale - 1.0) > 0.001:
		fit_rect = _scale_rect_nonuniform(fit_rect, stage_x_scale, stage_y_scale)
	fit_rect.position += Vector2(
		target.size.x * float(character.get("full_body_live2d_stage_x_offset_ratio", 0.0)),
		target.size.y * float(character.get("full_body_live2d_stage_y_offset_ratio", 0.0))
	)
	return _align_full_body_live2d_to_floor(fit_rect, target, character)


func _align_full_body_live2d_to_floor(rect: Rect2, target: Rect2, character: Dictionary) -> Rect2:
	if not bool(character.get("full_body_live2d_align_bottom_to_rena_floor", true)):
		return rect
	var floor_ratio: float = clamp(
		float(character.get("full_body_live2d_floor_y_ratio", FULL_BODY_LIVE2D_RENA_FLOOR_Y_RATIO)),
		0.58,
		1.05
	)
	var floor_offset_ratio: float = float(character.get("full_body_live2d_floor_y_offset_ratio", 0.0))
	var floor_y: float = target.position.y + target.size.y * (floor_ratio + floor_offset_ratio)
	rect.position.y += floor_y - rect.end.y
	if bool(character.get("full_body_live2d_fit_within_floor_panel", true)):
		rect = _fit_full_body_live2d_within_floor_panel(rect, target, floor_y)
	return rect


func _fit_full_body_live2d_within_floor_panel(rect: Rect2, target: Rect2, floor_y: float) -> Rect2:
	var available_height: float = max(1.0, floor_y - target.position.y)
	if rect.position.y >= target.position.y or rect.size.y <= available_height:
		return rect
	var scale_factor: float = available_height / rect.size.y
	var center_x: float = rect.get_center().x
	var scaled_size := rect.size * scale_factor
	return Rect2(Vector2(center_x - scaled_size.x * 0.5, floor_y - scaled_size.y), scaled_size)


func _draw_texture_contain(texture: Texture2D, target: Rect2, texture_modulate: Color = Color.WHITE) -> void:
	var texture_size := texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return
	var fit_rect := _fit_region_rect(texture_size, target)
	draw_texture_rect(texture, fit_rect, false, texture_modulate)


func _fit_region_rect(content_size: Vector2, target: Rect2) -> Rect2:
	if content_size.x <= 1.0 or content_size.y <= 1.0 or target.size.x <= 1.0 or target.size.y <= 1.0:
		return target
	var scale_factor: float = min(target.size.x / content_size.x, target.size.y / content_size.y)
	var fitted_size := content_size * scale_factor
	return Rect2(target.position + (target.size - fitted_size) * 0.5, fitted_size)


func _scale_rect(rect: Rect2, scale_factor: float) -> Rect2:
	var center := rect.get_center()
	var scaled_size := rect.size * scale_factor
	return Rect2(center - scaled_size * 0.5, scaled_size)


func _scale_rect_nonuniform(rect: Rect2, x_scale: float, y_scale: float) -> Rect2:
	var center_x: float = rect.get_center().x
	var bottom_y: float = rect.end.y
	var scaled_size := Vector2(rect.size.x * x_scale, rect.size.y * y_scale)
	return Rect2(Vector2(center_x - scaled_size.x * 0.5, bottom_y - scaled_size.y), scaled_size)


func _draw_button(rect: Rect2, label: String, border: Color, fill: Color, prominent: bool) -> void:
	var font := ThemeDB.fallback_font
	var select_texture := _chrome_texture("select_button") if prominent else null
	# 피드백30-3: 선택 패는 마우스가 올라오면 살짝 커지고 밝아진다. 평면 사각 후광은 그림틀의 투명 여백에서 상자로
	# 드러나므로(GRT-057) 패 그림 자체를 한 번 더 옅게 키워 그려 제 실루엣 안에서만 빛나게 한다.
	var hovered := prominent and rect.has_point(get_local_mouse_position())
	var hover_rect := _scale_rect(rect, 1.03) if hovered else rect
	if select_texture != null:
		if hovered:
			_draw_nine_patch_texture(select_texture, _scale_rect(rect, 1.07), SELECT_BUTTON_SLICE, Color(1.0, 0.96, 0.82, 0.30))
		# Painted plaque -> no flat halo rect (it would show through the art's
		# transparent margins as a box); the art carries its own glow.
		_draw_nine_patch_texture(select_texture, hover_rect, SELECT_BUTTON_SLICE, Color(1.09, 1.08, 1.04, 1.0) if hovered else Color.WHITE)
	elif prominent:
		PremiumPanelFrame.draw_panel(self, hover_rect, PremiumPanelFrame.KIND_MAIN, fill, Color(border.r, border.g, border.b, 0.92))
	else:
		PremiumPanelFrame.draw_panel(self, rect, PremiumPanelFrame.KIND_SLOT, fill, Color(border.r, border.g, border.b, 0.72), 1.0)
	var label_size := (30 if hovered else 28) if prominent else 18
	var label_color := Color(1.0, 0.97, 0.88, 1.0) if hovered else Color.WHITE
	_draw_text_center_fitted(font, label, hover_rect.get_center(), maxf(1.0, hover_rect.size.x - 28.0), label_size, 11, label_color)


# 피드백30-6: 환격전 규격 secondary 버튼(뒤로 / LANGUAGE). 마우스 오버·누름 상태를 드로어의 hover/pressed 판으로 넘긴다.
func _draw_unified_secondary_button(rect: Rect2, label: String) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var hovered := rect.has_point(get_local_mouse_position())
	var pressed := hovered and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var receipt: Dictionary = _unified_button_drawer.draw_chrome(self, rect, true, false, hovered, pressed, false)
	var label_value: Variant = receipt.get("label_rect", null)
	var label_rect: Rect2 = label_value if label_value is Rect2 and (label_value as Rect2).has_area() else rect
	var label_color := Color(1.0, 0.95, 0.80, 0.98) if hovered else Color(0.92, 0.88, 0.76, 0.94)
	_draw_text_center_fitted(ThemeDB.fallback_font, label, label_rect.get_center(), maxf(1.0, label_rect.size.x - 8.0), 18, 11, label_color)


func _draw_league_button(rect: Rect2, label: String, mode: String, border_color: Color) -> void:
	var selected := selected_league_mode == mode
	var swash_texture := _chrome_texture("league_%s" % mode)
	if swash_texture != null:
		# Selected state = full-opacity swash + brush mark + brighter label. A
		# flat halo rect would read as a box around the brush stroke.
		var swash_modulate := Color(1.0, 1.0, 1.0, 1.0 if selected else 0.62)
		draw_texture_rect(swash_texture, rect.grow(4.0), false, swash_modulate)
		if selected:
			_draw_league_brush_mark(rect, mode)
		var label_offset := minf(15.0, rect.size.x * 0.09)
		_draw_text_center_fitted(ThemeDB.fallback_font, label, rect.get_center() + Vector2(label_offset, 0.0), rect.size.x - label_offset * 2.0 - 8.0, 19, 16 if rect.size.x >= 100.0 else 10, Color(1.0, 1.0, 1.0, 0.98 if selected else 0.72))
		return
	# Asset-missing fallback retains the Phase 1 muted dancheong geometry.
	var skew := 11.0
	var plate := PackedVector2Array([
		Vector2(rect.position.x + skew, rect.position.y),
		Vector2(rect.end.x, rect.position.y),
		Vector2(rect.end.x - skew, rect.end.y),
		Vector2(rect.position.x, rect.end.y),
	])
	var outline := plate.duplicate()
	outline.append(plate[0])
	draw_colored_polygon(plate, Color(0.020, 0.021, 0.018, 0.94))
	draw_colored_polygon(plate, Color(border_color.r, border_color.g, border_color.b, 0.34 if selected else 0.09))
	if selected:
		draw_polyline(outline, Color(border_color.r, border_color.g, border_color.b, 0.16), 4.0)
		draw_polyline(outline, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.28), 2.2)
	draw_polyline(outline, Color(border_color.r, border_color.g, border_color.b, 0.88 if selected else 0.42), 1.4)
	var inner := PackedVector2Array([
		plate[0] + Vector2(1.5, 3.0),
		plate[1] + Vector2(-3.0, 3.0),
		plate[2] + Vector2(-1.5, -3.0),
		plate[3] + Vector2(3.0, -3.0),
	])
	inner.append(inner[0])
	draw_polyline(inner, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.18 if selected else 0.07), 1.0)
	var arrow_x: float = rect.end.x - 17.0
	draw_colored_polygon(PackedVector2Array([
		Vector2(arrow_x, rect.get_center().y - 4.0),
		Vector2(arrow_x + 5.0, rect.get_center().y),
		Vector2(arrow_x, rect.get_center().y + 4.0),
	]), Color(border_color.r, border_color.g, border_color.b, 0.95 if selected else 0.42))
	_draw_text_center_fitted(ThemeDB.fallback_font, label, rect.get_center() + Vector2(-3.0, 0.0), rect.size.x - 24.0, 19, 16, Color(1.0, 1.0, 1.0, 0.98 if selected else 0.70))


func _restart_league_brush_mark(mode: String) -> void:
	_league_brush_mark_mode = mode
	_league_brush_mark_elapsed = 0.0
	queue_redraw()


func _settle_league_brush_mark(mode: String) -> void:
	_league_brush_mark_mode = mode
	_league_brush_mark_elapsed = LEAGUE_BRUSH_MARK_DURATION


func _advance_league_brush_mark(delta: float) -> void:
	if _league_brush_mark_elapsed >= LEAGUE_BRUSH_MARK_DURATION:
		return
	_league_brush_mark_elapsed = minf(
		LEAGUE_BRUSH_MARK_DURATION,
		_league_brush_mark_elapsed + maxf(0.0, delta)
	)


func _league_brush_mark_progress(mode: String) -> float:
	if mode != _league_brush_mark_mode:
		return 0.0
	return clampf(_league_brush_mark_elapsed / LEAGUE_BRUSH_MARK_DURATION, 0.0, 1.0)


func _league_brush_stroke_progresses(mode: String) -> Vector2:
	var mark_progress := _league_brush_mark_progress(mode)
	var left_progress := clampf(mark_progress / LEAGUE_BRUSH_MARK_LEFT_STROKE_SHARE, 0.0, 1.0)
	var right_progress := clampf(
		(mark_progress - LEAGUE_BRUSH_MARK_LEFT_STROKE_SHARE) /
		(1.0 - LEAGUE_BRUSH_MARK_LEFT_STROKE_SHARE),
		0.0,
		1.0
	)
	return Vector2(left_progress, right_progress)


func _draw_league_brush_mark(rect: Rect2, mode: String) -> void:
	var stroke_progresses := _league_brush_stroke_progresses(mode)
	if stroke_progresses.x <= 0.0 and stroke_progresses.y <= 0.0:
		return
	var swash_rect := rect.grow(4.0)
	var seal_center := swash_rect.position + swash_rect.size * LEAGUE_BRUSH_MARK_SEAL_UV
	var mark_radius := swash_rect.size.y * LEAGUE_BRUSH_MARK_RADIUS_RATIO
	var left_progress := 1.0 - pow(1.0 - stroke_progresses.x, 2.2)
	var right_progress := 1.0 - pow(1.0 - stroke_progresses.y, 2.2)
	_draw_progressive_league_brush_stroke(
		LEAGUE_BRUSH_MARK_LEFT_PATH,
		seal_center,
		mark_radius,
		left_progress,
		0.7
	)
	_draw_progressive_league_brush_stroke(
		LEAGUE_BRUSH_MARK_RIGHT_PATH,
		seal_center,
		mark_radius,
		right_progress,
		2.1
	)


func _draw_progressive_league_brush_stroke(
	normalized_path: Array,
	seal_center: Vector2,
	mark_radius: float,
	progress: float,
	stroke_phase: float
) -> void:
	if normalized_path.size() < 2 or progress <= 0.0:
		return
	var total_length := 0.0
	for segment_index in range(normalized_path.size() - 1):
		var segment_start: Vector2 = normalized_path[segment_index]
		var segment_end: Vector2 = normalized_path[segment_index + 1]
		total_length += segment_start.distance_to(segment_end)
	if total_length <= 0.0001:
		return

	var visible_length := total_length * clampf(progress, 0.0, 1.0)
	var traversed_length := 0.0
	var base_dot_radius := maxf(1.0, mark_radius * 0.115)
	var sample_positions := PackedVector2Array()
	var sample_radii := PackedFloat32Array()
	var fleck_offsets := PackedVector2Array()
	var fleck_radii := PackedFloat32Array()
	for segment_index in range(normalized_path.size() - 1):
		var segment_start: Vector2 = normalized_path[segment_index]
		var segment_end: Vector2 = normalized_path[segment_index + 1]
		var segment_vector := segment_end - segment_start
		var segment_length := segment_vector.length()
		var remaining_length := visible_length - traversed_length
		if remaining_length <= 0.0:
			break
		var visible_ratio := clampf(remaining_length / segment_length, 0.0, 1.0)
		var visible_pixel_length := segment_length * visible_ratio * mark_radius
		var sample_step := maxf(0.85, mark_radius * 0.055)
		var sample_count := maxi(1, ceili(visible_pixel_length / sample_step))
		var segment_normal := Vector2(-segment_vector.y, segment_vector.x).normalized()
		for sample_index in range(sample_count + 1):
			var segment_t := visible_ratio * float(sample_index) / float(sample_count)
			var path_t := (traversed_length + segment_length * segment_t) / total_length
			var normalized_position := segment_start.lerp(segment_end, segment_t)
			var brush_wobble := (
				sin(path_t * 31.0 + stroke_phase) * 0.10 +
				sin(path_t * 67.0 + stroke_phase * 2.3) * 0.04
			)
			var sample_position := seal_center + normalized_position * mark_radius
			sample_position += segment_normal * brush_wobble * mark_radius

			var start_taper := lerpf(0.50, 1.0, smoothstep(0.0, 0.10, path_t))
			var end_taper := 1.0
			if progress >= 0.999:
				end_taper = lerpf(1.0, 0.34, smoothstep(0.82, 1.0, path_t))
			var reveal_taper := clampf((progress - path_t) / 0.065, 0.42, 1.0)
			var pressure_wobble := 0.90 + sin(path_t * 19.0 + stroke_phase) * 0.10
			var dot_radius := base_dot_radius * start_taper * end_taper * reveal_taper * pressure_wobble
			sample_positions.append(sample_position)
			sample_radii.append(dot_radius)
			if sample_index % 3 == 1 and dot_radius > 0.8:
				fleck_offsets.append(segment_normal * dot_radius * sin(path_t * 43.0 + stroke_phase) * 0.34)
				fleck_radii.append(maxf(0.24, dot_radius * 0.16))
			else:
				fleck_offsets.append(Vector2.ZERO)
				fleck_radii.append(0.0)
		traversed_length += segment_length

	var shadow_margin := maxf(0.65, mark_radius * 0.045)
	for brush_index in range(sample_positions.size()):
		draw_circle(sample_positions[brush_index], sample_radii[brush_index] + shadow_margin, LEAGUE_BRUSH_MARK_SHADOW)
	for brush_index in range(sample_positions.size()):
		draw_circle(sample_positions[brush_index], sample_radii[brush_index], LEAGUE_BRUSH_MARK_COLOR)
		if fleck_radii[brush_index] > 0.0:
			draw_circle(
				sample_positions[brush_index] + fleck_offsets[brush_index],
				fleck_radii[brush_index],
				LEAGUE_BRUSH_MARK_FLECK
			)


func _draw_language_button(rect: Rect2) -> void:
	_draw_unified_secondary_button(rect, "LANGUAGE  %s" % _language_code_label(LanguageSettings.get_language()))


func _language_code_label(language: String) -> String:
	match LanguageSettings.normalize_language(language):
		LanguageSettings.LANGUAGE_KOREAN:
			return "KO"
		LanguageSettings.LANGUAGE_ENGLISH:
			return "EN"
		LanguageSettings.LANGUAGE_CHINESE:
			return "ZH"
		LanguageSettings.LANGUAGE_JAPANESE:
			return "JA"
		LanguageSettings.LANGUAGE_SPANISH:
			return "ES"
		LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL:
			return "PT-BR"
		LanguageSettings.LANGUAGE_RUSSIAN:
			return "RU"
	return language.strip_edges().to_upper()


func _draw_wrapped_text(font: Font, source_text: String, top_left: Vector2, max_width: float, font_size: int, color: Color, line_step: float, max_lines: int) -> void:
	var words := source_text.replace("\n", " ").split(" ", false)
	var lines: Array[String] = []
	var current_line := ""
	for word in words:
		var candidate := word if current_line == "" else "%s %s" % [current_line, word]
		if font.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x <= max_width or current_line == "":
			current_line = candidate
		else:
			lines.append(current_line)
			current_line = word
		if lines.size() >= max_lines:
			break
	if current_line != "" and lines.size() < max_lines:
		lines.append(current_line)
	for line_index in range(lines.size()):
		_draw_text_left(font, lines[line_index], top_left + Vector2(0.0, float(line_index) * line_step), font_size, color)


func _layout_cards(view_size: Vector2) -> Dictionary:
	return CharacterSelectLayout.layout_cards(
		view_size,
		visible_indices,
		hover_scales,
		hover_lifts
	)


func _card_column_rect(view_size: Vector2) -> Rect2:
	return CharacterSelectLayout.card_column_rect(view_size)


func _language_button_rect(view_size: Vector2) -> Rect2:
	return CharacterSelectLayout.language_button_rect(view_size)


func _mobile_action_bar_bottom_y(view_size: Vector2) -> float:
	return CharacterSelectLayout.mobile_action_bar_bottom_y(view_size)


func _mobile_action_band_top(view_size: Vector2) -> float:
	return CharacterSelectLayout.mobile_action_band_top(view_size)


func _preview_rect(view_size: Vector2) -> Rect2:
	return CharacterSelectLayout.preview_rect(view_size)


func _full_body_rail_rect(view_size: Vector2) -> Rect2:
	return CharacterSelectLayout.full_body_rail_rect(view_size)


func _info_panel_rect(view_size: Vector2, preview_rect_value: Rect2) -> Rect2:
	return CharacterSelectLayout.info_panel_rect(view_size, preview_rect_value)


func _layout_right_margin(view_size: Vector2) -> float:
	return CharacterSelectLayout.layout_right_margin(view_size)


func _info_panel_width(view_size: Vector2) -> float:
	return CharacterSelectLayout.info_panel_width(view_size)


func _signature_skill_icon_rects(rect: Rect2, requested_count: int) -> Array[Rect2]:
	return CharacterSelectLayout.signature_skill_icon_rects(rect, requested_count)


func _detail_rect(view_size: Vector2, preview_rect_value: Rect2) -> Rect2:
	return _info_panel_rect(view_size, preview_rect_value)


func _character_card_face_source_rect(texture: Texture2D, target: Rect2, character: Dictionary) -> Rect2:
	var texture_size := texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return Rect2(Vector2.ZERO, texture_size)
	var target_aspect: float = target.size.x / max(1.0, target.size.y)
	var focus_value: Variant = character.get("card_face_focus", Vector2(0.5, 0.28))
	var focus: Vector2 = focus_value if focus_value is Vector2 else Vector2(0.5, 0.28)
	var height_ratio: float = clamp(float(character.get("card_face_source_height_ratio", 0.38)), 0.24, 0.46)
	var source_h: float = texture_size.y * height_ratio
	var source_w: float = source_h * target_aspect
	if source_w > texture_size.x:
		source_w = texture_size.x
		source_h = source_w / max(0.01, target_aspect)
	var center := Vector2(texture_size.x * clamp(focus.x, 0.0, 1.0), texture_size.y * clamp(focus.y, 0.0, 1.0))
	var max_y: float = max(0.0, texture_size.y * 0.66 - source_h)
	var pos := Vector2(
		clamp(center.x - source_w * 0.5, 0.0, max(0.0, texture_size.x - source_w)),
		clamp(center.y - source_h * 0.5, 0.0, max_y)
	)
	return Rect2(pos, Vector2(source_w, source_h))


func _chrome_texture(key: String) -> Texture2D:
	_ensure_cache_dictionaries()
	var texture_value: Variant = hwangyeokjeon_chrome_textures.get(key, null)
	return texture_value as Texture2D if texture_value is Texture2D else null


func _draw_nine_patch_texture(
	texture: Texture2D,
	target: Rect2,
	source_margins: Vector4,
	texture_modulate: Color = Color.WHITE
) -> void:
	if texture == null or target.size.x <= 1.0 or target.size.y <= 1.0:
		return
	var texture_size := texture.get_size()
	if texture_size.x <= 1.0 or texture_size.y <= 1.0:
		return
	var source_left := clampf(source_margins.x, 0.0, texture_size.x * 0.49)
	var source_top := clampf(source_margins.y, 0.0, texture_size.y * 0.49)
	var source_right := clampf(source_margins.z, 0.0, texture_size.x * 0.49)
	var source_bottom := clampf(source_margins.w, 0.0, texture_size.y * 0.49)
	var horizontal_scale := minf(1.0, target.size.x / maxf(1.0, source_left + source_right))
	var vertical_scale := minf(1.0, target.size.y / maxf(1.0, source_top + source_bottom))
	var target_left := source_left * horizontal_scale
	var target_right := source_right * horizontal_scale
	var target_top := source_top * vertical_scale
	var target_bottom := source_bottom * vertical_scale
	var source_x := PackedFloat32Array([0.0, source_left, texture_size.x - source_right])
	var source_y := PackedFloat32Array([0.0, source_top, texture_size.y - source_bottom])
	var source_widths := PackedFloat32Array([source_left, texture_size.x - source_left - source_right, source_right])
	var source_heights := PackedFloat32Array([source_top, texture_size.y - source_top - source_bottom, source_bottom])
	var target_x := PackedFloat32Array([target.position.x, target.position.x + target_left, target.end.x - target_right])
	var target_y := PackedFloat32Array([target.position.y, target.position.y + target_top, target.end.y - target_bottom])
	var target_widths := PackedFloat32Array([target_left, target.size.x - target_left - target_right, target_right])
	var target_heights := PackedFloat32Array([target_top, target.size.y - target_top - target_bottom, target_bottom])
	for row in range(3):
		for column in range(3):
			if source_widths[column] <= 0.0 or source_heights[row] <= 0.0:
				continue
			if target_widths[column] <= 0.0 or target_heights[row] <= 0.0:
				continue
			draw_texture_rect_region(
				texture,
				Rect2(Vector2(target_x[column], target_y[row]), Vector2(target_widths[column], target_heights[row])),
				Rect2(Vector2(source_x[column], source_y[row]), Vector2(source_widths[column], source_heights[row])),
				texture_modulate,
				false,
				true
			)


func _draw_scroll_overhang(rail: Rect2) -> void:
	if not rail.has_area():
		return
	var crown_width := minf(rail.size.x * 0.80, 360.0)
	var crown_height := crown_width * 0.66
	_draw_chrome_texture_rect(
		"overhang_crown",
		Rect2(Vector2(rail.get_center().x - crown_width * 0.5, rail.position.y - crown_height * 0.34), Vector2(crown_width, crown_height))
	)
	var talisman_height := clampf(rail.size.y * 0.27, 158.0, 224.0)
	var talisman_width := talisman_height * 0.22
	_draw_chrome_texture_rect(
		"overhang_talisman_left",
		Rect2(Vector2(rail.position.x - talisman_width * 0.54, rail.position.y + 82.0), Vector2(talisman_width, talisman_height)),
		0.76
	)
	_draw_chrome_texture_rect(
		"overhang_talisman_right",
		Rect2(Vector2(rail.end.x - talisman_width * 0.46, rail.position.y + 138.0), Vector2(talisman_width, talisman_height)),
		0.76
	)
	var short_tassel_height := clampf(rail.size.y * 0.12, 72.0, 96.0)
	_draw_chrome_texture_rect(
		"overhang_tassel_short",
		Rect2(Vector2(rail.position.x - 13.0, rail.position.y + 42.0), Vector2(short_tassel_height * 0.37, short_tassel_height)),
		0.90
	)
	var long_tassel_height := clampf(rail.size.y * 0.17, 104.0, 138.0)
	_draw_chrome_texture_rect(
		"overhang_tassel_long",
		Rect2(Vector2(rail.position.x - 7.0, rail.end.y - long_tassel_height - 76.0), Vector2(long_tassel_height * 0.24, long_tassel_height)),
		0.92
	)
	var lantern_height := clampf(rail.size.y * 0.18, 112.0, 148.0)
	_draw_chrome_texture_rect(
		"overhang_soul_lantern",
		Rect2(Vector2(rail.end.x - 11.0, rail.end.y - lantern_height - 52.0), Vector2(lantern_height * 0.34, lantern_height)),
		0.82
	)


func _draw_chrome_texture_rect(key: String, rect: Rect2, alpha: float = 1.0) -> void:
	var texture := _chrome_texture(key)
	if texture == null or rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	draw_texture_rect(texture, rect, false, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))


func _draw_ground_array(art_card: Rect2, envelope: float) -> void:
	var texture := _chrome_texture("ground_array")
	if texture == null or envelope <= 0.01:
		return
	var pulse: float = 0.90 + sin(animation_time * 1.18) * 0.10
	var array_width := minf(art_card.size.x * 0.92, 232.0)
	var array_height := array_width * 0.36
	var target := Rect2(
		Vector2(art_card.get_center().x - array_width * 0.5, art_card.end.y - array_height * 1.42),
		Vector2(array_width, array_height)
	)
	_draw_ground_array_aura(target, envelope, pulse)
	draw_texture_rect(texture, target, false, Color(0.68, 0.95, 1.0, (0.72 + pulse * 0.08) * envelope))


func _draw_ground_array_aura(target: Rect2, envelope: float, pulse: float) -> void:
	var center := target.get_center()
	var radius: float = target.size.x * 0.5
	var ellipse_scale := Vector2(1.0, target.size.y / target.size.x)
	draw_set_transform(center, 0.0, ellipse_scale)
	draw_circle(Vector2.ZERO, radius * 1.04, Color(0.02, 0.48, 0.72, 0.055 * pulse * envelope))
	draw_arc(Vector2.ZERO, radius * 0.98, 0.0, TAU, 64, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.34 * pulse * envelope), 1.4)
	draw_arc(Vector2.ZERO, radius * 0.72, 0.0, TAU, 56, Color(0.10, 0.68, 0.96, 0.22 * envelope), 1.0)
	var sweep: float = animation_time * 0.18
	for segment_index in range(4):
		var start_angle: float = sweep + float(segment_index) * TAU * 0.25
		draw_arc(Vector2.ZERO, radius * 0.86, start_angle, start_angle + 0.42, 12, Color(0.48, 0.94, 1.0, 0.58 * pulse * envelope), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_roster_seal(rect: Rect2, character_index: int, accent: Color, selected: bool, unlocked: bool) -> void:
	var radius := clampf(rect.size.y * 0.15, 12.0, 21.0)
	var center := Vector2(rect.position.x + 4.0, rect.get_center().y)
	var alpha := 1.0 if unlocked else 0.48
	draw_circle(center, radius + 3.0, Color(0.006, 0.007, 0.006, 0.94 * alpha))
	draw_arc(center, radius + 2.0, 0.0, TAU, 32, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.86 * alpha), 2.0)
	draw_arc(center, radius - 2.0, 0.0, TAU, 32, Color(CHROME_PANEL_BORDER.r, CHROME_PANEL_BORDER.g, CHROME_PANEL_BORDER.b, 0.72 * alpha), 1.0)
	var glyph_color := accent if selected else CHROME_GOLD
	glyph_color.a = (0.92 if selected else 0.68) * alpha
	# 피드백30-11: 인장 문양 = 주인공의 계열(격령사 뇌령·산군포수 조준·독영객 검영·발토르 망치·옵티머스 기관·파계승 연꽃).
	var emblem_kind := CharacterSelectLayout.roster_emblem_kind(characters[character_index] if character_index >= 0 and character_index < characters.size() else {})
	if _draw_roster_emblem_glyph(emblem_kind, center, radius, glyph_color, alpha):
		return
	var point_count := 3 + posmod(character_index, 5)
	var glyph_points := PackedVector2Array()
	for point_index in range(point_count):
		var angle := -PI * 0.5 + float(point_index) * TAU / float(point_count) + float(character_index) * 0.13
		glyph_points.append(center + Vector2(cos(angle), sin(angle)) * radius * 0.50)
	glyph_points.append(glyph_points[0])
	draw_polyline(glyph_points, glyph_color, 1.4)
	draw_circle(center, 2.0, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.88 * alpha))


# 계열 문양(인장 안, 반지름 radius). 반환 false = 표에 없는 종류(호출자가 옛 다각형으로 그린다).
func _draw_roster_emblem_glyph(kind: String, center: Vector2, radius: float, color: Color, alpha: float) -> bool:
	var r := radius * 0.62
	var line := Color(color.r, color.g, color.b, color.a)
	var fill := Color(color.r, color.g, color.b, color.a * 0.55)
	var gold := Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.88 * alpha)
	match kind:
		"thunder":
			# 뇌령: 번개 한 줄기(채운 지그재그) + 위쪽 불꽃 점.
			var bolt := PackedVector2Array([
				center + Vector2(0.10, -1.00) * r,
				center + Vector2(-0.42, 0.06) * r,
				center + Vector2(0.02, 0.02) * r,
				center + Vector2(-0.16, 1.00) * r,
				center + Vector2(0.46, -0.14) * r,
				center + Vector2(0.04, -0.10) * r,
			])
			draw_colored_polygon(bolt, fill)
			var bolt_outline := bolt.duplicate()
			bolt_outline.append(bolt[0])
			draw_polyline(bolt_outline, line, 1.2)
			draw_circle(center + Vector2(0.62, -0.72) * r, 1.4, gold)
			return true
		"crosshair":
			# 조준: 원 + 십자 눈금 + 중심 점(화승총).
			draw_arc(center, r * 0.78, 0.0, TAU, 24, line, 1.3)
			for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				draw_line(center + direction * r * 0.52, center + direction * r * 1.05, line, 1.3)
			draw_circle(center, 1.6, gold)
			return true
		"blade":
			# 검영: 초승달 검날(두 호) + 짧은 자루.
			var blade := PackedVector2Array()
			for step in range(9):
				var angle: float = -2.35 + 2.6 * float(step) / 8.0
				blade.append(center + Vector2(cos(angle), sin(angle)) * r * 1.0)
			for step in range(9):
				var angle: float = 0.25 - 2.6 * float(step) / 8.0
				blade.append(center + Vector2(cos(angle), sin(angle)) * r * 0.58 + Vector2(0.22, 0.22) * r)
			draw_colored_polygon(blade, fill)
			var blade_outline := blade.duplicate()
			blade_outline.append(blade[0])
			draw_polyline(blade_outline, line, 1.1)
			draw_line(center + Vector2(0.30, 0.42) * r, center + Vector2(0.78, 0.90) * r, gold, 2.0)
			return true
		"hammer":
			# 망치: 머리(사각) + 자루.
			var head := Rect2(center + Vector2(-0.82, -0.86) * r, Vector2(1.10, 0.62) * r)
			draw_rect(head, fill)
			draw_rect(head, line, false, 1.2)
			draw_line(center + Vector2(0.0, -0.24) * r, center + Vector2(0.28, 0.98) * r, line, 2.2)
			draw_circle(center + Vector2(0.28, 0.98) * r, 1.3, gold)
			return true
		"gear":
			# 기관: 여덟 톱니 바퀴 + 축.
			var teeth := PackedVector2Array()
			for tooth in range(16):
				var angle: float = float(tooth) * TAU / 16.0
				var reach: float = (1.0 if tooth % 2 == 0 else 0.74) * r
				teeth.append(center + Vector2(cos(angle), sin(angle)) * reach)
			draw_colored_polygon(teeth, fill)
			var teeth_outline := teeth.duplicate()
			teeth_outline.append(teeth[0])
			draw_polyline(teeth_outline, line, 1.0)
			draw_circle(center, r * 0.28, Color(0.006, 0.007, 0.006, 0.94))
			draw_arc(center, r * 0.28, 0.0, TAU, 16, gold, 1.0)
			return true
		"lotus":
			# 연꽃: 세 꽃잎(마름모) + 꽃술.
			for petal_index in range(3):
				var lean: float = float(petal_index - 1) * 0.55
				var tip := center + Vector2(sin(lean), -cos(lean)) * r * 1.02
				var base := center + Vector2(0.0, 0.62) * r
				var side := Vector2(cos(lean), sin(lean)) * r * 0.34
				var petal := PackedVector2Array([base, base.lerp(tip, 0.5) + side, tip, base.lerp(tip, 0.5) - side])
				draw_colored_polygon(petal, fill)
				var petal_outline := petal.duplicate()
				petal_outline.append(petal[0])
				draw_polyline(petal_outline, line, 1.0)
			draw_circle(center + Vector2(0.0, 0.30) * r, 1.5, gold)
			return true
		"mask":
			# 탈: 타원 탈 얼굴 + 두 눈매 + 한쪽만 올라간 반쪽 웃음(금가락) + 이마 점.
			var face := PackedVector2Array()
			for step in range(14):
				var angle: float = float(step) * TAU / 14.0
				face.append(center + Vector2(cos(angle) * 0.80, sin(angle) * 1.00) * r)
			draw_colored_polygon(face, fill)
			var face_outline := face.duplicate()
			face_outline.append(face[0])
			draw_polyline(face_outline, line, 1.1)
			draw_line(center + Vector2(-0.50, -0.22) * r, center + Vector2(-0.16, -0.30) * r, line, 1.3)
			draw_line(center + Vector2(0.16, -0.30) * r, center + Vector2(0.50, -0.22) * r, line, 1.3)
			draw_polyline(PackedVector2Array([
				center + Vector2(-0.40, 0.34) * r,
				center + Vector2(-0.04, 0.44) * r,
				center + Vector2(0.44, 0.12) * r,
			]), line, 1.3)
			draw_circle(center + Vector2(0.0, -0.66) * r, 1.3, gold)
			return true
	return false


func _draw_emblem(center: Vector2, accent: Color, glow: Color) -> void:
	var pulse := 1.0 + sin(animation_time * 3.0) * 0.08
	draw_circle(center, 29.0 * pulse, Color(glow.r, glow.g, glow.b, 0.18))
	draw_circle(center, 22.0 * pulse, Color(0.03, 0.04, 0.07, 0.94))
	var pts := PackedVector2Array([
		center + Vector2(0.0, -15.0 * pulse),
		center + Vector2(13.0 * pulse, 0.0),
		center + Vector2(0.0, 15.0 * pulse),
		center + Vector2(-13.0 * pulse, 0.0),
	])
	draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.92))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color.WHITE, 1.4)


func _chrome_accent() -> Color:
	return CHROME_ACCENT


func _chrome_glow() -> Color:
	return CHROME_GLOW


func _draw_jangseok_corners(rect: Rect2, highlight: Color, strength: float = 1.0, length: float = 18.0) -> void:
	if rect.size.x <= 2.0 or rect.size.y <= 2.0:
		return
	var alpha := clampf(strength, 0.0, 1.0)
	var metal := CHROME_GOLD.lerp(highlight, 0.16)
	metal.a = 0.62 * alpha
	var inset := 2.0
	for corner_value in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
		var corner: Vector2 = corner_value
		var sx: float = 1.0 if corner.x < rect.get_center().x else -1.0
		var sy: float = 1.0 if corner.y < rect.get_center().y else -1.0
		var anchor: Vector2 = corner + Vector2(inset * sx, inset * sy)
		draw_line(anchor, anchor + Vector2(length * sx, 0.0), metal, 1.6)
		draw_line(anchor, anchor + Vector2(0.0, length * sy), metal, 1.6)
		var inner: Vector2 = anchor + Vector2(5.0 * sx, 5.0 * sy)
		draw_line(inner, inner + Vector2(length * 0.48 * sx, 0.0), Color(metal.r, metal.g, metal.b, metal.a * 0.62), 1.0)
		draw_line(inner, inner + Vector2(0.0, length * 0.48 * sy), Color(metal.r, metal.g, metal.b, metal.a * 0.62), 1.0)
		draw_circle(inner, 2.2, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.82 * alpha))


func _draw_jade_knot_marker(center: Vector2, color: Color, alpha: float = 1.0) -> void:
	var marker_alpha := clampf(alpha, 0.0, 1.0)
	var radius := 4.5
	var points := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
		center + Vector2(0.0, -radius),
	])
	draw_polyline(points, Color(color.r, color.g, color.b, 0.78 * marker_alpha), 1.2)
	draw_circle(center, 1.7, Color(CHROME_GOLD.r, CHROME_GOLD.g, CHROME_GOLD.b, 0.90 * marker_alpha))


func _character_color(character: Dictionary, key: String, fallback: Color) -> Color:
	var value: Variant = character.get(key, fallback)
	return value if value is Color else fallback


func _draw_text_left(font: Font, text: String, top_left: Vector2, font_size: int, color: Color) -> void:
	var baseline := top_left + Vector2(0.0, float(font_size))
	draw_string(font, baseline + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, color.a * 0.72))
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _draw_text_left_fitted(font: Font, text: String, top_left: Vector2, max_width: float, preferred_size: int, minimum_size: int, color: Color) -> void:
	var font_size := CharacterSelectLayout.fitted_font_size(font, text, max_width, preferred_size, minimum_size)
	var fitted_text := CharacterSelectLayout.ellipsized_text(font, text, max_width, font_size)
	_draw_text_left(font, fitted_text, top_left, font_size, color)


func _draw_text_center(font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := center + Vector2(-text_size.x * 0.5, text_size.y * 0.34)
	draw_string(font, baseline + Vector2(1.0, 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, color.a * 0.70))
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _draw_text_center_fitted(font: Font, text: String, center: Vector2, max_width: float, preferred_size: int, minimum_size: int, color: Color) -> void:
	var font_size := CharacterSelectLayout.fitted_font_size(font, text, max_width, preferred_size, minimum_size)
	var fitted_text := CharacterSelectLayout.ellipsized_text(font, text, max_width, font_size)
	_draw_text_center(font, fitted_text, center, font_size, color)
