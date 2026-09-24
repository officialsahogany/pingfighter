extends RefCounted

# Owns training-stage artwork, prepared resources and drawing.
# The flow renderer retains modal dispatch and the existing boot-step order.

const CharacterInfoOverlayTextureDrawer := preload(
	"res://scripts/hud/character_info_overlay_texture_drawer.gd"
)

const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)

const TowerTrainingUiArtCatalog := preload(
	"res://scripts/tower_ascent/tower_training_ui_art_catalog.gd"
)

const TowerTrainingPetalDrift := preload(
	"res://scripts/tower_ascent/tower_training_petal_drift_renderer.gd"
)

const TowerAscentNodeModalLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_node_modal_localization.gd"
)

const ImpactFlareTextureCache := preload(
	"res://scripts/effects/impact_flare_texture_cache.gd"
)

# 수련장 C02 도장 무드(2026-09-21): 무대 명판·제목 장식·카드 초점 후광·꽃잎 드리프트.
# 기준 캔버스(760x750) 단위이며 content_scale 로 곱한다.
const TRAINING_STAGE_PLAQUE_HEIGHT := 20.0
const TRAINING_STAGE_PLAQUE_PAD_X := 22.0
const TRAINING_STAGE_PLAQUE_FONT_SIZE := 12
const TRAINING_STAGE_PLAQUE_TOP_OVERHANG := 11.0
const TRAINING_TITLE_FLOURISH_HEIGHT := 22.0
const TRAINING_TITLE_FLOURISH_ASPECT := 512.0 / 160.0
const TRAINING_TITLE_FLOURISH_GAP := 12.0
const TRAINING_TITLE_SEAL_SIZE := 20.0
const TRAINING_TITLE_SEAL_GAP := 8.0
const TRAINING_CARD_FOCUS_HALO_GROW := 24.0
const TRAINING_CARD_FOCUS_HALO_ALPHA := 0.9
const TRAINING_CARD_FOCUS_HALO_TEXTURE_SIZE := Vector2i(128, 64)
const TRAINING_CARD_FOCUS_HALO_TEXTURE_BAND := 28.0
const TRAINING_CARD_FOCUS_HALO_COLOR := Color(1.0, 0.72, 0.28, 1.0)
const TRAINING_CARD_FOCUS_SELECTED_STRENGTH := 0.62

const TRAINING_DUMMY_TEXTURE_PATH := (
	"res://assets/sprites/tower/noncombat/training_dummy_imagegen_v1.png"
)

const TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH := (
	"res://assets/ui/tower_training_gauge/tower_training_gauge_frame_imagegen_v1.png"
)

const TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH := (
	"res://assets/ui/tower_training_gauge/tower_training_gauge_pointer_imagegen_v2.png"
)

const TRAINING_HANJI_SURFACE_TEXTURE_PATH := (
	"res://assets/sprites/hud/stage1_layered_cyber_hanji_base_imagegen_v1.png"
)

const TRAINING_LEDGER_FRAME_TEXTURE_PATH := (
	"res://assets/ui/character_select_chrome/hwangyeokjeon/scroll_frame_9p.png"
)

const TRAINING_DUMMY_TEXTURE_SIZE := Vector2i(256, 256)

const TRAINING_DUMMY_TEXTURE_PIVOT := Vector2(128.0, 236.0)

const TRAINING_DUMMY_VISIBLE_BOUNDS := Rect2i(54, 64, 148, 172)

const TRAINING_DUMMY_FLOOR_OFFSET_PX := 13.0

# 휘두르는 캐릭터의 인형 타격점(인형 발바닥 피벗 기준, 기준 캔버스 단위).
const TRAINING_DUMMY_IMPACT_LOCAL_POINT := Vector2(-34.0, -104.0)

# 호란 수련 사격(사용자 2026-09-24): 총구 불꽃·화약 연기·날아가는 철환을 선 없이 빛 조각(프리웜한
# 글로우 텍스처)으로만 그린다. 철환 금빛 = 전투 단총통 탄(commando_firearm_profile_catalog pistol).
const TRAINING_SHOT_CELL_SIZE := 160.0
const TRAINING_SHOT_BULLET_COLOR := Color(0.96, 0.82, 0.36, 1.0)
const TRAINING_SHOT_CORE_COLOR := Color(1.0, 0.95, 0.80, 1.0)
const TRAINING_SHOT_FLASH_COLOR := Color(1.0, 0.60, 0.22, 1.0)
const TRAINING_SHOT_SMOKE_COLOR := Color(0.80, 0.76, 0.70, 1.0)
const TRAINING_SHOT_TRAIL_STEPS := 12
const TRAINING_SHOT_TRAIL_LENGTH := 44.0

const TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE := Vector2(1593.0, 156.0)

const TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT := 174.0

const TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP := 60.0

const TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT := 173.0

const TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM := 51.0

const TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE := Vector2(218.0, 918.0)

const TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO := 43.0 / 29.0

var _training_dummy_texture: Texture2D = null

var _training_timing_gauge_frame_texture: Texture2D = null

var _training_timing_gauge_pointer_texture: Texture2D = null

var _training_hanji_surface_texture: Texture2D = null

var _training_ledger_frame_texture: Texture2D = null

var _training_ui_art_catalog: Object = TowerTrainingUiArtCatalog.new()

var _training_ui_c01_last_draw_receipt: Dictionary = {}

var _training_petal_drift: Object = TowerTrainingPetalDrift.new()

var _training_card_focus_halo_texture: Texture2D = null

var _training_stage_plaque_last_rect := Rect2()

var _training_shot_draw_count := 0

var _training_shot_last_muzzle := Vector2.ZERO

var _training_shot_last_impact := Vector2.ZERO


func prewarm_training_ui_art_assets() -> Dictionary:
	var state: Dictionary = _training_ui_art_catalog.prewarm_all()
	# 도장 무드 동반 자산: 꽃잎 아틀라스(승리 진달래와 공유, 멱등)와 카드 초점
	# 후광 텍스처. 둘 다 부트 스텝에서 한 번만 만들고 draw 는 소비만 한다(GRT-003).
	TowerTrainingPetalDrift.prewarm()
	if _training_card_focus_halo_texture == null:
		_training_card_focus_halo_texture = _bake_training_card_focus_halo_texture()
	state["petal_drift_ready"] = TowerTrainingPetalDrift.is_ready()
	state["card_focus_halo_ready"] = _training_card_focus_halo_texture != null
	return state


func get_training_dojo_debug_state() -> Dictionary:
	return {
		"petal_drift_ready": TowerTrainingPetalDrift.is_ready(),
		"card_focus_halo_ready": _training_card_focus_halo_texture != null,
		"stage_interior_ready": _training_ui_art_catalog.has_optional_texture(
			TowerTrainingUiArtCatalog.ROLE_STAGE_INTERIOR_C02
		),
		"title_flourish_ready": _training_ui_art_catalog.has_optional_texture(
			TowerTrainingUiArtCatalog.ROLE_TITLE_FLOURISH_C02
		),
		"title_seal_ready": _training_ui_art_catalog.has_optional_texture(
			TowerTrainingUiArtCatalog.ROLE_TITLE_SEAL_C02
		),
		"background_c02_ready": _training_ui_art_catalog.has_optional_texture(
			TowerTrainingUiArtCatalog.ROLE_BACKGROUND_C02
		),
		"stage_plaque_last_rect": _training_stage_plaque_last_rect,
	}


static func _bake_training_card_focus_halo_texture() -> Texture2D:
	# 카드 비율(2:1)의 후광 원판. 둥근 사각 SDF 로 가장자리 BAND px 동안 알파가
	# 0→1 로 매끈하게 차오르고 중심은 가득 찬다. 카드 rect 보다 GROW 만큼 키워
	# 늘려 그리면 실루엣 바깥에는 램프의 바깥쪽 절반만 남아 "실루엣에서 가장 밝고
	# 바깥으로 꺼지는 빛" 이 된다. 크롬 투명 여백 안쪽도 이미 램프 위라 상자 모서리가
	# 드러나지 않는다(UI-008 / GRT-057). 중심부는 페인티드 크롬에 가린다.
	var size := TRAINING_CARD_FOCUS_HALO_TEXTURE_SIZE
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var band := TRAINING_CARD_FOCUS_HALO_TEXTURE_BAND
	for y in range(size.y):
		for x in range(size.x):
			var edge_x := minf(float(x) + 0.5, float(size.x - x) - 0.5)
			var edge_y := minf(float(y) + 0.5, float(size.y - y) - 0.5)
			var out_x := maxf(0.0, band - edge_x)
			var out_y := maxf(0.0, band - edge_y)
			var dist := sqrt(out_x * out_x + out_y * out_y)
			var t := clampf(1.0 - dist / band, 0.0, 1.0)
			var alpha := t * t * (3.0 - 2.0 * t)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


func get_training_ui_art_debug_state() -> Dictionary:
	return _training_ui_art_catalog.get_debug_state()


func get_training_ui_c01_last_draw_receipt() -> Dictionary:
	return _training_ui_c01_last_draw_receipt.duplicate(true)


