shader_type canvas_item;
render_mode blend_add;

// Straight RGB. The additive blend applies alpha once, including on dark stages.
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(1.0, 3.0) = 1.5;
uniform float evaporation : hint_range(0.0, 1.0) = 0.0;
uniform vec2 body_uv_y = vec2(0.25, 0.75);
uniform vec2 body_offset_uv = vec2(0.0);
uniform float soul_scale = 1.0;
uniform float body_dissolve = 0.0;

void fragment() {
	vec4 pixel = COLOR;
	float luminance = 0.65 + 0.70 * dot(pixel.rgb, vec3(0.2126, 0.7152, 0.0722));
	float y = clamp((UV.y - body_uv_y.x) / max(0.001, body_uv_y.y - body_uv_y.x), 0.0, 1.0);
	float grain = fract(sin(dot(floor(UV * 512.0), vec2(127.1, 311.7))) * 43758.5453);
	float field = y * 0.7 + grain * 0.3;
	float alive = 1.0 - smoothstep(field, field + 0.035, evaporation);
	float soul_alpha = pixel.a * opacity * alive * (1.0 - step(0.999, evaporation));
	vec3 soul_rgb = vec3(0.55, 0.85, 1.0) * luminance * max(1.0, intensity);
	// Reproject the stationary body into this rising sprite's large snapshot
	// quad. This gives the dissolution edge a real additive pass without a
	// third sprite, per-frame geometry or a premultiplied ADD output.
	vec2 body_uv = (UV - vec2(0.5)) * soul_scale + body_offset_uv + vec2(0.5);
	vec4 body = texture(TEXTURE, body_uv);
	float body_y = clamp((body_uv.y - body_uv_y.x) / max(0.001, body_uv_y.y - body_uv_y.x), 0.0, 1.0);
	float noise = fract(sin(dot(floor(body_uv * 512.0), vec2(127.1, 311.7))) * 43758.5453);
	float body_field = (1.0 - body_y) * 0.88 + noise * 0.12;
	float rim = 1.0 - smoothstep(0.0, 1.5 / 512.0, abs(body_field - body_dissolve));
	float rim_alpha = body.a * rim * step(0.001, body_dissolve) * (1.0 - step(0.999, body_dissolve));
	float alpha = max(soul_alpha, rim_alpha);
	vec3 straight_rgb = (soul_rgb * soul_alpha + vec3(0.55, 0.85, 1.0) * 1.8 * rim_alpha) / max(0.0001, alpha);
	COLOR = vec4(straight_rgb, alpha);
}
