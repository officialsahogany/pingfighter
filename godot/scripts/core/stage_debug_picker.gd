extends RefCounted

const GameplayLoopAudioCleanup := preload("res://scripts/audio/gameplay_loop_audio_cleanup.gd")
const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const StageBossVariantCatalog := preload(
	"res://scripts/stages/common/stage_boss_variant_catalog.gd"
)

const TowerAscentBossRegistry := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const FloorTitleCatalog := preload("res://scripts/tower_ascent/tower_ascent_floor_title_catalog.gd")
const NpcModel := preload("res://scripts/core/stage_debug_npc_model.gd")

# Compatibility entry IDs, not a second boss roster. Special floors contain
# multiple encounter slots but the debug route enters each stage only once.
const SPECIAL_STAGE_IDS := [10, 11, 12]
const ROW_HEIGHT := 20.0
const FLOOR_HEADER_HEIGHT := 20.0
const PANEL_PADDING := Vector2(28.0, 12.0)
const HEADER_HEIGHT := 112.0
const STAGE_RESET_MODULE_KEYS := [
	"status_effect_state",
	"weather_event_state",
	"stage_ball_spawn_intro",
	"stage1_pillar_background",
	"stage2_pillar_background",
	"stage3_pillar_background",
	"stage3_actor_renderer",
	"stage3_playfield_renderer",
	"stage4_pillar_background",
	"stage4_actor_renderer",
	"stage4_map_state",
	"stage4_temple_destruction_event",
	"stage4_moon_event",
	"stage4_bird_event",
	"stage4_brazier_monk_event",
	"stage4_ponk_skill_state",
	"stage4_ponk_boss_skill_hud_renderer",
	"stage4_ponk_gauge_hud_renderer",
	"stage5_hongryun_pillar_background",
	"stage5_hongryun_actor_renderer",
	"stage5_hongryun_pillar_scene_drawer",
	"stage5_hongryun_state",
	"stage5_hongryun_fire_machine_event",
	"stage5_hongryun_boss_skill_hud_renderer",
	"stage6_tetriser_pillar_background",
	"stage6_tetriser_actor_renderer",
	"stage6_tetriser_pillar_scene_drawer",
	"stage6_tetriser_state",
	"stage6_tetriser_boss_skill_hud_renderer",
	# stage7 보스/플레이필드 렌더러는 액터 렌더러가 자식으로 직접 생성·소유
	# 하며 actor.reset()이 위임 정리한다 — registry 키 조회는 standalone
	# 사본을 만들 뿐이라 목록에 넣지 않는다(필러 씬 드로어는 reset 없음).
	"stage7_akamu_pillar_background",
	"stage7_akamu_actor_renderer",
	"stage7_akamu_state",
	"stage7_akamu_boss_skill_hud_renderer",
	"stage8_minotaur_pillar_background",
	"stage8_minotaur_actor_renderer",
	"stage8_minotaur_pillar_scene_drawer",
	"stage8_minotaur_state",
	"stage8_minotaur_boss_skill_hud_renderer",
	"stage1_dalji_whip_skill_state",
	"stage1_dalji_spinning_top_skill_state",
	"stage1_dalji_boss_skill_cooldown_state",
	"stage1_gaksital_fan_throw_skill_state",
	"stage1_gaksital_fan_wind_skill_state",
	"stage1_gaksital_boss_skill_cooldown_state",
	"stage1_pododaejang_patrol_guards_skill_state",
	"stage1_pododaejang_arrest_rope_skill_state",
	"stage1_pododaejang_boss_skill_cooldown_state",
	"stage1_balloon_event",
	"stage2_boss_skill_state",
	"stage3_boss_skill_state",
	"stage2_monkey_banana_event",
]
const EFFECT_CLEAR_MODULE_KEYS := [
	"impact_effects",
	"ball_effects",
]

var open := false
var selected_index := 0
var character_runtime: Object = PlayerCharacterRuntime.new()
var floor_groups: Array[Dictionary] = []
var stage_options: Array[Dictionary] = []
var _entry_offsets: Array[float] = []
var _floor_offsets: Array[float] = []
var _content_height := 0.0
var _scroll_offset := 0.0
var selected_tab := 0
var selected_npc_index := 0
var question_expanded := true
var npc_rows: Array[Dictionary] = []
var _npc_model: Object = NpcModel.new()


func _init() -> void:
	_rebuild_model()
	_rebuild_npc_model()


func build_floor_groups(roster: Object = null) -> Array[Dictionary]:
	var source: Object = roster if roster != null else TowerAscentBossRegistry.new()
	var floors: Array = TowerAscentBossRegistry.FLOOR_BOSS_SLOTS.keys()
	for floor_number in TowerAscentBossRegistry.SPECIAL_FLOOR_ENCOUNTER_SLOTS:
		if floor_number in SPECIAL_STAGE_IDS:
			floors.append(floor_number)
	floors.sort()
	var groups: Array[Dictionary] = []
	for floor_number in floors:
		var entries: Array[Dictionary] = []
		var seen_routes: Dictionary = {}
		for slot in source.get_floor_slots(int(floor_number)):
			var stage_id: int = int(slot.get("stage", floor_number))
			var variant: String = str(slot.get("variant", ""))
			var route_key := "%d:%s" % [stage_id, variant]
			if seen_routes.has(route_key):
				continue
			seen_routes[route_key] = true
			entries.append({
				"id": stage_id,
				"variant": variant,
				"display_name": str(slot.get("display_name", "")),
				"implemented": str(slot.get("status", "")) == TowerAscentBossRegistry.STATUS_PORTED,
			})
		if not entries.is_empty():
			groups.append({
				"floor": int(floor_number),
				"title": FloorTitleCatalog.floor_title(int(floor_number)),
				"entries": entries,
			})
	return groups


