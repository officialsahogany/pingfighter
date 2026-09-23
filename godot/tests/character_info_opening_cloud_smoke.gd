extends SceneTree

const CharacterInfoOverlay := preload("res://scripts/hud/character_info_overlay.gd")
const CharacterInfoOverlayOpeningFxPresenter := preload("res://scripts/hud/character_info_overlay_opening_fx_presenter.gd")

var _failures: Array[String] = []


class FakeGameAudio:
	extends RefCounted

	var character_info_toggle_count := 0
	var bgm_muffle_states: Array[bool] = []

	func play_character_info_toggle() -> void:
		character_info_toggle_count += 1

	func set_character_info_bgm_muffled(active: bool) -> void:
		bgm_muffle_states.append(active)


class FakeRegistry:
	extends RefCounted

	var game_audio := FakeGameAudio.new()

	func get_instance(key: String) -> Object:
		return game_audio if key == "game_audio" else null


class FakeDiscardConfirm:
	extends RefCounted

	var reset_count := 0

	func is_active() -> bool:
		return reset_count == 0

	func reset() -> void:
		reset_count += 1


func _init() -> void:
	_verify_projection()
	_verify_overlay_lifecycle()
	_verify_toggle_cue_silent_paths()
	_verify_wiring()
	if _failures.is_empty():
		print("character_info_opening_cloud_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_projection() -> void:
	_expect(is_equal_approx(CharacterInfoOverlayOpeningFxPresenter.normalized_progress(0.75, 1.5), 0.5), "the opening clock should normalize across the full 1.5-second beat")
	_expect(is_equal_approx(CharacterInfoOverlayOpeningFxPresenter.presentation_progress(0.75, 1.5, true, 1.5), 0.25), "the closing midpoint should expose a decisive fold instead of lingering near full size")
	_expect(is_equal_approx(CharacterInfoOverlayOpeningFxPresenter.presentation_progress(0.75, 1.5, true, 0.75), 0.5), "closing an interrupted opening should begin at its current projection without a jump")
	var start_scale := CharacterInfoOverlayOpeningFxPresenter.panel_scale(0.0)
	var middle_scale := CharacterInfoOverlayOpeningFxPresenter.panel_scale(0.5)
	var end_scale := CharacterInfoOverlayOpeningFxPresenter.panel_scale(1.0)
	_expect(start_scale.x <= 0.11 and start_scale.y <= 0.04, "the ledger should begin as a compact center-fold instead of appearing at full size")
	_expect(middle_scale.x > 0.75 and middle_scale.y > 0.55, "the ledger should visibly unfurl by the middle of the opening")
	_expect(end_scale.is_equal_approx(Vector2.ONE), "the opening projection must settle at the exact production layout scale")
	_expect(is_zero_approx(CharacterInfoOverlayOpeningFxPresenter.cloud_envelope(0.0)) and is_zero_approx(CharacterInfoOverlayOpeningFxPresenter.cloud_envelope(1.0)), "opening clouds should have no residual visibility at either lifecycle boundary")
	_expect(CharacterInfoOverlayOpeningFxPresenter.cloud_envelope(0.4) > 0.70, "the cloud burst should reach a strong readable middle phase")
	var panel_rect := Rect2(40.0, 20.0, 1200.0, 900.0)
	var scale := CharacterInfoOverlayOpeningFxPresenter.panel_scale(0.42)
	var transform_origin := CharacterInfoOverlayOpeningFxPresenter.panel_transform_origin(panel_rect, scale)
	_expect((transform_origin + panel_rect.get_center() * scale).is_equal_approx(panel_rect.get_center()), "the scroll-unfurl transform should preserve the panel center")
	var projected_rect := CharacterInfoOverlayOpeningFxPresenter.projected_panel_rect(panel_rect, scale)
	_expect(projected_rect.get_center().is_equal_approx(panel_rect.get_center()), "the moving cloud boundary should preserve the same center as the projected ledger")
	_expect(projected_rect.size.is_equal_approx(panel_rect.size * scale), "the cloud boundary should use the ledger's live reveal scale instead of the final screen rect")


func _verify_overlay_lifecycle() -> void:
	var overlay: Object = CharacterInfoOverlay.new()
	var registry := FakeRegistry.new()
	_expect(is_equal_approx(float(overlay.OPEN_ANIMATION_DURATION), 1.5), "the character-info opening should last 1.5 seconds")
	_expect(is_equal_approx(float(overlay.CLOSE_ANIMATION_DURATION), 0.9), "the character-info fold should finish in a brisk 0.9 seconds")
	_expect(FileAccess.file_exists(str(overlay.OPENING_CLOUD_TEXTURE_PATH)) and FileAccess.file_exists(str(overlay.OPENING_CLOUD_TEXTURE_PATH) + ".import"), "the reused authored cloud piece should ship with an export-safe import")
	_expect(overlay._opening_cloud_texture == null, "a fresh overlay should not lazy-load the opening cloud from draw")
	overlay.open(null, registry)
	_expect(overlay._opening_cloud_texture != null, "open-time prewarm should load the opening cloud before the first visible draw")
	_expect(is_zero_approx(float(overlay.animation_time)) and bool(overlay._opening_input_locked), "opening the TAB ledger should restart its phase clock and lock pointer affordances")
	_expect(registry.game_audio.bgm_muffle_states == [true], "opening the TAB ledger should muffle BGM immediately")
	# 열기 큐가 공용 open() 정본에 있어야 전투 TAB / 광장 TAB / 일시정지 진입이 모두 상속한다.
	_expect(registry.game_audio.character_info_toggle_count == 1, "opening through the shared overlay path should play the paper-scroll cue once")
	_expect(bool(overlay.update(0.75)) and is_equal_approx(float(overlay.animation_time), 0.75), "the overlay update owner should advance and redraw through the opening phase")
	var mouse_event := InputEventMouseMotion.new()
	mouse_event.position = Vector2(300.0, 300.0)
	overlay.set("_redraw_requested", false)
	_expect(bool(overlay.handle_input(mouse_event, null, null, Vector2(1456.0, 1090.0))), "opening-phase mouse input should remain modal-consumed")
	_expect(not bool(overlay.get("_redraw_requested")), "opening-phase mouse movement should not activate hover redraw work")
	var close_event := InputEventKey.new()
	close_event.pressed = true
	close_event.keycode = KEY_TAB
	overlay.handle_input(close_event, null, registry, Vector2(1456.0, 1090.0))
	_expect(bool(overlay.active) and bool(overlay._closing) and bool(overlay._opening_input_locked), "TAB should keep the overlay alive and input-locked while the current reveal reverses")
	_expect(registry.game_audio.character_info_toggle_count == 2, "TAB close should play the character-info paper-scroll cue once more")
	overlay.handle_input(close_event, null, registry, Vector2(1456.0, 1090.0))
	_expect(registry.game_audio.character_info_toggle_count == 2, "repeated TAB during the same close transition must not restart the cue")
	_expect(registry.game_audio.bgm_muffle_states == [true], "BGM should remain muffled throughout the visible close animation")
	_expect(bool(overlay.update(0.45)) and not bool(overlay.active) and is_zero_approx(float(overlay.animation_time)), "closing a half-open ledger should proportionally fold it to zero without a visual jump")
	_expect(registry.game_audio.bgm_muffle_states == [true, false], "BGM should clear its muffle only after the ledger is fully hidden")
	overlay.open(null, null)
	_expect(bool(overlay.update(1.5)) and not bool(overlay._opening_input_locked), "the final opening frame should release pointer and drag affordances exactly once")
	overlay.close(true)
	_expect(bool(overlay.active) and bool(overlay.is_closing()), "a settled ledger should remain modal during its closing presentation")
	_expect(bool(overlay.update(0.45)) and is_equal_approx(float(overlay.animation_time), 0.75), "the midpoint of the 0.9-second close should reverse to the midpoint reveal")
	_expect(bool(overlay.update(0.45)) and not bool(overlay.active) and not bool(overlay.is_closing()), "the final fold frame should finish cleanup and deactivate the overlay")
	overlay.open(null, registry)
	overlay.close()
	_expect(not bool(overlay.active), "non-input system cleanup should retain its immediate-close contract")
	_expect(registry.game_audio.bgm_muffle_states.slice(-2) == [true, false], "system cleanup should release the BGM muffle immediately")


# 닫기 큐는 TAB 전용이고, 하위 모달(폐기 확인 / 드래그) 취소는 오버레이를 닫지도
# 소리를 내지도 않는다. 이 세 부정 레그가 없으면 `_handle_key` 의 `is_tab` 가드와
# 조기 return 두 개를 지워도 배치가 전부 GREEN 으로 남는다.
func _verify_toggle_cue_silent_paths() -> void:
	var view_size := Vector2(1456.0, 1090.0)

	var escape_overlay: Object = CharacterInfoOverlay.new()
	var escape_registry := FakeRegistry.new()
	escape_overlay.open(null, escape_registry)
	_expect(escape_registry.game_audio.character_info_toggle_count == 1, "the ESC fixture should start from a single open cue")
	escape_overlay.handle_input(_key_event(KEY_ESCAPE), null, escape_registry, view_size)
	_expect(bool(escape_overlay.active) and bool(escape_overlay._closing), "ESC should still start the same visible close transition as TAB")
	_expect(escape_registry.game_audio.character_info_toggle_count == 1, "ESC close must stay silent — the paper cue is TAB-only")

	var confirm_overlay: Object = CharacterInfoOverlay.new()
	var confirm_registry := FakeRegistry.new()
	confirm_overlay.open(null, confirm_registry)
	var confirm := FakeDiscardConfirm.new()
	confirm_overlay.set("_discard_confirm", confirm)
	_expect(bool(confirm_overlay._is_discard_confirm_active()), "the discard-confirm fixture should register as an active sub-modal")
	confirm_overlay.handle_input(_key_event(KEY_TAB), null, confirm_registry, view_size)
	_expect(confirm.reset_count == 1, "TAB over an open discard confirm should cancel only that confirm")
	_expect(bool(confirm_overlay.active) and not bool(confirm_overlay._closing), "cancelling the discard confirm must leave the ledger open")
	_expect(confirm_registry.game_audio.character_info_toggle_count == 1, "cancelling a discard confirm must not play the paper cue")

	var drag_overlay: Object = CharacterInfoOverlay.new()
	var drag_registry := FakeRegistry.new()
	drag_overlay.open(null, drag_registry)
	drag_overlay.set("_drag_active", true)
	drag_overlay.handle_input(_key_event(KEY_TAB), null, drag_registry, view_size)
	_expect(not bool(drag_overlay.get("_drag_active")), "TAB while dragging should drop the held item")
	_expect(bool(drag_overlay.active) and not bool(drag_overlay._closing), "cancelling a drag must leave the ledger open")
	_expect(drag_registry.game_audio.character_info_toggle_count == 1, "cancelling a drag must not play the paper cue")


func _key_event(keycode: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = keycode
	return event


func _verify_wiring() -> void:
	var presenter_source := FileAccess.get_file_as_string("res://scripts/hud/character_info_overlay_opening_fx_presenter.gd")
	var frame_source := FileAccess.get_file_as_string("res://scripts/hud/character_info_overlay_frame_presenter.gd")
	var core_source := FileAccess.get_file_as_string("res://scripts/hud/character_info_overlay_core.gd")
	_expect(presenter_source.find("RandomNumberGenerator") < 0 and presenter_source.find("randf(") < 0, "the opening presenter should remain deterministic and allocation-stable")
	_expect(frame_source.find("projected_panel_rect(panel_rect, reveal_scale)") >= 0, "cloud anchors should follow the ledger's projected opening boundary")
	_expect(frame_source.find("draw_cloud_layer(canvas, opening_cloud_texture, panel_rect, revealed_panel_rect, progress, false)") >= 0 and frame_source.find("draw_cloud_layer(canvas, opening_cloud_texture, panel_rect, revealed_panel_rect, progress, true)") >= 0, "the projected ledger boundary should be sandwiched between connected back and front cloud layers")
	_expect(frame_source.find("draw_reveal_edge_glow(canvas, revealed_panel_rect, progress)") >= 0, "the cloud burst should retain a visible seam along the moving ledger edge")
	_expect(frame_source.find("canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)") >= 0, "the opening presenter must restore the canvas transform before foreground/UI follow-up draws")
	_expect(core_source.find("not _opening_input_locked") >= 0, "hover and drag input should stay explicitly gated until the 1.5-second reveal settles")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
