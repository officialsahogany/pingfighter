extends RefCounted

# Owns the perk-choice and Tower-training stat rows, hover buffers and
# preview caches. Callers supply their cached font and sampled frame time.

const CharacterInfoOverlayOwnerState := preload("res://scripts/hud/character_info_overlay_owner_state.gd")
const CharacterSelectData := preload("res://scripts/ui/character_select_data.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")

const MetaPerf := preload("res://scripts/core/meta_screen_perf.gd")

const CharacterInfoOverlayState := preload("res://scripts/hud/character_info_overlay_state.gd")

const CharacterInfoOverlayStatsPresenter := preload("res://scripts/hud/character_info_overlay_stats_presenter.gd")

const PlayerCharacterRuntime := preload("res://scripts/characters/player_character_runtime.gd")

const RuntimePerkTrainingStatPreview := preload("res://scripts/characters/runtime_perk_training_stat_preview.gd")

const RuntimePerkTraditionalChrome := preload("res://scripts/hud/runtime_perk_traditional_chrome.gd")

const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)

const STATS_BAND_REBUILD_INTERVAL_MSEC := 500

const TRAINING_STAT_PREVIEW_BLINK_CYCLE_MSEC := 800

const TRAINING_STAT_PREVIEW_FADE_GAIN := 1.25

const TRAINING_STAT_PREVIEW_FADE_BIAS := 0.125

const TRAINING_STAT_ROW_INDEX_BY_KEY := {
	"move_speed_bonus_pct": 0,
	"paddle_size_bonus_pct": 1,
	"hit_gauge_bonus_pct": 2,
	"max_gauge_flat": 3,
	"dash_distance_bonus_pct": 4,
	"dash_recovery_reduction_pct": 5,
	"dash_recharge_reduction_pct": 6,
	"active_item_cooldown_reduction_pct": 7,
	"posture_correction_pct": 8,
	"active_item_slot_bonus": 9,
}

var _stats_character_runtime: Object = PlayerCharacterRuntime.new()

var _training_stat_preview: Object = RuntimePerkTrainingStatPreview.new()

var _training_stat_preview_signature := 0

var _training_stat_preview_model: Dictionary = {}

var _stats_rows: Array = []

var _stats_rows_signature := 0

var _stats_rows_built_msec := 0

var _stats_row_cache: Array = []

var _stats_label_cache: Array[String] = []

var _reward_stats_title := ""
var _reward_stats_title_key: Array = []
var _reward_stats_title_build_count := 0
var _last_reward_stats_title_receipt: Dictionary = {}

var _stats_value_cache: Array[String] = []

var _stats_color_cache: Array[Color] = []

var _stats_value_width_cache: Array[float] = []

var _stats_value_width_text_cache: Array[String] = []

var _stats_value_width_size_cache: Array[int] = []

var _stats_value_width_font_id_cache: Array[int] = []

var _stats_hover_row_rects: Array = []

var _stats_hover_data: Dictionary = {}

var _tower_training_stats_rows: Array = []

var _tower_training_stats_row_cache: Array = []

var _tower_training_stats_label_cache: Array[String] = []

var _tower_training_stats_value_cache: Array[String] = []

var _tower_training_stats_color_cache: Array[Color] = []

var _tower_training_stats_value_width_cache: Array[float] = []

var _tower_training_stats_value_width_text_cache: Array[String] = []

var _tower_training_stats_value_width_size_cache: Array[int] = []

var _tower_training_stats_value_width_font_id_cache: Array[int] = []

var _tower_training_stats_hover_row_rects: Array = []

var _tower_training_stats_hover_data: Dictionary = {}

var _tower_training_stats_prepare_count := 0

var _tower_training_stats_last_draw_receipt: Dictionary = {}


