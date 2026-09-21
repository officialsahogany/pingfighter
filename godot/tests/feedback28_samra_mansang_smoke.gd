extends SceneTree

# 피드백28 D1(2026-09-17): 절세무공 '삼라만상' — 노드 선택 경로에 흩뿌려지는 무혼·금화·불씨 개수 +300%(4배).
# (사용자 결정 9/17: 양이 아니라 개수.) 카탈로그(절세무공 명단 15, 1레벨, 유효경지 면제)·값표(route_scatter_count_bonus_pct 300)·
# 현지화 6개 언어·승리 보상 픽 절세무공 후보(supreme lane)·배치(tower_ascent_route_pickup_state.begin count_scale: 금화/무혼
# 기본 개수의 4배, 미보유 스트림(기본 자리·순서·아이템) 보존, 자리 부족은 경로 거부가 아니라 중단, 불씨도 4개)·
# 호출 경로(_begin_route_aim 이 _route_scatter_count_scale() 을 begin 에 넘긴다)·개당 양은 그대로(금화 100/무혼 1, 불씨 +1)·
# 2026-09-22: 취금결·낙성결의 노드 선택 레인도 개수 배율이 되어 같은 begin 에 종류별 배율(kind_count_scales)로 곱해 들어간다.
# 미보유 무변. 아이콘(코덱스 승격 accepted/feedback28): 정적 128×128 + 8×1 시트 1024×128, 250ms 케이던스, 8프레임 서로 다름,
# 보스 상자 절세무공 명단(MYTHIC_PERK_IDS) 편입·획득 연출 시트 경로 일치.
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Values := preload("res://scripts/characters/perk_conversion_values.gd")
const RuntimeState := preload("res://scripts/characters/runtime_perk_state.gd")
const RouteOwner := preload("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
const Flags := preload("res://scripts/characters/perk_conversion_flags.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const IconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const GrantHelper := preload("res://scripts/characters/mythic_perk_grant_helper.gd")
const PickupState := preload("res://scripts/tower_ascent/tower_ascent_route_pickup_state.gd")
const Tuning := preload("res://scripts/tower_ascent/tower_ascent_tuning.gd")

const PERK_ID := "samra_mansang"
var _failures: Array[String] = []


class Registry extends RefCounted:
	var state: Object
	func get_instance(key: String) -> Object:
		return state if key == "runtime_perk_state" else null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class RunStateStub extends RefCounted:
	func get_ember() -> int:
		return 1
	func get_ember_max() -> int:
		return 3


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Flags.debug_set_enabled(true)
	LanguageSettings.set_test_locale_override("ko")
	_catalog_contract()
	_localization()
	_count_scale_owner()
	_placement_counts()
	_ember_count()
	_amounts_unchanged()
	LanguageSettings.set_test_locale_override("")
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("feedback28_samra_mansang_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _catalog_contract() -> void:
	var data: Dictionary = Catalog.CONVERTED_MYTHIC_PERKS.get(PERK_ID, {})
	_expect(not data.is_empty() and str(data.name) == "삼라만상" and int(data.max_level) == 1 and str(data.rarity) == "mythic" and str(data.tree) == "mythic" and bool(data.effective_level_exempt) and str(data.conversion_source) == PERK_ID, "삼라만상 is a one-level peerless art in the mythic roster (%s)" % [data])
	_expect(Catalog.CONVERTED_MYTHIC_PERKS.size() == 15, "roster grows to 15 (%d)" % Catalog.CONVERTED_MYTHIC_PERKS.size())
	_expect(str(data.get("descriptions", {}).get(1, "")).contains("개수 +300%") and str(data.get("detail", "")).contains("개수가 4배"), "copy states count +300% / 개수 4배")
	var catalog := Catalog.new()
	var resolved: Dictionary = catalog.get_perk_data(PERK_ID)
	_expect(str(resolved.get("id", "")) == PERK_ID and str(resolved.get("name", "")) == "삼라만상", "get_perk_data resolves the perk")
	_expect(is_equal_approx(Values.get_mythic_value(PERK_ID, "route_scatter_count_bonus_pct"), 300.0) and Values.has_perk(PERK_ID), "value table: route_scatter_count_bonus_pct 300")
	_expect(str(Values.CONVERSION_SOURCE_TO_PERK.get(PERK_ID, "")) == PERK_ID, "the peerless roster maps the art to itself in the conversion source map")
	_icon_contract()
	# 승리 보상 픽 절세무공 후보: 미보유 상태에서 후보 목록에 든다.
	var source: String = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
	_expect(source.contains("RuntimePerkCatalog.CONVERTED_MYTHIC_PERKS.keys()"), "supreme lane enumerates the mythic roster (so the new art is offered)")


func _icon_contract() -> void:
	var static_path := "res://assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon.png"
	var sheet_path := "res://assets/sprites/perks/accepted/feedback28/samra_mansang_perk_icon_sheet.png"
	_expect(str(IconRenderer.PERK_ICON_PATHS.get(PERK_ID, "")) == static_path and str(IconRenderer.PERK_SHEET_PATHS.get(PERK_ID, "")) == sheet_path, "icon paths point at the accepted feedback28 art")
	var renderer := IconRenderer.new()
	_expect(renderer.has_icon(PERK_ID) and renderer.has_animated_icon(PERK_ID) and is_equal_approx(renderer.get_icon_frame_interval_msec(PERK_ID), 250.0), "renderer: animated icon at the peerless 250ms cadence")
	var static_texture: Texture2D = load(static_path) as Texture2D
	var sheet_texture: Texture2D = load(sheet_path) as Texture2D
	_expect(static_texture != null and Vector2i(static_texture.get_width(), static_texture.get_height()) == Vector2i(128, 128), "static icon imports at 128x128")
	_expect(sheet_texture != null and Vector2i(sheet_texture.get_width(), sheet_texture.get_height()) == Vector2i(1024, 128), "sheet imports at 1024x128 (8x1)")
	var image := Image.new()
	if image.load(ProjectSettings.globalize_path(sheet_path)) == OK and image.get_width() == 1024:
		var frames: Array[PackedByteArray] = []
		var shells_match := true
		var first_rect: Rect2i = image.get_region(Rect2i(0, 0, 128, 128)).get_used_rect()
		for frame in range(8):
			var cell: Image = image.get_region(Rect2i(frame * 128, 0, 128, 128))
			frames.append(cell.get_data())
			if cell.get_used_rect() != first_rect:
				shells_match = false
		var distinct := true
		for a in range(8):
			for b in range(a + 1, 8):
				if frames[a] == frames[b]:
					distinct = false
		_expect(distinct and shells_match, "the eight frames differ inside one fixed hanji shell")
		var corners_clear := true
		for corner in [Vector2i(0, 0), Vector2i(127, 0), Vector2i(0, 127), Vector2i(127, 127)]:
			if not is_zero_approx(image.get_pixelv(corner).a):
				corners_clear = false
		_expect(corners_clear, "sheet cell corners stay transparent")
	_expect(GrantHelper.MYTHIC_PERK_IDS.has(PERK_ID) and GrantHelper.is_mythic_perk_id(PERK_ID), "the art joins the boss-chest peerless roster")
	var item_data: Dictionary = GrantHelper.build_acquisition_cinematic_item_data(PERK_ID, null)
	_expect(str(item_data.get("icon_sheet_path", "")) == sheet_path and int(item_data.get("icon_frame_msec", 0)) == 250 and int(item_data.get("icon_frame_count", 0)) == 8, "acquisition cinematic uses the same sheet, 250ms, 8 frames")


func _localization() -> void:
	var catalog := Catalog.new()
	for locale in ["en", "zh", "ja", "es", "pt_BR", "ru"]:
		LanguageSettings.set_test_locale_override(locale)
		var data: Dictionary = catalog.get_perk_data(PERK_ID)
		var name := str(data.get("name", ""))
		var detail := str(data.get("detail", ""))
		var hangul := RegEx.new()
		hangul.compile("[가-힣]")
		_expect(not name.is_empty() and hangul.search(name) == null and hangul.search(detail) == null and detail.contains("300%"), "%s: localized name/summary without Korean leak (%s / %s)" % [locale, name, detail])
	LanguageSettings.set_test_locale_override("ko")


func _count_scale_owner() -> void:
	var registry := Registry.new()
	var runtime := RuntimeState.new()
	registry.state = runtime
	var route := RouteOwner.new()
	route._active_registry = registry
	runtime.runtime_skill_levels = {}
	_expect(is_equal_approx(route._route_scatter_count_scale(), 1.0), "without the art the count scale is 1.0")
	runtime.runtime_skill_levels = {PERK_ID: 1}
	_expect(is_equal_approx(route._route_scatter_count_scale(), 4.0), "owned: count scale 4.0 (%s)" % route._route_scatter_count_scale())
	# 호출 경로: 경로 진입이 배율을 배치 begin 에 넘긴다(GRT-048 caller-path).
	var source: String = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(source.contains("PlayfieldWidthPolicy.get_width(_active_owner),\n\t\t_route_scatter_count_scale(),\n\t\t_route_scatter_kind_count_scales()\n\t)"), "_begin_route_aim passes the count scale and the per-kind scales into _route_pickup_state.begin")
	_expect(PickupState.scaled_pickup_count(2, 4.0) == 8 and PickupState.scaled_pickup_count(5, 4.0) == 20 and PickupState.scaled_pickup_count(3, 1.0) == 3 and PickupState.scaled_pickup_count(3, 0.5) == 3 and PickupState.scaled_pickup_count(0, 4.0) == 0, "scaled_pickup_count: ×4 rounds, never below base, zero stays zero")


func _placement_counts() -> void:
	# 같은 시드로 미보유(1.0)/보유(4.0) 배치를 비교한다. 기본 개수 합이 작은 시드를 골라 4배가 전부 자리 잡게 한다.
	var seed_value := _find_small_seed()
	_expect(seed_value > 0, "a seed with a small base roll exists")
	var base_state: Object = PickupState.new()
	var base: Dictionary = base_state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates())
	var base_pickups: Array[Dictionary] = base_state.get_pickups()
	var base_gold := _count(base_pickups, PickupState.KIND_GOLD)
	var base_muhon := _count(base_pickups, PickupState.KIND_MUHON)
	var scaled_state: Object = PickupState.new()
	var scaled: Dictionary = scaled_state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates(), null, Tuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH, 4.0)
	var scaled_pickups: Array[Dictionary] = scaled_state.get_pickups()
	_expect(bool(base.get("accepted", false)) and bool(scaled.get("accepted", false)), "both rolls are accepted")
	_expect(_count(scaled_pickups, PickupState.KIND_GOLD) == base_gold * 4 and _count(scaled_pickups, PickupState.KIND_MUHON) == base_muhon * 4, "owned: gold %d → %d, muhon %d → %d (×4)" % [base_gold, _count(scaled_pickups, PickupState.KIND_GOLD), base_muhon, _count(scaled_pickups, PickupState.KIND_MUHON)])
	_expect(_count(scaled_pickups, PickupState.KIND_ACTIVE_ITEM) == 1, "still exactly one active item")
	# 미보유 스트림 보존: 기본 픽업(금화·무혼·아이템)의 id·자리·양이 그대로이고 뒤에 덧붙는다.
	var prefix_same := scaled_pickups.size() >= base_pickups.size()
	for index in range(base_pickups.size()):
		if not prefix_same:
			break
		var a: Dictionary = base_pickups[index]
		var b: Dictionary = scaled_pickups[index]
		prefix_same = str(a.id) == str(b.id) and a.position == b.position and int(a.amount) == int(b.amount) and str(a.kind) == str(b.kind)
	_expect(prefix_same, "the unowned stream (ids, positions, amounts, item) is preserved as the prefix")
	var spacing_ok := true
	for i in range(scaled_pickups.size()):
		for j in range(i + 1, scaled_pickups.size()):
			if _pos(scaled_pickups[i]).distance_to(_pos(scaled_pickups[j])) < Tuning.TEMP_ROUTE_PICKUP_MIN_CENTER_GAP - 0.001:
				spacing_ok = false
	_expect(spacing_ok, "extras respect the minimum centre gap")
	var per_amount_ok := true
	for pickup in scaled_pickups:
		var expected := Tuning.ROUTE_PICKUP_GOLD_AMOUNT if str(pickup.kind) == PickupState.KIND_GOLD else 1
		if int(pickup.amount) != expected:
			per_amount_ok = false
	_expect(per_amount_ok, "each pickup keeps its base amount (count, not amount)")
	# 자리 부족: 터무니없는 배율도 경로를 거부하지 않고 기본보다 많이 깔고 멈춘다.
	var flood_state: Object = PickupState.new()
	var flood: Dictionary = flood_state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates(), null, Tuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH, 100.0)
	var flood_pickups: Array[Dictionary] = flood_state.get_pickups()
	_expect(bool(flood.get("accepted", false)) and flood_pickups.size() > base_pickups.size() and flood_pickups.size() < (base_gold + base_muhon) * 100, "a scale the field cannot hold still yields an accepted, fuller route (%d pickups)" % flood_pickups.size())
	_expect(flood_pickups.size() >= scaled_pickups.size(), "best-effort fill is monotonic in the scale")


