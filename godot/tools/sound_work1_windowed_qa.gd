extends SceneTree

const SpringQa := preload("res://tools/tower_guardian_spring_presentation_visual_qa.gd")
const SoundSmoke := preload("res://tests/sound_work1_ui_cues_smoke.gd")
const AudioOwner := preload("res://scripts/audio/game_audio.gd")
const PlayerFactory := preload("res://scripts/audio/game_audio_player_factory.gd")
const SpringAssets := preload("res://scripts/tower_ascent/tower_guardian_spring_presentation_asset_catalog.gd")
const CardRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const ServeRenderer := preload("res://scripts/hud/serve_wait_indicator_renderer.gd")
const SIZE := Vector2(760, 750)
const OUTPUT := "res://.godot/codex_captures/sound_work1"

var _canvas: Node2D
var _audio: Object
var _flow: Object
var _modal: Object


class RenderFlow:
	extends SpringQa.CaptureFlow
	func _init(state_value: Object, context_value: Dictionary) -> void:
		super(state_value, context_value)
	func get_node_modal_kind() -> String:
		return str(modal_state._node_kind)


class OvertimeCanvas:
	extends Node2D
	var round_state: Object
	var renderer := ServeRenderer.new()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, SIZE), Color("142326"))
		renderer.draw(self, SIZE.x, SIZE.y, {"current_stage": 1}, {"round_state": round_state})


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if RenderingServer.get_rendering_device() == null:
		push_error("sound_work1_windowed_qa requires Vulkan")
		quit(1)
		return
	root.size = Vector2i(SIZE)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	OS.set_environment("SOUND_WORK1_AUDIO_TRACE", "1")
	var host := Node.new()
	root.add_child(host)
	_audio = AudioOwner.new()
	_audio.owner_node = host
	_audio.game_ui_feedback_audio.setup(host, PlayerFactory.new())
	_audio._ensure_audio_bus(AudioOwner.SFX_BUS_NAME)
	_audio._apply_sfx_bus_to_players()
	var round_state := SoundSmoke.RoundState.new()
	var registry := SoundSmoke.Registry.new()
	registry.entries = {"scoreboard_state": SoundSmoke.ScoreboardFixture.new(), "round_state": round_state, "game_audio": _audio}
	var overtime := OvertimeCanvas.new()
	overtime.round_state = round_state
	root.add_child(overtime)
	_canvas = overtime
	SoundSmoke.MatchFlow.new().update_scoreboard(registry, 1.0, Callable(), Callable())
	await create_timer(0.3).timeout
	await _capture("overtime_active")
	round_state.update_deuce_entry_announcement(2.0)
	round_state.dismiss_deuce_entry_announcement()
	print("SOUND_WORK1_WINDOW overtime_dismiss_tail=%s" % _audio.game_ui_feedback_audio.get_player("ui_overtime_notice").playing)
	await create_timer(0.4).timeout
	overtime.queue_free()
	_audio.stop_ui_overtime_notice()
	var bundle: Dictionary = SpringAssets.new().prewarm_all()
	if not bool(bundle.get("ready", false)):
		push_error("spring assets unavailable")
		quit(1)
		return
	var cards := CardRenderer.new()
	cards.prewarm_traditional_choice_assets()
	var icons := IconRenderer.new()
	_modal = SoundSmoke.Modal.new()
	var actions := [{"id": "guardian_spring:palm", "label": "손바닥을 대본다", "enabled": true, "payload": {"operation": "palm"}}]
	_modal.open("sound-window-spring", "guardian_spring", {}, actions)
	_modal.configure_button_audio(_audio)
	_modal.configure_guardian_spring_presentation(true, Vector2(380, 690), _audio)
	_modal.reveal_guardian_spring_menu()
	_flow = RenderFlow.new(_modal, {"card_renderer": cards, "icon_renderer": icons, "guardian_spring_presentation_assets": bundle})
	_flow._node_modal_state = _modal
	_flow._node_modal_kind = "guardian_spring"
	_flow._active_registry = registry
	var render_registry := SpringQa.CaptureRegistry.new()
	render_registry.instances["tower_ascent_flow_owner"] = _flow
	_canvas = SpringQa.CaptureCanvas.new(_flow, render_registry)
	root.add_child(_canvas)
	_flow._confirm_node_modal_action(actions[0])
	await create_timer(1.7).timeout
	_modal.advance_guardian_spring_presentation(1.7)
	await _capture("palm_ascend")
	await create_timer(2.2).timeout
	_modal.advance_guardian_spring_presentation(2.2)
	await _capture("palm_confirm")
	await create_timer(9.0).timeout
	var palm_player: AudioStreamPlayer = _audio.game_ui_feedback_audio.get_player("tower_spring_palm_touch")
	if not palm_player.playing:
		push_error("palm confirmation bed must continue beyond the 12-second source")
		quit(1)
		return
	print("SOUND_WORK1_WINDOW palm_confirmation_beyond_source=playing held_seconds=12.9")
	var right := InputEventKey.new()
	right.pressed = true
	right.keycode = KEY_RIGHT
	_modal.handle_guardian_spring_confirmation_input(right)
	var enter := InputEventKey.new()
	enter.pressed = true
	enter.keycode = KEY_ENTER
	_modal.handle_guardian_spring_confirmation_input(enter)
	await create_timer(0.3).timeout
	_modal.advance_guardian_spring_presentation(0.3)
	await _capture("palm_yes_learn")
	_modal.close()
	var monk_actions := [{"id": "monk_card", "label": "초식 선택", "enabled": true, "payload": {"choice": {"id": "common_bulk_up", "name": "체력 단련"}}}]
	_modal.open("sound-window-monk", "fallen_monk", {}, monk_actions)
	_modal.configure_button_audio(_audio)
	_flow._node_modal_kind = "fallen_monk"
	var node_input := SoundSmoke.NodeFlowFixture.new()
	node_input._node_modal_state = _modal
	node_input._node_modal_kind = "fallen_monk"
	node_input._confirm_node_modal_action(monk_actions[0])
	await _capture("monk_card")
	var end_index: int = _modal.get_action_index_by_id("end_work")
	var rects: Array = _modal.get_action_rects(SIZE)
	var motion := InputEventMouseMotion.new()
	motion.position = (rects[end_index] as Rect2).get_center()
	node_input._handle_node_modal_input(motion)
	await create_timer(0.3).timeout
	node_input._confirm_node_modal_action({"id": "end_work", "enabled": true})
	await _capture("button_hover_click")
	await create_timer(0.8).timeout
	_modal.close()
	render_registry.instances.clear()
	registry.entries.clear()
	_canvas.queue_free()
	host.queue_free()
	print("sound_work1_windowed_qa: ok Vulkan=1 captures=6")
	quit(0)


func _capture(label: String) -> void:
	_canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var path := OUTPUT.path_join(label + ".png")
	var error := root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	if error != OK: push_error("capture failed " + path)
	print("SOUND_WORK1_CAPTURE %s" % path)
