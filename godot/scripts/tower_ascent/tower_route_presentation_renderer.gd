extends RefCounted

# Owns route aim, wind, pickups and arrival painting with their existing prepared renderers. Receives runtime snapshots and the shared balance painter.

const BalanceRenderer := preload("res://scripts/tower_ascent/tower_balance_renderer.gd")

var _balances: BalanceRenderer

const TowerAscentTuning := preload(
	"res://scripts/tower_ascent/tower_ascent_tuning.gd"
)

const TowerAscentMapOverlayLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd"
)

const CommonStarpointVisualHost := preload(
	"res://scripts/effects/common_starpoint_visual_host.gd"
)

const TowerAscentRouteWindPolicy := preload(
	"res://scripts/tower_ascent/tower_ascent_route_wind_policy.gd"
)

const TowerAscentRoutePickupState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd"
)

const TowerAscentRoutePickupFeedbackState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_pickup_feedback_state.gd"
)

const TowerAscentRouteMagnetState := preload(
	"res://scripts/tower_ascent/tower_ascent_route_magnet_state.gd"
)

const TowerRouteCollisionFxHost := preload(
	"res://scripts/tower_ascent/tower_route_collision_fx_host.gd"
)
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const TowerAscentRouteCollisionFxRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_route_collision_fx_renderer.gd"
)

const WeatherEventRenderer := preload(
	"res://scripts/stages/common/weather_event_renderer.gd"
)

const ROUTE_AIM_GAUGE_FAN_PATH := (
	"res://assets/sprites/tower/route_aim_gauge_fan_imagegen_v1.png"
)

const ROUTE_AIM_GAUGE_ARROW_PATH := (
	"res://assets/sprites/tower/route_aim_gauge_arrow_imagegen_v1.png"
)

const ROUTE_AIM_GAUGE_FAN_TEXTURE := preload(
	"res://assets/sprites/tower/route_aim_gauge_fan_imagegen_v1.png"
)

const ROUTE_AIM_GAUGE_ARROW_TEXTURE := preload(
	"res://assets/sprites/tower/route_aim_gauge_arrow_imagegen_v1.png"
)

const ROUTE_WIND_VANE_ATLAS_PATH := (
	"res://assets/sprites/tower/route_wind_vane_imagegen_v4b_atlas.png"
)

const ROUTE_WIND_VANE_ATLAS_COLS := 7

const ROUTE_WIND_VANE_ATLAS_ROWS := 1

const ROUTE_WIND_VANE_ATLAS_FRAMES := 7

const ROUTE_WIND_VANE_FRAME_SIZE := Vector2i(112, 36)

const ROUTE_WIND_VANE_FRAME_CALM := 0

const ROUTE_WIND_VANE_FRAME_LEFT_WEAK := 1

const ROUTE_WIND_VANE_FRAME_RIGHT_WEAK := 4

const ROUTE_PICKUP_BAG_TEXTURE := preload(
	"res://assets/sprites/perks/item_bag_expansion_perk_icon.png"
)

const PLAYFIELD_SIZE := Vector2(760.0, 750.0)

const PAPER := Color("f1dfb8")

const PAPER_DEEP := Color("d7bd88")

const CINNABAR := Color("9e352d")

const CINNABAR_DARK := Color("63241f")

const GOLD := Color("bd8c35")

var _route_wind_vane_atlas_texture: Texture2D = null

var _route_wind_effect_renderer: Object = WeatherEventRenderer.new()

var _route_collision_fx_renderer: Object = TowerAscentRouteCollisionFxRenderer.new()
# 가산 halo/piece 전용 호스트(지도 국면 스코프). 경로 진입 프리웜이 만들고, 드로우 경로는 찾기/지연 부착만 한다.
var _route_collision_fx_host: Node = null
var _route_collision_fx_host_add_pending := false
var _route_collision_layout: Object = BattleViewLayout.new()

var _ember_pickup_drawer: Script = null


func _init(balances: BalanceRenderer) -> void:
	_balances = balances


func get_route_aim_gauge_asset_paths() -> PackedStringArray:
	return PackedStringArray([
		ROUTE_AIM_GAUGE_FAN_PATH,
		ROUTE_AIM_GAUGE_ARROW_PATH,
	])


func get_route_wind_vane_asset_paths() -> PackedStringArray:
	return PackedStringArray([ROUTE_WIND_VANE_ATLAS_PATH])