func _ember_count() -> void:
	# 불씨는 별도 스트림(30%). 불씨가 뜨는 시드를 찾아 4개가 깔리는지 본다.
	var found := false
	for seed_value in range(1, 200):
		var state: Object = PickupState.new()
		state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates(), RunStateStub.new())
		if _count(state.get_pickups(), PickupState.KIND_EMBER) != 1:
			continue
		found = true
		var scaled_state: Object = PickupState.new()
		scaled_state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates(), RunStateStub.new(), Tuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH, 4.0)
		_expect(_count(scaled_state.get_pickups(), PickupState.KIND_EMBER) == 4, "owned: one ember roll scatters 4 embers (seed %d: %d)" % [seed_value, _count(scaled_state.get_pickups(), PickupState.KIND_EMBER)])
		var none_state: Object = PickupState.new()
		none_state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates(), RunStateStub.new(), Tuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH, 1.0)
		_expect(_count(none_state.get_pickups(), PickupState.KIND_EMBER) == 1, "unowned: the ember roll stays a single ember")
		break
	_expect(found, "an ember-rolling seed exists in 1..199 (ember rules flag on)")


func _amounts_unchanged() -> void:
	# 개당 양은 손대지 않는다: 금화 100/무혼 1 과 불씨 +1 은 보유 여부와 무관. 취금결·낙성결의 노드 선택 레인도
	# 2026-09-22 부터 개수 배율(_route_scatter_kind_count_scales → begin kind_count_scales)이라 접촉 지급량 헬퍼는 없다.
	var registry := Registry.new()
	var runtime := RuntimeState.new()
	registry.state = runtime
	var route := RouteOwner.new()
	route._active_registry = registry
	runtime.runtime_skill_levels = {PERK_ID: 1}
	_expect((route._route_scatter_kind_count_scales() as Dictionary).is_empty(), "owned samra alone: no per-kind scale entries")
	runtime.runtime_skill_levels = {PERK_ID: 1, "gold_digger": 1}
	var kind_scales: Dictionary = route._route_scatter_kind_count_scales()
	_expect(kind_scales.size() == 1 and is_equal_approx(float(kind_scales.get("gold", 0.0)), 1.4), "samra + 1-star gold_digger: only the gold kind scale 1.4 (%s)" % str(kind_scales))
	var seed_value := _find_small_seed()
	var state: Object = PickupState.new()
	var roll: Dictionary = state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates(), RunStateStub.new(), Tuning.PlayfieldWidthPolicy.DEFAULT_PLAYFIELD_WIDTH, 4.0, kind_scales)
	_expect(bool(roll.get("accepted", false)) and _count(state.get_pickups(), PickupState.KIND_GOLD) > 0 and _count(state.get_pickups(), PickupState.KIND_MUHON) > 0, "stacked (samra ×4 × gold_digger ×1.4) route must roll gold and muhon pickups")
	for pickup in state.get_pickups():
		var kind := str(pickup.get("kind", ""))
		if kind == PickupState.KIND_GOLD:
			_expect(int(pickup.get("amount", 0)) == 100, "owned: every gold pickup stays 100")
		elif kind == PickupState.KIND_MUHON:
			_expect(int(pickup.get("amount", 0)) == 1, "owned: every muhon pickup stays 1")
	var base_state: Object = PickupState.new()
	base_state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates(), RunStateStub.new())
	var base_gold := _count(base_state.get_pickups(), PickupState.KIND_GOLD)
	_expect(_count(state.get_pickups(), PickupState.KIND_GOLD) == PickupState.scaled_pickup_count(base_gold, 4.0 * 1.4), "the gold lane stacks multiplicatively with samra on the gold count (%d -> %d)" % [base_gold, _count(state.get_pickups(), PickupState.KIND_GOLD)])
	var source: String = FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_ascent_flow_map_progress.gd")
	_expect(source.contains("_run_state.apply_ember_delta(1, \"pickup\")") and not source.contains("_scale_route_scatter_amount") and not source.contains("_resolve_route_currency_contact_award"), "an ember pickup grants +1; no amount scaling or contact-award helper remains")


