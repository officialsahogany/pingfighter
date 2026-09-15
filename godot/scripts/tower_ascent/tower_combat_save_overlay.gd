extends Control

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Buttons := preload("res://scripts/ui/hwangyeok_unified_button_drawer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const SwapLayout := preload("res://scripts/characters/runtime_perk_unlock_swap_layout.gd")
const PANEL_PATH := "res://assets/ui/feedback23_d/d2_panel_imagegen_c01.png"
const FONT_PATH := "res://assets/fonts/NanumSquareB.ttf"
const COPY := ["저장 중..", "저장 실패", "다시 시도", "저장 없이 계속", "저장 없이 계속하면 기록하지 못한 점수와 소모 상태가 강제종료 후 되돌아갈 수 있습니다."]
const PANEL_RECT := Rect2(12, 190, 736, 304)

class UnifiedAction:
	extends Button
	var drawer: RefCounted
	var primary := true
	var label: Label
	var last_receipt := {}
	func _draw() -> void:
		last_receipt = drawer.draw_chrome(self, Rect2(Vector2.ZERO, size), not disabled, primary, is_hovered() or has_focus(), is_pressed(), true)
		if label != null:
			var safe: Rect2 = last_receipt.label_rect
			label.position = safe.position
			label.size = safe.size

var gate: RefCounted
var registry: Object
var retry_button: UnifiedAction
var continue_button: UnifiedAction
var waiting_label: Label
var title_label: Label
var body_label: Label
var _drawer := Buttons.new()
var _panel: Texture2D
var _font: Font
var _copy: Array[String] = []
var _ready_assets := false


# Stage-loading-only construction/prewarm. Nothing is loaded at a score edge.
static func prepare(owner: Node, checkpoint_gate: RefCounted, module_registry: Object = null) -> Control:
	var overlay := owner.get_node_or_null("TowerCombatSaveOverlay") as Control
	if overlay == null:
		overlay = load("res://scripts/tower_ascent/tower_combat_save_overlay.gd").new()
		overlay.name = "TowerCombatSaveOverlay"
		owner.add_child(overlay)
	if module_registry != null: overlay.registry = module_registry
	overlay.bind_gate(checkpoint_gate)
	return overlay


func _ready() -> void:
	size = Vector2(760, 750)
	clip_contents = true
	z_index = 4096
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_drawer.prewarm_assets()
	_panel = Loader.load_imported_texture(PANEL_PATH)
	var source := load(FONT_PATH) as FontFile
	_font = source.duplicate() as FontFile if source != null else ThemeDB.fallback_font
	if _font is FontFile: _font.fallbacks = [ThemeDB.fallback_font]
	for raw: String in COPY: _copy.append(Language.translate_text(raw))
	waiting_label = _label(_copy[0], Rect2(80, 566, 600, 50), 23, Color("f6dfad"))
	waiting_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	waiting_label.add_theme_constant_override("shadow_offset_y", 2)
	title_label = _label(_copy[1], Rect2(150, 225, 460, 55), 32, Color("292a25"))
	# Reuse D2's measured inner window, not the image's transparent outer bounds.
	var source_scale := PANEL_RECT.size.x / SwapLayout.PANEL_SIZE.x
	var inner := Rect2(PANEL_RECT.position + (SwapLayout.INNER_CONTENT_RECT.position + SwapLayout.SOURCE_OFFSET) * source_scale, SwapLayout.INNER_CONTENT_RECT.size * source_scale)
	body_label = _label(_copy[4], inner.grow(-10), 21, Color("453722"))
	retry_button = _action(_copy[2], Rect2(65, 518, 300, 64), true)
	continue_button = _action(_copy[3], Rect2(395, 518, 300, 64), false)
	retry_button.pressed.connect(_retry)
	continue_button.pressed.connect(_continue)
	_ready_assets = true
	visible = false
	set_process(false)


func bind_gate(value: RefCounted) -> void:
	if gate != null and gate.wait_state_changed.is_connected(_sync): gate.wait_state_changed.disconnect(_sync)
	gate = value
	gate.wait_state_changed.connect(_sync)
	refresh_language()
	_sync()


func refresh_language() -> void:
	if not _ready_assets: return
	# The shipped Korean face maps some CJK characters to empty outlines, so
	# missing-character fallback alone cannot repair Chinese/Japanese labels.
	# Use the existing non-Korean UI route through the engine/platform font.
	var display_font: Font = _font if Language.get_language() == "ko" else ThemeDB.fallback_font
	for label: Label in [waiting_label, title_label, body_label, retry_button.label, continue_button.label]:
		label.add_theme_font_override("font", display_font)
	_copy.clear()
	for raw: String in COPY: _copy.append(Language.translate_text(raw))
	waiting_label.text = _copy[0]
	title_label.text = _copy[1]
	retry_button.label.text = _copy[2]
	continue_button.label.text = _copy[3]
	body_label.text = _copy[4]
	if Language.get_language() == "ko": body_label.text = body_label.text.replace(" 강제종료", "\n강제종료")
	for button: UnifiedAction in [retry_button, continue_button]:
		var font_size := 20
		button.label.add_theme_font_size_override("font_size", font_size)
		while button.label.get_minimum_size().y > 50 and font_size > 14:
			font_size -= 1
			button.label.add_theme_font_size_override("font_size", font_size)
		button.label.size = Vector2(button.size.x - 68, 50)


func _sync() -> void:
	if not _ready_assets or gate == null: return
	_sync_layout()
	var failed: bool = gate.wait_state == "failed"
	mouse_filter = Control.MOUSE_FILTER_STOP if failed else Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_ALL if failed else Control.FOCUS_NONE
	visible = gate.wait_state in ["waiting", "failed"]
	waiting_label.visible = gate.wait_state == "waiting"
	title_label.visible = failed
	body_label.visible = failed
	retry_button.visible = failed
	continue_button.visible = failed
	set_process(visible)
	if failed: retry_button.grab_focus()
	else:
		retry_button.release_focus()
		continue_button.release_focus()
		release_focus()
	queue_redraw()


func _process(_delta: float) -> void:
	_sync_layout() # Window/fullscreen changes move the playfield while the modal holds.
	gate.poll_wait() # Monotonic timeout also advances if another scoreboard FX holds.


# 뷰포트 캔버스(2020x1246 기본) 안에서 플레이필드는 game_offset/render_scale 로
# 놓인다(BattleSceneDrawer._resolve_playfield_transform 과 같은 정본). 이 Control
# 을 (0,0)·760x750 그대로 두면 모달이 캔버스 좌측 상단에 별도 화면처럼 떴다 —
# 스테이지 FX 호스트처럼 같은 변환을 싣는다. registry 없는 픽스처 경로는 항등.
func _sync_layout() -> void:
	if registry == null or not registry.has_method("get_instance"): return
	var layout_module: Object = registry.get_instance("battle_view_layout")
	if layout_module == null or not layout_module.has_method("build_game_layout"): return
	var next_width := PlayfieldWidthPolicy.get_width(get_parent())
	if not is_equal_approx(size.x, next_width):
		var center_shift := (next_width - size.x) * 0.5
		for child in get_children():
			if child is Control:
				child.position.x += center_shift
		size.x = next_width
	var layout: Dictionary = layout_module.build_game_layout(get_viewport_rect().size, size.x, size.y)
	position = layout.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(layout.get("render_scale", 1.0)))


