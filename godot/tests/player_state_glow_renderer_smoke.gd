extends SceneTree

# Verifies the player state-glow plumbing: the match-point danger query, the
# state precedence (danger > chain > transform > none), and that the shared
# soft-glow texture bakes a feathered radial alpha (near-opaque center, ~0
# corners). The glow is a soft alert aura behind the player body that only
# lights up on danger / dark-blade-chain / transform; a regression here usually
# means the aura shows at the wrong time or the texture lost its falloff
# (hard disc / invisible).

const MatchScoreState := preload("res://scripts/core/match_score_state.gd")
const SoftGlowTexture := preload("res://scripts/effects/soft_glow_texture.gd")
const PlayerStateGlowRenderer := preload("res://scripts/effects/player_state_glow_renderer.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_danger_query()
	_verify_state_precedence()
	_verify_soft_glow_texture()

	if _failures.is_empty():
		print("player_state_glow_renderer_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append("FAIL: " + msg)


func _verify_danger_query() -> void:
	var score: Object = MatchScoreState.new()
	score.reset()
	_expect(not score.is_player_in_danger(), "0-0 should not be danger")
	score.force_score(0, MatchScoreState.WIN_GOAL - 1)
	_expect(score.is_player_in_danger(), "boss at regular match point should be danger")
	var deuce_tie := MatchScoreState.DEUCE_TRIGGER
	var first_deuce_goal := MatchScoreState.resolve_deuce_goal(deuce_tie)
	score.force_score(deuce_tie, deuce_tie)
	_expect(not score.is_player_in_danger(), "a fresh deuce tie should not yet be danger")
	score.force_score(deuce_tie, first_deuce_goal - 1)
	_expect(score.is_player_in_danger(), "one below the current deuce goal should be danger")
	score.force_score(deuce_tie + 1, deuce_tie + 1)
	_expect(not score.is_player_in_danger(), "an escalated deuce tie should not yet be danger")
	var escalated_goal := MatchScoreState.resolve_deuce_goal(deuce_tie + 1)
	score.force_score(deuce_tie + 1, escalated_goal - 1)
	_expect(score.is_player_in_danger(), "one below the escalated deuce goal should be danger")
	score.force_score(MatchScoreState.DEUCE_TRIGGER - 1, MatchScoreState.DEUCE_TRIGGER - 1)
	_expect(not score.is_player_in_danger(), "a pre-deuce tie should not be danger")


func _verify_state_precedence() -> void:
	var renderer: Object = PlayerStateGlowRenderer.new()
	_expect(renderer.resolve_state({}) == PlayerStateGlowRenderer.STATE_NONE, "empty context -> no glow")
	_expect(
		renderer.resolve_state({"horn_strawberry_transformed": true}) == PlayerStateGlowRenderer.STATE_TRANSFORM,
		"transform only -> transform glow"
	)
	_expect(
		renderer.resolve_state({"player_in_danger": true}) == PlayerStateGlowRenderer.STATE_DANGER,
		"danger only -> danger glow"
	)
	_expect(
		renderer.resolve_state({"player_in_danger": true, "horn_strawberry_transformed": true}) == PlayerStateGlowRenderer.STATE_DANGER,
		"danger should take precedence over transform"
	)
	_expect(
		renderer.resolve_state({"viper_dark_blade_chain_glow_ratio": 1.0}) == PlayerStateGlowRenderer.STATE_CHAIN,
		"open dark blade chain window -> chain glow"
	)
	_expect(
		renderer.resolve_state({"viper_dark_blade_chain_glow_ratio": 0.0}) == PlayerStateGlowRenderer.STATE_NONE,
		"zero chain ratio -> no chain glow"
	)
	_expect(
		renderer.resolve_state({"viper_dark_blade_chain_glow_ratio": 0.5, "horn_strawberry_transformed": true}) == PlayerStateGlowRenderer.STATE_CHAIN,
		"chain prompt should take precedence over transform"
	)
	_expect(
		renderer.resolve_state({"player_in_danger": true, "viper_dark_blade_chain_glow_ratio": 1.0}) == PlayerStateGlowRenderer.STATE_DANGER,
		"danger should take precedence over chain"
	)


func _verify_soft_glow_texture() -> void:
	var tex: Texture2D = SoftGlowTexture.get_texture(48)
	_expect(tex != null, "soft glow texture should build")
	if tex == null:
		return
	_expect(int(tex.get_width()) == 48 and int(tex.get_height()) == 48, "soft glow texture size should match request")
	var img: Image = tex.get_image()
	_expect(img != null, "soft glow texture should expose its image")
	if img == null:
		return
	var center_a: float = img.get_pixel(24, 24).a
	var corner_a: float = img.get_pixel(0, 0).a
	_expect(center_a > 0.85, "center alpha should read near opaque (got %f)" % center_a)
	_expect(corner_a < 0.02, "corner alpha should feather to ~0 (got %f)" % corner_a)
	_expect(SoftGlowTexture.get_texture(48) == tex, "soft glow texture should be cached by size")