func prewarm_training_hanji_chrome_assets() -> void:
	# Flow state owns this renderer before a node modal can draw, so the hanji
	# chrome textures resolve here (GRT-028: no draw-frame prep) and feed the
	# shared static drawer used by the character info overlay.
	_training_hanji_surface_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_HANJI_SURFACE_TEXTURE_PATH,
		"Training hanji surface texture is missing; keeping the flat modal chrome",
		"Training hanji surface texture failed to load; keeping the flat modal chrome"
	)
	_training_ledger_frame_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_LEDGER_FRAME_TEXTURE_PATH,
		"Training ledger frame texture is missing; keeping the flat modal chrome",
		"Training ledger frame texture failed to load; keeping the flat modal chrome"
	)
	CharacterInfoOverlayTextureDrawer.set_hanji_surface_texture(
		_training_hanji_surface_texture
	)
	CharacterInfoOverlayTextureDrawer.set_ornate_ledger_frame_texture(
		_training_ledger_frame_texture
	)


func get_training_hanji_chrome_debug_state() -> Dictionary:
	return {
		"surface_loaded": _training_hanji_surface_texture != null,
		"frame_loaded": _training_ledger_frame_texture != null,
		"render_mode": (
			"hanji"
			if _training_hanji_surface_texture != null
				and _training_ledger_frame_texture != null
			else "flat_fallback"
		),
	}


func prewarm_training_dummy_asset() -> void:
	# Flow state owns this renderer before a node modal can draw. Resolve the
	# approved bitmap here so neither the idle modal nor a strike frame performs
	# file lookup, decoding, or cache insertion.
	# 호란 수련 사격의 빛 조각 텍스처도 여기서 굽는다(전투 렌더러가 이미 구웠으면 즉시 반환, GRT-063).
	ImpactFlareTextureCache.prewarm()
	_training_dummy_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_DUMMY_TEXTURE_PATH,
		"Tower training dummy bitmap is missing; using the procedural fallback",
		"Tower training dummy bitmap failed to load; using the procedural fallback"
	)


func get_training_dummy_asset_paths() -> PackedStringArray:
	return PackedStringArray([TRAINING_DUMMY_TEXTURE_PATH])


func get_training_dummy_asset_contract() -> Dictionary:
	return {
		"path": TRAINING_DUMMY_TEXTURE_PATH,
		"texture_size": TRAINING_DUMMY_TEXTURE_SIZE,
		"pivot": TRAINING_DUMMY_TEXTURE_PIVOT,
		"visible_bounds": TRAINING_DUMMY_VISIBLE_BOUNDS,
		"floor_offset_px": TRAINING_DUMMY_FLOOR_OFFSET_PX,
	}


func get_training_dummy_asset_debug_state() -> Dictionary:
	return {
		"loaded": _training_dummy_texture != null,
		"render_mode": "bitmap" if _training_dummy_texture != null else "procedural_fallback",
		"texture_size": (
			Vector2i(_training_dummy_texture.get_size())
			if _training_dummy_texture != null
			else Vector2i.ZERO
		),
		"texture_class": (
			_training_dummy_texture.get_class()
			if _training_dummy_texture != null
			else ""
		),
	}


func debug_set_training_dummy_texture(texture: Variant) -> void:
	_training_dummy_texture = texture as Texture2D if texture is Texture2D else null


func prewarm_training_timing_gauge_assets() -> void:
	# The flow state constructs this renderer before the training modal can draw.
	# Resolve the approved frame and moving pointer here so the active gauge only consumes
	# cached textures and never performs file lookup or decoding in _draw.
	_training_timing_gauge_frame_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH,
		"Tower training timing-gauge frame is missing; using the procedural fallback",
		"Tower training timing-gauge frame failed to load; using the procedural fallback"
	)
	_training_timing_gauge_pointer_texture = ProjectResourceLoader.load_imported_texture(
		TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH,
		"Tower training timing-gauge pointer is missing; using the procedural fallback",
		"Tower training timing-gauge pointer failed to load; using the procedural fallback"
	)


func get_training_timing_gauge_asset_paths() -> PackedStringArray:
	return PackedStringArray([
		TRAINING_TIMING_GAUGE_FRAME_TEXTURE_PATH,
		TRAINING_TIMING_GAUGE_POINTER_TEXTURE_PATH,
	])


func get_training_timing_gauge_asset_contract() -> Dictionary:
	return {
		"frame_source_size": Vector2i(TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE),
		"frame_slice_margins": Vector4(
			TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
		),
		"pointer_source_size": Vector2i(TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE),
		"runtime_gauge_size": Vector2i(357, 29),
		"pointer_height_ratio": TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO,
	}


func get_training_timing_gauge_asset_debug_state() -> Dictionary:
	return {
		"loaded": _has_training_timing_gauge_assets(),
		"render_mode": (
			"bitmap"
			if _has_training_timing_gauge_assets()
			else "procedural_fallback"
		),
		"frame_loaded": _training_timing_gauge_frame_texture != null,
		"pointer_loaded": _training_timing_gauge_pointer_texture != null,
		"frame_size": _texture_size(_training_timing_gauge_frame_texture),
		"pointer_size": _texture_size(_training_timing_gauge_pointer_texture),
	}


func debug_set_training_timing_gauge_textures(
	frame_texture: Variant,
	pointer_texture: Variant
) -> void:
	_training_timing_gauge_frame_texture = (
		frame_texture as Texture2D if frame_texture is Texture2D else null
	)
	_training_timing_gauge_pointer_texture = (
		pointer_texture as Texture2D if pointer_texture is Texture2D else null
	)


func _has_training_timing_gauge_assets() -> bool:
	return (
		_training_timing_gauge_frame_texture != null
		and _training_timing_gauge_pointer_texture != null
	)


static func build_training_timing_gauge_track_rect(gauge_rect: Rect2) -> Rect2:
	# The authored frame's transparent opening is exactly its nine-patch center.
	# Reuse that destination rect for the live track so zone pixels cannot show
	# through transparent parts of the top/bottom rails (feedback5 1, GRT-018).
	if not gauge_rect.has_area():
		return Rect2(gauge_rect.position, Vector2.ZERO)
	var frame_scale := gauge_rect.size.y / TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
	var left_width := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT * frame_scale,
		gauge_rect.size.x * 0.45
	)
	var right_width := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT * frame_scale,
		gauge_rect.size.x * 0.45
	)
	var top_height := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP * frame_scale,
		gauge_rect.size.y * 0.45
	)
	var bottom_height := minf(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM * frame_scale,
		gauge_rect.size.y * 0.45
	)
	return Rect2(
		gauge_rect.position + Vector2(left_width, top_height),
		Vector2(
			maxf(0.0, gauge_rect.size.x - left_width - right_width),
			maxf(0.0, gauge_rect.size.y - top_height - bottom_height)
		)
	)


static func build_training_timing_gauge_zone_layout(
	track_rect: Rect2,
	great_left_start: float,
	critical_start: float,
	critical_end: float,
	great_right_end: float,
	erosion_px: float
) -> Dictionary:
	# GRT-018: project only the state-owned zone boundaries. The renderer must
	# neither recompute judgment widths nor let any fill escape the live track.
	if not track_rect.has_area():
		return {"zone_rects": [], "inset_zone_rects": []}
	var safe_great_left_start := clampf(great_left_start, 0.0, 1.0)
	var safe_critical_start := clampf(critical_start, safe_great_left_start, 1.0)
	var safe_critical_end := clampf(critical_end, safe_critical_start, 1.0)
	var safe_great_right_end := clampf(great_right_end, safe_critical_end, 1.0)
	var zone_rects: Array[Rect2] = [
		_training_timing_segment_rect(
			track_rect,
			safe_great_left_start,
			safe_critical_start
		),
		_training_timing_segment_rect(track_rect, safe_critical_start, safe_critical_end),
		_training_timing_segment_rect(track_rect, safe_critical_end, safe_great_right_end),
	]
	var inset_zone_rects: Array[Rect2] = []
	for zone_rect in zone_rects:
		inset_zone_rects.append(_training_timing_eroded_rect(zone_rect, erosion_px))
	return {
		"zone_rects": zone_rects,
		"inset_zone_rects": inset_zone_rects,
	}


func _draw_training_backdrop(canvas: CanvasItem, rect: Rect2, accent: Color) -> void:
	var horizon_y := rect.position.y + rect.size.y * 0.55
	canvas.draw_circle(
		rect.position + Vector2(rect.size.x * 0.78, rect.size.y * 0.22),
		rect.size.y * 0.095,
		Color(accent, 0.24)
	)
	canvas.draw_rect(
		Rect2(Vector2(rect.position.x, horizon_y), Vector2(rect.size.x, rect.end.y - horizon_y)),
		Color("2b1d17"),
		true
	)
	for index in range(11):
		var y := lerpf(horizon_y, rect.end.y, float(index) / 10.0)
		canvas.draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(accent, 0.12), 2.0)
	for side_value in [-1.0, 1.0]:
		var side: float = float(side_value)
		var x: float = rect.get_center().x + side * rect.size.x * 0.34
		canvas.draw_rect(Rect2(Vector2(x - 16.0, rect.position.y), Vector2(32.0, rect.size.y)), Color("3b2018"), true)
		canvas.draw_rect(Rect2(Vector2(x - 22.0, rect.position.y + rect.size.y * 0.16), Vector2(44.0, 16.0)), accent, true)