func _rebuild_model() -> void:
	floor_groups = build_floor_groups()
	stage_options.clear()
	_entry_offsets.clear()
	_floor_offsets.clear()
	_content_height = 0.0
	_scroll_offset = 0.0
	for group in floor_groups:
		_floor_offsets.append(_content_height)
		_content_height += FLOOR_HEADER_HEIGHT
		for entry in group["entries"]:
			stage_options.append(entry)
			_entry_offsets.append(_content_height)
			_content_height += ROW_HEIGHT


func toggle(owner: Object = null) -> void:
	open = not open
	if open:
		_rebuild_model()
		_rebuild_npc_model()
		selected_index = _get_stage_index(_get_current_stage(owner), _get_current_boss_variant(owner))


func close() -> void:
	open = false


func is_open() -> bool:
	return open


func handle_input(event: InputEvent, owner: Object, registry: Object, view_size: Vector2) -> bool:
	if not open:
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		if _is_key(event, KEY_TAB) or _is_key(event, KEY_LEFT) or _is_key(event, KEY_RIGHT):
			selected_tab = 1 - selected_tab
			_scroll_offset = 0.0
			_rebuild_npc_model()
			return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for tab in range(2):
			if get_tab_rect(tab, view_size).has_point(event.position):
				selected_tab = tab
				_scroll_offset = 0.0
				_rebuild_npc_model()
				return true
	if selected_tab == 1:
		return _handle_npc_input(event, owner, registry, view_size)
	if event is InputEventKey:
		var key_event: InputEventKey = event
		if not key_event.pressed or key_event.echo:
			return true
		if _is_key(key_event, KEY_ESCAPE):
			close()
			return true
		if _is_key(key_event, KEY_ENTER) or _is_key(key_event, KEY_SPACE):
			_apply_selected_stage(owner, registry)
			return true
		if _is_key(key_event, KEY_D):
			_move_selection(1, 0)
			_ensure_selected_visible(view_size)
			return true
		if _is_key(key_event, KEY_A):
			_move_selection(-1, 0)
			_ensure_selected_visible(view_size)
			return true
		if _is_key(key_event, KEY_DOWN) or _is_key(key_event, KEY_S):
			_move_selection(0, 1)
			_ensure_selected_visible(view_size)
			return true
		if _is_key(key_event, KEY_UP) or _is_key(key_event, KEY_W):
			_move_selection(0, -1)
			_ensure_selected_visible(view_size)
			return true
		var digit_index: int = _digit_to_index(key_event)
		if digit_index >= 0:
			selected_index = digit_index
			_apply_selected_stage(owner, registry)
			return true
		return true

	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if not mouse_event.pressed:
			return true
		if mouse_event.button_index == MOUSE_BUTTON_RIGHT:
			close()
			return true
		if mouse_event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var direction := -1.0 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			_scroll_by(direction * ROW_HEIGHT * 3.0, view_size)
			return true
		if mouse_event.button_index != MOUSE_BUTTON_LEFT:
			return true
		var hit_index: int = _get_card_index_at(mouse_event.position, view_size)
		if hit_index >= 0:
			selected_index = hit_index
			_apply_selected_stage(owner, registry)
			return true
		if not _get_panel_rect(view_size).has_point(mouse_event.position):
			close()
		return true

	if event is InputEventMouseMotion:
		var hit_index: int = _get_card_index_at((event as InputEventMouseMotion).position, view_size)
		if hit_index >= 0:
			selected_index = hit_index
		return true

	return true


