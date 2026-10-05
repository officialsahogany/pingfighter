extends RefCounted

const PlayfieldWidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const BattleSystemShortcutInputRouter := preload(
	"res://scripts/core/battle_system_shortcut_input_router.gd"
)
const BattleLingpetInteractionInputRouter := preload(
	"res://scripts/core/battle_lingpet_interaction_input_router.gd"
)
const BattleTerminalScreenInputRouter := preload(
	"res://scripts/core/battle_terminal_screen_input_router.gd"
)
const BattleRewardModalInputRouter := preload(
	"res://scripts/core/battle_reward_modal_input_router.gd"
)
const BattleCombatShortcutInputRouter := preload(
	"res://scripts/core/battle_combat_shortcut_input_router.gd"
)
const BattlePreIntroStageInputRouter := preload(
	"res://scripts/core/battle_pre_intro_stage_input_router.gd"
)
const BattleTowerMapOverlayInputRouter := preload(
	"res://scripts/core/battle_tower_map_overlay_input_router.gd"
)
const BattleActiveItemThrowAimInputRouter := preload(
	"res://scripts/core/battle_active_item_throw_aim_input_router.gd"
)
const TowerAscentScreenSpaceSurfacePolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_screen_space_surface_policy.gd"
)
const VisionInputExclusivePolicy := preload(
	"res://scripts/characters/vision_input_exclusive_policy.gd"
)
const BattleBlacksmithBuildMenuInputRouter := preload(
	"res://scripts/core/battle_blacksmith_build_menu_input_router.gd"
)

const FULLSCREEN_TOGGLE_KEY := BattleSystemShortcutInputRouter.FULLSCREEN_TOGGLE_KEY
const BGM_TOGGLE_KEY := BattleSystemShortcutInputRouter.BGM_TOGGLE_KEY
const FORCE_STAGE_CLEAR_KEY := BattlePreIntroStageInputRouter.FORCE_STAGE_CLEAR_KEY
const FORCE_STAGE_CLEAR_PLAYER_SCORE := BattlePreIntroStageInputRouter.FORCE_STAGE_CLEAR_PLAYER_SCORE
const FORCE_STAGE_CLEAR_BOSS_SCORE := BattlePreIntroStageInputRouter.FORCE_STAGE_CLEAR_BOSS_SCORE
const RIGHT_STICK_MOUSE_WHEEL_SUPPRESS_MSEC := BattleSystemShortcutInputRouter.RIGHT_STICK_MOUSE_WHEEL_SUPPRESS_MSEC
const GAME_WIDTH := 760.0
const GAME_HEIGHT := 750.0

var _system_shortcut_input_router := BattleSystemShortcutInputRouter.new()
var _lingpet_input_router := BattleLingpetInteractionInputRouter.new()
var _terminal_input_router := BattleTerminalScreenInputRouter.new()
var _reward_modal_input_router := BattleRewardModalInputRouter.new()
var _combat_shortcut_input_router := BattleCombatShortcutInputRouter.new()
var _pre_intro_stage_input_router := BattlePreIntroStageInputRouter.new()
var _tower_map_overlay_input_router := BattleTowerMapOverlayInputRouter.new()
var _throw_aim_input_router := BattleActiveItemThrowAimInputRouter.new()
var _blacksmith_build_menu_input_router := BattleBlacksmithBuildMenuInputRouter.new()