func _draw_training_stage_layout(
	canvas: CanvasItem,
	model: Dictionary,
	content_scale: float,
	render_context: Dictionary = {}
) -> void:
	var stage_rect: Rect2 = model.get("training_stage_rect", Rect2())
	if not stage_rect.has_area():
		return
	var presentation: Object = render_context.get("training_stage_presentation", null)
	var visual_model: Dictionary = (
		presentation.get_visual_model()
		if presentation != null and presentation.has_method("get_visual_model")
		else {}
	)
	var timing_presentation: Object = render_context.get(
		"training_timing_presentation",
		null
	)
	var timing_model: Dictionary = (
		timing_presentation.get_visual_model()
		if timing_presentation != null
		and timing_presentation.has_method("get_visual_model")
		else {}
	)
	var shake_offset: Vector2 = _vector2(
		visual_model.get("stage_shake_offset", Vector2.ZERO)
	) * content_scale
	var shaken_stage_rect := Rect2(stage_rect.position + shake_offset, stage_rect.size)
	var uses_training_c01: bool = _training_ui_art_catalog.is_ready()
	var stage_content_rect := shaken_stage_rect
	var stage_interior_drawn := false
	if uses_training_c01 and _draw_training_ui_art_texture(
		canvas,
		TowerTrainingUiArtCatalog.ROLE_STAGE_PANEL,
		shaken_stage_rect
	):
		# The promoted source has a 12px transparent perimeter. All plane fills stay
		# inside an even deeper inset so no rectangle can show through that margin.
		stage_content_rect = shaken_stage_rect.grow(-12.0 * content_scale)
		_training_ui_c01_last_draw_receipt["stage_panel_draw_count"] = 1
		# C02 도장 안창(벽·족자·등잔·마루)은 C01 액자의 어두운 속면 위, 액자 테 안쪽에
		# 깔린다. 착지 전에는 아래 평면 바닥 채움이 그대로다.
		stage_interior_drawn = _draw_training_optional_texture(
			canvas,
			TowerTrainingUiArtCatalog.ROLE_STAGE_INTERIOR_C02,
			stage_content_rect
		)
		_training_ui_c01_last_draw_receipt["stage_interior_draw_count"] = (
			1 if stage_interior_drawn else 0
		)
	# S3 remains inside the existing fullscreen renderer. There is no Node host,
	# so GRT-039 cannot acquire a (0,0) spawn transform or physics interpolation;
	# only the training-stage coordinates below receive the bounded shake offset.
	if not uses_training_c01:
		canvas.draw_rect(shaken_stage_rect, Color(0.12, 0.075, 0.052, 0.94), true)
		for band_index in range(4):
			var band_progress := float(band_index) / 3.0
			var band_rect := Rect2(
				shaken_stage_rect.position + Vector2(
					0.0,
					shaken_stage_rect.size.y * band_progress * 0.58
				),
				Vector2(shaken_stage_rect.size.x, shaken_stage_rect.size.y * 0.20 + 1.0)
			)
			canvas.draw_rect(
				band_rect,
				Color(0.36, 0.22, 0.13, 0.055 + band_progress * 0.025),
				true
			)
	if not stage_interior_drawn:
		var floor_rect := Rect2(
			stage_content_rect.position + Vector2(0.0, stage_content_rect.size.y * 0.61),
			Vector2(stage_content_rect.size.x, stage_content_rect.size.y * 0.39)
		)
		canvas.draw_rect(
			floor_rect,
			Color(0.23, 0.13, 0.075, 0.34 if uses_training_c01 else 0.90),
			true
		)
	var player_slot: Rect2 = model.get("training_player_slot_rect", Rect2())
	player_slot.position += shake_offset
	var dummy_slot: Rect2 = model.get("training_dummy_slot_rect", Rect2())
	dummy_slot.position += shake_offset
	_draw_training_slot_shadow(
		canvas,
		player_slot,
		stage_content_rect,
		content_scale
	)
	_draw_training_slot_shadow(
		canvas,
		dummy_slot,
		stage_content_rect,
		content_scale
	)
	if bool(visual_model.get("aura_active", false)):
		_draw_training_judgment_aura(
			canvas,
			player_slot,
			content_scale,
			str(visual_model.get("judgment_kind", "base")),
			float(visual_model.get("aura_progress", 0.0))
		)
	_draw_training_character(
		canvas,
		player_slot,
		stage_content_rect,
		content_scale,
		visual_model
	)
	var dummy_pivot := _draw_training_dummy(
		canvas,
		dummy_slot,
		stage_content_rect,
		content_scale,
		float(visual_model.get("dummy_rotation_radians", 0.0))
	)
	var impact_local_point := TRAINING_DUMMY_IMPACT_LOCAL_POINT
	if is_training_shot_visible(visual_model):
		var shot_muzzle := resolve_training_shot_muzzle(
			resolve_training_character_destination(
				player_slot,
				stage_content_rect,
				content_scale,
				_vector2(visual_model.get("draw_size", Vector2(160.0, 160.0))),
				float(visual_model.get("character_offset_x", 0.0))
			),
			_vector2(visual_model.get("shot_muzzle_cell_point", Vector2.ZERO))
		)
		var shot_impact := resolve_training_shot_impact(
			shot_muzzle,
			dummy_pivot,
			content_scale,
			float(visual_model.get("shot_impact_local_x", 0.0))
		)
		_draw_training_shot_effect(canvas, visual_model, shot_muzzle, shot_impact, content_scale)
		if content_scale > 0.0:
			# 인형 타격 불꽃도 총알이 닿은 자리(총구 높이)에서 터진다.
			impact_local_point = (shot_impact - dummy_pivot) / content_scale
	if bool(visual_model.get("impact_active", false)):
		_draw_training_impact_effect(
			canvas,
			dummy_pivot,
			content_scale,
			float(visual_model.get("impact_progress", 0.0)),
			float(visual_model.get("dummy_rotation_radians", 0.0)),
			visual_model.get("impact_directions", []),
			visual_model.get("impact_point_offsets", []),
			impact_local_point
		)
	if bool(visual_model.get("message_active", false)):
		_draw_training_judgment_message(
			canvas,
			stage_rect,
			content_scale,
			str(visual_model.get("message_text", "")),
			str(visual_model.get("judgment_kind", "base")),
			float(visual_model.get("message_progress", 0.0))
		)
	var timing_visible := bool(timing_model.get("visible", false))
	if timing_visible:
		_draw_training_timing_gauge(
			canvas,
			stage_rect,
			content_scale,
			timing_model
		)
	# 무대 명판("수련 미리보기")은 액자 윗변에 걸친다. 판정 게이지가 같은 띠를 쓰는
	# 동안은 숨겨 두 요소가 겹치지 않는다.
	_training_stage_plaque_last_rect = Rect2()
	if uses_training_c01 and not timing_visible:
		_training_stage_plaque_last_rect = _draw_training_stage_plaque(
			canvas,
			shaken_stage_rect,
			content_scale
		)
	if uses_training_c01:
		_training_ui_c01_last_draw_receipt["stage_plaque_drawn"] = (
			_training_stage_plaque_last_rect.has_area()
		)
		_training_ui_c01_last_draw_receipt["stage_plaque_rect"] = (
			_training_stage_plaque_last_rect
		)


