extends SceneTree

const ActiveItemBoomerangReturnHandler := preload("res://scripts/items/active_item_boomerang_return_handler.gd")
const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const ActiveItemThrowPolicy := preload("res://scripts/items/active_item_throw_policy.gd")
const PerkFusionSpectralTwinThrowState := preload("res://scripts/characters/perk_fusion_spectral_twin_throw_state.gd")
const PerkFusionByproductCatalog := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const ActiveItemThrowMolotovRenderer := preload("res://scripts/items/active_item_throw_molotov_renderer.gd")

const EXPECTED_THROW_ITEMS: Array[String] = [
	"banana",
	"boomerang",
	"dynamite",
	"flare",
	"grenade",
	"molotov",
	"soap",
	"tear_gas",
]

# EI-1 승인 계약(관제탑 판정 2026-09-04): 8x1, 8프레임. 이미지 치수에서 격자를
# 추정하지 않고 여기 선언한 값이 정본이며, 자산과 런타임 파생값 양쪽을 이 값에
# 맞춰 검증한다.
const EI1_SHEET_COLS := 8
const EI1_SHEET_ROWS := 1
const EI1_SHEET_FRAMES := 8
const EI1_FRAME_SIZE := 128
const RNG_PROBE_SEED := 20260905
const RNG_PROBE_DEPTH := 8192
# 프로덕션 update_boomerangs 를 관통시킬 생명주기 구간. trail 은 outgoing·returning
# 양쪽에서 매 프레임 돌고, ball 충돌은 spawn_break_particles 경로를 연다.
const LIFECYCLE_SCENARIOS: Array[Dictionary] = [
	{"label": "outgoing+trail", "phase": "outgoing", "ball": false},
	{"label": "returning+trail", "phase": "returning", "ball": false},
	{"label": "collision-break", "phase": "outgoing", "ball": true},
]

var _failures: Array[String] = []
var _boomerang_return_payloads: Array[Dictionary] = []


class FakeOwner:
	extends RefCounted

	var player_pos := Vector2(300.0, 680.0)
	var boss_pos := Vector2(330.0, 25.0)
	var active_item_slots: Array = []
	var ball_active := false
	var ball_pos := Vector2(-999.0, -999.0)


class FakeRuntimePerkState:
	extends RefCounted

	var owned := true
	var query_count := 0

	func _init(is_owned: bool = true) -> void:
		owned = is_owned

	func has_perk_fusion_byproduct(byproduct_id: String) -> bool:
		query_count += 1
		return owned and byproduct_id == PerkFusionSpectralTwinThrowState.BYPRODUCT_ID


class FakeAudio:
	extends RefCounted

	func play_throw() -> void:
		pass

	func play_boomerang_loop() -> void:
		pass

	func play_banana_throw() -> void:
		pass

	func play_soap_throw() -> void:
		pass

	func play_item_get() -> void:
		pass

	func stop_boomerang_loop() -> void:
		pass


class FakeRegistry:
	extends RefCounted

	var runtime_perk_state: Object
	var audio := FakeAudio.new()

	func _init(perk_state: Object) -> void:
		runtime_perk_state = perk_state

	func get_instance(key: String) -> Object:
		if key == "runtime_perk_state":
			return runtime_perk_state
		if key == "game_audio":
			return audio
		return null


class FakePickupRouter:
	extends RefCounted

	var collected_names: Array[String] = []

	func collect_field_item_to_owner_slots(
		field_item: Dictionary,
		_owner: Object,
		_registry: Object,
		_slot_controller: Object,
		_effect_controller: Object,
		_pickup_feedback_callback: Callable
	) -> void:
		collected_names.append(str(field_item.get("name", "")))


class FakeItemCatalog:
	extends RefCounted

	func build_item_by_name(item_name: String) -> Dictionary:
		return {"name": item_name}


class FakeSlotController:
	extends RefCounted

	var appended_items: Array[Dictionary] = []

	func append_item_data(
		_owner: Object,
		item_data: Dictionary,
		_registry: Object,
		_immediate: bool
	) -> void:
		appended_items.append(item_data.duplicate(true))


func _init() -> void:
	_verify_shared_throw_policy_roster()
	_verify_roll_boundaries_and_non_recursive_clone()
	_verify_fixed_target_clone_separation()
	_verify_controller_releases_two_projectiles_for_every_eligible_item()
	_verify_controller_negative_legs()
	_verify_spectral_boomerang_return_contract()
	_verify_clone_build_consumes_no_authoritative_rng()
	_verify_spectral_icon_sheet_wiring()
	_verify_dispatch_consumes_no_extra_authoritative_rng()
	_verify_clone_rng_is_deterministic()
	_verify_clone_lifecycle_consumes_no_authoritative_rng()
	_verify_clone_derived_payload_inherits_rng()
	_verify_clone_impact_paths_consume_no_authoritative_rng()
	_verify_clone_slip_rng_cleanup_boundaries()
	_verify_molotov_flame_draw_uses_presentation_rng()

	if _failures.is_empty():
		print("perk_fusion_spectral_twin_throw_smoke: ok")
		quit(0)
		return
	for failure: String in _failures:
		push_error(failure)
	quit(1)


