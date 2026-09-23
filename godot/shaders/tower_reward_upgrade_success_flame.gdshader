shader_type canvas_item;
// The flame lands on the bright hanji card (mean luminance 216/255), where
// additive light saturates to pure white and erases the painted silhouette
// (measured: 24~35% of the card area fully blown at the wreath/burst cuts).
// Compositing over the card keeps the approved art's own crimson -> gold ->
// white-core ramp readable on the card and on the dark panel around it.
render_mode blend_mix;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
// Palette grade toward warm gold. The approved atlas body measures hue 26.6
// deg / saturation 0.90, which reads garish on the hanji card. Luma is
// preserved exactly, so this compresses chroma and rotates hue WITHOUT
// flattening the art the way the old gold/core repaint did. Values picked
// from a rendered sweep: below ~0.45 chroma the flame turns to sepia smoke,
// above ~0.75 it goes back to raw orange-red.
uniform float chroma_scale : hint_range(0.0, 1.0) = 0.60;
uniform float gold_shift : hint_range(0.0, 1.0) = 0.35;
uniform float gold_blue : hint_range(0.5, 1.0) = 0.95;
// Flipbook cell of the sprite being drawn. A Sprite2D with hframes/vframes hands the
// shader sheet-global UV; these map it back to 0..1 inside the current cell so the
// flicker phase and the rise edge do not jump when the frame steps. The defaults are
// the identity, so the static atlas pieces render exactly as before.
uniform vec2 region_uv_min = vec2(0.0);
uniform vec2 region_uv_size = vec2(1.0);
// Bottom-up reveal for the ignition cut; 1.0 leaves the piece untouched.
uniform float rise_reveal : hint_range(0.0, 1.0) = 1.0;
// Lower bound of the band flicker. The self-animated flipbook sets 1.0: its frames carry
// the motion, and the band would sweep 10-20x faster than the painted tongues rise.
uniform float flicker_floor : hint_range(0.0, 1.0) = 0.72;

void fragment() {
	vec4 piece = texture(TEXTURE, UV);
	vec2 local_uv = (UV - region_uv_min) / max(region_uv_size, vec2(1.0e-6));
	float wave = sin(local_uv.x * (18.0 * detail_scale) + local_uv.y * 11.0 - progress * 34.0);
	float flicker = mix(flicker_floor, 1.0, wave * 0.5 + 0.5);
	float ignition = smoothstep(0.0, 0.16, progress);
	// The upgraded card is revealed at the burst cut, so the flame clears
	// instead of lingering at 42% opacity through the end of the beat.
	float burst_fade = 1.0 - smoothstep(0.74, 0.90, progress);
	float luma = dot(piece.rgb, vec3(0.2126, 0.7152, 0.0722));
	// Bright cores catch first, so the reveal reads as flame rising rather than a wipe.
	// At rise_reveal 1.0 the edge sits at >= 1.05, above every texel (reveal == 1.0).
	float reveal_edge = rise_reveal * 1.3 - 0.25 * (1.0 - luma);
	float reveal = 1.0 - smoothstep(reveal_edge - 0.04, reveal_edge + 0.04, 1.0 - local_uv.y);
	vec3 graded = mix(vec3(luma), piece.rgb, chroma_scale);
	graded.g = mix(graded.g, graded.r, gold_shift);
	graded.b *= gold_blue;
	COLOR = vec4(graded, piece.a * envelope * ignition * burst_fade * flicker * reveal);
}
