shader_type canvas_item;
render_mode blend_add;

uniform bool exclusion_enabled = false;
uniform vec4 exclusion_rect_px = vec4(0.0);
uniform float exclusion_feather_px = 0.0;

void fragment() {
	vec4 pixel = COLOR;
	if (exclusion_enabled && exclusion_feather_px > 0.0) {
		pixel.a *= 1.0 - smoothstep(exclusion_rect_px.y - exclusion_feather_px, exclusion_rect_px.y, FRAGCOORD.y);
	}
	if (exclusion_enabled && FRAGCOORD.x >= exclusion_rect_px.x && FRAGCOORD.y >= exclusion_rect_px.y
		&& FRAGCOORD.x < exclusion_rect_px.z && FRAGCOORD.y < exclusion_rect_px.w) {
		pixel.a = 0.0;
	}
	// Godot ADD performs rgb * alpha; retain straight color here.
	COLOR = pixel;
}
