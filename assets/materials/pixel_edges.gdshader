shader_type spatial;
render_mode unshaded, fog_disabled, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled;
// Pixel-art edges for the low-res 3D view, drawn by a quad covering the screen
// (see pixel_renderer.gd). Two kinds of line, one pixel wide:
//  - outline: darkens a pixel when a neighbour is clearly closer to the camera,
//    so objects get a dark line around their silhouette;
//  - highlight: lightens a pixel where the surface turns a corner (the normal
//    changes but the depth doesn't jump), picking out box edges and rims.
// Needs the Forward+ renderer (normal-roughness texture).

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D normal_tex : hint_normal_roughness_texture, filter_nearest;

uniform float outline_strength : hint_range(0.0, 1.0) = 0.5;
uniform float highlight_strength : hint_range(0.0, 1.0) = 0.3;
// How far (metres) a neighbour must be in front to count as a silhouette.
uniform float depth_threshold = 0.3;
// How different two normals must be to count as a corner.
uniform float normal_threshold = 0.5;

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

void fragment() {
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	vec2 uv = SCREEN_UV;
	vec3 colour = texture(screen_tex, uv).rgb;
	float depth = view_depth(uv, INV_PROJECTION_MATRIX);
	vec3 normal = view_normal(uv);

	vec2 offsets[4] = vec2[](vec2(texel.x, 0.0), vec2(-texel.x, 0.0), vec2(0.0, texel.y), vec2(0.0, -texel.y));
	float outline = 0.0;
	float highlight = 0.0;
	for (int i = 0; i < 4; i++) {
		// Clamp so the screen border doesn't read outside the picture.
		vec2 n_uv = clamp(uv + offsets[i], texel * 0.5, 1.0 - texel * 0.5);
		float n_depth = view_depth(n_uv, INV_PROJECTION_MATRIX);
		if (depth - n_depth > depth_threshold) {
			outline = 1.0;
		} else if (n_depth - depth > -0.02) {
			// Same surface or a step down: look for a corner, and only light
			// the side facing up/towards the camera so the line is one pixel.
			vec3 n_normal = view_normal(n_uv);
			vec3 diff = normal - n_normal;
			if (length(diff) > normal_threshold && dot(diff, vec3(0.3, 0.8, 0.5)) > 0.0) {
				highlight = 1.0;
			}
		}
	}

	if (outline > 0.0) {
		colour *= 1.0 - outline_strength;
	} else if (highlight > 0.0) {
		colour = mix(colour, vec3(1.0), highlight_strength);
	}
	ALBEDO = colour;
}
