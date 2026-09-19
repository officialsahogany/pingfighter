extends SceneTree

const WeatherEventState := preload("res://scripts/stages/common/weather_event_state.gd")
const WeatherEventRenderer := preload("res://scripts/stages/common/weather_event_renderer.gd")
const BattleDrawPlayfieldSceneContext := preload("res://scripts/core/battle_draw_playfield_scene_context.gd")
const BattleSceneWeatherUpdateDriver := preload("res://scripts/core/battle_scene_weather_update_driver.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const WeatherEventRenderBudget := preload("res://scripts/stages/common/weather_event_render_budget.gd")
const WeatherEventPayloadFactory := preload("res://scripts/stages/common/weather_event_payload_factory.gd")


class FakeRegistry:
	extends RefCounted

	var weather: Object
	var renderer: Object

	func get_instance(key: String) -> Object:
		match key:
			"weather_event_state":
				return weather
			"weather_event_renderer":
				return renderer
		return null


class FakeWeather:
	extends RefCounted

	var visible := true
	var active := false

	func has_visible_effects() -> bool:
		return visible

	func is_weather_active() -> bool:
		return active


class FakeWeatherRenderer:
	extends RefCounted

	var draw_count := 0

	func draw(
		_weather: Object,
		_canvas: CanvasItem,
		_shake_offset: Vector2 = Vector2.ZERO,
		_effect_lod_scale: float = 1.0
	) -> void:
		draw_count += 1


class FakeOwner:
	extends RefCounted

	var weather_type := "rain"
	var weather_event_active := true
	var weather_event_context := {"active": true, "type": "rain"}


class FakeSandDashState:
	extends RefCounted

	var snapshot := {"active": false, "direction": 0.0}

	func get_snapshot() -> Dictionary:
		return snapshot


class FakeSandOwner:
	extends RefCounted

	var player_pos := Vector2(300.0, 700.0)
	var player_paddle_width := 155.0
	var boss_pos := Vector2(330.0, 25.0)
	var boss_paddle_width := 100.0


class FakeSandBossAiState:
	extends RefCounted

	var snapshot := {"active": false}

	func get_dash_token_snapshot() -> Dictionary:
		return snapshot


class FakeSandRegistry:
	extends RefCounted

	var dash_state := FakeSandDashState.new()
	var boss_ai_state := FakeSandBossAiState.new()

	func get_instance(key: String) -> Object:
		if key == "smasher_dash_state":
			return dash_state
		if key == "boss_ai_state":
			return boss_ai_state
		return null

# Outward budget: the strictly-outward lift (max 6.5) plus the renderer's crest jitter.
const SAND_SPRAY_MAX_OUTWARD_GAP_PX := 9.0

const EXPECTED_LEG_COUNT := 20

var _failures: Array[String] = []
var _completed_legs := 0


func _init() -> void:
	_verify_state_render_lod_budgets()
	_leg_done()
	_verify_renderer_render_lod_budgets()
	_leg_done()
	_verify_hail_core_survives_debris_burst_window()
	_leg_done()
	_verify_renderer_prewarm_is_staged()
	_leg_done()
	_verify_inactive_weather_draw_is_skipped()
	_leg_done()
	_verify_owner_blank_weather_draw_is_skipped()
	_leg_done()
	_verify_playfield_context_includes_owner_weather()
	_leg_done()
	_verify_sand_kickup_spray_emission_gates()
	_leg_done()
	_verify_sand_kickup_spray_stays_in_budget()
	_leg_done()
	_verify_sand_kickup_spray_uses_isolated_rng()
	_leg_done()
	_verify_sand_kickup_spray_render_continuity()
	_leg_done()
	_verify_sand_kickup_spray_mirrors_and_walks()
	_leg_done()
	_verify_sand_kickup_spray_respects_drawn_surface()
	_leg_done()
	_verify_sand_kickup_spray_stays_on_eroded_ground()
	_leg_done()
	_verify_sand_kickup_spray_honours_the_drawn_stride()
	_leg_done()
	_verify_sand_kickup_spray_stays_on_drawn_mesh()
	_leg_done()
	_verify_sand_crest_jitter_allowance_covers_the_renderer()
	_leg_done()
	_verify_sand_ball_impact_stays_in_budget()
	_leg_done()
	_verify_sand_particles_survive_weather_end()
	_leg_done()
	_verify_draw_context_route()
	_leg_done()

	# A GDScript runtime error unwinds only the leg it happened in, so without a completion
	# sentinel a typo'd member would drop a whole leg and the file would still print ok and
	# quit 0 for anyone invoking it directly rather than through the runner (GRT-040).
	if _completed_legs != EXPECTED_LEG_COUNT:
		_failures.append(
			"only %d of %d verification legs ran to completion — a leg aborted mid-way (check for SCRIPT ERROR above)"
			% [_completed_legs, EXPECTED_LEG_COUNT]
		)

	if _failures.is_empty():
		print("weather_event_render_budget_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _leg_done() -> void:
	_completed_legs += 1


func _verify_state_render_lod_budgets() -> void:
	var weather := WeatherEventState.new()
	weather.weather_event_type = "rain"
	_expect(
		weather._get_render_particle_limit(1.0) == WeatherEventState.WEATHER_RENDER_PARTICLE_LIMIT,
		"state fallback should keep the full particle budget at normal quality"
	)
	_expect(
		weather._get_render_particle_limit(0.58) <= 24,
		"state fallback should use the severe particle budget at 72 FPS quality"
	)
	weather.weather_event_type = "gust"
	_expect(
		weather._get_render_particle_limit(0.58) >= 24,
		"state fallback should keep wind near-full under render LOD so the flow stays continuous"
	)
	_expect(
		weather._get_sand_render_stride(0.58) >= 5,
		"state fallback should stride sand segments under severe render LOD"
	)
	_expect(
		weather._get_particle_render_stride(0.58) >= 3,
		"state fallback should stride weather particles under severe render LOD"
	)
	_expect(
		weather._get_particle_render_stride_for_type("gust", 0.58) == 1
		and weather._get_particle_render_stride_for_type("breeze", 0.58) == 1,
		"state fallback should never stride-decimate wind (index-based stride flickers the sparse wind flow)"
	)
	_expect(
		weather._get_particle_render_stride_for_type("hail", 0.58) == 1,
		"state fallback should never stride-decimate hail (max 3 stones -> stride flips which one draws each frame, so a hailstone blinks in/out mid-fall)"
	)


func _verify_renderer_render_lod_budgets() -> void:
	var renderer := WeatherEventRenderer.new()
	var fire_context := {"type": "fire"}
	var wind_context := {"type": "breeze"}
	var rain_context := {"type": "rain"}
	_expect(
		renderer._get_render_particle_limit(fire_context, 0.58) <= 18,
		"texture weather renderer should use the severe fire particle budget at 72 FPS quality"
	)
	_expect(
		renderer._get_render_particle_limit(wind_context, 0.58) >= 24,
		"texture weather renderer should keep wind near-full under render LOD so the flow stays continuous"
	)
	_expect(
		renderer._get_particle_render_stride_for_context({"type": "breeze"}, 0.58) == 1
		and renderer._get_particle_render_stride_for_context({"type": "gust"}, 0.58) == 1,
		"texture weather renderer should never stride-decimate wind (index-based stride flickers the sparse wind flow)"
	)
	_expect(
		renderer._get_particle_render_stride_for_context({"type": "hail"}, 0.58) == 1,
		"texture weather renderer should never stride-decimate hail (max 3 stones -> stride flips which one draws each frame, so a hailstone blinks in/out mid-fall)"
	)
	_expect(
		renderer._get_particle_render_stride_for_context({"type": "rain"}, 0.58) >= 3,
		"texture weather renderer should still stride non-wind particles under severe render LOD"
	)
	_expect(
		renderer._get_render_particle_limit(rain_context, 0.58) <= 24,
		"texture weather renderer should use the severe generic particle budget at 72 FPS quality"
	)
	_expect(
		renderer._get_detailed_render_limit(
			WeatherEventRenderer.FIRE_DETAILED_EXPLOSION_RENDER_LIMIT,
			WeatherEventRenderer.FIRE_DETAILED_EXPLOSION_RENDER_LIMIT_LOD,
			WeatherEventRenderer.FIRE_DETAILED_EXPLOSION_RENDER_LIMIT_SEVERE_LOD,
			0.58
		) <= 1,
		"texture weather renderer should reduce detailed fire explosion particles under severe render LOD"
	)
	_expect(
		renderer._get_sand_polygon_stride(0.58) >= 5,
		"texture weather renderer should decimate sand polygon vertices under severe render LOD"
	)
	_expect(
		renderer._get_particle_render_stride(0.58) >= 3,
		"texture weather renderer should stride particles under severe render LOD"
	)


func _verify_hail_core_survives_debris_burst_window() -> void:
	# A single hail impact appends 17~98 short-lived impact/burst/shard/dust particles
	# to the BACK of the array, so the newest-N render window would evict the <=3 falling
	# core "hail" stones sitting at the FRONT -> the stone vanishes mid-air and later
	# "reappears" once the debris dies. Build that exact array: 3 core hail followed by a
	# 40-particle debris burst, then prove all 3 core stay render candidates while the
	# debris beyond the window is still budget-culled.
	var WeatherEventRenderBudget := preload("res://scripts/stages/common/weather_event_render_budget.gd")
	var particles: Array = []
	for _c in range(3):
		particles.append({"kind": "hail", "weather_type": "hail"})
	var debris_kinds := ["hail_impact", "hail_shard", "hail_burst"]
	for d in range(40):
		var debris_kind: String = debris_kinds[d % 3]
		particles.append({"kind": debris_kind, "weather_type": "hail"})

	var render_limit: int = WeatherEventRenderBudget.get_weather_particle_limit("hail", 0.58)
	var particle_start: int = max(0, particles.size() - render_limit)
	var stride: int = WeatherEventRenderBudget.get_particle_render_stride_for_type("hail", 0.58)
	_expect(
		particle_start > 3,
		"scenario must push the newest-N window past the 3 front core hail (else the test proves nothing)"
	)

	var core_rendered := 0
	var debris_rendered := 0
	var debris_culled := 0
	for index in range(particles.size()):
		var kind := str(particles[index].get("kind", ""))
		var skipped: bool = WeatherEventRenderBudget.should_skip_windowed_particle(
			"hail", kind, index, particle_start, stride
		)
		if kind == "hail":
			if not skipped:
				core_rendered += 1
		elif skipped:
			debris_culled += 1
		else:
			debris_rendered += 1

	_expect(
		core_rendered == 3,
		"all 3 falling core hail stones must stay render candidates even when a 40-particle debris burst overflows the newest-N window (core must never be evicted by transient debris)"
	)
	_expect(
		debris_culled > 0,
		"transient hail debris beyond the newest-N window must still be budget-culled (core-always-render must not disable the window for debris / perf)"
	)
	# Non-hail weather has no core exemption, so the window still cuts the front.
	_expect(
		WeatherEventRenderBudget.should_skip_windowed_particle("rain", "rain", 0, 10, 1),
		"non-core weather particles below the newest-N window must still be skipped"
	)


func _verify_renderer_prewarm_is_staged() -> void:
	var renderer := WeatherEventRenderer.new()
	_expect(
		WeatherEventRenderer.PREWARM_TEXTURE_KEYS.size() >= 6,
		"texture weather renderer should expose its generated prewarm texture list"
	)
	for index in range(WeatherEventRenderer.PREWARM_TEXTURE_KEYS.size() - 1):
		_expect(not bool(renderer.prewarm_assets_step()), "weather renderer prewarm should not generate every texture in one loading tick")
	_expect(bool(renderer.prewarm_assets_step()), "weather renderer staged prewarm should finish after one pass through the texture list")


func _verify_inactive_weather_draw_is_skipped() -> void:
	var weather := WeatherEventState.new()
	_expect(not weather.has_visible_effects(), "inactive weather should report no visible draw work")
	weather.warning_timer_frames = 1.0
	_expect(weather.has_visible_effects(), "weather warning text should keep the draw path visible")
	weather.warning_timer_frames = 0.0
	weather.weather_particles.append({"weather_type": "rain"})
	_expect(weather.has_visible_effects(), "residual weather particles should keep the draw path visible")
	weather.weather_particles.clear()
	weather.sand_depths = [0.0, 0.6]
	_expect(not weather.has_visible_effects(), "sand residue at or below SAND_MIN_SOLID_DEPTH is not solid, so it must not keep the draw path visible")
	weather.sand_depths = [0.0, WeatherEventState.SAND_MIN_SOLID_DEPTH + 0.5]
	_expect(weather.has_visible_effects(), "residual sand terrain should keep the draw path visible")


func _verify_owner_blank_weather_draw_is_skipped() -> void:
	var driver := BattleSceneWeatherUpdateDriver.new()
	var registry := FakeRegistry.new()
	var weather := FakeWeather.new()
	var renderer := FakeWeatherRenderer.new()
	registry.weather = weather
	registry.renderer = renderer

	driver.draw_weather(null, registry, Vector2.ZERO, {
		"weather_type": "",
		"weather_active": false,
		"weather_event_active": false,
		"weather_event_context": {},
	})
	_expect(renderer.draw_count == 0, "blank owner weather context should skip residual weather draw work")
	_expect(
		not driver.should_draw_weather(registry, {
			"weather_type": "",
			"weather_active": false,
			"weather_event_active": false,
			"weather_event_context": {},
		}),
		"blank owner weather context should skip the playfield weather perf sample"
	)

	weather.active = true
	driver.draw_weather(null, registry, Vector2.ZERO, {
		"weather_type": "",
		"weather_active": false,
		"weather_event_active": false,
		"weather_event_context": {},
	})
	_expect(renderer.draw_count == 0, "blank owner weather context should override stale active weather state")
	_expect(
		not driver.should_draw_weather(registry, {
			"weather_type": "",
			"weather_active": false,
			"weather_event_active": false,
			"weather_event_context": {},
		}),
		"blank owner weather context should skip the weather perf sample even when state is stale-active"
	)

	driver.draw_weather(null, registry, Vector2.ZERO, {
		"weather_type": "rain",
		"weather_active": true,
		"weather_event_active": true,
		"weather_event_context": {"active": true, "type": "rain"},
	})
	_expect(renderer.draw_count == 1, "active owner weather context should still reach the renderer")
	_expect(
		driver.should_draw_weather(registry, {
			"weather_type": "rain",
			"weather_active": true,
			"weather_event_active": true,
			"weather_event_context": {"active": true, "type": "rain"},
		}),
		"active owner weather context should keep the playfield weather perf sample"
	)

	driver.draw_weather(null, registry, Vector2.ZERO, {
		"weather_event_context": {"active": true, "type": "gust"},
	})
	_expect(renderer.draw_count == 2, "active nested weather context should still reach the renderer")


func _verify_playfield_context_includes_owner_weather() -> void:
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	var context: Dictionary = BattleDrawPlayfieldSceneContext.new().build(owner, Vector2.ZERO, registry)
	_expect(str(context.get("weather_type", "")) == "rain", "playfield draw context should include owner weather type")
	_expect(bool(context.get("weather_active", false)), "playfield draw context should include owner weather active alias")
	_expect(bool(context.get("weather_event_active", false)), "playfield draw context should include owner weather active flag")
	var weather_context: Dictionary = context.get("weather_event_context", {})
	_expect(str(weather_context.get("type", "")) == "rain", "playfield draw context should include nested owner weather type")
	_expect(bool(weather_context.get("active", false)), "playfield draw context should include nested owner weather active state")


# Builds a sand event whose bottom wall depth is fully controlled, so erosion output is
# deterministic without depending on the random wall generator.
func _build_sand_weather_fixture(depth: float) -> WeatherEventState:
	var weather := WeatherEventState.new()
	weather.force_start_weather_event("sand", 1, 1, null, null)
	var depths: Array = []
	for _index in range(weather._get_sand_segment_count("bottom")):
		depths.append(depth)
	weather.sand_wall_depths["bottom"] = depths
	weather.sand_depths = depths
	weather.weather_particles.clear()
	# The spray RNG is a bare RandomNumberGenerator, which Godot seeds RANDOMLY at
	# construction. Left alone, every leg that samples an emission position is a dice roll:
	# the wall-end leg in particular only catches a missing crest clamp on the frames whose
	# scatter happens to land in the outer half-segment, which measured ~1 run in 8 passing
	# GREEN with the clamp deleted. Pinning the seed makes those legs decide the same way
	# every run, so their RED counterproofs stay valid.
	weather._sand_spray_rng.seed = 20260815
	return weather


func _count_sand_particles(weather: Object) -> int:
	var total := 0
	for value in weather.weather_particles:
		if value is Dictionary and str(value.get("kind", "")) == "sand":
			total += 1
	return total


# Drives one physics frame of the real production entry point.
func _drive_sand_dash_frame(
	weather: Object,
	owner: Object,
	registry: Object,
	next_x: float,
	dashing: bool
) -> void:
	registry.dash_state.snapshot = {
		"active": dashing,
		"direction": signf(next_x - owner.player_pos.x),
	}
	weather.apply_player_motion_effects_to_result(
		{"player_pos": Vector2(next_x, owner.player_pos.y)},
		owner,
		registry,
		1.0
	)
	owner.player_pos = Vector2(next_x, owner.player_pos.y)


func _verify_sand_kickup_spray_emission_gates() -> void:
	var owner := FakeSandOwner.new()
	var registry := FakeSandRegistry.new()

	# Positive leg: a real dash across a loaded dune throws grains.
	var loaded := _build_sand_weather_fixture(40.0)
	owner.player_pos = Vector2(300.0, 700.0)
	_drive_sand_dash_frame(loaded, owner, registry, 328.0, true)
	_expect(
		_count_sand_particles(loaded) > 0,
		"dashing across sand must throw kick-up grains (the dash erosion return value was discarded before, so the wall silently lost depth with zero visual mass leaving it)"
	)

	# Negative leg: identical dash over BARE floor must stay silent. Sand clusters only
	# cover a few of the 56 segments, so keying on "is dashing" would puff over nothing.
	var bare := _build_sand_weather_fixture(0.0)
	owner.player_pos = Vector2(300.0, 700.0)
	_drive_sand_dash_frame(bare, owner, registry, 328.0, true)
	_expect(
		_count_sand_particles(bare) == 0,
		"dashing where the dune has no depth must throw nothing: the eroded total, not the dash flag, is the only proof sand was actually there"
	)

	# Negative leg: a wall-pinned dash still carves depth with zero displacement, and a
	# stationary sand fountain there reads as a bug. Erosion is measured WITHIN the same
	# fixture — the side walls come from the global random generator, so comparing totals
	# across two fixtures would be a coin flip, not an assertion.
	var pinned := _build_sand_weather_fixture(40.0)
	owner.player_pos = Vector2(0.0, 700.0)
	var pinned_depth_before: float = float(pinned.get_sand_total_depth())
	_drive_sand_dash_frame(pinned, owner, registry, 0.0, true)
	_expect(
		float(pinned.get_sand_total_depth()) < pinned_depth_before,
		"a wall-pinned dash must still erode: this feature must not change erosion behaviour, only add its missing visual"
	)
	_expect(
		_count_sand_particles(pinned) == 0,
		"a wall-pinned dash must not spray: with no relative motion there is nothing scraping the dune"
	)

	# Negative leg: sub-pixel creep is not a scrape either. This is distinct from the
	# pinned leg above, which is caught by the zero travel-direction guard.
	var creeping := _build_sand_weather_fixture(40.0)
	owner.player_pos = Vector2(300.0, 700.0)
	_drive_sand_dash_frame(creeping, owner, registry, 300.3, true)
	_expect(
		_count_sand_particles(creeping) == 0,
		"a dash creeping 0.3px must not spray: below SAND_SPRAY_MIN_TRAVEL_PX there is no scrape to throw grains"
	)


func _verify_sand_kickup_spray_stays_in_budget() -> void:
	var owner := FakeSandOwner.new()
	var registry := FakeSandRegistry.new()
	var weather := _build_sand_weather_fixture(40.0)
	var segment_count: int = weather._get_sand_segment_count("bottom")
	var peak_per_frame := 0
	var x := 100.0
	for frame_index in range(120):
		# Refill the dune each frame so erosion never runs dry: this is the worst case
		# for emission, which is exactly what the budget has to survive.
		var depths: Array = []
		for _index in range(segment_count):
			depths.append(40.0)
		weather.sand_wall_depths["bottom"] = depths
		weather.sand_depths = depths
		var before: int = weather.weather_particles.size()
		owner.player_pos = Vector2(x, 700.0)
		x += 28.0
		if x > 600.0:
			x = 100.0
		_drive_sand_dash_frame(weather, owner, registry, x, true)
		peak_per_frame = maxi(peak_per_frame, weather.weather_particles.size() - before)
		_expect(
			weather.weather_particles.size() <= WeatherEventState.SAND_VISUAL_PARTICLE_CAP,
			"sustained dashing must never grow sand particles past SAND_VISUAL_PARTICLE_CAP (sand has no other cap, and every live grain costs a full update + draw iteration even when the render window hides it)"
		)
	_expect(
		peak_per_frame > 0,
		"the budget leg must actually emit, otherwise the cap assertion above is vacuous"
	)
	_expect(
		peak_per_frame <= WeatherEventState.SAND_DASH_SPRAY_MAX_PER_FRAME,
		"one physics frame must emit at most the DASH allowance: the walk and dash erosion legs both run while dashing, so a spray keyed to both would double-emit and exceed this"
	)
	# The shipped render cap is 72, which is <= FPS_CAP_LOD_MAX_FPS, so live play runs at
	# SEVERE LOD. Sizing the cap against the full-quality window (72) would be measuring
	# a budget the shipped build never uses, and every grain above the real window is
	# invisible per-tick work that also evicts other sand bursts sooner.
	_expect(
		BattleRenderQuality.FPS_CAP_LOD_MAX_FPS >= BattleViewLayout.RENDER_FPS_CAP_STABLE_PREFERRED_MAX,
		"the shipped render cap must still fall inside the FPS-cap LOD band; if this flips, the sand budget below was sized against the wrong window"
	)
	_expect(
		WeatherEventState.SAND_VISUAL_PARTICLE_CAP
		<= WeatherEventState.WEATHER_RENDER_PARTICLE_LIMIT_SEVERE_LOD + 8,
		"the sand cap must stay close to the SEVERE-LOD render window (24), not the full-quality one: live play is the severe budget (GRT-029)"
	)
	_expect(
		peak_per_frame * 20 <= WeatherEventState.SAND_VISUAL_PARTICLE_CAP * 3,
		"emission must stay slow enough that a dash's grains die off near the cap instead of hard-deleting each other mid-fade"
	)


func _verify_sand_kickup_spray_uses_isolated_rng() -> void:
	var owner := FakeSandOwner.new()
	var registry := FakeSandRegistry.new()
	# Build the fixture BEFORE seeding: the wall generator legitimately uses the global
	# stream. Only the per-frame spray path is under test here.
	var weather := _build_sand_weather_fixture(40.0)

	seed(20260814)
	var control_rolls: Array[int] = [randi(), randi(), randi()]

	seed(20260814)
	owner.player_pos = Vector2(300.0, 700.0)
	_drive_sand_dash_frame(weather, owner, registry, 328.0, true)
	_expect(
		_count_sand_particles(weather) > 0,
		"the RNG isolation leg must actually spray, otherwise it proves nothing"
	)
	var after_rolls: Array[int] = [randi(), randi(), randi()]
	_expect(
		control_rolls == after_rolls,
		"the dash spray must draw from its own RandomNumberGenerator: it is the first PER-FRAME sand producer, so using the global stream would advance authoritative gameplay RNG on every dash frame (AGENTS.md presentation-randomness rule)"
	)


func _verify_sand_kickup_spray_render_continuity() -> void:
	# Sand became a per-frame producer, so the array now appends AND trims every tick and
	# every survivor's index shifts. Under a stride the `(index - particle_start) % stride`
	# residue then rotates each tick and each grain draws one tick in N — the documented
	# sparse-stride strobe that wind and hail are already exempt from.
	_expect(
		WeatherEventRenderBudget.is_stride_exempt_weather_type("sand"),
		"sand must be stride-exempt now that paddle kick-up shifts every index every tick, or each grain strobes at a 1-in-3 duty cycle under the shipped severe LOD"
	)
	_expect(
		WeatherEventRenderBudget.get_particle_render_stride_for_type("sand", 0.58) == 1,
		"sand must never be stride-decimated at the shipped severe-LOD effect scale"
	)
	# Control: the exemption must not leak into dense ambient weather.
	_expect(
		WeatherEventRenderBudget.get_particle_render_stride_for_type("rain", 0.58) > 1,
		"dense ambient weather must still be stride-decimated under severe LOD"
	)
	# The window cut is a separate mechanism and must survive the exemption.
	_expect(
		WeatherEventRenderBudget.should_skip_windowed_particle("sand", "sand", 0, 10, 1),
		"stride exemption must not disable the newest-N window cut for sand"
	)


func _verify_sand_kickup_spray_mirrors_and_walks() -> void:
	var owner := FakeSandOwner.new()
	var registry := FakeSandRegistry.new()

	# Boss / ceiling wall: the mirror path must work and must throw grains DOWNWARD,
	# away from the band, rather than reusing the floor's upward launch.
	var weather := _build_sand_weather_fixture(40.0)
	var top_depths: Array = []
	for _index in range(weather._get_sand_segment_count("top")):
		top_depths.append(40.0)
	weather.sand_wall_depths["top"] = top_depths
	weather.weather_particles.clear()
	registry.boss_ai_state.snapshot = {"active": true}
	owner.boss_pos = Vector2(300.0, 25.0)
	weather.apply_boss_motion_effects_to_result(
		{"boss_pos": Vector2(328.0, 25.0)}, owner, registry, 1.0
	)
	var ceiling_grains: Array = []
	for value in weather.weather_particles:
		if value is Dictionary and str(value.get("kind", "")) == "sand":
			ceiling_grains.append(value)
	_expect(
		not ceiling_grains.is_empty(),
		"a boss dash across the ceiling dune must spray too: the mirror path is easy to leave unwired"
	)
	for grain in ceiling_grains:
		_expect(
			float(grain.get("vy", 0.0)) > 0.0,
			"ceiling grains must launch downward, away from the top band"
		)
		_expect(
			float(grain.get("y", 0.0)) < 400.0,
			"ceiling grains must spawn at the TOP wall surface, not the floor's"
		)

	# Walking (not dashing) must also throw grains, and must be able to throw them
	# BACKWARD. The walk leg emits at most one grain per frame, so a wake/bow split
	# derived from a per-frame loop index would pin every walking grain to the bow slot.
	var walker := _build_sand_weather_fixture(40.0)
	var walk_registry := FakeSandRegistry.new()
	var walk_owner := FakeSandOwner.new()
	walk_owner.player_pos = Vector2(120.0, 700.0)
	var backward_grains := 0
	var walk_grains := 0
	var walk_x := 120.0
	for _frame in range(90):
		var refill: Array = []
		for _index in range(walker._get_sand_segment_count("bottom")):
			refill.append(40.0)
		walker.sand_wall_depths["bottom"] = refill
		walker.sand_depths = refill
		walker.weather_particles.clear()
		walk_x = 120.0 + fmod(walk_x + 3.0 - 120.0, 460.0)
		_drive_sand_dash_frame(walker, walk_owner, walk_registry, walk_x, false)
		for value in walker.weather_particles:
			if not (value is Dictionary) or str(value.get("kind", "")) != "sand":
				continue
			walk_grains += 1
			if float(value.get("vx", 0.0)) < 0.0:
				backward_grains += 1
	_expect(
		walk_grains > 0,
		"walking across sand must eventually throw grains, not just silently carve the dune"
	)
	_expect(
		backward_grains > 0,
		"walking must be able to throw a grain BACKWARD: the wake/bow split must survive a leg that only ever emits one grain per frame"
	)


# Depth one render stride actually paints at world_pos: it samples every Nth segment
# centre and straight-lines between them, so a trench in an unsampled segment is bridged.
# Written independently of the production helper so it can disagree with it.
func _drawn_depth_for_stride(depths: Array, world_pos: float, stride: int) -> float:
	var axis_start: float = WeatherEventState.SAND_HORIZONTAL_START
	var seg: float = WeatherEventState.SAND_SEG_SIZE
	var sampled: Array[int] = []
	for index in range(0, depths.size(), maxi(stride, 1)):
		sampled.append(index)
	if sampled[sampled.size() - 1] != depths.size() - 1:
		sampled.append(depths.size() - 1)
	for slot in range(sampled.size() - 1):
		var low_index: int = sampled[slot]
		var high_index: int = sampled[slot + 1]
		var low_x: float = axis_start + float(low_index) * seg + seg * 0.5
		var high_x: float = axis_start + float(high_index) * seg + seg * 0.5
		if world_pos < low_x or world_pos > high_x:
			continue
		var blend: float = clampf((world_pos - low_x) / maxf(0.001, high_x - low_x), 0.0, 1.0)
		return lerpf(float(depths[low_index]), float(depths[high_index]), blend)
	return float(depths[clampi(int((world_pos - axis_start) / seg), 0, depths.size() - 1)])


func _severe_drawn_depth(depths: Array, world_pos: float) -> float:
	return _drawn_depth_for_stride(depths, world_pos, WeatherEventRenderBudget.SAND_RENDER_STRIDE_SEVERE_LOD)


func _verify_sand_kickup_spray_respects_drawn_surface() -> void:
	var owner := FakeSandOwner.new()
	var registry := FakeSandRegistry.new()
	var weather := _build_sand_weather_fixture(40.0)
	var segment_count: int = weather._get_sand_segment_count("bottom")
	# NON-uniform wall: deep dune with a narrow trench cut into segments the severe
	# renderer never samples. A uniform 40/0 fixture cannot detect this class of bug.
	var depths: Array = []
	for index in range(segment_count):
		depths.append(2.0 if index % WeatherEventRenderBudget.SAND_RENDER_STRIDE_SEVERE_LOD == 2 else 42.0)
	# The gap budget below is only meaningful if the shipped quality really resolves to
	# the severe stride, which is what _severe_drawn_depth models.
	_expect(
		weather._get_sand_spray_render_stride() == WeatherEventRenderBudget.SAND_RENDER_STRIDE_SEVERE_LOD,
		"the spray must resolve the LIVE render stride to the shipped severe one here; if this flips, the surface assertions below are measuring a stride the build never draws"
	)
	# Sweep the whole wall over many frames: trenches are 1-in-N segments, so a single
	# 28 px dash frame emits too few grains to reliably land on one.
	var checked := 0
	var buried := 0
	var floating := 0
	var worst_depth_inside := 0.0
	var worst_gap := 0.0
	var x := 100.0
	owner.player_pos = Vector2(x, 700.0)
	for _frame in range(40):
		var refill: Array = []
		for index in range(segment_count):
			refill.append(2.0 if index % WeatherEventRenderBudget.SAND_RENDER_STRIDE_SEVERE_LOD == 2 else 42.0)
		weather.sand_wall_depths["bottom"] = refill
		weather.sand_depths = refill
		weather.weather_particles.clear()
		x += 28.0
		if x > 580.0:
			x = 100.0
			owner.player_pos = Vector2(x, 700.0)
			continue
		_drive_sand_dash_frame(weather, owner, registry, x, true)
		for value in weather.weather_particles:
			if not (value is Dictionary) or str(value.get("kind", "")) != "sand":
				continue
			checked += 1
			var grain_x: float = float(value.get("x", 0.0))
			var grain_y: float = float(value.get("y", 0.0))
			var drawn_surface_y: float = WeatherEventState.FIELD_HEIGHT - _severe_drawn_depth(refill, grain_x)
			if grain_y > drawn_surface_y + 1.0:
				buried += 1
				worst_depth_inside = maxf(worst_depth_inside, grain_y - drawn_surface_y)
			# Opposite direction, measured against the SHIPPED severe surface — the one the
			# player actually sees. Measuring against whatever surface production picked
			# would just restate production's own choice and pass by construction.
			if drawn_surface_y - grain_y > SAND_SPRAY_MAX_OUTWARD_GAP_PX:
				floating += 1
				worst_gap = maxf(worst_gap, drawn_surface_y - grain_y)
	_expect(checked > 8, "the drawn-surface leg must produce a real sample of grains, or it proves nothing")
	_expect(
		buried == 0,
		"%d/%d kick-up grains started INSIDE the painted dune (worst %.1f px deep): the SEVERE renderer bridges over trenches in segments it never samples, so spraying from the raw trench depth buries the grain and it climbs out of solid sand" % [buried, checked, worst_depth_inside]
	)
	_expect(
		floating == 0,
		"%d/%d kick-up grains started too far ABOVE every crest the renderer paints at their own column (worst %.1f px, budget %.1f): the safe upper bound must be one of the real per-stride surfaces, not a maximum borrowed from unrelated segments" % [floating, checked, worst_gap, SAND_SPRAY_MAX_OUTWARD_GAP_PX]
	)


func _verify_sand_kickup_spray_stays_on_eroded_ground() -> void:
	var owner := FakeSandOwner.new()
	var registry := FakeSandRegistry.new()
	var weather := _build_sand_weather_fixture(40.0)
	var segment_count: int = weather._get_sand_segment_count("bottom")
	# Partial cluster: sand only on the LEFT half of the swept span. A dash clipping the
	# cluster edge must not throw grains up off the untouched bare floor to its right.
	var last_sanded_index: int = 26
	var depths: Array = []
	for index in range(segment_count):
		depths.append(40.0 if index <= last_sanded_index else 0.0)
	# The cluster ends where its LAST segment ends, which is a segment boundary — not an
	# arbitrary x. Deriving it keeps the assertion honest if the fixture changes.
	var boundary_x: float = (
		WeatherEventState.SAND_HORIZONTAL_START
		+ float(last_sanded_index + 1) * WeatherEventState.SAND_SEG_SIZE
	)
	weather.sand_wall_depths["bottom"] = depths
	weather.sand_depths = depths
	weather.weather_particles.clear()
	# Paddle centre sweeps from inside the cluster to well past its edge.
	owner.player_pos = Vector2(boundary_x - 155.0 * 0.5 - 20.0, 700.0)
	_drive_sand_dash_frame(weather, owner, registry, owner.player_pos.x + 90.0, true)

	var checked := 0
	var off_cluster := 0
	var worst_x := 0.0
	for value in weather.weather_particles:
		if not (value is Dictionary) or str(value.get("kind", "")) != "sand":
			continue
		checked += 1
		var grain_x: float = float(value.get("x", 0.0))
		# Held to the ACTUAL cluster edge, not a padded one: an erode call reaches
		# radius_segments beyond its centre, so a slack allowance would let the span
		# silently drift back onto bare floor.
		if grain_x > boundary_x:
			off_cluster += 1
			worst_x = maxf(worst_x, grain_x)
	_expect(checked > 0, "the boundary-dash leg must actually produce grains, or it proves nothing")
	_expect(
		off_cluster == 0,
		"%d/%d kick-up grains landed past the cluster edge (worst x=%.1f vs edge %.1f): erosion reports only a TOTAL, so emitting anywhere but the segments that actually lost depth throws sand off bare floor the dash never disturbed" % [off_cluster, checked, worst_x, boundary_x]
	)
	# The recorded span is the mechanism. It must cover only segments that actually lost
	# depth — an erode CALL centre can sit on bare floor while a neighbouring column is
	# what eroded, so a call-centre span would reach past the cluster.
	_expect(
		weather._has_sand_erode_hit_span() and weather._sand_erode_hit_max <= boundary_x,
		"the recorded erode span must end at the cluster edge (recorded max=%.1f vs edge %.1f): it has to come from eroded SEGMENTS, not from erode call centres" % [weather._sand_erode_hit_max, boundary_x]
	)


func _verify_sand_kickup_spray_honours_the_drawn_stride() -> void:
	# A LONE SPIKE is the only shape that separates the strides: at the spike's own column
	# a fine stride paints the peak, while the shipped severe stride bridges straight past
	# it. The alternating-trench fixture used by the surface leg cannot tell them apart —
	# its trenches sit on unsampled indices, so severe and max-over-all-strides return the
	# same number everywhere and the stride choice is unsealed.
	var weather := _build_sand_weather_fixture(40.0)
	var segment_count: int = weather._get_sand_segment_count("bottom")
	var spike_index: int = 11
	var depths: Array = []
	for index in range(segment_count):
		depths.append(42.0 if index == spike_index else 2.0)
	weather.sand_wall_depths["bottom"] = depths
	weather.sand_depths = depths

	var seg: float = WeatherEventState.SAND_SEG_SIZE
	var spike_x: float = WeatherEventState.SAND_HORIZONTAL_START + float(spike_index) * seg + seg * 0.5
	var fine: float = weather._get_sand_depth_at("bottom", spike_x, 1)
	var severe: float = weather._get_sand_depth_at(
		"bottom", spike_x, WeatherEventRenderBudget.SAND_RENDER_STRIDE_SEVERE_LOD
	)
	_expect(
		fine > severe + 20.0,
		"the fixture must actually separate the strides at the spike (fine=%.1f severe=%.1f), or the stride assertions below prove nothing" % [fine, severe]
	)
	# Each must equal the surface that stride really paints, computed independently here.
	_expect(
		is_equal_approx(fine, _drawn_depth_for_stride(depths, spike_x, 1)),
		"crest lookup at stride 1 must equal the stride-1 surface (%.2f vs %.2f)" % [fine, _drawn_depth_for_stride(depths, spike_x, 1)]
	)
	_expect(
		is_equal_approx(severe, _drawn_depth_for_stride(depths, spike_x, WeatherEventRenderBudget.SAND_RENDER_STRIDE_SEVERE_LOD)),
		"crest lookup at the severe stride must equal the severe surface, not a maximum taken across strides (%.2f vs %.2f)" % [severe, _drawn_depth_for_stride(depths, spike_x, WeatherEventRenderBudget.SAND_RENDER_STRIDE_SEVERE_LOD)]
	)

	# End to end: a dash over the spike must leave grains near the SEVERE surface, which is
	# what the shipped build paints. Taking a maximum across strides instead puts them ~40 px
	# above it.
	var owner := FakeSandOwner.new()
	var registry := FakeSandRegistry.new()
	var checked := 0
	var worst_gap := 0.0
	for _frame in range(24):
		var refill: Array = []
		for index in range(segment_count):
			refill.append(42.0 if index == spike_index else 2.0)
		weather.sand_wall_depths["bottom"] = refill
		weather.sand_depths = refill
		weather.weather_particles.clear()
		owner.player_pos = Vector2(spike_x - 155.0 * 0.5 - 30.0, 700.0)
		_drive_sand_dash_frame(weather, owner, registry, owner.player_pos.x + 28.0, true)
		for value in weather.weather_particles:
			if not (value is Dictionary) or str(value.get("kind", "")) != "sand":
				continue
			var grain_x: float = float(value.get("x", 0.0))
			var grain_y: float = float(value.get("y", 0.0))
			var surface_y: float = WeatherEventState.FIELD_HEIGHT - _severe_drawn_depth(refill, grain_x)
			checked += 1
			worst_gap = maxf(worst_gap, absf(surface_y - grain_y))
	_expect(checked > 4, "the stride leg must actually spray over the spike, or it proves nothing")
	_expect(
		worst_gap <= SAND_SPRAY_MAX_OUTWARD_GAP_PX,
		"grains near a lone spike must sit on the SEVERE surface the build paints (worst %.1f px, budget %.1f): a crest lookup that maximises across strides picks the spike the severe mesh bridges past" % [worst_gap, SAND_SPRAY_MAX_OUTWARD_GAP_PX]
	)


func _verify_sand_kickup_spray_stays_on_drawn_mesh() -> void:
	# The dune mesh stitches consecutive crest vertices, and those sit at segment
	# CENTRES — so it spans first-centre..last-centre, half a segment short of the wall
	# at each end. Erosion reaches the outer segment BOUNDARIES, so a dash at the very end
	# of the wall can otherwise spray off geometry that is never painted. Both stops are
	# driven with the BOSS: its narrower paddle is what reaches the LEFT end (centre 50 ->
	# segment 0), where the player's minimum centre stops short.
	var registry := FakeSandRegistry.new()
	var weather := _build_sand_weather_fixture(40.0)
	var top_count: int = weather._get_sand_segment_count("top")
	var seg: float = WeatherEventState.SAND_SEG_SIZE
	var axis_start: float = WeatherEventState.SAND_HORIZONTAL_START
	var crest_low: float = axis_start + seg * 0.5
	var crest_high: float = axis_start + float(top_count - 1) * seg + seg * 0.5

	var checked := 0
	var off_mesh := 0
	var worst_x := 0.0
	# Deterministic proof the clamp was exercised: at least one frame must have eroded
	# PAST the crest span, and grains must still reach the very end of it. Counting grains
	# alone cannot do this — mid-wall frames dominate the count, so removing the clamp only
	# fails the bound on the rare frame that happens to sample the outer half-segment.
	var frames_past_span := 0
	var reached_low := false
	var reached_high := false
	for pass_index in range(2):
		var owner := FakeSandOwner.new()
		var boss_width: float = owner.boss_paddle_width
		# Pass 0 drives into the RIGHT end stop, pass 1 into the LEFT.
		var start_x: float = (WeatherEventState.FIELD_WIDTH - boss_width - 90.0) if pass_index == 0 else 90.0
		owner.boss_pos = Vector2(start_x, 25.0)
		registry.boss_ai_state.snapshot = {"active": true}
		for _step in range(6):
			var refill: Array = []
			for _index in range(top_count):
				refill.append(40.0)
			weather.sand_wall_depths["top"] = refill
			weather.weather_particles.clear()
			var next_x: float = clampf(
				owner.boss_pos.x + (28.0 if pass_index == 0 else -28.0),
				0.0,
				WeatherEventState.FIELD_WIDTH - boss_width
			)
			weather.apply_boss_motion_effects_to_result(
				{"boss_pos": Vector2(next_x, 25.0)}, owner, registry, 1.0
			)
			owner.boss_pos = Vector2(next_x, 25.0)
			if weather._has_sand_erode_hit_span() and (
				weather._sand_erode_hit_max > crest_high or weather._sand_erode_hit_min < crest_low
			):
				frames_past_span += 1
			for value in weather.weather_particles:
				if not (value is Dictionary) or str(value.get("kind", "")) != "sand":
					continue
				checked += 1
				var grain_x: float = float(value.get("x", 0.0))
				if grain_x < crest_low - 0.5 or grain_x > crest_high + 0.5:
					off_mesh += 1
					worst_x = maxf(worst_x, absf(grain_x - clampf(grain_x, crest_low, crest_high)))
				if grain_x <= crest_low + seg:
					reached_low = true
				if grain_x >= crest_high - seg:
					reached_high = true
	_expect(checked > 0, "the wall-end leg must actually produce grains, or it proves nothing")
	_expect(
		frames_past_span > 0,
		"the wall-end leg must actually erode past the crest span at least once, otherwise the clamp it exists to seal is never exercised and this leg passes vacuously"
	)
	_expect(
		off_mesh == 0,
		"%d/%d kick-up grains landed outside the painted dune mesh (worst %.1f px past the crest span %.1f..%.1f): the mesh stops at the outer segment CENTRES while erosion reaches the segment boundaries" % [off_mesh, checked, worst_x, crest_low, crest_high]
	)
	# Two-sided: an over-tight crest span would also keep off_mesh at 0 while silently
	# withholding grains from dune the renderer really paints.
	_expect(
		reached_low and reached_high,
		"grains must still reach BOTH ends of the crest span (low=%s high=%s): a crest span narrower than the painted mesh passes the containment check while starving the wall ends" % [reached_low, reached_high]
	)


func _verify_sand_crest_jitter_allowance_covers_the_renderer() -> void:
	# The crest lookup models the renderer's sampled interpolation but NOT the outward
	# jitter it adds to each vertex. The spray absorbs that with a fixed allowance, so the
	# two numbers have to be kept in step across the two files.
	var renderer_source := FileAccess.get_file_as_string("res://scripts/stages/common/weather_event_renderer.gd")
	var marker := "const SAND_CREST_JITTER_PX := "
	var marker_at := renderer_source.find(marker)
	_expect(marker_at >= 0, "the renderer must still declare SAND_CREST_JITTER_PX for this guard to read")
	if marker_at < 0:
		return
	var tail: String = renderer_source.substr(marker_at + marker.length(), 16)
	var jitter: float = float(tail.split("\n")[0].strip_edges())
	_expect(jitter > 0.0, "failed to parse SAND_CREST_JITTER_PX (%s)" % tail)
	_expect(
		WeatherEventState.SAND_SPRAY_CREST_JITTER_ALLOWANCE >= jitter,
		"the spray's crest-jitter allowance (%.2f) must cover the renderer's jitter (%.2f), otherwise raising the jitter silently seats grains inside the painted crest with no test failing" % [WeatherEventState.SAND_SPRAY_CREST_JITTER_ALLOWANCE, jitter]
	)


func _verify_sand_ball_impact_stays_in_budget() -> void:
	# The ball-impact burst is the OTHER active-weather sand producer. It shares the cap,
	# and nothing else in this file drives it, so without this leg removing its trim goes
	# undetected.
	var weather := _build_sand_weather_fixture(40.0)
	var wall: Array = []
	for _index in range(weather._get_sand_segment_count("left")):
		wall.append(40.0)
	weather.sand_wall_depths["left"] = wall
	weather.weather_particles.clear()
	var impacts := 0
	for frame_index in range(60):
		# Refill so every strike erodes and therefore spawns.
		var refill: Array = []
		for _index in range(weather._get_sand_segment_count("left")):
			refill.append(40.0)
		weather.sand_wall_depths["left"] = refill
		var result: Dictionary = weather.resolve_sand_ball_collision(
			Vector2(18.0, 120.0 + float(frame_index % 40) * 12.0),
			Vector2(-9.0, 0.0),
			28.6,
			{}
		)
		if not result.is_empty():
			impacts += 1
		_expect(
			weather.weather_particles.size() <= WeatherEventState.SAND_VISUAL_PARTICLE_CAP,
			"repeated ball impacts on the sand wall must respect the shared sand cap (%d live vs cap %d): the ball burst is unbounded on its own" % [weather.weather_particles.size(), WeatherEventState.SAND_VISUAL_PARTICLE_CAP]
		)
	_expect(impacts > 3, "the ball-impact budget leg must actually land impacts, or the cap assertion is vacuous")


func _verify_sand_particles_survive_weather_end() -> void:
	# Sand grains deliberately outlive the weather event through the dissolve phase, but
	# force_end_weather_event clears the context type. If the stride exemption is keyed on
	# the context instead of the particle, those surviving grains get handed back to the
	# severe stride and strobe exactly while the wall is crumbling.
	_expect(
		WeatherEventRenderBudget.is_stride_exempt_particle("", "sand"),
		"a sand grain must stay stride-exempt after the weather type is cleared, or the dissolve phase re-introduces the 1-in-3 strobe"
	)
	_expect(
		not WeatherEventRenderBudget.should_skip_windowed_particle("", "sand", 1, 0, 3),
		"a surviving sand grain must still draw under a stride-3 budget once weather has ended"
	)
	# Control: the per-particle exemption must not blanket-exempt everything.
	_expect(
		WeatherEventRenderBudget.should_skip_windowed_particle("", "rain", 1, 0, 3),
		"the per-particle stride exemption must stay scoped to sparse kinds"
	)


func _verify_draw_context_route() -> void:
	var scene_drawer_source := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_scene_drawer.gd")
	var driver_source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_weather_update_driver.gd")
	var prewarm_controller_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	var renderer_source := FileAccess.get_file_as_string("res://scripts/stages/common/weather_event_renderer.gd")
	var state_source := FileAccess.get_file_as_string("res://scripts/stages/common/weather_event_state.gd")
	_expect(
		scene_drawer_source.find("_draw_weather_effects(canvas, registry, shake_offset, draw_context)") >= 0,
		"playfield scene drawer should pass draw_context into the weather draw path"
	)
	_expect(
		scene_drawer_source.find("_should_draw_weather_effects(registry, draw_context)") >= 0,
		"playfield scene drawer should skip the weather perf sample when no weather draw is visible"
	)
	_expect(
		driver_source.find("BattleRenderQuality.effect_scale(draw_context)") >= 0,
		"weather update driver should derive effect LOD from the shared render-quality helper"
	)
	_expect(
		driver_source.find("func should_draw_weather") >= 0,
		"weather update driver should expose a cheap visibility guard for the playfield draw fanout"
	)
	_expect(
		driver_source.find("not _has_visible_weather_effects(weather)") >= 0,
		"inactive weather should skip the draw path before renderer lookup"
	)
	_expect(
		driver_source.find("_should_skip_blank_context_weather(weather, draw_context)") >= 0,
		"blank owner weather context should skip residual weather renderer work"
	)
	_expect(
		driver_source.find("_method_accepts_argument_count_cache") >= 0
		and driver_source.find("_get_method_acceptance_cache_key") >= 0,
		"weather update driver should cache renderer method signature checks during active weather draw"
	)
	_expect(
		prewarm_controller_source.find("weather_renderer.has_method(\"prewarm_assets_step\")") >= 0,
		"stage-transition runtime prewarm should spread generated weather textures across loading ticks"
	)
	_expect(
		renderer_source.find("effect_lod_scale: float = 1.0") >= 0,
		"texture weather renderer should accept an effect LOD scale"
	)
	_expect(
		_function_body(renderer_source, "func _draw_sand_wall_polygon").find("if not _is_severe_lod_active(effect_lod_scale):") >= 0
		and _function_body(renderer_source, "func _draw_sand_wall_polygon").find("_build_sand_shadow_polygon") >= 0
		and _function_body(renderer_source, "func _draw_sand_wall_polygon").find("_build_sand_highlight_polyline") >= 0,
		"texture weather renderer should skip decorative sand shadow/highlight work under severe LOD"
	)
	_expect(
		state_source.find("effect_lod_scale: float = 1.0") >= 0,
		"weather state fallback draw should accept an effect LOD scale"
	)
	_expect(
		state_source.find("func has_visible_effects()") >= 0,
		"weather state should expose a fast visible-effect guard for inactive draw skips"
	)
	_expect(
		_function_body(renderer_source, "func _draw_particles").find("WeatherEventRenderBudget.should_skip_windowed_particle(") >= 0,
		"texture weather renderer particle loop must defer the window/stride cutoff to the shared helper so core hail is never evicted by a debris burst"
	)
	_expect(
		_function_body(state_source, "func draw(").find("WeatherEventRenderBudget.should_skip_windowed_particle(") >= 0,
		"weather state fallback draw loop must defer the window/stride cutoff to the shared helper so core hail is never evicted by a debris burst"
	)


func _function_body(source: String, signature: String) -> String:
	var start := source.find(signature)
	if start < 0:
		return ""
	var next_func := source.find("\nfunc ", start + signature.length())
	if next_func < 0:
		return source.substr(start)
	return source.substr(start, next_func - start)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
