extends SceneTree

const TowerCampfirePresentationState := preload(
	"res://scripts/tower_ascent/tower_campfire_presentation_state.gd"
)
const TowerRpgDialogueRenderer := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_renderer.gd"
)
const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)
const TowerTaijiElderPresentationState := preload(
	"res://scripts/tower_ascent/tower_taiji_elder_presentation_state.gd"
)

const LEGACY_AUTO_ENV := "FEEDBACK17_V_LEGACY_AUTO_EXPECTED"
const VIEW_SIZE := Vector2(760.0, 750.0)

var _failures: Array[String] = []


func _initialize() -> void:
	_verify_measured_nameplate_fit()
	_verify_taiji_result_requires_clicks()
	_verify_campfire_copy_requires_clicks()
	if OS.get_environment(LEGACY_AUTO_ENV) == "1":
		_verify_removed_legacy_auto_contract()
	if _failures.is_empty():
		print(
			"feedback17_v_npc_dialogue_typing_seal: "
			+ "nameplate_measured=2 long_name=1 vertical_center=2 "
			+ "taiji_no_auto=1 campfire_intro_no_auto=1 campfire_result_no_auto=1 "
			+ "typing_click_reveal=3 revealed_click_advance=5 ui006_reused=3"
		)
		print("feedback17_v_npc_dialogue_typing_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_measured_nameplate_fit() -> void:
	var short_state := TowerRpgDialogueState.new()
	short_state.configure("태극노인", ["흐르는 기운을 읽어라."])
	var short_model: Dictionary = short_state.build_visual_model(VIEW_SIZE)
	var short_layout: Dictionary = TowerRpgDialogueRenderer.build_nameplate_text_layout(
		short_model,
		ThemeDB.fallback_font
	)
	_assert_layout_fits(short_layout, "Taiji nameplate")
	# 피드백18 BC-5: 명판 텍스트는 텍스처 rect가 아니라 실측 내부 콘텐츠 창
	# (NAMEPLATE_REFERENCE_HEIGHT ~20.2px)에 맞춘다(UI-009). 기존 '== 22' 고정
	# 단언은 새 창 높이에서 성립 불가라, '창이 허용하는 최대 크기'(최대성)로
	# 계약을 교체한다 — 축소 루프가 과축소되면 아래 최대성 검사가 RED가 된다.
	var short_font_size: int = int(short_layout.get("font_size", 0))
	_expect(
		short_font_size >= TowerRpgDialogueRenderer.NAMEPLATE_MIN_FONT_SIZE
		and short_font_size <= TowerRpgDialogueRenderer.NAMEPLATE_BASE_FONT_SIZE,
		"Taiji nameplate font must stay within the min..base band"
	)
	var short_available_rect: Rect2 = short_layout.get("available_rect", Rect2())
	var next_font_size: int = short_font_size + 1
	_expect(
		short_font_size == TowerRpgDialogueRenderer.NAMEPLATE_BASE_FONT_SIZE
		or (
			ThemeDB.fallback_font.get_ascent(next_font_size)
			+ ThemeDB.fallback_font.get_descent(next_font_size)
			> short_available_rect.size.y + 0.01
		),
		"Taiji name must use the largest font the measured inner window allows"
	)

	var long_state := TowerRpgDialogueState.new()
	long_state.configure("천년검문을지키는북방태극선인", ["먼 길을 왔구나."])
	var long_model: Dictionary = long_state.build_visual_model(VIEW_SIZE)
	var long_layout: Dictionary = TowerRpgDialogueRenderer.build_nameplate_text_layout(
		long_model,
		ThemeDB.fallback_font
	)
	_assert_layout_fits(long_layout, "long Korean NPC nameplate")
	_expect(
		int(long_layout.get("font_size", 0))
		< int(short_layout.get("font_size", 0))
		and "천년검문을지키는북방태극선인".length()
		== int(long_layout.get("safe_korean_glyph_count", 0)),
		"long Korean NPC names must shrink instead of crossing the safe width"
	)


func _assert_layout_fits(layout: Dictionary, label: String) -> void:
	var available: Rect2 = layout.get("available_rect", Rect2())
	var glyphs: Rect2 = layout.get("glyph_rect", Rect2())
	_expect(
		bool(layout.get("enabled", false))
		and bool(layout.get("fits", false))
		and available.grow(0.01).encloses(glyphs),
		"%s measured glyph box must stay inside the nameplate texture safe rect" % label
	)
	_expect(
		absf(glyphs.get_center().y - available.get_center().y) <= 0.02
		and float(layout.get("ascent", 0.0)) > 0.0
		and float(layout.get("descent", -1.0)) >= 0.0,
		"%s must center vertically from measured ascent and descent" % label
	)


func _verify_taiji_result_requires_clicks() -> void:
	var state := _new_taiji_state()
	_expect(state.advance_dialogue(), "Taiji intro typing click must reveal the line")
	_expect(state.advance_dialogue(), "Taiji revealed intro click must open the decision")
	_expect(state.begin_result(true), "Taiji accepted choice must open result dialogue")
	state.advance_result_typing(3600.0)
	var held: Dictionary = state.build_visual_model([], VIEW_SIZE)
	var held_dialogue: Dictionary = held.get("rpg_dialogue", {})
	_expect(
		str(held.get("phase", "")) == "result"
		and str(held_dialogue.get("visible_text", "")) == "승낙 결과"
		and not bool(held_dialogue.get("typing", true))
		and not state.take_route_ready(),
		"Taiji result must remain on UI-006 indefinitely without a click"
	)

	var click_state := _new_taiji_state()
	click_state.advance_dialogue()
	click_state.advance_dialogue()
	click_state.begin_result(false)
	click_state.advance_result_typing(0.04)
	_expect(
		click_state.advance_result_dialogue() and not click_state.take_route_ready(),
		"Taiji result click during typing must reveal only"
	)
	_expect(
		click_state.advance_result_dialogue() and click_state.take_route_ready(),
		"Taiji revealed result click must release the route"
	)


func _new_taiji_state() -> Object:
	var state := TowerTaijiElderPresentationState.new()
	state.configure(
		true,
		{
			"source_id": "common_swiftness",
			"target_id": "angel_blessing",
			"choice_committed": false,
		},
		["내 말을 들어 보거라."],
		"교환하시겠습니까?",
		"승낙 결과",
		"거절 결과",
		"태극노인"
	)
	return state


func _verify_campfire_copy_requires_clicks() -> void:
	var state := TowerCampfirePresentationState.new()
	state.configure(true, ["불씨가 피어오른다.", "평범한 모닥불은 아닌 듯 하다."])
	_expect(state.ignite(), "campfire must enter intro dialogue")
	state.advance(3600.0)
	_expect(
		state.is_intro_dialogue_phase() and not state.is_menu_phase(),
		"campfire intro must not auto-open the menu after any elapsed time"
	)
	_expect(
		state.advance_intro_dialogue() and state.is_intro_dialogue_phase(),
		"revealed first campfire line click must advance to the second typed line"
	)
	state.advance(0.04)
	_expect(
		state.advance_intro_dialogue() and state.is_intro_dialogue_phase(),
		"campfire click during second-line typing must reveal only"
	)
	_expect(
		state.advance_intro_dialogue() and state.is_menu_phase(),
		"campfire click after the final revealed intro line must open the menu"
	)

	_expect(
		state.begin_result("rest:rest", ["좋은 기운이 감돈다.", "다음 길로 나아가자."]),
		"campfire choice must open shared result dialogue"
	)
	state.advance(0.04)
	_expect(
		state.advance_result_dialogue() and not state.take_route_ready(),
		"campfire result click during typing must reveal only"
	)
	_expect(
		state.advance_result_dialogue() and not state.take_route_ready(),
		"campfire revealed result click must advance exactly one line"
	)
	state.advance(3600.0)
	_expect(
		state.is_result_dialogue_phase() and not state.take_route_ready(),
		"campfire final result line must not auto-release the route"
	)
	_expect(
		state.advance_result_dialogue() and state.take_route_ready(),
		"campfire revealed final result click must release the route"
	)


func _verify_removed_legacy_auto_contract() -> void:
	print("feedback17_v_legacy_auto_counterproof: armed")
	var taiji := _new_taiji_state()
	taiji.advance_dialogue()
	taiji.advance_dialogue()
	taiji.begin_result(true)
	taiji.advance_result_typing(3600.0)
	_expect(
		taiji.take_route_ready(),
		"removed legacy contract expected Taiji result to advance automatically"
	)
	var campfire := TowerCampfirePresentationState.new()
	campfire.configure(true, ["불씨가 피어오른다."])
	campfire.ignite()
	campfire.advance(3600.0)
	_expect(
		campfire.is_menu_phase(),
		"removed legacy contract expected campfire intro to advance automatically"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition and _failures.size() < 24 and not _failures.has(message):
		_failures.append(message)
