class_name TowerRewardCardSpec
extends RefCounted

const CANONICAL_BASE_SIZE := Vector2(268.0, 316.0)
const CANONICAL_ASPECT := CANONICAL_BASE_SIZE.x / CANONICAL_BASE_SIZE.y
const NODE_BASE_VIEW_SIZE := Vector2(760.0, 750.0)
const NODE_CARD_SIZE := CANONICAL_BASE_SIZE
const NODE_CARD_GAP := 52.0
const NODE_CARD_TOP := 192.0
const MAX_GRID_COLUMNS := 3


static func build_grid_rects(
	band_rect: Rect2,
	card_count: int,
	columns: int,
	rows: int,
	gap: float
) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var safe_columns := maxi(1, columns)
	var safe_rows := maxi(1, rows)
	var width_budget := (
		band_rect.size.x - gap * float(maxi(0, safe_columns - 1))
	) / float(safe_columns)
	var height_budget := (
		band_rect.size.y - gap * float(maxi(0, safe_rows - 1))
	) / float(safe_rows)
	var card_width := minf(width_budget, height_budget * CANONICAL_ASPECT)
	var card_height := card_width / CANONICAL_ASPECT
	var grid_height := card_height * float(safe_rows) + gap * float(maxi(0, safe_rows - 1))
	var top := band_rect.get_center().y - grid_height * 0.5
	for index in range(card_count):
		var row: int = index / safe_columns
		var column: int = index % safe_columns
		var remaining := card_count - row * safe_columns
		var row_columns := mini(safe_columns, remaining)
		var row_width := card_width * float(row_columns) + gap * float(maxi(0, row_columns - 1))
		var left := band_rect.get_center().x - row_width * 0.5
		result.append(Rect2(
			Vector2(
				left + float(column) * (card_width + gap),
				top + float(row) * (card_height + gap)
			),
			Vector2(card_width, card_height)
		))
	return result


static func build_centered_rect(band_rect: Rect2, preferred_width: float) -> Rect2:
	var card_width := minf(
		minf(preferred_width, band_rect.size.x),
		band_rect.size.y * CANONICAL_ASPECT
	)
	var card_size := Vector2(card_width, card_width / CANONICAL_ASPECT)
	return Rect2(band_rect.get_center() - card_size * 0.5, card_size)


static func build_node_row_rects(
	view_size: Vector2,
	card_count: int
) -> Array[Rect2]:
	var result: Array[Rect2] = []
	var safe_count := clampi(card_count, 0, 2)
	if safe_count <= 0:
		return result
	var safe_view_size := Vector2(maxf(1.0, view_size.x), maxf(1.0, view_size.y))
	var content_scale := minf(
		safe_view_size.x / NODE_BASE_VIEW_SIZE.x,
		safe_view_size.y / NODE_BASE_VIEW_SIZE.y
	)
	var content_offset := (
		safe_view_size - NODE_BASE_VIEW_SIZE * content_scale
	) * 0.5
	var row_width := (
		NODE_CARD_SIZE.x * float(safe_count)
		+ NODE_CARD_GAP * float(maxi(0, safe_count - 1))
	)
	var row_start_x := (NODE_BASE_VIEW_SIZE.x - row_width) * 0.5
	for card_index in range(safe_count):
		var base_rect := Rect2(
			Vector2(
				row_start_x + float(card_index) * (
					NODE_CARD_SIZE.x + NODE_CARD_GAP
				),
				NODE_CARD_TOP
			),
			NODE_CARD_SIZE
		)
		result.append(Rect2(
			content_offset + base_rect.position * content_scale,
			base_rect.size * content_scale
		))
	return result
