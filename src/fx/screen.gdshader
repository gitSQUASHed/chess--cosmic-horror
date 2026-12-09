shader_type canvas_item;

// Full-resolution post-process over the 3D view: pixelation, the retro palette, fade to black,
// and the Phase 2 effects (vignette, grain, static, fisheye, white bloom). All values are
// uniforms driven at runtime by PixelationLayer / ScreenEffects.
//
// Order: everything that changes brightness (bloom, vignette, grain, static) happens before the
// palette mapping, so the final image only ever holds the four palette colours (and the fade).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
// Pixel cell size in virtual pixels; pixel_scale turns it into screen pixels, so the look is
// the same at every window size.
uniform float pixel_size : hint_range(1.0, 64.0) = 3.0;
uniform float pixel_boost : hint_range(0.0, 32.0) = 0.0;
uniform float pixel_scale = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform float palette_mix : hint_range(0.0, 1.0) = 1.0;
// 1 maps onto the four palette colours with ordered dithering between them; 0 blends smoothly.
uniform float quantize : hint_range(0.0, 1.0) = 1.0;
uniform float vignette : hint_range(0.0, 1.0) = 0.0;
uniform float grain : hint_range(0.0, 1.0) = 0.0;
// TV-style static: per-pixel-cell noise that changes every few frames, plus rare bright streaks.
uniform float static_amount : hint_range(0.0, 1.0) = 0.0;
uniform float fisheye : hint_range(0.0, 1.0) = 0.0;
uniform float bloom : hint_range(0.0, 1.0) = 0.0;
// Retro palette ramp. Set per phase by ScreenEffects from Palette.SCREEN_PHASE_*; these
// defaults are the Phase 1 ramp.
uniform vec3 color_dark : source_color = vec3(0.09, 0.10, 0.09);
uniform vec3 color_deep : source_color = vec3(0.17, 0.21, 0.18);
uniform vec3 color_mid : source_color = vec3(0.33, 0.42, 0.34);
uniform vec3 color_light : source_color = vec3(0.78, 0.90, 0.74);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// 4x4 ordered-dither threshold in 0..1 for a pixel cell.
float bayer(vec2 cell) {
	int x = int(mod(cell.x, 4.0));
	int y = int(mod(cell.y, 4.0));
	int index = x + y * 4;
	int matrix[16] = int[16] (0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(matrix[index]) + 0.5) / 16.0;
}

vec3 palette_color(int level) {
	if (level <= 0) {
		return color_dark;
	} else if (level == 1) {
		return color_deep;
	} else if (level == 2) {
		return color_mid;
	}
	return color_light;
}

void fragment() {
	vec2 resolution = 1.0 / SCREEN_PIXEL_SIZE;
	float px = max(1.0, (pixel_size + pixel_boost) * pixel_scale);
	vec2 cell = floor(SCREEN_UV * resolution / px);
	vec2 uv = (cell + 0.5) * px / resolution;

	// Barrel (fisheye) distortion, normalised so the screen corners still map to the corners.
	vec2 centered = uv - 0.5;
	float k = fisheye * 2.0;
	uv = clamp(0.5 + centered * (1.0 + k * dot(centered, centered)) / (1.0 + k * 0.5), 0.0, 1.0);

	vec3 color = texture(screen_tex, uv).rgb;

	// White bloom: a capped wash toward white so the scene never goes fully blind.
	color = mix(color, vec3(1.0), bloom * 0.7);

	// Vignette dims the scene, so it can only darken toward color_dark.
	float edge = smoothstep(0.35, 0.95, length((SCREEN_UV - 0.5) * vec2(1.0, 0.85)));
	color *= 1.0 - vignette * edge;

	// Film grain proportional to brightness: lit tiles are noisier than the void.
	float frame = floor(TIME * 30.0);
	float noise = hash(cell + frame);
	color *= 1.0 + (noise - 0.5) * grain * 2.0;

	float snow = hash(cell * 1.7 + frame * 3.1);
	float streak = step(0.985, hash(vec2(floor(cell.y * 0.5), floor(TIME * 10.0)))) * hash(vec2(cell.x * 0.05, frame));
	color = mix(color, vec3(snow), static_amount * 0.45);
	color += vec3(streak) * static_amount * 0.6;

	float luma = dot(color, vec3(0.299, 0.587, 0.114));
	float t = clamp(luma, 0.0, 1.0) * 3.0;
	vec3 smooth_mapped = mix(color_dark, color_deep, clamp(t, 0.0, 1.0));
	smooth_mapped = mix(smooth_mapped, color_mid, clamp(t - 1.0, 0.0, 1.0));
	smooth_mapped = mix(smooth_mapped, color_light, clamp(t - 2.0, 0.0, 1.0));
	int level = int(clamp(floor(t + bayer(cell)), 0.0, 3.0));
	vec3 mapped = mix(smooth_mapped, palette_color(level), quantize);
	color = mix(color, mapped, palette_mix);

	COLOR = vec4(color * (1.0 - fade), 1.0);
}