func _draw_training_stage_plaque(
	canvas: CanvasItem,
	stage_rect: Rect2,
	content_scale: float
) -> Rect2:
	var font := ThemeDB.fallback_font
	var text := TowerAscentNodeModalLocalization.text(
		TowerAscentNodeModalLocalization.KEY_TRAINING_STAGE_TITLE
	)
	if text.is_empty() or font == null:
		return Rect2()
	var font_size := maxi(9, int(round(float(TRAINING_STAGE_PLAQUE_FONT_SIZE) * content_scale)))
	var text_width := font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size
	).x
	var height := TRAINING_STAGE_PLAQUE_HEIGHT * content_scale
	var width := minf(
		stage_rect.size.x * 0.72,
		text_width + TRAINING_STAGE_PLAQUE_PAD_X * 2.0 * content_scale
	)
	var rect := Rect2(
		Vector2(
			stage_rect.get_center().x - width * 0.5,
			stage_rect.position.y - TRAINING_STAGE_PLAQUE_TOP_OVERHANG * content_scale
		),
		Vector2(width, height)
	)
	var tip := minf(7.0 * content_scale, height * 0.32)
	var shadow_offset := Vector2(1.5, 2.2) * content_scale
	canvas.draw_colored_polygon(
		_training_plaque_points(rect, tip, shadow_offset),
		Color(0.02, 0.012, 0.008, 0.36)
	)
	canvas.draw_colored_polygon(
		_training_plaque_points(rect, tip, Vector2.ZERO),
		Color(0.11, 0.075, 0.055, 0.98)
	)
	var inner := rect.grow(-2.2 * content_scale)
	canvas.draw_rect(inner, Color(0.17, 0.115, 0.082, 0.96), true)
	var rim := Color(0.86, 0.68, 0.34, 0.86)
	var rim_width := maxf(1.0, 1.2 * content_scale)
	canvas.draw_line(
		Vector2(rect.position.x + tip, rect.position.y + rim_width * 0.5),
		Vector2(rect.end.x - tip, rect.position.y + rim_width * 0.5),
		rim,
		rim_width
	)
	canvas.draw_line(
		Vector2(rect.position.x + tip, rect.end.y - rim_width * 0.5),
		Vector2(rect.end.x - tip, rect.end.y - rim_width * 0.5),
		rim,
		rim_width
	)
	var cap_radius := 3.2 * content_scale
	for side_value: Variant in [-1.0, 1.0]:
		var side := float(side_value)
		var cap_center := Vector2(
			rect.get_center().x + side * (width * 0.5 - tip - cap_radius * 1.4),
			rect.get_center().y
		)
		canvas.draw_colored_polygon(
			PackedVector2Array([
				cap_center + Vector2(0.0, -cap_radius),
				cap_center + Vector2(cap_radius, 0.0),
				cap_center + Vector2(0.0, cap_radius),
				cap_center + Vector2(-cap_radius, 0.0),
			]),
			Color(0.93, 0.76, 0.40, 0.92)
		)
	canvas.draw_string(
		font,
		Vector2(rect.position.x, rect.position.y + height * 0.5 + float(font_size) * 0.36),
		text,
		HORIZONTAL_ALIGNMENT_CENTER,
		width,
		font_size,
		Color(0.96, 0.89, 0.72, 1.0)
	)
	return rect


static func _training_plaque_points(rect: Rect2, tip: float, offset: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		offset + Vector2(rect.position.x + tip, rect.position.y),
		offset + Vector2(rect.end.x - tip, rect.position.y),
		offset + Vector2(rect.end.x, rect.get_center().y),
		offset + Vector2(rect.end.x - tip, rect.end.y),
		offset + Vector2(rect.position.x + tip, rect.end.y),
		offset + Vector2(rect.position.x, rect.get_center().y),
	])


func _draw_training_title_ornaments(
	canvas: CanvasItem,
	font: Font,
	title: String,
	title_center: Vector2,
	title_font_size: int,
	description: String,
	description_center: Vector2,
	description_font_size: int,
	content_scale: float
) -> Dictionary:
	# 제목 양옆 금빛 구름 장식(왼쪽 원본·오른쪽 미러)과 설명 끝의 낙관. 둘 다 C02
	# 선택 비트맵이며 부재 시 아무것도 그리지 않는다(제목·설명 텍스트는 그대로).
	var receipt := {"flourish_draw_count": 0, "seal_draw_count": 0}
	if canvas == null or font == null:
		return receipt
	var flourish: Texture2D = _training_ui_art_catalog.get_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_TITLE_FLOURISH_C02
	)
	if flourish != null and not title.is_empty():
		var title_width := font.get_string_size(
			title,
			HORIZONTAL_ALIGNMENT_CENTER,
			-1,
			title_font_size
		).x
		var height := TRAINING_TITLE_FLOURISH_HEIGHT * content_scale
		var width := height * TRAINING_TITLE_FLOURISH_ASPECT
		var gap := TRAINING_TITLE_FLOURISH_GAP * content_scale
		var top := title_center.y - height * 0.5
		var left_rect := Rect2(
			Vector2(title_center.x - title_width * 0.5 - gap - width, top),
			Vector2(width, height)
		)
		# 오른쪽은 음수 폭으로 뒤집되 position 은 점유 구간의 왼쪽 끝이다.
		var right_rect := Rect2(
			Vector2(title_center.x + title_width * 0.5 + gap, top),
			Vector2(-width, height)
		)
		canvas.draw_texture_rect(flourish, left_rect, false, Color.WHITE)
		canvas.draw_texture_rect(flourish, right_rect, false, Color.WHITE)
		receipt["flourish_draw_count"] = 2
		receipt["flourish_left_rect"] = left_rect
		receipt["flourish_right_rect"] = Rect2(right_rect.position, Vector2(width, height))
	var seal: Texture2D = _training_ui_art_catalog.get_optional_texture(
		TowerTrainingUiArtCatalog.ROLE_TITLE_SEAL_C02
	)
	if seal != null and not description.is_empty():
		var description_width := font.get_string_size(
			description,
			HORIZONTAL_ALIGNMENT_CENTER,
			-1,
			description_font_size
		).x
		var size := TRAINING_TITLE_SEAL_SIZE * content_scale
		var seal_rect := Rect2(
			Vector2(
				description_center.x + description_width * 0.5
				+ TRAINING_TITLE_SEAL_GAP * content_scale,
				description_center.y - size * 0.5
			),
			Vector2(size, size)
		)
		canvas.draw_texture_rect(seal, seal_rect, false, Color.WHITE)
		receipt["seal_draw_count"] = 1
		receipt["seal_rect"] = seal_rect
	return receipt


static func resolve_training_card_focus_strength(
	selected: bool,
	hover_blend: float,
	pressed: bool
) -> float:
	# 키보드 초점 카드는 은은하게, 포인터 hover 는 블렌드만큼, 누름은 가득.
	var strength := maxf(
		TRAINING_CARD_FOCUS_SELECTED_STRENGTH if selected else 0.0,
		clampf(hover_blend, 0.0, 1.0)
	)
	if pressed:
		strength = 1.0
	return strength


func _draw_training_card_focus_halo(
	canvas: CanvasItem,
	card_rect: Rect2,
	strength: float,
	content_scale: float
) -> bool:
	if (
		canvas == null
		or _training_card_focus_halo_texture == null
		or strength <= 0.004
		or not card_rect.has_area()
	):
		return false
	var grow := TRAINING_CARD_FOCUS_HALO_GROW * content_scale
	var halo_rect := card_rect.grow(grow)
	canvas.draw_texture_rect(
		_training_card_focus_halo_texture,
		halo_rect,
		false,
		Color(
			TRAINING_CARD_FOCUS_HALO_COLOR.r,
			TRAINING_CARD_FOCUS_HALO_COLOR.g,
			TRAINING_CARD_FOCUS_HALO_COLOR.b,
			TRAINING_CARD_FOCUS_HALO_ALPHA * strength
		)
	)
	return true


func _draw_training_petal_drift(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary,
	time_sec: float
) -> int:
	var view_size: Vector2 = model.get("view_size", Vector2(760.0, 750.0))
	var content_offset: Vector2 = model.get("content_offset", Vector2.ZERO)
	var content_scale := maxf(0.001, float(model.get("content_scale", 1.0)))
	var reduced_lod := bool(render_context.get("node_modal_static_hud_lod", false))
	var count: int = _training_petal_drift.draw(
		canvas,
		view_size,
		content_offset.x,
		content_scale,
		time_sec,
		reduced_lod
	)
	_training_ui_c01_last_draw_receipt["petal_draw_count"] = count
	_training_ui_c01_last_draw_receipt["petal_reduced_lod"] = reduced_lod
	return count


func _draw_training_optional_texture(
	canvas: CanvasItem,
	role: String,
	rect: Rect2
) -> bool:
	if canvas == null or not rect.has_area():
		return false
	var texture: Texture2D = _training_ui_art_catalog.get_optional_texture(role)
	if texture == null:
		return false
	canvas.draw_texture_rect(texture, rect, false, Color.WHITE)
	return true


