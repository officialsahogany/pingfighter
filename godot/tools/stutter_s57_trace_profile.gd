extends RefCounted

# Built once before capture. Keep the production ring's 160-label bound and
# replace S2-S4-only detail with current-stage labels. Stage1 pillar UI is
# shared by S5-S7 and must remain observable. context.build_all is redundant
# with the retained context children and is omitted to fit S5 exactly at 160.
const STAGE5_LABELS := [
	"actors.stage5.boss", "actors.stage5.commando_firearm",
	"actors.stage5.player", "actors.stage5.playfield",
	"physics.stage5.hongryun.audio_charge", "physics.stage5.hongryun.audio_fireball",
	"physics.stage5.hongryun.audio_inferno_shoot", "physics.stage5.hongryun.boss_throw_windup",
	"physics.stage5.hongryun.enter_inferno_trail", "physics.stage5.hongryun.fire_machine_collision",
	"physics.stage5.hongryun.fire_machine_event", "physics.stage5.hongryun.fireball_skill",
	"physics.stage5.hongryun.fireball_spawn", "physics.stage5.hongryun.immunity",
	"physics.stage5.hongryun.impact_register", "physics.stage5.hongryun.inferno",
	"physics.stage5.hongryun.inferno_charge", "physics.stage5.hongryun.inferno_mode",
	"physics.stage5.hongryun.inferno_setup", "physics.stage5.hongryun.inferno_trail_motion",
	"physics.stage5.hongryun.projectiles", "physics.stage5.hongryun.projectiles_paused",
	"physics.stage5.hongryun.spiral_burst", "physics.stage5.hongryun.starpoints",
	"physics.stage5.hongryun.start_inferno_state", "physics.stage5.hongryun.stop_inferno",
	"stage5.pillar.background", "stage5.pillar.background_overlay", "stage5.pillar.chrome",
	"stage5.pillar.hongryun_boss_hud", "stage5.pillar.hud_overlay_scene",
	"stage5.pillar.hud_scene", "stage5.pillar.post_active_hud", "stage5.pillar.total",
	"stage5.playfield.fire_machine", "stage5.playfield.heat", "stage5.playfield.inferno",
	"stage5.playfield.projectiles", "stage5.playfield.starpoints",
]
const STAGE6_LABELS := [
	"actors.stage6.playfield", "actors.stage6.player",
	"actors.stage6.boss", "actors.stage6.commando_firearm",
	"stage6.pillar.background", "stage6.pillar.background_overlay",
	"stage6.pillar.hud_overlay_scene", "stage6.pillar.hud_scene",
	"stage6.pillar.post_active_hud", "stage6.pillar.tetriser_boss_hud", "stage6.pillar.total",
]
const STAGE7_LABELS := [
	"actors.stage7.playfield_underlay", "actors.stage7.playfield_overlay",
	"actors.stage7.player", "actors.stage7.boss", "actors.stage7.commando_firearm",
	"stage7.pillar.akamu_boss_hud", "stage7.pillar.background",
	"stage7.pillar.background_overlay", "stage7.pillar.hud_overlay_scene",
	"stage7.pillar.hud_scene", "stage7.pillar.post_active_hud", "stage7.pillar.total",
	"process.intro.begin_stage_landing.stage7_prebattle",
	"process.intro.stage7_akamu_video_update", "draw.intro_or_boot.stage7_prebattle_lookup",
	"physics.modal_gate.stage7_akamu_prebattle",
	"physics.frame_flow.stage7_freeze.advance", "physics.frame_flow.stage7_freeze.redraw",
]


static func build(stage: int, existing: Array) -> PackedStringArray:
	var labels := PackedStringArray()
	for value: String in existing:
		if value == "context.build_all":
			continue
		var other_stage := false
		for previous_stage in range(2, 5):
			if value.contains("stage%d." % previous_stage):
				other_stage = true
				break
		if not other_stage:
			labels.append(value)
	var additions: Array = STAGE5_LABELS if stage == 5 else (STAGE6_LABELS if stage == 6 else STAGE7_LABELS)
	for value: String in additions:
		if not labels.has(value):
			labels.append(value)
	assert(labels.size() <= 160, "S57 profile exceeds production ring capacity")
	return labels


static func build_entry(stage: int, existing: Array, prewarm_owner: Object) -> PackedStringArray:
	# The entry profile trades steady player/ball leaf detail for actual loading
	# steps. Frame/tick shell totals and current-stage actor/HUD labels remain.
	# Read the already-created production owner; never instantiate or prewarm it.
	var labels := PackedStringArray()
	for value: String in build(stage, existing):
		if value.begins_with("context.") or value.begins_with("physics.stage5.") \
			or value.begins_with("physics.player_control.") or value.begins_with("ball.update.") \
			or value.begins_with("physics.ball."):
			continue
		labels.append(value)
	var constants: Dictionary = prewarm_owner.get_script().get_script_constant_map()
	var common_count := int(constants["STAGE_RUNTIME_PREWARM_COMMON_STEP_COUNT"])
	var stage_count := int(prewarm_owner.call("_get_stage_specific_runtime_prewarm_step_count", null, stage))
	for index in range(common_count + stage_count + 1):
		var step_label := str(prewarm_owner.call("_get_stage_runtime_prewarm_step_label", null, stage, index))
		labels.append("process.frame.stage_runtime_prewarm.step.%d.%s" % [index, step_label])
	for index in range(11):
		labels.append("process.frame.stage_transition_loading.step.%d" % index)
	labels.append("process.frame.stage_transition_loading.finish")
	labels.append("stage1.pillar.gold_hud.prepare")
	labels.append("stage1.pillar.gold_hud.submit")
	labels.append("process.intro.initialize_battle")
	labels.append("process.intro.begin_stage_landing")
	labels.append("process.intro.stage_landing_update")
	assert(labels.size() <= 160, "S57 entry profile exceeds production ring capacity")
	return labels
