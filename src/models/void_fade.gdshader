shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;

// Fades a model into the void colour toward the bottom, by world height: below
// surface_y + mist_top it darkens over mist_depth metres. Phase 2 pillars use it so they
// descend into a dark mist and holes read as dark gaps (a pillar still rising or already sinking
// is darker too); the Phase 1 players use it so their bodies sink into the dark below the board.
// The vertex colour carries the slight darkening of worn pieces (TileMesh).

uniform vec3 albedo : source_color = vec3(0.77);
// Per-model multiplier set by Placeholders.set_brightness. An instance uniform, so every pillar
// shares one material and can be batched.
instance uniform float brightness = 1.0;
uniform vec3 mist_color : source_color = vec3(0.02, 0.04, 0.03);
// World height the fade starts from (the pillar tops); the mist starts mist_top below it.
uniform float surface_y = 0.0;
uniform float mist_top = -0.05;
// Metres below mist_top at which the side is fully dark.
uniform float mist_depth = 1.6;

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float depth = clamp((surface_y + mist_top - world_y) / max(mist_depth, 0.001), 0.0, 1.0);
	float mist = depth * (2.0 - depth);
	ALBEDO = mix(albedo * brightness * COLOR.rgb, mist_color, mist);
	ROUGHNESS = 0.9;
}