func _verify_shared_throw_policy_roster() -> void:
	_expect(
		ActiveItemThrowPolicy.get_throw_windup_item_names() == EXPECTED_THROW_ITEMS,
		"the canonical windup throw roster should contain exactly eight items including soap"
	)
	_expect(
		not ActiveItemThrowPolicy.is_throw_windup_item("spider_mine"),
		"the direct-deploy spider mine must stay outside the windup throw roster"
	)


func _verify_roll_boundaries_and_non_recursive_clone() -> void:
	var pending := _pending_throw("grenade", 0.299999)
	var clone: Dictionary = PerkFusionSpectralTwinThrowState.build_clone_pending_throw(
		pending,
		0.299999
	)
	_expect(not clone.is_empty(), "a roll below 30 percent should create one spectral projectile")
	_expect(
		bool(clone.get(PerkFusionSpectralTwinThrowState.CLONE_MARKER_KEY, false)),
		"the spectral projectile should carry the recursion guard"
	)
	_expect(not bool(clone.get("recover_on_return", true)), "the spectral projectile should never be item-recoverable")
	_expect(
		not clone.has(PerkFusionSpectralTwinThrowState.FORCED_ROLL_KEY),
		"the deterministic smoke hook must not leak into the spectral projectile"
	)
	_expect(
		PerkFusionSpectralTwinThrowState.build_clone_pending_throw(pending, 0.30).is_empty(),
		"the exact 30-percent boundary should fail the less-than probability check"
	)
	_expect(
		PerkFusionSpectralTwinThrowState.build_clone_pending_throw(clone, 0.0).is_empty(),
		"a spectral projectile must never recursively create another projectile"
	)
	_expect(
		PerkFusionSpectralTwinThrowState.build_clone_pending_throw(
			_pending_throw("spider_mine", 0.0),
			0.0
		).is_empty(),
		"an ineligible direct-deploy item must not create a spectral projectile"
	)


func _verify_fixed_target_clone_separation() -> void:
	for item_name: String in ["banana", "soap", "dynamite"]:
		var pending := _pending_throw(item_name, 0.0)
		var original_target: Vector2 = pending.get("target_position", Vector2.ZERO)
		var clone: Dictionary = PerkFusionSpectralTwinThrowState.build_clone_pending_throw(
			pending,
			0.0,
			760.0
		)
		var clone_target: Vector2 = clone.get("target_position", Vector2.ZERO)
		_expect(
			is_equal_approx(absf(clone_target.x - original_target.x), 90.0),
			"%s clone should separate its otherwise identical landing target by 90px" % item_name
		)
		_expect(clone_target.y == original_target.y, "%s clone should preserve landing height" % item_name)


func _verify_controller_releases_two_projectiles_for_every_eligible_item() -> void:
	for item_name: String in EXPECTED_THROW_ITEMS:
		var controller := ActiveItemThrowController.new()
		var perk_state := FakeRuntimePerkState.new(true)
		controller._release_pending_throw(
			FakeOwner.new(),
			_pending_throw(item_name, 0.0),
			FakeRegistry.new(perk_state)
		)
		_expect(
			_projectile_count(controller, item_name) == 2,
			"owned Spectral Twin Throw should release two %s projectiles on a forced winning roll" % item_name
		)
		_expect(perk_state.query_count == 1, "%s release should query ownership exactly once" % item_name)
		if item_name == "boomerang" and controller.boomerangs.size() == 2:
			_expect(bool(controller.boomerangs[0].get("recover_on_return", false)), "the real boomerang should remain recoverable")
			_expect(not bool(controller.boomerangs[1].get("recover_on_return", true)), "the spectral boomerang should not be recoverable")


func _verify_controller_negative_legs() -> void:
	var losing_controller := ActiveItemThrowController.new()
	losing_controller._release_pending_throw(
		FakeOwner.new(),
		_pending_throw("banana", 0.30),
		FakeRegistry.new(FakeRuntimePerkState.new(true))
	)
	_expect(losing_controller.banana_projectiles.size() == 1, "a losing roll should release only the real projectile")

	var unowned_state := FakeRuntimePerkState.new(false)
	var unowned_controller := ActiveItemThrowController.new()
	unowned_controller._release_pending_throw(
		FakeOwner.new(),
		_pending_throw("soap", 0.0),
		FakeRegistry.new(unowned_state)
	)
	_expect(unowned_controller.soap_projectiles.size() == 1, "an unowned byproduct should release only the real projectile")
	_expect(unowned_state.query_count == 1, "an eligible unowned release should perform one ownership query")