func get_route_wind_vane_asset_contract() -> Dictionary:
	return {
		"path": ROUTE_WIND_VANE_ATLAS_PATH,
		"cols": ROUTE_WIND_VANE_ATLAS_COLS,
		"rows": ROUTE_WIND_VANE_ATLAS_ROWS,
		"frames": ROUTE_WIND_VANE_ATLAS_FRAMES,
		"frame_size": ROUTE_WIND_VANE_FRAME_SIZE,
		"texture_size": Vector2i(
			ROUTE_WIND_VANE_FRAME_SIZE.x * ROUTE_WIND_VANE_ATLAS_COLS,
			ROUTE_WIND_VANE_FRAME_SIZE.y * ROUTE_WIND_VANE_ATLAS_ROWS
		),
		"frame_order": PackedStringArray([
			"calm",
			"left_weak",
			"left_medium",
			"left_strong",
			"right_weak",
			"right_medium",
			"right_strong",
		]),
	}


func get_route_wind_vane_asset_debug_state() -> Dictionary:
	return {
		"loaded": _route_wind_vane_atlas_texture != null,
		"texture_size": (
			Vector2i(_route_wind_vane_atlas_texture.get_size())
			if _route_wind_vane_atlas_texture != null
			else Vector2i.ZERO
		),
		"texture_class": (
			_route_wind_vane_atlas_texture.get_class()
			if _route_wind_vane_atlas_texture != null
			else ""
		),
	}


func debug_set_route_wind_vane_atlas_texture(texture: Variant) -> void:
	_route_wind_vane_atlas_texture = texture as Texture2D if texture is Texture2D else null


func _draw_route_aim(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	var font := ThemeDB.fallback_font
	_draw_route_wind_effect(canvas, flow, width, height)
	for target_variant in flow.get_route_aim_targets():
		var target: Dictionary = target_variant
		var target_position := _vector2(target.get("position", Vector2.ZERO))
		var target_radius := float(target.get("draw_radius", TowerAscentTuning.TEMP_ROUTE_TARGET_DRAW_RADIUS))
		var target_fill := CINNABAR_DARK if bool(target.get("enraged", false)) else PAPER_DEEP
		canvas.draw_circle(target_position, target_radius, target_fill)
		canvas.draw_circle(target_position, target_radius, CINNABAR, false, 3.0)
		var icon_presentation: Dictionary = target.get("icon_presentation", {})
		var icon_texture_value: Variant = icon_presentation.get("icon_texture", null)
		if icon_texture_value is Texture2D:
			var icon_size := Vector2.ONE * target_radius * 1.72
			canvas.draw_texture_rect(
				icon_texture_value as Texture2D,
				Rect2(target_position - icon_size * 0.5, icon_size),
				false
			)
		else:
			var fallback_label := str(icon_presentation.get(
				"fallback_label",
				target.get("label", "행로")
			))
			var label_rect := Rect2(
				target_position.x - TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_WIDTH * 0.5,
				target_position.y - target_radius - TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_GAP - TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_HEIGHT,
				TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_WIDTH,
				TowerAscentTuning.TEMP_ROUTE_TARGET_LABEL_HEIGHT
			)
			canvas.draw_rect(label_rect, Color(0.04, 0.025, 0.02, 0.86), true)
			canvas.draw_rect(label_rect, GOLD, false, 1.5)
			canvas.draw_string(font, label_rect.position + Vector2(0.0, 21.0), fallback_label, HORIZONTAL_ALIGNMENT_CENTER, label_rect.size.x, 16, PAPER)
	_draw_route_pickups(canvas, flow)
	# 오색 영기 구슬에 끌려오는 보너스는 원래 아이콘 그대로 비행 자리에서 그린다(빛과 꼬리는 호스트 가산 레이어).
	_draw_route_magnet_flights(canvas, flow)
	if canvas is Node and _sync_route_collision_fx_host(canvas as Node, flow, width):
		# 가산 halo/piece 는 전용 호스트 레이어가 그린다(2026-09-19); 보상 문구만 즉시 드로우에 남는다.
		_draw_route_pickup_reward_text(canvas, flow)
	else:
		_draw_route_pickup_feedback(canvas, flow)
		_draw_route_arrival_flash(canvas, flow)
		_draw_route_magnet_fallback(canvas, flow)
	_draw_route_aim_gauge(canvas, flow)
	_draw_route_wind_indicator(canvas, flow, width)
	var hint_x := width * 0.5 - 300.0
	# Zero-margin full bleed puts the persistent top bar over the legacy first
	# baseline. Keep both hints below it; narrow route pixels stay unchanged.
	var hint_y := 64.0 if TowerAscentTuning.PlayfieldWidthPolicy.is_full_bleed(width) else 42.0
	canvas.draw_string(font, Vector2(hint_x, hint_y), TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_ROUTE_AIM_HINT), HORIZONTAL_ALIGNMENT_CENTER, 600.0, 18, PAPER)
	canvas.draw_string(font, Vector2(hint_x, hint_y + 22.0), TowerAscentMapOverlayLocalization.text(TowerAscentMapOverlayLocalization.KEY_ROUTE_RETRY_HINT), HORIZONTAL_ALIGNMENT_CENTER, 600.0, 15, Color(PAPER, 0.82))


