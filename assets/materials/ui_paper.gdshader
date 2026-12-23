shader_type canvas_item;
// Paper under one lamp, for the dialogue card (story_ui.gd): ruled lines, warm
// light on the picked answer, and the lamplight falling off into shadow towards
// the edges. Works in the UI's 1x pixels, so it stays pixel art at any scale.

uniform vec2 size = vec2(548.0, 78.0);
/// Ruled lines (speech cards) or plain (scraps).
uniform bool ruled = true;
/// The lit spot, as a share of the paper's width and in px from its top, how far
/// down the light reaches (at least the paper's height), and how dark the edges get.
uniform float lamp_x = 0.37;
uniform float lamp_y = 30.0;
uniform float lamp_reach = 84.0;
uniform float shadow : hint_range(0.0, 1.0) = 0.34;
/// The picked answer: x, y, width, height. No width = nothing picked.
uniform vec4 picked = vec4(0.0);

const vec3 LINE = vec3(0.525, 0.506, 0.533);      // grey
const vec3 RED = vec3(0.706, 0.322, 0.322);
const vec3 WARM = vec3(0.880, 0.774, 0.644);      // paper in lamplight
const float HEADER_LINE = 16.0;
const float FIRST_LINE = 30.0;
const float LINE_STEP = 13.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

// 4x4 ordered dither, 0 to 15/16.
const int BAYER[16] = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 };
float bayer(vec2 p) {
	return float(BAYER[(int(p.y) & 3) * 4 + (int(p.x) & 3)]) / 16.0;
}

void fragment() {
	vec2 p = floor(at);
	vec3 c = COLOR.rgb;
	bool inside = p.x > 0.0 && p.x < size.x - 1.0;
	if (ruled && inside) {
		if (p.y == HEADER_LINE) {
			c = mix(c, RED, 0.5);
		} else if (p.y >= FIRST_LINE && p.y < size.y - 4.0 && mod(p.y - FIRST_LINE, LINE_STEP) < 0.5) {
			c = mix(c, LINE, 0.16);
		}
	}
	// Lamplight, in small dithered steps.
	vec2 lamp = vec2(size.x * lamp_x, lamp_y);
	float d = length((p - lamp) / vec2(size.x * 0.64, max(lamp_reach, size.y)));
	float dark = clamp((d - 0.5) / 0.9, 0.0, 1.0);
	float dither = bayer(p);
	dark = min(1.0, floor(dark * 14.0 + dither) / 14.0);
	c *= 1.0 - shadow * dark;
	// The light on the picked answer fades out to the right.
	if (picked.z > 0.0 && inside && p.x >= picked.x && p.x < picked.x + picked.z
			&& p.y >= picked.y && p.y < picked.y + picked.w) {
		float fade = (1.0 - (p.x - picked.x) / picked.z) * 1.7;
		if (fade > dither + 0.03) {
			c = WARM;
		}
	}
	COLOR.rgb = c;
}