func _verify_spectral_boomerang_return_contract() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new(FakeRuntimePerkState.new(true))
	var controller := ActiveItemThrowController.new()
	controller._release_pending_throw(owner, _pending_throw("boomerang", 0.0), registry)
	var player_center := Vector2(owner.player_pos.x + 155.0 * 0.5, owner.player_pos.y + 25.0)
	for index in range(controller.boomerangs.size()):
		var boomerang: Dictionary = controller.boomerangs[index]
		boomerang["phase"] = "returning"
		boomerang["position"] = player_center + Vector2(1.0 + float(index), 0.0)
		boomerang["start_position"] = boomerang["position"]
		boomerang["return_wobble_amp"] = 0.0
		controller.boomerangs[index] = boomerang
	_boomerang_return_payloads.clear()
	controller._update_boomerangs(
		owner,
		registry,
		1.0 / 60.0,
		Callable(self, "_collect_no_items"),
		Callable(self, "_capture_boomerang_return")
	)
	_expect(_boomerang_return_payloads.size() == 2, "both real and spectral boomerangs should reach the return callback")
	if _boomerang_return_payloads.size() == 2:
		_expect(bool(_boomerang_return_payloads[0].get("recover_on_return", false)), "the real boomerang callback should request recovery")
		_expect(not bool(_boomerang_return_payloads[1].get("recover_on_return", true)), "the spectral boomerang callback should preserve its no-recovery contract")

	var handler := ActiveItemBoomerangReturnHandler.new()
	var pickup_router := FakePickupRouter.new()
	var slot_controller := FakeSlotController.new()
	handler.pickup_router = pickup_router
	handler.item_catalog = FakeItemCatalog.new()
	var spectral_payload: Dictionary = (
		_boomerang_return_payloads[1].duplicate(true)
		if _boomerang_return_payloads.size() == 2
		else {"recover_on_return": false}
	)
	spectral_payload["picked_items"] = [{"name": "field_coin"}]
	handler.handle_return(
		owner,
		spectral_payload,
		registry,
		slot_controller,
		null,
		Callable()
	)
	_expect(pickup_router.collected_names == ["field_coin"], "a spectral boomerang should still deliver field items collected on return")
	_expect(slot_controller.appended_items.is_empty(), "a spectral boomerang should not grant a boomerang item on return")

	handler.handle_return(owner, {"picked_items": []}, registry, slot_controller, null, Callable())
	_expect(slot_controller.appended_items.size() == 1, "a real boomerang should retain the existing return grant")
	if slot_controller.appended_items.size() == 1:
		_expect(str(slot_controller.appended_items[0].get("name", "")) == "boomerang", "the real return grant should remain a boomerang")


func _collect_no_items(_position: Vector2, _radius: float) -> Array:
	return []


func _capture_boomerang_return(
	_owner: Object,
	payload: Dictionary,
	_registry: Object
) -> void:
	_boomerang_return_payloads.append(payload.duplicate(true))


func _pending_throw(item_name: String, roll_unit: float) -> Dictionary:
	return {
		"item_name": item_name,
		"start_position": Vector2(377.5, 705.0),
		"target_position": Vector2(380.0, 120.0),
		PerkFusionSpectralTwinThrowState.FORCED_ROLL_KEY: roll_unit,
	}


func _projectile_count(controller: Object, item_name: String) -> int:
	match item_name:
		"grenade":
			return controller.grenades.size()
		"flare":
			return controller.flares.size()
		"tear_gas":
			return controller.tear_gas_projectiles.size()
		"dynamite":
			return controller.dynamites.size()
		"molotov":
			return controller.molotovs.size()
		"boomerang":
			return controller.boomerangs.size()
		"banana":
			return controller.banana_projectiles.size()
		"soap":
			return controller.soap_projectiles.size()
	return 0


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


# 권위 RNG 계약: 복제 판정은 사용 1회당 정확히 1드로우만 쓴다. 순수 조립과
# 미보유 경로는 0드로우여야 하며, 그래야 허실쌍투 보유 여부가 다른 시스템의
# 권위 난수열을 밀어내지 않는다. 연출 난수는 별도 RandomNumberGenerator 규약.
func _verify_clone_build_consumes_no_authoritative_rng() -> void:
	seed(20260905)
	var baseline: Array[float] = [randf(), randf(), randf()]

	seed(20260905)
	var clone: Dictionary = PerkFusionSpectralTwinThrowState.build_clone_pending_throw(
		_pending_throw("banana", 0.1),
		0.1
	)
	var after_build: Array[float] = [randf(), randf(), randf()]
	_expect(not clone.is_empty(), "the 0.1 roll should still build a clone for this seal")
	_expect(after_build == baseline, "clone construction must not consume authoritative gameplay RNG")

	var controller := ActiveItemThrowController.new()
	var unowned_registry := FakeRegistry.new(FakeRuntimePerkState.new(false))
	seed(20260905)
	var unowned_clone: Dictionary = controller._build_spectral_twin_throw_clone(
		_pending_throw("grenade", 0.1),
		unowned_registry
	)
	var after_unowned: Array[float] = [randf(), randf(), randf()]
	_expect(unowned_clone.is_empty(), "an unowned perk should never build a clone")
	_expect(after_unowned == baseline, "an unowned perk must not advance authoritative gameplay RNG")

	var owned_registry := FakeRegistry.new(FakeRuntimePerkState.new(true))
	seed(20260905)
	controller._build_spectral_twin_throw_clone(_pending_throw("grenade", 0.1), owned_registry)
	var after_owned: Array[float] = [randf(), randf()]
	seed(20260905)
	randf()
	var after_exactly_one: Array[float] = [randf(), randf()]
	_expect(after_owned == after_exactly_one, "an owned activation should spend exactly one authoritative roll")

	seed(20260905)
	randf()
	var shifted: Array[float] = [randf(), randf(), randf()]
	_expect(shifted != baseline, "differential-seed counterproof should detect a consumed draw")


