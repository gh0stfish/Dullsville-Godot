shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Pixel-art edges for the low-res 3D view, drawn by a quad covering the screen
// (see pixel_renderer.gd). Two kinds of line, one pixel wide:
//  - outline: a black line around everything, wherever a neighbouring pixel is
//    clearly closer to the camera (object silhouettes);
//  - highlight: a light line where a wall turns a corner. Only on walls, which
//    are marked by their material roughness (wall_roughness), so shelves and
//    props don't get speckled with light dots.
// Tall grass and crops are rows of upright cards. Between two pixels of grass
// the outline needs a much bigger step (grass_threshold), or turning the camera
// would draw a black line along every row. They are marked by roughness too.
// Sprites (characters) are drawn after this pass, so they keep their own
// pixel-art outlines and are never touched.
// Needs the Forward+ renderer (normal-roughness texture).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;

uniform vec3 outline_colour : source_color = vec3(0.129, 0.129, 0.137);
uniform float outline_strength : hint_range(0.0, 1.0) = 1.0;
// How far (metres) a neighbour must be in front to count as a silhouette.
uniform float depth_threshold = 0.3;

uniform bool wall_highlights = true;
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.3;
// How different two normals must be to count as a corner.
uniform float normal_threshold = 0.5;
// Wall materials use this roughness so the shader can tell them apart.
uniform float wall_roughness = 0.95;

// Grass and crop materials use this roughness (Town/town_kit.py, GRASS_ROUGHNESS).
uniform float grass_roughness = 0.75;
// How far (metres) grass must be in front of other grass to get an outline.
uniform float grass_threshold = 1.0;

void vertex() {
	// Cover the whole screen, whatever the camera does.
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float view_depth(vec2 uv, mat4 inv_projection) {
	float raw = texture(depth_tex, uv).r;
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -view.z / view.w;
}

vec3 view_normal(vec2 uv) {
	return normalize(texture(normal_tex, uv).xyz * 2.0 - 1.0);
}

// Godot packs roughness (and a "moving object" flag) into the alpha channel.
float surface_roughness(vec2 uv) {
	float r = texture(normal_tex, uv).w;
	if (r > 0.5) {
		r = 1.0 - r;
	}
	return r / (127.0 / 255.0);
}

// Godot 4.7 hands the roughness over already unpacked, so it is read as it is.
bool is_grass(vec2 uv) {
	return abs(texture(normal_tex, uv).w - grass_roughness) < 0.02;
}

void fragment() {
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 colour = texture(screen_tex, uv).rgb;
	float depth = view_depth(uv, INV_PROJECTION_MATRIX);
	vec3 normal = view_normal(uv);
	bool on_wall = wall_highlights && abs(surface_roughness(uv) - wall_roughness) < 0.02;
	bool on_grass = is_grass(uv);

	vec2 offsets[4] = vec2[](vec2(texel.x, 0.0), vec2(-texel.x, 0.0), vec2(0.0, texel.y), vec2(0.0, -texel.y));
	bool outline = false;
	bool highlight = false;
	for (int i = 0; i < 4; i++) {
		// Clamp so the screen border doesn't read outside the picture.
		vec2 n_uv = clamp(uv + offsets[i], texel * 0.5, 1.0 - texel * 0.5);
		float n_depth = view_depth(n_uv, INV_PROJECTION_MATRIX);
		float threshold = on_grass && is_grass(n_uv) ? grass_threshold : depth_threshold;
		if (depth - n_depth > threshold) {
			outline = true;
		} else if (on_wall && n_depth - depth > -0.02) {
			// Light only the side facing up/towards the camera, so the line
			// stays one pixel wide.
			vec3 diff = normal - view_normal(n_uv);
			if (length(diff) > normal_threshold && dot(diff, vec3(0.3, 0.8, 0.5)) > 0.0) {
				highlight = true;
			}
		}
	}

	if (outline) {
		colour = mix(colour, outline_colour, outline_strength);
	} else if (highlight) {
		colour = mix(colour, vec3(1.0), highlight_strength);
	}
	ALBEDO = colour;
}
