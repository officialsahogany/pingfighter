shader_type canvas_item;
render_mode blend_mix;

uniform float charge : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform float breath = 1.0;
uniform vec4 rim_color : source_color = vec4(1.0, 0.86, 0.55, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform bool exclusion_enabled = false;
uniform vec4 exclusion_rect_px = vec4(0.0);
uniform float exclusion_feather_px = 0.0;
varying vec4 vertex_tint;

void vertex() {
	vertex_tint = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec2 d = TEXTURE_PIXEL_SIZE * 3.0;
	float neighbor = min(min(texture(TEXTURE, UV + vec2(d.x, 0.0)).a,
		texture(TEXTURE, UV - vec2(d.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, d.y)).a, texture(TEXTURE, UV - vec2(0.0, d.y)).a));
	float rim = clamp(tex.a - neighbor, 0.0, 1.0);
	// GRT-047: fill dark source pixels inside alpha; retain the accepted cutout.
	vec3 lit = mix(tex.rgb, glow_color.rgb, charge * 0.35 * breath);
	lit = mix(lit, rim_color.rgb, rim * charge * 0.9);
	lit = mix(lit, vec3(1.0, 0.98, 0.87), flash);
	COLOR = vec4(lit * vertex_tint.rgb, tex.a * vertex_tint.a);
	if (exclusion_enabled && exclusion_feather_px > 0.0) {
		COLOR.a *= 1.0 - smoothstep(exclusion_rect_px.y - exclusion_feather_px, exclusion_rect_px.y, FRAGCOORD.y);
	}
	if (exclusion_enabled && FRAGCOORD.x >= exclusion_rect_px.x && FRAGCOORD.y >= exclusion_rect_px.y
		&& FRAGCOORD.x < exclusion_rect_px.z && FRAGCOORD.y < exclusion_rect_px.w) {
		COLOR.a = 0.0;
	}
}