func prepare_tower_training_stats_panel(owner: Object, registry: Object) -> Dictionary:
	if owner == null or registry == null:
		return {"prepared": false, "row_count": 0}
	var runtime_state: Object = null
	if registry.has_method("get_cached_instance"):
		var cached_value: Variant = registry.call("get_cached_instance", "runtime_perk_state")
		if cached_value is Object:
			runtime_state = cached_value as Object
	if runtime_state == null and registry.has_method("get_instance"):
		var instance_value: Variant = registry.call("get_instance", "runtime_perk_state")
		if instance_value is Object:
			runtime_state = instance_value as Object
	_tower_training_stats_rows = CharacterInfoOverlayStatsPresenter.build_player_stat_rows(
		owner,
		registry,
		_stats_character_runtime,
		runtime_state,
		null,
		null,
		"",
		[],
		-1,
		null,
		CharacterInfoOverlayState.SPECIAL_GAUGE_MAX,
		CharacterInfoOverlayState.PLAYER_BASE_PADDLE_WIDTH,
		CharacterInfoOverlayState.BASE_ACTIVE_ITEM_SLOT_COUNT,
		CharacterInfoOverlayState.STAT_BUFF_COLOR,
		CharacterInfoOverlayState.STAT_DEBUFF_COLOR,
		true
	)
	CharacterInfoOverlayStatsPresenter.refresh_player_stat_cache(
		_tower_training_stats_rows,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		true,
		_tower_training_stats_row_cache,
		_tower_training_stats_label_cache,
		_tower_training_stats_value_cache,
		_tower_training_stats_color_cache,
		_tower_training_stats_value_width_cache,
		_tower_training_stats_value_width_text_cache,
		_tower_training_stats_value_width_size_cache,
		_tower_training_stats_value_width_font_id_cache
	)
	_tower_training_stats_prepare_count += 1
	return {
		"prepared": not _tower_training_stats_rows.is_empty(),
		"row_count": _tower_training_stats_rows.size(),
		"prepare_count": _tower_training_stats_prepare_count,
	}


