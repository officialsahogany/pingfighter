extends RefCounted

# Seconds are presentation-only; selection_state.timer_frames remains 60 Hz units.
# E2 consumes phase() and LID_OPEN_START without introducing another clock.
enum Phase { INTRO, CLOSED, RATTLE, OPENING, LAUNCH, SELECTABLE }
const INTRO_END := 0.25
const SKIP_START := 0.35
const LID_OPEN_START := 0.75
const LID_OPEN_END := 1.10
const LAUNCH_START := 0.95
const LAUNCH_STAGGER := 0.12
const FLIGHT_DURATION := 0.45
const SELECTABLE_START := 1.55
const CONFIRM_DURATION := 0.18
# C1 alpha spans x=24..744 (720/768). A 118px quad paints 110.625px.
const MIN_CARD_WIDTH := 118.0
const BOX_PAINTED_WIDTH_RATIO := 720.0 / 768.0
const BODY_SOURCE := Vector2(1024, 768)
const BOX_SOURCE := Vector2(768, 1024)
const ICON_WINDOW := Rect2(190, 197, 388, 364)
const BADGE_WINDOW := Rect2(220, 146, 330, 41)
const NAME_WINDOW := Rect2(150, 620, 470, 215)
const GLOW_WINDOW := Rect2(137, 126, 496, 451)
const HINGE := Vector2(513, 144)
const LID_CORNERS := [Vector2(0, 0), Vector2(1024, 0), Vector2(1024, 384), Vector2(0, 384)]


static func phase(t: float) -> Phase:
	if t < INTRO_END:
		return Phase.INTRO
	if t < SKIP_START:
		return Phase.CLOSED
	if t < LID_OPEN_START:
		return Phase.RATTLE
	if t < LAUNCH_START:
		return Phase.OPENING
	if t < SELECTABLE_START:
		return Phase.LAUNCH
	return Phase.SELECTABLE


static func body_rect(view: Vector2) -> Rect2:
	var width := minf(view.x * 0.46, 930.0)
	var size := Vector2(width, width * 0.75)
	return Rect2(view * Vector2(0.5, 0.58) - size * 0.5, size)


static func body_scale(t: float) -> float:
	var p := clampf(t / INTRO_END, 0.0, 1.0)
	return lerpf(0.85, 1.0, 1.0 - pow(1.0 - p, 3.0))


static func animated_body_rect(view: Vector2, t: float) -> Rect2:
	var rect := body_rect(view)
	var size := rect.size * body_scale(t)
	return Rect2(rect.get_center() - size * 0.5, size)


static func card_rect(index: int, view: Vector2, count: int = 3) -> Rect2:
	var body := body_rect(view)
	var width := maxf(MIN_CARD_WIDTH, body.size.x * 0.26)
	var size := Vector2(width, width * BOX_SOURCE.y / BOX_SOURCE.x)
	var step := width + body.size.x * 0.06
	var middle := float(count - 1) * 0.5
	var center := Vector2(view.x * 0.5 + (index - middle) * step, view.y * 0.35)
	center.y -= body.size.x * 0.025 * (1.0 - minf(1.0, absf(index - middle)))
	return Rect2(center - size * 0.5, size)


static func animated_card_rect(index: int, view: Vector2, t: float, count: int = 3) -> Rect2:
	var final := card_rect(index, view, count)
	if phase(t) == Phase.SELECTABLE:
		return final
	var start := LAUNCH_START + index * LAUNCH_STAGGER
	# The last flight is 0.36 s so all hit/draw rectangles settle at 1.55 s.
	var duration := minf(FLIGHT_DURATION, SELECTABLE_START - start)
	var p := clampf((t - start) / duration, 0.0, 1.0)
	var body := body_rect(view)
	var origin := body.position + Vector2(body.size.x * 0.5, body.size.y * 0.29)
	var center := origin.lerp(final.get_center(), p)
	center.y -= 4.0 * p * (1.0 - p) * body.size.y * 0.38
	if p > 0.85:
		center.y += sin((p - 0.85) / 0.15 * PI) * 2.0
	var scale := lerpf(0.6, 1.06, p * 2.0) if p < 0.5 else lerpf(1.06, 1.0, (p - 0.5) * 2.0)
	var size := final.size * scale
	return Rect2(center - size * 0.5, size)


static func window_rect(box: Rect2, source: Rect2) -> Rect2:
	var scale := box.size / BOX_SOURCE
	return Rect2(box.position + source.position * scale, source.size * scale)


static func title_y(view: Vector2, board_bottom: float = 0.0) -> float:
	return maxf(view.y * 0.14, board_bottom + 12.0)


static func lid_point(source: Vector2, body: Rect2, t: float) -> Vector2:
	# Measured C1 closed homography, including the transparent canvas margins.
	var divisor := 0.0010478893505246152 * source.y + 1.0
	var closed := Vector2(
		(1.0690545098010686 * source.x + 0.5418138856001529 * source.y - 34.645782118273914) / divisor,
		(-0.6227891660724421 * source.y + 391.5792744153557) / divisor)
	var open_p := smoothstep(LID_OPEN_START, LID_OPEN_END, t)
	var local := closed - HINGE
	local.y *= lerpf(1.0, 0.18, open_p)
	local.y -= open_p * 210.0 * maxf(0.0, (320.0 - source.y) / 320.0)
	if phase(t) == Phase.RATTLE:
		var wave := sin((t - SKIP_START) / (LID_OPEN_START - SKIP_START) * TAU * 3.0)
		local = local.rotated(deg_to_rad(1.5) * wave)
		local.y += 2.0 * wave
	return body.position + (HINGE + local) * body.size.x / BODY_SOURCE.x