# EI-1 아이콘 씰. 개수 비교가 아니라 집합 차 0 이어야 8번째 희귀가 추가돼도
# 여기서 잡힌다. 시트 경로와 프레임 간격은 양쪽 다 있어야 하며, 한쪽만 있으면
# 런타임이 조용히 정지 프레임으로 떨어진다.
func _verify_spectral_icon_sheet_wiring() -> void:
	var missing_sheets: Array[String] = []
	var missing_intervals: Array[String] = []
	for rare_id_value: Variant in PerkFusionByproductCatalog.RARE_IDS:
		var rare_id := str(rare_id_value)
		if not RuntimePerkIconRenderer.PERK_SHEET_PATHS.has(rare_id):
			missing_sheets.append(rare_id)
		if not RuntimePerkIconRenderer.PERK_SHEET_FRAME_INTERVAL_MSEC.has(rare_id):
			missing_intervals.append(rare_id)
	_expect(missing_sheets.is_empty(), "every rare byproduct needs an animated sheet path (missing=%s)" % [missing_sheets])
	_expect(missing_intervals.is_empty(), "every rare byproduct needs a frame interval (missing=%s)" % [missing_intervals])

	var sheet_path := str(RuntimePerkIconRenderer.PERK_SHEET_PATHS.get(PerkFusionSpectralTwinThrowState.BYPRODUCT_ID, ""))
	_expect(sheet_path.ends_with("fusion_byproducts/spectral_twin_throw_orb_sheet.png"), "the approved EI-1 sheet should follow the sibling orb-sheet naming")
	_expect(FileAccess.file_exists(sheet_path), "the promoted EI-1 sheet should exist on disk")
	var image := Image.load_from_file(ProjectSettings.globalize_path(sheet_path))
	_expect(image != null and not image.is_empty(), "the EI-1 sheet should decode")
	if image != null and not image.is_empty():
		_expect(
			image.get_size() == Vector2i(EI1_FRAME_SIZE * EI1_SHEET_COLS, EI1_FRAME_SIZE * EI1_SHEET_ROWS),
			"the sheet must match the declared %dx%d grid, not an inferred one" % [EI1_SHEET_COLS, EI1_SHEET_ROWS]
		)
		_expect(EI1_SHEET_COLS * EI1_SHEET_ROWS == EI1_SHEET_FRAMES, "the declared grid and frame count must agree")
		_expect(image.detect_alpha() != Image.ALPHA_NONE, "the orb sheet should keep its cut-out alpha")
		for frame_index in range(EI1_SHEET_FRAMES):
			var cell := image.get_region(Rect2i(frame_index * EI1_FRAME_SIZE, 0, EI1_FRAME_SIZE, EI1_FRAME_SIZE))
			var opaque := 0
			for y in range(0, EI1_FRAME_SIZE, 2):
				for x in range(0, EI1_FRAME_SIZE, 2):
					if cell.get_pixel(x, y).a > 0.9:
						opaque += 1
			var samples := (EI1_FRAME_SIZE / 2) * (EI1_FRAME_SIZE / 2)
			var ratio := float(opaque) / float(maxi(1, samples))
			_expect(
				ratio >= 0.20 and ratio <= 0.75,
				"EI-1 cell %d should carry an uncropped orb fill at runtime size (ratio=%.3f)" % [frame_index, ratio]
			)
		var texture: Texture2D = load(sheet_path)
		_expect(texture != null, "the EI-1 sheet should resolve through the imported runtime path")
		if texture != null:
			_expect(
				int(texture.get_width() / maxi(1, texture.get_height())) == EI1_SHEET_FRAMES,
				"the runtime frame derivation must agree with the declared 8-frame contract"
			)

	var pruned: Dictionary = RuntimePerkIconRenderer.PERK_SHEET_PATHS.duplicate(true)
	pruned.erase(PerkFusionSpectralTwinThrowState.BYPRODUCT_ID)
	var pruned_missing: Array[String] = []
	for rare_id_value: Variant in PerkFusionByproductCatalog.RARE_IDS:
		if not pruned.has(str(rare_id_value)):
			pruned_missing.append(str(rare_id_value))
	_expect(
		pruned_missing == [PerkFusionSpectralTwinThrowState.BYPRODUCT_ID],
		"counterproof: dropping the sheet entry must be caught by the set-difference seal"
	)