func draw_tower_training_stats_panel(
	canvas: CanvasItem,
	rect: Rect2,
	mouse_pos: Vector2,
	view_size: Vector2,
	icon_renderer: Object = null,
	tooltip_overlay: Object = null,
	training_c01_chrome: bool = false,
	training_content_rect: Rect2 = Rect2(),
	highlighted_stat_key: String = "",
	highlight_blend: float = 0.0,
	font: Font = null
) -> Dictionary:
	if canvas == null or not rect.has_area() or _tower_training_stats_rows.is_empty():
		_tower_training_stats_last_draw_receipt = {
			"drawn": false,
			"visible_row_count": 0,
		}
		return {"drawn": false, "visible_row_count": 0}
	if font == null:
		# ⚠️수령을 갱신하지 않으면 아무것도 그리지 않은 프레임에서 직전 hover
		# 수령이 스테일로 읽힌다(형제 조기반환과 같은 계약을 지킨다).
		_tower_training_stats_last_draw_receipt = {
			"drawn": false,
			"visible_row_count": 0,
		}
		return {"drawn": false, "visible_row_count": 0}
	var inner := rect.grow(-maxf(12.0, rect.size.y * 0.055))
	if training_c01_chrome and training_content_rect.has_area():
		inner = training_content_rect
	if not training_c01_chrome:
		inner = RuntimePerkTraditionalChrome.draw_training_stats_ledger(canvas, rect)
	var row_count := mini(
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		_tower_training_stats_rows.size()
	)
	var visible_capacity := CharacterInfoOverlayStatsPresenter.player_stat_rows_visible_capacity(
		inner,
		row_count,
		training_c01_chrome
	)
	# Canonical order is also the character-info priority order. If a future
	# viewport cannot hold all rows, draw only the highest-priority prefix with a
	# freshly derived row budget; never enter the presenter's clipping branch.
	var draw_row_count := mini(row_count, visible_capacity)
	var highlighted_row_index := tower_training_stat_row_index(highlighted_stat_key)
	var safe_highlight_blend := clampf(highlight_blend, 0.0, 1.0)
	if highlighted_row_index < 0 or highlighted_row_index >= draw_row_count:
		highlighted_row_index = -1
		safe_highlight_blend = 0.0
	_tower_training_stats_hover_row_rects.clear()
	_tower_training_stats_hover_data.clear()
	CharacterInfoOverlayStatsPresenter.draw_cached_player_stat_rows(
		canvas,
		font,
		TowerAscentNodeModalLocalization.text(
			TowerAscentNodeModalLocalization.KEY_TRAINING_STATS_TITLE
		),
		inner,
		draw_row_count,
		_tower_training_stats_label_cache,
		_tower_training_stats_value_cache,
		_tower_training_stats_color_cache,
		_tower_training_stats_value_width_cache,
		_tower_training_stats_value_width_text_cache,
		_tower_training_stats_value_width_size_cache,
		_tower_training_stats_value_width_font_id_cache,
		CharacterInfoOverlayState.ACCENT_BLUE,
		CharacterInfoOverlayState.TEXT_DIM,
		CharacterInfoOverlayState.OVERLAY_GRID_EMPTY_TEXT,
		CharacterInfoOverlayState.UI_TEXT_SCALE,
		mouse_pos,
		_tower_training_stats_hover_data,
		_tower_training_stats_hover_row_rects,
		highlighted_row_index,
		safe_highlight_blend,
		training_c01_chrome
	)
	if (
		not _tower_training_stats_hover_data.is_empty()
		and view_size.x > 0.0
		and tooltip_overlay != null
		and tooltip_overlay.has_method("_draw_tooltip")
	):
		tooltip_overlay._draw_tooltip(
			canvas,
			_tower_training_stats_hover_data,
			mouse_pos,
			view_size,
			font,
			icon_renderer
		)
	# UI-008 판정은 입력 술어가 아니라 프레젠터가 이번 패스에서 실제로 발행한
	# 드로우 수령에서 온다(GRT-040 공허 씰 방지).
	var draw_receipt: Dictionary = (
		CharacterInfoOverlayStatsPresenter.take_player_stat_draw_receipt()
	)
	var highlight_text_draws: int = int(draw_receipt.get("highlight_text_draw_count", 0))
	var highlight_glow_draws: int = int(draw_receipt.get("highlight_glow_draw_count", 0))
	var highlight_row_has_gauge: bool = bool(draw_receipt.get("highlight_row_has_gauge", false))
	_tower_training_stats_last_draw_receipt = {
		"drawn": true,
		"visible_row_count": draw_row_count,
		"compacted_by_priority": draw_row_count < row_count,
		"training_c01_chrome": training_c01_chrome,
		"flat_backing_drawn": not training_c01_chrome,
		"content_rect": inner,
		"highlight_stat_key": (
			highlighted_stat_key if highlighted_row_index >= 0 else ""
		),
		"highlight_row_index": highlighted_row_index,
		"highlight_drawn_row_index": int(draw_receipt.get("highlight_row_index", -1)),
		"highlight_blend": safe_highlight_blend,
		"highlight_rect_draw_count": int(draw_receipt.get("rect_draw_count", 0)),
		"highlight_text_draw_count": highlight_text_draws,
		"highlight_glow_draw_count": highlight_glow_draws,
		"highlight_row_has_gauge": highlight_row_has_gauge,
		"highlight_gauge_rect": draw_receipt.get("highlight_gauge_rect", Rect2()),
		"highlight_gauge_fill_ratio": float(
			draw_receipt.get("highlight_gauge_fill_ratio", -1.0)
		),
		"highlight_gauge_hover_end_x": float(
			draw_receipt.get("highlight_gauge_hover_end_x", -1.0)
		),
		"highlight_text_and_gauge_drawn": (
			highlight_text_draws > 0
			and (highlight_glow_draws > 0 or not highlight_row_has_gauge)
		),
	}
	return _tower_training_stats_last_draw_receipt.duplicate(true)


func get_tower_training_stats_snapshot_for_tests() -> Dictionary:
	return {
		"prepare_count": _tower_training_stats_prepare_count,
		"row_count": _tower_training_stats_rows.size(),
		"labels": _tower_training_stats_label_cache.duplicate(),
		"values": _tower_training_stats_value_cache.duplicate(),
		"colors": _tower_training_stats_color_cache.duplicate(),
		"last_draw_receipt": _tower_training_stats_last_draw_receipt.duplicate(true),
	}


