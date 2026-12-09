shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Shadow of a hand falling from above: a soft, dark rounded square on the ground. It starts
// faint and blurry and grows darker and sharper as the hand comes down (Placeholders
// set_shadow_strength). No outline: the warning is only the shadow itself.

// Darkness at the centre, 0 to 1.
uniform float strength : hint_range(0.0, 1.0) = 0.3;
// Width of the blurred rim as a share of the radius: 1 is all blur, 0 a hard edge.
uniform float softness : hint_range(0.0, 1.0) = 0.8;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Halfway between a circle and a square, like the footprint of a hand.
	float r = mix(length(p), max(abs(p.x), abs(p.y)), 0.5);
	float inside = 1.0 - smoothstep(1.0 - softness, 1.0, r);
	ALBEDO = vec3(0.0);
	ALPHA = strength * inside;
}