func _draw_route_wind_effect(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> int:
	if (
		canvas == null
		or not (canvas is CanvasItem)
		or flow == null
		or not flow.has_method("get_route_wind_visual_state")
	):
		return 0
	if flow.has_method("has_visible_route_wind_indicator"):
		if not bool(flow.has_visible_route_wind_indicator()):
			return 0
	elif (
		not flow.has_method("get_route_wind_model")
		or not TowerAscentRouteWindPolicy.is_indicator_visible(flow.get_route_wind_model())
	):
		return 0
	return _route_wind_effect_renderer.draw_wind_particles(
		flow.get_route_wind_visual_state(),
		canvas as CanvasItem,
		Vector2.ZERO,
		1.0,
		Rect2(0.0, 0.0, width, height)
	)


func debug_draw_route_wind_effect(canvas: Object, flow: Object) -> int:
	return _draw_route_wind_effect(canvas, flow)


func debug_draw_route_aim(canvas: Object, flow: Object, width: float = 760.0, height: float = 750.0) -> void:
	_draw_route_aim(canvas, flow, width, height)


func _draw_route_pickups(canvas: Object, flow: Object) -> void:
	if not flow.has_method("get_route_pickups"):
		return
	for pickup_variant in flow.get_route_pickups():
		var pickup: Dictionary = pickup_variant
		var visual := build_route_pickup_visual_spec(pickup)
		# 오색 영기 구슬은 셰이더 재질을 든 호스트 레이어(없으면 _draw_route_magnet_fallback)가 그린다.
		_draw_route_pickup_icon(
			canvas,
			str(visual.get("kind", "")),
			visual.get("center", Vector2.ZERO),
			float(visual.get("radius", 4.0)),
			float(visual.get("backplate_radius", float(visual.get("radius", 4.0)))),
			float(visual.get("muhon_radius", float(visual.get("radius", 4.0)) * 0.84))
		)


func _draw_route_pickup_icon(
	canvas: Object,
	kind: String,
	center: Vector2,
	radius: float,
	backplate_radius: float,
	muhon_radius: float
) -> void:
	match kind:
		TowerAscentRoutePickupState.KIND_EMBER:
			if _ember_pickup_drawer != null and _ember_pickup_drawer.has_method("draw_ember_pickup"):
				_ember_pickup_drawer.draw_ember_pickup(canvas, center, radius, 1.0)
			else:
				canvas.draw_circle(center, radius, Color(0.25, 0.85, 0.95))
		TowerAscentRoutePickupState.KIND_GOLD:
			_balances._draw_gold_coin_icon(canvas, center, radius * 1.55, 1.0)
		TowerAscentRoutePickupState.KIND_MUHON:
			canvas.draw_circle(center, backplate_radius, Color(0.12, 0.01, 0.035, 0.88))
			canvas.draw_circle(
				center,
				backplate_radius,
				Color(1.0, 0.42, 0.46, 0.92),
				false,
				2.0
			)
			CommonStarpointVisualHost.draw_muhon_fallback(
				canvas,
				center,
				muhon_radius,
				1.0,
				0.92,
				false,
				0.0
			)
		TowerAscentRoutePickupState.KIND_ACTIVE_ITEM:
			canvas.draw_circle(center, radius, Color(CINNABAR_DARK, 0.72))
			canvas.draw_circle(center, radius, GOLD, false, 2.0)
			var icon_size := Vector2.ONE * radius * 1.82
			canvas.draw_texture_rect(
				ROUTE_PICKUP_BAG_TEXTURE,
				Rect2(center - icon_size * 0.5, icon_size),
				false
			)


func debug_draw_route_pickups(canvas: Object, flow: Object) -> void:
	_draw_route_pickups(canvas, flow)


# 오색 영기 구슬에 끌려오는 무혼·불씨·금화·꾸러미: 붙잡혀 떠는 동안과 비행 중에 원래 아이콘을 비행 자리·배율로 그린다.
# 상태 소유 모델을 읽기만 한다(그리기 경로 할당 없음). 도착한 보너스는 그 틱에 지급되고 여기서 빠진다.
func _draw_route_magnet_flights(canvas: Object, flow: Object) -> int:
	var model := _route_magnet_model(flow)
	if not bool(model.get("magnet_active", false)):
		return 0
	var drawn := 0
	for flight_variant in model.get("flights", []):
		var flight: Dictionary = flight_variant
		if int(flight.get("state", TowerAscentRouteMagnetState.STATE_WAITING)) == TowerAscentRouteMagnetState.STATE_ARRIVED:
			continue
		var radius := maxf(4.0, float(flight.get("draw_radius", TowerAscentTuning.TEMP_ROUTE_PICKUP_DRAW_RADIUS))) * float(flight.get("scale", 1.0))
		var flight_position: Vector2 = flight["position"]
		_draw_route_pickup_icon(canvas, str(flight.get("kind", "")), flight_position, radius, radius * 1.02, radius * 0.84)
		drawn += 1
	return drawn


func debug_draw_route_magnet_flights(canvas: Object, flow: Object) -> int:
	return _draw_route_magnet_flights(canvas, flow)


# 호스트가 아직 없거나(지연 부착 첫 프레임) 노드가 아닌 캔버스: 구슬·끌림의 재질 없는 대체 그림.
func _draw_route_magnet_fallback(canvas: Object, flow: Object) -> int:
	var model := _route_magnet_model(flow)
	if model.is_empty():
		return 0
	return _route_collision_fx_renderer.draw_magnet_fallback(canvas, model)


func debug_draw_route_magnet_fallback(canvas: Object, flow: Object) -> int:
	return _draw_route_magnet_fallback(canvas, flow)


func _route_magnet_model(flow: Object) -> Dictionary:
	if flow == null or not flow.has_method("get_route_magnet_visual_model"):
		return {}
	var model: Variant = flow.get_route_magnet_visual_model()
	return model if model is Dictionary else {}


func build_route_pickup_visual_spec(pickup: Dictionary) -> Dictionary:
	var radius := maxf(4.0, float(pickup.get(
		"draw_radius",
		TowerAscentTuning.TEMP_ROUTE_PICKUP_DRAW_RADIUS
	)))
	var kind := str(pickup.get("kind", ""))
	var spec := {
		"kind": kind,
		"center": _vector2(pickup.get("position", Vector2.ZERO)),
		"radius": radius,
	}
	if kind == TowerAscentRoutePickupState.KIND_MUHON:
		# The old 0.52x orb was only ~9 px at route scale and disappeared into
		# the map. Match the gold pickup's readable body size and add a compact
		# high-contrast plate so the violet silhouette survives every backdrop.
		spec["muhon_radius"] = radius * 0.84
		spec["backplate_radius"] = radius * 1.02
	return spec


func _draw_route_pickup_feedback(canvas: Object, flow: Object) -> int:
	if (
		canvas == null
		or flow == null
		or not flow.has_method("get_route_pickup_feedback_draw_models")
	):
		return 0
	var event_models: Array = flow.get_route_pickup_feedback_draw_models()
	var rendered_fragments: int = _route_collision_fx_renderer.draw_pickup_events(
		canvas,
		event_models
	)
	_draw_route_pickup_reward_text_models(canvas, event_models)
	return rendered_fragments


func _draw_route_pickup_reward_text(canvas: Object, flow: Object) -> void:
	if canvas == null or flow == null or not flow.has_method("get_route_pickup_feedback_draw_models"):
		return
	_draw_route_pickup_reward_text_models(canvas, flow.get_route_pickup_feedback_draw_models())


func _draw_route_pickup_reward_text_models(canvas: Object, event_models: Array) -> void:
	for event_variant in event_models:
		if not event_variant is Dictionary:
			continue
		var event: Dictionary = event_variant
		var center: Vector2 = event.get("center", Vector2.ZERO)
		var alpha := clampf(float(event.get("alpha", 0.0)), 0.0, 1.0)
		var is_gold := str(event.get("kind", "")) == TowerAscentRoutePickupFeedbackState.KIND_GOLD
		var core_color: Color = (
			TowerAscentRouteCollisionFxRenderer.GOLD_CORE
			if is_gold
			else TowerAscentRouteCollisionFxRenderer.MUHON_CORE
		)
		if canvas.has_method("draw_string"):
			var reward_text := str(event.get("reward_text", ""))
			var reward_font := ThemeDB.fallback_font
			if not reward_text.is_empty() and reward_font != null:
				var reward_offset_y := float(event.get("reward_offset_y", 0.0))
				var reward_position := center + Vector2(-42.0, -30.0 + reward_offset_y)
				if canvas.has_method("draw_string_outline"):
					canvas.draw_string_outline(
						reward_font,
						reward_position,
						reward_text,
						HORIZONTAL_ALIGNMENT_CENTER,
						84.0,
						18,
						3,
						Color(0.10, 0.06, 0.02, alpha * 0.78)
					)
				canvas.draw_string(
					reward_font,
					reward_position,
					reward_text,
					HORIZONTAL_ALIGNMENT_CENTER,
					84.0,
					18,
					Color(core_color, alpha)
				)


func debug_draw_route_pickup_feedback(canvas: Object, flow: Object) -> int:
	return _draw_route_pickup_feedback(canvas, flow)


# 경로 진입(_enter_route_aim) 시 flow 가 부른다: 호스트 노드 그래프를 드로우 경로 밖에서 만든다.
func prewarm_route_collision_fx_host(owner: Object) -> Node:
	if not (owner is Node):
		return null
	var host: Node = _get_route_collision_fx_host(owner as Node, false)
	if host != null and host.has_method("prewarm_runtime_nodes"):
		host.prewarm_runtime_nodes()
	return host


# ROUTE_AIM 밖 프레임: 호스트를 내린다(경로 표현이 더는 sync 하지 않으므로 여기서 닫아야 잔상이 없다).
func hide_route_collision_fx_host() -> void:
	if _route_collision_fx_host != null and is_instance_valid(_route_collision_fx_host) and _route_collision_fx_host.visible:
		_route_collision_fx_host.set_active(false)


func get_route_collision_fx_host() -> Node:
	return _route_collision_fx_host if _route_collision_fx_host != null and is_instance_valid(_route_collision_fx_host) else null


# 프레임당 1회(ROUTE_AIM). 호스트가 트리에 없으면(첫 지연 부착 프레임) false → 호출자가 즉시 드로우로 폴백한다.
func _sync_route_collision_fx_host(canvas: Node, flow: Object, width: float) -> bool:
	var host: Node = _get_route_collision_fx_host(canvas, true)
	if host == null or not host.has_method("sync") or not host.is_inside_tree():
		return false
	var pickup_models: Array = (
		flow.get_route_pickup_feedback_draw_models()
		if flow != null and flow.has_method("get_route_pickup_feedback_draw_models")
		else []
	)
	var arrival_model: Dictionary = (
		flow.get_route_arrival_flash_visual_model()
		if flow != null and flow.has_method("get_route_arrival_flash_visual_model")
		else {}
	)
	var layout: Dictionary = {}
	if canvas is CanvasItem:
		layout = _route_collision_layout.build_game_layout((canvas as CanvasItem).get_viewport_rect().size, width, PLAYFIELD_SIZE.y)
	host.sync(_route_collision_fx_renderer, pickup_models, arrival_model, {
		"game_offset": layout.get("game_offset", Vector2.ZERO),
		"render_scale": layout.get("render_scale", 1.0),
		"width": width,
	}, _route_magnet_model(flow))
	return true


func _get_route_collision_fx_host(canvas: Node, deferred: bool) -> Node:
	if _route_collision_fx_host != null and is_instance_valid(_route_collision_fx_host) and not _route_collision_fx_host.is_queued_for_deletion():
		return _route_collision_fx_host
	_route_collision_fx_host = null
	_route_collision_fx_host_add_pending = false
	var existing: Node = BattleFxRegistry.find_host(canvas, TowerRouteCollisionFxHost.HOST_NAME)
	if existing != null and is_instance_valid(existing) and not existing.is_queued_for_deletion():
		_route_collision_fx_host = existing
		return _route_collision_fx_host
	_route_collision_fx_host = TowerRouteCollisionFxHost.new()
	_route_collision_fx_host.name = TowerRouteCollisionFxHost.HOST_NAME
	_route_collision_fx_host.visible = false
	if deferred:
		if not _route_collision_fx_host_add_pending:
			_route_collision_fx_host_add_pending = true
			_route_collision_fx_host.attach_to_canvas(canvas, true)
	else:
		_route_collision_fx_host.attach_to_canvas(canvas, false)
	return _route_collision_fx_host


func _draw_route_arrival_flash(canvas: Object, flow: Object) -> int:
	if (
		canvas == null
		or flow == null
		or not flow.has_method("get_route_arrival_flash_visual_model")
	):
		return 0
	var model: Dictionary = flow.get_route_arrival_flash_visual_model()
	return _route_collision_fx_renderer.draw_arrival_flash(canvas, model)


func debug_draw_route_arrival_flash(canvas: Object, flow: Object) -> int:
	return _draw_route_arrival_flash(canvas, flow)


func get_route_collision_fx_debug_snapshot() -> Dictionary:
	return _route_collision_fx_renderer.get_debug_snapshot()


func get_route_collision_fx_prewarm_debug_snapshot() -> Dictionary:
	return TowerAscentRouteCollisionFxRenderer.get_prewarm_debug_snapshot()


func _draw_route_wind_indicator(canvas: Object, flow: Object, width: float = 760.0) -> void:
	if (
		not flow.has_method("get_route_aim_gauge_model")
		or not flow.has_method("get_route_wind_model")
	):
		return
	# GRT-043: calm route entries exit before the gauge/wind draw models are
	# built. A gate inside the panel painter would still build-then-discard.
	if flow.has_method("has_visible_route_wind_indicator"):
		if not bool(flow.has_visible_route_wind_indicator()):
			return
	elif not TowerAscentRouteWindPolicy.is_indicator_visible(
		flow.get_route_wind_model()
	):
		return
	var gauge_model: Dictionary = flow.get_route_aim_gauge_model()
	if not bool(gauge_model.get("visible", false)):
		return
	_draw_route_wind_indicator_model(
		canvas,
		_vector2(gauge_model.get("origin", Vector2.ZERO)),
		flow.get_route_wind_model(),
		width
	)


func debug_draw_route_wind_indicator(
	canvas: Object,
	origin: Vector2,
	wind_model: Dictionary
) -> void:
	_draw_route_wind_indicator_model(canvas, origin, wind_model)


func debug_draw_route_wind_from_flow(canvas: Object, flow: Object) -> void:
	_draw_route_wind_indicator(canvas, flow)


func _draw_route_wind_indicator_model(
	canvas: Object,
	origin: Vector2,
	wind_model: Dictionary,
	width: float = 760.0
) -> void:
	if not TowerAscentRouteWindPolicy.is_indicator_visible(wind_model):
		return
	var panel := _route_wind_panel_rect(origin, width)
	var frame_index := resolve_route_wind_vane_frame_index(wind_model)
	if _draw_route_wind_vane_atlas_frame(canvas, panel, frame_index):
		return
	_draw_route_wind_indicator_procedural(canvas, panel, wind_model)


func debug_draw_route_wind_vane_atlas_frame(
	canvas: Object,
	origin: Vector2,
	frame_index: int
) -> bool:
	return _draw_route_wind_vane_atlas_frame(
		canvas,
		_route_wind_panel_rect(origin),
		frame_index
	)


func resolve_route_wind_vane_frame_index(wind_model: Dictionary) -> int:
	var direction := clampi(int(wind_model.get("direction", 0)), -1, 1)
	var strength_level := clampi(int(wind_model.get("strength_level", 0)), 0, 3)
	if direction < 0 and strength_level > 0:
		return ROUTE_WIND_VANE_FRAME_LEFT_WEAK + strength_level - 1
	if direction > 0 and strength_level > 0:
		return ROUTE_WIND_VANE_FRAME_RIGHT_WEAK + strength_level - 1
	return ROUTE_WIND_VANE_FRAME_CALM


func _route_wind_panel_rect(origin: Vector2, width: float = 760.0) -> Rect2:
	var panel_size := TowerAscentTuning.TEMP_ROUTE_WIND_PANEL_SIZE
	var panel_x := (
		origin.x
		+ TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_RADIUS
		+ TowerAscentTuning.TEMP_ROUTE_WIND_PANEL_GAP
	)
	if panel_x + panel_size.x > width - 12.0:
		panel_x = (
			origin.x
			- TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_RADIUS
			- TowerAscentTuning.TEMP_ROUTE_WIND_PANEL_GAP
			- panel_size.x
		)
	return Rect2(
		Vector2(panel_x, origin.y - panel_size.y * 0.5),
		panel_size
	)


func _draw_route_wind_vane_atlas_frame(
	canvas: Object,
	panel: Rect2,
	frame_index: int
) -> bool:
	if (
		_route_wind_vane_atlas_texture == null
		or not canvas.has_method("draw_texture_rect_region")
		or frame_index < 0
		or frame_index >= ROUTE_WIND_VANE_ATLAS_FRAMES
	):
		return false
	var expected_texture_size := Vector2(
		float(ROUTE_WIND_VANE_FRAME_SIZE.x * ROUTE_WIND_VANE_ATLAS_COLS),
		float(ROUTE_WIND_VANE_FRAME_SIZE.y * ROUTE_WIND_VANE_ATLAS_ROWS)
	)
	if _route_wind_vane_atlas_texture.get_size() != expected_texture_size:
		return false
	var source_rect := Rect2(
		Vector2(
			float(frame_index * ROUTE_WIND_VANE_FRAME_SIZE.x),
			0.0
		),
		Vector2(ROUTE_WIND_VANE_FRAME_SIZE)
	)
	# draw_texture_rect_region consumes pixel source rects directly. No
	# draw_polygon UVs are involved, so GRT-033 normalization cannot regress.
	canvas.draw_texture_rect_region(
		_route_wind_vane_atlas_texture,
		panel,
		source_rect
	)
	return true


func _draw_route_wind_indicator_procedural(
	canvas: Object,
	panel: Rect2,
	wind_model: Dictionary
) -> void:
	var center := panel.get_center()
	canvas.draw_rect(panel, Color(0.04, 0.025, 0.02, 0.88), true)
	canvas.draw_rect(panel, GOLD, false, 1.5)
	canvas.draw_line(
		Vector2(panel.position.x + 10.0, center.y),
		Vector2(panel.end.x - 10.0, center.y),
		Color(PAPER, 0.42),
		1.5,
		true
	)
	var direction := clampi(int(wind_model.get("direction", 0)), -1, 1)
	var strength_level := clampi(int(wind_model.get("strength_level", 0)), 0, 3)
	var cell_size := TowerAscentTuning.TEMP_ROUTE_WIND_STRENGTH_CELL_SIZE
	var cell_gap := TowerAscentTuning.TEMP_ROUTE_WIND_STRENGTH_CELL_GAP
	for side in [-1, 1]:
		for level in range(1, 4):
			var distance := 12.0 + float(level - 1) * (cell_size.x + cell_gap)
			var cell_center := center + Vector2(float(side) * distance, 10.0)
			var cell := Rect2(cell_center - cell_size * 0.5, cell_size)
			var active: bool = direction == int(side) and level <= strength_level
			if active:
				canvas.draw_rect(cell, Color(CINNABAR, 0.92), true)
			else:
				canvas.draw_rect(cell, Color(PAPER, 0.34), false, 1.0)
	canvas.draw_circle(center, 3.5, Color("fff1a6"))
	if direction == 0 or strength_level == 0:
		canvas.draw_circle(center, 8.0, Color(GOLD, 0.72), false, 1.5)
		return
	var arrow_direction := Vector2(float(direction), 0.0)
	var arrow_tip := center + arrow_direction * 42.0
	var arrow_base := center + arrow_direction * 12.0
	var perpendicular := Vector2(0.0, 1.0)
	canvas.draw_colored_polygon(
		PackedVector2Array([
			arrow_tip,
			arrow_base + perpendicular * 6.0,
			arrow_base - perpendicular * 6.0,
		]),
		Color("ffcf59")
	)


func _draw_route_aim_gauge(canvas: Object, flow: Object) -> void:
	_draw_route_aim_gauge_with_textures(
		canvas,
		flow,
		ROUTE_AIM_GAUGE_FAN_TEXTURE,
		ROUTE_AIM_GAUGE_ARROW_TEXTURE
	)


func debug_draw_route_aim_gauge_with_textures(
	canvas: Object,
	flow: Object,
	fan_texture: Variant,
	arrow_texture: Variant
) -> void:
	_draw_route_aim_gauge_with_textures(canvas, flow, fan_texture, arrow_texture)


func _draw_route_aim_gauge_with_textures(
	canvas: Object,
	flow: Object,
	fan_texture: Variant,
	arrow_texture: Variant
) -> void:
	if not flow.has_method("get_route_aim_gauge_model"):
		return
	var model: Dictionary = flow.get_route_aim_gauge_model()
	if not bool(model.get("visible", false)):
		return
	var origin := _vector2(model.get("origin", Vector2.ZERO))
	var radius := TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_RADIUS
	var min_angle := deg_to_rad(float(model.get(
		"min_degrees",
		TowerAscentTuning.TEMP_ROUTE_AIM_MIN_DEGREES
	)))
	var max_angle := deg_to_rad(float(model.get(
		"max_degrees",
		TowerAscentTuning.TEMP_ROUTE_AIM_MAX_DEGREES
	)))
	var angle := deg_to_rad(float(model.get("angle_degrees", 0.0)))
	if not (fan_texture is Texture2D) or not (arrow_texture is Texture2D):
		_draw_route_aim_gauge_procedural(
			canvas,
			origin,
			radius,
			min_angle,
			max_angle,
			angle
		)
		return
	var fan := fan_texture as Texture2D
	var arrow := arrow_texture as Texture2D
	var texture_scale := (
		radius / TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_TEXTURE_RADIUS_PX
	)
	var fan_size := fan.get_size() * texture_scale
	var fan_pivot := fan_size * TowerAscentTuning.TEMP_ROUTE_AIM_GAUGE_PIVOT_RATIO
	canvas.draw_texture_rect(
		fan,
		Rect2(origin - fan_pivot, fan_size),
		false,
		Color.WHITE,
		false
	)
	var arrow_direction := Vector2(sin(angle), -cos(angle))
	var arrow_center := (
		origin
		+ arrow_direction
		* radius
		* TowerAscentTuning.TEMP_ROUTE_AIM_ARROW_ORBIT_RATIO
	)
	var arrow_half_size := arrow.get_size() * texture_scale * 0.5
	var axis_x := Vector2(cos(angle), sin(angle))
	var axis_y := Vector2(-axis_x.y, axis_x.x)
	var points := PackedVector2Array([
		arrow_center - axis_x * arrow_half_size.x - axis_y * arrow_half_size.y,
		arrow_center + axis_x * arrow_half_size.x - axis_y * arrow_half_size.y,
		arrow_center + axis_x * arrow_half_size.x + axis_y * arrow_half_size.y,
		arrow_center - axis_x * arrow_half_size.x + axis_y * arrow_half_size.y,
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0),
		Vector2(0.0, 1.0),
	])
	canvas.draw_polygon(
		points,
		PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]),
		uvs,
		arrow
	)


