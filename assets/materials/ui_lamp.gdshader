shader_type canvas_item;
// Behind something being inspected (inspect_ui.gd): the game goes nearly dark,
// with a warm pool of lamplight behind the object, in dithered steps. Works in
// the UI's 1x pixels.

uniform vec2 size = vec2(576.0, 324.0);
/// How much of the game is hidden.
uniform float dark : hint_range(0.0, 1.0) = 0.82;
/// How strong the lamplight is in the middle.
uniform float lamp : hint_range(0.0, 1.0) = 0.3;

const vec3 NIGHT = vec3(0.047, 0.047, 0.063);
const vec3 WOOD = vec3(0.655, 0.482, 0.357);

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
	float d = length((p - size * vec2(0.5, 0.43)) / vec2(250.0, 165.0));
	float light = lamp * clamp(floor((1.0 - d) * 5.0 + bayer(p)) / 5.0, 0.0, 1.0);
	// The light over the dark over the game, as one colour and alpha.
	float alpha = 1.0 - (1.0 - dark) * (1.0 - light);
	COLOR = vec4((NIGHT * dark * (1.0 - light) + WOOD * light) / alpha, alpha);
}
