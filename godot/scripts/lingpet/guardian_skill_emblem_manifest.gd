extends RefCounted

## Generated metadata; no texture preloads or query-time file reads.
## Acceptance provenance is in the adjacent asset JSON manifest.
const PLATE_PATH := "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_plate_navy_gold_v1.png"
const PLATE_INNER_RECT := Rect2(34, 72, 124, 130)
const PLATE_RING_ANCHOR := Vector2(95, 228)
const SYMBOLS := {
	"maribo_hydro_sphere": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_maribo_hydro_sphere_imagegen_v1.png", "rect": Rect2(23, 15, 209, 225), "user_accepted": true},
	"maribo_bubble_trap": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_maribo_bubble_trap_imagegen_v1.png", "rect": Rect2(15, 17, 225, 222), "user_accepted": true},
	"lunabi_headbutt": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_lunabi_headbutt_imagegen_v1.png", "rect": Rect2(15, 36, 225, 184), "user_accepted": true},
	"milkring_milk_production": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_milkring_milk_production_imagegen_v1.png", "rect": Rect2(60, 15, 136, 225), "user_accepted": true},
	"milkring_milk_shot": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_milkring_milk_shot_imagegen_v2.png", "rect": Rect2(15, 32, 225, 192), "user_accepted": true},
	"volty_bomb_surprise": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_volty_bomb_surprise_imagegen_v1.png", "rect": Rect2(37, 15, 182, 225), "user_accepted": true},
	"volty_gatling_burst": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_volty_gatling_burst_imagegen_v1.png", "rect": Rect2(17, 15, 222, 225), "user_accepted": true},
	"lumion_thunder_orb": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_lumion_thunder_orb_imagegen_v1.png", "rect": Rect2(15, 17, 225, 221), "user_accepted": true},
	"lumion_solar_bolt": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_lumion_solar_bolt_imagegen_v1.png", "rect": Rect2(38, 15, 179, 225), "user_accepted": true},
	"orbi_gravity_accel": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_orbi_gravity_accel_imagegen_v1.png", "rect": Rect2(42, 15, 172, 225), "user_accepted": true},
	"orbi_dwarf_magic": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_orbi_dwarf_magic_imagegen_v1.png", "rect": Rect2(15, 17, 225, 222), "user_accepted": true},
	"red_dragon_dragon_breath": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_red_dragon_dragon_breath_imagegen_v1.png", "rect": Rect2(15, 24, 225, 207), "user_accepted": true},
	"red_dragon_dragon_wing": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_red_dragon_dragon_wing_imagegen_v1.png", "rect": Rect2(15, 17, 225, 222), "user_accepted": true},
	"baekrin_mokrin_transform": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_baekrin_mokrin_transform_imagegen_v1.png", "rect": Rect2(15, 17, 225, 221), "user_accepted": true},
	"koyora_puppet_control": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_koyora_puppet_control_imagegen_v2.png", "rect": Rect2(20, 15, 215, 225), "user_accepted": true},
	"koyora_doll_curse": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_koyora_doll_curse_imagegen_v1.png", "rect": Rect2(68, 15, 120, 225), "user_accepted": true},
	"nekuring_skeleton_archer": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_nekuring_skeleton_archer_imagegen_v1.png", "rect": Rect2(32, 15, 192, 225), "user_accepted": true},
	"nekuring_bone_barrier": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_nekuring_bone_barrier_imagegen_v1.png", "rect": Rect2(15, 22, 225, 212), "user_accepted": true},
	"monkeyring_banana_slice": {"path": "res://assets/sprites/hud/boss_skill_emblems/boss_skill_emblem_monkey_banana_slice_imagegen_v1.png", "rect": Rect2(15, 38, 226, 179), "user_accepted": true},
	"monkeyring_wild_roar": {"path": "res://assets/sprites/hud/boss_skill_emblems/boss_skill_emblem_monkey_wild_roar_imagegen_v2.png", "rect": Rect2(15, 24, 225, 208), "user_accepted": true},
	"rabi_soul_clone": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_rabi_soul_clone_imagegen_v1.png", "rect": Rect2(15, 40, 225, 175), "user_accepted": true},
	"rabi_ghost_summon": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_rabi_ghost_summon_imagegen_v1.png", "rect": Rect2(21, 15, 213, 225), "user_accepted": true},
	"onimaru_headbutt": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_onimaru_headbutt_imagegen_v2.png", "rect": Rect2(35, 15, 186, 225), "user_accepted": false},
	"rahoset_sand_prison": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_rahoset_sand_prison_imagegen_v1.png", "rect": Rect2(31, 15, 194, 225), "user_accepted": true},
	"orosha_star_coil": {"path": "res://assets/sprites/hud/guardian_skill_emblems/guardian_skill_emblem_orosha_star_coil_imagegen_v1.png", "rect": Rect2(15, 18, 225, 220), "user_accepted": true},
}