func _draw_training_timing_gauge(
	canvas: CanvasItem,
	stage_rect: Rect2,
	content_scale: float,
	model: Dictionary
) -> void:
	var gauge_rect := Rect2(
		stage_rect.position + Vector2(24.0, 11.0) * content_scale,
		Vector2(stage_rect.size.x - 48.0 * content_scale, 29.0 * content_scale)
	)
	if not gauge_rect.has_area():
		return
	var track_rect := build_training_timing_gauge_track_rect(gauge_rect)
	var use_bitmap_chrome := _has_training_timing_gauge_assets()
	if use_bitmap_chrome:
		canvas.draw_rect(track_rect, Color(0.055, 0.045, 0.038, 0.98), true)
	else:
		_draw_training_timing_gauge_procedural_frame(
			canvas,
			gauge_rect,
			track_rect,
			content_scale
		)
	# GRT-018 guard: consume the state's precomputed zone boundaries so the
	# three color blocks can never drift from the judgment math.
	var critical_start := clampf(
		float(model.get("critical_start", 0.5)), 0.0, 1.0
	)
	var critical_end := clampf(
		float(model.get("critical_end", critical_start)), critical_start, 1.0
	)
	var great_left_start := clampf(
		float(model.get("great_left_start", critical_start)), 0.0, critical_start
	)
	var great_right_end := clampf(
		float(model.get("great_right_end", critical_end)), critical_end, 1.0
	)
	var zone_layout := build_training_timing_gauge_zone_layout(
		track_rect,
		great_left_start,
		critical_start,
		critical_end,
		great_right_end,
		1.0 * content_scale
	)
	var zone_rects: Array = zone_layout.get("zone_rects", [])
	var inset_zone_rects: Array = zone_layout.get("inset_zone_rects", [])
	if zone_rects.size() != 3 or inset_zone_rects.size() != 3:
		return
	for zone_index in range(zone_rects.size()):
		var zone_rect: Rect2 = zone_rects[zone_index]
		var inset_zone_rect: Rect2 = inset_zone_rects[zone_index]
		var is_critical_zone := zone_index == 1
		canvas.draw_rect(
			zone_rect,
			Color(0.68, 0.045, 0.028, 0.94)
			if is_critical_zone
			else Color(0.13, 0.34, 0.54, 0.72),
			true
		)
		if inset_zone_rect.has_area():
			canvas.draw_rect(
				inset_zone_rect,
				Color(1.0, 0.20, 0.08, 0.24)
				if is_critical_zone
				else Color(0.30, 0.58, 0.76, 0.18),
				true
			)
	if use_bitmap_chrome:
		_draw_training_timing_gauge_bitmap_frame(canvas, gauge_rect)
	var pendulum_position := clampf(float(model.get("pendulum_position", 0.0)), 0.0, 1.0)
	var marker_x := track_rect.position.x + track_rect.size.x * pendulum_position
	var marker_color := Color(0.98, 0.91, 0.70, 1.0)
	var marker_modulate := Color.WHITE
	match str(model.get("judgment_kind", "")):
		"critical":
			marker_color = Color(1.0, 0.35, 0.16, 1.0)
			marker_modulate = marker_color
		"great":
			marker_color = Color(0.38, 0.78, 1.0, 1.0)
			marker_modulate = marker_color
	if use_bitmap_chrome:
		_draw_training_timing_gauge_bitmap_pointer(
			canvas,
			gauge_rect,
			marker_x,
			marker_modulate
		)
	else:
		_draw_training_timing_gauge_procedural_pointer(
			canvas,
			gauge_rect,
			track_rect,
			marker_x,
			marker_color,
			content_scale
		)


func _draw_training_timing_gauge_procedural_frame(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	track_rect: Rect2,
	content_scale: float
) -> void:
	canvas.draw_rect(
		gauge_rect.grow(3.0 * content_scale),
		Color(0.03, 0.018, 0.012, 0.34),
		true
	)
	canvas.draw_rect(gauge_rect, Color(0.16, 0.095, 0.045, 0.98), true)
	canvas.draw_rect(track_rect, Color(0.055, 0.045, 0.038, 0.98), true)


func _draw_training_timing_gauge_bitmap_frame(
	canvas: CanvasItem,
	gauge_rect: Rect2
) -> void:
	# Manual nine-patch keeps the ornamental caps and rail thickness stable while
	# only the approved quiet center spans stretch with the live gauge width.
	var destination_center_rect := build_training_timing_gauge_track_rect(gauge_rect)
	var left_width := destination_center_rect.position.x - gauge_rect.position.x
	var right_width := gauge_rect.end.x - destination_center_rect.end.x
	var top_height := destination_center_rect.position.y - gauge_rect.position.y
	var bottom_height := gauge_rect.end.y - destination_center_rect.end.y
	var center_width := destination_center_rect.size.x
	var center_height := destination_center_rect.size.y
	var source_center_width := (
		TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.x
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT
	)
	var source_center_height := (
		TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
		- TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
	)
	var destination_center := destination_center_rect.position
	var source_center := Vector2(
		TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
		TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(gauge_rect.position, Vector2(left_width, top_height)),
		Rect2(Vector2.ZERO, Vector2(
			TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
			TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
		))
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			gauge_rect.position + Vector2(left_width, 0.0),
			Vector2(center_width, top_height)
		),
		Rect2(
			Vector2(TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT, 0.0),
			Vector2(source_center_width, TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(gauge_rect.end.x - right_width, gauge_rect.position.y),
			Vector2(right_width, top_height)
		),
		Rect2(
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.x
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				0.0
			),
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
			)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			gauge_rect.position + Vector2(0.0, top_height),
			Vector2(left_width, center_height)
		),
		Rect2(
			Vector2(0.0, TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP),
			Vector2(TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT, source_center_height)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(destination_center, Vector2(center_width, center_height)),
		Rect2(source_center, Vector2(source_center_width, source_center_height))
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(gauge_rect.end.x - right_width, destination_center.y),
			Vector2(right_width, center_height)
		),
		Rect2(
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.x
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_TOP
			),
			Vector2(TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT, source_center_height)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(gauge_rect.position.x, gauge_rect.end.y - bottom_height),
			Vector2(left_width, bottom_height)
		),
		Rect2(
			Vector2(
				0.0,
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			),
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			Vector2(destination_center.x, gauge_rect.end.y - bottom_height),
			Vector2(center_width, bottom_height)
		),
		Rect2(
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_LEFT,
				TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE.y
					- TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			),
			Vector2(source_center_width, TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM)
		)
	)
	_draw_training_timing_gauge_frame_patch(
		canvas,
		Rect2(
			gauge_rect.end - Vector2(right_width, bottom_height),
			Vector2(right_width, bottom_height)
		),
		Rect2(
			TRAINING_TIMING_GAUGE_FRAME_SOURCE_SIZE - Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			),
			Vector2(
				TRAINING_TIMING_GAUGE_FRAME_SLICE_RIGHT,
				TRAINING_TIMING_GAUGE_FRAME_SLICE_BOTTOM
			)
		)
	)


func _draw_training_timing_gauge_frame_patch(
	canvas: CanvasItem,
	destination_rect: Rect2,
	source_rect: Rect2
) -> void:
	if not destination_rect.has_area() or not source_rect.has_area():
		return
	canvas.draw_texture_rect_region(
		_training_timing_gauge_frame_texture,
		destination_rect,
		source_rect
	)


func _draw_training_timing_gauge_bitmap_pointer(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	marker_x: float,
	marker_modulate: Color
) -> void:
	var draw_height := gauge_rect.size.y * TRAINING_TIMING_GAUGE_POINTER_HEIGHT_RATIO
	var draw_width := (
		draw_height
		* TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE.x
		/ TRAINING_TIMING_GAUGE_POINTER_SOURCE_SIZE.y
	)
	canvas.draw_texture_rect(
		_training_timing_gauge_pointer_texture,
		Rect2(
			Vector2(
				marker_x - draw_width * 0.5,
				gauge_rect.get_center().y - draw_height * 0.5
			),
			Vector2(draw_width, draw_height)
		),
		false,
		marker_modulate
	)


func _draw_training_timing_gauge_procedural_pointer(
	canvas: CanvasItem,
	gauge_rect: Rect2,
	track_rect: Rect2,
	marker_x: float,
	marker_color: Color,
	content_scale: float
) -> void:
	canvas.draw_line(
		Vector2(marker_x, track_rect.position.y - 3.0 * content_scale),
		Vector2(marker_x, track_rect.end.y + 3.0 * content_scale),
		Color(marker_color, 0.22),
		9.0 * content_scale
	)
	canvas.draw_line(
		Vector2(marker_x, track_rect.position.y - 4.0 * content_scale),
		Vector2(marker_x, track_rect.end.y + 4.0 * content_scale),
		marker_color,
		3.0 * content_scale
	)
	canvas.draw_circle(
		Vector2(marker_x, gauge_rect.get_center().y),
		4.5 * content_scale,
		marker_color
	)


static func _training_timing_segment_rect(
	track_rect: Rect2,
	start_ratio: float,
	end_ratio: float
) -> Rect2:
	var clamped_start := clampf(start_ratio, 0.0, 1.0)
	var clamped_end := clampf(end_ratio, clamped_start, 1.0)
	return Rect2(
		Vector2(
			track_rect.position.x + track_rect.size.x * clamped_start,
			track_rect.position.y
		),
		Vector2(track_rect.size.x * (clamped_end - clamped_start), track_rect.size.y)
	)


static func _training_timing_eroded_rect(rect: Rect2, erosion_px: float) -> Rect2:
	if not rect.has_area():
		return Rect2(rect.position, Vector2.ZERO)
	var safe_erosion := clampf(
		maxf(0.0, erosion_px),
		0.0,
		minf(rect.size.x, rect.size.y) * 0.5
	)
	return rect.grow(-safe_erosion)