func _find_small_seed() -> int:
	for seed_value in range(1, 200):
		var state: Object = PickupState.new()
		var roll: Dictionary = state.begin({"seed": seed_value, "state": seed_value}, _targets(), _candidates())
		if not bool(roll.get("accepted", false)):
			continue
		var pickups: Array[Dictionary] = state.get_pickups()
		if _count(pickups, PickupState.KIND_GOLD) + _count(pickups, PickupState.KIND_MUHON) <= 5:
			return seed_value
	return 0


func _targets() -> Array[Dictionary]:
	return [
		{"id": "left", "position": Vector2(220.0, 165.0), "hit_radius": 49.0},
		{"id": "center", "position": Vector2(380.0, 165.0), "hit_radius": 49.0},
		{"id": "right", "position": Vector2(540.0, 165.0), "hit_radius": 49.0},
	]


func _candidates() -> Array[Dictionary]:
	return [{"name": "gauge_charge", "type": "active", "chance": 1.0}]


func _count(pickups: Array[Dictionary], kind: String) -> int:
	var total := 0
	for pickup in pickups:
		if str(pickup.get("kind", "")) == kind:
			total += 1
	return total


func _pos(pickup: Dictionary) -> Vector2:
	return pickup.get("position", Vector2.ZERO) as Vector2
