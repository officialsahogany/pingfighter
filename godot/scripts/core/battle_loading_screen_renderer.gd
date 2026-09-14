extends RefCounted

const Diagnostic := preload("res://scripts/core/stutter_g_loading_diagnostics.gd")

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")
const LoadingCameoHost := preload("res://scripts/core/loading_cameo_host.gd")
const LoadingInkHazeHost := preload("res://scripts/core/loading_ink_haze_host.gd")
const LoadingTipSandHost := preload("res://scripts/core/loading_tip_sand_host.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const BattleLoadingTips := preload("res://scripts/core/battle_loading_tips.gd")
const BattleLoadingRuleModeResolver := preload("res://scripts/core/battle_loading_rule_mode_resolver.gd")
const BattleSceneConfig := preload("res://scripts/core/battle_scene_config.gd")

const LEGACY_STAINED_GLASS_HOST_NODE_NAME := "BattleLoadingStainedGlassHost"
const GUARDIAN_TIP_SHOWN_META := &"battle_loading_guardian_tip_shown"
const MIN_LOADING_VISIBLE_SECONDS := 0.6
const FINAL_FADE_SECONDS := 0.2
const LOADING_FONT_PATHS := [
	"res://assets/fonts/NanumSquareB.ttf",
	"res://assets/fonts/PFStardust.ttf",
	"res://assets/fonts/NeoDunggeunmoPro.ttf",
]

var loading_font: Font = null
var loading_cameo_host: Node2D = null
var _loading_cameo_owner: Node = null
var loading_ink_haze_host: Node2D = null
var _loading_ink_haze_owner: Node = null
var loading_tip_sand_host: Node2D = null
var _loading_tip_sand_owner: Node = null
var _visible_started_msec: int = -1
var _completion_fade_started_msec: int = -1
var _legacy_host_sweep_done := false
var _tip_start_slot: int = -1
var _ink_haze_prewarm_cursor: int = 0
var _ink_haze_prewarm_finished := false
var _cameo_prewarm_finished := false
var _asset_prewarm_step_index := 0
var _first_loading_draw_recorded := false


func build_snapshot(owner: Object, module_getter: Callable, context: Dictionary = {}) -> Dictionary:
	var battle_initialized := bool(context.get("battle_initialized", false))
	var stage_landing_intro_started := bool(context.get("stage_landing_intro_started", false))
	var warmup_finished := _is_warmup_finished(module_getter)
	var progress := _resolve_progress(module_getter, warmup_finished, battle_initialized, stage_landing_intro_started)
	if context.has("loading_progress"):
		progress = clampf(float(context.get("loading_progress", progress)), 0.0, 1.0)
	var score: Object = _get_module(module_getter, "match_score_state")
	# Resolve the rule copy up front: the score state only learns its ember goal
	# at transition step 2, and the online route never configures one.
	var ember_mode := BattleLoadingRuleModeResolver.resolve_from_owner(owner, score)
	var ember: Object = _get_module(module_getter, "ember_run_life_state") if ember_mode else null
	return {
		"title": LanguageSettings.translate_text(str(context.get("loading_title", "스테이지 진입 준비 중"))),
		"subtitle": LanguageSettings.translate_text(str(context.get("loading_subtitle", _build_subtitle(owner)))),
		"status": LanguageSettings.translate_text(str(context.get(
			"loading_status",
			_resolve_status_text(module_getter, warmup_finished, battle_initialized, stage_landing_intro_started)
		))),
		"progress": progress,
		"tip_tier": _resolve_tip_tier(owner),
		"tip_character": _resolve_tip_character(owner),
		"tip_grip_style": _resolve_tip_grip_style(owner),
		"ember_mode": ember_mode,
		"ember_intro": ember != null and bool(ember.first_battle_intro),
	}


func draw(
	canvas: CanvasItem,
	owner: Object,
	module_getter: Callable,
	view_size: Vector2,
	context: Dictionary = {}
) -> void:
	if canvas == null:
		return
	var diagnostic_started := Diagnostic.begin() if not _first_loading_draw_recorded else 0
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		view_size = Vector2(1280.0, 720.0)
	var perf_logger: Object = _get_module(module_getter, "battle_perf_logger")
	var total_start := _perf_begin(perf_logger)
	var sample_start := _perf_begin(perf_logger)
	_sweep_legacy_loading_hosts_once(owner)
	_mark_visible_started()
	_perf_end(perf_logger, "draw.loading.prepare_hosts", sample_start)
	sample_start = _perf_begin(perf_logger)
	var snapshot := build_snapshot(owner, module_getter, context)
	_perf_end(perf_logger, "draw.loading.build_snapshot", sample_start)
	sample_start = _perf_begin(perf_logger)
	var tick_seconds := Time.get_ticks_msec() / 1000.0
	var tip_tier := str(snapshot.get("tip_tier", BattleLoadingTips.TIER_ADVANCED))
	var tip_character := str(snapshot.get("tip_character", ""))
	var tip_grip_style := str(snapshot.get("tip_grip_style", ""))
	var tip_start_slot := _resolve_tip_start_slot(tip_tier, tip_character, owner, module_getter)
	_perf_end(perf_logger, "draw.loading.resolve_tip", sample_start)
	sample_start = _perf_begin(perf_logger)
	var font := loading_font if loading_font != null else ThemeDB.fallback_font
	_perf_end(perf_logger, "draw.loading.resolve_font", sample_start)
	# The tip rotation clock must be anchored to when THIS loading became
	# visible. Feeding absolute engine uptime opened every loading at a random
	# phase of the rotate window, so the first tip could flip away after a few
	# hundred milliseconds — unreadable on short loads. The start slot is
	# rolled once per loading session so variety comes from the session pick,
	# not from the random phase.
	sample_start = _perf_begin(perf_logger)
	var tip_options := {
		"ember_mode": bool(snapshot.get("ember_mode", false)),
		"ember_intro": bool(snapshot.get("ember_intro", false)),
	}
	var visible_elapsed := _elapsed_visible_seconds()
	var tip_text := LoadingCameoCatalog.resolve_tip_text(tip_tier, tip_character, visible_elapsed, tip_start_slot, tip_grip_style, tip_options)
	# The sand host needs the tip that follows this one so it can bake those
	# glyphs before the rotation flips. A static line (ember intro) has no
	# successor and therefore no transition.
	var next_tip_text := ""
	if not LoadingCameoCatalog.is_tip_text_static(tip_options):
		next_tip_text = LoadingCameoCatalog.resolve_tip_text(
			tip_tier, tip_character, visible_elapsed + BattleLoadingTips.TIP_ROTATE_SECONDS, tip_start_slot, tip_grip_style, tip_options
		)
	var sand_host := _ensure_loading_tip_sand_host(owner)
	var tip_alpha := 1.0
	if sand_host != null:
		tip_alpha = float(sand_host.prepare_frame(visible_elapsed, BattleLoadingTips.TIP_ROTATE_SECONDS, tip_text, next_tip_text))
	var tip_layout: Dictionary = LoadingCameoCatalog.draw_minimal_chrome(
		canvas,
		font,
		view_size,
		tip_tier,
		tip_character,
		visible_elapsed,
		true,
		tip_start_slot,
		tip_grip_style,
		tip_options,
		tip_alpha,
		tip_text
	)
	_perf_end(perf_logger, "draw.loading.minimal_chrome", sample_start)
	sample_start = _perf_begin(perf_logger)
	if sand_host != null:
		sand_host.show_loading(view_size, font, tip_layout, _resolve_completion_fade_alpha())
	_perf_end(perf_logger, "draw.loading.tip_sand", sample_start)
	sample_start = _perf_begin(perf_logger)
	var ink_haze_host := _ensure_loading_ink_haze_host(owner)
	if ink_haze_host != null:
		ink_haze_host.show_loading(
			view_size,
			_elapsed_visible_seconds(),
			_completion_fade_started_msec >= 0,
			false,
			_resolve_completion_fade_alpha(),
			true
		)
	var host := _ensure_loading_cameo_host(owner)
	_perf_end(perf_logger, "draw.loading.ensure_cameo_host", sample_start)
	if host != null:
		# Scene changes can expose the previous Control scene's logical size for
		# one draw. The node-backed cameo must use its attached live viewport or
		# that 1280x720 position lands near the center of the 2020px battle view.
		sample_start = _perf_begin(perf_logger)
		host.show_loading(view_size, tick_seconds, font, true)
		_perf_end(perf_logger, "draw.loading.show_cameo", sample_start)
	_perf_end(perf_logger, "draw.loading.total", total_start)
	Diagnostic.finish(Diagnostic.Phase.FIRST_LOADING_DRAW, diagnostic_started)
	_first_loading_draw_recorded = true


func prewarm_assets() -> void:
	_get_loading_font()
	LoadingInkHazeHost.prewarm_assets()
	LoadingCameoHost.prewarm_assets()
	LoadingTipSandHost.prewarm_assets()
	_ink_haze_prewarm_cursor = LoadingInkHazeHost.PREWARM_ASSET_PATHS.size()
	_ink_haze_prewarm_finished = true
	_cameo_prewarm_finished = true


func prewarm_assets_step() -> bool:
	_get_loading_font()
	if not _ink_haze_prewarm_finished:
		var ink_result := LoadingInkHazeHost.prewarm_assets_threaded_step(_ink_haze_prewarm_cursor)
		_ink_haze_prewarm_cursor = int(ink_result.get("cursor", _ink_haze_prewarm_cursor))
		_ink_haze_prewarm_finished = bool(ink_result.get("done", false))
		if not _ink_haze_prewarm_finished:
			return false
	if not _cameo_prewarm_finished:
		_cameo_prewarm_finished = LoadingCameoHost.prewarm_assets_threaded_step()
		if not _cameo_prewarm_finished:
			return false
	LoadingTipSandHost.prewarm_assets()
	return true


func prewarm_runtime_nodes(owner: Object) -> void:
	# The first loading draw must only reveal and update a retained host. Node
	# materialization belongs to startup while the scene transition owns time.
	if owner is CanvasItem and (owner as CanvasItem).is_inside_tree():
		LoadingCameoCatalog.get_uniform_tip_font_size(_get_loading_font(), (owner as CanvasItem).get_viewport_rect().size)
	_sweep_legacy_loading_hosts_once(owner)
	var host := _ensure_loading_cameo_host(owner)
	if host != null:
		host.visible = false
	var sand_host := _ensure_loading_tip_sand_host(owner)
	if sand_host != null:
		sand_host.prewarm_nodes()
		sand_host.visible = false


func prewarm_stage_assets(_stage: int) -> void:
	prewarm_assets()


func should_hold_completion(owner: Object, module_getter: Callable) -> bool:
	# The intro controller asks this before it activates Akamu's Stage 7 video.
	# Returning early is therefore the real exception gate; relying on the later
	# active-video draw branch would delay or softlock that handoff.
	if int(_safe_owner_get(owner, "current_stage", 1)) == 7:
		return false
	_mark_visible_started()
	if not _is_warmup_finished(module_getter):
		return false
	if _elapsed_visible_seconds() < MIN_LOADING_VISIBLE_SECONDS:
		return true
	_mark_completion_fade_started()
	return _elapsed_completion_fade_seconds() < FINAL_FADE_SECONDS


# Read-only timing state for the E-4 boundary probe. Unlike
# should_hold_completion(), this never starts or advances presentation state.
func get_completion_timing_snapshot() -> Dictionary:
	return {
		"visible": _visible_started_msec >= 0,
		"completion_fade_started": _completion_fade_started_msec >= 0,
		"visible_elapsed_sec": _elapsed_visible_seconds(),
		"completion_fade_elapsed_sec": _elapsed_completion_fade_seconds(),
	}


func hide_loading() -> void:
	_release_loading_ink_haze_host()
	_release_loading_cameo_host()
	_release_loading_tip_sand_host()
	_visible_started_msec = -1
	_completion_fade_started_msec = -1
	_legacy_host_sweep_done = false
	_tip_start_slot = -1


func release_stained_glass_hosts(owner: Object = null) -> void:
	# Compatibility entrypoint kept for the intro and stage-transition consumers.
	# The old renderer host is no longer created; only sweep a stale node that may
	# survive a hot reload from the previous loading implementation.
	_sweep_legacy_loading_hosts(owner)


func get_loading_cameo_debug_state() -> Dictionary:
	if loading_cameo_host == null or not is_instance_valid(loading_cameo_host):
		return {
			"entry_id": "",
			"frame_count": 0,
			"session_pick_count": 0,
			"visible": false,
			"sprite_count": 0,
		}
	return loading_cameo_host.get_debug_state()


func get_loading_ink_haze_debug_state() -> Dictionary:
	if loading_ink_haze_host == null or not is_instance_valid(loading_ink_haze_host):
		return {"visible": false, "sprite_count": 0}
	return loading_ink_haze_host.get_debug_state()


func get_loading_tip_sand_debug_state() -> Dictionary:
	if loading_tip_sand_host == null or not is_instance_valid(loading_tip_sand_host):
		return {"visible": false, "grain_node_count": 0, "text_alpha": 1.0}
	return loading_tip_sand_host.get_debug_state()


func _resolve_progress(
	module_getter: Callable,
	warmup_finished: bool,
	battle_initialized: bool,
	stage_landing_intro_started: bool
) -> float:
	if not warmup_finished:
		return clampf(_get_warmup_progress(module_getter), 0.02, 0.92)
	if not battle_initialized:
		return 0.94
	if not stage_landing_intro_started:
		return 0.97
	return 1.0


func _resolve_tip_start_slot(
	tip_tier: String,
	tip_character: String,
	owner: Object = null,
	module_getter: Callable = Callable()
) -> int:
	if _tip_start_slot < 0:
		var guardian_priority_slot := _get_guardian_priority_slot(tip_tier, owner, module_getter)
		if guardian_priority_slot >= 0:
			_tip_start_slot = guardian_priority_slot
			owner.set_meta(GUARDIAN_TIP_SHOWN_META, true)
		else:
			var slot_count := BattleLoadingTips.get_rotation_tip_count(tip_tier, tip_character)
			_tip_start_slot = 0 if slot_count <= 0 else randi() % slot_count
	return _tip_start_slot


func _get_guardian_priority_slot(tip_tier: String, owner: Object, module_getter: Callable) -> int:
	if owner == null or bool(owner.get_meta(GUARDIAN_TIP_SHOWN_META, false)):
		return -1
	var runtime: Object = _get_module(module_getter, "lingpet_egg_runtime")
	if runtime == null:
		return -1
	var has_guardian := (
		(runtime.has_method("is_companion_active") and bool(runtime.is_companion_active()))
		or (runtime.has_method("is_guardian_stowed") and bool(runtime.is_guardian_stowed()))
	)
	if not has_guardian:
		return -1
	return BattleLoadingTips.get_tier_slot_for_tip_index(
		tip_tier,
		BattleLoadingTips.get_guardian_priority_tip_index(tip_tier)
	)


func _ensure_loading_cameo_host(owner: Object) -> Node2D:
	if loading_cameo_host != null and is_instance_valid(loading_cameo_host):
		if _loading_cameo_owner == owner:
			return loading_cameo_host
		_release_loading_cameo_host()
	if not (owner is Node):
		return null
	loading_cameo_host = LoadingCameoHost.new()
	_loading_cameo_owner = owner as Node
	_loading_cameo_owner.add_child(loading_cameo_host)
	return loading_cameo_host


func _ensure_loading_ink_haze_host(owner: Object) -> Node2D:
	if loading_ink_haze_host != null and is_instance_valid(loading_ink_haze_host):
		if _loading_ink_haze_owner == owner:
			return loading_ink_haze_host
		_release_loading_ink_haze_host()
	if not (owner is Node):
		return null
	loading_ink_haze_host = LoadingInkHazeHost.new()
	_loading_ink_haze_owner = owner as Node
	_loading_ink_haze_owner.add_child(loading_ink_haze_host)
	return loading_ink_haze_host


func _release_loading_cameo_host() -> void:
	if loading_cameo_host != null and is_instance_valid(loading_cameo_host):
		loading_cameo_host.tear_down()
		var parent := loading_cameo_host.get_parent()
		if parent != null:
			parent.remove_child(loading_cameo_host)
		loading_cameo_host.free()
	loading_cameo_host = null
	_loading_cameo_owner = null


func _release_loading_ink_haze_host() -> void:
	if loading_ink_haze_host != null and is_instance_valid(loading_ink_haze_host):
		loading_ink_haze_host.tear_down()
		var parent := loading_ink_haze_host.get_parent()
		if parent != null:
			parent.remove_child(loading_ink_haze_host)
		loading_ink_haze_host.free()
	loading_ink_haze_host = null
	_loading_ink_haze_owner = null


func _ensure_loading_tip_sand_host(owner: Object) -> Node2D:
	if loading_tip_sand_host != null and is_instance_valid(loading_tip_sand_host):
		if _loading_tip_sand_owner == owner:
			return loading_tip_sand_host
		_release_loading_tip_sand_host()
	if not (owner is Node):
		return null
	loading_tip_sand_host = LoadingTipSandHost.new()
	_loading_tip_sand_owner = owner as Node
	_loading_tip_sand_owner.add_child(loading_tip_sand_host)
	return loading_tip_sand_host


func _release_loading_tip_sand_host() -> void:
	if loading_tip_sand_host != null and is_instance_valid(loading_tip_sand_host):
		loading_tip_sand_host.tear_down()
		var parent := loading_tip_sand_host.get_parent()
		if parent != null:
			parent.remove_child(loading_tip_sand_host)
		loading_tip_sand_host.free()
	loading_tip_sand_host = null
	_loading_tip_sand_owner = null


func _sweep_legacy_loading_hosts_once(owner: Object) -> void:
	if _legacy_host_sweep_done:
		return
	_legacy_host_sweep_done = true
	_sweep_legacy_loading_hosts(owner)


func _sweep_legacy_loading_hosts(owner: Object) -> void:
	if owner is Node:
		_release_named_legacy_hosts(owner as Node)


func _release_named_legacy_hosts(root: Node) -> void:
	for child in root.get_children():
		if not (child is Node):
			continue
		var child_node := child as Node
		if child_node.name == LEGACY_STAINED_GLASS_HOST_NODE_NAME:
			if child_node.has_method("hide_loading"):
				child_node.call("hide_loading")
			if child_node is CanvasItem:
				(child_node as CanvasItem).visible = false
			child_node.set_process(false)
			child_node.set_physics_process(false)
			root.remove_child(child_node)
			child_node.queue_free()
			continue
		_release_named_legacy_hosts(child_node)


func _mark_visible_started() -> void:
	if _visible_started_msec < 0:
		_visible_started_msec = Time.get_ticks_msec()


func _mark_completion_fade_started() -> void:
	if _completion_fade_started_msec < 0:
		_completion_fade_started_msec = Time.get_ticks_msec()


# Test seam: pins the loading-visible clock (seconds) so seals can place the
# tip rotation and the sand transition at exact phases beyond process uptime.
# Negative (default) keeps the real anchor clock.
var debug_visible_elapsed_override := -1.0


func _elapsed_visible_seconds() -> float:
	if debug_visible_elapsed_override >= 0.0:
		return debug_visible_elapsed_override
	if _visible_started_msec < 0:
		return 0.0
	return maxf(0.0, float(Time.get_ticks_msec() - _visible_started_msec) / 1000.0)


func _elapsed_completion_fade_seconds() -> float:
	if _completion_fade_started_msec < 0:
		return 0.0
	return maxf(0.0, float(Time.get_ticks_msec() - _completion_fade_started_msec) / 1000.0)


func _resolve_completion_fade_alpha() -> float:
	if _completion_fade_started_msec < 0:
		return 1.0
	return 1.0 - clampf(_elapsed_completion_fade_seconds() / FINAL_FADE_SECONDS, 0.0, 1.0)


func _resolve_status_text(
	module_getter: Callable,
	warmup_finished: bool,
	battle_initialized: bool,
	stage_landing_intro_started: bool
) -> String:
	if not warmup_finished:
		var warmup: Object = _get_module(module_getter, "battle_boot_warmup_controller")
		if warmup != null and warmup.has_method("get_status_text"):
			return LanguageSettings.translate_text(str(warmup.get_status_text()))
		return LanguageSettings.translate_text("전투 데이터 준비 중")
	if not battle_initialized:
		return LanguageSettings.translate_text("전투 상태 초기화 중")
	if not stage_landing_intro_started:
		return LanguageSettings.translate_text("스테이지 입장 연출 준비 중")
	return LanguageSettings.translate_text("준비 완료")


func _get_warmup_progress(module_getter: Callable) -> float:
	var warmup: Object = _get_module(module_getter, "battle_boot_warmup_controller")
	if warmup != null and warmup.has_method("get_progress"):
		return float(warmup.get_progress(module_getter))
	if _is_warmup_finished(module_getter):
		return 1.0
	return 0.12


func _is_warmup_finished(module_getter: Callable) -> bool:
	var warmup: Object = _get_module(module_getter, "battle_boot_warmup_controller")
	if warmup != null and warmup.has_method("is_finished"):
		return bool(warmup.is_finished())
	var readiness: Object = _get_module(module_getter, "battle_scene_readiness_controller")
	if readiness != null and readiness.has_method("is_boot_warmup_finished"):
		return bool(readiness.is_boot_warmup_finished(module_getter))
	return true


func _resolve_tip_tier(owner: Object) -> String:
	return BattleLoadingTips.tier_for_league(
		BattleSceneConfig.normalize_league_mode(str(_safe_owner_get(owner, "ai_mode", "champion")))
	)


func _resolve_tip_character(owner: Object) -> String:
	return BattleLoadingTips.normalize_character_type(
		str(_safe_owner_get(owner, "selected_character_type", "smasher"))
	)


func _resolve_tip_grip_style(owner: Object) -> String:
	if owner == null:
		return ""
	for key in ["tutorial_grip_style", "junior_mika_grip_style"]:
		if owner.has_meta(key):
			var normalized := BattleLoadingTips.normalize_grip_style(str(owner.get_meta(key, "")))
			if normalized != "":
				return normalized
	# Non-tutorial leagues may not have stored a grip choice. Match the grip
	# selection overlay's default so a connected pad does not receive keyboard-
	# only loading copy.
	return "gamepad" if Input.get_connected_joypads().size() > 0 else ""


func _build_subtitle(owner: Object) -> String:
	var stage: int = maxi(1, int(_safe_owner_get(owner, "current_stage", 1)))
	var character_name := str(_safe_owner_get(owner, "selected_character_name", ""))
	if character_name.strip_edges() == "":
		character_name = _character_name_from_runtime(str(_safe_owner_get(owner, "selected_character_type", "smasher")))
	return LanguageSettings.format_stage_character_label(stage, character_name)


func _character_name_from_runtime(character_type: String) -> String:
	match character_type.strip_edges().to_lower():
		"viper":
			return LanguageSettings.translate_text("바이퍼")
		"soldier", "commando":
			return LanguageSettings.translate_text("코만도")
		"blacksmith", "baltor":
			return LanguageSettings.translate_text("발토르")
		"optimus":
			return LanguageSettings.translate_text("옵티머스")
	return LanguageSettings.translate_text("스매셔")


func _safe_owner_get(owner: Object, key: String, fallback: Variant) -> Variant:
	if owner == null:
		return fallback
	var value: Variant = owner.get(key)
	return fallback if value == null else value


func _get_loading_font() -> Font:
	if loading_font != null:
		return loading_font
	for path_value in LOADING_FONT_PATHS:
		var path: String = str(path_value)
		var font := ProjectResourceLoader.load_font(path)
		if font != null:
			loading_font = font
			return loading_font
	loading_font = ThemeDB.fallback_font
	return loading_font


func _draw_centered_text(canvas: CanvasItem, font: Font, text: String, center: Vector2, font_size: int, color: Color) -> void:
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
	var baseline := center + Vector2(-text_size.x * 0.5, text_size.y * 0.34)
	canvas.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _get_module(module_getter: Callable, key: String) -> Object:
	if not module_getter.is_valid():
		return null
	var value: Variant = module_getter.call(key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)
