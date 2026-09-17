extends RefCounted

# Pure node-card interaction flags and action-row geometry. No cache or draw ownership.

const TowerRewardCardSpec := preload(
	"res://scripts/tower_ascent/tower_reward_card_spec.gd"
)


static func build_tower_node_card_visual_state(
	node_kind: String,
	canonical_reward_card_spec: bool,
	interaction_visuals: Array,
	action_index: int,
	has_pointer_visuals: bool,
	node_accent: Color
) -> Dictionary:
	var result: Dictionary = {}
	if (
		has_pointer_visuals
		and action_index >= 0
		and action_index < interaction_visuals.size()
		and interaction_visuals[action_index] is Dictionary
	):
		result = (interaction_visuals[action_index] as Dictionary).duplicate(true)
	if has_pointer_visuals:
		result["node_accent"] = node_accent
	if canonical_reward_card_spec and node_kind in ["fallen_monk", "taiji_elder"]:
		result["canonical_reward_card_spec"] = true
		result["reward_card_spec"] = {
			"canonical_base_size": TowerRewardCardSpec.CANONICAL_BASE_SIZE,
			"node_card_size": TowerRewardCardSpec.NODE_CARD_SIZE,
		}
	return result


static func build_modal_action_row_visual_plan(
	rect: Rect2,
	visual_state: Dictionary,
	content_scale: float = 1.0
) -> Dictionary:
	var safe_scale := maxf(0.001, content_scale)
	var hover_blend := clampf(float(visual_state.get("hover_blend", 0.0)), 0.0, 1.0)
	var pressed := bool(visual_state.get("pressed", false))
	var content_offset := Vector2(
		0.0,
		-5.0 * safe_scale * hover_blend + (2.0 * safe_scale if pressed else 0.0)
	)
	return {
		"hover_blend": hover_blend,
		"pressed": pressed,
		"content_offset": content_offset,
		"visual_rect": Rect2(rect.position + content_offset, rect.size),
		"pointer_strength": maxf(hover_blend, 0.58 if pressed else 0.0),
		"border_inset": (6.0 if pressed else 4.0) * safe_scale,
		"other_dim_amount": clampf(
			float(visual_state.get("other_dim_amount", 0.0)),
			0.0,
			0.12
		),
	}