# 권위 RNG 계약을 **실제 디스패치** 기준으로 못 박는다. 순수 조립만 재면
# throw_tear_gas / throw_boomerang / throw_soap 등이 발사 함수 안에서 쓰는 전역
# randf·randi 를 놓친다. 8종 전부에 대해 미보유 = 1발분, 보유·미발동 = 1발분 +
# 트리거 1드로우, 보유·발동 = 2발분 + 트리거 1드로우 임을 실측한다. 허상이
# 추가 난수를 훔치면 여기서 깨진다.
func _authoritative_draws(action: Callable) -> int:
	seed(RNG_PROBE_SEED)
	var reference: Array[float] = []
	for _index in range(RNG_PROBE_DEPTH + 1):
		reference.append(randf())
	seed(RNG_PROBE_SEED)
	action.call()
	var next_value := randf()
	for consumed in range(reference.size()):
		if is_equal_approx(reference[consumed], next_value):
			return consumed
	return -1


func _release_authoritative_draws(item_name: String, owned: bool, roll_unit: float) -> int:
	var controller := ActiveItemThrowController.new()
	var registry := FakeRegistry.new(FakeRuntimePerkState.new(owned))
	var owner := FakeOwner.new()
	var pending := _pending_throw(item_name, roll_unit)
	var action := func() -> void:
		controller._release_pending_throw(owner, pending, registry)
	return _authoritative_draws(action)


func _verify_dispatch_consumes_no_extra_authoritative_rng() -> void:
	var probe_counterproof := func() -> void:
		randf()
		randf()
	_expect(
		_authoritative_draws(probe_counterproof) == 2,
		"counterproof: the differential probe must count authoritative draws exactly"
	)
	for item_name: String in EXPECTED_THROW_ITEMS:
		var base_draws := _release_authoritative_draws(item_name, false, 0.0)
		var idle_draws := _release_authoritative_draws(item_name, true, 0.99)
		var proc_draws := _release_authoritative_draws(item_name, true, 0.0)
		print("spectral_twin_throw rng draws: %s base=%d idle=%d proc=%d clone=%d" % [item_name, base_draws, idle_draws, proc_draws, proc_draws - idle_draws])
		_expect(
			base_draws >= 0 and idle_draws >= 0 and proc_draws >= 0,
			"%s draw probe should stay inside its window (base=%d idle=%d proc=%d)" % [item_name, base_draws, idle_draws, proc_draws]
		)
		_expect(
			idle_draws == base_draws + 1,
			"%s: owning the perk must cost exactly one trigger roll when it does not proc (base=%d idle=%d)" % [item_name, base_draws, idle_draws]
		)
		_expect(
			proc_draws == idle_draws,
			"%s: the spectral clone must consume zero authoritative RNG; only the single trigger roll may differ (base=%d idle=%d proc=%d)" % [item_name, base_draws, idle_draws, proc_draws]
		)


# 허상 난수원은 이미 뽑힌 트리거 롤과 안정된 pending 데이터에서만 시드해야 한다.
# 벽시계로 시드하면 권위 난수열은 안 건드리지만 시드 재현·리플레이가 깨진다.
func _verify_clone_rng_is_deterministic() -> void:
	var clone_a: Dictionary = PerkFusionSpectralTwinThrowState.build_clone_pending_throw(_pending_throw("boomerang", 0.1), 0.1)
	var clone_b: Dictionary = PerkFusionSpectralTwinThrowState.build_clone_pending_throw(_pending_throw("boomerang", 0.1), 0.1)
	var clone_c: Dictionary = PerkFusionSpectralTwinThrowState.build_clone_pending_throw(_pending_throw("boomerang", 0.2), 0.2)
	var rng_a: Variant = clone_a.get(ActiveItemThrowPolicy.CLONE_RNG_KEY, null)
	var rng_b: Variant = clone_b.get(ActiveItemThrowPolicy.CLONE_RNG_KEY, null)
	var rng_c: Variant = clone_c.get(ActiveItemThrowPolicy.CLONE_RNG_KEY, null)
	_expect(
		rng_a is RandomNumberGenerator and rng_b is RandomNumberGenerator and rng_c is RandomNumberGenerator,
		"every spectral clone should carry its own dedicated RandomNumberGenerator"
	)
	if not (rng_a is RandomNumberGenerator and rng_b is RandomNumberGenerator and rng_c is RandomNumberGenerator):
		return
	var a := rng_a as RandomNumberGenerator
	var b := rng_b as RandomNumberGenerator
	var c := rng_c as RandomNumberGenerator
	_expect(a.seed == b.seed, "the same trigger roll and pending data must seed the same clone stream (no wall-clock seeding)")
	_expect(a.randf() == b.randf(), "identical roll and pending data must produce identical clone samples")
	_expect(c.seed != a.seed, "a different trigger roll must move the clone stream")
	_expect(
		ActiveItemThrowPolicy.clone_randf_range({}, 1.0, 1.0) == 1.0,
		"the ordinary throw path must keep falling back to the global authoritative stream"
	)