func _draw_training_judgment_aura(
	canvas: CanvasItem,
	player_slot: Rect2,
	content_scale: float,
	judgment_kind: String,
	progress: float
) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var center := player_slot.get_center() + Vector2(8.0, 10.0) * content_scale
	var aura_color := (
		Color(0.96, 0.11, 0.055)
		if judgment_kind == "critical"
		else Color(0.12, 0.52, 0.95)
	)
	var bloom_radius := (20.0 + 58.0 * sin(t * PI)) * content_scale
	canvas.draw_circle(center, bloom_radius * 1.28, Color(aura_color, 0.035))
	canvas.draw_circle(center, bloom_radius * 0.86, Color(aura_color, 0.085))
	canvas.draw_circle(
		center + Vector2(-8.0, -10.0) * content_scale,
		bloom_radius * 0.44,
		Color(1.0, 0.78, 0.46, 0.10) if judgment_kind == "critical" else Color(0.56, 0.86, 1.0, 0.10)
	)
	for direction in [
		Vector2(-0.96, -0.26),
		Vector2(-0.62, -0.78),
		Vector2(0.15, -0.98),
		Vector2(0.82, -0.52),
		Vector2(0.94, 0.22),
	]:
		var ray_direction: Vector2 = direction
		var inner := center + ray_direction * (12.0 + 9.0 * t) * content_scale
		var outer := center + ray_direction * (42.0 + 38.0 * t) * content_scale
		canvas.draw_line(inner, outer, Color(aura_color, 0.02), 24.0 * content_scale)
		canvas.draw_line(inner, outer, Color(aura_color, 0.16 * (1.0 - t)), 7.0 * content_scale)
	for point_spec in [
		Vector2(-31.0, -21.0),
		Vector2(24.0, -34.0),
		Vector2(39.0, 12.0),
	]:
		var drift: Vector2 = point_spec
		canvas.draw_circle(
			center + drift * content_scale * (0.72 + t * 0.45),
			(3.0 - 1.2 * t) * content_scale,
			Color(aura_color.lightened(0.45), 0.78 * (1.0 - t))
		)


func _draw_training_judgment_message(
	canvas: CanvasItem,
	stage_rect: Rect2,
	content_scale: float,
	message_text: String,
	judgment_kind: String,
	progress: float
) -> void:
	if message_text.is_empty():
		return
	var t := clampf(progress, 0.0, 1.0)
	# 피드백2 3항: the old bottom-band baseline sat straight on the dummy trunk
	# (orange copy on ochre wood). Float the copy in the upper stage clear of
	# the gauge band, and guarantee contrast with an ink outline.
	var rise := 12.0 * t * content_scale
	var baseline := Vector2(
		stage_rect.position.x,
		stage_rect.position.y + 80.0 * content_scale - rise
	)
	var color := Color(0.94, 0.84, 0.62, 1.0)
	if judgment_kind == "critical":
		color = Color(1.0, 0.38, 0.18, 1.0)
	elif judgment_kind == "great":
		color = Color(0.38, 0.78, 1.0, 1.0)
	var alpha := minf(1.0, t * 8.0) * (1.0 - pow(maxf(0.0, t - 0.85) / 0.15, 2.0))
	var font_size := maxi(
		12,
		int(round((22.0 if judgment_kind == "critical" else 20.0) * content_scale))
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		baseline + Vector2(1.5, 2.0) * content_scale,
		message_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		stage_rect.size.x,
		font_size,
		Color(0.02, 0.012, 0.008, 0.72 * alpha)
	)
	canvas.draw_string_outline(
		ThemeDB.fallback_font,
		baseline,
		message_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		stage_rect.size.x,
		font_size,
		maxi(3, int(round(6.0 * content_scale))),
		Color(0.05, 0.028, 0.018, 0.92 * alpha)
	)
	canvas.draw_string(
		ThemeDB.fallback_font,
		baseline,
		message_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		stage_rect.size.x,
		font_size,
		Color(color, alpha)
	)


func _draw_training_card_ordinal(
	canvas: CanvasItem,
	card_rect: Rect2,
	ordinal: int,
	content_scale: float
) -> void:
	if not card_rect.has_area() or ordinal <= 0:
		return
	var center := Vector2(
		card_rect.position.x - 6.0 * content_scale,
		card_rect.get_center().y
	)
	var radius := 10.0 * content_scale
	var shadow_center := center + Vector2(1.5, 2.0) * content_scale
	var shadow_points := PackedVector2Array([
		shadow_center + Vector2(0.0, -radius),
		shadow_center + Vector2(radius, 0.0),
		shadow_center + Vector2(0.0, radius),
		shadow_center + Vector2(-radius, 0.0),
	])
	canvas.draw_colored_polygon(shadow_points, Color(0.02, 0.015, 0.01, 0.34))
	var wood_points := PackedVector2Array([
		center + Vector2(0.0, -radius),
		center + Vector2(radius, 0.0),
		center + Vector2(0.0, radius),
		center + Vector2(-radius, 0.0),
	])
	canvas.draw_colored_polygon(wood_points, Color(0.20, 0.105, 0.048, 0.98))
	var inset := radius * 0.68
	var brass_points := PackedVector2Array([
		center + Vector2(0.0, -inset),
		center + Vector2(inset, 0.0),
		center + Vector2(0.0, inset),
		center + Vector2(-inset, 0.0),
	])
	canvas.draw_colored_polygon(brass_points, Color(0.62, 0.42, 0.18, 0.78))
	var font := ThemeDB.fallback_font
	canvas.draw_string(
		font,
		center + Vector2(-radius, radius * 0.37),
		str(ordinal),
		HORIZONTAL_ALIGNMENT_CENTER,
		radius * 2.0,
		maxi(8, int(round(10.0 * content_scale))),
		Color(0.97, 0.90, 0.72, 0.98)
	)


func _draw_training_stats_panel(
	canvas: CanvasItem,
	model: Dictionary,
	render_context: Dictionary
) -> void:
	var renderer: Object = render_context.get("card_renderer", null)
	if renderer == null or not renderer.has_method("draw_tower_training_stats_panel"):
		return
	var stats_rect: Rect2 = model.get("training_stats_rect", Rect2())
	var uses_training_c01: bool = _training_ui_art_catalog.is_ready()
	if uses_training_c01 and _draw_training_ui_art_texture(
		canvas,
		TowerTrainingUiArtCatalog.ROLE_STATS_PANEL,
		stats_rect
	):
		_training_ui_c01_last_draw_receipt["stats_panel_draw_count"] = 1
	var stats_content_window := (
		TowerTrainingUiArtCatalog.get_stats_content_window(stats_rect)
		if uses_training_c01
		else Rect2()
	)
	var stats_highlight: Dictionary = {}
	# GRT-043: the prevalent idle frame does not scan cards or allocate a
	# highlight model. The existing pointer gate opens only for transition,
	# press, or receipt frames.
	if bool(model.get("has_pointer_visuals", false)):
		stats_highlight = resolve_training_stats_highlight(
			model.get("actions", []),
			model.get("interaction_visuals", [])
		)
	if uses_training_c01:
		_training_ui_c01_last_draw_receipt["stats_content_window"] = (
			stats_content_window
		)
		_training_ui_c01_last_draw_receipt["stats_highlight"] = (
			stats_highlight.duplicate(true)
		)
	renderer.call(
		"draw_tower_training_stats_panel",
		canvas,
		stats_rect,
		model.get("pointer_position", Vector2(-1.0, -1.0)),
		model.get("view_size", Vector2(760.0, 750.0)),
		render_context.get("icon_renderer", null),
		render_context.get("training_stats_tooltip_overlay", null),
		uses_training_c01,
		stats_content_window,
		str(stats_highlight.get("stat_key", "")),
		float(stats_highlight.get("hover_blend", 0.0))
	)


static func resolve_training_stats_highlight(
	actions_value: Variant,
	interaction_visuals_value: Variant
) -> Dictionary:
	if not (actions_value is Array) or not (interaction_visuals_value is Array):
		return {}
	var actions := actions_value as Array
	var interaction_visuals := interaction_visuals_value as Array
	var strongest_blend := 0.0
	var result: Dictionary = {}
	for action_index in range(mini(actions.size(), interaction_visuals.size())):
		if not (actions[action_index] is Dictionary):
			continue
		if not (interaction_visuals[action_index] is Dictionary):
			continue
		var visual := interaction_visuals[action_index] as Dictionary
		var hover_blend := clampf(float(visual.get("hover_blend", 0.0)), 0.0, 1.0)
		if hover_blend <= strongest_blend or hover_blend <= 0.0:
			continue
		var action := actions[action_index] as Dictionary
		var payload_value: Variant = action.get("payload", {})
		var payload: Dictionary = (
			payload_value as Dictionary if payload_value is Dictionary else {}
		)
		var choice_value: Variant = payload.get("choice", {})
		var choice: Dictionary = (
			choice_value as Dictionary if choice_value is Dictionary else {}
		)
		var stat_key := str(choice.get("training_stat_key", "")).strip_edges()
		if stat_key.is_empty():
			continue
		strongest_blend = hover_blend
		result = {
			"action_index": action_index,
			"stat_key": stat_key,
			"hover_blend": hover_blend,
		}
	return result


func _draw_training_ui_art_texture(
	canvas: CanvasItem,
	role: String,
	rect: Rect2
) -> bool:
	if canvas == null or not rect.has_area() or not _training_ui_art_catalog.is_ready():
		return false
	var texture: Texture2D = _training_ui_art_catalog.get_texture(role)
	if texture == null:
		return false
	canvas.draw_texture_rect(texture, rect, false, Color.WHITE)
	return true


