extends SceneTree

const GuardianEnhanceHost := preload(
	"res://scripts/hud/lingpet_guardian_enhance_cutin_overlay_host.gd"
)

const PANEL_SOURCE_SIZE := Vector2(1485.0, 1059.0)
const MEASURED_ENSO_CENTER_PX := Vector2(743.0, 499.0)
const MEASURED_ENSO_RADIUS_PX := 254.0
const FULL_PANEL_HEIGHT := 442.0
# Retired contract kept only as the reverse leg: each guardian at its field click
# size x1.18, capped at 0.30 of the panel height (rabi/red_dragon 75.5 px cell).
const RETIRED_PANEL_CAP_RATIO := 0.30
const RETIRED_SMALLEST_FIELD_CELL := 64.0 * 1.18

var _failures: Array[String] = []


func _init() -> void:
	_verify_measured_enso_anchor()
	_verify_enso_framed_cell_height()
	_verify_contract_carries_no_field_size()

	if _failures.is_empty():
		print("guardian_enhance_cutin_layout_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_measured_enso_anchor() -> void:
	_expect_vector2(
		GuardianEnhanceHost.ENSO_CENTER_NORMALIZED,
		MEASURED_ENSO_CENTER_PX / PANEL_SOURCE_SIZE,
		"Enso center must stay on the independently measured PNG anchor"
	)
	_expect_close(
		GuardianEnhanceHost.ENSO_STROKE_RADIUS_HEIGHT_RATIO,
		MEASURED_ENSO_RADIUS_PX / PANEL_SOURCE_SIZE.y,
		"Enso stroke radius must stay on the independently measured PNG radius"
	)


# User 2026-10-04: the guardian art read too small inside the result panel
# (body 0.24~0.39 of the enso). The reaction cell now spans the measured enso, so
# every guardian is framed as the subject of the ring at the same cell height.
func _verify_enso_framed_cell_height() -> void:
	var enso_diameter := FULL_PANEL_HEIGHT * MEASURED_ENSO_RADIUS_PX / PANEL_SOURCE_SIZE.y * 2.0
	var cell_height := GuardianEnhanceHost.resolve_panel_companion_cell_height(FULL_PANEL_HEIGHT)
	_expect_close(
		cell_height,
		enso_diameter * GuardianEnhanceHost.COMPANION_CELL_ENSO_DIAMETER_RATIO,
		"the reaction cell must span the measured enso diameter"
	)
	_expect(
		cell_height >= enso_diameter * 0.90 and cell_height <= enso_diameter,
		"the reaction cell must fill the enso without outgrowing it (cell %.1f, enso %.1f)" % [cell_height, enso_diameter]
	)
	# Reverse leg: the retired field-scale contract stopped at 0.30 of the panel
	# and drew rabi/red_dragon at a 75.5 px cell. Either one passing here means the
	# panel regressed to the small framing.
	_expect(
		cell_height >= FULL_PANEL_HEIGHT * RETIRED_PANEL_CAP_RATIO * 1.5,
		"the enso-framed cell must be at least 1.5x the retired 0.30 panel cap"
	)
	_expect(
		cell_height >= RETIRED_SMALLEST_FIELD_CELL * 2.5,
		"the smallest field-scale guardian must grow at least 2.5x"
	)
	_expect_close(
		GuardianEnhanceHost.resolve_panel_companion_cell_height(FULL_PANEL_HEIGHT * 0.5),
		cell_height * 0.5,
		"the cell must scale with a compact panel instead of a fixed pixel size"
	)
	_expect_close(
		GuardianEnhanceHost.resolve_panel_companion_cell_height(-10.0),
		0.0,
		"a degenerate panel must not produce a negative cell"
	)


func _verify_contract_carries_no_field_size() -> void:
	var host := GuardianEnhanceHost.new()
	for pet_id in ["rabi", "red_dragon", "nekuring", "maribo"]:
		var contract: Dictionary = host.get_animation_contract(pet_id)
		_expect(
			not contract.has("draw_size"),
			"%s panel contract must not carry the retired field draw size" % pet_id
		)
		_expect(
			int(contract.get("frame_count", 0)) >= 1 and str(contract.get("visual_key", "")) != "",
			"%s panel contract must still resolve its reaction sheet" % pet_id
		)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _expect_close(actual: float, expected: float, message: String, tolerance: float = 0.01) -> void:
	if not is_equal_approx(actual, expected) and absf(actual - expected) > tolerance:
		_failures.append("%s (expected %.4f, got %.4f)" % [message, expected, actual])


func _expect_vector2(
	actual: Vector2,
	expected: Vector2,
	message: String,
	tolerance: float = 0.0001
) -> void:
	if actual.distance_to(expected) > tolerance:
		_failures.append("%s (expected %s, got %s)" % [message, str(expected), str(actual)])