# 스폰 이후 라이프사이클도 허상은 전역 난수열을 밀면 안 된다. update_outgoing 만
# 재면 spawn_trail_particle / spawn_break_particles 를 놓치므로, 프로덕션
# update_boomerangs 를 outgoing·returning·트레일·충돌파괴 구간으로 관통시킨다.
func _verify_clone_lifecycle_consumes_no_authoritative_rng() -> void:
	var pair: Dictionary = _spawn_boomerang_pair()
	if pair.is_empty():
		return
	var real_boomerang: Dictionary = pair["real"]
	var spectral_boomerang: Dictionary = pair["spectral"]
	_expect(
		real_boomerang.get(ActiveItemThrowPolicy.CLONE_RNG_KEY, null) == null,
		"the real boomerang must keep using the global authoritative stream"
	)
	_expect(
		spectral_boomerang.get(ActiveItemThrowPolicy.CLONE_RNG_KEY, null) is RandomNumberGenerator,
		"the spectral boomerang must carry its clone RNG into its lifecycle payload"
	)
	for scenario: Dictionary in LIFECYCLE_SCENARIOS:
		var label := str(scenario.get("label", ""))
		var phase := str(scenario.get("phase", "outgoing"))
		var ball := bool(scenario.get("ball", false))
		var spectral_draws := _update_boomerangs_draws(spectral_boomerang, phase, ball)
		var real_draws := _update_boomerangs_draws(real_boomerang, phase, ball)
		print("spectral_twin_throw lifecycle: %s spectral=%d real=%d" % [label, spectral_draws, real_draws])
		_expect(
			spectral_draws == 0,
			"%s: the spectral boomerang lifecycle must consume zero authoritative RNG (got %d)" % [label, spectral_draws]
		)
		_expect(
			real_draws > 0,
			"counterproof %s: the real boomerang lifecycle must still draw from the authoritative stream (got %d)" % [label, real_draws]
		)


func _spawn_boomerang_pair() -> Dictionary:
	var controller := ActiveItemThrowController.new()
	controller._release_pending_throw(
		FakeOwner.new(),
		_pending_throw("boomerang", 0.0),
		FakeRegistry.new(FakeRuntimePerkState.new(true))
	)
	_expect(controller.boomerangs.size() == 2, "the lifecycle seal needs both the real and the spectral boomerang")
	if controller.boomerangs.size() != 2:
		return {}
	return {
		"real": (controller.boomerangs[0] as Dictionary).duplicate(true),
		"spectral": (controller.boomerangs[1] as Dictionary).duplicate(true),
	}


func _update_boomerangs_draws(template: Dictionary, phase: String, ball_active: bool) -> int:
	var controller := ActiveItemThrowController.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new(FakeRuntimePerkState.new(true))
	var entry: Dictionary = template.duplicate(true)
	entry["phase"] = phase
	if phase == "returning":
		# 스폰 위치는 플레이어 중심이라 그대로 두면 첫 프레임에 회수돼 트레일을
		# 타지 않는다. 실제 귀환 비행 중간 지점으로 옮겨 트레일 구간을 연다.
		entry["position"] = Vector2(380.0, 260.0)
		entry["start_position"] = Vector2(380.0, 260.0)
	controller.boomerangs.clear()
	controller.boomerangs.append(entry)
	owner.ball_active = ball_active
	if ball_active:
		var raw_pos: Variant = entry.get("position", Vector2.ZERO)
		owner.ball_pos = raw_pos if raw_pos is Vector2 else Vector2.ZERO
	var action := func() -> void:
		controller.throw_boomerang.update_boomerangs(
			controller,
			owner,
			registry,
			0.001,
			Callable(self, "_collect_no_items"),
			Callable(self, "_capture_boomerang_return")
		)
	return _authoritative_draws(action)


# 허상에서 파생된 지대·함정(최루 연막 존, 화염병 화염지대, 비누 착지)도 클론 전용
# 난수원을 물려받아야 한다. 실제 update 경로로 투사체 → 파생 payload 전환을 일으켜
# 키 상속과 권위 드로우를 함께 잰다.
func _verify_clone_derived_payload_inherits_rng() -> void:
	_check_derived_payload("tear_gas", "tear_gas_projectiles", "tear_gas_zones")
	_check_derived_payload("molotov", "molotovs", "molotov_fire_zones")
	_check_derived_payload("soap", "soap_projectiles", "landed_soaps")