func draw(canvas: CanvasItem, owner: Object, view_size: Vector2) -> void:
	if canvas == null or not open:
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return

	var panel_rect: Rect2 = _get_panel_rect(view_size)
	canvas.draw_rect(Rect2(Vector2.ZERO, view_size), Color(0.0, 0.0, 0.0, 0.48))
	canvas.draw_rect(panel_rect, Color(0.035, 0.045, 0.070, 0.97))
	canvas.draw_rect(panel_rect, Color(0.35, 0.78, 1.0, 0.88), false, 2.0)

	canvas.draw_string(font, panel_rect.position + Vector2(22.0, 32.0), "F5 디버그 스테이지 선택", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 22, Color(0.88, 0.97, 1.0))
	var current_stage: int = _get_current_stage(owner)
	var current_boss_variant: String = _get_current_boss_variant(owner)
	var info := "현재 스테이지 %d  /  Tab·←→ 탭, ↑↓ 선택, Enter 진입, Esc 취소" % current_stage
	canvas.draw_string(font, panel_rect.position + Vector2(22.0, 58.0), info, HORIZONTAL_ALIGNMENT_LEFT, panel_rect.size.x - 44.0, 13, Color(0.72, 0.80, 0.88))
	for tab in range(2):
		var tab_rect := get_tab_rect(tab, view_size)
		canvas.draw_rect(tab_rect, Color(0.15, 0.32, 0.42) if selected_tab == tab else Color(0.08, 0.12, 0.18))
		canvas.draw_rect(tab_rect, Color(0.5, 0.75, 0.9), false, 1.0)
		canvas.draw_string(font, tab_rect.position + Vector2(0, 21), "전투 노드" if tab == 0 else "NPC 노드", HORIZONTAL_ALIGNMENT_CENTER, tab_rect.size.x, 16)
	if selected_tab == 1:
		_draw_npc_rows(canvas, font, view_size)
		return

	var list_rect := _get_list_rect(panel_rect)
	for group_index in range(floor_groups.size()):
		var group: Dictionary = floor_groups[group_index]
		var header_y := list_rect.position.y + _floor_offsets[group_index] - _scroll_offset
		if header_y < list_rect.position.y or header_y + FLOOR_HEADER_HEIGHT > list_rect.end.y:
			continue
		var label := "%s · %s" % [FloorTitleCatalog.floor_label(int(group["floor"])), group["title"]]
		canvas.draw_string(font, Vector2(list_rect.position.x, header_y + 15.0), label, HORIZONTAL_ALIGNMENT_LEFT, list_rect.size.x, 15, Color(0.72, 0.80, 0.88))

	for index in range(stage_options.size()):
		var option: Dictionary = stage_options[index]
		var card_rect := _get_card_rect(index, panel_rect)
		if not list_rect.encloses(card_rect):
			continue
		_draw_card(
			canvas,
			font,
			card_rect,
			option,
			index == selected_index,
			_is_current_option(option, current_stage, current_boss_variant)
		)

	var foot := "%d / %d  ·  ↑↓ · 휠 스크롤" % [selected_index + 1, stage_options.size()]
	canvas.draw_string(font, panel_rect.position + Vector2(22.0, panel_rect.size.y - 18.0), foot, HORIZONTAL_ALIGNMENT_LEFT, panel_rect.size.x - 44.0, 12, Color(0.58, 0.66, 0.74))


func _draw_card(canvas: CanvasItem, font: Font, rect: Rect2, option: Dictionary, selected: bool, is_current: bool) -> void:
	var stage_id: int = int(option.get("id", 1))
	var implemented: bool = bool(option.get("implemented", false))
	var base := Color(0.10, 0.13, 0.18, 0.96)
	var border := Color(0.24, 0.34, 0.46, 0.82)
	if implemented:
		base = Color(0.10, 0.18, 0.15, 0.96)
		border = Color(0.25, 0.68, 0.52, 0.82)
	if is_current:
		base = base.lerp(Color(0.22, 0.24, 0.12, 1.0), 0.45)
		border = Color(1.0, 0.83, 0.28, 0.95)
	if selected:
		base = base.lerp(Color(0.18, 0.32, 0.42, 1.0), 0.65)
		border = Color(0.80, 0.95, 1.0, 1.0)

	canvas.draw_rect(rect, base)
	canvas.draw_rect(rect, border, false, 2.0 if selected else 1.0)

	var num_text := "%02d" % stage_id
	canvas.draw_string(font, rect.position + Vector2(12.0, 16.0), num_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(1.0, 0.86, 0.38))
	var desc_color := Color(0.66, 0.78, 0.88) if implemented else Color(0.62, 0.65, 0.70)
	canvas.draw_string(font, rect.position + Vector2(52.0, 15.0), str(option.get("display_name", "")), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 64.0, 15, desc_color)


func _apply_selected_stage(owner: Object, registry: Object) -> void:
	if owner == null:
		return
	var flow := _get_instance(registry, "tower_ascent_flow_owner")
	if flow != null and flow.has_method("debug_close_npc_node"):
		flow.debug_close_npc_node()
	var selected_option: Dictionary = stage_options[selected_index]
	var stage_id: int = int(selected_option.get("id", 1))
	var stage1_boss_variant: String = _get_option_stage1_boss_variant(selected_option)
	owner.set("current_stage", stage_id)
	owner.set("stage1_boss_variant", stage1_boss_variant if stage_id == 1 else "dalji")
	if stage_id in [2, 3, 4, 5]:
		owner.set("stage_boss_variant", str(selected_option.get("variant", "")))
	_apply_boss_identity(owner, registry, stage_id, str(selected_option.get("variant", "")))
	_sync_selection_state(owner, stage_id, stage1_boss_variant)
	_reset_runtime_for_stage(owner, registry, stage_id)
	close()
	if owner.has_method("queue_redraw"):
		owner.queue_redraw()


# 자연 전환은 begin_tower_boss_transition 에서 encounter 정체성을 적용해 보스 패들 폭·
# 히트박스를 카탈로그 boss_paddle_scale 로 다시 놓는다. 보존형 리셋(reset_for_continue)
# 은 보스 치수도 보존하므로 F5 도 같은 매핑을 밟아야 이전 보스(거미각시 130×52)의
# 충돌 크기가 새 보스(지굴왕 100×40)에 남지 않는다. 변형 owner 필드도 같은 정본으로
# 정규화된다.
func _apply_boss_identity(owner: Object, registry: Object, stage_id: int, variant: String) -> void:
	var event_driver: Object = _get_instance(registry, "battle_scene_match_event_driver")
	if event_driver != null and event_driver.has_method("apply_tower_encounter_identity"):
		event_driver.apply_tower_encounter_identity(owner, {"stage": stage_id, "variant": variant})


