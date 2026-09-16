extends SceneTree

# Wide playfields (width > 760) draw the pillar HUD after the playfield through
# battle_scene_pillar_draw_pass.draw_hud_overlay -> <stage>.draw_pillar_hud_overlay.
# The pillar pass sets `defer_pillar_hud_until_after_playfield` so each stage's
# draw() must skip its own HUD draw, otherwise the HUD is drawn twice per frame
# (2026-09-16 live regression: stages 2~7 paid +1.3~1.7ms while stage 1 did not).
#
# Reverse leg: PILLAR_HUD_WIDE_SINGLE_DRAW_REVERSE=1 evaluates stage 1 against a
# source copy with the defer check removed and must report RED.

const SourceBody := preload("res://tests/source_contract_function_body.gd")
const DEFER_KEY := "defer_pillar_hud_until_after_playfield"
const DRAWERS := [
	"res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd",
	"res://scripts/stages/stage2/stage2_pillar_scene_drawer.gd",
	"res://scripts/stages/stage3/stage3_pillar_scene_drawer.gd",
	"res://scripts/stages/stage4/stage4_pillar_scene_drawer.gd",
	"res://scripts/stages/stage5/stage5_pillar_scene_drawer.gd",
	"res://scripts/stages/stage5/stage5_hongryun_pillar_scene_drawer.gd",
	"res://scripts/stages/stage6/stage6_tetriser_pillar_scene_drawer.gd",
	"res://scripts/stages/stage7/stage7_akamu_pillar_scene_drawer.gd",
]
const HUD_CALL_MARKERS := ["hud_scene_drawer.draw(", "_shared_pillar_hud("]

var failures: Array[String] = []


func _init() -> void:
	var reverse := OS.get_environment("PILLAR_HUD_WIDE_SINGLE_DRAW_REVERSE") == "1"
	var pass_source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_pillar_draw_pass.gd")
	var pass_draw := SourceBody.extract(pass_source, "func draw(")
	_expect(pass_draw.find("context[\"%s\"]" % DEFER_KEY) >= 0, "pillar draw pass publishes the defer flag in draw()")
	var pass_overlay := SourceBody.extract(pass_source, "func draw_hud_overlay(")
	_expect(pass_overlay.find("draw_pillar_hud_overlay(") >= 0, "pillar draw pass overlay calls the stage HUD overlay")
	for path: String in DRAWERS:
		var source := FileAccess.get_file_as_string(path)
		_expect(not source.is_empty(), "drawer source readable: " + path)
		if source.is_empty():
			continue
		if reverse and path.ends_with("stage1_pillar_scene_drawer.gd"):
			source = _strip_defer_check(source)
		_check_drawer(path.get_file(), source)
	if failures.is_empty():
		print("pillar_hud_wide_single_draw_smoke: ok drawers=%d" % DRAWERS.size())
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	print("pillar_hud_wide_single_draw_smoke: FAILED failures=%d" % failures.size())
	quit(1)


func _check_drawer(name: String, source: String) -> void:
	var draw_body := SourceBody.extract(source, "func draw(")
	_expect(not draw_body.is_empty(), "%s has draw()" % name)
	var overlay_body := SourceBody.extract(source, "func draw_pillar_hud_overlay(")
	_expect(not overlay_body.is_empty(), "%s has draw_pillar_hud_overlay()" % name)
	var hud_index := _first_hud_call(draw_body)
	_expect(hud_index >= 0, "%s draw() draws the pillar HUD" % name)
	var defer_index := draw_body.find(DEFER_KEY)
	_expect(defer_index >= 0, "%s draw() checks %s" % [name, DEFER_KEY])
	if hud_index >= 0 and defer_index >= 0:
		_expect(defer_index < hud_index, "%s draw() checks the defer flag before drawing the HUD" % name)
		var guarded := draw_body.substr(defer_index, hud_index - defer_index)
		_expect(guarded.find("return") >= 0, "%s draw() returns before the HUD draw when deferred" % name)
	_expect(_first_hud_call(overlay_body) >= 0, "%s draw_pillar_hud_overlay() draws the pillar HUD" % name)
	_expect(overlay_body.find(DEFER_KEY) < 0, "%s draw_pillar_hud_overlay() never defers (it is the single wide draw)" % name)


func _first_hud_call(body: String) -> int:
	var best := -1
	for marker: String in HUD_CALL_MARKERS:
		var index := body.find(marker)
		if index >= 0 and (best < 0 or index < best):
			best = index
	return best


func _strip_defer_check(source: String) -> String:
	var lines := source.split("\n")
	var kept: Array[String] = []
	var skip_block := false
	for line: String in lines:
		if line.find(DEFER_KEY) >= 0 and line.strip_edges().begins_with("if "):
			skip_block = true
			continue
		if skip_block:
			if line.begins_with("\t\t"):
				continue
			skip_block = false
		kept.append(line)
	return "\n".join(kept)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