func _check_derived_payload(item_name: String, projectile_field: String, derived_field: String) -> void:
	for spectral: bool in [false, true]:
		var controller := ActiveItemThrowController.new()
		var owner := FakeOwner.new()
		var registry := FakeRegistry.new(FakeRuntimePerkState.new(true))
		controller._release_pending_throw(owner, _pending_throw(item_name, 0.0), registry)
		var projectiles: Array = controller.get(projectile_field)
		_expect(projectiles.size() == 2, "%s should hold the real and the spectral projectile" % item_name)
		if projectiles.size() != 2:
			return
		var chosen: Dictionary = projectiles[1] if spectral else projectiles[0]
		var has_rng: bool = chosen.get(ActiveItemThrowPolicy.CLONE_RNG_KEY, null) is RandomNumberGenerator
		_expect(
			has_rng == spectral,
			"%s projectile clone RNG presence should be %s (spectral=%s)" % [item_name, spectral, spectral]
		)
		if item_name == "soap":
			# update_soaps 는 같은 틱에 update_landed 까지 돈다. 기본 FakeOwner 보스는
			# 착지 지점과 겹쳐 방금 생긴 함정을 즉시 밟아 없애므로, 자연 비행·착지를
			# 관측하려면 보스를 착지선에서 치워 둔다.
			owner.boss_pos = Vector2(20.0, 700.0)
		_force_derived_transition(item_name, chosen, controller)
		projectiles.clear()
		projectiles.append(chosen)
		# 파생 전환은 아이템마다 필요한 프레임 수가 다르다. 프로덕션 update 를 실제로
		# 반복 호출해 파생 payload 가 생길 때까지 진행시킨다(강제 주입이 아니다).
		var draws := _authoritative_draws(
			func() -> void:
				for _step in range(600):
					_advance_item(controller, owner, registry, item_name, chosen)
					if not (controller.get(derived_field) as Array).is_empty():
						return
		)
		var derived: Array = controller.get(derived_field)
		_expect(derived.size() >= 1, "%s should have produced its derived payload (got %d)" % [item_name, derived.size()])
		if derived.size() >= 1:
			var payload: Dictionary = derived[0]
			var payload_has_rng: bool = payload.get(ActiveItemThrowPolicy.CLONE_RNG_KEY, null) is RandomNumberGenerator
			_expect(
				payload_has_rng == spectral,
				"%s derived payload must inherit the clone RNG only for the spectral copy" % item_name
			)
		print("spectral_twin_throw derived: %s spectral=%s draws=%d" % [item_name, spectral, draws])
		if spectral:
			_expect(
				draws == 0,
				"%s: the spectral derived payload lifecycle must consume zero authoritative RNG (got %d)" % [item_name, draws]
			)
		else:
			_expect(
				draws > 0,
				"counterproof %s: the real derived payload lifecycle must still draw from the authoritative stream (got %d)" % [item_name, draws]
			)


# 충격·폭발 경로는 파생 payload 생성 이후에 돈다. 바나나 미끄러짐 방향, 폭렬화통
# 폭발 파티클, 비누 파열·포말이 각각 클론 난수원을 쓰는지 실제 프로덕션 함수를
# 불러 잰다. 실체 레그는 여전히 전역 난수열을 써야 반증이 성립한다.
func _verify_clone_impact_paths_consume_no_authoritative_rng() -> void:
	for spectral: bool in [false, true]:
		var banana_draws := _impact_draws("banana", spectral)
		var dynamite_draws := _impact_draws("dynamite", spectral)
		var soap_draws := _impact_draws("soap", spectral)
		print("spectral_twin_throw impact: spectral=%s banana=%d dynamite=%d soap=%d" % [
			spectral, banana_draws, dynamite_draws, soap_draws
		])
		for entry: Array in [["banana", banana_draws], ["dynamite", dynamite_draws], ["soap", soap_draws]]:
			var label := str(entry[0])
			var draws := int(entry[1])
			if spectral:
				_expect(
					draws == 0,
					"%s impact path must consume zero authoritative RNG for the spectral copy (got %d)" % [label, draws]
				)
			else:
				_expect(
					draws > 0,
					"counterproof %s impact path must still draw for the real copy (got %d)" % [label, draws]
				)


func _impact_draws(item_name: String, spectral: bool) -> int:
	var controller := ActiveItemThrowController.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new(FakeRuntimePerkState.new(true))
	controller._release_pending_throw(owner, _pending_throw(item_name, 0.0), registry)
	var projectiles: Array = controller.get(_projectile_field(item_name))
	if projectiles.size() != 2:
		_expect(false, "%s impact seal needs both projectiles" % item_name)
		return -1
	var projectile: Dictionary = projectiles[1] if spectral else projectiles[0]
	# 보스를 착지 지점 위에 두어 실제 밟힘/폭발 경로를 연다.
	owner.boss_pos = Vector2(330.0, 25.0)
	var landing := Vector2(380.0, 45.0)
	var action := func() -> void:
		match item_name:
			"banana":
				controller.throw_banana.land_banana(controller, landing, registry, projectile)
				controller.throw_banana.update_landed(controller, owner, registry, 1.0)
			"dynamite":
				controller.throw_dynamite.place_dynamite(controller, Vector2(380.0, 120.0), registry, projectile)
				var placed: Array = controller.placed_dynamites
				if not placed.is_empty():
					controller.throw_dynamite.trigger_explosion(
						controller, owner, registry, Vector2(380.0, 120.0), placed[0]
					)
			"soap":
				controller.throw_soap.land_soap(controller, landing, registry, projectile)
				controller.throw_soap.update_landed(controller, owner, registry, 1.0)
				# 포말은 SOAP_FOAM_SPAWN_INTERVAL_FRAMES 를 넘겨야 실제로 append 된다.
				for _step in range(180):
					controller.throw_soap.update_boss_slip(controller, owner, 1.0 / 60.0)
	var draws := _authoritative_draws(action)
	# 경로 미도달로 0 이 나오는 공허 통과를 막는다.
	match item_name:
		"banana":
			_expect(controller.banana_particles.size() > 0, "banana impact seal should have produced slip burst particles")
			_expect(
				float(controller.get("banana_boss_slip_timer_frames")) > 0.0,
				"banana impact seal should have armed the boss slip timer"
			)
		"dynamite":
			_expect(controller.dynamite_explosions.size() == 1, "dynamite impact seal should have produced one explosion")
			if controller.dynamite_explosions.size() == 1:
				var explosion: Dictionary = controller.dynamite_explosions[0]
				_expect(
					(explosion.get("particles", []) as Array).size() > 0,
					"dynamite impact seal should have seeded explosion particles"
				)
		"soap":
			_expect(controller.soap_particles.size() > 0, "soap impact seal should have produced burst particles")
			_expect(controller.soap_foam_trails.size() > 0, "soap impact seal should have spawned boss foam")
	return draws


