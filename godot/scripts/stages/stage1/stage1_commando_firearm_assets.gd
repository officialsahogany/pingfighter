extends RefCounted

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const SLINGSHOT_STONE_SHEET_PATH := "res://assets/sprites/effects/commando_slingshot_stone_projectile_sheet_imagegen_v1.png"
const SLINGSHOT_STONE_SHEET_COLS := 4
const SLINGSHOT_STONE_SHEET_ROWS := 3
const SLINGSHOT_STONE_VARIANTS_PER_LEVEL := 4
const SLINGSHOT_STONE_MIN_DRAW_DIAMETERS := {1: 22.0, 2: 27.0, 3: 32.0}
const BOWLING_TRAP_INSTALLED_TEXTURE_PATH := "res://assets/sprites/effects/commando_bowling_trap_installed_hwangyeok_v1.png"
const BOWLING_TRAP_CAPTURE_SHEET_PATH := "res://assets/sprites/effects/commando_bowling_trap_capture_sheet_hwangyeok_v1.png"
const BOWLING_TRAP_LAUNCH_SHEET_PATH := "res://assets/sprites/effects/commando_bowling_trap_launch_sheet_hwangyeok_v1.png"
const BOWLING_TRAP_SHEET_COLS := 4
const BOWLING_TRAP_SHEET_ROWS := 4
const BOWLING_TRAP_SHEET_FRAME_COUNT := 16
const SUPPORT_AIRCRAFT_TEXTURE_PATH := "res://assets/sprites/effects/commando_fire_support_bicha_hwangyeok_v1.png"
const BIGYEOK_SHELL_TEXTURE_PATH := "res://assets/sprites/effects/commando_bigyeok_jincheonroe_shell_hwangyeok_v1.png"
# 신기화전 포탄은 벽력완구 탄과 같은 비격진천뢰다(배치 5). 배치 4 발화통은 참조만 끊었다.
const SUPPORT_BOMB_TEXTURE_PATH := BIGYEOK_SHELL_TEXTURE_PATH
const SUICIDE_DRONE_FIELD_SHEET_PATH := "res://assets/sprites/effects/commando_suicide_drone_field_firebird_sheet_hwangyeok_v1.png"
const SUICIDE_DRONE_FIELD_SHEET_COLS := 4
const SUICIDE_DRONE_FIELD_SHEET_ROWS := 4
const SUICIDE_DRONE_FIELD_SHEET_FRAME_COUNT := 16

const REMASTER_TEXTURE_FAMILIES := [
	"muzzle_glow",
	"impact_burst",
	"impact_ring",
	"lingering_field_glow",
	"projectile_silhouette",
	"bowling_trap_claw",
	"suicide_drone_firebird_sheet",
	"support_aircraft",
	"support_bomb_projectile",
	"support_airstrike_explosion",
]

const REQUIRED_VISUAL_FAMILIES := [
	"pistol",
	"commando_pistol",
	"ak47",
	"bazooka",
	"net_gun",
	"fire_support",
	"bowling_trap",
	"suicide_drone",
]


static func load_slingshot_stone_texture() -> Texture2D:
	return ProjectResourceLoader.load_texture(
		SLINGSHOT_STONE_SHEET_PATH,
		"Missing Commando slingshot stone sheet at %s",
		"Failed to load Commando slingshot stone sheet at %s"
	)


static func load_bowling_trap_installed_texture() -> Texture2D:
	return ProjectResourceLoader.load_texture(
		BOWLING_TRAP_INSTALLED_TEXTURE_PATH,
		"Missing Commando bowling trap installed texture at %s",
		"Failed to load Commando bowling trap installed texture at %s"
	)


static func load_bowling_trap_capture_sheet_texture() -> Texture2D:
	return ProjectResourceLoader.load_texture(
		BOWLING_TRAP_CAPTURE_SHEET_PATH,
		"Missing Commando bowling trap capture sheet at %s",
		"Failed to load Commando bowling trap capture sheet at %s"
	)


static func load_bowling_trap_launch_sheet_texture() -> Texture2D:
	return ProjectResourceLoader.load_texture(
		BOWLING_TRAP_LAUNCH_SHEET_PATH,
		"Missing Commando bowling trap launch sheet at %s",
		"Failed to load Commando bowling trap launch sheet at %s"
	)


static func load_support_aircraft_texture() -> Texture2D:
	return ProjectResourceLoader.load_texture(
		SUPPORT_AIRCRAFT_TEXTURE_PATH,
		"Missing Commando fire-support 비차 aircraft texture at %s",
		"Failed to load Commando fire-support 비차 aircraft texture at %s"
	)


static func load_support_bomb_texture() -> Texture2D:
	return ProjectResourceLoader.load_texture(
		SUPPORT_BOMB_TEXTURE_PATH,
		"Missing Commando 비격진천뢰 shell texture at %s",
		"Failed to load Commando 비격진천뢰 shell texture at %s"
	)


static func load_suicide_drone_field_sheet_texture() -> Texture2D:
	return ProjectResourceLoader.load_texture(
		SUICIDE_DRONE_FIELD_SHEET_PATH,
		"Missing Commando 화조뢰 field firebird sheet at %s",
		"Failed to load Commando 화조뢰 field firebird sheet at %s"
	)
