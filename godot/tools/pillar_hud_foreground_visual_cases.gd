extends RefCounted

# Production foreground renderers with frozen state, for the D1 same-render seal.
const RewardQa := preload("res://tools/tower_reward_pick_visual_qa.gd")
const ScoreQa := preload("res://tools/scoreboard_hwangyeokjeon_capture.gd")
const Info := preload("res://scripts/hud/character_info_overlay.gd")
const OverlayFrame := preload("res://scripts/core/battle_scene_overlay_frame_controller.gd")
const ModalGate := preload("res://scripts/core/battle_scene_modal_gate_controller.gd")
const SceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Flow := preload("res://scripts/tower_ascent/tower_ascent_flow_owner.gd")
const Flags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const SIZE := Vector2(2020, 1246)

class LootBridge:
	extends RefCounted
	var reward: Object
	func is_reward_pick_active() -> bool: return true
	func draw_reward_pick(canvas: CanvasItem, size: Vector2) -> void: reward.draw(canvas, size)

class ActiveScore:
	extends RefCounted
	func is_active() -> bool: return true

class MapRuntime:
	extends RefCounted
	func is_choice_active() -> bool: return false
	func _capture_resume_pre_choice_velocity(_owner: Object) -> void: pass
	func _pause_skill_cooldowns_for_choice(_owner: Object, _registry: Object) -> void: pass
	func _resume_skill_cooldowns_for_choice() -> void: pass
	func _try_arm_resume_safety(_owner: Object, _registry: Object) -> void: pass

class MapAudio:
	extends RefCounted
	func stop_dash_delay() -> void: pass

class MapRegistry:
	extends RefCounted
	var flow: Object
	var runtime := MapRuntime.new()
	var audio := MapAudio.new()
	var layout := preload("res://scripts/core/battle_view_layout.gd").new()
	func _init(owner: Object) -> void: flow = owner
	func get_instance(key: String) -> Object:
		match key:
			"tower_ascent_flow_owner": return flow
			"runtime_perk_state": return runtime
			"game_audio": return audio
			"battle_view_layout": return layout
		return null
	func get_cached_instance(key: String) -> Object: return get_instance(key)

var kind := ""
var overlay_frame := OverlayFrame.new()
var modal_gate := ModalGate.new()
var drawer := SceneDrawer.new()
var reward_registry := RewardQa.CaptureRegistry.new()
var reward := RewardQa.TowerRewardPickState.new()
var loot := LootBridge.new()
var info := Info.new()
var map_flow := Flow.new()
var map_registry: Object
var score_renderer := ScoreQa.ScoreboardOverlayRenderer.new()
var score_snapshot := ScoreQa.ScoreboardSnapshot.new(0.70, 4, 3, "player")
var score_active := ActiveScore.new()

func prepare(canvas: Node2D) -> bool:
	var catalog := RewardQa.RuntimePerkCatalog.new()
	var runtime := RewardQa.CaptureRuntimeState.new()
	var renderer := RewardQa.RuntimePerkOverlayRenderer.new()
	renderer.set_training_stat_preview_draw_msec_for_tests(13250)
	var icons := RewardQa.RuntimePerkIconRenderer.new()
	# This fixture offers three mugong, with no guardian portrait cards.
	for id in ["common_bulk_up", "common_swiftness", "megingjord"]:
		icons._prewarm_asset_jobs.append({"type": "source", "id": id})
	reward_registry.instances = {
		"tower_ascent_flow_owner": RewardQa.CaptureFlowOwner.new(),
		"runtime_perk_state": runtime,
		"runtime_perk_catalog": catalog,
		"runtime_perk_overlay_renderer": renderer,
		"runtime_perk_icon_renderer": icons,
	}
	var choices: Array[Dictionary] = []
	for id in ["common_bulk_up", "common_swiftness", "megingjord"]:
		var choice: Dictionary = catalog.get_perk_data(id).duplicate(true)
		choice["reward_pick_kind"] = "mugong"
		choice["reward_pick_cost"] = 2
		choice["reward_pick_price_text"] = "무혼 2"
		choices.append(choice)
	var builder := RewardQa.CaptureOfferBuilder.new()
	builder.offer = {"accepted": true, "boss_slot_id": "floor_01_dalji", "vision_unlock_id": "", "offer_generation": 0, "choices": choices}
	reward._offer_builder = builder
	if not reward.start(RewardQa.CaptureOwner.new(), reward_registry, Callable()):
		return false
	reward.update(1.0)
	loot.reward = reward
	reward_registry.instances["victory_loot_phase_state"] = loot
	renderer.prewarm_traditional_choice_assets()
	info.active = true
	info.animation_time = 10.0
	info.prewarm_assets(null, null, Callable(), false, SIZE, [])
	Flags.debug_set_vertical_slice_enabled(true)
	map_flow.set_record_store_path_for_tests("user://d1_rev4_map_record.cfg")
	map_registry = MapRegistry.new(map_flow)
	if not map_flow.open_map_overlay(canvas, map_registry, {"run_id": "d1-rev4-map", "current_stage": 3, "map_seed": 83521}):
		return false
	map_flow.set_map_overlay_fade_progress_for_qa(1.0)
	return true

func select(next_kind: String) -> void:
	kind = next_kind
	if kind == "reward_upgrade":
		reward._open_upgrade_modal({"canonical_id": "common_swiftness"})
	else:
		reward._clear_inline_modal()

func get_module(key: String) -> Object:
	match key:
		"battle_scene_overlay_frame_controller": return overlay_frame
		"battle_scene_modal_gate_controller": return modal_gate
		"victory_loot_phase_state": return loot if kind.begins_with("reward") else null
		"character_info_overlay": return info if kind == "info" else null
		"tower_ascent_flow_owner": return map_flow if kind == "map" else null
		"scoreboard_state": return score_active if kind == "scoreboard" else null
	return null

func draw(canvas: Node2D) -> void:
	match kind:
		"reward", "reward_upgrade":
			drawer._draw_tower_reward_pick(canvas, reward_registry, SIZE)
		"info":
			info.draw(canvas, null, null, SIZE)
		"map":
			drawer._draw_tower_ascent_fullscreen_map(canvas, map_registry, SIZE)
		"scoreboard":
			score_renderer.draw(canvas, score_snapshot, SIZE.x, SIZE.y, 7, 0.25,
				{"selected_character_type": "smasher", "selected_character_name": "한미량", "current_stage": 3,
				"textures": {"scoreboard_overlay_hwangyeok_digits_texture": ScoreQa.BRUSH_DIGIT_TEXTURE}})

func close() -> void:
	reward.reset()
	reward_registry.instances.clear()
	loot.reward = null
	if map_flow.is_map_overlay_active():
		map_flow.close_map_overlay()
	if map_flow.is_active():
		map_flow.call("_finish_vertical_slice")
	map_registry = null
