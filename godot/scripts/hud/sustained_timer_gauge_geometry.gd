extends RefCounted

# Accepted source anchors shared by the stack and drawer, without a preload cycle.
const DURATION_GAUGE_FRAME_SOURCE_SIZE := Vector2(2103.0, 748.0)
const DURATION_GAUGE_FRAME_ALPHA_BOUNDS := Rect2(61.0, 23.0, 1978.0, 634.0)
const DURATION_GAUGE_FRAME_CHANNEL_RECT := Rect2(497.0, 275.0, 1449.0, 124.0)
const DURATION_GAUGE_FRAME_ICON_APERTURE_RECT := Rect2(141.0, 209.0, 254.0, 248.0)
const DURATION_GAUGE_FRAME_BAR_SOURCE_RECT := Rect2(459.0, 190.0, 1580.0, 290.0)
const DURATION_GAUGE_FRAME_COLLAR_SOURCE_RECT := Rect2(61.0, 130.0, 430.0, 400.0)

static func get_right_overhang(channel_width: float) -> float:
	var alpha := DURATION_GAUGE_FRAME_ALPHA_BOUNDS.intersection(DURATION_GAUGE_FRAME_BAR_SOURCE_RECT)
	return maxf(0.0, alpha.end.x - DURATION_GAUGE_FRAME_CHANNEL_RECT.end.x) * channel_width / DURATION_GAUGE_FRAME_CHANNEL_RECT.size.x