func _draw_route_aim_gauge_procedural(
	canvas: Object,
	origin: Vector2,
	radius: float,
	min_angle: float,
	max_angle: float,
	angle: float
) -> void:
	var outer_fan := _build_route_aim_fan(origin, radius, min_angle, max_angle, 28)
	var inner_fan := _build_route_aim_fan(origin, radius - 8.0, min_angle, max_angle, 28)
	canvas.draw_colored_polygon(outer_fan, Color(CINNABAR_DARK, 0.42))
	canvas.draw_colored_polygon(inner_fan, Color(GOLD, 0.18))
	canvas.draw_arc(
		origin,
		radius + 3.0,
		-PI * 0.5 + min_angle,
		-PI * 0.5 + max_angle,
		28,
		Color(CINNABAR, 0.16),
		12.0,
		true
	)
	canvas.draw_arc(
		origin,
		radius,
		-PI * 0.5 + min_angle,
		-PI * 0.5 + max_angle,
		28,
		Color(GOLD, 0.88),
		3.0,
		true
	)
	for tick_index in range(7):
		var ratio := float(tick_index) / 6.0
		var tick_angle := lerpf(min_angle, max_angle, ratio)
		var tick_direction := Vector2(sin(tick_angle), -cos(tick_angle))
		canvas.draw_line(
			origin + tick_direction * (radius - 10.0),
			origin + tick_direction * (radius - 3.0),
			Color(PAPER, 0.58),
			2.0,
			true
		)
	var arrow_direction := Vector2(sin(angle), -cos(angle))
	var arrow_end := origin + arrow_direction * (radius - 6.0)
	canvas.draw_line(origin, arrow_end, Color(CINNABAR, 0.25), 10.0, true)
	canvas.draw_line(origin, arrow_end, Color("ffcf59"), 4.0, true)
	var perpendicular := Vector2(-arrow_direction.y, arrow_direction.x)
	var arrow_head := PackedVector2Array([
		arrow_end + arrow_direction * 7.0,
		arrow_end - arrow_direction * 5.0 + perpendicular * 5.0,
		arrow_end - arrow_direction * 5.0 - perpendicular * 5.0,
	])
	canvas.draw_colored_polygon(arrow_head, Color("fff1a6"))
	canvas.draw_circle(origin, 6.0, Color(CINNABAR, 0.28))
	canvas.draw_circle(origin, 3.0, Color("fff1a6"))


func _build_route_aim_fan(
	origin: Vector2,
	radius: float,
	min_angle: float,
	max_angle: float,
	segments: int
) -> PackedVector2Array:
	var points := PackedVector2Array([origin])
	for index in range(segments + 1):
		var ratio := float(index) / float(segments)
		var angle := lerpf(min_angle, max_angle, ratio)
		points.append(origin + Vector2(sin(angle), -cos(angle)) * radius)
	return points


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO
