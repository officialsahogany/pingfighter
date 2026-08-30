extends SceneTree

const TowerRpgDialogueState := preload(
	"res://scripts/tower_ascent/tower_rpg_dialogue_state.gd"
)
const TowerTaijiElderPresentationState := preload(
	"res://scripts/tower_ascent/tower_taiji_elder_presentation_state.gd"
)

const LINES: Array[String] = [
	"내 나이가 여든이 넘었는데",
	"집안 대대로 내려오는 무공을 전수할 제자도 자식도 없으니..",
]

var _failures: Array[String] = []


func _initialize() -> void:
	_verify_reusable_typewriter_skip_then_advance()
	_verify_taiji_presentation_model_and_mid_typing_restore()
	if _failures.is_empty():
		print("tower_taiji_rpg_q2_seal: reusable=1 typing=1 first_input_skip=2 second_input_advance=2 nameplate=1 bottom_box=1 npc_left=1 mid_typing_restore=1 exact_ko=2 asset_promotion=0 negative_legs=2")
		print("tower_taiji_elder_rpg_dialogue_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_reusable_typewriter_skip_then_advance() -> void:
	var state := TowerRpgDialogueState.new()
	state.configure("태극노인", LINES)
	var initial: Dictionary = state.build_visual_model(Vector2(760.0, 750.0))
	_expect(str(initial.get("speaker_name", "")) == "태극노인", "reusable dialogue must own its speaker name")
	_expect(str(initial.get("visible_text", "")).is_empty(), "a fresh line must begin before the first glyph")
	_expect(bool(initial.get("typing", false)), "a fresh non-empty line must report active typing")
	state.advance_typing(0.04)
	var partial: Dictionary = state.build_visual_model(Vector2(760.0, 750.0))
	_expect(
		str(partial.get("visible_text", "")).length() > 0
		and str(partial.get("visible_text", "")).length() < LINES[0].length(),
		"per-frame typing must reveal a strict prefix"
	)
	_expect(
		state.activate() == TowerRpgDialogueState.ACTIVATION_SKIPPED_TYPING,
		"first activation during typing must reveal the current line only"
	)
	var skipped: Dictionary = state.build_visual_model(Vector2(760.0, 750.0))
	_expect(
		str(skipped.get("visible_text", "")) == LINES[0]
		and int(skipped.get("line_index", -1)) == 0,
		"typing skip must keep the current line index"
	)
	_expect(
		state.activate() == TowerRpgDialogueState.ACTIVATION_ADVANCED_LINE,
		"second activation must advance exactly one line"
	)
	var second: Dictionary = state.build_visual_model(Vector2(760.0, 750.0))
	_expect(
		int(second.get("line_index", -1)) == 1
		and str(second.get("visible_text", "")).is_empty()
		and bool(second.get("typing", false)),
		"advanced line must restart its own typing clock"
	)
	state.reveal_current_line()
	_expect(
		state.activate() == TowerRpgDialogueState.ACTIVATION_COMPLETED,
		"a fully revealed final line must complete the dialogue"
	)


func _verify_taiji_presentation_model_and_mid_typing_restore() -> void:
	var offer := {
		"source_id": "common_swiftness",
		"target_id": "angel_blessing",
		"choice_committed": false,
	}
	var presentation := TowerTaijiElderPresentationState.new()
	presentation.configure(
		true,
		offer,
		LINES,
		"교환하시겠습니까?",
		"승낙 결과",
		"거절 결과",
		"태극노인"
	)
	presentation.advance_dialogue_typing(0.07)
	var model: Dictionary = presentation.build_visual_model([], Vector2(760.0, 750.0))
	var dialogue: Dictionary = model.get("rpg_dialogue", {})
	_expect(
		str(dialogue.get("visible_text", "")).length() > 0
		and str(dialogue.get("visible_text", "")).length() < LINES[0].length(),
		"Taiji presentation must delegate visible copy to the reusable typewriter"
	)
	_expect(
		(dialogue.get("dialogue_box_rect", Rect2()) as Rect2).position.y >= 500.0
		and (dialogue.get("nameplate_rect", Rect2()) as Rect2).position.y < 560.0
		and (dialogue.get("npc_portrait_rect", Rect2()) as Rect2).get_center().x < 300.0,
		"RPG layout must place the dialogue box at bottom, nameplate above it, and NPC large on the left"
	)
	var saved := presentation.export_state()
	var restored := TowerTaijiElderPresentationState.new()
	restored.configure(
		true,
		offer,
		LINES,
		"교환하시겠습니까?",
		"승낙 결과",
		"거절 결과",
		"태극노인"
	)
	_expect(restored.restore_state(saved), "mid-typing Taiji presentation must restore")
	_expect(
		restored.build_visual_model([], Vector2(760.0, 750.0)).get(
			"rpg_dialogue",
			{}
		) == dialogue,
		"mid-typing restore must retain the exact visible prefix and RPG layout model"
	)
	_expect(
		presentation.advance_dialogue() and presentation.get_debug_state().get(
			"dialogue_index",
			-1
		) == 0,
		"first Taiji dialogue activation must skip typing without advancing"
	)
	_expect(
		presentation.advance_dialogue() and presentation.get_debug_state().get(
			"dialogue_index",
			-1
		) == 1,
		"second Taiji dialogue activation must advance exactly one line"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition and _failures.size() < 24 and not _failures.has(message):
		_failures.append(message)
