shader_type spatial;
render_mode cull_disabled;
// One tile of a product strip (assets/environment/store/*.png: variants side
// by side) per instance. INSTANCE_CUSTOM.r holds the tile number.

uniform sampler2D strip : source_color, filter_nearest;
uniform float tiles = 4.0;

varying float tile;

void vertex() {
	tile = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec4 c = texture(strip, vec2((UV.x + floor(tile + 0.5)) / tiles, UV.y));
	if (c.a < 0.5) {
		discard;
	}
	ALBEDO = c.rgb;
	ROUGHNESS = 0.8;
}