func _reset_runtime_for_stage(owner: Object, registry: Object, stage_id: int) -> void:
	if registry == null:
		return
	_reset_match_runtime(owner, registry)
	_stop_and_restart_stage_audio(registry, stage_id)
	_clear_transient_effects(registry)
	_reset_stage_modules(registry)
	_sync_stage_boss_variant_states(owner, registry)
	_configure_ember_battle(owner, registry)
	_prewarm_selected_stage_modules(owner, registry, stage_id)
	_mark_debug_combat_override(registry)

	var commando_weapon_controller: Object = _get_instance(registry, "commando_weapon_controller")
	if commando_weapon_controller != null and commando_weapon_controller.has_method("prepare_stage_start"):
		commando_weapon_controller.prepare_stage_start(stage_id, true)
	var result_screen: Object = _get_instance(registry, "stage_clear_result_screen")
	if result_screen != null and result_screen.has_method("prepare_stage_start"):
		result_screen.prepare_stage_start(owner, registry, stage_id)

	if owner != null:
		owner.set("weather_type", "")
		owner.set("weather_event_active", false)
		owner.set("weather_event_context", {})

	var ball_physics: Object = _get_instance(registry, "ball_physics")
	if ball_physics != null and ball_physics.has_method("configure_context"):
		ball_physics.configure_context(
			stage_id,
			str(_safe_owner_get(owner, "ai_mode", "champion")),
			bool(_safe_owner_get(owner, "arena_mode_enabled", false)),
			str(_safe_owner_get(owner, "weather_type", ""))
		)

	var update_driver: Object = _get_instance(registry, "battle_scene_update_driver")
	if update_driver != null and update_driver.has_method("reset_ball"):
		update_driver.reset_ball(owner, registry)


# 매치 리셋(reset_for_continue → match_score_state.reset)은 불씨 모드를 끈다. 자연
# 전환은 로딩 스텝 2 에서 리셋 직후 tower_ascent_flow_owner.configure_ember_battle 로
# 다시 켜지만 F5 직접 진입은 그 스텝을 밟지 않아 런 중에도 옛 7점제(0:0 시작)로
# 떨어지고, ember_mode 스테이크에 매달린 상단 정보 띠(금화·무혼·불씨)가 통째로
# 사라졌다. 런이 시작된 상태면 같은 계약으로 현재 노드의 보스 불씨를 다시 건다;
# 런이 없으면(연습·온라인) configure 가 false 를 돌려 7점제 그대로다.
func _configure_ember_battle(owner: Object, registry: Object) -> void:
	var tower_flow: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if tower_flow != null and tower_flow.has_method("configure_ember_battle"):
		tower_flow.configure_ember_battle(registry, owner)


# F5 직접 진입은 런의 현재 노드와 무관한 전투를 화면에 올린다. 그 전투를 실 슬롯에
# 체크포인트하면 같은 층은 그래프 보스로 기록되고 다른 층은 combat_encounter 검증
# 실패로 "저장 실패" 모달이 뜬다(지굴왕 라이브 로그) — 게이트에 디버그 오버라이드를
# 표시해 자연 전환(begin_entry)까지 저장 대기를 무장하지 않게 한다.
func _mark_debug_combat_override(registry: Object) -> void:
	var tower_flow: Object = _get_instance(registry, "tower_ascent_flow_owner")
	if tower_flow == null:
		return
	var checkpoint_gate: Variant = tower_flow.get("combat_checkpoint_gate")
	if typeof(checkpoint_gate) != TYPE_OBJECT or checkpoint_gate == null:
		return
	if checkpoint_gate.has_method("mark_debug_combat_override"):
		checkpoint_gate.mark_debug_combat_override()


# F5 는 "보스만 바꾸기" 용도(사용자 결정 2026-09-14): 자연 전환과 같은 매치 전용
# 리셋(점수·라운드·스테이지 상태·공)만 하고 무공/퍽 레벨·스타포인트·아이템·장비·
# 신화·패들 배율은 보존한다. reset_game 은 새 매치 시작 리셋이라 전부 지운다.
# reset_for_continue 는 배터리 영수증·신화 스테이지 진급 알림 같은 "다음 층 진입"
# 부수효과가 없는 match-only 리셋이라 디버그 전환에 맞는다.
func _reset_match_runtime(owner: Object, registry: Object) -> void:
	var match_flow_driver: Object = _get_instance(registry, "battle_scene_match_flow_driver")
	if match_flow_driver != null and match_flow_driver.has_method("reset_for_continue"):
		match_flow_driver.reset_for_continue(owner, registry, Callable(), Callable())
		return
	if match_flow_driver != null and match_flow_driver.has_method("reset_game"):
		match_flow_driver.reset_game(owner, registry, Callable(), Callable())
		return

	var score_state: Object = _get_instance(registry, "match_score_state")
	if score_state != null and score_state.has_method("reset"):
		score_state.reset()
	var scoreboard_state: Object = _get_instance(registry, "scoreboard_state")
	if scoreboard_state != null and scoreboard_state.has_method("reset"):
		scoreboard_state.reset()
	var round_state: Object = _get_instance(registry, "round_flow_state")
	if round_state != null and round_state.has_method("reset_game"):
		round_state.reset_game()
	# 정상 match-flow 리셋은 프리배틀 인트로(영상 host·modal gate)를 함께
	# 정리하지만, driver 없는 fallback은 그 정리가 빠져 활성 영상 host가
	# 남은 채 새 스테이지 BGM이 겹칠 수 있다 — fallback 전용으로만 정리
	# (driver 경로에서는 중복 reset하지 않는다).
	var prebattle_presentation: Object = _get_instance(registry, "stage7_akamu_prebattle_presentation")
	if prebattle_presentation != null and prebattle_presentation.has_method("reset"):
		prebattle_presentation.reset()
	# 정상 match-flow 리셋은 프리배틀 인트로(영상 host·modal gate)를 함께
	# 정리하지만, driver 없는 fallback은 그 정리가 빠져 활성 영상 host가
	# 남은 채 새 스테이지 BGM이 겹칠 수 있다 — fallback 전용으로만 정리
	# (driver 경로에서는 중복 reset하지 않는다).



