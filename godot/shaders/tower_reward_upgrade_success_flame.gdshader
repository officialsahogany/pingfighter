shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// 무공 강화 성공 연출(tower_reward_upgrade_success_fx_host.gd): 카드 자체가 달궈져 불타며
// 빛을 내다가 섬광으로 터지며 강화된다. 카드 위에 그림을 얹지 않고, BackBufferCopy 로 이미
// 그려진 카드 픽셀을 읽어(hint_screen_texture) 카드를 직접 변형한다.
//  - 도화선(fuse): 아래 가운데에서 양옆 테두리를 타고 올라가는 불똥, 지나간 자리에 얇은 그을음과 불씨 선.
//  - 불길(blaze): 네 변의 불꽃 혀(위·옆은 바깥, 아래는 카드 면 위로), 먹선이 녹은 금빛으로 달아오름.
//  - 속빛(radiance): 문장에서 퍼지는 빛줄기, 충전(charge)에서 카드가 떨리며 떠오름.
//  - 섬광(flash): 카드 교체(1.45 s)를 가리는 방사형 백금빛, 가장자리 번짐과 십자 광채, 판을 휘는 빛 물결.
//  - 강림(reveal): 새 카드 위를 한 번 훑는 사선 광택과 잔광.
//  - 머묾(aura): 강화된 카드를 보여 주는 동안 카드 가장자리가 금빛으로 숨 쉬고, 판 위에 느린 금빛 기운이 감돈다.
// 기하는 전부 캔버스 px(p = rect_px.xy + UV * rect_px.zw)로 잡고, 화면 샘플 변위만 도함수로
// 프레임버퍼 UV 로 바꾼다(GRT-046: 스트레치 배율과 무관). 밝은 한지 카드 위에는 가산을 쓰지
// 않는다(휘도 216/255 → 포화): 카드 안은 교체(불투명), 카드 밖 어두운 판 위에만 가산 빛
// (프리멀티플라이 알파 0 성분)을 더한다.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform vec4 rect_px = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 card_px = vec4(0.0, 0.0, 1.0, 1.0);
uniform float time_s = 0.0;
uniform float intensity = 1.0;
uniform float fuse = 0.0;
uniform float blaze = 0.0;
uniform float radiance = 0.0;
uniform float charge = 0.0;
uniform float flash = 0.0;
uniform float wave = 0.0;
uniform float reveal = 0.0;
uniform float afterglow = 0.0;
uniform float aura = 0.0;
uniform float lift_scale = 1.0;
uniform vec2 tremble_px = vec2(0.0);
uniform float detail = 1.0;

vec3 mod289_3(vec3 x) {
	return x - floor(x * (1.0 / 289.0)) * 289.0;
}

vec2 mod289_2(vec2 x) {
	return x - floor(x * (1.0 / 289.0)) * 289.0;
}

vec3 permute3(vec3 x) {
	return mod289_3(((x * 34.0) + 1.0) * x);
}

