extends SceneTree

const MainMenuAmbientMaskData := preload("res://scripts/ui/main_menu_ambient_mask_data.gd")
const MainMenuAmbientProjection := preload("res://scripts/ui/main_menu_ambient_projection.gd")
const SourceContractFunctionBody := preload("res://tests/source_contract_function_body.gd")
const BakedMaskData: MainMenuAmbientMaskData = preload("res://assets/ui/main_menu/main_menu_ambient_masks.res")

var _failures: Array[String] = []


func _init() -> void:
	_verify_baked_resource()
	_verify_runtime_has_no_image_scan()
	if _failures.is_empty():
		print("main_menu_ambient_mask_data_smoke: ok letter_on=%d orb_on=%d" % [BakedMaskData.letter_mask.count(1), BakedMaskData.orb_mask.count(1)])
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_baked_resource() -> void:
	_expect(FileAccess.file_exists("res://assets/ui/main_menu/main_menu_ambient_masks.res"), "baked ambient mask resource should ship")
	_expect(BakedMaskData != null, "baked ambient mask resource should load")
	if BakedMaskData == null:
		return
	print("main_menu_ambient_mask_data_smoke: actual letter_size=%d letter_on=%d orb_size=%d orb_on=%d" % [BakedMaskData.letter_mask.size(), BakedMaskData.letter_mask.count(1), BakedMaskData.orb_mask.size(), BakedMaskData.orb_mask.count(1)])
	_expect(BakedMaskData.is_valid_for(MainMenuAmbientProjection.LOGO_LETTER_MASK_RECT, MainMenuAmbientProjection.LOGO_ORB_MASK_RECT), "baked ambient mask resource should match current schema and geometry")
	_expect(BakedMaskData.letter_mask.size() == 153700, "R7.1 title mask should retain its measured 580x265 pixels")
	_expect(BakedMaskData.orb_mask.size() == 171600, "gate-seam mask should retain 220x780 pixels")
	_expect(BakedMaskData.letter_mask.count(1) == 49623, "R7.1 title mask should preserve the accepted hybrid brush-gold alpha-pixel set")
	_verify_no_orb_column()
	_expect(not BakedMaskData.gate_light_enabled, "hanji mask must record the retired gate as disabled")
	_expect(BakedMaskData.orb_mask.count(1) == 0, "hanji has no emissive seam: the baked orb mask must be entirely off")


func _verify_no_orb_column() -> void:
	# Measure vertical shape, not population. A bright paper regression can
	# increase the pixel count while creating a 36px-wide luminous column.
	var rect := BakedMaskData.orb_mask_rect
	var min_x := rect.size.x
	var max_x := -1
	var min_y := rect.size.y
	var max_y := -1
	var longest_run := 0
	for x in rect.size.x:
		var run := 0
		for y in rect.size.y:
			if BakedMaskData.orb_mask[y * rect.size.x + x] != 0:
				min_x = mini(min_x, x)
				max_x = maxi(max_x, x)
				min_y = mini(min_y, y)
				max_y = maxi(max_y, y)
				run += 1
				longest_run = maxi(longest_run, run)
			else:
				run = 0
	var extent := Vector2i(maxi(0, max_x - min_x + 1), maxi(0, max_y - min_y + 1))
	print("MI-D orb shape: extent=%s longest_vertical_run=%d" % [extent, longest_run])
	var preview_dir := OS.get_environment("MI_CD_MASK_QA_DIR")
	if not preview_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(preview_dir)
		var preview := Image.create(rect.size.x, rect.size.y, false, Image.FORMAT_RGB8)
		for y in rect.size.y:
			for x in rect.size.x:
				preview.set_pixel(x, y, Color.WHITE if BakedMaskData.orb_mask[y * rect.size.x + x] != 0 else Color.BLACK)
		_expect(preview.save_png(preview_dir.path_join("orb_mask.png")) == OK, "actual baked orb mask preview must save")
	_expect(longest_run < 180, "orb shape must not contain a tall connected vertical column")
	_expect(not (extent.y >= 390 and extent.x <= 64 and extent.x > 0), "orb shape must not span the paper as a narrow pillar")


func _verify_runtime_has_no_image_scan() -> void:
	var ambient_source := FileAccess.get_file_as_string("res://scripts/ui/main_menu_ambient.gd")
	var baker_source := FileAccess.get_file_as_string("res://tools/bake_main_menu_ambient_masks.gd")
	var build_body := SourceContractFunctionBody.extract(ambient_source, "func _build_logo_letter_mask(")
	_expect(build_body.find("BAKED_MASK_DATA.is_valid_for") >= 0, "runtime mask setup should validate the baked resource")
	_expect(build_body.find("letter_mask.duplicate()") >= 0 and build_body.find("orb_mask.duplicate()") >= 0, "runtime mask setup should copy baked byte arrays")
	_expect(ambient_source.find("get_image()") < 0 and ambient_source.find("get_pixel(") < 0, "runtime ambient should not copy or scan source images")
	_expect(ambient_source.find("ProjectResourceLoader") < 0, "runtime ambient should not retain the old source-texture mask loader")
	_expect(baker_source.find("get_image()") >= 0 and baker_source.find("get_pixel(") >= 0, "offline baker should retain source-image classification")
	_expect(baker_source.find("ResourceSaver.save") >= 0, "offline baker should save the export-safe resource")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