# 스테이지 2/3 변형 보스 스킬 상태는 update() 에서만 owner 의 stage_boss_variant 를
# 읽어 active_variant 를 고른다. 공 생성 인트로 동안 update 가 돌지 않으므로 리셋
# 직후 한 번 동기화하지 않으면 이전 변형이 인트로 내내 그려진다(전환 드라이버의
# _sync_stage_boss_variant_states 와 동일 계약).
func _sync_stage_boss_variant_states(owner: Object, registry: Object) -> void:
	var context := {
		"current_stage": _get_current_stage(owner),
		"stage_boss_variant": str(_safe_owner_get(owner, "stage_boss_variant", "")),
	}
	for key in ["stage2_boss_skill_state", "stage3_boss_skill_state"]:
		var state: Object = _get_instance(registry, str(key))
		if state != null and state.has_method("sync_variant_for_stage_entry"):
			state.sync_variant_for_stage_entry(context)


func _stop_and_restart_stage_audio(registry: Object, stage_id: int) -> void:
	var audio: Object = _get_instance(registry, "game_audio")
	if audio == null:
		return
	GameplayLoopAudioCleanup.stop_all(audio)
	if audio.has_method("stop_bgm"):
		audio.stop_bgm()
	if audio.has_method("play_stage_bgm"):
		audio.play_stage_bgm(stage_id)


func _clear_transient_effects(registry: Object) -> void:
	for key in EFFECT_CLEAR_MODULE_KEYS:
		var effect_module: Object = _get_instance(registry, str(key))
		if effect_module != null and effect_module.has_method("clear_all"):
			effect_module.clear_all()


func _reset_stage_modules(registry: Object) -> void:
	for key in STAGE_RESET_MODULE_KEYS:
		var stage_module: Object = _get_instance(registry, str(key))
		if stage_module != null and stage_module.has_method("reset"):
			stage_module.reset()


func _prewarm_selected_stage_modules(owner: Object, registry: Object, stage_id: int) -> void:
	_prewarm_active_item_runtime(registry)
	if stage_id == 1:
		_prewarm_stage1_selected_modules(owner, registry)
		return
	if stage_id == 3:
		# F5 skips the normal stage-entry warmup. Prepare the actor-owned floor,
		# variant presentation and HUD before the first visible Stage 3 frame.
		for key in ["stage3_pillar_background", "stage3_actor_renderer", "stage3_boss_skill_hud_renderer"]:
			var stage_module: Object = _get_instance(registry, str(key))
			if stage_module != null and stage_module.has_method("prewarm_assets"):
				stage_module.prewarm_assets()
		return
	if stage_id == 5:
		_prewarm_stage5_selected_modules(owner, registry)
		return
	if stage_id == 6:
		_prewarm_stage6_selected_modules(owner, registry)
		return
	if stage_id == 7:
		_prewarm_stage7_akamu_selected_modules(owner, registry)
		return
	if stage_id == 8:
		_prewarm_stage8_minotaur_selected_modules(owner, registry)
		return
	if stage_id == 4:
		_prewarm_stage4_selected_modules(registry)
		return
	if stage_id != 2:
		return
	for key in [
		"stage2_pillar_background",
		"stage2_actor_renderer",
		"stage2_boss_skill_hud_renderer",
		"stage2_monkey_banana_event",
	]:
		var stage_module: Object = _get_instance(registry, str(key))
		if stage_module != null and stage_module.has_method("prewarm_assets"):
			stage_module.prewarm_assets()


func _prewarm_active_item_runtime(registry: Object) -> void:
	var active_item_runtime: Object = _get_instance(registry, "active_item_runtime")
	var active_item_hud_visuals: Object = _get_instance(registry, "active_item_hud_visuals")
	if active_item_runtime != null and active_item_runtime.has_method("prewarm_assets"):
		active_item_runtime.prewarm_assets(active_item_hud_visuals)
	elif active_item_hud_visuals != null and active_item_hud_visuals.has_method("prewarm_catalog_icons"):
		active_item_hud_visuals.prewarm_catalog_icons()


