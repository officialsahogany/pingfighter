extends RefCounted

# Scripts required before the first boot loading draw/process. Loaded by the
# menu's asynchronous transition owner, before broad item compilation can make
# a synchronous startup lookup wait for the script loader lock. Instances and
# their SceneTree attachment still belong to the battle registry.
const SCRIPTS := [
	preload("res://scripts/core/battle_scene_startup_controller.gd"),
	preload("res://scripts/core/battle_scene_input_controller.gd"),
	preload("res://scripts/audio/game_audio.gd"),
	preload("res://scripts/core/stage_ball_spawn_intro.gd"),
	preload("res://scripts/core/battle_scene_config.gd"),
	preload("res://scripts/core/battle_scene_bootstrap.gd"),
	preload("res://scripts/core/battle_scene_lifecycle.gd"),
	preload("res://scripts/core/battle_scene_update_driver.gd"),
	preload("res://scripts/core/battle_scene_update_prewarm_driver.gd"),
	preload("res://scripts/hud/scoreboard_state.gd"),
	preload("res://scripts/core/victory_highlight_playback_state.gd"),
	preload("res://scripts/stages/stage7/stage7_akamu_prebattle_presentation.gd"),
	preload("res://scripts/core/battle_perf_logger.gd"),
	preload("res://scripts/core/battle_view_layout.gd"),
	preload("res://scripts/core/battle_scene_frame_controller.gd"),
	preload("res://scripts/core/battle_scene_intro_frame_controller.gd"),
	preload("res://scripts/core/battle_scene_readiness_controller.gd"),
	preload("res://scripts/core/battle_scene_flow_controller.gd"),
	preload("res://scripts/core/battle_scene_match_event_driver.gd"),
	preload("res://scripts/core/battle_boot_warmup_controller.gd"),
	preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd"),
	preload("res://scripts/core/penguin_logo_intro.gd"),
	preload("res://scripts/core/battle_loading_screen_renderer.gd"),
	preload("res://scripts/core/battle_mobile_touch_controller.gd"),
	preload("res://scripts/network/online_match_runtime.gd"),
]