func handle_unhandled_input(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	context: Dictionary
) -> void:
	if _system_shortcut_input_router.handle_input(event, owner, module_getter):
		return
	# Before boot completion there cannot be an active gameplay/modal owner.
	# Mouse motion must not construct those cold graphs while their async script
	# dependencies are compiling. Keep post-boot prologue/video input routing.
	if owner != null and owner.has_method("_is_boot_warmup_finished") and not bool(owner.call("_is_boot_warmup_finished")):
		_mark_handled(owner)
		return
	if _handle_online_match_input(event, owner, registry, module_getter):
		return
	if _handle_victory_margin_transform_input(event, owner, module_getter):
		return
	var soul_state: Object = _get_module(module_getter, "boss_soul_ascension_state")
	if soul_state != null and soul_state.is_active():
		soul_state.handle_input(event)
		_queue_redraw(owner)
		_mark_handled(owner)
		return
	if _handle_victory_highlight_input(event, owner, module_getter):
		return
	if _handle_tower_ascent_flow_input(event, owner, registry, module_getter, context):
		return
	if _is_stage_transition_loading_active(module_getter):
		_queue_redraw(owner)
		_mark_handled(owner)
		return
	if _handle_mobile_touch_input(event, owner, module_getter, bool(context.get("mobile_touch_scene_ready", false))):
		return
	if _pre_intro_stage_input_router.handle_input(
		event,
		owner,
		registry,
		module_getter,
		context
	):
		return
	# 스테이지 7 프리배틀 영상 스킵은 intro/warmup 차단 조기 반환보다 먼저
	# 라우팅해야 실제로 도달한다 — 영상 재생 중엔 랜딩이 아직 시작 전이라
	# _is_intro_or_warmup_blocking이 true이기 때문.
	if _is_intro_or_warmup_blocking(module_getter, context):
		return
	var intro_input: Object = _get_intro_input_controller(module_getter)
	if intro_input != null and intro_input.has_method("handle_input"):
		if bool(intro_input.handle_input(event, owner, registry, module_getter, context)):
			return

	if _lingpet_input_router.handle_priority_cutin_input(event, owner, registry, module_getter):
		return
	if _terminal_input_router.handle_input(event, owner, registry, module_getter):
		return
	if _handle_runtime_perk_choice_input(event, owner, registry, module_getter):
		return
	if _handle_victory_loot_input(event, owner, registry, module_getter):
		return
	if _reward_modal_input_router.handle_input(event, owner, registry, module_getter):
		return

	# 벼리 화차 건설 HUD 가 열려 있으면 ESC 는 일시정지 대신 HUD 만 닫는다(원본).
	if _blacksmith_build_menu_input_router.handle_escape(event, owner, registry):
		return
	var overlay_input: Object = _get_overlay_input_controller(module_getter)
	if overlay_input != null and overlay_input.has_method("handle_input"):
		if bool(overlay_input.handle_input(event, owner, registry, module_getter, context)):
			return
	if _tower_map_overlay_input_router.handle_open_shortcut(event, owner, registry):
		return
	# System, pause, modal, character-info, and Tower-map UI keep priority above
	# Vision. Once those decline the event, an equipped Vision owns the combat
	# layer for the entire Shift hold.
	if VisionInputExclusivePolicy.is_active_for_owner(owner, registry):
		_mark_handled(owner)
		return
	# 벼리 화차 건설 HUD(2026-10-06): 열린 동안 키·버튼 누름을 HUD 가 먹는다(원본). 활성 아이템 숫자키보다 먼저.
	if _blacksmith_build_menu_input_router.handle_input(
		event,
		owner,
		registry,
		Callable(self, "_tower_event_in_playfield_coordinates").bind(owner, module_getter)
	):
		return
	if _handle_active_item_hud_input(event, owner, registry, module_getter, context):
		return
	# 투척류 조준 홀드 중의 좌클릭은 던지기 확정이다. HUD 슬롯 클릭(위) 다음, 링펫 클릭(아래)
	# 보다 먼저 — 조준 중엔 전장 어디를 눌러도 던진다.
	if _throw_aim_input_router.handle_input(event, owner, registry):
		return
	if _lingpet_input_router.handle_companion_input(event, owner, registry, module_getter):
		return
	if _combat_shortcut_input_router.handle_input(event, owner, registry, module_getter):
		return


