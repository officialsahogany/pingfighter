extends SceneTree
const Socket := preload("res://tab_socket_snapshot.gd")
const ROOT := "D:/codex_tmp/bosspong_mugong_hanji_20260919/docs/art_candidates/mugong_hanji_20260919/"

class Board:
	extends Node2D
	var entries: Array = []
	var refs: Array = []
	var textures: Dictionary = {}
	var page := 0
	var mode := "gallery"
	var font: Font = ThemeDB.fallback_font
	func label(pos: Vector2, text: String, size: int = 15, color: Color = Color("#e9dfc5")) -> void:
		draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	func icon(path: String, rect: Rect2, sheet: bool = false) -> void:
		var tex: Texture2D = textures[path]
		if sheet:
			draw_texture_rect_region(tex, rect, Rect2(0, 0, tex.get_height(), tex.get_height()))
		else:
			draw_texture_rect(tex, rect, false)
	func tab_icon(path: String, rect: Rect2, sheet: bool, scale_value: float = 1.0) -> void:
		Socket.draw_mugong_seal_cell(self, rect, Color("#182423"), Color("#977142"), 1.2)
		var art := rect.grow(-1.0)
		art = Rect2(art.get_center() - art.size * scale_value * 0.5, art.size * scale_value)
		icon(path, art, sheet)
		Socket.draw_mugong_seal_rim(self, rect, Color("#977142"), 1.2)
	func card_icon(path: String, pos: Vector2, sheet: bool, scale_value: float = 1.0) -> void:
		var bg: Texture2D = textures["card_context"]
		draw_texture_rect_region(bg, Rect2(pos, Vector2(142, 64)), Rect2(828, 280, 362, 163))
		# Cover the historical icon; preserve the sampled production card/medallion surround.
		var center := pos + Vector2(71, 35)
		draw_circle(center, 23.5, Color("#142025"))
		var side := 50.0 * scale_value
		icon(path, Rect2(center-Vector2.ONE*side*.5, Vector2.ONE*side), sheet)
	func _draw() -> void:
		draw_rect(Rect2(0,0,1600,1000),Color("#17262b"))
		if mode == "gallery":
			label(Vector2(22,28),"무공 한지 수채화 / 최종 정지 19종",23)
			label(Vector2(22,52),"96 / 48 / 32 px | Final source / sheet frame 0. Runtime proof: runtime_qa/",14,Color("#a5bcb9"))
			for i in entries.size():
				var e: Dictionary = entries[i]
				var x := 22.0 + (i%5)*316.0
				var y := 90.0 + floori(i/5.0)*219.0
				label(Vector2(x,y),str(e.name),18)
				label(Vector2(x,y+21),str(e.id),12,Color("#a5bcb9"))
				var xx := x
				for s in [96.0,48.0,32.0]:
					icon(e.source,Rect2(xx,y+40+96-s,s,s))
					xx += s+18
				label(Vector2(x,y+160),"희귀 · 얇은 금박" if int(e.frame_interval_msec)==250 else "한지 · 붉은 낙관",13)
		elif mode == "compare":
			label(Vector2(22,28),"기존 → 후보 / 확대·축소·기존 소켓 합성 %d" % (page+1),22)
			label(Vector2(265,54),"96 px",14)
			label(Vector2(514,54),"48 px",14)
			label(Vector2(659,54),"32 px",14)
			label(Vector2(797,54),"TAB 소켓: 기존 / 후보",14)
			label(Vector2(1073,54),"선택 카드 합성: 기존 / 후보",14)
			label(Vector2(22,974),"Historical card sample + verbatim TAB socket drawing. Art review composite; not live gameplay proof.",14,Color("#a5bcb9"))
			for i in entries.size():
				var e: Dictionary = entries[i]
				var y := 84.0+i*170.0
				label(Vector2(22,y+21),str(e.name),18)
				label(Vector2(22,y+45),str(e.id),12,Color("#a5bcb9"))
				var old: String = e.old_sheet_source if e.old_sheet_source!="" else e.old_static_source
				var sheet: bool = e.old_sheet_source!=""
				var scale_value := 1.06 if e.id=="kick_enhance" else 1.0
				for pair in [[96.0,258.0,374.0],[48.0,510.0,577.0],[32.0,659.0,709.0]]:
					var s: float = pair[0]
					icon(old,Rect2(pair[1],y+26+96-s,s,s),sheet)
					icon(e.source,Rect2(pair[2],y+26+96-s,s,s))
				tab_icon(old,Rect2(791,y+39,76,76),sheet,scale_value)
				tab_icon(e.source,Rect2(890,y+39,76,76),false,scale_value)
				card_icon(old,Vector2(1054,y+28),sheet,scale_value)
				card_icon(e.source,Vector2(1220,y+28),false,scale_value)
				draw_line(Vector2(22,y+155),Vector2(1540,y+155),Color("#345050"),1)
		else:
			label(Vector2(22,30),"세트 화풍 비교 / 무공 워시 · 초식 통합 · 이번 한지 후보",22)
			label(Vector2(22,56),"All at 160 / 48 px. Different substrates, shared painted silhouettes and controlled secondary detail.",14,Color("#a5bcb9"))
			for i in refs.size():
				var e: Dictionary = refs[i]
				var x := 38.0+(i%4)*390
				var y := 94.0+floori(i/4.0)*293
				label(Vector2(x,y),str(e.id),15)
				icon(e.source,Rect2(x,y+24,160,160))
				icon(e.source,Rect2(x+180,y+136,48,48))

func _init() -> void:
	call_deferred("_run")
func _run() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"manifest.json"))
	var board := Board.new()
	var font_file := FontFile.new()
	if font_file.load_dynamic_font("C:/Windows/Fonts/malgun.ttf")==OK:
		board.font=font_file
	var all_entries: Array = data.entries
	var final_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"final_manifest.json"))
	for e: Dictionary in all_entries:
		for final_entry: Dictionary in final_data.entries:
			if e.id == final_entry.id:
				e.source=ROOT+str(final_entry.static)
	for e: Dictionary in all_entries:
		for p in [e.source,e.old_static_source,e.old_sheet_source]:
			if p!="" and not board.textures.has(p):
				var im := Image.load_from_file(p)
				assert(im!=null and not im.is_empty(),str(p))
				board.textures[p]=ImageTexture.create_from_image(im)
	for e: Dictionary in data.references:
		board.textures[e.source]=ImageTexture.create_from_image(Image.load_from_file(e.source))
	var card_path := "D:/main/bosspong/docs/qa_evidence/mugong_card_hover_swap_20260912/02_reward_cards_rest.png"
	board.textures["card_context"]=ImageTexture.create_from_image(Image.load_from_file(card_path))
	root.add_child(board)
	root.size=Vector2i(1600,1000)
	board.entries=all_entries
	await _capture(board,"final_gallery_all19.png")
	board.mode="compare"
	for page in range(4):
		board.page=page
		board.entries=all_entries.slice(page*5,mini(19,(page+1)*5))
		await _capture(board,"final_comparison_%02d.png"%(page+1))
	board.mode="style"
	board.refs=data.references.duplicate()
	for idx in [0,4,7,10,13,15,17,18]:
		board.refs.append(all_entries[idx])
	await _capture(board,"final_style_comparison.png")
	print("HANJI_STATIC_PREVIEW: ok count=19 comparison_pages=4 Vulkan=",RenderingServer.get_rendering_device()!=null)
	quit(0)
func _capture(board: Node2D, filename: String) -> void:
	board.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var error := root.get_texture().get_image().save_png(ROOT+filename)
	assert(error==OK)