func _draw() -> void:
	if gate == null or gate.wait_state != "failed": return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.04, 0.80))
	if _panel != null: draw_texture_rect(_panel, Rect2(PANEL_RECT.position + Vector2((size.x - 760.0) * 0.5, 0.0), PANEL_RECT.size), false)


func _gui_input(_event: InputEvent) -> void:
	if gate != null and gate.wait_state == "failed": accept_event()


func _unhandled_input(_event: InputEvent) -> void:
	if visible and gate != null and gate.wait_state == "failed": get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if gate != null: gate.detach_scene(true)


func _retry() -> void:
	if gate != null: gate.retry_wait()


func _continue() -> void:
	if gate != null: gate.continue_without_save()


func _label(caption: String, rect: Rect2, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = caption
	label.position = rect.position
	label.size = rect.size
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	add_child(label)
	return label


func _action(caption: String, rect: Rect2, primary: bool) -> UnifiedAction:
	var button := UnifiedAction.new()
	button.drawer = _drawer
	button.primary = primary
	button.position = rect.position
	button.size = rect.size
	button.focus_mode = Control.FOCUS_ALL
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_child(button)
	button.label = _label(caption, Rect2(34, 7, rect.size.x - 68, rect.size.y - 14), 20, Color("fff2ce"))
	button.label.reparent(button, false)
	return button
