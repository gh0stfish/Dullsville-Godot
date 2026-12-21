shader_type spatial;
render_mode unshaded, fog_disabled;
// A security monitor showing a grainy camera feed: a floor, a row of shelves,
// scanlines, flicker and a slow rolling bar. Each screen uses a different
// `feed` so the four monitors don't match. At 16 px per metre it mostly reads
// as a glowing, slightly alive screen, which is the point.

uniform vec3 tint : source_color = vec3(0.56, 0.78, 0.74);
uniform float feed = 0.0;
uniform float brightness = 1.0;
// The drawn monitor picture (assets/environment/store/monitor_screen.png):
// when on, it replaces the made-up scene, still with the scanlines and flicker.
uniform sampler2D picture : source_color, filter_nearest;
uniform bool use_picture = false;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	// The "scene": a dark floor band, shelves receding, a lighter far wall.
	float wall = step(uv.y, 0.35) * 0.55;
	float floor_band = step(0.72, uv.y) * 0.45;
	float shelves = step(0.6, fract(uv.x * (2.0 + feed) + feed * 0.37)) * step(0.35, uv.y) * step(uv.y, 0.72) * 0.75;
	float scene = 0.25 + wall + floor_band + shelves;
	// Scanlines, grain, flicker and a rolling bar.
	float scan = 0.82 + 0.18 * step(0.5, fract(uv.y * 30.0));
	float grain = 0.9 + 0.1 * hash(floor(uv * 40.0) + floor(TIME * 12.0));
	float flicker = 0.94 + 0.06 * sin(TIME * 19.0 + feed * 5.0);
	float bar = 1.0 - 0.25 * smoothstep(0.08, 0.0, abs(fract(uv.y + TIME * 0.05 + feed * 0.3) - 0.5));
	vec3 base = tint * scene;
	if (use_picture) {
		base = texture(picture, uv).rgb;
	}
	ALBEDO = base * scan * grain * flicker * bar * brightness;
}
