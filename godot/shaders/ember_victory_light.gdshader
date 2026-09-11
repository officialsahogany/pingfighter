shader_type canvas_item;
render_mode blend_add;

// Straight RGB: blend_add already applies source alpha (GRT-065).
uniform vec4 screen_clip_px = vec4(0.0);
uniform bool clip_enabled = false;

void fragment() {
	// Fragment COLOR already contains the texture sample and vertex tint.
	vec4 pixel = COLOR;
	if (clip_enabled && (FRAGCOORD.x < screen_clip_px.x || FRAGCOORD.y < screen_clip_px.y
		|| FRAGCOORD.x >= screen_clip_px.z || FRAGCOORD.y >= screen_clip_px.w)) {
		pixel.a = 0.0;
	}
	COLOR = pixel;
}
