shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// A person outdoors (people_shadows.gd): the same as the sprite's own look,
// standing upright and turned to the camera, but lit as if they stood a step
// nearer to the sun. The unseen copy that casts their shadow stands beside them,
// and would put half of them in the shade. Other shadows still fall on
// them.

uniform sampler2D picture : source_color, filter_nearest;
uniform vec3 to_sun = vec3(0.0);
const float STEP = 1.2;   // more than LIFT in people_shadows.gd

void vertex() {
	mat4 turned = mat4(vec4(normalize(cross(vec3(0.0, 1.0, 0.0), MAIN_CAM_INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(MAIN_CAM_INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
	turned = turned * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * turned;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// Tints are given as they look on screen.
	COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	vec4 ink = texture(picture, UV);
	ALBEDO = ink.rgb * COLOR.rgb;
	ALPHA = ink.a * COLOR.a;
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(to_sun * STEP, 0.0)).xyz;
}
