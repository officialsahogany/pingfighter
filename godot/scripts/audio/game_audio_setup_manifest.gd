extends RefCounted

# Metadata-only view of the same audio owners used by GameAudio. No players
# or streams are created here; setup and confirmed entry share this group plan.

var commando_skill_audio: Object = preload("res://scripts/audio/commando_skill_audio.gd").new()
var core_ball_dash_audio: Object = preload("res://scripts/audio/core_ball_dash_audio.gd").new()
var elemental_combat_audio: Object = preload("res://scripts/audio/elemental_combat_audio.gd").new()
var game_ui_feedback_audio: Object = preload("res://scripts/audio/game_ui_feedback_audio.gd").new()
var item_reward_feedback_audio: Object = preload("res://scripts/audio/item_reward_feedback_audio.gd").new()
var lingpet_acquisition_audio: Object = preload("res://scripts/audio/lingpet_acquisition_audio.gd").new()
var lingpet_click_voice_audio: Object = preload("res://scripts/audio/lingpet_click_voice_audio.gd").new()
var lingpet_combat_audio: Object = preload("res://scripts/audio/lingpet_combat_audio.gd").new()
var perk_fusion_combat_audio: Object = preload("res://scripts/audio/perk_fusion_combat_audio.gd").new()
var projectile_item_audio: Object = preload("res://scripts/audio/projectile_item_audio.gd").new()
var shared_stage_feedback_audio: Object = preload("res://scripts/audio/shared_stage_feedback_audio.gd").new()
var smasher_skill_audio: Object = preload("res://scripts/audio/smasher_skill_audio.gd").new()
var transformation_item_audio: Object = preload("res://scripts/audio/transformation_item_audio.gd").new()
var viper_skill_audio: Object = preload("res://scripts/audio/viper_skill_audio.gd").new()


var stage1_boss_skill_audio: Object = preload("res://scripts/audio/stage1_boss_skill_audio.gd").new()


var stage2_battle_audio: Object = preload("res://scripts/audio/stage2_battle_audio.gd").new()


var stage3_battle_audio: Object = preload("res://scripts/audio/stage3_battle_audio.gd").new()


var stage4_ponk_audio: Object = preload("res://scripts/audio/stage4_ponk_audio.gd").new()


var stage5_hongryun_audio: Object = preload("res://scripts/audio/stage5_hongryun_audio.gd").new()


var stage7_akamu_audio: Object = preload("res://scripts/audio/stage7_akamu_audio.gd").new()


static func get_stream_paths(owners: Object, step: int) -> Array[String]:
	match step:
		0:
			var core_paths: Array[String] = owners.get("game_ui_feedback_audio").get_prewarm_stream_paths()
			core_paths.append_array(owners.get("core_ball_dash_audio").get_prewarm_stream_paths())
			return core_paths
		1:
			var skill_paths: Array[String] = owners.get("smasher_skill_audio").get_skill_prewarm_stream_paths()
			skill_paths.append_array(owners.get("stage1_boss_skill_audio").get_prewarm_stream_paths())
			skill_paths.append_array(owners.get("viper_skill_audio").get_prewarm_stream_paths())
			return skill_paths
		2:
			return owners.get("commando_skill_audio").get_prewarm_stream_paths()
		3:
			var item_paths: Array[String] = owners.get("item_reward_feedback_audio").get_prewarm_stream_paths()
			item_paths.append_array(owners.get("lingpet_acquisition_audio").get_prewarm_stream_paths())
			item_paths.append_array(owners.get("lingpet_click_voice_audio").get_prewarm_stream_paths())
			item_paths.append_array(owners.get("lingpet_combat_audio").get_item_prewarm_stream_paths())
			item_paths.append_array(owners.get("item_reward_feedback_audio").get_cinematic_prewarm_stream_paths())
			item_paths.append_array(owners.get("elemental_combat_audio").get_prewarm_stream_paths())
			item_paths.append_array(owners.get("item_reward_feedback_audio").get_item_action_prewarm_stream_paths())
			item_paths.append_array(owners.get("transformation_item_audio").get_prewarm_stream_paths())
			return item_paths
		4:
			return owners.get("projectile_item_audio").get_prewarm_stream_paths()
		5:
			var stage_paths: Array[String] = owners.get("smasher_skill_audio").get_stage_primary_prewarm_stream_paths()
			stage_paths.append_array(owners.get("shared_stage_feedback_audio").get_primary_prewarm_stream_paths())
			stage_paths.append_array(owners.get("stage2_battle_audio").get_prewarm_stream_paths())
			stage_paths.append_array(owners.get("stage3_battle_audio").get_prewarm_stream_paths())
			stage_paths.append_array(owners.get("lingpet_combat_audio").get_stage_prewarm_stream_paths())
			stage_paths.append_array(owners.get("stage4_ponk_audio").get_prewarm_stream_paths())
			stage_paths.append_array(owners.get("stage5_hongryun_audio").get_primary_prewarm_stream_paths())
			stage_paths.append_array(owners.get("stage7_akamu_audio").get_prewarm_stream_paths())
			stage_paths.append_array(owners.get("shared_stage_feedback_audio").get_tail_prewarm_stream_paths())
			stage_paths.append_array(owners.get("smasher_skill_audio").get_voice_prewarm_stream_paths())
			stage_paths.append_array(owners.get("stage5_hongryun_audio").get_hurt_prewarm_stream_paths())
			stage_paths.append_array(owners.get("perk_fusion_combat_audio").get_prewarm_stream_paths())
			stage_paths.append_array(owners.get("stage5_hongryun_audio").get_danhong_prewarm_stream_paths())
			return stage_paths
		6:
			return owners.call("_get_required_bgm_stream_paths")
	return []



func _get_required_bgm_stream_paths() -> Array[String]:
	# GameAudio defers BGM until the selected stage prime step.
	return []