func _prewarm_stage1_selected_modules(owner: Object, registry: Object) -> void:
	var stage1_boss_variant: String = _get_stage1_boss_variant(owner)
	var stage_background: Object = _get_instance(registry, "stage1_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	var module_getter := Callable(registry, "get_instance") if registry != null and registry.has_method("get_instance") else Callable()
	var pillar_scene_drawer: Object = _get_instance(registry, "stage1_pillar_scene_drawer")
	if pillar_scene_drawer != null and pillar_scene_drawer.has_method("prewarm_assets") and module_getter.is_valid():
		pillar_scene_drawer.prewarm_assets(module_getter, _get_selected_character_type(owner), stage1_boss_variant)
	var keys: Array[String] = ["stage1_balloon_event"]
	var skill_hud_key: String = _get_stage1_boss_skill_hud_key(stage1_boss_variant)
	if skill_hud_key != "":
		keys.append(skill_hud_key)
	for key in keys:
		var stage_module: Object = _get_instance(registry, str(key))
		if stage_module != null and stage_module.has_method("prewarm_assets"):
			stage_module.prewarm_assets()


func _prewarm_stage4_selected_modules(registry: Object) -> void:
	# 퐁크 렌더러는 draw 에서 자체 지연 로드하지만 우레/비연 렌더러는 액터
	# 렌더러 프리웜 스텝(6·7)에서만 텍스처·FX 호스트를 만든다. 정상 스테이지
	# 전환은 부트 프리웜 컨트롤러가 이를 밟지만 F5 직접 진입은 그 경로를
	# 건너뛰어 보스와 스킬 이펙트가 통째로 비어 보였다 — 부트 컨트롤러의
	# stage4 런타임 목록과 같은 모듈을 여기서 동기 프리웜한다.
	for key in [
		"stage4_pillar_background",
		"stage4_actor_renderer",
		"stage4_ponk_gauge_hud_renderer",
		"stage4_bird_event",
		"stage4_brazier_monk_event",
		"stage4_moon_event",
		"stage4_ponk_skill_state",
		"stage4_ponk_boss_skill_hud_renderer",
	]:
		var stage_module: Object = _get_instance(registry, str(key))
		if stage_module != null and stage_module.has_method("prewarm_assets"):
			stage_module.prewarm_assets()


func _prewarm_stage5_selected_modules(owner: Object, registry: Object) -> void:
	var stage_background: Object = _get_instance(registry, "stage5_hongryun_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	var module_getter := Callable(registry, "get_instance") if registry != null and registry.has_method("get_instance") else Callable()
	var actor_renderer: Object = _get_instance(registry, "stage5_hongryun_actor_renderer")
	if actor_renderer != null and actor_renderer.has_method("prewarm_assets"):
		actor_renderer.prewarm_assets()
	var pillar_scene_drawer: Object = _get_instance(registry, "stage5_hongryun_pillar_scene_drawer")
	if pillar_scene_drawer != null and pillar_scene_drawer.has_method("prewarm_assets") and module_getter.is_valid():
		pillar_scene_drawer.prewarm_assets(module_getter, _get_selected_character_type(owner))
	var skill_hud: Object = _get_instance(registry, "stage5_hongryun_boss_skill_hud_renderer")
	if skill_hud != null and skill_hud.has_method("prewarm_assets"):
		skill_hud.prewarm_assets()


func _prewarm_stage6_selected_modules(owner: Object, registry: Object) -> void:
	var stage_background: Object = _get_instance(registry, "stage6_tetriser_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	var module_getter := Callable(registry, "get_instance") if registry != null and registry.has_method("get_instance") else Callable()
	var actor_renderer: Object = _get_instance(registry, "stage6_tetriser_actor_renderer")
	if actor_renderer != null and actor_renderer.has_method("prewarm_assets"):
		actor_renderer.prewarm_assets()
	var pillar_scene_drawer: Object = _get_instance(registry, "stage6_tetriser_pillar_scene_drawer")
	if pillar_scene_drawer != null and pillar_scene_drawer.has_method("prewarm_assets") and module_getter.is_valid():
		pillar_scene_drawer.prewarm_assets(module_getter, _get_selected_character_type(owner))
	var skill_hud: Object = _get_instance(registry, "stage6_tetriser_boss_skill_hud_renderer")
	if skill_hud != null and skill_hud.has_method("prewarm_assets"):
		skill_hud.prewarm_assets()


func _prewarm_stage7_akamu_selected_modules(owner: Object, registry: Object) -> void:
	# 프리배틀 인트로 영상 프리웜은 스테이지 진입 lifecycle(부트/로딩 게이트가
	# is_video_thread_load_in_flight를 대기)이 소유한다 — 디버그 피커는
	# 렌더 모듈 프리웜만 담당.
	var stage_background: Object = _get_instance(registry, "stage7_akamu_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	var actor_renderer: Object = _get_instance(registry, "stage7_akamu_actor_renderer")
	if actor_renderer != null and actor_renderer.has_method("prewarm_assets"):
		actor_renderer.prewarm_assets()
	var module_getter := Callable(registry, "get_instance") if registry != null and registry.has_method("get_instance") else Callable()
	var pillar_scene_drawer: Object = _get_instance(registry, "stage7_akamu_pillar_scene_drawer")
	if pillar_scene_drawer != null and pillar_scene_drawer.has_method("prewarm_assets") and module_getter.is_valid():
		pillar_scene_drawer.prewarm_assets(module_getter, _get_selected_character_type(owner))
	var skill_hud: Object = _get_instance(registry, "stage7_akamu_boss_skill_hud_renderer")
	if skill_hud != null and skill_hud.has_method("prewarm_assets"):
		skill_hud.prewarm_assets()


func _prewarm_stage8_minotaur_selected_modules(owner: Object, registry: Object) -> void:
	# Stage 8 미노타우로스 has no prebattle cinematic; plays BGM normally.
	var stage_background: Object = _get_instance(registry, "stage8_minotaur_pillar_background")
	if stage_background != null and stage_background.has_method("prewarm_assets"):
		stage_background.prewarm_assets()
	var module_getter := Callable(registry, "get_instance") if registry != null and registry.has_method("get_instance") else Callable()
	var actor_renderer: Object = _get_instance(registry, "stage8_minotaur_actor_renderer")
	if actor_renderer != null and actor_renderer.has_method("prewarm_assets"):
		actor_renderer.prewarm_assets()
	var pillar_scene_drawer: Object = _get_instance(registry, "stage8_minotaur_pillar_scene_drawer")
	if pillar_scene_drawer != null and pillar_scene_drawer.has_method("prewarm_assets") and module_getter.is_valid():
		pillar_scene_drawer.prewarm_assets(module_getter, _get_selected_character_type(owner))
	var skill_hud: Object = _get_instance(registry, "stage8_minotaur_boss_skill_hud_renderer")
	if skill_hud != null and skill_hud.has_method("prewarm_assets"):
		skill_hud.prewarm_assets()


func _sync_selection_state(owner: Object, stage_id: int, stage1_boss_variant: String = "dalji") -> void:
	if owner == null or not owner.has_method("get_node_or_null"):
		return
	var selection_state: Object = owner.get_node_or_null("/root/GameSelectionState")
	if selection_state != null and selection_state.has_method("set_stage"):
		selection_state.set_stage(stage_id, stage1_boss_variant if stage_id == 1 else "dalji", stage_id == 1)
		if stage_id in [2, 3, 4, 5] and selection_state.has_method("set_stage_boss_variant"):
			selection_state.set_stage_boss_variant(str(_safe_owner_get(owner, "stage_boss_variant", "")))


func _move_selection(dx: int, dy: int) -> void:
	selected_index = wrapi(selected_index + dx + dy, 0, stage_options.size())


func _digit_to_index(key_event: InputEventKey) -> int:
	for stage_id in range(1, 10):
		if _is_key(key_event, KEY_1 + stage_id - 1):
			return _find_stage_index(stage_id)
	if _is_key(key_event, KEY_0):
		return _find_stage_index(10)
	return -1


func _find_stage_index(stage_id: int) -> int:
	return _find_stage_variant_index(stage_id, "dalji")


func _find_stage_variant_index(stage_id: int, boss_variant: String = "dalji") -> int:
	for index in range(stage_options.size()):
		var option: Dictionary = stage_options[index]
		if (
			int(option.get("id", 1)) == stage_id
			and (
				not StageBossVariantCatalog.DEFAULT_VARIANT_BY_STAGE.has(stage_id)
				or str(option.get("variant", "")) == StageBossVariantCatalog.normalize_variant(stage_id, boss_variant)
			)
		):
			return index
	return -1


func _get_panel_rect(view_size: Vector2) -> Rect2:
	var content_height := float(npc_rows.size()) * 34.0 if selected_tab == 1 else _content_height
	var panel_size := Vector2(
		minf(690.0, view_size.x - 24.0),
		minf(content_height + PANEL_PADDING.y * 2.0 + HEADER_HEIGHT + 30.0, view_size.y - 24.0)
	)
	var pos := (view_size - panel_size) * 0.5
	return Rect2(Vector2(max(pos.x, 12.0), max(pos.y, 12.0)), panel_size)


func _get_list_rect(panel_rect: Rect2) -> Rect2:
	return Rect2(
		panel_rect.position + Vector2(PANEL_PADDING.x, PANEL_PADDING.y + HEADER_HEIGHT),
		panel_rect.size - PANEL_PADDING * 2.0 - Vector2(0.0, HEADER_HEIGHT + 30.0)
	)


func _get_card_rect(index: int, panel_rect: Rect2) -> Rect2:
	var list_rect := _get_list_rect(panel_rect)
	return Rect2(
		list_rect.position + Vector2(16.0, _entry_offsets[index] - _scroll_offset),
		Vector2(list_rect.size.x - 16.0, ROW_HEIGHT - 1.0)
	)


func _get_card_index_at(position: Vector2, view_size: Vector2) -> int:
	var panel_rect: Rect2 = _get_panel_rect(view_size)
	var list_rect := _get_list_rect(panel_rect)
	for index in range(stage_options.size()):
		var card_rect := _get_card_rect(index, panel_rect)
		if list_rect.encloses(card_rect) and card_rect.has_point(position):
			return index
	return -1


func _scroll_by(amount: float, view_size: Vector2) -> void:
	var list_rect := _get_list_rect(_get_panel_rect(view_size))
	_scroll_offset = clampf(_scroll_offset + amount, 0.0, maxf(0.0, _content_height - list_rect.size.y))


func _ensure_selected_visible(view_size: Vector2) -> void:
	var list_rect := _get_list_rect(_get_panel_rect(view_size))
	var top: float = _entry_offsets[selected_index]
	if top < _scroll_offset:
		_scroll_offset = top
	elif top + ROW_HEIGHT > _scroll_offset + list_rect.size.y:
		_scroll_offset = top + ROW_HEIGHT - list_rect.size.y
	_scroll_by(0.0, view_size)


func _get_stage_index(stage_id: int, stage1_boss_variant: String = "dalji") -> int:
	var found_index: int = _find_stage_variant_index(stage_id, stage1_boss_variant)
	return found_index if found_index >= 0 else 0


func _get_current_stage(owner: Object) -> int:
	return int(_safe_owner_get(owner, "current_stage", 1))


func _get_stage1_boss_variant(owner: Object) -> String:
	return _normalize_stage1_boss_variant(str(_safe_owner_get(owner, "stage1_boss_variant", "dalji")))


func _get_current_boss_variant(owner: Object) -> String:
	if _get_current_stage(owner) == 1:
		return _get_stage1_boss_variant(owner)
	return StageBossVariantCatalog.normalize_variant(
		_get_current_stage(owner), _safe_owner_get(owner, "stage_boss_variant", "")
	)


func _get_option_stage1_boss_variant(option: Dictionary) -> String:
	return _normalize_stage1_boss_variant(str(option.get("variant", "dalji")))


func _normalize_stage1_boss_variant(value: String) -> String:
	return StageBossVariantCatalog.normalize_variant(1, value)


func _get_stage1_boss_skill_hud_key(stage1_boss_variant: String) -> String:
	match _normalize_stage1_boss_variant(stage1_boss_variant):
		"gaksi":
			return "stage1_gaksital_boss_skill_hud_renderer"
		"podo":
			return "stage1_pododaejang_boss_skill_hud_renderer"
		"dalji":
			return "stage1_dalji_boss_skill_hud_renderer"
	return ""


func _is_current_option(option: Dictionary, current_stage: int, current_boss_variant: String) -> bool:
	var stage_id: int = int(option.get("id", 1))
	if stage_id != current_stage:
		return false
	if not StageBossVariantCatalog.DEFAULT_VARIANT_BY_STAGE.has(stage_id):
		return true
	return str(option.get("variant", "")) == StageBossVariantCatalog.normalize_variant(stage_id, current_boss_variant)


func _get_selected_character_type(owner: Object) -> String:
	var normalized: String = character_runtime.normalize(_safe_owner_get(owner, "selected_character_type", PlayerCharacterRuntime.SMASHER))
	if normalized == PlayerCharacterRuntime.COMMANDO:
		return PlayerCharacterRuntime.COMMANDO
	if normalized == PlayerCharacterRuntime.VIPER:
		return PlayerCharacterRuntime.VIPER
	return PlayerCharacterRuntime.SMASHER


func _safe_owner_get(owner: Object, key: String, fallback: Variant) -> Variant:
	if owner == null:
		return fallback
	var value: Variant = owner.get(key)
	return fallback if value == null else value


func _is_key(key_event: InputEventKey, keycode: int) -> bool:
	return key_event.keycode == keycode or key_event.physical_keycode == keycode


func get_tab_rect(tab: int, view_size: Vector2) -> Rect2:
	var panel := _get_panel_rect(view_size)
	return Rect2(panel.position + Vector2(22.0 + float(tab) * 180.0, 72.0), Vector2(170.0, 30.0))


func _rebuild_npc_model() -> void:
	npc_rows = _npc_model.build_rows(question_expanded)
	selected_npc_index = clampi(selected_npc_index, 0, maxi(0, npc_rows.size() - 1))


func get_npc_row_rect(index: int, view_size: Vector2) -> Rect2:
	var list := _get_list_rect(_get_panel_rect(view_size))
	return Rect2(list.position + Vector2(0.0, float(index) * 34.0 - _scroll_offset), Vector2(list.size.x, 30.0))


func _handle_npc_input(event: InputEvent, owner: Object, registry: Object, view_size: Vector2) -> bool:
	if event is InputEventKey and event.pressed and not event.echo:
		if _is_key(event, KEY_ESCAPE):
			close()
		elif _is_key(event, KEY_ENTER) or _is_key(event, KEY_SPACE):
			_apply_selected_npc(owner, registry)
		elif _is_key(event, KEY_DOWN) or _is_key(event, KEY_S):
			selected_npc_index = wrapi(selected_npc_index + 1, 0, npc_rows.size())
		elif _is_key(event, KEY_UP) or _is_key(event, KEY_W):
			selected_npc_index = wrapi(selected_npc_index - 1, 0, npc_rows.size())
		var list := _get_list_rect(_get_panel_rect(view_size))
		_scroll_offset = clampf(_scroll_offset, float(selected_npc_index + 1) * 34.0 - list.size.y, float(selected_npc_index) * 34.0)
		_scroll_offset = maxf(0.0, _scroll_offset)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			close()
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var list := _get_list_rect(_get_panel_rect(view_size))
			_scroll_offset = clampf(_scroll_offset + (-68.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 68.0), 0.0, maxf(0.0, float(npc_rows.size()) * 34.0 - list.size.y))
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var list := _get_list_rect(_get_panel_rect(view_size))
			for index in range(npc_rows.size()):
				var rect := get_npc_row_rect(index, view_size)
				if list.encloses(rect) and rect.has_point(event.position):
					selected_npc_index = index
					_apply_selected_npc(owner, registry)
					return true
			if not _get_panel_rect(view_size).has_point(event.position):
				close()
	return true


func _apply_selected_npc(owner: Object, registry: Object) -> void:
	var row: Dictionary = npc_rows[selected_npc_index]
	if str(row["kind"]) == "question":
		question_expanded = not question_expanded
		_rebuild_npc_model()
		return
	if bool(row.get("group", false)):
		return
	var flow := _get_instance(registry, "tower_ascent_flow_owner")
	if flow != null and flow.debug_open_npc_node(str(row["kind"]), str(row.get("event_id", "")), owner, registry):
		close()


func _draw_npc_rows(canvas: CanvasItem, font: Font, view_size: Vector2) -> void:
	var list := _get_list_rect(_get_panel_rect(view_size))
	for index in range(npc_rows.size()):
		var rect := get_npc_row_rect(index, view_size)
		if not list.encloses(rect):
			continue
		canvas.draw_rect(rect, Color(0.14, 0.28, 0.36) if index == selected_npc_index else Color(0.08, 0.12, 0.17))
		canvas.draw_string(font, rect.position + Vector2(12, 21), str(npc_rows[index]["display_name"]), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 24.0, 16)


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	var value: Variant = registry.get_instance(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null