static func tower_training_stat_row_index(stat_key: String) -> int:
	return int(TRAINING_STAT_ROW_INDEX_BY_KEY.get(stat_key.strip_edges(), -1))


static func tower_training_stats_visible_capacity(rect: Rect2) -> int:
	var inner := rect.grow(-11.0)
	return CharacterInfoOverlayStatsPresenter.player_stat_rows_visible_capacity(
		inner,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		false
	)


func _draw_stats_band(
	canvas: CanvasItem,
	runtime_state: Object,
	snapshot: Dictionary,
	rect: Rect2,
	view_size: Vector2 = Vector2.ZERO,
	icon_renderer: Object = null,
	mouse_pos_override: Variant = null,
	preview_choices: Array = [],
	preview_card_rects: Array = [],
	font: Font = null,
	draw_msec: int = 0,
	reward_personal_title: bool = false
) -> void:
	_last_reward_stats_title_receipt = {}
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	if runtime_state == null or not runtime_state.has_method("get_stats_context_registry"):
		return
	var registry: Object = runtime_state.get_stats_context_registry()
	var owner: Object = runtime_state.get_stats_context_owner()
	if registry == null or owner == null:
		return
	if font == null:
		return
	# 모달 입력 핸들러가 매 motion마다 갱신하는 원시 포인터 -- 무공 슬롯 hover와
	# 같은 소스다.
	var mouse_pos: Vector2 = Vector2(-1.0, -1.0)
	if mouse_pos_override is Vector2:
		mouse_pos = mouse_pos_override as Vector2
	elif runtime_state.has_method("get_status_hover_mouse_pos"):
		mouse_pos = runtime_state.get_status_hover_mouse_pos()
	var hovering: bool = rect.has_point(mouse_pos)
	var stats_start := MetaPerf.begin()
	_refresh_stats_rows(owner, registry, snapshot, hovering, draw_msec)
	if reward_personal_title:
		_refresh_reward_stats_title(owner, registry)
		_last_reward_stats_title_receipt = {
			"stats_title": _reward_stats_title,
			"stats_title_build_count": _reward_stats_title_build_count,
		}
	MetaPerf.finish("stats.rows", stats_start)
	if _stats_rows.is_empty():
		return
	stats_start = MetaPerf.begin()
	var inner: Rect2 = RuntimePerkTraditionalChrome.draw_stats_ledger(canvas, rect)
	MetaPerf.finish("stats.ledger", stats_start)
	stats_start = MetaPerf.begin()
	_stats_hover_row_rects.clear()
	# _fill_hover_data는 hover된 행이 있을 때만 dict를 덮어쓴다 -- 직접 비우지
	# 않으면 마우스가 띠 밖으로 나가도 지난 프레임 툴팁이 계속 뜬다.
	_stats_hover_data.clear()
	CharacterInfoOverlayStatsPresenter.draw_cached_player_stat_rows(
		canvas,
		font,
		_reward_stats_title if reward_personal_title else "플레이어 능력치",
		inner,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		_stats_label_cache,
		_stats_value_cache,
		_stats_color_cache,
		_stats_value_width_cache,
		_stats_value_width_text_cache,
		_stats_value_width_size_cache,
		_stats_value_width_font_id_cache,
		CharacterInfoOverlayState.ACCENT_BLUE,
		CharacterInfoOverlayState.TEXT_DIM,
		CharacterInfoOverlayState.OVERLAY_GRID_EMPTY_TEXT,
		CharacterInfoOverlayState.UI_TEXT_SCALE,
		mouse_pos,
		_stats_hover_data,
		_stats_hover_row_rects
	)
	MetaPerf.finish("stats.text_rows", stats_start)
	stats_start = MetaPerf.begin()
	var training_preview: Dictionary = _resolve_training_stat_preview(
		runtime_state,
		snapshot,
		owner,
		registry,
		preview_choices,
		preview_card_rects,
		mouse_pos
	)
	if bool(training_preview.get("visible", false)):
		CharacterInfoOverlayStatsPresenter.draw_player_stat_preview_segment(
			canvas,
			inner,
			CharacterInfoOverlayState.STAT_ROW_COUNT,
			int(training_preview.get("row_index", -1)),
			float(training_preview.get("current_fill_ratio", -1.0)),
			float(training_preview.get("projected_fill_ratio", -1.0)),
			CharacterInfoOverlayState.UI_TEXT_SCALE,
			training_stat_preview_alpha_at(draw_msec)
		)
	MetaPerf.finish("stats.preview", stats_start)
	if not _stats_hover_data.is_empty() and view_size.x > 0.0:
		_draw_stats_row_tooltip(canvas, registry, font, mouse_pos, view_size, icon_renderer)


