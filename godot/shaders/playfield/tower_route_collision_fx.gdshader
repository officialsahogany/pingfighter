shader_type canvas_item;
render_mode blend_add, unshaded;

// Route pickup/target collision light is composed from the already-prewarmed
// impact flare textures. The shader lifts their soft alpha masks into luminous
// filled pieces; it deliberately creates neither line geometry nor a closed
// ring. All uniforms are configured once during renderer prewarm so drawing a
// capped state-owned particle window never mutates shared GPU state.
uniform float energy_gain : hint_range(0.0, 3.0) = 1.20;
uniform float alpha_power : hint_range(0.25, 2.0) = 0.82;
uniform float white_core : hint_range(0.0, 1.0) = 0.28;


void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float mask = pow(clamp(source.a, 0.0, 1.0), alpha_power);
	float core = pow(mask, 3.4) * white_core;
	vec3 radiance = COLOR.rgb * mask * energy_gain;
	radiance += vec3(1.0, 0.965, 0.82) * core;
	COLOR = vec4(radiance * COLOR.a, mask * COLOR.a);
}
