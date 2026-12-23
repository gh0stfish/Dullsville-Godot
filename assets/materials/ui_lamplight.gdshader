shader_type canvas_item;
// The one lamp over the desk on the opening screen (title_screen.gd): whatever has
// this on is lit around the lamp and goes into the dark away from it, in dithered
// steps. It goes by where a thing is on the screen, so everything shares one light.

/// The window in the UI's 1x pixels, and how many real pixels one of those is.
uniform vec2 window = vec2(576.0, 324.0);
uniform float pixel = 2.0;
/// The light everywhere, and how much the lamp adds right under it.
uniform float everywhere : hint_range(0.0, 1.0) = 0.1;
uniform float lamp : hint_range(0.0, 1.0) = 0.72;

const vec3 NIGHT = vec3(0.047, 0.047, 0.063);
const vec2 SPOT = vec2(0.46, 0.41);   // where the lamp is, as a share of the window
const float REACH = 340.0;
const float STEPS = 9.0;

varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / pixel;
}

// 4x4 ordered dither, 0 to 15/16.
const int BAYER[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
float bayer(vec2 p) {
	return float(BAYER[(int(p.y) & 3) * 4 + (int(p.x) & 3)]) / 16.0;
}

void fragment() {
	vec2 p = floor(at);
	float d = length((p - SPOT * window) * vec2(1.0, 1.25)) / REACH;
	float light = everywhere + lamp * max(0.0, 1.0 - d * d);
	light = min(1.0, floor(light * STEPS + bayer(p)) / STEPS);
	COLOR.rgb = mix(NIGHT, COLOR.rgb, light);
}
