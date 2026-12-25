shader_type canvas_item;
// The little round map in the corner (town_hud.gd): the town from above, turned
// so that up on it is up on the screen, on a round piece of paper.

uniform sampler2D picture : filter_nearest, repeat_disable;
uniform float size = 88.0;      // across, in the UI's pixels
uniform vec2 at;                // where Todd is on the picture, in its pixels
uniform vec2 right;             // one pixel to the right on the map, on the picture
uniform vec2 down;
uniform vec3 paper : source_color = vec3(0.949, 0.941, 0.898);
uniform vec3 ink : source_color = vec3(0.129, 0.129, 0.137);

void fragment() {
	vec2 p = floor(UV * size) + 0.5 - size / 2.0;
	float r = length(p);
	float edge = size / 2.0 - 3.0;           // (the shadow needs a little room)
	if (r < edge - 4.0) {
		vec2 there = at + right * p.x + down * p.y;
		vec2 one = 1.0 / vec2(textureSize(picture, 0));
		vec3 town = (texture(picture, (there + vec2(-0.5, -0.5)) * one).rgb + texture(picture, (there + vec2(0.5, -0.5)) * one).rgb
				+ texture(picture, (there + vec2(-0.5, 0.5)) * one).rgb + texture(picture, (there + vec2(0.5, 0.5)) * one).rgb) / 4.0;
		// As if it was printed on the paper.
		float grey = dot(town, vec3(0.3, 0.59, 0.11));
		COLOR = vec4(mix(mix(vec3(grey), town, 0.72), paper, 0.12), 1.0);
	} else if (r < edge - 3.0) {
		COLOR = vec4(ink, 1.0);
	} else if (r < edge) {
		COLOR = vec4(paper, 1.0);
	} else if (length(p - vec2(2.0, 3.0)) < edge) {
		COLOR = vec4(0.05, 0.05, 0.07, 0.6);
	} else {
		COLOR = vec4(0.0);
	}
}
