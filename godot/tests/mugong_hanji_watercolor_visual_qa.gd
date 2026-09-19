extends SceneTree

const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const Cards := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Info := preload("res://scripts/hud/character_info_overlay.gd")
const State := preload("res://scripts/characters/runtime_perk_state.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Flags := preload("res://scripts/characters/perk_conversion_flags.gd")
const FusionText := preload("res://scripts/characters/perk_fusion_localization.gd")
const PerkPresenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")
const Tooltip := preload("res://scripts/hud/character_info_overlay_support.gd")
const FontAsset: Font = preload("res://assets/fonts/NanumSquareB.ttf")
const Specs := preload("res://tests/mugong_hanji_watercolor_icon_smoke.gd")
const OUT := "res://../docs/art_candidates/mugong_hanji_20260919/runtime_qa"

class Registry:
	extends RefCounted
	var state: Object
	func get_instance(key: String) -> Object:
		return state if key == "runtime_perk_state" else null

class Probe:
	extends Control
	var icons: Object
	var cards: Object
	var info: Object
	var state: Object
	var registry: Object
	var catalog: Object
	var tooltip := Tooltip.new()
	var entries: Array
	var page := 0
	var calls := 0
	var failed := false
	func _draw() -> void:
		calls += 1
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.075, 0.095, 0.10))
		draw_string(FontAsset, Vector2(28, 38), "무공 한지 수채화 · 실제 런타임 렌더러 검증", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.90,0.82,0.67))
		if page == 0:
			for i in range(entries.size()):
				var e: Dictionary = entries[i]
				var pos := Vector2(28 + (i % 5) * (size.x - 56) / 5.0, 82 + floorf(i / 5.0) * (size.y - 100) / 4.0)
				draw_string(FontAsset,pos,str(e.name),HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color(0.90,0.85,0.74))
				for s in [96,48,32]:
					var x := 0 if s == 96 else (110 if s == 48 else 174)
					if not icons.draw_icon(self,str(e.id),Rect2(pos+Vector2(x,22),Vector2(s,s)),1.0,true): failed=true
					draw_string(FontAsset,pos+Vector2(x,137),str(s)+"px",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color(0.61,0.69,0.68))
		elif page < 6:
			info._draw_perk_grid(self,null,registry,Rect2(28,75,size.x-56,320),FontAsset,Vector2(-100,-100),{},state,icons,state.get_snapshot(),catalog,[])
			draw_string(FontAsset,Vector2(28,425),"TAB 보유 무공 / 선택 카드",HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color(0.90,0.82,0.67))
			for column in range(4):
				var index := (page-1)*4+column
				if index>=entries.size(): break
				var e: Dictionary = entries[index]
				var w := minf(350,(size.x-100)/4.0)
				var choice := {"id":str(e.id),"name":str(e.name),"rarity":"rare" if str(e.id) in Specs.RARE else "common","description":"","level":1}
				cards._draw_card(self,choice,Rect2(40+column*(size.x-80)/4.0,470,w,minf(510,size.y-500)),column==0,1.0,icons,1.0 if column==0 else 0.0,column)
		else:
			var ids: Array = (Specs.GENERAL+Specs.RARE).slice((page-6)*4,mini(14,(page-5)*4))
			var record := {"sources":["common_bulk_up","common_swiftness"],"byproducts":ids}
			var text := "\n".join(FusionText.tooltip_stat_lines(record,{"common_bulk_up":"철산공","common_swiftness":"유운보"},{"common_bulk_up":5,"common_swiftness":5},{"common_bulk_up":5,"common_swiftness":5}))
			var rows := PerkPresenter.build_perk_stat_entries(text,"")
			tooltip._draw_tooltip(self,{"title":"철산공 + 유운보 · 무공 합일","subtitle":"합일","body":"보유 합일의 상승무공 표시 경로","roll_options":rows,"tooltip_kind":"fusion","right_header":"무공 옵션","color":Color(0.72,0.46,0.98),"anchor_rect":Rect2(70,740,42,42)},Vector2(74,740),size,FontAsset,icons)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("Vulkan window required"); quit(1); return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://../docs/art_candidates/mugong_hanji_20260919/final_manifest.json"))
	var entries: Array = raw["entries"]
	for entry: Dictionary in entries: entry["id"]=str(entry["id"])
	var icons := Icons.new()
	for e: Dictionary in entries:
		icons._get_texture(str(e.runtime_static_path))
		if not str(e.runtime_sheet_path).is_empty(): icons._get_sheet_texture(str(e.runtime_sheet_path))
	var state := State.new()
	state.runtime_skill_levels={"common_bulk_up":5,"common_swiftness":5,"dash_amplification":1,"banana_master":1,"kick_enhance":1}
	var catalog := Catalog.new()
	Flags.debug_set_enabled(true)
	state.commit_perk_fusion(["common_bulk_up","common_swiftness"],{"outcome":"byproduct","byproducts":Specs.GENERAL+Specs.RARE},catalog)
	icons.prewarm_fusion_pair_icons_for_state(state)
	var registry := Registry.new(); registry.state=state
	var cards := Cards.new(); cards._fallback_font=FontAsset; cards.prewarm_traditional_choice_assets()
	var probe := Probe.new()
	probe.entries=entries; probe.icons=icons; probe.cards=cards; probe.info=Info.new()
	probe.state=state; probe.catalog=catalog; probe.registry=registry
	get_root().content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	probe.size=Vector2(get_root().size)
	get_root().add_child(probe)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for page in range(10):
		probe.page=page; probe.queue_redraw()
		for _i in range(4): await process_frame
		await RenderingServer.frame_post_draw
		var image := get_root().get_texture().get_image()
		var target := "%s/%dx%d_page_%d.png" % [OUT,get_root().size.x,get_root().size.y,page]
		if image==null or image.is_empty() or image.save_png(target)!=OK or probe.failed:
			push_error("Runtime capture failed "+target); quit(1); return
		print("HANJI_RUNTIME_CAPTURE "+ProjectSettings.globalize_path(target))
	Flags.debug_set_enabled(false)
	probe.queue_free()
	await process_frame
	print("mugong_hanji_watercolor_visual_qa: ok production_icon_renderer=19 tab_grid=live choice_cards=19 fusion_tooltip=14 pages=10 vulkan=required")
	quit(0)