# 화염 스파크는 표시 계층이다. 렌더러가 자기 난수원을 들고 있어야 draw 가 전역
# 권위 스트림도 허상 클론 스트림도 소비하지 않는다.
# ★범위 한정: 이 씰은 소스 계약과 난수원 인스턴스만 검사한다.
# `_draw_molotov_flame` 을 실제로 호출하지 않으므로 draw 경로 도달 증명은 아니다.
func _verify_molotov_flame_draw_uses_presentation_rng() -> void:
	var source := FileAccess.get_file_as_string("res://scripts/items/active_item_throw_molotov_renderer.gd")
	_expect(
		source.contains("_spark_rng.randf() < 0.10 * fl_ratio"),
		"the molotov flame spark gate should draw from the renderer-owned presentation RNG"
	)
	_expect(
		not source.contains("if randf() < 0.10 * fl_ratio"),
		"the molotov flame spark gate must not fall back to the global authoritative stream"
	)
	_expect(
		source.contains("_spark_rng.seed = MOLOTOV_SPARK_RNG_SEED"),
		"the spark RNG should be seeded deterministically instead of randomize() in draw"
	)
	var renderer := ActiveItemThrowMolotovRenderer.new()
	var spark_rng: Variant = renderer.get("_spark_rng")
	_expect(spark_rng is RandomNumberGenerator, "the renderer should own a dedicated spark RNG instance")
	if not (spark_rng is RandomNumberGenerator):
		return
	var rng := spark_rng as RandomNumberGenerator
	var first := rng.randf()
	var second := rng.randf()
	_expect(first != second, "the spark RNG should advance its own independent stream")
	var sample := func() -> void:
		rng.randf()
		rng.randf_range(-1.0, 1.0)
	_expect(
		_authoritative_draws(sample) == 0,
		"sampling the renderer spark RNG must consume zero authoritative RNG"
	)


# 클론 난수원 참조는 라운드 리셋과 점수 경계 양쪽에서 끊겨야 한다. 남으면 다음
# 라운드의 실체 비누 미끄러짐이 죽은 클론 스트림을 물려받는다.
func _verify_clone_slip_rng_cleanup_boundaries() -> void:
	for boundary: String in ["reset", "clear_round_boss_status_effects"]:
		var controller := ActiveItemThrowController.new()
		controller.set("soap_slip_clone_rng", RandomNumberGenerator.new())
		_expect(
			controller.get("soap_slip_clone_rng") is RandomNumberGenerator,
			"the cleanup seal needs a live clone RNG before the %s boundary" % boundary
		)
		if boundary == "reset":
			controller.reset()
		else:
			controller.clear_round_boss_status_effects()
		_expect(
			controller.get("soap_slip_clone_rng") == null,
			"%s must drop the spectral soap slip RNG reference" % boundary
		)


func _projectile_field(item_name: String) -> String:
	match item_name:
		"banana":
			return "banana_projectiles"
		"dynamite":
			return "dynamites"
		"soap":
			return "soap_projectiles"
	return ""


func _force_derived_transition(item_name: String, projectile: Dictionary, controller: Object) -> void:
	match item_name:
		"tear_gas":
			projectile["arrived"] = true
			projectile["emitted"] = false
			projectile["timer_frames"] = 100000.0
		"molotov":
			projectile["target_y"] = 10000.0
		"soap":
			# 비누는 강제 주입 없이 실제 비행으로 착지시킨다(controller 상수는
			# Object.get() 으로 읽히지 않아 강제값이 오히려 경로를 왜곡했다).
			pass


func _advance_item(controller: Object, owner: Object, registry: Object, item_name: String, projectile: Dictionary) -> void:
	match item_name:
		"tear_gas":
			controller.throw_tear_gas.update_projectiles(controller, owner, registry, 1.0 / 60.0)
		"molotov":
			controller.throw_molotov.update_molotovs(controller, owner, registry, 1.0 / 60.0)
		"soap":
			controller.throw_soap.update_soaps(controller, owner, registry, 1.0 / 60.0)
