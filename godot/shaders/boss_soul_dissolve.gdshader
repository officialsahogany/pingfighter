shader_type canvas_item;
render_mode blend_mix;

uniform float weakness : hint_range(0.0, 1.0) = 0.0;
uniform float dissolve : hint_range(0.0, 1.0) = 0.0;
uniform vec2 body_uv_y = vec2(0.25, 0.75);

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec4 pixel = COLOR;
	float grey = dot(pixel.rgb, vec3(0.2126, 0.7152, 0.0722));
	pixel.rgb = mix(pixel.rgb, vec3(grey), weakness * 0.7) * (1.0 - weakness * 0.35);
	float y = clamp((UV.y - body_uv_y.x) / max(0.001, body_uv_y.y - body_uv_y.x), 0.0, 1.0);
	float field = (1.0 - y) * 0.88 + grain(UV * 512.0) * 0.12;
	float alive = 1.0 - smoothstep(field, field + 0.004, dissolve);
	// The second sprite renders the rim additively in body coordinates.
	pixel.a *= alive * (1.0 - step(0.999, dissolve));
	COLOR = pixel;
}
