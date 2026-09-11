shader_type canvas_item;
render_mode blend_add;

uniform bool exclusion_enabled = false;
uniform vec4 exclusion_rect_px = vec4(0.0);

void fragment() {
	vec4 pixel = COLOR;
	if (exclusion_enabled && FRAGCOORD.x >= exclusion_rect_px.x && FRAGCOORD.y >= exclusion_rect_px.y
		&& FRAGCOORD.x < exclusion_rect_px.z && FRAGCOORD.y < exclusion_rect_px.w) {
		pixel.a = 0.0;
	}
	// Godot ADD performs rgb * alpha; retain straight color here.
	COLOR = pixel;
}