func _draw_training_slot_shadow(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float
) -> void:
	if not slot_rect.has_area():
		return
	var shadow_center := Vector2(
		slot_rect.get_center().x,
		stage_rect.end.y - 15.0 * content_scale
	)
	canvas.draw_line(
		shadow_center - Vector2(48.0 * content_scale, 0.0),
		shadow_center + Vector2(48.0 * content_scale, 0.0),
		Color(0.02, 0.015, 0.012, 0.20),
		22.0 * content_scale
	)
	canvas.draw_line(
		shadow_center - Vector2(34.0 * content_scale, 0.0),
		shadow_center + Vector2(34.0 * content_scale, 0.0),
		Color(0.72, 0.42, 0.18, 0.08),
		7.0 * content_scale
	)


func _draw_training_character(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float,
	visual_model: Dictionary
) -> void:
	if not slot_rect.has_area():
		return
	var destination := resolve_training_character_destination(
		slot_rect,
		stage_rect,
		content_scale,
		_vector2(visual_model.get("draw_size", Vector2(160.0, 160.0))),
		float(visual_model.get("character_offset_x", 0.0))
	)
	var sprite_value: Variant = visual_model.get("sprite", {})
	if sprite_value is Dictionary:
		var sprite := sprite_value as Dictionary
		var texture_value: Variant = sprite.get("texture", null)
		var source_rect: Rect2 = sprite.get("region", Rect2())
		if texture_value is Texture2D and source_rect.has_area():
			canvas.draw_texture_rect_region(
				texture_value as Texture2D,
				destination,
				source_rect,
				Color.WHITE,
				false,
				true
			)
			return
	_draw_training_character_fallback(
		canvas,
		destination,
		str(visual_model.get("character_type", "smasher")),
		str(visual_model.get("weapon_kind", "paddle")),
		bool(visual_model.get("active", false))
	)


func _draw_training_character_fallback(
	canvas: CanvasItem,
	destination: Rect2,
	character_type: String,
	weapon_kind: String,
	strike_active: bool
) -> void:
	# A missing cache entry must remain visible. These are filled silhouettes,
	# never a silent/empty draw, and the weapon mark remains character-specific.
	var scale_value := destination.size.x / 160.0
	var feet := Vector2(destination.get_center().x, destination.end.y - 9.0 * scale_value)
	var body_color := Color(0.18, 0.24, 0.30, 0.96)
	var light_color := Color(0.56, 0.82, 0.92, 0.88)
	match character_type:
		"viper":
			body_color = Color(0.29, 0.11, 0.43, 0.96)
			light_color = Color(0.44, 0.92, 0.94, 0.90)
		"soldier":
			body_color = Color(0.20, 0.31, 0.17, 0.96)
			light_color = Color(0.72, 0.84, 0.40, 0.90)
		"optimus":
			body_color = Color(0.16, 0.35, 0.47, 0.98)
			light_color = Color(0.56, 0.92, 1.0, 0.92)
		"blacksmith":
			body_color = Color(0.42, 0.25, 0.10, 0.98)
			light_color = Color(1.0, 0.66, 0.24, 0.92)
	canvas.draw_line(
		feet,
		feet + Vector2(0.0, -74.0 * scale_value),
		body_color,
		34.0 * scale_value
	)
	canvas.draw_circle(
		feet + Vector2(0.0, -98.0 * scale_value),
		22.0 * scale_value,
		body_color
	)
	canvas.draw_line(
		feet + Vector2(-22.0, -51.0) * scale_value,
		feet + Vector2(25.0, -49.0) * scale_value,
		light_color,
		10.0 * scale_value
	)
	var weapon_origin := feet + Vector2(24.0, -52.0) * scale_value
	var reach := 14.0 if strike_active else 0.0
	match weapon_kind:
		"firearm":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(53.0 + reach, -10.0) * scale_value,
				Color(0.12, 0.14, 0.12, 1.0),
				13.0 * scale_value
			)
			canvas.draw_circle(
				weapon_origin + Vector2(55.0 + reach, -10.0) * scale_value,
				5.0 * scale_value,
				light_color
			)
		"hammer":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(39.0 + reach, -32.0) * scale_value,
				Color(0.27, 0.16, 0.08, 1.0),
				8.0 * scale_value
			)
			canvas.draw_line(
				weapon_origin + Vector2(29.0 + reach, -39.0) * scale_value,
				weapon_origin + Vector2(49.0 + reach, -23.0) * scale_value,
				light_color,
				18.0 * scale_value
			)
		"arm_blade":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(50.0 + reach, -21.0) * scale_value,
				light_color,
				7.0 * scale_value
			)
		"energy_paddle":
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(52.0 + reach, -4.0) * scale_value,
				Color(0.28, 0.86, 1.0, 0.84),
				18.0 * scale_value
			)
		_:
			canvas.draw_line(
				weapon_origin,
				weapon_origin + Vector2(54.0 + reach, -2.0) * scale_value,
				light_color,
				14.0 * scale_value
			)


static func resolve_training_character_destination(
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float,
	draw_size_ref: Vector2,
	character_offset_x: float
) -> Rect2:
	var draw_size := draw_size_ref * content_scale
	var floor_y := stage_rect.end.y - 13.0 * content_scale
	var center_x := slot_rect.get_center().x + character_offset_x * content_scale
	return Rect2(Vector2(center_x - draw_size.x * 0.5, floor_y - draw_size.y), draw_size)


# 총구 = 캐릭터 그리기 사각형 + 시트 칸 좌표(칸 160 기준, 그리기 크기 비율로 늘린다).
static func resolve_training_shot_muzzle(
	character_destination: Rect2,
	muzzle_cell_point: Vector2
) -> Vector2:
	return character_destination.position + muzzle_cell_point * (
		character_destination.size.x / TRAINING_SHOT_CELL_SIZE
	)


# 총알은 총구 높이 그대로 수평으로 날아가 인형 몸통 앞면(피벗 기준 impact_local_x)을 맞힌다.
static func resolve_training_shot_impact(
	muzzle: Vector2,
	dummy_pivot: Vector2,
	content_scale: float,
	impact_local_x: float
) -> Vector2:
	return Vector2(dummy_pivot.x + impact_local_x * content_scale, muzzle.y)


static func is_training_shot_visible(visual_model: Dictionary) -> bool:
	if str(visual_model.get("shot_kind", "")).is_empty():
		return false
	return (
		bool(visual_model.get("shot_muzzle_flash_active", false))
		or bool(visual_model.get("shot_smoke_active", false))
		or bool(visual_model.get("shot_projectile_active", false))
		or bool(visual_model.get("impact_active", false))
	)


func get_training_shot_debug_state() -> Dictionary:
	return {
		"draw_count": _training_shot_draw_count,
		"last_muzzle": _training_shot_last_muzzle,
		"last_impact": _training_shot_last_impact,
	}