func _handle_online_match_input(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable
) -> bool:
	var session: Object = _get_cached_module(registry, "online_match_session")
	var session_active := (
		session != null
		and session.has_method("is_active")
		and bool(session.is_active())
	)
	var runtime: Object = _get_cached_module(registry, "online_match_runtime")
	var runtime_active := (
		runtime != null
		and runtime.has_method("is_active")
		and bool(runtime.is_active())
	)
	if not session_active and not runtime_active:
		return false
	# Input singleton state is still collected once by OnlineMatchInputCollector
	# during the physics tick. Consuming the event here prevents every legacy
	# item, Lingpet, perk/modal, debug-combat, and pause route from mutating state.
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if (
			key_event.pressed
			and not key_event.echo
			and (key_event.keycode == KEY_ESCAPE or key_event.physical_keycode == KEY_ESCAPE)
		):
			if runtime != null and runtime.has_method("stop"):
				runtime.stop()
			var match_flow: Object = _get_module(module_getter, "battle_scene_match_flow_driver")
			if match_flow != null and match_flow.has_method("exit_to_main_menu"):
				match_flow.exit_to_main_menu(owner)
	_mark_handled(owner)
	return true


func _get_cached_module(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_cached_instance"):
		return null
	var value: Variant = registry.get_cached_instance(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _handle_victory_highlight_input(
	event: InputEvent,
	owner: Object,
	module_getter: Callable
) -> bool:
	var playback: Object = _get_module(module_getter, "victory_highlight_playback_state")
	if (
		playback == null
		or not playback.has_method("is_active")
		or not bool(playback.is_active())
	):
		return false
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if key_event.keycode == KEY_F9 or key_event.physical_keycode == KEY_F9:
			return false
	if playback.has_method("handle_input") and bool(playback.handle_input(event)):
		_queue_redraw(owner)
	_mark_handled(owner)
	return true


func _handle_victory_margin_transform_input(
	event: InputEvent,
	owner: Object,
	module_getter: Callable
) -> bool:
	var scoreboard_state: Object = _get_module(module_getter, "scoreboard_state")
	if (
		scoreboard_state == null
		or not scoreboard_state.has_method("is_victory_margin_transform_active")
		or not bool(scoreboard_state.is_victory_margin_transform_active())
	):
		return false
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_F9 or key_event.physical_keycode == KEY_F9:
			return false
	if (
		_is_victory_margin_skip_press(event)
		and scoreboard_state.has_method("handle_victory_margin_input")
		and bool(scoreboard_state.handle_victory_margin_input(event))
	):
		_queue_redraw(owner)
	_mark_handled(owner)
	return true


func _is_victory_margin_skip_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		return key_event.pressed and not key_event.echo
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).pressed
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).pressed
	if event is InputEventJoypadButton:
		return (event as InputEventJoypadButton).pressed
	return false


func _handle_tower_ascent_flow_input(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	context: Dictionary
) -> bool:
	var flow_owner := _get_cached_module(registry, "tower_ascent_flow_owner")
	if (
		flow_owner == null
		or not flow_owner.has_method("is_active")
		or not bool(flow_owner.is_active())
	):
		return false
	# The Tower flow remains active while its NODE_MODAL is visible, but these
	# explicit fullscreen overlays own input while they are on top of that modal. Route
	# only input-driven overlays here; timer-only welcome overlays must keep the
	# Tower flow's ordinary input ownership.
	var modal_gate := _get_module(module_getter, "battle_scene_modal_gate_controller")
	var companion_click_reaction_active := (
		modal_gate != null
		and modal_gate.has_method("is_lingpet_companion_click_reaction_active")
		and bool(modal_gate.call(
			"is_lingpet_companion_click_reaction_active",
			module_getter
		))
	)
	var priority_overlay_active := (
		modal_gate != null
		and (
			(
				modal_gate.has_method("is_guardian_spring_confirmation_active")
				and bool(modal_gate.call(
					"is_guardian_spring_confirmation_active",
					module_getter
				))
			)
			or
			(
				modal_gate.has_method("is_guardian_spring_chosik_swap_active")
				and bool(modal_gate.call(
					"is_guardian_spring_chosik_swap_active",
					module_getter
				))
			)
			or
			(
				modal_gate.has_method("is_lingpet_overflow_choice_active")
				and bool(modal_gate.call("is_lingpet_overflow_choice_active", module_getter))
			)
			or (
				modal_gate.has_method("is_lingpet_acquire_cutin_active")
				and bool(modal_gate.call("is_lingpet_acquire_cutin_active", module_getter))
			)
			or (
				modal_gate.has_method("is_lingpet_guardian_enhance_cutin_active")
				and bool(modal_gate.call(
					"is_lingpet_guardian_enhance_cutin_active",
					module_getter
				))
			)
			# NODE_MODAL 위에 연 정보창(TAB): 닫힐 때까지 오버레이 라우터가 입력을
			# 소유해야 노드 모달의 선택·포인터가 뒤에서 움직이지 않는다.
			or (
				modal_gate.has_method("is_character_info_active")
				and bool(modal_gate.call("is_character_info_active", module_getter))
			)
			or companion_click_reaction_active
		)
	)
	if priority_overlay_active:
		var overlay_input := _get_overlay_input_controller(module_getter)
		if overlay_input != null and overlay_input.has_method("handle_input"):
			if bool(overlay_input.call(
				"handle_input",
				event,
				owner,
				registry,
				module_getter,
				context
			)):
				if companion_click_reaction_active:
					_suppress_tower_route_pointer_if_left_press(event, flow_owner)
				return true
	# An active Tower flow is a non-combat surface (map, route, or NODE_MODAL).
	# The screen-space hint uses the existing M shortcut before route pointer
	# conversion. Its published hit rect is empty on every other flow surface.
	if flow_owner.has_method("get_phase_name") and str(flow_owner.get_phase_name()) == "ROUTE_AIM" \
		and _tower_map_overlay_input_router.handle_open_shortcut(event, owner, registry):
		_suppress_tower_route_pointer_if_left_press(event, flow_owner)
		return true
	if _handle_tower_node_modal_side_overlay_shortcut(
		event,
		owner,
		registry,
		module_getter,
		flow_owner
	):
		return true
	# Never probe the retained battle companion hitbox here: the ordinary
	# companion-input route below this branch is reached only after Tower flow
	# becomes inactive for a real battle.
	if flow_owner.has_method("handle_input"):
		var phase_name := (
			str(flow_owner.get_phase_name())
			if flow_owner.has_method("get_phase_name")
			else ""
		)
		var routed_event := event
		if not TowerAscentScreenSpaceSurfacePolicy.uses_screen_space_flow_phase(
			phase_name
		):
			routed_event = _tower_event_in_playfield_coordinates(
				event,
				owner,
				module_getter
			)
		flow_owner.handle_input(routed_event)
	_queue_redraw(owner)
	_mark_handled(owner)
	return true


# NPC 노드 진행(NODE_MODAL) 중 지도 M 과 정보창 TAB. 지도는 읽기전용 미리보기
# (경로 선택 불가, 닫히면 노드 모달 복귀), 정보창은 전투와 같은 열기 경로다. 두 힌트의
# 클릭 사각은 그린 쪽이 발행한 것을 각 라우터가 읽는다. 허용 여부는 흐름 소유자의
# can_open_node_modal_side_overlay 가 판정한다(의식·수련 타이밍·프리웜 전 거부).
func _handle_tower_node_modal_side_overlay_shortcut(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	flow_owner: Object
) -> bool:
	if (
		not flow_owner.has_method("get_phase_name")
		or str(flow_owner.get_phase_name()) != "NODE_MODAL"
		or not flow_owner.has_method("can_open_node_modal_side_overlay")
		or not bool(flow_owner.can_open_node_modal_side_overlay())
	):
		return false
	if _tower_map_overlay_input_router.handle_read_only_preview_shortcut(
		event,
		owner,
		registry
	):
		return true
	var overlay_input := _get_overlay_input_controller(module_getter)
	return (
		overlay_input != null
		and overlay_input.has_method("handle_character_info_open_shortcut")
		and bool(overlay_input.handle_character_info_open_shortcut(
			event,
			owner,
			registry,
			module_getter
		))
	)


