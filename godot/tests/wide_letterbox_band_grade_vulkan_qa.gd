extends "res://tests/stage1_hud_obstacle_vulkan_qa.gd"

# PW-10 E(실플레이 10차, 2026-09-16) 픽셀 판정. 실창 Vulkan 프레임버퍼에서 세로 레터박스 띠 rows 와 필드 가장자리 rows 의
# 평균 밝기를 잰다. 계약: |띠 − 필드 마지막 rows| ≤ 4/255 이고 띠는 필드보다 밝지 않다(≤ +1/255 허용).
# 실행: tools/stage1_full_bleed_vulkan_qa.ps1 -QaScript res://tests/wide_letterbox_band_grade_vulkan_qa.gd
#       -Resolutions 1594x996,2400x1500 -Stages 1,2
const BAND_GRADE_TOLERANCE := 4.0 / 255.0
const BAND_NOT_BRIGHTER_TOLERANCE := 1.0 / 255.0
const FIELD_ROWS_FROM_EDGE := 16 # 필드 마지막 16 rows(화면 px 가 아니라 전장 rows → render_scale 로 환산)
const BAND_INSET_PX := 2 # 띠 양 끝 2px 는 제외(창 테두리·필드 경계 보간)

func _capture(label: String) -> Image:
	var image := await super._capture(label)
	if label != "serve" or image == null or not _full_bleed:
		return image
	var width := Policy.get_width(_main)
	var layout: Dictionary = Layout.new().build_game_layout(Vector2(_view), width, 750.0)
	var offset: Vector2 = layout.game_offset
	var scale := float(layout.render_scale)
	var field_bottom := int(round(offset.y + 750.0 * scale))
	var band_below := _view.y - field_bottom
	var band_above := int(round(offset.y))
	_expect(band_below > 8 and band_above > 8, "vertical letterbox present at %s (above=%d below=%d)" % [_view, band_above, band_below])
	if band_below <= 8:
		return image
	var field_rows := int(ceil(FIELD_ROWS_FROM_EDGE * scale))
	# 컬럼: 하단 HUD(좌 게이지·우 구슬, x < 0.23w / x > 0.86w)와 중앙의 패들·서브 문구(0.40~0.60w)를 피한 두 구간.
	var columns: Array = []
	for x in range(int(_view.x * 0.24), int(_view.x * 0.40)):
		columns.append(x)
	for x in range(int(_view.x * 0.60), int(_view.x * 0.76)):
		columns.append(x)
	var field_mean := _mean_luminance(image, columns, field_bottom - field_rows, field_bottom)
	var band_mean := _mean_luminance(image, columns, field_bottom + BAND_INSET_PX, _view.y - BAND_INSET_PX)
	var top_field_mean := _mean_luminance(image, columns, band_above, band_above + field_rows)
	var top_band_mean := _mean_luminance(image, columns, BAND_INSET_PX, band_above - BAND_INSET_PX)
	# 픽셀 rows 프로파일(경계 근처): 필드 마지막 4 rows 와 띠 첫 4 rows 를 개별로 찍어 경계선 유무를 남긴다.
	var profile: Array = []
	for y in range(field_bottom - 4, field_bottom + 4):
		profile.append("%d:%.4f" % [y, _mean_luminance(image, columns, y, y + 1)])
	var diff := band_mean - field_mean
	var pass_grade := absf(diff) <= BAND_GRADE_TOLERANCE
	var pass_not_brighter := diff <= BAND_NOT_BRIGHTER_TOLERANCE
	print("PW10E_BAND stage=%d view=%s field_bottom=%d band_below=%d field_rows=%d field_mean=%.4f band_mean=%.4f diff_255=%.2f top_field=%.4f top_band=%.4f top_diff_255=%.2f profile=%s pass=%s" % [
		_stage, _view, field_bottom, band_below, field_rows, field_mean, band_mean, diff * 255.0,
		top_field_mean, top_band_mean, (top_band_mean - top_field_mean) * 255.0, ",".join(profile), pass_grade and pass_not_brighter])
	_expect(pass_grade, "bottom band luminance within 4/255 of the field's last rows (stage %d %s diff=%.2f/255)" % [_stage, _view, diff * 255.0])
	_expect(pass_not_brighter, "bottom band not brighter than the field (stage %d %s diff=%.2f/255)" % [_stage, _view, diff * 255.0])
	return image

func _mean_luminance(image: Image, columns: Array, y_from: int, y_to: int) -> float:
	var total := 0.0
	var count := 0
	for y in range(maxi(0, y_from), mini(image.get_height(), y_to)):
		for x in columns:
			total += image.get_pixel(x, y).get_luminance()
			count += 1
	return total / float(maxi(1, count))