func _draw_training_shot_effect(
	canvas: CanvasItem,
	visual_model: Dictionary,
	muzzle: Vector2,
	impact: Vector2,
	content_scale: float
) -> void:
	_training_shot_draw_count += 1
	_training_shot_last_muzzle = muzzle
	_training_shot_last_impact = impact
	var direction := impact - muzzle
	direction = direction.normalized() if direction.length_squared() > 0.0001 else Vector2.RIGHT
	# 1) 화약 연기: 총구 앞에서 피어올라 위로 흩어지는 옅은 연기 셋(일반 알파라 어두운 도장에서 밝게 읽힌다).
	if bool(visual_model.get("shot_smoke_active", false)):
		var smoke_progress := float(visual_model.get("shot_smoke_progress", 0.0))
		for puff_index in range(3):
			var lag := float(puff_index) * 0.14
			var t := clampf((smoke_progress - lag) / (1.0 - lag), 0.0, 1.0)
			if t <= 0.0:
				continue
			var drift := Vector2(
				6.0 + 7.0 * float(puff_index) + 10.0 * t,
				-2.0 - 5.0 * float(puff_index) - 16.0 * t
			)
			ImpactFlareTextureCache.draw_glow(
				canvas,
				muzzle + drift * content_scale,
				(10.0 + 4.0 * float(puff_index) + 16.0 * t) * content_scale,
				TRAINING_SHOT_SMOKE_COLOR,
				0.5 * sin(PI * t) * (1.0 - 0.18 * float(puff_index))
			)
	# 2) 총구 불꽃: 넓은 주황 번짐 + 앞으로 뻗는 흰 빛 덩이 셋 + 앞 절반의 반짝임.
	if bool(visual_model.get("shot_muzzle_flash_active", false)):
		var flash_progress := float(visual_model.get("shot_muzzle_flash_progress", 0.0))
		var fade := (1.0 - flash_progress) * (1.0 - flash_progress)
		ImpactFlareTextureCache.draw_glow(
			canvas,
			muzzle + direction * 8.0 * content_scale,
			(34.0 + 16.0 * flash_progress) * content_scale,
			TRAINING_SHOT_FLASH_COLOR,
			0.85 * fade
		)
		for lobe_index in range(3):
			var reach := (5.0 + 9.0 * float(lobe_index)) * (0.8 + 0.4 * flash_progress)
			ImpactFlareTextureCache.draw_glow(
				canvas,
				muzzle + direction * reach * content_scale,
				(16.0 - 3.0 * float(lobe_index)) * content_scale,
				TRAINING_SHOT_FLASH_COLOR.lerp(TRAINING_SHOT_CORE_COLOR, 0.55),
				fade * (1.0 - 0.2 * float(lobe_index))
			)
		ImpactFlareTextureCache.draw_glow(
			canvas,
			muzzle + direction * 3.0 * content_scale,
			10.0 * content_scale,
			TRAINING_SHOT_CORE_COLOR,
			fade
		)
		if flash_progress < 0.5:
			ImpactFlareTextureCache.draw_sparkle(
				canvas,
				muzzle + direction * 4.0 * content_scale,
				22.0 * content_scale,
				TRAINING_SHOT_CORE_COLOR,
				0.9 * (1.0 - flash_progress * 2.0)
			)
	# 3) 철환: 뒤로 갈수록 작고 옅은 금빛 빛 조각(빛꼬리) + 금빛 번짐 + 뜨거운 심.
	if bool(visual_model.get("shot_projectile_active", false)):
		var projectile_progress := float(visual_model.get("shot_projectile_progress", 0.0))
		var head := muzzle.lerp(impact, projectile_progress)
		var trail_length := minf(
			TRAINING_SHOT_TRAIL_LENGTH * content_scale,
			head.distance_to(muzzle)
		)
		for step in range(TRAINING_SHOT_TRAIL_STEPS, 0, -1):
			var step_ratio := float(step) / float(TRAINING_SHOT_TRAIL_STEPS)
			var strength := 1.0 - step_ratio * 0.85
			ImpactFlareTextureCache.draw_glow(
				canvas,
				head - direction * trail_length * step_ratio,
				(6.0 + 7.0 * strength) * content_scale,
				TRAINING_SHOT_BULLET_COLOR,
				0.55 * strength
			)
		ImpactFlareTextureCache.draw_glow(
			canvas,
			head,
			18.0 * content_scale,
			TRAINING_SHOT_BULLET_COLOR,
			0.8
		)
		ImpactFlareTextureCache.draw_glow(
			canvas,
			head,
			8.0 * content_scale,
			TRAINING_SHOT_CORE_COLOR,
			0.9
		)
		canvas.draw_circle(head, 3.2 * content_scale, TRAINING_SHOT_CORE_COLOR)


func _draw_training_dummy(
	canvas: CanvasItem,
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float,
	rotation_radians: float
) -> Vector2:
	if not slot_rect.has_area():
		return Vector2.ZERO
	var pivot := resolve_training_dummy_floor_pivot(
		slot_rect,
		stage_rect,
		content_scale
	)
	if _training_dummy_texture != null:
		_draw_training_dummy_bitmap(
			canvas,
			pivot,
			content_scale,
			rotation_radians
		)
	else:
		_draw_training_dummy_placeholder(
			canvas,
			pivot,
			content_scale,
			rotation_radians
		)
	return pivot


static func resolve_training_dummy_floor_pivot(
	slot_rect: Rect2,
	stage_rect: Rect2,
	content_scale: float
) -> Vector2:
	return Vector2(
		slot_rect.get_center().x,
		stage_rect.end.y - TRAINING_DUMMY_FLOOR_OFFSET_PX * content_scale
	)


static func training_dummy_bitmap_local_rect(content_scale: float) -> Rect2:
	return Rect2(
		-TRAINING_DUMMY_TEXTURE_PIVOT * content_scale,
		Vector2(TRAINING_DUMMY_TEXTURE_SIZE) * content_scale
	)


func _draw_training_dummy_bitmap(
	canvas: CanvasItem,
	pivot: Vector2,
	content_scale: float,
	rotation_radians: float
) -> void:
	# Both the approved bitmap and S6's three wobble tiers rotate around the
	# exact floor-contact pivot. Reset the temporary draw transform immediately
	# so the impact, message, cards, and stats retain their existing coordinates.
	canvas.draw_set_transform(pivot, rotation_radians, Vector2.ONE)
	canvas.draw_texture_rect(
		_training_dummy_texture,
		training_dummy_bitmap_local_rect(content_scale),
		false
	)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_training_dummy_placeholder(
	canvas: CanvasItem,
	pivot: Vector2,
	content_scale: float,
	rotation_radians: float
) -> void:
	var wood := Color(0.31, 0.17, 0.075, 1.0)
	var straw := Color(0.78, 0.57, 0.24, 0.98)
	var straw_light := Color(0.96, 0.77, 0.38, 0.90)
	var tie := Color(0.48, 0.12, 0.08, 0.96)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-31.0, -3.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(31.0, -3.0) * content_scale, rotation_radians),
		wood,
		14.0 * content_scale
	)
	canvas.draw_line(
		pivot,
		_training_dummy_point(pivot, Vector2(0.0, -123.0) * content_scale, rotation_radians),
		wood,
		17.0 * content_scale
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(0.0, -35.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(0.0, -112.0) * content_scale, rotation_radians),
		straw,
		43.0 * content_scale
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-52.0, -101.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(52.0, -101.0) * content_scale, rotation_radians),
		straw,
		15.0 * content_scale
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-45.0, -101.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(45.0, -101.0) * content_scale, rotation_radians),
		straw_light,
		7.0 * content_scale
	)
	var head_center := _training_dummy_point(
		pivot,
		Vector2(0.0, -143.0) * content_scale,
		rotation_radians
	)
	canvas.draw_circle(head_center, 23.0 * content_scale, straw)
	canvas.draw_circle(
		head_center + Vector2(-5.0, -5.0) * content_scale,
		8.0 * content_scale,
		Color(1.0, 0.84, 0.48, 0.22)
	)
	canvas.draw_line(
		_training_dummy_point(pivot, Vector2(-23.0, -71.0) * content_scale, rotation_radians),
		_training_dummy_point(pivot, Vector2(23.0, -71.0) * content_scale, rotation_radians),
		tie,
		9.0 * content_scale
	)


func _draw_training_impact_effect(
	canvas: CanvasItem,
	dummy_pivot: Vector2,
	content_scale: float,
	progress: float,
	rotation_radians: float,
	impact_directions: Array,
	impact_point_offsets: Array,
	impact_local_point: Vector2 = TRAINING_DUMMY_IMPACT_LOCAL_POINT
) -> void:
	var t := clampf(progress, 0.0, 1.0)
	var impact := _training_dummy_point(
		dummy_pivot,
		impact_local_point * content_scale,
		rotation_radians
	)
	var spread := (18.0 + 40.0 * t) * content_scale
	var broad_alpha := 0.02 * (1.0 - t)
	canvas.draw_circle(
		impact,
		(23.0 + 38.0 * t) * content_scale,
		Color(1.0, 0.58, 0.18, 0.075 * (1.0 - t))
	)
	canvas.draw_circle(
		impact + Vector2(8.0, -4.0) * content_scale * t,
		(11.0 + 17.0 * t) * content_scale,
		Color(1.0, 0.88, 0.50, 0.12 * (1.0 - t))
	)
	var resolved_directions: Array = impact_directions
	if resolved_directions.is_empty():
		resolved_directions = [
			Vector2(-1.0, -0.20),
			Vector2(-0.72, -0.72),
			Vector2(0.12, -1.0),
			Vector2(0.72, -0.54),
		]
	for direction in resolved_directions:
		var unit_direction: Vector2 = (direction as Vector2).normalized()
		var inner := impact + unit_direction * spread * 0.18
		var outer := impact + unit_direction * spread
		canvas.draw_line(
			inner,
			outer,
			Color(1.0, 0.64, 0.22, broad_alpha),
			22.0 * content_scale
		)
		canvas.draw_line(
			inner,
			outer,
			Color(1.0, 0.83, 0.42, 0.16 * (1.0 - t)),
			7.0 * content_scale
		)
	var resolved_point_offsets: Array = impact_point_offsets
	if resolved_point_offsets.is_empty():
		resolved_point_offsets = [
			Vector2(-19.0, -12.0),
			Vector2(15.0, -22.0),
			Vector2(24.0, 7.0),
		]
	for point_offset in resolved_point_offsets:
		var drift: Vector2 = point_offset as Vector2
		canvas.draw_circle(
			impact + drift * content_scale * (0.45 + t),
			(2.8 - 1.2 * t) * content_scale,
			Color(1.0, 0.92, 0.58, 0.72 * (1.0 - t))
		)


func _training_dummy_point(
	pivot: Vector2,
	local_point: Vector2,
	rotation_radians: float
) -> Vector2:
	return pivot + local_point.rotated(rotation_radians)


static func _texture_size(texture: Texture2D) -> Vector2i:
	return Vector2i(texture.get_size()) if texture != null else Vector2i.ZERO


func _vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value as Vector2
	if value is Vector2i:
		return Vector2(value as Vector2i)
	if value is Array and (value as Array).size() >= 2:
		return Vector2(float((value as Array)[0]), float((value as Array)[1]))
	return Vector2.ZERO
