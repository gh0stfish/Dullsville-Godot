shader_type spatial;
// Checkerboard shop-floor tiles with grout lines, laid in world space so the
// pattern lines up across separate floor pieces. Hard edges, no blur.

uniform vec3 colour_a : source_color = vec3(0.949, 0.941, 0.898);
uniform vec3 colour_b : source_color = vec3(0.722, 0.710, 0.725);
uniform vec3 grout_colour : source_color = vec3(0.525, 0.506, 0.533);
uniform float tile_size = 1.0;
uniform float grout_width = 0.04;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz / tile_size;
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec3 colour = mod(cell.x + cell.y, 2.0) < 1.0 ? colour_a : colour_b;
	if (f.x < grout_width || f.y < grout_width) {
		colour = grout_colour;
	}
	ALBEDO = colour;
	ROUGHNESS = 0.55;
}
