extends SceneTree

const Fixture := preload("res://tests/support/wide_player_movement_fixture.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const DashController := preload("res://scripts/characters/smasher_player_dash_controller.gd")
const Distance := preload("res://scripts/characters/smasher_dash_active_motion_resolver.gd")
const ViperRuntime := preload("res://scripts/characters/viper_skill_runtime.gd")
const ViperController := preload("res://scripts/characters/viper_player_controller.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const RopeFixture := preload("res://tests/support/hud_rope_player_fixture.gd")
const Stats := preload("res://scripts/hud/character_info_overlay_stats_presenter.gd")
var failures: Array[String] = []

class Bonus extends RefCounted:
	func get_dash_distance_multiplier() -> float:
		return 1.03

class DiceFallback extends RefCounted:
	func get_mystic_dice_multiplier(_key: String) -> float:
		return 1.03

class Jetpack extends RefCounted:
	func get_movement_bonus_multiplier() -> float:
		return 1.4

# The baseline exposes this optional mount hook but its Lingpet implementation
# is absent. Seal the promised final replacement order without inventing a mount.
class MountOverride extends RefCounted:
	var incoming_scale := 0.0
	func apply_player_movement_config(config: Dictionary) -> void:
		incoming_scale = float(config.get("paddle_max_speed_multiplier", 1.0))
		config.paddle_speed = 8.0
		config.paddle_max_speed = 8.0
		config.paddle_max_speed_multiplier = 1.0

func _init() -> void:
	_expect(Policy.get_player_movement_scale(760) == 1.0, "760 movement unchanged")
	_expect(Policy.get_player_dash_distance_scale(760) == 1.0, "760 dash unchanged")
	for character: String in Fixture.Controllers:
		for direction in [-1.0, 1.0]:
			_verify_character(character, direction)
	_verify_special_modes()
	_verify_rope_independence()
	for failure in failures:
		push_error(failure)
	print("wide_player_movement_scale_smoke: %s failures=%d" % ["ok" if failures.is_empty() else "FAILED", failures.size()])
	quit(0 if failures.is_empty() else 1)

func _verify_character(character: String, direction: float) -> void:
	var legacy := Fixture.new(character, 760, direction)
	var wide := Fixture.new(character, 1334, direction)
	_expect(Fixture.Characters.new().get_dash_state_key(character) == "smasher_dash_state", character + " shared dash owner")
	for key in ["paddle_accel", "paddle_turn_decel"]:
		_expect(is_equal_approx(float(wide.config[key]), float(legacy.config[key]) * 1.5), character + " " + key)
	_expect(wide.config.paddle_decel == legacy.config.paddle_decel, "release deceleration unchanged")
	for tick_index in range(24):
		legacy.tick()
		wide.tick()
	var speed_ratio := absf(wide.speed / legacy.speed)
	_expect(is_equal_approx(speed_ratio, 1.5), character + " measured top speed 1.5")
	var base_config: Dictionary = Fixture.Characters.new().get_base_movement_config(character)
	_expect(is_equal_approx(absf(legacy.speed), float(base_config.paddle_max_speed)), character + " legacy top speed")
	for bonus: Object in [null, Bonus.new()]:
		var normal_dash := Fixture.new(character, 760, direction, bonus)
		var wide_dash := Fixture.new(character, 1334, direction, bonus)
		var normal_travel := normal_dash.travel()
		var wide_travel := wide_dash.travel()
		var ratio := wide_travel / normal_travel
		var multiplier := 1.0 if bonus == null else 1.03
		_expect(absf(ratio - 1.3) <= 0.02, character + " actual dash distance 1.3")
		_expect(absf(normal_travel - Distance.compute_total_dash_distance(15.0, multiplier)) < 0.02, character + " 760 travel unchanged")
		_expect(is_equal_approx(float(wide_dash.dash.get_snapshot().dash_distance_multiplier), multiplier * 1.3), character + " launch multiplier composed once")
		print("PW6_B character=%s dir=%s bonus=%.2f speed_ratio=%.4f dash_760=%.4f dash_wide=%.4f ratio=%.4f" % [character, direction, multiplier, speed_ratio, normal_travel, wide_travel, ratio])

func _verify_special_modes() -> void:
	var wide := Fixture.new("smasher", 1334)
	var nimbus := Nimbus.new()
	nimbus.state = Nimbus.Phase.FLY
	_expect(is_equal_approx(float(nimbus.apply_movement_config(wide.config, 0.0, 1.0).paddle_max_speed_multiplier), 2.7), "Nimbus flight composes 1.5 x 1.8")
	var viper := Fixture.new("viper", 1334)
	var jet := ViperController.new()._get_jetpack_movement_config(viper.config, Jetpack.new())
	_expect(is_equal_approx(float(jet.paddle_max_speed) * float(jet.paddle_max_speed_multiplier), 4.0 * 1.4 * 1.5), "jetpack composes width and flight bonus")
	var mount := MountOverride.new()
	wide.registry.modules["lingpet_egg_runtime"] = mount
	var mounted := Fixture.Builder.new().build_config(wide.owner, wide.registry, "smasher", Fixture.Update.new())
	_expect(is_equal_approx(mount.incoming_scale, 1.5) and mounted.paddle_max_speed * mounted.paddle_max_speed_multiplier == 8.0, "mount fixed 8 override runs after wide scale")
	_expect(is_equal_approx(Fixture.Dash.compute_dash_distance_multiplier(DiceFallback.new(), 1334), 1.339), "legacy dice fallback composes width")
	for width in [760.0, 1334.0]:
		var half := Fixture.new("smasher", width)
		_expect(DashController.new()._start_dash(1, true, half.pos, half.config, half.deps, false).started, "half dash starts")
		_expect(is_equal_approx(float(half.dash.get_snapshot().dash_distance_multiplier), 1.0 if width == 760 else 1.3), "half dash width channel")
		var sensor := Fixture.new("smasher", width)
		_expect(DashController.new().try_start_sensor_dash(1, sensor.pos, sensor.config, sensor.deps).started, "sensor dash starts")
		_expect(is_equal_approx(float(sensor.dash.get_snapshot().dash_distance_multiplier), 1.0 if width == 760 else 1.3), "sensor dash width channel")
	var origin := viper.pos
	viper.input.down = true
	viper.tick()
	var runtime := ViperRuntime.new()
	runtime.observe_after_movement(1.0 / 60.0, origin, viper.pos, viper.deps, viper.config)
	_expect(absf(runtime.shadow_lockon_max_distance - Distance.compute_total_dash_distance(15.0, 1.3)) < 0.02, "Serin shadow reach reads actual wide dash snapshot")
	_expect(absf(Stats.effective_dash_distance(null, null, null, 1334) / Stats.effective_dash_distance(null, null) - 1.3) < 0.001, "TAB distance uses the same field channel")
	var numeric := func(_source: Object, _method: String) -> float: return 1.0
	_expect(is_equal_approx(Stats.effective_move_speed("smasher", Fixture.Characters.new(), null, null, null, null, null, numeric, [], 1334), 9.0), "TAB speed reflects wide policy")
	for width in [760.0, 1334.0]:
		var info := Fixture.new("smasher", width)
		var rows := Stats.build_player_stat_rows(info.owner, info.registry, Fixture.Characters.new(), null, null, null, "", [], -1, null, 500.0, 155.0, 3, Color.GREEN, Color.RED)
		_expect(is_equal_approx(float(rows[0].current), 6.0 if width == 760 else 9.0), "actual TAB movement row")
		_expect(is_equal_approx(float(rows[4].current), 210.0 if width == 760 else 273.0), "actual TAB dash row")
		# 피드백29-2: 넓은 전장 배율은 기준선(기본값)이다. 배율만 있는 상태는 흰색(버프 아님)이고 내역에 전장 줄이 없다.
		_expect(is_equal_approx(float(rows[0].base), 6.0 if width == 760 else 9.0), "TAB movement baseline includes the field scale (%s)" % str(rows[0].base))
		_expect(is_equal_approx(float(rows[4].base), 210.0 if width == 760 else 273.0), "TAB dash baseline includes the field scale (%s)" % str(rows[4].base))
		_expect(rows[0].color == Color.WHITE and rows[4].color == Color.WHITE, "field scale alone is not painted as a buff")
		for row in [rows[0], rows[4]]:
			for entry in row.get("breakdown", []):
				_expect(str(entry.get("label", "")).find("전장") < 0 and str(entry.get("label", "")).find("기타") < 0, "no arena multiplier / residual line in the breakdown (%s)" % str(entry))

func _verify_rope_independence() -> void:
	var distances: Array[float] = []
	for bonus: Object in [null, Bonus.new()]:
		var rope := RopeFixture.new()
		rope.deps.runtime_perk_state = bonus
		Fixture.Builder.new()._apply_wide_movement_scale(rope.config)
		rope.input.down = true
		rope.tick()
		rope.input.down = false
		_expect(not rope.dash.is_active() and rope.movement.rope_motion.stagger_frames == 5.0, "scaled dash cancels at rope")
		var origin := rope.pos.x
		# 실플레이 11차(f009e16df): 경직 5f 만 입력을 잠그고 튕김 이동은 입력 위에 겹친다. 순수 튕김 거리는 입력 0 으로 잰다.
		rope.input.direction = 0.0
		for tick_index in range(60):
			if not (rope.movement.is_rope_motion_active() or rope.movement.is_rope_bounce_travelling()):
				break
			rope.tick()
		distances.append(rope.pos.x - origin)
		_expect(absf(distances.back() - 199.35) <= 1.0 and rope.audio.bounces == 1, "PW7 rebound remains about 200px with one cue")
	_expect(is_equal_approx(distances[0], distances[1]), "dash distance perk cannot scale rope rebound")
	print("PW6_B_ROPE rebound_px=", distances)

func _expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