func _suppress_tower_route_pointer_if_left_press(
	event: InputEvent,
	flow_owner: Object
) -> void:
	if not (event is InputEventMouseButton):
		return
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return
	if flow_owner.has_method("suppress_route_primary_pointer_until_release"):
		flow_owner.suppress_route_primary_pointer_until_release()


func _handle_victory_loot_input(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable
) -> bool:
	var loot_state := _get_cached_module(registry, "victory_loot_phase_state")
	if loot_state == null:
		loot_state = _get_module(module_getter, "victory_loot_phase_state")
	if (
		loot_state == null
		or not loot_state.has_method("is_reward_pick_active")
		or not bool(loot_state.is_reward_pick_active())
	):
		return false
	if (
		loot_state.has_method("is_reward_pick_external_modal_active")
		and bool(loot_state.is_reward_pick_external_modal_active())
	):
		return false
	if _tower_map_overlay_input_router.handle_read_only_preview_shortcut(event, owner, registry):
		return true
	if loot_state.has_method("handle_input"):
		loot_state.handle_input(
			event,
			_get_tower_input_view_size(owner, module_getter)
		)
	_queue_redraw(owner)
	_mark_handled(owner)
	return true


func _tower_event_in_playfield_coordinates(
	event: InputEvent,
	owner: Object,
	module_getter: Callable
) -> InputEvent:
	if not (
		event is InputEventMouseButton
		or event is InputEventMouseMotion
		or event is InputEventScreenTouch
	):
		return event
	var screen_position := (
		(event as InputEventMouseButton).position
		if event is InputEventMouseButton
		else (
			(event as InputEventMouseMotion).position
			if event is InputEventMouseMotion
			else (event as InputEventScreenTouch).position
		)
	)
	var layout := _build_tower_input_layout(owner, module_getter)
	var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
	var render_scale := maxf(0.001, float(layout.get("render_scale", 1.0)))
	var playfield_position := (screen_position - game_offset) / render_scale
	var localized := event.duplicate(true) as InputEvent
	if localized is InputEventMouseButton:
		(localized as InputEventMouseButton).position = playfield_position
		(localized as InputEventMouseButton).global_position = playfield_position
	elif localized is InputEventMouseMotion:
		(localized as InputEventMouseMotion).position = playfield_position
		(localized as InputEventMouseMotion).global_position = playfield_position
	elif localized is InputEventScreenTouch:
		(localized as InputEventScreenTouch).position = playfield_position
	return localized


func _build_tower_input_layout(owner: Object, module_getter: Callable) -> Dictionary:
	var width := PlayfieldWidthPolicy.get_width(owner)
	var view_size := Vector2(width, GAME_HEIGHT)
	if owner != null and owner.has_method("get_viewport_rect"):
		view_size = owner.get_viewport_rect().size
	var view_layout: Object = _get_module(module_getter, "battle_view_layout")
	if view_layout != null and view_layout.has_method("build_game_layout"):
		return view_layout.build_game_layout(view_size, width, GAME_HEIGHT)
	var game_size := Vector2(width, GAME_HEIGHT)
	return {
		"view_size": view_size,
		"game_offset": (view_size - game_size) * 0.5,
		"game_size": game_size,
		"render_scale": 1.0,
	}