// 2D simplex noise in [-1, 1] (gradient noise: no value-noise grid blocks).
float snoise(vec2 v) {
	const vec4 C = vec4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
	vec2 i = floor(v + dot(v, C.yy));
	vec2 x0 = v - i + dot(i, C.xx);
	vec2 i1 = x0.x > x0.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
	vec4 x12 = x0.xyxy + C.xxzz;
	x12.xy -= i1;
	i = mod289_2(i);
	vec3 perm = permute3(permute3(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
	vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0);
	m = m * m;
	m = m * m;
	vec3 x = 2.0 * fract(perm * C.www) - 1.0;
	vec3 h = abs(x) - 0.5;
	vec3 ox = floor(x + 0.5);
	vec3 a0 = x - ox;
	m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
	vec3 g;
	g.x = a0.x * x0.x + h.x * x0.y;
	g.yz = a0.yz * x12.xz + h.yz * x12.yw;
	return 130.0 * dot(m, g);
}

float rect_sd(vec2 q, vec4 r) {
	vec2 d = abs(q - (r.xy + r.zw * 0.5)) - r.zw * 0.5;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

// Fuse coverage for a border position given as arc length from the bottom centre.
// The front starts just below the border (nothing burns at fuse 0) and ends past
// the top centre (everything burns at fuse 1).
float burned_at(float arc, float perimeter) {
	float s = arc / perimeter;
	float front = fuse * 1.06 - 0.03;
	return smoothstep(front + 0.025, front - 0.025, s);
}

// Flame temperature for one burning edge: 1 at the white-hot root, 0 at the
// tips. u runs along the edge, d is the distance into the flame side. Domain-
// warped turbulence rising through the flame carves pointed, licking tongues;
// a slow surge along the edge keeps the band from reading as an even rim.
float flame_temp(float u, float d, float len, float seed, float t, float rise, float cw) {
	if (len < 0.5 || d < -cw * 0.02) {
		return 0.0;
	}
	float h = max(d, 0.0) / len;
	if (h > 1.3) {
		return 0.0;
	}
	vec2 q = vec2(u / (cw * 0.07) + seed, h * 2.4 - t * rise);
	vec2 warp = vec2(
		snoise(q * 0.8 + vec2(t * 0.6, 1.7)),
		snoise(q * 0.8 + vec2(5.2, -t * 0.8))
	);
	q += warp * 0.5;
	float turb = 0.5 + 0.5 * snoise(q);
	// Reduced LOD (fps-cap / high-refresh) drops only the fine flicker octave.
	if (detail > 0.75) {
		turb = turb * 0.7 + (0.5 + 0.5 * snoise(q * 2.2 + vec2(9.1, 3.3))) * 0.3;
	}
	float surge = 0.72 + 0.28 * snoise(vec2(u / (cw * 0.28) + seed * 3.0, t * 0.7));
	float temp = (1.0 - h) * 1.3 * surge - (1.0 - turb) * (0.30 + 1.05 * h);
	return clamp(temp, 0.0, 1.0) * smoothstep(-cw * 0.02, 0.0, d);
}

// Fire colour by temperature: translucent deep red at the fringe, vermilion
// body, orange and yellow toward the root, white-hot where it feeds.
vec3 flame_color(float temp) {
	vec3 c = vec3(0.42, 0.06, 0.03);
	c = mix(c, vec3(0.84, 0.20, 0.05), smoothstep(0.02, 0.24, temp));
	c = mix(c, vec3(1.00, 0.50, 0.12), smoothstep(0.26, 0.52, temp));
	c = mix(c, vec3(1.00, 0.79, 0.36), smoothstep(0.56, 0.80, temp));
	c = mix(c, vec3(1.00, 0.97, 0.86), smoothstep(0.86, 1.00, temp));
	return c;
}

vec3 fire_grade(vec3 c) {
	float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(l), c, 0.88);
}

void fragment() {
	vec2 p = rect_px.xy + UV * rect_px.zw;
	vec2 fb_per_px = 1.0 / max(abs(vec2(dFdx(p.x), dFdy(p.y))), vec2(1.0e-4));
	vec2 uv_per_px = SCREEN_PIXEL_SIZE * fb_per_px;
	float t = time_s;
	float cw = card_px.z;
	float ch = card_px.w;
	vec2 cc = card_px.xy + card_px.zw * 0.5;
	float left = card_px.x;
	float right = card_px.x + cw;
	float top = card_px.y;
	float bottom = card_px.y + ch;
	float half_w = cw * 0.5;
	float perimeter = cw + ch;
	float sd = rect_sd(p, card_px);
	float outside = smoothstep(-1.0, 2.0, sd);

	// Shockwave: the board bends as a soft wave of light leaves the card.
	float ring_d = cw * 1.10 * (1.0 - pow(1.0 - wave, 2.2));
	float ring_w = cw * (0.09 + 0.16 * wave);
	float wave_on = step(0.001, wave) * (1.0 - step(0.999, wave));
	float ring = exp(-pow((sd - ring_d) / ring_w, 2.0)) * (1.0 - wave) * wave_on * outside;
	vec2 radial = normalize(p - cc + vec2(1.0e-3));
	vec2 wave_src = p - radial * ring * cw * 0.035;

	// 1) The card itself: lifted, trembling and shimmering in the heat.
	float shimmer = (0.6 * blaze + 1.5 * charge);
	vec2 wob = vec2(
		snoise(vec2(p.y / (cw * 0.086), t * 3.0)),
		snoise(vec2(p.x / (cw * 0.086), t * 2.6 + 3.1))
	) * shimmer;
	vec2 card_src = cc + (p - cc) / max(lift_scale, 0.5) - tremble_px + wob;
	float card_zone = 1.0 - smoothstep(cw * 0.03, cw * 0.07, sd);
	vec2 src = mix(wave_src, card_src, card_zone);
	vec3 base = texture(screen_tex, SCREEN_UV + (src - p) * uv_per_px).rgb;
	float sd_src = rect_sd(src, card_px);
	float in_card = (1.0 - smoothstep(-0.75, 0.75, sd_src)) * card_zone;
	vec2 cu = (src - card_px.xy) / card_px.zw;
	float zone = max(card_zone, smoothstep(0.02, 0.2, ring));

	// 2) Heat on the card's own pixels: paper warms, ink turns to molten gold,
	// and light swells out of the emblem until the whole card glows.
	// The fuse phase belongs to the border; the face only heats once the blaze builds.
	float heat = clamp(0.08 * fuse + 0.70 * blaze + 0.45 * charge, 0.0, 1.0) * intensity;
	float luma = dot(base, vec3(0.2126, 0.7152, 0.0722));
	float ink = smoothstep(0.62, 0.20, luma);
	float flick = 0.5 + 0.5 * snoise(vec2(cu.x * 3.0 + t * 0.9, cu.y * 4.0 - t * 1.2));
	vec3 molten = mix(vec3(0.80, 0.30, 0.08), vec3(1.0, 0.78, 0.34), 0.35 + 0.65 * flick);
	vec3 card = base;
	card = mix(card, card * vec3(1.04, 0.93, 0.79) + vec3(0.06, 0.03, 0.0), heat * 0.7);
	card = mix(card, molten, ink * heat * (0.55 + 0.4 * radiance));
	// The paper the fire climbs toasts toward warm brown, so the flames stay the
	// brightest thing on it and read as light rather than paint.
	float toast = blaze * smoothstep(0.30, 1.0, cu.y) * 0.5 * intensity;
	card = mix(card, card * vec3(0.74, 0.52, 0.34), toast);
	float aspect = ch / max(cw, 1.0);
	vec2 acu = vec2(cu.x, cu.y * aspect);
	float core_dist = length(acu - vec2(0.5, 0.33 * aspect));
	float fibre = 0.5 + 0.5 * snoise(acu * 7.0 + vec2(t * 0.12, -t * 0.18));
	vec2 core_rel = acu - vec2(0.5, 0.33 * aspect);
	float core_ang = atan(core_rel.y, core_rel.x);
	float beams = pow(max(0.0, sin(core_ang * 9.0 + 0.8 * snoise(vec2(core_ang * 1.5, t * 0.35)) + t * 0.35)), 5.0);
	float inner = exp(-core_dist / (0.10 + 0.45 * radiance)) * (0.8 + 0.4 * fibre);
	inner += beams * exp(-core_dist / 0.55) * 0.55;
	inner *= radiance;
	card = mix(card, vec3(1.0, 0.91, 0.66), clamp(inner, 0.0, 1.0) * 0.85 * intensity);
	float rim_shade = (1.0 - smoothstep(0.0, cw * 0.22, -sd_src)) * radiance * 0.22 * intensity;
	card = mix(card, card * vec3(0.86, 0.66, 0.46), rim_shade);

	// Thin charred edge behind the fuse with a glowing ember front.
	float edge_in = -sd_src;
	vec2 lsrc = src - cc;
	float ax_src = abs(lsrc.x);
	float d_side_src = abs(half_w - ax_src);
	float d_top_src = abs(lsrc.y + ch * 0.5);
	float d_bottom_src = abs(ch * 0.5 - lsrc.y);
	float arc_src = half_w + ch + (half_w - clamp(ax_src, 0.0, half_w));
	if (d_side_src <= d_top_src && d_side_src <= d_bottom_src) {
		arc_src = half_w + (ch * 0.5 - clamp(lsrc.y, -ch * 0.5, ch * 0.5));
	} else if (d_bottom_src < d_top_src) {
		arc_src = clamp(ax_src, 0.0, half_w);
	}
	float burned_rim = burned_at(arc_src, perimeter) * intensity;
	float rim_n = 0.5 + 0.5 * snoise(vec2(arc_src / (cw * 0.056), t * 0.3));
	float char_w = cw * (0.006 + 0.012 * blaze) * (0.6 + 0.8 * rim_n);
	float char_line = edge_in - char_w;
	float charred = (1.0 - smoothstep(-cw * 0.0033, cw * 0.0033, char_line)) * burned_rim * in_card;
	float ember_line = exp(-abs(char_line) / max(cw * 0.0055, 1.5)) * burned_rim * in_card;
	card = mix(card, vec3(0.20, 0.09, 0.05), charred * 0.55);
	card = mix(card, vec3(1.0, 0.72, 0.30), ember_line * 0.9);

	// Pre-burst brightening, then a radiant whiteout that hides the card swap.
	card = mix(card, vec3(1.0, 0.93, 0.78), charge * 0.35);
	vec3 white = mix(vec3(1.0, 0.82, 0.52), vec3(1.0, 0.99, 0.95), clamp(exp(-core_dist / 0.38) + beams * 0.35 * exp(-core_dist / 0.7), 0.0, 1.0));
	card = mix(card, white, flash);

	// Reveal: one diagonal sheen crosses the upgraded card.
	float k = cu.x * 0.85 + (1.0 - cu.y) * 0.55;
	float band = reveal * 1.9 - 0.45;
	// It fades as it leaves the top corner, so the held card keeps no pale patch there.
	float sheen = exp(-pow((k - band) / 0.085, 2.0)) * step(0.001, reveal) * (1.0 - 0.5 * reveal)
		* (1.0 - smoothstep(0.85, 1.0, reveal));
	card = mix(card, vec3(1.0, 0.95, 0.82), sheen * 0.7 * in_card);
	card = mix(card, card * vec3(1.03, 0.99, 0.92) + vec3(0.03, 0.02, 0.0), afterglow * 0.6);
	// Hold: the upgraded card's own edge breathes warm gold, fading inward, so it
	// reads as charged while its face stays clean to read.
	float breath = 0.80 + 0.20 * sin(t * 3.1 - 1.2);
	float gild = (1.0 - smoothstep(0.0, cw * 0.07, -sd_src)) * aura * breath * intensity;
	card = mix(card, card * vec3(1.02, 0.94, 0.78) + vec3(0.05, 0.035, 0.0), gild * 0.55);
	vec3 replaced = mix(base, card, in_card);

	// 3) Flames: out and up from the top and sides, and up the card face from its
	// foot, each edge lit only where the fuse has passed.
	float side_len = cw * (0.05 * fuse + 0.11 * blaze + 0.05 * charge);
	float top_len = cw * (0.045 * fuse + 0.15 * blaze + 0.07 * charge);
	float foot_len = ch * (0.05 * fuse + 0.40 * blaze + 0.10 * charge);
	float within_x = smoothstep(left - 10.0, left + 4.0, p.x) * (1.0 - smoothstep(right - 4.0, right + 10.0, p.x));
	float within_y = smoothstep(top - 10.0, top + 4.0, p.y) * (1.0 - smoothstep(bottom - 4.0, bottom + 10.0, p.y));
	float arc_bottom = abs(p.x - cc.x);
	float arc_side = half_w + (bottom - clamp(p.y, top, bottom));
	float arc_top = half_w + ch + (half_w - min(abs(p.x - cc.x), half_w));
	float foot_burn = burned_at(arc_bottom, perimeter) * within_x;
	float f_foot = flame_temp(p.x, bottom - p.y, foot_len, 3.1, t, 3.2, cw) * foot_burn;
	float f_top = flame_temp(p.x, top - p.y, top_len, 7.7, t, 3.6, cw) * burned_at(arc_top, perimeter) * within_x;
	float side_burn = burned_at(arc_side, perimeter) * within_y;
	float f_left = flame_temp(p.y + t * cw * 0.30, left - p.x, side_len, 1.9, t, 2.2, cw) * side_burn;
	float f_right = flame_temp(p.y + t * cw * 0.30, p.x - right, side_len, 5.3, t, 2.2, cw) * side_burn;
	float fire = max(max(f_foot, f_top), max(f_left, f_right)) * intensity;
	fire *= 1.0 - smoothstep(0.1, 0.6, flash);
	vec3 fire_col = fire_grade(flame_color(fire));
	// The cool fringe fades out instead of outlining the tongue on bright paper.
	float fire_a = smoothstep(0.03, 0.26, fire) * (0.52 + 0.45 * smoothstep(0.2, 0.7, fire));

	// 4) Light on the dark board only: halo, climax rays, the flash bloom, the wave.
	float halo_r = cw * (0.05 + 0.07 * blaze + 0.08 * charge + 0.10 * afterglow);
	float halo = exp(-max(sd, 0.0) / max(halo_r, 1.0)) * outside;
	float halo_i = (0.14 * fuse + 0.26 * blaze + 0.36 * charge + 0.30 * afterglow) * intensity;
	vec3 glow = vec3(1.0, 0.64, 0.26) * halo * halo_i;
	glow += fire_col * fire * outside * 0.45;
	vec2 rel = p - cc;
	float ang = atan(rel.y, rel.x);
	float rays = pow(max(0.0, sin(ang * 7.0 + 1.2 * snoise(vec2(ang * 2.0, t * 0.4)) + t * 0.5)), 4.0);
	float ray_fall = exp(-max(sd, 0.0) / (cw * 0.30)) * outside;
	glow += vec3(1.0, 0.84, 0.52) * rays * ray_fall * (0.16 * charge + 0.50 * flash + 0.10 * aura) * intensity;
	// Hold aura on the board: a close warm glow and a wide soft one, breathing.
	float aura_glow = exp(-max(sd, 0.0) / (cw * 0.05)) * 0.30 + exp(-max(sd, 0.0) / (cw * 0.18)) * 0.16;
	glow += vec3(1.0, 0.74, 0.38) * aura_glow * breath * aura * outside * intensity;
	float bloom = exp(-max(sd, 0.0) / (cw * 0.035)) * 1.1 + exp(-max(sd, 0.0) / (cw * 0.16)) * 0.55;
	glow += vec3(1.0, 0.86, 0.58) * bloom * flash * outside * intensity;
	vec2 streak_d = abs(p - vec2(cc.x, card_px.y + ch * 0.33));
	float streak = exp(-streak_d.y / (cw * 0.0055)) * exp(-streak_d.x / (cw * 0.9)) + exp(-streak_d.x / (cw * 0.0055)) * exp(-streak_d.y / (ch * 0.7));
	glow += vec3(1.0, 0.92, 0.74) * streak * pow(flash, 1.5) * outside * 0.9 * intensity;
	glow += vec3(1.0, 0.84, 0.56) * ring * 0.26 * intensity;
	float head_arc = fuse * perimeter;
	vec2 head = vec2(cc.x + head_arc, bottom);
	if (head_arc >= half_w + ch) {
		head = vec2(right - (head_arc - half_w - ch), top);
	} else if (head_arc >= half_w) {
		head = vec2(right, bottom - (head_arc - half_w));
	}
	vec2 head_l = vec2(2.0 * cc.x - head.x, head.y);
	vec2 hd_r = abs(p - head);
	vec2 hd_l = abs(p - head_l);
	float head_on = smoothstep(0.0, 0.03, fuse) * (1.0 - smoothstep(0.93, 1.0, fuse)) * intensity;
	float sr = cw * 0.013;
	float spark = exp(-length(hd_r) / sr) * 1.3 + exp(-length(hd_r) / (sr * 3.3)) * 0.45;
	spark += exp(-length(hd_l) / sr) * 1.3 + exp(-length(hd_l) / (sr * 3.3)) * 0.45;
	spark += exp(-hd_r.y / (sr * 0.24)) * exp(-hd_r.x / (sr * 2.7)) * 0.5 + exp(-hd_l.y / (sr * 0.24)) * exp(-hd_l.x / (sr * 2.7)) * 0.5;
	vec3 spark_col = vec3(1.0, 0.86, 0.58) * spark * head_on;
	float dim = (0.18 * blaze + 0.14 * charge) * smoothstep(cw * 0.05, cw * 0.5, sd) * intensity;

	// Premultiplied composite: dimmed board < replaced card / bent board < flames, + light.
	vec3 rgb = replaced * zone;
	float a = zone;
	rgb = fire_col * fire_a + rgb * (1.0 - fire_a);
	a = fire_a + a * (1.0 - fire_a);
	a = a + dim * (1.0 - a);
	// The feeding root glows a little brighter than paint could.
	rgb += fire_col * smoothstep(0.5, 1.0, fire) * 0.12;
	rgb += glow + spark_col;
	COLOR = vec4(rgb, a);
}
