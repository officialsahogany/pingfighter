shader_type canvas_item;
render_mode blend_mix;

// Compatibility resource path for the reward presented to players as 무혼.
// One quad renders a rare violet soul orb: a glassy amethyst sphere with a
// slowly turning soul haze sealed inside, a lavender-white core, a lit rim and
// two specular glints. There is deliberately no star polygon, lens-flare cross
// or flame silhouette here; the ember (불씨) already owns the flame read.

uniform float elapsed = 0.0;
uniform float alpha = 1.0;
uniform float glow_intensity = 1.0;
// Runtime drop rotation remains a stable compatibility field. Here it is a
// per-drop phase for the inner soul haze so neighbouring orbs never turn in
// lockstep; the sphere itself never rotates.
uniform float rotation = 0.0;
uniform float size_norm : hint_range(0.05, 0.5) = 0.25;
uniform vec4 glow_color : source_color = vec4(0.60, 0.28, 1.0, 1.0);
uniform vec4 fill_color : source_color = vec4(0.30, 0.05, 0.58, 1.0);
uniform vec4 mid_color : source_color = vec4(0.70, 0.40, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.86, 0.72, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.98, 0.94, 1.0, 1.0);
// Bonus drops keep a restrained cyan contour pulse while retaining the same
// violet 무혼 body, so the bonus reads clearly without becoming a new object.
uniform float detector_shimmer_intensity : hint_range(0.0, 1.0) = 0.0;


float soul_orb_sdf(vec2 p, float radius) {
	return length(p) - radius;
}


// Two soft lobes of soul haze turning inside the glass. The hollow keeps the
// centre clear for the core; the inner fade keeps the haze off the rim so the
// sphere shading still owns the silhouette.
float soul_haze_mask(vec2 p, float radius, float phase) {
	vec2 q = p / max(radius, 0.0001);
	float t = length(q);
	float ang = atan(q.y, q.x);
	float spin = elapsed * 0.9 + phase;
	float lobes = 0.5 + 0.5 * sin(ang * 2.0 + spin + t * 3.2 - elapsed * 0.6);
	float inner = 1.0 - smoothstep(0.30, 0.86, t);
	float hollow = smoothstep(0.08, 0.34, t);
	return lobes * inner * hollow;
}