func _get_tower_input_view_size(owner: Object, module_getter: Callable) -> Vector2:
	var layout := _build_tower_input_layout(owner, module_getter)
	var view_size: Variant = layout.get(
		"view_size",
		Vector2(GAME_WIDTH, GAME_HEIGHT)
	)
	return (
		view_size as Vector2
		if view_size is Vector2
		else Vector2(GAME_WIDTH, GAME_HEIGHT)
	)


func _handle_mobile_touch_input(event: InputEvent, owner: Object, module_getter: Callable, scene_ready: bool) -> bool:
	var mobile_touch: Object = _get_module(module_getter, "battle_mobile_touch_controller")
	if mobile_touch == null or not mobile_touch.has_method("handle_input"):
		return false
	return bool(mobile_touch.handle_input(event, owner, module_getter, scene_ready))


func _handle_active_item_hud_input(
	event: InputEvent,
	owner: Object,
	registry: Object,
	module_getter: Callable,
	context: Dictionary
) -> bool:
	var interaction: Object = _get_module(module_getter, "active_item_hud_interaction")
	if interaction == null or not interaction.has_method("handle_input"):
		return false
	var handled: bool = bool(interaction.handle_input(
		event,
		owner,
		registry,
		module_getter,
		bool(context.get("battle_initialized", false))
	))
	if handled:
		_queue_redraw(owner)
		_mark_handled(owner)
	return handled


func _handle_runtime_perk_choice_input(event: InputEvent, owner: Object, registry: Object, module_getter: Callable) -> bool:
	if not _is_runtime_perk_choice_active(module_getter):
		return false
	if _tower_map_overlay_input_router.handle_runtime_perk_choice_preview_shortcut(
		event,
		owner,
		registry
	):
		_queue_redraw(owner)
		return true
	var overlay_input: Object = _get_overlay_input_controller(module_getter)
	if overlay_input != null and overlay_input.has_method("handle_input"):
		overlay_input.handle_input(event, owner, registry, module_getter, {})
	_queue_redraw(owner)
	_mark_handled(owner)
	return true


func _is_intro_or_warmup_blocking(module_getter: Callable, context: Dictionary) -> bool:
	var readiness: Object = _get_readiness_controller(module_getter)
	if readiness == null or not readiness.has_method("is_intro_or_warmup_blocking"):
		return true
	return bool(readiness.is_intro_or_warmup_blocking(
		module_getter,
		bool(context.get("battle_initialized", false)),
		bool(context.get("stage_landing_intro_started", false))
	))


func _is_stage_transition_loading_active(module_getter: Callable) -> bool:
	var match_event_driver: Object = _get_module(module_getter, "battle_scene_match_event_driver")
	return (
		match_event_driver != null
		and match_event_driver.has_method("is_stage_transition_loading_active")
		and bool(match_event_driver.is_stage_transition_loading_active())
	)


func _is_runtime_perk_choice_active(module_getter: Callable) -> bool:
	var modal_gate: Object = _get_module(module_getter, "battle_scene_modal_gate_controller")
	return (
		modal_gate != null
		and modal_gate.has_method("is_runtime_perk_choice_active")
		and bool(modal_gate.is_runtime_perk_choice_active(module_getter))
	)


func _get_readiness_controller(module_getter: Callable) -> Object:
	return _get_module(module_getter, "battle_scene_readiness_controller")


func _get_intro_input_controller(module_getter: Callable) -> Object:
	return _get_module(module_getter, "battle_scene_intro_input_controller")


func _get_overlay_input_controller(module_getter: Callable) -> Object:
	return _get_module(module_getter, "battle_scene_overlay_input_controller")


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var value: Variant = module_getter.call(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _queue_redraw(owner: Object) -> void:
	if owner == null:
		return
	if owner.has_method("request_battle_redraw"):
		owner.request_battle_redraw()
	elif owner.has_method("queue_redraw"):
		owner.queue_redraw()


func _mark_handled(owner: Object) -> void:
	if owner == null or not owner.has_method("get_viewport"):
		return
	var viewport: Viewport = owner.get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()
