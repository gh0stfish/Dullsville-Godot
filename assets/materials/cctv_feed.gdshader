shader_type canvas_item;
// Security-camera look for the footage viewer: greenish greyscale, scanlines,
// grain and a dark vignette, over a live render from a store camera.

uniform float grain = 0.08;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11)) * 0.95 + 0.04;
	g *= 0.86 + 0.14 * step(0.5, fract(UV.y * 120.0));
	g *= 1.0 - grain + grain * hash(floor(UV * vec2(320.0, 240.0)) + floor(TIME * 15.0));
	float vignette = smoothstep(0.85, 0.3, distance(UV, vec2(0.5)));
	COLOR = vec4(vec3(g) * vec3(0.82, 1.0, 0.88) * mix(0.55, 1.0, vignette), 1.0);
}