void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 col = vec3(0.0);
	float total_alpha = 0.0;

	// Four soft violet aura layers preserve the existing readability radius.
	float glow_alpha_total = alpha * 0.46 * glow_intensity;
	for (int layer = 0; layer < 4; layer++) {
		float glow_radius_norm = size_norm * (4.0 - float(layer) * 0.7);
		float layer_alpha = glow_alpha_total / float(4 - layer);
		float disc = 1.0 - smoothstep(0.0, glow_radius_norm, r);
		col += glow_color.rgb * disc * layer_alpha;
		total_alpha = max(total_alpha, disc * layer_alpha);
	}

	float d = soul_orb_sdf(p, size_norm);
	float aa = max(fwidth(d), 0.0025);
	float orb_mask = smoothstep(aa, -aa, d);
	float t = clamp(r / max(size_norm, 0.0001), 0.0, 1.0);

	// Sphere shading: a normal reconstructed from the disc, lit from the upper
	// left, with a dark violet limb so the orb reads as glass instead of a flat
	// purple sticker at the 12px gameplay radius.
	vec3 normal = vec3(p / max(size_norm, 0.0001), sqrt(max(0.0, 1.0 - t * t)));
	vec3 light_dir = normalize(vec3(-0.55, -0.62, 0.56));
	float lambert = clamp(dot(normal, light_dir), 0.0, 1.0);
	float limb = smoothstep(0.55, 1.0, t);
	vec3 body_rgb = mix(fill_color.rgb * 0.42, fill_color.rgb * 1.12, lambert);
	body_rgb = mix(body_rgb, fill_color.rgb * 0.30, limb * 0.7);
	col = mix(col, body_rgb, orb_mask * fill_color.a * alpha);
	total_alpha = max(total_alpha, orb_mask * fill_color.a * alpha);

	// Living soul haze sealed inside the glass.
	float haze = soul_haze_mask(p, size_norm, rotation) * orb_mask;
	col = mix(col, mid_color.rgb, haze * mid_color.a * alpha * 0.62);

	// Back-lit rim on the lower right gives the sphere its volume.
	vec3 back_light = normalize(vec3(0.62, 0.70, 0.35));
	float rim_light = pow(clamp(dot(normal, back_light), 0.0, 1.0), 3.0) * limb;
	col += mid_color.rgb * rim_light * orb_mask * alpha * 0.55;

	// Lavender-white soul core, settled slightly below centre. Both offsets are
	// in size_norm (orb radius) units so the GPU core lands where the CPU
	// fallback draws it.
	vec2 core_p = p - vec2(0.0, size_norm * 0.06);
	float core_metric = length(core_p) / max(size_norm, 0.0001);
	float core_glow = exp(-core_metric * core_metric * 9.0);
	float core_pulse = 0.88 + 0.12 * sin(elapsed * 3.1 + rotation);
	col = mix(col, core_color.rgb, core_glow * core_color.a * alpha * core_pulse * orb_mask);
	float core_dot = 1.0 - smoothstep(0.10, 0.22, core_metric);
	col = mix(col, vec3(1.0), core_dot * alpha * 0.85 * orb_mask);

	// Thin lit rim, brighter toward the key light.
	float outline_width = size_norm * 0.075;
	float outline_mask = 1.0 - smoothstep(outline_width - aa, outline_width + aa, abs(d));
	float rim_shade = 0.55 + 0.45 * lambert;
	col = mix(col, outline_color.rgb * rim_shade, outline_mask * outline_color.a * alpha);
	total_alpha = max(total_alpha, outline_mask * outline_color.a * alpha);

	// Specular glints: a tilted elongated highlight at ten o'clock and a tiny
	// counter glint at four o'clock. Offsets are in orb-radius units.
	vec2 glint_delta = p - vec2(size_norm * -0.36, size_norm * -0.40);
	float ca = cos(-0.65);
	float sa = sin(-0.65);
	vec2 glint_rot = vec2(ca * glint_delta.x - sa * glint_delta.y, sa * glint_delta.x + ca * glint_delta.y);
	vec2 glint_scale = vec2(size_norm * 0.26, size_norm * 0.12);
	float glint_metric = length(glint_rot / max(glint_scale, vec2(0.0001)));
	float glint = 1.0 - smoothstep(0.55, 1.0, glint_metric);
	col = mix(col, vec3(1.0, 0.99, 1.0), glint * alpha * 0.92);
	total_alpha = max(total_alpha, glint * alpha * 0.92);
	vec2 glint2_delta = p - vec2(size_norm * 0.34, size_norm * 0.42);
	float glint2 = 1.0 - smoothstep(size_norm * 0.05, size_norm * 0.10, length(glint2_delta));
	col = mix(col, vec3(0.98, 0.96, 1.0), glint2 * alpha * 0.55);

	if (detector_shimmer_intensity > 0.001) {
		// Band widths are absolute orb-radius fractions (not tied to the thinner
		// rim) so the bonus contour keeps its accepted readability.
		float shimmer_band = 1.0 - smoothstep(size_norm * 0.19, size_norm * 0.36, abs(d));
		float pulse = 0.55 + 0.45 * sin(elapsed * 5.4);
		vec3 cyan = vec3(0.42, 0.96, 1.0);
		float shimmer = shimmer_band * pulse * detector_shimmer_intensity;
		col += cyan * shimmer * 0.48;
		total_alpha = max(total_alpha, shimmer * 0.42);
	}

	COLOR = vec4(col, total_alpha) * COLOR.a;
}