func _resolve_training_stat_preview(
	runtime_state: Object,
	snapshot: Dictionary,
	owner: Object,
	registry: Object,
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	var hovered_choice: Dictionary = hovered_training_choice(choices, card_rects, mouse_pos)
	# GRT-043: the expensive production-row projection is strictly hover-gated.
	# Retaining a previous cached model is harmless; it is never drawn after the
	# pointer leaves the card.
	if hovered_choice.is_empty():
		return {}
	var signature := hash([
		hovered_choice,
		snapshot.get("runtime_skill_levels", {}),
		snapshot.get("item_perk_level_bonus", 0),
		snapshot.get("physique_training", {}),
		snapshot.get("reward_pick_spent_flags", []),
		_stats_rows_signature,
		owner.get_instance_id() if owner != null else 0,
		registry.get_instance_id() if registry != null else 0,
	])
	if signature != _training_stat_preview_signature:
		_training_stat_preview_signature = signature
		_training_stat_preview_model = _training_stat_preview.build_preview(
			runtime_state,
			hovered_choice,
			owner,
			registry,
			_stats_character_runtime
		)
	return _training_stat_preview_model


static func hovered_training_choice(
	choices: Array,
	card_rects: Array,
	mouse_pos: Vector2
) -> Dictionary:
	for index in range(mini(choices.size(), card_rects.size())):
		var choice_value: Variant = choices[index]
		var rect_value: Variant = card_rects[index]
		if not (choice_value is Dictionary) or not (rect_value is Rect2):
			continue
		if not (rect_value as Rect2).has_point(mouse_pos):
			continue
		var choice := choice_value as Dictionary
		if (
			not bool(choice.get("is_physique_training", false))
			or bool(choice.get("reward_pick_spent", false))
			or not bool(choice.get("reward_pick_enabled", true))
		):
			return {}
		return choice
	return {}


static func training_stat_preview_alpha_at(draw_msec: int) -> float:
	var cycle: int = maxi(1, TRAINING_STAT_PREVIEW_BLINK_CYCLE_MSEC)
	var phase: float = float(posmod(draw_msec, cycle)) / float(cycle)
	var raised: float = 0.5 + 0.5 * cos(TAU * phase)
	return clampf(raised * TRAINING_STAT_PREVIEW_FADE_GAIN - TRAINING_STAT_PREVIEW_FADE_BIAS, 0.0, 1.0)


static func is_training_stat_preview_visible_at(draw_msec: int) -> bool:
	return training_stat_preview_alpha_at(draw_msec) > 0.5


func get_training_stat_preview_build_count_for_tests() -> int:
	return int(_training_stat_preview.build_count)


func _draw_stats_row_tooltip(
	canvas: CanvasItem,
	registry: Object,
	font: Font,
	mouse_pos: Vector2,
	view_size: Vector2,
	icon_renderer: Object
) -> void:
	if registry == null or not registry.has_method("get_instance"):
		return
	var info_overlay: Object = null
	if registry.has_method("get_cached_instance"):
		info_overlay = registry.get_cached_instance("character_info_overlay")
	if info_overlay == null:
		info_overlay = registry.get_instance("character_info_overlay")
	if info_overlay == null or not info_overlay.has_method("_draw_tooltip"):
		return
	info_overlay._draw_tooltip(canvas, _stats_hover_data, mouse_pos, view_size, font, icon_renderer)


func get_reward_stats_title_receipt() -> Dictionary:
	return _last_reward_stats_title_receipt.duplicate()


func _refresh_reward_stats_title(owner: Object, registry: Object) -> void:
	var character_runtime: Object = CharacterInfoOverlayOwnerState.get_instance(registry, "player_character_runtime")
	if character_runtime == null:
		character_runtime = _stats_character_runtime
	var character_type := CharacterInfoOverlayOwnerState.character_type_from_owner(owner, character_runtime)
	var key: Array = [owner.get_instance_id() if owner != null else 0, character_type, LanguageSettings.get_language()]
	if key == _reward_stats_title_key:
		return
	_reward_stats_title_key = key
	var personal_name := CharacterInfoOverlayOwnerState.character_display_name_from_owner(owner, character_type)
	# The baseline owner table still contains old lore names. Its documented
	# source is the character-select roster; resolve that once without changing TAB.
	for entry: Dictionary in CharacterSelectData.get_characters():
		if str(entry.get("runtime_id", entry.get("id", ""))) == character_type:
			personal_name = str(entry.get("character_name", personal_name))
			break
	_reward_stats_title = LanguageSettings.format_character_stats_title(personal_name)
	_reward_stats_title_build_count += 1


func _refresh_stats_rows(owner: Object, registry: Object, snapshot: Dictionary, include_breakdown: bool = false, now_msec: int = 0) -> void:
	# include_breakdown은 시그니처의 일부다 -- 빼면 hover 진입 프레임이 캐시
	# 히트로 넘어가 증감 내역이 영원히 비어 있는 채로 굳는다(Lazy Applied-Key
	# Re-Apply Trap과 같은 형태).
	var signature: int = hash([
		owner.get_instance_id() if owner != null else 0,
		CharacterInfoOverlayOwnerState.owner_value(owner, "selected_character_type", "smasher"),
		LanguageSettings.get_language(),
		snapshot.get("runtime_skill_levels", {}),
		snapshot.get("physique_training", {}),
		snapshot.get("reward_pick_spent_flags", []),
		snapshot.get("pending_skill_choices", 0),
		hash(snapshot.get("current_choices", [])),
		include_breakdown,
	])
	if (
		_stats_rows.is_empty()
		or signature != _stats_rows_signature
		or now_msec - _stats_rows_built_msec > STATS_BAND_REBUILD_INTERVAL_MSEC
	):
		_stats_rows_signature = signature
		_stats_rows_built_msec = now_msec
		# 소스별 증감 내역은 hover 툴팁 전용이라 마우스가 띠 위에 있을 때만
		# 조립한다(캐릭터 정보창의 hover 게이팅과 같은 이유).
		var stat_build_start := MetaPerf.begin()
		_stats_rows = CharacterInfoOverlayStatsPresenter.build_player_stat_rows(
			owner,
			registry,
			_stats_character_runtime,
			null,
			null,
			null,
			"",
			[],
			-1,
			null,
			CharacterInfoOverlayState.SPECIAL_GAUGE_MAX,
			CharacterInfoOverlayState.PLAYER_BASE_PADDLE_WIDTH,
			CharacterInfoOverlayState.BASE_ACTIVE_ITEM_SLOT_COUNT,
			CharacterInfoOverlayState.STAT_BUFF_COLOR,
			CharacterInfoOverlayState.STAT_DEBUFF_COLOR,
			include_breakdown
		)
		MetaPerf.finish("stats.build_rows", stat_build_start)
	if _stats_rows.is_empty():
		return
	var stat_cache_start := MetaPerf.begin()
	CharacterInfoOverlayStatsPresenter.refresh_player_stat_cache(
		_stats_rows,
		CharacterInfoOverlayState.STAT_ROW_COUNT,
		false,
		_stats_row_cache,
		_stats_label_cache,
		_stats_value_cache,
		_stats_color_cache,
		_stats_value_width_cache,
		_stats_value_width_text_cache,
		_stats_value_width_size_cache,
		_stats_value_width_font_id_cache
	)
	MetaPerf.finish("stats.refresh_cache", stat_cache_start)
