extends SceneTree
const PerkConversionFlags := preload("res://scripts/characters/perk_conversion_flags.gd")

const Layout := preload("res://scripts/items/pandora_casket_layout.gd")
const Fixture := preload("res://tests/support/fb25_c_casket_fixture.gd")
const Language := preload("res://scripts/core/language_settings.gd")
var failures := 0

func _init() -> void:
	call_deferred("run")

func run() -> void:
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	var fixture := Fixture.new()
	if OS.has_environment("FB25_C_REVERSE_RUNTIME"):
		fixture.pandora = load(OS.get_environment("FB25_C_REVERSE_RUNTIME")).new()
	var runtime := fixture.runtime
	var state := runtime.pandora_legacy_selection_state
	var chrome := runtime.pandora_legacy_selection_renderer.chrome
	check(fixture.pandora.prewarm_chrome_step(runtime), "unequipped prewarm completes")
	check(chrome.texture_loads == 0 and chrome._step == 0, "unowned requests zero textures")
	runtime.owned = true
	check(fixture.pandora.prewarm_chrome_step(runtime) and chrome.texture_loads == 0 and chrome._step == 0, "owned but unequipped requests zero textures")
	# Production path: 금기개함 is a converted mugong perk, never an equipped item. The chrome
	# gate must follow is_active() (converted level > 0), not is_equipped() (2026-09-13 report).
	PerkConversionFlags.debug_set_enabled(true)
	check(fixture.pandora.prewarm_chrome_step(runtime) and chrome.texture_loads == 0 and chrome._step == 0, "conversion on, perk level 0 requests zero textures")
	runtime.converted_level = 1
	check(fixture.pandora.is_active(runtime) and not fixture.pandora.is_equipped(runtime), "converted perk is active without an equipped item")
	var conversion_deadline := Time.get_ticks_msec() + 30000
	while not fixture.pandora.prewarm_chrome_step(runtime) and Time.get_ticks_msec() < conversion_deadline:
		await process_frame
	check(chrome.is_prewarmed() and chrome.texture_loads == 4, "converted-perk run loads the four chrome textures")
	PerkConversionFlags.debug_set_enabled(false)
	runtime.converted_level = 0
	runtime.equipped = true
	var deadline := Time.get_ticks_msec() + 30000
	while not fixture.pandora.prewarm_chrome_step(runtime) and Time.get_ticks_msec() < deadline:
		await process_frame
	check(chrome.is_prewarmed() and chrome.texture_loads == 4, "equipped threaded chrome loads four textures")
	check(Layout.phase(0.25) == Layout.Phase.CLOSED, "0.25 closed")
	check(Layout.phase(0.35) == Layout.Phase.RATTLE, "0.35 rattle")
	check(Layout.phase(0.75) == Layout.Phase.OPENING, "0.75 opening / E2 trigger")
	check(Layout.phase(0.95) == Layout.Phase.LAUNCH, "0.95 launch")
	check(Layout.phase(1.55) == Layout.Phase.SELECTABLE, "1.55 selectable")
	for view: Vector2 in [Vector2(760, 750), Vector2(2020, 1246), Vector2(3840, 2160)]:
		check(Layout.body_rect(view).get_center().is_equal_approx(view * Vector2(0.5, 0.58)), "body center")
		for i in range(3):
			var final := runtime.pandora_legacy_selection_renderer.get_card_rect(i, view, 3)
			check(final.size.x >= 110, "minimum width 110")
			check(final.size.x * Layout.BOX_PAINTED_WIDTH_RATIO >= 110, "painted box width excludes C1 transparent margins and remains >=110")
			check(final == Layout.animated_card_rect(i, view, 1.55), "landed draw equals hit rect")
			check(runtime.pandora_legacy_selection_renderer.get_card_index_at(final.get_center(), view, 3) == i, "hit center selects same box")
	check(Layout.title_y(Vector2(760, 750), 200.0) == 212.0, "F2 board bottom + 12 clamp")
	fixture.start()
	fixture.pandora.handle_selection_input(runtime, fixture.key(KEY_ENTER), null, null, Vector2(760, 750))
	check(state.timer_frames == 0 and not state.confirming, "early confirmation ignored")
	state.timer_frames = 30.0
	fixture.pandora.handle_selection_input(runtime, fixture.key(KEY_RIGHT), null, null, Vector2(760, 750))
	check(state.selected_index == 0, "intro movement ignored")
	fixture.pandora.handle_selection_input(runtime, fixture.key(KEY_ENTER), null, null, Vector2(760, 750))
	fixture.pandora.update_selection_overlay(runtime, 1.0 / 60.0)
	check(state.is_selectable() and not state.confirming and runtime.pandora_legacy_grant_router.calls == 0, "SKIP_GATE: t=0.5 confirm -> next frame selectable, no grant")
	state.timer_frames = 96.0
	fixture.pandora.handle_selection_input(runtime, fixture.key(KEY_RIGHT), null, null, Vector2(760, 750))
	check(state.selected_index == 1, "selectable movement")
	fixture.pandora.handle_selection_input(runtime, fixture.key(KEY_ENTER), null, null, Vector2(760, 750))
	check(state.confirming and state.active and runtime.pandora_legacy_grant_router.calls == 0, "t=1.6 starts active modal tail without grant")
	fixture.pandora.handle_selection_input(runtime, fixture.key(KEY_ESCAPE), null, null, Vector2(760, 750))
	check(state.selected_index == 1, "tail input ignored")
	fixture.pandora.update_selection_overlay(runtime, Layout.CONFIRM_DURATION - 0.001)
	check(state.active and runtime.pandora_legacy_grant_router.calls == 0, "physics modal stays active to tail end")
	fixture.pandora.update_selection_overlay(runtime, 0.002)
	check(not state.active and runtime.pandora_legacy_grant_router.calls == 1 and runtime.audio_router.calls == 1, "tail end grants and plays audio once")
	fixture.pandora.update_selection_overlay(runtime, 1.0)
	check(runtime.pandora_legacy_grant_router.calls == 1, "no duplicate grant")
	fixture.start()
	state.timer_frames = 100.0
	state.selected_index = 2
	fixture.pandora.cancel_selection(runtime, null)
	check(state.confirming and state.selected_index == 0, "Esc still confirms first item")
	fixture.pandora.normalize_selection_for_boundary(runtime)
	fixture.pandora.update_selection_overlay(runtime, 1.0)
	check(not state.active and not state.confirming and runtime.pandora_legacy_grant_router.calls == 1, "boundary cancels pending grant tail")
	fixture.start()
	state.timer_frames = 30.0
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	fixture.pandora.handle_selection_input(runtime, pad, null, null, Vector2(760, 750))
	check(state.is_selectable() and not state.confirming, "gamepad skip parity")
	fixture.pandora.handle_selection_input(runtime, pad, null, null, Vector2(760, 750))
	check(state.confirming, "gamepad confirm parity")
	fixture.start()
	state.timer_frames = 120.0
	var canvas := Fixture.Surface.new()
	canvas.runtime = runtime
	canvas.pandora = fixture.pandora
	root.add_child(canvas)
	var layout_builds: int = chrome._text_layout.get_status().build_count
	for frame in range(3):
		canvas.queue_redraw()
		await process_frame
	check(chrome.last_receipt.body == 1 and chrome.last_receipt.lid == 1 and chrome.last_receipt.boxes == 3 and chrome.last_receipt.glow == 1 and chrome.last_receipt.rect_outlines == 0, "draw receipt 1 body / 1 lid / 3 boxes / <=1 glow / 0 outlines")
	check(chrome.last_receipt.text_fits, "name lines fit measured windows at 760")
	check(chrome._text_layout.get_status().build_count == layout_builds and chrome.texture_loads == 4, "warm draw performs no text layout builds or resource loads")
	canvas.free()
	var cold := Fixture.new()
	cold.start()
	var cold_chrome := cold.runtime.pandora_legacy_selection_renderer.chrome
	cold.runtime.pandora_legacy_selection_state.timer_frames = 120.0
	var cold_canvas := Fixture.Surface.new()
	cold_canvas.runtime = cold.runtime
	cold_canvas.pandora = cold.pandora
	root.add_child(cold_canvas)
	cold_canvas.queue_redraw()
	await process_frame
	check(cold_chrome.last_receipt.fallback and cold_chrome.last_receipt.body == 0 and cold_chrome.last_receipt.lid == 0 and cold_chrome.last_receipt.boxes == 0 and cold_chrome.last_receipt.content_cards == 3 and cold_chrome.last_receipt.rect_outlines == 0, "unprewarmed fallback draws only three card contents, no fake chest or outlines")
	cold_canvas.free()
	cold.runtime.equipped = true
	cold.start()
	for step in range(12):
		cold.pandora.update_selection_overlay(cold.runtime, 1.0 / 60.0)
		await process_frame
	check(cold_chrome.is_prewarmed() and cold_chrome.texture_loads == 4, "late equip re-enters threaded prewarm at selection boundary")
	for locale in ["ko", "en", "ja", "zh", "es", "pt_BR", "ru"]:
		Language.set_test_locale_override(locale)
		cold.start()
		check(cold_chrome._hint == Language.translate_text("←/→ / 클릭 / Enter"), "existing localized hint retained: " + locale)
	Language.set_test_locale_override("")
	print("fb25_c_forbidden_casket_smoke: %s failures=%d" % ["ok" if failures == 0 else "FAILED", failures])
	quit(0 if failures == 0 else 1)

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
